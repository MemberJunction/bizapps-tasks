#!/usr/bin/env node
/**
 * Self-Contained Idempotent Showcase Seeder — More Cheese (ICF) for BizApps Tasks & Meetings
 *
 * Seeds a public-safe International Cheese Federation (ICF) operational dataset:
 *   - Multi-level WBS Project Hierarchies (2026 World Cheese Championship & ICF-STD-202 Rollout)
 *   - Pending & Completed Approval Requests (exercising no-self-approval + RecordDecision)
 *   - Weekly Time Tracking entries for Claire Dubois (My Time)
 *   - Reusable Workflow Templates (Standards Publication & Creamery Accreditation)
 *   - Meetings, Recurring Series, Attendees & Structured Agenda Items (/app/meetings)
 *   - Executive Weekly Work Report
 *
 * Usage:
 *   pnpm run seed:showcase
 *   node scripts/seed-more-cheese-tasks.mjs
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
try {
    await importPkg('@mj-biz-apps/common-entities');
    await importPkg('@mj-biz-apps/common-server');
} catch { /* optional */ }

const q = (s) => String(s ?? '').replace(/'/g, "''");
const daysFromNow = (d, hour = 14) => {
    const dt = new Date();
    dt.setUTCDate(dt.getUTCDate() + d);
    dt.setUTCHours(hour, 0, 0, 0);
    return dt;
};

const ICF_PEOPLE = [
    { key: 'claire', email: 'claire.dubois@morecheese.org', first: 'Claire', last: 'Dubois', name: 'Claire Dubois', title: 'Managing Director' },
    { key: 'bianca', email: 'bianca.fonseca@morecheese.org', first: 'Bianca', last: 'Fonseca', name: 'Bianca Fonseca', title: 'Head of Technical Standards' },
    { key: 'marco', email: 'marco.bellini@morecheese.org', first: 'Marco', last: 'Bellini', name: 'Marco Bellini', title: 'Director of Cave Accreditation' },
    { key: 'haruto', email: 'haruto.yamamoto@morecheese.org', first: 'Haruto', last: 'Yamamoto', name: 'Haruto Yamamoto', title: 'Asia-Pacific Guild Chair' },
    { key: 'astrid', email: 'astrid.lindqvist@morecheese.org', first: 'Astrid', last: 'Lindqvist', name: 'Astrid Lindqvist', title: 'Nordic Creamery Delegate' },
    { key: 'lucas', email: 'lucas.moreau@morecheese.org', first: 'Lucas', last: 'Moreau', name: 'Lucas Moreau', title: 'Loire Valley Standards Reviewer' },
];

async function main() {
    console.log('\n=== More Cheese (ICF) — BizApps Tasks & Meetings Showcase Seeder ===');

    const pool = await sql.connect({
        server: process.env.DB_HOST || 'localhost',
        port: Number(process.env.DB_PORT || 1433),
        user: process.env.DB_USERNAME,
        password: process.env.DB_PASSWORD,
        database: process.env.DB_DATABASE,
        options: { encrypt: false, trustServerCertificate: true },
        requestTimeout: 60000,
    });

    try {
        await setupSQLServerClient(new SQLServerProviderConfigData(pool, process.env.MJ_CORE_SCHEMA || '__mj', 0));
        tasksServer.LoadBizAppsTasksServer();

        const provider = Metadata.Provider;
        await UserCache.Instance.Refresh(provider);
        const systemUser = UserCache.Users.find((u) => u.Type === 'Owner' || u.Name === 'System') ?? UserCache.Users[0];
        const rv = new RunView(provider);

        async function findRows(entityName, filter, fields = ['ID'], user = systemUser) {
            const r = await rv.RunView({ EntityName: entityName, ExtraFilter: filter, Fields: fields, ResultType: 'simple', BypassCache: true }, user);
            if (!r.Success) throw new Error(`RunView(${entityName}) failed: ${r.ErrorMessage}`);
            return r.Results ?? [];
        }

        async function upsert(entityName, filter, fillFn, user = systemUser) {
            const existing = await findRows(entityName, filter, ['ID'], user);
            const e = await provider.GetEntityObject(entityName, user);
            const exists = existing.length > 0;
            if (exists) await e.Load(existing[0].ID);
            else e.NewRecord();
            fillFn(e, exists);
            const ok = await e.Save();
            if (!ok) throw new Error(`Save(${entityName}) failed: ${e.LatestResult?.CompleteMessage || 'unknown'}`);
            return e;
        }

        // 1. Resolve People & Users
        const peopleEntityId = provider.EntityByName('MJ_BizApps_Common: People')?.ID;
        const personByKey = new Map();
        for (const p of ICF_PEOPLE) {
            const usr = await upsert('MJ: Users', `LOWER(Email) = '${q(p.email)}'`, (e, exists) => {
                e.Name = p.name;
                e.FirstName = p.first;
                e.LastName = p.last;
                e.Email = p.email;
                e.Type = 'User';
                e.IsActive = true;
                if (!exists) e.LinkedRecordType = 'None';
            });
            const person = await upsert('MJ_BizApps_Common: People', `LOWER(Email) = '${q(p.email)}'`, (e) => {
                e.FirstName = p.first;
                e.LastName = p.last;
                e.Email = p.email;
                e.Title = p.title;
                e.Status = 'Active';
                if ('LinkedUserID' in e) e.LinkedUserID = usr.ID;
            });
            personByKey.set(p.key, { userId: usr.ID, personId: person.ID, email: p.email, name: p.name });
        }
        await UserCache.Instance.Refresh(provider);
        const userFor = (k) => UserCache.Users.find((u) => u.Email?.toLowerCase() === personByKey.get(k).email.toLowerCase()) ?? systemUser;
        const claireUser = userFor('claire');
        const biancaUser = userFor('bianca');
        const harutoUser = userFor('haruto');
        const marcoUser = userFor('marco');

        // Resolve lookup IDs
        const taskTypes = await findRows('MJ_BizApps_Tasks: Task Types', '', ['ID', 'Code', 'Name']);
        const typeId = (code) => taskTypes.find((t) => t.Code === code)?.ID;
        const taskRoles = await findRows('MJ_BizApps_Tasks: Task Roles', '', ['ID', 'Name']);
        const primaryRoleId = taskRoles.find((r) => r.Name === 'Primary')?.ID;
        const reviewerRoleId = taskRoles.find((r) => r.Name === 'Reviewer')?.ID;

        const meetingTypes = await findRows('MJ_BizApps_Tasks: Meeting Types', '', ['ID', 'Name']);
        const mTypeId = (name) => meetingTypes.find((t) => t.Name === name)?.ID;
        const agendaTypes = await findRows('MJ_BizApps_Tasks: Meeting Agenda Item Types', '', ['ID', 'Name']);
        const aTypeId = (name) => agendaTypes.find((t) => t.Name === name)?.ID;

        async function assignPerson(taskId, personKey, roleId = primaryRoleId) {
            const pid = personByKey.get(personKey).personId;
            await upsert(
                'MJ_BizApps_Tasks: Task Assignments',
                `TaskID = '${taskId}' AND AssigneeRecordID = '${pid}'`,
                (a) => {
                    a.TaskID = taskId;
                    a.AssigneeEntityID = peopleEntityId;
                    a.AssigneeRecordID = pid;
                    if (roleId) a.TaskRoleID = roleId;
                    a.Status = 'InProgress';
                },
                systemUser,
            );
        }

        // 2. WBS Project Hierarchies
        const WBS_PROGRAMS = [
            {
                name: '2026 World Cheese Championship — Global Operations Program',
                desc: 'Flagship international federation event coordinating 240 blind-tasting judges, cold-chain customs clearance, and awards gala across 42 chapters.',
                type: 'DELIVERABLE',
                status: 'InProgress',
                priority: 'High',
                pct: 62,
                due: 21,
                owner: 'claire',
                children: [
                    { name: 'Finalize 240 blind-tasting judge panel assignments', type: 'ACTION_ITEM', status: 'InProgress', priority: 'High', pct: 80, due: 6, assignees: ['claire', 'haruto'] },
                    { name: 'Confirm cold-chain customs clearance for Swiss & Japanese entries', type: 'DELIVERABLE', status: 'InProgress', priority: 'Critical', pct: 55, due: 4, assignees: ['marco', 'claire'] },
                    { name: 'Publish bilingual judging scorecard calibration rubric', type: 'DELIVERABLE', status: 'Completed', priority: 'Medium', pct: 100, due: -3, assignees: ['bianca'] },
                    { name: 'Resolve EU veterinary certificate renewal bottleneck', type: 'ACTION_ITEM', status: 'Blocked', priority: 'Critical', pct: 30, due: 2, assignees: ['claire', 'marco'] },
                ],
            },
            {
                name: 'ICF-STD-202 Global Labeling Rollout & Lab Harmonization',
                desc: 'Cross-chapter implementation program deploying cut-wedge net-weight tare calculators and mutual ISO-17025 lab certificates.',
                type: 'DELIVERABLE',
                status: 'InProgress',
                priority: 'High',
                pct: 70,
                due: 14,
                owner: 'bianca',
                children: [
                    { name: 'Validate Bern & Tokyo ISO-17025 lab moisture-loss benchmarks', type: 'DELIVERABLE', status: 'InProgress', priority: 'High', pct: 65, due: 8, assignees: ['bianca', 'haruto'] },
                    { name: 'Distribute cut-wedge retail compliance kit to 42 national chapters', type: 'ACTION_ITEM', status: 'Open', priority: 'Medium', pct: 20, due: 12, assignees: ['astrid', 'claire'] },
                ],
            },
        ];

        const seededTaskIds = [];
        for (const prog of WBS_PROGRAMS) {
            const parent = await upsert('MJ_BizApps_Tasks: Tasks', `Name = '${q(prog.name)}' AND ParentID IS NULL`, (t, exists) => {
                t.Name = prog.name;
                t.Description = prog.desc;
                t.TypeID = typeId(prog.type);
                t.Status = prog.status;
                t.Priority = prog.priority;
                t.PercentComplete = prog.pct;
                t.DueAt = daysFromNow(prog.due);
                t.UserID = personByKey.get(prog.owner).userId;
                if (!exists) t.CreatedByPersonID = personByKey.get(prog.owner).personId;
            });
            await assignPerson(parent.ID, prog.owner);
            seededTaskIds.push(parent.ID);

            for (const ch of prog.children) {
                const child = await upsert('MJ_BizApps_Tasks: Tasks', `Name = '${q(ch.name)}' AND ParentID = '${parent.ID}'`, (t, exists) => {
                    t.Name = ch.name;
                    t.Description = `WBS workstream under ${prog.name}.`;
                    t.ParentID = parent.ID;
                    t.TypeID = typeId(ch.type);
                    t.Status = ch.status;
                    t.Priority = ch.priority;
                    t.PercentComplete = ch.pct;
                    t.DueAt = daysFromNow(ch.due);
                    t.UserID = personByKey.get(ch.assignees[0]).userId;
                    if (!exists) t.CreatedByPersonID = personByKey.get(prog.owner).personId;
                });
                for (const aKey of ch.assignees) {
                    await assignPerson(child.ID, aKey);
                }
                seededTaskIds.push(child.ID);
            }
        }
        console.log(`  ✔ WBS Hierarchy: ${WBS_PROGRAMS.length} ICF programs & ${seededTaskIds.length} total deliverables`);

        // 3. Approval Requests (2 Open for Claire's Approvals Inbox + 1 Approved via RecordDecision!)
        const APPROVALS = [
            {
                name: 'Approve 2026 Alpine Cave Accreditation Grant — Gruyère Cooperative (€48,000)',
                desc: 'Capital grant supporting ISO-17025 microbiological testing upgrades for 14 traditional spruce-shelf raw-milk caves.',
                requester: 'bianca',
                requesterUser: biancaUser,
                approver: 'claire',
                priority: 'High',
                due: 3,
                decide: false,
            },
            {
                name: 'Approve World Championship Cold-Chain Logistics Variance ($14,500)',
                desc: 'Additional temperature-controlled air freight allocation for Hokkaido and Loire Valley artisanal entries.',
                requester: 'haruto',
                requesterUser: harutoUser,
                approver: 'claire',
                priority: 'Critical',
                due: 2,
                decide: false,
            },
            {
                name: 'Approve Q3 Raw-Milk Microbiology Lab Audit Budget',
                desc: 'Quarterly accreditation audit funding across Bern, Milan, and Tokyo reference laboratories.',
                requester: 'marco',
                requesterUser: marcoUser,
                approver: 'claire',
                priority: 'Medium',
                due: -1,
                decide: true,
            },
        ];

        const orchestration = new tasksCore.TaskOrchestrationService();
        for (const ap of APPROVALS) {
            const existing = await findRows('MJ_BizApps_Tasks: Tasks', `Name = '${q(ap.name)}'`, ['ID', 'Status']);
            let taskId;
            let status;
            if (existing.length > 0) {
                taskId = existing[0].ID;
                status = existing[0].Status;
            } else {
                const t = await provider.GetEntityObject('MJ_BizApps_Tasks: Tasks', ap.requesterUser);
                t.NewRecord();
                t.Name = ap.name;
                t.Description = ap.desc;
                t.TypeID = typeId('APPROVAL_REQUEST');
                t.Status = 'Open';
                t.Priority = ap.priority;
                t.DueAt = daysFromNow(ap.due);
                t.UserID = personByKey.get(ap.approver).userId;
                if (!(await t.Save())) throw new Error(`Save approval task failed: ${t.LatestResult?.CompleteMessage}`);
                taskId = t.ID;
                status = t.Status;
                await assignPerson(taskId, ap.approver, reviewerRoleId);
            }
            if (ap.decide && status === 'Open') {
                await orchestration.RecordDecision(
                    {
                        TaskID: taskId,
                        OutcomeCode: 'Approved',
                        DecidedByPersonID: personByKey.get(ap.approver).personId,
                        Notes: 'Approved by Managing Director — Bern & Tokyo lab audit schedule confirmed within FY2026 standards budget.',
                    },
                    claireUser,
                    provider,
                );
            }
        }
        console.log(`  ✔ Approvals: 2 open executive approvals in Claire's inbox + 1 completed via RecordDecision`);

        // 4. Time Tracking entries (My Time)
        const TIME_ENTRIES = [
            { taskIdx: 1, dayOffset: 0, minutes: 150, billable: true, notes: 'Reviewed blind-tasting judge conflict-of-interest disclosures across 12 cheese families.' },
            { taskIdx: 2, dayOffset: -1, minutes: 180, billable: true, notes: 'Coordinated Swiss Federal Food Safety Office cold-chain customs pre-clearance.' },
            { taskIdx: 4, dayOffset: -1, minutes: 120, billable: false, notes: 'Escalated EU veterinary certificate batch renewals with Brussels liaison.' },
            { taskIdx: 5, dayOffset: -2, minutes: 210, billable: true, notes: 'Audited ICF-STD-202 cut-wedge moisture-loss tolerance tables with Bianca Fonseca.' },
            { taskIdx: 0, dayOffset: -3, minutes: 180, billable: false, notes: 'Executive steering alignment for World Cheese Championship logistics & sponsorship.' },
        ];
        const clairePersonId = personByKey.get('claire').personId;
        for (const te of TIME_ENTRIES) {
            const tid = seededTaskIds[te.taskIdx] ?? seededTaskIds[0];
            const wd = daysFromNow(te.dayOffset, 12);
            const wdIso = wd.toISOString().slice(0, 10);
            await upsert(
                'MJ_BizApps_Tasks: Task Time Entries',
                `TaskID = '${tid}' AND PersonID = '${clairePersonId}' AND Notes = '${q(te.notes)}'`,
                (e) => {
                    e.TaskID = tid;
                    e.PersonID = clairePersonId;
                    e.WorkDate = wd;
                    e.Minutes = te.minutes;
                    e.Notes = te.notes;
                    e.Source = 'Manual';
                    e.IsBillable = te.billable;
                },
                claireUser,
            );
            void wdIso;
        }
        console.log(`  ✔ My Time: ${TIME_ENTRIES.length} weekly time entries seeded for Claire Dubois (14.0h)`);

        // 5. Reusable Workflow Templates
        const TEMPLATES = [
            {
                name: 'ICF Standards Publication & Committee Ballot Workflow',
                desc: 'Four-stage repeatable playbook from technical working-group draft through lab benchmarking, formal ballot, and bilingual release.',
                type: 'DELIVERABLE',
                items: [
                    { name: 'Draft Technical Specification & Moisture-Loss Appendix', seq: 1, days: 5 },
                    { name: 'Execute Accredited ISO-17025 Lab Validation Run', seq: 2, days: 12 },
                    { name: 'Open 14-Day Standards Committee Motion Ballot', seq: 3, days: 20 },
                    { name: 'Publish Bilingual Member Compliance Package', seq: 4, days: 28 },
                ],
            },
            {
                name: 'Artisanal Creamery Cave Accreditation Audit',
                desc: 'Standardized three-step inspection template for raw-milk aging caves applying for ICF mutual certification.',
                type: 'DELIVERABLE',
                items: [
                    { name: 'Pre-Audit Documentation & Microbiological Log Review', seq: 1, days: 4 },
                    { name: 'On-Site Cave Temperature, Humidity & Rind Sampling', seq: 2, days: 10 },
                    { name: 'Accreditation Committee Approval & Certificate Issuance', seq: 3, days: 15 },
                ],
            },
        ];
        for (const tpl of TEMPLATES) {
            const tObj = await upsert('MJ_BizApps_Tasks: Task Templates', `Name = '${q(tpl.name)}'`, (e) => {
                e.Name = tpl.name;
                e.Description = tpl.desc;
                e.TypeID = typeId(tpl.type);
                e.IsActive = true;
            });
            for (const item of tpl.items) {
                await upsert('MJ_BizApps_Tasks: Task Template Items', `TemplateID = '${tObj.ID}' AND Name = '${q(item.name)}'`, (e) => {
                    e.TemplateID = tObj.ID;
                    e.Name = item.name;
                    e.Sequence = item.seq;
                    e.OffsetDays = item.days;
                    e.TaskTypeID = typeId('ACTION_ITEM');
                });
            }
        }
        console.log(`  ✔ Templates: ${TEMPLATES.length} reusable ICF workflow templates seeded`);

        // 6. Meetings, Recurring Series & Structured Agendas (/app/meetings)
        const series = await upsert('MJ_BizApps_Tasks: Meeting Series', `Name = 'ICF Executive Standards Weekly Cadence'`, (s) => {
            s.Name = 'ICF Executive Standards Weekly Cadence';
            s.Description = 'Weekly cross-chapter sync reviewing ICF-STD-202 compliance, raw-milk microbiology, and Championship milestones.';
            s.TypeID = mTypeId('Team');
            s.OrganizerPersonID = clairePersonId;
            s.RecurrenceRule = 'FREQ=WEEKLY;BYDAY=TU';
            s.TimeZone = 'Europe/Zurich';
            s.FirstStartsAt = daysFromNow(-14, 14);
            s.DurationMinutes = 60;
            s.LocationType = 'Virtual';
            s.Location = 'ICF Global Video Bridge';
            s.Visibility = 'Standard';
            s.Status = 'Active';
            s.CreatedByPersonID = clairePersonId;
        }, claireUser);

        const MEETINGS = [
            {
                name: 'ICF Q4 Executive Board & Standards Review',
                desc: 'Quarterly federation review covering ICF-STD-202 adoption, Alpine cave accreditation grants, and Championship cold-chain readiness.',
                type: 'Review',
                status: 'Scheduled',
                start: daysFromNow(1, 14),
                durationMin: 90,
                seriesId: series.ID,
                attendees: ['claire', 'bianca', 'marco', 'haruto', 'astrid'],
                agenda: [
                    { seq: 1, name: 'ICF-STD-202 Net-Weight & Moisture-Loss Adoption Update', type: 'Report', presenter: 'bianca', min: 20, status: 'Planned' },
                    { seq: 2, name: '2026 World Cheese Championship Cold-Chain & Judge Calibration', type: 'Presentation', presenter: 'haruto', min: 25, status: 'Planned' },
                    { seq: 3, name: 'Decision: Gruyère Cooperative €48k Lab Accreditation Grant', type: 'Decision', presenter: 'claire', min: 20, status: 'Planned' },
                    { seq: 4, name: 'EU Veterinary Certificate Bottleneck Action Review', type: 'Action review', presenter: 'marco', min: 15, status: 'Planned' },
                ],
            },
            {
                name: '2026 World Cheese Championship — Judges Calibration Sync',
                desc: 'Operational alignment with regional guild chairs on blind-tasting flight assignments and scoring consistency.',
                type: 'Team',
                status: 'Scheduled',
                start: daysFromNow(3, 15),
                durationMin: 60,
                seriesId: null,
                attendees: ['claire', 'haruto', 'astrid', 'lucas'],
                agenda: [
                    { seq: 1, name: 'Review 240 Blind-Tasting Judge Panel Roster', type: 'Discussion', presenter: 'haruto', min: 25, status: 'Planned' },
                    { seq: 2, name: 'Confirm Bilingual Calibration Rubric Distribution', type: 'Information', presenter: 'astrid', min: 15, status: 'Planned' },
                ],
            },
            {
                name: 'Alpine & Nordic Raw-Milk Microbiology Working Session',
                desc: 'Technical review of ISO-17025 lab datasets supporting the mutual cave accreditation referendum.',
                type: 'Review',
                status: 'Completed',
                start: daysFromNow(-4, 13),
                durationMin: 60,
                seriesId: series.ID,
                attendees: ['claire', 'bianca', 'marco'],
                agenda: [
                    { seq: 1, name: 'Bern & Milan 60-Day Raw-Milk Aging Statistical Findings', type: 'Report', presenter: 'bianca', min: 30, status: 'Done', outcome: 'Validated 99.4% concordance across Bern, Milan, and Tokyo ISO-17025 labs.' },
                    { seq: 2, name: 'Approve Referendum Summary Brief for Federation Vote', type: 'Decision', presenter: 'claire', min: 20, status: 'Done', outcome: 'Unanimously cleared for secret referendum distribution.' },
                ],
            },
        ];

        for (const m of MEETINGS) {
            const end = new Date(m.start.getTime() + m.durationMin * 60_000);
            const existingM = await findRows('MJ_BizApps_Tasks: Meetings', `Name = '${q(m.name)}'`, ['ID', 'Status']);
            const alreadyCompleted = existingM[0]?.Status === 'Completed';
            const mObj = await upsert('MJ_BizApps_Tasks: Meetings', `Name = '${q(m.name)}'`, (e, exists) => {
                e.Name = m.name;
                e.Description = m.desc;
                e.TypeID = mTypeId(m.type);
                if (m.seriesId) {
                    e.SeriesID = m.seriesId;
                    e.OccurrenceStartsAt = m.start;
                }
                if (!exists) {
                    e.Status = 'Scheduled';
                }
                e.StartsAt = m.start;
                e.EndsAt = end;
                e.TimeZone = 'Europe/Zurich';
                e.LocationType = 'Virtual';
                e.Location = 'ICF Global Video Bridge';
                e.OrganizerPersonID = clairePersonId;
                e.Visibility = m.name.includes('Microbiology') ? 'Private' : 'Standard';
                if (!exists) e.CreatedByPersonID = clairePersonId;
            }, claireUser);

            if (!alreadyCompleted) {
                for (const aKey of m.attendees) {
                    const p = personByKey.get(aKey);
                    await upsert('MJ_BizApps_Tasks: Meeting Attendees', `MeetingID = '${mObj.ID}' AND PersonID = '${p.personId}'`, (att) => {
                        att.MeetingID = mObj.ID;
                        att.PersonID = p.personId;
                        att.UserID = p.userId;
                        att.Email = p.email;
                        att.DisplayName = p.name;
                        att.Role = aKey === 'claire' ? 'Organizer' : 'Required';
                        att.ResponseStatus = 'Accepted';
                        att.AttendanceStatus = m.status === 'Completed' ? 'Present' : 'Unknown';
                    }, claireUser);
                }

                for (const ag of m.agenda) {
                    await upsert('MJ_BizApps_Tasks: Meeting Agenda Items', `MeetingID = '${mObj.ID}' AND Sequence = ${ag.seq}`, (ai) => {
                        ai.MeetingID = mObj.ID;
                        ai.Sequence = ag.seq;
                        ai.Name = ag.name;
                        ai.TypeID = aTypeId(ag.type);
                        ai.PresenterPersonID = personByKey.get(ag.presenter).personId;
                        ai.DurationMinutes = ag.min;
                        ai.Status = ag.status;
                        if (ag.outcome) ai.Outcome = ag.outcome;
                    }, claireUser);
                }

                if (m.status === 'Completed' && mObj.Status !== 'Completed') {
                    mObj.Status = 'Completed';
                    const okDone = await mObj.Save();
                    if (!okDone) throw new Error(`Complete meeting failed: ${mObj.LatestResult?.CompleteMessage}`);
                }
            }
        }
        console.log(`  ✔ Meetings & Agendas: 1 recurring series, ${MEETINGS.length} ICF meetings with attendees & agenda items`);

        // 7. Weekly Work Report (must start as Draft, then transition to Submitted; immutable once Submitted)
        const existingWr = await findRows('MJ_BizApps_Tasks: Work Reports', `PersonID = '${clairePersonId}' AND Title = 'ICF Managing Director Weekly Work Report'`, ['ID', 'Status']);
        if (existingWr.length === 0) {
            const periodStart = daysFromNow(-6, 0);
            const periodEnd = daysFromNow(0, 23);
            const wr = await provider.GetEntityObject('MJ_BizApps_Tasks: Work Reports', claireUser);
            wr.NewRecord();
            wr.PersonID = clairePersonId;
            wr.PeriodStart = periodStart;
            wr.PeriodEnd = periodEnd;
            wr.Title = 'ICF Managing Director Weekly Work Report';
            wr.Body = '## Highlights\n- Advanced 2026 World Cheese Championship judge calibration to 80% completion.\n- Cleared Bern & Tokyo ISO-17025 lab audit budget approval.\n\n## Blockers\n- Escalated EU veterinary certificate batch renewals for Alpine raw-milk entries.';
            wr.Status = 'Draft';
            if (!(await wr.Save())) throw new Error(`Save Work Report Draft failed: ${wr.LatestResult?.CompleteMessage}`);
            wr.Status = 'Submitted';
            if (!(await wr.Save())) throw new Error(`Submit Work Report failed: ${wr.LatestResult?.CompleteMessage}`);
        }
        console.log('  ✔ Work Reports: 1 weekly executive report seeded');

        console.log('\nPASS — More Cheese (ICF) BizApps Tasks & Meetings dataset seeded idempotently.\n');
    } finally {
        await pool.close();
    }
}

main().catch((err) => {
    console.error('[seed:showcase] FAILED:', err);
    process.exit(1);
});
