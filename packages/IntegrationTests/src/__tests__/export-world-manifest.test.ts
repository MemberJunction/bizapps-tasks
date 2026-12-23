import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, describe, expect, it } from 'vitest';
import '../index.js';
import { IntegrationCheckRegistry } from '@memberjunction/testing-integration/registry';
import {
    EmitTaskWorldManifestIfRequested,
    ResolveTaskWorldManifestRequest,
} from '../checks/task-world.checks.js';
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
    AssertValidRfc4122Uuid,
    BuildCanonicalTasksWorldManifest,
    BuildTasksWorldManifestFromWorldState,
    LoadUpstreamWorldManifest,
    NIL_UUID,
    SerializeWorldManifest,
    TASKS_APP_DEPENDS_ON,
    TASKS_APP_SLUG,
    ValidateWorldManifest,
    WriteWorldManifestFile,
    type WorldManifest,
} from '../world/export-world-manifest.js';
import type { WorldState } from '../world/world.js';

const HERE = dirname(fileURLToPath(import.meta.url));
const SNAPSHOT_PATH = resolve(HERE, 'fixtures', 'world-manifest.tasks.snapshot.json');

const DETERMINISTIC_OPTIONS = {
    version: '7.1.0',
    gitSha: '1111111111111111111111111111111111111111',
    hasNewCommitsSincePriorEdge: true,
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
    };
}

describe('export-world-manifest (bizapps-tasks Layer 2)', () => {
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
        expect(seen.size).toBe(114);
    });

    it('matches the committed byte-for-byte world-manifest.tasks.snapshot.json fixture', () => {
        const manifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        expect(manifest.schemaVersion).toBe(1);
        expect(manifest.layer.appSlug).toBe(TASKS_APP_SLUG);
        expect(manifest.layer.dependsOn).toEqual([...TASKS_APP_DEPENDS_ON]);
        expect(manifest.securityExpectations.length).toBeGreaterThanOrEqual(5);
        expect(manifest.uiCoverageMap.length).toBeGreaterThanOrEqual(3);

        const actual = SerializeWorldManifest(manifest);
        const expected = readFileSync(SNAPSHOT_PATH, 'utf8');
        expect(actual).toBe(expected);
    });

    it('builds an identical manifest from a matching live WorldState (case-insensitive UUID comparison)', () => {
        const state = buildMatchingWorldState();
        // Lowercase a UUID to verify PostgreSQL lowercase output is accepted cleanly.
        state.SeedTaskIDs['GraphQL API Resolvers'] = state.SeedTaskIDs['GraphQL API Resolvers'].toLowerCase();

        const fromState = BuildTasksWorldManifestFromWorldState(state, DETERMINISTIC_OPTIONS);
        const canonical = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        expect(SerializeWorldManifest(fromState)).toBe(SerializeWorldManifest(canonical));
    });

    it('merges valid upstream core-mj and bizapps-common manifests and writes deterministically', () => {
        const dir = makeTempDir();
        const corePath = join(dir, 'world-manifest.core-mj.json');
        const commonPath = join(dir, 'world-manifest.common.json');
        const outPath = join(dir, 'out', 'world-manifest.tasks.json');

        writeFileSync(
            corePath,
            JSON.stringify({
                schemaVersion: 1,
                layer: { appSlug: 'core-mj', version: '6.3.0', gitSha: 'aaaa', hasNewCommitsSincePriorEdge: false, dependsOn: [] },
                identities: {
                    admin: { id: '11111111-1111-4111-8111-111111111111' },
                },
                records: {
                    users: { admin: { id: '22222222-2222-4222-8222-222222222222' } },
                },
            }),
            'utf8',
        );
        writeFileSync(
            commonPath,
            JSON.stringify({
                schemaVersion: 1,
                layer: { appSlug: 'bizapps-common', version: '7.0.0', gitSha: 'bbbb', hasNewCommitsSincePriorEdge: true, dependsOn: ['core-mj'] },
                identities: {},
                records: {
                    people: { alice: { id: '33333333-3333-4333-8333-333333333333' } },
                    organizations: { northwind: { id: '44444444-4444-4444-8444-444444444444' } },
                },
            }),
            'utf8',
        );

        const manifest = BuildCanonicalTasksWorldManifest({
            ...DETERMINISTIC_OPTIONS,
            coreManifestPath: corePath,
            commonManifestPath: commonPath,
        });
        expect(manifest.upstream?.['core-mj']).toEqual({
            appSlug: 'core-mj',
            version: '6.3.0',
            gitSha: 'aaaa',
            identityCount: 1,
            recordCount: 1,
        });
        expect(manifest.upstream?.['bizapps-common']).toEqual({
            appSlug: 'bizapps-common',
            version: '7.0.0',
            gitSha: 'bbbb',
            identityCount: 0,
            recordCount: 2,
        });

        const written = WriteWorldManifestFile(outPath, manifest);
        expect(readFileSync(written, 'utf8')).toBe(SerializeWorldManifest(manifest));
        expect(LoadUpstreamWorldManifest(join(dir, 'does-not-exist.json'))).toBeNull();
    });

    it('fails closed on nil UUID, malformed UUID, duplicate record UUID, and natural-key mismatch', () => {
        expect(() => AssertValidRfc4122Uuid(NIL_UUID, 'nil-test')).toThrow(/nil UUID/i);
        expect(() => AssertValidRfc4122Uuid('not-a-uuid', 'bad-test')).toThrow(/RFC-4122/i);
        expect(() => AssertValidRfc4122Uuid('12345678-1234-6234-8234-123456789012', 'v6-test')).toThrow(/RFC-4122/i);

        const dupManifest: WorldManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        const taskEntries = Object.values(dupManifest.records.tasks);
        taskEntries[1].id = taskEntries[0].id;
        expect(() => ValidateWorldManifest(dupManifest)).toThrow(/Duplicate record UUID/i);

        const mismatchManifest: WorldManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        mismatchManifest.records.tasks['security-review'].id = '99999999-9999-4999-8999-999999999999';
        expect(() => ValidateWorldManifest(mismatchManifest)).toThrow(/Canonical ID mismatch/i);

        const nonCanonicalManifest: WorldManifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        nonCanonicalManifest.records.tasks['security-review'].naturalKey = 'Scratch Unregistered Task';
        expect(() => ValidateWorldManifest(nonCanonicalManifest)).toThrow(/Non-canonical naturalKey/i);

        const badState = buildMatchingWorldState();
        badState.SeedTaskIDs['Security Review'] = 'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA';
        expect(() => BuildTasksWorldManifestFromWorldState(badState, DETERMINISTIC_OPTIONS)).toThrow(/ID mismatch/i);
    });

    it('fails closed when an upstream manifest has wrong appSlug or nil UUID', () => {
        const dir = makeTempDir();
        const badSlugPath = join(dir, 'wrong-slug.json');
        writeFileSync(
            badSlugPath,
            JSON.stringify({
                schemaVersion: 1,
                layer: { appSlug: 'other-app', version: '1.0.0', gitSha: 'cccc', hasNewCommitsSincePriorEdge: false, dependsOn: [] },
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(badSlugPath, 'bizapps-common')).toThrow(/appSlug/i);

        const nilUpstreamPath = join(dir, 'nil-upstream.json');
        writeFileSync(
            nilUpstreamPath,
            JSON.stringify({
                schemaVersion: 1,
                layer: { appSlug: 'bizapps-common', version: '7.0.0', gitSha: 'dddd', hasNewCommitsSincePriorEdge: false, dependsOn: [] },
                records: { people: { bad: { id: NIL_UUID } } },
            }),
            'utf8',
        );
        expect(() => LoadUpstreamWorldManifest(nilUpstreamPath, 'bizapps-common')).toThrow(/nil UUID/i);
    });

    it('resolves every {{world.bizapps-tasks.*}} placeholder in REG-TASKS metadata files', () => {
        type JsonVal = string | number | boolean | null | JsonVal[] | { [key: string]: JsonVal };
        const manifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        const repoRoot = resolve(HERE, '../../../..');
        const regDir = resolve(repoRoot, 'metadata-optional/regression-test/tests');
        const templateRe = /\{\{world\.bizapps-tasks\.([^}]+)\}\}/g;
        const manifestJson = JSON.parse(SerializeWorldManifest(manifest)) as { [key: string]: JsonVal };

        for (const fileName of ['REG-TASKS-0001.json', 'REG-TASKS-0002.json']) {
            const raw = readFileSync(resolve(regDir, fileName), 'utf8');
            const matches = Array.from(raw.matchAll(templateRe), (m) => m[1]);
            expect(matches.length, `${fileName} should reference world manifest keys`).toBeGreaterThan(0);
            for (const expr of matches) {
                let cursor: JsonVal = manifestJson;
                for (const part of expr.split('.')) {
                    expect(
                        cursor !== null &&
                            typeof cursor === 'object' &&
                            !Array.isArray(cursor) &&
                            Object.prototype.hasOwnProperty.call(cursor, part),
                        `${fileName}: unresolved placeholder {{world.bizapps-tasks.${expr}}} at '${part}'`,
                    ).toBe(true);
                    if (cursor !== null && typeof cursor === 'object' && !Array.isArray(cursor)) {
                        cursor = cursor[part];
                    }
                }
                expect(typeof cursor).toBe('string');
                expect(typeof cursor === 'string' ? cursor.length : 0).toBeGreaterThan(0);
            }
        }
    });

    it('matches ComputerUseTestDriver shape and real Explorer routes in REG-TASKS metadata and uiCoverageMap', () => {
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
                    scoringWeights?: Record<string, number>;
                };
            };
        }

        const repoRoot = resolve(HERE, '../../../..');
        const regDir = resolve(repoRoot, 'metadata-optional/regression-test/tests');
        const appJson = JSON.parse(readFileSync(resolve(repoRoot, 'metadata/applications/.tasks-application.json'), 'utf8')) as Array<{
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

        const manifest = BuildCanonicalTasksWorldManifest(DETERMINISTIC_OPTIONS);
        for (const entry of manifest.uiCoverageMap) {
            assertRealExplorerRoute(entry.route, 'uiCoverageMap');
        }

        for (const fileName of ['REG-TASKS-0001.json', 'REG-TASKS-0002.json']) {
            const parsed = JSON.parse(readFileSync(resolve(regDir, fileName), 'utf8')) as RegTestMetadata;
            const { InputDefinition, ExpectedOutcomes, Configuration } = parsed.fields;

            expect(InputDefinition.goal?.trim().length ?? 0, `${fileName}: InputDefinition.goal required`).toBeGreaterThan(0);
            expect(InputDefinition.startUrl?.startsWith('{{baseUrl}}/'), `${fileName}: startUrl must start with {{baseUrl}}/`).toBe(true);
            expect(InputDefinition.allowedDomains?.length ?? 0, `${fileName}: allowedDomains required`).toBeGreaterThan(0);
            expect(InputDefinition.auth?.bindings?.length ?? 0, `${fileName}: auth.bindings required`).toBeGreaterThan(0);

            expect(Configuration.goal, `${fileName}: goal must not live in Configuration`).toBeUndefined();
            expect(Configuration.startUrl, `${fileName}: startUrl must not live in Configuration`).toBeUndefined();

            expect(ExpectedOutcomes.goalCompleted, `${fileName}: ExpectedOutcomes.goalCompleted must be true`).toBe(true);
            expect(
                Array.isArray(ExpectedOutcomes.judgeValidationCriteria) && ExpectedOutcomes.judgeValidationCriteria.length > 0,
                `${fileName}: ExpectedOutcomes.judgeValidationCriteria must be non-empty array`,
            ).toBe(true);

            const oracles = Configuration.oracles ?? [];
            expect(oracles.length, `${fileName}: Configuration.oracles required`).toBeGreaterThan(0);
            let totalWeight = 0;
            for (const oracle of oracles) {
                expect(oracle.type.trim().length).toBeGreaterThan(0);
                expect(oracle.judgeValidationCriteria, `${fileName}: oracle must not carry top-level judgeValidationCriteria`).toBeUndefined();
                expect(typeof oracle.weight).toBe('number');
                expect(oracle.config && typeof oracle.config === 'object').toBe(true);
                totalWeight += oracle.weight ?? 0;
            }
            expect(Math.abs(totalWeight - 1.0)).toBeLessThan(0.01);

            const relativeRoute = (InputDefinition.startUrl ?? '').replace(/^\{\{baseUrl\}\}/, '');
            assertRealExplorerRoute(relativeRoute, fileName);
        }
    });

    it('ensures no IT-TASKS check bundle with RequiresMutation checks is silently gated out', () => {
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

        const repoRoot = resolve(HERE, '../../../..');
        const itDir = resolve(repoRoot, 'metadata-optional/integration-test/tests');

        for (const fileName of ['IT-TASKS-0001.json', 'IT-TASKS-0002.json', 'IT-TASKS-0003.json']) {
            const parsed = JSON.parse(readFileSync(resolve(itDir, fileName), 'utf8')) as ItTestMetadata;
            const { Configuration, InputDefinition } = parsed.fields;
            expect(Object.prototype.hasOwnProperty.call(InputDefinition, 'env'), `${fileName}: InputDefinition.env is ignored by IntegrationTestDriver`).toBe(false);

            for (const sel of Configuration.checks) {
                const bundle = IntegrationCheckRegistry.Instance.GetBundle(sel.type);
                expect(bundle.length, `${fileName}: bundle '${sel.type}' must be registered`).toBeGreaterThan(0);
                const hasMutation = bundle.some((check) => check.RequiresMutation);
                if (hasMutation) {
                    const enabled = sel.config?.runMutationTests === true || Configuration.tier === 'mutation';
                    expect(
                        enabled,
                        `${fileName}: bundle '${sel.type}' contains RequiresMutation check(s) without config.runMutationTests: true or tier: "mutation"`,
                    ).toBe(true);
                }
            }
        }

        const it0001 = JSON.parse(readFileSync(resolve(itDir, 'IT-TASKS-0001.json'), 'utf8')) as ItTestMetadata;
        const twConfig = it0001.fields.Configuration.checks[0].config;
        expect(twConfig?.worldManifestOut).toBe('world-manifest.tasks.json');
        expect(twConfig?.worldManifestCommonPath).toBe('world-manifest.common.json');
        expect(twConfig?.worldManifestCorePath).toBe('world-manifest.core-mj.json');
    });

    it('resolves manifest emission from ctx.Config with env var overrides and writes file', () => {
        const dir = makeTempDir();
        const cfgOut = join(dir, 'from-config.json');
        const envOut = join(dir, 'from-env.json');
        const commonPath = join(dir, 'world-manifest.common.json');

        writeFileSync(
            commonPath,
            JSON.stringify({
                schemaVersion: 1,
                layer: { appSlug: 'bizapps-common', version: '7.0.0', gitSha: 'bbbb', hasNewCommitsSincePriorEdge: false, dependsOn: ['core-mj'] },
                identities: {},
                records: { people: { alice: { id: '33333333-3333-4333-8333-333333333333' } } },
            }),
            'utf8',
        );

        const state = buildMatchingWorldState();

        // 1. No config, no env -> no emission requested.
        expect(EmitTaskWorldManifestIfRequested(state, undefined, {})).toBeNull();

        // 2. Selector config drives emission and upstream manifest loading without env vars.
        const cfgWritten = EmitTaskWorldManifestIfRequested(
            state,
            {
                worldManifestOut: cfgOut,
                worldManifestCommonPath: commonPath,
                version: '7.1.0',
                gitSha: '1111111111111111111111111111111111111111',
                hasNewCommitsSincePriorEdge: true,
            },
            {},
        );
        expect(cfgWritten).toBe(resolve(cfgOut));
        const cfgManifest = JSON.parse(readFileSync(cfgOut, 'utf8')) as WorldManifest;
        expect(cfgManifest.upstream?.['bizapps-common']?.recordCount).toBe(1);
        expect(cfgManifest.layer.hasNewCommitsSincePriorEdge).toBe(true);

        // 3. Env vars override selector config.
        const resolvedOverride = ResolveTaskWorldManifestRequest(
            { worldManifestOut: cfgOut, version: '7.0.0', hasNewCommitsSincePriorEdge: false },
            { WORLD_MANIFEST_OUT: envOut, TASKS_APP_VERSION: '7.2.0', HAS_NEW_COMMITS_SINCE_PRIOR_EDGE: '1' },
        );
        expect(resolvedOverride?.outputPath).toBe(envOut);
        expect(resolvedOverride?.options.version).toBe('7.2.0');
        expect(resolvedOverride?.options.hasNewCommitsSincePriorEdge).toBe(true);
    });
});
