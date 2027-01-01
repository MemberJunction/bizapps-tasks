/**
 * Canonical `world-manifest.tasks.json` emitter, upstream DAG composer, and strict validator
 * for Release Fortress Layer 2 (`mj-bizapps-tasks`).
 *
 * Conforms strictly to the MemberJunction `WorldManifest` v1 contract
 * (`@memberjunction/testing-engine`):
 *   - PascalCase top-level fields: `SchemaVersion`, `Layer`, `Layers`, `Identities`, `Records`,
 *     `SecurityExpectations`, `UiCoverageMap`, `GeneratedAt`.
 *   - `Identities` contains real `MJ: Users` records only; `MJ_BizApps_Common: People` live in `Records`.
 *   - `Records` is a flat map keyed by `<appSlug>.<bucket>.<slug>` so `ResolveWorldVariables`
 *     resolves `{{world.records.mj-bizapps-tasks.tasks.<slug>}}` to `Id` and
 *     `{{world.records.mj-bizapps-tasks.tasks.<slug>.KeyFields.Name}}` to `Name`.
 *   - Zero runtime randomness: every canonical ID comes from `canonical-ids.ts` (or shipped metadata)
 *     and validation fails closed on missing, non-RFC-4122, nil, duplicate, or mismatched IDs.
 *   - Every layer `GitSha` must be a strict 40-character hexadecimal SHA (`/^[0-9a-fA-F]{40}$/`).
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { IsValidUUID } from '@memberjunction/global';
import {
    COMPANY_ENTITY,
    EMPLOYEE_ENTITY,
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_NOTE_ENTITY,
    ORGANIZATION_ENTITY,
    PERSON_ENTITY,
    TASK_ASSIGNMENT_ENTITY,
    TASK_CATEGORY_ENTITY,
    TASK_COMMENT_ENTITY,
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
export const TASKS_APP_SLUG = 'mj-bizapps-tasks' as const;
export const COMMON_APP_SLUG = 'mj-bizapps-common' as const;
export const TASKS_APP_DEPENDS_ON = ['core-mj', COMMON_APP_SLUG] as const;
export const TASKS_SEED_TEST_ID = 'IT-TASKS-0001' as const;
export const NIL_UUID = '00000000-0000-0000-0000-000000000000';
export const GIT_SHA_RE = /^[0-9a-fA-F]{40}$/;
export const RFC4122_UUID_RE =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export type WorldManifestSecurityOperation = 'read' | 'create' | 'update' | 'delete' | 'execute';

export interface WorldManifestLayer {
    AppSlug: string;
    Version: string;
    GitSha: string;
    HasNewCommitsSincePriorEdge: boolean;
    DependsOn: string[];
}

export interface WorldManifestIdentity {
    UserId: string;
    Email: string;
    AppSlug: string;
    Description?: string;
    RoleNames?: string[];
    TenantKey?: string;
}

export type WorldManifestKeyFieldValue = string | number | boolean | null;

export interface WorldManifestRecord {
    Entity: string;
    Id: string;
    AppSlug: string;
    KeyFields?: Record<string, WorldManifestKeyFieldValue>;
    CreatedByTestId?: string;
    Scratch?: boolean;
}

export interface WorldManifestSecurityExpectation {
    Identity: string;
    Entity: string;
    Field?: string;
    Operation: WorldManifestSecurityOperation;
    Expect: 'allow' | 'deny';
}

export interface WorldManifestUiCoverageEntry {
    AppName: string;
    DashboardOrResource?: string;
    RequiredTestIds: string[];
}

export interface WorldManifest {
    SchemaVersion: 1;
    Layer: WorldManifestLayer;
    Identities: Record<string, WorldManifestIdentity>;
    Records: Record<string, WorldManifestRecord>;
    SecurityExpectations: WorldManifestSecurityExpectation[];
    UiCoverageMap: WorldManifestUiCoverageEntry[];
    Layers?: WorldManifestLayer[];
    GeneratedAt: string;
}

export interface BuildTasksWorldManifestOptions {
    Version: string;
    GitSha: string;
    HasNewCommitsSincePriorEdge: boolean;
    GeneratedAt?: string;
    CoreManifestPath?: string;
    CommonManifestPath?: string;
    CoreManifestRequired?: boolean;
    CommonManifestRequired?: boolean;
    Warn?: (message: string) => void;
}

type JsonPrimitive = string | number | boolean | null;
type JsonValue = JsonPrimitive | JsonObject | JsonArray;
interface JsonObject {
    [key: string]: JsonValue;
}
type JsonArray = JsonValue[];

const VALID_SECURITY_OPERATIONS: ReadonlySet<string> = new Set<WorldManifestSecurityOperation>([
    'read',
    'create',
    'update',
    'delete',
    'execute',
]);

const VALID_SECURITY_EXPECTS: ReadonlySet<string> = new Set(['allow', 'deny']);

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

const DEFAULT_SECURITY_EXPECTATIONS: readonly WorldManifestSecurityExpectation[] = [
    { Identity: 'noGrant', Entity: TASK_ENTITY, Operation: 'read', Expect: 'deny' },
    { Identity: 'noGrant', Entity: TASK_ENTITY, Operation: 'create', Expect: 'deny' },
    { Identity: 'noGrant', Entity: TASK_ASSIGNMENT_ENTITY, Operation: 'read', Expect: 'deny' },
    { Identity: 'noGrant', Entity: WORK_REPORT_ENTITY, Operation: 'read', Expect: 'deny' },
    { Identity: 'viewer', Entity: TASK_ENTITY, Operation: 'read', Expect: 'allow' },
    { Identity: 'viewer', Entity: TASK_ENTITY, Operation: 'create', Expect: 'deny' },
    { Identity: 'viewer', Entity: TASK_ASSIGNMENT_ENTITY, Operation: 'read', Expect: 'allow' },
    { Identity: 'viewer', Entity: TASK_COMMENT_ENTITY, Operation: 'create', Expect: 'deny' },
    { Identity: 'rlsTenantB', Entity: TASK_ENTITY, Operation: 'update', Expect: 'deny' },
    { Identity: 'rlsTenantB', Entity: WORK_REPORT_ENTITY, Operation: 'read', Expect: 'deny' },
];

const CANONICAL_TASK_TYPE_NAMES: Readonly<Record<string, string>> = {
    GENERAL: 'General',
    ACTION_ITEM: 'Action Item',
    FOLLOW_UP: 'Follow-up',
    DELIVERABLE: 'Deliverable',
    APPROVAL_REQUEST: 'Approval Request',
    PRIORITY_OBJECTIVE: 'Priority Objective',
    KEY_RESULT: 'Key Result',
    TIMESHEET_APPROVAL: 'Timesheet Approval',
    AGENT_TASK: 'Agent Task',
    CONSTRUCTION_MILESTONE: 'Construction Milestone',
    MEDIA_PRODUCTION: 'Media Production Stage',
};

const CANONICAL_TASK_TYPE_STATUS_META: Readonly<Record<string, { name: string; code: string }>> = {
    'DELIVERABLE.DRAFT': { name: 'Draft', code: 'DRAFT' },
    'DELIVERABLE.IN_REVIEW': { name: 'In Review', code: 'IN_REVIEW' },
    'DELIVERABLE.APPROVED': { name: 'Approved', code: 'APPROVED' },
    'APPROVAL_REQUEST.SUBMITTED': { name: 'Submitted', code: 'SUBMITTED' },
    'APPROVAL_REQUEST.UNDER_REVIEW': { name: 'Under Review', code: 'UNDER_REVIEW' },
    'APPROVAL_REQUEST.APPROVED': { name: 'Approved', code: 'APPROVED' },
    'APPROVAL_REQUEST.REJECTED': { name: 'Rejected', code: 'REJECTED' },
    'ACTION_ITEM.TODO': { name: 'To Do', code: 'TODO' },
    'ACTION_ITEM.IN_PROGRESS': { name: 'In Progress', code: 'IN_PROGRESS' },
    'ACTION_ITEM.DONE': { name: 'Done', code: 'DONE' },
    'GENERAL.OPEN': { name: 'Open', code: 'OPEN' },
    'GENERAL.IN_PROGRESS': { name: 'In Progress', code: 'IN_PROGRESS' },
    'GENERAL.BLOCKED': { name: 'Blocked', code: 'BLOCKED' },
    'GENERAL.COMPLETED': { name: 'Completed', code: 'COMPLETED' },
    'GENERAL.CANCELLED': { name: 'Cancelled', code: 'CANCELLED' },
    'CONSTRUCTION_MILESTONE.PLANNING': { name: 'Planning & Engineering', code: 'PLANNING' },
    'CONSTRUCTION_MILESTONE.PERMITTING': { name: 'Permit Filed', code: 'PERMITTING' },
    'CONSTRUCTION_MILESTONE.UNDER_CONSTRUCTION': { name: 'Active Construction', code: 'UNDER_CONSTRUCTION' },
    'CONSTRUCTION_MILESTONE.INSPECTION_PENDING': { name: 'Inspection Pending', code: 'INSPECTION_PENDING' },
    'CONSTRUCTION_MILESTONE.INSPECTION_PASSED': { name: 'Inspection Passed', code: 'INSPECTION_PASSED' },
    'CONSTRUCTION_MILESTONE.FAILED_INSPECTION': { name: 'Inspection Failed', code: 'FAILED_INSPECTION' },
    'MEDIA_PRODUCTION.PRE_PRODUCTION': { name: 'Pre-Production & Scripting', code: 'PRE_PRODUCTION' },
    'MEDIA_PRODUCTION.PRINCIPAL_PHOTOGRAPHY': { name: 'Principal Photography', code: 'PRINCIPAL_PHOTOGRAPHY' },
    'MEDIA_PRODUCTION.ROUGH_CUT': { name: 'Rough Cut Assembly', code: 'ROUGH_CUT' },
    'MEDIA_PRODUCTION.COLOR_AND_SOUND': { name: 'Color & Sound Mastering', code: 'COLOR_AND_SOUND' },
    'MEDIA_PRODUCTION.RELEASED': { name: 'Released & Broadcast', code: 'RELEASED' },
};

const DEFAULT_UI_COVERAGE_MAP: readonly WorldManifestUiCoverageEntry[] = [
    {
        AppName: 'Tasks',
        DashboardOrResource: 'TasksSectionResource',
        RequiredTestIds: ['REG-TASKS-0001'],
    },
    {
        AppName: 'Tasks',
        DashboardOrResource: 'MyTasksSectionResource',
        RequiredTestIds: ['REG-TASKS-0003'],
    },
    {
        AppName: 'Tasks',
        DashboardOrResource: 'ApprovalsSectionResource',
        RequiredTestIds: ['REG-TASKS-0003'],
    },
    {
        AppName: 'Tasks',
        DashboardOrResource: 'TemplatesSectionResource',
        RequiredTestIds: ['REG-TASKS-0003'],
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

export function AssertValidGitSha(gitSha: string, context: string): string {
    if (typeof gitSha !== 'string' || !GIT_SHA_RE.test(gitSha)) {
        throw new Error(`${context} must be a 40-character hexadecimal Git SHA, got '${String(gitSha)}'`);
    }
    return gitSha;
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

export function AssertValidUpstreamUuid(id: string, context: string): string {
    if (typeof id !== 'string' || id.trim().length === 0) {
        throw new Error(`Invalid UUID for ${context}: value is missing or empty`);
    }
    const normalized = NormalizeUpperUuid(id);
    if (normalized === NIL_UUID) {
        throw new Error(`Invalid UUID for ${context}: nil UUID (${NIL_UUID}) is forbidden`);
    }
    if (!IsValidUUID(normalized)) {
        throw new Error(`Invalid UUID for ${context}: '${id}' is not a valid 8-4-4-4-12 hex UUID`);
    }
    return normalized;
}

function assertValidUpstreamRecordId(id: string, context: string): string {
    if (typeof id !== 'string' || id.trim().length === 0) {
        throw new Error(`Invalid record ID for ${context}: value is missing or empty`);
    }
    const trimmed = id.trim();
    if (trimmed.toUpperCase() === NIL_UUID) {
        throw new Error(`Invalid UUID for ${context}: nil UUID (${NIL_UUID}) is forbidden`);
    }
    return IsValidUUID(trimmed) ? trimmed.toUpperCase() : trimmed;
}

function normalizeRecordIdForComparison(id: string): string {
    const trimmed = id.trim();
    return IsValidUUID(trimmed) ? trimmed.toUpperCase() : trimmed;
}

function isJsonObject(value: JsonValue | undefined): value is JsonObject {
    return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function isNonEmptyString(value: JsonValue | undefined): value is string {
    return typeof value === 'string' && value.trim().length > 0;
}

function addRecordBucket(
    target: Record<string, WorldManifestRecord>,
    bucketName: string,
    entityName: string,
    source: Readonly<Record<string, string>>,
    options?: {
        includeCode?: boolean;
        parentLookup?: Readonly<Record<string, string>>;
        nameLookup?: Readonly<Record<string, string>>;
        slugOverride?: (naturalKey: string) => string;
        extraKeyFields?: (naturalKey: string) => Record<string, WorldManifestKeyFieldValue>;
    },
): void {
    const keys = Object.keys(source).sort((a, b) => a.localeCompare(b));
    const seenSlugs = new Set<string>();
    for (const naturalKey of keys) {
        const slug = options?.slugOverride ? options.slugOverride(naturalKey) : SlugifyKey(naturalKey);
        if (seenSlugs.has(slug)) {
            throw new Error(`Duplicate slug '${slug}' in entity '${entityName}' for natural key '${naturalKey}'`);
        }
        seenSlugs.add(slug);

        const flatKey = `${TASKS_APP_SLUG}.${bucketName}.${slug}`;
        const id = AssertValidRfc4122Uuid(source[naturalKey], `${entityName}[${naturalKey}]`);
        const keyFields: Record<string, WorldManifestKeyFieldValue> = {
            Name: options?.nameLookup?.[naturalKey] ?? naturalKey,
            NaturalKey: naturalKey,
        };
        if (options?.includeCode) {
            keyFields.Code = naturalKey;
        }
        const parentName = options?.parentLookup?.[naturalKey];
        if (parentName && source[parentName]) {
            keyFields.ParentId = AssertValidRfc4122Uuid(source[parentName], `${entityName}.parent[${naturalKey}]`);
        }
        if (options?.extraKeyFields) {
            Object.assign(keyFields, options.extraKeyFields(naturalKey));
        }

        target[flatKey] = {
            Entity: entityName,
            Id: id,
            AppSlug: TASKS_APP_SLUG,
            KeyFields: keyFields,
            CreatedByTestId: TASKS_SEED_TEST_ID,
            Scratch: false,
        };
    }
}

function buildOwnRecords(): Record<string, WorldManifestRecord> {
    const records: Record<string, WorldManifestRecord> = {};
    const allTaskTypes: Record<string, string> = {
        ...SHIPPED_TASK_TYPE_IDS,
        ...CANONICAL_CUSTOM_TASK_TYPE_IDS,
    };

    addRecordBucket(records, 'taskTypes', TASK_TYPE_ENTITY, allTaskTypes, {
        includeCode: true,
        nameLookup: CANONICAL_TASK_TYPE_NAMES,
    });
    addRecordBucket(records, 'taskTypeStatuses', TASK_TYPE_STATUS_ENTITY, CANONICAL_TASK_TYPE_STATUS_IDS, {
        nameLookup: Object.fromEntries(
            Object.entries(CANONICAL_TASK_TYPE_STATUS_META).map(([key, meta]) => [key, meta.name]),
        ),
        extraKeyFields: (key) => ({
            Code: CANONICAL_TASK_TYPE_STATUS_META[key]?.code ?? key,
        }),
    });
    addRecordBucket(records, 'taskRoles', TASK_ROLE_ENTITY, SHIPPED_TASK_ROLE_IDS);
    addRecordBucket(records, 'taskDecisionOutcomes', TASK_DECISION_OUTCOME_ENTITY, SHIPPED_DECISION_OUTCOME_IDS);
    addRecordBucket(records, 'companies', COMPANY_ENTITY, CANONICAL_COMPANY_IDS);
    addRecordBucket(records, 'organizations', ORGANIZATION_ENTITY, CANONICAL_ORGANIZATION_IDS);
    addRecordBucket(records, 'taskCategories', TASK_CATEGORY_ENTITY, CANONICAL_TASK_CATEGORY_IDS);
    addRecordBucket(records, 'people', PERSON_ENTITY, CANONICAL_PERSON_IDS, {
        slugOverride: (email) => SlugifyKey(email.split('@')[0]),
        nameLookup: Object.fromEntries(
            Object.entries(CANONICAL_PEOPLE_META).map(([email, meta]) => [email, `${meta.firstName} ${meta.lastName}`]),
        ),
        extraKeyFields: (email) => {
            const meta = CANONICAL_PEOPLE_META[email];
            return {
                Email: email,
                FirstName: meta?.firstName ?? '',
                LastName: meta?.lastName ?? '',
                Role: meta?.role ?? '',
            };
        },
    });
    addRecordBucket(records, 'employees', EMPLOYEE_ENTITY, CANONICAL_EMPLOYEE_IDS, {
        nameLookup: Object.fromEntries(
            Object.entries(CANONICAL_PEOPLE_META).map(([email, meta]) => [email, `${meta.firstName} ${meta.lastName}`]),
        ),
        extraKeyFields: (email) => ({ Email: email }),
    });
    addRecordBucket(records, 'tasks', TASK_ENTITY, CANONICAL_TASK_IDS, {
        parentLookup: CANONICAL_TASK_PARENT_NAMES,
    });
    addRecordBucket(records, 'taskAssignments', TASK_ASSIGNMENT_ENTITY, CANONICAL_TASK_ASSIGNMENT_IDS);
    addRecordBucket(records, 'taskTemplates', TASK_TEMPLATE_ENTITY, CANONICAL_TASK_TEMPLATE_IDS);
    addRecordBucket(records, 'taskTemplateItems', TASK_TEMPLATE_ITEM_ENTITY, CANONICAL_TASK_TEMPLATE_ITEM_IDS);
    addRecordBucket(records, 'workReports', WORK_REPORT_ENTITY, CANONICAL_WORK_REPORT_IDS);
    addRecordBucket(records, 'workReportItems', WORK_REPORT_ITEM_ENTITY, CANONICAL_WORK_REPORT_ITEM_IDS, {
        nameLookup: WORK_REPORT_ITEM_NAMES,
        extraKeyFields: (seq) => ({ Sequence: Number(seq) }),
    });
    addRecordBucket(records, 'meetings', MEETING_ENTITY, CANONICAL_MEETING_IDS);
    addRecordBucket(records, 'meetingAttendees', MEETING_ATTENDEE_ENTITY, CANONICAL_MEETING_ATTENDEE_IDS);
    addRecordBucket(records, 'meetingNotes', MEETING_NOTE_ENTITY, CANONICAL_MEETING_NOTE_IDS);

    return records;
}

function validateLayerObject(layer: JsonValue | undefined, label: string): WorldManifestLayer {
    if (!isJsonObject(layer)) {
        throw new Error(`${label} must be an object`);
    }
    const appSlug = layer['AppSlug'];
    const version = layer['Version'];
    const gitSha = layer['GitSha'];
    const hasNew = layer['HasNewCommitsSincePriorEdge'];
    const dependsOn = layer['DependsOn'];

    if (!isNonEmptyString(appSlug)) {
        throw new Error(`${label}.AppSlug must be a non-empty string`);
    }
    if (!isNonEmptyString(version)) {
        throw new Error(`${label}.Version must be a non-empty string`);
    }
    if (typeof gitSha !== 'string' || !GIT_SHA_RE.test(gitSha)) {
        throw new Error(`${label}.GitSha must be a 40-character hexadecimal Git SHA, got '${String(gitSha)}'`);
    }
    if (typeof hasNew !== 'boolean') {
        throw new Error(`${label}.HasNewCommitsSincePriorEdge must be a boolean`);
    }
    if (!Array.isArray(dependsOn) || !dependsOn.every(isNonEmptyString)) {
        throw new Error(`${label}.DependsOn must be an array of non-empty strings`);
    }
    return {
        AppSlug: appSlug,
        Version: version,
        GitSha: gitSha,
        HasNewCommitsSincePriorEdge: hasNew,
        DependsOn: dependsOn.map((d) => String(d)),
    };
}

function parseManifestJson(raw: JsonValue, sourceLabel: string, expectedAppSlug?: string): WorldManifest {
    if (!isJsonObject(raw)) {
        throw new Error(`Manifest '${sourceLabel}' must be a JSON object`);
    }
    if (raw['SchemaVersion'] !== WORLD_MANIFEST_SCHEMA_VERSION) {
        throw new Error(
            `Manifest '${sourceLabel}' has unsupported SchemaVersion: ${String(raw['SchemaVersion'])} (expected ${WORLD_MANIFEST_SCHEMA_VERSION})`,
        );
    }
    const layer = validateLayerObject(raw['Layer'], `${sourceLabel}.Layer`);
    if (expectedAppSlug && layer.AppSlug !== expectedAppSlug) {
        throw new Error(`Manifest '${sourceLabel}' has AppSlug '${layer.AppSlug}', expected '${expectedAppSlug}'`);
    }
    const generatedAt = raw['GeneratedAt'];
    if (!isNonEmptyString(generatedAt) || Number.isNaN(Date.parse(generatedAt))) {
        throw new Error(`Manifest '${sourceLabel}'.GeneratedAt must be a valid ISO-8601 timestamp string`);
    }

    const rawIdentities = raw['Identities'];
    if (!isJsonObject(rawIdentities)) {
        throw new Error(`Manifest '${sourceLabel}'.Identities must be an object`);
    }
    const identities: Record<string, WorldManifestIdentity> = {};
    const seenOwnIdentityIds = new Set<string>();
    for (const [key, entry] of Object.entries(rawIdentities)) {
        if (!isJsonObject(entry)) {
            throw new Error(`Manifest '${sourceLabel}'.Identities.${key} must be an object`);
        }
        const email = entry['Email'];
        const appSlug = entry['AppSlug'];
        if (!isNonEmptyString(appSlug)) {
            throw new Error(`Manifest '${sourceLabel}'.Identities.${key}.AppSlug must be a non-empty string`);
        }
        const rawUserId = entry['UserId'];
        const isOwn = appSlug === TASKS_APP_SLUG;
        const userId = isOwn
            ? AssertValidRfc4122Uuid(typeof rawUserId === 'string' ? rawUserId : '', `${sourceLabel}.Identities.${key}.UserId`)
            : AssertValidUpstreamUuid(typeof rawUserId === 'string' ? rawUserId : '', `${sourceLabel}.Identities.${key}.UserId`);
        if (isOwn) {
            if (seenOwnIdentityIds.has(userId)) {
                throw new Error(`Duplicate identity UUID '${userId}' in '${sourceLabel}' at Identities.${key}`);
            }
            seenOwnIdentityIds.add(userId);
        }
        if (!isNonEmptyString(email)) {
            throw new Error(`Manifest '${sourceLabel}'.Identities.${key}.Email must be a non-empty string`);
        }
        const parsedIdentity: WorldManifestIdentity = { UserId: userId, Email: email, AppSlug: appSlug };
        if (typeof entry['Description'] === 'string') parsedIdentity.Description = entry['Description'];
        if (typeof entry['TenantKey'] === 'string') parsedIdentity.TenantKey = entry['TenantKey'];
        if (entry['RoleNames'] !== undefined) {
            if (!Array.isArray(entry['RoleNames']) || !entry['RoleNames'].every(isNonEmptyString)) {
                throw new Error(`Manifest '${sourceLabel}'.Identities.${key}.RoleNames must be an array of non-empty strings`);
            }
            parsedIdentity.RoleNames = entry['RoleNames'].map((r) => String(r));
        }
        identities[key] = parsedIdentity;
    }

    const rawRecords = raw['Records'];
    if (!isJsonObject(rawRecords)) {
        throw new Error(`Manifest '${sourceLabel}'.Records must be an object`);
    }
    const records: Record<string, WorldManifestRecord> = {};
    const ownIdsByEntity = new Map<string, Map<string, string>>();
    for (const [key, entry] of Object.entries(rawRecords)) {
        if (!isJsonObject(entry)) {
            throw new Error(`Manifest '${sourceLabel}'.Records.${key} must be an object`);
        }
        const entity = entry['Entity'];
        const rawId = entry['Id'];
        const appSlug = entry['AppSlug'];
        if (!isNonEmptyString(entity)) {
            throw new Error(`Manifest '${sourceLabel}'.Records.${key}.Entity must be a non-empty string`);
        }
        if (!isNonEmptyString(appSlug)) {
            throw new Error(`Manifest '${sourceLabel}'.Records.${key}.AppSlug must be a non-empty string`);
        }
        const isOwn = appSlug === TASKS_APP_SLUG;
        const id = isOwn
            ? AssertValidRfc4122Uuid(typeof rawId === 'string' ? rawId : '', `${sourceLabel}.Records.${key}.Id`)
            : assertValidUpstreamRecordId(typeof rawId === 'string' ? rawId : '', `${sourceLabel}.Records.${key}.Id`);
        if (isOwn) {
            const entityMap = ownIdsByEntity.get(entity) ?? new Map<string, string>();
            const priorKey = entityMap.get(id);
            if (priorKey !== undefined) {
                throw new Error(`Duplicate record UUID '${id}' in '${sourceLabel}' for entity '${entity}' (${priorKey} and ${key})`);
            }
            entityMap.set(id, key);
            ownIdsByEntity.set(entity, entityMap);
        }

        const parsedRecord: WorldManifestRecord = { Entity: entity, Id: id, AppSlug: appSlug };
        const rawKeyFields = entry['KeyFields'];
        if (rawKeyFields !== undefined) {
            if (!isJsonObject(rawKeyFields)) {
                throw new Error(`Manifest '${sourceLabel}'.Records.${key}.KeyFields must be an object`);
            }
            const kf: Record<string, WorldManifestKeyFieldValue> = {};
            for (const [fk, fv] of Object.entries(rawKeyFields)) {
                if (fv === null) {
                    kf[fk] = null;
                } else if (typeof fv === 'string' || typeof fv === 'number' || typeof fv === 'boolean') {
                    kf[fk] = fv;
                } else {
                    throw new Error(`Manifest '${sourceLabel}'.Records.${key}.KeyFields.${fk} must be a primitive or null`);
                }
            }
            parsedRecord.KeyFields = kf;
        }
        if (entry['CreatedByTestId'] !== undefined) {
            if (!isNonEmptyString(entry['CreatedByTestId'])) {
                throw new Error(`Manifest '${sourceLabel}'.Records.${key}.CreatedByTestId must be a non-empty string`);
            }
            parsedRecord.CreatedByTestId = entry['CreatedByTestId'];
        }
        if (entry['Scratch'] !== undefined) {
            if (typeof entry['Scratch'] !== 'boolean') {
                throw new Error(`Manifest '${sourceLabel}'.Records.${key}.Scratch must be a boolean`);
            }
            parsedRecord.Scratch = entry['Scratch'];
        }
        records[key] = parsedRecord;
    }

    const rawSec = raw['SecurityExpectations'];
    if (!Array.isArray(rawSec)) {
        throw new Error(`Manifest '${sourceLabel}'.SecurityExpectations must be an array`);
    }
    const securityExpectations: WorldManifestSecurityExpectation[] = rawSec.map((item, idx) => {
        if (!isJsonObject(item)) {
            throw new Error(`Manifest '${sourceLabel}'.SecurityExpectations[${idx}] must be an object`);
        }
        const identity = item['Identity'];
        const entity = item['Entity'];
        const operation = item['Operation'];
        const expectVal = item['Expect'];
        if (!isNonEmptyString(identity) || !isNonEmptyString(entity)) {
            throw new Error(`Manifest '${sourceLabel}'.SecurityExpectations[${idx}] requires Identity and Entity`);
        }
        if (typeof operation !== 'string' || !VALID_SECURITY_OPERATIONS.has(operation)) {
            throw new Error(`Manifest '${sourceLabel}'.SecurityExpectations[${idx}].Operation is invalid: '${String(operation)}'`);
        }
        if (typeof expectVal !== 'string' || !VALID_SECURITY_EXPECTS.has(expectVal)) {
            throw new Error(`Manifest '${sourceLabel}'.SecurityExpectations[${idx}].Expect must be 'allow' or 'deny'`);
        }
        const entry: WorldManifestSecurityExpectation = {
            Identity: identity,
            Entity: entity,
            Operation: operation as WorldManifestSecurityOperation,
            Expect: expectVal as 'allow' | 'deny',
        };
        if (item['Field'] !== undefined) {
            if (!isNonEmptyString(item['Field'])) {
                throw new Error(`Manifest '${sourceLabel}'.SecurityExpectations[${idx}].Field must be a non-empty string`);
            }
            entry.Field = item['Field'];
        }
        return entry;
    });

    const rawUi = raw['UiCoverageMap'];
    if (!Array.isArray(rawUi)) {
        throw new Error(`Manifest '${sourceLabel}'.UiCoverageMap must be an array`);
    }
    const uiCoverageMap: WorldManifestUiCoverageEntry[] = rawUi.map((item, idx) => {
        if (!isJsonObject(item)) {
            throw new Error(`Manifest '${sourceLabel}'.UiCoverageMap[${idx}] must be an object`);
        }
        const appName = item['AppName'];
        const reqIds = item['RequiredTestIds'];
        if (!isNonEmptyString(appName)) {
            throw new Error(`Manifest '${sourceLabel}'.UiCoverageMap[${idx}].AppName must be a non-empty string`);
        }
        if (!Array.isArray(reqIds) || !reqIds.every(isNonEmptyString)) {
            throw new Error(`Manifest '${sourceLabel}'.UiCoverageMap[${idx}].RequiredTestIds must be a string array`);
        }
        const entry: WorldManifestUiCoverageEntry = {
            AppName: appName,
            RequiredTestIds: reqIds.map((r) => String(r)),
        };
        if (item['DashboardOrResource'] !== undefined) {
            if (!isNonEmptyString(item['DashboardOrResource'])) {
                throw new Error(`Manifest '${sourceLabel}'.UiCoverageMap[${idx}].DashboardOrResource must be a non-empty string`);
            }
            entry.DashboardOrResource = item['DashboardOrResource'];
        }
        return entry;
    });

    let layers: WorldManifestLayer[] | undefined;
    if (raw['Layers'] !== undefined) {
        if (!Array.isArray(raw['Layers'])) {
            throw new Error(`Manifest '${sourceLabel}'.Layers must be an array when present`);
        }
        layers = raw['Layers'].map((l, idx) => validateLayerObject(l, `${sourceLabel}.Layers[${idx}]`));
    }

    return {
        SchemaVersion: WORLD_MANIFEST_SCHEMA_VERSION,
        Layer: layer,
        Identities: identities,
        Records: records,
        SecurityExpectations: securityExpectations,
        UiCoverageMap: uiCoverageMap,
        ...(layers ? { Layers: layers } : {}),
        GeneratedAt: generatedAt,
    };
}

export function LoadUpstreamWorldManifest(
    manifestPath: string,
    expectedAppSlug?: string,
): WorldManifest | null {
    const resolved = resolve(manifestPath);
    if (!existsSync(resolved)) {
        return null;
    }
    const parsed = JSON.parse(readFileSync(resolved, 'utf8')) as JsonValue;
    return parseManifestJson(parsed, resolved, expectedAppSlug);
}

function sortLayersTopologically(layers: readonly WorldManifestLayer[]): WorldManifestLayer[] {
    const bySlug = new Map<string, WorldManifestLayer>();
    for (const layer of layers) {
        bySlug.set(layer.AppSlug, layer);
    }
    const inDegree = new Map<string, number>();
    const dependents = new Map<string, string[]>();
    for (const layer of layers) {
        inDegree.set(layer.AppSlug, 0);
        dependents.set(layer.AppSlug, []);
    }
    for (const layer of layers) {
        for (const dep of layer.DependsOn) {
            if (!bySlug.has(dep)) continue;
            dependents.get(dep)?.push(layer.AppSlug);
            inDegree.set(layer.AppSlug, (inDegree.get(layer.AppSlug) ?? 0) + 1);
        }
    }

    const ready = [...inDegree.entries()]
        .filter(([, deg]) => deg === 0)
        .map(([slug]) => slug)
        .sort();
    const ordered: WorldManifestLayer[] = [];
    while (ready.length > 0) {
        const slug = ready.shift() as string;
        const layer = bySlug.get(slug) as WorldManifestLayer;
        ordered.push({ ...layer, DependsOn: [...layer.DependsOn] });
        for (const child of dependents.get(slug) ?? []) {
            const nextDeg = (inDegree.get(child) ?? 1) - 1;
            inDegree.set(child, nextDeg);
            if (nextDeg === 0) {
                ready.push(child);
                ready.sort();
            }
        }
    }
    if (ordered.length !== layers.length) {
        const remaining = layers.map((l) => l.AppSlug).filter((s) => !ordered.some((o) => o.AppSlug === s));
        throw new Error(`Cycle detected in WorldManifest layer dependencies involving: ${remaining.join(', ')}`);
    }
    return ordered;
}

function mergeUiCoverage(
    target: WorldManifestUiCoverageEntry[],
    incoming: readonly WorldManifestUiCoverageEntry[],
): void {
    for (const entry of incoming) {
        const match = target.find(
            (e) => e.AppName === entry.AppName && (e.DashboardOrResource ?? '') === (entry.DashboardOrResource ?? ''),
        );
        if (!match) {
            target.push({
                AppName: entry.AppName,
                ...(entry.DashboardOrResource ? { DashboardOrResource: entry.DashboardOrResource } : {}),
                RequiredTestIds: [...new Set(entry.RequiredTestIds)].sort(),
            });
        } else {
            match.RequiredTestIds = [...new Set([...match.RequiredTestIds, ...entry.RequiredTestIds])].sort();
        }
    }
}

function dedupeSecurityExpectations(
    items: readonly WorldManifestSecurityExpectation[],
): WorldManifestSecurityExpectation[] {
    const seen = new Set<string>();
    const out: WorldManifestSecurityExpectation[] = [];
    for (const item of items) {
        const key = `${item.Identity}|${item.Entity}|${item.Field ?? ''}|${item.Operation}|${item.Expect}`;
        if (!seen.has(key)) {
            seen.add(key);
            out.push({ ...item });
        }
    }
    return out;
}

/**
 * Composes an ordered list of upstream manifests with the current `mj-bizapps-tasks` manifest
 * following MJ's additive `ComposeWorldManifests` semantics.
 */
export function ComposeTasksWorldManifest(
    upstreams: readonly WorldManifest[],
    selfManifest: WorldManifest,
): WorldManifest {
    const allManifests = [...upstreams, selfManifest];
    const layerMap = new Map<string, WorldManifestLayer>();
    const identities: Record<string, WorldManifestIdentity> = {};
    const records: Record<string, WorldManifestRecord> = {};
    const securityExpectations: WorldManifestSecurityExpectation[] = [];
    const uiCoverageMap: WorldManifestUiCoverageEntry[] = [];
    let latestGeneratedAt = selfManifest.GeneratedAt;

    for (const manifest of allManifests) {
        ValidateWorldManifest(manifest);
        const slug = manifest.Layer.AppSlug;
        if (layerMap.has(slug)) {
            throw new Error(`Duplicate WorldManifest layer conflict for AppSlug '${slug}'`);
        }
        layerMap.set(slug, { ...manifest.Layer, DependsOn: [...manifest.Layer.DependsOn] });
        for (const extra of manifest.Layers ?? []) {
            if (!layerMap.has(extra.AppSlug)) {
                layerMap.set(extra.AppSlug, { ...extra, DependsOn: [...extra.DependsOn] });
            }
        }

        for (const [idKey, identity] of Object.entries(manifest.Identities)) {
            const existing = identities[idKey];
            if (existing && NormalizeUpperUuid(existing.UserId) !== NormalizeUpperUuid(identity.UserId)) {
                throw new Error(
                    `Identity UUID mismatch for '${idKey}': layer '${existing.AppSlug}' defines ${existing.UserId}, ` +
                    `but layer '${slug}' defines ${identity.UserId}`,
                );
            }
            if (!existing) {
                identities[idKey] = {
                    ...identity,
                    UserId: NormalizeUpperUuid(identity.UserId),
                    ...(identity.RoleNames ? { RoleNames: [...identity.RoleNames] } : {}),
                };
            }
        }

        for (const [recKey, record] of Object.entries(manifest.Records)) {
            const existing = records[recKey];
            const normalizedRecordId = normalizeRecordIdForComparison(record.Id);
            if (existing) {
                const sameEntity = existing.Entity === record.Entity;
                const sameId = normalizeRecordIdForComparison(existing.Id) === normalizedRecordId;
                if (!sameEntity || !sameId) {
                    throw new Error(
                        `Record conflict for '${recKey}': layer '${existing.AppSlug}' defines ${existing.Entity}(${existing.Id}), ` +
                        `but layer '${slug}' defines ${record.Entity}(${record.Id})`,
                    );
                }
                continue;
            }
            records[recKey] = {
                ...record,
                Id: normalizedRecordId,
                ...(record.KeyFields ? { KeyFields: { ...record.KeyFields } } : {}),
            };
        }

        securityExpectations.push(...manifest.SecurityExpectations);
        mergeUiCoverage(uiCoverageMap, manifest.UiCoverageMap);

        if (Date.parse(manifest.GeneratedAt) > Date.parse(latestGeneratedAt)) {
            latestGeneratedAt = manifest.GeneratedAt;
        }
    }

    const orderedLayers = sortLayersTopologically([...layerMap.values()]);
    const composed: WorldManifest = {
        SchemaVersion: WORLD_MANIFEST_SCHEMA_VERSION,
        Layer: { ...selfManifest.Layer, DependsOn: [...selfManifest.Layer.DependsOn] },
        Identities: identities,
        Records: records,
        SecurityExpectations: dedupeSecurityExpectations(securityExpectations),
        UiCoverageMap: uiCoverageMap,
        Layers: orderedLayers,
        GeneratedAt: latestGeneratedAt,
    };
    ValidateWorldManifest(composed);
    return composed;
}

function getExpectedCanonicalByBucket(): Readonly<Record<string, Readonly<Record<string, string>>>> {
    return {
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
}

export function ValidateWorldManifest(manifest: WorldManifest): void {
    const plain = JSON.parse(JSON.stringify(manifest)) as JsonValue;
    const validated = parseManifestJson(plain, manifest?.Layer?.AppSlug ?? 'world-manifest');

    const expectedByBucket = getExpectedCanonicalByBucket();
    for (const [key, rec] of Object.entries(validated.Records)) {
        if (rec.AppSlug !== TASKS_APP_SLUG) continue;
        const parts = key.split('.');
        if (parts.length < 3 || parts[0] !== TASKS_APP_SLUG) {
            throw new Error(`Invalid ${TASKS_APP_SLUG} record key '${key}': expected '${TASKS_APP_SLUG}.<bucket>.<slug>'`);
        }
        const bucketName = parts[1];
        const expectedMap = expectedByBucket[bucketName];
        if (!expectedMap) continue;
        const naturalKey = rec.KeyFields?.['NaturalKey'];
        if (typeof naturalKey !== 'string' || naturalKey.trim().length === 0) {
            throw new Error(`Missing KeyFields.NaturalKey for canonical record '${key}'`);
        }
        const expectedId = expectedMap[naturalKey];
        if (!expectedId) {
            throw new Error(`Non-canonical NaturalKey '${naturalKey}' in bucket '${bucketName}' (${key})`);
        }
        if (NormalizeUpperUuid(expectedId) !== NormalizeUpperUuid(rec.Id)) {
            throw new Error(
                `Canonical ID mismatch for '${bucketName}[${naturalKey}]': expected ${NormalizeUpperUuid(expectedId)}, got ${NormalizeUpperUuid(rec.Id)}`,
            );
        }
    }
}

export function BuildCanonicalTasksWorldManifest(options: BuildTasksWorldManifestOptions): WorldManifest {
    const validGitSha = AssertValidGitSha(options.GitSha, 'Layer.GitSha');
    const layer: WorldManifestLayer = {
        AppSlug: TASKS_APP_SLUG,
        Version: options.Version,
        GitSha: validGitSha,
        HasNewCommitsSincePriorEdge: options.HasNewCommitsSincePriorEdge,
        DependsOn: [...TASKS_APP_DEPENDS_ON],
    };

    const selfManifest: WorldManifest = {
        SchemaVersion: WORLD_MANIFEST_SCHEMA_VERSION,
        Layer: layer,
        Identities: {},
        Records: buildOwnRecords(),
        SecurityExpectations: DEFAULT_SECURITY_EXPECTATIONS.map((entry) => ({ ...entry })),
        UiCoverageMap: DEFAULT_UI_COVERAGE_MAP.map((entry) => ({
            ...entry,
            RequiredTestIds: [...entry.RequiredTestIds],
        })),
        Layers: [{ ...layer, DependsOn: [...layer.DependsOn] }],
        GeneratedAt: options.GeneratedAt ?? new Date().toISOString(),
    };

    ValidateWorldManifest(selfManifest);

    const warn = options.Warn ?? ((msg: string) => console.warn(msg));
    const upstreams: WorldManifest[] = [];
    if (options.CoreManifestPath) {
        const core = LoadUpstreamWorldManifest(options.CoreManifestPath, 'core-mj');
        if (core) {
            upstreams.push(core);
        } else if (options.CoreManifestRequired) {
            throw new Error(`Required upstream core-mj manifest not found at '${resolve(options.CoreManifestPath)}'`);
        } else {
            warn(
                `[world-manifest] WARNING: configured core-mj upstream manifest not found at '${resolve(options.CoreManifestPath)}'; emitting without core-mj layer.`,
            );
        }
    }
    if (options.CommonManifestPath) {
        const common = LoadUpstreamWorldManifest(options.CommonManifestPath, COMMON_APP_SLUG);
        if (common) {
            upstreams.push(common);
        } else if (options.CommonManifestRequired) {
            throw new Error(`Required upstream ${COMMON_APP_SLUG} manifest not found at '${resolve(options.CommonManifestPath)}'`);
        } else {
            warn(
                `[world-manifest] WARNING: configured ${COMMON_APP_SLUG} upstream manifest not found at '${resolve(options.CommonManifestPath)}'; emitting without ${COMMON_APP_SLUG} layer.`,
            );
        }
    }

    if (upstreams.length > 0) {
        return ComposeTasksWorldManifest(upstreams, selfManifest);
    }
    return selfManifest;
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
    for (const key of Object.keys(SHIPPED_TASK_TYPE_IDS)) {
        assertLiveIdMatchesCanonical(world.TaskTypes[key]?.ID, SHIPPED_TASK_TYPE_IDS, key, 'ShippedTaskType');
    }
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
    for (const key of Object.keys(CANONICAL_COMPANY_IDS)) {
        assertLiveIdMatchesCanonical(world.Companies?.[key], CANONICAL_COMPANY_IDS, key, 'Company');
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
    for (const key of Object.keys(CANONICAL_EMPLOYEE_IDS)) {
        assertLiveIdMatchesCanonical(world.Employees?.[key], CANONICAL_EMPLOYEE_IDS, key, 'Employee');
    }
    for (const key of Object.keys(CANONICAL_TASK_IDS)) {
        assertLiveIdMatchesCanonical(world.SeedTaskIDs[key], CANONICAL_TASK_IDS, key, 'Task');
    }
    for (const key of Object.keys(CANONICAL_TASK_ASSIGNMENT_IDS)) {
        assertLiveIdMatchesCanonical(world.TaskAssignmentIDs?.[key], CANONICAL_TASK_ASSIGNMENT_IDS, key, 'TaskAssignment');
    }
    assertLiveIdMatchesCanonical(
        world.CloseTemplateID,
        CANONICAL_TASK_TEMPLATE_IDS,
        'Monthly Financial Close',
        'TaskTemplate',
    );
    for (const key of Object.keys(CANONICAL_TASK_TEMPLATE_ITEM_IDS)) {
        assertLiveIdMatchesCanonical(world.CloseTemplateItemIDs?.[key], CANONICAL_TASK_TEMPLATE_ITEM_IDS, key, 'TaskTemplateItem');
    }
    assertLiveIdMatchesCanonical(
        world.WorkReportID,
        CANONICAL_WORK_REPORT_IDS,
        'Weekly Work Report — Platform & Client Delivery',
        'WorkReport',
    );
    for (const key of Object.keys(CANONICAL_WORK_REPORT_ITEM_IDS)) {
        assertLiveIdMatchesCanonical(world.WorkReportItemIDs?.[key], CANONICAL_WORK_REPORT_ITEM_IDS, key, 'WorkReportItem');
    }
    assertLiveIdMatchesCanonical(
        world.TranscriptMeetingID,
        CANONICAL_MEETING_IDS,
        'Q4 Executive Alignment Sync',
        'Meeting',
    );
    for (const key of Object.keys(CANONICAL_MEETING_ATTENDEE_IDS)) {
        assertLiveIdMatchesCanonical(world.MeetingAttendeeIDs?.[key], CANONICAL_MEETING_ATTENDEE_IDS, key, 'MeetingAttendee');
    }
    for (const key of Object.keys(CANONICAL_MEETING_NOTE_IDS)) {
        assertLiveIdMatchesCanonical(world.MeetingNoteIDs?.[key], CANONICAL_MEETING_NOTE_IDS, key, 'MeetingNote');
    }

    return BuildCanonicalTasksWorldManifest(options);
}

/**
 * Serializes a validated manifest deterministically with sorted map keys for `Identities` and `Records`
 * while keeping top-level property order aligned with MemberJunction's `WorldManifest` contract.
 */
export function SerializeWorldManifest(manifest: WorldManifest): string {
    ValidateWorldManifest(manifest);
    const sortedIdentities: Record<string, WorldManifestIdentity> = {};
    for (const key of Object.keys(manifest.Identities).sort((a, b) => a.localeCompare(b))) {
        sortedIdentities[key] = manifest.Identities[key];
    }
    const sortedRecords: Record<string, WorldManifestRecord> = {};
    for (const key of Object.keys(manifest.Records).sort((a, b) => a.localeCompare(b))) {
        const rec = manifest.Records[key];
        if (rec.KeyFields) {
            const sortedKeyFields: Record<string, WorldManifestKeyFieldValue> = {};
            for (const fk of Object.keys(rec.KeyFields).sort((a, b) => a.localeCompare(b))) {
                sortedKeyFields[fk] = rec.KeyFields[fk];
            }
            sortedRecords[key] = { ...rec, KeyFields: sortedKeyFields };
        } else {
            sortedRecords[key] = rec;
        }
    }
    const normalized: WorldManifest = {
        SchemaVersion: manifest.SchemaVersion,
        Layer: manifest.Layer,
        Identities: sortedIdentities,
        Records: sortedRecords,
        SecurityExpectations: manifest.SecurityExpectations,
        UiCoverageMap: manifest.UiCoverageMap,
        ...(manifest.Layers ? { Layers: manifest.Layers } : {}),
        GeneratedAt: manifest.GeneratedAt,
    };
    return `${JSON.stringify(normalized, null, 2)}\n`;
}

export function WriteWorldManifestFile(outputPath: string, manifest: WorldManifest): string {
    const resolved = resolve(outputPath);
    mkdirSync(dirname(resolved), { recursive: true });
    const serialized = SerializeWorldManifest(manifest);
    writeFileSync(resolved, serialized, 'utf8');
    return resolved;
}
