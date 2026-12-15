/**
 * Creator access grant tests for `TaskEntityServer` (MemberJunction/bizapps-tasks#296).
 *
 * When a non-System user or service principal with no linked `Person` (`CreatedByPersonID = null`)
 * creates a task, declarative `trgTask_ProjectEntityAccessPolicy` emits no `Person` Owner grant.
 * `TaskEntityServer` records an `MJ: Access Control Rules` row for the creating user so MJ Core
 * projects a `User` `RecordAccessGrant` (with `MaxVisibilityTier = 0`, `InheritUpHierarchy = 0`)
 * that keeps the task readable/manageable by its creator without leaking Private tasks.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { UserInfo } from '@memberjunction/core';

const TASK_ENTITY_ID = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466';
const SERVICE_USER_ID = '10000000-0000-4000-8000-000000000050';
const HUMAN_USER_ID = '10000000-0000-4000-8000-000000000051';
const SYSTEM_USER_ID = '10000000-0000-4000-8000-0000000000AA';
const HUMAN_PERSON_ID = '20000000-0000-4000-8000-000000000051';
const TASK_ID = '32000000-0000-4000-8000-000000000001';

const SERVICE_USER = {
    ID: SERVICE_USER_ID,
    Name: 'Forms Automation Service',
    Type: 'User',
    UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }],
} as unknown as UserInfo;

const HUMAN_USER = {
    ID: HUMAN_USER_ID,
    Name: 'Human User',
    Type: 'User',
    UserRoles: [{ Role: 'UI', RoleID: 'role-ui' }],
} as unknown as UserInfo;

const SYSTEM_USER = {
    ID: SYSTEM_USER_ID,
    Name: 'System',
    Type: 'Owner',
    UserRoles: [],
} as unknown as UserInfo;

interface CreatedAccessRuleRecord {
    EntityID?: string;
    RecordID?: string;
    GranteeType?: string;
    GranteeID?: string | null;
    CanRead?: boolean;
    CanCreate?: boolean;
    CanUpdate?: boolean;
    CanDelete?: boolean;
    CanShare?: boolean;
    GrantedByUserID?: string;
    TransactionGroup?: unknown;
    RequestedContextUser?: UserInfo;
    NewRecord: ReturnType<typeof vi.fn>;
    Save: ReturnType<typeof vi.fn>;
    LatestResult?: { CompleteMessage: string };
}

const H = vi.hoisted(() => ({
    createdAccessRules: [] as CreatedAccessRuleRecord[],
    systemUserToReturn: null as UserInfo | null,
    accessRuleSaveResult: true,
    accessRuleSaveError: null as Error | null,
    logErrorMock: vi.fn(),
}));

vi.mock('@memberjunction/global', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/global')>()),
    RegisterClass: () => () => {},
}));

vi.mock('@memberjunction/actions', () => ({
    ActionEngineServer: { Instance: { Config: vi.fn(), Actions: [], RunAction: vi.fn() } },
}));

vi.mock('@mj-biz-apps/tasks-core', async () => ({
    ...(await vi.importActual<typeof import('@mj-biz-apps/tasks-core')>('@mj-biz-apps/tasks-core')),
    TaskService: class {
        public async rollupParentProgress() {
            return true;
        }
    },
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();

    const provider = {
        EntityByID: () => null,
        EntityByName: (name: string) => {
            if (name === 'MJ_BizApps_Tasks: Tasks') {
                return { ID: TASK_ENTITY_ID, Name: 'MJ_BizApps_Tasks: Tasks' };
            }
            return null;
        },
        GetEntityObject: async (entityName: string, contextUser?: UserInfo) => {
            if (entityName === 'MJ: Access Control Rules') {
                const record: CreatedAccessRuleRecord = {
                    RequestedContextUser: contextUser,
                    NewRecord: vi.fn(),
                    Save: vi.fn(async () => {
                        if (H.accessRuleSaveError) {
                            throw H.accessRuleSaveError;
                        }
                        return H.accessRuleSaveResult;
                    }),
                    LatestResult: { CompleteMessage: 'simulated grant save failure' },
                };
                H.createdAccessRules.push(record);
                return record;
            }
            return {
                NewRecord: vi.fn(),
                Save: vi.fn(async () => true),
                Load: vi.fn(async () => true),
            };
        },
        RunView: async (params: { EntityName: string; ExtraFilter?: string }, user?: UserInfo) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                if (params.ExtraFilter?.includes(HUMAN_USER_ID) || user?.ID === HUMAN_USER_ID) {
                    return { Success: true, Results: [{ ID: HUMAN_PERSON_ID }] };
                }
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [] };
        },
    };

    return {
        ...actual,
        BaseEntity: class {
            public EntityInfo = { ID: TASK_ENTITY_ID, Name: 'MJ_BizApps_Tasks: Tasks' };
            public ContextCurrentUser: UserInfo | null = SERVICE_USER;
            public Fields: Array<{ CodeName: string; Dirty: boolean; Value: unknown; OldValue: unknown }> = [];
            public IsSaved = false;
            public TransactionGroup: unknown = null;
            public ProviderToUse = provider;
            public RunViewProviderToUse = provider;
            private _fieldValues: Record<string, unknown> = {};

            public DeclareRelatedRecords() {
                return { Items: [] as unknown[] };
            }
            public Get(fieldName: string) {
                return this._fieldValues[fieldName];
            }
            public Set(fieldName: string, value: unknown) {
                this._fieldValues[fieldName] = value;
            }
            public GetAll() {
                return { ...this._fieldValues };
            }
            public RegisterEventHandler() {}
            public Validate() {
                return { Success: true, Errors: [] };
            }
            public async Save() {
                return true;
            }
        },
        BaseEngine: class {
            public static getInstance() {
                return {};
            }
        },
        BaseRemotableOperation: class {},
        LogError: (...args: unknown[]) => H.logErrorMock(...args),
        LogStatus: vi.fn(),
        Metadata: Object.assign(
            class {
                public async GetEntityObject(entityName: string, contextUser?: UserInfo) {
                    return provider.GetEntityObject(entityName, contextUser);
                }
            },
            { Provider: provider },
        ),
        RunView: class {
            public async RunView(params: { EntityName: string }, user?: UserInfo) {
                return provider.RunView(params, user);
            }
        },
        WellKnownUserSource: {
            Instance: {
                IsSystemUser: (u: UserInfo | null | undefined) => u?.ID === SYSTEM_USER_ID,
                GetSystemUser: async () => H.systemUserToReturn,
            },
        },
    };
});

const { TaskEntityServer } = await import('../TaskEntityServer.js');

describe('TaskEntityServer — creator RecordAccessGrant via AccessControlRule (#296)', () => {
    beforeEach(() => {
        H.createdAccessRules.length = 0;
        H.systemUserToReturn = SYSTEM_USER;
        H.accessRuleSaveResult = true;
        H.accessRuleSaveError = null;
        H.logErrorMock.mockClear();
    });

    it('creates a User AccessControlRule for a non-System user with no linked Person on unassigned task create', async () => {
        const task = new TaskEntityServer();
        task.ID = TASK_ID;
        task.Name = 'Form submission follow-up';
        task.Visibility = 'Team';
        task.ContextCurrentUser = SERVICE_USER;

        expect(await task.Save()).toBe(true);
        expect(task.CreatedByPersonID ?? null).toBeNull();

        expect(H.createdAccessRules).toHaveLength(1);
        const rule = H.createdAccessRules[0];
        expect(rule.RequestedContextUser).toBe(SYSTEM_USER);
        expect(rule.NewRecord).toHaveBeenCalledTimes(1);
        expect(rule.Save).toHaveBeenCalledTimes(1);
        expect(rule).toMatchObject({
            EntityID: TASK_ENTITY_ID,
            RecordID: TASK_ID,
            GranteeType: 'User',
            GranteeID: SERVICE_USER_ID,
            CanRead: true,
            CanCreate: false,
            CanUpdate: true,
            CanDelete: true,
            CanShare: true,
            GrantedByUserID: SERVICE_USER_ID,
        });
    });

    it('keeps Private tasks strictly scoped to the creating User principal (never Everyone/Public)', async () => {
        const task = new TaskEntityServer();
        task.ID = TASK_ID;
        task.Name = 'Private service task';
        task.Visibility = 'Private';
        task.ContextCurrentUser = SERVICE_USER;

        expect(await task.Save()).toBe(true);
        expect(H.createdAccessRules).toHaveLength(1);
        expect(H.createdAccessRules[0].GranteeType).toBe('User');
        expect(H.createdAccessRules[0].GranteeID).toBe(SERVICE_USER_ID);
    });

    it('attaches the Task TransactionGroup to the creator AccessControlRule for atomic commit/rollback', async () => {
        const txGroup = { id: 'tx-group-296' };
        const task = new TaskEntityServer();
        task.ID = TASK_ID;
        task.Name = 'Task in TransactionGroup';
        task.ContextCurrentUser = SERVICE_USER;
        task.TransactionGroup = txGroup as never;

        expect(await task.Save()).toBe(true);
        expect(H.createdAccessRules).toHaveLength(1);
        expect(H.createdAccessRules[0].TransactionGroup).toBe(txGroup);
    });

    it('does not create a duplicate AccessControlRule when CreatedByPersonID is stamped (Person Owner policy covers it)', async () => {
        const task = new TaskEntityServer();
        task.ID = TASK_ID;
        task.Name = 'Human-created task';
        task.ContextCurrentUser = HUMAN_USER;

        expect(await task.Save()).toBe(true);
        expect(task.CreatedByPersonID).toBe(HUMAN_PERSON_ID);
        expect(H.createdAccessRules).toHaveLength(0);
    });

    it('does not create an AccessControlRule for the built-in System actor or on task updates', async () => {
        const sysTask = new TaskEntityServer();
        sysTask.ID = TASK_ID;
        sysTask.Name = 'System task';
        sysTask.ContextCurrentUser = SYSTEM_USER;
        expect(await sysTask.Save()).toBe(true);
        expect(H.createdAccessRules).toHaveLength(0);

        const existingTask = new TaskEntityServer();
        existingTask.ID = TASK_ID;
        existingTask.IsSaved = true;
        existingTask.Name = 'Updated unassigned task';
        existingTask.ContextCurrentUser = SERVICE_USER;
        expect(await existingTask.Save()).toBe(true);
        expect(H.createdAccessRules).toHaveLength(0);
    });

    it('falls back to actingUser when GetSystemUser returns null and logs errors without breaking Task.Save', async () => {
        H.systemUserToReturn = null;
        H.accessRuleSaveError = new Error('transient db timeout');

        const task = new TaskEntityServer();
        task.ID = TASK_ID;
        task.Name = 'Resilient task create';
        task.ContextCurrentUser = SERVICE_USER;

        expect(await task.Save()).toBe(true);
        expect(H.createdAccessRules).toHaveLength(1);
        expect(H.createdAccessRules[0].RequestedContextUser).toBe(SERVICE_USER);
        expect(H.logErrorMock).toHaveBeenCalledWith(expect.stringContaining('transient db timeout'));
    });
});
