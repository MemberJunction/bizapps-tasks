import { describe, expect, it } from 'vitest';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
    mjBizAppsTasksTaskSchema,
    type mjBizAppsTasksTaskEntity,
} from '../index.js';

interface EntityFieldMetadataEntry {
    primaryKey: { ID: string };
    fields: {
        JSONType?: string;
        JSONTypeIsArray?: boolean;
        JSONTypeDefinition?: string;
        Description?: string;
        AutoUpdateDescription?: boolean;
    };
}

interface EntityMetadataEntry {
    primaryKey: { ID: string };
    relatedEntities?: {
        'MJ: Entity Fields'?: EntityFieldMetadataEntry[];
    };
}

const currentDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(currentDir, '../../../..');

const SQLSERVER_MIGRATION_REL = 'migrations/V202612302145__v7.2.x__Task_Configuration.sql';
const POSTGRES_MIGRATION_REL = 'migrations-pg/V202612302145__v7.2.x__Task_Configuration.pg.sql';

describe('Task.Configuration dual-dialect migration, JSONType metadata & generated ORM parity', () => {
    it('ships SQL Server and PostgreSQL migrations adding Task.Configuration with views and sprocs', () => {
        const tsqlPath = resolve(repoRoot, SQLSERVER_MIGRATION_REL);
        const pgPath = resolve(repoRoot, POSTGRES_MIGRATION_REL);

        expect(existsSync(tsqlPath)).toBe(true);
        expect(existsSync(pgPath)).toBe(true);

        const tsql = readFileSync(tsqlPath, 'utf8');
        const pgsql = readFileSync(pgPath, 'utf8');

        // SQL Server idempotent additive DDL + CodeGen block + no prune proc
        expect(tsql).toContain("IF COL_LENGTH('[${flyway:defaultSchema}].[Task]', 'Configuration') IS NULL");
        expect(tsql).toContain('ALTER TABLE [${flyway:defaultSchema}].[Task] ADD');
        expect(tsql).toContain('[Configuration] NVARCHAR(MAX) NULL');
        expect(tsql).toContain('spCreateTask');
        expect(tsql).toContain('spUpdateTask');
        expect(tsql).toContain('vwTasksGenerated');
        expect(tsql).toContain('JSONType');
        expect(tsql).toContain('TaskConfiguration');
        expect(tsql).not.toMatch(/\bspDeleteUnneededEntityFields\b/i);

        // PostgreSQL split-bake counterpart with provenance header, mjSchema placeholder, and inner-view grants
        expect(pgsql.split('\n')[0]).toMatch(
            /^-- @mj-pg-provenance: split-bake v1 source=V202612302145__v7\.2\.x__Task_Configuration\.sql source-sha256=[0-9a-f]{64} mode=(baked|needs-hand-rebaked)\r?$/,
        );
        expect(pgsql).toContain('ADD COLUMN IF NOT EXISTS "Configuration" TEXT NULL');
        expect(pgsql).toContain('${mjSchema}."EntityField"');
        expect(pgsql).toContain('"${mjSchema}"."spRebindLayeredOuterView"');
        expect(pgsql).toContain('v_target_grants');
        expect(pgsql).toContain('GRANT SELECT ON "__mj_bizappstasks"."vwTasksGenerated"');
        expect(pgsql).toContain('spCreateTask');
        expect(pgsql).toContain('spUpdateTask');
        expect(pgsql).toContain('vwTasksGenerated');
        expect(pgsql).toContain('TaskConfiguration');
    });

    it('declares JSONType=TaskConfiguration metadata in metadata/entities/.entities.json and JSONType interface file', () => {
        const entitiesRaw = readFileSync(resolve(repoRoot, 'metadata/entities/.entities.json'), 'utf8');
        const entities = JSON.parse(entitiesRaw) as EntityMetadataEntry[];
        const tasksEntity = entities.find(
            (e) => e.primaryKey.ID === '@lookup:MJ: Entities.Name=MJ_BizApps_Tasks: Tasks',
        );
        expect(tasksEntity).toBeDefined();

        const configField = tasksEntity?.relatedEntities?.['MJ: Entity Fields']?.find(
            (f) => f.primaryKey.ID === '@lookup:MJ: Entity Fields.Name=Configuration&EntityID=@parent:ID',
        );
        expect(configField).toBeDefined();
        expect(configField?.fields.JSONType).toBe('TaskConfiguration');
        expect(configField?.fields.JSONTypeIsArray).toBe(false);
        expect(configField?.fields.JSONTypeDefinition).toBe('@file:JSONType-interfaces/TaskConfiguration.ts');
        expect(configField?.fields.AutoUpdateDescription).toBe(false);

        const ifacePath = resolve(repoRoot, 'metadata/entities/JSONType-interfaces/TaskConfiguration.ts');
        expect(existsSync(ifacePath)).toBe(true);
        const ifaceSrc = readFileSync(ifacePath, 'utf8');
        expect(ifaceSrc).toContain('export interface TaskConfiguration');
        expect(ifaceSrc).toContain('export type TaskJsonValue');
        expect(ifaceSrc).not.toMatch(/\bany\b|\bunknown\b/);
    });

    it('exposes strongly-typed Configuration and ConfigurationObject on generated mjBizAppsTasksTaskEntity and Zod schema', () => {
        const configSchema = mjBizAppsTasksTaskSchema.shape.Configuration;
        expect(configSchema.parse(null)).toBeNull();
        expect(configSchema.parse('{"SchemaVersion":1}')).toBe('{"SchemaVersion":1}');
        expect(configSchema.safeParse(12345).success).toBe(false);
        expect(configSchema.safeParse({ invalid: true }).success).toBe(false);

        const rawSample: mjBizAppsTasksTaskEntity['Configuration'] = '{"SchemaVersion":1}';
        expect(rawSample).toBe('{"SchemaVersion":1}');

        const entitySource = readFileSync(
            resolve(repoRoot, 'packages/Entities/src/generated/entities/__mj_BizAppsTasks.ts'),
            'utf8',
        );
        expect(entitySource).toContain('get Configuration(): string | null');
        expect(entitySource).toContain('set Configuration(value: string | null)');
        expect(entitySource).toContain('get ConfigurationObject(): mjBizAppsTasksTaskEntity_TaskConfiguration | null');
        expect(entitySource).toContain('set ConfigurationObject(value: mjBizAppsTasksTaskEntity_TaskConfiguration | null)');

        const gqlSource = readFileSync(
            resolve(repoRoot, 'packages/Server/src/generated/graphql-schemas/__mj_BizAppsTasks.ts'),
            'utf8',
        );
        expect(gqlSource).toContain('Configuration?: string | null;');
    });
});
