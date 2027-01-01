/**
 * Deterministic integration checks for suggest-first Chief of Staff email/chat task proposals:
 * `Propose Tasks From Message`, `Accept Task Proposals`, `MessageTaskProposalRequestHandler`
 * (native 1-click approval card save wiring + re-entry suppression), `TypedActionPolicyGuard`,
 * and generic CoS skill guardrail / metadata governance.
 *
 * Self-cleaning: every ephemeral task, agent request batch, policy, and action log created inside
 * CMP1–CMP4 is purged in `finally`, leaving `TSK-00` Task World untouched.
 */
import '@mj-biz-apps/tasks-actions';
import {
    CompositeKey,
    UserInfo,
    type IMetadataProvider,
} from '@memberjunction/core';
import type {
    MJAIAgentRequestEntity,
    MJAIAgentUserPolicyEntity,
    MJUserEntity,
    MJUserRoleEntity,
} from '@memberjunction/core-entities';
import { ActionEngineServer } from '@memberjunction/actions';
import { ActionParam, ActionResult, RunActionParams } from '@memberjunction/actions-base';
import { AgentUserPolicyEngine } from '@memberjunction/ai-core-plus';
import { EscapeSQLString, IsValidUUID, UUIDsEqual } from '@memberjunction/global';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration/registry';
import {
    MESSAGE_TASK_PROPOSAL_BATCH_KIND,
    parseMessageProposalResolutionResponse,
    parseMessageTaskProposalBatch,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsCommonPersonEntity } from '@mj-biz-apps/common-entities';
import {
    ACTION_ENTITY,
    ACTION_EXECUTION_LOG_ENTITY,
    ACTION_PARAM_ENTITY,
    AI_AGENT_ENTITY,
    AI_AGENT_REQUEST_ENTITY,
    AI_AGENT_SKILL_ENTITY,
    AI_AGENT_USER_POLICY_ENTITY,
    AI_SKILL_ACTION_ENTITY,
    AI_SKILL_ENTITY,
    PERSON_ENTITY,
    ROLE_ENTITY,
    TASK_ACTIVITY_ENTITY,
    TASK_ASSIGNMENT_ENTITY,
    TASK_CHECK_IN_ENTITY,
    TASK_COMMENT_ENTITY,
    TASK_DEPENDENCY_ENTITY,
    TASK_ENTITY,
    TASK_LINK_ENTITY,
    TASK_TAG_LINK_ENTITY,
    USER_ENTITY,
    USER_ROLE_ENTITY,
} from '../entity-names.js';
import { FindId, FindRows, Quote, RequireSave } from '../wire.js';
import { ACME_ORG_NAME, GetOrLoadWorld } from '../world/load-world.js';

const COS_AGENT_NAME = 'Chief of Staff';
const COS_TASKS_SKILL_NAME = 'Chief of Staff Tasks & To-dos';
const COS_MEETINGS_SKILL_NAME = 'Chief of Staff Meetings & Transcripts';

const FORBIDDEN_RAW_ACTIONS: ReadonlySet<string> = new Set([
    'execute ad-hoc sql',
    'get records',
    'create record',
    'update record',
    'delete record',
]);

const EXPECTED_PROPOSE_PARAMS: readonly string[] = [
    'SourceChannel',
    'MessageText',
    'ProposedTasks',
    'SourceMessageID',
    'ClientRequestKey',
    'AutoCreateTasks',
];

const EXPECTED_ACCEPT_PARAMS: readonly string[] = [
    'ProposalBatchID',
    'Decision',
    'ProposalIDs',
    'DismissProposalIDs',
    'DismissRemaining',
    'LinkExistingMatches',
    'Overrides',
    'ResponseData',
];

function inputParam(name: string, value: string | number | boolean): ActionParam {
    return { Name: name, Value: value, Type: 'Input' };
}

function readOutParam(result: ActionResult, params: ActionParam[], name: string): string | number | boolean | null {
    const needle = name.toLowerCase();
    const fromResult = result.Params?.find((p) => p.Name.toLowerCase() === needle);
    if (fromResult && fromResult.Value !== undefined) {
        return fromResult.Value as string | number | boolean | null;
    }
    const fromInput = params.find((p) => p.Name.toLowerCase() === needle);
    return (fromInput?.Value as string | number | boolean | null | undefined) ?? null;
}

async function runTypedAction(
    ctx: IntegrationCheckContext,
    actionName: string,
    user: UserInfo,
    params: ActionParam[],
    createdLogIds: string[],
    actionContext?: Record<string, string>,
): Promise<ActionResult> {
    await ActionEngineServer.Instance.Config(false, ctx.User);
    const action = ActionEngineServer.Instance.Actions.find(
        (a) => a.Name === actionName && a.Status === 'Active',
    );
    Assert(!!action, `Active MJ: Action '${actionName}' must exist in metadata`);

    const run = new RunActionParams();
    run.Action = action!;
    run.ContextUser = user;
    run.Params = params;
    run.Filters = [];
    if (actionContext) {
        run.Context = actionContext;
    }

    const result = await ActionEngineServer.Instance.RunAction(run);
    if (result.LogEntry?.ID) {
        createdLogIds.push(result.LogEntry.ID);
    }
    return result;
}

async function ensureUIUserForPerson(
    ctx: IntegrationCheckContext,
    person: { ID: string; Email: string; FirstName: string; LastName: string },
): Promise<UserInfo> {
    const provider = ctx.Provider as IMetadataProvider;
    const peopleEntity = provider.EntityByName(PERSON_ENTITY);
    Assert(!!peopleEntity, `${PERSON_ENTITY} entity metadata missing`);
    const uiRoleId = await FindId(ctx, ROLE_ENTITY, `Name = 'UI'`);
    Assert(!!uiRoleId, 'UI role missing from MJ: Roles');

    const existingUserId = await FindId(ctx, USER_ENTITY, `LOWER(Email) = LOWER('${Quote(person.Email)}')`);
    const userEntity = await ctx.Provider.GetEntityObject<MJUserEntity>(USER_ENTITY, ctx.User);
    if (existingUserId) {
        await userEntity.Load(existingUserId);
    } else {
        userEntity.NewRecord();
        userEntity.Type = 'User';
    }
    userEntity.Name = `${person.FirstName} ${person.LastName}`;
    userEntity.FirstName = person.FirstName;
    userEntity.LastName = person.LastName;
    userEntity.Email = person.Email;
    userEntity.IsActive = true;
    userEntity.LinkedEntityID = peopleEntity!.ID;
    userEntity.LinkedEntityRecordID = person.ID;
    await RequireSave(userEntity, `UI user for ${person.Email}`);

    // Mirror Person.LinkedUserID so PrincipalGroupMember / vwUserEffectivePrincipals projects
    // Person-scoped RecordAccessGrants for Tasks: Visible Tasks RLS.
    const personEntity = await ctx.Provider.GetEntityObject<mjBizAppsCommonPersonEntity>(PERSON_ENTITY, ctx.User);
    if ((await personEntity.Load(person.ID)) && !UUIDsEqual(personEntity.LinkedUserID, userEntity.ID)) {
        personEntity.LinkedUserID = userEntity.ID;
        await RequireSave(personEntity, `link Person.LinkedUserID for ${person.Email}`);
    }

    const existingRoleLink = await FindId(
        ctx,
        USER_ROLE_ENTITY,
        `UserID = '${Quote(userEntity.ID)}' AND RoleID = '${Quote(uiRoleId!)}'`,
    );
    if (!existingRoleLink) {
        const userRole = await ctx.Provider.GetEntityObject<MJUserRoleEntity>(USER_ROLE_ENTITY, ctx.User);
        userRole.NewRecord();
        userRole.UserID = userEntity.ID;
        userRole.RoleID = uiRoleId!;
        await RequireSave(userRole, `UI role grant for ${person.Email}`);
    }

    return new UserInfo(provider, {
        ID: userEntity.ID,
        Name: userEntity.Name,
        FirstName: userEntity.FirstName,
        LastName: userEntity.LastName,
        Email: userEntity.Email,
        Type: 'User',
        IsActive: true,
        LinkedEntityID: peopleEntity!.ID,
        LinkedEntityRecordID: person.ID,
        UserRoles: [{ UserID: userEntity.ID, RoleID: uiRoleId!, Role: 'UI' }],
    });
}

async function deleteEntityById(
    ctx: IntegrationCheckContext,
    entityName: string,
    id: string,
): Promise<void> {
    if (!IsValidUUID(id)) return;
    try {
        const rec = await ctx.Provider.GetEntityObject(entityName, ctx.User);
        if (await rec.InnerLoad(CompositeKey.FromID(id))) {
            await rec.Delete();
        }
    } catch {
        // Best-effort cleanup in finally blocks
    }
}

async function deleteTaskCascade(ctx: IntegrationCheckContext, taskID: string): Promise<void> {
    if (!IsValidUUID(taskID)) return;
    const escaped = EscapeSQLString(taskID);
    const childQueries: Array<{ entity: string; filter: string }> = [
        { entity: TASK_DEPENDENCY_ENTITY, filter: `TaskID = '${escaped}' OR DependsOnTaskID = '${escaped}'` },
        { entity: TASK_ASSIGNMENT_ENTITY, filter: `TaskID = '${escaped}'` },
        { entity: TASK_COMMENT_ENTITY, filter: `TaskID = '${escaped}'` },
        { entity: TASK_CHECK_IN_ENTITY, filter: `TaskID = '${escaped}'` },
        { entity: TASK_LINK_ENTITY, filter: `TaskID = '${escaped}'` },
        { entity: TASK_TAG_LINK_ENTITY, filter: `TaskID = '${escaped}'` },
        { entity: TASK_ACTIVITY_ENTITY, filter: `TaskID = '${escaped}'` },
    ];

    for (const q of childQueries) {
        try {
            const rows = await FindRows<{ ID: string }>(ctx, q.entity, q.filter, ['ID']);
            for (const row of rows) {
                await deleteEntityById(ctx, q.entity, row.ID);
            }
        } catch {
            // Continue cascading other children
        }
    }
    await deleteEntityById(ctx, TASK_ENTITY, taskID);
}

async function cleanupActionLogs(ctx: IntegrationCheckContext, logIds: readonly string[]): Promise<void> {
    for (const id of logIds) {
        await deleteEntityById(ctx, ACTION_EXECUTION_LOG_ENTITY, id);
    }
}

async function cleanupStagedTasksByStamp(
    ctx: IntegrationCheckContext,
    stamp: number,
    createdTaskIds: string[],
): Promise<void> {
    try {
        const extraTasks = await FindRows<{ ID: string }>(
            ctx,
            TASK_ENTITY,
            `Name LIKE '%${EscapeSQLString(String(stamp))}%'`,
            ['ID'],
        );
        for (const t of extraTasks) {
            if (!createdTaskIds.some((id) => UUIDsEqual(id, t.ID))) {
                createdTaskIds.push(t.ID);
            }
        }
    } catch {
        // Best-effort cleanup
    }
    for (const id of createdTaskIds) {
        await deleteTaskCascade(ctx, id);
    }
}

interface ParsedProposalBatchResult {
    Status: string;
    ProposalBatchID: string | null;
    IdempotentHit: boolean;
    SourceChannel: string;
    AutoCreateTasks: boolean;
    AutoCreatedTaskIDs: string[];
    ProposedNewTasks: Array<{ ProposalID: string; Title: string }>;
    MatchedExistingTasks: Array<{ ProposalID: string; MatchedTask: { TaskID: string; Name: string } }>;
    Proposals: Array<{ id: string; title: string; status: string }>;
}

interface ParsedResponseForm {
    variant?: string;
    approval?: { approveLabel?: string; rejectLabel?: string; agentRequestId?: string };
    questions?: Array<{ id?: string; type?: { type?: string; options?: Array<{ value?: string }> } }>;
}

interface ParsedAcceptResponseData {
    AcceptedTasks?: Array<{ ProposalID: string; TaskID: string }>;
    DismissedProposalIDs?: string[];
    RemainingPendingCount?: number;
}

function extractProcessedProposalOutcome(
    responseData: string | null | undefined,
    response: string | null | undefined,
): ParsedAcceptResponseData | null {
    const fromResponse = parseMessageProposalResolutionResponse(response);
    if (fromResponse) {
        return {
            AcceptedTasks: fromResponse.AcceptedTasks,
            DismissedProposalIDs: fromResponse.DismissedProposalIDs,
            RemainingPendingCount: fromResponse.RemainingPendingCount,
        };
    }
    if (!responseData || !responseData.trim()) return null;
    try {
        const parsed = JSON.parse(responseData) as ParsedAcceptResponseData;
        if (Array.isArray(parsed.AcceptedTasks) && Array.isArray(parsed.DismissedProposalIDs)) {
            return parsed;
        }
        return null;
    } catch {
        return null;
    }
}

async function waitForProcessedRequestRow(
    ctx: IntegrationCheckContext,
    requestId: string,
): Promise<{ Status: string; Response: string | null; ResponseData: string | null; Comments: string | null } | null> {
    const deadline = Date.now() + 5000;
    while (Date.now() < deadline) {
        const [row] = await FindRows<{
            Status: string;
            Response: string | null;
            ResponseData: string | null;
            Comments: string | null;
        }>(
            ctx,
            AI_AGENT_REQUEST_ENTITY,
            `ID = '${EscapeSQLString(requestId)}'`,
            ['Status', 'Response', 'ResponseData', 'Comments'],
        );
        const outcome = row ? extractProcessedProposalOutcome(row.ResponseData, row.Response) : null;
        if (row && outcome && (outcome.RemainingPendingCount ?? 0) === 0) {
            return row;
        }
        await new Promise((resolve) => setTimeout(resolve, 100));
    }
    return null;
}

const checks: NamedCheck[] = [
    // =========================================================================
    // CMP1: Suggest-First Propose Tasks From Message + 30-Day Dedup + Idempotency + AutoCreate Gate
    // =========================================================================
    {
        Id: 'task-cos-message-proposals.CMP1',
        Name: 'CMP1 — Propose Tasks From Message stages email proposals suggest-first with 30-day dedup, native ResponseForm, ClientRequestKey idempotency, and AutoCreateTasks policy gate',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const world = await GetOrLoadWorld(ctx);
            const sarahPerson = world.People['sarah.connor@task-world.test'];
            const acmeOrg = world.Organizations[ACME_ORG_NAME];
            Assert(!!sarahPerson && !!acmeOrg, 'TSK-00 Sarah and Acme organization must exist');

            const sarahUser = await ensureUIUserForPerson(ctx, sarahPerson);
            const createdTaskIds: string[] = [];
            const createdRequestIds: string[] = [];
            const logIds: string[] = [];
            const stamp = Date.now();
            const existingTitle = `CMP1 Finalize Acme Security Questionnaire ${stamp}`;
            const novelTitle = `CMP1 Send Q4 Executive Renewal Brief ${stamp}`;
            const dismissTitle = `CMP1 Archive Old Vendor Draft ${stamp}`;
            const requestKey = `cmp1-email-key-${stamp}`;

            try {
                // Seed an existing open task so 30-day similarity dedup matches it
                const createExistingParams = [
                    inputParam('Name', existingTitle),
                    inputParam('Priority', 'High'),
                    inputParam('OrganizationName', ACME_ORG_NAME),
                ];
                const existingRes = await runTypedAction(ctx, 'Create Task', sarahUser, createExistingParams, logIds);
                Assert(existingRes.Success, `CMP1 existing task setup failed: ${existingRes.Message}`);
                const existingTaskId = String(readOutParam(existingRes, createExistingParams, 'TaskID') ?? '');
                Assert(IsValidUUID(existingTaskId), 'CMP1 existing TaskID valid');
                createdTaskIds.push(existingTaskId);

                // 1. Stage proposals from an Email message (default AutoCreateTasks = false)
                const proposedTasksPayload = JSON.stringify([
                    {
                        id: 'dup-1',
                        title: existingTitle,
                        priority: 'High',
                    },
                    {
                        id: 'novel-1',
                        title: novelTitle,
                        description: 'Prepared from customer email follow-up.',
                        priority: 'High',
                        organizationName: ACME_ORG_NAME,
                        dueAt: new Date(Date.now() + 2 * 24 * 60 * 60 * 1000).toISOString(),
                    },
                    {
                        id: 'dismiss-1',
                        title: dismissTitle,
                        priority: 'Low',
                    },
                ]);
                const proposeParams = [
                    inputParam('SourceChannel', 'Email'),
                    inputParam('SourceSender', 'vp-procurement@acme.example.com'),
                    inputParam('SourceSubject', `Q4 Renewal Action Items ${stamp}`),
                    inputParam('SourceMessageID', `msg-cmp1-${stamp}`),
                    inputParam('ClientRequestKey', requestKey),
                    inputParam('ProposedTasks', proposedTasksPayload),
                ];
                const proposeRes = await runTypedAction(ctx, 'Propose Tasks From Message', sarahUser, proposeParams, logIds);
                Assert(proposeRes.Success, `Propose Tasks From Message failed: ${proposeRes.Message}`);

                const batchId = String(readOutParam(proposeRes, proposeParams, 'ProposalBatchID') ?? '');
                Assert(IsValidUUID(batchId), `Expected valid ProposalBatchID UUID, got '${batchId}'`);
                createdRequestIds.push(batchId);
                AssertEqual(readOutParam(proposeRes, proposeParams, 'Status'), 'STAGED', 'Staging status is STAGED');
                AssertEqual(readOutParam(proposeRes, proposeParams, 'IdempotentHit'), false, 'First call is not an idempotent hit');

                const parsedResult = JSON.parse(
                    String(readOutParam(proposeRes, proposeParams, 'Result') ?? '{}'),
                ) as ParsedProposalBatchResult;
                AssertEqual(parsedResult.AutoCreateTasks, false, 'AutoCreateTasks defaults to false');
                AssertEqual(parsedResult.AutoCreatedTaskIDs.length, 0, 'Suggest-first creates 0 tasks automatically');
                Assert(
                    parsedResult.MatchedExistingTasks.some((m) => UUIDsEqual(m.MatchedTask.TaskID, existingTaskId)),
                    '30-day similarity dedup matched existing task instead of proposing a duplicate',
                );
                Assert(
                    parsedResult.ProposedNewTasks.some((p) => p.ProposalID === 'novel-1'),
                    'Novel proposal surfaced in ProposedNewTasks',
                );

                // Verify native 1-click AgentResponseForm structure
                const formRaw = String(readOutParam(proposeRes, proposeParams, 'ResponseForm') ?? '');
                Assert(formRaw.length > 0, 'ResponseForm JSON emitted');
                const form = JSON.parse(formRaw) as ParsedResponseForm;
                AssertEqual(form.variant, 'approval', 'ResponseForm uses approval variant');
                Assert(!!form.approval, 'ResponseForm includes native 1-click approval metadata');
                Assert(
                    UUIDsEqual(form.approval?.agentRequestId, batchId),
                    'ResponseForm approval.agentRequestId stamped to ProposalBatchID',
                );
                Assert((form.questions?.length ?? 0) >= 1, 'ResponseForm contains selectable proposal question');

                // Verify persisted MJ: AI Agent Requests record
                const [reqRow] = await FindRows<{
                    ID: string;
                    Status: string;
                    RequestForUserID: string;
                    Comments: string | null;
                }>(
                    ctx,
                    AI_AGENT_REQUEST_ENTITY,
                    `ID = '${EscapeSQLString(batchId)}'`,
                    ['ID', 'Status', 'RequestForUserID', 'Comments'],
                );
                Assert(!!reqRow, 'MJ: AI Agent Requests row persisted');
                AssertEqual(reqRow.Status, 'Requested', 'Staged batch status is Requested');
                Assert(UUIDsEqual(reqRow.RequestForUserID, sarahUser.ID), 'Batch RequestForUserID matches Sarah');
                const storedBatch = parseMessageTaskProposalBatch(reqRow.Comments);
                Assert(!!storedBatch && storedBatch.kind === MESSAGE_TASK_PROPOSAL_BATCH_KIND, 'Stored batch envelope valid');
                AssertEqual(storedBatch!.proposals.length, 3, 'All 3 proposals stored in batch');

                // Verify suggest-first created zero tasks with novelTitle
                const silentTasks = await FindRows<{ ID: string }>(
                    ctx,
                    TASK_ENTITY,
                    `Name = '${EscapeSQLString(novelTitle)}'`,
                    ['ID'],
                );
                AssertEqual(silentTasks.length, 0, 'Suggest-first staging must not create tasks silently');

                // 2. Idempotent replay with identical ClientRequestKey returns same ProposalBatchID
                const replayParams = [
                    inputParam('SourceChannel', 'Email'),
                    inputParam('ClientRequestKey', requestKey),
                    inputParam('ProposedTasks', proposedTasksPayload),
                ];
                const replayRes = await runTypedAction(ctx, 'Propose Tasks From Message', sarahUser, replayParams, logIds);
                Assert(replayRes.Success, `Idempotent Propose Tasks From Message replay failed: ${replayRes.Message}`);
                Assert(
                    UUIDsEqual(String(readOutParam(replayRes, replayParams, 'ProposalBatchID') ?? ''), batchId),
                    'Idempotent replay reused original ProposalBatchID',
                );
                AssertEqual(readOutParam(replayRes, replayParams, 'IdempotentHit'), true, 'Replay flagged IdempotentHit = true');

                // 3. AutoCreateTasks = true without explicit Agent User Policy opt-in is refused with APPROVAL_REQUIRED
                const autoParams = [
                    inputParam('SourceChannel', 'Chat'),
                    inputParam('ClientRequestKey', `cmp1-autocreate-blocked-${stamp}`),
                    inputParam('AutoCreateTasks', true),
                    inputParam('ProposedTasks', JSON.stringify([{ id: 'auto-1', title: `CMP1 Auto Blocked ${stamp}` }])),
                ];
                const autoRes = await runTypedAction(ctx, 'Propose Tasks From Message', sarahUser, autoParams, logIds);
                Assert(!autoRes.Success, 'AutoCreateTasks = true must be blocked without explicit policy opt-in');
                AssertEqual(
                    autoRes.Result?.ResultCode,
                    'APPROVAL_REQUIRED',
                    'AutoCreateTasks refusal returns APPROVAL_REQUIRED',
                );
            } finally {
                for (const rid of createdRequestIds) {
                    await deleteEntityById(ctx, AI_AGENT_REQUEST_ENTITY, rid);
                }
                await cleanupStagedTasksByStamp(ctx, stamp, createdTaskIds);
                await cleanupActionLogs(ctx, logIds);
            }
        },
    },

    // =========================================================================
    // CMP2: Conversational Accept Task Proposals (Ownership Guard, Partial Approve + Overrides + Link + Dismiss + Replay)
    // =========================================================================
    {
        Id: 'task-cos-message-proposals.CMP2',
        Name: 'CMP2 — Accept Task Proposals enforces ownership, approves with overrides, links matched existing task, dismisses remaining, and is idempotent on replay',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const world = await GetOrLoadWorld(ctx);
            const sarahPerson = world.People['sarah.connor@task-world.test'];
            const marcusPerson = world.People['marcus.vance@task-world.test'];
            const acmeOrg = world.Organizations[ACME_ORG_NAME];
            Assert(!!sarahPerson && !!marcusPerson && !!acmeOrg, 'TSK-00 Sarah, Marcus, and Acme must exist');

            const sarahUser = await ensureUIUserForPerson(ctx, sarahPerson);
            const marcusUser = await ensureUIUserForPerson(ctx, marcusPerson);
            const createdTaskIds: string[] = [];
            const createdRequestIds: string[] = [];
            const logIds: string[] = [];
            const stamp = Date.now();
            const existingTitle = `CMP2 Renew Support Contract ${stamp}`;
            const approveTitle = `CMP2 Draft Pricing Matrix ${stamp}`;
            const overriddenTitle = `CMP2 Finalize Pricing Matrix Override ${stamp}`;
            const dismissTitle = `CMP2 Skip Optional Notes ${stamp}`;

            try {
                // Seed existing task to link
                const createExistingParams = [
                    inputParam('Name', existingTitle),
                    inputParam('Priority', 'Medium'),
                    inputParam('OrganizationName', ACME_ORG_NAME),
                ];
                const existingRes = await runTypedAction(ctx, 'Create Task', sarahUser, createExistingParams, logIds);
                Assert(existingRes.Success, `CMP2 setup task creation failed: ${existingRes.Message}`);
                const existingTaskId = String(readOutParam(existingRes, createExistingParams, 'TaskID') ?? '');
                Assert(IsValidUUID(existingTaskId), 'CMP2 setup TaskID valid');
                createdTaskIds.push(existingTaskId);

                // Stage Slack proposal batch with 3 proposals (1 duplicate, 1 to approve with override, 1 to dismiss)
                const proposeParams = [
                    inputParam('SourceChannel', 'Slack'),
                    inputParam('SourceSender', 'alex.chen'),
                    inputParam('SourceSubject', '#deal-desk'),
                    inputParam('ClientRequestKey', `cmp2-slack-${stamp}`),
                    inputParam(
                        'ProposedTasks',
                        JSON.stringify([
                            { id: 'link-1', title: existingTitle, priority: 'Medium' },
                            { id: 'approve-1', title: approveTitle, priority: 'Medium', organizationName: ACME_ORG_NAME },
                            { id: 'drop-1', title: dismissTitle, priority: 'Low' },
                        ]),
                    ),
                ];
                const proposeRes = await runTypedAction(ctx, 'Propose Tasks From Message', sarahUser, proposeParams, logIds);
                Assert(proposeRes.Success, `CMP2 Propose Tasks From Message failed: ${proposeRes.Message}`);
                const batchId = String(readOutParam(proposeRes, proposeParams, 'ProposalBatchID') ?? '');
                Assert(IsValidUUID(batchId), 'CMP2 ProposalBatchID valid');
                createdRequestIds.push(batchId);

                // 1. Cross-user ownership guard: Marcus cannot accept or dismiss Sarah's proposal batch
                const marcusAcceptParams = [
                    inputParam('ProposalBatchID', batchId),
                    inputParam('ProposalIDs', 'approve-1'),
                ];
                const marcusAcceptRes = await runTypedAction(ctx, 'Accept Task Proposals', marcusUser, marcusAcceptParams, logIds);
                Assert(!marcusAcceptRes.Success, 'Non-owner UI user Marcus must be denied Accept Task Proposals');
                const marcusCode = marcusAcceptRes.Result?.ResultCode ?? '';
                Assert(
                    marcusCode === 'PERMISSION_DENIED' || marcusCode === 'NOT_FOUND',
                    `Cross-user Accept Task Proposals must return PERMISSION_DENIED or NOT_FOUND (RLS-hidden), got '${marcusCode}'`,
                );

                // 2. Sarah accepts approve-1 with Overrides, links link-1 to existingTaskId, and dismisses remaining (drop-1)
                const acceptParams = [
                    inputParam('ProposalBatchID', batchId),
                    inputParam('ProposalIDs', 'approve-1'),
                    inputParam(
                        'LinkExistingMatches',
                        JSON.stringify([{ ProposalID: 'link-1', ExistingTaskID: existingTaskId }]),
                    ),
                    inputParam('DismissRemaining', true),
                    inputParam(
                        'Overrides',
                        JSON.stringify({
                            'approve-1': {
                                title: overriddenTitle,
                                priority: 'Critical',
                            },
                        }),
                    ),
                ];
                const acceptRes = await runTypedAction(ctx, 'Accept Task Proposals', sarahUser, acceptParams, logIds);
                Assert(acceptRes.Success, `CMP2 Accept Task Proposals failed: ${acceptRes.Message}`);

                const acceptedTasks = JSON.parse(
                    String(readOutParam(acceptRes, acceptParams, 'AcceptedTasks') ?? '[]'),
                ) as Array<{ ProposalID: string; TaskID: string; Title: string; IdempotentHit: boolean }>;
                const linkedTasks = JSON.parse(
                    String(readOutParam(acceptRes, acceptParams, 'LinkedTasks') ?? '[]'),
                ) as Array<{ ProposalID: string; ExistingTaskID: string }>;
                const dismissedIds = JSON.parse(
                    String(readOutParam(acceptRes, acceptParams, 'DismissedProposalIDs') ?? '[]'),
                ) as string[];

                AssertEqual(acceptedTasks.length, 1, 'Exactly 1 new task created');
                AssertEqual(acceptedTasks[0].ProposalID, 'approve-1', 'Accepted proposal is approve-1');
                AssertEqual(acceptedTasks[0].Title, overriddenTitle, 'Override title applied to created task');
                AssertEqual(acceptedTasks[0].IdempotentHit, false, 'First accept is not an idempotent hit');
                const createdTaskId = acceptedTasks[0].TaskID;
                Assert(IsValidUUID(createdTaskId), 'Created task ID is valid UUID');
                createdTaskIds.push(createdTaskId);

                AssertEqual(linkedTasks.length, 1, 'Exactly 1 existing task linked');
                Assert(UUIDsEqual(linkedTasks[0].ExistingTaskID, existingTaskId), 'Linked existing task ID matches');
                Assert(dismissedIds.includes('drop-1'), 'Remaining drop-1 proposal dismissed');
                AssertEqual(readOutParam(acceptRes, acceptParams, 'RemainingPendingCount'), 0, '0 proposals remain pending');
                AssertEqual(readOutParam(acceptRes, acceptParams, 'BatchStatus'), 'Approved', 'Batch status transitioned to Approved');

                // Verify created task persisted in DB with overridden title/priority and Acme org
                const [taskRow] = await FindRows<{
                    ID: string;
                    Name: string;
                    Priority: string;
                    OrganizationID: string | null;
                }>(
                    ctx,
                    TASK_ENTITY,
                    `ID = '${EscapeSQLString(createdTaskId)}'`,
                    ['ID', 'Name', 'Priority', 'OrganizationID'],
                );
                Assert(!!taskRow, 'Accepted task row persisted in DB');
                AssertEqual(taskRow.Name, overriddenTitle, 'Persisted task Name matches override');
                AssertEqual(taskRow.Priority, 'Critical', 'Persisted task Priority matches override');
                Assert(UUIDsEqual(taskRow.OrganizationID, acmeOrg.ID), 'Persisted task OrganizationID matches Acme');

                // 3. Idempotent replay on the same ProposalBatchID creates 0 duplicate tasks
                const replayAcceptParams = [
                    inputParam('ProposalBatchID', batchId),
                    inputParam('ProposalIDs', 'approve-1'),
                ];
                const replayAcceptRes = await runTypedAction(ctx, 'Accept Task Proposals', sarahUser, replayAcceptParams, logIds);
                Assert(replayAcceptRes.Success, `CMP2 Accept Task Proposals idempotent replay failed: ${replayAcceptRes.Message}`);
                const replayAccepted = JSON.parse(
                    String(readOutParam(replayAcceptRes, replayAcceptParams, 'AcceptedTasks') ?? '[]'),
                ) as Array<{ ProposalID: string; TaskID: string; IdempotentHit: boolean }>;
                AssertEqual(replayAccepted.length, 1, 'Replay returns the already-accepted task');
                Assert(UUIDsEqual(replayAccepted[0].TaskID, createdTaskId), 'Replay reused exact TaskID without duplicating');
                AssertEqual(replayAccepted[0].IdempotentHit, true, 'Replay flagged IdempotentHit = true');
            } finally {
                for (const rid of createdRequestIds) {
                    await deleteEntityById(ctx, AI_AGENT_REQUEST_ENTITY, rid);
                }
                await cleanupStagedTasksByStamp(ctx, stamp, createdTaskIds);
                await cleanupActionLogs(ctx, logIds);
            }
        },
    },

    // =========================================================================
    // CMP3: Native 1-Click Approval Card Resolution via MessageTaskProposalRequestHandler
    // =========================================================================
    {
        Id: 'task-cos-message-proposals.CMP3',
        Name: 'CMP3 — Native 1-click Approve/Dismiss save triggers MessageTaskProposalRequestHandler post-commit, creates selected tasks, dismisses unselected/rejected, and suppresses re-entry',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const world = await GetOrLoadWorld(ctx);
            const sarahPerson = world.People['sarah.connor@task-world.test'];
            Assert(!!sarahPerson, 'TSK-00 Sarah must exist');

            const sarahUser = await ensureUIUserForPerson(ctx, sarahPerson);
            const createdTaskIds: string[] = [];
            const createdRequestIds: string[] = [];
            const logIds: string[] = [];
            const stamp = Date.now();
            const approveCardTitle = `CMP3 OneClick Approved Task ${stamp}`;
            const unselectedCardTitle = `CMP3 OneClick Unselected Task ${stamp}`;
            const rejectedCardTitle = `CMP3 OneClick Rejected Task ${stamp}`;

            // Guarded dynamic import so GraphQL client runs never eagerly register server entity subclasses
            const serverMod =
                process.env.MJ_IT_LOAD_ENTITIES_SERVER === '1'
                    ? await import('@mj-biz-apps/tasks-server')
                    : null;

            try {
                // Sub-flow A: 1-Click Approve with partial selection on Teams batch
                const stageApproveParams = [
                    inputParam('SourceChannel', 'Teams'),
                    inputParam('SourceSender', 'Alex Chen'),
                    inputParam('SourceSubject', 'Weekly Ops Sync'),
                    inputParam('ClientRequestKey', `cmp3-approve-${stamp}`),
                    inputParam(
                        'ProposedTasks',
                        JSON.stringify([
                            { id: 'card-p1', title: approveCardTitle, priority: 'High' },
                            { id: 'card-p2', title: unselectedCardTitle, priority: 'Low' },
                        ]),
                    ),
                ];
                const stageApproveRes = await runTypedAction(
                    ctx,
                    'Propose Tasks From Message',
                    sarahUser,
                    stageApproveParams,
                    logIds,
                );
                Assert(stageApproveRes.Success, `CMP3 stage approve batch failed: ${stageApproveRes.Message}`);
                const approveBatchId = String(readOutParam(stageApproveRes, stageApproveParams, 'ProposalBatchID') ?? '');
                Assert(IsValidUUID(approveBatchId), 'CMP3 approve batch ID valid');
                createdRequestIds.push(approveBatchId);

                // Simulate MJ's native 1-click approval card save on MJ: AI Agent Requests
                const approveReq = await ctx.Provider.GetEntityObject<MJAIAgentRequestEntity>(
                    AI_AGENT_REQUEST_ENTITY,
                    sarahUser,
                );
                Assert(await approveReq.Load(approveBatchId), 'Loaded approve proposal batch as Sarah');
                approveReq.Status = 'Approved';
                approveReq.ResponseSource = 'Dashboard';
                approveReq.ResponseData = JSON.stringify({ selectedProposalIds: ['card-p1'] });
                await RequireSave(approveReq, 'CMP3 1-click Approve save');

                // Wait for the live BaseEntityEvent listener (InitMessageTaskProposalRequestHandler) to resolve post-commit
                let resolvedApproveRow = await waitForProcessedRequestRow(ctx, approveBatchId);
                if (!resolvedApproveRow && serverMod) {
                    const reloadedForDirect = await ctx.Provider.GetEntityObject<MJAIAgentRequestEntity>(
                        AI_AGENT_REQUEST_ENTITY,
                        sarahUser,
                    );
                    Assert(await reloadedForDirect.Load(approveBatchId), 'Reloaded approve batch for direct handler invocation');
                    await serverMod.HandleMessageTaskProposalRequestSave(reloadedForDirect, ctx.Provider as IMetadataProvider);
                    resolvedApproveRow = await waitForProcessedRequestRow(ctx, approveBatchId);
                }
                Assert(!!resolvedApproveRow, 'MessageTaskProposalRequestHandler must resolve 1-click Approved batch');

                const approveSummary = extractProcessedProposalOutcome(
                    resolvedApproveRow!.ResponseData,
                    resolvedApproveRow!.Response,
                )!;
                Assert(!!approveSummary, '1-click Approve outcome summary persisted');
                AssertEqual(approveSummary.AcceptedTasks?.length ?? 0, 1, '1-click Approve created exactly 1 selected task');
                AssertEqual(approveSummary.AcceptedTasks?.[0]?.ProposalID, 'card-p1', 'Selected proposal card-p1 created');
                Assert(
                    (approveSummary.DismissedProposalIDs ?? []).includes('card-p2'),
                    'Unselected proposal card-p2 automatically dismissed',
                );
                const oneClickTaskId = approveSummary.AcceptedTasks![0].TaskID;
                Assert(IsValidUUID(oneClickTaskId), '1-click created TaskID is valid UUID');
                createdTaskIds.push(oneClickTaskId);

                const [createdTaskRow] = await FindRows<{ ID: string; Name: string }>(
                    ctx,
                    TASK_ENTITY,
                    `ID = '${EscapeSQLString(oneClickTaskId)}'`,
                    ['ID', 'Name'],
                );
                Assert(!!createdTaskRow && createdTaskRow.Name === approveCardTitle, '1-click approved task persisted in DB');

                const unselectedRows = await FindRows<{ ID: string }>(
                    ctx,
                    TASK_ENTITY,
                    `Name = '${EscapeSQLString(unselectedCardTitle)}'`,
                    ['ID'],
                );
                AssertEqual(unselectedRows.length, 0, 'Unselected proposal must NOT create a task');

                // Re-entry suppression: invoking HandleMessageTaskProposalRequestSave again on processed batch returns false
                if (serverMod) {
                    const alreadyProcessedReq = await ctx.Provider.GetEntityObject<MJAIAgentRequestEntity>(
                        AI_AGENT_REQUEST_ENTITY,
                        sarahUser,
                    );
                    Assert(await alreadyProcessedReq.Load(approveBatchId), 'Reloaded processed batch for re-entry check');
                    const reentered = await serverMod.HandleMessageTaskProposalRequestSave(
                        alreadyProcessedReq,
                        ctx.Provider as IMetadataProvider,
                    );
                    AssertEqual(reentered, false, 'HandleMessageTaskProposalRequestSave suppresses re-entry on already-processed batch');
                }

                // Sub-flow B: 1-Click Reject / Dismiss on Email batch
                const stageRejectParams = [
                    inputParam('SourceChannel', 'Email'),
                    inputParam('SourceSender', 'ops@vendor.example.com'),
                    inputParam('SourceSubject', 'FYI Newsletter'),
                    inputParam('ClientRequestKey', `cmp3-reject-${stamp}`),
                    inputParam(
                        'ProposedTasks',
                        JSON.stringify([{ id: 'reject-p1', title: rejectedCardTitle, priority: 'Low' }]),
                    ),
                ];
                const stageRejectRes = await runTypedAction(
                    ctx,
                    'Propose Tasks From Message',
                    sarahUser,
                    stageRejectParams,
                    logIds,
                );
                Assert(stageRejectRes.Success, `CMP3 stage reject batch failed: ${stageRejectRes.Message}`);
                const rejectBatchId = String(readOutParam(stageRejectRes, stageRejectParams, 'ProposalBatchID') ?? '');
                Assert(IsValidUUID(rejectBatchId), 'CMP3 reject batch ID valid');
                createdRequestIds.push(rejectBatchId);

                const rejectReq = await ctx.Provider.GetEntityObject<MJAIAgentRequestEntity>(
                    AI_AGENT_REQUEST_ENTITY,
                    sarahUser,
                );
                Assert(await rejectReq.Load(rejectBatchId), 'Loaded reject proposal batch as Sarah');
                rejectReq.Status = 'Rejected';
                rejectReq.ResponseSource = 'Dashboard';
                await RequireSave(rejectReq, 'CMP3 1-click Reject save');

                let resolvedRejectRow = await waitForProcessedRequestRow(ctx, rejectBatchId);
                if (!resolvedRejectRow && serverMod) {
                    const reloadedReject = await ctx.Provider.GetEntityObject<MJAIAgentRequestEntity>(
                        AI_AGENT_REQUEST_ENTITY,
                        sarahUser,
                    );
                    Assert(await reloadedReject.Load(rejectBatchId), 'Reloaded reject batch for direct handler invocation');
                    await serverMod.HandleMessageTaskProposalRequestSave(reloadedReject, ctx.Provider as IMetadataProvider);
                    resolvedRejectRow = await waitForProcessedRequestRow(ctx, rejectBatchId);
                }
                Assert(!!resolvedRejectRow, 'MessageTaskProposalRequestHandler must resolve 1-click Rejected batch');
                AssertEqual(resolvedRejectRow!.Status, 'Rejected', 'Rejected batch retains Status = Rejected');

                const rejectSummary = extractProcessedProposalOutcome(
                    resolvedRejectRow!.ResponseData,
                    resolvedRejectRow!.Response,
                )!;
                Assert(!!rejectSummary, '1-click Reject outcome summary persisted');
                AssertEqual(rejectSummary.AcceptedTasks?.length ?? 0, 0, '1-click Reject created 0 tasks');
                Assert(
                    (rejectSummary.DismissedProposalIDs ?? []).includes('reject-p1'),
                    '1-click Reject dismissed reject-p1',
                );

                const rejectedTasks = await FindRows<{ ID: string }>(
                    ctx,
                    TASK_ENTITY,
                    `Name = '${EscapeSQLString(rejectedCardTitle)}'`,
                    ['ID'],
                );
                AssertEqual(rejectedTasks.length, 0, '1-click Reject must create 0 tasks in DB');
            } finally {
                for (const rid of createdRequestIds) {
                    await deleteEntityById(ctx, AI_AGENT_REQUEST_ENTITY, rid);
                }
                await cleanupStagedTasksByStamp(ctx, stamp, createdTaskIds);
                await cleanupActionLogs(ctx, logIds);
            }
        },
    },

    // =========================================================================
    // CMP4: TypedActionPolicyGuard Enforcement on ProposeTasksFromMessage & AcceptTaskProposals
    // =========================================================================
    {
        Id: 'task-cos-message-proposals.CMP4',
        Name: 'CMP4 — TypedActionPolicyGuard blocks ReadOnly on Propose Tasks From Message & Accept Task Proposals while UserCeiling permits them',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const world = await GetOrLoadWorld(ctx);
            const sarahPerson = world.People['sarah.connor@task-world.test'];
            Assert(!!sarahPerson, 'TSK-00 Sarah must exist');

            const sarahUser = await ensureUIUserForPerson(ctx, sarahPerson);
            const cosAgentId = await FindId(ctx, AI_AGENT_ENTITY, `Name = '${Quote(COS_AGENT_NAME)}'`);
            Assert(!!cosAgentId, `Agent '${COS_AGENT_NAME}' must exist in metadata`);

            const createdTaskIds: string[] = [];
            const createdRequestIds: string[] = [];
            const logIds: string[] = [];
            const stamp = Date.now();
            let policyCreatedByTest = false;
            let savedPolicyId: string | null = null;
            let priorMode: MJAIAgentUserPolicyEntity['DefaultDataAccessMode'] | null = null;
            let priorDestructive: boolean | null = null;
            let priorStatus: MJAIAgentUserPolicyEntity['Status'] | null = null;

            const engine = AgentUserPolicyEngine.Instance;

            try {
                // Stage one proposal batch outside agent policy so Accept Task Proposals can be tested under ReadOnly
                const setupParams = [
                    inputParam('SourceChannel', 'Email'),
                    inputParam('ClientRequestKey', `cmp4-setup-${stamp}`),
                    inputParam('ProposedTasks', JSON.stringify([{ id: 'pol-1', title: `CMP4 Policy Probe ${stamp}` }])),
                ];
                const setupRes = await runTypedAction(ctx, 'Propose Tasks From Message', sarahUser, setupParams, logIds);
                Assert(setupRes.Success, `CMP4 setup staging failed: ${setupRes.Message}`);
                const setupBatchId = String(readOutParam(setupRes, setupParams, 'ProposalBatchID') ?? '');
                Assert(IsValidUUID(setupBatchId), 'CMP4 setup ProposalBatchID valid');
                createdRequestIds.push(setupBatchId);

                // Find or create Sarah's CoS policy row
                const existingPolicyId = await FindId(
                    ctx,
                    AI_AGENT_USER_POLICY_ENTITY,
                    `AgentID = '${Quote(cosAgentId!)}' AND UserID = '${Quote(sarahUser.ID)}'`,
                );
                const policy = await ctx.Provider.GetEntityObject<MJAIAgentUserPolicyEntity>(
                    AI_AGENT_USER_POLICY_ENTITY,
                    ctx.User,
                );
                if (existingPolicyId) {
                    await policy.Load(existingPolicyId);
                    priorMode = policy.DefaultDataAccessMode;
                    priorDestructive = policy.RequireApprovalForDestructiveActions;
                    priorStatus = policy.Status;
                    savedPolicyId = policy.ID;
                } else {
                    policy.NewRecord();
                    policy.AgentID = cosAgentId!;
                    policy.UserID = sarahUser.ID;
                    policyCreatedByTest = true;
                }

                const applyPolicy = async (
                    mode: MJAIAgentUserPolicyEntity['DefaultDataAccessMode'],
                    requireDestructiveApproval: boolean,
                ): Promise<void> => {
                    policy.Status = 'Active';
                    policy.DefaultDataAccessMode = mode;
                    policy.RequireApprovalForDestructiveActions = requireDestructiveApproval;
                    await RequireSave(policy, `CMP4 policy (${mode})`);
                    savedPolicyId = policy.ID;
                    engine.ClearCache(cosAgentId!, sarahUser.ID);
                    engine.ClearCache(cosAgentId!, sarahUser.ID, ctx.Provider);
                    engine.SetCachedPolicy(policy);
                    engine.SetCachedPolicy(policy, ctx.Provider);
                };

                // Phase A: ReadOnly denies both Propose Tasks From Message and Accept Task Proposals
                await applyPolicy('ReadOnly', true);
                await engine.RunWithExecutingAgentContext(cosAgentId!, async () => {
                    const proposeBlocked = await runTypedAction(
                        ctx,
                        'Propose Tasks From Message',
                        sarahUser,
                        [
                            inputParam('SourceChannel', 'Email'),
                            inputParam('ClientRequestKey', `cmp4-ro-${stamp}`),
                            inputParam('ProposedTasks', JSON.stringify([{ id: 'ro-1', title: `CMP4 ReadOnly Blocked ${stamp}` }])),
                        ],
                        logIds,
                        { AgentID: cosAgentId! },
                    );
                    Assert(!proposeBlocked.Success, 'Propose Tasks From Message blocked under ReadOnly');
                    AssertEqual(proposeBlocked.Result?.ResultCode, 'POLICY_DENIED', 'Propose Tasks From Message returns POLICY_DENIED');

                    const acceptBlocked = await runTypedAction(
                        ctx,
                        'Accept Task Proposals',
                        sarahUser,
                        [
                            inputParam('ProposalBatchID', setupBatchId),
                            inputParam('ProposalIDs', 'pol-1'),
                        ],
                        logIds,
                        { AgentID: cosAgentId! },
                    );
                    Assert(!acceptBlocked.Success, 'Accept Task Proposals blocked under ReadOnly');
                    AssertEqual(acceptBlocked.Result?.ResultCode, 'POLICY_DENIED', 'Accept Task Proposals returns POLICY_DENIED');
                });

                // Phase B: UserCeiling permits both Propose Tasks From Message and Accept Task Proposals
                await applyPolicy('UserCeiling', false);
                await engine.RunWithExecutingAgentContext(cosAgentId!, async () => {
                    const proposeAllowedParams = [
                        inputParam('SourceChannel', 'Chat'),
                        inputParam('ClientRequestKey', `cmp4-allowed-${stamp}`),
                        inputParam('ProposedTasks', JSON.stringify([{ id: 'uc-1', title: `CMP4 Allowed Task ${stamp}` }])),
                    ];
                    const proposeAllowed = await runTypedAction(
                        ctx,
                        'Propose Tasks From Message',
                        sarahUser,
                        proposeAllowedParams,
                        logIds,
                        { AgentID: cosAgentId! },
                    );
                    Assert(proposeAllowed.Success, `Propose Tasks From Message allowed under UserCeiling: ${proposeAllowed.Message}`);
                    const allowedBatchId = String(readOutParam(proposeAllowed, proposeAllowedParams, 'ProposalBatchID') ?? '');
                    Assert(IsValidUUID(allowedBatchId), 'UserCeiling staged ProposalBatchID valid');
                    createdRequestIds.push(allowedBatchId);

                    const acceptAllowedParams = [
                        inputParam('ProposalBatchID', allowedBatchId),
                        inputParam('ProposalIDs', 'uc-1'),
                    ];
                    const acceptAllowed = await runTypedAction(
                        ctx,
                        'Accept Task Proposals',
                        sarahUser,
                        acceptAllowedParams,
                        logIds,
                        { AgentID: cosAgentId! },
                    );
                    Assert(acceptAllowed.Success, `Accept Task Proposals allowed under UserCeiling: ${acceptAllowed.Message}`);
                    const accepted = JSON.parse(
                        String(readOutParam(acceptAllowed, acceptAllowedParams, 'AcceptedTasks') ?? '[]'),
                    ) as Array<{ TaskID: string }>;
                    AssertEqual(accepted.length, 1, 'UserCeiling Accept Task Proposals created 1 task');
                    createdTaskIds.push(accepted[0].TaskID);
                });
            } finally {
                engine.ClearCache(cosAgentId!, sarahUser.ID);
                engine.ClearCache(cosAgentId!, sarahUser.ID, ctx.Provider);
                if (policyCreatedByTest && savedPolicyId) {
                    await deleteEntityById(ctx, AI_AGENT_USER_POLICY_ENTITY, savedPolicyId);
                } else if (savedPolicyId && priorMode !== null && priorDestructive !== null && priorStatus !== null) {
                    const restore = await ctx.Provider.GetEntityObject<MJAIAgentUserPolicyEntity>(
                        AI_AGENT_USER_POLICY_ENTITY,
                        ctx.User,
                    );
                    if (await restore.Load(savedPolicyId)) {
                        restore.DefaultDataAccessMode = priorMode;
                        restore.RequireApprovalForDestructiveActions = priorDestructive;
                        restore.Status = priorStatus;
                        await restore.Save();
                    }
                }
                for (const rid of createdRequestIds) {
                    await deleteEntityById(ctx, AI_AGENT_REQUEST_ENTITY, rid);
                }
                await cleanupStagedTasksByStamp(ctx, stamp, createdTaskIds);
                await cleanupActionLogs(ctx, logIds);
            }
        },
    },

    // =========================================================================
    // CMP5: Generic Chief of Staff Skill Guardrail & Metadata Integrity
    // =========================================================================
    {
        Id: 'task-cos-message-proposals.CMP5',
        Name: 'CMP5 — Generic CoS skill guardrail: Propose/Accept actions active with full params, bound to CoS Tasks skill, suggest-first guardrail in skill instructions, and 0 raw CRUD tools',
        RequiresMutation: false,
        Fn: async (ctx) => {
            const cosAgentId = await FindId(ctx, AI_AGENT_ENTITY, `Name = '${Quote(COS_AGENT_NAME)}'`);
            Assert(!!cosAgentId, `Agent '${COS_AGENT_NAME}' must exist in metadata`);

            // 1. Both new typed actions exist, are Active, and expose required MJ: Action Params
            const proposalActions = await FindRows<{ ID: string; Name: string; DriverClass: string; Status: string }>(
                ctx,
                ACTION_ENTITY,
                `Name IN ('Propose Tasks From Message', 'Accept Task Proposals')`,
                ['ID', 'Name', 'DriverClass', 'Status'],
            );
            AssertEqual(proposalActions.length, 2, 'Both Propose Tasks From Message and Accept Task Proposals actions must exist');
            const proposeAction = proposalActions.find((a) => a.Name === 'Propose Tasks From Message')!;
            const acceptAction = proposalActions.find((a) => a.Name === 'Accept Task Proposals')!;
            AssertEqual(proposeAction.Status, 'Active', 'Propose Tasks From Message is Active');
            AssertEqual(proposeAction.DriverClass, 'ProposeTasksFromMessageAction', 'ProposeTasksFromMessageAction DriverClass');
            AssertEqual(acceptAction.Status, 'Active', 'Accept Task Proposals is Active');
            AssertEqual(acceptAction.DriverClass, 'AcceptTaskProposalsAction', 'AcceptTaskProposalsAction DriverClass');

            const actionParams = await FindRows<{ ActionID: string; Name: string }>(
                ctx,
                ACTION_PARAM_ENTITY,
                `ActionID IN ('${Quote(proposeAction.ID)}', '${Quote(acceptAction.ID)}')`,
                ['ActionID', 'Name'],
            );
            const proposeParamNames = new Set(
                actionParams
                    .filter((p) => UUIDsEqual(p.ActionID, proposeAction.ID))
                    .map((p) => p.Name.toLowerCase()),
            );
            for (const requiredParam of EXPECTED_PROPOSE_PARAMS) {
                Assert(
                    proposeParamNames.has(requiredParam.toLowerCase()),
                    `Propose Tasks From Message missing MJ: Action Param '${requiredParam}'`,
                );
            }
            const acceptParamNames = new Set(
                actionParams
                    .filter((p) => UUIDsEqual(p.ActionID, acceptAction.ID))
                    .map((p) => p.Name.toLowerCase()),
            );
            for (const requiredParam of EXPECTED_ACCEPT_PARAMS) {
                Assert(
                    acceptParamNames.has(requiredParam.toLowerCase()),
                    `Accept Task Proposals missing MJ: Action Param '${requiredParam}'`,
                );
            }

            // 2. Chief of Staff Tasks & To-dos skill is Active, granted to CoS, binds both actions as Tool/ExposeToModel=true, and has 0 raw CRUD
            const [tasksSkill] = await FindRows<{ ID: string; Name: string; Status: string; Instructions: string | null }>(
                ctx,
                AI_SKILL_ENTITY,
                `Name = '${Quote(COS_TASKS_SKILL_NAME)}'`,
                ['ID', 'Name', 'Status', 'Instructions'],
            );
            Assert(!!tasksSkill && tasksSkill.Status === 'Active', `'${COS_TASKS_SKILL_NAME}' skill must be Active`);

            const skillGrant = await FindRows<{ ID: string }>(
                ctx,
                AI_AGENT_SKILL_ENTITY,
                `AgentID = '${Quote(cosAgentId!)}' AND SkillID = '${Quote(tasksSkill.ID)}' AND Status = 'Active'`,
                ['ID'],
            );
            Assert(skillGrant.length >= 1, `'${COS_TASKS_SKILL_NAME}' must be actively granted to Chief of Staff`);

            const boundSkillActions = await FindRows<{ ActionID: string; Role: string; ExposeToModel: boolean }>(
                ctx,
                AI_SKILL_ACTION_ENTITY,
                `SkillID = '${Quote(tasksSkill.ID)}'`,
                ['ActionID', 'Role', 'ExposeToModel'],
            );
            const proposeLink = boundSkillActions.find((sa) => UUIDsEqual(sa.ActionID, proposeAction.ID));
            const acceptLink = boundSkillActions.find((sa) => UUIDsEqual(sa.ActionID, acceptAction.ID));
            Assert(!!proposeLink, 'Propose Tasks From Message must be bound to Chief of Staff Tasks & To-dos skill');
            AssertEqual(proposeLink!.Role, 'Tool', 'Propose Tasks From Message Role = Tool');
            AssertEqual(proposeLink!.ExposeToModel, true, 'Propose Tasks From Message ExposeToModel = true');
            Assert(!!acceptLink, 'Accept Task Proposals must be bound to Chief of Staff Tasks & To-dos skill');
            AssertEqual(acceptLink!.Role, 'Tool', 'Accept Task Proposals Role = Tool');
            AssertEqual(acceptLink!.ExposeToModel, true, 'Accept Task Proposals ExposeToModel = true');

            // Verify zero forbidden raw SQL / CRUD actions bound to the CoS Tasks skill
            const allBoundActionIds = Array.from(new Set(boundSkillActions.map((sa) => sa.ActionID)));
            const allBoundActions = await FindRows<{ ID: string; Name: string }>(
                ctx,
                ACTION_ENTITY,
                `ID IN (${allBoundActionIds.map((id) => `'${Quote(id)}'`).join(', ')})`,
                ['ID', 'Name'],
            );
            for (const act of allBoundActions) {
                Assert(
                    !FORBIDDEN_RAW_ACTIONS.has(act.Name.trim().toLowerCase()),
                    `Forbidden raw SQL/CRUD action '${act.Name}' must NEVER be bound to '${COS_TASKS_SKILL_NAME}'`,
                );
            }

            // 3. Generic CoS skill guardrail text assertions on Chief of Staff Tasks & To-dos Instructions
            const instructions = tasksSkill.Instructions ?? '';
            Assert(instructions.length > 0, `'${COS_TASKS_SKILL_NAME}' must have non-empty Instructions`);
            Assert(
                instructions.includes('Suggest-First Guardrail'),
                'CoS Tasks skill instructions must include the Suggest-First Guardrail section',
            );
            Assert(
                instructions.includes('Propose Tasks From Message') && instructions.includes('Accept Task Proposals'),
                'CoS Tasks skill instructions must reference Propose Tasks From Message and Accept Task Proposals',
            );
            Assert(
                instructions.includes('AutoCreateTasks') && /false/i.test(instructions),
                'CoS Tasks skill instructions must instruct leaving AutoCreateTasks false by default',
            );
            Assert(
                /never silently add tasks onto teammates/i.test(instructions),
                'CoS Tasks skill instructions must forbid silently adding tasks onto teammates active lists',
            );
            Assert(
                /explicitly instructs direct task creation/i.test(instructions) && /explicitly opted into/i.test(instructions),
                'CoS Tasks skill instructions must document explicit direct-request and opt-in carve-outs',
            );

            // 4. Chief of Staff Meetings & Transcripts cross-references email/chat proposal tools
            const [meetingsSkill] = await FindRows<{ ID: string; Instructions: string | null }>(
                ctx,
                AI_SKILL_ENTITY,
                `Name = '${Quote(COS_MEETINGS_SKILL_NAME)}'`,
                ['ID', 'Instructions'],
            );
            Assert(!!meetingsSkill, `'${COS_MEETINGS_SKILL_NAME}' skill must exist`);
            Assert(
                (meetingsSkill.Instructions ?? '').includes('Propose Tasks From Message'),
                `'${COS_MEETINGS_SKILL_NAME}' skill instructions must cross-reference Propose Tasks From Message`,
            );
        },
    },
];

for (const check of checks) {
    IntegrationCheckRegistry.Instance.Register(check);
}
IntegrationCheckRegistry.Instance.RegisterLifecycle('task-cos-message-proposals', {
    Setup: async () => {},
    Teardown: async () => {},
});
export const TaskCosMessageProposalsChecks: NamedCheck[] = checks;
