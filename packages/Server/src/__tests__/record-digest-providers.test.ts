import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { EntityInfo, RunView, UserInfo, type IMetadataProvider, type RunViewParams, type RunViewResult } from '@memberjunction/core';
import { BaseSingleton, GetGlobalObjectStore, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import { TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    CreateTasksRecordDigestProviders,
    RegisterTasksRecordDigestProviders,
    SanitizeDigestEvidenceText,
    TASK_DIGEST_SELECT_FIELDS,
    TASKS_DIGEST_OWNER_APP,
    TASKS_DIGEST_PROVIDER_KEYS,
    TASKS_DIGEST_TARGET_TYPE_IDS,
    TasksPartyOpenDigestProvider,
    type RecordDigestCollectionContextLike,
    type RecordDigestSourceProviderContract,
    type RecordDigestTypeSourceLike,
} from '../custom/record-digest-providers.js';

const __dirname = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = join(__dirname, '..', '..', '..', '..');

// Synthetic International Cheesemakers Federation (ICF) fixtures matching more-cheese data
const PERSON_LIV_ID = 'C94BDCF1-D9BC-5A0B-A944-278E6D4D6C5B';
const PERSON_OTHER_ID = '1B9C43A3-7290-522E-B8B2-0DF886F32ED1';
const ORG_PLUMGATE_ID = 'C2C1B64B-5E5B-504C-8ED6-5FD291B2B771';
const ORG_EXCLUDED_ID = 'D2C1B64B-5E5B-504C-8ED6-5FD291B2B772';

const USER_ANALYST_ID = '10000000-0000-4000-8000-000000000001';
const USER_SYSTEM_ID = '10000000-0000-4000-8000-000000000002';
const ROLE_UI_ID = '20000000-0000-4000-8000-000000000001';
const ROLE_RESTRICTED_ID = '20000000-0000-4000-8000-000000000002';

const TASK_OVERDUE_ID = 'ECC011FA-72A3-5DBC-ABC4-F4462F1DD08A';
const TASK_UPCOMING_ID = 'B36AC43C-6E1F-5AC7-9E55-9EB51A69FBB1';
const TASK_LINKED_ID = '2C0A83A5-10BE-59B4-A79C-010F9BAB3BD4';
const TASK_CREATED_ID = '42903146-16C2-512D-AB5B-67FFD75782F1';
const TASK_UNDATED_ID = '3A4AF38D-251D-5146-B035-35904D301678';
const TASK_PRIVATE_ID = '99999999-6E1F-5AC7-9E55-9EB51A69FBB1';
const TASK_COMPLETED_ID = '57BDDFFC-4CD7-5096-A0BB-A85B441883F8';
const TASK_HIDDEN_ASSIGN_ID = '88888888-6E1F-5AC7-9E55-9EB51A69FBB1';
const TASK_POST_CUTOFF_ID = '77777777-6E1F-5AC7-9E55-9EB51A69FBB1';
const TASK_ORG_DIRECT_ID = '66666666-6E1F-5AC7-9E55-9EB51A69FBB1';
const TASK_ORG_LINKED_ID = '55555555-6E1F-5AC7-9E55-9EB51A69FBB1';
const TASK_ORG_UNDATED_ID = '44444444-6E1F-5AC7-9E55-9EB51A69FBB1';

const ASSIGN_OVERDUE_ID = 'A1000000-0000-4000-8000-000000000001';
const ASSIGN_UPCOMING_ID = 'A1000000-0000-4000-8000-000000000002';
const ASSIGN_HIDDEN_ID = 'A1000000-0000-4000-8000-000000000003';
const LINK_LIV_ID = 'BD12AE2F-B355-5A4B-BECF-1C974F8D887D';
const LINK_ORG_ID = 'B1000000-0000-4000-8000-000000000001';

const ENTITY_IDS: Record<string, string> = {
    'MJ_BizApps_Common: People': 'E1000000-0000-4000-8000-000000000001',
    'MJ_BizApps_Common: Organizations': 'E1000000-0000-4000-8000-000000000002',
    'MJ_BizApps_Tasks: Tasks': 'E2000000-0000-4000-8000-000000000001',
    'MJ_BizApps_Tasks: Task Assignments': 'E2000000-0000-4000-8000-000000000002',
    'MJ_BizApps_Tasks: Task Links': 'E2000000-0000-4000-8000-000000000003',
};

interface MockEntityOptions {
    canRead?: boolean;
    canReadByRole?: Record<string, boolean>;
    deniedReadFields?: string[];
    deniedReadFieldsByRole?: Record<string, string[]>;
}

function makeMockUser(opts?: { id?: string; type?: 'User' | 'Owner'; roleIds?: string[]; name?: string }): UserInfo {
    const id = opts?.id ?? USER_ANALYST_ID;
    const roleIds = opts?.roleIds ?? [ROLE_UI_ID];
    return new UserInfo(undefined, {
        ID: id,
        Name: opts?.name ?? 'ICF Member Analyst',
        Email: 'analyst@morecheese.example',
        Type: opts?.type ?? 'User',
        IsActive: true,
        UserRoles: roleIds.map((roleId) => ({ RoleID: roleId, UserID: id })),
    });
}

function makeRunViewResult(
    results: Record<string, unknown>[],
    opts?: { success?: boolean; errorMessage?: string },
): RunViewResult<Record<string, unknown>> {
    return {
        Success: opts?.success ?? true,
        Results: results,
        UserViewRunID: '',
        RowCount: results.length,
        TotalRowCount: results.length,
        ExecutionTime: 1,
        ErrorMessage: opts?.errorMessage ?? '',
    };
}

function filterString(params: RunViewParams): string {
    return typeof params.ExtraFilter === 'string' ? params.ExtraFilter : '';
}

function hasAnyMatchingRole(user: UserInfo, roleMap: Record<string, unknown>): string | null {
    for (const r of user.UserRoles ?? []) {
        if (!r?.RoleID) continue;
        for (const key of Object.keys(roleMap)) {
            if (UUIDsEqual(r.RoleID, key)) {
                return key;
            }
        }
    }
    return null;
}

/**
 * Genuine `EntityInfo` fixture overriding permission and FLS hooks consumed by
 * `@memberjunction/core`'s `ProjectEntityValuesForUser` without type-assertion shortcuts.
 */
function makeMockEntity(name: string, opts?: MockEntityOptions): EntityInfo {
    const entity = new EntityInfo({
        ID: ENTITY_IDS[name] ?? 'E9999999-0000-4000-8000-000000000000',
        Name: name,
    });
    const baseCanRead = opts?.canRead ?? true;
    const baseDenied = new Set((opts?.deniedReadFields ?? []).map((f) => f.toLowerCase()));
    const roleDeniedMap = opts?.deniedReadFieldsByRole ?? {};
    const roleCanReadMap = opts?.canReadByRole ?? {};

    Object.defineProperty(entity, 'FieldLevelSecurityApplies', {
        get: () => baseDenied.size > 0 || Object.keys(roleDeniedMap).length > 0,
        configurable: true,
    });

    vi.spyOn(entity, 'GetDeniedReadFields').mockImplementation((user: UserInfo) => {
        const denied = new Set<string>(baseDenied);
        const matchedRole = hasAnyMatchingRole(user, roleDeniedMap);
        if (matchedRole) {
            for (const f of roleDeniedMap[matchedRole]) {
                denied.add(f.toLowerCase());
            }
        }
        return denied;
    });

    vi.spyOn(entity, 'GetUserPermisions').mockImplementation((user: UserInfo) => {
        let canRead = baseCanRead;
        const matchedRole = hasAnyMatchingRole(user, roleCanReadMap);
        if (matchedRole) {
            canRead = roleCanReadMap[matchedRole];
        }
        return {
            ID: entity.ID,
            Entity: entity,
            User: user,
            CanRead: canRead,
            CanCreate: false,
            CanUpdate: false,
            CanDelete: false,
        };
    });

    return entity;
}

function makeMockProvider(entities: Record<string, EntityInfo>): IMetadataProvider {
    const list = Object.values(entities);
    const byName = new Map(Object.entries(entities).map(([k, v]) => [k.toLowerCase(), v]));
    const provider: Pick<IMetadataProvider, 'Entities' | 'EntityByName' | 'EntityByID'> = {
        Entities: list,
        EntityByName: (name: string) => byName.get(name.toLowerCase()),
        EntityByID: (id: string) => list.find((e) => UUIDsEqual(e.ID, id)),
    };
    return new Proxy(provider, {
        get(target, prop, receiver) {
            return Reflect.get(target, prop, receiver);
        },
    }) as IMetadataProvider;
}

function makePersonSource(overrides?: Partial<RecordDigestTypeSourceLike>): RecordDigestTypeSourceLike {
    return {
        SourceKey: TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        OwnerApp: TASKS_DIGEST_OWNER_APP,
        Kind: 'Plugin',
        ProviderKey: TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        ProviderVersion: '1.0.0',
        TrustTier: 'High',
        MaxRecords: 15,
        MaxDepth: 1,
        MaxCostUSD: 0,
        ConfigurationJSON: '{"partyEntityName":"MJ_BizApps_Common: People","excludePrivateVisibility":true,"includeOverdueFlag":true}',
        Enabled: true,
        ...overrides,
    };
}

function makeOrgSource(overrides?: Partial<RecordDigestTypeSourceLike>): RecordDigestTypeSourceLike {
    return {
        SourceKey: TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        OwnerApp: TASKS_DIGEST_OWNER_APP,
        Kind: 'Plugin',
        ProviderKey: TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        ProviderVersion: '1.0.0',
        TrustTier: 'High',
        MaxRecords: 15,
        MaxDepth: 1,
        MaxCostUSD: 0,
        ConfigurationJSON: '{"partyEntityName":"MJ_BizApps_Common: Organizations","excludePrivateVisibility":true,"includeOverdueFlag":true}',
        Enabled: true,
        ...overrides,
    };
}

function makeContext(overrides: Partial<RecordDigestCollectionContextLike> & {
    Source: RecordDigestTypeSourceLike;
    Provider: IMetadataProvider;
}): RecordDigestCollectionContextLike {
    const targetEntityName = overrides.TargetEntityName ?? 'MJ_BizApps_Common: People';
    const isOrg = targetEntityName.toLowerCase().includes('organizations');
    return {
        DigestType: isOrg
            ? {
                  ID: TASKS_DIGEST_TARGET_TYPE_IDS.ORGANIZATION_PROFILE,
                  TypeKey: 'common.organization.profile',
                  Name: 'Organization Profile',
                  Purpose: 'ICF organization profile',
                  OwnerApp: 'BizApps Common',
              }
            : {
                  ID: TASKS_DIGEST_TARGET_TYPE_IDS.PERSON_PROFESSIONAL,
                  TypeKey: 'common.person.professional',
                  Name: 'Person Professional Dossier',
                  Purpose: 'ICF professional dossier',
                  OwnerApp: 'BizApps Common',
              },
        TargetEntityID: ENTITY_IDS[targetEntityName] ?? ENTITY_IDS['MJ_BizApps_Common: People'],
        TargetEntityName: targetEntityName,
        TargetRecordID: isOrg ? ORG_PLUMGATE_ID : PERSON_LIV_ID,
        TargetRecordFields: isOrg
            ? { Name: 'Plumgate Farm' }
            : { DisplayName: 'Liv Chevalier', Title: 'Creamery Manager' },
        BuildUser: makeMockUser(),
        ReaderRoleID: ROLE_UI_ID,
        Limits: {
            MaxCostUSD: 0.35,
            MaxDurationSeconds: 45,
            MaxDepth: 2,
            MaxRecords: 50,
            IdentityMatchThreshold: 0.85,
        },
        RemainingCostUSD: 0.35,
        RemainingRecords: 50,
        DeadlineEpochMs: Date.now() + 30_000,
        Profile: {
            Purpose: isOrg ? 'ICF organization profile' : 'ICF professional dossier',
            ReaderRoleID: ROLE_UI_ID,
        },
        AllowedFields: [],
        ...overrides,
    };
}

/**
 * Mirrors MJ core's ES2022 `RecordDigestSourceProviderRegistry extends BaseSingleton` where
 * `super()` publishes `this` to `GetGlobalObjectStore()` BEFORE `private readonly providersByKey`
 * field initializers execute.
 */
class RecordDigestSourceProviderRegistry extends BaseSingleton<RecordDigestSourceProviderRegistry> {
    private readonly providersByKey = new Map<string, RecordDigestSourceProviderContract>();
    public registerCalls = 0;
    public triggerReentrantLookup = false;

    protected constructor() {
        super();
    }

    public static get Instance(): RecordDigestSourceProviderRegistry {
        return super.getInstance<RecordDigestSourceProviderRegistry>();
    }

    public Register(provider: RecordDigestSourceProviderContract): void {
        this.registerCalls += 1;
        this.providersByKey.set(provider.ProviderKey.trim().toLowerCase(), provider);
        if (this.triggerReentrantLookup) {
            this.triggerReentrantLookup = false;
            this.Get(provider.ProviderKey);
        }
    }

    public Get(providerKey: string): RecordDigestSourceProviderContract | undefined {
        return this.providersByKey.get(providerKey.trim().toLowerCase());
    }

    public Has(providerKey: string): boolean {
        return this.providersByKey.has(providerKey.trim().toLowerCase());
    }

    public List(): RecordDigestSourceProviderContract[] {
        return Array.from(this.providersByKey.values()).sort((a, b) => a.ProviderKey.localeCompare(b.ProviderKey));
    }

    public ResolveForSource(source: RecordDigestTypeSourceLike): RecordDigestSourceProviderContract | undefined {
        const key = source.ProviderKey?.trim();
        return key ? this.Get(key) : undefined;
    }
}

interface MockRunViewReturn {
    Success: boolean;
    Results?: Record<string, unknown>[];
    ErrorMessage?: string;
}

describe('BizApps Tasks Record Digest metadata & source provider', () => {
    let runViewMock: ReturnType<typeof vi.fn<[RunViewParams, UserInfo?], Promise<MockRunViewReturn>>>;

    beforeEach(() => {
        runViewMock = vi.fn<[RunViewParams, UserInfo?], Promise<MockRunViewReturn>>();
        const stubRunView = new RunView();
        vi.spyOn(stubRunView, 'RunView').mockImplementation(
            async <T = Record<string, unknown>>(params: RunViewParams, contextUser?: UserInfo): Promise<RunViewResult<T>> => {
                const raw = await runViewMock(params, contextUser);
                const rows = raw.Results ?? [];
                const full: RunViewResult<T> = {
                    Success: raw.Success,
                    Results: rows as T[],
                    UserViewRunID: '',
                    RowCount: rows.length,
                    TotalRowCount: rows.length,
                    ExecutionTime: 1,
                    ErrorMessage: raw.ErrorMessage ?? '',
                };
                return full;
            },
        );
        vi.spyOn(RunView, 'FromMetadataProvider').mockReturnValue(stubRunView);
    });

    afterEach(() => {
        vi.useRealTimers();
        vi.restoreAllMocks();
        TasksLimitsResolver.Instance.ClearConfigOverrides();
        const store = GetGlobalObjectStore();
        if (store) {
            delete store['___SINGLETON__RecordDigestSourceProviderRegistry'];
            delete store['___MJ_RECORD_DIGEST_PENDING_PROVIDERS__'];
            delete store['___MJ_RECORD_DIGEST_REGISTRY_HOOK_INSTALLED__'];
        }
    });

    it('declares valid Record Digest Source metadata with unique UUIDs, exact 25-field allowlists, and directoryOrder wiring', () => {
        const syncConfig = JSON.parse(readFileSync(join(REPO_ROOT, 'metadata', '.mj-sync.json'), 'utf8')) as {
            directoryOrder: string[];
        };
        expect(syncConfig.directoryOrder).toContain('record-digest-type-sources');

        const folderSync = JSON.parse(
            readFileSync(join(REPO_ROOT, 'metadata', 'record-digest-type-sources', '.mj-sync.json'), 'utf8'),
        ) as { entity: string };
        expect(folderSync.entity).toBe('MJ: Record Digest Type Sources');

        const sources = JSON.parse(
            readFileSync(
                join(REPO_ROOT, 'metadata', 'record-digest-type-sources', '.tasks-record-digest-sources.json'),
                'utf8',
            ),
        ) as Array<{ fields: Record<string, unknown>; primaryKey: { ID: string } }>;
        expect(sources).toHaveLength(4);

        const normalizedIds = sources.map((r) => NormalizeUUID(r.primaryKey.ID));
        expect(new Set(normalizedIds).size).toBe(4);

        const expectedTypeIds = new Set([
            NormalizeUUID(TASKS_DIGEST_TARGET_TYPE_IDS.PERSON_PROFESSIONAL),
            NormalizeUUID(TASKS_DIGEST_TARGET_TYPE_IDS.ORGANIZATION_PROFILE),
        ]);
        const providersByKey = new Map(
            CreateTasksRecordDigestProviders().map((p) => [p.ProviderKey, p]),
        );

        for (const row of sources) {
            expect(IsValidUUID(row.primaryKey.ID)).toBe(true);
            const typeId = String(row.fields['RecordDigestTypeID']);
            expect(IsValidUUID(typeId)).toBe(true);
            expect(expectedTypeIds.has(NormalizeUUID(typeId))).toBe(true);
            expect(row.fields['OwnerApp']).toBe(TASKS_DIGEST_OWNER_APP);
            const sourceKey = String(row.fields['SourceKey']);
            expect([
                TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
                TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS,
            ]).toContain(sourceKey);
            expect(row.fields['ProviderKey']).toBe(sourceKey);
            expect(row.fields['TrustTier']).toBe('High');
            expect(row.fields['MaxDepth']).toBe(1);
            expect(row.fields['MaxCostUSD']).toBe(0);

            if (sourceKey === TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN) {
                expect(row.fields['SourceEntityID']).toBe('@lookup:MJ: Entities.Name=MJ_BizApps_Tasks: Tasks');
                expect(row.fields['Sequence']).toBe(60);
                expect(row.fields['MaxRecords']).toBe(15);
                const allowedFields = JSON.parse(String(row.fields['AllowedFieldsJSON'])) as string[];
                expect(allowedFields).toEqual([...TASK_DIGEST_SELECT_FIELDS]);
            } else {
                expect(row.fields['SourceEntityID']).toBe('@lookup:MJ: Entities.Name=MJ_BizApps_Tasks: Meetings');
                expect(row.fields['Sequence']).toBe(65);
                expect(row.fields['MaxRecords']).toBe(15);
                const allowedFields = JSON.parse(String(row.fields['AllowedFieldsJSON'])) as string[];
                expect(allowedFields.length).toBeGreaterThan(0);
            }

            const provider = providersByKey.get(String(row.fields['ProviderKey']));
            expect(provider).toBeDefined();
            const validation = provider!.ValidateConfiguration({
                SourceKey: String(row.fields['SourceKey']),
                OwnerApp: String(row.fields['OwnerApp']),
                Kind: row.fields['Kind'] as 'Plugin',
                ProviderKey: String(row.fields['ProviderKey']),
                TrustTier: row.fields['TrustTier'] as 'High',
                ConfigurationJSON: String(row.fields['ConfigurationJSON'] ?? '{}'),
                Enabled: Boolean(row.fields['Enabled']),
            });
            expect(validation.Valid, validation.Errors.join('; ')).toBe(true);
        }
    });

    it('M-06: rejects invalid ConfigurationJSON consistently in both ValidateConfiguration and Collect without issuing queries', async () => {
        const provider = new TasksPartyOpenDigestProvider();
        const mockProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
        });

        const invalidConfigs = [
            '{"partyEntityName":"MJ_BizApps_Common: Contacts"}',
            '{"excludePrivateVisibility":"yes"}',
            '{"unknownOption":true}',
            '[1, 2, 3]',
            '{not-valid-json',
        ];

        for (const badJson of invalidConfigs) {
            const source = makePersonSource({ ConfigurationJSON: badJson });
            expect(provider.ValidateConfiguration(source).Valid).toBe(false);
            await expect(provider.Collect(makeContext({ Provider: mockProvider, Source: source }))).rejects.toThrow();
        }
        expect(runViewMock).not.toHaveBeenCalled();
    });

    it('H-01: enforces builder ∩ audience permissions, FLS intersection, and non-Owner audience RunView user even when BuildUser is System/Owner', async () => {
        const ownerUser = makeMockUser({
            id: USER_SYSTEM_ID,
            type: 'Owner',
            roleIds: [ROLE_UI_ID],
            name: 'System',
        });

        // Case 1: ReaderRoleID lacks CanRead on Tasks -> fail closed even though BuildUser is Owner
        const deniedAudienceProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks', {
                canRead: true,
                canReadByRole: { [ROLE_RESTRICTED_ID]: false },
            }),
        });
        const srcProvider = new TasksPartyOpenDigestProvider();
        const deniedRes = await srcProvider.Collect(makeContext({
            Provider: deniedAudienceProvider,
            BuildUser: ownerUser,
            ReaderRoleID: ROLE_RESTRICTED_ID,
            Profile: { Purpose: 'ICF dossier', ReaderRoleID: ROLE_RESTRICTED_ID },
            Source: makePersonSource(),
        }));
        expect(deniedRes.Evidence).toHaveLength(0);
        expect(runViewMock).not.toHaveBeenCalled();

        // Case 2: ReaderRoleID can read Tasks but FLS denies BlockedReason for ReaderRoleID ONLY
        const flsAudienceProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks', {
                deniedReadFieldsByRole: { [ROLE_RESTRICTED_ID]: ['BlockedReason'] },
            }),
        });

        runViewMock.mockImplementation(async (params: RunViewParams, contextUser?: UserInfo) => {
            // Query MUST run with non-Owner audience UserInfo scoped solely to ROLE_RESTRICTED_ID!
            expect(contextUser?.IsOwner).toBe(false);
            expect(contextUser?.UserRoles.map((r) => NormalizeUUID(r.RoleID))).toEqual([
                NormalizeUUID(ROLE_RESTRICTED_ID),
            ]);
            if (filterString(params).includes('DueAt IS NOT NULL')) {
                return makeRunViewResult([{
                    ID: TASK_OVERDUE_ID,
                    Name: 'Renewal outreach — Alessia Gallo',
                    Status: 'Blocked',
                    Priority: 'High',
                    DueAt: '2026-08-07T17:31:00Z',
                    BlockedReason: 'AUDIENCE_DENIED_BLOCKER',
                    CreatedByPersonID: PERSON_LIV_ID,
                    Visibility: 'Team',
                }].slice(0, params.MaxRows));
            }
            return makeRunViewResult([]);
        });

        const res = await srcProvider.Collect(makeContext({
            Provider: flsAudienceProvider,
            BuildUser: ownerUser,
            ReaderRoleID: ROLE_RESTRICTED_ID,
            Profile: {
                Purpose: 'ICF dossier',
                ReaderRoleID: ROLE_RESTRICTED_ID,
                KnowledgeCutoffISO: '2026-08-20T00:00:00Z',
            },
            Source: makePersonSource(),
        }));
        expect(res.Evidence).toHaveLength(1);
        expect(res.Evidence[0].ExcerptText).toContain('status: Blocked');
        expect(res.Evidence[0].ExcerptText).not.toContain('AUDIENCE_DENIED_BLOCKER');

        // Case 3: Missing / empty context.ReaderRoleID fails closed even if Profile.ReaderRoleID is valid
        runViewMock.mockReset();
        const emptyContextRoleRes = await srcProvider.Collect(makeContext({
            Provider: flsAudienceProvider,
            BuildUser: ownerUser,
            ReaderRoleID: '',
            Profile: { Purpose: 'ICF dossier', ReaderRoleID: ROLE_UI_ID },
            Source: makePersonSource(),
        }));
        expect(emptyContextRoleRes.Evidence).toHaveLength(0);
        expect(runViewMock).not.toHaveBeenCalled();

        // Case 4: Restricted AllowedFields suppresses Assignment Role label
        const assignRoleProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments'),
        });
        runViewMock.mockReset();
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return makeRunViewResult([{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, Role: 'Reviewer', HideAssigneeIdentity: false }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks' && filterString(params).includes('DueAt IS NOT NULL')) {
                return makeRunViewResult([{ ID: TASK_OVERDUE_ID, Name: 'Scoped Task', Status: 'Open', DueAt: '2026-08-07T00:00:00Z', Visibility: 'Team' }]);
            }
            return makeRunViewResult([]);
        });
        const restrictedFieldsRes = await srcProvider.Collect(makeContext({
            Provider: assignRoleProvider,
            Source: makePersonSource(),
            AllowedFields: ['ID', 'Name'],
        }));
        expect(restrictedFieldsRes.Evidence).toHaveLength(1);
        expect(restrictedFieldsRes.Evidence[0].ExcerptText).toBe('Task (Assigned)');
        expect(restrictedFieldsRes.Evidence[0].ExcerptText).not.toContain('Reviewer');
    });

    it('collects open ICF Person tasks with SQL cutoff pushdown, HideAssigneeIdentity, Private, FLS, AllowedFields, deterministic SHA-256 fingerprint, and no fabricated status (M-04, M-08, M-09)', async () => {
        const provider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks', {
                deniedReadFields: ['BlockedReason'],
            }),
            // FLS denies reading Role on Task Assignments
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments', {
                deniedReadFields: ['Role'],
            }),
            'MJ_BizApps_Tasks: Task Links': makeMockEntity('MJ_BizApps_Tasks: Task Links'),
        });

        const inProgressStatus: mjBizAppsTasksTaskEntity['Status'] = 'InProgress';
        const openStatus: mjBizAppsTasksTaskEntity['Status'] = 'Open';
        const completedStatus: mjBizAppsTasksTaskEntity['Status'] = 'Completed';
        const highPriority: mjBizAppsTasksTaskEntity['Priority'] = 'High';
        const criticalPriority: mjBizAppsTasksTaskEntity['Priority'] = 'Critical';
        const atRiskHealth: mjBizAppsTasksTaskEntity['HealthStatus'] = 'AtRisk';
        const highSlaRisk: mjBizAppsTasksTaskEntity['PredictedSLARiskBand'] = 'High';
        const teamVis: mjBizAppsTasksTaskEntity['Visibility'] = 'Team';
        const privateVis: mjBizAppsTasksTaskEntity['Visibility'] = 'Private';

        runViewMock.mockImplementation(async (params: RunViewParams) => {
            const extraFilter = filterString(params);
            expect(params.CacheLocal).toBe(false);
            expect(Array.isArray(params.Fields) && params.Fields.length > 0).toBe(true);
            expect(params.OrderBy).toContain('ID ASC');

            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                expect(extraFilter).toContain('HideAssigneeIdentity IS NULL OR HideAssigneeIdentity = 0');
                expect(extraFilter).toContain("__mj_UpdatedAt <= '2026-08-20T00:00:00.000Z'");
                expect(extraFilter).toContain("AssignedAt <= '2026-08-20T00:00:00.000Z'");
                return {
                    Success: true,
                    Results: [
                        {
                            ID: ASSIGN_OVERDUE_ID,
                            TaskID: TASK_OVERDUE_ID,
                            Role: 'FLS_DENIED_ROLE',
                            Status: 'InProgress',
                            HideAssigneeIdentity: false,
                            AssignedAt: '2026-07-15T10:00:00Z',
                            __mj_UpdatedAt: '2026-08-05T10:00:00Z',
                        },
                        {
                            ID: ASSIGN_UPCOMING_ID,
                            TaskID: TASK_UPCOMING_ID,
                            Role: 'Owner',
                            Status: 'Pending',
                            HideAssigneeIdentity: false,
                            AssignedAt: '2026-07-20T10:00:00Z',
                            __mj_UpdatedAt: '2026-08-10T10:00:00Z',
                        },
                        // Defensive check: hidden assignment returned despite SQL filter MUST be ignored
                        {
                            ID: ASSIGN_HIDDEN_ID,
                            TaskID: TASK_HIDDEN_ASSIGN_ID,
                            Role: 'Reviewer',
                            Status: 'InProgress',
                            HideAssigneeIdentity: true,
                            AssignedAt: '2026-07-22T10:00:00Z',
                            __mj_UpdatedAt: '2026-08-11T10:00:00Z',
                        },
                    ].slice(0, params.MaxRows),
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                expect(extraFilter).toContain('RecordUUID');
                expect(extraFilter).toContain("__mj_UpdatedAt <= '2026-08-20T00:00:00.000Z'");
                return {
                    Success: true,
                    Results: [
                        {
                            ID: LINK_LIV_ID,
                            TaskID: TASK_LINKED_ID,
                            __mj_UpdatedAt: '2026-08-06T09:00:00Z',
                        },
                    ].slice(0, params.MaxRows),
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                expect(extraFilter).toContain("Status NOT IN ('Completed', 'Cancelled')");
                expect(extraFilter).toContain("Visibility <> 'Private'");
                expect(extraFilter).not.toContain(TASK_HIDDEN_ASSIGN_ID);
                if (extraFilter.includes('DueAt IS NOT NULL')) {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: TASK_UPCOMING_ID,
                                Name: 'Renewal outreach — Marcus Chen (ICF-000102) <script>alert(1)</script>',
                                Description: 'Follow up with <b>Marcus Chen</b> on ICF annual membership renewal.',
                                Type: 'Outreach',
                                Status: openStatus,
                                Priority: highPriority,
                                DueAt: '2026-08-21T11:53:00Z',
                                PercentComplete: 0,
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-08-10T10:00:00Z',
                            },
                            {
                                ID: TASK_OVERDUE_ID,
                                Name: 'Renewal outreach — Alessia Gallo (ICF-100064)',
                                Description: 'EXCLUDED_BY_ALLOWED_FIELDS_DESC',
                                Type: 'Outreach',
                                Status: inProgressStatus,
                                Priority: criticalPriority,
                                DueAt: '2026-08-07T17:31:00Z',
                                PercentComplete: 10,
                                BlockedReason: 'RESTRICTED_FLS_BLOCKER_SECRET',
                                HealthStatus: atRiskHealth,
                                PredictedSLARiskBand: highSlaRisk,
                                PredictedSLABreachProbability: 0.84,
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-08-08T12:00:00Z',
                            },
                            {
                                ID: TASK_LINKED_ID,
                                Name: 'Renewal outreach — Lea Chevalier (ICF-100105)',
                                Type: 'Outreach',
                                Status: inProgressStatus,
                                Priority: highPriority,
                                DueAt: '2026-08-17T08:12:00Z',
                                PercentComplete: 10,
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-08-12T08:00:00Z',
                            },
                            {
                                ID: TASK_CREATED_ID,
                                Name: 'Renewal outreach — Priit Hruby (ICF-100364)',
                                Type: 'Outreach',
                                Status: openStatus,
                                Priority: highPriority,
                                DueAt: '2026-08-01T09:31:00Z',
                                PercentComplete: 0,
                                CreatedByPersonID: PERSON_LIV_ID,
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-08-02T09:00:00Z',
                            },
                            // Defensive filtering tests: Private, Completed, and Post-Cutoff MUST be excluded
                            {
                                ID: TASK_PRIVATE_ID,
                                Name: 'Private HR Review',
                                Status: openStatus,
                                Priority: highPriority,
                                DueAt: '2026-08-10T09:00:00Z',
                                Visibility: privateVis,
                                __mj_UpdatedAt: '2026-08-09T09:00:00Z',
                            },
                            {
                                ID: TASK_COMPLETED_ID,
                                Name: 'Collect comments on the draft standard (Standards)',
                                Status: completedStatus,
                                Priority: highPriority,
                                DueAt: '2026-08-05T09:00:00Z',
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-08-05T09:00:00Z',
                            },
                            {
                                ID: TASK_POST_CUTOFF_ID,
                                Name: 'Post-cutoff future update',
                                Status: openStatus,
                                Priority: highPriority,
                                DueAt: '2026-09-01T09:00:00Z',
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-09-05T09:00:00Z',
                            },
                        ].slice(0, params.MaxRows),
                    };
                }
                if (extraFilter.includes('DueAt IS NULL')) {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: TASK_UNDATED_ID,
                                Name: 'General committee notes review',
                                Type: 'Outreach',
                                Status: inProgressStatus,
                                Priority: highPriority,
                                DueAt: null,
                                PercentComplete: 25,
                                CreatedByPersonID: PERSON_LIV_ID,
                                Visibility: teamVis,
                                __mj_UpdatedAt: '2026-08-14T09:00:00Z',
                            },
                        ].slice(0, params.MaxRows),
                    };
                }
            }
            return { Success: true, Results: [] };
        });

        const srcProvider = new TasksPartyOpenDigestProvider();
        const result = await srcProvider.Collect(makeContext({
            Provider: provider,
            Profile: {
                Purpose: 'ICF professional dossier',
                ReaderRoleID: ROLE_UI_ID,
                KnowledgeCutoffISO: '2026-08-20T00:00:00Z',
            },
            Source: makePersonSource(),
            // Omit `Description` from AllowedFields to verify real evidence-bearing field stripping
            AllowedFields: [
                'ID', 'Name', 'Type', 'Status', 'Priority', 'DueAt',
                'PercentComplete', 'BlockedReason', 'HealthStatus',
                'PredictedSLARiskBand', 'PredictedSLABreachProbability', 'CreatedByPersonID', '__mj_UpdatedAt',
            ],
        }));

        expect(result.CostUSD).toBe(0);
        expect(result.LimitHit).toBeNull();
        // 3 assignments + 1 link + 7 dated task rows + 1 undated task row = 12 cumulative examined
        expect(result.RecordsExamined).toBe(12);
        expect(result.Evidence).toHaveLength(5);

        // Overdue tasks sorted earliest due date first, undated task last
        expect(result.Evidence[0].SourceRecordID).toBe(TASK_CREATED_ID);
        expect(result.Evidence[0].Title).toContain('[OVERDUE]');
        expect(result.Evidence[0].ExcerptText).toContain('Creator');
        expect(result.Evidence[0].ExcerptText).toContain('OVERDUE by 18d');

        expect(result.Evidence[1].SourceRecordID).toBe(TASK_OVERDUE_ID);
        expect(result.Evidence[1].Title).toContain('[OVERDUE]');
        // FLS denied Role on Task Assignments -> falls back cleanly to `(Assigned)` without leaking role name
        expect(result.Evidence[1].ExcerptText).toContain('Outreach task (Assigned)');
        expect(result.Evidence[1].ExcerptText).not.toContain('FLS_DENIED_ROLE');
        expect(result.Evidence[1].ExcerptText).toContain('health: AtRisk');
        expect(result.Evidence[1].ExcerptText).toContain('SLA risk: High (84%)');
        expect(result.Evidence[1].ExcerptText).not.toContain('RESTRICTED_FLS_BLOCKER_SECRET');
        expect(result.Evidence[1].ExcerptText).not.toContain('EXCLUDED_BY_ALLOWED_FIELDS_DESC');

        expect(result.Evidence[2].SourceRecordID).toBe(TASK_LINKED_ID);
        expect(result.Evidence[2].ExcerptText).toContain('Linked');

        expect(result.Evidence[3].SourceRecordID).toBe(TASK_UPCOMING_ID);
        expect(result.Evidence[3].Title).toBe('Renewal outreach — Marcus Chen (ICF-000102)');
        expect(result.Evidence[3].Metadata?.['IsOverdue']).toBe(false);

        expect(result.Evidence[4].SourceRecordID).toBe(TASK_UNDATED_ID);
        expect(result.Evidence[4].Metadata?.['DueAtISO']).toBeNull();

        // Verify exact deterministic SHA-256 fingerprint calculation
        const ev0 = result.Evidence[0];
        const expectedSha = createHash('sha256')
            .update(`${ev0.EvidenceLocator}\n${ev0.ExcerptText}\n${ev0.SourceDateISO ?? ''}`, 'utf8')
            .digest('hex');
        expect(ev0.ContentFingerprint).toBe(expectedSha);

        // M-04: When Status is excluded from AllowedFields, never fabricate 'status: Open' for an InProgress task
        runViewMock.mockReset();
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks' && filterString(params).includes('DueAt IS NOT NULL')) {
                return makeRunViewResult([{
                    ID: TASK_OVERDUE_ID,
                    Name: 'Status-Restricted Task',
                    Status: 'InProgress',
                    DueAt: '2026-08-07T17:31:00Z',
                    Visibility: 'Team',
                    CreatedByPersonID: PERSON_LIV_ID,
                }]);
            }
            return makeRunViewResult([]);
        });
        const noStatusRes = await srcProvider.Collect(makeContext({
            Provider: provider,
            Source: makePersonSource(),
            AllowedFields: ['ID', 'Name'],
        }));
        expect(noStatusRes.Evidence).toHaveLength(1);
        expect(noStatusRes.Evidence[0].ExcerptText).not.toContain('status: Open');
        expect(noStatusRes.Evidence[0].Metadata?.['Status']).toBeNull();

        // M-04: FLS denying TaskID on Task Assignments & Task Links suppresses discovery involvement
        const deniedTaskIdProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments', {
                deniedReadFields: ['TaskID'],
            }),
            'MJ_BizApps_Tasks: Task Links': makeMockEntity('MJ_BizApps_Tasks: Task Links', {
                deniedReadFields: ['TaskID'],
            }),
        });
        runViewMock.mockReset();
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return makeRunViewResult([{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, Role: 'Owner', HideAssigneeIdentity: false }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return makeRunViewResult([{ ID: LINK_LIV_ID, TaskID: TASK_LINKED_ID }]);
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                // Neither TASK_OVERDUE_ID nor TASK_LINKED_ID may appear in ExtraFilter
                expect(filterString(params)).not.toContain(TASK_OVERDUE_ID);
                expect(filterString(params)).not.toContain(TASK_LINKED_ID);
            }
            return makeRunViewResult([]);
        });
        const deniedDiscoveryRes = await srcProvider.Collect(makeContext({
            Provider: deniedTaskIdProvider,
            Source: makePersonSource(),
        }));
        expect(deniedDiscoveryRes.Evidence).toHaveLength(0);

        // M-08: Strict ISO cutoff rejects non-ISO dates, calendar rollovers, and whitespace-only strings
        for (const badCutoff of ['not-a-date', '2026-02-30T00:00:00Z', '08/20/2026', '   ']) {
            await expect(srcProvider.Collect(makeContext({
                Provider: provider,
                Profile: { Purpose: 'ICF dossier', ReaderRoleID: ROLE_UI_ID, KnowledgeCutoffISO: badCutoff },
                Source: makePersonSource(),
            }))).rejects.toThrow(/KnowledgeCutoffISO/i);
        }
    });

    it('collects Organization open tasks across dated and undated passes while filtering Private visibility', async () => {
        const provider = makeMockProvider({
            'MJ_BizApps_Common: Organizations': makeMockEntity('MJ_BizApps_Common: Organizations'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Links': makeMockEntity('MJ_BizApps_Tasks: Task Links'),
        });

        runViewMock.mockImplementation(async (params: RunViewParams) => {
            const extraFilter = filterString(params);
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [{ ID: LINK_ORG_ID, TaskID: TASK_ORG_LINKED_ID }].slice(0, params.MaxRows),
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                expect(extraFilter).toContain(`OrganizationID = '${ORG_PLUMGATE_ID}'`);
                expect(extraFilter).toContain(TASK_ORG_LINKED_ID);
                if (extraFilter.includes('DueAt IS NOT NULL')) {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: TASK_ORG_DIRECT_ID,
                                Name: 'Annual Cold-Storage Sanitation Audit',
                                Type: 'Compliance',
                                Status: 'Blocked',
                                Priority: 'Critical',
                                DueAt: '2026-08-10T12:00:00Z',
                                PercentComplete: 45,
                                BlockedReason: 'Waiting on third-party lab swab certificate',
                                HealthStatus: 'OffTrack',
                                PredictedSLARiskBand: 'Critical',
                                OrganizationID: ORG_PLUMGATE_ID,
                                Visibility: 'Organization',
                                __mj_UpdatedAt: '2026-08-15T12:00:00Z',
                            },
                            {
                                ID: TASK_ORG_LINKED_ID,
                                Name: 'ICF Packaging Label Renewal',
                                Type: 'Operations',
                                Status: 'InProgress',
                                Priority: 'Medium',
                                DueAt: '2026-09-15T12:00:00Z',
                                PercentComplete: 60,
                                HealthStatus: 'OnTrack',
                                Visibility: 'Team',
                                __mj_UpdatedAt: '2026-08-16T12:00:00Z',
                            },
                        ].slice(0, params.MaxRows),
                    };
                }
                if (extraFilter.includes('DueAt IS NULL')) {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: TASK_ORG_UNDATED_ID,
                                Name: 'Quarterly vat inspection backlog',
                                Status: 'Open',
                                Priority: 'Low',
                                DueAt: null,
                                OrganizationID: ORG_PLUMGATE_ID,
                                Visibility: 'Organization',
                                __mj_UpdatedAt: '2026-08-17T12:00:00Z',
                            },
                            {
                                ID: TASK_PRIVATE_ID,
                                Name: 'Confidential Executive Compensation Note',
                                Status: 'Open',
                                Priority: 'High',
                                DueAt: null,
                                OrganizationID: ORG_PLUMGATE_ID,
                                Visibility: 'Private',
                                __mj_UpdatedAt: '2026-08-16T12:00:00Z',
                            },
                        ].slice(0, params.MaxRows),
                    };
                }
            }
            return { Success: true, Results: [] };
        });

        const srcProvider = new TasksPartyOpenDigestProvider();
        const result = await srcProvider.Collect(makeContext({
            Provider: provider,
            TargetEntityName: 'MJ_BizApps_Common: Organizations',
            TargetRecordID: ORG_PLUMGATE_ID,
            Profile: {
                Purpose: 'ICF org profile',
                ReaderRoleID: ROLE_UI_ID,
                KnowledgeCutoffISO: '2026-08-20T00:00:00Z',
            },
            Source: makeOrgSource(),
        }));

        expect(result.Evidence).toHaveLength(3);
        expect(result.RecordsExamined).toBe(5);
        expect(result.LimitHit).toBeNull();
        expect(result.Evidence[0].SourceRecordID).toBe(TASK_ORG_DIRECT_ID);
        expect(result.Evidence[0].Title).toContain('[OVERDUE]');
        expect(result.Evidence[0].ExcerptText).toContain('blocked: Waiting on third-party lab swab certificate');
        expect(result.Evidence[0].ExcerptText).toContain('SLA risk: Critical');
        expect(result.Evidence[1].SourceRecordID).toBe(TASK_ORG_LINKED_ID);
        expect(result.Evidence[1].ExcerptText).toContain('Linked');
        expect(result.Evidence[2].SourceRecordID).toBe(TASK_ORG_UNDATED_ID);
    });

    it('M-07: chunks discovered task IDs when SqlInClauseChunkSize is smaller than discovered count without discarding IDs', async () => {
        TasksLimitsResolver.Instance.RegisterConfigOverrides({
            ResourceGuards: { SqlInClauseChunkSize: 1 },
        });
        const provider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments'),
        });

        const taskQueries: string[] = [];
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            const extraFilter = filterString(params);
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return {
                    Success: true,
                    Results: [
                        { ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, Role: 'Owner', HideAssigneeIdentity: false },
                        { ID: ASSIGN_UPCOMING_ID, TaskID: TASK_UPCOMING_ID, Role: 'Owner', HideAssigneeIdentity: false },
                    ].slice(0, params.MaxRows),
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks' && extraFilter.includes('DueAt IS NOT NULL')) {
                taskQueries.push(extraFilter);
                if (extraFilter.includes(TASK_OVERDUE_ID)) {
                    return {
                        Success: true,
                        Results: [{ ID: TASK_OVERDUE_ID, Name: 'Chunk 1 Task', Status: 'Open', DueAt: '2026-08-07T00:00:00Z', Visibility: 'Team' }],
                    };
                }
                if (extraFilter.includes(TASK_UPCOMING_ID)) {
                    return {
                        Success: true,
                        Results: [{ ID: TASK_UPCOMING_ID, Name: 'Chunk 2 Task', Status: 'Open', DueAt: '2026-08-21T00:00:00Z', Visibility: 'Team' }],
                    };
                }
            }
            return { Success: true, Results: [] };
        });

        const srcProvider = new TasksPartyOpenDigestProvider();
        const res = await srcProvider.Collect(makeContext({
            Provider: provider,
            Source: makePersonSource({ MaxRecords: 10 }),
        }));

        expect(taskQueries).toHaveLength(2);
        expect(taskQueries[0]).toContain(TASK_OVERDUE_ID);
        expect(taskQueries[1]).toContain(TASK_UPCOMING_ID);
        expect(taskQueries[1]).not.toContain('CreatedByPersonID');
        expect(res.Evidence.map((e) => e.SourceRecordID)).toEqual([TASK_OVERDUE_ID, TASK_UPCOMING_ID]);
    });

    it('H2, H-02 & H4: charges full materialized batch counts even on deadline exit and separates local cap from global Record Limit', async () => {
        const provider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Common: Organizations': makeMockEntity('MJ_BizApps_Common: Organizations'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments'),
            'MJ_BizApps_Tasks: Task Links': makeMockEntity('MJ_BizApps_Tasks: Task Links'),
        });

        const srcProvider = new TasksPartyOpenDigestProvider();

        // H2: RemainingRecords = 1, Task Assignments returns 1 excluded row -> stops immediately
        runViewMock.mockResolvedValueOnce({
            Success: true,
            Results: [{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, HideAssigneeIdentity: false }],
        });
        const h2Res = await srcProvider.Collect(makeContext({
            Provider: provider,
            RemainingRecords: 1,
            Profile: {
                Purpose: 'ICF dossier',
                ReaderRoleID: ROLE_UI_ID,
                ExcludedRecordIDs: [TASK_OVERDUE_ID.toLowerCase()],
            },
            Source: makePersonSource(),
        }));
        expect(runViewMock).toHaveBeenCalledTimes(1);
        expect(h2Res.RecordsExamined).toBe(1);
        expect(h2Res.Evidence).toHaveLength(0);
        expect(h2Res.LimitHit).toBe('Record Limit');

        // H4: Local Source.MaxRecords = 1 with Global RemainingRecords = 50 -> local cap returns LimitHit: null
        runViewMock.mockReset();
        runViewMock.mockResolvedValueOnce({
            Success: true,
            Results: [{
                ID: TASK_ORG_DIRECT_ID,
                Name: 'Sanitation Audit',
                Status: 'Open',
                Priority: 'High',
                DueAt: '2026-08-10T12:00:00Z',
                OrganizationID: ORG_PLUMGATE_ID,
                Visibility: 'Organization',
            }],
        });
        const h4Res = await srcProvider.Collect(makeContext({
            Provider: provider,
            TargetEntityName: 'MJ_BizApps_Common: Organizations',
            TargetRecordID: ORG_PLUMGATE_ID,
            RemainingRecords: 50,
            Source: makeOrgSource({ MaxRecords: 1 }),
        }));
        expect(runViewMock).toHaveBeenCalledTimes(1);
        expect(h4Res.Evidence).toHaveLength(1);
        expect(h4Res.RecordsExamined).toBe(1);
        expect(h4Res.LimitHit).toBeNull();
    });

    it('H-02, H3, M-02 & M-03: accounts returned rows on deadline expiry, checks synchronous boundaries, and preserves RunView errors over timeout', async () => {
        vi.useFakeTimers();
        vi.setSystemTime(new Date('2026-08-20T12:00:00.000Z'));

        const provider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments'),
            'MJ_BizApps_Tasks: Task Links': makeMockEntity('MJ_BizApps_Tasks: Task Links'),
        });
        const srcProvider = new TasksPartyOpenDigestProvider();

        // H-02 scenario 1: Assignment query returns 1 row AFTER deadline expires -> RecordsExamined MUST be 1
        runViewMock.mockImplementationOnce(async () => {
            vi.advanceTimersByTime(2_000);
            return {
                Success: true,
                Results: [{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, HideAssigneeIdentity: false }],
            };
        });
        const expiredAssignRes = await srcProvider.Collect(makeContext({
            Provider: provider,
            DeadlineEpochMs: Date.now() + 500,
            Source: makePersonSource(),
        }));
        expect(runViewMock).toHaveBeenCalledTimes(1);
        expect(expiredAssignRes.LimitHit).toBe('Time Limit');
        expect(expiredAssignRes.RecordsExamined).toBe(1);
        expect(expiredAssignRes.Evidence).toHaveLength(0);

        // H-02 scenario 2: Assignment returns 1 row, Links returns 0, Task query returns 1 row AFTER deadline -> RecordsExamined MUST be 2
        runViewMock.mockReset();
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return {
                    Success: true,
                    Results: [{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, HideAssigneeIdentity: false }],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: [] };
            }
            vi.advanceTimersByTime(2_000);
            return {
                Success: true,
                Results: [{ ID: TASK_OVERDUE_ID, Name: 'Late Task', Status: 'Open', DueAt: '2026-08-07T00:00:00Z', Visibility: 'Team' }],
            };
        });
        const expiredTaskRes = await srcProvider.Collect(makeContext({
            Provider: provider,
            DeadlineEpochMs: Date.now() + 500,
            Source: makePersonSource(),
        }));
        expect(expiredTaskRes.LimitHit).toBe('Time Limit');
        expect(expiredTaskRes.RecordsExamined).toBe(2);
        expect(expiredTaskRes.Evidence).toHaveLength(0);

        // M-02: Reaching exact deadline during final assignment processing with MaxRecords=1 returns Time Limit
        runViewMock.mockReset();
        const exactDeadline = Date.now() + 500;
        const clockAdvancingAssignEntity = makeMockEntity('MJ_BizApps_Tasks: Task Assignments', {
            deniedReadFields: ['Status'],
        });
        vi.spyOn(clockAdvancingAssignEntity, 'GetDeniedReadFields').mockImplementation(() => {
            // Advance clock to exact deadline during assignment row processing
            vi.setSystemTime(exactDeadline);
            return new Set<string>();
        });
        const exactDeadlineProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': clockAdvancingAssignEntity,
        });
        runViewMock.mockResolvedValueOnce(
            makeRunViewResult([{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, HideAssigneeIdentity: false }]),
        );
        const exactDeadlineRes = await srcProvider.Collect(makeContext({
            Provider: exactDeadlineProvider,
            DeadlineEpochMs: exactDeadline,
            Source: makePersonSource({ MaxRecords: 1 }),
        }));
        expect(exactDeadlineRes.RecordsExamined).toBe(1);
        expect(exactDeadlineRes.LimitHit).toBe('Time Limit');

        // M-03: RunView failure arriving AFTER deadline MUST still throw instead of being swallowed as Time Limit
        runViewMock.mockReset();
        runViewMock.mockImplementationOnce(async () => {
            vi.advanceTimersByTime(2_000);
            return makeRunViewResult([], { success: false, errorMessage: 'Transient database timeout' });
        });
        await expect(srcProvider.Collect(makeContext({
            Provider: provider,
            DeadlineEpochMs: Date.now() + 500,
            Source: makePersonSource(),
        }))).rejects.toThrow(/Transient database timeout/);
    });

    it('M-05: enforces normalized entity and record exclusions consistently across targets, related parties, assignments, links, and tasks', async () => {
        const provider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks'),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments'),
            'MJ_BizApps_Tasks: Task Links': makeMockEntity('MJ_BizApps_Tasks: Task Links'),
        });
        const srcProvider = new TasksPartyOpenDigestProvider();

        // Excluded target entity fails closed with 0 queries
        const excludedTargetRes = await srcProvider.Collect(makeContext({
            Provider: provider,
            Profile: {
                Purpose: 'ICF dossier',
                ReaderRoleID: ROLE_UI_ID,
                ExcludedEntityNames: ['MJ_BizApps_Common: People'],
            },
            Source: makePersonSource(),
        }));
        expect(excludedTargetRes.Evidence).toHaveLength(0);
        expect(runViewMock).not.toHaveBeenCalled();

        // Excluded related Organizations entity strips organization name; excluded org/creator/assignment/link IDs filter rows
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return {
                    Success: true,
                    Results: [{ ID: ASSIGN_OVERDUE_ID, TaskID: TASK_OVERDUE_ID, HideAssigneeIdentity: false }],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [{ ID: LINK_LIV_ID, TaskID: TASK_LINKED_ID }],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks' && filterString(params).includes('DueAt IS NOT NULL')) {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: TASK_UPCOMING_ID,
                            Name: 'Visible Task With Org',
                            Status: 'Open',
                            DueAt: '2026-08-21T00:00:00Z',
                            OrganizationID: ORG_PLUMGATE_ID,
                            Organization: 'Plumgate Farm',
                            CreatedByPersonID: PERSON_LIV_ID,
                            Visibility: 'Team',
                        },
                        {
                            ID: TASK_CREATED_ID,
                            Name: 'Task Under Excluded Org',
                            Status: 'Open',
                            DueAt: '2026-08-22T00:00:00Z',
                            OrganizationID: ORG_EXCLUDED_ID,
                            CreatedByPersonID: PERSON_LIV_ID,
                            Visibility: 'Team',
                        },
                        {
                            ID: TASK_LINKED_ID,
                            Name: 'Task By Excluded Creator',
                            Status: 'Open',
                            DueAt: '2026-08-23T00:00:00Z',
                            CreatedByPersonID: PERSON_OTHER_ID,
                            Visibility: 'Team',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const res = await srcProvider.Collect(makeContext({
            Provider: provider,
            Profile: {
                Purpose: 'ICF dossier',
                ReaderRoleID: ROLE_UI_ID,
                ExcludedEntityNames: ['MJ_BizApps_Common: Organizations'],
                ExcludedRecordIDs: [ASSIGN_OVERDUE_ID, LINK_LIV_ID, ORG_EXCLUDED_ID, PERSON_OTHER_ID],
            },
            Source: makePersonSource(),
        }));
        expect(res.Evidence).toHaveLength(1);
        expect(res.Evidence[0].SourceRecordID).toBe(TASK_UPCOMING_ID);
        expect(res.Evidence[0].ExcerptText).not.toContain('Plumgate Farm');

        // M-05: When ExcludedRecordIDs is non-empty and RunView FLS strips OrganizationID while
        // retaining Organization, fail closed and omit Organization name from excerpt
        runViewMock.mockReset();
        runViewMock.mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks' && filterString(params).includes('DueAt IS NOT NULL')) {
                return makeRunViewResult([{
                    ID: TASK_UPCOMING_ID,
                    Name: 'Task With FLS-Stripped OrganizationID',
                    Status: 'Open',
                    DueAt: '2026-08-21T00:00:00Z',
                    // OrganizationID stripped by RunView FLS, only Organization name remained
                    Organization: 'Secret Excluded Creamery',
                    CreatedByPersonID: PERSON_LIV_ID,
                    Visibility: 'Team',
                }]);
            }
            return makeRunViewResult([]);
        });
        const flsStrippedOrgRes = await srcProvider.Collect(makeContext({
            Provider: provider,
            Profile: {
                Purpose: 'ICF dossier',
                ReaderRoleID: ROLE_UI_ID,
                ExcludedRecordIDs: [ORG_EXCLUDED_ID],
            },
            Source: makePersonSource(),
        }));
        expect(flsStrippedOrgRes.Evidence).toHaveLength(1);
        expect(flsStrippedOrgRes.Evidence[0].ExcerptText).not.toContain('Secret Excluded Creamery');
    });

    it('fails closed on unreadable Tasks entity (CanRead=false), malformed IDs, and zero depth', async () => {
        const restrictedProvider = makeMockProvider({
            'MJ_BizApps_Common: People': makeMockEntity('MJ_BizApps_Common: People'),
            'MJ_BizApps_Tasks: Tasks': makeMockEntity('MJ_BizApps_Tasks: Tasks', { canRead: false }),
            'MJ_BizApps_Tasks: Task Assignments': makeMockEntity('MJ_BizApps_Tasks: Task Assignments'),
        });
        const srcProvider = new TasksPartyOpenDigestProvider();

        const denied = await srcProvider.Collect(makeContext({
            Provider: restrictedProvider,
            Source: makePersonSource(),
        }));
        expect(denied.Evidence).toHaveLength(0);
        expect(runViewMock).not.toHaveBeenCalled();

        const badId = await srcProvider.Collect(makeContext({
            Provider: restrictedProvider,
            TargetRecordID: "' OR 1=1 --",
            Source: makePersonSource(),
        }));
        expect(badId.Evidence).toHaveLength(0);

        const zeroDepth = await srcProvider.Collect(makeContext({
            Provider: restrictedProvider,
            Source: makePersonSource({ MaxDepth: 0 }),
        }));
        expect(zeroDepth.LimitHit).toBe('Depth Limit');
    });

    it('H1 & M-01: registers tasks.party.open and tasks.party.meetings across startup orders, guards re-entrant lookups, and skips stale replaced registries', async () => {
        // Order A: Tasks bootstraps BEFORE RecordDigestSourceProviderRegistry.Instance is created
        RegisterTasksRecordDigestProviders();
        const lateRegistry = RecordDigestSourceProviderRegistry.Instance;
        lateRegistry.triggerReentrantLookup = true;
        expect(lateRegistry.List().map((p) => p.ProviderKey)).toEqual([
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS,
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        ]);
        // M-01: Re-entrant Get() inside Register() MUST NOT register either provider twice
        expect(lateRegistry.registerCalls).toBe(2);
        expect(lateRegistry.Get(TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN)).toBeDefined();
        expect(lateRegistry.Get(TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS)).toBeDefined();

        // M-01: Registry deletion + replacement before microtask fires must NOT drain into old registry
        // AND MUST drain into the replacement registry without stranding pending providers!
        const store = GetGlobalObjectStore();
        if (store) {
            delete store['___SINGLETON__RecordDigestSourceProviderRegistry'];
            delete store['___MJ_RECORD_DIGEST_PENDING_PROVIDERS__'];
            delete store['___MJ_RECORD_DIGEST_REGISTRY_HOOK_INSTALLED__'];
        }
        RegisterTasksRecordDigestProviders();
        const replacedRegistry = RecordDigestSourceProviderRegistry.Instance;
        // Delete singleton property directly before microtask executes, then construct replacement
        if (store) {
            delete store['___SINGLETON__RecordDigestSourceProviderRegistry'];
        }
        const replacementRegistry = RecordDigestSourceProviderRegistry.Instance;
        await Promise.resolve();
        expect(replacedRegistry.registerCalls).toBe(0);
        expect(replacementRegistry.List().map((p) => p.ProviderKey)).toEqual([
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS,
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        ]);
        const pendingAfterReplace = store?.['___MJ_RECORD_DIGEST_PENDING_PROVIDERS__'];
        expect(pendingAfterReplace instanceof Map ? pendingAfterReplace.size : 0).toBe(0);

        // Order B: Registry created FIRST, Tasks bootstraps SECOND
        if (store) {
            delete store['___SINGLETON__RecordDigestSourceProviderRegistry'];
            delete store['___MJ_RECORD_DIGEST_PENDING_PROVIDERS__'];
            delete store['___MJ_RECORD_DIGEST_REGISTRY_HOOK_INSTALLED__'];
        }
        const earlyRegistry = RecordDigestSourceProviderRegistry.Instance;
        expect(earlyRegistry.List()).toHaveLength(0);
        RegisterTasksRecordDigestProviders();
        expect(earlyRegistry.List().map((p) => p.ProviderKey)).toEqual([
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS,
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
        ]);
    });

    it('L-02: strips scripts, styles, iframes, and control chars linearly while preserving Unicode offsets (e.g., İstanbul)', () => {
        const dirty = 'Task <script type="text/javascript">evil()</script><style>body{}</style><iframe>x</iframe><b>ICF</b>\u0007 review';
        expect(SanitizeDigestEvidenceText(dirty)).toBe('Task ICF review');

        const unicodeInput = 'İstanbul <style>.x{color:red}</style> committee review';
        expect(SanitizeDigestEvidenceText(unicodeInput)).toBe('İstanbul committee review');
    });
});
