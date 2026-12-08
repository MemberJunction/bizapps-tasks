import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
    EntityInfo,
    EntityPermissionType,
    RowLevelSecurityFilterInfo,
    UserInfo,
    type RowFilterParameterBinder,
} from '@memberjunction/core';

interface RowLevelSecurityFilterRecord {
    primaryKey: { ID: string };
    fields: {
        Name: string;
        Description: string;
        FilterText: string;
        PlatformVariants?: string;
    };
}

interface EntityPermissionRecord {
    primaryKey: { ID: string };
    fields: {
        CanRead?: number | boolean;
        CanCreate?: number | boolean;
        CanUpdate?: number | boolean;
        CanDelete?: number | boolean;
        ReadRLSFilterID?: string;
        CreateRLSFilterID?: string;
        UpdateRLSFilterID?: string;
        DeleteRLSFilterID?: string;
    };
}

interface RolePermissionEntityRecord {
    primaryKey: { ID: string };
    fields: {
        Name: string;
    };
    relatedEntities?: {
        'MJ: Entity Permissions'?: EntityPermissionRecord[];
    };
}

interface PlatformVariantsPayload {
    FilterText?: {
        postgresql?: string;
    };
    _meta?: {
        translatedBy?: string;
        sourceDialect?: string;
        verified?: boolean;
        derivedFromPolymorphicTemplate?: boolean;
        privateGuardApplied?: boolean;
        templateHash?: string;
        templateMarker?: string;
        templateSpec?: {
            AnchorEntityID?: string;
            LinkTableName?: string;
            LinkFKColumn?: string;
            TargetRecordUUIDColumn?: string;
        };
    };
}

interface HierarchyConfigRecord {
    fields: { Name: string };
    relatedEntities?: {
        'MJ: Entity Fields'?: Array<{
            primaryKey: { ID: string };
            fields: {
                Configuration?: {
                    Hierarchy?: {
                        IsHierarchy?: boolean;
                        MaintainClosure?: boolean;
                        ClosureInheritanceScope?: string;
                        ClosureInheritanceCondition?: {
                            Field: string;
                            Op: string;
                            Values?: Array<string | number | boolean>;
                        };
                        MaxClosureDepth?: number;
                    };
                };
            };
        }>;
    };
}

interface EntityAccessPolicyRecord {
    primaryKey: { ID: string };
    fields: {
        EntityID: string;
        Name: string;
        PolicyKind: string;
        SourceEntityID?: string;
        TargetRecordField: string;
        PrincipalSourceType?: string;
        PrincipalIDField?: string;
        ParentEntityField?: string;
        DefaultMaxVisibilityTier: number;
        InheritUpHierarchy: boolean;
        PropagatesToLinked: boolean;
        CanRead: boolean;
        CanUpdate: boolean;
        CanDelete: boolean;
        CanShare: boolean;
        ConditionRulesJSON?: string;
        IsActive: boolean;
    };
}

const currentDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(currentDir, '../../../..');

const REQUIRED_GOVERNED_ENTITIES: ReadonlyArray<{
    EntityName: string;
    ExpectedReadFilter: string;
}> = [
    { EntityName: 'MJ_BizApps_Tasks: Tasks', ExpectedReadFilter: 'Tasks: Visible Tasks' },
    { EntityName: 'MJ_BizApps_Tasks: Task Assignments', ExpectedReadFilter: 'Tasks: Rows Of Visible Tasks' },
    { EntityName: 'MJ_BizApps_Tasks: Task Dependencies', ExpectedReadFilter: 'Tasks: Visible Task Dependencies' },
    { EntityName: 'MJ_BizApps_Tasks: Task Check Ins', ExpectedReadFilter: 'Tasks: Rows Of Visible Tasks' },
    { EntityName: 'MJ_BizApps_Tasks: Task Comments', ExpectedReadFilter: 'Tasks: Rows Of Visible Tasks' },
    { EntityName: 'MJ_BizApps_Tasks: Task Links', ExpectedReadFilter: 'Tasks: Rows Of Visible Tasks' },
    { EntityName: 'MJ_BizApps_Tasks: Task Activities', ExpectedReadFilter: 'Tasks: Rows Of Visible Tasks' },
    { EntityName: 'MJ_BizApps_Tasks: Task Time Entries', ExpectedReadFilter: 'Tasks: Visible Task Time Entries' },
    { EntityName: 'MJ_BizApps_Tasks: Meetings', ExpectedReadFilter: 'Tasks: Visible Meetings' },
    { EntityName: 'MJ_BizApps_Tasks: Work Reports', ExpectedReadFilter: 'UI: Work Reports - Author or Supervisor Chain' },
    { EntityName: 'MJ_BizApps_Tasks: Task Risk Assessments', ExpectedReadFilter: 'Tasks: Rows Of Visible Tasks' },
];

const LOOKUP_PREFIX = '@lookup:MJ: Row Level Security Filters.Name=';
const TEST_USER_ID = '11111111-2222-4333-8444-555555555555';
const UI_ROLE_ID = 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E';

function loadRlsFilters(): RowLevelSecurityFilterRecord[] {
    const taskFilters = JSON.parse(
        readFileSync(resolve(repoRoot, 'metadata/row-level-security-filters/.row-level-security-filters.json'), 'utf8'),
    ) as RowLevelSecurityFilterRecord[];
    const workReportFilters = JSON.parse(
        readFileSync(resolve(repoRoot, 'metadata/row-level-security-filters/.work-report-rls-filters.json'), 'utf8'),
    ) as RowLevelSecurityFilterRecord[];
    return [...taskFilters, ...workReportFilters];
}

function loadRolePermissions(): RolePermissionEntityRecord[] {
    return JSON.parse(
        readFileSync(resolve(repoRoot, 'metadata/entities/.ui-role-permissions.json'), 'utf8'),
    ) as RolePermissionEntityRecord[];
}

function assertParenthesesBalanced(sql: string, label: string): void {
    let depth = 0;
    let inString = false;
    for (let i = 0; i < sql.length; i++) {
        const ch = sql[i];
        if (ch === "'") {
            if (inString && sql[i + 1] === "'") {
                i++;
                continue;
            }
            inString = !inString;
            continue;
        }
        if (inString) continue;
        if (ch === '(') depth++;
        else if (ch === ')') {
            depth--;
            expect(depth, `${label}: negative parenthesis depth at offset ${i}`).toBeGreaterThanOrEqual(0);
        }
    }
    expect(inString, `${label}: unclosed string literal`).toBe(false);
    expect(depth, `${label}: unbalanced parentheses`).toBe(0);
}

function createTypedBinder(): { binder: RowFilterParameterBinder; values: string[] } {
    const values: string[] = [];
    const binder: RowFilterParameterBinder = {
        Bind: (_token: string, value: string): string => {
            const idx = values.length;
            values.push(value);
            return `@rls_p${idx}`;
        },
    };
    return { binder, values };
}

describe('Slice 5B: Native Record Access Framework — Dual-Dialect RLS Filters, EntityAccessPolicy & MaintainClosure', () => {
    const filters = loadRlsFilters();
    const filtersByName = new Map<string, RowLevelSecurityFilterRecord>(
        filters.map((f) => [f.fields.Name, f]),
    );
    const rolePermissions = loadRolePermissions();

    it('binds active UI ReadRLSFilterID permissions across all 11 governed bizapps-tasks entities', () => {
        for (const req of REQUIRED_GOVERNED_ENTITIES) {
            const entityEntry = rolePermissions.find(
                (e) =>
                    e.fields?.Name === req.EntityName ||
                    e.primaryKey?.ID === `@lookup:MJ: Entities.Name=${req.EntityName}`,
            );
            expect(entityEntry, `Missing EntityPermissions entry for ${req.EntityName}`).toBeDefined();

            const uiPerm = entityEntry?.relatedEntities?.['MJ: Entity Permissions']?.find((p) =>
                p.primaryKey.ID.includes('RoleID=@lookup:MJ: Roles.Name=UI'),
            );
            expect(uiPerm, `Missing UI role permission for ${req.EntityName}`).toBeDefined();
            expect(Boolean(uiPerm?.fields.CanRead), `${req.EntityName} UI CanRead must be enabled`).toBe(true);
            expect(uiPerm?.fields.ReadRLSFilterID).toBe(`${LOOKUP_PREFIX}${req.ExpectedReadFilter}`);

            const filterRecord = filtersByName.get(req.ExpectedReadFilter);
            expect(filterRecord, `Referenced RLS filter '${req.ExpectedReadFilter}' not found`).toBeDefined();
        }
    });

    it('uses Native RecordAccessGrant + vwUserEffectivePrincipals across all 15 filters with zero vwPersonReportingChain or legacy casts', () => {
        expect(filters).toHaveLength(15);

        for (const filter of filters) {
            const name = filter.fields.Name;
            const tsql = filter.fields.FilterText;
            expect(tsql.trim().length, `${name}: empty FilterText`).toBeGreaterThan(0);
            assertParenthesesBalanced(tsql, `${name} (tsql)`);

            expect(filter.fields.PlatformVariants, `${name}: missing PlatformVariants`).toBeDefined();
            const parsedVariants = JSON.parse(filter.fields.PlatformVariants ?? '{}') as PlatformVariantsPayload;
            const pg = parsedVariants.FilterText?.postgresql ?? '';
            expect(pg.trim().length, `${name}: empty postgresql PlatformVariant`).toBeGreaterThan(0);
            assertParenthesesBalanced(pg, `${name} (postgresql)`);

            // Native substrate references on both SQL Server and PostgreSQL
            expect(tsql, `${name} (tsql): must reference [__mj].[RecordAccessGrant]`).toContain('[__mj].[RecordAccessGrant]');
            expect(tsql, `${name} (tsql): must reference [__mj].[vwUserEffectivePrincipals]`).toContain('[__mj].[vwUserEffectivePrincipals]');
            expect(pg, `${name} (pg): must reference "__mj"."RecordAccessGrant"`).toContain('"__mj"."RecordAccessGrant"');
            expect(pg, `${name} (pg): must reference "__mj"."vwUserEffectivePrincipals"`).toContain('"__mj"."vwUserEffectivePrincipals"');

            // Zero legacy non-schemabound recursive views or custom casts that break Native classification
            for (const [label, sql] of [
                ['tsql', tsql],
                ['pg', pg],
            ] as const) {
                expect(sql, `${name} (${label}): must not reference vwPersonReportingChain`).not.toContain('vwPersonReportingChain');
                expect(sql, `${name} (${label}): must not reference vwTasks`).not.toContain('vwTasks');
                expect(sql, `${name} (${label}): must not reference Employee table`).not.toMatch(/\bEmployee\b/);
                expect(sql, `${name} (${label}): must not contain TRY_CAST`).not.toMatch(/\bTRY_CAST\b/i);
                expect(sql, `${name} (${label}): must not reference RootParentID`).not.toContain('RootParentID');
            }

            expect(tsql, `${name} (tsql): must not contain PG ::uuid cast`).not.toContain('::uuid');
            expect(pg, `${name} (pg): must not reference uppercase __mj_BizApps schemas`).not.toMatch(/__mj_BizApps/);
        }
    });

    it('enforces Private-subtask suppression via Task.ParentID MaintainClosure (Containment, Visibility <> Private) and Containment closure queries', () => {
        const hierarchyConfigs = JSON.parse(
            readFileSync(resolve(repoRoot, 'metadata/entities/.entity-field-hierarchy-configurations.json'), 'utf8'),
        ) as HierarchyConfigRecord[];

        const tasksConfig = hierarchyConfigs.find((c) => c.fields.Name === 'MJ_BizApps_Tasks: Tasks');
        expect(tasksConfig).toBeDefined();
        const parentField = tasksConfig?.relatedEntities?.['MJ: Entity Fields']?.find((f) =>
            f.primaryKey.ID.includes('&Name=ParentID'),
        );
        expect(parentField?.fields.Configuration?.Hierarchy).toEqual({
            IsHierarchy: true,
            MaintainClosure: true,
            ClosureInheritanceScope: 'Containment',
            ClosureInheritanceCondition: {
                Field: 'Visibility',
                Op: '<>',
                Values: ['Private'],
            },
            MaxClosureDepth: 32,
        });

        for (const filterName of ['Tasks: Visible Tasks', 'Tasks: Writable Tasks']) {
            const filter = filtersByName.get(filterName)!;
            const tsql = filter.fields.FilterText;
            const pg = (JSON.parse(filter.fields.PlatformVariants!) as PlatformVariantsPayload).FilterText!.postgresql!;
            expect(tsql).toContain('[__mj].[RecordHierarchyClosure]');
            expect(tsql).toContain("N'Containment'");
            expect(tsql).toContain("[Visibility] <> N'Private'");
            expect(pg).toContain('"__mj"."RecordHierarchyClosure"');
            expect(pg).toContain("'Containment'");
            expect(pg).toContain('"Visibility" <> \'Private\'');
        }
    });

    it('generates polymorphic MeetingLink filters with defense-in-depth Private visibility guards supporting Deals, Tasks, and any RecordGrant/Catalog target uniformly', () => {
        for (const name of ['Tasks: Visible Meetings', 'Tasks: Visible Meeting Series'] as const) {
            const filter = filtersByName.get(name);
            expect(filter, `Missing filter ${name}`).toBeDefined();
            const parsed = JSON.parse(filter!.fields.PlatformVariants!) as PlatformVariantsPayload;
            expect(parsed._meta?.derivedFromPolymorphicTemplate).toBe(true);
            expect(parsed._meta?.privateGuardApplied).toBe(true);
            expect(parsed._meta?.verified).toBe(true);

            // Must NOT hardcode MJ_BizApps_Tasks: Tasks inside MeetingLink propagation
            expect(filter!.fields.FilterText).not.toContain('MJ_BizApps_Tasks: Tasks');
            expect(parsed.FilterText?.postgresql).not.toContain('MJ_BizApps_Tasks: Tasks');
            expect(filter!.fields.FilterText).toContain('[RecordUUID]');
            expect(parsed.FilterText?.postgresql).toContain('"RecordUUID"');
            expect(filter!.fields.FilterText).toContain("[Visibility] <> N'Private'");
            expect(parsed.FilterText?.postgresql).toContain('"Visibility" <> \'Private\'');
        }

        // Defense-in-depth parent Visibility <> 'Private' guard on all Meeting & Task child filters
        for (const childFilterName of [
            'Tasks: Rows Of Visible Meetings',
            'Tasks: Visible Meeting Links',
            'Tasks: Visible Meeting Notes',
            'Tasks: Visible Meeting Transcripts',
            'Tasks: Visible Meeting Series Attendees',
            'Tasks: Rows Of Visible Tasks',
            'Tasks: Visible Task Dependencies',
        ]) {
            const filter = filtersByName.get(childFilterName)!;
            const pg = (JSON.parse(filter.fields.PlatformVariants!) as PlatformVariantsPayload).FilterText!.postgresql!;
            expect(filter.fields.FilterText, `${childFilterName} (SS): missing Private visibility guard`).toContain(".[Visibility] <> N'Private'");
            expect(pg, `${childFilterName} (PG): missing Private visibility guard`).toContain('."Visibility" <> \'Private\'');
        }
    });

    it('validates declarative EntityAccessPolicy metadata schema (valid PolicyKinds, PrincipalSourceTypes, ConditionRulesJSON, zero free SQL)', () => {
        const validPolicyKinds = new Set(['Owner', 'Company', 'Organization', 'TeamJoin', 'ParentInherit', 'CustomProjector']);
        const validPrincipals = new Set(['User', 'Role', 'Employee', 'Person', 'Company', 'Organization', 'Space', 'Committee', 'OrgSeat', 'Queue', 'Forum', 'Public']);
        const validOps = new Set(['=', '<>', 'IN', 'NOT IN', 'IS NULL', 'IS NOT NULL']);

        const policies = JSON.parse(
            readFileSync(resolve(repoRoot, 'metadata/entity-access-policies/.tasks-entity-access-policies.json'), 'utf8'),
        ) as EntityAccessPolicyRecord[];
        expect(policies.length).toBeGreaterThanOrEqual(30);

        const seenIds = new Set<string>();
        for (const p of policies) {
            expect(p.primaryKey.ID).toMatch(/^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$/);
            expect(seenIds.has(p.primaryKey.ID)).toBe(false);
            seenIds.add(p.primaryKey.ID);

            expect(validPolicyKinds.has(p.fields.PolicyKind), `Invalid PolicyKind on ${p.fields.Name}`).toBe(true);
            expect([0, 1, 2, 3]).toContain(p.fields.DefaultMaxVisibilityTier);
            expect(p.fields.CanRead || p.fields.CanUpdate || p.fields.CanDelete || p.fields.CanShare).toBe(true);
            expect('ConditionSQL' in p.fields).toBe(false);

            if (p.fields.PolicyKind === 'ParentInherit') {
                expect(p.fields.ParentEntityField).toBeTruthy();
            } else if (p.fields.PolicyKind !== 'CustomProjector') {
                expect(validPrincipals.has(p.fields.PrincipalSourceType ?? ''), `Invalid PrincipalSourceType on ${p.fields.Name}`).toBe(true);
                expect(p.fields.PrincipalIDField).toBeTruthy();
            }

            if (p.fields.ConditionRulesJSON) {
                const rules = JSON.parse(p.fields.ConditionRulesJSON) as Array<{ Field: string; Op: string; Values?: unknown[] }>;
                expect(Array.isArray(rules)).toBe(true);
                for (const r of rules) {
                    expect(typeof r.Field).toBe('string');
                    expect(validOps.has(r.Op)).toBe(true);
                }
            }
        }

        // All 6 parent-Visibility-dependent child assignment/attendee policies MUST be CustomProjector
        // (disjoint SourceKind='Projector' so Core S3 reconciler never overwrites Private visibility).
        const customProjectorNames = [
            'Tasks: Assignee (People)',
            'Tasks: Assignee (Users)',
            'Meetings: Attendee (Person)',
            'Meetings: Attendee (User)',
            'Meeting Series: Attendee (Person)',
            'Meeting Series: Attendee (User)',
        ];
        for (const cpName of customProjectorNames) {
            const pol = policies.find((p) => p.fields.Name === cpName);
            expect(pol, `Missing policy ${cpName}`).toBeDefined();
            expect(pol!.fields.PolicyKind, `${cpName} must be CustomProjector`).toBe('CustomProjector');
            expect(pol!.fields.TargetRecordField, `${cpName} TargetRecordField must be ID`).toBe('ID');
        }
    });

    it('checks BOTH TaskID and DependsOnTaskID on Task Dependencies and handles standalone Time Entries without leaking Private tasks', () => {
        const depFilter = filtersByName.get('Tasks: Visible Task Dependencies')!;
        const depPg = (JSON.parse(depFilter.fields.PlatformVariants!) as PlatformVariantsPayload).FilterText!.postgresql!;
        expect(depFilter.fields.FilterText).toContain('[TaskID]');
        expect(depFilter.fields.FilterText).toContain('[DependsOnTaskID]');
        expect(depPg).toContain('"TaskID"');
        expect(depPg).toContain('"DependsOnTaskID"');

        const teFilter = filtersByName.get('Tasks: Visible Task Time Entries')!;
        const tePg = (JSON.parse(teFilter.fields.PlatformVariants!) as PlatformVariantsPayload).FilterText!.postgresql!;
        expect(teFilter.fields.FilterText).toContain('[TaskID] IS NULL');
        expect(teFilter.fields.FilterText).toContain('[TaskID] IS NOT NULL');
        expect(teFilter.fields.FilterText).toContain("[tp].[Visibility] <> N'Private'");
        expect(tePg).toContain('"TaskID" IS NULL');
        expect(tePg).toContain('"TaskID" IS NOT NULL');
        expect(tePg).toContain('tp."Visibility" <> \'Private\'');
    });

    it('ships dual-DB SQL Server & PostgreSQL migrations with computed RecordUUID columns, closure triggers, and atomic backfill-before-flip', () => {
        const ssMig = readFileSync(
            resolve(repoRoot, 'migrations/V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill.sql'),
            'utf8',
        );
        const pgMig = readFileSync(
            resolve(repoRoot, 'migrations-pg/V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill.pg.sql'),
            'utf8',
        );

        for (const tbl of ['TaskLink', 'MeetingLink', 'TimesheetLink', 'TaskTimeEntryLink']) {
            expect(ssMig).toContain(`[${tbl}]`);
            expect(ssMig).toContain('PERSISTED');
            expect(pgMig).toContain(`"${tbl}"`);
            expect(pgMig).toContain('GENERATED ALWAYS AS');
            expect(pgMig).toContain('STORED');
        }

        // Closure trigger + CustomProjector single-pass triggers + PG hardening + atomic backfill-before-flip ordering
        expect(ssMig).toContain('trgTask_ParentID_HierarchyClosure');
        expect(pgMig).toContain('trgTask_ParentID_HierarchyClosure_func');
        expect(ssMig).toContain('trgTaskAssignment_ProjectCustomGrants');
        expect(ssMig).toContain('trgMeetingAttendee_ProjectCustomGrants');
        expect(ssMig).toContain('trgMeetingSeriesAttendee_ProjectCustomGrants');
        expect(ssMig).toContain("N'Projector'");
        expect(pgMig).toContain("'Projector'::varchar(30)");
        expect(pgMig).toContain('REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectCustomGrants_ins_func"() FROM PUBLIC;');
        expect(pgMig).toContain('-- @mj-pg-provenance: split-bake v1 source=');
        expect(ssMig).toContain("N'Private'");
        expect(pgMig).toContain("'Private'");

        const ssBackfillIdx = ssMig.indexOf('INSERT INTO [__mj].[RecordAccessGrant]');
        const ssFlipIdx = ssMig.indexOf("SET [RecordAccessModel] = N'RecordGrant'");
        expect(ssBackfillIdx).toBeGreaterThan(-1);
        expect(ssFlipIdx).toBeGreaterThan(ssBackfillIdx);
        expect(ssMig).toContain('SET [HasContainmentClosure] = 1');

        const pgBackfillIdx = pgMig.indexOf('INSERT INTO __mj."RecordAccessGrant"');
        const pgFlipIdx = pgMig.indexOf(`SET "RecordAccessModel" = 'RecordGrant'`);
        expect(pgBackfillIdx).toBeGreaterThan(-1);
        expect(pgFlipIdx).toBeGreaterThan(pgBackfillIdx);
        expect(pgMig).toContain('SET "HasContainmentClosure" = TRUE');
    });

    it('substitutes {{UserID}} cleanly across SQL Server and PostgreSQL via MJ Core RowLevelSecurityFilterInfo', () => {
        const user = new UserInfo(null, {
            ID: TEST_USER_ID,
            Name: 'Alice User',
            Email: 'alice@example.com',
            Type: 'User',
            IsActive: true,
            UserRoles: [{ UserID: TEST_USER_ID, RoleID: UI_ROLE_ID, Role: 'UI' }],
        });

        for (const filter of filters) {
            const info = new RowLevelSecurityFilterInfo({
                ID: filter.primaryKey.ID,
                Name: filter.fields.Name,
                Description: filter.fields.Description,
                FilterText: filter.fields.FilterText,
                PlatformVariants: filter.fields.PlatformVariants ?? null,
            });

            const tsqlRendered = info.MarkupFilterText(user, { platform: 'sqlserver' });
            const pgRendered = info.MarkupFilterText(user, { platform: 'postgresql' });

            expect(tsqlRendered).toContain(TEST_USER_ID);
            expect(tsqlRendered).not.toContain('{{UserID}}');
            expect(pgRendered).toContain(TEST_USER_ID);
            expect(pgRendered).not.toContain('{{UserID}}');

            const { binder, values } = createTypedBinder();
            const paramSql = info.MarkupFilterParameterized(user, binder, { platform: 'sqlserver' });
            expect(paramSql).toContain('@rls_p0');
            expect(paramSql).not.toContain('{{UserID}}');
            expect(values.length).toBeGreaterThan(0);
            expect(values).toContain(TEST_USER_ID);
            expect(values.every((v) => v === TEST_USER_ID || v === '0' || v === 0 || v === false)).toBe(true);
        }

        const tasksFilterRecord = filtersByName.get('Tasks: Visible Tasks')!;
        const tasksFilterInfo = new RowLevelSecurityFilterInfo({
            ID: tasksFilterRecord.primaryKey.ID,
            Name: tasksFilterRecord.fields.Name,
            Description: tasksFilterRecord.fields.Description,
            FilterText: tasksFilterRecord.fields.FilterText,
            PlatformVariants: tasksFilterRecord.fields.PlatformVariants ?? null,
        });

        const entity = new EntityInfo({
            ID: 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466',
            Name: 'MJ_BizApps_Tasks: Tasks',
            SchemaName: '__mj_BizAppsTasks',
            BaseTable: 'Task',
            BaseView: 'vwTasks',
            Permissions: [
                {
                    ID: 'perm-ui-tasks',
                    EntityID: 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466',
                    RoleID: UI_ROLE_ID,
                    CanRead: true,
                    CanCreate: true,
                    CanUpdate: true,
                    CanDelete: false,
                    ReadRLSFilterID: tasksFilterRecord.primaryKey.ID,
                    Type: 'Allow',
                },
            ],
            Fields: [],
        });

        const pgClause = entity.GetUserRowLevelSecurityWhereClause(user, EntityPermissionType.Read, '', 'postgresql');
        expect(tasksFilterInfo.GetPlatformFilterText('postgresql')).toContain('"__mj"."RecordAccessGrant"');
        expect(tasksFilterInfo.GetPlatformFilterText('sqlserver')).toContain('[__mj].[RecordAccessGrant]');
        expect(pgClause).toBeDefined();
    });

    it('binds write-side RLS filters (Create/Update/Delete) on Tasks and all task-scoped child entities without virtual outer columns', () => {
        const expectedWriteBindings: ReadonlyArray<{
            EntityName: string;
            Read: string;
            Create?: string;
            Update: string;
            Delete: string;
        }> = [
            { EntityName: 'MJ_BizApps_Tasks: Tasks', Read: 'Tasks: Visible Tasks', Update: 'Tasks: Writable Tasks', Delete: 'Tasks: Writable Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Comments', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Assignments', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Activities', Read: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Check Ins', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Links', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Risk Assessments', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Tag Links', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Decisions', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Agent Runs', Read: 'Tasks: Rows Of Visible Tasks', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
            { EntityName: 'MJ_BizApps_Tasks: Task Dependencies', Read: 'Tasks: Visible Task Dependencies', Create: 'Tasks: Visible Task Dependencies', Update: 'Tasks: Visible Task Dependencies', Delete: 'Tasks: Visible Task Dependencies' },
            { EntityName: 'MJ_BizApps_Tasks: Task Time Entries', Read: 'Tasks: Visible Task Time Entries', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Visible Task Time Entries', Delete: 'Tasks: Visible Task Time Entries' },
            { EntityName: 'MJ_BizApps_Tasks: Task Timers', Read: 'Tasks: Visible Task Time Entries', Create: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Visible Task Time Entries', Delete: 'Tasks: Visible Task Time Entries' },
            { EntityName: 'MJ_BizApps_Tasks: Task Notification Logs', Read: 'Tasks: Rows Of Visible Tasks', Update: 'Tasks: Rows Of Visible Tasks', Delete: 'Tasks: Rows Of Visible Tasks' },
        ];

        for (const req of expectedWriteBindings) {
            const entry = rolePermissions.find((e) => e.fields?.Name === req.EntityName);
            expect(entry, `Missing entry for ${req.EntityName}`).toBeDefined();
            const uiPerm = entry?.relatedEntities?.['MJ: Entity Permissions']?.find((p) =>
                p.primaryKey.ID.includes('RoleID=@lookup:MJ: Roles.Name=UI'),
            );
            expect(uiPerm, `Missing UI permission for ${req.EntityName}`).toBeDefined();
            expect(uiPerm?.fields.ReadRLSFilterID).toBe(`${LOOKUP_PREFIX}${req.Read}`);
            if (req.Create) {
                expect(uiPerm?.fields.CreateRLSFilterID).toBe(`${LOOKUP_PREFIX}${req.Create}`);
            } else if (req.EntityName === 'MJ_BizApps_Tasks: Task Activities') {
                expect(uiPerm?.fields.CreateRLSFilterID).toBeUndefined();
            }
            expect(uiPerm?.fields.UpdateRLSFilterID).toBe(`${LOOKUP_PREFIX}${req.Update}`);
            expect(uiPerm?.fields.DeleteRLSFilterID).toBe(`${LOOKUP_PREFIX}${req.Delete}`);
        }

        // Tasks: Writable Tasks must never reference virtual RootParentID column
        const writableTasks = filtersByName.get('Tasks: Writable Tasks')!;
        const tsql = writableTasks.fields.FilterText;
        const pg = (JSON.parse(writableTasks.fields.PlatformVariants!) as PlatformVariantsPayload).FilterText!.postgresql!;
        expect(tsql).not.toContain('[RootParentID]');
        expect(pg).not.toContain('"RootParentID"');
        expect(tsql).toContain('[__mj].[RecordHierarchyClosure]');
        expect(pg).toContain('"__mj"."RecordHierarchyClosure"');
    });
});
