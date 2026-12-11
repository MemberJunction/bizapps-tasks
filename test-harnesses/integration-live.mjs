#!/usr/bin/env node
/**
 * Live End-to-End Integration Suite for BizApps Tasks & Meetings (More Cheese / ICF)
 *
 * Runs against a live MJAPI (:4135) + SQL Server DB seeded via `pnpm run seed:showcase`:
 *   Pillar 1 (L1–L3):
 *     - L1: REAL TaskOrchestrationService.RecordDecision terminal approval regression test
 *           (proves BuildSavePlan Decision-before-Task ordering succeeds without CLOSED_TASK_DECISION_REFUSAL
 *           AND proves a second decision on the now-closed task IS STILL refused with CLOSED_TASK_DECISION_REFUSAL!)
 *     - L2: WBS Parent/Child Task + Meeting + Agenda Item CRUD lifecycle
 *     - L3: Guaranteed clean teardown of all temporary smoke records
 *   Pillar 2 (R1–R3): Multi-Persona GraphQL Wire Checks & Approval Isolation (:4135)
 *   Pillar 3 (AI1):   Live-LLM Chief of Staff Tasks/Meetings Briefing (grounded ICF facts, 0 mutations)
 *
 * Usage:
 *   pnpm run test:integration:live
 *   node test-harnesses/integration-live.mjs --skip-llm
 */
import { createRequire } from 'node:module';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import sql from 'mssql';

const __dirname = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(__dirname, '..');

function loadEnvFile(filePath) {
    if (!existsSync(filePath)) return;
    for (const rawLine of readFileSync(filePath, 'utf8').split(/\r?\n/)) {
        const m = rawLine.match(/^\s*([A-Za-z0-9_]+)\s*=\s*(.*)\s*$/);
        if (!m) continue;
        let val = m[2].trim();
        if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) val = val.slice(1, -1);
        if (process.env[m[1]] === undefined) process.env[m[1]] = val;
    }
}
for (const c of [resolve(repoRoot, '.env'), resolve(repoRoot, '../.env'), resolve(repoRoot, '../MJ/.env')]) {
    loadEnvFile(c);
}

const SKIP_LLM = process.argv.includes('--skip-llm');
const MJAPI_URL = (process.env.MJAPI_URL || `http://localhost:${process.env.GRAPHQL_PORT || 4135}`).replace(/\/$/, '');

const resolveBases = [
    resolve(repoRoot, 'packages/Server/package.json'),
    resolve(repoRoot, '../MJ/packages/MJServer/package.json'),
    resolve(repoRoot, '../MJ/packages/MJAPI/package.json'),
    resolve(repoRoot, '../package.json'),
];
const importPkg = (spec) => {
    for (const base of resolveBases) {
        try { return import(pathToFileURL(createRequire(base).resolve(spec)).href); } catch { /* next */ }
    }
    throw new Error(`Unable to resolve ${spec}`);
};

const { Metadata, RunView } = await importPkg('@memberjunction/core');
const { SQLServerProviderConfigData, setupSQLServerClient, UserCache } = await importPkg('@memberjunction/sqlserver-dataprovider');
await importPkg('@memberjunction/core-entities-server');
const tasksServer = await import(pathToFileURL(resolve(repoRoot, 'packages/Server/dist/index.js')).href);
const tasksCore = await importPkg('@mj-biz-apps/tasks-core');
try { await importPkg('@mj-biz-apps/common-entities'); await importPkg('@mj-biz-apps/common-server'); } catch { /* optional */ }

const jwtCache = new Map();
async function mintDevJwt(email) {
    const k = email.toLowerCase();
    if (jwtCache.has(k)) return jwtCache.get(k);
    const res = await fetch(`${MJAPI_URL}/auth/dev-login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email }),
    });
    const text = await res.text();
    const json = JSON.parse(text);
    const token = json.token ?? json.Token;
    if (!res.ok || !token) throw new Error(`dev-login(${email}) failed (${res.status}): ${json.error ?? text.slice(0, 200)}`);
    jwtCache.set(k, token);
    return token;
}

async function gql(email, query, variables = {}) {
    const token = await mintDevJwt(email);
    const res = await fetch(`${MJAPI_URL}/`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
        body: JSON.stringify({ query, variables }),
    });
    const text = await res.text();
    let json;
    try { json = JSON.parse(text); } catch { throw new Error(`Non-JSON HTTP ${res.status}: ${text.slice(0, 300)}`); }
    return { status: res.status, json };
}

async function runViewAs(email, entityName, extraFilter = '', fields = ['ID', 'Name']) {
    const q = `query RunView($input: RunDynamicViewInput!) {
        RunDynamicView(input: $input) { Success ErrorMessage Results { Data } }
    }`;
    const { json } = await gql(email, q, { input: { EntityName: entityName, ExtraFilter: extraFilter, Fields: fields, MaxRows: 50 } });
    const rv = json?.data?.RunDynamicView;
    if (json?.errors?.length && !rv) return { success: false, rows: [], error: json.errors.map((e) => e.message).join('; ') };
    const rows = (rv?.Results ?? []).map((r) => (typeof r.Data === 'string' ? JSON.parse(r.Data) : r.Data));
    return { success: Boolean(rv?.Success), rows, error: rv?.ErrorMessage || null };
}

const results = [];
async function check(id, label, fn) {
    const t0 = Date.now();
    try {
        const detail = await fn();
        const ms = Date.now() - t0;
        results.push({ id, label, ok: true, ms, detail });
        console.log(`  ✔ [${id}] ${label} (${ms}ms)${detail ? ` — ${detail}` : ''}`);
    } catch (err) {
        const ms = Date.now() - t0;
        const msg = err instanceof Error ? err.message : String(err);
        results.push({ id, label, ok: false, ms, detail: msg });
        console.error(`  ✘ [${id}] ${label} (${ms}ms) — ${msg}`);
    }
}

async function main() {
    console.log(`\n=== BizApps Tasks & Meetings Live End-to-End Integration Suite (${MJAPI_URL}) ===\n`);

    const pool = await sql.connect({
        server: process.env.DB_HOST || 'localhost',
        port: Number(process.env.DB_PORT || 1433),
        user: process.env.DB_USERNAME,
        password: process.env.DB_PASSWORD,
        database: process.env.DB_DATABASE,
        options: { encrypt: false, trustServerCertificate: true },
        requestTimeout: 60000,
    });

    const cleanupTaskIds = [];
    const cleanupMeetingIds = [];

    try {
        await setupSQLServerClient(new SQLServerProviderConfigData(pool, process.env.MJ_CORE_SCHEMA || '__mj', 0));
        tasksServer.LoadBizAppsTasksServer();
        const provider = Metadata.Provider;
        await UserCache.Instance.Refresh(provider);
        const systemUser = UserCache.Users.find((u) => u.Type === 'Owner' || u.Name === 'System') ?? UserCache.Users[0];

        const claire = UserCache.Users.find((u) => u.Email?.toLowerCase() === 'claire.dubois@morecheese.org');
        const bianca = UserCache.Users.find((u) => u.Email?.toLowerCase() === 'bianca.fonseca@morecheese.org');
        if (!claire || !bianca) throw new Error('ICF showcase personas missing — run `pnpm run seed:showcase` first.');

        const rv = new RunView(provider);
        const peopleRes = await rv.RunView({ EntityName: 'MJ_BizApps_Common: People', ExtraFilter: `LOWER(Email) IN ('claire.dubois@morecheese.org', 'bianca.fonseca@morecheese.org')`, Fields: ['ID', 'Email'], ResultType: 'simple' }, systemUser);
        const clairePersonId = peopleRes.Results.find((p) => p.Email.toLowerCase() === 'claire.dubois@morecheese.org')?.ID;
        const biancaPersonId = peopleRes.Results.find((p) => p.Email.toLowerCase() === 'bianca.fonseca@morecheese.org')?.ID;
        const peopleEntityId = provider.EntityByName('MJ_BizApps_Common: People')?.ID;
        const typesRes = await rv.RunView({ EntityName: 'MJ_BizApps_Tasks: Task Types', Fields: ['ID', 'Code'], ResultType: 'simple' }, systemUser);
        const approvalTypeId = typesRes.Results.find((t) => t.Code === 'APPROVAL_REQUEST')?.ID;
        const deliverableTypeId = typesRes.Results.find((t) => t.Code === 'DELIVERABLE')?.ID;

        console.log('--- Pillar 1: Terminal RecordDecision Fix, WBS & Meeting CRUD Lifecycle ---');

        await check('L1', 'RecordDecision terminal Approved succeeds atomically AND subsequent decision on closed task is refused (CLOSED_TASK_DECISION_REFUSAL)', async () => {
            const tag = Date.now().toString(36);
            // Bianca creates approval task assigned to Claire
            const t = await provider.GetEntityObject('MJ_BizApps_Tasks: Tasks', bianca);
            t.NewRecord();
            t.Name = `[Smoke] ICF Terminal Approval ${tag}`;
            t.TypeID = approvalTypeId;
            t.Status = 'Open';
            t.Priority = 'High';
            t.UserID = claire.ID;
            if (!(await t.Save())) throw new Error(`Create approval task failed: ${t.LatestResult?.CompleteMessage}`);
            cleanupTaskIds.push(t.ID);

            const asgn = await provider.GetEntityObject('MJ_BizApps_Tasks: Task Assignments', systemUser);
            asgn.NewRecord();
            asgn.TaskID = t.ID;
            asgn.AssigneeEntityID = peopleEntityId;
            asgn.AssigneeRecordID = clairePersonId;
            asgn.Status = 'Pending';
            if (!(await asgn.Save())) throw new Error(`Create assignment failed: ${asgn.LatestResult?.CompleteMessage}`);

            // 1. Terminal Approved decision by Claire MUST succeed atomically (BuildSavePlan orders Decision before Task!)
            const svc = new tasksCore.TaskOrchestrationService();
            const res = await svc.RecordDecision(
                { TaskID: t.ID, OutcomeCode: 'Approved', DecidedByPersonID: clairePersonId, Notes: 'Live RecordDecision regression approval' },
                claire,
                provider,
            );
            if (res.NewStatus !== 'Completed' || res.Task.Status !== 'Completed' || !res.Decision?.ID) {
                throw new Error(`Expected Completed + saved Decision, got status=${res.Task?.Status}, decisionId=${res.Decision?.ID}`);
            }

            // 2. Second decision on the NOW-CLOSED task MUST be refused with CLOSED_TASK_DECISION_REFUSAL!
            let refusedClosed = false;
            try {
                await svc.RecordDecision(
                    { TaskID: t.ID, OutcomeCode: 'Rejected', DecidedByPersonID: clairePersonId, Notes: 'Late duplicate decision' },
                    claire,
                    provider,
                );
            } catch (err) {
                const msg = err instanceof Error ? err.message : String(err);
                if (msg.includes('already closed')) refusedClosed = true;
                else throw new Error(`Expected CLOSED_TASK_DECISION_REFUSAL, got: ${msg}`);
            }
            if (!refusedClosed) throw new Error('Second decision on already-closed approval task was NOT refused!');

            return `task=${t.ID.slice(0, 8)}, decision=${res.Decision.ID.slice(0, 8)}, status=Completed, postCloseRefusal=true`;
        });

        await check('L2', 'WBS Parent/Child Task & Meeting + Agenda Item CRUD lifecycle', async () => {
            const tag = Date.now().toString(36);
            const parent = await provider.GetEntityObject('MJ_BizApps_Tasks: Tasks', claire);
            parent.NewRecord();
            parent.Name = `[Smoke] ICF WBS Root ${tag}`;
            parent.TypeID = deliverableTypeId;
            parent.Status = 'InProgress';
            parent.Priority = 'Medium';
            parent.UserID = claire.ID;
            if (!(await parent.Save())) throw new Error(`Parent task save failed: ${parent.LatestResult?.CompleteMessage}`);
            cleanupTaskIds.push(parent.ID);

            const child = await provider.GetEntityObject('MJ_BizApps_Tasks: Tasks', claire);
            child.NewRecord();
            child.Name = `[Smoke] ICF WBS Child ${tag}`;
            child.ParentID = parent.ID;
            child.TypeID = deliverableTypeId;
            child.Status = 'Completed';
            child.PercentComplete = 100;
            child.Priority = 'Medium';
            child.UserID = claire.ID;
            if (!(await child.Save())) throw new Error(`Child task save failed: ${child.LatestResult?.CompleteMessage}`);
            cleanupTaskIds.push(child.ID);

            const meeting = await provider.GetEntityObject('MJ_BizApps_Tasks: Meetings', claire);
            meeting.NewRecord();
            meeting.Name = `[Smoke] ICF Meeting ${tag}`;
            meeting.Status = 'Scheduled';
            meeting.StartsAt = new Date(Date.now() + 86_400_000);
            meeting.EndsAt = new Date(Date.now() + 90_000_000);
            meeting.TimeZone = 'Europe/Zurich';
            meeting.LocationType = 'Virtual';
            meeting.OrganizerPersonID = clairePersonId;
            meeting.Visibility = 'Private';
            meeting.CreatedByPersonID = clairePersonId;
            if (!(await meeting.Save())) throw new Error(`Meeting save failed: ${meeting.LatestResult?.CompleteMessage}`);
            cleanupMeetingIds.push(meeting.ID);

            const ag = await provider.GetEntityObject('MJ_BizApps_Tasks: Meeting Agenda Items', claire);
            ag.NewRecord();
            ag.MeetingID = meeting.ID;
            ag.Sequence = 1;
            ag.Name = 'Smoke Agenda Topic';
            ag.Status = 'Planned';
            if (!(await ag.Save())) throw new Error(`Agenda save failed: ${ag.LatestResult?.CompleteMessage}`);

            return `wbsParent=${parent.ID.slice(0, 8)}, wbsChild=${child.ID.slice(0, 8)}, meeting=${meeting.ID.slice(0, 8)}`;
        });

        await check('L3', 'Clean teardown of temporary smoke Tasks & Meetings', async () => {
            for (const mid of cleanupMeetingIds) {
                await pool.request().input('mid', sql.UniqueIdentifier, mid).query('DELETE FROM [__mj_BizAppsTasks].[MeetingAgendaItem] WHERE MeetingID = @mid');
                await pool.request().input('mid', sql.UniqueIdentifier, mid).query('DELETE FROM [__mj_BizAppsTasks].[MeetingAttendee] WHERE MeetingID = @mid');
                await pool.request().input('mid', sql.UniqueIdentifier, mid).query('DELETE FROM [__mj_BizAppsTasks].[Meeting] WHERE ID = @mid');
            }
            for (const tid of [...cleanupTaskIds].reverse()) {
                await pool.request().input('tid', sql.UniqueIdentifier, tid).query('DELETE FROM [__mj_BizAppsTasks].[TaskActivity] WHERE TaskID = @tid');
                await pool.request().input('tid', sql.UniqueIdentifier, tid).query('DELETE FROM [__mj_BizAppsTasks].[TaskDecision] WHERE TaskID = @tid');
                await pool.request().input('tid', sql.UniqueIdentifier, tid).query('DELETE FROM [__mj_BizAppsTasks].[TaskAssignment] WHERE TaskID = @tid');
                await pool.request().input('tid', sql.UniqueIdentifier, tid).query('DELETE FROM [__mj_BizAppsTasks].[Task] WHERE ID = @tid');
            }
            return `Removed ${cleanupTaskIds.length} smoke tasks & ${cleanupMeetingIds.length} smoke meetings`;
        });

        console.log('\n--- Pillar 2: Multi-Persona GraphQL Wire Verification (:4135) ---');

        await check('R1', 'Managing Director (Claire Dubois) reads WBS deliverables, open Approvals, Meetings & Templates over GraphQL', async () => {
            const [tasks, meetings, templates] = await Promise.all([
                runViewAs('claire.dubois@morecheese.org', 'MJ_BizApps_Tasks: Tasks', '', ['ID', 'Name', 'Status']),
                runViewAs('claire.dubois@morecheese.org', 'MJ_BizApps_Tasks: Meetings', '', ['ID', 'Name', 'Status']),
                runViewAs('claire.dubois@morecheese.org', 'MJ_BizApps_Tasks: Task Templates', '', ['ID', 'Name']),
            ]);
            if (!tasks.success || tasks.rows.length < 8) throw new Error(`Expected >=8 tasks, got ${tasks.rows.length}`);
            if (!meetings.success || meetings.rows.length < 3) throw new Error(`Expected >=3 meetings, got ${meetings.rows.length}`);
            if (!templates.success || templates.rows.length < 2) throw new Error(`Expected >=2 templates, got ${templates.rows.length}`);
            return `tasks=${tasks.rows.length}, meetings=${meetings.rows.length}, templates=${templates.rows.length}`;
        });

        await check('R2', 'Self-approval guard blocks requester (Bianca Fonseca) from approving her own open Alpine Grant approval task', async () => {
            const grantRes = await rv.RunView({ EntityName: 'MJ_BizApps_Tasks: Tasks', ExtraFilter: `Name LIKE 'Approve 2026 Alpine Cave Accreditation Grant%'`, Fields: ['ID'], ResultType: 'simple' }, systemUser);
            const grantTaskId = grantRes.Results?.[0]?.ID;
            if (!grantTaskId) throw new Error('Seeded Alpine Cave Accreditation Grant approval task not found');
            const svc = new tasksCore.TaskOrchestrationService();
            let blocked = false;
            try {
                await svc.RecordDecision({ TaskID: grantTaskId, OutcomeCode: 'Approved', DecidedByPersonID: biancaPersonId, Notes: 'Attempted self-approval' }, bianca, provider);
            } catch (err) {
                blocked = true;
            }
            if (!blocked) throw new Error('Self-approval by requester Bianca was NOT blocked!');
            return `grantTask=${grantTaskId.slice(0, 8)}, selfApprovalBlocked=true`;
        });

        await check('R3', 'Attendee visibility: Meetings GraphQL read returns only meetings where Lucas Moreau is invited (excludes private 3-person working session)', async () => {
            const lucasMeetings = await runViewAs('lucas.moreau@morecheese.org', 'MJ_BizApps_Tasks: Meetings', '', ['ID', 'Name']);
            if (!lucasMeetings.success) throw new Error(`Lucas Meetings query failed: ${lucasMeetings.error}`);
            const sawWorkingSession = lucasMeetings.rows.some((m) => m.Name.includes('Alpine & Nordic Raw-Milk Microbiology'));
            if (sawWorkingSession) throw new Error('Lucas saw an Attendees-only meeting he was NOT invited to!');
            return `lucasVisibleMeetings=${lucasMeetings.rows.length}, uninvitedWorkingSessionHidden=true`;
        });

        if (!SKIP_LLM) {
            console.log('\n--- Pillar 3: Live-LLM Chief of Staff Tasks & Meetings Skills (:4135) ---');
            await check('AI1', 'Live-LLM Chief of Staff executes Tasks & Meetings skills with grounded ICF briefing (0 mutations)', async () => {
                const beforeCount = await pool.request().query('SELECT COUNT(*) AS Cnt FROM [__mj_BizAppsTasks].[Task]');
                const mut = `mutation RunCoS($agentId: String!, $messages: String!, $sessionId: String!) {
                    RunAIAgent(agentId: $agentId, messages: $messages, sessionId: $sessionId) { success errorMessage result }
                }`;
                const prompt = 'Using your Tasks and Meetings skills, list my top open approval requests and upcoming ICF meetings (include the World Cheese Championship program status). Do not modify any records.';
                let run = null;
                for (let attempt = 1; attempt <= 2; attempt++) {
                    const { json } = await gql('claire.dubois@morecheese.org', mut, {
                        agentId: 'C05A8E01-4C11-4E8A-9B01-1A2B3C4D5E00',
                        messages: JSON.stringify([{ role: 'user', content: prompt }]),
                        sessionId: `tasks-live-${Date.now()}-${attempt}`,
                    });
                    run = json?.data?.RunAIAgent;
                    if (run?.success) break;
                }
                if (!run?.success) throw new Error(`RunAIAgent failed: ${run?.errorMessage || JSON.stringify(run)}`);
                const parsed = typeof run.result === 'string' ? JSON.parse(run.result) : run.result;
                const payload = String(parsed?.agentRun?.FinalPayload || parsed?.payload || JSON.stringify(parsed));
                const tokens = parsed?.agentRun?.TotalTokensUsed ?? 0;

                const checks = [
                    ['championship', /World Cheese Championship/i.test(payload)],
                    ['approval', /Gruy|Alpine Cave|Cold-Chain|Logistics/i.test(payload)],
                    ['meeting', /Executive Board|Calibration|Standards Review/i.test(payload)],
                ];
                const hits = checks.filter(([, ok]) => ok).map(([k]) => k);
                if (hits.length < 2) throw new Error(`Expected >=2 grounded Tasks/Meetings facts, got ${hits.length}: ${payload.slice(0, 400)}`);

                const afterCount = await pool.request().query('SELECT COUNT(*) AS Cnt FROM [__mj_BizAppsTasks].[Task]');
                if (afterCount.recordset[0].Cnt !== beforeCount.recordset[0].Cnt) {
                    throw new Error(`Unexpected mutation: task count changed from ${beforeCount.recordset[0].Cnt} to ${afterCount.recordset[0].Cnt}`);
                }
                return `tokens=${tokens}, grounded=${hits.length}/3 (${hits.join(',')}), 0 mutations`;
            });
        }
    } finally {
        await pool.close();
    }

    const passed = results.filter((r) => r.ok).length;
    const failed = results.filter((r) => !r.ok).length;
    console.log(`\n${failed === 0 ? 'PASS' : 'FAIL'} — ${passed} passed, ${failed} failed\n`);
    process.exit(failed === 0 ? 0 : 1);
}

main().catch((err) => {
    console.error('[test:integration:live] FATAL:', err);
    process.exit(1);
});
