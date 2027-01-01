import { describe, expect, it } from 'vitest';
import { createHash } from 'node:crypto';
import { existsSync, readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import {
    mjBizAppsTasksTaskSchema,
    type mjBizAppsTasksTaskEntity,
} from '../index.js';

const currentDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(currentDir, '../../../..');

const SQLSERVER_MIGRATION_REL = 'migrations/V202701011700__v7.2.x__Task_ProjectID_FK.sql';
const POSTGRES_MIGRATION_REL = 'migrations-pg/V202701011700__v7.2.x__Task_ProjectID_FK.pg.sql';

describe('Task.ProjectID dual-dialect migration, PG provenance & generated ORM parity', () => {
    it('ships paired SQL Server and PostgreSQL migrations adding Task.ProjectID FK with CodeGen views, sprocs, and SHA-256 provenance', () => {
        const tsqlPath = resolve(repoRoot, SQLSERVER_MIGRATION_REL);
        const pgPath = resolve(repoRoot, POSTGRES_MIGRATION_REL);

        expect(existsSync(tsqlPath)).toBe(true);
        expect(existsSync(pgPath)).toBe(true);

        const tsql = readFileSync(tsqlPath, 'utf8');
        const pgsql = readFileSync(pgPath, 'utf8');

        // Hand-written DDL section before -- CODE GEN RUN must have zero hand-written __mj_CreatedAt/__mj_UpdatedAt
        const [ddlPart] = tsql.split('-- CODE GEN RUN');
        const ddlNoComments = ddlPart.replace(/--[^\n]*/g, '');
        expect(ddlPart).toContain('ALTER TABLE [${flyway:defaultSchema}].[Task]');
        expect(ddlPart).toContain('ADD [ProjectID] UNIQUEIDENTIFIER NULL');
        expect(ddlPart).toContain('ADD CONSTRAINT [FK_Task_Project]');
        expect(ddlPart).toContain('FOREIGN KEY ([ProjectID]) REFERENCES [${mjSchema}].[Project]([ID])');
        expect(ddlPart).toContain("N'MS_Description'");
        expect(ddlNoComments).not.toMatch(/__mj_CreatedAt|__mj_UpdatedAt/);

        // CodeGen section in T-SQL migration
        expect(tsql).toContain('IDX_AUTO_MJ_FKEY_Task_ProjectID');
        expect(tsql).toContain('vwTasksGenerated');
        expect(tsql).toContain('MJProject_ProjectID.[Name] AS [Project]');
        expect(tsql).toContain('spCreateTask');
        expect(tsql).toContain('spUpdateTask');
        expect(tsql).toContain("sp_refreshview ''${flyway:defaultSchema}.vwTasks''");
        expect(tsql).not.toMatch(/\bspDeleteUnneededEntityFields\b/i);

        // PostgreSQL split-bake counterpart with exact SHA-256 provenance header
        const expectedSha = createHash('sha256').update(tsql).digest('hex');
        const firstLine = pgsql.split('\n')[0] ?? '';
        expect(firstLine).toBe(
            `-- @mj-pg-provenance: split-bake v1 source=V202701011700__v7.2.x__Task_ProjectID_FK.sql source-sha256=${expectedSha} mode=baked`,
        );

        expect(pgsql).toContain('ADD COLUMN "ProjectID" UUID NULL');
        expect(pgsql).toContain('ADD CONSTRAINT "FK_Task_Project" FOREIGN KEY ("ProjectID") REFERENCES ${mjSchema}."Project"');
        expect(pgsql).toContain('COMMENT ON COLUMN __mj_BizAppsTasks."Task"."ProjectID"');
        expect(pgsql).toContain('${mjSchema}."EntityField"');
        expect(pgsql).toContain('"RelatedEntityNameFieldMap"');
        expect(pgsql).toContain('${mjSchema}."EntityRelationship"');
        expect(pgsql).toContain('${mjSchema}."EntityIndex"');
        expect(pgsql).toContain('${mjSchema}."EntityIndexField"');
        expect(pgsql).toContain('idx_auto_mj_fkey_task_project_id');
        expect(pgsql).toContain('"${mjSchema}"."spRebindLayeredOuterView"(\'\'__mj_bizappstasks\'\', \'\'vwTasks\'\', \'\'vwTasksGenerated\'\')');
        expect(pgsql).not.toMatch(/(?:^|[^A-Za-z0-9_])"?__mj"?\./);
        expect(pgsql).toContain('vwTasksGenerated');
        expect(pgsql).toContain('spCreateTask');
        expect(pgsql).toContain('spUpdateTask');
    });

    it('exposes strongly-typed ProjectID and virtual Project on generated mjBizAppsTasksTaskEntity, Zod schema, and GraphQL schema', () => {
        const projectIdSchema = mjBizAppsTasksTaskSchema.shape.ProjectID;
        expect(projectIdSchema.parse(null)).toBeNull();
        expect(projectIdSchema.parse('11111111-1111-4111-8111-111111111111')).toBe(
            '11111111-1111-4111-8111-111111111111',
        );
        expect(projectIdSchema.safeParse(12345).success).toBe(false);

        const sampleProjectId: mjBizAppsTasksTaskEntity['ProjectID'] = '11111111-1111-4111-8111-111111111111';
        const sampleProjectName: mjBizAppsTasksTaskEntity['Project'] = 'Platform Rollout';
        expect(sampleProjectId).toBeTruthy();
        expect(sampleProjectName).toBe('Platform Rollout');

        const entitySource = readFileSync(
            resolve(repoRoot, 'packages/Entities/src/generated/entities/__mj_BizAppsTasks.ts'),
            'utf8',
        );
        expect(entitySource).toContain('get ProjectID(): string | null');
        expect(entitySource).toContain('set ProjectID(value: string | null)');
        expect(entitySource).toContain('get Project(): string | null');

        const gqlSource = readFileSync(
            resolve(repoRoot, 'packages/Server/src/generated/graphql-schemas/__mj_BizAppsTasks.ts'),
            'utf8',
        );
        expect(gqlSource).toContain('ProjectID?: string | null;');
        expect(gqlSource).toContain('Project?: string;');
    });
});
