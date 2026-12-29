import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, describe, expect, it } from 'vitest';
import '../index.js';
import { IntegrationCheckRegistry, type IntegrationCheckContext } from '@memberjunction/testing-integration/registry';
import {
    EmitTaskWorldManifestIfRequested,
    ReadTasksAppVersion,
    ResolveTaskWorldManifestRequest,
} from '../checks/task-world.checks.js';
import { COMPANY_ENTITY, ORGANIZATION_ENTITY, TASK_ENTITY } from '../entity-names.js';
import {
    CANONICAL_COMPANY_IDS,
    CANONICAL_CUSTOM_TASK_TYPE_IDS,
    CANONICAL_EMPLOYEE_IDS,
    CANONICAL_MEETING_ATTENDEE_IDS,
    CANONICAL_MEETING_IDS,
    CANONICAL_MEETING_NOTE_IDS,
    CANONICAL_ORGANIZATION_IDS,
    CANONICAL_PERSON_IDS,
    CANONICAL_TASK_ASSIGNMENT_IDS,
    CANONICAL_TASK_CATEGORY_IDS,
    CANONICAL_TASK_IDS,
    CANONICAL_TASK_TEMPLATE_IDS,
    CANONICAL_TASK_TEMPLATE_ITEM_IDS,
    CANONICAL_TASK_TYPE_STATUS_IDS,
    CANONICAL_WORK_REPORT_IDS,
    CANONICAL_WORK_REPORT_ITEM_IDS,
    SHIPPED_DECISION_OUTCOME_IDS,
    SHIPPED_TASK_ROLE_IDS,
    SHIPPED_TASK_TYPE_IDS,
} from '../world/canonical-ids.js';
import {
    AssertValidGitSha,
    AssertValidRfc4122Uuid,
    BuildCanonicalTasksWorldManifest,
    BuildTasksWorldManifestFromWorldState,
    COMMON_APP_SLUG,
    ComposeTasksWorldManifest,
    LoadUpstreamWorldManifest,
    NIL_UUID,
    SerializeWorldManifest,
    TASKS_APP_DEPENDS_ON,
    TASKS_APP_SLUG,
    ValidateWorldManifest,
    WriteWorldManifestFile,
    type WorldManifest,
} from '../world/export-world-manifest.js';
import { APEX_ORG_NAME, SeedMirroredOrganizationAndCompany } from '../world/load-world.js';
import type { WorldState } from '../world/world.js';
import {
    resolveHeadGitSha,
    resolveSeedTaskWorldEnv,
    resolveWorldManifestOutputPath,
} from '../../../../test-harnesses/seed-task-world.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = resolve(HERE, '../../../..');
const SNAPSHOT_PATH = resolve(HERE, 'fixtures', 'world-manifest.tasks.snapshot.json');
const COMMON_FIXTURE_PATH = resolve(HERE, 'fixtures', 'world-manifest.common.fixture.json');

const DETERMINISTIC_OPTIONS = {
    Version: '7.1.0',
    GitSha: '1111111111111111111111111111111111111111',
    HasNewCommitsSincePriorEdge: true,
    GeneratedAt: '2026-12-22T00:00:00.000Z',
};

const tempDirs: string[] = [];

function makeTempDir(): string {
    const dir = mkdtempSync(join(tmpdir(), 'tasks-world-manifest-'));
    tempDirs.push(dir);
    return dir;
}

function buildMatchingWorldState(): WorldState {
    const taskTypes: WorldState['TaskTypes'] = {};
    for (const [code, id] of Object.entries({ ...SHIPPED_TASK_TYPE_IDS, ...CANONICAL_CUSTOM_TASK_TYPE_IDS })) {
        taskTypes[code] = { ID: id, Name: code, Code: code };
    }
    const taskTypeStatuses: WorldState['TaskTypeStatuses'] = {};
    for (const [key, id] of Object.entries(CANONICAL_TASK_TYPE_STATUS_IDS)) {
        const [typeCode, statusCode] = key.split('.');
        taskTypeStatuses[key] = {
            ID: id,
            TaskTypeID: taskTypes[typeCode]?.ID ?? SHIPPED_TASK_TYPE_IDS.GENERAL,
            Name: statusCode,
            Code: statusCode,
            MacroStatus: 'Open',
            Sequence: 100,
            IsDefault: false,
            IsTerminal: false,
        };
    }
    const roles: WorldState['Roles'] = {};
    for (const [name, id] of Object.entries(SHIPPED_TASK_ROLE_IDS)) {
        roles[name] = { ID: id, Name: name };
    }
    const decisionOutcomes: WorldState['DecisionOutcomes'] = {};
    for (const [name, id] of Object.entries(SHIPPED_DECISION_OUTCOME_IDS)) {
        decisionOutcomes[name] = { ID: id, Name: name };
    }
    const organizations: WorldState['Organizations'] = {};
    for (const [name, id] of Object.entries(CANONICAL_ORGANIZATION_IDS)) {
        organizations[name] = { ID: id, Name: name };
    }
    const categories: WorldState['Categories'] = {};
    for (const [name, id] of Object.entries(CANONICAL_TASK_CATEGORY_IDS)) {
        categories[name] = { ID: id, Name: name };
    }
    const people: WorldState['People'] = {};
    for (const [email, id] of Object.entries(CANONICAL_PERSON_IDS)) {
        const [first, last] = email.split('@')[0].split('.');
        people[email] = { ID: id, Email: email, FirstName: first, LastName: last };
    }
    return {
        Categories: categories,
        Organizations: organizations,
        Roles: roles,
        DecisionOutcomes: decisionOutcomes,
        TaskTypes: taskTypes,
        TaskTypeStatuses: taskTypeStatuses,
        Actions: {},
        People: people,
        SeedTaskIDs: { ...CANONICAL_TASK_IDS },
        CloseTemplateID: CANONICAL_TASK_TEMPLATE_IDS['Monthly Financial Close'],
        WorkReportID: CANONICAL_WORK_REPORT_IDS['Weekly Work Report — Platform & Client Delivery'],
        TranscriptMeetingID: CANONICAL_MEETING_IDS['Q4 Executive Alignment Sync'],
        Companies: { ...CANONICAL_COMPANY_IDS },
        Employees: { ...CANONICAL_EMPLOYEE_IDS },
        TaskAssignmentIDs: { ...CANONICAL_TASK_ASSIGNMENT_IDS },
        CloseTemplateItemIDs: { ...CANONICAL_TASK_TEMPLATE_ITEM_IDS },
        WorkReportItemIDs: { ...CANONICAL_WORK_REPORT_ITEM_IDS },
        MeetingAttendeeIDs: { ...CANONICAL_MEETING_ATTENDEE_IDS },
        MeetingNoteIDs: { ...CANONICAL_MEETING_NOTE_IDS },
    };
}

/**
 * Mirrors MemberJunction's exact `ResolveWorldVariables` grammar from
 * `@memberjunction/testing-engine` (`world-manifest/schema.ts`).
 */
function resolveMjWorldPath(dottedPath: string, manifest: WorldManifest): string | number | boolean | null | undefined {
    const isRecord = (v: object | string | number | boolean | null | undefined): v is Record<string, object | string | number | boolean | null | undefined> =>
        typeof v === 'object' && v !== null && !Array.isArray(v);
    const getCI = (obj: Record<string, object | string | number | boolean | null | undefined>, key: string) => {
        if (Object.prototype.hasOwnProperty.call(obj, key)) return obj[key];
        const lower = key.toLowerCase();
        const found = Object.keys(obj).find((k) => k.toLowerCase() === lower);
        return found !== undefined ? obj[found] : undefined;
    };
    const resolveFromFlat = (
        map: Record<string, object>,
        segments: readonly string[],
    ): { found: boolean; value: object | string | number | boolean | null | undefined } => {
        const full = segments.join('.');
        if (Object.prototype.hasOwnProperty.call(map, full)) return { found: true, value: map[full] };
        const prefixed = `world.${full}`;
        if (Object.prototype.hasOwnProperty.call(map, prefixed)) return { found: true, value: map[prefixed] };
        for (let len = segments.length - 1; len >= 1; len -= 1) {
            const candidate = segments.slice(0, len).join('.');
            const key = Object.prototype.hasOwnProperty.call(map, `world.${candidate}`)
                ? `world.${candidate}`
                : Object.prototype.hasOwnProperty.call(map, candidate)
                    ? candidate
                    : undefined;
            if (key !== undefined) {
                let current: object | string | number | boolean | null | undefined = map[key];
                for (const prop of segments.slice(len)) {
                    if (!isRecord(current)) return { found: false, value: undefined };
                    current = getCI(current, prop);
                }
                return { found: current !== undefined, value: current };
            }
        }
        return { found: false, value: undefined };
    };

    const segments = dottedPath.split('.').filter((s) => s.length > 0);
    if (segments.length === 0) return undefined;
    const head = segments[0].toLowerCase();
    const rest = segments.slice(1);

    if (head === 'identities' && rest.length > 0) {
        const match = resolveFromFlat(manifest.Identities, rest);
        if (!match.found) return undefined;
        return isRecord(match.value) ? (match.value['UserId'] as string | undefined) : (match.value as string | undefined);
    }
    if (head === 'records' && rest.length > 0) {
        const match = resolveFromFlat(manifest.Records, rest);
        if (!match.found) return undefined;
        return isRecord(match.value) ? (match.value['Id'] as string | undefined) : (match.value as string | undefined);
    }
    if (head === 'layer' && rest.length > 0) {
        let current: object | string | number | boolean | null | undefined = manifest.Layer;
        for (const seg of rest) {
            if (!isRecord(current)) return undefined;
            current = getCI(current, seg);
        }
        return typeof current === 'object' ? undefined : current;
    }
    if (head === 'schemaversion' && rest.length === 0) return manifest.SchemaVersion;
    if (head === 'generatedat' && rest.length === 0) return manifest.GeneratedAt;
    return undefined;
}

describe('export-world-manifest (mj-bizapps-tasks Layer 2 — PascalCase WorldManifest v1)', () => {
    afterEach(() => {
        while (tempDirs.length > 0) {
            const dir = tempDirs.pop();
            if (dir && existsSync(dir)) {
                rmSync(dir, { recursive: true, force: true });
            }
        }
    });

    it('uses globally unique, valid RFC-4122 UUIDs across all canonical task-world constants', () => {
        const maps: Array<[string, Readonly<Record<string, string>>]> = [
            ['SHIPPED_TASK_TYPE_IDS', SHIPPED_TASK_TYPE_IDS],
            ['SHIPPED_TASK_ROLE_IDS', SHIPPED_TASK_ROLE_IDS],
            ['SHIPPED_DECISION_OUTCOME_IDS', SHIPPED_DECISION_OUTCOME_IDS],
            ['CANONICAL_CUSTOM_TASK_TYPE_IDS', CANONICAL_CUSTOM_TASK_TYPE_IDS],
            ['CANONICAL_TASK_TYPE_STATUS_IDS', CANONICAL_TASK_TYPE_STATUS_IDS],
            ['CANONICAL_COMPANY_IDS', CANONICAL_COMPANY_IDS],
            ['CANONICAL_ORGANIZATION_IDS', CANONICAL_ORGANIZATION_IDS],
            ['CANONICAL_TASK_CATEGORY_IDS', CANONICAL_TASK_CATEGORY_IDS],
            ['CANONICAL_PERSON_IDS', CANONICAL_PERSON_IDS],
            ['CANONICAL_EMPLOYEE_IDS', CANONICAL_EMPLOYEE_IDS],
            ['CANONICAL_TASK_IDS', CANONICAL_TASK_IDS],
            ['CANONICAL_TASK_ASSIGNMENT_IDS', CANONICAL_TASK_ASSIGNMENT_IDS],
            ['CANONICAL_TASK_TEMPLATE_IDS', CANONICAL_TASK_TEMPLATE_IDS],
            ['CANONICAL_TASK_TEMPLATE_ITEM_IDS', CANONICAL_TASK_TEMPLATE_ITEM_IDS],
            ['CANONICAL_WORK_REPORT_IDS', CANONICAL_WORK_REPORT_IDS],
            ['CANONICAL_WORK_REPORT_ITEM_IDS', CANONICAL_WORK_REPORT_ITEM_IDS],
            ['CANONICAL_MEETING_IDS', CANONICAL_MEETING_IDS],
            ['CANONICAL_MEETING_ATTENDEE_IDS', CANONICAL_MEETING_ATTENDEE_IDS],
            ['CANONICAL_MEETING_NOTE_IDS', CANONICAL_MEETING_NOTE_IDS],
        ];

        const seen = new Map<string, string>();
        for (const [mapName, map] of maps) {
            for (const [key, id] of Object.entries(map)) {
                const valid = AssertValidRfc4122Uuid(id, `${mapName}.${key}`);
                expect(seen.has(valid), `duplicate UUID ${valid} in ${mapName}.${key} and ${seen.get(valid)}`).toBe(false);
                seen.set(valid, `${mapName}.${key}`);
            }
        }
        expect(seen.size).toBe(116);
    });

    it('keeps SHIPPED_TASK_TYPE_IDS in exact parity with metadata/task-types/.task-types.json', () => {
        const taskTypesMeta = JSON.parse(
            readFileSync(resolve(REPO_ROOT, 'metadata/task-types/.task-types.json'), 'utf8'),
        ) as Array<{
            fields: { Code: string; Name: string };
            primaryKey: { ID: string };
        }>;
        const fromMetadata: Record<string, string> = {};
        for (const entry of taskTypesMeta) {
            fromMetadata[entry.fields.Code] = entry.primaryKey.ID.toUpperCase();
        }
        const fromConst: Record<string, string> = {};
        for (const [code, id] of Object.entries(SHIPPED_TASK_TYPE_IDS)) {
            fromConst[code] = id.toUpperCase();
        }
        expect(fromConst).toEqual(fromMetadata);
        expect(SHIPPED_TASK_TYPE_IDS['PRIORITY_OBJECTIVE']).toBe('8D42A1B9-3E71-4C5A-9F20-1B6E8D3A9C01');
        expect(SHIPPED_TASK_TYPE_IDS['KEY_RESULT']).toBe('8D42A1B9-3E71-4C5A-9F20-1B6E8D3A9C02');
    });

    it('aligns TASKS_APP_SLUG, dependencies, and mj-app.json certification block cleanly', () => {
        interface SyncConfig {
            directoryOrder?: string[];
            entity?: string;
            filePattern?: string;
        }
        interface SuiteTestLink {
            fields: {
                SuiteID: string;
                TestID: string;
                Sequence: number;
                Status: string;
            };
            primaryKey: { ID: string };
        }
        interface SuiteRecord {
            fields: { Name: string; Status?: string };
            primaryKey: { ID: string };
            relatedEntities?: {
                'MJ: Test Suite Tests'?: SuiteTestLink[];
            };
        }
        interface TestRecord {
            fields: { Name: string };
            primaryKey: { ID: string };
        }

        const mjApp = JSON.parse(readFileSync(resolve(REPO_ROOT, 'mj-app.json'), 'utf8')) as {
            name: string;
            dependencies: Record<string, { version: string; repository: string }>;
            certification?: {
                suiteNames?: string[];
                testMetadataDirs?: string[];
                worldSeedScript?: string;
                worldManifestPath?: string;
                regressionSuiteName?: string;
                uiRegressionEnabled?: boolean;
            };
        };

        expect(TASKS_APP_SLUG).toBe('mj-bizapps-tasks');
        expect(TASKS_APP_SLUG).toBe(mjApp.name);
        expect(COMMON_APP_SLUG).toBe('mj-bizapps-common');
        expect(mjApp.dependencies[COMMON_APP_SLUG]).toBeDefined();
        expect(TASKS_APP_DEPENDS_ON).toEqual(['core-mj', COMMON_APP_SLUG]);

        expect(mjApp.certification).toBeDefined();
        const cert = mjApp.certification;

        // F-1: worldSeedScript must be an actual runnable file path (not a shell command string).
        const worldSeedScript = cert?.worldSeedScript ?? '';
        expect(worldSeedScript).toBe('test-harnesses/seed-task-world.mjs');
        expect(worldSeedScript).not.toMatch(/\s/);
        const worldSeedAbsPath = resolve(REPO_ROOT, worldSeedScript);
        expect(existsSync(worldSeedAbsPath), `worldSeedScript '${worldSeedScript}' must exist on disk`).toBe(true);
        const seedSource = readFileSync(worldSeedAbsPath, 'utf8');
        expect(seedSource).toContain("'task-world'");
        expect(seedSource).toContain("'integration.mjs'");

        expect(cert?.worldManifestPath).toBe('world-manifest.tasks.json');
        expect(cert?.uiRegressionEnabled).toBe(true);

        // F-4: testMetadataDirs must exist, be pushable via mj sync push --dir, and define every declared suite & test.
        const testMetadataDirs = cert?.testMetadataDirs ?? [];
        expect(testMetadataDirs).toEqual([
            'metadata-tests',
            'metadata-optional/integration-test',
            'metadata-optional/regression-test',
        ]);

        const suitesByName = new Map<string, SuiteRecord>();
        const testNames = new Set<string>();

        for (const relDir of testMetadataDirs) {
            const absDir = resolve(REPO_ROOT, relDir);
            expect(existsSync(absDir), `testMetadataDirs entry '${relDir}' must exist`).toBe(true);
            const rootSyncPath = resolve(absDir, '.mj-sync.json');
            expect(existsSync(rootSyncPath), `'${relDir}/.mj-sync.json' must exist`).toBe(true);
            const rootSync = JSON.parse(readFileSync(rootSyncPath, 'utf8')) as SyncConfig;
            const order = rootSync.directoryOrder ?? [];
            expect(order.length, `'${relDir}/.mj-sync.json' must declare directoryOrder`).toBeGreaterThan(0);

            if (order.includes('test-suites')) {
                expect(
                    order.indexOf('tests'),
                    `'${relDir}/.mj-sync.json' must push tests before test-suites`,
                ).toBeGreaterThanOrEqual(0);
                expect(order.indexOf('tests')).toBeLessThan(order.indexOf('test-suites'));
            }

            for (const sub of order) {
                const subDir = resolve(absDir, sub);
                expect(existsSync(subDir), `directoryOrder entry '${relDir}/${sub}' must exist`).toBe(true);
                const subSyncPath = resolve(subDir, '.mj-sync.json');
                expect(existsSync(subSyncPath), `'${relDir}/${sub}/.mj-sync.json' must exist`).toBe(true);
                const subSync = JSON.parse(readFileSync(subSyncPath, 'utf8')) as SyncConfig;

                const entries = readdirSync(subDir).filter((f) => f.endsWith('.json') && f !== '.mj-sync.json').sort();
                for (const file of entries) {
                    const raw = JSON.parse(readFileSync(resolve(subDir, file), 'utf8')) as SuiteRecord[] | TestRecord[] | TestRecord;
                    const records = Array.isArray(raw) ? raw : [raw];
                    if (subSync.entity === 'MJ: Test Suites') {
                        for (const rec of records as SuiteRecord[]) {
                            suitesByName.set(rec.fields.Name, rec);
                        }
                    } else if (subSync.entity === 'MJ: Tests') {
                        for (const rec of records as TestRecord[]) {
                            testNames.add(rec.fields.Name);
                        }
                    }
                }
            }
        }

        const declaredSuites = cert?.suiteNames ?? [];
        expect(declaredSuites).toEqual(['BizApps Tasks Integration']);
        for (const suiteName of declaredSuites) {
            expect(suitesByName.has(suiteName), `Declared suite '${suiteName}' not found in testMetadataDirs`).toBe(true);
        }

        // F-3: regressionSuiteName must exist in testMetadataDirs and link REG-TASKS-0001..0003.
        const regressionSuiteName = cert?.regressionSuiteName ?? '';
        expect(regressionSuiteName).toBe('BizApps Tasks Regression');
        const regressionSuite = suitesByName.get(regressionSuiteName);
        expect(regressionSuite, `Regression suite '${regressionSuiteName}' not found in testMetadataDirs`).toBeDefined();
        if (regressionSuite) {
            AssertValidRfc4122Uuid(regressionSuite.primaryKey.ID, 'BizApps Tasks Regression primaryKey.ID');
            const links = regressionSuite.relatedEntities?.['MJ: Test Suite Tests'] ?? [];
            expect(links.length).toBe(3);

            const expectedRegPrefixes = ['REG-TASKS-0001', 'REG-TASKS-0002', 'REG-TASKS-0003'];
            const linkedTestNames: string[] = [];
            const seenJoinIds = new Set<string>();
            for (const link of links) {
                const validJoinId = AssertValidRfc4122Uuid(link.primaryKey.ID, `SuiteTest seq ${link.fields.Sequence}`);
                expect(seenJoinIds.has(validJoinId)).toBe(false);
                seenJoinIds.add(validJoinId);
                expect(link.fields.SuiteID).toBe('@parent:ID');
                expect(link.fields.Status).toBe('Active');
                const lookupPrefix = '@lookup:MJ: Tests.Name=';
                expect(link.fields.TestID.startsWith(lookupPrefix)).toBe(true);
                const targetName = link.fields.TestID.slice(lookupPrefix.length);
                expect(testNames.has(targetName), `Regression suite links missing test '${targetName}'`).toBe(true);
                linkedTestNames.push(targetName);
            }
            for (const prefix of expectedRegPrefixes) {
                expect(
                    linkedTestNames.some((name) => name.startsWith(`${prefix} - `)),
                    `Regression suite must include ${prefix}`,
                ).toBe(true);
            }
        }
    });

    it('resolves seed-task-world.mjs env defaults for estate-certify without clobbering WORLD_MANIFEST_PATH (F-2)', () => {
        const fakeHeadSha = 'abcdef0123456789abcdef0123456789abcdef01';
        const upstreamComposedPath = '/tmp/estate-certify/upstream-world-manifest.json';

        // Exact env estate-certify provides: WORLD_MANIFEST_PATH + MJ_WORLD_MANIFEST_PATH set,
        // WORLD_MANIFEST_OUT / TASK_WORLD_MANIFEST_PATH / GIT_SHA omitted.
        const estateCertifyEnv: Record<string, string | undefined> = {
            WORLD_MANIFEST_PATH: upstreamComposedPath,
            MJ_WORLD_MANIFEST_PATH: upstreamComposedPath,
        };
        const resolved = resolveSeedTaskWorldEnv(estateCertifyEnv, {
            repoRoot: REPO_ROOT,
            resolveGitSha: () => fakeHeadSha,
        });

        expect(resolved.WORLD_MANIFEST_OUT).toBe(resolve(REPO_ROOT, 'world-manifest.tasks.json'));
        expect(resolved.GIT_SHA).toBe(fakeHeadSha);
        // Never rewrite or shadow the runner's WORLD_MANIFEST_PATH / MJ_WORLD_MANIFEST_PATH.
        expect(resolved.WORLD_MANIFEST_PATH).toBe(upstreamComposedPath);
        expect(resolved.MJ_WORLD_MANIFEST_PATH).toBe(upstreamComposedPath);
        // Original env object must not be mutated.
        expect(estateCertifyEnv.WORLD_MANIFEST_OUT).toBeUndefined();
        expect(estateCertifyEnv.GIT_SHA).toBeUndefined();

        // Confirm task-world.checks.ts resolves that exact env even when ctx.Config is undefined.
        const warnings: string[] = [];
        const checkRequest = ResolveTaskWorldManifestRequest(undefined, resolved, (msg) => warnings.push(msg));
        expect(checkRequest).not.toBeNull();
        expect(checkRequest?.outputPath).toBe(resolve(REPO_ROOT, 'world-manifest.tasks.json'));
        expect(checkRequest?.options.GitSha).toBe(fakeHeadSha);
        expect(warnings).toEqual([]);

        // Respect explicit TASK_WORLD_MANIFEST_PATH without shadowing it with WORLD_MANIFEST_OUT.
        const customTaskOut = '/tmp/custom/task-world.json';
        const withTaskOut = resolveSeedTaskWorldEnv(
            { TASK_WORLD_MANIFEST_PATH: customTaskOut, WORLD_MANIFEST_PATH: upstreamComposedPath },
            { repoRoot: REPO_ROOT, resolveGitSha: () => fakeHeadSha },
        );
        expect(withTaskOut.WORLD_MANIFEST_OUT).toBeUndefined();
        expect(withTaskOut.TASK_WORLD_MANIFEST_PATH).toBe(customTaskOut);
        expect(withTaskOut.WORLD_MANIFEST_PATH).toBe(upstreamComposedPath);
        const taskOutRequest = ResolveTaskWorldManifestRequest(undefined, withTaskOut, () => {});
        expect(taskOutRequest?.outputPath).toBe(customTaskOut);

        // Fail closed when GIT_SHA cannot be resolved or is not a 40-hex SHA.
        expect(() =>
            resolveSeedTaskWorldEnv({}, {
                repoRoot: REPO_ROOT,
                resolveGitSha: () => {
                    throw new Error('git unavailable');
                },
            }),
        ).toThrow(/git unavailable/i);
        expect(() =>
            resolveSeedTaskWorldEnv({}, {
                repoRoot: REPO_ROOT,
                resolveGitSha: () => 'short-sha',
            }),
        ).toThrow(/40-character hexadecimal/i);
        expect(() =>
            resolveSeedTaskWorldEnv({ GIT_SHA: 'not-hex' }, {
                repoRoot: REPO_ROOT,
                resolveGitSha: () => fakeHeadSha,
            }),
        ).toThrow(/40-character hexadecimal/i);

        // Default git resolver returns real 40-hex HEAD SHA for this worktree.
        const headSha = resolveHeadGitSha(REPO_ROOT);
        expect(headSha).toMatch(/^[0-9a-fA-F]{40}$/);
        // Non-git directory fails closed.
        const nonGitDir = makeTempDir();
        expect(() => resolveHeadGitSha(nonGitDir)).toThrow(/Failed to resolve GIT_SHA/i);
    });

    it('invokes seed-task-world.mjs through a symlink and exits non-zero when child exits 0 without a non-empty manifest (F-5)', () => {
        const fakeHeadSha = 'abcdef0123456789abcdef0123456789abcdef01';

        // 1. Resolve helper handles absolute, relative, and TASK_WORLD_MANIFEST_PATH outputs.
        expect(resolveWorldManifestOutputPath({ WORLD_MANIFEST_OUT: 'out/tasks.json' }, REPO_ROOT)).toBe(
            resolve(REPO_ROOT, 'out/tasks.json'),
        );
        expect(resolveWorldManifestOutputPath({ TASK_WORLD_MANIFEST_PATH: '/tmp/custom-tasks.json' }, REPO_ROOT)).toBe(
            resolve('/tmp/custom-tasks.json'),
        );
        expect(resolveWorldManifestOutputPath({}, REPO_ROOT)).toBeUndefined();

        // 2. Real seed-task-world.mjs invoked via symlink must execute main() (realpathSync guard).
        const symlinkDir = makeTempDir();
        const realSeedScript = resolve(REPO_ROOT, 'test-harnesses/seed-task-world.mjs');
        const realSymlinkPath = join(symlinkDir, 'seed-task-world-symlink.mjs');
        symlinkSync(realSeedScript, realSymlinkPath);

        const realLinkRun = spawnSync(process.execPath, [realSymlinkPath], {
            cwd: symlinkDir,
            env: { ...process.env, GIT_SHA: 'not-a-valid-sha' },
            encoding: 'utf8',
        });
        expect(realLinkRun.status).toBe(1);
        expect(realLinkRun.stderr).toContain('[seed-task-world]');
        expect(realLinkRun.stderr).toMatch(/40-character hexadecimal/i);

        // 3. Post-child manifest verification via symlinked copy + sibling integration.mjs.
        const fixtureRoot = makeTempDir();
        const fixtureHarnesses = join(fixtureRoot, 'test-harnesses');
        mkdirSync(fixtureHarnesses, { recursive: true });
        const copiedSeed = join(fixtureHarnesses, 'seed-task-world.mjs');
        copyFileSync(realSeedScript, copiedSeed);
        const fixtureSymlink = join(fixtureRoot, 'seed-entry-link.mjs');
        symlinkSync(copiedSeed, fixtureSymlink);

        writeFileSync(
            join(fixtureHarnesses, 'integration.mjs'),
            [
                "import { mkdirSync, writeFileSync } from 'node:fs';",
                "import path from 'node:path';",
                "const mode = process.env.TEST_MANIFEST_MODE;",
                "const outPath = process.env.WORLD_MANIFEST_OUT ?? process.env.TASK_WORLD_MANIFEST_PATH;",
                "if (mode === 'empty' && outPath) {",
                "  mkdirSync(path.dirname(outPath), { recursive: true });",
                "  writeFileSync(outPath, '', 'utf8');",
                "} else if (mode === 'valid' && outPath) {",
                "  mkdirSync(path.dirname(outPath), { recursive: true });",
                "  writeFileSync(outPath, JSON.stringify({ SchemaVersion: 1 }), 'utf8');",
                "}",
                "process.exit(0);",
            ].join('\n'),
            'utf8',
        );

        const missingOut = join(fixtureRoot, 'missing.tasks.json');
        const missingRun = spawnSync(process.execPath, [fixtureSymlink], {
            cwd: fixtureRoot,
            env: {
                ...process.env,
                GIT_SHA: fakeHeadSha,
                WORLD_MANIFEST_OUT: missingOut,
                TEST_MANIFEST_MODE: 'missing',
            },
            encoding: 'utf8',
        });
        expect(missingRun.status).toBe(1);
        expect(missingRun.stderr).toMatch(/non-empty world manifest/i);
        expect(missingRun.stderr).toContain(missingOut);

        const emptyOut = join(fixtureRoot, 'empty.tasks.json');
        const emptyRun = spawnSync(process.execPath, [fixtureSymlink], {
            cwd: fixtureRoot,
            env: {
                ...process.env,
                GIT_SHA: fakeHeadSha,
                WORLD_MANIFEST_OUT: emptyOut,
                TEST_MANIFEST_MODE: 'empty',
            },
            encoding: 'utf8',
        });
        expect(emptyRun.status).toBe(1);
        expect(emptyRun.stderr).toMatch(/non-empty world manifest/i);

        const validRun = spawnSync(process.execPath, [fixtureSymlink], {
            cwd: fixtureRoot,
            env: {
                ...process.env,
                GIT_SHA: fakeHeadSha,
                WORLD_MANIFEST_OUT: 'nested/valid.tasks.json',
                TEST_MANIFEST_MODE: 'valid',
            },
            encoding: 'utf8',
        });
        expect(validRun.status).toBe(0);
    });

    it('declares and resolves every bare import from test-harnesses/integration.mjs via createRequire (F-6)', () => {
        const harnessPath = resolve(REPO_ROOT, 'test-harnesses/integration.mjs');
        const source = readFileSync(harnessPath, 'utf8');
        const importRe = /(?:from\s+|import\s*\(\s*)['"]([^'"]+)['"]/g;
        const specifiers = new Set<string>();
        for (const match of source.matchAll(importRe)) {
            const spec = match[1];
            if (!spec.startsWith('.') && !spec.startsWith('node:') && !spec.startsWith('/')) {
                specifiers.add(spec);
            }
        }

        const expectedSpecifiers = [
            'dotenv',
            'mssql',
            '@memberjunction/core',
            '@memberjunction/generic-database-provider',
            '@memberjunction/postgresql-dataprovider',
            '@memberjunction/sqlserver-dataprovider',
            '@memberjunction/testing-integration/client',
            '@memberjunction/testing-integration/registry',
        ];
        expect([...specifiers].sort()).toEqual([...expectedSpecifiers].sort());

        const rootPkg = JSON.parse(readFileSync(resolve(REPO_ROOT, 'package.json'), 'utf8')) as {
            devDependencies?: Record<string, string>;
        };
        const devDeps = rootPkg.devDependencies ?? {};
        const mjRange = devDeps['@memberjunction/cli'];
        expect(mjRange).toBeDefined();

        const requireFromHarness = createRequire(harnessPath);
        for (const spec of specifiers) {
            const pkgName = spec.startsWith('@') ? spec.split('/').slice(0, 2).join('/') : spec.split('/')[0];
            expect(devDeps[pkgName], `root package.json devDependencies missing '${pkgName}'`).toBeDefined();
            if (pkgName.startsWith('@memberjunction/')) {
                expect(devDeps[pkgName], `MJ package '${pkgName}' should match root @memberjunction/cli range`).toBe(mjRange);
            }
            const resolvedPath = requireFromHarness.resolve(spec);
            expect(existsSync(resolvedPath), `resolved path for '${spec}' must exist: ${resolvedPath}`).toBe(true);
        }
    });

    it('emits exact PascalCase WorldManifest schema matching the committed snapshot fixture', () => {
        const manifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        expect(manifest.SchemaVersion).toBe(1);
        expect(manifest.GeneratedAt).toBe('2026-12-22T00:00:00.000Z');
        expect(manifest.Layer).toEqual({
            AppSlug: TASKS_APP_SLUG,
            Version: '7.1.0',
            GitSha: '1111111111111111111111111111111111111111',
            HasNewCommitsSincePriorEdge: true,
            DependsOn: [...TASKS_APP_DEPENDS_ON],
        });
        expect(manifest.Layers).toEqual([manifest.Layer]);
        // Identities contains real MJ: Users IDs only; People live in Records.
        expect(Object.keys(manifest.Identities)).toEqual([]);
        expect(manifest.Records['mj-bizapps-tasks.people.sarah-connor']?.Entity).toBe('MJ_BizApps_Common: People');
        expect(manifest.Records['mj-bizapps-tasks.people.sarah-connor']?.Id).toBe(
            CANONICAL_PERSON_IDS['sarah.connor@task-world.test'],
        );
        expect(manifest.Records['mj-bizapps-tasks.tasks.website-redesign-portal-launch']?.Entity).toBe(TASK_ENTITY);
        expect(manifest.Records['mj-bizapps-tasks.tasks.website-redesign-portal-launch']?.KeyFields?.Name).toBe(
            'Website Redesign & Portal Launch',
        );
        // F-4: Real human-readable Name/Code values in KeyFields (not natural-key fallbacks)
        expect(manifest.Records['mj-bizapps-tasks.taskTypes.general']?.KeyFields).toEqual({
            Name: 'General',
            Code: 'GENERAL',
            NaturalKey: 'GENERAL',
        });
        expect(manifest.Records['mj-bizapps-tasks.taskTypes.priority-objective']?.KeyFields).toEqual({
            Name: 'Priority Objective',
            Code: 'PRIORITY_OBJECTIVE',
            NaturalKey: 'PRIORITY_OBJECTIVE',
        });
        expect(manifest.Records['mj-bizapps-tasks.taskTypes.key-result']?.KeyFields).toEqual({
            Name: 'Key Result',
            Code: 'KEY_RESULT',
            NaturalKey: 'KEY_RESULT',
        });
        expect(manifest.Records['mj-bizapps-tasks.taskTypes.construction-milestone']?.KeyFields).toEqual({
            Name: 'Construction Milestone',
            Code: 'CONSTRUCTION_MILESTONE',
            NaturalKey: 'CONSTRUCTION_MILESTONE',
        });
        expect(manifest.Records['mj-bizapps-tasks.taskTypeStatuses.deliverable-draft']?.KeyFields).toEqual({
            Name: 'Draft',
            Code: 'DRAFT',
            NaturalKey: 'DELIVERABLE.DRAFT',
        });
        expect(manifest.Records['mj-bizapps-tasks.employees.alex-chentask-world-test']?.KeyFields?.Name).toBe('Alex Chen');
        expect(manifest.Records['mj-bizapps-tasks.employees.sarah-connortask-world-test']?.KeyFields?.Name).toBe('Sarah Connor');
        expect(manifest.Records['mj-bizapps-tasks.employees.alex-chentask-world-test']?.KeyFields?.Email).toBe('alex.chen@task-world.test');
        expect(manifest.SecurityExpectations.length).toBeGreaterThanOrEqual(8);
        expect(manifest.UiCoverageMap.length).toBeGreaterThanOrEqual(4);
        for (const sec of manifest.SecurityExpectations) {
            expect(['allow', 'deny']).toContain(sec.Expect);
            expect(['read', 'create', 'update', 'delete', 'execute']).toContain(sec.Operation);
        }
        for (const entry of manifest.UiCoverageMap) {
            expect(entry.AppName).toBe('Tasks');
            expect(entry.RequiredTestIds.length).toBeGreaterThan(0);
        }

        const actual = SerializeWorldManifest(manifest);
        const expected = readFileSync(SNAPSHOT_PATH, 'utf8');
        expect(actual).toBe(expected);
        // Zero stale short slugs anywhere in serialized snapshot
        expect(actual).not.toContain('"bizapps-tasks');
        expect(actual).not.toContain('"bizapps-common"');
        expect(actual).not.toContain('"bizapps-common.');
    });

    it('merges cleanly on top of the real RF-COMMON-1 PascalCase fixture and core-mj manifest', () => {
        const dir = makeTempDir();
        const corePath = join(dir, 'world-manifest.core-mj.json');
        const outPath = join(dir, 'out', 'world-manifest.tasks.json');

        const coreManifest: WorldManifest = {
            SchemaVersion: 1,
            Layer: {
                AppSlug: 'core-mj',
                Version: '6.3.0-edge.5',
                GitSha: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
                HasNewCommitsSincePriorEdge: false,
                DependsOn: [],
            },
            Identities: {
                admin: {
                    UserId: '11111111-1111-4111-8111-111111111111',
                    Email: 'admin@core-mj.test',
                    AppSlug: 'core-mj',
                    RoleNames: ['Developer'],
                },
            },
            Records: {
                'core-mj.queries.smoke': {
                    Entity: 'MJ: Queries',
                    Id: '22222222-2222-4222-8222-222222222222',
                    AppSlug: 'core-mj',
                    KeyFields: { Name: 'Smoke Query' },
                    Scratch: false,
                },
            },
            SecurityExpectations: [
                { Identity: 'noGrant', Entity: 'MJ: Queries', Operation: 'read', Expect: 'deny' },
            ],
            UiCoverageMap: [
                { AppName: 'Home', DashboardOrResource: 'HomeDashboard', RequiredTestIds: ['T001'] },
            ],
            Layers: [
                {
                    AppSlug: 'core-mj',
                    Version: '6.3.0-edge.5',
                    GitSha: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
                    HasNewCommitsSincePriorEdge: false,
                    DependsOn: [],
                },
            ],
            GeneratedAt: '2026-12-21T00:00:00.000Z',
        };
        writeFileSync(corePath, JSON.stringify(coreManifest), 'utf8');

        const commonFixture = LoadUpstreamWorldManifest(COMMON_FIXTURE_PATH, COMMON_APP_SLUG);
        expect(commonFixture).not.toBeNull();
        expect(commonFixture?.Layer.AppSlug).toBe(COMMON_APP_SLUG);

        const merged = BuildCanonicalTasksWorldManifest({
            ...DETERMINISTIC_OPTIONS,
            CoreManifestPath: corePath,
            CommonManifestPath: COMMON_FIXTURE_PATH,
        });

        expect(merged.Layer.AppSlug).toBe(TASKS_APP_SLUG);
        expect(merged.Layers?.map((l) => l.AppSlug)).toEqual(['core-mj', COMMON_APP_SLUG, TASKS_APP_SLUG]);
        expect(merged.Identities['admin']?.UserId).toBe('11111111-1111-4111-8111-111111111111');
        expect(merged.Records['core-mj.queries.smoke']?.Id).toBe('22222222-2222-4222-8222-222222222222');
        expect(merged.Records['mj-bizapps-common.organizations.bcp']?.Entity).toBe('MJ_BizApps_Common: Organizations');
        expect(merged.Records['mj-bizapps-tasks.tasks.website-redesign-portal-launch']?.Entity).toBe(TASK_ENTITY);

        // SecurityExpectations and UiCoverageMap are merged from all three layers
        expect(merged.SecurityExpectations.some((s) => s.Entity === 'MJ: Queries')).toBe(true);
        expect(merged.SecurityExpectations.some((s) => s.Entity === 'MJ_BizApps_Common: People')).toBe(true);
        expect(merged.SecurityExpectations.some((s) => s.Entity === TASK_ENTITY)).toBe(true);
        expect(merged.UiCoverageMap.some((u) => u.AppName === 'Home')).toBe(true);
        expect(merged.UiCoverageMap.some((u) => u.AppName === 'Common')).toBe(true);
        expect(merged.UiCoverageMap.some((u) => u.AppName === 'Tasks')).toBe(true);

        const written = WriteWorldManifestFile(outPath, merged);
        expect(readFileSync(written, 'utf8')).toBe(SerializeWorldManifest(merged));
        expect(LoadUpstreamWorldManifest(join(dir, 'does-not-exist.json'))).toBeNull();
    });

    it('rejects upstream identity mismatches, record conflicts, wrong AppSlug, and nil UUIDs', () => {
        const dir = makeTempDir();
        const badSlugPath = join(dir, 'wrong-slug.json');
        writeFileSync(
            badSlugPath,
            JSON.stringify({
                SchemaVersion: 1,
                Layer: { AppSlug: 'other-app', Version: '1.0.0', GitSha: 'cccccccccccccccccccccccccccccccccccccccc', HasNewCommitsSincePriorEdge: false, DependsOn: [] },
                Identities: {},
                Records: {},
                SecurityExpectations: [],
                UiCoverageMap: [],
                GeneratedAt: '2026-12-22T00:00:00.000Z',
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(badSlugPath, COMMON_APP_SLUG)).toThrow(/AppSlug/i);

        const staleSlugPath = join(dir, 'stale-slug.json');
        writeFileSync(
            staleSlugPath,
            JSON.stringify({
                SchemaVersion: 1,
                Layer: { AppSlug: 'bizapps-common', Version: '7.0.0', GitSha: 'cccccccccccccccccccccccccccccccccccccccc', HasNewCommitsSincePriorEdge: false, DependsOn: [] },
                Identities: {},
                Records: {},
                SecurityExpectations: [],
                UiCoverageMap: [],
                GeneratedAt: '2026-12-22T00:00:00.000Z',
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(staleSlugPath, COMMON_APP_SLUG)).toThrow(/AppSlug/i);

        const nilUpstreamPath = join(dir, 'nil-upstream.json');
        writeFileSync(
            nilUpstreamPath,
            JSON.stringify({
                SchemaVersion: 1,
                Layer: { AppSlug: COMMON_APP_SLUG, Version: '7.0.0', GitSha: 'dddddddddddddddddddddddddddddddddddddddd', HasNewCommitsSincePriorEdge: false, DependsOn: [] },
                Identities: {},
                Records: { 'mj-bizapps-common.people.bad': { Entity: 'MJ_BizApps_Common: People', Id: NIL_UUID, AppSlug: COMMON_APP_SLUG } },
                SecurityExpectations: [],
                UiCoverageMap: [],
                GeneratedAt: '2026-12-22T00:00:00.000Z',
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(nilUpstreamPath, COMMON_APP_SLUG)).toThrow(/nil UUID/i);

        const selfManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        const conflictUpstream: WorldManifest = {
            SchemaVersion: 1,
            Layer: { AppSlug: COMMON_APP_SLUG, Version: '7.0.0', GitSha: 'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee', HasNewCommitsSincePriorEdge: true, DependsOn: ['core-mj'] },
            Identities: {},
            Records: {
                'mj-bizapps-tasks.tasks.website-redesign-portal-launch': {
                    Entity: TASK_ENTITY,
                    Id: '99999999-9999-4999-8999-999999999999',
                    AppSlug: COMMON_APP_SLUG,
                },
            },
            SecurityExpectations: [],
            UiCoverageMap: [],
            GeneratedAt: '2026-12-22T00:00:00.000Z',
        };
        expect(() => ComposeTasksWorldManifest([conflictUpstream], selfManifest)).toThrow(/Record conflict/i);

        const idMismatchA: WorldManifest = {
            ...conflictUpstream,
            Layer: { ...conflictUpstream.Layer, AppSlug: 'core-mj', DependsOn: [] },
            Records: {},
            Identities: {
                admin: { UserId: '11111111-1111-4111-8111-111111111111', Email: 'a@test.com', AppSlug: 'core-mj' },
            },
        };
        const idMismatchB: WorldManifest = {
            ...conflictUpstream,
            Records: {},
            Identities: {
                admin: { UserId: '22222222-2222-4222-8222-222222222222', Email: 'a@test.com', AppSlug: COMMON_APP_SLUG },
            },
        };
        expect(() => ComposeTasksWorldManifest([idMismatchA, idMismatchB], selfManifest)).toThrow(/Identity UUID mismatch/i);
    });

    it('enforces strict 40-hex GitSha across emitter, validator, upstream loader, and env resolution', () => {
        const validLower = '0123456789abcdef0123456789abcdef01234567';
        const validUpper = '0123456789ABCDEF0123456789ABCDEF01234567';
        expect(AssertValidGitSha(validLower, 'test')).toBe(validLower);
        expect(AssertValidGitSha(validUpper, 'test')).toBe(validUpper);

        const invalidShas = [
            '',
            'deadbeef',
            'abc123',
            '111111111111111111111111111111111111111', // 39 chars
            '11111111111111111111111111111111111111111', // 41 chars
            'gggggggggggggggggggggggggggggggggggggggg', // non-hex
            ` ${validLower}`,
            `${validLower} `,
        ];

        for (const badSha of invalidShas) {
            expect(() => AssertValidGitSha(badSha, 'test'), `AssertValidGitSha('${badSha}')`).toThrow(/40-character hexadecimal Git SHA/i);
            expect(
                () => BuildCanonicalTasksWorldManifest({ ...DETERMINISTIC_OPTIONS, GitSha: badSha }),
                `BuildCanonicalTasksWorldManifest('${badSha}')`,
            ).toThrow(/40-character hexadecimal Git SHA/i);

            const mutated = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
            mutated.Layer.GitSha = badSha;
            expect(() => ValidateWorldManifest(mutated), `ValidateWorldManifest Layer.GitSha '${badSha}'`).toThrow(
                /40-character hexadecimal Git SHA/i,
            );

            const mutatedLayers = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
            if (mutatedLayers.Layers) {
                mutatedLayers.Layers[0].GitSha = badSha;
            }
            expect(() => ValidateWorldManifest(mutatedLayers), `ValidateWorldManifest Layers[0].GitSha '${badSha}'`).toThrow(
                /40-character hexadecimal Git SHA/i,
            );
        }

        expect(() =>
            ResolveTaskWorldManifestRequest(
                { worldManifestOut: 'out.json' },
                { GIT_SHA: 'deadbeef' },
                () => {},
            ),
        ).toThrow(/40-character hexadecimal Git SHA/i);

        expect(() =>
            ResolveTaskWorldManifestRequest(
                { worldManifestOut: 'out.json', gitSha: 'cafebabe' },
                {},
                () => {},
            ),
        ).toThrow(/40-character hexadecimal Git SHA/i);

        const dir = makeTempDir();
        const badUpstreamSha = join(dir, 'bad-sha.json');
        writeFileSync(
            badUpstreamSha,
            JSON.stringify({
                SchemaVersion: 1,
                Layer: { AppSlug: 'core-mj', Version: '6.3.0', GitSha: 'not-a-40-hex-sha', HasNewCommitsSincePriorEdge: false, DependsOn: [] },
                Identities: {},
                Records: {},
                SecurityExpectations: [],
                UiCoverageMap: [],
                GeneratedAt: '2026-12-22T00:00:00.000Z',
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(badUpstreamSha, 'core-mj')).toThrow(/40-character hexadecimal Git SHA/i);
    });

    it('accepts NEWSEQUENTIALID upstream identities and composite upstream record IDs while keeping strict checks on mj-bizapps-tasks records', () => {
        const dir = makeTempDir();
        const coreSeqPath = join(dir, 'core-seq.json');
        const systemOwnerId = 'ECAFCCEC-6A37-EF11-86D4-000D3A4E707E';
        const compositeId = 'Org:Apex|Role:Owner';
        writeFileSync(
            coreSeqPath,
            JSON.stringify({
                SchemaVersion: 1,
                Layer: {
                    AppSlug: 'core-mj',
                    Version: '6.3.0-edge.5',
                    GitSha: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
                    HasNewCommitsSincePriorEdge: false,
                    DependsOn: [],
                },
                Identities: {
                    system: {
                        UserId: systemOwnerId,
                        Email: 'system@core-mj.test',
                        AppSlug: 'core-mj',
                        RoleNames: ['Developer'],
                    },
                },
                Records: {
                    'core-mj.composite.apex-owner': {
                        Entity: 'MJ: User Roles',
                        Id: compositeId,
                        AppSlug: 'core-mj',
                        KeyFields: { Name: 'Apex Owner Binding' },
                    },
                },
                SecurityExpectations: [],
                UiCoverageMap: [],
                GeneratedAt: '2026-12-22T00:00:00.000Z',
            }),
            'utf8',
        );

        const merged = BuildCanonicalTasksWorldManifest({
            ...DETERMINISTIC_OPTIONS,
            CoreManifestPath: coreSeqPath,
        });
        expect(merged.Identities['system']?.UserId).toBe(systemOwnerId);
        expect(merged.Records['core-mj.composite.apex-owner']?.Id).toBe(compositeId);

        // Malformed upstream identity UUID is still rejected.
        const badIdentityPath = join(dir, 'bad-identity.json');
        writeFileSync(
            badIdentityPath,
            JSON.stringify({
                SchemaVersion: 1,
                Layer: { AppSlug: 'core-mj', Version: '6.3.0', GitSha: 'cccccccccccccccccccccccccccccccccccccccc', HasNewCommitsSincePriorEdge: false, DependsOn: [] },
                Identities: {
                    bad: { UserId: 'not-a-uuid', Email: 'bad@core-mj.test', AppSlug: 'core-mj' },
                },
                Records: {},
                SecurityExpectations: [],
                UiCoverageMap: [],
                GeneratedAt: '2026-12-22T00:00:00.000Z',
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(badIdentityPath, 'core-mj')).toThrow(/8-4-4-4-12/i);

        // Own mj-bizapps-tasks records still reject NEWSEQUENTIALID-style non-RFC-4122 UUIDs.
        const ownSeqManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        ownSeqManifest.Records['mj-bizapps-tasks.tasks.security-review'].Id = systemOwnerId;
        expect(() => ValidateWorldManifest(ownSeqManifest)).toThrow(/RFC-4122/i);

        // Own mj-bizapps-tasks records still reject composite non-UUID IDs.
        const ownCompositeManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        ownCompositeManifest.Records['mj-bizapps-tasks.tasks.security-review'].Id = compositeId;
        expect(() => ValidateWorldManifest(ownCompositeManifest)).toThrow(/RFC-4122/i);
    });

    it('warns on missing configured upstream files and throws when explicitly required via env vars', () => {
        const dir = makeTempDir();
        const missingCore = join(dir, 'missing-core.json');
        const missingCommon = join(dir, 'missing-common.json');

        const warnings: string[] = [];
        const emitted = BuildCanonicalTasksWorldManifest({
            ...DETERMINISTIC_OPTIONS,
            CoreManifestPath: missingCore,
            CommonManifestPath: missingCommon,
            Warn: (msg) => warnings.push(msg),
        });
        expect(emitted.Layers?.map((l) => l.AppSlug)).toEqual([TASKS_APP_SLUG]);
        expect(warnings.some((w) => w.includes('core-mj') && w.includes('missing-core.json'))).toBe(true);
        expect(warnings.some((w) => w.includes(COMMON_APP_SLUG) && w.includes('missing-common.json'))).toBe(true);

        // Required via env vars -> ResolveTaskWorldManifestRequest sets CoreManifestRequired / CommonManifestRequired
        const reqWarnings: string[] = [];
        const validSha = 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef';
        const req = ResolveTaskWorldManifestRequest(
            { worldManifestOut: join(dir, 'out.json') },
            {
                GIT_SHA: validSha,
                WORLD_MANIFEST_CORE_PATH: missingCore,
                WORLD_MANIFEST_COMMON_PATH: missingCommon,
            },
            (msg) => reqWarnings.push(msg),
        );
        expect(req?.options.CoreManifestRequired).toBe(true);
        expect(req?.options.CommonManifestRequired).toBe(true);
        expect(() => BuildCanonicalTasksWorldManifest({ ...DETERMINISTIC_OPTIONS, ...req?.options })).toThrow(
            /Required upstream core-mj manifest not found/i,
        );
        expect(() =>
            BuildCanonicalTasksWorldManifest({
                ...DETERMINISTIC_OPTIONS,
                CommonManifestPath: missingCommon,
                CommonManifestRequired: true,
            }),
        ).toThrow(/Required upstream mj-bizapps-common manifest not found/i);

        // Configured only via ctx.Config (not env) -> warns instead of throwing
        const cfgReq = ResolveTaskWorldManifestRequest(
            {
                worldManifestOut: join(dir, 'out.json'),
                worldManifestCorePath: missingCore,
                worldManifestCommonPath: missingCommon,
            },
            { GIT_SHA: validSha },
            () => {},
        );
        expect(cfgReq?.options.CoreManifestRequired).toBe(false);
        expect(cfgReq?.options.CommonManifestRequired).toBe(false);
    });

    it('builds identical manifest from matching live WorldState and fails closed on missing or mismatched IDs for ALL buckets', () => {
        const state = buildMatchingWorldState();
        // Lowercase UUID to verify PostgreSQL case-insensitive comparison.
        state.SeedTaskIDs['GraphQL API Resolvers'] = state.SeedTaskIDs['GraphQL API Resolvers'].toLowerCase();

        const fromState = BuildTasksWorldManifestFromWorldState(state, DETERMINISTIC_OPTIONS);
        const canonical = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        expect(SerializeWorldManifest(fromState)).toBe(SerializeWorldManifest(canonical));

        const verifyFailure = (label: string, mutate: (s: WorldState) => void, expectedPattern: RegExp): void => {
            const bad = buildMatchingWorldState();
            mutate(bad);
            expect(
                () => BuildTasksWorldManifestFromWorldState(bad, DETERMINISTIC_OPTIONS),
                `${label} should throw`,
            ).toThrow(expectedPattern);
        };

        const badId = 'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA';
        // Mismatches across every newly verified bucket + shipped task types
        verifyFailure('ShippedTaskType mismatch', (s) => { s.TaskTypes['GENERAL'] = { ID: badId, Name: 'General', Code: 'GENERAL' }; }, /ID mismatch/i);
        verifyFailure('Company mismatch', (s) => { s.Companies = { [APEX_ORG_NAME]: badId }; }, /ID mismatch/i);
        verifyFailure('Employee mismatch', (s) => { s.Employees = { ...s.Employees, 'alex.chen@task-world.test': badId }; }, /ID mismatch/i);
        verifyFailure('TaskAssignment mismatch', (s) => {
            const key = Object.keys(CANONICAL_TASK_ASSIGNMENT_IDS)[0];
            s.TaskAssignmentIDs = { ...s.TaskAssignmentIDs, [key]: badId };
        }, /ID mismatch/i);
        verifyFailure('TaskTemplateItem mismatch', (s) => {
            const key = Object.keys(CANONICAL_TASK_TEMPLATE_ITEM_IDS)[0];
            s.CloseTemplateItemIDs = { ...s.CloseTemplateItemIDs, [key]: badId };
        }, /ID mismatch/i);
        verifyFailure('WorkReportItem mismatch', (s) => {
            s.WorkReportItemIDs = { ...s.WorkReportItemIDs, '1': badId };
        }, /ID mismatch/i);
        verifyFailure('MeetingAttendee mismatch', (s) => {
            const key = Object.keys(CANONICAL_MEETING_ATTENDEE_IDS)[0];
            s.MeetingAttendeeIDs = { ...s.MeetingAttendeeIDs, [key]: badId };
        }, /ID mismatch/i);
        verifyFailure('MeetingNote mismatch', (s) => {
            const key = Object.keys(CANONICAL_MEETING_NOTE_IDS)[0];
            s.MeetingNoteIDs = { ...s.MeetingNoteIDs, [key]: badId };
        }, /ID mismatch/i);
        verifyFailure('Task mismatch', (s) => { s.SeedTaskIDs['Security Review'] = badId; }, /ID mismatch/i);

        // Missing IDs across every newly verified bucket
        verifyFailure('Company missing', (s) => { s.Companies = {}; }, /missing or empty/i);
        verifyFailure('Employee missing', (s) => { s.Employees = {}; }, /missing or empty/i);
        verifyFailure('TaskAssignment missing', (s) => { s.TaskAssignmentIDs = {}; }, /missing or empty/i);
        verifyFailure('TaskTemplateItem missing', (s) => { s.CloseTemplateItemIDs = {}; }, /missing or empty/i);
        verifyFailure('WorkReportItem missing', (s) => { s.WorkReportItemIDs = {}; }, /missing or empty/i);
        verifyFailure('MeetingAttendee missing', (s) => { s.MeetingAttendeeIDs = {}; }, /missing or empty/i);
        verifyFailure('MeetingNote missing', (s) => { s.MeetingNoteIDs = {}; }, /missing or empty/i);
    });

    it('fails closed on nil UUID, malformed UUID, duplicate record UUID, and canonical ID mismatch', () => {
        expect(() => AssertValidRfc4122Uuid(NIL_UUID, 'nil-test')).toThrow(/nil UUID/i);
        expect(() => AssertValidRfc4122Uuid('not-a-uuid', 'bad-test')).toThrow(/RFC-4122/i);
        expect(() => AssertValidRfc4122Uuid('12345678-1234-6234-8234-123456789012', 'v6-test')).toThrow(/RFC-4122/i);

        const dupManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        dupManifest.Records['mj-bizapps-tasks.tasks.security-review'].Id =
            dupManifest.Records['mj-bizapps-tasks.tasks.graphql-api-resolvers'].Id;
        expect(() => ValidateWorldManifest(dupManifest)).toThrow(/Duplicate record UUID/i);

        const mismatchManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        mismatchManifest.Records['mj-bizapps-tasks.tasks.security-review'].Id = '99999999-9999-4999-8999-999999999999';
        expect(() => ValidateWorldManifest(mismatchManifest)).toThrow(/Canonical ID mismatch/i);

        const nonCanonicalManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        if (nonCanonicalManifest.Records['mj-bizapps-tasks.tasks.security-review'].KeyFields) {
            nonCanonicalManifest.Records['mj-bizapps-tasks.tasks.security-review'].KeyFields.NaturalKey = 'Scratch Unregistered Task';
        }
        expect(() => ValidateWorldManifest(nonCanonicalManifest)).toThrow(/Non-canonical NaturalKey/i);
    });

    it('resolves every {{world.*}} placeholder in REG-TASKS metadata using exact MJ ResolveWorldVariables grammar', () => {
        const manifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        const regDir = resolve(REPO_ROOT, 'metadata-optional/regression-test/tests');
        const worldTokenRe = /\{\{\s*world\.([A-Za-z0-9_.-]+)\s*\}\}/g;
        const allowedTopLevel = new Set(['records', 'identities', 'layer', 'schemaversion', 'generatedat']);

        for (const fileName of ['REG-TASKS-0001.json', 'REG-TASKS-0002.json', 'REG-TASKS-0003.json']) {
            const raw = readFileSync(resolve(regDir, fileName), 'utf8');
            expect(raw, `${fileName} must not contain legacy {{world.bizapps-tasks.*}} placeholders`).not.toContain(
                '{{world.bizapps-tasks.',
            );
            expect(raw, `${fileName} must not contain legacy {{world.records.bizapps-tasks.*}} placeholders`).not.toContain(
                '{{world.records.bizapps-tasks.',
            );
            const matches = Array.from(raw.matchAll(worldTokenRe), (m) => m[1]);
            expect(matches.length, `${fileName} should reference world manifest tokens`).toBeGreaterThan(0);

            for (const expr of matches) {
                const top = expr.split('.')[0].toLowerCase();
                expect(
                    allowedTopLevel.has(top),
                    `${fileName}: invalid top-level namespace in '{{world.${expr}}}' (expected records, identities, layer, schemaVersion, or generatedAt)`,
                ).toBe(true);
                const resolved = resolveMjWorldPath(expr, manifest);
                expect(
                    resolved !== undefined && resolved !== null && String(resolved).length > 0,
                    `${fileName}: unresolved MJ world variable '{{world.${expr}}}'`,
                ).toBe(true);
            }
        }
    });

    it('uses only KeyFields tokens (never bare UUID record tokens) inside judgeValidationCriteria', () => {
        const regDir = resolve(REPO_ROOT, 'metadata-optional/regression-test/tests');
        const recordTokenRe = /\{\{\s*(world\.records\.[A-Za-z0-9_.-]+)\s*\}\}/g;
        for (const fileName of ['REG-TASKS-0001.json', 'REG-TASKS-0002.json', 'REG-TASKS-0003.json']) {
            const parsed = JSON.parse(readFileSync(resolve(regDir, fileName), 'utf8')) as {
                fields: { ExpectedOutcomes: { judgeValidationCriteria: string[] } };
            };
            const criteria = parsed.fields.ExpectedOutcomes.judgeValidationCriteria;
            expect(criteria.length, `${fileName} should have judgeValidationCriteria`).toBeGreaterThan(0);
            for (const criterion of criteria) {
                const tokens = Array.from(criterion.matchAll(recordTokenRe), (m) => m[1]);
                for (const token of tokens) {
                    expect(
                        token.includes('.KeyFields.'),
                        `${fileName}: bare UUID record token '{{${token}}}' is forbidden in judgeValidationCriteria — use .KeyFields.Name instead`,
                    ).toBe(true);
                }
            }
        }
    });

    it('maps every UiCoverageMap RequiredTestIds entry to a REG-* test that actually visits the nav item', () => {
        const manifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        const regDir = resolve(REPO_ROOT, 'metadata-optional/regression-test/tests');
        const appJson = JSON.parse(readFileSync(resolve(REPO_ROOT, 'metadata/applications/.tasks-application.json'), 'utf8')) as Array<{
            fields: { Name: string; DefaultNavItems: Array<{ Label: string; DriverClass: string }> };
        }>;
        const appName = appJson[0].fields.Name;
        const driverClassToLabel = new Map<string, string>();
        for (const item of appJson[0].fields.DefaultNavItems) {
            driverClassToLabel.set(item.DriverClass, item.Label);
        }

        const regTests = new Map<string, { startUrl: string; goal: string }>();
        for (const fileName of ['REG-TASKS-0001.json', 'REG-TASKS-0002.json', 'REG-TASKS-0003.json']) {
            const parsed = JSON.parse(readFileSync(resolve(regDir, fileName), 'utf8')) as {
                fields: { Name: string; InputDefinition: { startUrl: string; goal: string } };
            };
            const id = parsed.fields.Name.split(/\s+-\s+/)[0];
            regTests.set(id, {
                startUrl: parsed.fields.InputDefinition.startUrl,
                goal: parsed.fields.InputDefinition.goal,
            });
        }

        expect(manifest.UiCoverageMap.length).toBeGreaterThan(0);
        for (const entry of manifest.UiCoverageMap) {
            expect(entry.DashboardOrResource).toBeTruthy();
            const navLabel = driverClassToLabel.get(entry.DashboardOrResource ?? '');
            expect(navLabel, `Unknown DriverClass '${entry.DashboardOrResource}' in UiCoverageMap`).toBeTruthy();
            const routePath = `/app/${encodeURIComponent(appName)}/${encodeURIComponent(navLabel ?? '')}`;

            for (const testId of entry.RequiredTestIds) {
                expect(testId.startsWith('REG-'), `UiCoverageMap entry '${entry.DashboardOrResource}' must reference REG-* test, got '${testId}'`).toBe(true);
                const reg = regTests.get(testId);
                expect(reg, `UiCoverageMap references missing regression test '${testId}'`).toBeDefined();
                const haystack = `${reg?.startUrl ?? ''} ${reg?.goal ?? ''}`;
                expect(
                    haystack.includes(routePath),
                    `Regression test '${testId}' does not visit '${routePath}' for UiCoverageMap entry '${entry.DashboardOrResource}'`,
                ).toBe(true);
            }
        }
    });

    it('upserts canonical Organization BEFORE Company in SeedMirroredOrganizationAndCompany to prevent mirror ID drift', async () => {
        const runScenario = async (simulateMirrorHook: boolean) => {
            const callOrder: string[] = [];
            const orgStore = new Map<string, { ID: string; Name: string; Description: string; Status: string; LinkedCompanyID: string | null }>();
            const companyStore = new Map<string, { ID: string; Name: string; Description: string }>();

            const makeOrgEntity = () => {
                const rec = { ID: '', Name: '', Description: '', Status: '', LinkedCompanyID: null as string | null };
                return {
                    get ID() { return rec.ID; },
                    set ID(v: string) { rec.ID = v; },
                    get Name() { return rec.Name; },
                    set Name(v: string) { rec.Name = v; },
                    get Description() { return rec.Description; },
                    set Description(v: string) { rec.Description = v; },
                    get Status() { return rec.Status; },
                    set Status(v: string) { rec.Status = v; },
                    get LinkedCompanyID() { return rec.LinkedCompanyID; },
                    set LinkedCompanyID(v: string | null) { rec.LinkedCompanyID = v; },
                    NewRecord() { /* no-op */ },
                    async Load(id: string) {
                        const row = orgStore.get(id);
                        if (!row) return false;
                        Object.assign(rec, row);
                        return true;
                    },
                    async Save() {
                        callOrder.push(`save:${ORGANIZATION_ENTITY}:${rec.ID}`);
                        orgStore.set(rec.ID, { ...rec });
                        return true;
                    },
                    LatestResult: { CompleteMessage: '' },
                };
            };

            const makeCompanyEntity = () => {
                const rec = { ID: '', Name: '', Description: '' };
                return {
                    get ID() { return rec.ID; },
                    set ID(v: string) { rec.ID = v; },
                    get Name() { return rec.Name; },
                    set Name(v: string) { rec.Name = v; },
                    get Description() { return rec.Description; },
                    set Description(v: string) { rec.Description = v; },
                    NewRecord() { /* no-op */ },
                    async Save() {
                        callOrder.push(`save:${COMPANY_ENTITY}:${rec.ID}`);
                        companyStore.set(rec.ID, { ...rec });
                        if (simulateMirrorHook) {
                            // Mirror matches existing unlinked Organization by normalized Name instead of minting a random ID.
                            const match = [...orgStore.values()].find(
                                (o) => o.Name.toLowerCase() === rec.Name.toLowerCase(),
                            );
                            if (match) {
                                match.LinkedCompanyID = rec.ID;
                            } else {
                                const randomId = '99999999-9999-4999-8999-999999999999';
                                orgStore.set(randomId, {
                                    ID: randomId,
                                    Name: rec.Name,
                                    Description: rec.Description,
                                    Status: 'Active',
                                    LinkedCompanyID: rec.ID,
                                });
                            }
                        }
                        return true;
                    },
                    LatestResult: { CompleteMessage: '' },
                };
            };

            const mockProvider = {
                EntityByName(name: string) {
                    return name === COMPANY_ENTITY || name === ORGANIZATION_ENTITY ? { ID: `entity-${name}`, Name: name } : null;
                },
                async GetEntityObject(name: string) {
                    if (name === ORGANIZATION_ENTITY) return makeOrgEntity();
                    if (name === COMPANY_ENTITY) return makeCompanyEntity();
                    throw new Error(`Unexpected entity ${name}`);
                },
                async RunView(params: { EntityName: string }) {
                    if (params.EntityName === ORGANIZATION_ENTITY) {
                        const rows = [...orgStore.values()].filter((o) => o.Name === APEX_ORG_NAME);
                        return { Success: true, Results: rows };
                    }
                    if (params.EntityName === COMPANY_ENTITY) {
                        const rows = [...companyStore.values()].filter((c) => c.Name === APEX_ORG_NAME);
                        return { Success: true, Results: rows };
                    }
                    return { Success: true, Results: [] };
                },
            };

            const mockCtx: IntegrationCheckContext = {
                Provider: mockProvider as IntegrationCheckContext['Provider'],
                User: { ID: 'user-1', Name: 'Test User' } as IntegrationCheckContext['User'],
                Config: undefined,
                Transport: 'graphql',
                Log: () => {},
            } as IntegrationCheckContext;

            const result = await SeedMirroredOrganizationAndCompany(mockCtx, {
                Name: APEX_ORG_NAME,
                CompanyDescription: 'Internal operating company',
                OrganizationDescription: 'Mirrored org',
            });

            return { callOrder, orgStore, companyStore, result };
        };

        const canonicalOrgId = CANONICAL_ORGANIZATION_IDS[APEX_ORG_NAME];
        const canonicalCompanyId = CANONICAL_COMPANY_IDS[APEX_ORG_NAME];

        // Case 1: Mirror hook active — links canonical Organization in-place with zero extra org save.
        const withMirror = await runScenario(true);
        expect(withMirror.callOrder).toEqual([
            `save:${ORGANIZATION_ENTITY}:${canonicalOrgId}`,
            `save:${COMPANY_ENTITY}:${canonicalCompanyId}`,
        ]);
        expect(withMirror.result.Organization.ID).toBe(canonicalOrgId);
        expect(withMirror.result.CompanyID).toBe(canonicalCompanyId);
        expect(withMirror.orgStore.size).toBe(1);
        expect(withMirror.orgStore.get(canonicalOrgId)?.LinkedCompanyID).toBe(canonicalCompanyId);

        // Case 2: Mirror hook inactive — explicitly links LinkedCompanyID on canonical Organization.
        const withoutMirror = await runScenario(false);
        expect(withoutMirror.callOrder).toEqual([
            `save:${ORGANIZATION_ENTITY}:${canonicalOrgId}`,
            `save:${COMPANY_ENTITY}:${canonicalCompanyId}`,
            `save:${ORGANIZATION_ENTITY}:${canonicalOrgId}`,
        ]);
        expect(withoutMirror.orgStore.get(canonicalOrgId)?.LinkedCompanyID).toBe(canonicalCompanyId);
    });

    it('reads Version dynamically, defaults HasNewCommitsSincePriorEdge to true, and warns when GIT_SHA is missing', () => {
        const mjApp = JSON.parse(readFileSync(resolve(REPO_ROOT, 'mj-app.json'), 'utf8')) as { version: string };
        expect(ReadTasksAppVersion()).toBe(mjApp.version);

        const warnings: string[] = [];
        const defaults = ResolveTaskWorldManifestRequest(
            { worldManifestOut: 'out.json' },
            {},
            (msg) => warnings.push(msg),
        );
        expect(defaults?.options.Version).toBe(mjApp.version);
        expect(defaults?.options.HasNewCommitsSincePriorEdge).toBe(true);
        expect(warnings.length).toBe(1);
        expect(warnings[0]).toMatch(/GIT_SHA/);

        const validShaA = 'deadbeefdeadbeefdeadbeefdeadbeefdeadbeef';
        const validShaB = 'cafebabecafebabecafebabecafebabecafebabe';

        const envFalse = ResolveTaskWorldManifestRequest(
            { worldManifestOut: 'out.json', hasNewCommitsSincePriorEdge: true },
            { HAS_NEW_COMMITS_SINCE_PRIOR_EDGE: 'false', GIT_SHA: validShaA },
            () => {},
        );
        expect(envFalse?.options.HasNewCommitsSincePriorEdge).toBe(false);
        expect(envFalse?.options.GitSha).toBe(validShaA);

        const envZero = ResolveTaskWorldManifestRequest(
            { worldManifestOut: 'out.json', hasNewCommitsSincePriorEdge: true },
            { HAS_NEW_COMMITS_SINCE_PRIOR_EDGE: '0', GIT_SHA: validShaA },
            () => {},
        );
        expect(envZero?.options.HasNewCommitsSincePriorEdge).toBe(false);

        const cfgFalse = ResolveTaskWorldManifestRequest(
            { worldManifestOut: 'out.json', hasNewCommitsSincePriorEdge: false, gitSha: validShaB },
            {},
            () => {},
        );
        expect(cfgFalse?.options.HasNewCommitsSincePriorEdge).toBe(false);
        expect(cfgFalse?.options.GitSha).toBe(validShaB);
    });

    it('resolves manifest emission from ctx.Config with env var overrides and writes PascalCase manifest', () => {
        const dir = makeTempDir();
        const cfgOut = join(dir, 'from-config.json');
        const envOut = join(dir, 'from-env.json');

        const state = buildMatchingWorldState();
        expect(EmitTaskWorldManifestIfRequested(state, undefined, {})).toBeNull();

        const cfgWritten = EmitTaskWorldManifestIfRequested(
            state,
            {
                worldManifestOut: cfgOut,
                worldManifestCommonPath: COMMON_FIXTURE_PATH,
                version: '7.1.0',
                gitSha: '1111111111111111111111111111111111111111',
                hasNewCommitsSincePriorEdge: true,
                generatedAt: '2026-12-22T00:00:00.000Z',
            },
            {},
        );
        expect(cfgWritten).toBe(resolve(cfgOut));
        const cfgManifest = JSON.parse(readFileSync(cfgOut, 'utf8')) as WorldManifest;
        expect(cfgManifest.SchemaVersion).toBe(1);
        expect(cfgManifest.Layers?.map((l) => l.AppSlug)).toEqual([COMMON_APP_SLUG, TASKS_APP_SLUG]);
        expect(cfgManifest.Layer.HasNewCommitsSincePriorEdge).toBe(true);

        const resolvedOverride = ResolveTaskWorldManifestRequest(
            { worldManifestOut: cfgOut, version: '7.0.0', hasNewCommitsSincePriorEdge: false },
            { WORLD_MANIFEST_OUT: envOut, TASKS_APP_VERSION: '7.2.0', GIT_SHA: 'abc123abc123abc123abc123abc123abc123abcd', HAS_NEW_COMMITS_SINCE_PRIOR_EDGE: '1' },
            () => {},
        );
        expect(resolvedOverride?.outputPath).toBe(envOut);
        expect(resolvedOverride?.options.Version).toBe('7.2.0');
        expect(resolvedOverride?.options.GitSha).toBe('abc123abc123abc123abc123abc123abc123abcd');
        expect(resolvedOverride?.options.HasNewCommitsSincePriorEdge).toBe(true);
    });

    it('documents IT-TASKS-0003 securityChecks as declarative and references IT-TASKS-0002 task-scoped-roles', () => {
        const it0003 = JSON.parse(
            readFileSync(resolve(REPO_ROOT, 'metadata-optional/integration-test/tests/IT-TASKS-0003.json'), 'utf8'),
        ) as {
            fields: {
                Description: string;
                ExpectedOutcomes: { summary: string };
                Configuration: {
                    securityChecksExecuted?: boolean;
                    executedRlsCoverage?: string;
                    checks: Array<{ type: string; config?: { runMutationTests?: boolean } }>;
                };
            };
        };
        expect(it0003.fields.Description).toMatch(/declarative/i);
        expect(it0003.fields.Description).toMatch(/not yet executed/i);
        expect(it0003.fields.Description).toMatch(/task-scoped-roles/);
        expect(it0003.fields.Description).toMatch(/IT-TASKS-0002/);
        expect(it0003.fields.ExpectedOutcomes.summary).toMatch(/declarative/i);
        expect(it0003.fields.Configuration.securityChecksExecuted).toBe(false);
        expect(it0003.fields.Configuration.executedRlsCoverage).toContain('IT-TASKS-0002');
    });

    it('ensures no IT-TASKS check bundle with RequiresMutation checks is silently gated out and gitignore is root-anchored', () => {
        interface ItTestMetadata {
            fields: {
                InputDefinition: Record<string, string | number | boolean | object>;
                Configuration: {
                    tier?: string;
                    checks: Array<{
                        type: string;
                        config?: {
                            runMutationTests?: boolean;
                            worldManifestOut?: string;
                            worldManifestCommonPath?: string;
                            worldManifestCorePath?: string;
                        };
                    }>;
                };
            };
        }

        const itDir = resolve(REPO_ROOT, 'metadata-optional/integration-test/tests');
        for (const fileName of ['IT-TASKS-0001.json', 'IT-TASKS-0002.json', 'IT-TASKS-0003.json']) {
            const parsed = JSON.parse(readFileSync(resolve(itDir, fileName), 'utf8')) as ItTestMetadata;
            const { Configuration, InputDefinition } = parsed.fields;
            expect(Object.prototype.hasOwnProperty.call(InputDefinition, 'env')).toBe(false);
            for (const sel of Configuration.checks) {
                const bundle = IntegrationCheckRegistry.Instance.GetBundle(sel.type);
                expect(bundle.length, `${fileName}: bundle '${sel.type}' must be registered`).toBeGreaterThan(0);
                if (bundle.some((c) => c.RequiresMutation)) {
                    expect(sel.config?.runMutationTests === true || Configuration.tier === 'mutation').toBe(true);
                }
            }
        }

        const gitignore = readFileSync(resolve(REPO_ROOT, '.gitignore'), 'utf8');
        expect(gitignore.split(/\r?\n/)).toContain('/world-manifest.*.json');
    });

    it('matches ComputerUseTestDriver shape and real Explorer routes in REG-TASKS metadata', () => {
        interface RegTestMetadata {
            fields: {
                Status: string;
                InputDefinition: {
                    goal?: string;
                    startUrl?: string;
                    allowedDomains?: string[];
                    auth?: { bindings?: Array<{ domains: string[]; method: { Type: string; Key: string; HeaderName: string } }> };
                };
                ExpectedOutcomes: {
                    goalCompleted?: boolean;
                    judgeValidationCriteria?: string[];
                };
                Configuration: {
                    goal?: string;
                    startUrl?: string;
                    oracles?: Array<{
                        type: string;
                        weight?: number;
                        config?: Record<string, string | number | boolean>;
                        judgeValidationCriteria?: string;
                    }>;
                };
            };
        }

        const regDir = resolve(REPO_ROOT, 'metadata-optional/regression-test/tests');
        const appJson = JSON.parse(readFileSync(resolve(REPO_ROOT, 'metadata/applications/.tasks-application.json'), 'utf8')) as Array<{
            fields: { Name: string; DefaultNavItems: Array<{ Label: string }> };
        }>;
        const appName = appJson[0].fields.Name;
        const validNavLabels = new Set(appJson[0].fields.DefaultNavItems.map((item) => item.Label.toLowerCase()));

        const assertRealExplorerRoute = (routePath: string, context: string): void => {
            if (routePath.startsWith('/resource/record/MJ_BizApps_Tasks%3A%20Tasks/')) {
                return;
            }
            const appMatch = routePath.match(/^\/app\/([^/?#]+)\/([^/?#]+)/);
            expect(appMatch, `${context}: '${routePath}' must be a real Explorer /app/ or /resource/record/ route`).not.toBeNull();
            if (appMatch) {
                expect(decodeURIComponent(appMatch[1]).toLowerCase()).toBe(appName.toLowerCase());
                expect(
                    validNavLabels.has(decodeURIComponent(appMatch[2]).toLowerCase()),
                    `${context}: nav item '${decodeURIComponent(appMatch[2])}' not in .tasks-application.json DefaultNavItems`,
                ).toBe(true);
            }
        };

        for (const fileName of ['REG-TASKS-0001.json', 'REG-TASKS-0002.json', 'REG-TASKS-0003.json']) {
            const parsed = JSON.parse(readFileSync(resolve(regDir, fileName), 'utf8')) as RegTestMetadata;
            const { InputDefinition, ExpectedOutcomes, Configuration } = parsed.fields;

            expect(InputDefinition.goal?.trim().length ?? 0).toBeGreaterThan(0);
            expect(InputDefinition.startUrl?.startsWith('{{baseUrl}}/')).toBe(true);
            expect(InputDefinition.allowedDomains?.length ?? 0).toBeGreaterThan(0);
            expect(InputDefinition.auth?.bindings?.length ?? 0).toBeGreaterThan(0);
            expect(Configuration.goal).toBeUndefined();
            expect(Configuration.startUrl).toBeUndefined();
            expect(ExpectedOutcomes.goalCompleted).toBe(true);
            expect(Array.isArray(ExpectedOutcomes.judgeValidationCriteria) && ExpectedOutcomes.judgeValidationCriteria.length > 0).toBe(true);

            const oracles = Configuration.oracles ?? [];
            expect(oracles.length).toBeGreaterThan(0);
            let totalWeight = 0;
            for (const oracle of oracles) {
                expect(oracle.type.trim().length).toBeGreaterThan(0);
                expect(oracle.judgeValidationCriteria).toBeUndefined();
                expect(typeof oracle.weight).toBe('number');
                expect(oracle.config && typeof oracle.config === 'object').toBe(true);
                totalWeight += oracle.weight ?? 0;
            }
            expect(Math.abs(totalWeight - 1.0)).toBeLessThan(0.01);

            const relativeRoute = (InputDefinition.startUrl ?? '').replace(/^\{\{baseUrl\}\}/, '');
            assertRealExplorerRoute(relativeRoute, fileName);
        }
    });
});
