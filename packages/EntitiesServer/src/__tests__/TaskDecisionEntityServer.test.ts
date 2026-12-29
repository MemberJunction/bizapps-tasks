import { beforeEach, describe, expect, it, vi } from 'vitest';

const PEOPLE_ID = 'A0000000-0000-0000-0000-000000000001';
const USERS_ID = 'A0000000-0000-0000-0000-000000000002';
const ROLES_ID = 'A0000000-0000-0000-0000-000000000003';
const FINANCE_ROLE = 'F0000000-0000-0000-0000-000000000002';
const APP_ID = 'A0000000-0000-0000-0000-0000000000AA';
const TASK_ID = 'D0000000-0000-0000-0000-000000000001';
const TYPE_ID = 'E0000000-0000-0000-0000-000000000001';
const USER_ID = 'B0000000-0000-0000-0000-000000000001';
const PERSON_ID = 'C0000000-0000-0000-0000-000000000001';
const OTHER_PERSON = 'C0000000-0000-0000-0000-000000000002';
const ROLE_ID = 'F0000000-0000-0000-0000-000000000001';

/** What the fake database returns, per entity. */
const db = {
    settings: new Map<string, string>(),
    task: { ID: TASK_ID, TypeID: TYPE_ID, CreatedByPersonID: OTHER_PERSON as string | null },
    isApproval: true,
    requiresAssigneeDecision: false,
    assignments: [{ ID: 'asg-1', AssigneeEntityID: PEOPLE_ID, AssigneeRecordID: PERSON_ID, Status: 'Pending' as 'Pending' | 'InProgress' | 'Completed' }],
    people: [{ ID: PERSON_ID }],
    /** Every role that exists, by name. */
    roles: [{ ID: ROLE_ID, Name: 'Exempt Approver' }] as Array<{ ID: string; Name: string }>,
    /** The roles the deciding user holds, by name (the User Roles view's `Role` column). */
    userRoles: [] as Array<{ Role: string }>,
    failTaskLookup: false,
};
const filtersSeen: string[] = [];
const fieldsSeen = new Map<string, string[]>();

function viewResult(entityName: string, filter: string, fields?: string[]): { Success: boolean; Results: unknown[]; ErrorMessage?: string } {
    filtersSeen.push(`${entityName}: ${filter}`);
    if (fields) fieldsSeen.set(entityName, fields);
    switch (entityName) {
        case 'MJ_BizApps_Tasks: Tasks':
            return db.failTaskLookup ? { Success: false, Results: [], ErrorMessage: 'database unavailable' } : { Success: true, Results: [db.task] };
        case 'MJ_BizApps_Tasks: Task Decisions':
            return db.failTaskLookup
                ? { Success: false, Results: [], ErrorMessage: 'database unavailable' }
                : { Success: true, Results: [{ ID: '10000000-0000-0000-0000-000000000001', TaskID: TASK_ID }] };
        case 'MJ_BizApps_Tasks: Task Assignments': return { Success: true, Results: db.assignments };
        case 'MJ_BizApps_Common: People': return { Success: true, Results: db.people };
        case 'MJ_BizApps_Tasks: Task Types': return { Success: true, Results: [{ IsApproval: db.isApproval, RequiresAssigneeDecision: db.requiresAssigneeDecision }] };
        case 'MJ: Roles': return { Success: true, Results: db.roles };
        case 'MJ: User Roles': return { Success: true, Results: db.userRoles };
        default: return { Success: false, Results: [], ErrorMessage: `unexpected entity ${entityName}` };
    }
}

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return {
        ...actual,
        RegisterClass: () => () => {},
    };
});

vi.mock('@mj-biz-apps/common-entities', () => ({
    BusinessTimeZoneEngine: { Instance: {} },
}));

vi.mock('@memberjunction/core-entities', () => ({
    ApplicationSettingEngine: {
        Instance: {
            Config: vi.fn(async () => undefined),
            GetSetting: (name: string, appID?: string) => (appID === APP_ID ? db.settings.get(name) : undefined),
        },
    },
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    class ValidationResult { Success = true; Errors: Array<{ Message: string }> = []; }
    class ValidationErrorInfo { constructor(public Source: string, public Message: string, public Value: unknown) {} }
    const provider = {
        Applications: [{ Name: 'Tasks', ID: APP_ID }],
        EntityByID: (id: string) => (id === PEOPLE_ID ? { Name: 'MJ_BizApps_Common: People', ParentChain: [] } : id === USERS_ID ? { Name: 'MJ: Users', ParentChain: [] } : null),
        EntityByName: (name: string) => (name === 'MJ: Users' ? { ID: USERS_ID } : name === 'MJ: Roles' ? { ID: ROLES_ID } : null),
    };
    return { ...(await importOriginal<typeof import('@memberjunction/core')>()),
        BaseEntity: class {},
        BaseEngine: class {
            public static getInstance() {
                return {};
            }
        },
        RegisterForStartup: () => () => {},
        BaseRemotableOperation: class {},
        CompositeKey: class { constructor(public KeyValuePairs: unknown[]) {} },
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: { Provider: provider },
        RunView: class {
            async RunViews(params: Array<{ EntityName: string; ExtraFilter: string; Fields?: string[] }>) {
                return params.map((p) => viewResult(p.EntityName, p.ExtraFilter, p.Fields));
            }
            async RunView(p: { EntityName: string; ExtraFilter: string; Fields?: string[] }) {
                return viewResult(p.EntityName, p.ExtraFilter, p.Fields);
            }
        },
        UserInfo: class {},
        ValidationResult,
        ValidationErrorInfo,
    };
});

vi.mock('@mj-biz-apps/tasks-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-entities')>();
    return {
    TASK_ENTITY_NAMES: actual.TASK_ENTITY_NAMES,
    mjBizAppsTasksTaskDecisionEntity: class {
        ID = '10000000-0000-0000-0000-000000000001';
        TaskID = TASK_ID;
        OutcomeID = 'outcome-approved';
        DecidedByPersonID: string | null = PERSON_ID;
        TaskAssignmentID: string | null = null;
        IsSaved = false;
        RunViewProviderToUse = {};
        ContextCurrentUser: { ID: string; LinkedEntityID?: string; LinkedEntityRecordID?: string; UserRoles?: Array<{ RoleID: string }> } | null = { ID: USER_ID };
        dirty = new Set<string>();
        GetFieldByName(name: string) { return { Dirty: this.dirty.has(name) }; }
        async ValidateAsync() {
            return { Success: true, Errors: [] as Array<{ Message: string }> };
        }
    },
    };
});

const { TaskDecisionEntityServer } = await import('../TaskDecisionEntityServer.js');
const { LogError } = await import('@memberjunction/core');

function decision(): InstanceType<typeof TaskDecisionEntityServer> {
    return new TaskDecisionEntityServer();
}

describe('TaskDecisionEntityServer', () => {
    beforeEach(() => {
        db.settings = new Map([['PreventSelfApproval', 'true']]);
        db.task = { ID: TASK_ID, TypeID: TYPE_ID, CreatedByPersonID: OTHER_PERSON };
        db.isApproval = true;
        db.requiresAssigneeDecision = false;
        db.assignments = [{ ID: 'asg-1', AssigneeEntityID: PEOPLE_ID, AssigneeRecordID: PERSON_ID, Status: 'Pending' }];
        db.people = [{ ID: PERSON_ID }];
        db.roles = [{ ID: ROLE_ID, Name: 'Exempt Approver' }, { ID: FINANCE_ROLE, Name: 'CFO' }];
        db.userRoles = [];
        vi.mocked(LogError).mockClear();
        db.failTaskLookup = false;
        filtersSeen.length = 0;
        fieldsSeen.clear();
    });

    it('opts in to async validation so the rule always runs', () => {
        expect(decision().DefaultSkipAsyncValidation).toBe(false);
    });

    it('enforces the guard by default: an unset PreventSelfApproval still refuses the creator', async () => {
        db.settings = new Map();
        db.task.CreatedByPersonID = PERSON_ID;
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/Nobody may approve their own request/);
    });

    it('accepts when PreventSelfApproval is explicitly false and task type does not require assignee decision', async () => {
        db.settings = new Map([['PreventSelfApproval', 'false']]);
        db.task.CreatedByPersonID = PERSON_ID;
        db.assignments = [];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(true);
    });

    it('enforces assignee and no-self-approval rules when RequiresAssigneeDecision is true even if PreventSelfApproval is explicitly false (D13)', async () => {
        db.settings = new Map([['PreventSelfApproval', 'false']]);
        db.requiresAssigneeDecision = true;
        db.task.CreatedByPersonID = PERSON_ID;
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/Nobody may approve their own request/);
    });

    it('accepts an assignee deciding a task someone else created', async () => {
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(true);
    });

    it('refuses the creator of the task', async () => {
        db.task.CreatedByPersonID = PERSON_ID;
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/Nobody may approve their own request/);
    });

    it('lets the creator decide when they hold the role a single-name SelfApprovalExemptRole names (the original format)', async () => {
        db.task.CreatedByPersonID = PERSON_ID;
        db.settings.set('SelfApprovalExemptRole', 'Exempt Approver');
        db.userRoles = [{ Role: 'Exempt Approver' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(true);
        expect(filtersSeen.some((f) => f.startsWith(`MJ: User Roles: UserID = '${USER_ID}'`))).toBe(true);
    });

    it('still refuses the creator under a single-name setting when they do not hold that role', async () => {
        db.task.CreatedByPersonID = PERSON_ID;
        db.settings.set('SelfApprovalExemptRole', 'Exempt Approver');
        db.userRoles = [{ Role: 'CFO' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/Nobody may approve their own request/);
        expect(LogError).not.toHaveBeenCalled();
    });

    it('lets the creator decide when the list includes a role they hold, matched trimmed and case-insensitively', async () => {
        db.task.CreatedByPersonID = PERSON_ID;
        db.settings.set('SelfApprovalExemptRole', 'Exempt Approver, cfo ');
        db.userRoles = [{ Role: 'CFO' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(true);
    });

    it('refuses the creator when the list does not include any role they hold', async () => {
        db.task.CreatedByPersonID = PERSON_ID;
        db.settings.set('SelfApprovalExemptRole', 'Exempt Approver,CFO');
        db.userRoles = [{ Role: 'Finance' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/Nobody may approve their own request/);
    });

    it('exempts nobody when the named exempt role does not exist, and logs it', async () => {
        db.task.CreatedByPersonID = PERSON_ID;
        db.settings.set('SelfApprovalExemptRole', 'No Such Role');
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(vi.mocked(LogError).mock.calls.some(([m]) => String(m).includes("'No Such Role', which is not a role"))).toBe(true);
    });

    it('reads no roles when a non-creator decides', async () => {
        db.settings.set('SelfApprovalExemptRole', 'Exempt Approver');
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(true);
        expect(filtersSeen.some((f) => f.startsWith('MJ: User Roles') || f.startsWith('MJ: Roles'))).toBe(false);
    });

    it('refuses someone who is not assigned', async () => {
        db.assignments = [{ ID: 'asg-2', AssigneeEntityID: PEOPLE_ID, AssigneeRecordID: OTHER_PERSON, Status: 'Pending' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/not assigned to you/);
    });

    it('refuses an assignee whose assignment is already Completed (and reads the assignment status to know)', async () => {
        db.assignments = [{ ID: 'asg-1', AssigneeEntityID: PEOPLE_ID, AssigneeRecordID: PERSON_ID, Status: 'Completed' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/already completed/);
        expect(fieldsSeen.get('MJ_BizApps_Tasks: Task Assignments')).toContain('Status');
    });

    it('accepts a holder of the MJ role the task is assigned to (bc-aidp-next-golive#442)', async () => {
        db.assignments = [{ ID: 'asg-r', AssigneeEntityID: ROLES_ID, AssigneeRecordID: FINANCE_ROLE, Status: 'Pending' }];
        const d = decision();
        d.ContextCurrentUser = { ID: USER_ID, UserRoles: [{ RoleID: FINANCE_ROLE }] };
        expect((await d.ValidateAsync()).Success).toBe(true);
    });

    it('refuses a user outside the MJ role the task is assigned to', async () => {
        db.assignments = [{ ID: 'asg-r', AssigneeEntityID: ROLES_ID, AssigneeRecordID: FINANCE_ROLE, Status: 'Pending' }];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/not assigned to you/);
    });

    it('does not check a task whose type is not an approval type', async () => {
        db.isApproval = false;
        db.assignments = [];
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(true);
    });

    it("includes the user's own People link when looking up the decider's persons", async () => {
        const d = decision();
        d.ContextCurrentUser = { ID: USER_ID, LinkedEntityID: PEOPLE_ID, LinkedEntityRecordID: OTHER_PERSON };
        await d.ValidateAsync();
        expect(filtersSeen).toContain(`MJ_BizApps_Common: People: LinkedUserID = '${USER_ID}' OR ID = '${OTHER_PERSON}'`);
    });

    it('fails closed with a message when a lookup fails', async () => {
        db.failTaskLookup = true;
        const result = await decision().ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/database unavailable/);
    });

    it('refuses a save with no signed-in user while the guard is on', async () => {
        const d = decision();
        d.ContextCurrentUser = null;
        const result = await d.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/without a signed-in user/);
    });

    it('refuses a save with no signed-in user even when the setting is unset (fails closed by default)', async () => {
        db.settings = new Map();
        const d = decision();
        d.ContextCurrentUser = null;
        const result = await d.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/without a signed-in user/);
    });

    it('verifies parent task access but skips decider re-checks on a saved decision whose checked fields did not change', async () => {
        const d = decision();
        d.IsSaved = true;
        db.task.CreatedByPersonID = PERSON_ID;
        const result = await d.ValidateAsync();
        expect(result.Success).toBe(true);
        expect(filtersSeen.some((f) => f.startsWith('MJ_BizApps_Tasks: Task Assignments'))).toBe(false);
        expect(filtersSeen.some((f) => f.startsWith('MJ_BizApps_Common: People'))).toBe(false);
    });

    it('re-checks a saved decision whose decider changed', async () => {
        const d = decision();
        d.IsSaved = true;
        d.dirty.add('DecidedByPersonID');
        d.DecidedByPersonID = OTHER_PERSON;
        const result = await d.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/someone other than you/);
    });

    it('refuses an ID that is not a UUID before it reaches a filter', async () => {
        const d = decision();
        d.TaskID = "x' OR 1=1 --";
        const result = await d.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/is not a valid ID/);
        expect(filtersSeen).toEqual([]);
    });
});
