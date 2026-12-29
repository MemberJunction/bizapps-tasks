/**
 * Cross-user RLS write, blind-delete, reparenting, spoofed-OldValues, and parent-hijack
 * security tests across `TaskEntityServer` and every task-scoped child entity server class.
 *
 * Simulates a realistic multi-user database where `RunView` against `MJ_BizApps_Tasks: Tasks`
 * enforces `Tasks: Visible Tasks` RLS per acting user:
 * - User A (UI-only): owns `PRIVATE_TASK_A` (Private) and `TEAM_TASK_A` (Team).
 * - User B (UI-only): owns `PRIVATE_TASK_B` (Private); has zero visibility into User A's tasks.
 * - User C (UI-only): assigned / authorized team member on `TEAM_TASK_A`; no access to `PRIVATE_TASK_A`.
 * - Admin (Owner/Admin): unrestricted visibility into all tasks.
 * - System (`IsSystemActor = true`): server automation actor.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { UserInfo } from '@memberjunction/core';

const USER_A_ID = '10000000-0000-4000-8000-000000000001';
const USER_B_ID = '10000000-0000-4000-8000-000000000002';
const USER_C_ID = '10000000-0000-4000-8000-000000000003';
const ADMIN_ID = '10000000-0000-4000-8000-000000000099';
const SYSTEM_ID = '10000000-0000-4000-8000-0000000000AA';

const PERSON_A_ID = '20000000-0000-4000-8000-000000000001';
const PERSON_B_ID = '20000000-0000-4000-8000-000000000002';
const PERSON_C_ID = '20000000-0000-4000-8000-000000000003';

const PRIVATE_TASK_A = '30000000-0000-4000-8000-000000000001';
const TEAM_TASK_A = '30000000-0000-4000-8000-000000000002';
const PRIVATE_TASK_B = '30000000-0000-4000-8000-000000000003';

const COMMENT_A_ID = '40000000-0000-4000-8000-000000000001';
const COMMENT_B_ID = '40000000-0000-4000-8000-000000000002';
const ASSIGNMENT_A_ID = '41000000-0000-4000-8000-000000000001';
const ACTIVITY_A_ID = '42000000-0000-4000-8000-000000000001';
const TAG_LINK_A_ID = '43000000-0000-4000-8000-000000000001';
const DEPENDENCY_A_ID = '44000000-0000-4000-8000-000000000001';
const CHECKIN_A_ID = '45000000-0000-4000-8000-000000000001';
const RISK_A_ID = '46000000-0000-4000-8000-000000000001';
const LINK_A_ID = '47000000-0000-4000-8000-000000000001';
const DECISION_A_ID = '48000000-0000-4000-8000-000000000001';
const AGENT_RUN_LINK_A_ID = '49000000-0000-4000-8000-000000000001';
const TIMER_A_ID = '4A000000-0000-4000-8000-000000000001';
const NOTIF_LOG_A_ID = '4B000000-0000-4000-8000-000000000001';
const TIME_ENTRY_A_ID = '4C000000-0000-4000-8000-000000000001';
const TIME_ENTRY_B_ID = '4C000000-0000-4000-8000-000000000002';
const TIME_ENTRY_LINK_A_ID = '4D000000-0000-4000-8000-000000000001';
const WORK_REPORT_B_ID = '4E000000-0000-4000-8000-000000000002';
const AGENT_RUN_B_ID = '50000000-0000-4000-8000-000000000002';
const TAG_ID = '60000000-0000-4000-8000-000000000001';
const ORDINARY_TYPE_ID = '70000000-0000-4000-8000-000000000001';
const PEOPLE_ENTITY_ID = '80000000-0000-4000-8000-000000000001';
const ORDINARY_LINK_ENTITY_ID = '80000000-0000-4000-8000-000000000002';
const APP_ID = '90000000-0000-4000-8000-000000000001';

const USER_A = { ID: USER_A_ID, Name: 'User A', Type: 'User', UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }] } as unknown as UserInfo;
const USER_B = { ID: USER_B_ID, Name: 'User B', Type: 'User', UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }] } as unknown as UserInfo;
const USER_C = { ID: USER_C_ID, Name: 'User C', Type: 'User', UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }] } as unknown as UserInfo;
const ADMIN_USER = { ID: ADMIN_ID, Name: 'Admin', Type: 'Owner', UserRoles: [{ Role: 'Administrator', RoleID: 'role-admin' }] } as unknown as UserInfo;
const SYSTEM_USER = { ID: SYSTEM_ID, Name: 'System', Type: 'Owner', UserRoles: [] } as unknown as UserInfo;

interface TaskRow {
    ID: string;
    Visibility: 'Private' | 'Team';
    CreatedByPersonID: string;
    TypeID: string;
    Status: string;
    VisibleTo: ReadonlySet<string>;
}

const state = {
    failTasksLookup: false,
    timeEntryCountQueried: false,
    canManageTimeEntries: false,
    tasks: new Map<string, TaskRow>(),
    comments: new Map<string, { ID: string; TaskID: string }>(),
    assignments: new Map<string, { ID: string; TaskID: string }>(),
    activities: new Map<string, { ID: string; TaskID: string }>(),
    tagLinks: new Map<string, { ID: string; TaskID: string }>(),
    dependencies: new Map<string, { ID: string; TaskID: string; DependsOnTaskID: string }>(),
    checkIns: new Map<string, { ID: string; TaskID: string }>(),
    risks: new Map<string, { ID: string; TaskID: string }>(),
    links: new Map<string, { ID: string; TaskID: string }>(),
    decisions: new Map<string, { ID: string; TaskID: string }>(),
    agentRunLinks: new Map<string, { ID: string; TaskID: string; AIAgentRunID: string }>(),
    timers: new Map<string, { ID: string; TaskID: string; PersonID: string }>(),
    notifLogs: new Map<string, { ID: string; TaskID: string }>(),
    timeEntries: new Map<string, { ID: string; TaskID: string; PersonID: string }>(),
    timeEntryLinks: new Map<string, { ID: string; TaskTimeEntryID: string }>(),
    workReports: new Map<string, { ID: string; PersonID: string; Status: 'Draft' | 'Submitted' | 'Reviewed' }>(),
};

function resetState(): void {
    state.failTasksLookup = false;
    state.timeEntryCountQueried = false;
    state.canManageTimeEntries = false;
    state.tasks = new Map([
        [PRIVATE_TASK_A, { ID: PRIVATE_TASK_A, Visibility: 'Private', CreatedByPersonID: PERSON_A_ID, TypeID: ORDINARY_TYPE_ID, Status: 'Open', VisibleTo: new Set([USER_A_ID, ADMIN_ID, SYSTEM_ID]) }],
        [TEAM_TASK_A, { ID: TEAM_TASK_A, Visibility: 'Team', CreatedByPersonID: PERSON_A_ID, TypeID: ORDINARY_TYPE_ID, Status: 'Open', VisibleTo: new Set([USER_A_ID, USER_C_ID, ADMIN_ID, SYSTEM_ID]) }],
        [PRIVATE_TASK_B, { ID: PRIVATE_TASK_B, Visibility: 'Private', CreatedByPersonID: PERSON_B_ID, TypeID: ORDINARY_TYPE_ID, Status: 'Open', VisibleTo: new Set([USER_B_ID, ADMIN_ID, SYSTEM_ID]) }],
    ]);
    state.comments = new Map([
        [COMMENT_A_ID, { ID: COMMENT_A_ID, TaskID: PRIVATE_TASK_A }],
        [COMMENT_B_ID, { ID: COMMENT_B_ID, TaskID: PRIVATE_TASK_B }],
    ]);
    state.assignments = new Map([[ASSIGNMENT_A_ID, { ID: ASSIGNMENT_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.activities = new Map([[ACTIVITY_A_ID, { ID: ACTIVITY_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.tagLinks = new Map([[TAG_LINK_A_ID, { ID: TAG_LINK_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.dependencies = new Map([[DEPENDENCY_A_ID, { ID: DEPENDENCY_A_ID, TaskID: PRIVATE_TASK_A, DependsOnTaskID: TEAM_TASK_A }]]);
    state.checkIns = new Map([[CHECKIN_A_ID, { ID: CHECKIN_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.risks = new Map([[RISK_A_ID, { ID: RISK_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.links = new Map([[LINK_A_ID, { ID: LINK_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.decisions = new Map([[DECISION_A_ID, { ID: DECISION_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.agentRunLinks = new Map([[AGENT_RUN_LINK_A_ID, { ID: AGENT_RUN_LINK_A_ID, TaskID: PRIVATE_TASK_A, AIAgentRunID: AGENT_RUN_B_ID }]]);
    state.timers = new Map([[TIMER_A_ID, { ID: TIMER_A_ID, TaskID: PRIVATE_TASK_A, PersonID: PERSON_A_ID }]]);
    state.notifLogs = new Map([[NOTIF_LOG_A_ID, { ID: NOTIF_LOG_A_ID, TaskID: PRIVATE_TASK_A }]]);
    state.timeEntries = new Map([
        [TIME_ENTRY_A_ID, { ID: TIME_ENTRY_A_ID, TaskID: PRIVATE_TASK_A, PersonID: PERSON_A_ID }],
        [TIME_ENTRY_B_ID, { ID: TIME_ENTRY_B_ID, TaskID: PRIVATE_TASK_B, PersonID: PERSON_B_ID }],
    ]);
    state.timeEntryLinks = new Map([[TIME_ENTRY_LINK_A_ID, { ID: TIME_ENTRY_LINK_A_ID, TaskTimeEntryID: TIME_ENTRY_A_ID }]]);
    state.workReports = new Map([[WORK_REPORT_B_ID, { ID: WORK_REPORT_B_ID, PersonID: PERSON_B_ID, Status: 'Draft' }]]);
}

function personForUserId(userId: string | undefined): string | null {
    if (userId === USER_A_ID) return PERSON_A_ID;
    if (userId === USER_B_ID) return PERSON_B_ID;
    if (userId === USER_C_ID) return PERSON_C_ID;
    return null;
}

function matchesFilter(id: string, filter: string | undefined): boolean {
    if (!filter) return true;
    return filter.toUpperCase().includes(id.toUpperCase());
}

/**
 * Simulates DB-layer `RunView`:
 * - `Tasks` enforces `Tasks: Visible Tasks` RLS for the passed `user`.
 * - Child entities intentionally return the DB row WITHOUT relying on child ReadRLS
 *   so tests prove our server guards defeat spoofed `OldValues___` even BEFORE child ReadRLS syncs!
 */
function runFakeView(
    params: { EntityName: string; ExtraFilter?: string },
    user?: UserInfo,
): { Success: boolean; Results: unknown[]; ErrorMessage?: string } {
    const filter = params.ExtraFilter ?? '';
    switch (params.EntityName) {
        case 'MJ_BizApps_Tasks: Tasks': {
            if (state.failTasksLookup) {
                return { Success: false, Results: [], ErrorMessage: 'simulated database failure' };
            }
            const userId = user?.ID ?? '';
            const results = [...state.tasks.values()].filter(
                (t) => matchesFilter(t.ID, filter) && t.VisibleTo.has(userId),
            );
            return { Success: true, Results: results };
        }
        case 'MJ_BizApps_Tasks: Task Comments':
            return { Success: true, Results: [...state.comments.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Assignments':
            return { Success: true, Results: [...state.assignments.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Activities':
            return { Success: true, Results: [...state.activities.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Tag Links':
            return { Success: true, Results: [...state.tagLinks.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Dependencies':
            return {
                Success: true,
                Results: [...state.dependencies.values()].filter(
                    (r) => matchesFilter(r.ID, filter) || (filter.includes('TaskID =') && matchesFilter(r.TaskID, filter)),
                ),
            };
        case 'MJ_BizApps_Tasks: Task Check Ins':
            return { Success: true, Results: [...state.checkIns.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Risk Assessments':
            return { Success: true, Results: [...state.risks.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Links':
            return { Success: true, Results: [...state.links.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Decisions':
            return { Success: true, Results: [...state.decisions.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Agent Runs':
            return {
                Success: true,
                Results: [...state.agentRunLinks.values()].filter(
                    (r) => matchesFilter(r.ID, filter) || (filter.includes('TaskID =') && matchesFilter(r.TaskID, filter)),
                ),
            };
        case 'MJ_BizApps_Tasks: Task Timers':
            return { Success: true, Results: [...state.timers.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Notification Logs':
            return { Success: true, Results: [...state.notifLogs.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Time Entries': {
            if (filter.includes('TaskID=')) {
                state.timeEntryCountQueried = true;
            }
            const results = [...state.timeEntries.values()].filter((r) => matchesFilter(r.ID, filter));
            return { Success: true, Results: results };
        }
        case 'MJ_BizApps_Tasks: Task Time Entry Links':
            return { Success: true, Results: [...state.timeEntryLinks.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Work Reports':
            return { Success: true, Results: [...state.workReports.values()].filter((r) => matchesFilter(r.ID, filter)) };
        case 'MJ_BizApps_Tasks: Task Types':
            return { Success: true, Results: [{ ID: ORDINARY_TYPE_ID, IsApproval: false, RequiresAssigneeDecision: false, Code: 'GENERAL' }] };
        case 'MJ: AI Agent Runs':
            return {
                Success: true,
                Results: [{ ID: AGENT_RUN_B_ID, UserID: USER_B_ID, ParentRunID: null, ParentRunIDPath: null }],
            };
        case 'MJ_BizApps_Common: People': {
            // The filter names the user whose People are wanted (`LinkedUserID = '<user>'`); the reader may be
            // the system user, reading for a caller who cannot read People themselves.
            const wanted = [USER_A_ID, USER_B_ID, USER_C_ID].find((id) => matchesFilter(id, filter)) ?? user?.ID;
            const pid = personForUserId(wanted);
            return { Success: true, Results: pid ? [{ ID: pid }] : [] };
        }
        case 'MJ: User Roles':
        case 'MJ: Roles':
            return { Success: true, Results: [] };
        default:
            return { Success: true, Results: [] };
    }
}

vi.mock('@memberjunction/global', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/global')>()),
    RegisterClass: () => () => {},
}));

vi.mock('@memberjunction/core-entities', () => ({
    ApplicationSettingEngine: {
        Instance: {
            Config: vi.fn(async () => undefined),
            GetSetting: () => undefined,
        },
    },
}));

vi.mock('@mj-biz-apps/common-entities', () => ({
    BusinessTimeZoneEngine: { Instance: { Config: vi.fn(), Today: () => '2026-12-07' } },
    ToCalendarDay: () => '2026-12-07',
}));

vi.mock('@mj-biz-apps/tasks-core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-core')>();
    return {
        ...actual,
        UserCanManageTimeEntries: () => state.canManageTimeEntries,
        TasksSettings: {
            Load: vi.fn(async () => undefined),
            PreventSelfApproval: () => true,
            SelfApprovalExemptRole: () => null,
            SelfApprovalExemptRoles: () => [],
            ApprovalReassignRoles: () => [],
            TimeTrackingEnabled: () => true,
            LockApprovedTimeEntries: () => false,
        },
        WorkReportService: {
            Instance: {
                ResolvePersonForUser: async (user: UserInfo) => {
                    const pid = personForUserId(user.ID);
                    return pid ? { ID: pid } : null;
                },
            },
        },
        IsPrivilegedWorkReportUser: (user: UserInfo) => user.Type === 'Owner',
    };
});

vi.mock('@memberjunction/actions', () => ({
    ActionEngineServer: { Instance: { Config: vi.fn(), Actions: [], RunAction: vi.fn() } },
}));

vi.mock('./PolymorphicRecordValidation.js', () => ({
    VerifyPolymorphicRecordExists: vi.fn(async () => ({ Exists: true })),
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
        Applications: [{ Name: 'Tasks', ID: APP_ID }],
        EntityByID: (id: string) => (id === PEOPLE_ENTITY_ID ? { Name: 'MJ_BizApps_Common: People', ParentChain: [] } : null),
        EntityByName: (name: string) => {
            if (name === 'MJ: Tasks') return { ID: '80000000-0000-4000-8000-000000000091' };
            if (name === 'MJ: AI Agent Requests') return { ID: '80000000-0000-4000-8000-000000000092' };
            if (name === 'MJ: Users') return { ID: '80000000-0000-4000-8000-000000000093' };
            if (name === 'MJ: Roles') return { ID: '80000000-0000-4000-8000-000000000094' };
            if (name === 'MJ_BizApps_Common: People') return { ID: PEOPLE_ENTITY_ID };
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
            async RunViews(paramsList: Array<{ EntityName: string; ExtraFilter?: string }>, user?: UserInfo) {
                return paramsList.map((p) => runFakeView(p, user));
            }
        },
        WellKnownUserSource: {
            Instance: {
                IsSystemUser: (u: UserInfo | null | undefined) => u?.ID === SYSTEM_ID,
                // The approval, creator and author rules read past row-level security as the system user.
                GetSystemUser: async () => SYSTEM_USER,
            },
        },
    };
});

/** Shared lightweight entity base mirroring BaseEntity save/delete/field tracking. */
vi.mock('@mj-biz-apps/tasks-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-entities')>();
    const core = await import('@memberjunction/core');

    class FakeEntity {
        public ID: string = '99999999-0000-4000-8000-000000000001';
        public IsSaved = false;
        public ContextCurrentUser: UserInfo | null = USER_A;
        public ProviderToUse = core.Metadata.Provider;
        public RunViewProviderToUse = core.Metadata.Provider;
        public TransactionGroup: unknown = null;
        /** As in the product's roles: only an Administrator's grant carries no row filter. */
        public EntityInfo = {
            UserExemptFromRowLevelSecurity: (user: UserInfo | null | undefined): boolean =>
                (user?.UserRoles ?? []).some((r) => r.Role === 'Administrator'),
        };
        public Fields: Array<{ CodeName: string; Name: string; Dirty: boolean; OldValue: unknown; Value: unknown }> = [];
        public ResultHistory: Array<InstanceType<typeof core.BaseEntityResult>> = [];
        public SavedCount = 0;
        public DeletedCount = 0;

        public get LatestResult(): InstanceType<typeof core.BaseEntityResult> | null {
            if (this.ResultHistory.length === 0) {
                return null;
            }
            return this.ResultHistory[this.ResultHistory.length - 1];
        }

        public RegisterResultHistoryEntry(entry: InstanceType<typeof core.BaseEntityResult>): void {
            this.ResultHistory.push(entry);
        }

        public GetFieldByName(name: string) {
            return this.Fields.find((f) => f.CodeName === name || f.Name === name);
        }

        public SetDirtyField(name: string, oldVal: unknown, newVal: unknown): void {
            const existing = this.Fields.find((f) => f.CodeName === name);
            if (existing) {
                existing.Dirty = true;
                existing.OldValue = oldVal;
                existing.Value = newVal;
            } else {
                this.Fields.push({ CodeName: name, Name: name, Dirty: true, OldValue: oldVal, Value: newVal });
            }
            Reflect.set(this, name, newVal);
        }

        public RegisterEventHandler(): void {}
        public async Load(): Promise<boolean> { return true; }
        public Validate() { return new core.ValidationResult(); }
        public async ValidateAsync() { return new core.ValidationResult(); }
        public async Save(): Promise<boolean> {
            const syncRes = this.Validate();
            if (!syncRes.Success) return false;
            const asyncRes = await this.ValidateAsync();
            if (!asyncRes.Success) {
                const entry = new core.BaseEntityResult(false, asyncRes.Errors.map((e) => e.Message).join('; '), this.IsSaved ? 'update' : 'create');
                entry.Errors = asyncRes.Errors;
                this.RegisterResultHistoryEntry(entry);
                return false;
            }
            this.SavedCount++;
            this.IsSaved = true;
            return true;
        }
        public async Delete(): Promise<boolean> {
            this.DeletedCount++;
            return true;
        }
    }

    class FakeTask extends FakeEntity {
        public Name = 'Task';
        public Status = 'Open';
        public Priority = 'Medium';
        public TypeID: string | null = ORDINARY_TYPE_ID;
        public ParentID: string | null = null;
        public CreatedByPersonID: string | null = null;
        public OrganizationID: string | null = null;
        public TaskTypeStatusID: string | null = null;
        public PercentComplete: number | null = 0;
        public DueAt: Date | null = null;
        public CheckIns = { Items: [] as unknown[] };
        public Decisions = { Items: [] as unknown[] };
        public Comments = { Items: [] as unknown[] };
        public Assignments = { Items: [] as unknown[] };
        public TagLinks = { Items: [] as unknown[] };
        public Links = { Items: [] as unknown[] };
        public Dependencies = { Items: [] as unknown[] };
        public Activities = { Items: [] as unknown[] };
        public NotificationLogs = { Items: [] as unknown[] };
        public SubTasks = { Items: [] as unknown[] };
    }

    class FakeTaskChild extends FakeEntity {
        public TaskID: string = PRIVATE_TASK_A;
        public ParentID: string | null = null;
        public DependsOnTaskID: string = TEAM_TASK_A;
        public Content = 'hello';
        public PersonID: string | null = PERSON_B_ID;
        public Person = 'User B';
        public TagID = TAG_ID;
        public EntityID = ORDINARY_LINK_ENTITY_ID;
        public RecordID = '11111111-1111-4111-8111-111111111111';
        public AssigneeEntityID = PEOPLE_ENTITY_ID;
        public AssigneeRecordID = PERSON_C_ID;
        public OutcomeID = '11111111-1111-4111-8111-111111111112';
        public DecidedByPersonID: string | null = PERSON_B_ID;
        public TaskAssignmentID: string | null = null;
        public AIAgentRunID = AGENT_RUN_B_ID;
        public StartedAt: Date | null = new Date();
        public TaskTimeEntryID = TIME_ENTRY_A_ID;
        public WorkReportID = WORK_REPORT_B_ID;
    }

    /** An activity arrives with no author: TaskActivityEntityServer records the caller's own Person. */
    class FakeTaskActivity extends FakeTaskChild {
        public override PersonID: string | null = null;
    }

    return {
        TASK_ENTITY_NAMES: actual.TASK_ENTITY_NAMES,
        TASK_RISK_ASSESSMENT_ENTITY: actual.TASK_ENTITY_NAMES.TaskRiskAssessment,
        TaskEntity: FakeTask,
        TaskDependencyEntity: FakeTaskChild,
        TaskRiskAssessmentEntity: FakeTaskChild,
        mjBizAppsTasksTaskEntity: FakeTask,
        mjBizAppsTasksTaskCommentEntity: FakeTaskChild,
        mjBizAppsTasksTaskAssignmentEntity: FakeTaskChild,
        mjBizAppsTasksTaskActivityEntity: FakeTaskActivity,
        mjBizAppsTasksTaskTagLinkEntity: FakeTaskChild,
        mjBizAppsTasksTaskCheckInEntity: FakeTaskChild,
        mjBizAppsTasksTaskLinkEntity: FakeTaskChild,
        mjBizAppsTasksTaskDecisionEntity: FakeTaskChild,
        mjBizAppsTasksTaskAgentRunEntity: FakeTaskChild,
        mjBizAppsTasksTaskTimerEntity: FakeTaskChild,
        mjBizAppsTasksTaskNotificationLogEntity: FakeTaskChild,
        mjBizAppsTasksTaskTimeEntryLinkEntity: FakeTaskChild,
        mjBizAppsTasksWorkReportItemEntity: FakeTaskChild,
    };
});

const { TaskEntityServer } = await import('../TaskEntityServer.js');
const { TaskCommentEntityServer } = await import('../TaskCommentEntityServer.js');
const { TaskAssignmentEntityServer } = await import('../TaskAssignmentEntityServer.js');
const { TaskActivityEntityServer } = await import('../TaskActivityEntityServer.js');
const { TaskTagLinkEntityServer } = await import('../TaskTagLinkEntityServer.js');
const { TaskDependencyEntityServer } = await import('../TaskDependencyEntityServer.js');
const { TaskCheckInEntityServer } = await import('../TaskCheckInEntityServer.js');
const { TaskRiskAssessmentEntityServer } = await import('../TaskRiskAssessmentEntityServer.js');
const { TaskLinkEntityServer } = await import('../TaskLinkEntityServer.js');
const { TaskDecisionEntityServer } = await import('../TaskDecisionEntityServer.js');
const { TaskAgentRunEntityServer } = await import('../TaskAgentRunEntityServer.js');
const { TaskTimerEntityServer } = await import('../TaskTimerEntityServer.js');
const { TaskNotificationLogEntityServer } = await import('../TaskNotificationLogEntityServer.js');
const { TaskTimeEntryLinkEntityServer } = await import('../TaskTimeEntryLinkEntityServer.js');
const { WorkReportItemEntityServer } = await import('../WorkReportItemEntityServer.js');
const { EnterTaskCheckInGraphScope, EnterTaskGraphChildScope, EnterTaskGraphScope } = await import('../composite-graph-scope.js');

type FakeBacked<T> = T & {
    SavedCount: number;
    DeletedCount: number;
    SetDirtyField: (name: string, oldVal: unknown, newVal: unknown) => void;
};

describe('Cross-user RLS Write, Delete & Parent-Hijack Hardening', () => {
    beforeEach(() => {
        resetState();
    });

    describe('D7 — TaskEntityServer blind update, blind delete, and subtask ParentID hijack', () => {
        function existingTask(id: string, user: UserInfo | null): FakeBacked<InstanceType<typeof TaskEntityServer>> {
            const t = new TaskEntityServer() as FakeBacked<InstanceType<typeof TaskEntityServer>>;
            t.ID = id;
            t.IsSaved = true;
            t.ContextCurrentUser = user;
            return t;
        }

        it('blocks non-admin User B from blind-updating User A Private and non-visible Team tasks', async () => {
            for (const targetId of [PRIVATE_TASK_A, TEAM_TASK_A]) {
                const t = existingTask(targetId, USER_B);
                t.Name = 'Overwritten by User B';
                expect(await t.Save()).toBe(false);
                expect(t.SavedCount).toBe(0);
                expect(t.LatestResult.CompleteMessage).toMatch(/not found, or you do not have access/i);
            }
        });

        it('blocks non-admin User B from blind-deleting User A tasks without leaking time entry counts', async () => {
            for (const targetId of [PRIVATE_TASK_A, TEAM_TASK_A]) {
                state.timeEntryCountQueried = false;
                const t = existingTask(targetId, USER_B);
                expect(await t.Delete()).toBe(false);
                expect(t.DeletedCount).toBe(0);
                expect(state.timeEntryCountQueried).toBe(false);
                expect(t.LatestResult.CompleteMessage).toMatch(/not found, or you do not have access/i);
            }
        });

        it('blocks User B from attaching a new subtask or reparenting their task under User A Private/Team task', async () => {
            const subtask = new TaskEntityServer() as FakeBacked<InstanceType<typeof TaskEntityServer>>;
            subtask.ContextCurrentUser = USER_B;
            subtask.ParentID = PRIVATE_TASK_A;
            expect(await subtask.Save()).toBe(false);
            expect(subtask.SavedCount).toBe(0);

            const reparented = existingTask(PRIVATE_TASK_B, USER_B);
            reparented.SetDirtyField('ParentID', null, TEAM_TASK_A);
            expect(await reparented.Save()).toBe(false);
            expect(reparented.SavedCount).toBe(0);
        });

        it('fails closed when ContextCurrentUser is missing or Tasks RunView fails', async () => {
            const noUserUpdate = existingTask(PRIVATE_TASK_A, null);
            expect(await noUserUpdate.Save()).toBe(false);

            const noUserDelete = existingTask(PRIVATE_TASK_A, null);
            expect(await noUserDelete.Delete()).toBe(false);

            state.failTasksLookup = true;
            const dbErrUpdate = existingTask(PRIVATE_TASK_A, USER_A);
            expect(await dbErrUpdate.Save()).toBe(false);
            expect(dbErrUpdate.LatestResult.CompleteMessage).toMatch(/simulated database failure/);

            const dbErrDelete = existingTask(PRIVATE_TASK_A, USER_A);
            expect(await dbErrDelete.Delete()).toBe(false);
        });

        it('allows legitimate owner, authorized team member/assignee, Admin, and System to update and delete', async () => {
            // Owner updating & deleting own Private task
            const own = existingTask(PRIVATE_TASK_A, USER_A);
            expect(await own.Save()).toBe(true);
            expect(await own.Delete()).toBe(true);

            // Authorized team member / assignee updating visible Team task (still blocked on Private task)
            const teamEdit = existingTask(TEAM_TASK_A, USER_C);
            expect(await teamEdit.Save()).toBe(true);
            const privateBlocked = existingTask(PRIVATE_TASK_A, USER_C);
            expect(await privateBlocked.Save()).toBe(false);

            // Admin & System updating/deleting Private task
            for (const privileged of [ADMIN_USER, SYSTEM_USER]) {
                const t = existingTask(PRIVATE_TASK_A, privileged);
                expect(await t.Save()).toBe(true);
                expect(await t.Delete()).toBe(true);
            }
        });

        it('allows composite graph creation of a brand-new parent Task with unsaved SubTasks', async () => {
            const newParentId = '30000000-0000-4000-8000-0000000000FF';
            const parent = new TaskEntityServer() as FakeBacked<InstanceType<typeof TaskEntityServer>>;
            parent.ID = newParentId;
            parent.ContextCurrentUser = USER_B;

            const child = new TaskEntityServer() as FakeBacked<InstanceType<typeof TaskEntityServer>>;
            child.ContextCurrentUser = USER_B;
            child.ParentID = newParentId;
            parent.SubTasks.Items.push(child);

            const exitScope = EnterTaskGraphScope(parent);
            try {
                expect(await child.Save()).toBe(true);
            } finally {
                exitScope();
            }
            // Outside the composite graph, an unrelated standalone save with the unsaved parent ID is still refused
            const standalone = new TaskEntityServer() as FakeBacked<InstanceType<typeof TaskEntityServer>>;
            standalone.ContextCurrentUser = USER_B;
            standalone.ParentID = newParentId;
            expect(await standalone.Save()).toBe(false);
        });

        it('refuses composite graph bypass when parent Task is already saved (IsSaved = true)', async () => {
            const savedParent = existingTask(PRIVATE_TASK_A, USER_B);
            const hijackSubtask = new TaskEntityServer() as FakeBacked<InstanceType<typeof TaskEntityServer>>;
            hijackSubtask.ContextCurrentUser = USER_B;
            hijackSubtask.ParentID = PRIVATE_TASK_A;
            savedParent.SubTasks.Items.push(hijackSubtask);

            const exitScope = EnterTaskGraphScope(savedParent);
            try {
                expect(await hijackSubtask.Save()).toBe(false);
                expect(hijackSubtask.SavedCount).toBe(0);
            } finally {
                exitScope();
            }
        });

        it('never skips TaskCheckInEntityServer.ValidateAsync access checks for an IsSaved check-in inside EnterTaskCheckInGraphScope', async () => {
            const checkIn = new TaskCheckInEntityServer() as FakeBacked<InstanceType<typeof TaskCheckInEntityServer>>;
            checkIn.ID = CHECKIN_A_ID;
            checkIn.IsSaved = true;
            checkIn.ContextCurrentUser = USER_B;
            checkIn.TaskID = PRIVATE_TASK_B; // spoofed

            const exitCheckInScope = EnterTaskCheckInGraphScope(PRIVATE_TASK_B, [checkIn]);
            try {
                const val = await checkIn.ValidateAsync();
                expect(val.Success).toBe(false);
            } finally {
                exitCheckInScope();
            }
        });
    });

    describe('D11 / D13 — TaskCommentEntityServer parent-hijack, reparenting, spoofed OldValues, and cross-task reply hijack', () => {
        it('blocks User B from injecting comments onto User A Private AND Team tasks', async () => {
            for (const targetTaskId of [PRIVATE_TASK_A, TEAM_TASK_A]) {
                const c = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
                c.ContextCurrentUser = USER_B;
                c.TaskID = targetTaskId;
                c.Content = 'Injected comment';
                expect(await c.Save()).toBe(false);
                expect(c.SavedCount).toBe(0);
            }
        });

        it('blocks User B from blind-updating or deleting User A comment even with spoofed TaskID/OldValues', async () => {
            const spoofedUpdate = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            spoofedUpdate.ID = COMMENT_A_ID;
            spoofedUpdate.IsSaved = true;
            spoofedUpdate.ContextCurrentUser = USER_B;
            // Attacker spoofs TaskID to their own visible task without marking TaskID dirty
            spoofedUpdate.TaskID = PRIVATE_TASK_B;
            expect(await spoofedUpdate.Save()).toBe(false);
            expect(spoofedUpdate.SavedCount).toBe(0);

            const spoofedDelete = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            spoofedDelete.ID = COMMENT_A_ID;
            spoofedDelete.IsSaved = true;
            spoofedDelete.ContextCurrentUser = USER_B;
            spoofedDelete.TaskID = PRIVATE_TASK_B;
            expect(await spoofedDelete.Delete()).toBe(false);
            expect(spoofedDelete.DeletedCount).toBe(0);
        });

        it('blocks User B from reparenting their own comment onto User A task', async () => {
            const reparent = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            reparent.ID = COMMENT_B_ID;
            reparent.IsSaved = true;
            reparent.ContextCurrentUser = USER_B;
            reparent.SetDirtyField('TaskID', PRIVATE_TASK_B, PRIVATE_TASK_A);
            expect(await reparent.Save()).toBe(false);
            expect(reparent.SavedCount).toBe(0);
        });

        it('blocks User B from replying on their own task to a ParentID comment belonging to User A task', async () => {
            const reply = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            reply.ContextCurrentUser = USER_B;
            reply.TaskID = PRIVATE_TASK_B;
            reply.ParentID = COMMENT_A_ID;
            expect(await reply.Save()).toBe(false);
            expect(reply.LatestResult.CompleteMessage).toMatch(/same task as its parent comment/i);
        });

        it('allows owner, authorized team member, Admin, and System to create, reply, update, and delete comments', async () => {
            const ownCreate = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            ownCreate.ContextCurrentUser = USER_A;
            ownCreate.TaskID = PRIVATE_TASK_A;
            ownCreate.ParentID = COMMENT_A_ID;
            expect(await ownCreate.Save()).toBe(true);

            const teamCreate = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            teamCreate.ContextCurrentUser = USER_C;
            teamCreate.TaskID = TEAM_TASK_A;
            expect(await teamCreate.Save()).toBe(true);

            const adminEdit = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            adminEdit.ID = COMMENT_A_ID;
            adminEdit.IsSaved = true;
            adminEdit.ContextCurrentUser = ADMIN_USER;
            adminEdit.TaskID = PRIVATE_TASK_A;
            expect(await adminEdit.Save()).toBe(true);
            expect(await adminEdit.Delete()).toBe(true);

            const sysEdit = new TaskCommentEntityServer() as FakeBacked<InstanceType<typeof TaskCommentEntityServer>>;
            sysEdit.ID = COMMENT_A_ID;
            sysEdit.IsSaved = true;
            sysEdit.ContextCurrentUser = SYSTEM_USER;
            sysEdit.TaskID = PRIVATE_TASK_A;
            expect(await sysEdit.Save()).toBe(true);
            expect(await sysEdit.Delete()).toBe(true);
        });
    });

    describe('Sibling task-scoped child entities — create, blind update (spoofed TaskID), reparent, and delete', () => {
        const standardChildren = [
            { Name: 'TaskAssignment', Ctor: TaskAssignmentEntityServer, ExistingId: ASSIGNMENT_A_ID },
            { Name: 'TaskActivity', Ctor: TaskActivityEntityServer, ExistingId: ACTIVITY_A_ID },
            { Name: 'TaskTagLink', Ctor: TaskTagLinkEntityServer, ExistingId: TAG_LINK_A_ID },
            { Name: 'TaskCheckIn', Ctor: TaskCheckInEntityServer, ExistingId: CHECKIN_A_ID },
            { Name: 'TaskRiskAssessment', Ctor: TaskRiskAssessmentEntityServer, ExistingId: RISK_A_ID },
            { Name: 'TaskLink', Ctor: TaskLinkEntityServer, ExistingId: LINK_A_ID },
            { Name: 'TaskDecision', Ctor: TaskDecisionEntityServer, ExistingId: DECISION_A_ID },
            { Name: 'TaskNotificationLog', Ctor: TaskNotificationLogEntityServer, ExistingId: NOTIF_LOG_A_ID },
        ] as const;

        for (const { Name, Ctor, ExistingId } of standardChildren) {
            it(`${Name}: blocks User B create, blind/spoofed update, and delete on User A task; allows owner, authorized team member, Admin, System`, async () => {
                // 1. User B create hijack on Private & Team tasks
                for (const target of [PRIVATE_TASK_A, TEAM_TASK_A]) {
                    const createAttempt = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                    createAttempt.ContextCurrentUser = USER_B;
                    createAttempt.TaskID = target;
                    expect(await createAttempt.Save(), `${Name} create on ${target} must fail for User B`).toBe(false);
                }

                // 2. User B blind update (even spoofing TaskID to User B's own task!)
                const blindUpdate = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                blindUpdate.ID = ExistingId;
                blindUpdate.IsSaved = true;
                blindUpdate.ContextCurrentUser = USER_B;
                blindUpdate.TaskID = PRIVATE_TASK_B;
                expect(await blindUpdate.Save(), `${Name} spoofed update must fail for User B`).toBe(false);

                // 3. User B blind delete
                const blindDelete = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                blindDelete.ID = ExistingId;
                blindDelete.IsSaved = true;
                blindDelete.ContextCurrentUser = USER_B;
                blindDelete.TaskID = PRIVATE_TASK_B;
                expect(await blindDelete.Delete(), `${Name} blind delete must fail for User B`).toBe(false);

                // 4. Missing user fails closed
                const noUser = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                noUser.ContextCurrentUser = null;
                noUser.TaskID = PRIVATE_TASK_A;
                expect(await noUser.Save(), `${Name} create without user must fail`).toBe(false);

                // 5. Legitimate owner (User A), authorized team member (User C on TEAM_TASK_A), Admin, System succeed
                const ownerCreate = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                ownerCreate.ContextCurrentUser = USER_A;
                ownerCreate.TaskID = PRIVATE_TASK_A;
                expect(await ownerCreate.Save(), `${Name} create by owner must succeed`).toBe(true);

                const teamCreate = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                teamCreate.ContextCurrentUser = USER_C;
                teamCreate.TaskID = TEAM_TASK_A;
                expect(await teamCreate.Save(), `${Name} create by authorized team member must succeed`).toBe(true);

                const adminDel = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                adminDel.ID = ExistingId;
                adminDel.IsSaved = true;
                adminDel.ContextCurrentUser = ADMIN_USER;
                adminDel.TaskID = PRIVATE_TASK_A;
                expect(await adminDel.Delete(), `${Name} delete by Admin must succeed`).toBe(true);

                const sysDel = new Ctor() as FakeBacked<InstanceType<typeof Ctor>>;
                sysDel.ID = ExistingId;
                sysDel.IsSaved = true;
                sysDel.ContextCurrentUser = SYSTEM_USER;
                sysDel.TaskID = PRIVATE_TASK_A;
                expect(await sysDel.Delete(), `${Name} delete by System must succeed`).toBe(true);
            });
        }

        it('TaskActivity allows TaskEntityServer internal audit logging via exact-identity EnterTaskGraphChildScope', async () => {
            const unsavedTaskId = '30000000-0000-4000-8000-0000000000FE';
            const activity = new TaskActivityEntityServer() as FakeBacked<InstanceType<typeof TaskActivityEntityServer>>;
            activity.ContextCurrentUser = USER_B;
            activity.TaskID = unsavedTaskId;

            const exitScope = EnterTaskGraphChildScope(unsavedTaskId, activity);
            try {
                expect(await activity.Save()).toBe(true);
            } finally {
                exitScope();
            }

            // A different activity instance cannot ride on an expired or sibling scope
            const external = new TaskActivityEntityServer() as FakeBacked<InstanceType<typeof TaskActivityEntityServer>>;
            external.ContextCurrentUser = USER_B;
            external.TaskID = unsavedTaskId;
            expect(await external.Save()).toBe(false);
        });

        it('TaskDependency checks BOTH TaskID and DependsOnTaskID on create, update, and delete', async () => {
            // User B linking own task -> User A Private task: BLOCKED
            const dep1 = new TaskDependencyEntityServer() as FakeBacked<InstanceType<typeof TaskDependencyEntityServer>>;
            dep1.ContextCurrentUser = USER_B;
            dep1.TaskID = PRIVATE_TASK_B;
            dep1.DependsOnTaskID = PRIVATE_TASK_A;
            expect(await dep1.Save()).toBe(false);

            // User B linking User A Private task -> own task: BLOCKED
            const dep2 = new TaskDependencyEntityServer() as FakeBacked<InstanceType<typeof TaskDependencyEntityServer>>;
            dep2.ContextCurrentUser = USER_B;
            dep2.TaskID = PRIVATE_TASK_A;
            dep2.DependsOnTaskID = PRIVATE_TASK_B;
            expect(await dep2.Save()).toBe(false);

            // User B blind delete on User A dependency: BLOCKED
            const depDel = new TaskDependencyEntityServer() as FakeBacked<InstanceType<typeof TaskDependencyEntityServer>>;
            depDel.ID = DEPENDENCY_A_ID;
            depDel.IsSaved = true;
            depDel.ContextCurrentUser = USER_B;
            depDel.TaskID = PRIVATE_TASK_B;
            depDel.DependsOnTaskID = PRIVATE_TASK_B;
            expect(await depDel.Delete()).toBe(false);

            // User C (can read TEAM_TASK_A but NOT PRIVATE_TASK_A) cannot delete edge touching PRIVATE_TASK_A
            const depDelC = new TaskDependencyEntityServer() as FakeBacked<InstanceType<typeof TaskDependencyEntityServer>>;
            depDelC.ID = DEPENDENCY_A_ID;
            depDelC.IsSaved = true;
            depDelC.ContextCurrentUser = USER_C;
            depDelC.TaskID = PRIVATE_TASK_A;
            depDelC.DependsOnTaskID = TEAM_TASK_A;
            expect(await depDelC.Delete()).toBe(false);

            // User A (can read both PRIVATE_TASK_A and TEAM_TASK_A) CAN create and delete
            const depOk = new TaskDependencyEntityServer() as FakeBacked<InstanceType<typeof TaskDependencyEntityServer>>;
            depOk.ContextCurrentUser = USER_A;
            depOk.TaskID = PRIVATE_TASK_A;
            depOk.DependsOnTaskID = TEAM_TASK_A;
            expect(await depOk.Save()).toBe(true);

            const depDelA = new TaskDependencyEntityServer() as FakeBacked<InstanceType<typeof TaskDependencyEntityServer>>;
            depDelA.ID = DEPENDENCY_A_ID;
            depDelA.IsSaved = true;
            depDelA.ContextCurrentUser = USER_A;
            depDelA.TaskID = PRIVATE_TASK_A;
            depDelA.DependsOnTaskID = TEAM_TASK_A;
            expect(await depDelA.Delete()).toBe(true);
        });

        it('TaskAgentRun blocks User B from attaching their own agent run to User A Private task (and blocks blind delete)', async () => {
            const link = new TaskAgentRunEntityServer() as FakeBacked<InstanceType<typeof TaskAgentRunEntityServer>>;
            link.ContextCurrentUser = USER_B;
            link.TaskID = PRIVATE_TASK_A;
            link.AIAgentRunID = AGENT_RUN_B_ID;
            expect(await link.Save()).toBe(false);
            expect(link.SavedCount).toBe(0);

            const del = new TaskAgentRunEntityServer() as FakeBacked<InstanceType<typeof TaskAgentRunEntityServer>>;
            del.ID = AGENT_RUN_LINK_A_ID;
            del.IsSaved = true;
            del.ContextCurrentUser = USER_B;
            del.TaskID = PRIVATE_TASK_B;
            del.AIAgentRunID = AGENT_RUN_B_ID;
            expect(await del.Delete()).toBe(false);

            // User B attaching their own run to their own visible task succeeds
            const own = new TaskAgentRunEntityServer() as FakeBacked<InstanceType<typeof TaskAgentRunEntityServer>>;
            own.ContextCurrentUser = USER_B;
            own.TaskID = PRIVATE_TASK_B;
            own.AIAgentRunID = AGENT_RUN_B_ID;
            expect(await own.Save()).toBe(true);

            // System actor can link/unlink any agent run regardless of AIAgentRun.UserID
            const sysLink = new TaskAgentRunEntityServer() as FakeBacked<InstanceType<typeof TaskAgentRunEntityServer>>;
            sysLink.ContextCurrentUser = SYSTEM_USER;
            sysLink.TaskID = TEAM_TASK_A;
            sysLink.AIAgentRunID = AGENT_RUN_B_ID;
            expect(await sysLink.Save()).toBe(true);
            expect(sysLink.SavedCount).toBe(1);
        });

        it('TaskTimer blocks User B from starting a timer on User A Private task (and blocks blind delete)', async () => {
            const start = new TaskTimerEntityServer() as FakeBacked<InstanceType<typeof TaskTimerEntityServer>>;
            start.ContextCurrentUser = USER_B;
            start.PersonID = PERSON_B_ID;
            start.TaskID = PRIVATE_TASK_A;
            expect(await start.Save()).toBe(false);

            const del = new TaskTimerEntityServer() as FakeBacked<InstanceType<typeof TaskTimerEntityServer>>;
            del.ID = TIMER_A_ID;
            del.IsSaved = true;
            del.ContextCurrentUser = USER_B;
            del.PersonID = PERSON_B_ID;
            del.TaskID = PRIVATE_TASK_B;
            expect(await del.Delete()).toBe(false);

            // User B starting a timer on User B's own task succeeds
            const own = new TaskTimerEntityServer() as FakeBacked<InstanceType<typeof TaskTimerEntityServer>>;
            own.ContextCurrentUser = USER_B;
            own.PersonID = PERSON_B_ID;
            own.TaskID = PRIVATE_TASK_B;
            expect(await own.Save()).toBe(true);
        });

        it('TaskTimeEntryLink blocks User B from attaching/updating/deleting links on User A time entry (with null initial LatestResult)', async () => {
            const attach = new TaskTimeEntryLinkEntityServer() as FakeBacked<InstanceType<typeof TaskTimeEntryLinkEntityServer>>;
            attach.ContextCurrentUser = USER_B;
            attach.TaskTimeEntryID = TIME_ENTRY_A_ID;
            expect(attach.LatestResult).toBeNull();
            expect(await attach.Save()).toBe(false);
            expect(attach.LatestResult?.CompleteMessage).toMatch(/time entry owner|not found/i);

            const del = new TaskTimeEntryLinkEntityServer() as FakeBacked<InstanceType<typeof TaskTimeEntryLinkEntityServer>>;
            del.ID = TIME_ENTRY_LINK_A_ID;
            del.IsSaved = true;
            del.ContextCurrentUser = USER_B;
            del.TaskTimeEntryID = TIME_ENTRY_B_ID; // spoofed!
            expect(await del.Delete()).toBe(false);

            // Owner (User A) CAN attach and delete links on their own time entry
            const ownAttach = new TaskTimeEntryLinkEntityServer() as FakeBacked<InstanceType<typeof TaskTimeEntryLinkEntityServer>>;
            ownAttach.ContextCurrentUser = USER_A;
            ownAttach.TaskTimeEntryID = TIME_ENTRY_A_ID;
            expect(await ownAttach.Save()).toBe(true);

            const ownDel = new TaskTimeEntryLinkEntityServer() as FakeBacked<InstanceType<typeof TaskTimeEntryLinkEntityServer>>;
            ownDel.ID = TIME_ENTRY_LINK_A_ID;
            ownDel.IsSaved = true;
            ownDel.ContextCurrentUser = USER_A;
            ownDel.TaskTimeEntryID = TIME_ENTRY_A_ID;
            expect(await ownDel.Delete()).toBe(true);
        });

        it('WorkReportItem blocks User B from referencing User A Private task on User B own Draft report', async () => {
            const badItem = new WorkReportItemEntityServer() as FakeBacked<InstanceType<typeof WorkReportItemEntityServer>>;
            badItem.ContextCurrentUser = USER_B;
            badItem.WorkReportID = WORK_REPORT_B_ID;
            badItem.TaskID = PRIVATE_TASK_A;
            expect(await badItem.Save()).toBe(false);

            const okItem = new WorkReportItemEntityServer() as FakeBacked<InstanceType<typeof WorkReportItemEntityServer>>;
            okItem.ContextCurrentUser = USER_B;
            okItem.WorkReportID = WORK_REPORT_B_ID;
            okItem.TaskID = PRIVATE_TASK_B;
            expect(await okItem.Save()).toBe(true);
        });
    });
});
