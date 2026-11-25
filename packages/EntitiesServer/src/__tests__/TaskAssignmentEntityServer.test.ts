import { beforeEach, describe, expect, it, vi } from 'vitest';

const PEOPLE_ID = 'A0000000-0000-0000-0000-000000000001';
const USERS_ID = 'A0000000-0000-0000-0000-000000000002';
const APP_ID = 'A0000000-0000-0000-0000-0000000000AA';
const TASK_ID = 'D0000000-0000-0000-0000-000000000001';
const OTHER_TASK_ID = 'D0000000-0000-0000-0000-000000000002';
const TYPE_ID = 'E0000000-0000-0000-0000-000000000001';
const USER_ID = 'B0000000-0000-0000-0000-000000000001';
const MY_PERSON = 'C0000000-0000-0000-0000-000000000001';
const CEO_PERSON = 'C0000000-0000-0000-0000-000000000002';
const OTHER_PERSON = 'C0000000-0000-0000-0000-000000000003';
const SYSTEM_USER_ID = 'B0000000-0000-0000-0000-0000000000FF';
const MANAGER_ROLE_ID = '90000000-0000-0000-0000-000000000001';
const MY_ORG = '0A000000-0000-0000-0000-000000000001';
const OTHER_ORG = '0A000000-0000-0000-0000-000000000002';

/** What the fake database returns, per entity. */
const logError = vi.hoisted(() => vi.fn());

const db = {
    settings: new Map<string, string>(),
    isApproval: true,
    people: [{ ID: MY_PERSON }],
    userRoles: [] as Array<{ ID: string; Role: string }>,
    roles: ['Finance Admin', 'Integration'],
    failTaskLookup: false,
    /** Whether the caller's update grant on Task Assignments is unfiltered (organization-wide). */
    exempt: true,
    /** Each task's organization, keyed by task ID. */
    taskOrgs: { [TASK_ID]: MY_ORG, [OTHER_TASK_ID]: MY_ORG } as Record<string, string | null>,
    /** The organizations the caller's person belongs to. */
    myOrgs: [MY_ORG] as string[],
};
const filtersSeen: string[] = [];
/** The user each view ran as, keyed `entity: user ID`. */
const readsAs: string[] = [];

function viewResult(entityName: string, filter: string): { Success: boolean; Results: unknown[]; ErrorMessage?: string } {
    filtersSeen.push(`${entityName}: ${filter}`);
    switch (entityName) {
        case 'MJ_BizApps_Tasks: Tasks':
            return db.failTaskLookup
                ? { Success: false, Results: [], ErrorMessage: 'database unavailable' }
                : { Success: true, Results: Object.keys(db.taskOrgs).filter((id) => filter.includes(id)).map((ID) => ({ ID, TypeID: TYPE_ID, OrganizationID: db.taskOrgs[ID] })) };
        case 'MJ_BizApps_Common: Relationships': return { Success: true, Results: db.myOrgs.map((ToOrganizationID) => ({ ToOrganizationID })) };
        case 'MJ_BizApps_Tasks: Task Types': return { Success: true, Results: [{ IsApproval: db.isApproval }] };
        case 'MJ_BizApps_Common: People': return { Success: true, Results: db.people };
        case 'MJ: User Roles': return { Success: true, Results: userRolesMatching(filter) };
        case 'MJ: Roles': return { Success: true, Results: db.roles.map((Name) => ({ Name })) };
        default: return { Success: false, Results: [], ErrorMessage: `unexpected entity ${entityName}` };
    }
}

/** A user's roles, filtered as a case-sensitive collation would apply a `Role IN (...)` clause. */
function userRolesMatching(filter: string): Array<{ ID: string; Role: string }> {
    const inList = /Role IN \((.*)\)/.exec(filter)?.[1];
    if (!inList) return db.userRoles;
    const names = inList.split(',').map((n) => n.trim().replace(/^'|'$/g, ''));
    return db.userRoles.filter((r) => names.includes(r.Role));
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

vi.mock('@memberjunction/core', () => {
    class ValidationResult { Success = true; Errors: Array<{ Message: string }> = []; }
    class ValidationErrorInfo { constructor(public Source: string, public Message: string, public Value: unknown) {} }
    class BaseEntityResult { Success = true; Type = ''; Message = ''; EndedAt: Date | null = null; }
    const provider = {
        Applications: [{ Name: 'Tasks', ID: APP_ID }],
        Roles: [{ ID: MANAGER_ROLE_ID, Name: 'Tasks Organization Manager' }],
        EntityByID: (id: string) => (id === PEOPLE_ID ? { Name: 'MJ_BizApps_Common: People', ParentChain: [] } : id === USERS_ID ? { Name: 'MJ: Users', ParentChain: [] } : null),
        EntityByName: (name: string) => (name === 'MJ: Users' ? { ID: USERS_ID } : null),
    };
    return {
        BaseEntity: class {},
        BaseEngine: class {
            public static getInstance() {
                return {};
            }
        },
        BaseRemotableOperation: class {},
        BaseEntityResult,
        CompositeKey: class { constructor(public KeyValuePairs: unknown[]) {} },
        EntityPermissionType: { Read: 'Read', Create: 'Create', Update: 'Update', Delete: 'Delete' },
        LogError: logError,
        LogStatus: vi.fn(),
        Metadata: { Provider: provider },
        RunView: class {
            async RunView(p: { EntityName: string; ExtraFilter: string }, user?: { ID: string }) {
                readsAs.push(`${p.EntityName}: ${user?.ID ?? '(none)'}`);
                return viewResult(p.EntityName, p.ExtraFilter);
            }
        },
        UserInfo: class {},
        WellKnownUserSource: { Instance: { GetSystemUser: async () => ({ ID: SYSTEM_USER_ID, UserRoles: [] }) } },
        ValidationResult,
        ValidationErrorInfo,
    };
});

vi.mock('@mj-biz-apps/tasks-entities', () => ({
    mjBizAppsTasksTaskAssignmentEntity: class {
        ID: string | null = null;
        TaskID = TASK_ID;
        AssigneeEntityID = PEOPLE_ID;
        AssigneeRecordID = OTHER_PERSON;
        IsSaved = false;
        RunViewProviderToUse = {};
        ContextCurrentUser: { ID: string; UserRoles: Array<{ RoleID: string; Role: string }> } | null = { ID: USER_ID, UserRoles: [] };
        EntityInfo = { UserExemptFromRowLevelSecurity: (_user: unknown, type: string) => type === 'Update' && db.exempt };
        old = new Map<string, string>();
        history: Array<{ Success: boolean; Message: string }> = [];
        deleted = false;
        GetFieldByName(name: string) {
            const current = (this as unknown as Record<string, string>)[name];
            const was = this.old.has(name) ? this.old.get(name) : current;
            return { Dirty: was !== current, OldValue: was };
        }
        async ValidateAsync() {
            return { Success: true, Errors: [] as Array<{ Message: string }> };
        }
        async Delete() {
            this.deleted = true;
            return true;
        }
        RegisterResultHistoryEntry(r: { Success: boolean; Message: string }) {
            this.history.push(r);
        }
    },
}));

const { TaskAssignmentEntityServer, SELF_ASSIGN_REFUSAL, REASSIGN_REFUSAL, REMOVE_REFUSAL, MOVE_REFUSAL } = await import('../TaskAssignmentEntityServer.js');
type Assignment = InstanceType<typeof TaskAssignmentEntityServer> & { old: Map<string, string>; history: Array<{ Message: string }>; deleted: boolean };

/** A new assignment of the approval task to `assignee`. */
function created(assignee: string, entityID = PEOPLE_ID): Assignment {
    const a = new TaskAssignmentEntityServer() as Assignment;
    a.AssigneeEntityID = entityID;
    a.AssigneeRecordID = assignee;
    return a;
}

/** A saved assignment to the CEO, optionally moved to `newAssignee`. */
function saved(newAssignee?: string): Assignment {
    const a = new TaskAssignmentEntityServer() as Assignment;
    a.ID = 'F0000000-0000-0000-0000-000000000001';
    a.IsSaved = true;
    a.AssigneeRecordID = CEO_PERSON;
    a.old.set('AssigneeRecordID', CEO_PERSON);
    if (newAssignee) a.AssigneeRecordID = newAssignee;
    return a;
}

describe('TaskAssignmentEntityServer', () => {
    beforeEach(() => {
        db.settings = new Map();
        db.isApproval = true;
        db.people = [{ ID: MY_PERSON }];
        db.userRoles = [];
        db.roles = ['Finance Admin', 'Integration'];
        logError.mockClear();
        db.failTaskLookup = false;
        db.exempt = true;
        db.taskOrgs = { [TASK_ID]: MY_ORG, [OTHER_TASK_ID]: MY_ORG };
        db.myOrgs = [MY_ORG];
        filtersSeen.length = 0;
        readsAs.length = 0;
    });

    it('opts in to async validation so the rule always runs', () => {
        expect(created(OTHER_PERSON).DefaultSkipAsyncValidation).toBe(false);
    });

    it('lets a workflow create an approval assignment for someone else', async () => {
        const result = await created(CEO_PERSON).ValidateAsync();
        expect(result.Success).toBe(true);
    });

    it('leaves create unchecked, so a workflow may assign the acting user (order review)', async () => {
        expect((await created(MY_PERSON).ValidateAsync()).Success).toBe(true);
        expect((await created(USER_ID, USERS_ID).ValidateAsync()).Success).toBe(true);
        expect(filtersSeen).toEqual([]);
    });

    it('switches the role rule off while ApprovalReassignRoles is absent, empty or blank', async () => {
        for (const value of [undefined, '', '  ,  ']) {
            db.settings = new Map();
            if (value !== undefined) db.settings.set('ApprovalReassignRoles', value);
            expect((await saved(OTHER_PERSON).ValidateAsync()).Success).toBe(true);
            const a = saved();
            expect(await a.Delete()).toBe(true);
            expect(a.deleted).toBe(true);
        }
        expect(filtersSeen.some((f) => f.startsWith('MJ: User Roles'))).toBe(false);
    });

    it('refuses reassigning an approval to the signed-in user directly as an MJ: Users row', async () => {
        const a = saved();
        a.old.set('AssigneeEntityID', PEOPLE_ID);
        a.AssigneeEntityID = USERS_ID;
        a.AssigneeRecordID = USER_ID;
        const result = await a.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe(SELF_ASSIGN_REFUSAL);
    });

    it('refuses a business user reassigning an approval to another person', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        const result = await saved(OTHER_PERSON).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe(REASSIGN_REFUSAL);
    });

    it('refuses a business user reassigning an approval to themselves, with the setting empty', async () => {
        const result = await saved(MY_PERSON).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe(SELF_ASSIGN_REFUSAL);
    });

    it('refuses moving an approval assignment onto another task', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        const a = saved();
        a.old.set('TaskID', TASK_ID);
        a.TaskID = OTHER_TASK_ID;
        const result = await a.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe(REASSIGN_REFUSAL);
        expect(filtersSeen.some((f) => f.includes(TASK_ID) && f.includes(OTHER_TASK_ID))).toBe(true);
    });

    it('reads the tasks it checks as the system user, so row-level security cannot hide one and skip the rule', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        await saved(OTHER_PERSON).ValidateAsync();
        expect(readsAs).toContain(`MJ_BizApps_Tasks: Tasks: ${SYSTEM_USER_ID}`);
        expect(readsAs).toContain(`MJ_BizApps_Tasks: Task Types: ${SYSTEM_USER_ID}`);
        expect(readsAs.filter((r) => r.startsWith('MJ_BizApps_Tasks: Tasks')).every((r) => r.endsWith(SYSTEM_USER_ID))).toBe(true);
    });

    describe('moving an assignment onto another task', () => {
        /** A saved assignment on TASK_ID, moved to OTHER_TASK_ID, saved by a caller holding `roles`. */
        function moved(roles: string[] = []): Assignment {
            const a = saved();
            a.old.set('TaskID', TASK_ID);
            a.TaskID = OTHER_TASK_ID;
            a.ContextCurrentUser = { ID: USER_ID, UserRoles: roles.map((Role) => ({ RoleID: Role === 'Tasks Organization Manager' ? MANAGER_ROLE_ID : 'ffffffff-0000-0000-0000-000000000000', Role })) };
            return a;
        }

        beforeEach(() => {
            db.isApproval = false;
            db.exempt = false;
        });

        it('refuses a caller whose update grant is row-filtered to their own assignment (Tasks Assignee)', async () => {
            const result = await moved(['Tasks Assignee']).ValidateAsync();
            expect(result.Success).toBe(false);
            expect(result.Errors[0].Message).toBe(MOVE_REFUSAL);
        });

        it('lets a caller with an unfiltered update grant move it', async () => {
            db.exempt = true;
            expect((await moved().ValidateAsync()).Success).toBe(true);
        });

        it('lets a Tasks Organization Manager move it between two tasks of their organization, read as the system user', async () => {
            const result = await moved(['Tasks Assignee', 'Tasks Organization Manager']).ValidateAsync();
            expect(result.Success).toBe(true);
            expect(readsAs).toContain(`MJ_BizApps_Tasks: Tasks: ${SYSTEM_USER_ID}`);
            expect(readsAs).toContain(`MJ_BizApps_Common: Relationships: ${SYSTEM_USER_ID}`);
        });

        it('refuses a Tasks Organization Manager moving it onto a task of another organization', async () => {
            db.taskOrgs[OTHER_TASK_ID] = OTHER_ORG;
            const result = await moved(['Tasks Assignee', 'Tasks Organization Manager']).ValidateAsync();
            expect(result.Success).toBe(false);
            expect(result.Errors[0].Message).toBe(MOVE_REFUSAL);
        });

        it('refuses a Tasks Organization Manager moving it onto a task of no organization, or one that does not exist', async () => {
            db.taskOrgs[OTHER_TASK_ID] = null;
            expect((await moved(['Tasks Organization Manager']).ValidateAsync()).Success).toBe(false);
            delete db.taskOrgs[OTHER_TASK_ID];
            expect((await moved(['Tasks Organization Manager']).ValidateAsync()).Success).toBe(false);
        });

        it('treats the same task ID in another case as no move', async () => {
            const a = saved();
            a.old.set('TaskID', TASK_ID);
            a.TaskID = TASK_ID.toLowerCase();
            expect((await a.ValidateAsync()).Success).toBe(true);
        });

        it('refuses a move with no signed-in user', async () => {
            const a = moved();
            a.ContextCurrentUser = null;
            expect((await a.ValidateAsync()).Success).toBe(false);
        });
    });

    it('lets a holder of an ApprovalReassignRoles role reassign', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin, Integration');
        db.userRoles = [{ ID: 'ur-1', Role: 'Integration' }];
        const result = await saved(OTHER_PERSON).ValidateAsync();
        expect(result.Success).toBe(true);
        expect(filtersSeen).toContain(`MJ: User Roles: UserID = '${USER_ID}'`);
    });

    it('matches role names trimmed and case-insensitively, whatever the database collation', async () => {
        db.settings.set('ApprovalReassignRoles', ' finance admin ,cfo');
        db.roles = ['Finance Admin', 'CFO'];
        db.userRoles = [{ ID: 'ur-1', Role: 'Finance Admin' }];
        const result = await saved(OTHER_PERSON).ValidateAsync();
        expect(result.Success).toBe(true);
        expect(logError).not.toHaveBeenCalled();
    });

    it('logs one warning naming the configured roles that do not exist, and refuses', async () => {
        db.settings.set('ApprovalReassignRoles', 'Senior Finance, Finance Admin, Nobody');
        db.userRoles = [{ ID: 'ur-1', Role: 'UI' }];
        const result = await saved(OTHER_PERSON).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe(REASSIGN_REFUSAL);
        expect(logError).toHaveBeenCalledTimes(1);
        expect(logError.mock.calls[0][0]).toContain("'Senior Finance', 'Nobody', which are not roles");
    });

    it('refuses self-assignment even for a holder of an ApprovalReassignRoles role', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        db.userRoles = [{ ID: 'ur-1', Role: 'Finance Admin' }];
        const result = await saved(MY_PERSON).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe(SELF_ASSIGN_REFUSAL);
    });

    it('refuses reassignment when the setting names roles the user does not hold', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        const result = await saved(OTHER_PERSON).ValidateAsync();
        expect(result.Success).toBe(false);
    });

    it('does not check a saved assignment whose assignee did not change', async () => {
        const result = await saved().ValidateAsync();
        expect(result.Success).toBe(true);
        expect(filtersSeen).toEqual([]);
    });

    it('leaves ordinary tasks alone: reassign, self-assign and delete all pass', async () => {
        db.isApproval = false;
        expect((await saved(MY_PERSON).ValidateAsync()).Success).toBe(true);
        expect((await created(MY_PERSON).ValidateAsync()).Success).toBe(true);
        const a = saved();
        expect(await a.Delete()).toBe(true);
        expect(a.deleted).toBe(true);
    });

    it('refuses a business user deleting an approval assignment, with a readable message', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        const a = saved();
        expect(await a.Delete()).toBe(false);
        expect(a.deleted).toBe(false);
        expect(a.history[0].Message).toBe(REMOVE_REFUSAL);
    });

    it('lets a holder of an ApprovalReassignRoles role delete an approval assignment', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        db.userRoles = [{ ID: 'ur-1', Role: 'Finance Admin' }];
        const a = saved();
        expect(await a.Delete()).toBe(true);
        expect(a.deleted).toBe(true);
    });

    it('refuses a reassignment or delete with no signed-in user', async () => {
        const moved = saved(OTHER_PERSON);
        moved.ContextCurrentUser = null;
        expect((await moved.ValidateAsync()).Success).toBe(false);
        const removed = saved();
        removed.ContextCurrentUser = null;
        expect(await removed.Delete()).toBe(false);
    });

    it('fails closed when the task cannot be looked up', async () => {
        db.settings.set('ApprovalReassignRoles', 'Finance Admin');
        db.failTaskLookup = true;
        const result = await saved(OTHER_PERSON).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/could not be checked \(database unavailable\)/);
        const a = saved();
        expect(await a.Delete()).toBe(false);
    });
});
