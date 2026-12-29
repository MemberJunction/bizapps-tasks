import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { ActionParam, ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import {
    BaseRemotableOperation,
    type RemoteOpInvokeOptions,
    type RemoteOpResult,
    type UserInfo,
} from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import {
    TASKS_GET_MY_DAY_OP_KEY,
    TasksGetMyDayOperation,
    type TasksGetMyDayInput,
    type TasksGetMyDayOutput,
} from '@mj-biz-apps/tasks-core';

const {
    checkEntityAccessMock,
    maskRecordMock,
    maskRowsMock,
    resolvePersonForUserMock,
    resolveDirectReportPersonIDsMock,
    runViewMock,
    routeOperationMock,
    entitiesList,
} = vi.hoisted(() => ({
    checkEntityAccessMock: vi.fn(),
    maskRecordMock: vi.fn(<T extends object>(rec: T, patterns: readonly string[]): T => {
        if (!patterns?.length) return rec;
        const copy = { ...rec } as Record<string, string | number | boolean | Date | null | undefined | object>;
        for (const p of patterns) delete copy[p];
        return copy as T;
    }),
    maskRowsMock: vi.fn(<T extends object>(rows: readonly T[], patterns: readonly string[]): T[] => {
        if (!patterns?.length) return [...rows];
        return rows.map((r) => {
            const copy = { ...r } as Record<string, string | number | boolean | Date | null | undefined | object>;
            for (const p of patterns) delete copy[p];
            return copy as T;
        });
    }),
    resolvePersonForUserMock: vi.fn(),
    resolveDirectReportPersonIDsMock: vi.fn(),
    runViewMock: vi.fn(),
    routeOperationMock: vi.fn(),
    entitiesList: [
        { ID: 'e0000001-0000-4000-8000-000000000001', Name: 'MJ_BizApps_Common: People' },
        { ID: 'e0000002-0000-4000-8000-000000000002', Name: 'MJ: Roles' },
        { ID: 'e0000004-0000-4000-8000-000000000004', Name: 'MJ_BizApps_Common: Organizations' },
        { ID: 'e0000005-0000-4000-8000-000000000005', Name: 'MJ_BizApps_Tasks: Tasks' },
        { ID: 'e0000006-0000-4000-8000-000000000006', Name: 'MJ_BizApps_Tasks: Work Reports' },
    ],
}));

let mockProviderHasRouteOp = true;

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
        GetEntityObject: vi.fn(),
        RouteOperation: <TInput, TOutput>(
            opKey: string,
            input: TInput,
            options?: RemoteOpInvokeOptions,
        ): Promise<RemoteOpResult<TOutput>> => {
            if (!mockProviderHasRouteOp) {
                return Promise.resolve({
                    Success: false,
                    ResultCode: 'NO_PROVIDER',
                    ErrorMessage: 'RouteOperation disabled in test',
                });
            }
            return routeOperationMock(opKey, input, options) as Promise<RemoteOpResult<TOutput>>;
        },
    };
    return {
        ...actual,
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: class {
            public static get Provider() {
                if (mockProviderHasRouteOp) {
                    return providerObj;
                }
                return {
                    Entities: entitiesList,
                    GetEntityObject: vi.fn(),
                };
            }
            public Entities = entitiesList;
        },
        RunView: class {
            public RunView = runViewMock;
        },
    };
});
vi.mock('@memberjunction/ai-core-plus', () => ({
    TypedActionPolicyGuard: {
        CheckEntityAccess: checkEntityAccessMock,
        MaskRecord: maskRecordMock,
        MaskRows: maskRowsMock,
    },
}));
vi.mock('@memberjunction/ai-agents', () => ({
    AgentWakeTriggerService: {
        Instance: {
            TriggerWakeForWorkstream: vi.fn(),
        },
    },
}));
vi.mock('@memberjunction/generic-database-provider', () => ({
    UserCache: {
        Instance: {
            GetSystemUser: vi.fn(),
        },
    },
}));
vi.mock('@mj-biz-apps/common-entities', () => ({
    ResolveUserIDForPerson: vi.fn(),
}));
vi.mock('@mj-biz-apps/tasks-core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-core')>();
    return {
        ...actual,
        WorkReportService: {
            Instance: {
                ResolvePersonForUser: resolvePersonForUserMock,
                ResolveDirectReportPersonIDs: resolveDirectReportPersonIDsMock,
            },
        },
    };
});

import { GetMyTasksBriefingAction } from '../custom/TaskTypedActions.js';

interface Invokable {
    InternalRunAction(params: RunActionParams): Promise<ActionResultSimple>;
}

const run = (action: GetMyTasksBriefingAction, params: RunActionParams): Promise<ActionResultSimple> =>
    (action as Invokable & GetMyTasksBriefingAction).InternalRunAction(params);

const USER_ID = '10000000-0000-4000-8000-000000000001';
const PERSON_ID = '20000000-0000-4000-8000-000000000002';
const ORG_ID = '30000000-0000-4000-8000-000000000003';
const TYPE_GENERAL = '40000000-0000-4000-8000-000000000004';
const TYPE_APPROVAL = '40000000-0000-4000-8000-000000000005';
const TASK_OVERDUE = '50000000-0000-4000-8000-000000000001';
const TASK_BLOCKED_UNSCHEDULED = '50000000-0000-4000-8000-000000000002';
const TASK_UPCOMING = '50000000-0000-4000-8000-000000000003';
const TASK_DELEGATED = '50000000-0000-4000-8000-000000000004';
const TASK_APPROVAL = '50000000-0000-4000-8000-000000000005';

function makeUser(): UserInfo {
    return {
        ID: USER_ID,
        Name: 'Alice Ng',
        Email: 'alice@example.com',
        UserRoles: [],
    } as UserInfo;
}

function makeParams(values: Record<string, ActionParam['Value']>): RunActionParams {
    return {
        ContextUser: makeUser(),
        Action: { ID: 'act-briefing', Name: 'Get My Tasks Briefing' } as RunActionParams['Action'],
        Params: Object.entries(values).map(([Name, Value]) => ({ Name, Value, Type: 'Input' as const })),
        Filters: [],
    };
}

function makeSampleOutput(): TasksGetMyDayOutput {
    const yesterday = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
    const inTwoDays = new Date(Date.now() + 2 * 24 * 60 * 60 * 1000).toISOString();
    return {
        ApprovalsWaitingOnMe: [
            {
                ID: TASK_APPROVAL,
                Name: 'Approve Q4 budget',
                Status: 'Open',
                Priority: 'Critical',
                Visibility: 'Team',
                DueAt: inTwoDays,
                PercentComplete: 0,
                TypeID: TYPE_APPROVAL,
                Type: 'Approval Request',
                Category: null,
                OrganizationID: ORG_ID,
                Organization: 'Acme Enterprise Corp',
                ParentID: null,
                BlockedReason: null,
                HealthStatus: 'OnTrack',
                PredictedSLARiskBand: 'High',
                IsApproval: true,
                DeepLink: `/resource/record/MJ_BizApps_Tasks%3A%20Tasks/${TASK_APPROVAL}`,
            },
        ],
        DueToday: [],
        Overdue: [
            {
                ID: TASK_OVERDUE,
                Name: 'Finish SLA review',
                Status: 'InProgress',
                Priority: 'High',
                Visibility: 'Organization',
                DueAt: yesterday,
                PercentComplete: 50,
                TypeID: TYPE_GENERAL,
                Type: 'General',
                Category: 'Delivery',
                OrganizationID: ORG_ID,
                Organization: 'Acme Enterprise Corp',
                ParentID: null,
                BlockedReason: null,
                HealthStatus: 'AtRisk',
                PredictedSLARiskBand: 'High',
                IsApproval: false,
                DeepLink: `/resource/record/MJ_BizApps_Tasks%3A%20Tasks/${TASK_OVERDUE}`,
            },
        ],
        Upcoming: [
            {
                ID: TASK_UPCOMING,
                Name: 'Prepare quarterly deck',
                Status: 'Open',
                Priority: 'Medium',
                Visibility: 'Team',
                DueAt: inTwoDays,
                PercentComplete: 0,
                TypeID: TYPE_GENERAL,
                Type: 'General',
                Category: null,
                OrganizationID: ORG_ID,
                Organization: 'Acme Enterprise Corp',
                ParentID: null,
                BlockedReason: null,
                HealthStatus: 'OnTrack',
                PredictedSLARiskBand: null,
                IsApproval: false,
                DeepLink: `/resource/record/MJ_BizApps_Tasks%3A%20Tasks/${TASK_UPCOMING}`,
            },
        ],
        WaitingOnOthers: [
            {
                ID: TASK_DELEGATED,
                Name: 'Vendor check',
                Status: 'Open',
                Priority: 'Low',
                Visibility: 'Team',
                DueAt: inTwoDays,
                PercentComplete: 0,
                TypeID: TYPE_GENERAL,
                Type: 'General',
                Category: null,
                OrganizationID: ORG_ID,
                Organization: 'Acme Enterprise Corp',
                ParentID: null,
                BlockedReason: null,
                HealthStatus: null,
                PredictedSLARiskBand: null,
                IsApproval: false,
                DeepLink: `/resource/record/MJ_BizApps_Tasks%3A%20Tasks/${TASK_DELEGATED}`,
            },
        ],
        UrgencyCounts: {
            Overdue: 1,
            DueToday: 0,
            Upcoming: 1,
            Blocked: 1,
            WaitingOnOthers: 1,
            PendingApprovals: 1,
            SlaAtRisk: 2,
        },
        CallerPersonID: PERSON_ID,
        ResolvedOrganization: {
            ID: ORG_ID,
            Name: 'Acme Enterprise Corp',
        },
        AsOfIso: '2026-11-28T12:00:00.000Z',
    };
}

describe('GetMyTasksBriefingAction — BizAppsTasks.GetMyDay delegation & safe fallback', () => {
    beforeEach(() => {
        vi.restoreAllMocks();
        vi.clearAllMocks();
        mockProviderHasRouteOp = true;
        checkEntityAccessMock.mockResolvedValue({ Allowed: true, DeniedFieldPatterns: [] });
        resolvePersonForUserMock.mockResolvedValue({
            ID: PERSON_ID,
            FirstName: 'Alice',
            LastName: 'Ng',
            Email: 'alice@example.com',
            LinkedUserID: USER_ID,
        });
        resolveDirectReportPersonIDsMock.mockResolvedValue([]);
    });

    it('delegates to registered BizAppsTasks.GetMyDay via RouteOperation and preserves exact legacy briefing output shape', async () => {
        const fakeReg = {
            BaseClass: BaseRemotableOperation,
            SubClass: class {},
            Key: TASKS_GET_MY_DAY_OP_KEY,
            Priority: 1,
            RootClass: BaseRemotableOperation,
        };
        vi.spyOn(MJGlobal.Instance.ClassFactory, 'GetRegistration').mockReturnValue(fakeReg);

        const sampleOutput = makeSampleOutput();
        routeOperationMock.mockResolvedValueOnce({
            Success: true,
            ResultCode: 'SUCCESS',
            Output: sampleOutput,
        });

        runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                if (params.ExtraFilter?.includes('TaskID IN')) {
                    return { Success: true, Results: [] };
                }
                return { Success: true, Results: [{ TaskID: TASK_OVERDUE }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return {
                    Success: true,
                    Results: [{ ID: TYPE_GENERAL, Name: 'General', Code: 'GENERAL', IsApproval: false }],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: TASK_BLOCKED_UNSCHEDULED,
                            Name: 'Blocked waiting on credentials',
                            Status: 'Blocked',
                            Priority: 'High',
                            Visibility: 'Private',
                            DueAt: null,
                            PercentComplete: 15,
                            TypeID: TYPE_GENERAL,
                            Type: 'General',
                            Category: null,
                            OrganizationID: ORG_ID,
                            Organization: 'Acme Enterprise Corp',
                            ParentID: null,
                            BlockedReason: 'Pending vendor SSO',
                            HealthStatus: 'OffTrack',
                            CreatedByPersonID: PERSON_ID,
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Work Reports') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: 'wr-1',
                            Title: 'Daily Work Report',
                            PersonID: PERSON_ID,
                            Person: 'Alice Ng',
                            Status: 'Draft',
                            PeriodStart: '2026-11-28',
                            PeriodEnd: '2026-11-28',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const runParams = makeParams({ HorizonDays: 999, MaxItems: 15, OrganizationName: 'Acme Enterprise Corp' });
        const res = await run(new GetMyTasksBriefingAction(), runParams);

        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(routeOperationMock).toHaveBeenCalledTimes(1);
        expect(routeOperationMock.mock.calls[0][0]).toBe(TASKS_GET_MY_DAY_OP_KEY);
        expect(routeOperationMock.mock.calls[0][1]).toEqual({
            HorizonDays: 30, // clamped by BriefingLimitsHelper
            MaxItems: 15,
            OrganizationID: null,
            OrganizationName: 'Acme Enterprise Corp',
        });

        const briefing = JSON.parse(String(runParams.Params.find((p) => p.Name === 'Briefing')?.Value));
        expect(briefing.GeneratedAt).toBe('2026-11-28T12:00:00.000Z');
        expect(briefing.HorizonDays).toBe(30);
        expect(briefing.OrganizationID).toBe(ORG_ID);
        expect(briefing.OrganizationName).toBe('Acme Enterprise Corp');
        expect(briefing.Counts).toEqual({
            Overdue: 1,
            DueToday: 0,
            Upcoming: 1,
            Blocked: 1,
            WaitingOnOthers: 1,
            PendingApprovals: 1,
            UnreviewedWorkReports: 1,
        });
        expect(briefing.OverdueTasks).toHaveLength(1);
        expect(briefing.OverdueTasks[0].ID).toBe(TASK_OVERDUE);
        expect(briefing.BlockedTasks).toHaveLength(1);
        expect(briefing.BlockedTasks[0].ID).toBe(TASK_BLOCKED_UNSCHEDULED);
        expect(briefing.WaitingOnOthersTasks[0].ID).toBe(TASK_DELEGATED);
        expect(briefing.PendingApprovalTasks[0].ID).toBe(TASK_APPROVAL);
        expect(briefing.UnreviewedWorkReports).toHaveLength(1);
    });

    it('delegates via ClassFactory TryCreateInstance + ExecuteServer when provider lacks RouteOperation', async () => {
        mockProviderHasRouteOp = false;
        const fakeReg = {
            BaseClass: BaseRemotableOperation,
            SubClass: class {},
            Key: TASKS_GET_MY_DAY_OP_KEY,
            Priority: 1,
            RootClass: BaseRemotableOperation,
        };
        vi.spyOn(MJGlobal.Instance.ClassFactory, 'GetRegistration').mockReturnValue(fakeReg);
        const executeServerSpy = vi.fn(async (_input: TasksGetMyDayInput): Promise<RemoteOpResult<TasksGetMyDayOutput>> => ({
            Success: true,
            ResultCode: 'SUCCESS',
            Output: {
                ...makeSampleOutput(),
                UrgencyCounts: {
                    Overdue: 1,
                    DueToday: 0,
                    Upcoming: 1,
                    Blocked: 0,
                    WaitingOnOthers: 1,
                    PendingApprovals: 1,
                    SlaAtRisk: 2,
                },
            },
        }));
        const opInstance = new TasksGetMyDayOperation();
        vi.spyOn(opInstance, 'ExecuteServer').mockImplementation(executeServerSpy);
        vi.spyOn(MJGlobal.Instance.ClassFactory, 'TryCreateInstance').mockReturnValue({
            Resolved: true,
            Instance: opInstance,
            Reason: '',
        });

        runViewMock.mockResolvedValueOnce({ Success: true, Results: [] }); // work reports

        const runParams = makeParams({ HorizonDays: 7 });
        const res = await run(new GetMyTasksBriefingAction(), runParams);

        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(executeServerSpy).toHaveBeenCalledTimes(1);
        expect(routeOperationMock).not.toHaveBeenCalled();
    });

    it('propagates NO_PERSON_RECORD, NOT_FOUND, AMBIGUOUS (with Candidates), and POLICY_DENIED from BizAppsTasks.GetMyDay without falling back', async () => {
        const fakeReg = {
            BaseClass: BaseRemotableOperation,
            SubClass: class {},
            Key: TASKS_GET_MY_DAY_OP_KEY,
            Priority: 1,
            RootClass: BaseRemotableOperation,
        };
        vi.spyOn(MJGlobal.Instance.ClassFactory, 'GetRegistration').mockReturnValue(fakeReg);

        // 1. NO_PERSON_RECORD
        routeOperationMock.mockResolvedValueOnce({
            Success: false,
            ResultCode: 'NO_PERSON_RECORD',
            ErrorMessage: 'No active MJ_BizApps_Common: People record is linked to your user account.',
        });
        const noPersonRes = await run(new GetMyTasksBriefingAction(), makeParams({}));
        expect(noPersonRes).toMatchObject({ Success: false, ResultCode: 'NO_PERSON_RECORD' });

        // 2. [POLICY_DENIED] prefix
        routeOperationMock.mockResolvedValueOnce({
            Success: false,
            ResultCode: 'EXECUTION_ERROR',
            ErrorMessage: '[POLICY_DENIED] Blocked by agent user policy.',
        });
        const policyRes = await run(new GetMyTasksBriefingAction(), makeParams({}));
        expect(policyRes).toMatchObject({ Success: false, ResultCode: 'POLICY_DENIED' });

        // 3. AMBIGUOUS populates Candidates output param
        routeOperationMock.mockResolvedValueOnce({
            Success: false,
            ResultCode: 'AMBIGUOUS',
            ErrorMessage: "Multiple active Organizations matched 'Acme'. Please clarify by OrganizationID.",
        });
        runViewMock.mockResolvedValueOnce({
            Success: true,
            Results: [
                { ID: ORG_ID, Name: 'Acme Enterprise Corp' },
                { ID: '30000000-0000-4000-8000-000000000009', Name: 'Acme Labs' },
            ],
        });
        const ambigParams = makeParams({ OrganizationName: 'Acme' });
        const ambigRes = await run(new GetMyTasksBriefingAction(), ambigParams);
        expect(ambigRes).toMatchObject({ Success: false, ResultCode: 'AMBIGUOUS' });
        const candidates = JSON.parse(String(ambigParams.Params.find((p) => p.Name === 'Candidates')?.Value));
        expect(candidates).toHaveLength(2);
    });

    it('falls back safely to direct RunView queries when BizAppsTasks.GetMyDay is unregistered', async () => {
        vi.spyOn(MJGlobal.Instance.ClassFactory, 'GetRegistration').mockReturnValue(null);

        const yesterday = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [{ TaskID: TASK_OVERDUE }] }) // assigned
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: TYPE_GENERAL, Name: 'General', Code: 'GENERAL', IsApproval: false }] }) // task types
            .mockResolvedValueOnce({
                Success: true,
                Results: [
                    {
                        ID: TASK_OVERDUE,
                        Name: 'Fallback overdue task',
                        Status: 'Open',
                        Priority: 'High',
                        DueAt: yesterday,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        PercentComplete: 0,
                        CreatedByPersonID: PERSON_ID,
                    },
                ],
            }) // active tasks
            .mockResolvedValueOnce({ Success: true, Results: [] }); // work reports

        const runParams = makeParams({ HorizonDays: 7 });
        const res = await run(new GetMyTasksBriefingAction(), runParams);

        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(routeOperationMock).not.toHaveBeenCalled();
        const briefing = JSON.parse(String(runParams.Params.find((p) => p.Name === 'Briefing')?.Value));
        expect(briefing.Counts.Overdue).toBe(1);
        expect(briefing.OverdueTasks[0].ID).toBe(TASK_OVERDUE);
    });
});
