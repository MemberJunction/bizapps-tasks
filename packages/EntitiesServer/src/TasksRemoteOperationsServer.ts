import {
    BaseRemotableOperation,
    CompositeKey,
    IMetadataProvider,
    type IRunViewProvider,
    RemoteOperationError,
    RunView,
    type RunViewParams,
    type RunViewResult,
    UserInfo,
} from '@memberjunction/core';
import {
    AgentUserPolicyEngine,
    TypedActionPolicyGuard,
    type AgentEntityCrudOperation,
    type AgentPolicyVerdict,
    type TypedActionPolicyResultCode,
} from '@memberjunction/ai-core-plus';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import {
    BuildLikeClause,
    GuidLiteral,
    IsTaskSlaAtRisk,
    ResolveBriefingContributorBounds,
    TASKS_BULK_UPDATE_OP_KEY,
    TASKS_GET_MY_DAY_OP_KEY,
    TASKS_INSTANTIATE_TEMPLATE_OP_KEY,
    TASKS_RUN_RECURRING_PLAYBOOKS_OP_KEY,
    TasksBulkUpdateFailure,
    TasksBulkUpdateInput,
    TasksBulkUpdateOperation,
    TasksBulkUpdateOutput,
    type TasksGetMyDayInput,
    TasksGetMyDayOperation,
    type TasksGetMyDayOrganization,
    type TasksGetMyDayOutput,
    type TasksGetMyDayTaskItem,
    TasksInstantiateTemplateInput,
    TasksInstantiateTemplateOperation,
    TasksInstantiateTemplateOutput,
    TasksLimitsResolver,
    TasksRunRecurringPlaybooksInput,
    TasksRunRecurringPlaybooksOperation,
    TasksRunRecurringPlaybooksOutput,
    type RecurringPlaybookOrgResult,
} from '@mj-biz-apps/tasks-core';
import {
    IsGenericCreatableTaskType,
    IsLegacyOkrTaskType,
    IsPlanningOwnedTaskType,
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskDependencyEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskTagLinkEntity,
    mjBizAppsTasksTaskTemplateEntity,
    mjBizAppsTasksTaskTemplateItemDependencyEntity,
    mjBizAppsTasksTaskTemplateItemEntity,
    type TaskTypeClassificationInput,
} from '@mj-biz-apps/tasks-entities';
import { IsPeopleEntity, PEOPLE_ENTITY } from './UserPeople.js';

const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE_ONLY_PATTERN = /^\d{4}-\d{2}-\d{2}$/;
const MS_PER_DAY = 24 * 60 * 60 * 1000;
const TASKS_ENTITY_NAME = 'MJ_BizApps_Tasks: Tasks';

const POLICY_VERDICT_RANK: Record<AgentPolicyVerdict, number> = {
    Allow: 0,
    RequireApproval: 1,
    DeferUntilNextWindow: 2,
    Deny: 3,
};

function policyVerdictToResultCode(verdict: Exclude<AgentPolicyVerdict, 'Allow'>): TypedActionPolicyResultCode {
    if (verdict === 'Deny') return 'POLICY_DENIED';
    if (verdict === 'DeferUntilNextWindow') return 'POLICY_DEFERRED';
    return 'APPROVAL_REQUIRED';
}

/**
 * Enforces `AgentUserPolicyEngine` + `TypedActionPolicyGuard` when a Tasks remotable
 * operation executes inside an active agent run (including inherited parent policy ceilings).
 * Direct UI/human calls have no active executing agent chain and pass straight through
 * with zero overhead.
 */
async function enforceAgentPolicyForTasksRemoteOp(params: {
    operationKey: string;
    entityOperation: AgentEntityCrudOperation;
    destructive: boolean;
    writeFields?: readonly string[];
    provider: IMetadataProvider;
    user: UserInfo;
}): Promise<void> {
    const engine = AgentUserPolicyEngine.Instance;
    const agentChain = engine.GetEffectivePolicyAgentChain();
    if (agentChain.length === 0) {
        return;
    }

    const entityOutcome = await TypedActionPolicyGuard.CheckEntityAccess({
        entityName: TASKS_ENTITY_NAME,
        operation: params.entityOperation,
        contextUser: params.user,
        provider: params.provider,
        writeFields: params.writeFields,
    });
    if (!entityOutcome.Allowed) {
        const code = entityOutcome.ResultCode ?? 'POLICY_DENIED';
        const message =
            entityOutcome.Message ??
            `Operation '${params.operationKey}' on '${TASKS_ENTITY_NAME}' (${params.entityOperation}) blocked by agent user policy.`;
        throw new Error(`[${code}] ${message}`);
    }

    if (!params.user?.ID) {
        throw new Error(`[POLICY_DENIED] Operation '${params.operationKey}' requires a valid ContextUser.`);
    }

    let strictestVerdict: AgentPolicyVerdict = 'Allow';
    let strictestReason = '';

    for (const agentId of agentChain) {
        let policy = engine.GetCachedPolicy(agentId, params.user.ID, params.provider);
        if (!policy) {
            const lookup = await engine.ResolvePolicyForAgentAndUser(
                agentId,
                params.user.ID,
                params.user,
                { provider: params.provider },
            );
            if (lookup.status === 'error') {
                throw new Error(
                    `[POLICY_DENIED] Policy check failed closed for '${params.operationKey}': ${lookup.errorMessage}`,
                );
            }
            policy = lookup.policy;
        }
        if (!policy) {
            continue;
        }

        const evalResult = engine.EvaluateActionExecution({
            actionName: params.operationKey,
            isDestructive: params.destructive,
            contextUser: params.user,
            policy,
        });
        if (POLICY_VERDICT_RANK[evalResult.verdict] > POLICY_VERDICT_RANK[strictestVerdict]) {
            strictestVerdict = evalResult.verdict;
            strictestReason = evalResult.reason;
        }
    }

    if (strictestVerdict !== 'Allow') {
        const code = policyVerdictToResultCode(strictestVerdict);
        const reason =
            strictestReason ||
            `Operation '${params.operationKey}' blocked by agent user policy (${code}).`;
        throw new Error(`[${code}] ${reason}`);
    }
}

function assertUuid(value: string, label: string): string {
    const trimmed = value.trim();
    if (!UUID_PATTERN.test(trimmed)) {
        throw new Error(`Invalid ${label} '${value}'`);
    }
    return trimmed;
}

function parseIsoDate(raw: string, label: string): Date {
    const trimmed = raw.trim();
    const normalized = DATE_ONLY_PATTERN.test(trimmed) ? `${trimmed}T12:00:00.000Z` : trimmed;
    const parsed = new Date(normalized);
    if (Number.isNaN(parsed.getTime())) {
        throw new Error(`Invalid ${label} date '${raw}'`);
    }
    return parsed;
}

function shiftDateByDays(date: Date, days: number): Date {
    return new Date(date.getTime() + days * MS_PER_DAY);
}

interface TemplateItemRow {
    ID: string;
    Name: string;
    Description: string | null;
    ParentItemID: string | null;
    Priority: mjBizAppsTasksTaskTemplateItemEntity['Priority'];
    DaysFromStart: number | null;
    HoursEstimated: number | null;
    Sequence: number;
}

interface TemplateItemRoleRow {
    ItemID: string;
    RoleID: string;
}

interface TemplateItemDependencyRow {
    ItemID: string;
    DependsOnItemID: string;
    DependencyType: mjBizAppsTasksTaskTemplateItemDependencyEntity['DependencyType'];
}

function topologicalSortTemplateItems(items: TemplateItemRow[]): TemplateItemRow[] {
    const result: TemplateItemRow[] = [];
    const remaining = [...items];
    const placed = new Set<string>();

    // First pass: root items (no parent) in original Sequence order
    for (let i = 0; i < remaining.length; ) {
        if (!remaining[i].ParentItemID) {
            placed.add(remaining[i].ID.toLowerCase());
            result.push(remaining[i]);
            remaining.splice(i, 1);
        } else {
            i++;
        }
    }

    // Subsequent passes: place items once their parent is placed
    const sortCap = TasksLimitsResolver.Instance.GetCurrentLimits().RunawayGuards.MaxTemplateSortIterations;
    let guard = Math.min(remaining.length + 1, sortCap);
    while (remaining.length > 0 && guard-- > 0) {
        let progressed = false;
        for (let i = 0; i < remaining.length; ) {
            const parentKey = remaining[i].ParentItemID?.toLowerCase();
            if (parentKey && placed.has(parentKey)) {
                placed.add(remaining[i].ID.toLowerCase());
                result.push(remaining[i]);
                remaining.splice(i, 1);
                progressed = true;
            } else {
                i++;
            }
        }
        if (!progressed) break;
    }

    // Any remaining orphaned items go at the end
    result.push(...remaining);
    return result;
}

/**
 * Server-side implementation of `BizAppsTasks.BulkUpdateTasks`.
 *
 * Applies multi-task mutations authoritatively on the server through MJ entity
 * saves so `TaskEntityServer` lifecycle hooks (activity audit logs, parent
 * progress rollups, `TaskTypeStatus` sync, and action hooks) all fire cleanly
 * without client-side save loops.
 */
@RegisterClass(BaseRemotableOperation, TASKS_BULK_UPDATE_OP_KEY)
export class TasksBulkUpdateServerOperation extends TasksBulkUpdateOperation {
    protected override async InternalExecute(
        input: TasksBulkUpdateInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<TasksBulkUpdateOutput> {
        const bulkWriteFields: string[] = [];
        if (input?.Status) bulkWriteFields.push('Status', 'PercentComplete', 'CompletedAt');
        if (input?.Priority) bulkWriteFields.push('Priority');
        if (input?.DueDateMode && input.DueDateMode !== 'unchanged') bulkWriteFields.push('DueAt');
        if (input?.StartDateMode && input.StartDateMode !== 'unchanged') bulkWriteFields.push('StartedAt');
        if (input?.OrganizationMode && input.OrganizationMode !== 'unchanged') bulkWriteFields.push('OrganizationID');
        if (input?.CategoryMode && input.CategoryMode !== 'unchanged') bulkWriteFields.push('CategoryID');
        if (input?.TypeID) bulkWriteFields.push('TypeID');
        if (input?.TaskTypeStatusID) bulkWriteFields.push('TaskTypeStatusID');

        await enforceAgentPolicyForTasksRemoteOp({
            operationKey: TASKS_BULK_UPDATE_OP_KEY,
            entityOperation: 'Update',
            destructive: true,
            writeFields: bulkWriteFields.length > 0 ? bulkWriteFields : undefined,
            provider,
            user,
        });

        const rawIds = input?.TaskIDs ?? [];
        if (!Array.isArray(rawIds) || rawIds.length === 0) {
            throw new Error('TaskIDs must contain at least one task ID.');
        }

        const uniqueIds: string[] = [];
        const seen = new Set<string>();
        for (const rawId of rawIds) {
            const id = assertUuid(rawId, 'TaskID');
            const lower = id.toLowerCase();
            if (!seen.has(lower)) {
                seen.add(lower);
                uniqueIds.push(id);
            }
        }
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const maxBulkTasks = limits.RunawayGuards.MaxBulkTasks;
        if (uniqueIds.length > maxBulkTasks) {
            throw new Error(`Bulk update supports at most ${maxBulkTasks} tasks per call (received ${uniqueIds.length}).`);
        }

        const dueDateMode = input.DueDateMode ?? 'unchanged';
        const parsedDueAt = dueDateMode === 'set'
            ? (() => {
                  if (!input.DueAt) throw new Error('DueAt is required when DueDateMode is "set".');
                  return parseIsoDate(input.DueAt, 'DueAt');
              })()
            : null;
        const shiftDays = dueDateMode === 'shift'
            ? (() => {
                  if (typeof input.ShiftDays !== 'number' || !Number.isFinite(input.ShiftDays) || !Number.isInteger(input.ShiftDays)) {
                      throw new Error('ShiftDays must be a finite integer when DueDateMode is "shift".');
                  }
                  return input.ShiftDays;
              })()
            : null;

        const startDateMode = input.StartDateMode ?? 'unchanged';
        const parsedStartedAt = startDateMode === 'set'
            ? (() => {
                  if (!input.StartedAt) throw new Error('StartedAt is required when StartDateMode is "set".');
                  return parseIsoDate(input.StartedAt, 'StartedAt');
              })()
            : null;

        const organizationMode = input.OrganizationMode ?? 'unchanged';
        const targetOrganizationID = organizationMode === 'set'
            ? (() => {
                  if (!input.OrganizationID) throw new Error('OrganizationID is required when OrganizationMode is "set".');
                  return assertUuid(input.OrganizationID, 'OrganizationID');
              })()
            : null;

        const categoryMode = input.CategoryMode ?? 'unchanged';
        const targetCategoryID = categoryMode === 'set'
            ? (() => {
                  if (!input.CategoryID) throw new Error('CategoryID is required when CategoryMode is "set".');
                  return assertUuid(input.CategoryID, 'CategoryID');
              })()
            : null;

        const targetTypeID = input.TypeID ? assertUuid(input.TypeID, 'TypeID') : null;
        const targetTaskTypeStatusID = input.TaskTypeStatusID
            ? assertUuid(input.TaskTypeStatusID, 'TaskTypeStatusID')
            : null;
        const targetAddTagID = input.AddTagID ? assertUuid(input.AddTagID, 'AddTagID') : null;

        const assigneeMode = input.AssigneeMode ?? 'unchanged';
        let assigneeEntityID: string | null = null;
        let assigneeRecordID: string | null = null;
        let assigneeRoleID: string | null = null;

        const rv = RunView.FromMetadataProvider(provider);

        if (targetTypeID) {
            if (IsLegacyOkrTaskType({ ID: targetTypeID })) {
                throw new Error('Cannot bulk-assign tasks to an inactive legacy OKR task type.');
            }
            const typeRes = await rv.RunView<TaskTypeClassificationInput & { ID: string; Name?: string | null }>({
                EntityName: 'MJ_BizApps_Tasks: Task Types',
                ExtraFilter: `ID = '${targetTypeID}'`,
                Fields: ['ID', 'Name', 'Code', 'ExtensionEntity', 'IsActive'],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            }, user);
            if (!typeRes.Success) {
                throw new Error(
                    `Failed to load TaskType '${targetTypeID}': ${typeRes.ErrorMessage || 'Unknown error'}`,
                );
            }
            if (!typeRes.Results || typeRes.Results.length === 0) {
                throw new Error(`TaskType '${targetTypeID}' was not found.`);
            }
            const targetType = typeRes.Results[0];
            if (!IsGenericCreatableTaskType(targetType)) {
                throw new Error(
                    `TaskType '${targetType.Name ?? targetTypeID}' is inactive or managed outside generic task creation and cannot be assigned via bulk update.`,
                );
            }
        }

        if (assigneeMode === 'replace' || assigneeMode === 'add') {
            const entityName = input.AssigneeEntityName?.trim();
            if (!entityName) {
                throw new Error(`AssigneeEntityName is required when AssigneeMode is "${assigneeMode}".`);
            }
            const entityInfo = provider.EntityByName(entityName);
            if (!entityInfo) {
                throw new Error(`Unknown AssigneeEntityName '${entityName}'.`);
            }
            assigneeEntityID = entityInfo.ID;

            const recordId = input.AssigneeRecordID?.trim();
            if (!recordId) {
                throw new Error(`AssigneeRecordID is required when AssigneeMode is "${assigneeMode}".`);
            }
            assigneeRecordID = recordId;

            if (input.AssigneeRoleID) {
                assigneeRoleID = assertUuid(input.AssigneeRoleID, 'AssigneeRoleID');
            } else {
                const roleRes = await rv.RunView<{ ID: string; Name: string }>({
                    EntityName: 'MJ_BizApps_Tasks: Task Roles',
                    Fields: ['ID', 'Name'],
                    OrderBy: 'Sequence ASC',
                    ResultType: 'simple',
                }, user);
                if (roleRes.Success && roleRes.Results?.length) {
                    const primary = roleRes.Results.find((r) => r.Name.toLowerCase() === 'primary');
                    assigneeRoleID = (primary ?? roleRes.Results[0]).ID;
                }
            }
        }

        const updatedTaskIDs: string[] = [];
        const failures: TasksBulkUpdateFailure[] = [];

        for (const taskID of uniqueIds) {
            try {
                const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                    'MJ_BizApps_Tasks: Tasks',
                    user,
                );
                const loaded = await task.InnerLoad(CompositeKey.FromID(taskID));
                if (!loaded) {
                    failures.push({ TaskID: taskID, Error: 'Task not found.' });
                    continue;
                }

                let mutatedScalar = false;

                if (input.Status) {
                    task.Status = input.Status;
                    if (input.Status === 'Completed') {
                        if (task.PercentComplete !== 100) task.PercentComplete = 100;
                        if (!task.CompletedAt) task.CompletedAt = new Date();
                    } else if (task.CompletedAt) {
                        task.CompletedAt = null;
                    }
                    mutatedScalar = true;
                }

                if (input.Priority) {
                    task.Priority = input.Priority;
                    mutatedScalar = true;
                }

                if (dueDateMode === 'set' && parsedDueAt) {
                    task.DueAt = parsedDueAt;
                    mutatedScalar = true;
                } else if (dueDateMode === 'shift' && shiftDays !== null && shiftDays !== 0) {
                    if (task.DueAt) {
                        task.DueAt = shiftDateByDays(new Date(task.DueAt), shiftDays);
                        mutatedScalar = true;
                    }
                    if (task.StartedAt) {
                        task.StartedAt = shiftDateByDays(new Date(task.StartedAt), shiftDays);
                        mutatedScalar = true;
                    }
                } else if (dueDateMode === 'clear') {
                    task.DueAt = null;
                    mutatedScalar = true;
                }

                if (startDateMode === 'set' && parsedStartedAt) {
                    task.StartedAt = parsedStartedAt;
                    mutatedScalar = true;
                } else if (startDateMode === 'clear') {
                    task.StartedAt = null;
                    mutatedScalar = true;
                }

                if (organizationMode === 'set') {
                    task.OrganizationID = targetOrganizationID;
                    mutatedScalar = true;
                } else if (organizationMode === 'clear') {
                    task.OrganizationID = null;
                    mutatedScalar = true;
                }

                if (categoryMode === 'set') {
                    task.CategoryID = targetCategoryID;
                    mutatedScalar = true;
                } else if (categoryMode === 'clear') {
                    task.CategoryID = null;
                    mutatedScalar = true;
                }

                if (targetTypeID) {
                    task.TypeID = targetTypeID;
                    mutatedScalar = true;
                }

                if (targetTaskTypeStatusID) {
                    task.TaskTypeStatusID = targetTaskTypeStatusID;
                    mutatedScalar = true;
                }

                if (mutatedScalar && task.Dirty) {
                    const saved = await task.Save();
                    if (!saved) {
                        failures.push({
                            TaskID: taskID,
                            Error: task.LatestResult?.CompleteMessage ?? 'Failed saving task.',
                        });
                        continue;
                    }
                }

                if (assigneeMode !== 'unchanged') {
                    const existingAssignRes = await rv.RunView<mjBizAppsTasksTaskAssignmentEntity>({
                        EntityName: 'MJ_BizApps_Tasks: Task Assignments',
                        ExtraFilter: `TaskID = '${taskID}'`,
                        ResultType: 'entity_object',
                    }, user);
                    if (!existingAssignRes.Success) {
                        failures.push({
                            TaskID: taskID,
                            Error: existingAssignRes.ErrorMessage || 'Failed loading existing task assignments.',
                        });
                        continue;
                    }
                    const existingAssignments = existingAssignRes.Results ?? [];
                    const matchesTarget = (a: mjBizAppsTasksTaskAssignmentEntity): boolean =>
                        assigneeEntityID !== null &&
                        assigneeRecordID !== null &&
                        UUIDsEqual(a.AssigneeEntityID, assigneeEntityID) &&
                        UUIDsEqual(a.AssigneeRecordID, assigneeRecordID);

                    if (assigneeMode === 'clear') {
                        for (const existing of existingAssignments) {
                            await existing.Delete();
                        }
                    } else if (assigneeMode === 'replace' && assigneeEntityID && assigneeRecordID) {
                        let alreadyPresent = false;
                        for (const existing of existingAssignments) {
                            if (matchesTarget(existing) && !alreadyPresent) {
                                alreadyPresent = true;
                            } else {
                                await existing.Delete();
                            }
                        }
                        if (!alreadyPresent) {
                            const assignment = await provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                                'MJ_BizApps_Tasks: Task Assignments',
                                user,
                            );
                            assignment.NewRecord();
                            assignment.TaskID = taskID;
                            assignment.AssigneeEntityID = assigneeEntityID;
                            assignment.AssigneeRecordID = assigneeRecordID;
                            if (assigneeRoleID) assignment.RoleID = assigneeRoleID;
                            const savedAssign = await assignment.Save();
                            if (!savedAssign) {
                                failures.push({
                                    TaskID: taskID,
                                    Error: assignment.LatestResult?.CompleteMessage ?? 'Failed saving replacement assignment.',
                                });
                                continue;
                            }
                        }
                    } else if (assigneeMode === 'add' && assigneeEntityID && assigneeRecordID) {
                        const alreadyPresent = existingAssignments.some(matchesTarget);
                        if (!alreadyPresent) {
                            const assignment = await provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                                'MJ_BizApps_Tasks: Task Assignments',
                                user,
                            );
                            assignment.NewRecord();
                            assignment.TaskID = taskID;
                            assignment.AssigneeEntityID = assigneeEntityID;
                            assignment.AssigneeRecordID = assigneeRecordID;
                            if (assigneeRoleID) assignment.RoleID = assigneeRoleID;
                            const savedAssign = await assignment.Save();
                            if (!savedAssign) {
                                failures.push({
                                    TaskID: taskID,
                                    Error: assignment.LatestResult?.CompleteMessage ?? 'Failed adding task assignment.',
                                });
                                continue;
                            }
                        }
                    }
                }

                if (targetAddTagID) {
                    const existingTagRes = await rv.RunView<{ ID: string }>({
                        EntityName: 'MJ_BizApps_Tasks: Task Tag Links',
                        ExtraFilter: `TaskID = '${taskID}' AND TagID = '${targetAddTagID}'`,
                        Fields: ['ID'],
                        MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                        ResultType: 'simple',
                    }, user);
                    if (existingTagRes.Success && (existingTagRes.Results?.length ?? 0) === 0) {
                        const tagLink = await provider.GetEntityObject<mjBizAppsTasksTaskTagLinkEntity>(
                            'MJ_BizApps_Tasks: Task Tag Links',
                            user,
                        );
                        tagLink.NewRecord();
                        tagLink.TaskID = taskID;
                        tagLink.TagID = targetAddTagID;
                        const savedTag = await tagLink.Save();
                        if (!savedTag) {
                            failures.push({
                                TaskID: taskID,
                                Error: tagLink.LatestResult?.CompleteMessage ?? 'Failed attaching tag to task.',
                            });
                            continue;
                        }
                    }
                }

                updatedTaskIDs.push(taskID);
            } catch (err) {
                failures.push({
                    TaskID: taskID,
                    Error: err instanceof Error ? err.message : String(err),
                });
            }
        }

        return {
            TotalRequested: uniqueIds.length,
            UpdatedCount: updatedTaskIDs.length,
            FailedCount: failures.length,
            UpdatedTaskIDs: updatedTaskIDs,
            Failures: failures,
        };
    }
}

/**
 * Server-side implementation of `BizAppsTasks.InstantiateTemplate`.
 *
 * Hydrates a Task Template playbook on the server:
 *   - Topologically creates root + nested child tasks with relative `DueAt`
 *   - Stamps target `OrganizationID` (input override or template default) & `CategoryID`
 *   - Resolves and creates `TaskAssignment` rows from `RoleAssignments`
 *   - Recreates `TaskDependency` links between instantiated tasks
 */
@RegisterClass(BaseRemotableOperation, TASKS_INSTANTIATE_TEMPLATE_OP_KEY)
export class TasksInstantiateTemplateServerOperation extends TasksInstantiateTemplateOperation {
    protected override async InternalExecute(
        input: TasksInstantiateTemplateInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<TasksInstantiateTemplateOutput> {
        await enforceAgentPolicyForTasksRemoteOp({
            operationKey: TASKS_INSTANTIATE_TEMPLATE_OP_KEY,
            entityOperation: 'Create',
            destructive: false,
            provider,
            user,
        });

        const templateID = assertUuid(input?.TemplateID ?? '', 'TemplateID');
        const startDate = parseIsoDate(input?.StartDate ?? '', 'StartDate');
        const inputOrgID = input?.OrganizationID ? assertUuid(input.OrganizationID, 'OrganizationID') : null;
        const inputCatID = input?.CategoryID ? assertUuid(input.CategoryID, 'CategoryID') : null;

        const template = await provider.GetEntityObject<mjBizAppsTasksTaskTemplateEntity>(
            'MJ_BizApps_Tasks: Task Templates',
            user,
        );
        const loadedTemplate = await template.InnerLoad(CompositeKey.FromID(templateID));
        if (!loadedTemplate) {
            throw new Error(`Task Template '${templateID}' not found.`);
        }

        const effectiveOrganizationID =
            input.OrganizationID !== undefined ? inputOrgID : (template.OrganizationID ?? null);
        const effectiveCategoryID =
            input.CategoryID !== undefined ? inputCatID : (template.CategoryID ?? null);

        const rv = RunView.FromMetadataProvider(provider);
        const itemsRes = await rv.RunView<TemplateItemRow>({
            EntityName: 'MJ_BizApps_Tasks: Task Template Items',
            ExtraFilter: `TemplateID = '${templateID}'`,
            Fields: ['ID', 'Name', 'Description', 'ParentItemID', 'Priority', 'DaysFromStart', 'HoursEstimated', 'Sequence'],
            OrderBy: 'Sequence ASC',
            ResultType: 'simple',
        }, user);

        if (!itemsRes.Success) {
            throw new Error(`Failed loading template items: ${itemsRes.ErrorMessage}`);
        }

        const items = itemsRes.Results ?? [];
        if (items.length === 0) {
            return {
                TemplateID: templateID,
                CreatedCount: 0,
                CreatedTaskIDs: [],
                OrganizationID: effectiveOrganizationID,
            };
        }

        // Resolve role placeholder assignments up front
        const roleMap = new Map<string, { entityID: string; recordID: string }>();
        for (const ra of input.RoleAssignments ?? []) {
            if (!ra.RoleID || !ra.EntityName || !ra.RecordID) continue;
            const entityInfo = provider.EntityByName(ra.EntityName.trim());
            if (!entityInfo) {
                throw new Error(`Unknown assignee EntityName '${ra.EntityName}' for RoleID '${ra.RoleID}'.`);
            }
            roleMap.set(ra.RoleID.toLowerCase(), {
                entityID: entityInfo.ID,
                recordID: ra.RecordID.trim(),
            });
        }

        // Batch-load item roles & item dependencies
        const itemIdList = items.map((i) => `'${assertUuid(i.ID, 'TemplateItemID')}'`).join(',');
        const [rolesRes, depsRes] = await Promise.all([
            roleMap.size > 0
                ? rv.RunView<TemplateItemRoleRow>({
                      EntityName: 'MJ_BizApps_Tasks: Task Template Item Roles',
                      ExtraFilter: `ItemID IN (${itemIdList})`,
                      Fields: ['ItemID', 'RoleID'],
                      ResultType: 'simple',
                  }, user)
                : Promise.resolve({ Success: true, Results: [] as TemplateItemRoleRow[] }),
            rv.RunView<TemplateItemDependencyRow>({
                EntityName: 'MJ_BizApps_Tasks: Task Template Item Dependencies',
                ExtraFilter: `ItemID IN (${itemIdList})`,
                Fields: ['ItemID', 'DependsOnItemID', 'DependencyType'],
                ResultType: 'simple',
            }, user),
        ]);

        const rolesByItem = new Map<string, string[]>();
        if (rolesRes.Success) {
            for (const row of rolesRes.Results ?? []) {
                const key = row.ItemID.toLowerCase();
                const list = rolesByItem.get(key) ?? [];
                list.push(row.RoleID);
                rolesByItem.set(key, list);
            }
        }

        const recurrenceTemplateID = input.RecurrenceTemplateID
            ? assertUuid(input.RecurrenceTemplateID, 'RecurrenceTemplateID')
            : null;
        const recurrencePeriodKey = input.RecurrencePeriodKey?.trim() || null;

        const sortedItems = topologicalSortTemplateItems(items);
        const itemToTaskID = new Map<string, string>();
        const createdTaskIDs: string[] = [];

        for (const item of sortedItems) {
            const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                'MJ_BizApps_Tasks: Tasks',
                user,
            );
            task.NewRecord();
            task.Name = item.Name;
            task.Description = item.Description ?? null;
            task.Priority = item.Priority ?? 'Medium';
            task.HoursEstimated = item.HoursEstimated ?? null;
            task.Sequence = item.Sequence ?? 100;

            if (template.TypeID) task.TypeID = template.TypeID;
            if (effectiveCategoryID) task.CategoryID = effectiveCategoryID;
            if (effectiveOrganizationID) task.OrganizationID = effectiveOrganizationID;

            if (createdTaskIDs.length === 0 && recurrenceTemplateID && recurrencePeriodKey) {
                task.RecurrenceTemplateID = recurrenceTemplateID;
                task.RecurrencePeriodKey = recurrencePeriodKey;
            }

            if (item.DaysFromStart != null) {
                task.DueAt = shiftDateByDays(startDate, item.DaysFromStart);
            }

            if (item.ParentItemID) {
                const parentTaskID = itemToTaskID.get(item.ParentItemID.toLowerCase());
                if (parentTaskID) {
                    task.ParentID = parentTaskID;
                }
            }

            let saved = false;
            try {
                saved = await task.Save();
            } catch (saveErr) {
                const typedErr: RecurringUniqueErrorInput =
                    saveErr instanceof Error || typeof saveErr === 'string'
                        ? saveErr
                        : saveErr && typeof saveErr === 'object'
                          ? (saveErr as SqlErrorLike)
                          : null;
                if (isRecurringUniqueViolation(typedErr)) {
                    throw new RecurringPlaybookUniqueConflictError(
                        `Recurring playbook conflict on UX_Task_RecurringPlaybook_Org_Period (${recurrenceTemplateID}, ${effectiveOrganizationID}, ${recurrencePeriodKey})`,
                    );
                }
                throw saveErr;
            }
            if (!saved) {
                const msg = task.LatestResult?.CompleteMessage ?? 'unknown error';
                if (isRecurringUniqueViolation(msg) || isRecurringUniqueViolation(task.LatestResult)) {
                    throw new RecurringPlaybookUniqueConflictError(
                        `Recurring playbook conflict on UX_Task_RecurringPlaybook_Org_Period: ${msg}`,
                    );
                }
                throw new Error(
                    `Failed creating task '${item.Name}' from template: ${msg}`,
                );
            }

            itemToTaskID.set(item.ID.toLowerCase(), task.ID);
            createdTaskIDs.push(task.ID);

            const itemRoleIds = rolesByItem.get(item.ID.toLowerCase()) ?? [];
            for (const roleID of itemRoleIds) {
                const mapped = roleMap.get(roleID.toLowerCase());
                if (!mapped) continue;
                const assignment = await provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                    'MJ_BizApps_Tasks: Task Assignments',
                    user,
                );
                assignment.NewRecord();
                assignment.TaskID = task.ID;
                assignment.AssigneeEntityID = mapped.entityID;
                assignment.AssigneeRecordID = mapped.recordID;
                assignment.RoleID = roleID;
                await assignment.Save();
            }
        }

        if (depsRes.Success) {
            for (const dep of depsRes.Results ?? []) {
                const taskID = itemToTaskID.get(dep.ItemID.toLowerCase());
                const dependsOnTaskID = itemToTaskID.get(dep.DependsOnItemID.toLowerCase());
                if (!taskID || !dependsOnTaskID) continue;

                const taskDep = await provider.GetEntityObject<mjBizAppsTasksTaskDependencyEntity>(
                    'MJ_BizApps_Tasks: Task Dependencies',
                    user,
                );
                taskDep.NewRecord();
                taskDep.TaskID = taskID;
                taskDep.DependsOnTaskID = dependsOnTaskID;
                taskDep.DependencyType = dep.DependencyType ?? 'FinishToStart';
                await taskDep.Save();
            }
        }

        return {
            TemplateID: templateID,
            CreatedCount: createdTaskIDs.length,
            CreatedTaskIDs: createdTaskIDs,
            OrganizationID: effectiveOrganizationID,
        };
    }
}

const PERIOD_KEY_PATTERN = /^[A-Za-z0-9._-]{1,40}$/;

/** Error marker thrown when the DB filtered unique index rejects a concurrent duplicate launch. */
class RecurringPlaybookUniqueConflictError extends Error {
    public constructor(message: string) {
        super(message);
        this.name = 'RecurringPlaybookUniqueConflictError';
    }
}

export interface SqlErrorLike {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    code?: string | number;
    number?: number;
    message?: string;
    CompleteMessage?: string;
    cause?: SqlErrorLike;
    originalError?: SqlErrorLike;
}

export type RecurringUniqueErrorInput = Error | SqlErrorLike | string | null | undefined;

/**
 * Recognizes database unique-constraint / unique-index conflicts across both SQL Server
 * (`2601`, `2627`, `Cannot insert duplicate key`) and PostgreSQL (`23505`,
 * `duplicate key value violates unique constraint`), as well as `UX_Task_RecurringPlaybook_Org_Period`.
 */
export function isRecurringUniqueViolation(errOrMessage: RecurringUniqueErrorInput): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    if (errOrMessage instanceof RecurringPlaybookUniqueConflictError) {
        return true;
    }
    const queue: SqlErrorLike[] = [];
    if (typeof errOrMessage === 'string') {
        queue.push({ message: errOrMessage });
    } else if (errOrMessage instanceof Error) {
        queue.push(errOrMessage as SqlErrorLike);
    } else if (errOrMessage && typeof errOrMessage === 'object') {
        queue.push(errOrMessage as SqlErrorLike);
    }

    while (queue.length > 0) {
        const current = queue.shift()!;
        const codeStr = current.code != null ? String(current.code) : '';
        if (codeStr === '23505' || current.number === 2601 || current.number === 2627) {
            return true;
        }
        const text = `${current.message ?? ''} ${current.CompleteMessage ?? ''}`;
        if (
            /UX_Task_RecurringPlaybook_Org_Period/i.test(text) ||
            /Cannot insert duplicate key/i.test(text) ||
            /Violation of UNIQUE KEY constraint/i.test(text) ||
            /duplicate key value violates unique constraint/i.test(text) ||
            /\b(2601|2627|23505)\b/.test(text)
        ) {
            return true;
        }
        if (current.cause) queue.push(current.cause);
        if (current.originalError) queue.push(current.originalError);
    }
    return false;
}

/**
 * Server-side implementation of `BizAppsTasks.RunRecurringPlaybooks`.
 *
 * Idempotently launches a reusable playbook (such as Month-End Financial Close) across
 * explicit Organization IDs or every active mirrored internal Company
 * (`Organization.LinkedCompanyID IS NOT NULL`), guaranteeing zero duplicate task runs
 * for a given `(TemplateID, OrganizationID, PeriodKey)`.
 */
@RegisterClass(BaseRemotableOperation, TASKS_RUN_RECURRING_PLAYBOOKS_OP_KEY)
export class TasksRunRecurringPlaybooksServerOperation extends TasksRunRecurringPlaybooksOperation {
    protected override async InternalExecute(
        input: TasksRunRecurringPlaybooksInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<TasksRunRecurringPlaybooksOutput> {
        const dryRun = Boolean(input?.DryRun);
        await enforceAgentPolicyForTasksRemoteOp({
            operationKey: TASKS_RUN_RECURRING_PLAYBOOKS_OP_KEY,
            entityOperation: dryRun ? 'Read' : 'Create',
            destructive: !dryRun,
            provider,
            user,
        });

        const templateID = assertUuid(input?.TemplateID ?? '', 'TemplateID');
        if (!input?.AnchorDate) {
            throw new Error('AnchorDate is required.');
        }
        parseIsoDate(input.AnchorDate, 'AnchorDate');

        const periodKey = (input?.PeriodKey ?? '').trim();
        if (!PERIOD_KEY_PATTERN.test(periodKey)) {
            throw new Error(
                `Invalid PeriodKey '${input?.PeriodKey ?? ''}'. Expected 1–40 alphanumeric/._- characters (e.g., '2026-12' or '2026-Q4').`,
            );
        }

        const rv = RunView.FromMetadataProvider(provider);

        // Resolve target organizations
        const targetOrgs: Array<{ ID: string; Name: string }> = [];
        const explicitIds = Array.isArray(input.OrganizationIDs)
            ? input.OrganizationIDs.map((id) => assertUuid(id, 'OrganizationID'))
            : [];

        if (explicitIds.length > 0) {
            const seen = new Set<string>();
            const deduped = explicitIds.filter((id) => {
                const lower = id.toLowerCase();
                if (seen.has(lower)) return false;
                seen.add(lower);
                return true;
            });
            const inClause = deduped.map((id) => `'${id}'`).join(', ');
            const orgsRes = await rv.RunView<{ ID: string; Name: string }>({
                EntityName: 'MJ_BizApps_Common: Organizations',
                ExtraFilter: `ID IN (${inClause})`,
                Fields: ['ID', 'Name'],
                OrderBy: 'Name ASC',
                ResultType: 'simple',
            }, user);
            if (!orgsRes.Success) {
                throw new Error(`Failed loading target Organizations: ${orgsRes.ErrorMessage ?? 'unknown error'}`);
            }
            for (const row of orgsRes.Results ?? []) {
                targetOrgs.push({ ID: row.ID, Name: row.Name });
            }
        } else if (input.AllMirroredCompanies !== false) {
            const orgsRes = await rv.RunView<{ ID: string; Name: string }>({
                EntityName: 'MJ_BizApps_Common: Organizations',
                ExtraFilter: "LinkedCompanyID IS NOT NULL AND (Status IS NULL OR Status = 'Active')",
                Fields: ['ID', 'Name'],
                OrderBy: 'Name ASC',
                ResultType: 'simple',
            }, user);
            if (!orgsRes.Success) {
                throw new Error(`Failed loading mirrored Company Organizations: ${orgsRes.ErrorMessage ?? 'unknown error'}`);
            }
            for (const row of orgsRes.Results ?? []) {
                targetOrgs.push({ ID: row.ID, Name: row.Name });
            }
        }

        const results: RecurringPlaybookOrgResult[] = [];
        let launchedCount = 0;
        let skippedCount = 0;
        let failedCount = 0;
        let totalTasksCreated = 0;

        const instantiateRunner = new TasksInstantiateTemplateServerOperation();
        const escapedPeriodKey = EscapeSQLString(periodKey);
        const templateGuidLiteral = GuidLiteral(templateID, 'TemplateID');

        for (const org of targetOrgs) {
            try {
                const orgGuidLiteral = GuidLiteral(org.ID, 'OrganizationID');
                const existingRes = await rv.RunView<{ ID: string }>({
                    EntityName: 'MJ_BizApps_Tasks: Tasks',
                    ExtraFilter:
                        `OrganizationID = ${orgGuidLiteral} ` +
                        `AND RecurrenceTemplateID = ${templateGuidLiteral} ` +
                        `AND RecurrencePeriodKey = '${escapedPeriodKey}'`,
                    Fields: ['ID'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                }, user);

                if (existingRes.Success && (existingRes.Results?.length ?? 0) > 0) {
                    skippedCount++;
                    results.push({
                        OrganizationID: org.ID,
                        OrganizationName: org.Name,
                        Status: 'skipped',
                        CreatedCount: 0,
                        CreatedTaskIDs: [],
                        Reason: `Already instantiated for period '${periodKey}'.`,
                    });
                    continue;
                }

                if (dryRun) {
                    results.push({
                        OrganizationID: org.ID,
                        OrganizationName: org.Name,
                        Status: 'dry-run',
                        CreatedCount: 0,
                        CreatedTaskIDs: [],
                        Reason: `Would launch template for '${org.Name}' (${periodKey}).`,
                    });
                    continue;
                }

                const instRes = await instantiateRunner['InternalExecute'](
                    {
                        TemplateID: templateID,
                        StartDate: input.AnchorDate,
                        CategoryID: input.CategoryID ?? null,
                        OrganizationID: org.ID,
                        RecurrenceTemplateID: templateID,
                        RecurrencePeriodKey: periodKey,
                        RoleAssignments: input.RoleAssignments ?? [],
                    },
                    provider,
                    user,
                );

                launchedCount++;
                totalTasksCreated += instRes.CreatedCount;
                results.push({
                    OrganizationID: org.ID,
                    OrganizationName: org.Name,
                    Status: 'created',
                    CreatedCount: instRes.CreatedCount,
                    CreatedTaskIDs: instRes.CreatedTaskIDs,
                });
            } catch (err) {
                const typedErr: RecurringUniqueErrorInput =
                    err instanceof Error || typeof err === 'string'
                        ? err
                        : err && typeof err === 'object'
                          ? (err as SqlErrorLike)
                          : null;
                if (isRecurringUniqueViolation(typedErr)) {
                    skippedCount++;
                    results.push({
                        OrganizationID: org.ID,
                        OrganizationName: org.Name,
                        Status: 'skipped',
                        CreatedCount: 0,
                        CreatedTaskIDs: [],
                        Reason: `Already instantiated for period '${periodKey}' (enforced by UX_Task_RecurringPlaybook_Org_Period).`,
                    });
                    continue;
                }
                failedCount++;
                results.push({
                    OrganizationID: org.ID,
                    OrganizationName: org.Name,
                    Status: 'failed',
                    CreatedCount: 0,
                    CreatedTaskIDs: [],
                    Reason: err instanceof Error ? err.message : String(err),
                });
            }
        }

        return {
            TemplateID: templateID,
            PeriodKey: periodKey,
            AnchorDate: input.AnchorDate,
            DryRun: dryRun,
            TargetOrganizations: targetOrgs.length,
            LaunchedCount: launchedCount,
            SkippedCount: skippedCount,
            FailedCount: failedCount,
            TotalTasksCreated: totalTasksCreated,
            Results: results,
        };
    }
}

const TASK_ASSIGNMENTS_ENTITY = 'MJ_BizApps_Tasks: Task Assignments';
const TASK_TYPES_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const ORGANIZATIONS_ENTITY = 'MJ_BizApps_Common: Organizations';
const ROLES_ENTITY = 'MJ: Roles';

const GET_MY_DAY_PLANNING_CODES = new Set<string>([
    'PRIORITY_OBJECTIVE',
    'KEY_RESULT',
    'PRIORITY',
]);

const GET_MY_DAY_PLANNING_NAMES = new Set<string>([
    'priority objective',
    'key result',
    'priority',
]);

interface GetMyDayPersonRow {
    ID: string;
    LinkedUserID?: string | null;
}

interface GetMyDayOrgRow {
    ID: string;
    Name: string;
}

interface GetMyDayTaskTypeRow {
    ID: string;
    Name: string;
    Code: string;
    IsApproval?: boolean;
    IsActive?: boolean | null;
    ExtensionEntity?: string | null;
}

interface GetMyDayTaskRow {
    ID: string;
    Name: string;
    Status: mjBizAppsTasksTaskEntity['Status'];
    Priority: mjBizAppsTasksTaskEntity['Priority'];
    Visibility?: mjBizAppsTasksTaskEntity['Visibility'] | null;
    DueAt: string | Date | null;
    PercentComplete: number | null;
    TypeID: string;
    Type: string | null;
    Category: string | null;
    OrganizationID: string | null;
    Organization: string | null;
    ParentID: string | null;
    BlockedReason: string | null;
    HealthStatus: mjBizAppsTasksTaskEntity['HealthStatus'];
    PredictedSLARiskBand?: mjBizAppsTasksTaskEntity['PredictedSLARiskBand'];
    PredictedSLABreachProbability?: number | null;
    CreatedByPersonID?: string | null;
}

/**
 * Executes multiple `RunViewParams` in a single `rv.RunViews(...)` batch when supported by the
 * provider (or overridden on the `RunView` instance), falling back to parallel `RunView` calls
 * for lightweight unit-test doubles.
 */
async function runViewsBatched(
    rv: RunView,
    provider: IMetadataProvider,
    paramsList: RunViewParams[],
    user: UserInfo,
): Promise<RunViewResult[]> {
    if (paramsList.length === 0) return [];
    if (paramsList.length === 1) {
        const single = await rv.RunView(paramsList[0], user);
        return single ? [single] : [];
    }
    const hasProviderRunViews = typeof (provider as Partial<IRunViewProvider>).RunViews === 'function';
    const hasInstanceRunViews = Object.prototype.hasOwnProperty.call(rv, 'RunViews');
    if (hasProviderRunViews || hasInstanceRunViews) {
        return rv.RunViews(paramsList, user);
    }
    return Promise.all(paramsList.map((p) => rv.RunView(p, user)));
}

function chunkIds<T>(items: readonly T[], chunkSize: number): T[][] {
    const size = Math.max(1, Math.floor(chunkSize));
    const chunks: T[][] = [];
    for (let i = 0; i < items.length; i += size) {
        chunks.push(items.slice(i, i + size));
    }
    return chunks;
}

function isPlanningTaskTypeRow(typeRow: {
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
    return GET_MY_DAY_PLANNING_CODES.has(code) || GET_MY_DAY_PLANNING_NAMES.has(name);
}

function toIsoStringOrNull(raw: string | Date | null | undefined): string | null {
    if (!raw) return null;
    const d = raw instanceof Date ? raw : new Date(raw);
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

function toGetMyDayTaskItem(
    row: GetMyDayTaskRow,
    approvalTypeIds: ReadonlySet<string>,
): TasksGetMyDayTaskItem {
    return {
        ID: row.ID,
        Name: row.Name,
        Status: row.Status,
        Priority: row.Priority,
        Visibility: row.Visibility ?? 'Team',
        DueAt: toIsoStringOrNull(row.DueAt),
        PercentComplete: row.PercentComplete ?? 0,
        TypeID: row.TypeID,
        Type: row.Type ?? '',
        Category: row.Category ?? null,
        OrganizationID: row.OrganizationID ?? null,
        Organization: row.Organization ?? null,
        ParentID: row.ParentID ?? null,
        BlockedReason: row.BlockedReason ?? null,
        HealthStatus: row.HealthStatus ?? null,
        PredictedSLARiskBand: row.PredictedSLARiskBand ?? null,
        IsApproval: approvalTypeIds.has(NormalizeUUID(row.TypeID)),
        DeepLink: `/resource/record/MJ_BizApps_Tasks%3A%20Tasks/${encodeURIComponent(row.ID)}`,
    };
}

/**
 * Resolves the active `MJ_BizApps_Common: People.ID` for `user` via `RunView.FromMetadataProvider`,
 * checking `User.LinkedEntityRecordID`, `Person.LinkedUserID`, and unlinked/matching `Person.Email`.
 */
async function resolveCallerPersonIDForGetMyDay(
    rv: RunView,
    provider: IMetadataProvider,
    user: UserInfo,
    limits: ReturnType<typeof TasksLimitsResolver.Instance.GetCurrentLimits>,
): Promise<string | null> {
    if (!user) return null;

    const linkedEntityID = user.LinkedEntityID != null ? String(user.LinkedEntityID) : '';
    const linkedRecordID = user.LinkedEntityRecordID != null ? String(user.LinkedEntityRecordID) : '';
    if (
        IsValidUUID(linkedEntityID) &&
        IsValidUUID(linkedRecordID) &&
        IsPeopleEntity(provider, linkedEntityID)
    ) {
        const byLink = await rv.RunView<GetMyDayPersonRow>(
            {
                EntityName: PEOPLE_ENTITY,
                ExtraFilter: `ID = ${GuidLiteral(linkedRecordID, 'LinkedEntityRecordID')} AND Status = 'Active'`,
                Fields: ['ID', 'LinkedUserID'],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            user,
        );
        if (!byLink.Success) {
            throw new Error(`Failed to resolve linked Person record: ${byLink.ErrorMessage || 'RunView failed'}`);
        }
        const linkedRow = byLink.Results?.[0];
        if (linkedRow?.ID) {
            return linkedRow.ID;
        }
    }

    if (user.ID && IsValidUUID(user.ID)) {
        const byUser = await rv.RunView<GetMyDayPersonRow>(
            {
                EntityName: PEOPLE_ENTITY,
                ExtraFilter: `LinkedUserID = ${GuidLiteral(user.ID, 'UserID')} AND Status = 'Active'`,
                Fields: ['ID', 'LinkedUserID'],
                OrderBy: 'ID ASC',
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            user,
        );
        if (!byUser.Success) {
            throw new Error(`Failed to resolve Person by LinkedUserID: ${byUser.ErrorMessage || 'RunView failed'}`);
        }
        const userRow = byUser.Results?.[0];
        if (userRow?.ID) {
            return userRow.ID;
        }
    }

    const email = user.Email?.trim();
    if (email) {
        const byEmail = await rv.RunView<GetMyDayPersonRow>(
            {
                EntityName: PEOPLE_ENTITY,
                ExtraFilter: `LOWER(Email) = LOWER('${EscapeSQLString(email)}') AND Status = 'Active'`,
                Fields: ['ID', 'LinkedUserID'],
                ResultType: 'simple',
            },
            user,
        );
        if (!byEmail.Success) {
            throw new Error(`Failed to resolve Person by Email: ${byEmail.ErrorMessage || 'RunView failed'}`);
        }
        const candidates = byEmail.Results ?? [];
        const matched =
            candidates.find((row) => row.LinkedUserID && user.ID && UUIDsEqual(row.LinkedUserID, user.ID)) ??
            candidates.find((row) => !row.LinkedUserID);
        if (matched?.ID) {
            return matched.ID;
        }
    }

    return null;
}

function resolveOrganizationFromQueryResult(
    orgRes: RunViewResult<GetMyDayOrgRow>,
    rawOrgID: string | null,
    rawOrgName: string | null,
): TasksGetMyDayOrganization | null {
    if (!rawOrgID && !rawOrgName) {
        return null;
    }
    if (!orgRes.Success) {
        throw new Error(`Failed to resolve Organization: ${orgRes.ErrorMessage || 'RunView failed'}`);
    }
    const rows = orgRes.Results ?? [];
    if (rawOrgID) {
        if (rows.length === 0) {
            throw new RemoteOperationError('NOT_FOUND', `No active Organization matched '${rawOrgID}'.`);
        }
        return { ID: rows[0].ID, Name: rows[0].Name };
    }

    const needle = rawOrgName!;
    if (rows.length === 0) {
        throw new RemoteOperationError('NOT_FOUND', `No active Organization matched '${needle}'.`);
    }
    if (rows.length === 1) {
        return { ID: rows[0].ID, Name: rows[0].Name };
    }

    const lowerNeedle = needle.toLowerCase();
    const exactMatches = rows.filter((r) => r.Name.trim().toLowerCase() === lowerNeedle);
    if (exactMatches.length === 1) {
        return { ID: exactMatches[0].ID, Name: exactMatches[0].Name };
    }

    const prefixMatches = rows.filter((r) => r.Name.trim().toLowerCase().startsWith(lowerNeedle));
    if (prefixMatches.length === 1) {
        return { ID: prefixMatches[0].ID, Name: prefixMatches[0].Name };
    }

    throw new RemoteOperationError(
        'AMBIGUOUS',
        `Multiple active Organizations matched '${needle}'. Please clarify by OrganizationID.`,
    );
}

/**
 * Server-side implementation of `BizAppsTasks.GetMyDay`.
 *
 * Enforces agent read policy on `MJ_BizApps_Tasks: Tasks`, resolves the caller's active
 * `MJ_BizApps_Common: People` identity and optional Organization filter, clamps
 * `HorizonDays` / `MaxItems` via `ResolveBriefingContributorBounds`, and classifies active
 * tasks via batched `RunView` (`ResultType: 'simple'`) queries.
 */
@RegisterClass(BaseRemotableOperation, TASKS_GET_MY_DAY_OP_KEY)
export class TasksGetMyDayServerOperation extends TasksGetMyDayOperation {
    protected override async InternalExecute(
        input: TasksGetMyDayInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<TasksGetMyDayOutput> {
        await enforceAgentPolicyForTasksRemoteOp({
            operationKey: TASKS_GET_MY_DAY_OP_KEY,
            entityOperation: 'Read',
            destructive: false,
            provider,
            user,
        });

        const rawOrgID = input?.OrganizationID?.trim() || null;
        const rawOrgName = input?.OrganizationName?.trim() || null;
        if (rawOrgID && !IsValidUUID(rawOrgID)) {
            throw new RemoteOperationError('VALIDATION_ERROR', 'OrganizationID must be a valid UUID.');
        }

        const safeHorizon =
            typeof input?.HorizonDays === 'number' && Number.isFinite(input.HorizonDays)
                ? input.HorizonDays
                : null;
        const safeMaxItems =
            typeof input?.MaxItems === 'number' && Number.isFinite(input.MaxItems)
                ? input.MaxItems
                : null;
        const bounds = ResolveBriefingContributorBounds({
            HorizonDays: safeHorizon,
            MaxItems: safeMaxItems,
        });

        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(provider);

        const callerPersonID = await resolveCallerPersonIDForGetMyDay(
            rv,
            provider,
            user,
            limits,
        );
        if (!callerPersonID) {
            throw new RemoteOperationError(
                'NO_PERSON_RECORD',
                'No active MJ_BizApps_Common: People record is linked to your user account.',
            );
        }

        const assignmentClauses: string[] = [];
        const peopleEntity = provider.EntityByName?.(PEOPLE_ENTITY);
        assignmentClauses.push(
            peopleEntity
                ? `(AssigneeEntityID = ${GuidLiteral(peopleEntity.ID, 'PeopleEntityID')} AND AssigneeRecordID = ${GuidLiteral(callerPersonID, 'CallerPersonID')})`
                : `AssigneeRecordID = ${GuidLiteral(callerPersonID, 'CallerPersonID')}`,
        );
        const rolesEntity = provider.EntityByName?.(ROLES_ENTITY);
        const userRoleIDs = (user.UserRoles ?? [])
            .map((ur) => ur.RoleID)
            .filter((id): id is string => Boolean(id && IsValidUUID(id)));
        if (rolesEntity && userRoleIDs.length > 0) {
            const inRoles = userRoleIDs.map((id) => GuidLiteral(id, 'RoleID')).join(', ');
            assignmentClauses.push(
                `(AssigneeEntityID = ${GuidLiteral(rolesEntity.ID, 'RolesEntityID')} AND AssigneeRecordID IN (${inRoles}))`,
            );
        }

        const batch1Params: RunViewParams[] = [
            {
                EntityName: TASK_ASSIGNMENTS_ENTITY,
                ExtraFilter: assignmentClauses.join(' OR '),
                Fields: ['TaskID'],
                ResultType: 'simple',
            },
            {
                EntityName: TASK_TYPES_ENTITY,
                Fields: ['ID', 'Name', 'Code', 'IsApproval', 'IsActive', 'ExtensionEntity'],
                ResultType: 'simple',
            },
        ];

        if (rawOrgID) {
            batch1Params.push({
                EntityName: ORGANIZATIONS_ENTITY,
                ExtraFilter: `ID = ${GuidLiteral(rawOrgID, 'OrganizationID')} AND (Status IS NULL OR Status = 'Active')`,
                Fields: ['ID', 'Name'],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            });
        } else if (rawOrgName) {
            const escapedExact = EscapeSQLString(rawOrgName);
            const startsWithClause = BuildLikeClause('Name', rawOrgName, {
                matchMode: 'startsWith',
                caseInsensitive: true,
                provider,
            });
            batch1Params.push({
                EntityName: ORGANIZATIONS_ENTITY,
                ExtraFilter: `(Status IS NULL OR Status = 'Active') AND (LOWER(Name) = LOWER('${escapedExact}') OR ${startsWithClause})`,
                Fields: ['ID', 'Name'],
                OrderBy: 'Name ASC',
                ResultType: 'simple',
            });
        }

        const batch1Results = await runViewsBatched(rv, provider, batch1Params, user);
        const assignmentsRes = batch1Results[0] as RunViewResult<{ TaskID: string }> | undefined;
        const typesRes = batch1Results[1] as RunViewResult<GetMyDayTaskTypeRow> | undefined;
        const orgRes = batch1Params.length > 2
            ? (batch1Results[2] as RunViewResult<GetMyDayOrgRow> | undefined)
            : undefined;

        const resolvedOrganization = orgRes
            ? resolveOrganizationFromQueryResult(orgRes, rawOrgID, rawOrgName)
            : null;

        if (assignmentsRes && !assignmentsRes.Success) {
            throw new Error(`Failed loading caller task assignments: ${assignmentsRes.ErrorMessage || 'RunView failed'}`);
        }
        if (typesRes && !typesRes.Success) {
            throw new Error(`Failed loading task types: ${typesRes.ErrorMessage || 'RunView failed'}`);
        }

        const assignedIds = Array.from(
            new Set(
                (assignmentsRes?.Success ? (assignmentsRes.Results ?? []) : [])
                    .map((r) => r.TaskID)
                    .filter((id): id is string => Boolean(id && IsValidUUID(id))),
            ),
        );
        const allTypes = typesRes?.Success ? (typesRes.Results ?? []) : [];
        const approvalTypeIds = new Set(
            allTypes.filter((t) => Boolean(t.IsApproval)).map((t) => NormalizeUUID(t.ID)),
        );
        const planningTypeIds = new Set(
            allTypes.filter(isPlanningTaskTypeRow).map((t) => NormalizeUUID(t.ID)),
        );

        const orgClause = resolvedOrganization
            ? ` AND OrganizationID = ${GuidLiteral(resolvedOrganization.ID, 'OrganizationID')}`
            : '';
        const taskFields: string[] = [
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
            'PredictedSLARiskBand',
            'PredictedSLABreachProbability',
            'CreatedByPersonID',
        ];
        const callerPersonLiteral = GuidLiteral(callerPersonID, 'CallerPersonID');
        const chunkSize = limits.ResourceGuards.SqlInClauseChunkSize;

        let rawTasks: GetMyDayTaskRow[] = [];
        if (assignedIds.length <= chunkSize) {
            const scopeClauses: string[] = [`CreatedByPersonID = ${callerPersonLiteral}`];
            if (assignedIds.length > 0) {
                const inAssigned = assignedIds.map((id) => GuidLiteral(id, 'TaskID')).join(', ');
                scopeClauses.push(`ID IN (${inAssigned})`);
            }
            const tasksRes = await rv.RunView<GetMyDayTaskRow>(
                {
                    EntityName: TASKS_ENTITY_NAME,
                    ExtraFilter: `(${scopeClauses.join(' OR ')}) AND Status NOT IN ('Completed', 'Cancelled')${orgClause}`,
                    Fields: taskFields,
                    OrderBy: 'DueAt ASC',
                    ResultType: 'simple',
                },
                user,
            );
            if (!tasksRes.Success) {
                throw new Error(tasksRes.ErrorMessage || 'Failed to load briefing tasks.');
            }
            rawTasks = tasksRes.Results ?? [];
        } else {
            const taskQueries: RunViewParams[] = [
                {
                    EntityName: TASKS_ENTITY_NAME,
                    ExtraFilter: `CreatedByPersonID = ${callerPersonLiteral} AND Status NOT IN ('Completed', 'Cancelled')${orgClause}`,
                    Fields: taskFields,
                    OrderBy: 'DueAt ASC',
                    ResultType: 'simple',
                },
                ...chunkIds(assignedIds, chunkSize).map((chunk) => ({
                    EntityName: TASKS_ENTITY_NAME,
                    ExtraFilter: `ID IN (${chunk.map((id) => GuidLiteral(id, 'TaskID')).join(', ')}) AND Status NOT IN ('Completed', 'Cancelled')${orgClause}`,
                    Fields: taskFields,
                    OrderBy: 'DueAt ASC',
                    ResultType: 'simple' as const,
                })),
            ];
            const chunkResults = await runViewsBatched(rv, provider, taskQueries, user);
            const deduped = new Map<string, GetMyDayTaskRow>();
            for (const res of chunkResults) {
                if (!res.Success) {
                    throw new Error(res.ErrorMessage || 'Failed to load briefing tasks.');
                }
                for (const row of (res.Results ?? []) as GetMyDayTaskRow[]) {
                    const key = NormalizeUUID(row.ID);
                    if (!deduped.has(key)) {
                        deduped.set(key, row);
                    }
                }
            }
            rawTasks = Array.from(deduped.values()).sort((a, b) => {
                const ta = a.DueAt ? new Date(a.DueAt).getTime() : Number.POSITIVE_INFINITY;
                const tb = b.DueAt ? new Date(b.DueAt).getTime() : Number.POSITIVE_INFINITY;
                const normA = Number.isNaN(ta) ? Number.POSITIVE_INFINITY : ta;
                const normB = Number.isNaN(tb) ? Number.POSITIVE_INFINITY : tb;
                if (normA !== normB) return normA - normB;
                return a.ID < b.ID ? -1 : a.ID > b.ID ? 1 : 0;
            });
        }

        const activeTasks = rawTasks.filter(
            (t) => !planningTypeIds.has(NormalizeUUID(t.TypeID)),
        );
        const assignedSet = new Set(assignedIds.map((id) => NormalizeUUID(id)));

        const createdOnlyIds = activeTasks
            .filter(
                (t) =>
                    t.CreatedByPersonID &&
                    UUIDsEqual(t.CreatedByPersonID, callerPersonID) &&
                    !assignedSet.has(NormalizeUUID(t.ID)),
            )
            .map((t) => t.ID);

        const delegatedTaskIds = new Set<string>();
        if (createdOnlyIds.length > 0) {
            const delQueries: RunViewParams[] = chunkIds(createdOnlyIds, chunkSize).map((chunk) => ({
                EntityName: TASK_ASSIGNMENTS_ENTITY,
                ExtraFilter: `TaskID IN (${chunk.map((id) => GuidLiteral(id, 'TaskID')).join(', ')})`,
                Fields: ['TaskID'],
                ResultType: 'simple',
            }));
            const delResults = await runViewsBatched(rv, provider, delQueries, user);
            for (const res of delResults) {
                if (!res.Success) continue;
                for (const row of (res.Results ?? []) as Array<{ TaskID: string }>) {
                    if (row.TaskID) {
                        delegatedTaskIds.add(NormalizeUUID(row.TaskID));
                    }
                }
            }
        }

        const now = new Date();
        const startOfToday = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 0, 0, 0, 0));
        const endOfToday = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate(), 23, 59, 59, 999));
        const horizonEnd = new Date(endOfToday.getTime() + bounds.HorizonDays * MS_PER_DAY);

        const approvalsWaitingOnMe: TasksGetMyDayTaskItem[] = [];
        const overdue: TasksGetMyDayTaskItem[] = [];
        const dueToday: TasksGetMyDayTaskItem[] = [];
        const upcoming: TasksGetMyDayTaskItem[] = [];
        const waitingOnOthers: TasksGetMyDayTaskItem[] = [];
        let blockedCount = 0;
        let slaAtRiskCount = 0;

        for (const task of activeTasks) {
            const item = toGetMyDayTaskItem(task, approvalTypeIds);
            const normId = NormalizeUUID(task.ID);
            const isAssignedToMe = assignedSet.has(normId);
            const isDelegated = delegatedTaskIds.has(normId);
            const isMine = isAssignedToMe || !isDelegated;

            if (isDelegated) {
                waitingOnOthers.push(item);
            }

            if (isAssignedToMe && item.IsApproval) {
                approvalsWaitingOnMe.push(item);
            }

            if (!isMine) {
                continue;
            }

            if (task.Status === 'Blocked') {
                blockedCount++;
            }

            if (
                IsTaskSlaAtRisk({
                    Status: task.Status,
                    PredictedSLARiskBand: task.PredictedSLARiskBand ?? null,
                    PredictedSLABreachProbability: task.PredictedSLABreachProbability ?? null,
                })
            ) {
                slaAtRiskCount++;
            }

            if (task.DueAt) {
                const dueDate = task.DueAt instanceof Date ? task.DueAt : new Date(task.DueAt);
                if (!Number.isNaN(dueDate.getTime())) {
                    if (dueDate.getTime() < startOfToday.getTime()) {
                        overdue.push(item);
                    } else if (dueDate.getTime() <= endOfToday.getTime()) {
                        dueToday.push(item);
                    } else if (dueDate.getTime() <= horizonEnd.getTime()) {
                        upcoming.push(item);
                    }
                }
            }
        }

        const cap = bounds.MaxItems;
        return {
            ApprovalsWaitingOnMe: approvalsWaitingOnMe.slice(0, cap),
            DueToday: dueToday.slice(0, cap),
            Overdue: overdue.slice(0, cap),
            Upcoming: upcoming.slice(0, cap),
            WaitingOnOthers: waitingOnOthers.slice(0, cap),
            UrgencyCounts: {
                Overdue: overdue.length,
                DueToday: dueToday.length,
                Upcoming: upcoming.length,
                Blocked: blockedCount,
                WaitingOnOthers: waitingOnOthers.length,
                PendingApprovals: approvalsWaitingOnMe.length,
                SlaAtRisk: slaAtRiskCount,
            },
            CallerPersonID: callerPersonID,
            ResolvedOrganization: resolvedOrganization,
            AsOfIso: now.toISOString(),
        };
    }
}
