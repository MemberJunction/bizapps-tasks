import {
    BaseRemotableOperation,
    type IMetadataProvider,
    Metadata,
    type RemoteOpResult,
    RunView,
    type UserInfo,
} from '@memberjunction/core';
import type { ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import { BaseAction } from '@memberjunction/actions';
import { TypedActionPolicyGuard } from '@memberjunction/ai-core-plus';
import { EscapeSQLString, IsValidUUID, MJGlobal, NormalizeUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import {
    BuildLikeClause,
    PEOPLE_ENTITY_NAME,
    rankSimilarTasks,
    ResolveBriefingContributorBounds,
    RunWithBriefingContributorTimeout,
    SerializeBriefingPayloadWithLimit,
    TASKS_GET_MY_DAY_OP_KEY,
    TasksGetMyDayOperation,
    type TasksGetMyDayInput,
    type TasksGetMyDayOutput,
    type TasksGetMyDayTaskItem,
    TasksLimitsResolver,
    WorkReportService,
    type TaskSimilarityCandidate,
} from '@mj-biz-apps/tasks-core';
import {
    FilterGenericCreatableTaskTypes,
    IsGenericCreatableTaskType,
    IsPlanningOwnedTaskType,
    type mjBizAppsTasksTaskActivityEntity,
    type mjBizAppsTasksTaskAssignmentEntity,
    type mjBizAppsTasksTaskCheckInEntity,
    type mjBizAppsTasksTaskCommentEntity,
    type mjBizAppsTasksTaskDependencyEntity,
    type mjBizAppsTasksTaskEntity,
    type mjBizAppsTasksTaskLinkEntity,
    type mjBizAppsTasksTaskRoleEntity,
    type mjBizAppsTasksTaskTypeEntity,
    type mjBizAppsTasksWorkReportEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    AI_AGENTS_ENTITY,
    buildTaskDeepLink,
    buildWorkReportDeepLink,
    checkTypedPolicyGuard,
    CLIENT_REQUEST_KEY_PREFIX,
    failResult,
    findEntityIDByName,
    getBooleanParam,
    getDateParam,
    getNumberParam,
    getStringListParam,
    getStringParam,
    normalizeHealthStatus,
    normalizeTaskPriority,
    normalizeTaskStatus,
    normalizeTaskVisibility,
    PLANNING_TASK_TYPE_CODES,
    PLANNING_TASK_TYPE_NAMES,
    resolveCallerPerson,
    resolveOrganizationByIdentifier,
    resolvePersonByIdentifier,
    ROLES_ENTITY,
    setOutputParam,
    successResult,
    TASK_ACTIVITIES_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASK_CHECK_INS_ENTITY,
    TASK_COMMENTS_ENTITY,
    TASK_DEPENDENCIES_ENTITY,
    TASK_LINKS_ENTITY,
    TASK_ROLES_ENTITY,
    TASK_TYPES_ENTITY,
    TASKS_ENTITY,
    toIsoOrNull,
    upsertTaskOrganizationLink,
    WORK_REPORTS_ENTITY,
    type TaskStatusValue,
    type TaskVisibilityValue,
} from './action-helpers.js';

interface TaskSummaryRow {
    ID: string;
    Name: string;
    Description?: string | null;
    Status: mjBizAppsTasksTaskEntity['Status'];
    Priority: mjBizAppsTasksTaskEntity['Priority'];
    Visibility?: mjBizAppsTasksTaskEntity['Visibility'];
    DueAt: string | Date | null;
    StartedAt?: string | Date | null;
    CompletedAt?: string | Date | null;
    PercentComplete: number;
    TypeID: string;
    Type: string;
    CategoryID: string | null;
    Category: string | null;
    OrganizationID?: string | null;
    Organization?: string | null;
    ParentID: string | null;
    RootParentID?: string | null;
    BlockedReason: string | null;
    HealthStatus: mjBizAppsTasksTaskEntity['HealthStatus'];
    CreatedByPersonID?: string | null;
    CreatedByPerson?: string | null;
    __mj_UpdatedAt?: string | Date | null;
}

interface CompactTaskSummary {
    ID: string;
    Name: string;
    Status: mjBizAppsTasksTaskEntity['Status'];
    Priority: mjBizAppsTasksTaskEntity['Priority'];
    Visibility: mjBizAppsTasksTaskEntity['Visibility'];
    DueAt: string | null;
    PercentComplete: number;
    Type: string;
    Category: string | null;
    OrganizationID: string | null;
    Organization: string | null;
    ParentID: string | null;
    BlockedReason: string | null;
    HealthStatus: mjBizAppsTasksTaskEntity['HealthStatus'];
    DeepLink: string;
    [key: string]: string | number | boolean | null | undefined;
}

interface TaskTypeLookupRow {
    ID: string;
    Name: string;
    Code: string;
    IsApproval?: boolean;
    IsActive?: boolean | null;
    ExtensionEntity?: string | null;
}

interface RawTaskAssignmentRow {
    ID: string;
    TaskID: string;
    AssigneeEntityID: string;
    AssigneeEntity?: string | null;
    AssigneeRecordID: string;
    RoleID: string | null;
    Role?: string | null;
    RoleNotes?: string | null;
    Status: mjBizAppsTasksTaskAssignmentEntity['Status'];
    AssignedAt?: string | Date | null;
}

interface RawDependencyRow {
    ID: string;
    TaskID: string;
    Task?: string | null;
    DependsOnTaskID: string;
    DependsOnTask?: string | null;
    DependencyType: mjBizAppsTasksTaskDependencyEntity['DependencyType'];
}

interface RawNamedEntityRow {
    ID: string;
    Name: string;
}

function toCompactSummary(row: TaskSummaryRow): CompactTaskSummary {
    return {
        ID: row.ID,
        Name: row.Name,
        Status: row.Status,
        Priority: row.Priority,
        Visibility: row.Visibility ?? 'Team',
        DueAt: toIsoOrNull(row.DueAt),
        PercentComplete: row.PercentComplete ?? 0,
        Type: row.Type,
        Category: row.Category ?? null,
        OrganizationID: row.OrganizationID ?? null,
        Organization: row.Organization ?? null,
        ParentID: row.ParentID ?? null,
        BlockedReason: row.BlockedReason ?? null,
        HealthStatus: row.HealthStatus ?? null,
        DeepLink: buildTaskDeepLink(row.ID),
    };
}

function isPlanningTaskType(typeRow: {
    ID?: string | null;
    Code?: string | null;
    Name?: string | null;
    ExtensionEntity?: string | null;
}): boolean {
    if (IsPlanningOwnedTaskType(typeRow)) {
        return true;
    }
    const code = (typeRow.Code ?? '').trim().toUpperCase();
    const name = (typeRow.Name ?? '').trim().toLowerCase();
    return PLANNING_TASK_TYPE_CODES.has(code) || PLANNING_TASK_TYPE_NAMES.has(name);
}

async function loadAllTaskTypes(contextUser: UserInfo): Promise<TaskTypeLookupRow[]> {
    const rv = new RunView();
    const res = await rv.RunView<TaskTypeLookupRow>(
        {
            EntityName: TASK_TYPES_ENTITY,
            Fields: ['ID', 'Name', 'Code', 'IsApproval', 'IsActive', 'ExtensionEntity'],
            ResultType: 'simple',
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.WorkflowBatchMaxRows,
        },
        contextUser,
    );
    return res.Success ? (res.Results ?? []) : [];
}

async function getCallerAssignedTaskIDs(
    personID: string | null,
    contextUser: UserInfo,
): Promise<string[]> {
    const rv = new RunView();
    const clauses: string[] = [];

    if (personID && IsValidUUID(personID)) {
        const peopleEntityID = findEntityIDByName(PEOPLE_ENTITY_NAME);
        clauses.push(
            peopleEntityID
                ? `(AssigneeEntityID = '${EscapeSQLString(peopleEntityID)}' AND AssigneeRecordID = '${EscapeSQLString(personID)}')`
                : `AssigneeRecordID = '${EscapeSQLString(personID)}'`,
        );
    }

    const rolesEntityID = findEntityIDByName(ROLES_ENTITY);
    const userRoleIDs = (contextUser.UserRoles ?? [])
        .map((ur) => ur.RoleID)
        .filter((id): id is string => Boolean(id && IsValidUUID(id)));
    if (rolesEntityID && userRoleIDs.length > 0) {
        const inRoles = userRoleIDs.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
        clauses.push(`(AssigneeEntityID = '${EscapeSQLString(rolesEntityID)}' AND AssigneeRecordID IN (${inRoles}))`);
    }

    if (clauses.length === 0) return [];

    const res = await rv.RunView<{ TaskID: string }>(
        {
            EntityName: TASK_ASSIGNMENTS_ENTITY,
            ExtraFilter: clauses.join(' OR '),
            Fields: ['TaskID'],
            ResultType: 'simple',
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.LargeTreeQueryMaxRows,
        },
        contextUser,
    );
    if (!res.Success) return [];
    return Array.from(new Set((res.Results ?? []).map((r) => r.TaskID).filter((id) => IsValidUUID(id))));
}

async function trySemanticTaskSearch(
    searchText: string,
    topK: number,
    contextUser: UserInfo,
): Promise<Map<string, number>> {
    const scores = new Map<string, number>();
    const md = new Metadata();
    if (typeof md.SearchEntity !== 'function') {
        return scores;
    }
    try {
        const results = await md.SearchEntity({
            entityName: TASKS_ENTITY,
            searchText,
            options: {
                mode: 'hybrid',
                topK,
                contextUser,
            },
        });
        for (const item of results ?? []) {
            if (item.recordId) {
                scores.set(item.recordId.toLowerCase(), item.score);
            }
        }
    } catch {
        // Semantic search vector index may not be provisioned yet — fall back to lexical search safely.
    }
    return scores;
}

// =============================================================================
// 1. Find Tasks
// =============================================================================

@RegisterClass(BaseAction, 'FindTasksAction')
export class FindTasksAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const guard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Read',
        });
        if (!guard.Allowed) return guard.Failure;

        try {
            const scopeRaw = getStringParam(params, 'Scope')?.toLowerCase() ?? null;
            const mineOnly = getBooleanParam(
                params,
                'MineOnly',
                scopeRaw === 'team' ? false : true,
            );
            const scope = scopeRaw ?? (mineOnly ? 'mine' : 'team');
            const categoryID = getStringParam(params, 'CategoryID');
            const organizationID = getStringParam(params, 'OrganizationID');
            const organizationName = getStringParam(params, 'OrganizationName');
            const parentTaskID = getStringParam(params, 'ParentTaskID', 'ParentID');
            const taskTypeParam = getStringParam(params, 'TaskType', 'TypeCode');
            const priorityRaw = getStringParam(params, 'Priority');
            const statusParams = getStringListParam(params, 'Status');
            const searchText = getStringParam(params, 'SearchText', 'Query');
            const dueBefore = getDateParam(params, 'DueBefore');
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const dueAfter = getDateParam(params, 'DueAfter');
            const maxRowsRaw = getNumberParam(params, 'MaxRows', 'Limit') ?? limits.ResourceGuards.FindTasksDefaultMaxRows;
            const maxRows = Math.max(1, Math.min(limits.ResourceGuards.FindTasksMaxRowsCeiling, Math.round(maxRowsRaw)));

            if (categoryID && !IsValidUUID(categoryID)) {
                return failResult('VALIDATION_ERROR', 'CategoryID must be a valid UUID.', params);
            }
            if (organizationID && !IsValidUUID(organizationID)) {
                return failResult('VALIDATION_ERROR', 'OrganizationID must be a valid UUID.', params);
            }
            if (parentTaskID && !IsValidUUID(parentTaskID)) {
                return failResult('VALIDATION_ERROR', 'ParentTaskID must be a valid UUID.', params);
            }
            if (dueBefore === 'INVALID' || dueAfter === 'INVALID') {
                return failResult('VALIDATION_ERROR', 'DueBefore and DueAfter must be valid ISO-8601 dates.', params);
            }

            const priority = priorityRaw ? normalizeTaskPriority(priorityRaw) : null;
            if (priorityRaw && !priority) {
                return failResult(
                    'VALIDATION_ERROR',
                    `Invalid Priority '${priorityRaw}'. Expected Low, Medium, High, or Critical.`,
                    params,
                );
            }

            const statuses: TaskStatusValue[] = [];
            for (const s of statusParams) {
                const normalized = normalizeTaskStatus(s);
                if (!normalized) {
                    return failResult(
                        'VALIDATION_ERROR',
                        `Invalid Status '${s}'. Expected Open, InProgress, Blocked, Completed, or Cancelled.`,
                        params,
                    );
                }
                statuses.push(normalized);
            }

            const explicitClosedStatus = statuses.some((s) => s === 'Completed' || s === 'Cancelled');
            const includeCompleted = getBooleanParam(params, 'IncludeCompleted', explicitClosedStatus);
            const excludePlanningDefault = !taskTypeParam;
            const excludePlanningTypes = getBooleanParam(
                params,
                'ExcludePlanningTypes',
                excludePlanningDefault,
            );

            const filters: string[] = [];
            let callerPersonIDForVisibility: string | null = null;
            let callerAssignedIDsForVisibility: string[] = [];

            // Scope resolution (caller -> Person)
            if (scope !== 'team') {
                const callerPerson = await resolveCallerPerson(user);
                if (!callerPerson) {
                    return failResult(
                        'NO_PERSON_RECORD',
                        'No active MJ_BizApps_Common: People record is linked to your user account.',
                        params,
                    );
                }
                callerPersonIDForVisibility = callerPerson.ID;
                const assignedIds = await getCallerAssignedTaskIDs(callerPerson.ID, user);
                callerAssignedIDsForVisibility = assignedIds;
                if (scope === 'assignedtome') {
                    if (assignedIds.length === 0) {
                        return this.returnEmpty(params, 'No tasks assigned to you match the requested filters.');
                    }
                    filters.push(`ID IN (${assignedIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`);
                } else if (scope === 'createdbyme') {
                    filters.push(`CreatedByPersonID = '${EscapeSQLString(callerPerson.ID)}'`);
                } else if (scope === 'delegatedbyme') {
                    if (assignedIds.length > 0) {
                        const notMine = assignedIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                        filters.push(
                            `CreatedByPersonID = '${EscapeSQLString(callerPerson.ID)}' AND ID NOT IN (${notMine})`,
                        );
                    } else {
                        filters.push(`CreatedByPersonID = '${EscapeSQLString(callerPerson.ID)}'`);
                    }
                } else {
                    // Default 'mine': assigned to me OR created by me
                    if (assignedIds.length > 0) {
                        const inList = assignedIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                        filters.push(
                            `(CreatedByPersonID = '${EscapeSQLString(callerPerson.ID)}' OR ID IN (${inList}))`,
                        );
                    } else {
                        filters.push(`CreatedByPersonID = '${EscapeSQLString(callerPerson.ID)}'`);
                    }
                }
            } else {
                // Defense-in-depth visibility scoping for Scope = 'Team' alongside DB RLS:
                // never leak another user's Private task even under elevated/non-UI roles.
                const callerPerson = await resolveCallerPerson(user);
                callerPersonIDForVisibility = callerPerson?.ID ?? null;
                const assignedIds = await getCallerAssignedTaskIDs(callerPersonIDForVisibility, user);
                callerAssignedIDsForVisibility = assignedIds;

                const visibilityClauses: string[] = [`Visibility IN ('Team', 'Organization')`];
                if (callerPersonIDForVisibility) {
                    visibilityClauses.push(
                        `CreatedByPersonID = '${EscapeSQLString(callerPersonIDForVisibility)}'`,
                    );
                }
                if (assignedIds.length > 0) {
                    const inList = assignedIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                    visibilityClauses.push(`ID IN (${inList})`);
                    visibilityClauses.push(`RootParentID IN (${inList})`);
                }
                filters.push(`(${visibilityClauses.join(' OR ')})`);
            }

            // TaskType filtering + planning-type exclusion
            const allTypes = await loadAllTaskTypes(user);
            if (taskTypeParam) {
                const needle = taskTypeParam.trim().toLowerCase();
                const matchedType = allTypes.find(
                    (t) =>
                        t.Code.toLowerCase() === needle ||
                        t.Name.toLowerCase() === needle ||
                        (IsValidUUID(taskTypeParam) && UUIDsEqual(t.ID, taskTypeParam)),
                );
                if (!matchedType) {
                    return failResult(
                        'NOT_FOUND',
                        `TaskType '${taskTypeParam}' was not found.`,
                        params,
                    );
                }
                filters.push(`TypeID = '${EscapeSQLString(matchedType.ID)}'`);
            } else if (excludePlanningTypes) {
                const planningTypeIds = allTypes.filter(isPlanningTaskType).map((t) => t.ID);
                if (planningTypeIds.length > 0) {
                    const notIn = planningTypeIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                    filters.push(`(TypeID IS NULL OR TypeID NOT IN (${notIn}))`);
                }
            }

            if (statuses.length > 0) {
                filters.push(`Status IN (${statuses.map((s) => `'${EscapeSQLString(s)}'`).join(', ')})`);
            } else if (!includeCompleted) {
                filters.push(`Status NOT IN ('Completed', 'Cancelled')`);
            }

            if (priority) {
                filters.push(`Priority = '${EscapeSQLString(priority)}'`);
            }
            if (categoryID) {
                filters.push(`CategoryID = '${EscapeSQLString(categoryID)}'`);
            }
            if (parentTaskID) {
                filters.push(`ParentID = '${EscapeSQLString(parentTaskID)}'`);
            }
            if (dueBefore) {
                filters.push(`DueAt <= '${EscapeSQLString(dueBefore.toISOString())}'`);
            }
            if (dueAfter) {
                filters.push(`DueAt >= '${EscapeSQLString(dueAfter.toISOString())}'`);
            }

            if (organizationID || organizationName) {
                const orgLookup = await resolveOrganizationByIdentifier(
                    { organizationID, organizationName },
                    user,
                );
                if (orgLookup.Status === 'INVALID') {
                    return failResult('VALIDATION_ERROR', orgLookup.Message, params);
                }
                if (orgLookup.Status === 'NOT_FOUND') {
                    return failResult('NOT_FOUND', orgLookup.Message, params);
                }
                if (orgLookup.Status === 'AMBIGUOUS') {
                    setOutputParam(params, 'Candidates', JSON.stringify(orgLookup.Candidates));
                    return failResult('AMBIGUOUS', orgLookup.Message, params);
                }
                if (orgLookup.Status === 'FOUND') {
                    filters.push(`OrganizationID = '${EscapeSQLString(orgLookup.Organization.ID)}'`);
                }
            }

            // Optional semantic + lexical search
            let semanticScores: Map<string, number> | null = null;
            if (searchText) {
                semanticScores = await trySemanticTaskSearch(
                    searchText,
                    Math.max(maxRows * 2, limits.ResourceGuards.FindTasksSemanticSearchFloor),
                    user,
                );
                const nameClause = BuildLikeClause('Name', searchText, { provider: Metadata.Provider });
                const descClause = BuildLikeClause('Description', searchText, { provider: Metadata.Provider });
                const semanticIds = Array.from(semanticScores.keys()).filter((id) => IsValidUUID(id));
                if (semanticIds.length > 0) {
                    const inSemantic = semanticIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                    filters.push(
                        `(ID IN (${inSemantic}) OR ${nameClause} OR ${descClause})`,
                    );
                } else {
                    filters.push(`(${nameClause} OR ${descClause})`);
                }
            }

            const rv = new RunView();
            const res = await rv.RunView<TaskSummaryRow>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: filters.join(' AND '),
                    Fields: [
                        'ID',
                        'Name',
                        'Description',
                        'Status',
                        'Priority',
                        'Visibility',
                        'DueAt',
                        'PercentComplete',
                        'TypeID',
                        'Type',
                        'CategoryID',
                        'Category',
                        'OrganizationID',
                        'Organization',
                        'ParentID',
                        'RootParentID',
                        'BlockedReason',
                        'HealthStatus',
                        'CreatedByPersonID',
                        '__mj_UpdatedAt',
                    ],
                    OrderBy: 'DueAt ASC, __mj_UpdatedAt DESC',
                    MaxRows: searchText ? Math.min(limits.ResourceGuards.FindTasksSearchFetchCeiling, maxRows * 3) : maxRows,
                    ResultType: 'simple',
                },
                user,
            );

            if (!res.Success) {
                return failResult('ERROR', res.ErrorMessage ?? 'Failed to query tasks.', params);
            }

            let rows = res.Results ?? [];
            if (scope === 'team') {
                const assignedNorm = new Set(callerAssignedIDsForVisibility.map((id) => NormalizeUUID(id)));
                rows = rows.filter((r) => {
                    if ((r.Visibility ?? 'Team') !== 'Private') return true;
                    if (callerPersonIDForVisibility && r.CreatedByPersonID && UUIDsEqual(r.CreatedByPersonID, callerPersonIDForVisibility)) {
                        return true;
                    }
                    if (assignedNorm.has(NormalizeUUID(r.ID))) return true;
                    if (r.RootParentID && assignedNorm.has(NormalizeUUID(r.RootParentID))) return true;
                    return false;
                });
            }
            if (excludePlanningTypes && !taskTypeParam) {
                // Defensive in-memory filter in case TaskType metadata wasn't returned in mock environments
                rows = rows.filter((r) => !PLANNING_TASK_TYPE_NAMES.has((r.Type ?? '').trim().toLowerCase()));
            }

            if (searchText && semanticScores && semanticScores.size > 0) {
                rows = [...rows].sort((a, b) => {
                    const scoreA = semanticScores?.get(a.ID.toLowerCase()) ?? 0;
                    const scoreB = semanticScores?.get(b.ID.toLowerCase()) ?? 0;
                    return scoreB - scoreA;
                });
            }

            const sliced = rows.slice(0, maxRows).map(toCompactSummary);
            const masked = TypedActionPolicyGuard.MaskRows(sliced, guard.DeniedFieldPatterns);

            const summary = `Found ${masked.length} task(s).`;
            setOutputParam(params, 'Tasks', JSON.stringify(masked));
            setOutputParam(params, 'TotalCount', masked.length);
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }

    private returnEmpty(params: RunActionParams, summary: string): ActionResultSimple {
        setOutputParam(params, 'Tasks', '[]');
        setOutputParam(params, 'TotalCount', 0);
        setOutputParam(params, 'Summary', summary);
        return successResult(summary, params);
    }
}

// =============================================================================
// 2. Get Task
// =============================================================================

@RegisterClass(BaseAction, 'GetTaskAction')
export class GetTaskAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const taskID = getStringParam(params, 'TaskID');
        if (!taskID || !IsValidUUID(taskID)) {
            return failResult('VALIDATION_ERROR', 'A valid TaskID UUID is required.', params);
        }

        const guard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Read',
        });
        if (!guard.Allowed) return guard.Failure;

        try {
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const rv = new RunView();
            const escapedId = EscapeSQLString(taskID);
            const [
                taskRes,
                assignRes,
                blockedByRes,
                blocksRes,
                commentsRes,
                checkInsRes,
                linksRes,
                subTasksRes,
            ] = await Promise.all([
                rv.RunView<TaskSummaryRow>(
                    {
                        EntityName: TASKS_ENTITY,
                        ExtraFilter: `ID = '${escapedId}'`,
                        MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<RawTaskAssignmentRow>(
                    {
                        EntityName: TASK_ASSIGNMENTS_ENTITY,
                        ExtraFilter: `TaskID = '${escapedId}'`,
                        Fields: ['ID', 'TaskID', 'AssigneeEntityID', 'AssigneeEntity', 'AssigneeRecordID', 'RoleID', 'Role', 'RoleNotes', 'Status', 'AssignedAt'],
                        MaxRows: limits.ResourceGuards.StandardListMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<RawDependencyRow>(
                    {
                        EntityName: TASK_DEPENDENCIES_ENTITY,
                        ExtraFilter: `TaskID = '${escapedId}'`,
                        Fields: ['ID', 'TaskID', 'DependsOnTaskID', 'DependsOnTask', 'DependencyType'],
                        MaxRows: limits.ResourceGuards.StandardListMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<RawDependencyRow>(
                    {
                        EntityName: TASK_DEPENDENCIES_ENTITY,
                        ExtraFilter: `DependsOnTaskID = '${escapedId}'`,
                        Fields: ['ID', 'TaskID', 'Task', 'DependsOnTaskID', 'DependencyType'],
                        MaxRows: limits.ResourceGuards.StandardListMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<Pick<mjBizAppsTasksTaskCommentEntity, 'ID' | 'PersonID' | 'Person' | 'Content' | '__mj_CreatedAt'>>(
                    {
                        EntityName: TASK_COMMENTS_ENTITY,
                        ExtraFilter: `TaskID = '${escapedId}'`,
                        Fields: ['ID', 'PersonID', 'Person', 'Content', '__mj_CreatedAt'],
                        OrderBy: '__mj_CreatedAt DESC',
                        MaxRows: limits.ResourceGuards.RecentContextMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<Pick<mjBizAppsTasksTaskCheckInEntity, 'ID' | 'AuthorPerson' | 'HealthStatus' | 'ConfidenceScore' | 'PercentComplete' | 'Summary' | 'Blockers' | 'NextSteps' | 'CheckInAt'>>(
                    {
                        EntityName: TASK_CHECK_INS_ENTITY,
                        ExtraFilter: `TaskID = '${escapedId}'`,
                        Fields: ['ID', 'AuthorPerson', 'HealthStatus', 'ConfidenceScore', 'PercentComplete', 'Summary', 'Blockers', 'NextSteps', 'CheckInAt'],
                        OrderBy: 'CheckInAt DESC',
                        MaxRows: limits.ResourceGuards.RecentContextMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<Pick<mjBizAppsTasksTaskLinkEntity, 'ID' | 'EntityID' | 'Entity' | 'RecordID' | 'Description'>>(
                    {
                        EntityName: TASK_LINKS_ENTITY,
                        ExtraFilter: `TaskID = '${escapedId}'`,
                        Fields: ['ID', 'EntityID', 'Entity', 'RecordID', 'Description'],
                        MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                rv.RunView<TaskSummaryRow>(
                    {
                        EntityName: TASKS_ENTITY,
                        ExtraFilter: `ParentID = '${escapedId}'`,
                        Fields: ['ID', 'Name', 'Status', 'Priority', 'DueAt', 'PercentComplete', 'Type', 'Category', 'OrganizationID', 'Organization', 'ParentID', 'BlockedReason', 'HealthStatus'],
                        OrderBy: 'Sequence ASC, DueAt ASC',
                        MaxRows: limits.ResourceGuards.RelatedSearchMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
            ]);

            const task = taskRes.Success ? taskRes.Results?.[0] : undefined;
            if (!task) {
                return failResult('NOT_FOUND', `Task '${taskID}' was not found or is not accessible.`, params);
            }

            const baseDetail: Record<string, string | number | boolean | null | undefined> = {
                ID: task.ID,
                Name: task.Name,
                Description: task.Description ?? null,
                Status: task.Status,
                Priority: task.Priority,
                Visibility: task.Visibility ?? 'Team',
                DueAt: toIsoOrNull(task.DueAt),
                StartedAt: toIsoOrNull(task.StartedAt),
                CompletedAt: toIsoOrNull(task.CompletedAt),
                PercentComplete: task.PercentComplete ?? 0,
                Type: task.Type,
                Category: task.Category ?? null,
                OrganizationID: task.OrganizationID ?? null,
                Organization: task.Organization ?? null,
                ParentID: task.ParentID ?? null,
                BlockedReason: task.BlockedReason ?? null,
                HealthStatus: task.HealthStatus ?? null,
                CreatedByPersonID: task.CreatedByPersonID ?? null,
                CreatedByPerson: task.CreatedByPerson ?? null,
                DeepLink: buildTaskDeepLink(task.ID),
            };
            const maskedTask = TypedActionPolicyGuard.MaskRecord(baseDetail, guard.DeniedFieldPatterns);

            const subTasks = TypedActionPolicyGuard.MaskRows(
                (subTasksRes.Success ? (subTasksRes.Results ?? []) : []).map(toCompactSummary),
                guard.DeniedFieldPatterns,
            );

            const payload = {
                ...maskedTask,
                Assignments: (assignRes.Success ? (assignRes.Results ?? []) : []).map((a) => ({
                    ID: a.ID,
                    AssigneeEntity: a.AssigneeEntity ?? a.AssigneeEntityID,
                    AssigneeRecordID: a.AssigneeRecordID,
                    Role: a.Role ?? null,
                    RoleNotes: a.RoleNotes ?? null,
                    Status: a.Status,
                    AssignedAt: toIsoOrNull(a.AssignedAt),
                })),
                Dependencies: {
                    BlockedBy: (blockedByRes.Success ? (blockedByRes.Results ?? []) : []).map((d) => ({
                        ID: d.ID,
                        DependsOnTaskID: d.DependsOnTaskID,
                        DependsOnTask: d.DependsOnTask ?? null,
                        DependencyType: d.DependencyType,
                    })),
                    Blocks: (blocksRes.Success ? (blocksRes.Results ?? []) : []).map((d) => ({
                        ID: d.ID,
                        TaskID: d.TaskID,
                        Task: d.Task ?? null,
                        DependencyType: d.DependencyType,
                    })),
                },
                RecentComments: (commentsRes.Success ? (commentsRes.Results ?? []) : []).map((c) => ({
                    ID: c.ID,
                    Person: c.Person,
                    Content: c.Content,
                    CreatedAt: toIsoOrNull(c.__mj_CreatedAt),
                })),
                RecentCheckIns: (checkInsRes.Success ? (checkInsRes.Results ?? []) : []).map((ci) => ({
                    ID: ci.ID,
                    AuthorPerson: ci.AuthorPerson ?? null,
                    HealthStatus: ci.HealthStatus,
                    ConfidenceScore: ci.ConfidenceScore ?? null,
                    PercentComplete: ci.PercentComplete ?? null,
                    Summary: ci.Summary,
                    Blockers: ci.Blockers ?? null,
                    NextSteps: ci.NextSteps ?? null,
                    CheckInAt: toIsoOrNull(ci.CheckInAt),
                })),
                Links: (linksRes.Success ? (linksRes.Results ?? []) : []).map((l) => ({
                    ID: l.ID,
                    Entity: l.Entity,
                    RecordID: l.RecordID,
                    Description: l.Description ?? null,
                })),
                SubTasks: subTasks,
            };

            const summary = `Loaded task "${task.Name}" (${task.Status}, ${task.Priority}, ${task.PercentComplete ?? 0}%).`;
            setOutputParam(params, 'Task', JSON.stringify(payload));
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}

// =============================================================================
// 3. Create Task
// =============================================================================

@RegisterClass(BaseAction, 'CreateTaskAction')
export class CreateTaskAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const name = getStringParam(params, 'Name');
        if (!name) {
            return failResult('VALIDATION_ERROR', 'Name is required to create a task.', params);
        }

        const description = getStringParam(params, 'Description');
        const priorityRaw = getStringParam(params, 'Priority');
        const priority = priorityRaw ? normalizeTaskPriority(priorityRaw) : 'Medium';
        if (!priority) {
            return failResult(
                'VALIDATION_ERROR',
                `Invalid Priority '${priorityRaw}'. Expected Low, Medium, High, or Critical.`,
                params,
            );
        }

        const visibilityRaw = getStringParam(params, 'Visibility');
        const visibility: TaskVisibilityValue | null = visibilityRaw ? normalizeTaskVisibility(visibilityRaw) : 'Team';
        if (!visibility) {
            return failResult(
                'VALIDATION_ERROR',
                `Invalid Visibility '${visibilityRaw}'. Expected Team, Private, or Organization.`,
                params,
            );
        }

        const dueAt = getDateParam(params, 'DueAt');
        const startedAt = getDateParam(params, 'StartedAt');
        if (dueAt === 'INVALID' || startedAt === 'INVALID') {
            return failResult('VALIDATION_ERROR', 'DueAt and StartedAt must be valid ISO-8601 dates.', params);
        }

        const categoryID = getStringParam(params, 'CategoryID');
        const organizationID = getStringParam(params, 'OrganizationID');
        const organizationName = getStringParam(params, 'OrganizationName');
        const parentTaskID = getStringParam(params, 'ParentTaskID', 'ParentID');
        const taskTypeName = getStringParam(params, 'TaskTypeName', 'TypeCode', 'TaskType');
        const assigneePersonID = getStringParam(params, 'AssigneePersonID');
        const assigneeEmail = getStringParam(params, 'AssigneeEmail');
        const assigneeName = getStringParam(params, 'AssigneeName');
        const clientRequestKey = getStringParam(params, 'ClientRequestKey');

        if (categoryID && !IsValidUUID(categoryID)) {
            return failResult('VALIDATION_ERROR', 'CategoryID must be a valid UUID.', params);
        }
        if (organizationID && !IsValidUUID(organizationID)) {
            return failResult('VALIDATION_ERROR', 'OrganizationID must be a valid UUID.', params);
        }
        if (parentTaskID && !IsValidUUID(parentTaskID)) {
            return failResult('VALIDATION_ERROR', 'ParentTaskID must be a valid UUID.', params);
        }
        if (assigneePersonID && !IsValidUUID(assigneePersonID)) {
            return failResult('VALIDATION_ERROR', 'AssigneePersonID must be a valid UUID.', params);
        }

        const writeFields: string[] = ['Name', 'TypeID', 'Status', 'Priority', 'PercentComplete', 'CreatedByPersonID'];
        if (visibilityRaw !== null) writeFields.push('Visibility');
        if (description) writeFields.push('Description');
        if (dueAt) writeFields.push('DueAt');
        if (startedAt) writeFields.push('StartedAt');
        if (categoryID) writeFields.push('CategoryID');
        if (organizationID || organizationName) writeFields.push('OrganizationID');
        if (parentTaskID) writeFields.push('ParentID');

        const guard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Create',
            writeFields,
        });
        if (!guard.Allowed) return guard.Failure;

        try {
            const callerPerson = await resolveCallerPerson(user);
            if (!callerPerson) {
                return failResult(
                    'NO_PERSON_RECORD',
                    'No active MJ_BizApps_Common: People record is linked to your user account.',
                    params,
                );
            }

            // Idempotent ClientRequestKey lookup before creating any new record
            if (clientRequestKey) {
                const existingTask = await this.findByClientRequestKey(clientRequestKey, callerPerson.ID, user);
                if (existingTask) {
                    const summary = `Reused existing task "${existingTask.Name}" for ClientRequestKey '${clientRequestKey}'.`;
                    setOutputParam(params, 'TaskID', existingTask.ID);
                    setOutputParam(params, 'OrganizationID', existingTask.OrganizationID ?? null);
                    setOutputParam(params, 'Task', JSON.stringify(toCompactSummary(existingTask)));
                    setOutputParam(params, 'IdempotentHit', true);
                    setOutputParam(params, 'Summary', summary);
                    return successResult(summary, params);
                }
            }

            // Resolve optional Organization BEFORE persisting the task so NOT_FOUND/AMBIGUOUS leaves no orphan task
            let resolvedOrg: { ID: string; Name: string } | null = null;
            if (organizationID || organizationName) {
                const orgLookup = await resolveOrganizationByIdentifier(
                    { organizationID, organizationName },
                    user,
                );
                if (orgLookup.Status === 'INVALID') {
                    return failResult('VALIDATION_ERROR', orgLookup.Message, params);
                }
                if (orgLookup.Status === 'NOT_FOUND') {
                    return failResult('NOT_FOUND', orgLookup.Message, params);
                }
                if (orgLookup.Status === 'AMBIGUOUS') {
                    setOutputParam(params, 'Candidates', JSON.stringify(orgLookup.Candidates));
                    return failResult('AMBIGUOUS', orgLookup.Message, params);
                }
                if (orgLookup.Status === 'FOUND') {
                    resolvedOrg = orgLookup.Organization;
                }
            }

            // Resolve optional assignee BEFORE persisting the task so AMBIGUOUS/NOT_FOUND leaves no orphan task
            let resolvedAssignee: { ID: string; Name: string; Email: string | null; LinkedUserID: string | null } | null = null;
            if (assigneePersonID || assigneeEmail || assigneeName) {
                const lookup = await resolvePersonByIdentifier(
                    { personID: assigneePersonID, email: assigneeEmail, name: assigneeName },
                    user,
                );
                if (lookup.Status === 'AMBIGUOUS') {
                    setOutputParam(params, 'Candidates', JSON.stringify(lookup.Candidates));
                    return failResult('AMBIGUOUS', lookup.Message, params);
                }
                if (lookup.Status === 'NOT_FOUND') {
                    return failResult('NOT_FOUND', lookup.Message, params);
                }
                resolvedAssignee = lookup.Person;
            }

            // Resolve active creatable TaskType (reject inactive & legacy OKR / Planning-owned types)
            const allTypes = await loadAllTaskTypes(user);
            const creatableTypes = FilterGenericCreatableTaskTypes(allTypes);
            let selectedType: TaskTypeLookupRow | undefined;
            if (taskTypeName) {
                const needle = taskTypeName.trim().toLowerCase();
                selectedType = allTypes.find(
                    (t) =>
                        t.Code.toLowerCase() === needle ||
                        t.Name.toLowerCase() === needle ||
                        (IsValidUUID(taskTypeName) && UUIDsEqual(t.ID, taskTypeName)),
                );
                if (!selectedType) {
                    return failResult('NOT_FOUND', `TaskType '${taskTypeName}' was not found.`, params);
                }
                if (!IsGenericCreatableTaskType(selectedType)) {
                    return failResult(
                        'VALIDATION_ERROR',
                        `TaskType '${selectedType.Name}' (${selectedType.Code}) is inactive or managed outside generic task creation and cannot be used to create new tasks.`,
                        params,
                    );
                }
            } else {
                selectedType =
                    creatableTypes.find((t) => t.Code.toUpperCase() === 'GENERAL') ??
                    creatableTypes.find((t) => t.Name.toLowerCase() === 'general') ??
                    creatableTypes[0];
            }
            if (!selectedType) {
                return failResult(
                    'VALIDATION_ERROR',
                    'No active creatable Task Types are installed to create a task.',
                    params,
                );
            }

            const md = new Metadata();
            const task = await md.GetEntityObject<mjBizAppsTasksTaskEntity>(TASKS_ENTITY, user);
            task.NewRecord();
            task.Name = name;
            task.Description = description ?? null;
            task.TypeID = selectedType.ID;
            task.Status = 'Open';
            task.Priority = priority;
            task.Visibility = visibility;
            task.PercentComplete = 0;
            task.DueAt = dueAt;
            task.StartedAt = startedAt;
            task.CategoryID = categoryID ?? null;
            task.OrganizationID = resolvedOrg?.ID ?? null;
            task.ParentID = parentTaskID ?? null;
            task.CreatedByPersonID = callerPerson.ID;

            if (!(await task.Save())) {
                const msg = task.LatestResult?.CompleteMessage ?? 'Failed to save new task.';
                return failResult('ERROR', msg, params);
            }

            // Record idempotency key in TaskActivity
            if (clientRequestKey) {
                const act = await md.GetEntityObject<mjBizAppsTasksTaskActivityEntity>(TASK_ACTIVITIES_ENTITY, user);
                act.NewRecord();
                act.TaskID = task.ID;
                act.PersonID = callerPerson.ID;
                act.ActivityType = 'Created';
                act.NewValue = `${CLIENT_REQUEST_KEY_PREFIX}${clientRequestKey}`;
                act.Description = `Created via Create Task action (ClientRequestKey: ${clientRequestKey})`;
                await act.Save();
            }

            // Create assignment if assignee resolved (TaskAssignmentEntityServer triggers
            // the coalesced per-user 'tasks-inbox' CoS wake post-commit for all pathways)
            if (resolvedAssignee) {
                const peopleEntityID = findEntityIDByName(PEOPLE_ENTITY_NAME);
                if (peopleEntityID) {
                    const assignment = await md.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                        TASK_ASSIGNMENTS_ENTITY,
                        user,
                    );
                    assignment.NewRecord();
                    assignment.TaskID = task.ID;
                    assignment.AssigneeEntityID = peopleEntityID;
                    assignment.AssigneeRecordID = resolvedAssignee.ID;
                    assignment.AssignedByPersonID = callerPerson.ID;
                    await assignment.Save();
                }
            }

            const compact: CompactTaskSummary = {
                ID: task.ID,
                Name: task.Name,
                Status: task.Status,
                Priority: task.Priority,
                Visibility: task.Visibility ?? visibility,
                DueAt: toIsoOrNull(task.DueAt),
                PercentComplete: task.PercentComplete ?? 0,
                Type: selectedType.Name,
                Category: task.Category ?? null,
                OrganizationID: task.OrganizationID ?? null,
                Organization: task.Organization ?? (resolvedOrg?.Name ? resolvedOrg.Name : null),
                ParentID: task.ParentID ?? null,
                BlockedReason: task.BlockedReason ?? null,
                HealthStatus: task.HealthStatus ?? null,
                DeepLink: buildTaskDeepLink(task.ID),
            };

            const assignedSuffix = resolvedAssignee ? ` and assigned to ${resolvedAssignee.Name}` : '';
            const summary = `Created task "${task.Name}" (${task.ID})${assignedSuffix}.`;
            setOutputParam(params, 'TaskID', task.ID);
            setOutputParam(params, 'OrganizationID', task.OrganizationID ?? null);
            setOutputParam(params, 'Task', JSON.stringify(compact));
            setOutputParam(params, 'IdempotentHit', false);
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }

    private async findByClientRequestKey(
        clientRequestKey: string,
        callerPersonID: string,
        user: UserInfo,
    ): Promise<TaskSummaryRow | null> {
        const singleRowMax = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;
        const rv = new RunView();
        const marker = `${CLIENT_REQUEST_KEY_PREFIX}${clientRequestKey}`;
        const actRes = await rv.RunView<{ TaskID: string }>(
            {
                EntityName: TASK_ACTIVITIES_ENTITY,
                ExtraFilter:
                    `ActivityType = 'Created' ` +
                    `AND PersonID = '${EscapeSQLString(callerPersonID)}' ` +
                    `AND NewValue = '${EscapeSQLString(marker)}'`,
                Fields: ['TaskID'],
                OrderBy: '__mj_CreatedAt DESC',
                MaxRows: singleRowMax,
                ResultType: 'simple',
            },
            user,
        );
        const existingTaskID = actRes.Success ? actRes.Results?.[0]?.TaskID : undefined;
        if (!existingTaskID || !IsValidUUID(existingTaskID)) return null;

        const taskRes = await rv.RunView<TaskSummaryRow>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `ID = '${EscapeSQLString(existingTaskID)}'`,
                MaxRows: singleRowMax,
                ResultType: 'simple',
            },
            user,
        );
        return taskRes.Success ? (taskRes.Results?.[0] ?? null) : null;
    }
}

// =============================================================================
// 4. Update Task
// =============================================================================

@RegisterClass(BaseAction, 'UpdateTaskAction')
export class UpdateTaskAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const taskID = getStringParam(params, 'TaskID');
        if (!taskID || !IsValidUUID(taskID)) {
            return failResult('VALIDATION_ERROR', 'A valid TaskID UUID is required.', params);
        }

        const name = getStringParam(params, 'Name');
        const description = getStringParam(params, 'Description');
        const statusRaw = getStringParam(params, 'Status');
        const priorityRaw = getStringParam(params, 'Priority');
        const visibilityRaw = getStringParam(params, 'Visibility');
        const dueAt = getDateParam(params, 'DueAt', 'ExpectedCompletionAt');
        const startedAt = getDateParam(params, 'StartedAt');
        const percentComplete = getNumberParam(params, 'PercentComplete');
        const blockedReason = getStringParam(params, 'BlockedReason');
        const categoryID = getStringParam(params, 'CategoryID');
        const organizationID = getStringParam(params, 'OrganizationID');
        const healthRaw = getStringParam(params, 'HealthStatus');
        const confidenceScore = getNumberParam(params, 'ConfidenceScore');

        if (dueAt === 'INVALID' || startedAt === 'INVALID') {
            return failResult('VALIDATION_ERROR', 'DueAt, ExpectedCompletionAt, and StartedAt must be valid ISO-8601 dates.', params);
        }
        if (categoryID && !IsValidUUID(categoryID)) {
            return failResult('VALIDATION_ERROR', 'CategoryID must be a valid UUID.', params);
        }
        if (organizationID && !IsValidUUID(organizationID)) {
            return failResult('VALIDATION_ERROR', 'OrganizationID must be a valid UUID.', params);
        }
        if (percentComplete != null && (percentComplete < 0 || percentComplete > 100)) {
            return failResult('VALIDATION_ERROR', 'PercentComplete must be between 0 and 100.', params);
        }
        if (confidenceScore != null && (confidenceScore < 0 || confidenceScore > 100)) {
            return failResult('VALIDATION_ERROR', 'ConfidenceScore must be between 0 and 100.', params);
        }

        const status = statusRaw ? normalizeTaskStatus(statusRaw) : null;
        if (statusRaw && !status) {
            return failResult('VALIDATION_ERROR', `Invalid Status '${statusRaw}'.`, params);
        }
        const priority = priorityRaw ? normalizeTaskPriority(priorityRaw) : null;
        if (priorityRaw && !priority) {
            return failResult('VALIDATION_ERROR', `Invalid Priority '${priorityRaw}'.`, params);
        }
        const visibility = visibilityRaw ? normalizeTaskVisibility(visibilityRaw) : null;
        if (visibilityRaw && !visibility) {
            return failResult(
                'VALIDATION_ERROR',
                `Invalid Visibility '${visibilityRaw}'. Expected Team, Private, or Organization.`,
                params,
            );
        }
        const healthStatus = healthRaw ? normalizeHealthStatus(healthRaw) : null;
        if (healthRaw && !healthStatus) {
            return failResult('VALIDATION_ERROR', `Invalid HealthStatus '${healthRaw}'.`, params);
        }

        const writeFields: string[] = [];
        if (name !== null) writeFields.push('Name');
        if (description !== null) writeFields.push('Description');
        if (status !== null) writeFields.push('Status');
        if (priority !== null) writeFields.push('Priority');
        if (visibility !== null) writeFields.push('Visibility');
        if (dueAt !== null) writeFields.push('DueAt');
        if (startedAt !== null) writeFields.push('StartedAt');
        if (percentComplete !== null) writeFields.push('PercentComplete');
        if (blockedReason !== null) writeFields.push('BlockedReason');
        if (categoryID !== null) writeFields.push('CategoryID');
        if (organizationID !== null) writeFields.push('OrganizationID');
        if (healthStatus !== null) writeFields.push('HealthStatus');
        if (confidenceScore !== null) writeFields.push('ConfidenceScore');

        if (writeFields.length === 0) {
            return failResult('VALIDATION_ERROR', 'At least one field to update must be supplied.', params);
        }

        try {
            const md = new Metadata();
            const task = await md.GetEntityObject<mjBizAppsTasksTaskEntity>(TASKS_ENTITY, user);
            if (!(await task.Load(taskID))) {
                return failResult('NOT_FOUND', `Task '${taskID}' was not found or is not accessible.`, params);
            }

            const guard = await checkTypedPolicyGuard({
                params,
                entityName: TASKS_ENTITY,
                operation: 'Update',
                writeFields,
                record: {
                    ID: task.ID,
                    Name: task.Name,
                    Status: task.Status,
                    Priority: task.Priority,
                    Visibility: task.Visibility,
                    CategoryID: task.CategoryID,
                    OrganizationID: task.OrganizationID,
                },
            });
            if (!guard.Allowed) return guard.Failure;

            if (name !== null) task.Name = name;
            if (description !== null) task.Description = description;
            if (status !== null) task.Status = status;
            if (priority !== null) task.Priority = priority;
            if (visibility !== null) task.Visibility = visibility;
            if (dueAt !== null) task.DueAt = dueAt;
            if (startedAt !== null) task.StartedAt = startedAt;
            if (percentComplete !== null) task.PercentComplete = Math.round(percentComplete);
            if (blockedReason !== null) task.BlockedReason = blockedReason;
            if (categoryID !== null) task.CategoryID = categoryID;
            if (organizationID !== null) task.OrganizationID = organizationID;
            if (healthStatus !== null) task.HealthStatus = healthStatus;
            if (confidenceScore !== null) task.ConfidenceScore = Math.round(confidenceScore);

            if (writeFields.length > 0) {
                if (!(await task.Save())) {
                    const msg = task.LatestResult?.CompleteMessage ?? 'Failed to update task.';
                    return failResult('ERROR', msg, params);
                }
            }

            if (organizationID) {
                await upsertTaskOrganizationLink(task.ID, organizationID, user);
            }

            const compact: CompactTaskSummary = {
                ID: task.ID,
                Name: task.Name,
                Status: task.Status,
                Priority: task.Priority,
                Visibility: task.Visibility ?? 'Team',
                DueAt: toIsoOrNull(task.DueAt),
                PercentComplete: task.PercentComplete ?? 0,
                Type: task.Type,
                Category: task.Category ?? null,
                OrganizationID: task.OrganizationID ?? null,
                Organization: task.Organization ?? null,
                ParentID: task.ParentID ?? null,
                BlockedReason: task.BlockedReason ?? null,
                HealthStatus: task.HealthStatus ?? null,
                DeepLink: buildTaskDeepLink(task.ID),
            };

            const summary = `Updated task "${task.Name}" (${writeFields.join(', ')}).`;
            setOutputParam(params, 'TaskID', task.ID);
            setOutputParam(params, 'Task', JSON.stringify(compact));
            setOutputParam(params, 'UpdatedFields', JSON.stringify(writeFields));
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}

// =============================================================================
// 5. Complete Task
// =============================================================================

@RegisterClass(BaseAction, 'CompleteTaskAction')
export class CompleteTaskAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const taskID = getStringParam(params, 'TaskID');
        if (!taskID || !IsValidUUID(taskID)) {
            return failResult('VALIDATION_ERROR', 'A valid TaskID UUID is required.', params);
        }

        const completionNote = getStringParam(params, 'CompletionNote', 'Note');

        const guard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Update',
            writeFields: ['Status', 'PercentComplete', 'CompletedAt', 'CompletionNotes'],
        });
        if (!guard.Allowed) return guard.Failure;

        try {
            const md = new Metadata();
            const task = await md.GetEntityObject<mjBizAppsTasksTaskEntity>(TASKS_ENTITY, user);
            if (!(await task.Load(taskID))) {
                return failResult('NOT_FOUND', `Task '${taskID}' was not found or is not accessible.`, params);
            }

            if (task.Status === 'Completed') {
                const summary = `Task "${task.Name}" is already completed.`;
                setOutputParam(params, 'TaskID', task.ID);
                setOutputParam(params, 'AlreadyCompleted', true);
                setOutputParam(params, 'UnblockedTaskIDs', '[]');
                setOutputParam(params, 'Summary', summary);
                return successResult(summary, params, 'ALREADY_COMPLETED');
            }

            task.Status = 'Completed';
            task.PercentComplete = 100;
            task.CompletedAt = new Date();
            if (completionNote) {
                task.CompletionNotes = completionNote;
            }

            if (!(await task.Save())) {
                const msg = task.LatestResult?.CompleteMessage ?? 'Failed to complete task.';
                return failResult('ERROR', msg, params);
            }

            if (completionNote) {
                const callerPerson = await resolveCallerPerson(user);
                if (callerPerson) {
                    const comment = await md.GetEntityObject<mjBizAppsTasksTaskCommentEntity>(
                        TASK_COMMENTS_ENTITY,
                        user,
                    );
                    comment.NewRecord();
                    comment.TaskID = task.ID;
                    comment.PersonID = callerPerson.ID;
                    comment.Content = completionNote;
                    await comment.Save();
                }
            }

            // Coalesced per-user 'tasks-inbox' CoS wakes for unblocked downstream assignees are
            // triggered post-commit by TaskEntityServer.Save; here we compute UnblockedTaskIDs for the action output.
            const unblockedTaskIDs = await this.findUnblockedDownstreamTaskIDs(task.ID, user);

            const summary =
                unblockedTaskIDs.length > 0
                    ? `Completed task "${task.Name}" and unblocked ${unblockedTaskIDs.length} downstream task(s).`
                    : `Completed task "${task.Name}".`;
            setOutputParam(params, 'TaskID', task.ID);
            setOutputParam(params, 'AlreadyCompleted', false);
            setOutputParam(params, 'UnblockedTaskIDs', JSON.stringify(unblockedTaskIDs));
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }

    private async findUnblockedDownstreamTaskIDs(
        completedTaskID: string,
        actingUser: UserInfo,
    ): Promise<string[]> {
        const rv = new RunView();
        const depsRes = await rv.RunView<{ TaskID: string; Task?: string | null }>(
            {
                EntityName: TASK_DEPENDENCIES_ENTITY,
                ExtraFilter: `DependsOnTaskID = '${EscapeSQLString(completedTaskID)}'`,
                Fields: ['TaskID', 'Task'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardBatchMaxRows,
                ResultType: 'simple',
            },
            actingUser,
        );
        const dependentRows = depsRes.Success ? (depsRes.Results ?? []) : [];
        if (dependentRows.length === 0) return [];

        const downstreamIds = Array.from(
            new Set(dependentRows.map((d) => d.TaskID).filter((id) => IsValidUUID(id))),
        );
        if (downstreamIds.length === 0) return [];

        const inDownstream = downstreamIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
        const [downstreamTasksRes, allPrereqsRes] = await Promise.all([
            rv.RunView<{ ID: string; Name: string; Status: TaskStatusValue }>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: `ID IN (${inDownstream}) AND Status NOT IN ('Completed', 'Cancelled')`,
                    Fields: ['ID', 'Name', 'Status'],
                    ResultType: 'simple',
                },
                actingUser,
            ),
            rv.RunView<{ TaskID: string; DependsOnTaskID: string }>(
                {
                    EntityName: TASK_DEPENDENCIES_ENTITY,
                    ExtraFilter: `TaskID IN (${inDownstream})`,
                    Fields: ['TaskID', 'DependsOnTaskID'],
                    ResultType: 'simple',
                },
                actingUser,
            ),
        ]);

        const openDownstream = downstreamTasksRes.Success ? (downstreamTasksRes.Results ?? []) : [];
        if (openDownstream.length === 0) return [];

        const allPrereqs = allPrereqsRes.Success ? (allPrereqsRes.Results ?? []) : [];
        const otherPrereqIds = Array.from(
            new Set(
                allPrereqs
                    .map((p) => p.DependsOnTaskID)
                    .filter((id) => IsValidUUID(id) && !UUIDsEqual(id, completedTaskID)),
            ),
        );

        const incompletePrereqIds = new Set<string>();
        if (otherPrereqIds.length > 0) {
            const prereqTasksRes = await rv.RunView<{ ID: string; Status: TaskStatusValue }>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: `ID IN (${otherPrereqIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')}) AND Status <> 'Completed'`,
                    Fields: ['ID', 'Status'],
                    ResultType: 'simple',
                },
                actingUser,
            );
            for (const row of prereqTasksRes.Success ? (prereqTasksRes.Results ?? []) : []) {
                incompletePrereqIds.add(NormalizeUUID(row.ID));
            }
        }

        const unblockedIds: string[] = [];
        for (const dsTask of openDownstream) {
            const prereqsForTask = allPrereqs.filter((p) => UUIDsEqual(p.TaskID, dsTask.ID));
            const stillBlocked = prereqsForTask.some(
                (p) =>
                    !UUIDsEqual(p.DependsOnTaskID, completedTaskID) &&
                    incompletePrereqIds.has(NormalizeUUID(p.DependsOnTaskID)),
            );
            if (!stillBlocked) {
                unblockedIds.push(dsTask.ID);
            }
        }

        return unblockedIds;
    }
}

// =============================================================================
// 6. Assign Task
// =============================================================================

@RegisterClass(BaseAction, 'AssignTaskAction')
export class AssignTaskAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const taskID = getStringParam(params, 'TaskID');
        if (!taskID || !IsValidUUID(taskID)) {
            return failResult('VALIDATION_ERROR', 'A valid TaskID UUID is required.', params);
        }

        const assigneeTypeRaw = getStringParam(params, 'AssigneeType')?.toLowerCase() ?? null;
        const assigneePersonID = getStringParam(params, 'AssigneePersonID');
        const assigneeEmail = getStringParam(params, 'AssigneeEmail');
        const assigneeName = getStringParam(params, 'AssigneeName');
        const agentID = getStringParam(params, 'AgentID');
        const agentName = getStringParam(params, 'AgentName');
        const mjRoleID = getStringParam(params, 'AssigneeRoleID', 'MJRoleID');
        const mjRoleName = getStringParam(params, 'AssigneeRoleName', 'MJRoleName', 'RoleName');
        const taskRoleRaw = getStringParam(params, 'Role', 'TaskRole', 'AssignmentRole');
        const roleNotes = getStringParam(params, 'RoleNotes');
        const replaceExisting = getBooleanParam(params, 'ReplaceExisting', false);

        const guard = await checkTypedPolicyGuard({
            params,
            entityName: TASK_ASSIGNMENTS_ENTITY,
            operation: 'Create',
            writeFields: ['TaskID', 'AssigneeEntityID', 'AssigneeRecordID', 'RoleID', 'RoleNotes'],
        });
        if (!guard.Allowed) return guard.Failure;

        if (replaceExisting) {
            const delGuard = await checkTypedPolicyGuard({
                params,
                entityName: TASK_ASSIGNMENTS_ENTITY,
                operation: 'Delete',
            });
            if (!delGuard.Allowed) return delGuard.Failure;
        }

        try {
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const rv = new RunView();
            const taskRes = await rv.RunView<{ ID: string; Name: string }>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: `ID = '${EscapeSQLString(taskID)}'`,
                    Fields: ['ID', 'Name'],
                    MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                },
                user,
            );
            const task = taskRes.Success ? taskRes.Results?.[0] : undefined;
            if (!task) {
                return failResult('NOT_FOUND', `Task '${taskID}' was not found or is not accessible.`, params);
            }

            // Determine assignee kind: Agent, Role, or Person
            const inferredType: 'agent' | 'role' | 'person' =
                assigneeTypeRaw === 'agent' || Boolean(agentID || agentName)
                    ? 'agent'
                    : assigneeTypeRaw === 'role' || Boolean(mjRoleID || mjRoleName)
                      ? 'role'
                      : 'person';

            let targetEntityName: string;
            let targetRecordID: string;
            let targetDisplayName: string;

            if (inferredType === 'agent') {
                targetEntityName = AI_AGENTS_ENTITY;
                const resolved = await this.resolveNamedRecord(AI_AGENTS_ENTITY, agentID, agentName, user);
                if (resolved.Status === 'NOT_FOUND') {
                    return failResult('NOT_FOUND', resolved.Message, params);
                }
                if (resolved.Status === 'AMBIGUOUS') {
                    setOutputParam(params, 'Candidates', JSON.stringify(resolved.Candidates));
                    return failResult('AMBIGUOUS', resolved.Message, params);
                }
                targetRecordID = resolved.Record.ID;
                targetDisplayName = resolved.Record.Name;
            } else if (inferredType === 'role') {
                targetEntityName = ROLES_ENTITY;
                const resolved = await this.resolveNamedRecord(ROLES_ENTITY, mjRoleID, mjRoleName, user);
                if (resolved.Status === 'NOT_FOUND') {
                    return failResult('NOT_FOUND', resolved.Message, params);
                }
                if (resolved.Status === 'AMBIGUOUS') {
                    setOutputParam(params, 'Candidates', JSON.stringify(resolved.Candidates));
                    return failResult('AMBIGUOUS', resolved.Message, params);
                }
                targetRecordID = resolved.Record.ID;
                targetDisplayName = resolved.Record.Name;
            } else {
                if (!assigneePersonID && !assigneeEmail && !assigneeName) {
                    return failResult(
                        'VALIDATION_ERROR',
                        'Provide AssigneePersonID, AssigneeEmail, AssigneeName, AgentID/AgentName, or AssigneeRoleID/AssigneeRoleName.',
                        params,
                    );
                }
                targetEntityName = PEOPLE_ENTITY_NAME;
                const lookup = await resolvePersonByIdentifier(
                    { personID: assigneePersonID, email: assigneeEmail, name: assigneeName },
                    user,
                );
                if (lookup.Status === 'AMBIGUOUS') {
                    setOutputParam(params, 'Candidates', JSON.stringify(lookup.Candidates));
                    return failResult('AMBIGUOUS', lookup.Message, params);
                }
                if (lookup.Status === 'NOT_FOUND') {
                    return failResult('NOT_FOUND', lookup.Message, params);
                }
                targetRecordID = lookup.Person.ID;
                targetDisplayName = lookup.Person.Name;
            }

            const targetEntityID = findEntityIDByName(targetEntityName);
            if (!targetEntityID) {
                return failResult(
                    'ERROR',
                    `Entity metadata for '${targetEntityName}' could not be resolved.`,
                    params,
                );
            }

            const taskRoleID = await this.resolveTaskRoleID(taskRoleRaw, user);
            const callerPerson = await resolveCallerPerson(user);

            // Check existing assignments
            const existingRes = await rv.RunView<mjBizAppsTasksTaskAssignmentEntity>(
                {
                    EntityName: TASK_ASSIGNMENTS_ENTITY,
                    ExtraFilter: `TaskID = '${EscapeSQLString(taskID)}'`,
                    ResultType: 'entity_object',
                    MaxRows: limits.ResourceGuards.StandardBatchMaxRows,
                },
                user,
            );
            const existingRows = existingRes.Success ? (existingRes.Results ?? []) : [];

            const alreadyAssigned = existingRows.find(
                (a) =>
                    UUIDsEqual(a.AssigneeEntityID, targetEntityID) &&
                    UUIDsEqual(a.AssigneeRecordID, targetRecordID),
            );

            if (replaceExisting) {
                for (const row of existingRows) {
                    if (alreadyAssigned && UUIDsEqual(row.ID, alreadyAssigned.ID)) continue;
                    await row.Delete();
                }
            }

            let assignmentID: string;
            if (alreadyAssigned) {
                if (taskRoleID && !UUIDsEqual(alreadyAssigned.RoleID, taskRoleID)) {
                    alreadyAssigned.RoleID = taskRoleID;
                    if (roleNotes) alreadyAssigned.RoleNotes = roleNotes;
                    await alreadyAssigned.Save();
                }
                assignmentID = alreadyAssigned.ID;
            } else {
                const md = new Metadata();
                const assignment = await md.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                    TASK_ASSIGNMENTS_ENTITY,
                    user,
                );
                assignment.NewRecord();
                assignment.TaskID = taskID;
                assignment.AssigneeEntityID = targetEntityID;
                assignment.AssigneeRecordID = targetRecordID;
                if (taskRoleID) assignment.RoleID = taskRoleID;
                if (roleNotes) assignment.RoleNotes = roleNotes;
                if (callerPerson) assignment.AssignedByPersonID = callerPerson.ID;

                if (!(await assignment.Save())) {
                    const msg = assignment.LatestResult?.CompleteMessage ?? 'Failed to save task assignment.';
                    return failResult('ERROR', msg, params);
                }
                assignmentID = assignment.ID;
            }

            // Note: TaskAssignmentEntityServer.Save triggers the coalesced per-user
            // 'tasks-inbox' CoS wake post-commit for both Person and MJ Role assignments.
            const summary = `Assigned "${task.Name}" to ${targetDisplayName} (${targetEntityName}).`;
            setOutputParam(params, 'TaskAssignmentID', assignmentID);
            setOutputParam(params, 'TaskID', taskID);
            setOutputParam(params, 'AssigneeEntity', targetEntityName);
            setOutputParam(params, 'AssigneeRecordID', targetRecordID);
            setOutputParam(params, 'AssigneeDisplayName', targetDisplayName);
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }

    private async resolveTaskRoleID(rawRole: string | null, user: UserInfo): Promise<string | null> {
        if (!rawRole) return null;
        if (IsValidUUID(rawRole)) return rawRole;

        const norm = rawRole.trim().toLowerCase();
        const canonicalName =
            norm === 'owner' || norm === 'assignee' || norm === 'primary'
                ? 'Primary'
                : norm === 'watcher' || norm === 'observer'
                  ? 'Observer'
                  : norm === 'reviewer'
                    ? 'Reviewer'
                    : rawRole.trim();

        const rv = new RunView();
        const res = await rv.RunView<Pick<mjBizAppsTasksTaskRoleEntity, 'ID' | 'Name'>>(
            {
                EntityName: TASK_ROLES_ENTITY,
                ExtraFilter: `LOWER(Name) = LOWER('${EscapeSQLString(canonicalName)}')`,
                Fields: ['ID', 'Name'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            user,
        );
        return res.Success ? (res.Results?.[0]?.ID ?? null) : null;
    }

    private async resolveNamedRecord(
        entityName: string,
        id: string | null,
        name: string | null,
        user: UserInfo,
    ): Promise<
        | { Status: 'FOUND'; Record: RawNamedEntityRow }
        | { Status: 'NOT_FOUND'; Message: string }
        | { Status: 'AMBIGUOUS'; Candidates: RawNamedEntityRow[]; Message: string }
    > {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = new RunView();
        if (id) {
            if (!IsValidUUID(id)) {
                return { Status: 'NOT_FOUND', Message: `Invalid UUID '${id}' for ${entityName}.` };
            }
            const res = await rv.RunView<RawNamedEntityRow>(
                {
                    EntityName: entityName,
                    ExtraFilter: `ID = '${EscapeSQLString(id)}'`,
                    Fields: ['ID', 'Name'],
                    MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                },
                user,
            );
            const row = res.Success ? res.Results?.[0] : undefined;
            return row
                ? { Status: 'FOUND', Record: row }
                : { Status: 'NOT_FOUND', Message: `No ${entityName} record found with ID '${id}'.` };
        }
        if (!name) {
            return { Status: 'NOT_FOUND', Message: `Name or ID is required for ${entityName}.` };
        }
        const res = await rv.RunView<RawNamedEntityRow>(
            {
                EntityName: entityName,
                ExtraFilter: BuildLikeClause('Name', name.trim(), { caseInsensitive: true, provider: Metadata.Provider }),
                Fields: ['ID', 'Name'],
                MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                ResultType: 'simple',
            },
            user,
        );
        const rows = res.Success ? (res.Results ?? []) : [];
        if (rows.length === 0) {
            return { Status: 'NOT_FOUND', Message: `No ${entityName} record matched '${name}'.` };
        }
        if (rows.length === 1) {
            return { Status: 'FOUND', Record: rows[0] };
        }
        const exact = rows.filter((r) => r.Name.toLowerCase() === name.trim().toLowerCase());
        if (exact.length === 1) {
            return { Status: 'FOUND', Record: exact[0] };
        }
        return {
            Status: 'AMBIGUOUS',
            Candidates: rows,
            Message: `Multiple ${entityName} records matched '${name}'. Please clarify by ID.`,
        };
    }
}

// =============================================================================
// 7. Add Task Update
// =============================================================================

@RegisterClass(BaseAction, 'AddTaskUpdateAction')
export class AddTaskUpdateAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const taskID = getStringParam(params, 'TaskID');
        if (!taskID || !IsValidUUID(taskID)) {
            return failResult('VALIDATION_ERROR', 'A valid TaskID UUID is required.', params);
        }

        const content = getStringParam(params, 'Content', 'Note', 'Summary');
        if (!content) {
            return failResult('VALIDATION_ERROR', 'Content (or Note) is required for a task update.', params);
        }

        const healthRaw = getStringParam(params, 'HealthStatus');
        const confidence = getNumberParam(params, 'ConfidenceScore', 'Confidence');
        const percentComplete = getNumberParam(params, 'PercentComplete');
        const blockers = getStringParam(params, 'Blockers');
        const nextSteps = getStringParam(params, 'NextSteps');
        const explicitKind = getStringParam(params, 'UpdateKind')?.toLowerCase() ?? null;

        const healthStatus = healthRaw ? normalizeHealthStatus(healthRaw) : null;
        if (healthRaw && !healthStatus) {
            return failResult('VALIDATION_ERROR', `Invalid HealthStatus '${healthRaw}'.`, params);
        }
        if (confidence != null && (confidence < 0 || confidence > 100)) {
            return failResult('VALIDATION_ERROR', 'ConfidenceScore must be between 0 and 100.', params);
        }
        if (percentComplete != null && (percentComplete < 0 || percentComplete > 100)) {
            return failResult('VALIDATION_ERROR', 'PercentComplete must be between 0 and 100.', params);
        }

        const isCheckIn =
            explicitKind === 'checkin' ||
            (explicitKind !== 'comment' &&
                Boolean(healthStatus || confidence != null || blockers || nextSteps));

        const targetEntity = isCheckIn ? TASK_CHECK_INS_ENTITY : TASK_COMMENTS_ENTITY;
        const guard = await checkTypedPolicyGuard({
            params,
            entityName: targetEntity,
            operation: 'Create',
            writeFields: isCheckIn
                ? ['TaskID', 'AuthorPersonID', 'AuthorUserID', 'Summary', 'HealthStatus', 'ConfidenceScore', 'PercentComplete', 'Blockers', 'NextSteps']
                : ['TaskID', 'PersonID', 'Content'],
        });
        if (!guard.Allowed) return guard.Failure;

        try {
            const callerPerson = await resolveCallerPerson(user);
            if (!callerPerson) {
                return failResult(
                    'NO_PERSON_RECORD',
                    'No active MJ_BizApps_Common: People record is linked to your user account.',
                    params,
                );
            }

            const rv = new RunView();
            const taskRes = await rv.RunView<{ ID: string; Name: string }>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: `ID = '${EscapeSQLString(taskID)}'`,
                    Fields: ['ID', 'Name'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                },
                user,
            );
            const task = taskRes.Success ? taskRes.Results?.[0] : undefined;
            if (!task) {
                return failResult('NOT_FOUND', `Task '${taskID}' was not found or is not accessible.`, params);
            }

            const md = new Metadata();
            if (isCheckIn) {
                const checkIn = await md.GetEntityObject<mjBizAppsTasksTaskCheckInEntity>(
                    TASK_CHECK_INS_ENTITY,
                    user,
                );
                checkIn.NewRecord();
                checkIn.TaskID = task.ID;
                checkIn.AuthorPersonID = callerPerson.ID;
                checkIn.AuthorUserID = user.ID;
                checkIn.CheckInAt = new Date();
                checkIn.HealthStatus = healthStatus ?? 'OnTrack';
                checkIn.Summary = content;
                if (confidence != null) checkIn.ConfidenceScore = Math.round(confidence);
                if (percentComplete != null) checkIn.PercentComplete = Math.round(percentComplete);
                if (blockers) checkIn.Blockers = blockers;
                if (nextSteps) checkIn.NextSteps = nextSteps;

                if (!(await checkIn.Save())) {
                    return failResult(
                        'ERROR',
                        checkIn.LatestResult?.CompleteMessage ?? 'Failed to save task check-in.',
                        params,
                    );
                }

                const summary = `Recorded check-in on "${task.Name}" (${checkIn.HealthStatus}).`;
                setOutputParam(params, 'CheckInID', checkIn.ID);
                setOutputParam(params, 'UpdateKind', 'CheckIn');
                setOutputParam(params, 'TaskID', task.ID);
                setOutputParam(params, 'Summary', summary);
                return successResult(summary, params);
            }

            const comment = await md.GetEntityObject<mjBizAppsTasksTaskCommentEntity>(
                TASK_COMMENTS_ENTITY,
                user,
            );
            comment.NewRecord();
            comment.TaskID = task.ID;
            comment.PersonID = callerPerson.ID;
            comment.Content = content;

            if (!(await comment.Save())) {
                return failResult(
                    'ERROR',
                    comment.LatestResult?.CompleteMessage ?? 'Failed to save task comment.',
                    params,
                );
            }

            const summary = `Added update comment to "${task.Name}".`;
            setOutputParam(params, 'CommentID', comment.ID);
            setOutputParam(params, 'UpdateKind', 'Comment');
            setOutputParam(params, 'TaskID', task.ID);
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}

// =============================================================================
// 8. Find Similar Tasks
// =============================================================================

@RegisterClass(BaseAction, 'FindSimilarTasksAction')
export class FindSimilarTasksAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const text = getStringParam(params, 'Text', 'Query', 'Title');
        if (!text) {
            return failResult('VALIDATION_ERROR', 'Text is required to search for similar tasks.', params);
        }

        const guard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Read',
        });
        if (!guard.Allowed) return guard.Failure;

        try {
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const windowDaysRaw = getNumberParam(params, 'WindowDays') ?? limits.Tuning.FindSimilarDefaultWindowDays;
            const windowDays = Math.max(1, Math.min(limits.RunawayGuards.FindSimilarTasksMaxWindowDays, Math.round(windowDaysRaw)));
            const minScoreRaw = getNumberParam(params, 'MinScore') ?? 0.35;
            const minScore = Math.max(0.05, Math.min(1, minScoreRaw));
            const limitRaw = getNumberParam(params, 'Limit', 'MaxRows') ?? limits.Tuning.DefaultTaskSimilarityLimit;
            const limit = Math.max(1, Math.min(limits.RunawayGuards.FindSimilarTasksMaxLimit, Math.round(limitRaw)));
            const assigneePersonIDParam = getStringParam(params, 'AssigneePersonID');
            const assigneeEmailParam = getStringParam(params, 'AssigneeEmail');

            let preferredAssigneePersonID: string | null = null;
            if (assigneePersonIDParam || assigneeEmailParam) {
                const lookup = await resolvePersonByIdentifier(
                    { personID: assigneePersonIDParam, email: assigneeEmailParam },
                    user,
                );
                if (lookup.Status === 'FOUND') {
                    preferredAssigneePersonID = lookup.Person.ID;
                }
            }

            const cutoff = new Date(Date.now() - windowDays * 24 * 60 * 60 * 1000).toISOString();
            const rv = new RunView();
            const [tasksRes, semanticScores] = await Promise.all([
                rv.RunView<TaskSummaryRow>(
                    {
                        EntityName: TASKS_ENTITY,
                        ExtraFilter: `Status IN ('Open', 'InProgress', 'Blocked') OR __mj_UpdatedAt >= '${EscapeSQLString(cutoff)}'`,
                        Fields: ['ID', 'Name', 'Description', 'Status', 'Priority', 'DueAt', '__mj_UpdatedAt'],
                        OrderBy: '__mj_UpdatedAt DESC',
                        MaxRows: limits.ResourceGuards.BriefingTasksMaxRows,
                        ResultType: 'simple',
                    },
                    user,
                ),
                trySemanticTaskSearch(text, limits.RunawayGuards.FindSimilarTasksMaxLimit, user),
            ]);

            if (!tasksRes.Success) {
                return failResult('ERROR', tasksRes.ErrorMessage ?? 'Failed to load candidate tasks.', params);
            }

            const rows = tasksRes.Results ?? [];
            const validIds = rows.map((r) => r.ID).filter((id) => IsValidUUID(id));
            const assigneesByTask = new Map<string, string[]>();
            if (validIds.length > 0 && preferredAssigneePersonID) {
                const assignRes = await rv.RunView<{ TaskID: string; AssigneeRecordID: string }>(
                    {
                        EntityName: TASK_ASSIGNMENTS_ENTITY,
                        ExtraFilter: `TaskID IN (${validIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`,
                        Fields: ['TaskID', 'AssigneeRecordID'],
                        ResultType: 'simple',
                    },
                    user,
                );
                for (const row of assignRes.Success ? (assignRes.Results ?? []) : []) {
                    const key = row.TaskID.toLowerCase();
                    const list = assigneesByTask.get(key) ?? [];
                    list.push(row.AssigneeRecordID);
                    assigneesByTask.set(key, list);
                }
            }

            const candidates: TaskSimilarityCandidate[] = rows.map((r) => ({
                ID: r.ID,
                Name: r.Name,
                Description: r.Description ?? null,
                Status: r.Status,
                Priority: r.Priority,
                DueAt: toIsoOrNull(r.DueAt),
                UpdatedAt: toIsoOrNull(r.__mj_UpdatedAt),
                AssigneePersonIDs: assigneesByTask.get(r.ID.toLowerCase()) ?? [],
            }));

            const ranked = rankSimilarTasks(text, candidates, {
                semanticScoresByTaskID: semanticScores,
                preferredAssigneePersonID,
                minScore,
                limit,
            });

            const enriched = ranked.map((m) => ({
                TaskID: m.TaskID,
                Name: m.Name,
                Status: m.Status,
                Priority: m.Priority,
                DueAt: m.DueAt,
                Score: m.Score,
                LexicalScore: m.LexicalScore,
                SemanticScore: m.SemanticScore,
                MatchReason: m.MatchReason,
                DeepLink: buildTaskDeepLink(m.TaskID),
            }));
            const masked = TypedActionPolicyGuard.MaskRows(enriched, guard.DeniedFieldPatterns);
            const hasLikelyDuplicate = ranked.length > 0 && ranked[0].Score >= 0.55;

            const summary = hasLikelyDuplicate
                ? `Found ${masked.length} similar task(s); top match "${ranked[0].Name}" (score ${ranked[0].Score}) looks like a duplicate.`
                : `Found ${masked.length} similar task(s) within the last ${windowDays} day(s).`;

            setOutputParam(params, 'Matches', JSON.stringify(masked));
            setOutputParam(params, 'HasLikelyDuplicate', hasLikelyDuplicate);
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}

// =============================================================================
// 9. Get My Tasks Briefing (Role = 'Briefing', ExposeToModel = false)
// =============================================================================

const REMOTE_OP_POLICY_PREFIX_RE = /^\[(POLICY_DENIED|APPROVAL_REQUIRED|POLICY_DEFERRED)\]\s*/;

function extractGetMyDayFailureCode(resultCode: string | undefined, message: string | undefined): string {
    if (message) {
        const match = REMOTE_OP_POLICY_PREFIX_RE.exec(message);
        if (match) return match[1];
    }
    if (resultCode && resultCode !== 'EXECUTION_ERROR') {
        return resultCode;
    }
    return 'ERROR';
}

function toCompactSummaryFromRemoteItem(item: TasksGetMyDayTaskItem): CompactTaskSummary {
    return {
        ID: item.ID,
        Name: item.Name,
        Status: item.Status,
        Priority: item.Priority,
        Visibility: item.Visibility,
        DueAt: item.DueAt,
        PercentComplete: item.PercentComplete,
        Type: item.Type,
        Category: item.Category,
        OrganizationID: item.OrganizationID,
        Organization: item.Organization,
        ParentID: item.ParentID,
        BlockedReason: item.BlockedReason,
        HealthStatus: item.HealthStatus,
        DeepLink: item.DeepLink,
    };
}

type GetMyDayDelegationOutcome =
    | { status: 'unregistered' }
    | { status: 'result'; result: RemoteOpResult<TasksGetMyDayOutput> };

async function tryExecuteGetMyDayRemoteOperation(
    input: TasksGetMyDayInput,
    user: UserInfo,
): Promise<GetMyDayDelegationOutcome> {
    const classFactory = MJGlobal.Instance?.ClassFactory;
    if (!classFactory || typeof classFactory.GetRegistration !== 'function') {
        return { status: 'unregistered' };
    }
    const registration = classFactory.GetRegistration(BaseRemotableOperation, TASKS_GET_MY_DAY_OP_KEY);
    if (!registration) {
        return { status: 'unregistered' };
    }

    let mdProvider: IMetadataProvider | undefined;
    try {
        mdProvider = Metadata.Provider;
    } catch {
        mdProvider = undefined;
    }
    if (!mdProvider) {
        return { status: 'unregistered' };
    }

    let result: RemoteOpResult<TasksGetMyDayOutput>;
    if ('RouteOperation' in mdProvider && typeof mdProvider.RouteOperation === 'function') {
        result = await new TasksGetMyDayOperation().Execute(input, { provider: mdProvider, user });
    } else if (typeof classFactory.TryCreateInstance === 'function') {
        const resolved = classFactory.TryCreateInstance<
            BaseRemotableOperation<TasksGetMyDayInput, TasksGetMyDayOutput>
        >(BaseRemotableOperation, TASKS_GET_MY_DAY_OP_KEY);
        if (!resolved.Resolved || !resolved.Instance) {
            return { status: 'unregistered' };
        }
        result = await resolved.Instance.ExecuteServer(input, {
            provider: mdProvider,
            user,
            emitProgress: () => {},
        });
    } else {
        return { status: 'unregistered' };
    }

    if (result.ResultCode === 'UNKNOWN_OPERATION' || result.ResultCode === 'NO_PROVIDER') {
        return { status: 'unregistered' };
    }
    return { status: 'result', result };
}

async function loadUnreviewedWorkReportsForBriefing(
    params: RunActionParams,
    callerPersonID: string,
    maxItems: number,
    user: UserInfo,
): Promise<Array<Record<string, string | null>>> {
    const unreviewedWorkReports: Array<Record<string, string | null>> = [];
    const wrGuard = await checkTypedPolicyGuard({
        params,
        entityName: WORK_REPORTS_ENTITY,
        operation: 'Read',
    });
    if (!wrGuard.Allowed) {
        return unreviewedWorkReports;
    }

    let directReportPersonIDs: string[] = [];
    try {
        directReportPersonIDs = await WorkReportService.Instance.ResolveDirectReportPersonIDs(
            callerPersonID,
            user,
        );
    } catch {
        directReportPersonIDs = [];
    }

    const wrClauses: string[] = [
        `(PersonID = '${EscapeSQLString(callerPersonID)}' AND Status = 'Draft')`,
    ];
    if (directReportPersonIDs.length > 0) {
        const inTeam = directReportPersonIDs.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
        wrClauses.push(`(PersonID IN (${inTeam}) AND Status = 'Submitted')`);
    }

    const rv = new RunView();
    const wrRes = await rv.RunView<
        Pick<mjBizAppsTasksWorkReportEntity, 'ID' | 'Title' | 'PersonID' | 'Person' | 'Status' | 'PeriodStart' | 'PeriodEnd'>
    >(
        {
            EntityName: WORK_REPORTS_ENTITY,
            ExtraFilter: wrClauses.join(' OR '),
            Fields: ['ID', 'Title', 'PersonID', 'Person', 'Status', 'PeriodStart', 'PeriodEnd'],
            OrderBy: 'PeriodEnd DESC',
            MaxRows: maxItems,
            ResultType: 'simple',
        },
        user,
    );
    for (const wr of wrRes.Success ? (wrRes.Results ?? []) : []) {
        const row = TypedActionPolicyGuard.MaskRecord(
            {
                ID: wr.ID,
                Title: wr.Title ?? 'Work Report',
                Person: wr.Person ?? null,
                Status: wr.Status,
                PeriodStart: toIsoOrNull(wr.PeriodStart),
                PeriodEnd: toIsoOrNull(wr.PeriodEnd),
                DeepLink: buildWorkReportDeepLink(wr.ID),
            },
            wrGuard.DeniedFieldPatterns,
        );
        unreviewedWorkReports.push(row as Record<string, string | null>);
    }
    return unreviewedWorkReports;
}

async function loadSupplementBlockedTasksForBriefing(
    callerPersonID: string,
    resolvedOrgID: string | null,
    existingBlocked: CompactTaskSummary[],
    maxItems: number,
    user: UserInfo,
): Promise<CompactTaskSummary[]> {
    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
    const [assignedIds, allTypes] = await Promise.all([
        getCallerAssignedTaskIDs(callerPersonID, user),
        loadAllTaskTypes(user),
    ]);
    const planningTypeIds = new Set(allTypes.filter(isPlanningTaskType).map((t) => NormalizeUUID(t.ID)));

    const taskScopeClauses: string[] = [`CreatedByPersonID = '${EscapeSQLString(callerPersonID)}'`];
    if (assignedIds.length > 0) {
        const inAssigned = assignedIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
        taskScopeClauses.push(`ID IN (${inAssigned})`);
    }
    const orgClause = resolvedOrgID ? ` AND OrganizationID = '${EscapeSQLString(resolvedOrgID)}'` : '';
    const rv = new RunView();
    const res = await rv.RunView<TaskSummaryRow>(
        {
            EntityName: TASKS_ENTITY,
            ExtraFilter: `(${taskScopeClauses.join(' OR ')}) AND Status = 'Blocked'${orgClause}`,
            Fields: [
                'ID',
                'Name',
                'Status',
                'Priority',
                'Visibility',
                'DueAt',
                'PercentComplete',
                'TypeID',
                'Type',
                'Category',
                'OrganizationID',
                'Organization',
                'ParentID',
                'BlockedReason',
                'HealthStatus',
                'CreatedByPersonID',
            ],
            OrderBy: 'DueAt ASC',
            MaxRows: limits.ResourceGuards.BriefingTasksMaxRows,
            ResultType: 'simple',
        },
        user,
    );
    if (!res.Success) {
        return existingBlocked;
    }

    const assignedSet = new Set(assignedIds.map((id) => NormalizeUUID(id)));
    const rows = (res.Results ?? []).filter((t) => !planningTypeIds.has(NormalizeUUID(t.TypeID)));
    const createdOnlyIds = rows
        .filter(
            (t) =>
                t.CreatedByPersonID &&
                UUIDsEqual(t.CreatedByPersonID, callerPersonID) &&
                !assignedSet.has(NormalizeUUID(t.ID)),
        )
        .map((t) => t.ID);

    const delegatedIds = new Set<string>();
    if (createdOnlyIds.length > 0) {
        const delRes = await rv.RunView<{ TaskID: string }>(
            {
                EntityName: TASK_ASSIGNMENTS_ENTITY,
                ExtraFilter: `TaskID IN (${createdOnlyIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`,
                Fields: ['TaskID'],
                MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
                ResultType: 'simple',
            },
            user,
        );
        for (const row of delRes.Success ? (delRes.Results ?? []) : []) {
            delegatedIds.add(NormalizeUUID(row.TaskID));
        }
    }

    const seen = new Set(existingBlocked.map((t) => NormalizeUUID(t.ID)));
    const merged = [...existingBlocked];
    for (const row of rows) {
        if (merged.length >= maxItems) break;
        const normId = NormalizeUUID(row.ID);
        const isMine = assignedSet.has(normId) || !delegatedIds.has(normId);
        if (!isMine || seen.has(normId)) continue;
        seen.add(normId);
        merged.push(toCompactSummary(row));
    }
    return merged;
}

function finalizeBriefingResponse(args: {
    params: RunActionParams;
    generatedAtIso: string;
    horizonDays: number;
    maxItems: number;
    maxContributorChars: number;
    resolvedOrg: { ID: string; Name: string } | null;
    deniedFieldPatterns: readonly string[];
    counts: {
        Overdue: number;
        DueToday: number;
        Upcoming: number;
        Blocked: number;
        WaitingOnOthers: number;
        PendingApprovals: number;
    };
    overdue: CompactTaskSummary[];
    dueToday: CompactTaskSummary[];
    upcoming: CompactTaskSummary[];
    blocked: CompactTaskSummary[];
    waitingOnOthers: CompactTaskSummary[];
    pendingApprovals: CompactTaskSummary[];
    unreviewedWorkReports: Array<Record<string, string | null>>;
}): ActionResultSimple {
    const {
        params,
        generatedAtIso,
        horizonDays,
        maxItems,
        maxContributorChars,
        resolvedOrg,
        deniedFieldPatterns,
        counts,
        overdue,
        dueToday,
        upcoming,
        blocked,
        waitingOnOthers,
        pendingApprovals,
        unreviewedWorkReports,
    } = args;

    const briefing = {
        GeneratedAt: generatedAtIso,
        HorizonDays: horizonDays,
        OrganizationID: resolvedOrg?.ID ?? null,
        OrganizationName: resolvedOrg?.Name || null,
        Counts: {
            Overdue: counts.Overdue,
            DueToday: counts.DueToday,
            Upcoming: counts.Upcoming,
            Blocked: counts.Blocked,
            WaitingOnOthers: counts.WaitingOnOthers,
            PendingApprovals: counts.PendingApprovals,
            UnreviewedWorkReports: unreviewedWorkReports.length,
        },
        OverdueTasks: TypedActionPolicyGuard.MaskRows(overdue.slice(0, maxItems), deniedFieldPatterns),
        DueTodayTasks: TypedActionPolicyGuard.MaskRows(dueToday.slice(0, maxItems), deniedFieldPatterns),
        UpcomingTasks: TypedActionPolicyGuard.MaskRows(upcoming.slice(0, maxItems), deniedFieldPatterns),
        BlockedTasks: TypedActionPolicyGuard.MaskRows(blocked.slice(0, maxItems), deniedFieldPatterns),
        WaitingOnOthersTasks: TypedActionPolicyGuard.MaskRows(waitingOnOthers.slice(0, maxItems), deniedFieldPatterns),
        PendingApprovalTasks: TypedActionPolicyGuard.MaskRows(pendingApprovals.slice(0, maxItems), deniedFieldPatterns),
        UnreviewedWorkReports: unreviewedWorkReports,
    };

    const summary =
        `Tasks briefing: ${counts.Overdue} overdue, ${counts.DueToday} due today, ` +
        `${counts.Upcoming} upcoming (${horizonDays}d), ${counts.Blocked} blocked, ` +
        `${counts.WaitingOnOthers} waiting on others, ${counts.PendingApprovals} pending approval(s), ` +
        `${unreviewedWorkReports.length} unreviewed work report(s).`;

    const serialized = SerializeBriefingPayloadWithLimit(
        briefing,
        [
            'OverdueTasks',
            'DueTodayTasks',
            'UpcomingTasks',
            'BlockedTasks',
            'WaitingOnOthersTasks',
            'PendingApprovalTasks',
            'UnreviewedWorkReports',
        ],
        maxContributorChars,
    );
    setOutputParam(params, 'Briefing', serialized.Json);
    setOutputParam(params, 'Summary', summary);
    return successResult(summary, params);
}

@RegisterClass(BaseAction, 'GetMyTasksBriefingAction')
export class GetMyTasksBriefingAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const taskGuard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Read',
        });
        if (!taskGuard.Allowed) return taskGuard.Failure;

        try {
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const bounds = ResolveBriefingContributorBounds({
                HorizonDays: getNumberParam(params, 'HorizonDays'),
                MaxItems: getNumberParam(params, 'MaxItems'),
            });

            return await RunWithBriefingContributorTimeout(
                async () => {
                    const horizonDays = bounds.HorizonDays;
                    const maxItems = bounds.MaxItems;
                    const organizationID = getStringParam(params, 'OrganizationID');
                    const organizationName = getStringParam(params, 'OrganizationName');

                    // Prefer delegating to canonical BizAppsTasks.GetMyDay server remote operation when registered.
                    const delegated = await tryExecuteGetMyDayRemoteOperation(
                        {
                            HorizonDays: horizonDays,
                            MaxItems: maxItems,
                            OrganizationID: organizationID,
                            OrganizationName: organizationName,
                        },
                        user,
                    );

                    if (delegated.status === 'result') {
                        const opResult = delegated.result;
                        if (!opResult.Success || !opResult.Output) {
                            const code = extractGetMyDayFailureCode(opResult.ResultCode, opResult.ErrorMessage);
                            if (code === 'AMBIGUOUS') {
                                const orgLookup = await resolveOrganizationByIdentifier(
                                    { organizationID, organizationName },
                                    user,
                                );
                                if (orgLookup.Status === 'AMBIGUOUS') {
                                    setOutputParam(params, 'Candidates', JSON.stringify(orgLookup.Candidates));
                                }
                            }
                            return failResult(
                                code,
                                opResult.ErrorMessage ?? 'Failed to load briefing tasks.',
                                params,
                            );
                        }

                        const opOutput = opResult.Output;
                        const overdue = opOutput.Overdue.map(toCompactSummaryFromRemoteItem);
                        const dueToday = opOutput.DueToday.map(toCompactSummaryFromRemoteItem);
                        const upcoming = opOutput.Upcoming.map(toCompactSummaryFromRemoteItem);
                        const waitingOnOthers = opOutput.WaitingOnOthers.map(toCompactSummaryFromRemoteItem);
                        const pendingApprovals = opOutput.ApprovalsWaitingOnMe.map(toCompactSummaryFromRemoteItem);

                        const blockedMap = new Map<string, CompactTaskSummary>();
                        for (const item of [
                            ...overdue,
                            ...dueToday,
                            ...upcoming,
                            ...pendingApprovals,
                        ]) {
                            if (item.Status === 'Blocked') {
                                const key = NormalizeUUID(item.ID);
                                if (!blockedMap.has(key)) {
                                    blockedMap.set(key, item);
                                }
                            }
                        }
                        let blocked = Array.from(blockedMap.values());
                        if (opOutput.UrgencyCounts.Blocked > blocked.length && blocked.length < maxItems) {
                            blocked = await loadSupplementBlockedTasksForBriefing(
                                opOutput.CallerPersonID,
                                opOutput.ResolvedOrganization?.ID ?? null,
                                blocked,
                                maxItems,
                                user,
                            );
                        }

                        const unreviewedWorkReports = await loadUnreviewedWorkReportsForBriefing(
                            params,
                            opOutput.CallerPersonID,
                            maxItems,
                            user,
                        );

                        return finalizeBriefingResponse({
                            params,
                            generatedAtIso: opOutput.AsOfIso,
                            horizonDays,
                            maxItems,
                            maxContributorChars: bounds.MaxContributorChars,
                            resolvedOrg: opOutput.ResolvedOrganization,
                            deniedFieldPatterns: taskGuard.DeniedFieldPatterns,
                            counts: {
                                Overdue: opOutput.UrgencyCounts.Overdue,
                                DueToday: opOutput.UrgencyCounts.DueToday,
                                Upcoming: opOutput.UrgencyCounts.Upcoming,
                                Blocked: opOutput.UrgencyCounts.Blocked,
                                WaitingOnOthers: opOutput.UrgencyCounts.WaitingOnOthers,
                                PendingApprovals: opOutput.UrgencyCounts.PendingApprovals,
                            },
                            overdue,
                            dueToday,
                            upcoming,
                            blocked,
                            waitingOnOthers,
                            pendingApprovals,
                            unreviewedWorkReports,
                        });
                    }

                    // Safe fallback when BizAppsTasks.GetMyDay is not registered in this runtime/test harness
                    const callerPerson = await resolveCallerPerson(user);
                    if (!callerPerson) {
                        return failResult(
                            'NO_PERSON_RECORD',
                            'No active MJ_BizApps_Common: People record is linked to your user account.',
                            params,
                        );
                    }

                    let resolvedOrg: { ID: string; Name: string } | null = null;
                    if (organizationID || organizationName) {
                        const orgLookup = await resolveOrganizationByIdentifier(
                            { organizationID, organizationName },
                            user,
                        );
                        if (orgLookup.Status === 'INVALID') {
                            return failResult('VALIDATION_ERROR', orgLookup.Message, params);
                        }
                        if (orgLookup.Status === 'NOT_FOUND') {
                            return failResult('NOT_FOUND', orgLookup.Message, params);
                        }
                        if (orgLookup.Status === 'AMBIGUOUS') {
                            setOutputParam(params, 'Candidates', JSON.stringify(orgLookup.Candidates));
                            return failResult('AMBIGUOUS', orgLookup.Message, params);
                        }
                        if (orgLookup.Status === 'FOUND') {
                            resolvedOrg = orgLookup.Organization;
                        }
                    }

                    const now = new Date();
                    const startOfToday = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 0, 0, 0, 0));
                    const endOfToday = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 23, 59, 59, 999));
                    const horizonEnd = new Date(endOfToday.getTime() + horizonDays * 24 * 60 * 60 * 1000);

                    const [assignedIds, allTypes] = await Promise.all([
                        getCallerAssignedTaskIDs(callerPerson.ID, user),
                        loadAllTaskTypes(user),
                    ]);

                    const approvalTypeIds = new Set(
                        allTypes.filter((t) => Boolean(t.IsApproval)).map((t) => NormalizeUUID(t.ID)),
                    );
                    const planningTypeIds = new Set(
                        allTypes.filter(isPlanningTaskType).map((t) => NormalizeUUID(t.ID)),
                    );

                    const taskScopeClauses: string[] = [`CreatedByPersonID = '${EscapeSQLString(callerPerson.ID)}'`];
                    if (assignedIds.length > 0) {
                        const inAssigned = assignedIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                        taskScopeClauses.push(`ID IN (${inAssigned})`);
                    }

                    const orgClause = resolvedOrg
                        ? ` AND OrganizationID = '${EscapeSQLString(resolvedOrg.ID)}'`
                        : '';

                    const rv = new RunView();
                    const tasksRes = await rv.RunView<TaskSummaryRow>(
                        {
                            EntityName: TASKS_ENTITY,
                            ExtraFilter: `(${taskScopeClauses.join(' OR ')}) AND Status NOT IN ('Completed', 'Cancelled')${orgClause}`,
                            Fields: [
                                'ID',
                                'Name',
                                'Status',
                                'Priority',
                                'Visibility',
                                'DueAt',
                                'PercentComplete',
                                'TypeID',
                                'Type',
                                'Category',
                                'OrganizationID',
                                'Organization',
                                'ParentID',
                                'BlockedReason',
                                'HealthStatus',
                                'CreatedByPersonID',
                            ],
                            OrderBy: 'DueAt ASC',
                            MaxRows: limits.ResourceGuards.BriefingTasksMaxRows,
                            ResultType: 'simple',
                        },
                        user,
                    );
                    if (!tasksRes.Success) {
                        return failResult('ERROR', tasksRes.ErrorMessage ?? 'Failed to load briefing tasks.', params);
                    }

                    const activeTasks = (tasksRes.Results ?? []).filter(
                        (t) => !planningTypeIds.has(NormalizeUUID(t.TypeID)),
                    );
                    const assignedSet = new Set(assignedIds.map((id) => NormalizeUUID(id)));

                    // Find assignments on created-by-me tasks to distinguish "waiting on others"
                    const createdOnlyIds = activeTasks
                        .filter(
                            (t) =>
                                t.CreatedByPersonID &&
                                UUIDsEqual(t.CreatedByPersonID, callerPerson.ID) &&
                                !assignedSet.has(NormalizeUUID(t.ID)),
                        )
                        .map((t) => t.ID);
                    const delegatedTaskIds = new Set<string>();
                    if (createdOnlyIds.length > 0) {
                        const delRes = await rv.RunView<{ TaskID: string }>(
                            {
                                EntityName: TASK_ASSIGNMENTS_ENTITY,
                                ExtraFilter: `TaskID IN (${createdOnlyIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`,
                                Fields: ['TaskID'],
                                MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
                                ResultType: 'simple',
                            },
                            user,
                        );
                        for (const row of delRes.Success ? (delRes.Results ?? []) : []) {
                            delegatedTaskIds.add(NormalizeUUID(row.TaskID));
                        }
                    }

                    const overdue: CompactTaskSummary[] = [];
                    const dueToday: CompactTaskSummary[] = [];
                    const upcoming: CompactTaskSummary[] = [];
                    const blocked: CompactTaskSummary[] = [];
                    const waitingOnOthers: CompactTaskSummary[] = [];
                    const pendingApprovals: CompactTaskSummary[] = [];

                    for (const task of activeTasks) {
                        const compact = toCompactSummary(task);
                        const normId = NormalizeUUID(task.ID);
                        const isMine = assignedSet.has(normId) || !delegatedTaskIds.has(normId);

                        if (delegatedTaskIds.has(normId)) {
                            waitingOnOthers.push(compact);
                        }

                        if (assignedSet.has(normId) && approvalTypeIds.has(NormalizeUUID(task.TypeID))) {
                            pendingApprovals.push(compact);
                        }

                        if (!isMine) continue;

                        if (task.Status === 'Blocked') {
                            blocked.push(compact);
                        }

                        if (task.DueAt) {
                            const dueDate = task.DueAt instanceof Date ? task.DueAt : new Date(task.DueAt);
                            if (!Number.isNaN(dueDate.getTime())) {
                                if (dueDate.getTime() < startOfToday.getTime()) {
                                    overdue.push(compact);
                                } else if (dueDate.getTime() <= endOfToday.getTime()) {
                                    dueToday.push(compact);
                                } else if (dueDate.getTime() <= horizonEnd.getTime()) {
                                    upcoming.push(compact);
                                }
                            }
                        }
                    }

                    const unreviewedWorkReports = await loadUnreviewedWorkReportsForBriefing(
                        params,
                        callerPerson.ID,
                        maxItems,
                        user,
                    );

                    return finalizeBriefingResponse({
                        params,
                        generatedAtIso: now.toISOString(),
                        horizonDays,
                        maxItems,
                        maxContributorChars: bounds.MaxContributorChars,
                        resolvedOrg,
                        deniedFieldPatterns: taskGuard.DeniedFieldPatterns,
                        counts: {
                            Overdue: overdue.length,
                            DueToday: dueToday.length,
                            Upcoming: upcoming.length,
                            Blocked: blocked.length,
                            WaitingOnOthers: waitingOnOthers.length,
                            PendingApprovals: pendingApprovals.length,
                        },
                        overdue,
                        dueToday,
                        upcoming,
                        blocked,
                        waitingOnOthers,
                        pendingApprovals,
                        unreviewedWorkReports,
                    });
                },
                bounds.ContributorTimeoutMs,
                'GetMyTasksBriefingAction',
            );
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}
