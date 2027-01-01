import { Directive, Input, Type } from '@angular/core';
import type { IMetadataProvider } from '@memberjunction/core';
import { MJGlobal, type ClassRegistration } from '@memberjunction/global';
import { BaseFormPanel } from '@memberjunction/ng-base-forms';
import type { TaskConfiguration } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';

/**
 * Metadata `surface` discriminator for downstream Task Detail Inspector contributions.
 *
 * Downstream Open Apps register components against `BaseFormPanel` (or
 * {@link BaseTaskDetailContribution}) via `@RegisterClassEx` with
 * `metadata: { surface: 'bizapps-tasks:detail-panel', ... }` and WITHOUT `metadata.entity`
 * so `<mj-form-panel-slot>` and `<bizapps-task-detail-contributions>` stay cleanly separated.
 */
export const TASK_DETAIL_CONTRIBUTION_SURFACE = 'bizapps-tasks:detail-panel' as const;

/** Recommended registration key prefix for Task Detail Inspector contributions. */
export const TASK_DETAIL_CONTRIBUTION_KEY_PREFIX = 'BizAppsTasks:TaskDetailContribution:' as const;

/**
 * Rendering mode for a Task Detail Inspector contribution:
 * - `'append'` (default): renders as an additional section alongside the standard task body.
 * - `'replace-body'`: renders in place of the standard generic task body while preserving
 *   task header/status/actions chrome and still allowing `'append'` contributions below it.
 */
export type TaskDetailContributionMode = 'append' | 'replace-body';

/** Normalized representation of a `MJ_BizApps_Tasks: Task Links` row passed to contributions. */
export interface TaskDetailContributionLink {
    EntityName: string;
    EntityID?: string;
    RecordID: string;
    DisplayName: string;
    IconClass?: string;
}

/** Optional discovery parameters passed to {@link DiscoverTaskDetailContributions} and {@link ResolveTaskDetailContributionPlan}. */
export interface TaskDetailContributionDiscoveryOptions {
    /** Resolved `TaskType.Code` of the inspected task (matched case-insensitively against `metadata.taskTypeCodes`). */
    TaskTypeCode?: string | null;
}

/** Snapshot passed to mounted Task Detail Inspector contributions whenever the task, type, configuration, or links change. */
export interface TaskDetailContributionContext {
    TaskID: string;
    TaskEntity: mjBizAppsTasksTaskEntity | null;
    TaskLinks: readonly TaskDetailContributionLink[];
    MatchedTaskLinks: readonly TaskDetailContributionLink[];
    Provider: IMetadataProvider;
    ReadOnly: boolean;
    OpenEntityRecord: (entityName: string, recordId: string) => void;
    /** Resolved `TaskType.Code` of the inspected task (if available). */
    TaskTypeCode?: string | null;
    /** Parsed `Task.Configuration` document of the inspected task. */
    TaskConfiguration?: TaskConfiguration;
    /** Persists a partial patch into `Task.Configuration` via the host panel (respects ReadOnly and field security). */
    SaveTaskConfiguration?: (patch: Partial<TaskConfiguration>) => Promise<boolean>;
}

/** Metadata attached via `@RegisterClassEx(..., { metadata })` for a Task Detail Inspector contribution. */
export interface TaskDetailContributionMetadata {
    surface: typeof TASK_DETAIL_CONTRIBUTION_SURFACE;
    /** Exact MJ Entity names (case-insensitive) that match against the task's `TaskLinks`. */
    linkedEntities?: readonly string[];
    /** MJ Entity name prefixes (case-insensitive, e.g. `'MJ_BizApps_MyApp:'`) matched against `TaskLinks`. */
    linkedEntityPrefixes?: readonly string[];
    /**
     * Exact `TaskType.Code` values (case-insensitive, e.g. `['CUSTOM_APPROVAL_WORKFLOW']`) matched
     * against the inspected task's resolved `TaskTypeCode`. When specified alongside link predicates,
     * the task's `TaskTypeCode` MUST match.
     */
    taskTypeCodes?: readonly string[];
    /**
     * Rendering mode for the contribution. Defaults to `'append'`.
     * Use `'replace-body'` to take over the generic task detail body while preserving header chrome.
     */
    mode?: TaskDetailContributionMode;
    /**
     * When `true`, mounts for every inspected task (or every task matching `taskTypeCodes` if also
     * specified) so the contribution can inspect parent/IS-A or reverse-FK relationships in addition
     * to `TaskLinks`, self-hiding when irrelevant.
     */
    matchAll?: boolean;
    /** Higher `sortKey` renders first (and takes precedence for `replace-body` winner selection). Defaults to `0`. */
    sortKey?: number;
    /** Optional identity for priority-based winner collapse when multiple apps claim the same slot. */
    contributionKey?: string;
}

/** Structural contract implemented by dynamically mounted Task Detail Inspector contribution components. */
export interface TaskDetailContributionInstance {
    Record?: mjBizAppsTasksTaskEntity;
    TaskID?: string | null;
    TaskEntity?: mjBizAppsTasksTaskEntity | null;
    TaskLinks?: readonly TaskDetailContributionLink[];
    MatchedTaskLinks?: readonly TaskDetailContributionLink[];
    Provider?: IMetadataProvider | null;
    ReadOnly?: boolean;
    OpenEntityRecord?: (entityName: string, recordId: string) => void;
    TaskTypeCode?: string | null;
    TaskConfiguration?: TaskConfiguration;
    SaveTaskConfiguration?: (patch: Partial<TaskConfiguration>) => Promise<boolean>;
    OnTaskContextChanged?: (context: TaskDetailContributionContext) => void;
}

/** Resolved contribution ready to be mounted inside `<bizapps-task-detail-contributions>`. */
export interface ResolvedTaskDetailContribution {
    Registration: ClassRegistration;
    ComponentType: Type<TaskDetailContributionInstance>;
    Metadata: TaskDetailContributionMetadata;
    MatchedTaskLinks: TaskDetailContributionLink[];
}

/**
 * Partitioned contribution plan for a task detail panel:
 * - `BodyReplacement`: the winning `replace-body` contribution (highest `sortKey`, then highest `Priority`), or `null`.
 * - `BodyReplacementCandidates`: all matched `replace-body` contributions in precedence order (supports fallback if the top candidate fails to mount).
 * - `AppendContributions`: all matched `append` contributions in render order.
 * - `AllMatched`: every matched contribution in precedence/render order.
 */
export interface TaskDetailContributionPlan {
    BodyReplacement: ResolvedTaskDetailContribution | null;
    BodyReplacementCandidates: ResolvedTaskDetailContribution[];
    AppendContributions: ResolvedTaskDetailContribution[];
    AllMatched: ResolvedTaskDetailContribution[];
}

/**
 * Typed base class for downstream Task Detail Inspector contributions.
 *
 * Extends `BaseFormPanel<mjBizAppsTasksTaskEntity>` so downstream apps can register against
 * either `BaseTaskDetailContribution` or `BaseFormPanel` directly (requiring zero compile-time
 * dependency on `@mj-biz-apps/tasks-ng`).
 */
@Directive()
export abstract class BaseTaskDetailContribution
    extends BaseFormPanel<mjBizAppsTasksTaskEntity>
    implements TaskDetailContributionInstance
{
    @Input() TaskID: string | null = null;
    @Input() TaskEntity: mjBizAppsTasksTaskEntity | null = null;
    @Input() TaskLinks: readonly TaskDetailContributionLink[] = [];
    @Input() MatchedTaskLinks: readonly TaskDetailContributionLink[] = [];
    @Input() Provider: IMetadataProvider | null = null;
    @Input() ReadOnly = false;
    @Input() OpenEntityRecord?: (entityName: string, recordId: string) => void;
    @Input() TaskTypeCode: string | null = null;
    @Input() TaskConfiguration: TaskConfiguration = {};
    @Input() SaveTaskConfiguration?: (patch: Partial<TaskConfiguration>) => Promise<boolean>;

    public OnTaskContextChanged(_context: TaskDetailContributionContext): void {
        // Subclasses override to refresh state when task, type, configuration, or links change.
    }
}

function readStringArray(value: ClassRegistration['Metadata'] extends Record<string, infer V> | undefined ? V : never): string[] | undefined {
    if (!Array.isArray(value)) {
        return undefined;
    }
    const items: string[] = [];
    for (const entry of value) {
        if (typeof entry === 'string' && entry.trim().length > 0) {
            items.push(entry.trim());
        }
    }
    return items.length > 0 ? items : undefined;
}

function parseContributionMode(
    value: ClassRegistration['Metadata'] extends Record<string, infer V> | undefined ? V : never,
): TaskDetailContributionMode | null {
    if (value === undefined) {
        return 'append';
    }
    if (value === 'append' || value === 'replace-body') {
        return value;
    }
    return null;
}

function parseTaskDetailContributionMetadata(
    raw: ClassRegistration['Metadata'],
): TaskDetailContributionMetadata | null {
    if (!raw || raw['surface'] !== TASK_DETAIL_CONTRIBUTION_SURFACE) {
        return null;
    }
    const mode = parseContributionMode(raw['mode']);
    if (!mode) {
        return null;
    }

    const linkedEntities = readStringArray(raw['linkedEntities']);
    const linkedEntityPrefixes = readStringArray(raw['linkedEntityPrefixes']);
    const taskTypeCodes = readStringArray(raw['taskTypeCodes']);
    const matchAll = raw['matchAll'] === true;
    const sortKey = typeof raw['sortKey'] === 'number' && Number.isFinite(raw['sortKey']) ? raw['sortKey'] : 0;
    const contributionKey =
        typeof raw['contributionKey'] === 'string' && raw['contributionKey'].trim().length > 0
            ? raw['contributionKey'].trim()
            : undefined;

    if (!matchAll && !linkedEntities && !linkedEntityPrefixes && !taskTypeCodes) {
        return null;
    }

    return {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        linkedEntities,
        linkedEntityPrefixes,
        taskTypeCodes,
        mode,
        matchAll,
        sortKey,
        contributionKey,
    };
}

/**
 * Returns `true` when `metadata.taskTypeCodes` contains `taskTypeCode` (case-insensitive, trimmed).
 * Returns `false` when `metadata.taskTypeCodes` is absent/empty or `taskTypeCode` is blank.
 */
export function MatchesTaskDetailContributionTypeCode(
    metadata: TaskDetailContributionMetadata,
    taskTypeCode: string | null | undefined,
): boolean {
    if (!metadata.taskTypeCodes || metadata.taskTypeCodes.length === 0) {
        return false;
    }
    const normalizedCode = (taskTypeCode ?? '').trim().toLowerCase();
    if (normalizedCode.length === 0) {
        return false;
    }
    return metadata.taskTypeCodes.some((code) => code.trim().toLowerCase() === normalizedCode);
}

/**
 * Returns the subset of `taskLinks` that match a contribution's `linkedEntities` or
 * `linkedEntityPrefixes` rules (case-insensitive).
 */
export function MatchesTaskDetailContributionLinks(
    metadata: TaskDetailContributionMetadata,
    taskLinks: readonly TaskDetailContributionLink[],
): TaskDetailContributionLink[] {
    if (taskLinks.length === 0) {
        return [];
    }
    const exactSet = metadata.linkedEntities
        ? new Set(metadata.linkedEntities.map((name) => name.toLowerCase()))
        : null;
    const prefixes = metadata.linkedEntityPrefixes
        ? metadata.linkedEntityPrefixes.map((prefix) => prefix.toLowerCase())
        : null;

    if (!exactSet && !prefixes) {
        return [];
    }

    return taskLinks.filter((link) => {
        const entityLower = link.EntityName.trim().toLowerCase();
        if (!entityLower) {
            return false;
        }
        if (exactSet?.has(entityLower)) {
            return true;
        }
        if (prefixes?.some((prefix) => entityLower.startsWith(prefix))) {
            return true;
        }
        return false;
    });
}

function matchesContributionPredicates(
    parsed: TaskDetailContributionMetadata,
    taskLinks: readonly TaskDetailContributionLink[],
    taskTypeCode: string | null | undefined,
): { matched: boolean; matchedLinks: TaskDetailContributionLink[] } {
    const hasTypePredicate = Boolean(parsed.taskTypeCodes && parsed.taskTypeCodes.length > 0);
    const hasLinkPredicate = Boolean(
        (parsed.linkedEntities && parsed.linkedEntities.length > 0) ||
            (parsed.linkedEntityPrefixes && parsed.linkedEntityPrefixes.length > 0),
    );

    if (hasTypePredicate && !MatchesTaskDetailContributionTypeCode(parsed, taskTypeCode)) {
        return { matched: false, matchedLinks: [] };
    }

    const matchedLinks = MatchesTaskDetailContributionLinks(parsed, taskLinks);
    if (hasLinkPredicate && !parsed.matchAll && matchedLinks.length === 0) {
        return { matched: false, matchedLinks: [] };
    }

    if (!hasTypePredicate && !hasLinkPredicate && !parsed.matchAll) {
        return { matched: false, matchedLinks: [] };
    }

    return { matched: true, matchedLinks };
}

/**
 * Discovers all Task Detail Inspector contributions registered in `MJGlobal.Instance.ClassFactory`
 * that apply to the supplied `taskLinks` and optional `options.TaskTypeCode`, collapsing competing
 * `contributionKey` winners by highest `Priority` and sorting by `sortKey` descending then
 * `Priority` descending.
 */
export function DiscoverTaskDetailContributions(
    taskLinks: readonly TaskDetailContributionLink[],
    options?: TaskDetailContributionDiscoveryOptions,
): ResolvedTaskDetailContribution[] {
    const cf = MJGlobal.Instance.ClassFactory;

    const rawRegs: ClassRegistration[] = [
        ...cf.GetAllRegistrationsByMetadata(
            BaseFormPanel,
            (metadata) => metadata?.['surface'] === TASK_DETAIL_CONTRIBUTION_SURFACE,
        ),
        ...cf.GetAllRegistrationsByMetadata(
            BaseTaskDetailContribution,
            (metadata) => metadata?.['surface'] === TASK_DETAIL_CONTRIBUTION_SURFACE,
        ),
    ];

    const seenSubClasses = new Set<object>();
    const candidates: ResolvedTaskDetailContribution[] = [];

    for (const reg of rawRegs) {
        if (!reg.SubClass || typeof reg.SubClass !== 'function') {
            continue;
        }
        if (seenSubClasses.has(reg.SubClass)) {
            continue;
        }
        seenSubClasses.add(reg.SubClass);

        const parsed = parseTaskDetailContributionMetadata(reg.Metadata);
        if (!parsed) {
            continue;
        }

        const { matched, matchedLinks } = matchesContributionPredicates(
            parsed,
            taskLinks,
            options?.TaskTypeCode,
        );
        if (!matched) {
            continue;
        }

        const componentType: Type<TaskDetailContributionInstance> = reg.SubClass;
        candidates.push({
            Registration: reg,
            ComponentType: componentType,
            Metadata: parsed,
            MatchedTaskLinks: matchedLinks,
        });
    }

    // Collapse competing registrations sharing the same contributionKey (highest Priority wins).
    const winnersByKey = new Map<string, ResolvedTaskDetailContribution>();
    const unkeyed: ResolvedTaskDetailContribution[] = [];

    for (const candidate of candidates) {
        const key = candidate.Metadata.contributionKey;
        if (!key) {
            unkeyed.push(candidate);
            continue;
        }
        const existing = winnersByKey.get(key);
        if (!existing || candidate.Registration.Priority >= existing.Registration.Priority) {
            winnersByKey.set(key, candidate);
        }
    }

    const winners = [...unkeyed, ...winnersByKey.values()];
    winners.sort((a, b) => {
        const sortDiff = (b.Metadata.sortKey ?? 0) - (a.Metadata.sortKey ?? 0);
        if (sortDiff !== 0) {
            return sortDiff;
        }
        return (b.Registration.Priority ?? 0) - (a.Registration.Priority ?? 0);
    });

    return winners;
}

/**
 * Resolves the Task Detail Inspector contribution plan for a task, partitioning matched
 * contributions into the winning `'replace-body'` takeover candidate (with ordered fallbacks)
 * and the `'append'` contributions that render below the task body.
 */
export function ResolveTaskDetailContributionPlan(
    taskLinks: readonly TaskDetailContributionLink[],
    options?: TaskDetailContributionDiscoveryOptions,
): TaskDetailContributionPlan {
    const allMatched = DiscoverTaskDetailContributions(taskLinks, options);
    const bodyReplacementCandidates: ResolvedTaskDetailContribution[] = [];
    const appendContributions: ResolvedTaskDetailContribution[] = [];

    for (const entry of allMatched) {
        if ((entry.Metadata.mode ?? 'append') === 'replace-body') {
            bodyReplacementCandidates.push(entry);
        } else {
            appendContributions.push(entry);
        }
    }

    return {
        BodyReplacement: bodyReplacementCandidates[0] ?? null,
        BodyReplacementCandidates: bodyReplacementCandidates,
        AppendContributions: appendContributions,
        AllMatched: allMatched,
    };
}
