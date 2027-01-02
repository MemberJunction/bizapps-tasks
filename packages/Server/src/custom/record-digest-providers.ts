/**
 * @fileoverview BizApps Tasks Record Digest source provider (`tasks.party.open`) with strict
 * builder ∩ audience RLS/FLS framing, `HideAssigneeIdentity` and `Visibility='Private'`
 * protection, cumulative examined-record budgets, centralized deadline enforcement,
 * local-vs-global limit separation, knowledge-cutoff filtering and overdue computation,
 * deterministic cross-dialect ordering, length-preserving linear-time untrusted text
 * sanitization, and startup-order-independent registry wiring.
 * @module @mj-biz-apps/tasks-server
 */

import { createHash } from 'node:crypto';
import {
    ProjectEntityValuesForUser,
    RunView,
    UserInfo,
    type EntityInfo,
    type IMetadataProvider,
} from '@memberjunction/core';
import {
    EscapeSQLString,
    GetGlobalObjectStore,
    IsValidUUID,
    NormalizeUUID,
    SafeJSONParse,
    UUIDsEqual,
} from '@memberjunction/global';
import { TasksLimitsResolver } from '@mj-biz-apps/tasks-core';

export type RecordDigestSourceKindLike = 'ForeignKey' | 'Graph' | 'Semantic' | 'Web' | 'Plugin';
export type RecordDigestTrustTierLike = 'High' | 'Medium' | 'Low' | 'External' | 'First Person';
export type RecordDigestIdentityStatusLike = 'Internal' | 'Confirmed' | 'User Confirmed' | 'Held' | 'Rejected';
export type RecordDigestLimitReasonLike = 'None' | 'Cost Cap' | 'Time Limit' | 'Depth Limit' | 'Record Limit';
export type RecordDigestEpochScopeKindLike =
    | 'Global'
    | 'Entity'
    | 'Role'
    | 'App'
    | 'Source'
    | 'Subject'
    | 'Consent'
    | 'License'
    | 'Purpose';

export interface RecordDigestBuildLimitsLike {
    MaxCostUSD: number;
    MaxDurationSeconds: number;
    MaxDepth: number;
    MaxRecords: number;
    IdentityMatchThreshold: number;
}

export interface RecordDigestProfileInputLike {
    Purpose: string;
    ReaderRoleID: string;
    ExcludedEntityNames?: readonly string[];
    ExcludedRecordIDs?: readonly string[];
    ExcludedSourceKeys?: readonly string[];
    KnowledgeCutoffISO?: string | null;
    SecurityPartition?: string | null;
}

export interface RecordDigestTypeSourceLike {
    SourceKey: string;
    OwnerApp: string;
    Kind: RecordDigestSourceKindLike;
    ProviderKey?: string | null;
    ProviderVersion?: string | null;
    SourceEntityID?: string | null;
    PathExpression?: string | null;
    FilterExpression?: string | null;
    AllowedFieldsJSON?: string | null;
    TrustTier: RecordDigestTrustTierLike;
    IdentityThreshold?: number | null;
    MaxRecords?: number | null;
    MaxDepth?: number | null;
    MaxCostUSD?: number | null;
    ConfigurationJSON?: string | null;
    Enabled: boolean;
}

export interface RecordDigestTypeLike {
    ID: string;
    TypeKey: string;
    Name: string;
    Purpose: string;
    OwnerApp: string;
}

export interface RecordDigestEvidenceItemLike {
    EvidenceID: string;
    SourceKey: string;
    SourceKind: RecordDigestSourceKindLike;
    OwnerApp: string;
    SourceEntityID?: string | null;
    SourceEntityName?: string | null;
    SourceRecordID?: string | null;
    SourceURI?: string | null;
    EvidenceLocator: string;
    Title: string;
    ExcerptText: string;
    SourceDateISO?: string | null;
    ObservedAtISO: string;
    TrustTier: RecordDigestTrustTierLike;
    IdentityStatus: RecordDigestIdentityStatusLike;
    ConfidenceScore: number;
    AccessRuleLabel: string;
    ContentFingerprint: string;
    ConflictGroup?: string | null;
    Metadata?: Record<string, unknown>;
}

export interface RecordDigestDisambiguationCandidateLike {
    CandidateID: string;
    DisplayName: string;
    SourceKey: string;
    SourceURI?: string | null;
    MatchScore: number;
    Threshold: number;
    Reason: string;
    ExcerptPreview: string;
    Status: 'Pending' | 'ConfirmedSame' | 'ConfirmedDifferent';
    ResolvedByUserID?: string | null;
    ResolvedAtISO?: string | null;
    ResolutionNotes?: string | null;
}

export interface RecordDigestRevocationDependencyLike {
    ScopeKind: RecordDigestEpochScopeKindLike;
    ScopeKey: string;
}

export interface RecordDigestSourceEstimateLike {
    EstimatedCostUSD: number;
    EstimatedRecords: number;
    MaxPossibleCostUSD: number;
}

export interface RecordDigestSourceValidationResultLike {
    Valid: boolean;
    Errors: string[];
}

export interface RecordDigestCollectionContextLike {
    DigestType: RecordDigestTypeLike;
    Source: RecordDigestTypeSourceLike;
    TargetEntityID: string;
    TargetEntityName: string;
    TargetRecordID: string;
    TargetRecordFields: Record<string, unknown>;
    BuildUser: UserInfo;
    ReaderRoleID: string;
    Provider: IMetadataProvider;
    Limits: RecordDigestBuildLimitsLike;
    RemainingCostUSD: number;
    RemainingRecords: number;
    DeadlineEpochMs: number;
    Profile: RecordDigestProfileInputLike;
    AllowedFields: readonly string[];
}

export interface RecordDigestCollectionResultLike {
    Evidence: RecordDigestEvidenceItemLike[];
    HeldCandidates: RecordDigestDisambiguationCandidateLike[];
    CostUSD: number;
    RecordsExamined: number;
    LimitHit?: RecordDigestLimitReasonLike | null;
    RevocationDependencies?: RecordDigestRevocationDependencyLike[];
    Checkpoint?: Record<string, unknown> | null;
}

/**
 * Structural contract identical to `@memberjunction/record-digests-base`'s
 * `IRecordDigestSourceProvider`, enabling OpenApps to compile cleanly against published MJ
 * while registering directly into live `RecordDigestSourceProviderRegistry` instances.
 */
export interface RecordDigestSourceProviderContract {
    readonly ProviderKey: string;
    readonly ProviderVersion: string;
    readonly SupportedKinds: readonly RecordDigestSourceKindLike[];

    ValidateConfiguration(source: RecordDigestTypeSourceLike): RecordDigestSourceValidationResultLike;
    Estimate?(context: RecordDigestCollectionContextLike): Promise<RecordDigestSourceEstimateLike>;
    Collect(context: RecordDigestCollectionContextLike): Promise<RecordDigestCollectionResultLike>;
}

export interface RecordDigestSourceProviderRegistryLike {
    Register(
        provider: RecordDigestSourceProviderContract,
        options?: { IsDefaultForKinds?: boolean },
    ): void;
    Get?(providerKey: string): RecordDigestSourceProviderContract | undefined;
    Has?(providerKey: string): boolean;
    List?(): RecordDigestSourceProviderContract[];
    ResolveForSource?(source: RecordDigestTypeSourceLike): RecordDigestSourceProviderContract | undefined;
}

export const TASKS_DIGEST_OWNER_APP = 'BizApps Tasks';

export const TASKS_DIGEST_PROVIDER_KEYS = Object.freeze({
    PARTY_OPEN: 'tasks.party.open',
    PARTY_MEETINGS: 'tasks.party.meetings',
} as const);

export const TASKS_DIGEST_TARGET_TYPE_IDS = Object.freeze({
    PERSON_PROFESSIONAL: '49A96E4D-F633-41F8-A0C3-ACA8FD58D679',
    ORGANIZATION_PROFILE: '15E94300-9094-4DAF-9A46-7EA3B260782C',
} as const);

const REGISTRY_SINGLETON_GLOBAL_KEY = '___SINGLETON__RecordDigestSourceProviderRegistry';
const PENDING_PROVIDERS_GLOBAL_KEY = '___MJ_RECORD_DIGEST_PENDING_PROVIDERS__';
const REGISTRY_HOOK_GLOBAL_KEY = '___MJ_RECORD_DIGEST_REGISTRY_HOOK_INSTALLED__';

const HOOKED_REGISTRIES = new WeakSet<object>();
const DRAINING_REGISTRIES = new WeakSet<object>();

const ENTITY_PEOPLE = 'MJ_BizApps_Common: People';
const ENTITY_ORGANIZATIONS = 'MJ_BizApps_Common: Organizations';
const ENTITY_TASKS = 'MJ_BizApps_Tasks: Tasks';
const ENTITY_TASK_ASSIGNMENTS = 'MJ_BizApps_Tasks: Task Assignments';
const ENTITY_TASK_LINKS = 'MJ_BizApps_Tasks: Task Links';
const ENTITY_MEETINGS = 'MJ_BizApps_Tasks: Meetings';
const ENTITY_MEETING_ATTENDEES = 'MJ_BizApps_Tasks: Meeting Attendees';
const ENTITY_MEETING_LINKS = 'MJ_BizApps_Tasks: Meeting Links';
const ENTITY_MEETING_NOTES = 'MJ_BizApps_Tasks: Meeting Notes';
const ENTITY_MEETING_DECISIONS = 'MJ_BizApps_Tasks: Meeting Decisions';

const SUPPORTED_PARTY_ENTITIES = new Set([
    ENTITY_PEOPLE.toLowerCase(),
    ENTITY_ORGANIZATIONS.toLowerCase(),
]);

const TERMINAL_TASK_STATUSES = new Set(['completed', 'cancelled']);
const MS_PER_DAY = 86_400_000;

export const TASK_DIGEST_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'Name',
    'Description',
    'Type',
    'Category',
    'Status',
    'Priority',
    'StartedAt',
    'DueAt',
    'PercentComplete',
    'HoursEstimated',
    'HoursActual',
    'BlockedReason',
    'HealthStatus',
    'ConfidenceScore',
    'IsSLABreached',
    'PredictedSLARiskBand',
    'PredictedSLABreachProbability',
    'Visibility',
    'OrganizationID',
    'Organization',
    'CreatedByPersonID',
    'CreatedByPerson',
    'ForecastCompletionDate',
    '__mj_UpdatedAt',
]);

const TASK_ASSIGNMENT_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'TaskID',
    'Role',
    'Status',
    'HideAssigneeIdentity',
    'AssignedAt',
    '__mj_UpdatedAt',
]);

const TASK_LINK_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'TaskID',
    '__mj_UpdatedAt',
]);

export const MEETING_DIGEST_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'Name',
    'Description',
    'Type',
    'Status',
    'StartsAt',
    'EndsAt',
    'TimeZone',
    'LocationType',
    'Location',
    'OrganizerPersonID',
    'OrganizerPerson',
    'CreatedByPersonID',
    'Visibility',
    'ActualStartedAt',
    'ActualEndedAt',
    'ICalUID',
    'CoreMeetingID',
    'SchedulingBookingID',
    '__mj_UpdatedAt',
]);

const MEETING_ATTENDEE_DIGEST_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'MeetingID',
    'PersonID',
    'Role',
    'ResponseStatus',
    'AttendanceStatus',
    '__mj_UpdatedAt',
]);

const MEETING_LINK_DIGEST_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'MeetingID',
    '__mj_UpdatedAt',
]);

export const MEETING_NOTE_DIGEST_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'MeetingID',
    'Kind',
    'Title',
    'Body',
    'Status',
    'Scope',
    'PublishedAt',
    '__mj_UpdatedAt',
]);

export const MEETING_DECISION_DIGEST_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'MeetingID',
    'Title',
    'DecisionText',
    'Status',
    'Scope',
    'OwnerPerson',
    'DecidedAt',
    '__mj_UpdatedAt',
]);

const MEETING_FOLLOWUP_TASK_LINK_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'TaskID',
    'RecordID',
    'RecordUUID',
    '__mj_UpdatedAt',
]);

const MEETING_FOLLOWUP_TASK_SELECT_FIELDS: readonly string[] = Object.freeze([
    'ID',
    'Name',
    'Status',
    'Priority',
    'DueAt',
    'Visibility',
    '__mj_UpdatedAt',
]);

interface ParsedTasksPartyOpenConfig {
    partyEntityName?: string;
    excludePrivateVisibility: boolean;
    includeOverdueFlag: boolean;
}

interface ConfigValidationOutcome {
    Valid: boolean;
    Errors: string[];
    Config: ParsedTasksPartyOpenConfig;
}

interface EffectiveBudget {
    SourceCap: number;
    GlobalRemaining: number;
    MaxDepth: number;
    LimitHit: RecordDigestLimitReasonLike | null;
}

interface CollectionState {
    examined: number;
    timeExpired: boolean;
}

interface EffectiveSecurityContext {
    buildUser: UserInfo;
    audienceUser: UserInfo;
    queryUser: UserInfo;
}

interface NormalizedExclusionPolicy {
    excludedEntities: Set<string>;
    excludedRecordIds: Set<string>;
    isEntityExcluded(entityName: string): boolean;
    isRecordExcluded(recordId: string | null | undefined): boolean;
}

function resolveHardSourceRowCap(): number {
    return TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardListMaxRows;
}

function resolveDefaultExcerptMaxChars(): number {
    return TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.FailureNotesMaxChars;
}

function resolveTitleMaxChars(): number {
    return TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.MeetingDecisionTitleMaxChars;
}

/**
 * Length-preserving ASCII lowercaser so index offsets in the lowercased copy always match
 * UTF-16 code unit indices in the original string, even with Unicode characters such as `İ`.
 */
function toAsciiLower(input: string): string {
    let out = '';
    for (let i = 0; i < input.length; i++) {
        const code = input.charCodeAt(i);
        if (code >= 65 && code <= 90) {
            out += String.fromCharCode(code + 32);
        } else {
            out += input[i];
        }
    }
    return out;
}

function stripHtmlBlock(input: string, tagName: string): string {
    const lower = toAsciiLower(input);
    const openPrefix = `<${tagName}`;
    const closePrefix = `</${tagName}`;
    let out = '';
    let cursor = 0;
    while (cursor < input.length) {
        const start = lower.indexOf(openPrefix, cursor);
        if (start === -1) {
            out += input.slice(cursor);
            break;
        }
        const afterOpen = lower[start + openPrefix.length] ?? '';
        const isBoundary = afterOpen === '' || afterOpen === '>' || afterOpen === '/' || /\s/.test(afterOpen);
        if (!isBoundary) {
            out += input.slice(cursor, start + openPrefix.length);
            cursor = start + openPrefix.length;
            continue;
        }
        out += input.slice(cursor, start) + ' ';
        const openEnd = lower.indexOf('>', start + openPrefix.length);
        if (openEnd === -1) {
            break;
        }
        let searchFrom = openEnd + 1;
        let closeEnd = -1;
        while (searchFrom < lower.length) {
            const closeStart = lower.indexOf(closePrefix, searchFrom);
            if (closeStart === -1) {
                break;
            }
            const nextCh = lower[closeStart + closePrefix.length] ?? '';
            if (nextCh === '>' || /\s/.test(nextCh)) {
                const gt = lower.indexOf('>', closeStart + closePrefix.length);
                closeEnd = gt === -1 ? lower.length : gt + 1;
                break;
            }
            searchFrom = closeStart + closePrefix.length;
        }
        if (closeEnd === -1) {
            break;
        }
        cursor = closeEnd;
    }
    return out;
}

function stripHtmlTagsLinear(input: string): string {
    let out = '';
    let insideTag = false;
    for (let i = 0; i < input.length; i++) {
        const ch = input[i];
        if (!insideTag && ch === '<') {
            insideTag = true;
            out += ' ';
        } else if (insideTag && ch === '>') {
            insideTag = false;
        } else if (!insideTag) {
            out += ch;
        }
    }
    return out;
}

/** Linear-time, ReDoS-safe, Unicode-offset-safe untrusted evidence text sanitizer. */
export function SanitizeDigestEvidenceText(
    rawText: string,
    maxChars: number = resolveDefaultExcerptMaxChars(),
): string {
    if (!rawText) {
        return '';
    }
    const withoutBlocks = stripHtmlBlock(stripHtmlBlock(stripHtmlBlock(rawText, 'script'), 'style'), 'iframe');
    const stripped = stripHtmlTagsLinear(withoutBlocks)
        .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '')
        .replace(/\s+/g, ' ')
        .trim();
    if (stripped.length <= maxChars) {
        return stripped;
    }
    return stripped.slice(0, Math.max(0, maxChars - 1)).trimEnd() + '…';
}

function computeContentFingerprint(locator: string, excerpt: string, sourceDateISO?: string | null): string {
    return createHash('sha256')
        .update(`${locator}\n${excerpt}\n${sourceDateISO ?? ''}`, 'utf8')
        .digest('hex');
}

function parseDateISO(value: unknown): string | null {
    if (value == null) {
        return null;
    }
    const d = value instanceof Date ? value : new Date(String(value));
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

function formatIsoDateOnly(iso: string): string {
    const dateStr = iso;
    return dateStr.slice(0, 10);
}

const STRICT_ISO_TIMESTAMP_RE =
    /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.(\d{1,9}))?(Z|([+-])(\d{2}):(\d{2}))$/;

function parseCutoffEpochMs(cutoffISO: string | null | undefined, sourceKey: string): number | null {
    if (cutoffISO == null) {
        return null;
    }
    if (typeof cutoffISO !== 'string') {
        throw new Error(`Record Digest source '${sourceKey}' received non-string KnowledgeCutoffISO.`);
    }
    const match = STRICT_ISO_TIMESTAMP_RE.exec(cutoffISO);
    if (!match) {
        throw new Error(`Record Digest source '${sourceKey}' received invalid KnowledgeCutoffISO '${cutoffISO}'.`);
    }
    const year = Number(match[1]);
    const month = Number(match[2]);
    const day = Number(match[3]);
    const hour = Number(match[4]);
    const minute = Number(match[5]);
    const second = Number(match[6]);
    const tz = match[8];
    if (month < 1 || month > 12 || day < 1 || day > 31 || hour > 23 || minute > 59 || second > 59) {
        throw new Error(`Record Digest source '${sourceKey}' received out-of-range KnowledgeCutoffISO '${cutoffISO}'.`);
    }
    if (tz !== 'Z') {
        const offHour = Number(match[10]);
        const offMin = Number(match[11]);
        if (offHour > 23 || offMin > 59) {
            throw new Error(`Record Digest source '${sourceKey}' received invalid timezone offset in KnowledgeCutoffISO '${cutoffISO}'.`);
        }
    }
    // Reject calendar rollovers such as 2026-02-30T00:00:00Z
    const calendarCheck = new Date(Date.UTC(year, month - 1, day));
    if (
        calendarCheck.getUTCFullYear() !== year ||
        calendarCheck.getUTCMonth() !== month - 1 ||
        calendarCheck.getUTCDate() !== day
    ) {
        throw new Error(`Record Digest source '${sourceKey}' received invalid calendar date in KnowledgeCutoffISO '${cutoffISO}'.`);
    }
    const parsed = Date.parse(cutoffISO);
    if (Number.isNaN(parsed)) {
        throw new Error(`Record Digest source '${sourceKey}' received invalid KnowledgeCutoffISO '${cutoffISO}'.`);
    }
    return parsed;
}

function isAfterCutoffMs(dateISO: string | null, cutoffEpochMs: number | null): boolean {
    if (!dateISO || cutoffEpochMs === null) {
        return false;
    }
    const d = Date.parse(dateISO);
    if (Number.isNaN(d)) {
        return false;
    }
    return d > cutoffEpochMs;
}

function isDeadlineExpired(context: RecordDigestCollectionContextLike): boolean {
    return Date.now() >= context.DeadlineEpochMs;
}

function resolveEffectiveBudget(context: RecordDigestCollectionContextLike): EffectiveBudget {
    if (isDeadlineExpired(context)) {
        return { SourceCap: 0, GlobalRemaining: 0, MaxDepth: 0, LimitHit: 'Time Limit' };
    }
    const maxDepth = Math.min(
        context.Source.MaxDepth ?? context.Limits.MaxDepth,
        context.Limits.MaxDepth,
    );
    if (maxDepth < 1) {
        return { SourceCap: 0, GlobalRemaining: 0, MaxDepth: 0, LimitHit: 'Depth Limit' };
    }
    const globalRemaining = Math.max(0, Math.floor(context.RemainingRecords));
    if (globalRemaining <= 0) {
        return { SourceCap: 0, GlobalRemaining: 0, MaxDepth: maxDepth, LimitHit: 'Record Limit' };
    }
    const sourceMax = context.Source.MaxRecords != null
        ? Math.max(0, Math.floor(context.Source.MaxRecords))
        : globalRemaining;
    const sourceCap = Math.min(sourceMax, globalRemaining, resolveHardSourceRowCap());
    // Local source MaxRecords === 0 skips this source without aborting sibling sources (H4).
    return { SourceCap: sourceCap, GlobalRemaining: globalRemaining, MaxDepth: maxDepth, LimitHit: null };
}

/**
 * Only signal global `'Record Limit'` when the shared build allowance (`GlobalRemaining`)
 * has been exhausted — hitting a smaller per-source `Source.MaxRecords` cap MUST return
 * `null` so `RecordDigestEngine` continues executing sibling sources (H4).
 */
function resolvePostCollectionLimitHit(
    timeExpired: boolean,
    examined: number,
    budget: EffectiveBudget,
): RecordDigestLimitReasonLike | null {
    if (timeExpired) {
        return 'Time Limit';
    }
    if (examined >= budget.GlobalRemaining) {
        return 'Record Limit';
    }
    return null;
}

function createExclusionPolicy(profile: RecordDigestProfileInputLike): NormalizedExclusionPolicy {
    const excludedEntities = new Set<string>(
        (profile.ExcludedEntityNames ?? [])
            .map((e) => e.trim().toLowerCase())
            .filter((e) => e.length > 0),
    );
    const excludedRecordIds = new Set<string>(
        (profile.ExcludedRecordIDs ?? [])
            .map((id) => (IsValidUUID(id) ? NormalizeUUID(id) : id.trim().toLowerCase()))
            .filter((id) => id.length > 0),
    );
    return {
        excludedEntities,
        excludedRecordIds,
        isEntityExcluded(entityName: string): boolean {
            return excludedEntities.has(entityName.trim().toLowerCase());
        },
        isRecordExcluded(recordId: string | null | undefined): boolean {
            if (!recordId) {
                return false;
            }
            const key = IsValidUUID(recordId) ? NormalizeUUID(recordId) : recordId.trim().toLowerCase();
            return excludedRecordIds.has(key);
        },
    };
}

function userHasRole(user: UserInfo, roleId: string): boolean {
    const roles = user.UserRoles ?? [];
    return roles.some((r) => Boolean(r?.RoleID) && UUIDsEqual(r.RoleID, roleId));
}

function isOwnerUser(user: UserInfo): boolean {
    if (typeof user.IsOwner === 'boolean') {
        return user.IsOwner;
    }
    return (user.Type ?? '').trim().toLowerCase() === 'owner';
}

/**
 * Constructs a non-Owner audience `UserInfo` scoped solely to `ReaderRoleID` so entity reads,
 * SQL RLS, and FLS projection ALWAYS enforce the builder ∩ audience intersection even when
 * `BuildUser` is `System`/`Owner` or carries broader roles (H-01).
 */
function createEffectiveSecurityContext(
    context: RecordDigestCollectionContextLike,
): EffectiveSecurityContext | null {
    const readerRoleId = context.ReaderRoleID?.trim();
    if (!readerRoleId || !IsValidUUID(readerRoleId)) {
        return null;
    }
    const profileReaderRoleId = context.Profile.ReaderRoleID?.trim();
    if (profileReaderRoleId && (!IsValidUUID(profileReaderRoleId) || !UUIDsEqual(readerRoleId, profileReaderRoleId))) {
        return null;
    }
    const buildUser = context.BuildUser;
    if (!buildUser) {
        return null;
    }
    const audienceUser = new UserInfo(context.Provider, {
        ID: buildUser.ID,
        Name: buildUser.Name,
        Email: buildUser.Email,
        Type: 'User',
        IsActive: true,
        UserRoles: [{ RoleID: readerRoleId, UserID: buildUser.ID }],
    });
    if (buildUser.TenantContext !== undefined) {
        audienceUser.TenantContext = buildUser.TenantContext;
    }
    const queryUser = isOwnerUser(buildUser) || userHasRole(buildUser, readerRoleId)
        ? audienceUser
        : buildUser;
    return { buildUser, audienceUser, queryUser };
}

function resolveReadableEntity(
    provider: IMetadataProvider,
    entityName: string,
    security: EffectiveSecurityContext,
): EntityInfo | null {
    const entity = provider.EntityByName(entityName);
    if (!entity) {
        return null;
    }
    if (!entity.GetUserPermisions(security.buildUser).CanRead) {
        return null;
    }
    if (!entity.GetUserPermisions(security.audienceUser).CanRead) {
        return null;
    }
    return entity;
}

/**
 * Projects a raw entity row through `@memberjunction/core`'s `ProjectEntityValuesForUser`
 * for BOTH `BuildUser` and the `ReaderRoleID`-scoped `audienceUser`, then intersects with
 * the explicit `allowedFields` allowlist (H-01 + M-04).
 */
function projectEntityRow(
    provider: IMetadataProvider,
    entity: EntityInfo,
    rawRow: Record<string, unknown>,
    security: EffectiveSecurityContext,
    allowedFields: readonly string[],
): Record<string, unknown> {
    const buildProjected = ProjectEntityValuesForUser(provider, entity, rawRow, security.buildUser) ?? {};
    const intersectionProjected = ProjectEntityValuesForUser(
        provider,
        entity,
        buildProjected,
        security.audienceUser,
    ) ?? {};
    if (!allowedFields || allowedFields.length === 0) {
        return intersectionProjected;
    }
    const allowSet = new Set(allowedFields.map((f) => f.trim().toLowerCase()));
    const filtered: Record<string, unknown> = {};
    for (const [key, value] of Object.entries(intersectionProjected)) {
        if (allowSet.has(key.toLowerCase())) {
            filtered[key] = value;
        }
    }
    return filtered;
}

function nonEmptyString(value: unknown): string | null {
    if (value == null) {
        return null;
    }
    const s = String(value).trim();
    return s.length > 0 ? s : null;
}

function isTruthyBit(value: unknown): boolean {
    if (value === true || value === 1) {
        return true;
    }
    if (typeof value === 'string') {
        const lower = value.trim().toLowerCase();
        return lower === '1' || lower === 'true' || lower === 'yes';
    }
    return false;
}

function isTerminalTaskStatus(value: unknown): boolean {
    const status = nonEmptyString(value);
    return status !== null && TERMINAL_TASK_STATUSES.has(status.toLowerCase());
}

function formatSlaBreachedValue(value: unknown): string | null {
    if (value == null) {
        return null;
    }
    if (typeof value === 'boolean') {
        return value ? 'Breached' : null;
    }
    const text = nonEmptyString(value);
    if (!text) {
        return null;
    }
    const lower = text.toLowerCase();
    if (lower === 'false' || lower === '0' || lower === 'no') {
        return null;
    }
    if (lower === 'true' || lower === '1' || lower === 'yes') {
        return 'Breached';
    }
    return text;
}

function parsePlainObjectConfig(rawJson: string | null | undefined): Record<string, unknown> | null {
    if (!rawJson?.trim()) {
        return {};
    }
    const parsed = SafeJSONParse<unknown>(rawJson);
    if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
        return null;
    }
    return parsed as Record<string, unknown>;
}

/**
 * Single typed parser shared by `ValidateConfiguration()` and `Collect()` so runtime
 * behavior can never diverge from validation (M-06).
 */
function parseAndValidateConfig(source: RecordDigestTypeSourceLike): ConfigValidationOutcome {
    const errors: string[] = [];
    const defaults: ParsedTasksPartyOpenConfig = {
        excludePrivateVisibility: true,
        includeOverdueFlag: true,
    };
    const obj = parsePlainObjectConfig(source.ConfigurationJSON);
    if (!obj) {
        errors.push(`Source '${source.SourceKey}' ConfigurationJSON must be a JSON object.`);
        return { Valid: false, Errors: errors, Config: defaults };
    }
    const allowedKeys = new Set(['partyEntityName', 'excludePrivateVisibility', 'includeOverdueFlag']);
    for (const [k, v] of Object.entries(obj)) {
        if (!allowedKeys.has(k)) {
            errors.push(`Source '${source.SourceKey}' has unsupported configuration key '${k}'.`);
            continue;
        }
        if (k === 'partyEntityName') {
            if (typeof v !== 'string' || v.trim().length === 0) {
                errors.push(`Source '${source.SourceKey}' partyEntityName must be a non-empty string.`);
            } else if (!SUPPORTED_PARTY_ENTITIES.has(v.trim().toLowerCase())) {
                errors.push(
                    `Source '${source.SourceKey}' partyEntityName '${v}' must be '${ENTITY_PEOPLE}' or '${ENTITY_ORGANIZATIONS}'.`,
                );
            } else {
                defaults.partyEntityName = v.trim();
            }
        } else if (k === 'excludePrivateVisibility') {
            if (typeof v !== 'boolean') {
                errors.push(`Source '${source.SourceKey}' configuration 'excludePrivateVisibility' must be a boolean.`);
            } else {
                defaults.excludePrivateVisibility = v;
            }
        } else if (k === 'includeOverdueFlag') {
            if (typeof v !== 'boolean') {
                errors.push(`Source '${source.SourceKey}' configuration 'includeOverdueFlag' must be a boolean.`);
            } else {
                defaults.includeOverdueFlag = v;
            }
        }
    }
    return { Valid: errors.length === 0, Errors: errors, Config: defaults };
}

function isSupportedTargetEntity(targetEntityName: string, expectedEntityName: string): boolean {
    return targetEntityName.trim().toLowerCase() === expectedEntityName.trim().toLowerCase();
}

function buildRevocationDependencies(
    source: RecordDigestTypeSourceLike,
    entities: ReadonlyArray<EntityInfo | null>,
): RecordDigestRevocationDependencyLike[] {
    const deps: RecordDigestRevocationDependencyLike[] = [
        { ScopeKind: 'App', ScopeKey: source.OwnerApp || TASKS_DIGEST_OWNER_APP },
        { ScopeKind: 'Source', ScopeKey: source.SourceKey },
    ];
    const seenEntityKeys = new Set<string>();
    for (const entity of entities) {
        if (!entity) {
            continue;
        }
        const normalizedKey = NormalizeUUID(entity.ID);
        if (seenEntityKeys.has(normalizedKey)) {
            continue;
        }
        seenEntityKeys.add(normalizedKey);
        deps.push({ ScopeKind: 'Entity', ScopeKey: entity.ID });
    }
    return deps;
}

function assertRunViewSuccess(
    res: { Success: boolean; ErrorMessage?: string },
    entityName: string,
    sourceKey: string,
): void {
    if (!res.Success) {
        throw new Error(
            `Record Digest source '${sourceKey}' failed querying '${entityName}': ${res.ErrorMessage ?? 'unknown error'}`,
        );
    }
}

/**
 * Centralized bounded RunView executor guaranteeing:
 * - Pre-await deadline check (H3/M-02)
 * - Failure-before-timeout precedence so explicit RunView errors are never masked by expiration (M1/M-03)
 * - Immediate full-batch examined-record accounting even when deadline expires mid-await (H2/H-02)
 * - `CacheLocal: false`, explicit `Fields`, and `ResultType: 'simple'` (M4)
 */
async function executeBoundedQuery(
    rv: RunView,
    context: RecordDigestCollectionContextLike,
    security: EffectiveSecurityContext,
    budget: EffectiveBudget,
    state: CollectionState,
    params: {
        EntityName: string;
        Fields: readonly string[];
        ExtraFilter: string;
        OrderBy: string;
        MaxRows: number;
    },
): Promise<Record<string, unknown>[]> {
    const remaining = budget.SourceCap - state.examined;
    const boundedMaxRows = Math.min(params.MaxRows, remaining);
    if (boundedMaxRows <= 0) {
        return [];
    }
    if (isDeadlineExpired(context)) {
        state.timeExpired = true;
        return [];
    }

    const res = await rv.RunView<Record<string, unknown>>(
        {
            EntityName: params.EntityName,
            Fields: [...params.Fields],
            ExtraFilter: params.ExtraFilter,
            OrderBy: params.OrderBy,
            MaxRows: boundedMaxRows,
            CacheLocal: false,
            ResultType: 'simple',
        },
        security.queryUser,
    );

    // M-03: Preserve explicit RunView errors even if deadline elapsed concurrently.
    assertRunViewSuccess(res, params.EntityName, context.Source.SourceKey);

    // H-02: Charge every materialized row immediately before checking deadline expiry.
    const rawRows = res.Results ?? [];
    state.examined += rawRows.length;

    if (isDeadlineExpired(context)) {
        state.timeExpired = true;
        return [];
    }

    return rawRows.length > boundedMaxRows ? rawRows.slice(0, boundedMaxRows) : rawRows;
}

const SAFE_SQL_IDENTIFIER_RE = /^[A-Za-z_][A-Za-z0-9_]*$/;

function resolveDialectSchema(raw: unknown, fallback: string): string {
    if (typeof raw === 'string' && SAFE_SQL_IDENTIFIER_RE.test(raw.trim())) {
        return raw.trim();
    }
    return fallback;
}

function isPostgresProvider(provider: IMetadataProvider): boolean {
    const platform = Reflect.get(provider, 'PlatformKey');
    return typeof platform === 'string' && platform.trim().toLowerCase() === 'postgresql';
}

function resolveMjCoreSchema(provider: IMetadataProvider): string {
    const cfg = Reflect.get(provider, 'ConfigData');
    const raw = cfg && typeof cfg === 'object' ? Reflect.get(cfg, 'MJCoreSchemaName') : undefined;
    return resolveDialectSchema(raw, '__mj');
}

function isAnonymousReaderRole(provider: IMetadataProvider, readerRoleId: string): boolean {
    const role = (provider.Roles ?? []).find((r) => Boolean(r?.ID) && UUIDsEqual(r.ID, readerRoleId));
    const name = role?.Name?.trim().toLowerCase() ?? '';
    return name === 'anonymous' || name === 'public';
}

/**
 * H-05 + H-01 + H-02 (Round 8): Database-enforced `ReaderRoleID`-only SQL audience predicate for
 * `MJ_BizApps_Tasks: Meetings` (parent) OR Meeting-scoped child tables (`Meeting Attendees`,
 * `Meeting Links`, `Meeting Notes`, `Meeting Decisions`).
 *
 * Matches MJ's native RLS definitions verbatim across SQL Server and PostgreSQL:
 * - Directly held `Role` grants require `MaxVisibilityTier >= 1` (matching `vwUserEffectivePrincipals`
 *   tier 1 for direct role memberships — H-01).
 * - Broadcast grants (`Public`, and `Everyone` for non-anonymous roles) do NOT apply a visibility-tier
 *   gate (matching `rag_b` in native RLS).
 * - For parent `Meetings` (`includeBroadcastLinkedGrants = true`), linked `RecordGrant` propagation
 *   accepts both `Role` (`MaxVisibilityTier >= 1`) and broadcast (`Public`/`Everyone`).
 * - For child entities (`includeBroadcastLinkedGrants = false`), linked `RecordGrant` propagation
 *   accepts `Role` (`MaxVisibilityTier >= 1`) ONLY — matching `Tasks: Rows Of Visible Meetings`,
 *   `Tasks: Visible Meeting Links`, and `Tasks: Visible Meeting Notes` (H-02).
 * - NEVER joins `vwUserEffectivePrincipals` or `UserRole` and NEVER admits `PrincipalType = 'User'`.
 */
export function BuildMeetingRoleAudienceSqlClause(
    provider: IMetadataProvider,
    meetingEntity: EntityInfo,
    readerRoleId: string,
    meetingIdColumn: 'ID' | 'MeetingID',
    includeBroadcastLinkedGrants: boolean = meetingIdColumn === 'ID',
): string | null {
    if (!IsValidUUID(readerRoleId) || !IsValidUUID(meetingEntity.ID)) {
        return null;
    }
    const pg = isPostgresProvider(provider);
    const q = (ident: string): string => (pg ? `"${ident}"` : `[${ident}]`);
    const s = (val: string): string => (pg ? `'${EscapeSQLString(val)}'` : `N'${EscapeSQLString(val)}'`);
    const mjSchema = q(resolveMjCoreSchema(provider));
    const defaultTasksSchema = pg ? '__mj_bizappstasks' : '__mj_BizAppsTasks';
    const rawTasksSchema = resolveDialectSchema(meetingEntity.SchemaName, defaultTasksSchema);
    const tasksSchema = q(pg ? rawTasksSchema.toLowerCase() : rawTasksSchema);
    const boolTrue = pg ? 'TRUE' : '1';
    const nowExpr = pg ? 'NOW()' : 'GETUTCDATE()';
    const idCol = q(meetingIdColumn);
    const safeRoleId = EscapeSQLString(readerRoleId);
    const safeMeetingEntityId = EscapeSQLString(meetingEntity.ID);
    const allowEveryone = !isAnonymousReaderRole(provider, readerRoleId);
    const rolePredicate = (alias: string): string =>
        `(${alias}.${q('PrincipalType')} = ${s('Role')} AND ${alias}.${q('PrincipalID')} = '${safeRoleId}' AND ${alias}.${q('MaxVisibilityTier')} >= 1)`;
    const broadcastPredicate = (alias: string): string =>
        allowEveryone
            ? `${alias}.${q('PrincipalType')} IN (${s('Public')}, ${s('Everyone')})`
            : `${alias}.${q('PrincipalType')} = ${s('Public')}`;
    const directPrincipalPredicate = (alias: string): string =>
        `(${broadcastPredicate(alias)} OR ${rolePredicate(alias)})`;
    const linkedPrincipalPredicate = (alias: string): string =>
        includeBroadcastLinkedGrants ? `(${broadcastPredicate(alias)} OR ${rolePredicate(alias)})` : rolePredicate(alias);

    const directGrant =
        `${idCol} IN (` +
        `SELECT rag.${q('RecordUUID')} ` +
        `FROM ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `WHERE rag.${q('EntityID')} = '${safeMeetingEntityId}' ` +
        `AND rag.${q('RecordUUID')} IS NOT NULL ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${directPrincipalPredicate('rag')})`;

    const linkedGrant =
        `${idCol} IN (` +
        `SELECT m_aud.${q('ID')} ` +
        `FROM ${tasksSchema}.${q('Meeting')} AS m_aud ` +
        `INNER JOIN ${tasksSchema}.${q('MeetingLink')} AS al ON al.${q('MeetingID')} = m_aud.${q('ID')} ` +
        `INNER JOIN ${mjSchema}.${q('Entity')} AS te ON te.${q('ID')} = al.${q('EntityID')} ` +
        `WHERE m_aud.${q('Visibility')} = ${s('Standard')} ` +
        `AND al.${q('EntityID')} IS NOT NULL ` +
        `AND (` +
        `(te.${q('RecordAccessModel')} = ${s('RecordGrant')} AND al.${q('RecordUUID')} IS NOT NULL AND (` +
        `EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `WHERE rag.${q('EntityID')} = al.${q('EntityID')} ` +
        `AND rag.${q('RecordUUID')} = al.${q('RecordUUID')} ` +
        `AND rag.${q('PropagatesToLinked')} = ${boolTrue} ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${linkedPrincipalPredicate('rag')}` +
        `) OR (` +
        `te.${q('HasContainmentClosure')} = ${boolTrue} AND EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('RecordHierarchyClosure')} AS rhc ` +
        `INNER JOIN ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `ON rag.${q('EntityID')} = rhc.${q('EntityID')} AND rag.${q('RecordUUID')} = rhc.${q('AncestorUUID')} ` +
        `WHERE rhc.${q('EntityID')} = al.${q('EntityID')} ` +
        `AND rhc.${q('InheritanceScope')} = ${s('Containment')} ` +
        `AND rhc.${q('DescendantUUID')} = al.${q('RecordUUID')} ` +
        `AND rhc.${q('Depth')} > 0 ` +
        `AND rag.${q('PropagatesToLinked')} = ${boolTrue} ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${linkedPrincipalPredicate('rag')}` +
        `)))) OR (` +
        `te.${q('RecordAccessModel')} = ${s('Catalog')} ` +
        `AND NOT EXISTS (` +
        `SELECT 1 FROM ${tasksSchema}.${q('MeetingLink')} AS al_sc ` +
        `INNER JOIN ${mjSchema}.${q('Entity')} AS te_sc ON te_sc.${q('ID')} = al_sc.${q('EntityID')} ` +
        `WHERE al_sc.${q('MeetingID')} = m_aud.${q('ID')} AND te_sc.${q('RecordAccessModel')} <> ${s('Catalog')}` +
        `) ` +
        `AND EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('EntityPermission')} AS ep ` +
        `WHERE ep.${q('EntityID')} = al.${q('EntityID')} ` +
        `AND ep.${q('RoleID')} = '${safeRoleId}' ` +
        `AND ep.${q('CanRead')} = ${boolTrue} ` +
        `AND (ep.${q('Type')} IS NULL OR ep.${q('Type')} <> ${s('Deny')})` +
        `) ` +
        `AND NOT EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('EntityPermission')} AS epd ` +
        `WHERE epd.${q('EntityID')} = al.${q('EntityID')} ` +
        `AND epd.${q('RoleID')} = '${safeRoleId}' ` +
        `AND epd.${q('CanRead')} = ${boolTrue} ` +
        `AND epd.${q('Type')} = ${s('Deny')}` +
        `)` +
        `)))`;

    return `(${directGrant} OR ${linkedGrant})`;
}

/**
 * H-02 (Round 9): Database-enforced `ReaderRoleID`-only SQL audience predicate for
 * `MJ_BizApps_Tasks: Meeting Links`, mirroring `Tasks: Visible Meeting Links` verbatim by
 * evaluating THIS link row's own `EntityID` + `RecordUUID` (never substituting a sibling link
 * on the same meeting!).
 */
export function BuildMeetingLinkRoleAudienceSqlClause(
    provider: IMetadataProvider,
    meetingEntity: EntityInfo,
    readerRoleId: string,
): string | null {
    if (!IsValidUUID(readerRoleId) || !IsValidUUID(meetingEntity.ID)) {
        return null;
    }
    const pg = isPostgresProvider(provider);
    const q = (ident: string): string => (pg ? `"${ident}"` : `[${ident}]`);
    const s = (val: string): string => (pg ? `'${EscapeSQLString(val)}'` : `N'${EscapeSQLString(val)}'`);
    const mjSchema = q(resolveMjCoreSchema(provider));
    const defaultTasksSchema = pg ? '__mj_bizappstasks' : '__mj_BizAppsTasks';
    const rawTasksSchema = resolveDialectSchema(meetingEntity.SchemaName, defaultTasksSchema);
    const tasksSchema = q(pg ? rawTasksSchema.toLowerCase() : rawTasksSchema);
    const boolTrue = pg ? 'TRUE' : '1';
    const nowExpr = pg ? 'NOW()' : 'GETUTCDATE()';
    const safeRoleId = EscapeSQLString(readerRoleId);
    const safeMeetingEntityId = EscapeSQLString(meetingEntity.ID);
    const allowEveryone = !isAnonymousReaderRole(provider, readerRoleId);
    const rolePredicate = (alias: string): string =>
        `(${alias}.${q('PrincipalType')} = ${s('Role')} AND ${alias}.${q('PrincipalID')} = '${safeRoleId}' AND ${alias}.${q('MaxVisibilityTier')} >= 1)`;
    const broadcastPredicate = (alias: string): string =>
        allowEveryone
            ? `${alias}.${q('PrincipalType')} IN (${s('Public')}, ${s('Everyone')})`
            : `${alias}.${q('PrincipalType')} = ${s('Public')}`;

    const directMeetingGrant =
        `${q('MeetingID')} IN (` +
        `SELECT rag.${q('RecordUUID')} ` +
        `FROM ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `WHERE rag.${q('EntityID')} = '${safeMeetingEntityId}' ` +
        `AND rag.${q('RecordUUID')} IS NOT NULL ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND (${broadcastPredicate('rag')} OR ${rolePredicate('rag')}))`;

    const ownLinkGrant =
        `${q('ID')} IN (` +
        `SELECT ml_aud.${q('ID')} ` +
        `FROM ${tasksSchema}.${q('MeetingLink')} AS ml_aud ` +
        `INNER JOIN ${tasksSchema}.${q('Meeting')} AS m_aud ON m_aud.${q('ID')} = ml_aud.${q('MeetingID')} ` +
        `INNER JOIN ${mjSchema}.${q('Entity')} AS te ON te.${q('ID')} = ml_aud.${q('EntityID')} ` +
        `WHERE m_aud.${q('Visibility')} = ${s('Standard')} ` +
        `AND ml_aud.${q('EntityID')} IS NOT NULL ` +
        `AND (` +
        `(te.${q('RecordAccessModel')} = ${s('RecordGrant')} AND ml_aud.${q('RecordUUID')} IS NOT NULL AND (` +
        `EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `WHERE rag.${q('EntityID')} = te.${q('ID')} ` +
        `AND rag.${q('RecordUUID')} = ml_aud.${q('RecordUUID')} ` +
        `AND rag.${q('PropagatesToLinked')} = ${boolTrue} ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${rolePredicate('rag')}` +
        `) OR (` +
        `te.${q('HasContainmentClosure')} = ${boolTrue} AND EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('RecordHierarchyClosure')} AS rhc ` +
        `INNER JOIN ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `ON rag.${q('EntityID')} = rhc.${q('EntityID')} AND rag.${q('RecordUUID')} = rhc.${q('AncestorUUID')} ` +
        `WHERE rhc.${q('EntityID')} = te.${q('ID')} ` +
        `AND rhc.${q('InheritanceScope')} = ${s('Containment')} ` +
        `AND rhc.${q('DescendantUUID')} = ml_aud.${q('RecordUUID')} ` +
        `AND rhc.${q('Depth')} > 0 ` +
        `AND rag.${q('PropagatesToLinked')} = ${boolTrue} ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${rolePredicate('rag')}` +
        `)))) OR (` +
        `te.${q('RecordAccessModel')} = ${s('Catalog')} ` +
        `AND EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('EntityPermission')} AS ep ` +
        `WHERE ep.${q('EntityID')} = te.${q('ID')} ` +
        `AND ep.${q('RoleID')} = '${safeRoleId}' ` +
        `AND ep.${q('CanRead')} = ${boolTrue} ` +
        `AND (ep.${q('Type')} IS NULL OR ep.${q('Type')} <> ${s('Deny')})` +
        `) ` +
        `AND NOT EXISTS (` +
        `SELECT 1 FROM ${mjSchema}.${q('EntityPermission')} AS epd ` +
        `WHERE epd.${q('EntityID')} = te.${q('ID')} ` +
        `AND epd.${q('RoleID')} = '${safeRoleId}' ` +
        `AND epd.${q('CanRead')} = ${boolTrue} ` +
        `AND epd.${q('Type')} = ${s('Deny')}` +
        `)` +
        `)))`;

    return `(${directMeetingGrant} OR ${ownLinkGrant})`;
}

/**
 * H-05 + H-01 (Round 8): Database-enforced `ReaderRoleID`-only SQL audience predicate for
 * `MJ_BizApps_Tasks: Tasks` (and `Task Links` referencing `TaskID`), mirroring `Tasks: Visible Tasks`
 * (`Role` requires `MaxVisibilityTier >= 1`; `Public`/`Everyone` broadcast grants have no tier gate)
 * without inheriting `BuildUser`'s personal or extra-role grants.
 */
export function BuildTaskRoleAudienceSqlClause(
    provider: IMetadataProvider,
    taskEntity: EntityInfo,
    readerRoleId: string,
    taskIdColumn: 'ID' | 'TaskID',
): string | null {
    if (!IsValidUUID(readerRoleId) || !IsValidUUID(taskEntity.ID)) {
        return null;
    }
    const pg = isPostgresProvider(provider);
    const q = (ident: string): string => (pg ? `"${ident}"` : `[${ident}]`);
    const s = (val: string): string => (pg ? `'${EscapeSQLString(val)}'` : `N'${EscapeSQLString(val)}'`);
    const mjSchema = q(resolveMjCoreSchema(provider));
    const boolTrue = pg ? 'TRUE' : '1';
    const nowExpr = pg ? 'NOW()' : 'GETUTCDATE()';
    const idCol = q(taskIdColumn);
    const safeRoleId = EscapeSQLString(readerRoleId);
    const safeTaskEntityId = EscapeSQLString(taskEntity.ID);
    const allowEveryone = !isAnonymousReaderRole(provider, readerRoleId);
    const principalPredicate = (alias: string): string => {
        const broadcast = allowEveryone
            ? `${alias}.${q('PrincipalType')} IN (${s('Public')}, ${s('Everyone')})`
            : `${alias}.${q('PrincipalType')} = ${s('Public')}`;
        const role = `(${alias}.${q('PrincipalType')} = ${s('Role')} AND ${alias}.${q('PrincipalID')} = '${safeRoleId}' AND ${alias}.${q('MaxVisibilityTier')} >= 1)`;
        return `(${broadcast} OR ${role})`;
    };

    const directGrant =
        `${idCol} IN (` +
        `SELECT rag.${q('RecordUUID')} ` +
        `FROM ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `WHERE rag.${q('EntityID')} = '${safeTaskEntityId}' ` +
        `AND rag.${q('RecordUUID')} IS NOT NULL ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${principalPredicate('rag')})`;

    const containmentGrant =
        `${idCol} IN (` +
        `SELECT rhc.${q('DescendantUUID')} ` +
        `FROM ${mjSchema}.${q('RecordHierarchyClosure')} AS rhc ` +
        `INNER JOIN ${mjSchema}.${q('RecordAccessGrant')} AS rag ` +
        `ON rag.${q('EntityID')} = rhc.${q('EntityID')} AND rag.${q('RecordUUID')} = rhc.${q('AncestorUUID')} ` +
        `WHERE rhc.${q('EntityID')} = '${safeTaskEntityId}' ` +
        `AND rhc.${q('InheritanceScope')} = ${s('Containment')} ` +
        `AND rhc.${q('Depth')} > 0 ` +
        `AND rag.${q('CanRead')} = ${boolTrue} ` +
        `AND (rag.${q('ExpiresAt')} IS NULL OR rag.${q('ExpiresAt')} > ${nowExpr}) ` +
        `AND ${principalPredicate('rag')})`;

    return `(${directGrant} OR ${containmentGrant})`;
}

function addInvolvementRole(
    map: Map<string, string[]>,
    taskId: string,
    role: string,
): boolean {
    const norm = NormalizeUUID(taskId);
    let roles = map.get(norm);
    const isNew = !roles;
    if (!roles) {
        roles = [];
        map.set(norm, roles);
    }
    if (!roles.includes(role)) {
        roles.push(role);
    }
    return isNew;
}

function buildInvolvementLabel(
    roles: readonly string[] | undefined,
    isPersonTarget: boolean,
    fields: Record<string, unknown>,
    targetRecordId: string,
): string {
    const labels: string[] = [];
    if (roles) {
        for (const r of roles) {
            if (!labels.includes(r)) {
                labels.push(r);
            }
        }
    }
    if (isPersonTarget) {
        const createdBy = nonEmptyString(fields['CreatedByPersonID']);
        if (createdBy && UUIDsEqual(createdBy, targetRecordId) && !labels.includes('Creator')) {
            labels.push('Creator');
        }
    } else {
        const orgId = nonEmptyString(fields['OrganizationID']);
        if (orgId && UUIDsEqual(orgId, targetRecordId) && !labels.includes('Organization')) {
            labels.push('Organization');
        }
    }
    if (labels.length === 0) {
        return isPersonTarget ? 'Associated' : 'Organization';
    }
    return labels.join(', ');
}

function computePriorityRank(priority: string | null): number {
    switch (priority?.toLowerCase()) {
        case 'critical':
            return 0;
        case 'high':
            return 1;
        case 'medium':
            return 2;
        case 'low':
            return 3;
        default:
            return 4;
    }
}

function isDisplayFieldAllowed(fieldName: string, allowedFields: readonly string[]): boolean {
    if (!allowedFields || allowedFields.length === 0) {
        return true;
    }
    const target = fieldName.trim().toLowerCase();
    return allowedFields.some((f) => f.trim().toLowerCase() === target);
}

function chunkIds(
    ids: readonly string[],
    chunkSize: number,
    context: RecordDigestCollectionContextLike,
    state: CollectionState,
): string[][] {
    const safeSize = Math.max(1, Math.floor(chunkSize));
    const chunks: string[][] = [];
    for (let i = 0; i < ids.length; i += safeSize) {
        if (isDeadlineExpired(context)) {
            state.timeExpired = true;
            break;
        }
        chunks.push(ids.slice(i, i + safeSize));
    }
    return chunks;
}

/**
 * Collects open and active `MJ_BizApps_Tasks: Tasks` for a target `MJ_BizApps_Common: People`
 * or `MJ_BizApps_Common: Organizations` record under strict builder ∩ audience RLS/FLS,
 * `HideAssigneeIdentity` privacy, `Visibility <> 'Private'` filtering, cumulative
 * examined-record budgets, deterministic cross-dialect ordering, and centralized deadline
 * enforcement.
 */
export class TasksPartyOpenDigestProvider implements RecordDigestSourceProviderContract {
    public readonly ProviderKey = TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN;
    public readonly ProviderVersion = '1.0.0';
    public readonly SupportedKinds = ['Plugin'] as const;

    public ValidateConfiguration(source: RecordDigestTypeSourceLike): RecordDigestSourceValidationResultLike {
        const parsed = parseAndValidateConfig(source);
        return { Valid: parsed.Valid, Errors: parsed.Errors };
    }

    public async Estimate(context: RecordDigestCollectionContextLike): Promise<RecordDigestSourceEstimateLike> {
        const budget = resolveEffectiveBudget(context);
        return { EstimatedCostUSD: 0, EstimatedRecords: budget.SourceCap, MaxPossibleCostUSD: 0 };
    }

    public async Collect(context: RecordDigestCollectionContextLike): Promise<RecordDigestCollectionResultLike> {
        const configOutcome = parseAndValidateConfig(context.Source);
        if (!configOutcome.Valid) {
            throw new Error(configOutcome.Errors.join(' '));
        }
        const config = configOutcome.Config;

        const exclusions = createExclusionPolicy(context.Profile);
        if (
            !IsValidUUID(context.TargetRecordID) ||
            exclusions.isRecordExcluded(context.TargetRecordID) ||
            exclusions.isEntityExcluded(context.TargetEntityName)
        ) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        const expectedEntity = config.partyEntityName || context.TargetEntityName;
        const normalizedTarget = context.TargetEntityName.trim().toLowerCase();
        if (
            !SUPPORTED_PARTY_ENTITIES.has(normalizedTarget) ||
            !isSupportedTargetEntity(context.TargetEntityName, expectedEntity)
        ) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        const cutoffEpochMs = parseCutoffEpochMs(context.Profile.KnowledgeCutoffISO, context.Source.SourceKey);

        const budget = resolveEffectiveBudget(context);
        if (budget.LimitHit || budget.SourceCap <= 0) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0, LimitHit: budget.LimitHit };
        }

        const security = createEffectiveSecurityContext(context);
        if (!security) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        if (exclusions.isEntityExcluded(ENTITY_TASKS)) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }
        const taskEntity = resolveReadableEntity(context.Provider, ENTITY_TASKS, security);
        if (!taskEntity) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        const isPersonTarget = normalizedTarget === ENTITY_PEOPLE.toLowerCase();
        const targetEntity = context.Provider.EntityByName(context.TargetEntityName) ?? null;
        const assignEntity = isPersonTarget && targetEntity && !exclusions.isEntityExcluded(ENTITY_TASK_ASSIGNMENTS)
            ? resolveReadableEntity(context.Provider, ENTITY_TASK_ASSIGNMENTS, security)
            : null;
        const linkEntity = targetEntity && !exclusions.isEntityExcluded(ENTITY_TASK_LINKS)
            ? resolveReadableEntity(context.Provider, ENTITY_TASK_LINKS, security)
            : null;

        const revDeps = buildRevocationDependencies(context.Source, [taskEntity, assignEntity, linkEntity]);
        const state: CollectionState = { examined: 0, timeExpired: false };

        if (isDeadlineExpired(context)) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: 0,
                LimitHit: 'Time Limit',
                RevocationDependencies: revDeps,
            };
        }

        const rv = RunView.FromMetadataProvider(context.Provider);
        const safeTargetId = EscapeSQLString(context.TargetRecordID);
        const safeLowerTargetId = EscapeSQLString(NormalizeUUID(context.TargetRecordID));
        const safeTargetEntityId = targetEntity ? EscapeSQLString(targetEntity.ID) : null;
        const cutoffSql = cutoffEpochMs !== null ? EscapeSQLString(new Date(cutoffEpochMs).toISOString()) : null;

        const rolesByTask = new Map<string, string[]>();
        const discoveredTaskIds: string[] = [];

        if (isPersonTarget) {
            // H2: Reserve half of SourceCap (min 1) for discovery tables (Task Assignments + Task Links)
            // so discovery + Tasks queries share one cumulative examined-record budget.
            const discoveryBudget = Math.max(1, Math.floor(budget.SourceCap / 2));

            if (assignEntity && safeTargetEntityId && state.examined < budget.SourceCap && !state.timeExpired) {
                const linkReserve = linkEntity && discoveryBudget >= 2 ? Math.max(1, Math.floor(discoveryBudget / 3)) : 0;
                const assignMaxRows = Math.max(1, Math.min(discoveryBudget - linkReserve, budget.SourceCap - state.examined));
                const assignClauses = [
                    `AssigneeEntityID = '${safeTargetEntityId}'`,
                    `(AssigneeRecordID = '${safeTargetId}' OR LOWER(AssigneeRecordID) = '${safeLowerTargetId}')`,
                    `(HideAssigneeIdentity IS NULL OR HideAssigneeIdentity = 0)`,
                ];
                if (cutoffSql !== null) {
                    assignClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                    assignClauses.push(`(AssignedAt IS NULL OR AssignedAt <= '${cutoffSql}')`);
                }

                const assignRows = await executeBoundedQuery(rv, context, security, budget, state, {
                    EntityName: ENTITY_TASK_ASSIGNMENTS,
                    Fields: TASK_ASSIGNMENT_SELECT_FIELDS,
                    ExtraFilter: assignClauses.join(' AND '),
                    OrderBy: '__mj_UpdatedAt DESC, AssignedAt DESC, ID ASC',
                    MaxRows: assignMaxRows,
                });

                const roleFieldAllowed = isDisplayFieldAllowed('Role', context.AllowedFields);
                for (const raw of assignRows) {
                    if (isDeadlineExpired(context)) {
                        state.timeExpired = true;
                        break;
                    }
                    const rawAssignId = nonEmptyString(raw['ID']);
                    const rawTaskId = nonEmptyString(raw['TaskID']);
                    if (exclusions.isRecordExcluded(rawAssignId) || exclusions.isRecordExcluded(rawTaskId)) {
                        continue;
                    }
                    // Defensive HideAssigneeIdentity and cutoff guards on raw BEFORE FLS projection.
                    if (isTruthyBit(raw['HideAssigneeIdentity'])) {
                        continue;
                    }
                    const assignDateISO = parseDateISO(raw['__mj_UpdatedAt'] ?? raw['AssignedAt']);
                    if (isAfterCutoffMs(assignDateISO, cutoffEpochMs)) {
                        continue;
                    }
                    const projectedAssign = projectEntityRow(
                        context.Provider,
                        assignEntity,
                        raw,
                        security,
                        TASK_ASSIGNMENT_SELECT_FIELDS,
                    );
                    // M-04: Consume projected TaskID so FLS denying TaskID suppresses assignment discovery.
                    const taskId = nonEmptyString(projectedAssign['TaskID']);
                    if (!taskId || !IsValidUUID(taskId) || exclusions.isRecordExcluded(taskId)) {
                        continue;
                    }
                    const roleName = roleFieldAllowed ? nonEmptyString(projectedAssign['Role']) : null;
                    const roleLabel = roleName ? `Assigned (${roleName})` : 'Assigned';
                    if (addInvolvementRole(rolesByTask, taskId, roleLabel)) {
                        discoveredTaskIds.push(taskId);
                    }
                }
            }

            if (linkEntity && safeTargetEntityId && !state.timeExpired && state.examined < budget.SourceCap) {
                const linkMaxRows = Math.min(discoveryBudget - state.examined, budget.SourceCap - state.examined);
                if (linkMaxRows > 0) {
                    const linkClauses = [
                        `EntityID = '${safeTargetEntityId}'`,
                        `(RecordUUID = '${safeTargetId}' OR RecordID = '${safeTargetId}' OR LOWER(RecordID) = '${safeLowerTargetId}')`,
                    ];
                    if (cutoffSql !== null) {
                        linkClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                    }

                    const linkRows = await executeBoundedQuery(rv, context, security, budget, state, {
                        EntityName: ENTITY_TASK_LINKS,
                        Fields: TASK_LINK_SELECT_FIELDS,
                        ExtraFilter: linkClauses.join(' AND '),
                        OrderBy: '__mj_UpdatedAt DESC, __mj_CreatedAt DESC, ID ASC',
                        MaxRows: linkMaxRows,
                    });

                    for (const raw of linkRows) {
                        if (isDeadlineExpired(context)) {
                            state.timeExpired = true;
                            break;
                        }
                        const rawLinkId = nonEmptyString(raw['ID']);
                        const rawTaskId = nonEmptyString(raw['TaskID']);
                        if (exclusions.isRecordExcluded(rawLinkId) || exclusions.isRecordExcluded(rawTaskId)) {
                            continue;
                        }
                        const linkDateISO = parseDateISO(raw['__mj_UpdatedAt']);
                        if (isAfterCutoffMs(linkDateISO, cutoffEpochMs)) {
                            continue;
                        }
                        // M-04: Consume projected TaskID so FLS denying TaskID suppresses link discovery.
                        const projectedLink = projectEntityRow(
                            context.Provider,
                            linkEntity,
                            raw,
                            security,
                            TASK_LINK_SELECT_FIELDS,
                        );
                        const taskId = nonEmptyString(projectedLink['TaskID']);
                        if (!taskId || !IsValidUUID(taskId) || exclusions.isRecordExcluded(taskId)) {
                            continue;
                        }
                        if (addInvolvementRole(rolesByTask, taskId, 'Linked')) {
                            discoveredTaskIds.push(taskId);
                        }
                    }
                }
            }
        } else if (linkEntity && safeTargetEntityId && budget.SourceCap >= 2 && state.examined < budget.SourceCap && !state.timeExpired) {
            // Organizations have direct OrganizationID on Tasks; reserve up to 1/3 of SourceCap for Task Links.
            const linkMaxRows = Math.max(1, Math.floor(budget.SourceCap / 3));
            const linkClauses = [
                `EntityID = '${safeTargetEntityId}'`,
                `(RecordUUID = '${safeTargetId}' OR RecordID = '${safeTargetId}' OR LOWER(RecordID) = '${safeLowerTargetId}')`,
            ];
            if (cutoffSql !== null) {
                linkClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
            }

            const linkRows = await executeBoundedQuery(rv, context, security, budget, state, {
                EntityName: ENTITY_TASK_LINKS,
                Fields: TASK_LINK_SELECT_FIELDS,
                ExtraFilter: linkClauses.join(' AND '),
                OrderBy: '__mj_UpdatedAt DESC, __mj_CreatedAt DESC, ID ASC',
                MaxRows: linkMaxRows,
            });

            for (const raw of linkRows) {
                if (isDeadlineExpired(context)) {
                    state.timeExpired = true;
                    break;
                }
                const rawLinkId = nonEmptyString(raw['ID']);
                const rawTaskId = nonEmptyString(raw['TaskID']);
                if (exclusions.isRecordExcluded(rawLinkId) || exclusions.isRecordExcluded(rawTaskId)) {
                    continue;
                }
                const linkDateISO = parseDateISO(raw['__mj_UpdatedAt']);
                if (isAfterCutoffMs(linkDateISO, cutoffEpochMs)) {
                    continue;
                }
                // M-04: Consume projected TaskID so FLS denying TaskID suppresses link discovery.
                const projectedLink = projectEntityRow(
                    context.Provider,
                    linkEntity,
                    raw,
                    security,
                    TASK_LINK_SELECT_FIELDS,
                );
                const taskId = nonEmptyString(projectedLink['TaskID']);
                if (!taskId || !IsValidUUID(taskId) || exclusions.isRecordExcluded(taskId)) {
                    continue;
                }
                if (addInvolvementRole(rolesByTask, taskId, 'Linked')) {
                    discoveredTaskIds.push(taskId);
                }
            }
        }

        // M-02: Refresh deadline before early discovery-budget return so exact-deadline completion returns Time Limit.
        if (!state.timeExpired && isDeadlineExpired(context)) {
            state.timeExpired = true;
        }
        if (state.timeExpired || budget.SourceCap - state.examined <= 0) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: state.examined,
                LimitHit: resolvePostCollectionLimitHit(state.timeExpired, state.examined, budget),
                RevocationDependencies: revDeps,
            };
        }

        const excludePrivate = config.excludePrivateVisibility;
        const includeOverdueFlag = config.includeOverdueFlag;
        const referenceNowMs = cutoffEpochMs ?? Date.now();
        const excludeOrganizationsEntity = exclusions.isEntityExcluded(ENTITY_ORGANIZATIONS);
        const sqlChunkLimit = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.SqlInClauseChunkSize;
        const idChunks = chunkIds(discoveredTaskIds, sqlChunkLimit, context, state);

        const baseClauses: string[] = [`Status NOT IN ('Completed', 'Cancelled')`];
        if (excludePrivate) {
            baseClauses.push(`(Visibility IS NULL OR Visibility <> 'Private')`);
        }
        if (cutoffSql !== null) {
            baseClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
        }

        // M-07 + M-09: Chunk discovered task IDs across bounded queries and select dated tasks
        // before undated tasks so SQL Server (NULLS FIRST) and PostgreSQL (NULLS LAST) always
        // return identical highest-urgency evidence sets with deterministic ID tie-breaking.
        const partyFilterBatches: string[] = [];
        if (!state.timeExpired) {
            if (idChunks.length === 0) {
                partyFilterBatches.push(buildPartyTasksFilter(isPersonTarget, safeTargetId, []));
            } else {
                partyFilterBatches.push(buildPartyTasksFilter(isPersonTarget, safeTargetId, idChunks[0]));
                for (let c = 1; c < idChunks.length; c++) {
                    if (isDeadlineExpired(context)) {
                        state.timeExpired = true;
                        break;
                    }
                    const inClause = idChunks[c].map((id) => `'${EscapeSQLString(id)}'`).join(',');
                    partyFilterBatches.push(`ID IN (${inClause})`);
                }
            }
        }

        const seenTaskIds = new Set<string>();
        const collectedRawTasks: Record<string, unknown>[] = [];

        // Pass 1: Dated open tasks (`DueAt IS NOT NULL`) — identical ordering on SQL Server & PostgreSQL
        for (const partyFilter of partyFilterBatches) {
            if (state.timeExpired || state.examined >= budget.SourceCap) {
                break;
            }
            const remaining = budget.SourceCap - state.examined;
            const rows = await executeBoundedQuery(rv, context, security, budget, state, {
                EntityName: ENTITY_TASKS,
                Fields: TASK_DIGEST_SELECT_FIELDS,
                ExtraFilter: [partyFilter, ...baseClauses, 'DueAt IS NOT NULL'].join(' AND '),
                OrderBy: 'DueAt ASC, __mj_UpdatedAt DESC, ID ASC',
                MaxRows: remaining,
            });
            for (const row of rows) {
                if (isDeadlineExpired(context)) {
                    state.timeExpired = true;
                    break;
                }
                const tid = nonEmptyString(row['ID']);
                if (!tid) {
                    continue;
                }
                const norm = IsValidUUID(tid) ? NormalizeUUID(tid) : tid.toLowerCase();
                if (!seenTaskIds.has(norm)) {
                    seenTaskIds.add(norm);
                    collectedRawTasks.push(row);
                }
            }
        }

        // Pass 2: Undated open tasks (`DueAt IS NULL`) — only if budget remains after dated tasks
        for (const partyFilter of partyFilterBatches) {
            if (state.timeExpired || state.examined >= budget.SourceCap) {
                break;
            }
            const remaining = budget.SourceCap - state.examined;
            const rows = await executeBoundedQuery(rv, context, security, budget, state, {
                EntityName: ENTITY_TASKS,
                Fields: TASK_DIGEST_SELECT_FIELDS,
                ExtraFilter: [partyFilter, ...baseClauses, 'DueAt IS NULL'].join(' AND '),
                OrderBy: '__mj_UpdatedAt DESC, ID ASC',
                MaxRows: remaining,
            });
            for (const row of rows) {
                if (isDeadlineExpired(context)) {
                    state.timeExpired = true;
                    break;
                }
                const tid = nonEmptyString(row['ID']);
                if (!tid) {
                    continue;
                }
                const norm = IsValidUUID(tid) ? NormalizeUUID(tid) : tid.toLowerCase();
                if (!seenTaskIds.has(norm)) {
                    seenTaskIds.add(norm);
                    collectedRawTasks.push(row);
                }
            }
        }

        if (state.timeExpired) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: state.examined,
                LimitHit: 'Time Limit',
                RevocationDependencies: revDeps,
            };
        }

        const observedAtISO = new Date().toISOString();
        const titleMaxChars = resolveTitleMaxChars();
        const accessRuleLabel = excludePrivate
            ? 'BizApps Tasks Open Task (Non-Private, RLS + FLS)'
            : 'BizApps Tasks Open Task (RLS + FLS)';
        const rankedEvidence: Array<{
            item: RecordDigestEvidenceItemLike;
            isOverdue: boolean;
            dueMs: number;
            priorityRank: number;
        }> = [];

        for (const raw of collectedRawTasks) {
            if (isDeadlineExpired(context)) {
                state.timeExpired = true;
                break;
            }

            const taskId = nonEmptyString(raw['ID']);
            if (!taskId || exclusions.isRecordExcluded(taskId)) {
                continue;
            }
            const rawOrgId = nonEmptyString(raw['OrganizationID']);
            if (rawOrgId && !UUIDsEqual(rawOrgId, context.TargetRecordID) && exclusions.isRecordExcluded(rawOrgId)) {
                continue;
            }
            const rawCreatorId = nonEmptyString(raw['CreatedByPersonID']);
            if (rawCreatorId && !UUIDsEqual(rawCreatorId, context.TargetRecordID) && exclusions.isRecordExcluded(rawCreatorId)) {
                continue;
            }
            // Enforce terminal-status, private-visibility, and cutoff guards BEFORE FLS projection
            // so denying Status, Visibility, or __mj_UpdatedAt via FLS can never bypass policy.
            if (isTerminalTaskStatus(raw['Status'])) {
                continue;
            }
            if (excludePrivate && nonEmptyString(raw['Visibility'])?.toLowerCase() === 'private') {
                continue;
            }
            const rawSourceDateISO = parseDateISO(raw['__mj_UpdatedAt'] ?? raw['StartedAt']);
            if (isAfterCutoffMs(rawSourceDateISO, cutoffEpochMs)) {
                continue;
            }

            const fields = projectEntityRow(
                context.Provider,
                taskEntity,
                raw,
                security,
                context.AllowedFields,
            );
            const hasReadableNonIdField = Object.keys(fields).some((k) => k.toLowerCase() !== 'id');
            if (!hasReadableNonIdField) {
                continue;
            }

            const sourceDateISO = parseDateISO(fields['__mj_UpdatedAt'] ?? fields['StartedAt']);
            const name = nonEmptyString(fields['Name']) ?? 'Untitled Task';
            const taskType = nonEmptyString(fields['Type']);
            // M-04: Never synthesize a default status when Status is stripped by FLS/AllowedFields.
            const status = nonEmptyString(fields['Status']);
            const priority = nonEmptyString(fields['Priority']);
            const dueISO = parseDateISO(fields['DueAt']);
            const dueMs = dueISO ? Date.parse(dueISO) : Number.POSITIVE_INFINITY;
            const isOverdue = includeOverdueFlag && Number.isFinite(dueMs) && dueMs < referenceNowMs;
            const overdueDays = isOverdue ? Math.floor((referenceNowMs - dueMs) / MS_PER_DAY) : 0;

            const pctRaw = fields['PercentComplete'];
            const pctNum = pctRaw != null && pctRaw !== '' ? Number(pctRaw) : null;
            const percentComplete = pctNum !== null && Number.isFinite(pctNum) ? Math.round(pctNum) : null;
            const blockedReason = nonEmptyString(fields['BlockedReason']);
            const healthStatus = nonEmptyString(fields['HealthStatus']);
            const slaBreached = formatSlaBreachedValue(fields['IsSLABreached']);
            const slaRiskBand = nonEmptyString(fields['PredictedSLARiskBand']);
            const slaProbRaw = fields['PredictedSLABreachProbability'];
            const slaProbNum = slaProbRaw != null && slaProbRaw !== '' ? Number(slaProbRaw) : null;
            const description = nonEmptyString(fields['Description']);
            // M-05: Fail closed if ExcludedRecordIDs is non-empty and RunView FLS stripped OrganizationID,
            // preventing an excluded organization's display name from leaking when its ID could not be checked.
            const canVerifyOrganizationExclusion =
                exclusions.excludedRecordIds.size === 0 || rawOrgId !== null;
            const organization = excludeOrganizationsEntity || !canVerifyOrganizationExclusion
                ? null
                : nonEmptyString(fields['Organization']);

            const roles = rolesByTask.get(NormalizeUUID(taskId));
            const involvementLabel = buildInvolvementLabel(roles, isPersonTarget, fields, context.TargetRecordID);

            const parts: string[] = [
                `${taskType ? `${taskType} task` : 'Task'} (${involvementLabel})`,
            ];
            if (status) parts.push(`status: ${status}`);
            if (priority) parts.push(`priority: ${priority}`);
            if (dueISO) {
                const dueDateLabel = formatIsoDateOnly(dueISO);
                if (isOverdue) {
                    parts.push(`due: ${dueDateLabel} [OVERDUE${overdueDays > 0 ? ` by ${overdueDays}d` : ''}]`);
                } else {
                    parts.push(`due: ${dueDateLabel}`);
                }
            }
            if (percentComplete !== null) parts.push(`progress: ${percentComplete}%`);
            if (healthStatus) parts.push(`health: ${healthStatus}`);
            if (blockedReason) parts.push(`blocked: ${blockedReason}`);
            if (slaBreached) parts.push(`SLA: ${slaBreached}`);
            if (slaRiskBand) {
                const probSuffix = slaProbNum !== null && Number.isFinite(slaProbNum)
                    ? ` (${Math.round(slaProbNum * 100)}%)`
                    : '';
                parts.push(`SLA risk: ${slaRiskBand}${probSuffix}`);
            }
            if (organization && isPersonTarget) parts.push(`organization: ${organization}`);
            if (description) parts.push(`summary: ${description}`);

            const excerpt = SanitizeDigestEvidenceText(parts.join('; '));
            if (!excerpt) {
                continue;
            }
            const locator = `${ENTITY_TASKS}:${taskId}`;
            const titlePrefix = isOverdue ? '[OVERDUE] ' : '';
            const evidenceItem: RecordDigestEvidenceItemLike = {
                EvidenceID: `${context.Source.SourceKey}:${taskId}`,
                SourceKey: context.Source.SourceKey,
                SourceKind: context.Source.Kind,
                OwnerApp: context.Source.OwnerApp || TASKS_DIGEST_OWNER_APP,
                SourceEntityID: taskEntity.ID,
                SourceEntityName: taskEntity.Name,
                SourceRecordID: taskId,
                EvidenceLocator: locator,
                Title: SanitizeDigestEvidenceText(`${titlePrefix}${name}`, titleMaxChars),
                ExcerptText: excerpt,
                SourceDateISO: sourceDateISO,
                ObservedAtISO: observedAtISO,
                TrustTier: context.Source.TrustTier,
                IdentityStatus: 'Internal',
                ConfidenceScore: 1.0,
                AccessRuleLabel: accessRuleLabel,
                ContentFingerprint: computeContentFingerprint(locator, excerpt, sourceDateISO),
                Metadata: {
                    Involvement: involvementLabel,
                    Status: status,
                    Priority: priority,
                    DueAtISO: dueISO,
                    IsOverdue: isOverdue,
                    OverdueDays: isOverdue ? overdueDays : 0,
                    PercentComplete: percentComplete,
                    HealthStatus: healthStatus,
                    IsSLABreached: slaBreached,
                    PredictedSLARiskBand: slaRiskBand,
                },
            };

            // M-02: Re-check deadline after text sanitization & fingerprinting before emitting.
            if (isDeadlineExpired(context)) {
                state.timeExpired = true;
                break;
            }

            rankedEvidence.push({
                item: evidenceItem,
                isOverdue,
                dueMs,
                priorityRank: computePriorityRank(priority),
            });
        }

        if (!state.timeExpired && isDeadlineExpired(context)) {
            state.timeExpired = true;
        }

        if (!state.timeExpired) {
            rankedEvidence.sort((a, b) => {
                if (a.isOverdue !== b.isOverdue) {
                    return a.isOverdue ? -1 : 1;
                }
                if (a.dueMs !== b.dueMs) {
                    return a.dueMs - b.dueMs;
                }
                if (a.priorityRank !== b.priorityRank) {
                    return a.priorityRank - b.priorityRank;
                }
                return a.item.EvidenceID.localeCompare(b.item.EvidenceID);
            });
        }

        if (!state.timeExpired && isDeadlineExpired(context)) {
            state.timeExpired = true;
        }

        return {
            Evidence: rankedEvidence.map((entry) => entry.item),
            HeldCandidates: [],
            CostUSD: 0,
            RecordsExamined: state.examined,
            LimitHit: resolvePostCollectionLimitHit(state.timeExpired, state.examined, budget),
            RevocationDependencies: revDeps,
        };
    }
}

function buildPartyTasksFilter(
    isPersonTarget: boolean,
    safeTargetId: string,
    discoveredTaskIds: readonly string[],
): string {
    const directClause = isPersonTarget
        ? `CreatedByPersonID = '${safeTargetId}'`
        : `OrganizationID = '${safeTargetId}'`;
    if (discoveredTaskIds.length === 0) {
        return directClause;
    }
    const inClause = discoveredTaskIds.map((id) => `'${EscapeSQLString(id)}'`).join(',');
    return `(ID IN (${inClause}) OR ${directClause})`;
}

interface ParsedTasksPartyMeetingsConfig {
    partyEntityName?: string;
    excludePrivateVisibility: boolean;
    includeNotes: boolean;
    includeDecisions: boolean;
    includeFollowUpTasks: boolean;
}

function parseAndValidateMeetingsConfig(source: RecordDigestTypeSourceLike): {
    Valid: boolean;
    Errors: string[];
    Config: ParsedTasksPartyMeetingsConfig;
} {
    const errors: string[] = [];
    const defaults: ParsedTasksPartyMeetingsConfig = {
        excludePrivateVisibility: true,
        includeNotes: true,
        includeDecisions: true,
        includeFollowUpTasks: true,
    };
    const obj = parsePlainObjectConfig(source.ConfigurationJSON);
    if (!obj) {
        errors.push(`Source '${source.SourceKey}' ConfigurationJSON must be a JSON object.`);
        return { Valid: false, Errors: errors, Config: defaults };
    }
    const allowedKeys = new Set([
        'partyEntityName',
        'excludePrivateVisibility',
        'includeNotes',
        'includeDecisions',
        'includeFollowUpTasks',
    ]);
    for (const [k, v] of Object.entries(obj)) {
        if (!allowedKeys.has(k)) {
            errors.push(`Source '${source.SourceKey}' has unsupported configuration key '${k}'.`);
            continue;
        }
        if (k === 'partyEntityName') {
            if (typeof v !== 'string' || v.trim().length === 0) {
                errors.push(`Source '${source.SourceKey}' partyEntityName must be a non-empty string.`);
            } else if (!SUPPORTED_PARTY_ENTITIES.has(v.trim().toLowerCase())) {
                errors.push(
                    `Source '${source.SourceKey}' partyEntityName '${v}' must be '${ENTITY_PEOPLE}' or '${ENTITY_ORGANIZATIONS}'.`,
                );
            } else {
                defaults.partyEntityName = v.trim();
            }
        } else if (k === 'excludePrivateVisibility') {
            if (typeof v !== 'boolean') {
                errors.push(`Source '${source.SourceKey}' configuration 'excludePrivateVisibility' must be a boolean.`);
            } else if (!v) {
                errors.push(
                    `Source '${source.SourceKey}' requires 'excludePrivateVisibility' to remain true; Private meetings and Private tasks cannot be exposed in party digests.`,
                );
            } else {
                defaults.excludePrivateVisibility = true;
            }
        } else if (k === 'includeNotes') {
            if (typeof v !== 'boolean') {
                errors.push(`Source '${source.SourceKey}' configuration 'includeNotes' must be a boolean.`);
            } else {
                defaults.includeNotes = v;
            }
        } else if (k === 'includeDecisions') {
            if (typeof v !== 'boolean') {
                errors.push(`Source '${source.SourceKey}' configuration 'includeDecisions' must be a boolean.`);
            } else {
                defaults.includeDecisions = v;
            }
        } else if (k === 'includeFollowUpTasks') {
            if (typeof v !== 'boolean') {
                errors.push(`Source '${source.SourceKey}' configuration 'includeFollowUpTasks' must be a boolean.`);
            } else {
                defaults.includeFollowUpTasks = v;
            }
        }
    }
    return { Valid: errors.length === 0, Errors: errors, Config: defaults };
}

function buildPartyMeetingsFilter(
    isPersonTarget: boolean,
    safeTargetId: string,
    discoveredMeetingIds: readonly string[],
): string | null {
    if (isPersonTarget) {
        const directClause = `(OrganizerPersonID = '${safeTargetId}' OR CreatedByPersonID = '${safeTargetId}')`;
        if (discoveredMeetingIds.length === 0) {
            return directClause;
        }
        const inClause = discoveredMeetingIds.map((id) => `'${EscapeSQLString(id)}'`).join(',');
        return `(ID IN (${inClause}) OR ${directClause})`;
    }
    if (discoveredMeetingIds.length === 0) {
        return null;
    }
    const inClause = discoveredMeetingIds.map((id) => `'${EscapeSQLString(id)}'`).join(',');
    return `ID IN (${inClause})`;
}

/**
 * Collects non-private `MJ_BizApps_Tasks: Meetings` for a target `MJ_BizApps_Common: People`
 * or `MJ_BizApps_Common: Organizations` record under strict builder ∩ audience RLS/FLS,
 * enriching each meeting with `Scope = 'Shared'` `Meeting Notes`, `Scope = 'Shared'` non-revoked
 * `Meeting Decisions`, and non-private linked follow-up `Tasks` (via `Task Links`).
 *
 * Never exposes `Visibility = 'Private'` meetings or `Scope = 'Private'` attendee notes/decisions.
 */
export class TasksPartyMeetingsDigestProvider implements RecordDigestSourceProviderContract {
    public readonly ProviderKey = TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS;
    public readonly ProviderVersion = '1.0.0';
    public readonly SupportedKinds = ['Plugin'] as const;

    public ValidateConfiguration(source: RecordDigestTypeSourceLike): RecordDigestSourceValidationResultLike {
        const parsed = parseAndValidateMeetingsConfig(source);
        return { Valid: parsed.Valid, Errors: parsed.Errors };
    }

    public async Estimate(context: RecordDigestCollectionContextLike): Promise<RecordDigestSourceEstimateLike> {
        const budget = resolveEffectiveBudget(context);
        return { EstimatedCostUSD: 0, EstimatedRecords: budget.SourceCap, MaxPossibleCostUSD: 0 };
    }

    public async Collect(context: RecordDigestCollectionContextLike): Promise<RecordDigestCollectionResultLike> {
        const configOutcome = parseAndValidateMeetingsConfig(context.Source);
        if (!configOutcome.Valid) {
            throw new Error(configOutcome.Errors.join(' '));
        }
        const config = configOutcome.Config;

        const exclusions = createExclusionPolicy(context.Profile);
        if (
            !IsValidUUID(context.TargetRecordID) ||
            exclusions.isRecordExcluded(context.TargetRecordID) ||
            exclusions.isEntityExcluded(context.TargetEntityName)
        ) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        const expectedEntity = config.partyEntityName || context.TargetEntityName;
        const normalizedTarget = context.TargetEntityName.trim().toLowerCase();
        if (
            !SUPPORTED_PARTY_ENTITIES.has(normalizedTarget) ||
            !isSupportedTargetEntity(context.TargetEntityName, expectedEntity)
        ) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        const cutoffEpochMs = parseCutoffEpochMs(context.Profile.KnowledgeCutoffISO, context.Source.SourceKey);
        const budget = resolveEffectiveBudget(context);
        if (budget.LimitHit || budget.SourceCap <= 0) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0, LimitHit: budget.LimitHit };
        }

        // H1 + M-07: Use MJ's canonical `createEffectiveSecurityContext(context)` so audience SQL RLS
        // resolves real persisted `UserRole` / `vwUserEffectivePrincipals` membership (never a synthetic
        // zero-UUID user absent from `__mj.UserRole`), combined with unconditional `Visibility = 'Standard'`,
        // `Scope = 'Shared'`, `Status = 'Confirmed'`, and explicit builder RLS intersection across all
        // seven entities (Meetings, Attendees, Meeting Links, Notes, Decisions, Task Links, Tasks)!
        const security = createEffectiveSecurityContext(context);
        if (!security) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        if (exclusions.isEntityExcluded(ENTITY_MEETINGS)) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }
        const meetingEntity = resolveReadableEntity(context.Provider, ENTITY_MEETINGS, security);
        if (!meetingEntity) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0 };
        }

        const isPersonTarget = normalizedTarget === ENTITY_PEOPLE.toLowerCase();
        const targetEntity = context.Provider.EntityByName(context.TargetEntityName) ?? null;
        const attendeeEntity =
            isPersonTarget && !exclusions.isEntityExcluded(ENTITY_MEETING_ATTENDEES)
                ? resolveReadableEntity(context.Provider, ENTITY_MEETING_ATTENDEES, security)
                : null;
        const meetingLinkEntity =
            targetEntity && !exclusions.isEntityExcluded(ENTITY_MEETING_LINKS)
                ? resolveReadableEntity(context.Provider, ENTITY_MEETING_LINKS, security)
                : null;
        const noteEntity =
            config.includeNotes && !exclusions.isEntityExcluded(ENTITY_MEETING_NOTES)
                ? resolveReadableEntity(context.Provider, ENTITY_MEETING_NOTES, security)
                : null;
        const decisionEntity =
            config.includeDecisions && !exclusions.isEntityExcluded(ENTITY_MEETING_DECISIONS)
                ? resolveReadableEntity(context.Provider, ENTITY_MEETING_DECISIONS, security)
                : null;
        const taskLinkEntity =
            config.includeFollowUpTasks && !exclusions.isEntityExcluded(ENTITY_TASK_LINKS)
                ? resolveReadableEntity(context.Provider, ENTITY_TASK_LINKS, security)
                : null;
        const taskEntity =
            config.includeFollowUpTasks && taskLinkEntity && !exclusions.isEntityExcluded(ENTITY_TASKS)
                ? resolveReadableEntity(context.Provider, ENTITY_TASKS, security)
                : null;

        const revDeps = buildRevocationDependencies(context.Source, [
            meetingEntity,
            attendeeEntity,
            meetingLinkEntity,
            noteEntity,
            decisionEntity,
            taskLinkEntity,
            taskEntity,
        ]);
        const state: CollectionState = { examined: 0, timeExpired: false };

        if (isDeadlineExpired(context)) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: 0,
                LimitHit: 'Time Limit',
                RevocationDependencies: revDeps,
            };
        }

        // H-05: Every query runs as `BuildUser` (enforcing MJ's native `BuildUser` RLS, API-key, and
        // tenant filters) CONJOINED at the SQL `WHERE` boundary with an explicit `ReaderRoleID` audience
        // predicate (`BuildMeetingRoleAudienceSqlClause` / `BuildTaskRoleAudienceSqlClause`), so BOTH
        // `BuildUser` and strict `ReaderRoleID`-only database authorization apply in a SINGLE pass per
        // stage (zero extra-role/personal-grant leakage AND zero double-budget starvation, M-02!).
        const meetingAudienceClause = BuildMeetingRoleAudienceSqlClause(
            context.Provider,
            meetingEntity,
            context.ReaderRoleID.trim(),
            'ID',
        );
        const childMeetingAudienceClause = BuildMeetingRoleAudienceSqlClause(
            context.Provider,
            meetingEntity,
            context.ReaderRoleID.trim(),
            'MeetingID',
        );
        const meetingLinkAudienceClause = BuildMeetingLinkRoleAudienceSqlClause(
            context.Provider,
            meetingEntity,
            context.ReaderRoleID.trim(),
        );
        if (!meetingAudienceClause || !childMeetingAudienceClause || !meetingLinkAudienceClause) {
            return { Evidence: [], HeldCandidates: [], CostUSD: 0, RecordsExamined: 0, RevocationDependencies: revDeps };
        }
        const taskAudienceClause = taskEntity
            ? BuildTaskRoleAudienceSqlClause(context.Provider, taskEntity, context.ReaderRoleID.trim(), 'ID')
            : null;
        const taskLinkAudienceClause = taskEntity
            ? BuildTaskRoleAudienceSqlClause(context.Provider, taskEntity, context.ReaderRoleID.trim(), 'TaskID')
            : null;

        const dbSecurity: EffectiveSecurityContext = {
            buildUser: security.buildUser,
            audienceUser: security.audienceUser,
            queryUser: security.buildUser,
        };

        const rv = RunView.FromMetadataProvider(context.Provider);
        const safeTargetId = EscapeSQLString(context.TargetRecordID);
        const safeLowerTargetId = EscapeSQLString(NormalizeUUID(context.TargetRecordID));
        const safeTargetEntityId = targetEntity ? EscapeSQLString(targetEntity.ID) : null;
        const cutoffSql = cutoffEpochMs !== null ? EscapeSQLString(new Date(cutoffEpochMs).toISOString()) : null;

        const rolesByMeeting = new Map<string, string[]>();
        const discoveredMeetingIds: string[] = [];

        const sqlChunkLimit = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.SqlInClauseChunkSize;

        // M-02: Reserve up to 1/4 of SourceCap (min 1) for discovery so Meeting + all enrichment stages
        // fit cleanly even within the default MaxRecords = 15 budget!
        const discoveryBudget = Math.max(1, Math.floor(budget.SourceCap / 4));

        if (isPersonTarget && attendeeEntity && state.examined < budget.SourceCap && !state.timeExpired) {
            const attClauses = [`PersonID = '${safeTargetId}'`, childMeetingAudienceClause];
            if (cutoffSql !== null) {
                attClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
            }
            const attRows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                EntityName: ENTITY_MEETING_ATTENDEES,
                Fields: MEETING_ATTENDEE_DIGEST_SELECT_FIELDS,
                ExtraFilter: attClauses.join(' AND '),
                OrderBy: '__mj_UpdatedAt DESC, ID ASC',
                MaxRows: discoveryBudget,
            });
            for (const raw of attRows) {
                if (isDeadlineExpired(context)) {
                    state.timeExpired = true;
                    break;
                }
                const rawAttId = nonEmptyString(raw['ID']);
                const rawMid = nonEmptyString(raw['MeetingID']);
                if (exclusions.isRecordExcluded(rawAttId) || exclusions.isRecordExcluded(rawMid)) {
                    continue;
                }
                if (isAfterCutoffMs(parseDateISO(raw['__mj_UpdatedAt']), cutoffEpochMs)) {
                    continue;
                }
                const projectedAtt = projectEntityRow(
                    context.Provider,
                    attendeeEntity,
                    raw,
                    security,
                    MEETING_ATTENDEE_DIGEST_SELECT_FIELDS,
                );
                const meetingId = nonEmptyString(projectedAtt['MeetingID']);
                if (!meetingId || !IsValidUUID(meetingId) || exclusions.isRecordExcluded(meetingId)) {
                    continue;
                }
                const roleName = nonEmptyString(projectedAtt['Role']);
                const label = roleName ? `Attendee (${roleName})` : 'Attendee';
                if (addInvolvementRole(rolesByMeeting, meetingId, label)) {
                    discoveredMeetingIds.push(meetingId);
                }
            }
        }

        if (meetingLinkEntity && safeTargetEntityId && state.examined < budget.SourceCap && !state.timeExpired) {
            const linkBudget = isPersonTarget
                ? Math.max(0, discoveryBudget - state.examined)
                : Math.min(discoveryBudget, budget.SourceCap - state.examined);
            if (linkBudget > 0) {
                const linkClauses = [
                    `MeetingID IS NOT NULL`,
                    `EntityID = '${safeTargetEntityId}'`,
                    `(RecordUUID = '${safeTargetId}' OR RecordID = '${safeTargetId}' OR LOWER(RecordID) = '${safeLowerTargetId}')`,
                    meetingLinkAudienceClause,
                ];
                if (cutoffSql !== null) {
                    linkClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                }
                const linkRows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                    EntityName: ENTITY_MEETING_LINKS,
                    Fields: MEETING_LINK_DIGEST_SELECT_FIELDS,
                    ExtraFilter: linkClauses.join(' AND '),
                    OrderBy: '__mj_UpdatedAt DESC, ID ASC',
                    MaxRows: linkBudget,
                });
                for (const raw of linkRows) {
                    if (isDeadlineExpired(context)) {
                        state.timeExpired = true;
                        break;
                    }
                    const rawLinkId = nonEmptyString(raw['ID']);
                    const rawMid = nonEmptyString(raw['MeetingID']);
                    if (exclusions.isRecordExcluded(rawLinkId) || exclusions.isRecordExcluded(rawMid)) {
                        continue;
                    }
                    if (isAfterCutoffMs(parseDateISO(raw['__mj_UpdatedAt']), cutoffEpochMs)) {
                        continue;
                    }
                    const projectedLink = projectEntityRow(
                        context.Provider,
                        meetingLinkEntity,
                        raw,
                        security,
                        MEETING_LINK_DIGEST_SELECT_FIELDS,
                    );
                    const meetingId = nonEmptyString(projectedLink['MeetingID']);
                    if (!meetingId || !IsValidUUID(meetingId) || exclusions.isRecordExcluded(meetingId)) {
                        continue;
                    }
                    if (addInvolvementRole(rolesByMeeting, meetingId, 'Linked')) {
                        discoveredMeetingIds.push(meetingId);
                    }
                }
            }
        }

        if (!state.timeExpired && isDeadlineExpired(context)) {
            state.timeExpired = true;
        }
        if (state.timeExpired || budget.SourceCap - state.examined <= 0) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: state.examined,
                LimitHit: resolvePostCollectionLimitHit(state.timeExpired, state.examined, budget),
                RevocationDependencies: revDeps,
            };
        }

        // H2 + H-05: Unconditional Private exclusion + ReaderRoleID SQL audience clause!
        const idChunks = chunkIds(discoveredMeetingIds, sqlChunkLimit, context, state);

        const baseClauses: string[] = [`Status <> 'Draft'`, `Visibility = 'Standard'`, meetingAudienceClause];
        if (cutoffSql !== null) {
            baseClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
            baseClauses.push(`(StartsAt IS NULL OR StartsAt <= '${cutoffSql}')`);
        }

        const partyBatches: string[] = [];
        if (!state.timeExpired) {
            if (idChunks.length === 0) {
                const direct = buildPartyMeetingsFilter(isPersonTarget, safeTargetId, []);
                if (direct) partyBatches.push(direct);
            } else {
                const first = buildPartyMeetingsFilter(isPersonTarget, safeTargetId, idChunks[0]);
                if (first) partyBatches.push(first);
                for (let c = 1; c < idChunks.length; c++) {
                    if (isDeadlineExpired(context)) {
                        state.timeExpired = true;
                        break;
                    }
                    const inClause = idChunks[c].map((id) => `'${EscapeSQLString(id)}'`).join(',');
                    partyBatches.push(`ID IN (${inClause})`);
                }
            }
        }

        if (partyBatches.length === 0) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: state.examined,
                LimitHit: resolvePostCollectionLimitHit(state.timeExpired, state.examined, budget),
                RevocationDependencies: revDeps,
            };
        }

        // M-02: Reserve up to 1/3 of remaining capacity for Meetings when enrichments are enabled so
        // Notes, Decisions, Task Links, and Follow-Up Tasks each get guaranteed budget inside MaxRecords=15!
        const remainingAfterDiscovery = budget.SourceCap - state.examined;
        const hasEnrichments = Boolean(noteEntity || decisionEntity || (taskLinkEntity && taskEntity));
        const meetingsCap = hasEnrichments
            ? Math.max(1, Math.floor(remainingAfterDiscovery / 3))
            : remainingAfterDiscovery;
        const seenMeetingIds = new Set<string>();
        const authorizedMeetings: Record<string, unknown>[] = [];

        for (const partyFilter of partyBatches) {
            if (state.timeExpired || authorizedMeetings.length >= meetingsCap || state.examined >= budget.SourceCap) {
                break;
            }
            const remaining = Math.min(meetingsCap - authorizedMeetings.length, budget.SourceCap - state.examined);
            const rows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                EntityName: ENTITY_MEETINGS,
                Fields: MEETING_DIGEST_SELECT_FIELDS,
                ExtraFilter: [partyFilter, ...baseClauses].join(' AND '),
                OrderBy: 'StartsAt DESC, __mj_UpdatedAt DESC, ID ASC',
                MaxRows: remaining,
            });
            for (const row of rows) {
                if (isDeadlineExpired(context)) {
                    state.timeExpired = true;
                    break;
                }
                const mid = nonEmptyString(row['ID']);
                if (!mid || exclusions.isRecordExcluded(mid)) continue;
                // Pre-projection policy guards: Draft, fail-closed Visibility='Standard', KnowledgeCutoffISO (H2)
                if (nonEmptyString(row['Status'])?.toLowerCase() === 'draft') continue;
                if (nonEmptyString(row['Visibility'])?.toLowerCase() !== 'standard') continue;
                const rawUpdated = parseDateISO(row['__mj_UpdatedAt'] ?? row['StartsAt']);
                if (isAfterCutoffMs(rawUpdated, cutoffEpochMs)) continue;
                const norm = IsValidUUID(mid) ? NormalizeUUID(mid) : mid.toLowerCase();
                if (!seenMeetingIds.has(norm)) {
                    seenMeetingIds.add(norm);
                    authorizedMeetings.push(row);
                }
            }
        }

        if (state.timeExpired || authorizedMeetings.length === 0) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: state.examined,
                LimitHit: resolvePostCollectionLimitHit(state.timeExpired, state.examined, budget),
                RevocationDependencies: revDeps,
            };
        }

        const meetingIdList = authorizedMeetings
            .map((r) => nonEmptyString(r['ID']))
            .filter((id): id is string => Boolean(id) && IsValidUUID(id));
        const meetingChunks = chunkIds(meetingIdList, sqlChunkLimit, context, state);

        // M-02 + M8: Partition remaining examined-record capacity fairly across ALL 4 enrichment stages
        // (Notes = 1, Decisions = 1, Task Links = 1, Follow-Up Tasks = 1) so no stage can starve another!
        const remainingForEnrichments = Math.max(0, budget.SourceCap - state.examined);
        const notesSlots = noteEntity ? 1 : 0;
        const decisionsSlots = decisionEntity ? 1 : 0;
        const taskFlowSlots = taskLinkEntity && taskEntity && taskAudienceClause && taskLinkAudienceClause ? 2 : 0;
        const enabledStageSlots = notesSlots + decisionsSlots + taskFlowSlots;
        const perSlotBudget = enabledStageSlots > 0 ? Math.max(1, Math.floor(remainingForEnrichments / enabledStageSlots)) : 0;
        const notesBudget = noteEntity ? Math.min(perSlotBudget, Math.max(0, budget.SourceCap - state.examined)) : 0;
        const decisionsBudget = decisionEntity ? perSlotBudget : 0;
        const taskLinksBudget = taskFlowSlots > 0 ? perSlotBudget : 0;

        // Child enrichment 1: Shared Meeting Notes (Scope = 'Shared' on already audience+builder authorized Meetings)
        const notesByMeeting = new Map<string, Array<{ title: string | null; body: string | null; kind: string | null }>>();
        if (noteEntity && notesBudget > 0 && !state.timeExpired && state.examined < budget.SourceCap) {
            let notesUsed = 0;
            for (const chunk of meetingChunks) {
                if (state.timeExpired || notesUsed >= notesBudget || state.examined >= budget.SourceCap) break;
                const inClause = chunk.map((id) => `'${EscapeSQLString(id)}'`).join(',');
                const clauses = [`MeetingID IN (${inClause})`, `Scope = 'Shared'`, childMeetingAudienceClause];
                if (cutoffSql !== null) {
                    clauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                }
                const noteRows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                    EntityName: ENTITY_MEETING_NOTES,
                    Fields: MEETING_NOTE_DIGEST_SELECT_FIELDS,
                    ExtraFilter: clauses.join(' AND '),
                    OrderBy: 'PublishedAt DESC, __mj_UpdatedAt DESC, ID ASC',
                    MaxRows: Math.min(notesBudget - notesUsed, budget.SourceCap - state.examined),
                });
                notesUsed += noteRows.length;
                for (const raw of noteRows) {
                    if (exclusions.isRecordExcluded(nonEmptyString(raw['ID']))) continue;
                    // Strict pre-projection Scope='Shared' guard so private drafts can NEVER leak!
                    if (nonEmptyString(raw['Scope'])?.toLowerCase() !== 'shared') continue;
                    if (isAfterCutoffMs(parseDateISO(raw['__mj_UpdatedAt'] ?? raw['PublishedAt']), cutoffEpochMs)) continue;
                    const projected = projectEntityRow(context.Provider, noteEntity, raw, security, MEETING_NOTE_DIGEST_SELECT_FIELDS);
                    const mid = nonEmptyString(projected['MeetingID']);
                    if (!mid || !IsValidUUID(mid)) continue;
                    const key = NormalizeUUID(mid);
                    const list = notesByMeeting.get(key) ?? [];
                    list.push({
                        title: nonEmptyString(projected['Title']),
                        body: nonEmptyString(projected['Body']),
                        kind: nonEmptyString(projected['Kind']),
                    });
                    notesByMeeting.set(key, list);
                }
            }
        }

        // Child enrichment 2: Shared CONFIRMED Meeting Decisions (Scope = 'Shared' AND Status = 'Confirmed')
        const decisionsByMeeting = new Map<string, Array<{ title: string; status: string | null; owner: string | null }>>();
        if (decisionEntity && decisionsBudget > 0 && !state.timeExpired && state.examined < budget.SourceCap) {
            let decisionsUsed = 0;
            for (const chunk of meetingChunks) {
                if (state.timeExpired || decisionsUsed >= decisionsBudget || state.examined >= budget.SourceCap) break;
                const inClause = chunk.map((id) => `'${EscapeSQLString(id)}'`).join(',');
                const clauses = [`MeetingID IN (${inClause})`, `Scope = 'Shared'`, `Status = 'Confirmed'`, childMeetingAudienceClause];
                if (cutoffSql !== null) {
                    clauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                }
                const decRows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                    EntityName: ENTITY_MEETING_DECISIONS,
                    Fields: MEETING_DECISION_DIGEST_SELECT_FIELDS,
                    ExtraFilter: clauses.join(' AND '),
                    OrderBy: 'DecidedAt DESC, __mj_UpdatedAt DESC, ID ASC',
                    MaxRows: Math.min(decisionsBudget - decisionsUsed, budget.SourceCap - state.examined),
                });
                decisionsUsed += decRows.length;
                for (const raw of decRows) {
                    if (exclusions.isRecordExcluded(nonEmptyString(raw['ID']))) continue;
                    // Strict pre-projection Scope='Shared' and Status='Confirmed' guard (M1)!
                    if (nonEmptyString(raw['Scope'])?.toLowerCase() !== 'shared') continue;
                    if (nonEmptyString(raw['Status'])?.toLowerCase() !== 'confirmed') continue;
                    if (isAfterCutoffMs(parseDateISO(raw['__mj_UpdatedAt'] ?? raw['DecidedAt']), cutoffEpochMs)) continue;
                    const projected = projectEntityRow(context.Provider, decisionEntity, raw, security, MEETING_DECISION_DIGEST_SELECT_FIELDS);
                    const mid = nonEmptyString(projected['MeetingID']);
                    const title = nonEmptyString(projected['Title']) ?? nonEmptyString(projected['DecisionText']);
                    if (!mid || !IsValidUUID(mid) || !title) continue;
                    const key = NormalizeUUID(mid);
                    const list = decisionsByMeeting.get(key) ?? [];
                    list.push({
                        title,
                        status: nonEmptyString(projected['Status']),
                        owner: nonEmptyString(projected['OwnerPerson']),
                    });
                    decisionsByMeeting.set(key, list);
                }
            }
        }

        // Child enrichment 3: Non-private follow-up Tasks linked to these Meetings via Task Links (H-05 + M-02)
        const tasksByMeeting = new Map<string, Array<{ name: string; status: string | null; dueDate: string | null }>>();
        if (
            taskLinkEntity &&
            taskEntity &&
            taskAudienceClause &&
            taskLinkAudienceClause &&
            taskLinksBudget > 0 &&
            !state.timeExpired &&
            state.examined < budget.SourceCap
        ) {
            const safeMeetingEntityId = EscapeSQLString(meetingEntity.ID);
            const meetingIdsByTaskId = new Map<string, string[]>();
            const linkedTaskIds: string[] = [];
            const remainingForTasksFlow = budget.SourceCap - state.examined;
            const linksCap = Math.max(1, Math.floor(remainingForTasksFlow / 2));
            let linksUsed = 0;

            for (const chunk of meetingChunks) {
                if (state.timeExpired || linksUsed >= linksCap || state.examined >= budget.SourceCap) break;
                const inRaw = chunk.map((id) => `'${EscapeSQLString(id)}'`).join(',');
                const inLower = chunk.map((id) => `'${EscapeSQLString(NormalizeUUID(id))}'`).join(',');
                const linkClauses = [
                    `EntityID = '${safeMeetingEntityId}'`,
                    `(RecordUUID IN (${inRaw}) OR RecordID IN (${inRaw}) OR LOWER(RecordID) IN (${inLower}))`,
                    taskLinkAudienceClause,
                ];
                if (cutoffSql !== null) {
                    linkClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                }
                const tLinkRows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                    EntityName: ENTITY_TASK_LINKS,
                    Fields: MEETING_FOLLOWUP_TASK_LINK_FIELDS,
                    ExtraFilter: linkClauses.join(' AND '),
                    OrderBy: '__mj_UpdatedAt DESC, ID ASC',
                    MaxRows: Math.min(linksCap - linksUsed, budget.SourceCap - state.examined),
                });
                linksUsed += tLinkRows.length;
                for (const raw of tLinkRows) {
                    if (exclusions.isRecordExcluded(nonEmptyString(raw['ID']))) continue;
                    if (isAfterCutoffMs(parseDateISO(raw['__mj_UpdatedAt']), cutoffEpochMs)) continue;
                    const projected = projectEntityRow(context.Provider, taskLinkEntity, raw, security, MEETING_FOLLOWUP_TASK_LINK_FIELDS);
                    const tid = nonEmptyString(projected['TaskID']);
                    const recId = nonEmptyString(projected['RecordUUID']) ?? nonEmptyString(projected['RecordID']);
                    if (!tid || !IsValidUUID(tid) || !recId || !IsValidUUID(recId) || exclusions.isRecordExcluded(tid)) continue;
                    const normTid = NormalizeUUID(tid);
                    const normMid = NormalizeUUID(recId);
                    const list = meetingIdsByTaskId.get(normTid) ?? [];
                    if (!list.includes(normMid)) list.push(normMid);
                    meetingIdsByTaskId.set(normTid, list);
                    if (!linkedTaskIds.includes(tid)) linkedTaskIds.push(tid);
                }
            }

            if (linkedTaskIds.length > 0 && !state.timeExpired && state.examined < budget.SourceCap) {
                const taskChunks = chunkIds(linkedTaskIds, sqlChunkLimit, context, state);
                for (const chunk of taskChunks) {
                    if (state.timeExpired || state.examined >= budget.SourceCap) break;
                    const inClause = chunk.map((id) => `'${EscapeSQLString(id)}'`).join(',');
                    // H2 + H-05: Unconditional Private exclusion + ReaderRoleID SQL audience clause on follow-up Tasks
                    const taskClauses = [`ID IN (${inClause})`, `Visibility <> 'Private'`, taskAudienceClause];
                    if (cutoffSql !== null) {
                        taskClauses.push(`(__mj_UpdatedAt IS NULL OR __mj_UpdatedAt <= '${cutoffSql}')`);
                    }
                    const taskRows = await executeBoundedQuery(rv, context, dbSecurity, budget, state, {
                        EntityName: ENTITY_TASKS,
                        Fields: MEETING_FOLLOWUP_TASK_SELECT_FIELDS,
                        ExtraFilter: taskClauses.join(' AND '),
                        OrderBy: 'DueAt ASC, __mj_UpdatedAt DESC, ID ASC',
                        MaxRows: budget.SourceCap - state.examined,
                    });
                    for (const raw of taskRows) {
                        const rawTid = nonEmptyString(raw['ID']);
                        if (!rawTid || exclusions.isRecordExcluded(rawTid)) continue;
                        const vis = nonEmptyString(raw['Visibility'])?.toLowerCase();
                        if (!vis || vis === 'private') continue;
                        if (isAfterCutoffMs(parseDateISO(raw['__mj_UpdatedAt']), cutoffEpochMs)) continue;
                        const projected = projectEntityRow(context.Provider, taskEntity, raw, security, MEETING_FOLLOWUP_TASK_SELECT_FIELDS);
                        const name = nonEmptyString(projected['Name']);
                        if (!name) continue;
                        const status = nonEmptyString(projected['Status']);
                        const dueISO = parseDateISO(projected['DueAt']);
                        const dueDate = dueISO ? formatIsoDateOnly(dueISO) : null;
                        for (const normMid of meetingIdsByTaskId.get(NormalizeUUID(rawTid)) ?? []) {
                            const list = tasksByMeeting.get(normMid) ?? [];
                            list.push({ name, status, dueDate });
                            tasksByMeeting.set(normMid, list);
                        }
                    }
                }
            }
        }

        if (state.timeExpired) {
            return {
                Evidence: [],
                HeldCandidates: [],
                CostUSD: 0,
                RecordsExamined: state.examined,
                LimitHit: 'Time Limit',
                RevocationDependencies: revDeps,
            };
        }

        const observedAtISO = new Date().toISOString();
        const titleMaxChars = resolveTitleMaxChars();
        const accessRuleLabel = 'BizApps Tasks Meeting (Non-Private, Shared Notes & Confirmed Decisions Only, Builder ∩ Audience RLS + FLS)';

        const evidence: RecordDigestEvidenceItemLike[] = [];
        for (const raw of authorizedMeetings) {
            if (isDeadlineExpired(context)) {
                state.timeExpired = true;
                break;
            }
            const meetingId = nonEmptyString(raw['ID']);
            if (!meetingId || exclusions.isRecordExcluded(meetingId)) continue;

            const fields = projectEntityRow(
                context.Provider,
                meetingEntity,
                raw,
                security,
                context.AllowedFields,
            );
            const hasReadableNonIdField = Object.keys(fields).some((k) => k.toLowerCase() !== 'id');
            if (!hasReadableNonIdField) continue;

            const normMid = NormalizeUUID(meetingId);
            const name = nonEmptyString(fields['Name']) ?? 'Untitled Meeting';
            const meetingType = nonEmptyString(fields['Type']);
            const status = nonEmptyString(fields['Status']);
            const startsISO = parseDateISO(fields['StartsAt']);
            const endsISO = parseDateISO(fields['EndsAt']);
            const sourceDateISO = parseDateISO(fields['StartsAt'] ?? fields['__mj_UpdatedAt']);
            const organizer = nonEmptyString(fields['OrganizerPerson']);
            const locationType = nonEmptyString(fields['LocationType']);
            const description = nonEmptyString(fields['Description']);

            const roles = [...(rolesByMeeting.get(normMid) ?? [])];
            if (isPersonTarget) {
                const orgPersonId = nonEmptyString(fields['OrganizerPersonID']);
                if (orgPersonId && UUIDsEqual(orgPersonId, context.TargetRecordID) && !roles.includes('Organizer')) {
                    roles.unshift('Organizer');
                }
            }
            const involvement = roles.length > 0 ? roles.join(', ') : (isPersonTarget ? 'Participant' : 'Linked');

            const meetingNotes = notesByMeeting.get(normMid) ?? [];
            const meetingDecisions = decisionsByMeeting.get(normMid) ?? [];
            const followUps = tasksByMeeting.get(normMid) ?? [];

            const parts: string[] = [
                `${meetingType ? `${meetingType} meeting` : 'Meeting'} (${involvement})`,
            ];
            if (startsISO) parts.push(`date: ${formatIsoDateOnly(startsISO)}`);
            if (status) parts.push(`status: ${status}`);
            if (locationType) parts.push(`format: ${locationType}`);
            if (organizer) parts.push(`organizer: ${organizer}`);
            if (description) parts.push(`purpose: ${description}`);
            if (meetingNotes.length > 0) {
                const noteHighlights = meetingNotes
                    .map((n) => (n.title && n.body ? `${n.title}: ${n.body}` : (n.body ?? n.title ?? '')))
                    .filter((s) => s.length > 0)
                    .join(' | ');
                if (noteHighlights) parts.push(`shared notes: ${noteHighlights}`);
            }
            if (meetingDecisions.length > 0) {
                const decSummary = meetingDecisions
                    .map((d) => `${d.title}${d.status ? ` [${d.status}]` : ''}${d.owner ? ` (owner: ${d.owner})` : ''}`)
                    .join('; ');
                parts.push(`decisions: ${decSummary}`);
            }
            if (followUps.length > 0) {
                const taskSummary = followUps
                    .map((t) => `${t.name}${t.status ? ` [${t.status}]` : ''}${t.dueDate ? ` due ${t.dueDate}` : ''}`)
                    .join('; ');
                parts.push(`action items: ${taskSummary}`);
            }

            const excerpt = SanitizeDigestEvidenceText(parts.join('; '));
            if (!excerpt) continue;

            const locator = `${ENTITY_MEETINGS}:${meetingId}`;
            const item: RecordDigestEvidenceItemLike = {
                EvidenceID: `${context.Source.SourceKey}:${meetingId}`,
                SourceKey: context.Source.SourceKey,
                SourceKind: context.Source.Kind,
                OwnerApp: context.Source.OwnerApp || TASKS_DIGEST_OWNER_APP,
                SourceEntityID: meetingEntity.ID,
                SourceEntityName: meetingEntity.Name,
                SourceRecordID: meetingId,
                EvidenceLocator: locator,
                Title: SanitizeDigestEvidenceText(name, titleMaxChars),
                ExcerptText: excerpt,
                SourceDateISO: sourceDateISO,
                ObservedAtISO: observedAtISO,
                TrustTier: context.Source.TrustTier,
                IdentityStatus: 'Internal',
                ConfidenceScore: 1.0,
                AccessRuleLabel: accessRuleLabel,
                ContentFingerprint: computeContentFingerprint(locator, excerpt, sourceDateISO),
                Metadata: {
                    Involvement: involvement,
                    Status: status,
                    StartsAtISO: startsISO,
                    EndsAtISO: endsISO,
                    ICalUID: nonEmptyString(fields['ICalUID']),
                    CoreMeetingID: nonEmptyString(fields['CoreMeetingID']),
                    SchedulingBookingID: nonEmptyString(fields['SchedulingBookingID']),
                    SharedNoteCount: meetingNotes.length,
                    DecisionCount: meetingDecisions.length,
                    FollowUpTaskCount: followUps.length,
                },
            };

            if (isDeadlineExpired(context)) {
                state.timeExpired = true;
                break;
            }
            evidence.push(item);
        }

        if (!state.timeExpired && isDeadlineExpired(context)) {
            state.timeExpired = true;
        }

        return {
            Evidence: evidence,
            HeldCandidates: [],
            CostUSD: 0,
            RecordsExamined: state.examined,
            LimitHit: resolvePostCollectionLimitHit(state.timeExpired, state.examined, budget),
            RevocationDependencies: revDeps,
        };
    }
}

/** Instantiates all BizApps Tasks Record Digest source providers. */
export function CreateTasksRecordDigestProviders(): readonly RecordDigestSourceProviderContract[] {
    return [new TasksPartyOpenDigestProvider(), new TasksPartyMeetingsDigestProvider()];
}

function isRegistryLike(candidate: unknown): candidate is RecordDigestSourceProviderRegistryLike {
    return (
        typeof candidate === 'object' &&
        candidate !== null &&
        'Register' in candidate &&
        typeof (candidate as { Register: unknown }).Register === 'function'
    );
}

function getPendingProviderMap(store: Record<string, unknown>): Map<string, RecordDigestSourceProviderContract> {
    const existing = store[PENDING_PROVIDERS_GLOBAL_KEY];
    if (existing instanceof Map) {
        return existing as Map<string, RecordDigestSourceProviderContract>;
    }
    const created = new Map<string, RecordDigestSourceProviderContract>();
    store[PENDING_PROVIDERS_GLOBAL_KEY] = created;
    return created;
}

/**
 * Drains pending providers into `registry` safely:
 * - Verifies `registry` is still the active global singleton so stale microtasks never write to a replaced registry (M-01).
 * - Guards against re-entrant draining when `Register()` performs registry lookups (M-01).
 * - Deletes each pending entry before calling `Register()` and restores it only on error.
 */
function drainPendingProviders(
    store: Record<string, unknown>,
    registry: RecordDigestSourceProviderRegistryLike,
): void {
    if (store[REGISTRY_SINGLETON_GLOBAL_KEY] !== registry) {
        return;
    }
    if (DRAINING_REGISTRIES.has(registry)) {
        return;
    }
    const pending = store[PENDING_PROVIDERS_GLOBAL_KEY];
    if (!(pending instanceof Map) || pending.size === 0) {
        return;
    }
    DRAINING_REGISTRIES.add(registry);
    try {
        while (pending.size > 0 && store[REGISTRY_SINGLETON_GLOBAL_KEY] === registry) {
            const snapshot = Array.from(pending.entries());
            for (const [key, provider] of snapshot) {
                if (store[REGISTRY_SINGLETON_GLOBAL_KEY] !== registry) {
                    return;
                }
                pending.delete(key);
                try {
                    registry.Register(provider);
                } catch (err) {
                    pending.set(key, provider);
                    throw err;
                }
            }
        }
    } finally {
        DRAINING_REGISTRIES.delete(registry);
    }
}

/**
 * Installs a transparent, ES2022-class-field-safe hook on the global singleton store so
 * OpenApp providers registered BEFORE `RecordDigestSourceProviderRegistry.Instance` is first
 * constructed are drained automatically on the first lookup or microtask (H1 + M-01).
 */
function attachDeferredRegistryDrain(
    store: Record<string, unknown>,
    registry: RecordDigestSourceProviderRegistryLike,
): void {
    if (HOOKED_REGISTRIES.has(registry)) {
        return;
    }
    HOOKED_REGISTRIES.add(registry);
    const drain = (): void => {
        drainPendingProviders(store, registry);
    };
    const origGet = registry.Get?.bind(registry);
    const origHas = registry.Has?.bind(registry);
    const origList = registry.List?.bind(registry);
    const origResolve = registry.ResolveForSource?.bind(registry);

    if (origGet) {
        registry.Get = (providerKey: string) => {
            drain();
            return origGet(providerKey);
        };
    }
    if (origHas) {
        registry.Has = (providerKey: string) => {
            drain();
            return origHas(providerKey);
        };
    }
    if (origList) {
        registry.List = () => {
            drain();
            return origList();
        };
    }
    if (origResolve) {
        registry.ResolveForSource = (source: RecordDigestTypeSourceLike) => {
            drain();
            return origResolve(source);
        };
    }
    queueMicrotask(() => {
        if (store[REGISTRY_SINGLETON_GLOBAL_KEY] === registry) {
            drain();
            return;
        }
        const replacement = store[REGISTRY_SINGLETON_GLOBAL_KEY];
        if (isRegistryLike(replacement)) {
            attachDeferredRegistryDrain(store, replacement);
            drainPendingProviders(store, replacement);
        } else {
            installLateRegistryHook(store);
        }
    });
}

function installLateRegistryHook(store: Record<string, unknown>): void {
    const descriptor = Object.getOwnPropertyDescriptor(store, REGISTRY_SINGLETON_GLOBAL_KEY);
    if (store[REGISTRY_HOOK_GLOBAL_KEY] && typeof descriptor?.set === 'function') {
        return;
    }
    if (descriptor && descriptor.configurable === false) {
        return;
    }
    let currentValue: unknown = store[REGISTRY_SINGLETON_GLOBAL_KEY];
    Object.defineProperty(store, REGISTRY_SINGLETON_GLOBAL_KEY, {
        configurable: true,
        enumerable: true,
        get(): unknown {
            return currentValue;
        },
        set(nextValue: unknown): void {
            currentValue = nextValue;
            if (isRegistryLike(nextValue)) {
                // M-01: Keep the property hook installed across registry replacements so any
                // replacement registry receives deferred pending-provider draining too.
                attachDeferredRegistryDrain(store, nextValue);
            }
        },
    });
    store[REGISTRY_HOOK_GLOBAL_KEY] = true;
}

/**
 * Registers all BizApps Tasks Record Digest providers into the provided registry or the live
 * `RecordDigestSourceProviderRegistry` singleton in `GetGlobalObjectStore()`. When invoked
 * before the core registry initializes, queues the providers and hooks registry creation so
 * all providers drain automatically without startup-order sensitivity (H1).
 */
export function RegisterTasksRecordDigestProviders(
    registry?: RecordDigestSourceProviderRegistryLike,
): readonly RecordDigestSourceProviderContract[] {
    const providers = CreateTasksRecordDigestProviders();
    if (registry) {
        for (const provider of providers) {
            registry.Register(provider);
        }
        return providers;
    }

    const store = GetGlobalObjectStore();
    if (!store) {
        return providers;
    }

    const liveRegistry = store[REGISTRY_SINGLETON_GLOBAL_KEY];
    if (isRegistryLike(liveRegistry)) {
        drainPendingProviders(store, liveRegistry);
        for (const provider of providers) {
            liveRegistry.Register(provider);
        }
        return providers;
    }

    const pending = getPendingProviderMap(store);
    for (const provider of providers) {
        pending.set(provider.ProviderKey.trim().toLowerCase(), provider);
    }
    installLateRegistryHook(store);
    return providers;
}

/** Server bootstrap entrypoint invoked by `LoadBizAppsTasksServer()`. */
export function LoadTasksRecordDigestProviders(): void {
    RegisterTasksRecordDigestProviders();
}
