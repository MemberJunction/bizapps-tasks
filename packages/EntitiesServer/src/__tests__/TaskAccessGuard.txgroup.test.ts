/**
 * TransactionGroup support and security invariants for `TaskAccessGuard` (`VerifyTasksReadable`,
 * `CheckTaskChildAccess`, `TaskEntityServer`, `TaskDependencyEntityServer`, `TaskLinkEntityServer`).
 *
 * Verifies that creating a multi-level task hierarchy (Epic -> Phase -> Slice -> Leaf) alongside
 * `TaskDependency` and `TaskLink` rows in a single `TransactionGroup` succeeds for non-System users,
 * while strictly refusing saved tasks, cross-group tasks, cross-user tasks, non-Task entities,
 * self-parenting, and completed/failed transaction groups.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { TransactionGroupBase as RealTransactionGroupBase, TransactionItem as RealTransactionItem, UserInfo } from '@memberjunction/core';

const USER_A_ID = '10000000-0000-4000-8000-000000000011';
const USER_B_ID = '10000000-0000-4000-8000-000000000012';
const PERSON_A_ID = '20000000-0000-4000-8000-000000000011';
const PERSON_B_ID = '20000000-0000-4000-8000-000000000012';
const SYSTEM_ID = '10000000-0000-4000-8000-0000000000AA';

const EPIC_ID = '31000000-0000-4000-8000-000000000001';
const PHASE_ID = '31000000-0000-4000-8000-000000000002';
const SLICE_1_ID = '31000000-0000-4000-8000-000000000003';
const SLICE_2_ID = '31000000-0000-4000-8000-000000000004';
const LEAF_ID = '31000000-0000-4000-8000-000000000005';
const EXISTING_PRIVATE_TASK_A = '31000000-0000-4000-8000-000000000099';
const ORDINARY_TYPE_ID = '70000000-0000-4000-8000-000000000001';
const LINK_TARGET_ENTITY_ID = '80000000-0000-4000-8000-000000000002';
const LINK_TARGET_RECORD_ID = '81000000-0000-4000-8000-000000000001';
const PEOPLE_ENTITY_ID = '80000000-0000-4000-8000-000000000001';
const TASK_ENTITY_ID = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466';

const USER_A = { ID: USER_A_ID, Name: 'User A', Type: 'User', UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }] } as unknown as UserInfo;
const USER_B = { ID: USER_B_ID, Name: 'User B', Type: 'User', UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }] } as unknown as UserInfo;

const dbState = {
    tasks: new Map<string, { ID: string; VisibleTo: ReadonlySet<string> }>(),
};

function resetDbState(): void {
    dbState.tasks = new Map([
        [EXISTING_PRIVATE_TASK_A, { ID: EXISTING_PRIVATE_TASK_A, VisibleTo: new Set([USER_A_ID]) }],
    ]);
}

function runFakeView(
    params: { EntityName: string; ExtraFilter?: string },
    user?: UserInfo,
): { Success: boolean; Results: unknown[]; ErrorMessage?: string } {
    const filter = params.ExtraFilter ?? '';
    if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
        const userId = user?.ID ?? '';
        const results = [...dbState.tasks.values()].filter(
            (t) => filter.toUpperCase().includes(t.ID.toUpperCase()) && t.VisibleTo.has(userId),
        );
        return { Success: true, Results: results };
    }
    if (params.EntityName === 'MJ_BizApps_Common: People') {
        if (user?.ID === USER_A_ID) return { Success: true, Results: [{ ID: PERSON_A_ID }] };
        if (user?.ID === USER_B_ID) return { Success: true, Results: [{ ID: PERSON_B_ID }] };
        return { Success: true, Results: [] };
    }
    if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
        return { Success: true, Results: [{ ID: ORDINARY_TYPE_ID, IsApproval: false, Code: 'GENERAL' }] };
    }
    return { Success: true, Results: [] };
}

vi.mock('@memberjunction/global', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/global')>()),
    RegisterClass: () => () => {},
}));

vi.mock('@memberjunction/actions', () => ({
    ActionEngineServer: { Instance: { Config: vi.fn(), Actions: [], RunAction: vi.fn() } },
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();

    class FakeValidationResult {
        public Success = true;
        public Errors: Array<{ Source: string; Message: string; Value: unknown }> = [];
    }

    class FakeValidationErrorInfo {
        constructor(
            public Source: string,
            public Message: string,
            public Value: unknown,
            public Type?: string,
        ) {}
    }

    class FakeBaseEntityResult {
        public Success = true;
        public Type: 'create' | 'update' | 'delete' = 'create';
        public Message = '';
        public StartedAt: Date | null = null;
        public EndedAt: Date | null = null;
        public Errors: FakeValidationErrorInfo[] = [];
        public MessageIncludesErrors = false;
        constructor(success?: boolean, message?: string, type?: 'create' | 'update' | 'delete') {
            if (success !== undefined) this.Success = success;
            if (message !== undefined) this.Message = message;
            if (type !== undefined) this.Type = type;
        }
        get CompleteMessage(): string {
            return this.Message || this.Errors.map((e) => e.Message).join('; ');
        }
    }

    const sharedProvider = {
        EntityByID: (id: string) => (id === PEOPLE_ENTITY_ID ? { Name: 'MJ_BizApps_Common: People', ParentChain: [] } : null),
        EntityByName: (name: string) => {
            if (name === 'MJ_BizApps_Tasks: Tasks') return { ID: TASK_ENTITY_ID, Name: 'MJ_BizApps_Tasks: Tasks' };
            if (name === 'MJ_BizApps_Common: People') return { ID: PEOPLE_ENTITY_ID, Name: 'MJ_BizApps_Common: People' };
            return null;
        },
        GetEntityObject: async () => ({
            NewRecord: vi.fn(),
            Load: vi.fn(async () => false),
            Save: vi.fn(async () => true),
            Delete: vi.fn(async () => true),
        }),
        RunView: async (params: { EntityName: string; ExtraFilter?: string }, user?: UserInfo) => runFakeView(params, user),
        RunViews: async (paramsList: Array<{ EntityName: string; ExtraFilter?: string }>, user?: UserInfo) =>
            paramsList.map((p) => runFakeView(p, user)),
    };

    return {
        ...actual,
        BaseEntity: class {},
        BaseEntityResult: FakeBaseEntityResult,
        ValidationResult: FakeValidationResult,
        ValidationErrorInfo: FakeValidationErrorInfo,
        ValidationErrorType: { Failure: 'Failure' },
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: { Provider: sharedProvider },
        RunView: class {
            async RunView(params: { EntityName: string; ExtraFilter?: string }, user?: UserInfo) {
                return runFakeView(params, user);
            }
        },
        WellKnownUserSource: {
            Instance: {
                IsSystemUser: (u: UserInfo | null | undefined) => u?.ID === SYSTEM_ID,
                GetSystemUser: async () => null,
            },
        },
    };
});

vi.mock('@mj-biz-apps/tasks-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-entities')>();
    const core = await import('@memberjunction/core');

    class FakeEntity {
        public ID: string = '99999999-0000-4000-8000-000000000001';
        public IsSaved = false;
        public EntityInfo: { ID?: string; Name: string } = { Name: 'MJ_BizApps_Tasks: Tasks' };
        public ContextCurrentUser: UserInfo | null = USER_A;
        public ProviderToUse = core.Metadata.Provider;
        public RunViewProviderToUse = core.Metadata.Provider;
        public TransactionGroup: RealTransactionGroupBase | null = null;
        public Fields: Array<{ CodeName: string; Name: string; Dirty: boolean; OldValue: unknown; Value: unknown }> = [];
        public ResultHistory: Array<InstanceType<typeof core.BaseEntityResult>> = [];
        public SavedCount = 0;

        public get LatestResult(): InstanceType<typeof core.BaseEntityResult> | null {
            return this.ResultHistory.length > 0 ? this.ResultHistory[this.ResultHistory.length - 1] : null;
        }

        public RegisterResultHistoryEntry(entry: InstanceType<typeof core.BaseEntityResult>): void {
            this.ResultHistory.push(entry);
        }

        public GetFieldByName(name: string) {
            return this.Fields.find((f) => f.CodeName === name || f.Name === name);
        }

        public RegisterEventHandler(): void {}
        public Validate() { return new core.ValidationResult(); }
        public async ValidateAsync() { return new core.ValidationResult(); }

        /**
         * Mirrors MJ `DatabaseProviderBase.Save()`: when `TransactionGroup` is set, validates first
         * and queues a `TransactionItem` without setting `IsSaved = true` until `Submit()`.
         */
        public async Save(): Promise<boolean> {
            const syncRes = this.Validate();
            if (!syncRes.Success) return false;
            const asyncRes = await this.ValidateAsync();
            if (!asyncRes.Success) {
                const entry = new core.BaseEntityResult(
                    false,
                    asyncRes.Errors.map((e) => e.Message).join('; '),
                    this.IsSaved ? 'update' : 'create',
                );
                entry.Errors = asyncRes.Errors;
                this.RegisterResultHistoryEntry(entry);
                return false;
            }
            if (this.TransactionGroup) {
                const opType = this.IsSaved ? 'Update' : 'Create';
                const txItem = new core.TransactionItem(
                    this as unknown as never,
                    opType,
                    'INSERT ...',
                    null,
                    { entityName: this.EntityInfo.Name },
                    () => {},
                );
                this.TransactionGroup.AddTransaction(txItem);
                this.SavedCount++;
                return true;
            }
            this.SavedCount++;
            this.IsSaved = true;
            return true;
        }

        public async Delete(): Promise<boolean> {
            return true;
        }
    }

    class FakeTask extends FakeEntity {
        public override EntityInfo = { ID: TASK_ENTITY_ID, Name: 'MJ_BizApps_Tasks: Tasks' };
        public Name = 'Task';
        public Status = 'Open';
        public Priority = 'Medium';
        public Visibility = 'Team';
        public TypeID: string | null = ORDINARY_TYPE_ID;
        public ParentID: string | null = null;
        public CreatedByPersonID: string | null = null;
        public OrganizationID: string | null = null;
        public TaskTypeStatusID: string | null = null;
        public PercentComplete: number | null = 0;
        public DueAt: Date | null = null;
        public CheckIns = { Items: [] as unknown[] };
        public Decisions = { Items: [] as unknown[] };
        public SubTasks = { Items: [] as unknown[] };
    }

    class FakeTaskDependency extends FakeEntity {
        public override EntityInfo = { Name: 'MJ_BizApps_Tasks: Task Dependencies' };
        public TaskID: string = SLICE_2_ID;
        public DependsOnTaskID: string = SLICE_1_ID;
    }

    class FakeTaskLink extends FakeEntity {
        public override EntityInfo = { Name: 'MJ_BizApps_Tasks: Task Links' };
        public TaskID: string = EPIC_ID;
        public EntityID: string = LINK_TARGET_ENTITY_ID;
        public RecordID: string = LINK_TARGET_RECORD_ID;
    }

    return {
        TASK_ENTITY_NAMES: actual.TASK_ENTITY_NAMES,
        TaskEntity: FakeTask,
        TaskDependencyEntity: FakeTaskDependency,
        mjBizAppsTasksTaskEntity: FakeTask,
        mjBizAppsTasksTaskLinkEntity: FakeTaskLink,
    };
});

const { TransactionGroupBase, TransactionItem, Metadata } = await import('@memberjunction/core');
const { TaskEntityServer } = await import('../TaskEntityServer.js');
const { TaskDependencyEntityServer } = await import('../TaskDependencyEntityServer.js');
const { TaskLinkEntityServer } = await import('../TaskLinkEntityServer.js');
const { VerifyTasksReadable } = await import('../TaskAccessGuard.js');

class TestTransactionGroup extends TransactionGroupBase {
    public forceStatus(status: 'Pending' | 'In Progress' | 'Complete' | 'Failed'): void {
        Reflect.set(this, '_status', status);
    }

    protected override async HandleSubmit() {
        return [];
    }
}

describe('TaskAccessGuard — TransactionGroup pending new task support', () => {
    beforeEach(() => {
        resetDbState();
    });

    it('allows queueing Epic -> Phase -> Slice -> Leaf, TaskDependency, and TaskLink in one TransactionGroup', async () => {
        const txGroup = new TestTransactionGroup();

        const epic = new TaskEntityServer();
        epic.ID = EPIC_ID;
        epic.Name = 'Factory Epic';
        epic.ContextCurrentUser = USER_A;
        epic.TransactionGroup = txGroup;
        expect(await epic.Save()).toBe(true);
        expect(epic.IsSaved).toBe(false);

        const phase = new TaskEntityServer();
        phase.ID = PHASE_ID;
        phase.Name = 'Phase 1';
        phase.ParentID = EPIC_ID;
        phase.ContextCurrentUser = USER_A;
        phase.TransactionGroup = txGroup;
        expect(await phase.Save(), phase.LatestResult?.CompleteMessage).toBe(true);

        const slice1 = new TaskEntityServer();
        slice1.ID = SLICE_1_ID;
        slice1.Name = 'Execution Slice 1';
        slice1.ParentID = PHASE_ID;
        slice1.ContextCurrentUser = USER_A;
        slice1.TransactionGroup = txGroup;
        expect(await slice1.Save(), slice1.LatestResult?.CompleteMessage).toBe(true);

        const slice2 = new TaskEntityServer();
        slice2.ID = SLICE_2_ID;
        slice2.Name = 'Execution Slice 2';
        slice2.ParentID = PHASE_ID.toLowerCase(); // verify case-insensitive UUID match
        slice2.ContextCurrentUser = { ...USER_A, ID: USER_A_ID.toUpperCase() } as UserInfo;
        slice2.TransactionGroup = txGroup;
        expect(await slice2.Save(), slice2.LatestResult?.CompleteMessage).toBe(true);

        const leaf = new TaskEntityServer();
        leaf.ID = LEAF_ID;
        leaf.Name = 'Verification Leaf';
        leaf.ParentID = SLICE_2_ID;
        leaf.ContextCurrentUser = USER_A;
        leaf.TransactionGroup = txGroup;
        expect(await leaf.Save(), leaf.LatestResult?.CompleteMessage).toBe(true);

        const dep = new TaskDependencyEntityServer();
        dep.ID = '44000000-0000-4000-8000-000000000001';
        dep.TaskID = SLICE_2_ID;
        dep.DependsOnTaskID = SLICE_1_ID;
        dep.ContextCurrentUser = USER_A;
        dep.TransactionGroup = txGroup;
        expect(await dep.Save(), dep.LatestResult?.CompleteMessage).toBe(true);

        const link = new TaskLinkEntityServer();
        link.ID = '47000000-0000-4000-8000-000000000001';
        link.TaskID = EPIC_ID;
        link.EntityID = LINK_TARGET_ENTITY_ID;
        link.RecordID = LINK_TARGET_RECORD_ID;
        link.ContextCurrentUser = USER_A;
        link.TransactionGroup = txGroup;
        expect(await link.Save(), link.LatestResult?.CompleteMessage).toBe(true);
    });

    it('refuses a child referencing an already-saved (IsSaved = true) Task queued in the same TransactionGroup', async () => {
        const txGroup = new TestTransactionGroup();

        // User B attempts to smuggle User A's existing private task (IsSaved = true) into txGroup
        const savedTask = new TaskEntityServer();
        savedTask.ID = EXISTING_PRIVATE_TASK_A;
        savedTask.IsSaved = true;
        savedTask.ContextCurrentUser = USER_B;
        savedTask.TransactionGroup = txGroup;
        txGroup.AddTransaction(
            new TransactionItem(
                savedTask as unknown as never,
                'Update',
                'UPDATE ...',
                null,
                { entityName: 'MJ_BizApps_Tasks: Tasks' },
                () => {},
            ),
        );

        const refusal = await VerifyTasksReadable({
            TaskIDs: [EXISTING_PRIVATE_TASK_A],
            User: USER_B,
            RunViewProvider: Metadata.Provider,
            TransactionGroup: txGroup,
            OperationLabel: 'create',
        });
        expect(refusal).toMatch(/not found, or you do not have access/i);

        // Even if OperationType were spoofed as 'Create', IsSaved === true MUST still be refused
        const txGroupSpoofed = new TestTransactionGroup();
        savedTask.TransactionGroup = txGroupSpoofed;
        txGroupSpoofed.AddTransaction(
            new TransactionItem(
                savedTask as unknown as never,
                'Create',
                'INSERT ...',
                null,
                { entityName: 'MJ_BizApps_Tasks: Tasks' },
                () => {},
            ),
        );
        const refusalSpoofed = await VerifyTasksReadable({
            TaskIDs: [EXISTING_PRIVATE_TASK_A],
            User: USER_B,
            RunViewProvider: Metadata.Provider,
            TransactionGroup: txGroupSpoofed,
            OperationLabel: 'create',
        });
        expect(refusalSpoofed).toMatch(/not found, or you do not have access/i);
    });

    it('refuses a child referencing a pending new Task from a different TransactionGroup instance', async () => {
        const txGroupA = new TestTransactionGroup();
        const txGroupB = new TestTransactionGroup();

        const epic = new TaskEntityServer();
        epic.ID = EPIC_ID;
        epic.ContextCurrentUser = USER_A;
        epic.TransactionGroup = txGroupA;
        expect(await epic.Save()).toBe(true);

        const phase = new TaskEntityServer();
        phase.ID = PHASE_ID;
        phase.ParentID = EPIC_ID;
        phase.ContextCurrentUser = USER_A;
        phase.TransactionGroup = txGroupB; // different group!
        expect(await phase.Save()).toBe(false);
        expect(phase.LatestResult?.CompleteMessage).toMatch(/not found, or you do not have access/i);
    });

    it('refuses a child referencing a pending new Task queued for a different ContextCurrentUser', async () => {
        const txGroup = new TestTransactionGroup();

        const epic = new TaskEntityServer();
        epic.ID = EPIC_ID;
        epic.ContextCurrentUser = USER_A;
        epic.TransactionGroup = txGroup;
        expect(await epic.Save()).toBe(true);

        const phaseAsOtherUser = new TaskEntityServer();
        phaseAsOtherUser.ID = PHASE_ID;
        phaseAsOtherUser.ParentID = EPIC_ID;
        phaseAsOtherUser.ContextCurrentUser = USER_B;
        phaseAsOtherUser.TransactionGroup = txGroup;
        expect(await phaseAsOtherUser.Save()).toBe(false);
        expect(phaseAsOtherUser.LatestResult?.CompleteMessage).toMatch(/not found, or you do not have access/i);
    });

    it('refuses a non-Task entity queued in the same TransactionGroup with a matching ID', async () => {
        const txGroup = new TestTransactionGroup();

        const fakeNonTask = {
            ID: EPIC_ID,
            IsSaved: false,
            EntityInfo: { Name: 'MJ_BizApps_Tasks: Task Links' },
            ContextCurrentUser: USER_A,
            TransactionGroup: txGroup,
        };
        txGroup.AddTransaction(
            new TransactionItem(
                fakeNonTask as unknown as never,
                'Create',
                'INSERT ...',
                null,
                { entityName: 'MJ_BizApps_Tasks: Task Links' },
                () => {},
            ),
        );

        const refusal = await VerifyTasksReadable({
            TaskIDs: [EPIC_ID],
            User: USER_A,
            RunViewProvider: Metadata.Provider,
            TransactionGroup: txGroup,
            OperationLabel: 'create',
        });
        expect(refusal).toMatch(/not found, or you do not have access/i);
    });

    it('refuses a pending new Task when TransactionGroup is already Complete or Failed, or OperationLabel is delete', async () => {
        const txGroup = new TestTransactionGroup();

        const epic = new TaskEntityServer();
        epic.ID = EPIC_ID;
        epic.ContextCurrentUser = USER_A;
        epic.TransactionGroup = txGroup;
        expect(await epic.Save()).toBe(true);

        const deleteRefusal = await VerifyTasksReadable({
            TaskIDs: [EPIC_ID],
            User: USER_A,
            RunViewProvider: Metadata.Provider,
            TransactionGroup: txGroup,
            OperationLabel: 'delete',
        });
        expect(deleteRefusal).toMatch(/not found, or you do not have access/i);

        txGroup.forceStatus('Complete');
        const completeRefusal = await VerifyTasksReadable({
            TaskIDs: [EPIC_ID],
            User: USER_A,
            RunViewProvider: Metadata.Provider,
            TransactionGroup: txGroup,
            OperationLabel: 'create',
        });
        expect(completeRefusal).toMatch(/not found, or you do not have access/i);

        txGroup.forceStatus('Failed');
        const failedRefusal = await VerifyTasksReadable({
            TaskIDs: [EPIC_ID],
            User: USER_A,
            RunViewProvider: Metadata.Provider,
            TransactionGroup: txGroup,
            OperationLabel: 'create',
        });
        expect(failedRefusal).toMatch(/not found, or you do not have access/i);
    });
});
