/**
 * @fileoverview Generic, idempotent, authorization-preserving linked-artifact helpers for BizApps Tasks.
 *
 * Reuses MemberJunction's native `MJ: Artifacts` entity linked via `MJ_BizApps_Tasks: Task Links`
 * (`EntityID = MJ: Artifacts`, `RecordID = <canonical normalized ArtifactID>`) so any Task Type
 * automation hook or server workflow can attach generated documents, PDFs, or reports to a Task
 * without introducing a redundant attachment table.
 *
 * Security & correctness invariants:
 * - Explicit `ContextUser` propagation (never falls back to ambient/system user).
 * - Strict provider isolation: uses `RunView.FromMetadataProvider(params.Provider)` when
 *   `params.RunViewProvider` is omitted (never falls back to global `RunView.Provider`).
 * - Full authorization: never bypasses `TaskLinkEntityServer` parent-task access guards; verifies
 *   entity `CanRead` permission and referenced `MJ: Artifacts` existence & readability for
 *   `ContextUser` via batched `RunViews` on BOTH linking and retrieval.
 * - Sanitizes `Label` and `Description` so external/signed URLs or query tokens are never persisted
 *   into shared `TaskLink.Description` text.
 * - Strict Output/Both parameter filtering, safe runtime validation for JSON payloads, bounded
 *   candidate scanning with explicit truncation/oversize reporting, case-insensitive `LOWER(RecordID)`
 *   duplicate detection, canonical UUID storage, and duplicate-key race reconciliation.
 *
 * @module @mj-biz-apps/tasks-entities-server
 */

import {
    LogError,
    RunView,
    type EntityInfo,
    type IEntityDataProvider,
    type IMetadataProvider,
    type IRunViewProvider,
    type TransactionGroupBase,
    type UserInfo,
} from '@memberjunction/core';
import { IsValidUUID, NormalizeUUID, UUIDSet } from '@memberjunction/global';
import {
    BuildArtifactIdInFilter,
    ChunkArtifactIDs,
    GuidLiteral,
    MJ_ARTIFACTS_ENTITY_NAME,
    TasksLimitsResolver,
} from '@mj-biz-apps/tasks-core';
import {
    TASK_ENTITY_NAMES,
    type mjBizAppsTasksTaskLinkEntity,
} from '@mj-biz-apps/tasks-entities';

/** Minimal action parameter shape compatible with `@memberjunction/actions-base` `ActionParam`. */
export interface TaskHookActionParam {
    Name: string;
    Value?: string | number | boolean | object | null;
    Type?: 'Input' | 'Output' | 'Both' | string;
}

/** Minimal action result shape compatible with `@memberjunction/actions-base` `ActionResultSimple`. */
export interface TaskHookActionResultPayload {
    Success?: boolean;
    Message?: string;
    Params?: ReadonlyArray<TaskHookActionParam>;
}

/** Provider surface required for linking and reading Task artifact links. */
export type TaskArtifactLinkProvider = IEntityDataProvider & IMetadataProvider & IRunViewProvider;

/** Declarative artifact attachment emitted by a lifecycle hook action or caller. */
export interface TaskHookArtifactSpec {
    ArtifactID: string;
    Description?: string | null;
    Label?: string | null;
}

/** Detailed extraction outcome reporting any truncated or rejected oversized artifact payloads. */
export interface TaskHookArtifactExtractionResult {
    Specs: TaskHookArtifactSpec[];
    TruncatedCount: number;
    OversizedRejected: boolean;
}

/** One persisted `MJ_BizApps_Tasks: Task Links` record pointing to an accessible `MJ: Artifacts` row. */
export interface TaskLinkedArtifactRecord {
    TaskLinkID: string;
    TaskID: string;
    ArtifactID: string;
    Description: string | null;
}

/** Outcome of {@link LinkArtifactsToTask}. */
export interface TaskArtifactLinkResult {
    Linked: TaskLinkedArtifactRecord[];
    SkippedExisting: string[];
    SkippedInaccessible: string[];
    TruncatedCount: number;
    Errors: string[];
}

/** Parameters for {@link LinkArtifactsToTask}. */
export interface LinkArtifactsToTaskParams {
    TaskID: string;
    Artifacts: ReadonlyArray<TaskHookArtifactSpec>;
    ContextUser: UserInfo | null | undefined;
    Provider: TaskArtifactLinkProvider;
    RunViewProvider?: IRunViewProvider;
    TransactionGroup?: TransactionGroupBase | null;
}

/** Parameters for {@link GetTaskLinkedArtifacts}. */
export interface GetTaskLinkedArtifactsParams {
    TaskID: string;
    ContextUser: UserInfo | null | undefined;
    Provider: IMetadataProvider & Partial<IRunViewProvider>;
    RunViewProvider?: IRunViewProvider;
}

interface RawArtifactSpecCandidate {
    ArtifactID?: string;
    artifactId?: string;
    artifactID?: string;
    ID?: string;
    id?: string;
    Description?: string | null;
    description?: string | null;
    Label?: string | null;
    label?: string | null;
    Name?: string | null;
    name?: string | null;
}

interface ExistingArtifactLinkRow {
    ID: string;
    RecordID: string;
    Description?: string | null;
}

interface AccessibleArtifactIdRow {
    ID: string;
}

type JsonScalarOrObject = string | number | boolean | object | null | undefined;

const URL_IN_TEXT_RE = /\b(?:https?|ftp|s3|gs|blob):\/\/\S+/gi;
const RELATIVE_SIGNED_URL_RE = /(?:^|(?<=\s))(?:\/\/|\/)\S*\?\S+/gi;
const QUERY_PARAM_FRAGMENT_RE = /\?[a-z0-9_.\-%]+=\S*/gi;

function isPlainCandidateObject(value: JsonScalarOrObject): value is RawArtifactSpecCandidate {
    return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function trimNonEmpty(value: JsonScalarOrObject): string | null {
    if (typeof value !== 'string') {
        return null;
    }
    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : null;
}

/**
 * Strips raw external, protocol-relative, and relative signed URLs (and embedded query tokens)
 * from shared TaskLink metadata so confidential URLs supplied in action outputs are never
 * persisted to shared task history.
 */
function sanitizeSharedLinkText(raw: string | null | undefined): string | null {
    const trimmed = trimNonEmpty(raw);
    if (!trimmed) {
        return null;
    }
    const stripped = trimmed
        .replace(URL_IN_TEXT_RE, '')
        .replace(RELATIVE_SIGNED_URL_RE, '')
        .replace(QUERY_PARAM_FRAGMENT_RE, '')
        .replace(/\s{2,}/g, ' ')
        .replace(/^[\s\-—:|]+|[\s\-—:|]+$/g, '')
        .trim();
    return stripped.length > 0 ? stripped : null;
}

function createScopedRunView(
    provider: IMetadataProvider & Partial<IRunViewProvider>,
    runViewProvider?: IRunViewProvider,
): RunView {
    if (runViewProvider) {
        return new RunView(runViewProvider);
    }
    if (typeof provider.RunView === 'function') {
        return new RunView(provider as IRunViewProvider);
    }
    return RunView.FromMetadataProvider(provider);
}

function userCanReadEntity(entityInfo: EntityInfo, contextUser: UserInfo): boolean {
    const candidate = entityInfo as Partial<{ GetUserPermisions: (u: UserInfo) => { CanRead?: boolean } | null | undefined }>;
    if (typeof candidate.GetUserPermisions === 'function') {
        const perms = candidate.GetUserPermisions(contextUser);
        return Boolean(perms?.CanRead);
    }
    return true;
}

function formatLinkDescription(spec: TaskHookArtifactSpec): string | null {
    const label = sanitizeSharedLinkText(spec.Label);
    const description = sanitizeSharedLinkText(spec.Description);

    const parts: string[] = [];
    if (label) {
        parts.push(label);
    }
    if (description && description !== label) {
        parts.push(description);
    }

    if (parts.length === 0) {
        return null;
    }

    const joined = parts.join(' — ');
    const maxChars = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.TaskLinkDescriptionMaxChars;
    return joined.length > maxChars ? joined.slice(0, maxChars) : joined;
}

function normalizeCandidateObject(item: JsonScalarOrObject): TaskHookArtifactSpec | null {
    if (!isPlainCandidateObject(item)) {
        return null;
    }
    const rawId =
        trimNonEmpty(item.ArtifactID) ??
        trimNonEmpty(item.artifactID) ??
        trimNonEmpty(item.artifactId) ??
        trimNonEmpty(item.ID) ??
        trimNonEmpty(item.id);
    if (!rawId || !IsValidUUID(rawId)) {
        return null;
    }
    return {
        ArtifactID: NormalizeUUID(rawId),
        Label: sanitizeSharedLinkText(trimNonEmpty(item.Label) ?? trimNonEmpty(item.label) ?? trimNonEmpty(item.Name) ?? trimNonEmpty(item.name)),
        Description: sanitizeSharedLinkText(trimNonEmpty(item.Description) ?? trimNonEmpty(item.description)),
    };
}

function normalizeCandidateEntry(entry: JsonScalarOrObject): TaskHookArtifactSpec | null {
    if (typeof entry === 'string') {
        const trimmed = entry.trim();
        return IsValidUUID(trimmed)
            ? { ArtifactID: NormalizeUUID(trimmed), Label: null, Description: null }
            : null;
    }
    return normalizeCandidateObject(entry);
}

interface ExtractionAccumulator {
    readonly Deduped: Map<string, TaskHookArtifactSpec>;
    readonly MaxItems: number;
    readonly MaxScanBudget: number;
    ScannedCount: number;
    TruncatedCount: number;
    OversizedRejected: boolean;
}

function mergeSpecIntoAccumulator(acc: ExtractionAccumulator, spec: TaskHookArtifactSpec): void {
    const normKey = NormalizeUUID(spec.ArtifactID);
    const existing = acc.Deduped.get(normKey);
    if (!existing) {
        if (acc.Deduped.size >= acc.MaxItems) {
            acc.TruncatedCount++;
            return;
        }
        acc.Deduped.set(normKey, {
            ArtifactID: normKey,
            Label: spec.Label ?? null,
            Description: spec.Description ?? null,
        });
    } else {
        acc.Deduped.set(normKey, {
            ArtifactID: existing.ArtifactID,
            Label: existing.Label ?? spec.Label ?? null,
            Description: existing.Description ?? spec.Description ?? null,
        });
    }
}

function scanCandidateListBounded(
    list: ReadonlyArray<JsonScalarOrObject>,
    acc: ExtractionAccumulator,
): void {
    for (let i = 0; i < list.length; i++) {
        if (acc.ScannedCount >= acc.MaxScanBudget) {
            acc.TruncatedCount += list.length - i;
            acc.OversizedRejected = true;
            break;
        }
        acc.ScannedCount++;
        const spec = normalizeCandidateEntry(list[i]);
        if (spec) {
            mergeSpecIntoAccumulator(acc, spec);
        }
    }
}

function appendValidatedCandidates(
    rawValue: JsonScalarOrObject | ReadonlyArray<JsonScalarOrObject>,
    acc: ExtractionAccumulator,
): void {
    if (rawValue === null || rawValue === undefined) {
        return;
    }

    if (Array.isArray(rawValue)) {
        scanCandidateListBounded(rawValue, acc);
        return;
    }

    if (typeof rawValue === 'string') {
        const trimmed = rawValue.trim();
        if (trimmed.length === 0) {
            return;
        }
        if (IsValidUUID(trimmed)) {
            if (acc.ScannedCount >= acc.MaxScanBudget) {
                acc.TruncatedCount++;
                acc.OversizedRejected = true;
                return;
            }
            acc.ScannedCount++;
            mergeSpecIntoAccumulator(acc, { ArtifactID: NormalizeUUID(trimmed), Label: null, Description: null });
            return;
        }
        const maxJsonChars = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.MaxMeetingNoteBodyChars;
        if (trimmed.length > maxJsonChars) {
            acc.OversizedRejected = true;
            return;
        }
        if (!trimmed.startsWith('[') && !trimmed.startsWith('{')) {
            return;
        }
        let parsed: JsonScalarOrObject | ReadonlyArray<JsonScalarOrObject>;
        try {
            parsed = JSON.parse(trimmed);
        } catch {
            return;
        }
        if (Array.isArray(parsed)) {
            scanCandidateListBounded(parsed, acc);
        } else if (parsed !== null && parsed !== undefined) {
            if (acc.ScannedCount >= acc.MaxScanBudget) {
                acc.TruncatedCount++;
                acc.OversizedRejected = true;
                return;
            }
            acc.ScannedCount++;
            const spec = normalizeCandidateEntry(parsed);
            if (spec) {
                mergeSpecIntoAccumulator(acc, spec);
            }
        }
        return;
    }

    if (acc.ScannedCount >= acc.MaxScanBudget) {
        acc.TruncatedCount++;
        acc.OversizedRejected = true;
        return;
    }
    acc.ScannedCount++;
    const spec = normalizeCandidateEntry(rawValue);
    if (spec) {
        mergeSpecIntoAccumulator(acc, spec);
    }
}

/**
 * Collects ONLY `Output` and `Both` action parameters (case-insensitively).
 * Input-only and undirected parameters are strictly ignored.
 */
function collectOutputParamValues(params: ReadonlyArray<TaskHookActionParam>): Map<string, TaskHookActionParam['Value']> {
    const byLowerName = new Map<string, TaskHookActionParam['Value']>();
    for (const param of params) {
        if (!param?.Name) {
            continue;
        }
        if (param.Type !== 'Output' && param.Type !== 'Both') {
            continue;
        }
        byLowerName.set(param.Name.trim().toLowerCase(), param.Value);
    }
    return byLowerName;
}

/**
 * Detailed extraction of valid `MJ: Artifacts` link specs from an Action result's `Output` / `Both`
 * parameters, returning explicit truncation and oversized-payload flags alongside the deduplicated specs.
 */
export function ExtractArtifactsDetailedFromActionResult(
    result: TaskHookActionResultPayload | ReadonlyArray<TaskHookActionResultPayload> | null | undefined,
): TaskHookArtifactExtractionResult {
    if (!result) {
        return { Specs: [], TruncatedCount: 0, OversizedRejected: false };
    }

    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
    const maxItems = limits.RunawayGuards.MaxHookArtifactsPerInvocation;
    const maxScanBudget = limits.ResourceGuards.StandardBatchMaxRows;
    const acc: ExtractionAccumulator = {
        Deduped: new Map<string, TaskHookArtifactSpec>(),
        MaxItems: maxItems,
        MaxScanBudget: maxScanBudget,
        ScannedCount: 0,
        TruncatedCount: 0,
        OversizedRejected: false,
    };

    const results: ReadonlyArray<TaskHookActionResultPayload> = Array.isArray(result) ? result : [result];
    for (let i = 0; i < results.length; i++) {
        if (acc.ScannedCount >= acc.MaxScanBudget) {
            acc.TruncatedCount += results.length - i;
            acc.OversizedRejected = true;
            break;
        }
        const item = results[i];
        if (!item || !Array.isArray(item.Params) || item.Params.length === 0) {
            continue;
        }
        const byName = collectOutputParamValues(item.Params);

        const singleId = trimNonEmpty(byName.get('artifactid'));
        if (singleId && IsValidUUID(singleId)) {
            if (acc.ScannedCount >= acc.MaxScanBudget) {
                acc.TruncatedCount++;
                acc.OversizedRejected = true;
                break;
            }
            acc.ScannedCount++;
            mergeSpecIntoAccumulator(acc, {
                ArtifactID: NormalizeUUID(singleId),
                Label: sanitizeSharedLinkText(trimNonEmpty(byName.get('artifactname')) ?? trimNonEmpty(byName.get('artifactlabel'))),
                Description: sanitizeSharedLinkText(trimNonEmpty(byName.get('artifactdescription'))),
            });
        }

        appendValidatedCandidates(byName.get('artifactids'), acc);
        appendValidatedCandidates(byName.get('linkedartifacts'), acc);
    }

    return {
        Specs: Array.from(acc.Deduped.values()),
        TruncatedCount: acc.TruncatedCount,
        OversizedRejected: acc.OversizedRejected,
    };
}

/**
 * Extracts and deduplicates valid `MJ: Artifacts` link specifications from an Action result's
 * `Output` / `Both` parameters (`ArtifactID`, `ArtifactIDs`, `LinkedArtifacts`, plus optional
 * `ArtifactDescription` / `ArtifactLabel` / `ArtifactName`).
 */
export function ExtractArtifactsFromActionResult(
    result: TaskHookActionResultPayload | ReadonlyArray<TaskHookActionResultPayload> | null | undefined,
): TaskHookArtifactSpec[] {
    return ExtractArtifactsDetailedFromActionResult(result).Specs;
}

/**
 * Deduplicates caller-supplied artifact specifications by normalized canonical UUID, filtering out
 * invalid or non-UUID entries and stripping embedded URLs from shared metadata.
 */
export function DeduplicateArtifactSpecs(
    artifacts: ReadonlyArray<TaskHookArtifactSpec>,
): TaskHookArtifactSpec[] {
    const seen = new Map<string, TaskHookArtifactSpec>();
    for (const spec of artifacts) {
        const id = trimNonEmpty(spec?.ArtifactID);
        if (!id || !IsValidUUID(id)) {
            continue;
        }
        const key = NormalizeUUID(id);
        const label = sanitizeSharedLinkText(spec.Label);
        const description = sanitizeSharedLinkText(spec.Description);
        const existing = seen.get(key);
        if (!existing) {
            seen.set(key, {
                ArtifactID: key,
                Label: label,
                Description: description,
            });
        } else {
            seen.set(key, {
                ArtifactID: existing.ArtifactID,
                Label: existing.Label ?? label,
                Description: existing.Description ?? description,
            });
        }
    }
    return Array.from(seen.values());
}

async function resolveAccessibleArtifactIDs(
    artifactIDs: ReadonlyArray<string>,
    rv: RunView,
    contextUser: UserInfo,
): Promise<{ ok: true; accessible: UUIDSet } | { ok: false; errorMessage: string }> {
    const accessible = new UUIDSet();
    if (artifactIDs.length === 0) {
        return { ok: true, accessible };
    }

    const chunks = ChunkArtifactIDs(artifactIDs);
    const viewParams = chunks.map((chunk) => ({
        EntityName: MJ_ARTIFACTS_ENTITY_NAME,
        ExtraFilter: BuildArtifactIdInFilter('ID', chunk),
        Fields: ['ID'],
        ResultType: 'simple' as const,
        BypassCache: true,
        MaxRows: chunk.length,
    }));

    const batchResults =
        typeof rv.RunViews === 'function'
            ? await rv.RunViews<AccessibleArtifactIdRow>(viewParams, contextUser)
            : await Promise.all(viewParams.map((p) => rv.RunView<AccessibleArtifactIdRow>(p, contextUser)));

    for (const res of batchResults) {
        if (!res?.Success) {
            return {
                ok: false,
                errorMessage: `Could not verify access to ${MJ_ARTIFACTS_ENTITY_NAME}: ${res?.ErrorMessage ?? 'unknown error'}`,
            };
        }
        for (const row of res.Results ?? []) {
            if (row?.ID && IsValidUUID(row.ID)) {
                accessible.Add(row.ID);
            }
        }
    }

    return { ok: true, accessible };
}

async function findExistingArtifactLinksForCandidates(
    taskID: string,
    artifactsEntityID: string,
    candidateIDs: ReadonlyArray<string>,
    rv: RunView,
    contextUser: UserInfo,
): Promise<{ ok: true; existing: UUIDSet } | { ok: false; errorMessage: string }> {
    const existing = new UUIDSet();
    if (candidateIDs.length === 0) {
        return { ok: true, existing };
    }

    const taskFilter = GuidLiteral(taskID, 'TaskID');
    const entityFilter = GuidLiteral(artifactsEntityID, 'EntityID');
    const pageSize = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardBatchMaxRows;
    const chunks = ChunkArtifactIDs(candidateIDs);

    // Paginate each chunk completely so historical mixed-case duplicates of one UUID
    // on case-sensitive PostgreSQL indexes can never push another candidate off the page.
    for (const chunk of chunks) {
        const loweredLiterals = chunk.map((id) => GuidLiteral(NormalizeUUID(id), 'RecordID'));
        const extraFilter = `TaskID = ${taskFilter} AND EntityID = ${entityFilter} AND LOWER(RecordID) IN (${loweredLiterals.join(', ')})`;
        let startRow = 0;
        let hasMore = true;
        while (hasMore) {
            const res = await rv.RunView<ExistingArtifactLinkRow>(
                {
                    EntityName: TASK_ENTITY_NAMES.TaskLink,
                    ExtraFilter: extraFilter,
                    OrderBy: 'ID ASC',
                    Fields: ['ID', 'RecordID'],
                    ResultType: 'simple',
                    BypassCache: true,
                    MaxRows: pageSize,
                    StartRow: startRow,
                },
                contextUser,
            );
            if (!res?.Success) {
                return {
                    ok: false,
                    errorMessage: `Could not inspect existing TaskLink rows for task ${taskID}: ${res?.ErrorMessage ?? 'unknown error'}`,
                };
            }
            const pageRows = res.Results ?? [];
            for (const row of pageRows) {
                if (row?.RecordID && IsValidUUID(row.RecordID)) {
                    existing.Add(row.RecordID);
                }
            }
            if (pageRows.length < pageSize) {
                hasMore = false;
            } else {
                startRow += pageRows.length;
            }
        }
    }

    return { ok: true, existing };
}

/**
 * Idempotently links one or more accessible `MJ: Artifacts` records to a Task using
 * `MJ_BizApps_Tasks: Task Links` under the explicit `ContextUser` and provider.
 */
export async function LinkArtifactsToTask(
    params: LinkArtifactsToTaskParams,
): Promise<TaskArtifactLinkResult> {
    const output: TaskArtifactLinkResult = {
        Linked: [],
        SkippedExisting: [],
        SkippedInaccessible: [],
        TruncatedCount: 0,
        Errors: [],
    };

    if (!params.ContextUser) {
        output.Errors.push('LinkArtifactsToTask requires an explicit ContextUser.');
        return output;
    }

    if (!params.TaskID || !IsValidUUID(params.TaskID)) {
        output.Errors.push(`Invalid TaskID '${params.TaskID ?? ''}': expected a valid UUID.`);
        return output;
    }

    const dedupedSpecs = DeduplicateArtifactSpecs(params.Artifacts);
    if (dedupedSpecs.length === 0) {
        return output;
    }

    const maxArtifacts = TasksLimitsResolver.Instance.GetCurrentLimits().RunawayGuards.MaxHookArtifactsPerInvocation;
    const validSpecs = dedupedSpecs.slice(0, maxArtifacts);
    output.TruncatedCount = Math.max(0, dedupedSpecs.length - validSpecs.length);

    const artifactsEntity = params.Provider.EntityByName?.(MJ_ARTIFACTS_ENTITY_NAME);
    if (!artifactsEntity?.ID || !IsValidUUID(artifactsEntity.ID)) {
        output.Errors.push(`Entity '${MJ_ARTIFACTS_ENTITY_NAME}' was not found in metadata provider.`);
        return output;
    }

    if (!userCanReadEntity(artifactsEntity, params.ContextUser)) {
        for (const spec of validSpecs) {
            output.SkippedInaccessible.push(NormalizeUUID(spec.ArtifactID));
        }
        output.Errors.push(`ContextUser lacks read permission on '${MJ_ARTIFACTS_ENTITY_NAME}'.`);
        return output;
    }

    const rv = createScopedRunView(params.Provider, params.RunViewProvider);

    // 1. Verify each candidate artifact exists and is readable by ContextUser
    const accessCheck = await resolveAccessibleArtifactIDs(
        validSpecs.map((s) => s.ArtifactID),
        rv,
        params.ContextUser,
    );
    if ('errorMessage' in accessCheck) {
        output.Errors.push(accessCheck.errorMessage);
        return output;
    }

    const accessibleSpecs: TaskHookArtifactSpec[] = [];
    for (const spec of validSpecs) {
        if (accessCheck.accessible.Has(spec.ArtifactID)) {
            accessibleSpecs.push(spec);
        } else {
            output.SkippedInaccessible.push(NormalizeUUID(spec.ArtifactID));
        }
    }

    if (accessibleSpecs.length === 0) {
        return output;
    }

    // 2. Batched case-insensitive duplicate detection for accessible candidates only
    const existingCheck = await findExistingArtifactLinksForCandidates(
        params.TaskID,
        artifactsEntity.ID,
        accessibleSpecs.map((s) => s.ArtifactID),
        rv,
        params.ContextUser,
    );
    if ('errorMessage' in existingCheck) {
        output.Errors.push(existingCheck.errorMessage);
        return output;
    }

    const existingArtifactIDs = existingCheck.existing;

    // 3. Persist new links through normal TaskLinkEntityServer authorization; isolate per-item exceptions so prior links are preserved
    for (const spec of accessibleSpecs) {
        const canonicalArtifactID = NormalizeUUID(spec.ArtifactID);
        if (existingArtifactIDs.Has(canonicalArtifactID)) {
            output.SkippedExisting.push(canonicalArtifactID);
            continue;
        }

        try {
            const link = await params.Provider.GetEntityObject<mjBizAppsTasksTaskLinkEntity>(
                TASK_ENTITY_NAMES.TaskLink,
                params.ContextUser,
            );
            link.NewRecord();
            link.TaskID = params.TaskID;
            link.EntityID = artifactsEntity.ID;
            link.RecordID = canonicalArtifactID;
            link.Description = formatLinkDescription(spec);
            if (params.TransactionGroup) {
                link.TransactionGroup = params.TransactionGroup;
            }

            const saved = await link.Save();
            if (saved) {
                existingArtifactIDs.Add(canonicalArtifactID);
                output.Linked.push({
                    TaskLinkID: link.ID,
                    TaskID: params.TaskID,
                    ArtifactID: canonicalArtifactID,
                    Description: link.Description,
                });
                continue;
            }

            // Reconcile concurrent duplicate-key race: if another caller just linked this exact artifact, treat as SkippedExisting
            const raceCheck = await findExistingArtifactLinksForCandidates(
                params.TaskID,
                artifactsEntity.ID,
                [canonicalArtifactID],
                rv,
                params.ContextUser,
            );
            if (!('errorMessage' in raceCheck) && raceCheck.existing.Has(canonicalArtifactID)) {
                existingArtifactIDs.Add(canonicalArtifactID);
                output.SkippedExisting.push(canonicalArtifactID);
                continue;
            }

            const errMsg = link.LatestResult?.CompleteMessage ?? 'unknown save error';
            LogError(`[BizAppsTasks] Failed to link artifact ${canonicalArtifactID} to task ${params.TaskID}: ${errMsg}`);
            output.Errors.push(`Failed to link artifact ${canonicalArtifactID}: ${errMsg}`);
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[BizAppsTasks] Exception linking artifact ${canonicalArtifactID} to task ${params.TaskID}: ${msg}`);
            output.Errors.push(`Failed to link artifact ${canonicalArtifactID}: ${msg}`);
        }
    }

    return output;
}

/**
 * Reads all accessible `MJ_BizApps_Tasks: Task Links` pointing to `MJ: Artifacts` for the given Task
 * under the explicit `ContextUser` and provider, paginating deterministically across all pages and
 * filtering out any artifact targets that `ContextUser` is not entitled to read.
 */
export async function GetTaskLinkedArtifacts(
    params: GetTaskLinkedArtifactsParams,
): Promise<TaskLinkedArtifactRecord[]> {
    if (!params.ContextUser || !params.TaskID || !IsValidUUID(params.TaskID)) {
        return [];
    }

    const artifactsEntity = params.Provider.EntityByName?.(MJ_ARTIFACTS_ENTITY_NAME);
    if (!artifactsEntity?.ID || !IsValidUUID(artifactsEntity.ID)) {
        return [];
    }

    if (!userCanReadEntity(artifactsEntity, params.ContextUser)) {
        return [];
    }

    const rv = createScopedRunView(params.Provider, params.RunViewProvider);
    const pageSize = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardBatchMaxRows;
    const extraFilter = `TaskID = ${GuidLiteral(params.TaskID, 'TaskID')} AND EntityID = ${GuidLiteral(artifactsEntity.ID, 'EntityID')}`;

    const rawLinks: ExistingArtifactLinkRow[] = [];
    let startRow = 0;

    for (;;) {
        const res = await rv.RunView<ExistingArtifactLinkRow>(
            {
                EntityName: TASK_ENTITY_NAMES.TaskLink,
                ExtraFilter: extraFilter,
                Fields: ['ID', 'RecordID', 'Description'],
                OrderBy: '__mj_CreatedAt ASC, ID ASC',
                ResultType: 'simple',
                StartRow: startRow,
                MaxRows: pageSize,
            },
            params.ContextUser,
        );

        if (!res?.Success) {
            LogError(
                `[BizAppsTasks] Failed to query linked artifacts for task ${params.TaskID}: ${res?.ErrorMessage ?? 'unknown error'}`,
            );
            return [];
        }

        const batch = res.Results ?? [];
        for (const row of batch) {
            if (row?.ID && row?.RecordID && IsValidUUID(row.RecordID)) {
                rawLinks.push(row);
            }
        }
        if (batch.length < pageSize) {
            break;
        }
        startRow += batch.length;
    }

    if (rawLinks.length === 0) {
        return [];
    }

    const accessCheck = await resolveAccessibleArtifactIDs(
        rawLinks.map((r) => r.RecordID),
        rv,
        params.ContextUser,
    );
    if ('errorMessage' in accessCheck) {
        LogError(`[BizAppsTasks] ${accessCheck.errorMessage}`);
        return [];
    }

    const results: TaskLinkedArtifactRecord[] = [];
    for (const row of rawLinks) {
        const canonicalId = NormalizeUUID(row.RecordID);
        if (!accessCheck.accessible.Has(canonicalId)) {
            continue;
        }
        results.push({
            TaskLinkID: row.ID,
            TaskID: params.TaskID,
            ArtifactID: canonicalId,
            Description: sanitizeSharedLinkText(row.Description),
        });
    }
    return results;
}
