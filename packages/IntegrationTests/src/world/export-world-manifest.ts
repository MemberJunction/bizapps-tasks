/**
 * Canonical `world-manifest.tasks.json` emitter and strict validator for Release Fortress Layer 2
 * (`bizapps-tasks`).
 *
 * Produces a deterministic, byte-stable manifest conforming to the MemberJunction `WorldManifest`
 * contract (`schemaVersion: 1`) so downstream regression tests (`REG-TASKS-*`) and Layer 3 apps
 * can reference persisted `task-world` records via `{{world.bizapps-tasks.records.*}}`.
 *
 * Zero runtime randomness: every canonical ID comes from `canonical-ids.ts` (or shipped metadata)
 * and validation fails closed on missing, non-RFC-4122, nil, duplicate, or mismatched natural-key IDs.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import {
    COMPANY_ENTITY,
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_NOTE_ENTITY,
    ORGANIZATION_ENTITY,
    PERSON_ENTITY,
    EMPLOYEE_ENTITY,
    TASK_ASSIGNMENT_ENTITY,
    TASK_CATEGORY_ENTITY,
    TASK_DECISION_OUTCOME_ENTITY,
    TASK_ENTITY,
    TASK_ROLE_ENTITY,
    TASK_TEMPLATE_ENTITY,
    TASK_TEMPLATE_ITEM_ENTITY,
    TASK_TYPE_ENTITY,
    TASK_TYPE_STATUS_ENTITY,
    WORK_REPORT_ENTITY,
    WORK_REPORT_ITEM_ENTITY,
} from '../entity-names.js';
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
    CANONICAL_TASK_PARENT_NAMES,
    CANONICAL_TASK_TEMPLATE_IDS,
    CANONICAL_TASK_TEMPLATE_ITEM_IDS,
    CANONICAL_TASK_TYPE_STATUS_IDS,
    CANONICAL_WORK_REPORT_IDS,
    CANONICAL_WORK_REPORT_ITEM_IDS,
    SHIPPED_DECISION_OUTCOME_IDS,
    SHIPPED_TASK_ROLE_IDS,
    SHIPPED_TASK_TYPE_IDS,
} from './canonical-ids.js';
import type { WorldState } from './world.js';

export const WORLD_MANIFEST_SCHEMA_VERSION = 1 as const;
export const TASKS_APP_SLUG = 'bizapps-tasks' as const;
export const TASKS_APP_DEPENDS_ON = ['core-mj', 'bizapps-common'] as const;
export const NIL_UUID = '00000000-0000-0000-0000-000000000000';
export const RFC4122_UUID_RE =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export interface WorldManifestLayer {
    appSlug: string;
    version: string;
    gitSha: string;
    hasNewCommitsSincePriorEdge: boolean;
    dependsOn: string[];
}

export interface WorldManifestIdentity {
    id: string;
    naturalKey: string;
    email: string;
    firstName: string;
    lastName: string;
    role: string;
}

export interface WorldManifestRecord {
    id: string;
    entityName: string;
    naturalKey: string;
    name: string;
    code?: string;
    parentId?: string;
}

export interface WorldManifestSecurityExpectation {
    id: string;
    roleName: string;
    rlsFilterIds: string[];
    description: string;
    expectedBehavior: 'allow' | 'deny' | 'masked';
}

export interface WorldManifestUiCoverageEntry {
    route: string;
    surface: string;
    testIds: string[];
    playwrightBridge?: string;
    worldRecordKeys: string[];
}

export interface WorldManifestUpstreamSummary {
    appSlug: string;
    version: string;
    gitSha: string;
    recordCount: number;
    identityCount: number;
}

export interface WorldManifest {
    schemaVersion: 1;
    layer: WorldManifestLayer;
    upstream?: Record<string, WorldManifestUpstreamSummary>;
    identities: Record<string, WorldManifestIdentity>;
    records: Record<string, Record<string, WorldManifestRecord>>;
    securityExpectations: WorldManifestSecurityExpectation[];
    uiCoverageMap: WorldManifestUiCoverageEntry[];
}

export interface BuildTasksWorldManifestOptions {
    version: string;
    gitSha: string;
    hasNewCommitsSincePriorEdge: boolean;
    coreManifestPath?: string;
    commonManifestPath?: string;
}

type JsonPrimitive = string | number | boolean | null;
type JsonValue = JsonPrimitive | JsonObject | JsonArray;
interface JsonObject {
    [key: string]: JsonValue;
}
type JsonArray = JsonValue[];

const CANONICAL_PEOPLE_META: Readonly<Record<string, { firstName: string; lastName: string; role: string }>> = {
    'sarah.connor@task-world.test': { firstName: 'Sarah', lastName: 'Connor', role: 'Principal Engineer' },
    'alex.chen@task-world.test': { firstName: 'Alex', lastName: 'Chen', role: 'VP Engineering' },
    'marcus.vance@task-world.test': { firstName: 'Marcus', lastName: 'Vance', role: 'Backend Engineer' },
    'elena.rostova@task-world.test': { firstName: 'Elena', lastName: 'Rostova', role: 'Security Lead' },
    'david.miller@task-world.test': { firstName: 'David', lastName: 'Miller', role: 'Executive Sponsor' },
    'robert.hayes@task-world.test': { firstName: 'Robert', lastName: 'Hayes', role: 'Chief Architect' },
    'maya.lin@task-world.test': { firstName: 'Maya', lastName: 'Lin', role: 'Creative Director' },
    'claire.bennett@task-world.test': { firstName: 'Claire', lastName: 'Bennett', role: 'Program Manager' },
};

const WORK_REPORT_ITEM_NAMES: Readonly<Record<string, string>> = {
    '1': 'Completed — GraphQL API Resolvers',
    '2': 'Blockers — Security Review',
    '3': 'Next — Production CI/CD Deploy',
};

const DEFAULT_SECURITY_EXPECTATIONS: WorldManifestSecurityExpectation[] = [
    {
        id: 'sec-tasks-assignee-own-assignments',
        roleName: 'Tasks Assignee',
        rlsFilterIds: [
            '488B3401-E108-488A-A01C-8D1159CA2903',
            'CF4687B9-7C52-464F-99DB-0B681AF7BE8B',
            'A2A81DC8-8D52-499A-AD24-F666E2464F30',
        ],
        description: 'Tasks Assignee reads assigned tasks and only their own assignment rows.',
        expectedBehavior: 'allow',
    },
    {
        id: 'sec-tasks-assignee-hidden-peer-denied',
        roleName: 'Tasks Assignee',
        rlsFilterIds: [
            'CF4687B9-7C52-464F-99DB-0B681AF7BE8B',
            '3C9324D0-0990-40D6-9CE7-DF37AF44C9C2',
        ],
        description: 'Tasks Assignee cannot read another assignee row or a hidden co-assignee comment.',
        expectedBehavior: 'deny',
    },
    {
        id: 'sec-tasks-org-viewer-hidden-masked',
        roleName: 'Tasks Organization Viewer',
        rlsFilterIds: [
            'C7012239-1AF6-4BA2-8508-F15439E516F6',
            '732E7EC5-FC17-4CB8-8F15-460F7036256E',
            '3FB5BF3E-9F7F-4912-9BCE-F843A80B839F',
        ],
        description: 'Tasks Organization Viewer reads org tasks and receives masked label via BizAppsTasks.GetTaskAssignees.',
        expectedBehavior: 'masked',
    },
    {
        id: 'sec-tasks-org-manager-cross-org-denied',
        roleName: 'Tasks Organization Manager',
        rlsFilterIds: [
            'C7012239-1AF6-4BA2-8508-F15439E516F6',
            'EB41F4AD-4579-481C-957A-0DDC4A58ABC0',
        ],
        description: 'Tasks Organization Manager cannot create or modify tasks belonging to another organization.',
        expectedBehavior: 'deny',
    },
    {
        id: 'sec-tasks-private-task-isolation',
        roleName: 'UI',
        rlsFilterIds: ['347559EF-198B-4733-AF89-E912A766E808'],
        description: 'Private visibility tasks remain isolated from non-owners under Tasks: Visible Tasks RLS filter.',
        expectedBehavior: 'deny',
    },
    {
        id: 'sec-tasks-work-report-draft-isolation',
        roleName: 'UI',
        rlsFilterIds: [
            'DC505938-81AC-4EFF-A6FF-99BFB5B11018',
            'E2D9FE26-3490-48C5-A60B-42F1B2973B19',
            'E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E',
        ],
        description: 'Work Reports remain scoped to author or supervisor chain; draft items are author-only.',
        expectedBehavior: 'deny',
    },
];

const DEFAULT_UI_COVERAGE_MAP: WorldManifestUiCoverageEntry[] = [
    {
        route: '/app/Tasks/All%20Work',
        surface: 'TasksSectionResource / TasksDashboardPageComponent / TaskList / TaskKanban',
        testIds: ['REG-TASKS-0001'],
        playwrightBridge: 'packages/Angular/playwright/verify-s2-approval-inbox-and-gantt.mjs',
        worldRecordKeys: [
            'tasks.website-redesign-portal-launch',
            'tasks.corporate-hq-campus-construction-relocation',
            'tasks.50-year-company-heritage-documentary-film',
        ],
    },
    {
        route: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/:id',
        surface: 'TaskDetailPanel / TaskGantt / Hierarchy / Dependencies / Assignments',
        testIds: ['REG-TASKS-0002'],
        playwrightBridge: 'packages/Angular/playwright/verify-task-risk-assessment-form.mjs',
        worldRecordKeys: [
            'tasks.website-redesign-portal-launch',
            'tasks.graphql-api-resolvers',
            'tasks.security-review',
            'tasks.acme-q4-enterprise-renewal-review',
        ],
    },
    {
        route: '/app/Tasks/Approvals',
        surface: 'ApprovalsSectionResource / ApprovalsPageComponent / ApprovalInbox',
        testIds: ['IT-TASKS-0003', 'REG-TASKS-0002'],
        playwrightBridge: 'packages/Angular/playwright/verify-s2-approval-inbox-and-gantt.mjs',
        worldRecordKeys: [
            'tasks.security-review',
            'tasks.municipal-zoning-variance-building-permits',
            'tasks.acme-security-compliance-sign-off',
        ],
    },
];

export function SlugifyKey(input: string): string {
    return input
        .normalize('NFKD')
        .replace(/[.]+/g, '-')
        .replace(/[^\w\s-]/g, '')
        .trim()
        .toLowerCase()
        .replace(/[\s_-]+/g, '-');
}

export function NormalizeUpperUuid(id: string): string {
    return id.trim().toUpperCase();
}

export function AssertValidRfc4122Uuid(id: string, context: string): string {
    if (typeof id !== 'string' || id.trim().length === 0) {
        throw new Error(`Invalid UUID for ${context}: value is missing or empty`);
    }
    const normalized = NormalizeUpperUuid(id);
    if (normalized === NIL_UUID) {
        throw new Error(`Invalid UUID for ${context}: nil UUID (${NIL_UUID}) is forbidden`);
    }
    if (!RFC4122_UUID_RE.test(normalized)) {
        throw new Error(`Invalid UUID for ${context}: '${id}' is not a valid RFC-4122 UUID`);
    }
    return normalized;
}

function buildRecordBucket(
    entityName: string,
    source: Readonly<Record<string, string>>,
    options?: {
        includeCode?: boolean;
        parentLookup?: Readonly<Record<string, string>>;
        nameLookup?: Readonly<Record<string, string>>;
    },
): Record<string, WorldManifestRecord> {
    const bucket: Record<string, WorldManifestRecord> = {};
    const keys = Object.keys(source).sort((a, b) => a.localeCompare(b));
    for (const naturalKey of keys) {
        const slug = SlugifyKey(naturalKey);
        if (Object.prototype.hasOwnProperty.call(bucket, slug)) {
            throw new Error(`Duplicate slug '${slug}' in entity '${entityName}' for natural key '${naturalKey}'`);
        }
        const id = AssertValidRfc4122Uuid(source[naturalKey], `${entityName}[${naturalKey}]`);
        const entry: WorldManifestRecord = {
            id,
            entityName,
            naturalKey,
            name: options?.nameLookup?.[naturalKey] ?? naturalKey,
        };
        if (options?.includeCode) {
            entry.code = naturalKey;
        }
        const parentName = options?.parentLookup?.[naturalKey];
        if (parentName && source[parentName]) {
            entry.parentId = AssertValidRfc4122Uuid(source[parentName], `${entityName}.parent[${naturalKey}]`);
        }
        bucket[slug] = entry;
    }
    return bucket;
}

function buildIdentities(): Record<string, WorldManifestIdentity> {
    const identities: Record<string, WorldManifestIdentity> = {};
    const emails = Object.keys(CANONICAL_PERSON_IDS).sort((a, b) => a.localeCompare(b));
    for (const email of emails) {
        const localPart = email.split('@')[0];
        const key = SlugifyKey(localPart);
        const meta = CANONICAL_PEOPLE_META[email];
        identities[key] = {
            id: AssertValidRfc4122Uuid(CANONICAL_PERSON_IDS[email], `identity[${email}]`),
            naturalKey: email,
            email,
            firstName: meta.firstName,
            lastName: meta.lastName,
            role: meta.role,
        };
    }
    return identities;
}

function validateUpstreamShape(raw: JsonObject, sourcePath: string, expectedAppSlug?: string): WorldManifestUpstreamSummary {
    if (raw['schemaVersion'] !== WORLD_MANIFEST_SCHEMA_VERSION) {
        throw new Error(`Upstream manifest '${sourcePath}' has unsupported schemaVersion: ${String(raw['schemaVersion'])}`);
    }
    const layer = raw['layer'];
    if (!layer || typeof layer !== 'object' || Array.isArray(layer)) {
        throw new Error(`Upstream manifest '${sourcePath}' is missing valid 'layer' object`);
    }
    const appSlug = typeof layer['appSlug'] === 'string' ? layer['appSlug'] : '';
    const version = typeof layer['version'] === 'string' ? layer['version'] : '';
    const gitSha = typeof layer['gitSha'] === 'string' ? layer['gitSha'] : '';
    if (!appSlug || !version || !gitSha) {
        throw new Error(`Upstream manifest '${sourcePath}' is missing required layer fields (appSlug, version, gitSha)`);
    }
    if (expectedAppSlug && appSlug !== expectedAppSlug) {
        throw new Error(`Upstream manifest '${sourcePath}' has appSlug '${appSlug}', expected '${expectedAppSlug}'`);
    }

    const identitiesObj = raw['identities'];
    let identityCount = 0;
    if (identitiesObj && typeof identitiesObj === 'object' && !Array.isArray(identitiesObj)) {
        const seenIds = new Set<string>();
        for (const [k, v] of Object.entries(identitiesObj)) {
            if (v && typeof v === 'object' && !Array.isArray(v) && typeof v['id'] === 'string') {
                const norm = AssertValidRfc4122Uuid(v['id'], `${appSlug}.identities.${k}`);
                if (seenIds.has(norm)) {
                    throw new Error(`Duplicate identity UUID '${norm}' in upstream manifest '${sourcePath}'`);
                }
                seenIds.add(norm);
                identityCount += 1;
            }
        }
    }

    const recordsObj = raw['records'];
    let recordCount = 0;
    if (recordsObj && typeof recordsObj === 'object' && !Array.isArray(recordsObj)) {
        for (const [bucketName, bucketVal] of Object.entries(recordsObj)) {
            if (!bucketVal || typeof bucketVal !== 'object' || Array.isArray(bucketVal)) continue;
            const seenInBucket = new Set<string>();
            for (const [recKey, recVal] of Object.entries(bucketVal)) {
                if (recVal && typeof recVal === 'object' && !Array.isArray(recVal) && typeof recVal['id'] === 'string') {
                    const norm = AssertValidRfc4122Uuid(recVal['id'], `${appSlug}.records.${bucketName}.${recKey}`);
                    if (seenInBucket.has(norm)) {
                        throw new Error(
                            `Duplicate record UUID '${norm}' in upstream manifest '${sourcePath}' bucket '${bucketName}'`,
                        );
                    }
                    seenInBucket.add(norm);
                    recordCount += 1;
                }
            }
        }
    }

    return {
        appSlug,
        version,
        gitSha,
        recordCount,
        identityCount,
    };
}

export function LoadUpstreamWorldManifest(
    manifestPath: string,
    expectedAppSlug?: string,
): WorldManifestUpstreamSummary | null {
    const resolved = resolve(manifestPath);
    if (!existsSync(resolved)) {
        return null;
    }
    const parsed = JSON.parse(readFileSync(resolved, 'utf8')) as JsonValue;
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        throw new Error(`Upstream manifest '${resolved}' must be a JSON object`);
    }
    return validateUpstreamShape(parsed, resolved, expectedAppSlug);
}

function collectUpstream(options: BuildTasksWorldManifestOptions): Record<string, WorldManifestUpstreamSummary> | undefined {
    const upstream: Record<string, WorldManifestUpstreamSummary> = {};
    if (options.coreManifestPath) {
        const core = LoadUpstreamWorldManifest(options.coreManifestPath, 'core-mj');
        if (core) upstream[core.appSlug] = core;
    }
    if (options.commonManifestPath) {
        const common = LoadUpstreamWorldManifest(options.commonManifestPath, 'bizapps-common');
        if (common) upstream[common.appSlug] = common;
    }
    return Object.keys(upstream).length > 0 ? upstream : undefined;
}

export function ValidateWorldManifest(manifest: WorldManifest): void {
    if (manifest.schemaVersion !== WORLD_MANIFEST_SCHEMA_VERSION) {
        throw new Error(`Expected schemaVersion ${WORLD_MANIFEST_SCHEMA_VERSION}, got ${String(manifest.schemaVersion)}`);
    }
    if (!manifest.layer.appSlug || !manifest.layer.version || !manifest.layer.gitSha) {
        throw new Error('Manifest layer must specify non-empty appSlug, version, and gitSha');
    }

    const seenIdentityIds = new Set<string>();
    for (const [key, identity] of Object.entries(manifest.identities)) {
        const id = AssertValidRfc4122Uuid(identity.id, `identities.${key}`);
        if (seenIdentityIds.has(id)) {
            throw new Error(`Duplicate identity UUID '${id}' detected at identities.${key}`);
        }
        seenIdentityIds.add(id);

        const expected = CANONICAL_PERSON_IDS[identity.naturalKey];
        if (!expected) {
            throw new Error(`Unknown non-canonical identity naturalKey '${identity.naturalKey}' at identities.${key}`);
        }
        if (NormalizeUpperUuid(expected) !== id) {
            throw new Error(
                `Canonical ID mismatch for identity '${identity.naturalKey}': expected ${NormalizeUpperUuid(expected)}, got ${id}`,
            );
        }
    }

    const expectedByBucket: Readonly<Record<string, Readonly<Record<string, string>>>> = {
        taskTypes: { ...SHIPPED_TASK_TYPE_IDS, ...CANONICAL_CUSTOM_TASK_TYPE_IDS },
        taskTypeStatuses: CANONICAL_TASK_TYPE_STATUS_IDS,
        taskRoles: SHIPPED_TASK_ROLE_IDS,
        taskDecisionOutcomes: SHIPPED_DECISION_OUTCOME_IDS,
        companies: CANONICAL_COMPANY_IDS,
        organizations: CANONICAL_ORGANIZATION_IDS,
        taskCategories: CANONICAL_TASK_CATEGORY_IDS,
        people: CANONICAL_PERSON_IDS,
        employees: CANONICAL_EMPLOYEE_IDS,
        tasks: CANONICAL_TASK_IDS,
        taskAssignments: CANONICAL_TASK_ASSIGNMENT_IDS,
        taskTemplates: CANONICAL_TASK_TEMPLATE_IDS,
        taskTemplateItems: CANONICAL_TASK_TEMPLATE_ITEM_IDS,
        workReports: CANONICAL_WORK_REPORT_IDS,
        workReportItems: CANONICAL_WORK_REPORT_ITEM_IDS,
        meetings: CANONICAL_MEETING_IDS,
        meetingAttendees: CANONICAL_MEETING_ATTENDEE_IDS,
        meetingNotes: CANONICAL_MEETING_NOTE_IDS,
    };

    for (const [bucketName, bucket] of Object.entries(manifest.records)) {
        const seenIds = new Set<string>();
        const expectedMap = expectedByBucket[bucketName];
        for (const [key, rec] of Object.entries(bucket)) {
            const id = AssertValidRfc4122Uuid(rec.id, `records.${bucketName}.${key}`);
            if (seenIds.has(id)) {
                throw new Error(`Duplicate record UUID '${id}' in entity bucket '${bucketName}'`);
            }
            seenIds.add(id);
            if (rec.parentId !== undefined) {
                AssertValidRfc4122Uuid(rec.parentId, `records.${bucketName}.${key}.parentId`);
            }
            if (expectedMap) {
                const expectedId = expectedMap[rec.naturalKey];
                if (!expectedId) {
                    throw new Error(
                        `Non-canonical naturalKey '${rec.naturalKey}' in bucket '${bucketName}' (${key})`,
                    );
                }
                if (NormalizeUpperUuid(expectedId) !== id) {
                    throw new Error(
                        `Canonical ID mismatch for '${bucketName}[${rec.naturalKey}]': expected ${NormalizeUpperUuid(expectedId)}, got ${id}`,
                    );
                }
            }
        }
    }

    for (const sec of manifest.securityExpectations) {
        for (const filterId of sec.rlsFilterIds) {
            AssertValidRfc4122Uuid(filterId, `securityExpectations[${sec.id}].rlsFilterIds`);
        }
    }
}

export function BuildCanonicalTasksWorldManifest(options: BuildTasksWorldManifestOptions): WorldManifest {
    const allTaskTypes: Record<string, string> = {
        ...SHIPPED_TASK_TYPE_IDS,
        ...CANONICAL_CUSTOM_TASK_TYPE_IDS,
    };

    const manifest: WorldManifest = {
        schemaVersion: WORLD_MANIFEST_SCHEMA_VERSION,
        layer: {
            appSlug: TASKS_APP_SLUG,
            version: options.version,
            gitSha: options.gitSha,
            hasNewCommitsSincePriorEdge: options.hasNewCommitsSincePriorEdge,
            dependsOn: [...TASKS_APP_DEPENDS_ON],
        },
        identities: buildIdentities(),
        records: {
            taskTypes: buildRecordBucket(TASK_TYPE_ENTITY, allTaskTypes, { includeCode: true }),
            taskTypeStatuses: buildRecordBucket(TASK_TYPE_STATUS_ENTITY, CANONICAL_TASK_TYPE_STATUS_IDS, { includeCode: true }),
            taskRoles: buildRecordBucket(TASK_ROLE_ENTITY, SHIPPED_TASK_ROLE_IDS),
            taskDecisionOutcomes: buildRecordBucket(TASK_DECISION_OUTCOME_ENTITY, SHIPPED_DECISION_OUTCOME_IDS),
            companies: buildRecordBucket(COMPANY_ENTITY, CANONICAL_COMPANY_IDS),
            organizations: buildRecordBucket(ORGANIZATION_ENTITY, CANONICAL_ORGANIZATION_IDS),
            taskCategories: buildRecordBucket(TASK_CATEGORY_ENTITY, CANONICAL_TASK_CATEGORY_IDS),
            people: buildRecordBucket(PERSON_ENTITY, CANONICAL_PERSON_IDS),
            employees: buildRecordBucket(EMPLOYEE_ENTITY, CANONICAL_EMPLOYEE_IDS),
            tasks: buildRecordBucket(TASK_ENTITY, CANONICAL_TASK_IDS, { parentLookup: CANONICAL_TASK_PARENT_NAMES }),
            taskAssignments: buildRecordBucket(TASK_ASSIGNMENT_ENTITY, CANONICAL_TASK_ASSIGNMENT_IDS),
            taskTemplates: buildRecordBucket(TASK_TEMPLATE_ENTITY, CANONICAL_TASK_TEMPLATE_IDS),
            taskTemplateItems: buildRecordBucket(TASK_TEMPLATE_ITEM_ENTITY, CANONICAL_TASK_TEMPLATE_ITEM_IDS),
            workReports: buildRecordBucket(WORK_REPORT_ENTITY, CANONICAL_WORK_REPORT_IDS),
            workReportItems: buildRecordBucket(WORK_REPORT_ITEM_ENTITY, CANONICAL_WORK_REPORT_ITEM_IDS, {
                nameLookup: WORK_REPORT_ITEM_NAMES,
            }),
            meetings: buildRecordBucket(MEETING_ENTITY, CANONICAL_MEETING_IDS),
            meetingAttendees: buildRecordBucket(MEETING_ATTENDEE_ENTITY, CANONICAL_MEETING_ATTENDEE_IDS),
            meetingNotes: buildRecordBucket(MEETING_NOTE_ENTITY, CANONICAL_MEETING_NOTE_IDS),
        },
        securityExpectations: DEFAULT_SECURITY_EXPECTATIONS.map((entry) => ({
            ...entry,
            rlsFilterIds: [...entry.rlsFilterIds],
        })),
        uiCoverageMap: DEFAULT_UI_COVERAGE_MAP.map((entry) => ({
            ...entry,
            testIds: [...entry.testIds],
            worldRecordKeys: [...entry.worldRecordKeys],
        })),
    };

    const upstream = collectUpstream(options);
    if (upstream) {
        manifest.upstream = upstream;
    }

    ValidateWorldManifest(manifest);
    return manifest;
}

function assertLiveIdMatchesCanonical(
    actualId: string | undefined,
    expectedMap: Readonly<Record<string, string>>,
    naturalKey: string,
    label: string,
): void {
    const expected = expectedMap[naturalKey];
    if (!expected) {
        throw new Error(`Missing canonical UUID mapping for ${label} '${naturalKey}'`);
    }
    const validActual = AssertValidRfc4122Uuid(actualId ?? '', `${label}[${naturalKey}]`);
    if (NormalizeUpperUuid(expected) !== validActual) {
        throw new Error(
            `Live ${label} '${naturalKey}' ID mismatch: expected canonical ${NormalizeUpperUuid(expected)}, got ${validActual}`,
        );
    }
}

export function BuildTasksWorldManifestFromWorldState(
    world: WorldState,
    options: BuildTasksWorldManifestOptions,
): WorldManifest {
    for (const key of Object.keys(CANONICAL_CUSTOM_TASK_TYPE_IDS)) {
        assertLiveIdMatchesCanonical(world.TaskTypes[key]?.ID, CANONICAL_CUSTOM_TASK_TYPE_IDS, key, 'TaskType');
    }
    for (const key of Object.keys(CANONICAL_TASK_TYPE_STATUS_IDS)) {
        assertLiveIdMatchesCanonical(world.TaskTypeStatuses[key]?.ID, CANONICAL_TASK_TYPE_STATUS_IDS, key, 'TaskTypeStatus');
    }
    for (const key of Object.keys(SHIPPED_TASK_ROLE_IDS)) {
        assertLiveIdMatchesCanonical(world.Roles[key]?.ID, SHIPPED_TASK_ROLE_IDS, key, 'TaskRole');
    }
    for (const key of Object.keys(SHIPPED_DECISION_OUTCOME_IDS)) {
        assertLiveIdMatchesCanonical(world.DecisionOutcomes[key]?.ID, SHIPPED_DECISION_OUTCOME_IDS, key, 'DecisionOutcome');
    }
    for (const key of Object.keys(CANONICAL_ORGANIZATION_IDS)) {
        assertLiveIdMatchesCanonical(world.Organizations[key]?.ID, CANONICAL_ORGANIZATION_IDS, key, 'Organization');
    }
    for (const key of Object.keys(CANONICAL_TASK_CATEGORY_IDS)) {
        assertLiveIdMatchesCanonical(world.Categories[key]?.ID, CANONICAL_TASK_CATEGORY_IDS, key, 'TaskCategory');
    }
    for (const key of Object.keys(CANONICAL_PERSON_IDS)) {
        assertLiveIdMatchesCanonical(world.People[key]?.ID, CANONICAL_PERSON_IDS, key, 'Person');
    }
    for (const key of Object.keys(CANONICAL_TASK_IDS)) {
        assertLiveIdMatchesCanonical(world.SeedTaskIDs[key], CANONICAL_TASK_IDS, key, 'Task');
    }
    assertLiveIdMatchesCanonical(
        world.CloseTemplateID,
        CANONICAL_TASK_TEMPLATE_IDS,
        'Monthly Financial Close',
        'TaskTemplate',
    );
    assertLiveIdMatchesCanonical(
        world.WorkReportID,
        CANONICAL_WORK_REPORT_IDS,
        'Weekly Work Report — Platform & Client Delivery',
        'WorkReport',
    );
    assertLiveIdMatchesCanonical(
        world.TranscriptMeetingID,
        CANONICAL_MEETING_IDS,
        'Q4 Executive Alignment Sync',
        'Meeting',
    );

    return BuildCanonicalTasksWorldManifest(options);
}

function sortJsonValue(value: JsonValue): JsonValue {
    if (Array.isArray(value)) {
        return value.map((item) => sortJsonValue(item));
    }
    if (value && typeof value === 'object') {
        const sorted: JsonObject = {};
        for (const key of Object.keys(value).sort((a, b) => a.localeCompare(b))) {
            const inner = value[key];
            if (inner !== undefined) {
                sorted[key] = sortJsonValue(inner);
            }
        }
        return sorted;
    }
    return value;
}

export function SerializeWorldManifest(manifest: WorldManifest): string {
    ValidateWorldManifest(manifest);
    const plain = JSON.parse(JSON.stringify(manifest)) as JsonValue;
    return `${JSON.stringify(sortJsonValue(plain), null, 2)}\n`;
}

export function WriteWorldManifestFile(outputPath: string, manifest: WorldManifest): string {
    const resolved = resolve(outputPath);
    mkdirSync(dirname(resolved), { recursive: true });
    const serialized = SerializeWorldManifest(manifest);
    writeFileSync(resolved, serialized, 'utf8');
    return resolved;
}
