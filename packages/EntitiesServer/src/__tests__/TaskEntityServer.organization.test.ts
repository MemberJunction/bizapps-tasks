/**
 * TaskEntityServer organization pin: Tasks Assignee may update the tasks assigned to them, and its row
 * filter says nothing about Task.OrganizationID, so a task's organization may change only for a caller
 * with an organization-wide update (an unfiltered grant, or Tasks Organization Manager over both the old
 * and the new organization, read as the system user).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';

const USER_ID = 'B0000000-0000-0000-0000-000000000001';
const SYSTEM_USER_ID = 'B0000000-0000-0000-0000-0000000000FF';
const PERSON_ID = 'C0000000-0000-0000-0000-000000000001';
const MANAGER_ROLE_ID = '90000000-0000-0000-0000-000000000001';
const ASSIGNEE_ROLE_ID = '90000000-0000-0000-0000-000000000002';
const UI_ROLE_ID = '90000000-0000-0000-0000-000000000003';
const ROLE_IDS: Record<string, string> = { 'Tasks Organization Manager': MANAGER_ROLE_ID, 'Tasks Assignee': ASSIGNEE_ROLE_ID, UI: UI_ROLE_ID };
const MY_ORG = '0A000000-0000-0000-0000-000000000001';
const MY_OTHER_ORG = '0A000000-0000-0000-0000-000000000002';
const FOREIGN_ORG = '0A000000-0000-0000-0000-000000000003';
const TASK_ID = '7A000000-0000-0000-0000-000000000001';

const db = {
    exempt: false,
    myOrgs: [MY_ORG, MY_OTHER_ORG] as string[],
    failRelationships: false,
    readsAs: [] as string[],
};

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return { ...actual, RegisterClass: () => () => {} };
});

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    class ValidationErrorInfo { constructor(public Source: string, public Message: string, public Value: unknown, public Type?: string) {} }
    class ValidationResult { Success = true; Errors: ValidationErrorInfo[] = []; }
    const provider = {
        EntityByID: () => null,
        Roles: [
            { ID: MANAGER_ROLE_ID, Name: 'Tasks Organization Manager' },
            { ID: ASSIGNEE_ROLE_ID, Name: 'Tasks Assignee' },
            { ID: UI_ROLE_ID, Name: 'UI' },
        ],
    };
    return {
        ...actual,
        BaseEntity: class {
            public ContextCurrentUser: { ID: string; UserRoles: Array<{ RoleID: string; Role: string }> } | null = { ID: USER_ID, UserRoles: [] };
            public IsSaved = true;
            public ProviderToUse = provider;
            public RunViewProviderToUse = {};
            public EntityInfo = { UserExemptFromRowLevelSecurity: (_u: unknown, type: string) => type === 'Update' && db.exempt };
            public fieldState = new Map<string, { Value: unknown; OldValue: unknown }>();
            public Get(name: string) { return this.fieldState.get(name)?.Value ?? null; }
            public Set(name: string, value: unknown) {
                const prior = this.fieldState.get(name);
                this.fieldState.set(name, { Value: value, OldValue: prior ? prior.OldValue : value });
            }
            /** As BaseEntity.Fields: the subclass's rules find a field by its CodeName. */
            public get Fields(): Array<{ CodeName: string; Dirty: boolean; Value: unknown; OldValue: unknown }> {
                return [...this.fieldState.entries()].map(([CodeName, f]) => ({ CodeName, Dirty: f.Value !== f.OldValue, Value: f.Value, OldValue: f.OldValue }));
            }
            public GetFieldByName(name: string) {
                const f = this.fieldState.get(name);
                return f ? { Dirty: f.Value !== f.OldValue, OldValue: f.OldValue, Value: f.Value } : null;
            }
            public RegisterEventHandler() {}
            public DeclareRelatedRecords() { return { Items: [] as unknown[] }; }
            public async ValidateAsync() { return new ValidationResult(); }
        },
        BaseEngine: class { public static getInstance() { return {}; } },
        BaseRemotableOperation: class {},
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: class { public static Provider = provider; },
        RunView: class {
            public async RunView(p: { EntityName: string }, user?: { ID: string }) {
                db.readsAs.push(`${p.EntityName}: ${user?.ID ?? '(none)'}`);
                // TaskAccessGuard reads the saved task as the caller before any other rule runs.
                if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') return { Success: true, Results: [{ ID: TASK_ID }] };
                if (p.EntityName === 'MJ_BizApps_Common: People') return { Success: true, Results: [{ ID: PERSON_ID }] };
                if (p.EntityName === 'MJ_BizApps_Common: Relationships') {
                    return db.failRelationships
                        ? { Success: false, Results: [], ErrorMessage: 'database unavailable' }
                        : { Success: true, Results: db.myOrgs.map((ToOrganizationID) => ({ ToOrganizationID })) };
                }
                return { Success: true, Results: [] };
            }
        },
        ValidationErrorInfo,
        ValidationResult,
        ValidationErrorType: { Failure: 'Failure', Warning: 'Warning' },
        WellKnownUserSource: {
            Instance: {
                GetSystemUser: async () => ({ ID: SYSTEM_USER_ID, UserRoles: [] }),
                IsSystemUser: (user: { ID: string } | null | undefined) => user?.ID === SYSTEM_USER_ID,
            },
        },
    };
});

vi.mock('@memberjunction/actions', () => ({
    ActionEngineServer: { Instance: { Config: vi.fn().mockResolvedValue(undefined), Actions: [], RunAction: vi.fn() } },
}));

vi.mock('@mj-biz-apps/tasks-core', async () => ({
    ...(await vi.importActual<typeof import('@mj-biz-apps/tasks-core')>('@mj-biz-apps/tasks-core')),
    TaskService: class { public async rollupParentProgress() { return true; } },
}));

const { TaskEntityServer, ORGANIZATION_CHANGE_REFUSAL } = await import('../TaskEntityServer.js');
type Server = InstanceType<typeof TaskEntityServer> & {
    fieldState: Map<string, { Value: unknown; OldValue: unknown }>;
    ContextCurrentUser: { ID: string; UserRoles: Array<{ RoleID: string; Role: string }> } | null;
};

/** A saved task of `from`, moved to `to`, saved by a caller holding `roles`. */
function moved(from: string | null, to: string | null, roles: string[] = ['Tasks Assignee']): Server {
    const t = new TaskEntityServer() as Server;
    t.fieldState.set('ID', { Value: TASK_ID, OldValue: TASK_ID });
    t.fieldState.set('OrganizationID', { Value: to, OldValue: from });
    t.ContextCurrentUser = {
        ID: USER_ID,
        UserRoles: roles.map((Role) => ({ RoleID: ROLE_IDS[Role], Role })),
    };
    return t;
}

describe('TaskEntityServer — the organization of a saved task', () => {
    beforeEach(() => {
        db.exempt = false;
        db.myOrgs = [MY_ORG, MY_OTHER_ORG];
        db.failRelationships = false;
        db.readsAs = [];
    });

    it('opts in to async validation so the rule always runs', () => {
        expect(moved(MY_ORG, MY_ORG).DefaultSkipAsyncValidation).toBe(false);
    });

    it('refuses a Tasks Assignee moving their task into another organization', async () => {
        const result = await moved(MY_ORG, FOREIGN_ORG).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors.map((e) => e.Message)).toContain(ORGANIZATION_CHANGE_REFUSAL);
    });

    it('refuses a Tasks Assignee clearing or setting the organization', async () => {
        expect((await moved(MY_ORG, null).ValidateAsync()).Success).toBe(false);
        expect((await moved(null, MY_ORG).ValidateAsync()).Success).toBe(false);
    });

    it('leaves a caller who holds no scoped role to their own roles\' row filters (a UI user changing the organization)', async () => {
        // The UI role's update grant is row-filtered, so this caller is not exempt; MJ's check of that filter decides.
        expect((await moved(MY_ORG, FOREIGN_ORG, ['UI']).ValidateAsync()).Success).toBe(true);
        expect((await moved(MY_ORG, null, ['UI']).ValidateAsync()).Success).toBe(true);
        expect((await moved(null, MY_ORG, []).ValidateAsync()).Success).toBe(true);
        // Nothing was read for the organization rule: only the access guard's reads of the task itself.
        expect(db.readsAs.filter((r) => !r.startsWith('MJ_BizApps_Tasks: Tasks: '))).toEqual([]);
    });

    it('still refuses a caller who holds UI and a scoped role', async () => {
        const result = await moved(MY_ORG, FOREIGN_ORG, ['UI', 'Tasks Assignee']).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors.map((e) => e.Message)).toContain(ORGANIZATION_CHANGE_REFUSAL);
    });

    it('lets a caller with an unfiltered update grant change it', async () => {
        db.exempt = true;
        expect((await moved(MY_ORG, FOREIGN_ORG).ValidateAsync()).Success).toBe(true);
    });

    it('lets a Tasks Organization Manager move a task between two of their organizations, read as the system user', async () => {
        const result = await moved(MY_ORG, MY_OTHER_ORG, ['Tasks Assignee', 'Tasks Organization Manager']).ValidateAsync();
        expect(result.Success).toBe(true);
        expect(db.readsAs).toContain(`MJ_BizApps_Common: Relationships: ${SYSTEM_USER_ID}`);
    });

    it('refuses a Tasks Organization Manager moving a task to an organization that is not theirs', async () => {
        expect((await moved(MY_ORG, FOREIGN_ORG, ['Tasks Organization Manager']).ValidateAsync()).Success).toBe(false);
        expect((await moved(FOREIGN_ORG, MY_ORG, ['Tasks Assignee', 'Tasks Organization Manager']).ValidateAsync()).Success).toBe(false);
    });

    it('does not check a task whose organization did not change, or changed only in case', async () => {
        expect((await moved(MY_ORG, MY_ORG).ValidateAsync()).Success).toBe(true);
        expect((await moved(MY_ORG, MY_ORG.toLowerCase()).ValidateAsync()).Success).toBe(true);
        // Only the access guard's read of the task itself: the organization rule read nothing.
        expect(db.readsAs).toEqual([`MJ_BizApps_Tasks: Tasks: ${USER_ID}`, `MJ_BizApps_Tasks: Tasks: ${USER_ID}`]);
    });

    it('does not check a new task (its create filter decides)', async () => {
        const t = moved(null, FOREIGN_ORG);
        t.IsSaved = false;
        expect((await t.ValidateAsync()).Success).toBe(true);
    });

    it('fails closed when organization membership cannot be read', async () => {
        db.failRelationships = true;
        const result = await moved(MY_ORG, MY_OTHER_ORG, ['Tasks Organization Manager']).ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/could not be checked \(database unavailable\)/);
    });

    it('refuses an organization change with no signed-in user', async () => {
        const t = moved(MY_ORG, MY_OTHER_ORG);
        t.ContextCurrentUser = null;
        expect((await t.ValidateAsync()).Success).toBe(false);
    });
});
