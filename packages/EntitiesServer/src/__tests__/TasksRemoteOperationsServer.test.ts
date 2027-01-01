import { describe, expect, it, vi } from 'vitest';
import {
    BaseEntity,
    BaseRemotableOperation,
    DispatchRemoteOperationInProcess,
    type EntityInfo,
    RunView,
    UserInfo,
    type IMetadataProvider,
    type IRunViewProvider,
    type RunViewParams,
    type RunViewResult,
} from '@memberjunction/core';
import { type MJAIAgentUserPolicyEntity } from '@memberjunction/core-entities';
import { AgentUserPolicyEngine } from '@memberjunction/ai-core-plus';
import { MJGlobal } from '@memberjunction/global';
import { TASKS_GET_MY_DAY_OP_KEY, TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import {
    TasksBulkUpdateServerOperation,
    TasksGetMyDayServerOperation,
    TasksInstantiateTemplateServerOperation,
    TasksRunRecurringPlaybooksServerOperation,
} from '../TasksRemoteOperationsServer.js';
import { TaskEntityServer } from '../TaskEntityServer.js';

const TASK_1 = '11111111-1111-4111-8111-111111111111';
const TASK_2 = '22222222-2222-4222-8222-222222222222';
const ORG_1 = '33333333-3333-4333-8333-333333333333';
const ORG_2 = '33333333-3333-4333-8333-333333333334';
const CAT_1 = '44444444-4444-4444-8444-444444444444';
const ROLE_PRIMARY = '55555555-5555-4555-8555-555555555555';
const PERSON_ENTITY_ID = '66666666-6666-4666-8666-666666666666';
const ROLE_ENTITY_ID = '66666666-6666-4666-8666-666666666667';
const PERSON_1 = '77777777-7777-4777-8777-777777777777';
const PERSON_OLD = '88888888-8888-4888-8888-888888888888';
const MJ_ROLE_1 = '88888888-8888-4888-8888-888888888889';
const TAG_1 = '99999999-9999-4999-8999-999999999999';
const TEMPLATE_1 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const ITEM_PARENT = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const ITEM_CHILD = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const TYPE_1 = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const STAGE_1 = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';

interface MockMetadataProviderOverrides {
    EntityByName?: (name: string) => { ID: string; Name: string } | undefined;
    GetEntityObject?: (entityName: string) => Promise<object>;
}

function makeTestProvider(overrides: MockMetadataProviderOverrides): IMetadataProvider {
    const base: IMetadataProvider = Object.create(Object.prototype);
    return Object.assign(base, overrides);
}

function makeTestUser(): UserInfo {
    return new UserInfo(makeTestProvider({}), {
        ID: 'user-1',
        Name: 'Tester',
        Email: 'tester@example.com',
    });
}

const TEST_USER = makeTestUser();

function makeRunViewResult<T extends object>(results: T[], errorMessage = ''): RunViewResult<T> {
    return {
        Success: errorMessage.length === 0,
        Results: results,
        RowCount: results.length,
        TotalRowCount: results.length,
        ExecutionTime: 0,
        ErrorMessage: errorMessage,
    };
}

function makeTestRunView(impl: (params: RunViewParams) => Promise<RunViewResult>): RunView {
    const rv = new RunView();
    vi.spyOn(rv, 'RunView').mockImplementation(impl);
    return rv;
}

interface MockTaskRecord {
    ID: string;
    Name: string;
    Description: string | null;
    Status: 'Pending' | 'Open' | 'InProgress' | 'Blocked' | 'Completed' | 'Cancelled';
    Priority: 'Low' | 'Medium' | 'High' | 'Critical';
    PercentComplete: number;
    CompletedAt: Date | null;
    DueAt: Date | null;
    StartedAt: Date | null;
    OrganizationID: string | null;
    RecurrenceTemplateID?: string | null;
    RecurrencePeriodKey?: string | null;
    CategoryID: string | null;
    TypeID: string | null;
    TaskTypeStatusID: string | null;
    ParentID: string | null;
    HoursEstimated: number | null;
    Sequence: number;
    Dirty: boolean;
    saved: boolean;
    LatestResult?: { CompleteMessage?: string };
    InnerLoad: (key: { KeyValuePairs: Array<{ Value: string }> }) => Promise<boolean>;
    NewRecord: () => boolean;
    Save: () => Promise<boolean>;
}

interface MockAssignmentRecord {
    ID: string;
    TaskID: string;
    AssigneeEntityID: string;
    AssigneeRecordID: string;
    RoleID: string | null;
    deleted: boolean;
    saved: boolean;
    NewRecord: () => boolean;
    Save: () => Promise<boolean>;
    Delete: () => Promise<boolean>;
}

interface MockTagLinkRecord {
    TaskID: string;
    TagID: string;
    saved: boolean;
    NewRecord: () => boolean;
    Save: () => Promise<boolean>;
}

interface MockDepRecord {
    TaskID: string;
    DependsOnTaskID: string;
    DependencyType: string;
    saved: boolean;
    NewRecord: () => boolean;
    Save: () => Promise<boolean>;
}

function makeMockTask(id: string, seed?: Partial<MockTaskRecord>): MockTaskRecord {
    const rec: MockTaskRecord = {
        ID: id,
        Name: 'Sample Task',
        Description: null,
        Status: 'Open',
        Priority: 'Medium',
        PercentComplete: 0,
        CompletedAt: null,
        DueAt: new Date('2026-11-20T12:00:00.000Z'),
        StartedAt: new Date('2026-11-18T12:00:00.000Z'),
        OrganizationID: null,
        CategoryID: null,
        TypeID: null,
        TaskTypeStatusID: null,
        ParentID: null,
        HoursEstimated: null,
        Sequence: 100,
        Dirty: false,
        saved: false,
        InnerLoad: async () => true,
        NewRecord: () => true,
        Save: async () => {
            rec.saved = true;
            rec.Dirty = false;
            return true;
        },
        ...seed,
    };
    return new Proxy(rec, {
        set(target, prop, value) {
            if (prop !== 'Dirty' && prop !== 'saved') {
                target.Dirty = true;
            }
            Reflect.set(target, prop, value);
            return true;
        },
    });
}

function makeBulkHarness(tasks: MockTaskRecord[], options?: {
    existingAssignments?: Map<string, MockAssignmentRecord[]>;
    existingTagTaskIDs?: Set<string>;
}) {
    const tasksById = new Map(tasks.map((t) => [t.ID.toLowerCase(), t]));
    const createdAssignments: MockAssignmentRecord[] = [];
    const createdTagLinks: MockTagLinkRecord[] = [];
    const existingAssignments = options?.existingAssignments ?? new Map<string, MockAssignmentRecord[]>();
    const existingTagTaskIDs = options?.existingTagTaskIDs ?? new Set<string>();

    const provider = makeTestProvider({
        EntityByName: vi.fn((name: string) => {
            if (name === 'MJ_BizApps_Common: People') return { ID: PERSON_ENTITY_ID, Name: name };
            if (name === 'MJ: Roles') return { ID: ROLE_ENTITY_ID, Name: name };
            return undefined;
        }),
        GetEntityObject: vi.fn(async (entityName: string) => {
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                let loaded: MockTaskRecord | undefined;
                const shell = {
                    InnerLoad: async (ck: { KeyValuePairs: Array<{ Value: string }> }) => {
                        loaded = tasksById.get(String(ck.KeyValuePairs[0].Value).toLowerCase());
                        return Boolean(loaded);
                    },
                };
                return new Proxy(shell, {
                    get(_t, prop) {
                        if (prop === 'InnerLoad') return shell.InnerLoad;
                        return loaded ? Reflect.get(loaded, prop) : undefined;
                    },
                    set(_t, prop, value) {
                        if (loaded) Reflect.set(loaded, prop, value);
                        return true;
                    },
                });
            }
            if (entityName === 'MJ_BizApps_Tasks: Task Assignments') {
                const rec: MockAssignmentRecord = {
                    ID: `assign-${createdAssignments.length + 1}`,
                    TaskID: '',
                    AssigneeEntityID: '',
                    AssigneeRecordID: '',
                    RoleID: null,
                    deleted: false,
                    saved: false,
                    NewRecord: () => true,
                    Save: async () => {
                        rec.saved = true;
                        createdAssignments.push(rec);
                        return true;
                    },
                    Delete: async () => {
                        rec.deleted = true;
                        return true;
                    },
                };
                return rec;
            }
            if (entityName === 'MJ_BizApps_Tasks: Task Tag Links') {
                const rec: MockTagLinkRecord = {
                    TaskID: '',
                    TagID: '',
                    saved: false,
                    NewRecord: () => true,
                    Save: async () => {
                        rec.saved = true;
                        createdTagLinks.push(rec);
                        return true;
                    },
                };
                return rec;
            }
            throw new Error(`Unexpected entity ${entityName}`);
        }),
    });

    const runViewFn = vi.fn(async (params: RunViewParams): Promise<RunViewResult> => {
        if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
            if (params.ExtraFilter?.toLowerCase().includes(TYPE_1.toLowerCase())) {
                return makeRunViewResult([
                    { ID: TYPE_1, Name: 'General', Code: 'GENERAL', ExtensionEntity: null, IsActive: true },
                ]);
            }
            return makeRunViewResult([]);
        }
        if (params.EntityName === 'MJ_BizApps_Tasks: Task Roles') {
            return makeRunViewResult([{ ID: ROLE_PRIMARY, Name: 'Primary' }]);
        }
        if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
            for (const [tid, list] of existingAssignments.entries()) {
                if (params.ExtraFilter?.toLowerCase().includes(tid.toLowerCase())) {
                    return makeRunViewResult(list);
                }
            }
            return makeRunViewResult([]);
        }
        if (params.EntityName === 'MJ_BizApps_Tasks: Task Tag Links') {
            for (const tid of existingTagTaskIDs) {
                if (params.ExtraFilter?.toLowerCase().includes(tid.toLowerCase())) {
                    return makeRunViewResult([{ ID: 'existing-tag-link' }]);
                }
            }
            return makeRunViewResult([]);
        }
        return makeRunViewResult([]);
    });

    const runViewSpy = vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(makeTestRunView(runViewFn));

    return { provider, runViewSpy, createdAssignments, createdTagLinks };
}

describe('TasksBulkUpdateServerOperation', () => {
    it('updates scalar fields, shifts DueAt & StartedAt, replaces assignees, and attaches tags in one server RPC', async () => {
        const task1 = makeMockTask(TASK_1);
        const task2 = makeMockTask(TASK_2, {
            DueAt: new Date('2026-11-25T12:00:00.000Z'),
            StartedAt: null,
        });
        const oldAssignment: MockAssignmentRecord = {
            ID: 'assign-old',
            TaskID: TASK_1,
            AssigneeEntityID: PERSON_ENTITY_ID,
            AssigneeRecordID: PERSON_OLD,
            RoleID: ROLE_PRIMARY,
            deleted: false,
            saved: true,
            NewRecord: () => true,
            Save: async () => true,
            Delete: async () => {
                oldAssignment.deleted = true;
                return true;
            },
        };
        const { provider, runViewSpy, createdAssignments, createdTagLinks } = makeBulkHarness(
            [task1, task2],
            { existingAssignments: new Map([[TASK_1, [oldAssignment]]]) },
        );

        try {
            const op = new TasksBulkUpdateServerOperation();
            const envelope = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1, TASK_2],
                    Status: 'Completed',
                    Priority: 'High',
                    DueDateMode: 'shift',
                    ShiftDays: 3,
                    OrganizationMode: 'set',
                    OrganizationID: ORG_1,
                    CategoryMode: 'set',
                    CategoryID: CAT_1,
                    AssigneeMode: 'replace',
                    AssigneeEntityName: 'MJ_BizApps_Common: People',
                    AssigneeRecordID: PERSON_1,
                    AddTagID: TAG_1,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );

            expect(envelope.Success).toBe(true);
            const result = envelope.Output!;
            expect(result.TotalRequested).toBe(2);
            expect(result.UpdatedCount).toBe(2);
            expect(result.FailedCount).toBe(0);

            expect(task1.Status).toBe('Completed');
            expect(task1.PercentComplete).toBe(100);
            expect(task1.CompletedAt).toBeInstanceOf(Date);
            expect(task1.Priority).toBe('High');
            expect(task1.OrganizationID).toBe(ORG_1);
            expect(task1.CategoryID).toBe(CAT_1);
            expect(task1.DueAt?.toISOString().slice(0, 10)).toBe('2026-11-23');
            expect(task1.StartedAt?.toISOString().slice(0, 10)).toBe('2026-11-21');

            expect(task2.DueAt?.toISOString().slice(0, 10)).toBe('2026-11-28');
            expect(task2.StartedAt).toBeNull();

            expect(oldAssignment.deleted).toBe(true);
            expect(createdAssignments).toHaveLength(2);
            expect(createdAssignments.every((a) => a.AssigneeRecordID === PERSON_1 && a.RoleID === ROLE_PRIMARY)).toBe(true);
            expect(createdTagLinks).toHaveLength(2);
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('supports DueDateMode set/clear, StartDateMode set/clear, OrganizationMode clear, CategoryMode clear, TypeID, and TaskTypeStatusID', async () => {
        const task1 = makeMockTask(TASK_1, { OrganizationID: ORG_1, CategoryID: CAT_1 });
        const { provider, runViewSpy } = makeBulkHarness([task1]);

        try {
            const op = new TasksBulkUpdateServerOperation();
            const setRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    DueDateMode: 'set',
                    DueAt: '2026-12-15',
                    StartDateMode: 'set',
                    StartedAt: '2026-12-01',
                    TypeID: TYPE_1,
                    TaskTypeStatusID: STAGE_1,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(setRes.Success).toBe(true);
            expect(task1.DueAt?.toISOString().slice(0, 10)).toBe('2026-12-15');
            expect(task1.StartedAt?.toISOString().slice(0, 10)).toBe('2026-12-01');
            expect(task1.TypeID).toBe(TYPE_1);
            expect(task1.TaskTypeStatusID).toBe(STAGE_1);

            const clearRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    DueDateMode: 'clear',
                    StartDateMode: 'clear',
                    OrganizationMode: 'clear',
                    CategoryMode: 'clear',
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(clearRes.Success).toBe(true);
            expect(task1.DueAt).toBeNull();
            expect(task1.StartedAt).toBeNull();
            expect(task1.OrganizationID).toBeNull();
            expect(task1.CategoryID).toBeNull();
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('rejects bulk-assigning tasks to inactive or legacy OKR TaskTypes (PRIORITY_OBJECTIVE / KEY_RESULT)', async () => {
        const task1 = makeMockTask(TASK_1);
        const { provider, runViewSpy } = makeBulkHarness([task1]);

        try {
            const op = new TasksBulkUpdateServerOperation();
            const legacyIdRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    TypeID: '8D42A1B9-3E71-4C5A-9F20-1B6E8D3A9C01',
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(legacyIdRes.Success).toBe(false);
            expect(legacyIdRes.ErrorMessage).toMatch(/inactive legacy OKR/i);
            expect(task1.saved).toBe(false);

            // Also rejects any custom inactive TaskType returned by RunView
            const inactiveCustomId = 'dddddddd-dddd-4ddd-8ddd-dddddddd0099';
            runViewSpy.mockReturnValueOnce(
                makeTestRunView(async () =>
                    makeRunViewResult([
                        { ID: inactiveCustomId, Name: 'Retired Custom', Code: 'RETIRED', IsActive: false },
                    ]),
                ),
            );

            const inactiveRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    TypeID: inactiveCustomId,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(inactiveRes.Success).toBe(false);
            expect(inactiveRes.ErrorMessage).toMatch(/inactive or managed outside generic task creation/i);
            expect(task1.saved).toBe(false);

            // Fails closed when TaskType RunView fails
            const errorTypeId = 'dddddddd-dddd-4ddd-8ddd-dddddddd0088';
            runViewSpy.mockReturnValueOnce(
                makeTestRunView(async () => makeRunViewResult([], 'Database connection timeout')),
            );

            const failedLookupRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    TypeID: errorTypeId,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(failedLookupRes.Success).toBe(false);
            expect(failedLookupRes.ErrorMessage).toContain(`Failed to load TaskType '${errorTypeId}'`);
            expect(failedLookupRes.ErrorMessage).toContain('Database connection timeout');
            expect(task1.saved).toBe(false);

            // Fails closed when TaskType ID is not found
            const unknownTypeId = 'dddddddd-dddd-4ddd-8ddd-dddddddd0077';
            const notFoundRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    TypeID: unknownTypeId,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(notFoundRes.Success).toBe(false);
            expect(notFoundRes.ErrorMessage).toBe(`TaskType '${unknownTypeId}' was not found.`);
            expect(task1.saved).toBe(false);
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('supports idempotent AssigneeMode add (including MJ: Roles), AssigneeMode clear, and idempotent AddTagID', async () => {
        const task1 = makeMockTask(TASK_1);
        const existingRoleAssignment: MockAssignmentRecord = {
            ID: 'assign-role-existing',
            TaskID: TASK_1,
            AssigneeEntityID: ROLE_ENTITY_ID,
            AssigneeRecordID: MJ_ROLE_1,
            RoleID: ROLE_PRIMARY,
            deleted: false,
            saved: true,
            NewRecord: () => true,
            Save: async () => true,
            Delete: async () => {
                existingRoleAssignment.deleted = true;
                return true;
            },
        };
        const { provider, runViewSpy, createdAssignments, createdTagLinks } = makeBulkHarness([task1], {
            existingAssignments: new Map([[TASK_1, [existingRoleAssignment]]]),
            existingTagTaskIDs: new Set([TASK_1]),
        });

        try {
            const op = new TasksBulkUpdateServerOperation();
            // Adding the exact same MJ Role + already-linked Tag is a no-op (no duplicate rows)
            const addDup = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    AssigneeMode: 'add',
                    AssigneeEntityName: 'MJ: Roles',
                    AssigneeRecordID: MJ_ROLE_1,
                    AddTagID: TAG_1,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(addDup.Success).toBe(true);
            expect(createdAssignments).toHaveLength(0);
            expect(createdTagLinks).toHaveLength(0);
            expect(existingRoleAssignment.deleted).toBe(false);

            // Clear deletes all assignments without creating new ones
            const clearRes = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1],
                    AssigneeMode: 'clear',
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(clearRes.Success).toBe(true);
            expect(existingRoleAssignment.deleted).toBe(true);
            expect(createdAssignments).toHaveLength(0);
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('deduplicates TaskIDs case-insensitively and reports partial failures without aborting remaining tasks', async () => {
        const task1 = makeMockTask(TASK_1);
        const missingTaskID = '99999999-9999-4999-8999-999999999900';
        const { provider, runViewSpy } = makeBulkHarness([task1]);

        try {
            const op = new TasksBulkUpdateServerOperation();
            const res = await op.ExecuteServer(
                {
                    TaskIDs: [TASK_1, TASK_1.toUpperCase(), missingTaskID],
                    Priority: 'Critical',
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(res.Success).toBe(true);
            expect(res.Output?.TotalRequested).toBe(2);
            expect(res.Output?.UpdatedCount).toBe(1);
            expect(res.Output?.FailedCount).toBe(1);
            expect(res.Output?.UpdatedTaskIDs).toEqual([TASK_1]);
            expect(res.Output?.Failures).toHaveLength(1);
            expect(res.Output?.Failures[0].TaskID).toBe(missingTaskID);
            expect(task1.Priority).toBe('Critical');
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('enforces input validation guards (empty list, SQL-injection UUID, >200 cap, missing mode payloads)', async () => {
        const provider = makeTestProvider({
            EntityByName: vi.fn(() => undefined),
        });
        const op = new TasksBulkUpdateServerOperation();

        const emptyRes = await op.ExecuteServer({ TaskIDs: [] }, { provider, user: TEST_USER, emitProgress: () => {} });
        expect(emptyRes.Success).toBe(false);
        expect(emptyRes.ErrorMessage).toMatch(/at least one/i);

        const badUuidRes = await op.ExecuteServer(
            { TaskIDs: ["bad' OR 1=1 --"] },
            { provider, user: TEST_USER, emitProgress: () => {} },
        );
        expect(badUuidRes.Success).toBe(false);
        expect(badUuidRes.ErrorMessage).toMatch(/Invalid TaskID/i);

        const tooMany = Array.from({ length: 501 }, (_, i) => `11111111-1111-4111-8111-${String(i).padStart(12, '0')}`);
        const capRes = await op.ExecuteServer({ TaskIDs: tooMany }, { provider, user: TEST_USER, emitProgress: () => {} });
        expect(capRes.Success).toBe(false);
        expect(capRes.ErrorMessage).toMatch(/500/);

        const badShiftRes = await op.ExecuteServer(
            { TaskIDs: [TASK_1], DueDateMode: 'shift', ShiftDays: 1.5 },
            { provider, user: TEST_USER, emitProgress: () => {} },
        );
        expect(badShiftRes.Success).toBe(false);
        expect(badShiftRes.ErrorMessage).toMatch(/finite integer/i);

        const missingOrgRes = await op.ExecuteServer(
            { TaskIDs: [TASK_1], OrganizationMode: 'set' },
            { provider, user: TEST_USER, emitProgress: () => {} },
        );
        expect(missingOrgRes.Success).toBe(false);
        expect(missingOrgRes.ErrorMessage).toMatch(/OrganizationID is required/i);

        const unknownAssigneeEntity = await op.ExecuteServer(
            {
                TaskIDs: [TASK_1],
                AssigneeMode: 'replace',
                AssigneeEntityName: 'Nonexistent: Entity',
                AssigneeRecordID: PERSON_1,
            },
            { provider, user: TEST_USER, emitProgress: () => {} },
        );
        expect(unknownAssigneeEntity.Success).toBe(false);
        expect(unknownAssigneeEntity.ErrorMessage).toMatch(/Unknown AssigneeEntityName/i);
    });
});

describe('TasksInstantiateTemplateServerOperation', () => {
    it('creates parent before child, stamps OrganizationID, computes DueAt, and wires assignments + dependencies', async () => {
        const createdTasks: MockTaskRecord[] = [];
        const createdAssignments: MockAssignmentRecord[] = [];
        const createdDeps: MockDepRecord[] = [];
        let taskSeq = 0;

        const provider = makeTestProvider({
            EntityByName: vi.fn((name: string) =>
                name === 'MJ_BizApps_Common: People' ? { ID: PERSON_ENTITY_ID, Name: name } : undefined,
            ),
            GetEntityObject: vi.fn(async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Task Templates') {
                    return {
                        ID: TEMPLATE_1,
                        Name: 'Monthly Close',
                        TypeID: TYPE_1,
                        CategoryID: CAT_1,
                        OrganizationID: null,
                        InnerLoad: async () => true,
                    };
                }
                if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                    const id = `00000000-0000-4000-8000-00000000000${++taskSeq}`;
                    const rec = makeMockTask(id, { DueAt: null, StartedAt: null });
                    rec.Save = async () => {
                        rec.saved = true;
                        createdTasks.push(rec);
                        return true;
                    };
                    return rec;
                }
                if (entityName === 'MJ_BizApps_Tasks: Task Assignments') {
                    const rec: MockAssignmentRecord = {
                        ID: `ta-${createdAssignments.length + 1}`,
                        TaskID: '',
                        AssigneeEntityID: '',
                        AssigneeRecordID: '',
                        RoleID: null,
                        deleted: false,
                        saved: false,
                        NewRecord: () => true,
                        Save: async () => {
                            rec.saved = true;
                            createdAssignments.push(rec);
                            return true;
                        },
                        Delete: async () => true,
                    };
                    return rec;
                }
                if (entityName === 'MJ_BizApps_Tasks: Task Dependencies') {
                    const rec: MockDepRecord = {
                        TaskID: '',
                        DependsOnTaskID: '',
                        DependencyType: 'FinishToStart',
                        saved: false,
                        NewRecord: () => true,
                        Save: async () => {
                            rec.saved = true;
                            createdDeps.push(rec);
                            return true;
                        },
                    };
                    return rec;
                }
                throw new Error(`Unexpected entity ${entityName}`);
            }),
        });

        const runViewFn = vi.fn(async (params: RunViewParams): Promise<RunViewResult> => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Template Items') {
                // Intentionally put child BEFORE parent to verify topological sort
                return makeRunViewResult([
                    {
                        ID: ITEM_CHILD,
                        Name: 'Reconcile AR',
                        Description: 'Sub-step',
                        ParentItemID: ITEM_PARENT,
                        Priority: 'High',
                        DaysFromStart: 5,
                        HoursEstimated: 2,
                        Sequence: 20,
                    },
                    {
                        ID: ITEM_PARENT,
                        Name: 'Close Package',
                        Description: 'Root',
                        ParentItemID: null,
                        Priority: 'Critical',
                        DaysFromStart: 1,
                        HoursEstimated: 4,
                        Sequence: 10,
                    },
                ]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Template Item Roles') {
                return makeRunViewResult([{ ItemID: ITEM_CHILD, RoleID: ROLE_PRIMARY }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Template Item Dependencies') {
                return makeRunViewResult([
                    {
                        ItemID: ITEM_CHILD,
                        DependsOnItemID: ITEM_PARENT,
                        DependencyType: 'FinishToStart',
                    },
                ]);
            }
            return makeRunViewResult([]);
        });
        const runViewSpy = vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(makeTestRunView(runViewFn));

        try {
            const op = new TasksInstantiateTemplateServerOperation();
            const envelope = await op.ExecuteServer(
                {
                    TemplateID: TEMPLATE_1,
                    StartDate: '2026-12-01',
                    OrganizationID: ORG_1,
                    RoleAssignments: [
                        {
                            RoleID: ROLE_PRIMARY,
                            EntityName: 'MJ_BizApps_Common: People',
                            RecordID: PERSON_1,
                        },
                    ],
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );

            expect(envelope.Success).toBe(true);
            const result = envelope.Output!;
            expect(result.CreatedCount).toBe(2);
            expect(result.OrganizationID).toBe(ORG_1);
            expect(createdTasks[0].Name).toBe('Close Package');
            expect(createdTasks[0].ParentID).toBeNull();
            expect(createdTasks[0].OrganizationID).toBe(ORG_1);
            expect(createdTasks[0].DueAt?.toISOString().slice(0, 10)).toBe('2026-12-02');

            expect(createdTasks[1].Name).toBe('Reconcile AR');
            expect(createdTasks[1].ParentID).toBe(createdTasks[0].ID);
            expect(createdTasks[1].OrganizationID).toBe(ORG_1);
            expect(createdTasks[1].DueAt?.toISOString().slice(0, 10)).toBe('2026-12-06');

            expect(createdAssignments).toHaveLength(1);
            expect(createdAssignments[0].TaskID).toBe(createdTasks[1].ID);
            expect(createdAssignments[0].AssigneeRecordID).toBe(PERSON_1);

            expect(createdDeps).toHaveLength(1);
            expect(createdDeps[0].TaskID).toBe(createdTasks[1].ID);
            expect(createdDeps[0].DependsOnTaskID).toBe(createdTasks[0].ID);
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('falls back to template OrganizationID & CategoryID when caller omits them and rejects invalid TemplateID', async () => {
        const createdTasks: MockTaskRecord[] = [];
        const provider = makeTestProvider({
            EntityByName: vi.fn(() => undefined),
            GetEntityObject: vi.fn(async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Task Templates') {
                    return {
                        ID: TEMPLATE_1,
                        Name: 'UK Statutory Close',
                        TypeID: TYPE_1,
                        CategoryID: CAT_1,
                        OrganizationID: ORG_2,
                        InnerLoad: async () => true,
                    };
                }
                const rec = makeMockTask('00000000-0000-4000-8000-000000000099', { DueAt: null, StartedAt: null });
                rec.Save = async () => {
                    createdTasks.push(rec);
                    return true;
                };
                return rec;
            }),
        });

        const runViewSpy = vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(
            makeTestRunView(async (params: RunViewParams) => {
                if (params.EntityName === 'MJ_BizApps_Tasks: Task Template Items') {
                    return makeRunViewResult([
                        { ID: ITEM_PARENT, Name: 'File VAT Return', Description: null, ParentItemID: null, Priority: 'High', DaysFromStart: 0, HoursEstimated: 3, Sequence: 10 },
                    ]);
                }
                return makeRunViewResult([]);
            }),
        );

        try {
            const op = new TasksInstantiateTemplateServerOperation();
            const ok = await op.ExecuteServer(
                { TemplateID: TEMPLATE_1, StartDate: '2026-12-01' },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(ok.Success).toBe(true);
            expect(ok.Output?.OrganizationID).toBe(ORG_2);
            expect(createdTasks[0].OrganizationID).toBe(ORG_2);
            expect(createdTasks[0].CategoryID).toBe(CAT_1);

            const bad = await op.ExecuteServer(
                { TemplateID: 'not-a-uuid', StartDate: '2026-12-01' },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(bad.Success).toBe(false);
            expect(bad.ErrorMessage).toMatch(/Invalid TemplateID/i);
        } finally {
            runViewSpy.mockRestore();
        }
    });
});

describe('TaskEntityServer parent OrganizationID inheritance', () => {
    it('inherits parent OrganizationID on new sub-task when unset and respects explicit overrides', async () => {
        const mockRunView = vi.fn().mockResolvedValue({
            Success: true,
            Results: [{ OrganizationID: ORG_1 }],
        });
        const runViewProtoSpy = vi.spyOn(RunView.prototype, 'RunView').mockImplementation(mockRunView);

        try {
            const child = Object.create(TaskEntityServer.prototype) as TaskEntityServer & {
                inheritParentOrganizationPreSave: () => Promise<void>;
            };
            Object.defineProperty(child, 'IsSaved', { value: false, configurable: true });
            Object.defineProperty(child, 'ParentID', { value: TASK_1, configurable: true });
            let orgVal: string | null = null;
            Object.defineProperty(child, 'OrganizationID', {
                get: () => orgVal,
                set: (v: string | null) => { orgVal = v; },
                configurable: true,
            });
            Object.defineProperty(child, 'ContextCurrentUser', { value: TEST_USER, configurable: true });
            Object.defineProperty(child, 'RunViewProviderToUse', { value: undefined, configurable: true });

            // 1. Unset OrganizationID on new child -> inherits parent ORG_1
            await child.inheritParentOrganizationPreSave();
            expect(orgVal).toBe(ORG_1);
            expect(mockRunView).toHaveBeenCalledTimes(1);

            // 2. Explicit OrganizationID already set -> does NOT overwrite
            mockRunView.mockClear();
            orgVal = ORG_2;
            await child.inheritParentOrganizationPreSave();
            expect(orgVal).toBe(ORG_2);
            expect(mockRunView).not.toHaveBeenCalled();

            // 3. Already-saved task with OrganizationID intentionally cleared -> does NOT re-inherit
            Object.defineProperty(child, 'IsSaved', { value: true, configurable: true });
            orgVal = null;
            await child.inheritParentOrganizationPreSave();
            expect(orgVal).toBeNull();
            expect(mockRunView).not.toHaveBeenCalled();
            expect(typeof BaseEntity).toBe('function');
        } finally {
            runViewProtoSpy.mockRestore();
        }
    });
});

describe('TasksRunRecurringPlaybooksServerOperation', () => {
    it('supports DryRun, launches across mirrored companies, and skips already-launched PeriodKey idempotently', async () => {
        const savedTasks: MockTaskRecord[] = [];
        let idCounter = 100;

        const provider = makeTestProvider({
            EntityByName: vi.fn(() => undefined),
            GetEntityObject: vi.fn(async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Task Templates') {
                    return {
                        ID: TEMPLATE_1,
                        Name: 'Month-End Financial Close',
                        TypeID: TYPE_1,
                        CategoryID: CAT_1,
                        OrganizationID: null,
                        InnerLoad: async () => true,
                    };
                }
                const rec = makeMockTask(`00000000-0000-4000-8000-000000000${++idCounter}`, {
                    DueAt: null,
                    StartedAt: null,
                });
                rec.InnerLoad = async (key?: { KeyValuePairs?: Array<{ Value?: string }> }) => {
                    const targetId = key?.KeyValuePairs?.[0]?.Value;
                    const found = targetId ? savedTasks.find((t) => t.ID === targetId) : undefined;
                    if (found) {
                        Object.assign(rec, { ID: found.ID, Description: found.Description, OrganizationID: found.OrganizationID });
                    }
                    return true;
                };
                rec.Save = async () => {
                    const existingIdx = savedTasks.findIndex((t) => t.ID === rec.ID);
                    if (existingIdx >= 0) savedTasks[existingIdx] = rec;
                    else savedTasks.push(rec);
                    return true;
                };
                return rec;
            }),
        });

        const runViewSpy = vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(
            makeTestRunView(async (params: RunViewParams) => {
                if (params.EntityName === 'MJ_BizApps_Common: Organizations') {
                    return makeRunViewResult([
                        { ID: ORG_1, Name: 'Acme US Operating Co' },
                        { ID: ORG_2, Name: 'Acme UK Ltd' },
                    ]);
                }
                if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                    const filter = params.ExtraFilter ?? '';
                    // Simulate ORG_2 already having a launched close for 2026-12
                    if (filter.includes(ORG_2)) {
                        return makeRunViewResult([{ ID: TASK_2 }]);
                    }
                    return makeRunViewResult([]);
                }
                if (params.EntityName === 'MJ_BizApps_Tasks: Task Template Items') {
                    return makeRunViewResult([
                        {
                            ID: ITEM_PARENT,
                            Name: 'Reconcile Bank Accounts',
                            Description: 'Match statements to GL',
                            ParentItemID: null,
                            Priority: 'High',
                            DaysFromStart: 2,
                            HoursEstimated: 4,
                            Sequence: 10,
                        },
                    ]);
                }
                return makeRunViewResult([]);
            }),
        );

        try {
            const op = new TasksRunRecurringPlaybooksServerOperation();

            // 1. DryRun inspects both mirrored companies without creating rows
            const dry = await op.ExecuteServer(
                {
                    TemplateID: TEMPLATE_1,
                    AnchorDate: '2026-12-01',
                    PeriodKey: '2026-12',
                    AllMirroredCompanies: true,
                    DryRun: true,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(dry.Success).toBe(true);
            expect(dry.Output?.TargetOrganizations).toBe(2);
            expect(dry.Output?.SkippedCount).toBe(1);
            expect(dry.Output?.LaunchedCount).toBe(0);
            expect(dry.Output?.Results.find((r) => r.OrganizationID === ORG_1)?.Status).toBe('dry-run');
            expect(dry.Output?.Results.find((r) => r.OrganizationID === ORG_2)?.Status).toBe('skipped');
            expect(savedTasks).toHaveLength(0);

            // 2. Live run launches ORG_1 with idempotency marker and skips ORG_2
            const live = await op.ExecuteServer(
                {
                    TemplateID: TEMPLATE_1,
                    AnchorDate: '2026-12-01',
                    PeriodKey: '2026-12',
                    AllMirroredCompanies: true,
                    DryRun: false,
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(live.Success).toBe(true);
            expect(live.Output?.LaunchedCount).toBe(1);
            expect(live.Output?.SkippedCount).toBe(1);
            expect(live.Output?.TotalTasksCreated).toBe(1);
            expect(savedTasks[0].OrganizationID).toBe(ORG_1);
            expect(savedTasks[0].RecurrenceTemplateID).toBe(TEMPLATE_1);
            expect(savedTasks[0].RecurrencePeriodKey).toBe('2026-12');
            expect(savedTasks[0].Description ?? '').not.toContain('[Period:');

            // 3. Rejects missing PeriodKey
            const invalid = await op.ExecuteServer(
                {
                    TemplateID: TEMPLATE_1,
                    AnchorDate: '2026-12-01',
                    PeriodKey: '   ',
                },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(invalid.Success).toBe(false);
            expect(invalid.ErrorMessage).toMatch(/PeriodKey/i);
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('prevents duplicate child task creation under simultaneous concurrent calls via DB unique index (SQL Server 2601/2627 and PostgreSQL 23505)', async () => {
        for (const dialectError of [
            Object.assign(new Error("Cannot insert duplicate key row in object '__mj_BizAppsTasks.Task' with unique index 'UX_Task_RecurringPlaybook_Org_Period'."), { number: 2601 }),
            Object.assign(new Error('duplicate key value violates unique constraint "UX_Task_RecurringPlaybook_Org_Period"'), { code: '23505' }),
        ]) {
            const committedKeys = new Set<string>();
            const persistedRows: Array<{ OrganizationID: string | null; RecurrenceTemplateID: string | null; RecurrencePeriodKey: string | null }> = [];
            let seq = 500;
            let preCheckCalls = 0;
            let releaseBarrier!: () => void;
            const barrier = new Promise<void>((resolve) => {
                releaseBarrier = resolve;
            });

            const provider = makeTestProvider({
                EntityByName: vi.fn(() => undefined),
                GetEntityObject: vi.fn(async (entityName: string) => {
                    if (entityName === 'MJ_BizApps_Tasks: Task Templates') {
                        return {
                            ID: TEMPLATE_1,
                            Name: 'Month-End Close',
                            TypeID: TYPE_1,
                            CategoryID: CAT_1,
                            OrganizationID: null,
                            InnerLoad: async () => true,
                        };
                    }
                    const rec = makeMockTask(`00000000-0000-4000-8000-000000000${++seq}`);
                    rec.Save = vi.fn(async () => {
                        if (rec.RecurrenceTemplateID && rec.OrganizationID && rec.RecurrencePeriodKey) {
                            const key = `${rec.RecurrenceTemplateID}:${rec.OrganizationID}:${rec.RecurrencePeriodKey}`;
                            if (committedKeys.has(key)) {
                                throw dialectError;
                            }
                            committedKeys.add(key);
                        }
                        persistedRows.push({
                            OrganizationID: rec.OrganizationID,
                            RecurrenceTemplateID: rec.RecurrenceTemplateID ?? null,
                            RecurrencePeriodKey: rec.RecurrencePeriodKey ?? null,
                        });
                        return true;
                    });
                    return rec;
                }),
            });

            const runViewSpy = vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(
                makeTestRunView(async (params: RunViewParams) => {
                    if (params.EntityName === 'MJ_BizApps_Common: Organizations') {
                        return makeRunViewResult([{ ID: ORG_1, Name: 'Acme US' }]);
                    }
                    if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                        // Force both concurrent invocations past the pre-check simultaneously
                        // so only the DB filtered unique index arbitrates the race.
                        preCheckCalls++;
                        if (preCheckCalls === 2) {
                            releaseBarrier();
                        }
                        await barrier;
                        return makeRunViewResult([]);
                    }
                    if (params.EntityName === 'MJ_BizApps_Tasks: Task Template Items') {
                        return makeRunViewResult([
                            {
                                ID: ITEM_PARENT,
                                Name: 'Root Close Task',
                                Description: 'Close ledger',
                                ParentItemID: null,
                                Priority: 'High',
                                DaysFromStart: 1,
                                HoursEstimated: 2,
                                Sequence: 1,
                            },
                            {
                                ID: ITEM_CHILD,
                                Name: 'Child Sub-Task',
                                Description: 'Reconcile AP',
                                ParentItemID: ITEM_PARENT,
                                Priority: 'Medium',
                                DaysFromStart: 2,
                                HoursEstimated: 1,
                                Sequence: 2,
                            },
                        ]);
                    }
                    return makeRunViewResult([]);
                }),
            );

            try {
                const op = new TasksRunRecurringPlaybooksServerOperation();
                const [r1, r2] = await Promise.all([
                    op.ExecuteServer(
                        {
                            TemplateID: TEMPLATE_1,
                            AnchorDate: '2026-12-01',
                            PeriodKey: '2026-12',
                            OrganizationIDs: [ORG_1],
                        },
                        { provider, user: TEST_USER, emitProgress: () => {} },
                    ),
                    op.ExecuteServer(
                        {
                            TemplateID: TEMPLATE_1,
                            AnchorDate: '2026-12-01',
                            PeriodKey: '2026-12',
                            OrganizationIDs: [ORG_1],
                        },
                        { provider, user: TEST_USER, emitProgress: () => {} },
                    ),
                ]);

                expect(r1.Success).toBe(true);
                expect(r2.Success).toBe(true);
                const launchedTotal = (r1.Output?.LaunchedCount ?? 0) + (r2.Output?.LaunchedCount ?? 0);
                const skippedTotal = (r1.Output?.SkippedCount ?? 0) + (r2.Output?.SkippedCount ?? 0);
                const failedTotal = (r1.Output?.FailedCount ?? 0) + (r2.Output?.FailedCount ?? 0);
                expect(launchedTotal).toBe(1);
                expect(skippedTotal).toBe(1);
                expect(failedTotal).toBe(0);
                // Winner created exactly 2 tasks (root + child); loser spawned 0 duplicate children.
                expect(persistedRows).toHaveLength(2);
            } finally {
                runViewSpy.mockRestore();
            }
        }
    });
});

function makeAgentPolicy(overrides: Partial<MJAIAgentUserPolicyEntity> = {}): MJAIAgentUserPolicyEntity {
    const base: Partial<MJAIAgentUserPolicyEntity> = {
        ID: 'pol-tasks-1',
        AgentID: 'c0500000-0000-4000-8000-000000000001',
        UserID: TEST_USER.ID,
        DisplayNameOverride: null,
        PreferredPersonaID: null,
        Status: 'Active',
        OnboardingStatus: 'Completed',
        CoordinationMode: 'Coordinator',
        DefaultDataAccessMode: 'UserCeiling',
        EmailChannelMode: 'DraftOnly',
        CalendarChannelMode: 'ReadOnly',
        PhoneChannelMode: 'InboundOnly',
        MessagingChannelMode: 'Enabled',
        AllowInterAgentCoordination: true,
        RequireApprovalForExternalComms: true,
        RequireApprovalForFinancials: true,
        RequireApprovalForDestructiveActions: true,
        AutoApproveAmountThreshold: null,
        EntityAccessRules: null,
        EntityAccessRulesObject: null,
        ActionPolicyRules: null,
        ActionPolicyRulesObject: null,
        InstructionsOverride: null,
        ...overrides,
    };
    return base as MJAIAgentUserPolicyEntity;
}

describe('Tasks Remotable Operations — Agent User Policy Enforcement', () => {
    const AGENT_COS = 'c0500000-0000-4000-8000-000000000001';
    const engine = AgentUserPolicyEngine.Instance;

    it('blocks BulkUpdateTasks, InstantiateTemplate, and RunRecurringPlaybooks (live) with [POLICY_DENIED] under ReadOnly, while allowing DryRun and direct human calls', async () => {
        const task1 = makeMockTask(TASK_1);
        const { provider, runViewSpy } = makeBulkHarness([task1]);

        try {
            engine.ClearCache();
            engine.SetCachedPolicy(
                makeAgentPolicy({
                    AgentID: AGENT_COS,
                    UserID: TEST_USER.ID,
                    DefaultDataAccessMode: 'ReadOnly',
                }),
                provider,
            );

            // 1. Direct human call outside executing agent context succeeds unchanged
            const bulkOp = new TasksBulkUpdateServerOperation();
            const humanRes = await bulkOp.ExecuteServer(
                { TaskIDs: [TASK_1], Priority: 'High' },
                { provider, user: TEST_USER, emitProgress: () => {} },
            );
            expect(humanRes.Success).toBe(true);
            expect(task1.Priority).toBe('High');

            // 2. Executing agent under ReadOnly -> [POLICY_DENIED] across all 3 write ops
            await engine.RunWithExecutingAgentContext(AGENT_COS, async () => {
                const bulkBlocked = await bulkOp.ExecuteServer(
                    { TaskIDs: [TASK_1], Priority: 'Low' },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(bulkBlocked.Success).toBe(false);
                expect(bulkBlocked.ErrorMessage).toContain('[POLICY_DENIED]');
                expect(task1.Priority).toBe('High');

                const instOp = new TasksInstantiateTemplateServerOperation();
                const instBlocked = await instOp.ExecuteServer(
                    { TemplateID: TEMPLATE_1, StartDate: '2026-12-01' },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(instBlocked.Success).toBe(false);
                expect(instBlocked.ErrorMessage).toContain('[POLICY_DENIED]');

                const recurOp = new TasksRunRecurringPlaybooksServerOperation();
                const recurBlocked = await recurOp.ExecuteServer(
                    { TemplateID: TEMPLATE_1, AnchorDate: '2026-12-01', PeriodKey: '2026-12', DryRun: false },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(recurBlocked.Success).toBe(false);
                expect(recurBlocked.ErrorMessage).toContain('[POLICY_DENIED]');

                // DryRun: true uses Read operation and is permitted under ReadOnly
                const dryAllowed = await recurOp.ExecuteServer(
                    { TemplateID: TEMPLATE_1, AnchorDate: '2026-12-01', PeriodKey: '2026-12', DryRun: true },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(dryAllowed.Success).toBe(true);
                expect(dryAllowed.Output?.DryRun).toBe(true);
            });
        } finally {
            engine.ClearCache();
            runViewSpy.mockRestore();
        }
    });

    it('blocks bulk and non-DryRun rollover mutations with [APPROVAL_REQUIRED] when RequireApprovalForDestructiveActions is enabled, and succeeds when disabled', async () => {
        const task1 = makeMockTask(TASK_1);
        const { provider, runViewSpy } = makeBulkHarness([task1]);

        try {
            engine.ClearCache();
            engine.SetCachedPolicy(
                makeAgentPolicy({
                    AgentID: AGENT_COS,
                    UserID: TEST_USER.ID,
                    DefaultDataAccessMode: 'UserCeiling',
                    RequireApprovalForDestructiveActions: true,
                }),
                provider,
            );

            const bulkOp = new TasksBulkUpdateServerOperation();
            const recurOp = new TasksRunRecurringPlaybooksServerOperation();

            await engine.RunWithExecutingAgentContext(AGENT_COS, async () => {
                const bulkApproval = await bulkOp.ExecuteServer(
                    { TaskIDs: [TASK_1], Status: 'Completed' },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(bulkApproval.Success).toBe(false);
                expect(bulkApproval.ErrorMessage).toContain('[APPROVAL_REQUIRED]');

                const recurApproval = await recurOp.ExecuteServer(
                    { TemplateID: TEMPLATE_1, AnchorDate: '2026-12-01', PeriodKey: '2026-12', DryRun: false },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(recurApproval.Success).toBe(false);
                expect(recurApproval.ErrorMessage).toContain('[APPROVAL_REQUIRED]');
            });

            // Once RequireApprovalForDestructiveActions is false, agent bulk update succeeds cleanly
            engine.SetCachedPolicy(
                makeAgentPolicy({
                    AgentID: AGENT_COS,
                    UserID: TEST_USER.ID,
                    DefaultDataAccessMode: 'UserCeiling',
                    RequireApprovalForDestructiveActions: false,
                }),
                provider,
            );

            await engine.RunWithExecutingAgentContext(AGENT_COS, async () => {
                const bulkOk = await bulkOp.ExecuteServer(
                    { TaskIDs: [TASK_1], Priority: 'Critical' },
                    { provider, user: TEST_USER, emitProgress: () => {} },
                );
                expect(bulkOk.Success).toBe(true);
                expect(task1.Priority).toBe('Critical');
            });
        } finally {
            engine.ClearCache();
            runViewSpy.mockRestore();
        }
    });
});

describe('TasksGetMyDayServerOperation', () => {
    const USER_UUID = '10000000-0000-4000-8000-000000000001';
    const OTHER_USER_UUID = '10000000-0000-4000-8000-000000000099';
    const ROLE_UUID = '20000000-0000-4000-8000-000000000002';
    const PERSON_CALLER = '30000000-0000-4000-8000-000000000003';
    const TYPE_GENERAL = '40000000-0000-4000-8000-000000000004';
    const TYPE_APPROVAL = '40000000-0000-4000-8000-000000000005';
    const TYPE_PLANNING = '40000000-0000-4000-8000-000000000006';
    const AGENT_COS = 'c0500000-0000-4000-8000-000000000001';

    function makeGetMyDayUser(overrides: Partial<{
        ID: string;
        Email: string;
        LinkedEntityID: string;
        LinkedEntityRecordID: string;
        UserRoles: Array<{ RoleID: string }>;
    }> = {}): UserInfo {
        const provider = makeTestProvider({});
        const user = new UserInfo(provider, {
            ID: overrides.ID ?? USER_UUID,
            Name: 'Sarah Connor',
            Email: overrides.Email ?? 'sarah@example.com',
            UserRoles: overrides.UserRoles ?? [{ RoleID: ROLE_UUID }],
        });
        if (overrides.LinkedEntityID) {
            user.LinkedEntityID = Number(overrides.LinkedEntityID);
            Reflect.set(user, 'LinkedEntityID', overrides.LinkedEntityID);
        }
        if (overrides.LinkedEntityRecordID) {
            Reflect.set(user, 'LinkedEntityRecordID', overrides.LinkedEntityRecordID);
        }
        return user;
    }

    function makeGetMyDayProvider(
        runViewImpl: (params: RunViewParams) => Promise<RunViewResult>,
        options: { includeRunViews?: boolean } = {},
    ): {
        provider: IMetadataProvider;
        runViewCalls: RunViewParams[];
        runViewsCalls: RunViewParams[][];
        runViewSpy: ReturnType<typeof vi.spyOn>;
    } {
        const runViewCalls: RunViewParams[] = [];
        const runViewsCalls: RunViewParams[][] = [];
        const makeEntityMeta = (id: string, name: string): EntityInfo =>
            Object.assign(Object.create(Object.prototype) as EntityInfo, {
                ID: id,
                Name: name,
                ParentChain: [],
            });
        const peopleEntity = makeEntityMeta(PERSON_ENTITY_ID, 'MJ_BizApps_Common: People');
        const rolesEntity = makeEntityMeta(ROLE_ENTITY_ID, 'MJ: Roles');
        const tasksEntity = makeEntityMeta('66666666-6666-4666-8666-666666666668', 'MJ_BizApps_Tasks: Tasks');

        const baseProvider: Partial<IMetadataProvider & IRunViewProvider> = {
            Entities: [peopleEntity, rolesEntity, tasksEntity],
            EntityByID: (id: string) => [peopleEntity, rolesEntity, tasksEntity].find((e) => e.ID === id),
            EntityByName: (name: string) => [peopleEntity, rolesEntity, tasksEntity].find((e) => e.Name === name),
            RunView: async <T>(params: RunViewParams): Promise<RunViewResult<T>> => {
                runViewCalls.push(params);
                return (await runViewImpl(params)) as RunViewResult<T>;
            },
        };

        if (options.includeRunViews !== false) {
            baseProvider.RunViews = async <T>(paramsList: RunViewParams[]): Promise<RunViewResult<T>[]> => {
                runViewsCalls.push(paramsList);
                return Promise.all(paramsList.map((p) => runViewImpl(p))) as Promise<RunViewResult<T>[]>;
            };
        }

        const provider = baseProvider as IMetadataProvider;
        const rv = new RunView(provider as IRunViewProvider);
        vi.spyOn(rv, 'RunView').mockImplementation(async (params: RunViewParams) => {
            runViewCalls.push(params);
            return runViewImpl(params);
        });
        if (options.includeRunViews !== false) {
            vi.spyOn(rv, 'RunViews').mockImplementation(async (paramsList: RunViewParams[]) => {
                runViewsCalls.push(paramsList);
                return Promise.all(paramsList.map((p) => runViewImpl(p)));
            });
        }
        const runViewSpy = vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(rv);

        return { provider, runViewCalls, runViewsCalls, runViewSpy };
    }

    it('registers TasksGetMyDayServerOperation in MJGlobal ClassFactory under TASKS_GET_MY_DAY_OP_KEY', () => {
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseRemotableOperation, TASKS_GET_MY_DAY_OP_KEY);
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(TasksGetMyDayServerOperation);
    });

    it('computes deterministic ApprovalsWaitingOnMe, Overdue, DueToday, Upcoming, WaitingOnOthers, UrgencyCounts, CallerPersonID, ResolvedOrganization, and AsOfIso via batched RunViews', async () => {
        const now = new Date();
        const startToday = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 0, 0, 0, 0));
        const yesterdayIso = new Date(startToday.getTime() - 24 * 60 * 60 * 1000).toISOString();
        const todayIso = new Date(startToday.getTime() + 12 * 60 * 60 * 1000).toISOString();
        const twoDaysIso = new Date(startToday.getTime() + 2 * 24 * 60 * 60 * 1000).toISOString();
        const beyondHorizonIso = new Date(startToday.getTime() + 25 * 24 * 60 * 60 * 1000).toISOString();

        const TASK_APPROVAL = '11111111-1111-4111-8111-000000000001';
        const TASK_OVERDUE = '11111111-1111-4111-8111-000000000002';
        const TASK_TODAY = '11111111-1111-4111-8111-000000000003';
        const TASK_UPCOMING = '11111111-1111-4111-8111-000000000004';
        const TASK_DELEGATED = '11111111-1111-4111-8111-000000000005';
        const TASK_BLOCKED_UNSCHEDULED = '11111111-1111-4111-8111-000000000006';
        const TASK_PLANNING_OKR = '11111111-1111-4111-8111-000000000007';
        const TASK_FAR_FUTURE = '11111111-1111-4111-8111-000000000008';

        const { provider, runViewCalls, runViewsCalls, runViewSpy } = makeGetMyDayProvider(async (params) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return makeRunViewResult([{ ID: PERSON_CALLER, LinkedUserID: USER_UUID }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                if (params.ExtraFilter?.includes('TaskID IN')) {
                    return makeRunViewResult([{ TaskID: TASK_DELEGATED }]);
                }
                return makeRunViewResult([
                    { TaskID: TASK_APPROVAL },
                    { TaskID: TASK_OVERDUE },
                    { TaskID: TASK_TODAY },
                    { TaskID: TASK_UPCOMING },
                ]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return makeRunViewResult([
                    { ID: TYPE_GENERAL, Name: 'General', Code: 'GENERAL', IsApproval: false, ExtensionEntity: null },
                    { ID: TYPE_APPROVAL, Name: 'Approval Request', Code: 'APPROVAL_REQUEST', IsApproval: true, ExtensionEntity: null },
                    { ID: TYPE_PLANNING, Name: 'Priority Objective', Code: 'PRIORITY_OBJECTIVE', IsApproval: false, ExtensionEntity: 'MJ_BizApps_Planning: Objectives' },
                ]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return makeRunViewResult([
                    {
                        ID: TASK_APPROVAL,
                        Name: 'Approve vendor SOW',
                        Status: 'Open',
                        Priority: 'High',
                        Visibility: 'Organization',
                        DueAt: todayIso,
                        PercentComplete: 0,
                        TypeID: TYPE_APPROVAL,
                        Type: 'Approval Request',
                        Category: 'Procurement',
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: 'OnTrack',
                        PredictedSLARiskBand: 'High',
                        CreatedByPersonID: PERSON_OLD,
                    },
                    {
                        ID: TASK_OVERDUE,
                        Name: 'Close audit finding',
                        Status: 'InProgress',
                        Priority: 'Critical',
                        Visibility: 'Team',
                        DueAt: yesterdayIso,
                        PercentComplete: 50,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: 'AtRisk',
                        PredictedSLARiskBand: 'Critical',
                        CreatedByPersonID: PERSON_CALLER,
                    },
                    {
                        ID: TASK_TODAY,
                        Name: 'Deliver client brief',
                        Status: 'Open',
                        Priority: 'Medium',
                        Visibility: 'Team',
                        DueAt: todayIso,
                        PercentComplete: 10,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: 'OnTrack',
                        PredictedSLARiskBand: 'Low',
                        CreatedByPersonID: PERSON_CALLER,
                    },
                    {
                        ID: TASK_UPCOMING,
                        Name: 'Prepare Q4 review',
                        Status: 'Open',
                        Priority: 'Medium',
                        Visibility: 'Team',
                        DueAt: twoDaysIso,
                        PercentComplete: 0,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: 'OnTrack',
                        PredictedSLARiskBand: null,
                        PredictedSLABreachProbability: 0.72,
                        CreatedByPersonID: PERSON_CALLER,
                    },
                    {
                        ID: TASK_DELEGATED,
                        Name: 'Delegated legal check',
                        Status: 'Open',
                        Priority: 'Low',
                        Visibility: 'Team',
                        DueAt: twoDaysIso,
                        PercentComplete: 0,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: null,
                        PredictedSLARiskBand: null,
                        CreatedByPersonID: PERSON_CALLER,
                    },
                    {
                        ID: TASK_BLOCKED_UNSCHEDULED,
                        Name: 'Blocked waiting on credentials',
                        Status: 'Blocked',
                        Priority: 'High',
                        Visibility: 'Private',
                        DueAt: null,
                        PercentComplete: 20,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: 'Pending external IAM approval',
                        HealthStatus: 'OffTrack',
                        PredictedSLARiskBand: null,
                        CreatedByPersonID: PERSON_CALLER,
                    },
                    {
                        ID: TASK_PLANNING_OKR,
                        Name: 'Legacy OKR Objective',
                        Status: 'Open',
                        Priority: 'High',
                        Visibility: 'Organization',
                        DueAt: yesterdayIso,
                        PercentComplete: 0,
                        TypeID: TYPE_PLANNING,
                        Type: 'Priority Objective',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: null,
                        PredictedSLARiskBand: null,
                        CreatedByPersonID: PERSON_CALLER,
                    },
                    {
                        ID: TASK_FAR_FUTURE,
                        Name: 'Outside 7-day horizon',
                        Status: 'Open',
                        Priority: 'Low',
                        Visibility: 'Team',
                        DueAt: beyondHorizonIso,
                        PercentComplete: 0,
                        TypeID: TYPE_GENERAL,
                        Type: 'General',
                        Category: null,
                        OrganizationID: ORG_1,
                        Organization: 'Acme Enterprise Corp',
                        ParentID: null,
                        BlockedReason: null,
                        HealthStatus: null,
                        PredictedSLARiskBand: null,
                        CreatedByPersonID: PERSON_CALLER,
                    },
                ]);
            }
            return makeRunViewResult([]);
        });

        try {
            const user = makeGetMyDayUser();
            const res = await DispatchRemoteOperationInProcess(
                TASKS_GET_MY_DAY_OP_KEY,
                { HorizonDays: 7, MaxItems: 10 },
                { user },
                provider,
            );

            expect(res.Success).toBe(true);
            const out = res.Output as Awaited<ReturnType<TasksGetMyDayServerOperation['Execute']>>['Output'];
            expect(out).toBeDefined();
            expect(out!.CallerPersonID).toBe(PERSON_CALLER);
            expect(out!.ResolvedOrganization).toBeNull();
            expect(new Date(out!.AsOfIso).toISOString()).toBe(out!.AsOfIso);

            // Batched RunViews executed for [Task Assignments, Task Types] and ResultType: 'simple' used throughout.
            // Exclude MJ core's dispatch-layer governance catalog lookup (`MJ: Remote Operations`), which
            // RemoteOperationEngineBase loads as `entity_object` during DispatchRemoteOperationInProcess on MJ next.
            expect(runViewsCalls.length).toBeGreaterThanOrEqual(1);
            expect(runViewsCalls[0].map((q) => q.EntityName)).toEqual([
                'MJ_BizApps_Tasks: Task Assignments',
                'MJ_BizApps_Tasks: Task Types',
            ]);
            const operationQueries = [...runViewCalls, ...runViewsCalls.flat()].filter(
                (q) => q.EntityName !== 'MJ: Remote Operations',
            );
            expect(operationQueries.length).toBeGreaterThanOrEqual(4);
            for (const q of operationQueries) {
                expect(q.ResultType).toBe('simple');
            }

            expect(out!.ApprovalsWaitingOnMe.map((t) => t.ID)).toEqual([TASK_APPROVAL]);
            expect(out!.ApprovalsWaitingOnMe[0].IsApproval).toBe(true);
            expect(out!.ApprovalsWaitingOnMe[0].DeepLink).toContain(TASK_APPROVAL);

            expect(out!.Overdue.map((t) => t.ID)).toEqual([TASK_OVERDUE]);
            expect(out!.DueToday.map((t) => t.ID)).toEqual([TASK_APPROVAL, TASK_TODAY]);
            expect(out!.Upcoming.map((t) => t.ID)).toEqual([TASK_UPCOMING]);
            expect(out!.WaitingOnOthers.map((t) => t.ID)).toEqual([TASK_DELEGATED]);

            expect(out!.UrgencyCounts).toEqual({
                Overdue: 1,
                DueToday: 2,
                Upcoming: 1,
                Blocked: 1,
                WaitingOnOthers: 1,
                PendingApprovals: 1,
                SlaAtRisk: 3, // TASK_APPROVAL (High), TASK_OVERDUE (Critical), TASK_UPCOMING (0.72 >= 0.65)
            });
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('enforces enforceAgentPolicyForTasksRemoteOp Read check on MJ_BizApps_Tasks: Tasks before executing any RunView queries', async () => {
        const engine = AgentUserPolicyEngine.Instance;
        const { provider, runViewCalls, runViewsCalls, runViewSpy } = makeGetMyDayProvider(async () =>
            makeRunViewResult([]),
        );
        const user = makeGetMyDayUser();

        try {
            engine.ClearCache();
            engine.SetCachedPolicy(
                makeAgentPolicy({
                    AgentID: AGENT_COS,
                    UserID: user.ID,
                    DefaultDataAccessMode: 'Custom',
                    EntityAccessRules: JSON.stringify([
                        { entityPattern: 'MJ_BizApps_Tasks: Tasks', access: 'Deny' },
                    ]),
                    EntityAccessRulesObject: [{ entityPattern: 'MJ_BizApps_Tasks: Tasks', access: 'Deny' }],
                }),
                provider,
            );

            const op = new TasksGetMyDayServerOperation();
            await engine.RunWithExecutingAgentContext(AGENT_COS, async () => {
                const blocked = await op.ExecuteServer(
                    { HorizonDays: 7, MaxItems: 10 },
                    { provider, user, emitProgress: () => {} },
                );
                expect(blocked.Success).toBe(false);
                expect(blocked.ErrorMessage).toContain('[POLICY_DENIED]');
                expect(runViewCalls).toHaveLength(0);
                expect(runViewsCalls).toHaveLength(0);
            });

            // Also verify ActionPolicyRules denial blocks before querying
            engine.SetCachedPolicy(
                makeAgentPolicy({
                    AgentID: AGENT_COS,
                    UserID: user.ID,
                    DefaultDataAccessMode: 'ReadOnly',
                    ActionPolicyRules: JSON.stringify([
                        { actionPattern: 'BizAppsTasks.GetMyDay', policy: 'Deny' },
                    ]),
                    ActionPolicyRulesObject: [
                        { actionPattern: 'BizAppsTasks.GetMyDay', policy: 'Deny' },
                    ],
                }),
                provider,
            );

            await engine.RunWithExecutingAgentContext(AGENT_COS, async () => {
                const actionDenied = await op.ExecuteServer(
                    { HorizonDays: 7, MaxItems: 10 },
                    { provider, user, emitProgress: () => {} },
                );
                expect(actionDenied.Success).toBe(false);
                expect(actionDenied.ErrorMessage).toContain('[POLICY_DENIED]');
                expect(runViewCalls).toHaveLength(0);
                expect(runViewsCalls).toHaveLength(0);
            });
        } finally {
            engine.ClearCache();
            runViewSpy.mockRestore();
        }
    });

    it('returns structured NO_PERSON_RECORD failure when caller Person is missing and supports email fallback safely', async () => {
        const { provider, runViewSpy } = makeGetMyDayProvider(async (params) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                // Only match a Person owned by a DIFFERENT user so email fallback refuses hijacking
                if (params.ExtraFilter?.includes('Email')) {
                    return makeRunViewResult([{ ID: PERSON_OLD, LinkedUserID: OTHER_USER_UUID }]);
                }
                return makeRunViewResult([]);
            }
            return makeRunViewResult([]);
        });

        try {
            const op = new TasksGetMyDayServerOperation();
            const user = makeGetMyDayUser();
            const res = await op.ExecuteServer(
                {},
                { provider, user, emitProgress: () => {} },
            );
            expect(res.Success).toBe(false);
            expect(res.ResultCode).toBe('NO_PERSON_RECORD');
            expect(res.ErrorMessage).toContain('People');
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('resolves OrganizationID and OrganizationName, filters tasks, and returns NOT_FOUND / VALIDATION_ERROR / AMBIGUOUS cleanly', async () => {
        const orgs: Array<{ ID: string; Name: string }> = [
            { ID: ORG_1, Name: 'Acme Enterprise Corp' },
            { ID: ORG_2, Name: 'Acme Labs' },
        ];
        const { provider, runViewCalls, runViewSpy } = makeGetMyDayProvider(async (params) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return makeRunViewResult([{ ID: PERSON_CALLER, LinkedUserID: USER_UUID }]);
            }
            if (params.EntityName === 'MJ_BizApps_Common: Organizations') {
                if (params.ExtraFilter?.includes(ORG_1)) {
                    return makeRunViewResult([orgs[0]]);
                }
                if (params.ExtraFilter?.includes('Unknown')) {
                    return makeRunViewResult([]);
                }
                if (params.ExtraFilter?.includes('Acme Enterprise')) {
                    return makeRunViewResult([orgs[0]]);
                }
                if (params.ExtraFilter?.includes("'Acme'") || params.ExtraFilter?.includes('Acme')) {
                    return makeRunViewResult(orgs);
                }
                return makeRunViewResult([]);
            }
            return makeRunViewResult([]);
        });

        try {
            const op = new TasksGetMyDayServerOperation();
            const user = makeGetMyDayUser();

            // 1. Valid OrganizationID
            const byId = await op.ExecuteServer({ OrganizationID: ORG_1 }, { provider, user, emitProgress: () => {} });
            expect(byId.Success).toBe(true);
            expect(byId.Output?.ResolvedOrganization).toEqual({ ID: ORG_1, Name: 'Acme Enterprise Corp' });
            const taskCall = runViewCalls.find((c) => c.EntityName === 'MJ_BizApps_Tasks: Tasks');
            expect(taskCall?.ExtraFilter).toContain(`OrganizationID = '${ORG_1}'`);

            // 2. Invalid OrganizationID UUID
            const badUuid = await op.ExecuteServer({ OrganizationID: 'not-a-uuid' }, { provider, user, emitProgress: () => {} });
            expect(badUuid.Success).toBe(false);
            expect(badUuid.ResultCode).toBe('VALIDATION_ERROR');

            // 3. Unknown OrganizationID
            const missingId = await op.ExecuteServer(
                { OrganizationID: '99999999-9999-4999-8999-999999999991' },
                { provider, user, emitProgress: () => {} },
            );
            expect(missingId.Success).toBe(false);
            expect(missingId.ResultCode).toBe('NOT_FOUND');

            // 4. Exact OrganizationName
            const byName = await op.ExecuteServer(
                { OrganizationName: 'Acme Enterprise Corp' },
                { provider, user, emitProgress: () => {} },
            );
            expect(byName.Success).toBe(true);
            expect(byName.Output?.ResolvedOrganization).toEqual({ ID: ORG_1, Name: 'Acme Enterprise Corp' });

            // 5. Unknown OrganizationName
            const unknownName = await op.ExecuteServer(
                { OrganizationName: 'Unknown Corp' },
                { provider, user, emitProgress: () => {} },
            );
            expect(unknownName.Success).toBe(false);
            expect(unknownName.ResultCode).toBe('NOT_FOUND');

            // 6. Ambiguous OrganizationName
            const ambigName = await op.ExecuteServer(
                { OrganizationName: 'Acme' },
                { provider, user, emitProgress: () => {} },
            );
            expect(ambigName.Success).toBe(false);
            expect(ambigName.ResultCode).toBe('AMBIGUOUS');
        } finally {
            runViewSpy.mockRestore();
        }
    });

    it('clamps HorizonDays and MaxItems bounds (negative, zero, extreme, omitted) while preserving pre-truncation UrgencyCounts', async () => {
        const now = new Date();
        const startToday = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 0, 0, 0, 0));
        const inTwoDaysIso = new Date(startToday.getTime() + 2 * 24 * 60 * 60 * 1000).toISOString();
        const inTwentyDaysIso = new Date(startToday.getTime() + 20 * 24 * 60 * 60 * 1000).toISOString();
        const yesterdayIso = new Date(startToday.getTime() - 24 * 60 * 60 * 1000).toISOString();

        const TASK_A = '11111111-1111-4111-8111-000000000011';
        const TASK_B = '11111111-1111-4111-8111-000000000012';
        const TASK_C = '11111111-1111-4111-8111-000000000013';
        const TASK_D = '11111111-1111-4111-8111-000000000014';

        const { provider, runViewSpy } = makeGetMyDayProvider(async (params) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return makeRunViewResult([{ ID: PERSON_CALLER, LinkedUserID: USER_UUID }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return makeRunViewResult([
                    { TaskID: TASK_A },
                    { TaskID: TASK_B },
                    { TaskID: TASK_C },
                    { TaskID: TASK_D },
                ]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return makeRunViewResult([{ ID: TYPE_GENERAL, Name: 'General', Code: 'GENERAL', IsApproval: false }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return makeRunViewResult([
                    { ID: TASK_A, Name: 'Overdue 1', Status: 'Open', Priority: 'High', DueAt: yesterdayIso, PercentComplete: 0, TypeID: TYPE_GENERAL, Type: 'General', Category: null, OrganizationID: null, Organization: null, ParentID: null, BlockedReason: null, HealthStatus: null, CreatedByPersonID: PERSON_CALLER },
                    { ID: TASK_B, Name: 'Overdue 2', Status: 'Open', Priority: 'Medium', DueAt: yesterdayIso, PercentComplete: 0, TypeID: TYPE_GENERAL, Type: 'General', Category: null, OrganizationID: null, Organization: null, ParentID: null, BlockedReason: null, HealthStatus: null, CreatedByPersonID: PERSON_CALLER },
                    { ID: TASK_C, Name: 'Upcoming 2d', Status: 'Open', Priority: 'Medium', DueAt: inTwoDaysIso, PercentComplete: 0, TypeID: TYPE_GENERAL, Type: 'General', Category: null, OrganizationID: null, Organization: null, ParentID: null, BlockedReason: null, HealthStatus: null, CreatedByPersonID: PERSON_CALLER },
                    { ID: TASK_D, Name: 'Upcoming 20d', Status: 'Open', Priority: 'Low', DueAt: inTwentyDaysIso, PercentComplete: 0, TypeID: TYPE_GENERAL, Type: 'General', Category: null, OrganizationID: null, Organization: null, ParentID: null, BlockedReason: null, HealthStatus: null, CreatedByPersonID: PERSON_CALLER },
                ]);
            }
            return makeRunViewResult([]);
        });

        try {
            const op = new TasksGetMyDayServerOperation();
            const user = makeGetMyDayUser();
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();

            // 1. Negative HorizonDays (-10 -> clamped to 1) & MaxItems: 0 (clamped to 1)
            const lowRes = await op.ExecuteServer(
                { HorizonDays: -10, MaxItems: 0 },
                { provider, user, emitProgress: () => {} },
            );
            expect(lowRes.Success).toBe(true);
            expect(lowRes.Output?.Overdue).toHaveLength(1); // truncated to MaxItems=1
            expect(lowRes.Output?.UrgencyCounts.Overdue).toBe(2); // pre-truncation total
            expect(lowRes.Output?.Upcoming).toHaveLength(0); // 2d and 20d both outside clamped 1d horizon

            // 2. Excessively large HorizonDays (999 -> clamped to BriefingMaxHorizonDays=30) includes 20d task
            const highRes = await op.ExecuteServer(
                { HorizonDays: limits.RunawayGuards.BriefingMaxHorizonDays + 500, MaxItems: 999 },
                { provider, user, emitProgress: () => {} },
            );
            expect(highRes.Success).toBe(true);
            expect(highRes.Output?.Upcoming.map((t) => t.ID)).toEqual([TASK_C, TASK_D]);
            expect(highRes.Output?.UrgencyCounts.Upcoming).toBe(2);

            // 3. Omitted defaults -> uses DefaultBriefingHorizonDays (7d -> includes 2d, excludes 20d)
            const defaultRes = await op.ExecuteServer(
                {},
                { provider, user, emitProgress: () => {} },
            );
            expect(defaultRes.Success).toBe(true);
            expect(defaultRes.Output?.Upcoming.map((t) => t.ID)).toEqual([TASK_C]);
            expect(defaultRes.Output?.Overdue).toHaveLength(2);
        } finally {
            runViewSpy.mockRestore();
        }
    });
});
