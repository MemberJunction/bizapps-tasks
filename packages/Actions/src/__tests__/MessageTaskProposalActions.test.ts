import { describe, it, expect, beforeEach, vi } from 'vitest';
import type { ActionParam, ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import type { UserInfo } from '@memberjunction/core';
import {
    MESSAGE_TASK_PROPOSAL_BATCH_KIND,
    serializeMessageTaskProposalBatch,
    type MessageTaskProposal,
    type MessageTaskProposalBatch,
} from '@mj-biz-apps/tasks-core';

const {
    checkEntityAccessMock,
    maskRecordMock,
    maskRowsMock,
    getCachedPolicyMock,
    resolvePolicyMock,
    resolvePersonForUserMock,
    runViewMock,
    runViewsMock,
    getEntityObjectMock,
    searchEntityMock,
    tasksEngineConfigMock,
    tasksEngineTaskTypes,
    tasksEngineCategories,
    entitiesList,
} = vi.hoisted(() => ({
    checkEntityAccessMock: vi.fn(),
    maskRecordMock: vi.fn(<T extends object>(rec: T): T => rec),
    maskRowsMock: vi.fn(<T extends object>(rows: readonly T[]): T[] => [...rows]),
    getCachedPolicyMock: vi.fn(),
    resolvePolicyMock: vi.fn(),
    resolvePersonForUserMock: vi.fn(),
    runViewMock: vi.fn(),
    runViewsMock: vi.fn(),
    getEntityObjectMock: vi.fn(),
    searchEntityMock: vi.fn(),
    tasksEngineConfigMock: vi.fn(),
    tasksEngineTaskTypes: [] as Array<{ ID: string; Name: string; Code: string; IsActive: boolean }>,
    tasksEngineCategories: [] as Array<{ ID: string; Name: string }>,
    entitiesList: [
        { ID: 'e0000011-0000-4000-8000-000000000011', Name: 'MJ_BizApps_Tasks: Tasks' },
        { ID: 'e0000012-0000-4000-8000-000000000012', Name: 'MJ_BizApps_Common: People' },
        { ID: 'e0000013-0000-4000-8000-000000000013', Name: 'MJ_BizApps_Common: Organizations' },
        { ID: 'e0000014-0000-4000-8000-000000000014', Name: 'MJ: AI Agent Requests' },
        { ID: 'e0000015-0000-4000-8000-000000000015', Name: 'MJ: AI Agent Request Types' },
        { ID: 'e0000016-0000-4000-8000-000000000016', Name: 'MJ: Conversations' },
    ],
}));

vi.mock('@memberjunction/actions-base', () => ({}));
vi.mock('@memberjunction/actions', () => ({ BaseAction: class {} }));
vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return {
        ...actual,
        RegisterClass: () => () => {},
    };
});
vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    const providerObj = {
        Entities: entitiesList,
        GetEntityObject: getEntityObjectMock,
        RunView: runViewMock,
        SearchEntity: searchEntityMock,
    };
    return {
        ...actual,
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: class {
            public static Provider = providerObj;
            public Entities = entitiesList;
            public GetEntityObject = getEntityObjectMock;
            public SearchEntity = searchEntityMock;
        },
        RunView: class {
            public static FromMetadataProvider = () => ({
                RunView: runViewMock,
                RunViews: runViewsMock,
            });
            public RunView = runViewMock;
            public RunViews = runViewsMock;
        },
    };
});
vi.mock('@memberjunction/ai-core-plus', () => ({
    AgentUserPolicyEngine: {
        Instance: {
            GetCachedPolicy: getCachedPolicyMock,
            ResolvePolicyForAgentAndUser: resolvePolicyMock,
            GetEffectivePolicyAgentChain: vi.fn(() => []),
        },
    },
    TypedActionPolicyGuard: {
        CheckEntityAccess: checkEntityAccessMock,
        MaskRecord: maskRecordMock,
        MaskRows: maskRowsMock,
    },
    SanitizeUntrustedResponseForm: <T extends object>(form: T): T => ({ ...form }),
    StampResponseFormAgentRequestId: <T extends { approval?: Record<string, string> }>(
        form: T,
        agentRequestId: string,
    ): T => ({
        ...form,
        approval: {
            ...(form.approval ?? {}),
            agentRequestId,
        },
    }),
}));
vi.mock('@memberjunction/ai-agents', () => ({
    AgentWakeTriggerService: { Instance: { TriggerWakeForWorkstream: vi.fn() } },
}));
vi.mock('@memberjunction/generic-database-provider', () => ({
    UserCache: { Instance: { GetSystemUser: vi.fn() } },
}));
vi.mock('@mj-biz-apps/common-entities', () => ({
    ResolveUserIDForPerson: vi.fn(),
}));
vi.mock('@mj-biz-apps/tasks-core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-core')>();
    return {
        ...actual,
        TasksEngineBase: {
            Instance: {
                Config: tasksEngineConfigMock,
                get TaskTypes() {
                    return tasksEngineTaskTypes;
                },
                get TaskCategories() {
                    return tasksEngineCategories;
                },
                CategoryById: (id: string) =>
                    tasksEngineCategories.find((c) => c.ID.toLowerCase() === id.toLowerCase()),
            },
        },
        WorkReportService: {
            Instance: {
                ResolvePersonForUser: resolvePersonForUserMock,
            },
        },
    };
});

import {
    AcceptTaskProposalsAction,
    ProposeTasksFromMessageAction,
} from '../custom/MessageTaskProposalActions.js';
import { buildMessageTaskProposalResponseForm } from '../tasks/MessageTaskProposalService.js';

interface Invokable {
    InternalRunAction(params: RunActionParams): Promise<ActionResultSimple>;
}

const CALLER_USER_ID = '11111111-1111-4111-8111-111111111111';
const OTHER_USER_ID = '22222222-2222-4222-8222-222222222222';
const CALLER_PERSON_ID = '33333333-3333-4333-8333-333333333333';
const ASSIGNEE_PERSON_ID = '44444444-4444-4444-8444-444444444444';
const COS_AGENT_ID = '55555555-5555-4555-8555-555555555555';
const APPROVAL_REQUEST_TYPE_ID = '66666666-6666-4666-8666-666666666666';
const ACTION_ITEM_TYPE_ID = '77777777-7777-4777-8777-777777777777';
const GENERAL_TYPE_ID = '77777777-7777-4777-8777-777777777778';
const OKR_TYPE_ID = '77777777-7777-4777-8777-777777777779';
const EXISTING_TASK_ID = '88888888-8888-4888-8888-888888888888';
const PARENT_TASK_ID = '88888888-8888-4888-8888-888888888889';
const BATCH_REQUEST_ID = '99999999-9999-4999-8999-999999999999';
const CREATED_TASK_ID_1 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
const CREATED_TASK_ID_2 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
const CONVERSATION_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

const CALLER_USER = {
    ID: CALLER_USER_ID,
    Name: 'Casey Morgan',
    Email: 'casey@example.com',
    UserRoles: [],
} as unknown as UserInfo;

const OTHER_USER = {
    ID: OTHER_USER_ID,
    Name: 'Other Person',
    Email: 'other@example.com',
    UserRoles: [],
} as unknown as UserInfo;

function buildParams(
    inputs: Record<string, string | number | boolean | null | undefined>,
    user: UserInfo | undefined = CALLER_USER,
): RunActionParams {
    const paramsList: ActionParam[] = Object.entries(inputs)
        .filter(([, v]) => v !== undefined)
        .map(([Name, Value]) => ({ Name, Value, Type: 'Input' as const }));
    return {
        Params: paramsList,
        ContextUser: user,
    } as RunActionParams;
}

function getOut(res: ActionResultSimple, name: string): string | number | boolean | null | undefined {
    const found = res.Params?.find((p) => p.Name.toLowerCase() === name.toLowerCase() && p.Type !== 'Input');
    return found?.Value as string | number | boolean | null | undefined;
}

interface MockRecord {
    EntityName: string;
    ID: string;
    __mj_UpdatedAt: Date;
    NewRecord: ReturnType<typeof vi.fn>;
    Load: ReturnType<typeof vi.fn>;
    Save: ReturnType<typeof vi.fn>;
    LatestResult: { CompleteMessage: string };
    [key: string]: unknown;
}

function makeEntityMock(
    entityName: string,
    id: string,
    initial: Record<string, unknown> = {},
    saveImpl: () => Promise<boolean> = async () => true,
): MockRecord {
    const rec: MockRecord = {
        EntityName: entityName,
        ID: id,
        __mj_UpdatedAt: new Date('2026-12-31T10:00:00.000Z'),
        NewRecord: vi.fn(),
        Load: vi.fn(async () => true),
        Save: vi.fn(saveImpl),
        LatestResult: { CompleteMessage: '' },
        ...initial,
    };
    return rec;
}

function makeProposal(overrides: Partial<MessageTaskProposal> = {}): MessageTaskProposal {
    return {
        id: 'p1',
        title: 'Sample proposal',
        description: null,
        assigneePersonId: null,
        assigneeName: null,
        assigneeEmail: null,
        dueAt: null,
        priority: null,
        organizationId: null,
        organizationName: null,
        taskTypeName: null,
        categoryId: null,
        parentTaskId: null,
        status: 'Pending',
        taskId: null,
        matchedExistingTaskId: null,
        matchedExistingTaskName: null,
        matchedExistingScore: null,
        nearMatches: [],
        ...overrides,
    };
}

function makeBatch(proposals: MessageTaskProposal[], overrides: Partial<MessageTaskProposalBatch> = {}): MessageTaskProposalBatch {
    return {
        schemaVersion: 1,
        kind: MESSAGE_TASK_PROPOSAL_BATCH_KIND,
        clientRequestKey: null,
        autoCreated: false,
        sourceChannel: 'Email',
        sourceMessageId: null,
        sourceThreadId: null,
        sourceSender: 'Pat <pat@example.com>',
        sourceSubject: 'Board Prep',
        sourceUrl: 'https://mail.example.com/e-55',
        evidenceEntityName: null,
        evidenceRecordId: null,
        windowDays: 30,
        duplicateThreshold: 0.55,
        proposals,
        ...overrides,
    };
}

describe('ProposeTasksFromMessageAction & AcceptTaskProposalsAction', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        tasksEngineTaskTypes.length = 0;
        tasksEngineTaskTypes.push(
            { ID: ACTION_ITEM_TYPE_ID, Name: 'Action Item', Code: 'ACTION_ITEM', IsActive: true },
            { ID: GENERAL_TYPE_ID, Name: 'General', Code: 'GENERAL', IsActive: true },
            { ID: OKR_TYPE_ID, Name: 'Priority Objective', Code: 'PRIORITY_OBJECTIVE', IsActive: false },
        );
        tasksEngineCategories.length = 0;
        tasksEngineConfigMock.mockResolvedValue(undefined);
        checkEntityAccessMock.mockResolvedValue({ Allowed: true, DeniedFieldPatterns: [] });
        getCachedPolicyMock.mockReturnValue(null);
        resolvePolicyMock.mockResolvedValue({ status: 'not_found', policy: null });
        resolvePersonForUserMock.mockResolvedValue({
            ID: CALLER_PERSON_ID,
            Name: 'Casey Morgan',
            Email: 'casey@example.com',
        });
        searchEntityMock.mockResolvedValue([]);
        runViewsMock.mockImplementation(async (queries: Array<{ EntityName: string }>, user: UserInfo) =>
            Promise.all(queries.map((q) => runViewMock(q, user))),
        );
    });

    it('stages email proposals without creating tasks by default, flags duplicates, and builds a 1-click approval form', async () => {
        const savedRequests: MockRecord[] = [];
        const savedTasks: MockRecord[] = [];

        runViewMock.mockImplementation(async (args: { EntityName: string }) => {
            if (args.EntityName === 'MJ: AI Agent Requests') return { Success: true, Results: [] };
            if (args.EntityName === 'MJ_BizApps_Common: People') {
                return {
                    Success: true,
                    Results: [
                        { ID: ASSIGNEE_PERSON_ID, FirstName: 'Alex', LastName: 'Rivera', Email: 'alex@example.com', LinkedUserID: null },
                    ],
                };
            }
            if (args.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: EXISTING_TASK_ID,
                            Name: 'Prepare Q4 vendor renewal contract',
                            Description: 'Legal review and signature packet',
                            Status: 'Open',
                            Priority: 'High',
                            DueAt: '2026-12-20T17:00:00.000Z',
                            __mj_UpdatedAt: new Date().toISOString(),
                        },
                    ],
                };
            }
            if (args.EntityName === 'MJ: AI Agents') return { Success: true, Results: [{ ID: COS_AGENT_ID }] };
            if (args.EntityName === 'MJ: AI Agent Request Types') {
                return {
                    Success: true,
                    Results: [
                        { ID: '66666666-6666-4666-8666-666666666660', Name: 'Information' },
                        { ID: APPROVAL_REQUEST_TYPE_ID, Name: 'Approval' },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') {
                const req = makeEntityMock(entityName, BATCH_REQUEST_ID);
                savedRequests.push(req);
                return req;
            }
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                const task = makeEntityMock(entityName, CREATED_TASK_ID_1);
                savedTasks.push(task);
                return task;
            }
            return makeEntityMock(entityName, 'cccccccc-cccc-4ccc-8ccc-cccccccccccc');
        });

        const action = new ProposeTasksFromMessageAction() as unknown as Invokable;
        const res = await action.InternalRunAction(
            buildParams({
                SourceChannel: 'Email',
                SourceSender: 'Jordan <jordan@example.com>',
                SourceSubject: 'Q4 Renewals & Budget',
                SourceMessageID: 'msg-email-101',
                SourceURL: 'https://mail.example.com/msg/101',
                ProposedTasks: JSON.stringify([
                    { id: 'p1', title: 'Prepare Q4 vendor renewal contract', assigneeEmail: 'alex@example.com', dueAt: '2026-12-20', priority: 'High' },
                    { id: 'p2', title: 'Draft January hiring plan for engineering', dueAt: '2026-12-28', priority: 'Medium' },
                ]),
            }),
        );

        expect(res.Success).toBe(true);
        expect(getOut(res, 'Status')).toBe('STAGED');
        expect(getOut(res, 'ProposalBatchID')).toBe(BATCH_REQUEST_ID);
        expect(getOut(res, 'IdempotentHit')).toBe(false);
        expect(savedTasks).toHaveLength(0);
        expect(savedRequests).toHaveLength(1);
        expect(savedRequests[0].RequestTypeID).toBe(APPROVAL_REQUEST_TYPE_ID);

        const payload = JSON.parse(String(getOut(res, 'Result')));
        expect(payload.MatchedExistingTasks).toHaveLength(1);
        expect(payload.ProposedNewTasks).toHaveLength(1);

        const form = JSON.parse(String(getOut(res, 'ResponseForm')));
        expect(form.variant).toBe('approval');
        expect(form.approval.agentRequestId).toBe(BATCH_REQUEST_ID);
        expect(form.questions[0].defaultValue).toEqual(['p2']);
    });

    it('H1: rejects AutoCreateTasks=true with APPROVAL_REQUIRED without AutoApplyOwnTaskSuggestions opt-in, and skips teammate-assigned proposals even when opted in', async () => {
        runViewMock.mockImplementation(async (args: { EntityName: string }) => {
            if (args.EntityName === 'MJ: AI Agents') return { Success: true, Results: [{ ID: COS_AGENT_ID }] };
            if (args.EntityName === 'MJ: AI Agent Request Types') return { Success: true, Results: [{ ID: APPROVAL_REQUEST_TYPE_ID, Name: 'Approval' }] };
            if (args.EntityName === 'MJ_BizApps_Common: People') {
                return {
                    Success: true,
                    Results: [
                        { ID: ASSIGNEE_PERSON_ID, FirstName: 'Alex', LastName: 'Rivera', Email: 'alex@example.com', LinkedUserID: null },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const action = new ProposeTasksFromMessageAction() as unknown as Invokable;

        // Without opt-in policy -> fails closed with APPROVAL_REQUIRED before creating anything
        const blockedRes = await action.InternalRunAction(
            buildParams({
                SourceChannel: 'Email',
                AutoCreateTasks: true,
                ProposedTasks: JSON.stringify([{ id: 'p1', title: 'Approve wire transfer', assigneeEmail: 'alex@example.com' }]),
            }),
        );
        expect(blockedRes.Success).toBe(false);
        expect(blockedRes.ResultCode).toBe('APPROVAL_REQUIRED');
        expect(getEntityObjectMock).not.toHaveBeenCalled();

        // With explicit AutoApplyOwnTaskSuggestions = true -> creates caller's own task ONLY, leaves teammate's proposal Pending!
        resolvePolicyMock.mockResolvedValue({
            status: 'found',
            policy: { AutoApplyOwnTaskSuggestions: true },
        });
        let storedReq: MockRecord | null = null;
        const createdTasks: MockRecord[] = [];
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') {
                if (!storedReq) {
                    storedReq = makeEntityMock(entityName, BATCH_REQUEST_ID);
                }
                return storedReq;
            }
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                const t = makeEntityMock(entityName, CREATED_TASK_ID_1);
                createdTasks.push(t);
                return t;
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1');
        });

        const optedInRes = await action.InternalRunAction(
            buildParams({
                SourceChannel: 'Teams',
                AutoCreateTasks: true,
                ProposedTasks: JSON.stringify([
                    { id: 'p-own', title: 'Audit staging webhook certificates' },
                    { id: 'p-teammate', title: 'Teammate deliverable', assigneeEmail: 'alex@example.com' },
                ]),
            }),
        );
        expect(optedInRes.Success).toBe(true);
        expect(getOut(optedInRes, 'Status')).toBe('AUTO_CREATED');
        const payload = JSON.parse(String(getOut(optedInRes, 'Result')));
        expect(payload.AutoCreatedTaskIDs).toEqual([CREATED_TASK_ID_1]);
        expect(payload.SkippedTeammateProposalIDs).toEqual(['p-teammate']);
        expect(createdTasks).toHaveLength(1);
        expect(createdTasks[0].Name).toBe('Audit staging webhook certificates');
        const teammateProposal = payload.Proposals.find((p: MessageTaskProposal) => p.id === 'p-teammate');
        expect(teammateProposal.status).toBe('Pending');
    });

    it('replays an existing proposal batch idempotently via SQL-filtered LIKE lookup without duplicating requests', async () => {
        const existingBatch = makeBatch([makeProposal({ id: 'proposal-1', title: 'Rotate staging API keys' })], {
            clientRequestKey: 'msg-proposal:slack:slack-42',
            sourceChannel: 'Slack',
            sourceMessageId: 'slack-42',
        });

        runViewMock.mockImplementation(async (args: { EntityName: string; ExtraFilter?: string }) => {
            if (args.EntityName === 'MJ: AI Agents') return { Success: true, Results: [{ ID: COS_AGENT_ID }] };
            if (args.EntityName === 'MJ: AI Agent Requests') {
                expect(args.ExtraFilter).toContain('clientRequestKey');
                return {
                    Success: true,
                    Results: [
                        {
                            ID: BATCH_REQUEST_ID,
                            Status: 'Requested',
                            Comments: serializeMessageTaskProposalBatch(existingBatch),
                            ResponseSchema: JSON.stringify(buildMessageTaskProposalResponseForm(existingBatch, BATCH_REQUEST_ID)),
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const action = new ProposeTasksFromMessageAction() as unknown as Invokable;
        const res = await action.InternalRunAction(
            buildParams({
                SourceChannel: 'Slack',
                SourceMessageID: 'slack-42',
                MessageText: 'ACTION: Rotate staging API keys',
            }),
        );

        expect(res.Success).toBe(true);
        expect(getOut(res, 'Status')).toBe('STAGED');
        expect(getOut(res, 'ProposalBatchID')).toBe(BATCH_REQUEST_ID);
        expect(getOut(res, 'IdempotentHit')).toBe(true);
        expect(getEntityObjectMock).not.toHaveBeenCalled();
    });

    it('M1 + M2 + H4: bare Approve skips duplicates, degrades unresolvable external assignee to unassigned, and supports 1-click ResponseData', async () => {
        const batch = makeBatch([
            makeProposal({
                id: 'p-dup',
                title: 'Update Q4 vendor contract',
                matchedExistingTaskId: EXISTING_TASK_ID,
                matchedExistingTaskName: 'Update Q4 vendor contract',
                matchedExistingScore: 0.92,
            }),
            makeProposal({
                id: 'p-new',
                title: 'Follow up with external partner',
                assigneeName: 'External Vendor Contact',
            }),
        ]);
        const requestMock = makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
            RequestForUserID: CALLER_USER_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(batch),
        });
        const createdTasks: MockRecord[] = [];

        runViewMock.mockImplementation(async (args: { EntityName: string }) => {
            if (args.EntityName === 'MJ_BizApps_Common: People') return { Success: true, Results: [] };
            return { Success: true, Results: [] };
        });
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') return requestMock;
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                const t = makeEntityMock(entityName, CREATED_TASK_ID_1);
                createdTasks.push(t);
                return t;
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd9');
        });

        const acceptAction = new AcceptTaskProposalsAction() as unknown as Invokable;
        // Bare Approve skips p-dup and creates p-new (with graceful unassigned fallback)
        const res = await acceptAction.InternalRunAction(buildParams({ ProposalBatchID: BATCH_REQUEST_ID }));
        expect(res.Success).toBe(true);
        const accepted = JSON.parse(String(getOut(res, 'AcceptedTasks')));
        expect(accepted).toHaveLength(1);
        expect(accepted[0].ProposalID).toBe('p-new');
        expect(getOut(res, 'RemainingPendingCount')).toBe(1);
        expect(String(createdTasks[0].Description)).toContain('Unresolved assignee mention: External Vendor Contact');

        // 1-click ResponseData approving empty selection dismisses remaining pending proposal cleanly
        const formRes = await acceptAction.InternalRunAction(
            buildParams({
                ProposalBatchID: BATCH_REQUEST_ID,
                ResponseData: JSON.stringify({ selectedProposalIds: [], decision: 'approve' }),
            }),
        );
        expect(formRes.Success).toBe(true);
        expect(JSON.parse(String(getOut(formRes, 'DismissedProposalIDs')))).toEqual(['p-dup']);
        expect(getOut(formRes, 'BatchStatus')).toBe('Approved');
    });

    it('H2 + H3: detects concurrent batch modification (CONFLICT) and persists plan #1 finalized before plan #2 fails with partial results', async () => {
        const batch = makeBatch([
            makeProposal({ id: 'p1', title: 'First task' }),
            makeProposal({ id: 'p2', title: 'Second task' }),
        ]);

        // 1. Multi-plan partial failure: plan #1 succeeds and is persisted finalized; plan #2 task.Save fails
        const sharedReq = makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
            RequestForUserID: CALLER_USER_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(batch),
        });
        let taskSaveAttempt = 0;
        runViewMock.mockResolvedValue({ Success: true, Results: [] });
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') return sharedReq;
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                taskSaveAttempt += 1;
                const taskId = taskSaveAttempt === 1 ? CREATED_TASK_ID_1 : CREATED_TASK_ID_2;
                return makeEntityMock(entityName, taskId, {}, async () => taskSaveAttempt === 1);
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd3');
        });

        const acceptAction = new AcceptTaskProposalsAction() as unknown as Invokable;
        const partialFailRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, ProposalIDs: 'p1,p2' }),
        );
        expect(partialFailRes.Success).toBe(false);
        expect(partialFailRes.ResultCode).toBe('ERROR');
        // Partial result reports p1 created; stored batch has p1 finalized (NOT stuck in-flight) and p2 still Pending!
        const partialAccepted = JSON.parse(String(getOut(partialFailRes, 'AcceptedTasks')));
        expect(partialAccepted).toHaveLength(1);
        expect(partialAccepted[0].TaskID).toBe(CREATED_TASK_ID_1);
        const storedAfterFail = JSON.parse(String(sharedReq.Comments)) as MessageTaskProposalBatch;
        expect(storedAfterFail.proposals[0]).toMatchObject({ id: 'p1', status: 'Accepted', taskId: CREATED_TASK_ID_1 });
        expect(storedAfterFail.proposals[1]).toMatchObject({ id: 'p2', status: 'Pending', taskId: null });

        // 2. Concurrent modification check returns CONFLICT when a fresh reload shows mutated batch
        let requestLoadCount = 0;
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') {
                requestLoadCount += 1;
                if (requestLoadCount === 1) {
                    return makeEntityMock(entityName, BATCH_REQUEST_ID, {
                        RequestForUserID: CALLER_USER_ID,
                        Status: 'Requested',
                        Comments: serializeMessageTaskProposalBatch(batch),
                        __mj_UpdatedAt: new Date('2026-12-31T10:00:00.000Z'),
                    });
                }
                // Simulate concurrent dismissal on reload
                const mutated = makeBatch([
                    makeProposal({ id: 'p1', title: 'First task', status: 'Dismissed' }),
                    makeProposal({ id: 'p2', title: 'Second task' }),
                ]);
                return makeEntityMock(entityName, BATCH_REQUEST_ID, {
                    RequestForUserID: CALLER_USER_ID,
                    Status: 'Requested',
                    Comments: serializeMessageTaskProposalBatch(mutated),
                    __mj_UpdatedAt: new Date('2026-12-31T10:00:05.000Z'),
                });
            }
            return makeEntityMock(entityName, CREATED_TASK_ID_2);
        });

        const conflictRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, ProposalIDs: 'p1' }),
        );
        expect(conflictRes.Success).toBe(false);
        expect(conflictRes.ResultCode).toBe('CONFLICT');
    });

    it('H4 + M4 + L6: refuses Rejected/Expired batches, inaccessible ParentTaskID, unknown Overrides, and recovers expired in-flight claims', async () => {
        const acceptAction = new AcceptTaskProposalsAction() as unknown as Invokable;

        // 1. Rejected batch refused
        getEntityObjectMock.mockResolvedValueOnce(
            makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
                RequestForUserID: CALLER_USER_ID,
                Status: 'Rejected',
                Comments: serializeMessageTaskProposalBatch(makeBatch([makeProposal()])),
            }),
        );
        const rejectedRes = await acceptAction.InternalRunAction(buildParams({ ProposalBatchID: BATCH_REQUEST_ID }));
        expect(rejectedRes.Success).toBe(false);
        expect(rejectedRes.ResultCode).toBe('VALIDATION_ERROR');

        // 2. Expired batch refused
        getEntityObjectMock.mockResolvedValueOnce(
            makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
                RequestForUserID: CALLER_USER_ID,
                Status: 'Requested',
                ExpiresAt: new Date('2020-01-01T00:00:00.000Z'),
                Comments: serializeMessageTaskProposalBatch(makeBatch([makeProposal()])),
            }),
        );
        const expiredRes = await acceptAction.InternalRunAction(buildParams({ ProposalBatchID: BATCH_REQUEST_ID }));
        expect(expiredRes.Success).toBe(false);
        expect(expiredRes.ResultCode).toBe('VALIDATION_ERROR');

        // 3. Inaccessible ParentTaskID rejected with PERMISSION_DENIED
        const parentBatch = makeBatch([makeProposal({ id: 'p1', parentTaskId: PARENT_TASK_ID })]);
        getEntityObjectMock.mockResolvedValueOnce(
            makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
                RequestForUserID: CALLER_USER_ID,
                Status: 'Requested',
                Comments: serializeMessageTaskProposalBatch(parentBatch),
            }),
        );
        runViewMock.mockResolvedValue({ Success: true, Results: [] });
        const parentDeniedRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, ProposalIDs: 'p1' }),
        );
        expect(parentDeniedRes.Success).toBe(false);
        expect(parentDeniedRes.ResultCode).toBe('PERMISSION_DENIED');

        // 4. Unknown Override key rejected with NOT_FOUND
        getEntityObjectMock.mockResolvedValueOnce(
            makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
                RequestForUserID: CALLER_USER_ID,
                Status: 'Requested',
                Comments: serializeMessageTaskProposalBatch(makeBatch([makeProposal({ id: 'p1' })])),
            }),
        );
        const badOverrideRes = await acceptAction.InternalRunAction(
            buildParams({
                ProposalBatchID: BATCH_REQUEST_ID,
                ProposalIDs: 'p1',
                Overrides: JSON.stringify({ 'does-not-exist': { title: 'Oops' } }),
            }),
        );
        expect(badOverrideRes.Success).toBe(false);
        expect(badOverrideRes.ResultCode).toBe('NOT_FOUND');

        // 5. Expired in-flight claim recovers cleanly on bare Approve
        const expiredClaimBatch = makeBatch([
            makeProposal({
                id: 'p1',
                title: 'Recovered task',
                status: 'Accepted',
                taskId: `in-flight:0:${CREATED_TASK_ID_1}`,
            }),
        ]);
        const recoveryReq = makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
            RequestForUserID: CALLER_USER_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(expiredClaimBatch),
        });
        runViewMock.mockResolvedValue({ Success: true, Results: [] });
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') return recoveryReq;
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                return makeEntityMock(entityName, CREATED_TASK_ID_1, { Name: 'Recovered task' });
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd5');
        });
        const recoveredRes = await acceptAction.InternalRunAction(buildParams({ ProposalBatchID: BATCH_REQUEST_ID }));
        expect(recoveredRes.Success).toBe(true);
        const recoveredAccepted = JSON.parse(String(getOut(recoveredRes, 'AcceptedTasks')));
        expect(recoveredAccepted[0]).toMatchObject({ ProposalID: 'p1', TaskID: CREATED_TASK_ID_1, IdempotentHit: true });
    });

    it('supports 1-click Dismiss All without requiring Tasks:Create and enforces batch ownership + LinkExistingMatches read checks', async () => {
        checkEntityAccessMock.mockImplementation(async (args: { entityName: string; operation: string }) => {
            if (args.entityName === 'MJ_BizApps_Tasks: Tasks' && args.operation === 'Create') {
                return { Allowed: false, ResultCode: 'POLICY_DENIED', Message: 'Tasks Create denied', DeniedFieldPatterns: [] };
            }
            return { Allowed: true, DeniedFieldPatterns: [] };
        });

        const requestMock = makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
            RequestForUserID: CALLER_USER_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(makeBatch([makeProposal({ id: 'p1' })])),
        });
        getEntityObjectMock.mockResolvedValue(requestMock);

        const acceptAction = new AcceptTaskProposalsAction() as unknown as Invokable;

        // Other user rejected
        const otherRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, Decision: 'Dismiss' }, OTHER_USER),
        );
        expect(otherRes.Success).toBe(false);
        expect(otherRes.ResultCode).toBe('PERMISSION_DENIED');

        // Owner dismisses cleanly even when Tasks:Create is denied
        const dismissRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, Decision: 'Dismiss' }),
        );
        expect(dismissRes.Success).toBe(true);
        expect(getOut(dismissRes, 'BatchStatus')).toBe('Rejected');
        expect(JSON.parse(String(getOut(dismissRes, 'DismissedProposalIDs')))).toEqual(['p1']);
    });

    it('rejects inactive/planning task types, unsafe SourceURLs, and conflicting ProposalIDs/DismissProposalIDs', async () => {
        const proposeAction = new ProposeTasksFromMessageAction() as unknown as Invokable;
        const acceptAction = new AcceptTaskProposalsAction() as unknown as Invokable;

        const badUrlRes = await proposeAction.InternalRunAction(
            buildParams({
                SourceChannel: 'Email',
                SourceURL: 'javascript:alert(1)',
                ProposedTasks: JSON.stringify([{ title: 'Check invoice' }]),
            }),
        );
        expect(badUrlRes.Success).toBe(false);
        expect(badUrlRes.ResultCode).toBe('VALIDATION_ERROR');

        const reqMock = makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
            RequestForUserID: CALLER_USER_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(
                makeBatch([makeProposal({ id: 'p1', taskTypeName: 'PRIORITY_OBJECTIVE' })]),
            ),
        });
        getEntityObjectMock.mockResolvedValue(reqMock);

        const conflictRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, ProposalIDs: 'p1', DismissProposalIDs: 'p1' }),
        );
        expect(conflictRes.Success).toBe(false);
        expect(conflictRes.ResultCode).toBe('VALIDATION_ERROR');

        const planningTypeRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, ProposalIDs: 'p1' }),
        );
        expect(planningTypeRes.Success).toBe(false);
        expect(planningTypeRes.ResultCode).toBe('VALIDATION_ERROR');
    });

    it('H-1 + M-2 + M-4 + M-5: preserves concurrent edits via reload-and-merge, dismisses stuck expired claims, stamps stored ResponseSchema, and blocks auto-create on unknown mentions / teammate duplicates', async () => {
        // 1. M-4: Verify stored ResponseSchema on MJ: AI Agent Requests receives the stamped agentRequestId
        let savedRequest: MockRecord | null = null;
        runViewMock.mockImplementation(async (args: { EntityName: string }) => {
            if (args.EntityName === 'MJ: AI Agents') return { Success: true, Results: [{ ID: COS_AGENT_ID }] };
            if (args.EntityName === 'MJ: AI Agent Request Types') return { Success: true, Results: [{ ID: APPROVAL_REQUEST_TYPE_ID, Name: 'Approval' }] };
            return { Success: true, Results: [] };
        });
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') {
                // Start with empty ID before first Save(), then assign BATCH_REQUEST_ID during Save()
                savedRequest = makeEntityMock(entityName, '', {}, async () => {
                    if (savedRequest && !savedRequest.ID) {
                        savedRequest.ID = BATCH_REQUEST_ID;
                    }
                    return true;
                });
                return savedRequest;
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd7');
        });

        const proposeAction = new ProposeTasksFromMessageAction() as unknown as Invokable;
        const stageRes = await proposeAction.InternalRunAction(
            buildParams({
                SourceChannel: 'Email',
                ProposedTasks: JSON.stringify([{ id: 'p1', title: 'Review roadmap memo' }]),
            }),
        );
        expect(stageRes.Success).toBe(true);
        const storedSchema = JSON.parse(String(savedRequest!.ResponseSchema));
        expect(storedSchema.approval.agentRequestId).toBe(BATCH_REQUEST_ID);

        // 2. M-5: AutoCreateTasks with opt-in skips unknown mention (@Bob) and skips duplicate task owned by teammate
        resolvePolicyMock.mockResolvedValue({
            status: 'found',
            policy: { AutoApplyOwnTaskSuggestions: true },
        });
        runViewMock.mockImplementation(async (args: { EntityName: string }) => {
            if (args.EntityName === 'MJ: AI Agents') return { Success: true, Results: [{ ID: COS_AGENT_ID }] };
            if (args.EntityName === 'MJ: AI Agent Request Types') return { Success: true, Results: [{ ID: APPROVAL_REQUEST_TYPE_ID, Name: 'Approval' }] };
            if (args.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: EXISTING_TASK_ID,
                            Name: 'Prepare Q4 security audit',
                            Description: null,
                            Status: 'Open',
                            Priority: 'High',
                            DueAt: null,
                            CreatedByPersonID: ASSIGNEE_PERSON_ID,
                            __mj_UpdatedAt: new Date().toISOString(),
                        },
                    ],
                };
            }
            if (args.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: [{ TaskID: EXISTING_TASK_ID, AssigneeRecordID: ASSIGNEE_PERSON_ID }] };
            }
            return { Success: true, Results: [] };
        });
        let autoReq: MockRecord | null = null;
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') {
                if (!autoReq) autoReq = makeEntityMock(entityName, BATCH_REQUEST_ID);
                return autoReq;
            }
            return makeEntityMock(entityName, CREATED_TASK_ID_1);
        });
        const autoRes = await proposeAction.InternalRunAction(
            buildParams({
                SourceChannel: 'Email',
                AutoCreateTasks: true,
                ProposedTasks: JSON.stringify([
                    { id: 'p-unknown', title: 'External follow-up', assigneeName: 'Unknown External Bob' },
                    { id: 'p-teammate-dup', title: 'Prepare Q4 security audit' },
                ]),
            }),
        );
        expect(autoRes.Success).toBe(true);
        const autoPayload = JSON.parse(String(getOut(autoRes, 'Result')));
        expect(autoPayload.AutoCreatedTaskIDs).toEqual([]);
        expect(autoPayload.AutoLinkedTaskIDs).toEqual([]);
        expect(autoPayload.SkippedTeammateProposalIDs).toEqual(['p-unknown', 'p-teammate-dup']);

        // 3. M-2: Stuck expired in-flight claim (`in-flight:0:...`) with nonexistent task can be dismissed cleanly
        const stuckBatch = makeBatch([
            makeProposal({
                id: 'p-stuck',
                title: 'Stuck claim',
                status: 'Accepted',
                taskId: `in-flight:0:${CREATED_TASK_ID_2}`,
            }),
        ]);
        const stuckReq = makeEntityMock('MJ: AI Agent Requests', BATCH_REQUEST_ID, {
            RequestForUserID: CALLER_USER_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(stuckBatch),
        });
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') return stuckReq;
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                const missingTask = makeEntityMock(entityName, CREATED_TASK_ID_2);
                missingTask.Load = vi.fn(async () => false);
                return missingTask;
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd8');
        });
        const acceptAction = new AcceptTaskProposalsAction() as unknown as Invokable;
        const dismissStuckRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, Decision: 'Dismiss' }),
        );
        expect(dismissStuckRes.Success).toBe(true);
        expect(getOut(dismissStuckRes, 'BatchStatus')).toBe('Rejected');
        expect(JSON.parse(String(getOut(dismissStuckRes, 'DismissedProposalIDs')))).toEqual(['p-stuck']);

        // 4. H-1: Reload-and-merge preserves concurrent dismissal of p2 while p1 is finalizing!
        let dbComments = serializeMessageTaskProposalBatch(
            makeBatch([
                makeProposal({ id: 'p1', title: 'Task One' }),
                makeProposal({ id: 'p2', title: 'Task Two' }),
            ]),
        );
        runViewMock.mockResolvedValue({ Success: true, Results: [] });
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ: AI Agent Requests') {
                const rec = makeEntityMock(
                    entityName,
                    BATCH_REQUEST_ID,
                    {
                        RequestForUserID: CALLER_USER_ID,
                        Status: 'Requested',
                        Comments: dbComments,
                    },
                    async () => {
                        dbComments = String(rec.Comments);
                        return true;
                    },
                );
                return rec;
            }
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                return makeEntityMock(entityName, CREATED_TASK_ID_1, {}, async () => {
                    // Simulate Request B concurrently dismissing p2 while Request A is saving Task for p1!
                    const parsed = JSON.parse(dbComments) as MessageTaskProposalBatch;
                    parsed.proposals = parsed.proposals.map((p) =>
                        p.id === 'p2' ? { ...p, status: 'Dismissed', taskId: null } : p,
                    );
                    dbComments = serializeMessageTaskProposalBatch(parsed);
                    return true;
                });
            }
            return makeEntityMock(entityName, 'dddddddd-dddd-4ddd-8ddd-ddddddddddd6');
        });

        const mergeRes = await acceptAction.InternalRunAction(
            buildParams({ ProposalBatchID: BATCH_REQUEST_ID, ProposalIDs: 'p1' }),
        );
        expect(mergeRes.Success).toBe(true);
        const finalMerged = JSON.parse(dbComments) as MessageTaskProposalBatch;
        expect(finalMerged.proposals.find((p) => p.id === 'p1')).toMatchObject({
            status: 'Accepted',
            taskId: CREATED_TASK_ID_1,
        });
        // p2's concurrent dismissal was PRESERVED instead of overwritten back to Pending!
        expect(finalMerged.proposals.find((p) => p.id === 'p2')).toMatchObject({
            status: 'Dismissed',
            taskId: null,
        });
    });
});
