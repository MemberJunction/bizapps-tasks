import {
    CompositeKey,
    LogError,
    Metadata,
    RunView,
    type IMetadataProvider,
    type IRunViewProvider,
    type RunViewParams,
    type UserInfo,
} from '@memberjunction/core';
import { IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import type {
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskEntity,
} from '@mj-biz-apps/tasks-entities';
import { TasksLimitsResolver } from '../config/TasksLimits.js';
import { TASKS_ENGINE_ENTITIES, TasksEngineBase, type TasksDirectoryPerson } from '../engine/TasksEngineBase.js';
import { GuidLiteral } from '../services/sql-guards.js';

/** Canonical MJ core entity name for Workspace Projects (`__mj.Project`). */
export const MJ_PROJECTS_ENTITY_NAME = 'MJ: Projects';

/** Canonical MJ core entity name for polymorphic Project Record Links (`__mj.ProjectRecordLink`). */
export const MJ_PROJECT_RECORD_LINKS_ENTITY_NAME = 'MJ: Project Record Links';

/** Canonical MJ core entity name for Roles (used when tasks are assigned to roles). */
const MJ_ROLES_ENTITY_NAME = 'MJ: Roles';

/** How a Task is associated with a Workspace Project. */
export type WorkspaceProjectLinkSource = 'direct-fk' | 'record-link' | 'both';

/** Status filter buckets for the `MJ: Projects` Tasks & Workstreams contribution tab. */
export type ProjectTasksFilterBucket = 'all' | 'active' | 'blocked' | 'completed';

/** Minimal Task shape accepted when resolving Workspace Projects for a Task record. */
export interface TaskWorkspaceProjectRef {
    readonly ID?: string | null;
    readonly ProjectID?: string | null;
    readonly Project?: string | null;
}

/** Resolved Workspace Project badge/link shown on a Task header or inspector. */
export interface WorkspaceProjectSummary {
    readonly ProjectID: string;
    readonly ProjectName: string;
    readonly ProjectColor: string | null;
    readonly ProjectIcon: string | null;
    readonly Source: WorkspaceProjectLinkSource;
    readonly IsPinned: boolean;
}

/** Resolved assignee chip rendered on a task row inside the Project Tasks & Workstreams panel. */
export interface ProjectTaskAssigneeSummary {
    readonly AssignmentID: string;
    readonly AssigneeEntityName: string;
    readonly AssigneeRecordID: string;
    readonly DisplayName: string;
    readonly IsRole: boolean;
    readonly RoleName: string | null;
    readonly Status: mjBizAppsTasksTaskAssignmentEntity['Status'];
}

/** Raw simple-projected Task row fetched for a Project. */
export interface RawProjectTaskRow {
    ID: string;
    Name: string;
    Description?: string | null;
    Status: mjBizAppsTasksTaskEntity['Status'];
    Priority: mjBizAppsTasksTaskEntity['Priority'];
    DueAt?: Date | string | null;
    StartedAt?: Date | string | null;
    PercentComplete?: number | null;
    ParentID?: string | null;
    RootParentID?: string | null;
    ParentIDChildCount?: number | null;
    TypeID?: string | null;
    Type?: string | null;
    ProjectID?: string | null;
    Sequence?: number | null;
}

/** Raw simple-projected descendant Task row used to roll up workstream progress. */
export interface RawProjectSubtaskRow {
    ID: string;
    ParentID?: string | null;
    RootParentID?: string | null;
    Status: mjBizAppsTasksTaskEntity['Status'];
    PercentComplete?: number | null;
}

/** Raw simple-projected `MJ: Project Record Links` row pointing at a Task. */
export interface RawProjectRecordLinkToTaskRow {
    ID: string;
    RecordID: string;
    DisplayLabel?: string | null;
    IsPinned?: boolean | null;
    ProjectLinkTypeID?: string | null;
    ProjectLinkType?: string | null;
}

/** Raw simple-projected `MJ: Project Record Links` row fetched from a Task's perspective. */
export interface RawTaskProjectRecordLinkRow {
    ID: string;
    ProjectID: string;
    Project?: string | null;
    IsPinned?: boolean | null;
}

/** Raw simple-projected `MJ: Projects` row for resolving project names/icons/colors. */
export interface RawWorkspaceProjectRow {
    ID: string;
    Name: string;
    Color?: string | null;
    Icon?: string | null;
}

/** Raw simple-projected `TaskAssignment` row. */
interface RawProjectTaskAssignmentRow {
    ID: string;
    TaskID: string;
    AssigneeEntityID: string;
    AssigneeRecordID: string;
    RoleID?: string | null;
    Status?: mjBizAppsTasksTaskAssignmentEntity['Status'] | null;
    AssigneeLabel?: string | null;
}

/** Enriched Task / Root Workstream row displayed on the `MJ: Projects` form contribution tab. */
export interface ProjectWorkstreamItem {
    readonly TaskID: string;
    readonly Name: string;
    readonly Description: string | null;
    readonly Status: mjBizAppsTasksTaskEntity['Status'];
    readonly Priority: mjBizAppsTasksTaskEntity['Priority'];
    readonly DueAt: string | null;
    readonly StartedAt: string | null;
    readonly PercentComplete: number;
    readonly ParentID: string | null;
    readonly RootParentID: string | null;
    readonly ChildCount: number;
    readonly CompletedChildCount: number;
    readonly TotalSubtreeCount: number;
    readonly RollupPercentComplete: number;
    readonly TypeID: string | null;
    readonly TypeName: string | null;
    readonly IsRootWorkstream: boolean;
    readonly LinkSource: WorkspaceProjectLinkSource;
    readonly IsPinned: boolean;
    readonly LinkTypeName: string | null;
    readonly Assignees: readonly ProjectTaskAssigneeSummary[];
    readonly Sequence: number;
}

/** Aggregate execution KPIs for all Tasks & Workstreams linked to a Project. */
export interface ProjectTasksRollup {
    readonly TotalTasks: number;
    readonly RootWorkstreamCount: number;
    readonly CompletedCount: number;
    readonly InProgressCount: number;
    readonly BlockedCount: number;
    readonly OpenCount: number;
    readonly OverdueCount: number;
    readonly AveragePercentComplete: number;
}

/** Result returned by {@link LoadProjectTasksAndWorkstreams}. */
export interface ProjectTasksLoadResult {
    readonly Success: boolean;
    readonly CanReadTasks: boolean;
    readonly CanCreateTasks: boolean;
    readonly IsTruncated: boolean;
    readonly Items: readonly ProjectWorkstreamItem[];
    readonly RootWorkstreams: readonly ProjectWorkstreamItem[];
    readonly Rollup: ProjectTasksRollup;
    readonly ErrorMessage?: string;
}

const PRIORITY_RANK: Readonly<Record<string, number>> = {
    Critical: 0,
    High: 1,
    Medium: 2,
    Low: 3,
};

function isRunViewProvider(provider: IMetadataProvider | null | undefined): provider is IMetadataProvider & IRunViewProvider {
    if (!provider) return false;
    const candidate = provider as Partial<IRunViewProvider>;
    return typeof candidate.RunView === 'function' && typeof candidate.RunViews === 'function';
}

function createRunView(provider: IMetadataProvider): RunView {
    return isRunViewProvider(provider) ? RunView.FromMetadataProvider(provider) : new RunView();
}

function toIsoDateString(value: Date | string | null | undefined): string | null {
    if (value == null) return null;
    if (value instanceof Date) {
        return Number.isNaN(value.getTime()) ? null : value.toISOString();
    }
    const trimmed = String(value).trim();
    return trimmed.length > 0 ? trimmed : null;
}

function clampPercent(value: number | null | undefined): number {
    if (typeof value !== 'number' || Number.isNaN(value)) return 0;
    const rounded = Math.round(value);
    if (rounded < 0) return 0;
    if (rounded > 100) return 100;
    return rounded;
}

function chunkArray<T>(items: readonly T[], chunkSize: number): T[][] {
    const size = Math.max(1, chunkSize);
    const out: T[][] = [];
    for (let i = 0; i < items.length; i += size) {
        out.push(items.slice(i, i + size));
    }
    return out;
}

function isTerminalStatus(status: mjBizAppsTasksTaskEntity['Status']): boolean {
    return status === 'Completed' || status === 'Cancelled';
}

/** Returns true when a task is still active (not Completed/Cancelled) and past its DueAt timestamp. */
export function IsProjectTaskOverdue(
    item: Pick<ProjectWorkstreamItem, 'Status' | 'DueAt'>,
    now: Date = new Date(),
): boolean {
    if (isTerminalStatus(item.Status) || !item.DueAt) return false;
    const dueMs = new Date(item.DueAt).getTime();
    return !Number.isNaN(dueMs) && dueMs < now.getTime();
}

/** Empty rollup returned when a project has no accessible linked tasks. */
export function EmptyProjectTasksRollup(): ProjectTasksRollup {
    return {
        TotalTasks: 0,
        RootWorkstreamCount: 0,
        CompletedCount: 0,
        InProgressCount: 0,
        BlockedCount: 0,
        OpenCount: 0,
        OverdueCount: 0,
        AveragePercentComplete: 0,
    };
}

/**
 * Pure deterministic merge of direct-FK (`Task.ProjectID`) and polymorphic (`MJ: Project Record Links`)
 * task rows, enriched with subtask rollup progress and assignees.
 */
export function MergeProjectLinkedTasks(params: {
    directTasks: readonly RawProjectTaskRow[];
    linkedTasks: readonly RawProjectTaskRow[];
    recordLinks: readonly RawProjectRecordLinkToTaskRow[];
    subtasks?: readonly RawProjectSubtaskRow[];
    assigneesByTaskId?: ReadonlyMap<string, readonly ProjectTaskAssigneeSummary[]>;
}): ProjectWorkstreamItem[] {
    const directIds = new Set<string>();
    const taskById = new Map<string, RawProjectTaskRow>();

    for (const row of params.directTasks) {
        if (!row?.ID) continue;
        const key = NormalizeUUID(row.ID);
        directIds.add(key);
        taskById.set(key, row);
    }

    const linkByTaskId = new Map<string, RawProjectRecordLinkToTaskRow>();
    for (const link of params.recordLinks) {
        if (!link?.RecordID) continue;
        const key = NormalizeUUID(link.RecordID);
        if (!linkByTaskId.has(key)) {
            linkByTaskId.set(key, link);
        }
    }

    for (const row of params.linkedTasks) {
        if (!row?.ID) continue;
        const key = NormalizeUUID(row.ID);
        if (!taskById.has(key)) {
            taskById.set(key, row);
        }
    }

    // Index ALL subtree nodes by normalized ID and build a parent -> children adjacency list
    // so transitive descendants work accurately for BOTH root workstreams AND mid-tree linked tasks.
    const nodeById = new Map<string, RawProjectSubtaskRow>();
    const childrenByParentId = new Map<string, string[]>();
    const allSubtaskCandidates: RawProjectSubtaskRow[] = [
        ...(params.subtasks ?? []),
        ...Array.from(taskById.values()),
    ];

    for (const sub of allSubtaskCandidates) {
        if (!sub?.ID) continue;
        const subId = NormalizeUUID(sub.ID);
        if (!nodeById.has(subId)) {
            nodeById.set(subId, sub);
        }
    }

    for (const [subId, sub] of nodeById.entries()) {
        if (!sub.ParentID) continue;
        const parentId = NormalizeUUID(sub.ParentID);
        if (parentId === subId) continue;
        const children = childrenByParentId.get(parentId) ?? [];
        children.push(subId);
        childrenByParentId.set(parentId, children);
    }

    const collectTransitiveDescendants = (ancestorId: string): RawProjectSubtaskRow[] => {
        const result: RawProjectSubtaskRow[] = [];
        const visited = new Set<string>([ancestorId]);
        const queue: string[] = [...(childrenByParentId.get(ancestorId) ?? [])];
        let head = 0;
        while (head < queue.length) {
            const currentId = queue[head++];
            if (visited.has(currentId)) continue;
            visited.add(currentId);
            const node = nodeById.get(currentId);
            if (node) {
                result.push(node);
            }
            const nextChildren = childrenByParentId.get(currentId);
            if (nextChildren) {
                for (const childId of nextChildren) {
                    if (!visited.has(childId)) {
                        queue.push(childId);
                    }
                }
            }
        }
        return result;
    };

    const items: ProjectWorkstreamItem[] = [];
    for (const [normId, row] of taskById.entries()) {
        const isDirect = directIds.has(normId);
        const link = linkByTaskId.get(normId);
        const linkSource: WorkspaceProjectLinkSource =
            isDirect && link ? 'both' : isDirect ? 'direct-fk' : 'record-link';

        const parentKey = row.ParentID ? NormalizeUUID(row.ParentID) : null;
        const isRootWorkstream = !parentKey || !taskById.has(parentKey);

        const descendants = collectTransitiveDescendants(normId).filter((d) => d.Status !== 'Cancelled');
        const totalSubtreeCount = descendants.length;
        const completedChildCount = descendants.filter((d) => d.Status === 'Completed').length;
        const ownPercent = clampPercent(row.PercentComplete);
        const rollupPercentComplete =
            totalSubtreeCount > 0
                ? Math.round(
                      descendants.reduce((sum, d) => {
                          const p = d.Status === 'Completed' ? 100 : clampPercent(d.PercentComplete);
                          return sum + p;
                      }, 0) / totalSubtreeCount,
                  )
                : row.Status === 'Completed'
                  ? 100
                  : ownPercent;

        const childCount = Math.max(
            typeof row.ParentIDChildCount === 'number' ? row.ParentIDChildCount : 0,
            totalSubtreeCount,
        );

        items.push({
            TaskID: row.ID,
            Name: row.Name || link?.DisplayLabel || 'Untitled Task',
            Description: row.Description ?? null,
            Status: row.Status,
            Priority: row.Priority,
            DueAt: toIsoDateString(row.DueAt),
            StartedAt: toIsoDateString(row.StartedAt),
            PercentComplete: ownPercent,
            ParentID: row.ParentID ?? null,
            RootParentID: row.RootParentID ?? null,
            ChildCount: childCount,
            CompletedChildCount: completedChildCount,
            TotalSubtreeCount: totalSubtreeCount,
            RollupPercentComplete: rollupPercentComplete,
            TypeID: row.TypeID ?? null,
            TypeName: row.Type ?? null,
            IsRootWorkstream: isRootWorkstream,
            LinkSource: linkSource,
            IsPinned: Boolean(link?.IsPinned),
            LinkTypeName: link?.ProjectLinkType ?? null,
            Assignees: params.assigneesByTaskId?.get(normId) ?? [],
            Sequence: typeof row.Sequence === 'number' ? row.Sequence : 0,
        });
    }

    return items.sort(compareProjectWorkstreamItems);
}

function compareProjectWorkstreamItems(a: ProjectWorkstreamItem, b: ProjectWorkstreamItem): number {
    if (a.IsPinned !== b.IsPinned) return a.IsPinned ? -1 : 1;
    const aDone = isTerminalStatus(a.Status);
    const bDone = isTerminalStatus(b.Status);
    if (aDone !== bDone) return aDone ? 1 : -1;
    if (a.IsRootWorkstream !== b.IsRootWorkstream) return a.IsRootWorkstream ? -1 : 1;
    const aPrio = PRIORITY_RANK[a.Priority] ?? 99;
    const bPrio = PRIORITY_RANK[b.Priority] ?? 99;
    if (aPrio !== bPrio) return aPrio - bPrio;
    const aDue = a.DueAt ? new Date(a.DueAt).getTime() : Number.MAX_SAFE_INTEGER;
    const bDue = b.DueAt ? new Date(b.DueAt).getTime() : Number.MAX_SAFE_INTEGER;
    if (aDue !== bDue) return aDue - bDue;
    if (a.Sequence !== b.Sequence) return a.Sequence - b.Sequence;
    return a.Name.localeCompare(b.Name);
}

/** Computes aggregate execution KPIs over a merged Project task list. */
export function ComputeProjectTasksRollup(
    items: readonly ProjectWorkstreamItem[],
    now: Date = new Date(),
): ProjectTasksRollup {
    if (items.length === 0) return EmptyProjectTasksRollup();

    let rootCount = 0;
    let completed = 0;
    let inProgress = 0;
    let blocked = 0;
    let open = 0;
    let overdue = 0;
    let pctSum = 0;
    let pctDenom = 0;

    for (const item of items) {
        if (item.IsRootWorkstream) rootCount++;
        switch (item.Status) {
            case 'Completed':
                completed++;
                break;
            case 'InProgress':
                inProgress++;
                break;
            case 'Blocked':
                blocked++;
                break;
            case 'Open':
                open++;
                break;
            default:
                break;
        }
        if (IsProjectTaskOverdue(item, now)) overdue++;
        if (item.Status !== 'Cancelled') {
            pctSum += item.RollupPercentComplete;
            pctDenom++;
        }
    }

    return {
        TotalTasks: items.length,
        RootWorkstreamCount: rootCount,
        CompletedCount: completed,
        InProgressCount: inProgress,
        BlockedCount: blocked,
        OpenCount: open,
        OverdueCount: overdue,
        AveragePercentComplete: pctDenom > 0 ? Math.round(pctSum / pctDenom) : 0,
    };
}

/** Filters Project task items by status bucket and search query. */
export function FilterProjectWorkstreamItems(
    items: readonly ProjectWorkstreamItem[],
    bucket: ProjectTasksFilterBucket,
    searchQuery: string,
    rootsOnly = false,
): ProjectWorkstreamItem[] {
    const q = searchQuery.trim().toLowerCase();
    return items.filter((item) => {
        if (rootsOnly && !item.IsRootWorkstream) return false;
        if (bucket === 'active' && isTerminalStatus(item.Status)) return false;
        if (bucket === 'blocked' && item.Status !== 'Blocked') return false;
        if (bucket === 'completed' && item.Status !== 'Completed') return false;
        if (q.length > 0) {
            const matchesName = item.Name.toLowerCase().includes(q);
            const matchesType = (item.TypeName ?? '').toLowerCase().includes(q);
            const matchesAssignee = item.Assignees.some((a) => a.DisplayName.toLowerCase().includes(q));
            if (!matchesName && !matchesType && !matchesAssignee) return false;
        }
        return true;
    });
}

/**
 * Pure merge of a Task's direct `ProjectID` FK and its polymorphic `MJ: Project Record Links`
 * into a deduplicated list of Workspace Project summaries (direct FK first, then pinned, then by name).
 */
export function MergeWorkspaceProjectsForTask(params: {
    directProjectId: string | null | undefined;
    directProjectName?: string | null;
    recordLinks: readonly RawTaskProjectRecordLinkRow[];
    projectDetailsById?: ReadonlyMap<string, RawWorkspaceProjectRow>;
}): WorkspaceProjectSummary[] {
    const byId = new Map<string, WorkspaceProjectSummary>();

    if (params.directProjectId && IsValidUUID(params.directProjectId)) {
        const normId = NormalizeUUID(params.directProjectId);
        const detail = params.projectDetailsById?.get(normId);
        byId.set(normId, {
            ProjectID: params.directProjectId,
            ProjectName:
                (detail?.Name ?? '').trim() ||
                (params.directProjectName ?? '').trim() ||
                'Workspace Project',
            ProjectColor: detail?.Color ?? null,
            ProjectIcon: detail?.Icon ?? null,
            Source: 'direct-fk',
            IsPinned: false,
        });
    }

    for (const link of params.recordLinks) {
        if (!link?.ProjectID || !IsValidUUID(link.ProjectID)) continue;
        const normId = NormalizeUUID(link.ProjectID);
        const existing = byId.get(normId);
        const detail = params.projectDetailsById?.get(normId);
        const resolvedName =
            (detail?.Name ?? '').trim() ||
            (link.Project ?? '').trim() ||
            existing?.ProjectName ||
            'Workspace Project';

        if (existing) {
            byId.set(normId, {
                ...existing,
                ProjectName: resolvedName,
                ProjectColor: detail?.Color ?? existing.ProjectColor,
                ProjectIcon: detail?.Icon ?? existing.ProjectIcon,
                Source: 'both',
                IsPinned: existing.IsPinned || Boolean(link.IsPinned),
            });
        } else {
            byId.set(normId, {
                ProjectID: link.ProjectID,
                ProjectName: resolvedName,
                ProjectColor: detail?.Color ?? null,
                ProjectIcon: detail?.Icon ?? null,
                Source: 'record-link',
                IsPinned: Boolean(link.IsPinned),
            });
        }
    }

    return Array.from(byId.values()).sort((a, b) => {
        const aDirect = a.Source === 'direct-fk' || a.Source === 'both';
        const bDirect = b.Source === 'direct-fk' || b.Source === 'both';
        if (aDirect !== bDirect) return aDirect ? -1 : 1;
        if (a.IsPinned !== b.IsPinned) return a.IsPinned ? -1 : 1;
        return a.ProjectName.localeCompare(b.ProjectName);
    });
}

/**
 * Loads all Tasks & Workstreams linked to an `MJ: Projects` record via direct `Task.ProjectID`
 * OR polymorphic `MJ: Project Record Links`, obeying all 5 BizApps Performance & Caching rules:
 * - Gated on `CanReadEntity` (zero unauthorized GraphQL calls, graceful when `MJ: Project Record Links` is absent)
 * - Batched via `rv.RunViews([...])` with `ResultType: 'simple'` and explicit `Fields` projections
 * - Zero `CacheLocal: true` on RLS entities; zero raw base-view SQL subqueries
 * - Assignees resolved through `TasksEngineBase.Instance.GetOrLoadPeopleByIds` and `TaskRoleById`
 */
export async function LoadProjectTasksAndWorkstreams(
    projectId: string | null | undefined,
    provider?: IMetadataProvider | null,
    contextUser?: UserInfo,
): Promise<ProjectTasksLoadResult> {
    if (!projectId || !IsValidUUID(projectId)) {
        return {
            Success: true,
            CanReadTasks: false,
            CanCreateTasks: false,
            IsTruncated: false,
            Items: [],
            RootWorkstreams: [],
            Rollup: EmptyProjectTasksRollup(),
        };
    }

    const md = provider ?? TasksEngineBase.Instance.ProviderToUse ?? Metadata.Provider;
    const effectiveUser = contextUser ?? md.CurrentUser;
    const engine = TasksEngineBase.Instance;
    const limits = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards;

    try {
        await engine.Config(false, effectiveUser, md);
        const tasksEntity = md.EntityByName(TASKS_ENGINE_ENTITIES.Tasks);
        if (!tasksEntity || !engine.CanReadEntity(TASKS_ENGINE_ENTITIES.Tasks, md, effectiveUser)) {
            return {
                Success: true,
                CanReadTasks: false,
                CanCreateTasks: false,
                IsTruncated: false,
                Items: [],
                RootWorkstreams: [],
                Rollup: EmptyProjectTasksRollup(),
            };
        }

        const canCreateTasks = Boolean(
            effectiveUser ? tasksEntity.GetUserPermisions(effectiveUser)?.CanCreate : false,
        );
        const hasProjectIdField = tasksEntity.Fields.some((f) => f.Name.toLowerCase() === 'projectid');
        const canReadProjectRecordLinks = Boolean(
            md.EntityByName(MJ_PROJECT_RECORD_LINKS_ENTITY_NAME) &&
                engine.CanReadEntity(MJ_PROJECT_RECORD_LINKS_ENTITY_NAME, md, effectiveUser),
        );
        const canReadAssignments = engine.CanReadEntity(
            TASKS_ENGINE_ENTITIES.TaskAssignments,
            md,
            effectiveUser,
        );

        const rv = createRunView(md);
        const safeProjectId = GuidLiteral(projectId, 'ProjectID');
        const taskFields = [
            'ID',
            'Name',
            'Description',
            'Status',
            'Priority',
            'DueAt',
            'StartedAt',
            'PercentComplete',
            'ParentID',
            'RootParentID',
            'ParentIDChildCount',
            'TypeID',
            'Type',
            ...(hasProjectIdField ? ['ProjectID'] : []),
            'Sequence',
        ];

        // Batch 1: direct-FK tasks + polymorphic MJ: Project Record Links for Tasks
        const batch1: RunViewParams[] = [];
        let directIdx = -1;
        let linksIdx = -1;

        if (hasProjectIdField) {
            directIdx = batch1.length;
            batch1.push({
                EntityName: TASKS_ENGINE_ENTITIES.Tasks,
                ExtraFilter: `ProjectID = ${safeProjectId}`,
                Fields: taskFields,
                OrderBy: 'Sequence ASC, Name ASC',
                MaxRows: limits.BriefingTasksMaxRows,
                ResultType: 'simple',
            });
        }

        if (canReadProjectRecordLinks) {
            linksIdx = batch1.length;
            batch1.push({
                EntityName: MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
                ExtraFilter: `ProjectID = ${safeProjectId} AND EntityID = ${GuidLiteral(tasksEntity.ID, 'TasksEntityID')}`,
                Fields: ['ID', 'RecordID', 'DisplayLabel', 'IsPinned', 'ProjectLinkTypeID', 'ProjectLinkType'],
                OrderBy: 'IsPinned DESC, SortOrder ASC',
                MaxRows: limits.BriefingTasksMaxRows,
                ResultType: 'simple',
            });
        }

        if (batch1.length === 0) {
            return {
                Success: true,
                CanReadTasks: true,
                CanCreateTasks: canCreateTasks,
                IsTruncated: false,
                Items: [],
                RootWorkstreams: [],
                Rollup: EmptyProjectTasksRollup(),
            };
        }

        const batch1Results = await rv.RunViews(batch1, effectiveUser);
        if (directIdx >= 0 && !batch1Results[directIdx]?.Success) {
            const err = batch1Results[directIdx]?.ErrorMessage || 'Failed to load project tasks.';
            LogError(err);
            return {
                Success: false,
                CanReadTasks: true,
                CanCreateTasks: canCreateTasks,
                IsTruncated: false,
                Items: [],
                RootWorkstreams: [],
                Rollup: EmptyProjectTasksRollup(),
                ErrorMessage: err,
            };
        }

        const directTasks: RawProjectTaskRow[] =
            directIdx >= 0 ? ((batch1Results[directIdx]?.Results as RawProjectTaskRow[]) ?? []) : [];
        const recordLinks: RawProjectRecordLinkToTaskRow[] =
            linksIdx >= 0 && batch1Results[linksIdx]?.Success
                ? ((batch1Results[linksIdx]?.Results as RawProjectRecordLinkToTaskRow[]) ?? [])
                : [];

        const isTruncated =
            directTasks.length >= limits.BriefingTasksMaxRows ||
            recordLinks.length >= limits.BriefingTasksMaxRows;

        const directIdSet = new Set(directTasks.map((t) => NormalizeUUID(t.ID)));
        const missingLinkedTaskIds: string[] = [];
        const seenMissing = new Set<string>();
        for (const link of recordLinks) {
            if (!link?.RecordID || !IsValidUUID(link.RecordID)) continue;
            const norm = NormalizeUUID(link.RecordID);
            if (!directIdSet.has(norm) && !seenMissing.has(norm)) {
                seenMissing.add(norm);
                missingLinkedTaskIds.push(link.RecordID);
            }
        }

        // Batch 2: hydrate any polymorphic-only Tasks + fetch assignments & subtrees for direct Tasks
        // Use RootParentID || ID so mid-tree linked tasks also fetch their entire subtree for accurate rollups.
        const directTaskIds = directTasks.map((t) => t.ID).filter((id) => IsValidUUID(id));
        const fetchedRootIds = new Set<string>();
        const directSubtreeRootIds: string[] = [];
        for (const t of directTasks) {
            const candidateRoot = t.RootParentID && IsValidUUID(t.RootParentID) ? t.RootParentID : t.ID;
            if (!IsValidUUID(candidateRoot)) continue;
            const norm = NormalizeUUID(candidateRoot);
            if (!fetchedRootIds.has(norm)) {
                fetchedRootIds.add(norm);
                directSubtreeRootIds.push(candidateRoot);
            }
        }

        const chunkSize = limits.SqlInClauseChunkSize;
        const batch2: RunViewParams[] = [];
        const missingTaskSlices: number[] = [];
        const assignmentSlices: number[] = [];
        const subtaskSlices: number[] = [];

        for (const chunk of chunkArray(missingLinkedTaskIds, chunkSize)) {
            missingTaskSlices.push(batch2.length);
            batch2.push({
                EntityName: TASKS_ENGINE_ENTITIES.Tasks,
                ExtraFilter: `ID IN (${chunk.map((id) => GuidLiteral(id, 'LinkedTaskID')).join(',')})`,
                Fields: taskFields,
                MaxRows: limits.BriefingTasksMaxRows,
                ResultType: 'simple',
            });
        }

        if (canReadAssignments) {
            for (const chunk of chunkArray(directTaskIds, chunkSize)) {
                assignmentSlices.push(batch2.length);
                batch2.push({
                    EntityName: TASKS_ENGINE_ENTITIES.TaskAssignments,
                    ExtraFilter: `TaskID IN (${chunk.map((id) => GuidLiteral(id, 'DirectTaskID')).join(',')})`,
                    Fields: ['ID', 'TaskID', 'AssigneeEntityID', 'AssigneeRecordID', 'RoleID', 'Status', 'AssigneeLabel'],
                    OrderBy: '__mj_CreatedAt ASC',
                    MaxRows: limits.BroadEntityQueryMaxRows,
                    ResultType: 'simple',
                });
            }
        }

        for (const chunk of chunkArray(directSubtreeRootIds, chunkSize)) {
            subtaskSlices.push(batch2.length);
            batch2.push({
                EntityName: TASKS_ENGINE_ENTITIES.Tasks,
                ExtraFilter: `RootParentID IN (${chunk.map((id) => GuidLiteral(id, 'DirectRootTaskID')).join(',')}) AND Status <> 'Cancelled'`,
                Fields: ['ID', 'ParentID', 'RootParentID', 'Status', 'PercentComplete'],
                MaxRows: limits.LargeTreeQueryMaxRows,
                ResultType: 'simple',
            });
        }

        const linkedTasks: RawProjectTaskRow[] = [];
        const assignmentRows: RawProjectTaskAssignmentRow[] = [];
        const subtaskRows: RawProjectSubtaskRow[] = [];

        if (batch2.length > 0) {
            const batch2Results = await rv.RunViews(batch2, effectiveUser);
            for (const idx of missingTaskSlices) {
                if (batch2Results[idx]?.Success) {
                    linkedTasks.push(...((batch2Results[idx].Results as RawProjectTaskRow[]) ?? []));
                }
            }
            for (const idx of assignmentSlices) {
                if (batch2Results[idx]?.Success) {
                    assignmentRows.push(...((batch2Results[idx].Results as RawProjectTaskAssignmentRow[]) ?? []));
                }
            }
            for (const idx of subtaskSlices) {
                if (batch2Results[idx]?.Success) {
                    subtaskRows.push(...((batch2Results[idx].Results as RawProjectSubtaskRow[]) ?? []));
                }
            }
        }

        // Batch 3 (only if polymorphic-only Tasks existed): fetch their assignments and any unfetched subtrees
        if (linkedTasks.length > 0) {
            const linkedIds = linkedTasks.map((t) => t.ID).filter((id) => IsValidUUID(id));
            const linkedSubtreeRootIds: string[] = [];
            for (const t of linkedTasks) {
                const candidateRoot = t.RootParentID && IsValidUUID(t.RootParentID) ? t.RootParentID : t.ID;
                if (!IsValidUUID(candidateRoot)) continue;
                const norm = NormalizeUUID(candidateRoot);
                if (!fetchedRootIds.has(norm)) {
                    fetchedRootIds.add(norm);
                    linkedSubtreeRootIds.push(candidateRoot);
                }
            }

            const batch3: RunViewParams[] = [];
            const extraAssignSlices: number[] = [];
            const extraSubSlices: number[] = [];

            if (canReadAssignments) {
                for (const chunk of chunkArray(linkedIds, chunkSize)) {
                    extraAssignSlices.push(batch3.length);
                    batch3.push({
                        EntityName: TASKS_ENGINE_ENTITIES.TaskAssignments,
                        ExtraFilter: `TaskID IN (${chunk.map((id) => GuidLiteral(id, 'LinkedTaskID')).join(',')})`,
                        Fields: ['ID', 'TaskID', 'AssigneeEntityID', 'AssigneeRecordID', 'RoleID', 'Status', 'AssigneeLabel'],
                        OrderBy: '__mj_CreatedAt ASC',
                        MaxRows: limits.BroadEntityQueryMaxRows,
                        ResultType: 'simple',
                    });
                }
            }

            for (const chunk of chunkArray(linkedSubtreeRootIds, chunkSize)) {
                extraSubSlices.push(batch3.length);
                batch3.push({
                    EntityName: TASKS_ENGINE_ENTITIES.Tasks,
                    ExtraFilter: `RootParentID IN (${chunk.map((id) => GuidLiteral(id, 'LinkedRootTaskID')).join(',')}) AND Status <> 'Cancelled'`,
                    Fields: ['ID', 'ParentID', 'RootParentID', 'Status', 'PercentComplete'],
                    MaxRows: limits.LargeTreeQueryMaxRows,
                    ResultType: 'simple',
                });
            }

            if (batch3.length > 0) {
                const batch3Results = await rv.RunViews(batch3, effectiveUser);
                for (const idx of extraAssignSlices) {
                    if (batch3Results[idx]?.Success) {
                        assignmentRows.push(...((batch3Results[idx].Results as RawProjectTaskAssignmentRow[]) ?? []));
                    }
                }
                for (const idx of extraSubSlices) {
                    if (batch3Results[idx]?.Success) {
                        subtaskRows.push(...((batch3Results[idx].Results as RawProjectSubtaskRow[]) ?? []));
                    }
                }
            }
        }

        const assigneesByTaskId = await resolveProjectTaskAssignees(assignmentRows, md, effectiveUser);
        const items = MergeProjectLinkedTasks({
            directTasks,
            linkedTasks,
            recordLinks,
            subtasks: subtaskRows,
            assigneesByTaskId,
        });
        const rootWorkstreams = items.filter((i) => i.IsRootWorkstream);
        const rollup = ComputeProjectTasksRollup(items);

        return {
            Success: true,
            CanReadTasks: true,
            CanCreateTasks: canCreateTasks,
            IsTruncated: isTruncated,
            Items: items,
            RootWorkstreams: rootWorkstreams,
            Rollup: rollup,
        };
    } catch (err) {
        const msg = err instanceof Error ? err.message : 'Failed to load project tasks and workstreams.';
        LogError(err);
        return {
            Success: false,
            CanReadTasks: true,
            CanCreateTasks: false,
            IsTruncated: false,
            Items: [],
            RootWorkstreams: [],
            Rollup: EmptyProjectTasksRollup(),
            ErrorMessage: msg,
        };
    }
}

async function resolveProjectTaskAssignees(
    rows: readonly RawProjectTaskAssignmentRow[],
    md: IMetadataProvider,
    contextUser?: UserInfo,
): Promise<Map<string, ProjectTaskAssigneeSummary[]>> {
    const byTask = new Map<string, ProjectTaskAssigneeSummary[]>();
    if (rows.length === 0) return byTask;

    const engine = TasksEngineBase.Instance;
    const peopleEntityId = md.EntityByName(TASKS_ENGINE_ENTITIES.People)?.ID ?? null;
    const rolesEntityId = md.EntityByName(MJ_ROLES_ENTITY_NAME)?.ID ?? null;

    const personIds: string[] = [];
    const roleIds = new Set<string>();
    const otherLookups: Array<{ EntityName: string; RecordID: string }> = [];

    for (const row of rows) {
        const isRole = Boolean(rolesEntityId && UUIDsEqual(row.AssigneeEntityID, rolesEntityId));
        const isPerson = !isRole && (!peopleEntityId || UUIDsEqual(row.AssigneeEntityID, peopleEntityId));
        if (isPerson) {
            if (IsValidUUID(row.AssigneeRecordID)) {
                personIds.push(row.AssigneeRecordID);
            }
        } else if (isRole) {
            if (IsValidUUID(row.AssigneeRecordID)) {
                roleIds.add(NormalizeUUID(row.AssigneeRecordID));
            }
        } else {
            const entityName = md.EntityByID(row.AssigneeEntityID)?.Name;
            if (entityName && row.AssigneeRecordID) {
                otherLookups.push({ EntityName: entityName, RecordID: row.AssigneeRecordID });
            }
        }
    }

    const [peopleMap, otherNamesMap] = await Promise.all([
        personIds.length > 0
            ? engine
                  .GetOrLoadPeopleByIds(personIds, md, contextUser)
                  .catch(() => new Map<string, TasksDirectoryPerson>())
            : Promise.resolve(new Map<string, TasksDirectoryPerson>()),
        resolveExternalRecordNames(otherLookups, md),
    ]);

    const roleNameById = new Map<string, string>();
    if (roleIds.size > 0 && Array.isArray(md.Roles)) {
        for (const role of md.Roles) {
            if (role?.ID && role?.Name) {
                roleNameById.set(NormalizeUUID(role.ID), role.Name);
            }
        }
    }

    for (const row of rows) {
        const taskKey = NormalizeUUID(row.TaskID);
        const isRole = Boolean(rolesEntityId && UUIDsEqual(row.AssigneeEntityID, rolesEntityId));
        const entityName = md.EntityByID(row.AssigneeEntityID)?.Name || TASKS_ENGINE_ENTITIES.People;
        const normRec = NormalizeUUID(row.AssigneeRecordID);
        const person = peopleMap.get(normRec);
        const personName = person
            ? person.FullName || `${person.FirstName ?? ''} ${person.LastName ?? ''}`.trim()
            : '';
        const roleAssigneeName = isRole ? (roleNameById.get(normRec) ?? '') : '';
        const otherName = otherNamesMap.get(`${entityName.toLowerCase()}|${normRec}`) ?? '';
        const fallbackLabel = (row.AssigneeLabel ?? '').trim();

        const summary: ProjectTaskAssigneeSummary = {
            AssignmentID: row.ID,
            AssigneeEntityName: entityName,
            AssigneeRecordID: row.AssigneeRecordID,
            DisplayName: personName || roleAssigneeName || otherName || fallbackLabel || 'Assignee',
            IsRole: isRole,
            RoleName: row.RoleID ? (engine.TaskRoleById(row.RoleID)?.Name ?? null) : null,
            Status: row.Status ?? 'Pending',
        };

        const list = byTask.get(taskKey) ?? [];
        list.push(summary);
        byTask.set(taskKey, list);
    }

    return byTask;
}

async function resolveExternalRecordNames(
    lookups: ReadonlyArray<{ EntityName: string; RecordID: string }>,
    md: IMetadataProvider,
): Promise<Map<string, string>> {
    const map = new Map<string, string>();
    if (lookups.length === 0 || typeof md.GetEntityRecordNames !== 'function') {
        return map;
    }
    try {
        const results = await md.GetEntityRecordNames(
            lookups.map((item) => ({
                EntityName: item.EntityName,
                CompositeKey: CompositeKey.FromID(item.RecordID),
            })),
        );
        for (const r of results ?? []) {
            const id = r.CompositeKey?.GetValueByIndex(0);
            if (r.Success && r.RecordName && id != null) {
                map.set(`${r.EntityName.toLowerCase()}|${NormalizeUUID(String(id))}`, r.RecordName);
            }
        }
    } catch {
        // Fallback label handles unresolved external names gracefully
    }
    return map;
}

/**
 * Loads the Workspace Project(s) associated with a single Task via direct `Task.ProjectID`
 * and/or polymorphic `MJ: Project Record Links` so the Task header and detail inspector can
 * render clickable "Workspace Project" pills that jump directly to the `MJ: Projects` form.
 */
export async function LoadWorkspaceProjectsForTask(
    task: TaskWorkspaceProjectRef | null | undefined,
    provider?: IMetadataProvider | null,
    contextUser?: UserInfo,
): Promise<WorkspaceProjectSummary[]> {
    if (!task) return [];

    const directProjectId = task.ProjectID && IsValidUUID(task.ProjectID) ? task.ProjectID : null;
    const directProjectName = (task.Project ?? '').trim() || null;
    const taskId = task.ID && IsValidUUID(task.ID) ? task.ID : null;

    if (!directProjectId && !taskId) {
        return [];
    }

    const md = provider ?? TasksEngineBase.Instance.ProviderToUse ?? Metadata.Provider;
    const effectiveUser = contextUser ?? md.CurrentUser;
    const engine = TasksEngineBase.Instance;
    const limits = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards;

    const canReadProjects = Boolean(
        md.EntityByName(MJ_PROJECTS_ENTITY_NAME) &&
            engine.CanReadEntity(MJ_PROJECTS_ENTITY_NAME, md, effectiveUser),
    );
    // Fail-closed: never expose Workspace Project titles (even from vwTasks.Project) to users
    // who lack Read access on MJ: Projects.
    if (!canReadProjects) {
        return [];
    }
    const canReadLinks = Boolean(
        taskId &&
            md.EntityByName(MJ_PROJECT_RECORD_LINKS_ENTITY_NAME) &&
            engine.CanReadEntity(MJ_PROJECT_RECORD_LINKS_ENTITY_NAME, md, effectiveUser),
    );
    const tasksEntityId = md.EntityByName(TASKS_ENGINE_ENTITIES.Tasks)?.ID ?? null;

    try {
        const rv = createRunView(md);
        let recordLinks: RawTaskProjectRecordLinkRow[] = [];
        const projectDetailsById = new Map<string, RawWorkspaceProjectRow>();

        // Batch 1: query MJ: Project Record Links for this task AND direct Project metadata if needed
        const batch1: RunViewParams[] = [];
        let linksIdx = -1;
        let directProjIdx = -1;

        if (canReadLinks && tasksEntityId && taskId) {
            linksIdx = batch1.length;
            batch1.push({
                EntityName: MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
                ExtraFilter: `EntityID = ${GuidLiteral(tasksEntityId, 'TasksEntityID')} AND RecordID = ${GuidLiteral(taskId, 'TaskID')}`,
                Fields: ['ID', 'ProjectID', 'Project', 'IsPinned'],
                OrderBy: 'IsPinned DESC, SortOrder ASC',
                MaxRows: limits.StandardListMaxRows,
                ResultType: 'simple',
            });
        }

        if (directProjectId && canReadProjects) {
            directProjIdx = batch1.length;
            batch1.push({
                EntityName: MJ_PROJECTS_ENTITY_NAME,
                ExtraFilter: `ID = ${GuidLiteral(directProjectId, 'ProjectID')}`,
                Fields: ['ID', 'Name', 'Color', 'Icon'],
                MaxRows: limits.DefaultLookupSingleRow,
                ResultType: 'simple',
            });
        }

        if (batch1.length > 0) {
            const batch1Results = await rv.RunViews(batch1, effectiveUser);
            if (linksIdx >= 0 && batch1Results[linksIdx]?.Success) {
                recordLinks = (batch1Results[linksIdx].Results as RawTaskProjectRecordLinkRow[]) ?? [];
            }
            if (directProjIdx >= 0 && batch1Results[directProjIdx]?.Success) {
                const projRows = (batch1Results[directProjIdx].Results as RawWorkspaceProjectRow[]) ?? [];
                for (const p of projRows) {
                    if (p?.ID) projectDetailsById.set(NormalizeUUID(p.ID), p);
                }
            }
        }

        // Batch 2 (only if polymorphic links point to projects we haven't hydrated details for yet)
        if (canReadProjects && recordLinks.length > 0) {
            const missingProjectIds: string[] = [];
            for (const link of recordLinks) {
                if (!link?.ProjectID || !IsValidUUID(link.ProjectID)) continue;
                const norm = NormalizeUUID(link.ProjectID);
                if (!projectDetailsById.has(norm) && !missingProjectIds.some((id) => UUIDsEqual(id, link.ProjectID))) {
                    missingProjectIds.push(link.ProjectID);
                }
            }

            if (missingProjectIds.length > 0) {
                const chunks = chunkArray(missingProjectIds, limits.SqlInClauseChunkSize);
                const projBatches: RunViewParams[] = chunks.map((chunk) => ({
                    EntityName: MJ_PROJECTS_ENTITY_NAME,
                    ExtraFilter: `ID IN (${chunk.map((id) => GuidLiteral(id, 'ProjectID')).join(',')})`,
                    Fields: ['ID', 'Name', 'Color', 'Icon'],
                    MaxRows: limits.StandardListMaxRows,
                    ResultType: 'simple',
                }));
                const projResults = await rv.RunViews(projBatches, effectiveUser);
                for (const res of projResults) {
                    if (res?.Success) {
                        for (const p of (res.Results as RawWorkspaceProjectRow[]) ?? []) {
                            if (p?.ID) projectDetailsById.set(NormalizeUUID(p.ID), p);
                        }
                    }
                }
            }
        }

        return MergeWorkspaceProjectsForTask({
            directProjectId,
            directProjectName,
            recordLinks,
            projectDetailsById,
        });
    } catch (err) {
        LogError(err);
        // Never lose a known direct ProjectID even if enrichment fails
        return MergeWorkspaceProjectsForTask({
            directProjectId,
            directProjectName,
            recordLinks: [],
        });
    }
}
