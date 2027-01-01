/**
 * BizAppsTasks Notification Handler
 *
 * Subscribes to MJGlobal entity events and creates typed notifications through
 * MJ's `NotificationEngine` (zero direct writes to `MJ: User Notifications`):
 *
 * - Approval task assigned (`TaskType.IsApproval = true`) → notify assigned approver(s) or active
 *   role holders ('Task Approval Requested' type with automatic fallback to 'Task Assignment' if
 *   the type is not yet seeded on a pre-Edge-10 host), carrying `TaskLink` context for
 *   `TaskApprovalNotificationCard`, plus invoke `TaskType.OnAssignActionID`
 * - Non-approval task assigned → notify assignee or active role holders ('Task Assignment' type),
 *   plus invoke `TaskType.OnAssignActionID`
 * - Task completed → notify all assignees ('Task Completed' type, low-priority FYI) and stamp
 *   `ActionCompletedAt` on open action-needed notifications for the task
 * - Task status changed to Blocked → notify all assignees ('Task Blocked' type, high-priority)
 * - Task comment created → notify all assignees except the commenter ('Task Comment' type)
 * - Task decision saved (terminal outcome) / task cancelled → auto-stamp `ActionCompletedAt` on
 *   open action-needed notifications for that task so settled items leave `Needs you` immediately
 *
 * Cross-app dedup: tasks linked to Collaboration Spaces (`MJ_BizApps_Collaboration: Spaces` or
 * `MJ_BizApps_Collaboration: Space Items`), or matched by a registered suppressor predicate,
 * suppress duplicate `bizapps-tasks` assignment/approval notifications so Collaboration owns
 * Team-band privacy-aware emission cleanly.
 *
 * NOTE: Task-level lifecycle action hooks (OnCreate, OnStatusChange, OnEnterStatus, OnExitStatus,
 * OnComplete, OnCancel, OnReject, OnPercentChange) are dispatched SOLELY by `TaskEntityServer`
 * (post-commit via `RunAfterCommit`) on the status TRANSITION — they must NOT be invoked here,
 * or a single approval fires the privileged callback twice and any later edit of a terminal task
 * replays it.
 */
import {
    BaseEntity,
    BaseEntityEvent,
    IEntityDataProvider,
    LogError,
    LogStatus,
    Metadata,
    RunView,
    UserInfo,
} from '@memberjunction/core';
import { ActionEngineServer } from '@memberjunction/actions';
import { IsValidUUID, MJEventType, MJGlobal, MJEvent, UUIDsEqual } from '@memberjunction/global';
import { Subscription } from 'rxjs';
import { ResolveUserIDForPerson, ResolveUserIDsForPeople } from '@mj-biz-apps/common-entities';
import { GuidLiteral, TasksEngineBase, TasksLimitsResolver, TasksSettings } from '@mj-biz-apps/tasks-core';
import {
    mjBizAppsTasksTaskEntity,
    type mjBizAppsTasksTaskAssignmentEntity,
    type mjBizAppsTasksTaskCommentEntity,
    type mjBizAppsTasksTaskDecisionEntity,
} from '@mj-biz-apps/tasks-entities';
import { IsRoleEntityID, ResolveUserIDsForRoles, RoleName } from '../role-assignees.js';
import { SettleHumanAsksForTask } from '../workflow/workflow-step-completion.js';
import {
    sendTaskNotifications,
    StampTaskActionNotificationsCompleted,
    TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE,
    TASK_ASSIGNMENT_NOTIFICATION_TYPE,
    TASK_BLOCKED_NOTIFICATION_TYPE,
    TASK_COMMENT_NOTIFICATION_TYPE,
    TASK_COMPLETED_NOTIFICATION_TYPE,
    type TaskNotificationPriority,
} from '../notifications/sendTaskNotifications.js';

/**
 * The post-commit scheduling surface of MJ's `DatabaseProviderBase` (MJ 6.1.3+).
 * Declared locally so notifications and `OnAssign` hooks wait for the caller's open
 * transaction to commit (and are dropped on rollback), while still working against
 * providers without a post-commit scheduler.
 */
interface PostCommitScheduler {
    RunAfterCommit(task: () => Promise<void>, description?: string, token?: object): void;
    CapturePostCommitToken(): object | undefined;
}

function isPostCommitScheduler(provider: IEntityDataProvider | null | undefined): provider is IEntityDataProvider & PostCommitScheduler {
    const candidate = provider as Partial<PostCommitScheduler> | null | undefined;
    return typeof candidate?.RunAfterCommit === 'function' && typeof candidate?.CapturePostCommitToken === 'function';
}

function scheduleAfterCommit(entity: BaseEntity, description: string, task: () => Promise<void>): void {
    const provider = entity.ProviderToUse;
    if (isPostCommitScheduler(provider)) {
        const token = provider.CapturePostCommitToken();
        provider.RunAfterCommit(task, description, token);
    } else {
        void task();
    }
}

/** Entity names we listen for */
const TASKS_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_ASSIGNMENTS_ENTITY = 'MJ_BizApps_Tasks: Task Assignments';
const TASK_COMMENTS_ENTITY = 'MJ_BizApps_Tasks: Task Comments';
const TASK_DECISIONS_ENTITY = 'MJ_BizApps_Tasks: Task Decisions';
const TASK_LINKS_ENTITY = 'MJ_BizApps_Tasks: Task Links';
const TASK_TYPES_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const AI_AGENTS_ENTITY = 'MJ: AI Agents';

/**
 * Entities whose tasks are owned by Collaboration's privacy-aware notification pipeline
 * (`Collaboration: Task` / `Collaboration: Approval`) and therefore suppress duplicate
 * `bizapps-tasks` assignment notifications.
 */
const COLLABORATION_OWNED_LINK_ENTITIES = new Set([
    'mj_bizapps_collaboration: spaces',
    'mj_bizapps_collaboration: space items',
]);

/** Context supplied to custom task notification suppressor predicates. */
export interface TaskNotificationSuppressionContext {
    TaskID: string;
    TaskTypeCode: string | null;
    IsApproval: boolean;
    Links: ReadonlyArray<{ EntityID: string; EntityName: string; RecordID: string; Description: string | null }>;
}

/** Optional predicate allowing another app to own notification emission for a task without duplicates. */
export type TaskNotificationSuppressor = (context: TaskNotificationSuppressionContext) => boolean;

const TASK_NOTIFICATION_SUPPRESSORS_KEY = '___BizAppsTasks___NotificationSuppressors';

function getSuppressorMap(): Map<string, TaskNotificationSuppressor> {
    const store = MJGlobal.Instance.GetGlobalObjectStore();
    if (!(store[TASK_NOTIFICATION_SUPPRESSORS_KEY] instanceof Map)) {
        store[TASK_NOTIFICATION_SUPPRESSORS_KEY] = new Map<string, TaskNotificationSuppressor>();
    }
    return store[TASK_NOTIFICATION_SUPPRESSORS_KEY] as Map<string, TaskNotificationSuppressor>;
}

/**
 * Registers a named suppressor predicate so an owning BizApp can prevent duplicate
 * `bizapps-tasks` assignment/approval notifications for tasks it emits directly.
 */
export function RegisterTaskNotificationSuppressor(key: string, predicate: TaskNotificationSuppressor): void {
    getSuppressorMap().set(key, predicate);
}

/** Removes a previously registered task notification suppressor predicate. */
export function UnregisterTaskNotificationSuppressor(key: string): void {
    getSuppressorMap().delete(key);
}

function shouldSuppressTaskNotification(context: TaskNotificationSuppressionContext): boolean {
    if (
        context.Links.some((link) =>
            COLLABORATION_OWNED_LINK_ENTITIES.has(link.EntityName.trim().toLowerCase()),
        )
    ) {
        return true;
    }
    for (const predicate of getSuppressorMap().values()) {
        try {
            if (predicate(context)) {
                return true;
            }
        } catch (err) {
            LogError(`[BizAppsTasks] Task notification suppressor error: ${errorText(err)}`);
        }
    }
    return false;
}

function isAIAgentEntityID(entityID: string | null | undefined): boolean {
    if (!entityID) return false;
    const provider = Metadata.Provider;
    const entity =
        typeof provider?.EntityByName === 'function'
            ? provider.EntityByName(AI_AGENTS_ENTITY)
            : undefined;
    return Boolean(entity && UUIDsEqual(entity.ID, entityID));
}

/** Maps a Task's Priority value to Unified Inbox's Low/Normal/High semantic priority. */
function mapTaskPriorityToNotificationPriority(priority: string | null | undefined): TaskNotificationPriority {
    switch ((priority ?? '').trim().toLowerCase()) {
        case 'urgent':
        case 'high':
            return 'High';
        case 'low':
            return 'Low';
        default:
            return 'Normal';
    }
}

/** The TaskType FK columns that can carry an action hook. */
type TaskTypeActionColumn =
    | 'OnAssignActionID'
    | 'OnCompleteActionID'
    | 'OnOverdueActionID'
    | 'OnPercentChangeActionID'
    | 'OnRejectActionID'
    | 'OnCancelActionID';

/** An extra input param passed to a TaskType action hook. */
type ActionHookInput = {
    Name: string;
    Value: string | null;
};

/** Outcome of invoking a TaskType action hook (post-commit, non-blocking). */
type ActionHookResult = {
    /** True when an action was configured and actually invoked. */
    Invoked: boolean;
    /** Whether the invoked action reported success. Undefined when nothing was invoked. */
    Success?: boolean;
    Message?: string;
};

/**
 * Initializes the global event subscription for task notifications.
 * Call once at server startup from {@link LoadBizAppsTasksServer}.
 */
export function InitTaskNotificationHandler(): void {
    const storeKey = '___BizAppsTasks___NotificationHandler___Subscription';
    const store = MJGlobal.Instance.GetGlobalObjectStore();

    // Guard against double-subscription (bundler duplication / hot-reload)
    if (store[storeKey]) {
        return;
    }

    const subscription: Subscription = MJGlobal.Instance.GetEventListener(true).subscribe(
        (event: MJEvent) => {
            if (
                event.event === MJEventType.ComponentEvent &&
                event.eventCode === BaseEntity.BaseEventCode
            ) {
                const entityEvent = event.args as BaseEntityEvent;
                handleEntityEvent(entityEvent);
            }
        }
    );

    store[storeKey] = subscription;
    LogStatus('[BizAppsTasks] Notification handler initialized');
}

// ---------------------------------------------------------------------------
// Event Router
// ---------------------------------------------------------------------------

export function handleEntityEvent(event: BaseEntityEvent): void {
    if (event.type !== 'save' || !event.baseEntity) {
        return;
    }

    const entity = event.baseEntity;
    const entityName = entity.EntityInfo.Name;

    switch (entityName) {
        case TASKS_ENTITY:
            scheduleAfterCommit(entity, 'Task save notifications', () =>
                handleTaskSave(event).catch(logHandlerError('TaskSave')),
            );
            // Answers the workflow step or agent request the task was raised for: only once the
            // decision is committed, so a save that rolls back never settles anything.
            scheduleAfterCommit(entity, 'Settle the asks the task was raised for', () =>
                completeLinkedWorkflowSteps(event).catch(logHandlerError('HumanAskSettlement')),
            );
            break;
        case TASK_ASSIGNMENTS_ENTITY:
            scheduleAfterCommit(entity, 'Task assignment notification and OnAssign hook', () =>
                handleAssignmentSave(event).catch(logHandlerError('AssignmentSave')),
            );
            break;
        case TASK_COMMENTS_ENTITY:
            scheduleAfterCommit(entity, 'Task comment notifications', () =>
                handleCommentSave(event).catch(logHandlerError('CommentSave')),
            );
            break;
        case TASK_DECISIONS_ENTITY:
            scheduleAfterCommit(entity, 'Stamp approval notifications ActionCompletedAt on decision', () =>
                handleDecisionSave(event).catch(logHandlerError('DecisionSave')),
            );
            break;
    }
}

function logHandlerError(handler: string): (err: unknown) => void {
    return (err: unknown) => {
        const msg = err instanceof Error ? err.message : String(err);
        LogError(`[BizAppsTasks] ${handler} notification error: ${msg}`);
    };
}

// ---------------------------------------------------------------------------
// Workflow steps (tasks raised by the BizAppsTasks human-task provider)
// ---------------------------------------------------------------------------

/**
 * A task that reaches Completed or Cancelled settles the workflow step it was raised for, if any.
 * Runs on every save of a settled task; completing an already-finished step is refused, so a later
 * edit to the task changes nothing.
 */
async function completeLinkedWorkflowSteps(event: BaseEntityEvent): Promise<void> {
    if (event.saveSubType === 'create') return;
    const task = event.baseEntity;
    if (!(task instanceof mjBizAppsTasksTaskEntity)) return;
    const contextUser = task.ContextCurrentUser;
    if (!contextUser || (task.Status !== 'Completed' && task.Status !== 'Cancelled')) return;
    // The server's provider: this handler only runs inside MJAPI, which has one.
    await SettleHumanAsksForTask(task.ID, task.Status, contextUser, Metadata.Provider);
}

// ---------------------------------------------------------------------------
// Decision Settlement (auto-stamp ActionCompletedAt)
// ---------------------------------------------------------------------------

/**
 * When a `TaskDecision` is saved for an approval task, stamps `ActionCompletedAt` across
 * all open action-needed notifications referencing that `TaskID` ONLY when the decision's
 * outcome is confirmed terminal (`IsTerminal === true`). Fails closed if the outcome lookup
 * fails or is non-terminal. Exported for unit testing.
 */
export async function handleDecisionSave(event: BaseEntityEvent): Promise<void> {
    const decision = event.baseEntity as mjBizAppsTasksTaskDecisionEntity | undefined;
    if (!decision) return;
    const contextUser = decision.ContextCurrentUser;
    if (!contextUser) return;

    const taskID = decision.TaskID;
    const outcomeID = decision.OutcomeID;
    if (!taskID || !IsValidUUID(taskID) || !outcomeID || !IsValidUUID(outcomeID)) return;

    // Fail closed: only stamp when the decision's outcome is confirmed terminal.
    let isTerminal = false;
    try {
        const rv = new RunView();
        const outcomeRes = await rv.RunView<{ IsTerminal?: boolean }>(
            {
                EntityName: 'MJ_BizApps_Tasks: Task Decision Outcomes',
                ExtraFilter: `ID=${GuidLiteral(outcomeID, 'OutcomeID')}`,
                Fields: ['IsTerminal'],
                ResultType: 'simple',
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
            },
            contextUser,
        );
        isTerminal = outcomeRes?.Success === true && outcomeRes.Results?.[0]?.IsTerminal === true;
    } catch (err) {
        LogError(`[BizAppsTasks] Could not inspect outcome ${outcomeID} for decision settlement: ${errorText(err)}`);
        return;
    }

    if (!isTerminal) {
        return;
    }

    const stamped = await StampTaskActionNotificationsCompleted(taskID, contextUser, Metadata.Provider);
    if (stamped > 0) {
        LogStatus(`[BizAppsTasks] Stamped ActionCompletedAt on ${stamped} notification(s) after decision on task ${taskID}`);
    }
}

// ---------------------------------------------------------------------------
// Task Notifications (status changes)
// ---------------------------------------------------------------------------

/**
 * When a task is saved:
 * - If completed → notify all assignees ('Task Completed' via NotificationEngine) and stamp open action notifications done
 * - If cancelled → stamp open action notifications done
 * - If blocked → notify all assignees ('Task Blocked' via NotificationEngine)
 * - If newly created → no notification (assignment creation handles that)
 *
 * Notification-only: lifecycle action hook dispatch (OnComplete/OnCancel/OnReject)
 * lives in TaskEntityServer, which fires on the status transition. Invoking hooks
 * here as well would double-fire them and replay them on later edits.
 *
 * Exported for unit testing.
 */
export async function handleTaskSave(event: BaseEntityEvent): Promise<void> {
    const task = event.baseEntity as mjBizAppsTasksTaskEntity | undefined;
    if (!task) return;
    const contextUser = task.ContextCurrentUser;
    if (!contextUser) return;

    // Only notify on specific status values, and only on update (not create)
    if (event.saveSubType === 'create') {
        return;
    }

    const taskID = task.ID;
    const taskName = task.Name;
    const status = task.Status;
    if (!taskID || !IsValidUUID(taskID)) return;

    // Stamp open action-needed notifications (filtered by ActionCompletedAt IS NULL & action-needed types,
    // so repeat saves of terminal tasks are a clean no-op and FYI Task Completed rows are never stamped).
    if (status === 'Completed' || status === 'Cancelled') {
        await StampTaskActionNotificationsCompleted(taskID, contextUser, Metadata.Provider);
    }

    if (status === 'Completed') {
        const userIDs = await getTaskAssigneeUserIDs(taskID, contextUser);
        if (userIDs.length > 0) {
            const message = `"${taskName}" has been marked as completed.`;
            const sent = await sendTaskNotifications(
                userIDs,
                {
                    TypeName: TASK_COMPLETED_NOTIFICATION_TYPE,
                    Title: `Task Completed: ${taskName}`,
                    Message: message,
                    Priority: 'Low',
                    NeedsAction: false,
                    ResourceEntityName: TASKS_ENTITY,
                    ResourceRecordID: taskID,
                    ResourceConfiguration: {
                        type: 'record',
                        entity: TASKS_ENTITY,
                        recordId: taskID,
                    },
                    TemplateData: { taskName, message },
                },
                contextUser,
            );
            LogStatus(`[BizAppsTasks] Sent completion notification for "${taskName}" to ${sent} of ${userIDs.length} assignee(s)`);
        }
        // OnComplete action dispatch intentionally NOT here — TaskEntityServer owns it.
    }

    if (status === 'Blocked') {
        const blockedReason = task.BlockedReason;
        const userIDs = await getTaskAssigneeUserIDs(taskID, contextUser);
        if (userIDs.length > 0) {
            const reasonStr = blockedReason ? ` Reason: ${blockedReason}` : '';
            const message = `"${taskName}" has been blocked.${reasonStr}`;
            const sent = await sendTaskNotifications(
                userIDs,
                {
                    TypeName: TASK_BLOCKED_NOTIFICATION_TYPE,
                    Title: `Task Blocked: ${taskName}`,
                    Message: message,
                    Priority: 'High',
                    NeedsAction: true,
                    ResourceEntityName: TASKS_ENTITY,
                    ResourceRecordID: taskID,
                    ResourceConfiguration: {
                        type: 'record',
                        entity: TASKS_ENTITY,
                        recordId: taskID,
                        blockedReason: blockedReason ?? null,
                    },
                    TemplateData: {
                        taskName,
                        message,
                        blockedReason: blockedReason ?? null,
                    },
                },
                contextUser,
            );
            LogStatus(`[BizAppsTasks] Sent blocked notification for "${taskName}" to ${sent} of ${userIDs.length} assignee(s)`);
        }
    }

    // OnCancel/OnReject action dispatch intentionally NOT here — TaskEntityServer
    // fires them on the status transition, including rejected-stage / rejected-decision routing.
}

// ---------------------------------------------------------------------------
// Assignment Notifications
// ---------------------------------------------------------------------------

/**
 * When a NEW task assignment is created, notify the assignee:
 * - Approval tasks (`TaskType.IsApproval = true`): 'Task Approval Requested' (with `TaskLink` context)
 * - Other tasks: 'Task Assignment'
 *
 * Also invokes the OnAssign action if configured on the task's TaskType, passing the
 * assignee's Person ID and name, whether or not the assignee has a linked MJ user.
 *
 * Exported for unit testing.
 */
export async function handleAssignmentSave(event: BaseEntityEvent): Promise<void> {
    if (event.saveSubType !== 'create') {
        return;
    }

    const assignment = event.baseEntity as mjBizAppsTasksTaskAssignmentEntity | undefined;
    if (!assignment) return;
    const contextUser = assignment.ContextCurrentUser;
    if (!contextUser) return;

    const assigneeEntityID = assignment.AssigneeEntityID;
    const assigneeRecordID = assignment.AssigneeRecordID;
    const taskID = assignment.TaskID;
    const roleID = assignment.RoleID;

    if (!taskID || !IsValidUUID(taskID)) return;

    if (IsRoleEntityID(assigneeEntityID)) {
        await handleRoleAssignment(assigneeEntityID, assigneeRecordID, taskID, roleID, contextUser);
        return;
    }

    if (isAIAgentEntityID(assigneeEntityID)) {
        // AI Agent assignments skip human in-app notifications and dispatch the TaskType's
        // OnAssignActionID (e.g., Agent Task -> Tasks.ExecuteAssignedAgent) with Async=true
        // so long-running agent executions never block save/HTTP hooks.
        await invokeTaskTypeActionByTaskID(taskID, 'OnAssignActionID', contextUser, [
            { Name: 'AssigneeEntityID', Value: assigneeEntityID ?? null },
            { Name: 'AssigneeRecordID', Value: assigneeRecordID },
            { Name: 'AgentID', Value: assigneeRecordID },
            { Name: 'AssigneePersonID', Value: null },
            { Name: 'Async', Value: 'true' },
        ]);
        return;
    }

    // The in-app notification needs a linked MJ user; the OnAssign hook does not. An external
    // channel such as Teams is how an assignee without a linked user learns of the task, so a
    // failed notification must not skip the hook.
    try {
        await notifyAssignee(assigneeRecordID, taskID, roleID, contextUser);
    } catch (err) {
        LogError(`[BizAppsTasks] Assignment notification error: ${err instanceof Error ? err.message : String(err)}`);
    }

    const hookParams = await buildAssignHookParams(assigneeEntityID, assigneeRecordID, contextUser);
    await invokeTaskTypeActionByTaskID(taskID, 'OnAssignActionID', contextUser, hookParams);
}

/**
 * Sends the assignment notification to the assignee's linked MJ user, if any.
 * Skips assignees that have no linked user.
 */
async function notifyAssignee(assigneeRecordID: string, taskID: string, roleID: string | null, contextUser: UserInfo): Promise<void> {
    const userID = await getPersonUserID(assigneeRecordID, contextUser);
    if (!userID) {
        LogStatus(`[Tasks] Assignee ${assigneeRecordID} of task ${taskID} has no linked user; no in-app notification sent`);
        return;
    }
    await sendAssignmentNotification([userID], taskID, roleID, null, contextUser);
}

/**
 * A task assigned to an MJ role (bc-aidp-next-golive#442): every active user holding the role is
 * notified, and the OnAssign hook names the role in place of a person.
 */
async function handleRoleAssignment(
    assigneeEntityID: string | null,
    mjRoleID: string,
    taskID: string,
    roleID: string | null,
    contextUser: UserInfo,
): Promise<void> {
    const mjRoleName = RoleName(mjRoleID) ?? mjRoleID;
    try {
        const userIDs = await ResolveUserIDsForRoles([mjRoleID], contextUser);
        if (userIDs.length === 0) {
            LogStatus(`[BizAppsTasks] Role ${mjRoleName}, assigned task ${taskID}, has no active members; no in-app notification sent`);
        } else {
            await sendAssignmentNotification(userIDs, taskID, roleID, mjRoleName, contextUser);
        }
    } catch (err) {
        LogError(`[BizAppsTasks] Role assignment notification error: ${err instanceof Error ? err.message : String(err)}`);
    }

    await invokeTaskTypeActionByTaskID(taskID, 'OnAssignActionID', contextUser, [
        { Name: 'AssigneeEntityID', Value: assigneeEntityID },
        { Name: 'AssigneeRecordID', Value: mjRoleID },
        { Name: 'AssigneePersonID', Value: null },
        { Name: 'AssigneeName', Value: mjRoleName },
        { Name: 'Async', Value: 'true' },
    ]);
}

/**
 * Sends the assignment or approval notification to each user. `viaRoleName` names the MJ role the
 * task was assigned to, when it went to a role rather than to the person.
 */
async function sendAssignmentNotification(
    userIDs: string[],
    taskID: string,
    roleID: string | null,
    viaRoleName: string | null,
    contextUser: UserInfo,
): Promise<void> {
    if (!IsValidUUID(taskID)) return;

    const singleRowMax = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;
    const rv = new RunView();
    const taskResult = await rv.RunView<{
        Name: string;
        Priority: mjBizAppsTasksTaskEntity['Priority'];
        DueAt: string | null;
        TypeID: string | null;
        CreatedByPersonID?: string | null;
    }>(
        {
            EntityName: TASKS_ENTITY,
            ExtraFilter: `ID=${GuidLiteral(taskID, 'TaskID')}`,
            ResultType: 'simple',
            MaxRows: singleRowMax,
        },
        contextUser,
    );

    const task = taskResult?.Results?.[0];
    if (!task) return;

    // Load TaskType (preferring cached TasksEngineBase) and TaskLinks in a single batched query when uncached
    const { taskType, taskLinks } = await loadTaskTypeAndLinks(taskID, task.TypeID, contextUser);

    const isApproval = taskType?.IsApproval === true;
    if (
        shouldSuppressTaskNotification({
            TaskID: taskID,
            TaskTypeCode: taskType?.Code ?? null,
            IsApproval: isApproval,
            Links: taskLinks,
        })
    ) {
        LogStatus(`[BizAppsTasks] Suppressed duplicate assignment notification for task ${taskID} (owned by linked app)`);
        return;
    }

    const taskName = task.Name;
    const priority = task.Priority;
    const dueAt = task.DueAt ? formatDate(new Date(task.DueAt)) : null;
    const dueStr = dueAt ? ` Due: ${dueAt}.` : '';

    let roleStr = '';
    if (roleID && IsValidUUID(roleID)) {
        const roleResult = await new RunView().RunView<{ Name: string }>(
            {
                EntityName: 'MJ_BizApps_Tasks: Task Roles',
                ExtraFilter: `ID=${GuidLiteral(roleID, 'RoleID')}`,
                ResultType: 'simple',
                MaxRows: singleRowMax,
            },
            contextUser,
        );
        const roleName = roleResult?.Results?.[0]?.Name;
        if (roleName) roleStr = ` Role: ${roleName}.`;
    }

    if (isApproval) {
        // Filter out the requester from role-assigned approval cards when PreventSelfApproval is active
        // so the requester does not receive an approval card whose decision would be refused.
        let targetUserIDs = userIDs;
        if (viaRoleName && task.CreatedByPersonID && IsValidUUID(task.CreatedByPersonID) && TasksSettings.PreventSelfApproval(Metadata.Provider)) {
            const creatorUserID = await getPersonUserID(task.CreatedByPersonID, contextUser);
            if (creatorUserID) {
                targetUserIDs = userIDs.filter((id) => !UUIDsEqual(id, creatorUserID));
            }
        }
        if (targetUserIDs.length === 0) {
            return;
        }

        const primaryLink = taskLinks[0] ?? null;
        const requestedByName =
            task.CreatedByPersonID && IsValidUUID(task.CreatedByPersonID)
                ? await getPersonName(task.CreatedByPersonID, contextUser)
                : null;
        const assignedStr = viaRoleName
            ? `Approval requested for "${taskName}" (assigned to the ${viaRoleName} role, which you hold).`
            : `Your approval is requested for "${taskName}".`;
        const message = `${assignedStr} Priority: ${priority}.${roleStr}${dueStr}`;

        const sent = await sendTaskNotifications(
            targetUserIDs,
            {
                TypeName: TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE,
                FallbackTypeName: TASK_ASSIGNMENT_NOTIFICATION_TYPE,
                Title: `Approval Requested: ${taskName}`,
                Message: message,
                Priority: 'High',
                NeedsAction: true,
                ResourceEntityName: TASKS_ENTITY,
                ResourceRecordID: taskID,
                ResourceConfiguration: {
                    type: 'task-approval',
                    taskId: taskID,
                    taskName,
                    taskTypeId: task.TypeID ?? null,
                    taskTypeCode: taskType?.Code ?? null,
                    taskTypeName: taskType?.Name ?? null,
                    linkedEntityId: primaryLink?.EntityID ?? null,
                    linkedEntityName: primaryLink?.EntityName ?? null,
                    linkedRecordId: primaryLink?.RecordID ?? null,
                    linkedRecordLabel: primaryLink?.Description ?? null,
                    links: taskLinks.map((l) => ({
                        entityId: l.EntityID,
                        entityName: l.EntityName,
                        recordId: l.RecordID,
                        label: l.Description,
                    })),
                    priority,
                    dueAt: task.DueAt ?? null,
                    requestedByName,
                    viaRoleName,
                },
                TemplateData: {
                    taskName,
                    message,
                    priority,
                    dueDate: dueAt,
                    taskTypeName: taskType?.Name ?? null,
                },
            },
            contextUser,
        );
        LogStatus(`[BizAppsTasks] Sent approval request notification for "${taskName}" to ${sent} of ${targetUserIDs.length} approver(s)`);
        return;
    }

    const assignedStr = viaRoleName
        ? `"${taskName}" has been assigned to the ${viaRoleName} role, which you hold.`
        : `You've been assigned to "${taskName}".`;
    const message = `${assignedStr} Priority: ${priority}.${roleStr}${dueStr}`;
    const sent = await sendTaskNotifications(
        userIDs,
        {
            TypeName: TASK_ASSIGNMENT_NOTIFICATION_TYPE,
            Title: `Task Assigned: ${taskName}`,
            Message: message,
            Priority: mapTaskPriorityToNotificationPriority(priority),
            NeedsAction: true,
            ResourceEntityName: TASKS_ENTITY,
            ResourceRecordID: taskID,
            ResourceConfiguration: {
                type: 'record',
                entity: TASKS_ENTITY,
                recordId: taskID,
            },
            TemplateData: { taskName, message, priority, dueDate: dueAt },
        },
        contextUser,
    );
    LogStatus(`[BizAppsTasks] Sent assignment notification for "${taskName}" to ${sent} of ${userIDs.length} user(s)`);
}

type TaskTypeInfo = { ID: string; Name: string; Code: string | null; IsApproval: boolean };
type TaskLinkInfo = { EntityID: string; EntityName: string; RecordID: string; Description: string | null };

/**
 * Loads TaskType metadata (preferring cached `TasksEngineBase.Instance.TaskTypeById`) and
 * `TaskLinks` for `taskID`. When TaskType is not cached, batches both queries in one `RunViews` call.
 */
async function loadTaskTypeAndLinks(
    taskID: string,
    typeID: string | null | undefined,
    contextUser: UserInfo,
): Promise<{ taskType: TaskTypeInfo | null; taskLinks: TaskLinkInfo[] }> {
    const cachedType =
        typeID && IsValidUUID(typeID) && typeof TasksEngineBase?.Instance?.TaskTypeById === 'function'
            ? TasksEngineBase.Instance.TaskTypeById(typeID)
            : undefined;

    let taskType: TaskTypeInfo | null = cachedType
        ? {
              ID: cachedType.ID,
              Name: cachedType.Name,
              Code: cachedType.Code ?? null,
              IsApproval: cachedType.IsApproval === true,
          }
        : null;

    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
    const rv = new RunView();
    const linksQuery = {
        EntityName: TASK_LINKS_ENTITY,
        ExtraFilter: `TaskID=${GuidLiteral(taskID, 'TaskID')}`,
        Fields: ['EntityID', 'Entity', 'RecordID', 'Description'],
        ResultType: 'simple' as const,
        MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
    };

    try {
        if (!taskType && typeID && IsValidUUID(typeID) && typeof rv.RunViews === 'function') {
            const typeQuery = {
                EntityName: TASK_TYPES_ENTITY,
                ExtraFilter: `ID=${GuidLiteral(typeID, 'TypeID')}`,
                Fields: ['ID', 'Name', 'Code', 'IsApproval'],
                ResultType: 'simple' as const,
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
            };
            const [typeRes, linksRes] = await rv.RunViews([typeQuery, linksQuery], contextUser);
            const row = (typeRes?.Results as Array<{ ID: string; Name: string; Code?: string | null; IsApproval?: boolean }> | undefined)?.[0];
            if (row) {
                taskType = {
                    ID: row.ID,
                    Name: row.Name,
                    Code: row.Code ?? null,
                    IsApproval: row.IsApproval === true,
                };
            }
            return {
                taskType,
                taskLinks: normalizeTaskLinkRows(
                    (linksRes?.Results as Array<{ EntityID: string; Entity?: string | null; RecordID: string; Description?: string | null }> | undefined) ?? [],
                ),
            };
        }

        // Either TaskType was already cached or the test RunView stub only implements RunView (not RunViews).
        if (!taskType && typeID && IsValidUUID(typeID)) {
            const typeRes = await rv.RunView<{ ID: string; Name: string; Code?: string | null; IsApproval?: boolean }>(
                {
                    EntityName: TASK_TYPES_ENTITY,
                    ExtraFilter: `ID=${GuidLiteral(typeID, 'TypeID')}`,
                    Fields: ['ID', 'Name', 'Code', 'IsApproval'],
                    ResultType: 'simple',
                    MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                },
                contextUser,
            );
            const row = typeRes?.Results?.[0];
            if (row) {
                taskType = {
                    ID: row.ID,
                    Name: row.Name,
                    Code: row.Code ?? null,
                    IsApproval: row.IsApproval === true,
                };
            }
        }

        const linksRes = await rv.RunView<{
            EntityID: string;
            Entity?: string | null;
            RecordID: string;
            Description?: string | null;
        }>(linksQuery, contextUser);

        return {
            taskType,
            taskLinks: normalizeTaskLinkRows(linksRes?.Results ?? []),
        };
    } catch (err) {
        LogError(`[BizAppsTasks] Could not load TaskType/TaskLinks for task ${taskID}: ${errorText(err)}`);
        return { taskType, taskLinks: [] };
    }
}

function normalizeTaskLinkRows(
    rows: ReadonlyArray<{ EntityID: string; Entity?: string | null; RecordID: string; Description?: string | null }>,
): TaskLinkInfo[] {
    const provider = Metadata.Provider;
    const resolved: TaskLinkInfo[] = [];
    for (const row of rows) {
        const entityName =
            row.Entity?.trim() ||
            (typeof provider?.EntityByID === 'function' ? provider.EntityByID(row.EntityID)?.Name : undefined) ||
            '';
        if (entityName && row.RecordID) {
            resolved.push({
                EntityID: row.EntityID,
                EntityName: entityName,
                RecordID: row.RecordID,
                Description: row.Description ?? null,
            });
        }
    }
    return resolved;
}

/**
 * Inputs an OnAssign action receives beyond the task's own: who was assigned, so an action
 * such as a Teams post can name them.
 */
async function buildAssignHookParams(
    assigneeEntityID: string | null,
    assigneeRecordID: string,
    contextUser: UserInfo,
): Promise<ActionHookInput[]> {
    const assigneeName = await getPersonName(assigneeRecordID, contextUser);
    return [
        { Name: 'AssigneeEntityID', Value: assigneeEntityID },
        { Name: 'AssigneeRecordID', Value: assigneeRecordID },
        { Name: 'AssigneePersonID', Value: assigneeRecordID },
        { Name: 'AssigneeName', Value: assigneeName },
        { Name: 'Async', Value: 'true' },
    ];
}

// ---------------------------------------------------------------------------
// Comment Notifications
// ---------------------------------------------------------------------------

/**
 * When a NEW comment is created on a task, notify all assignees
 * except the comment author via `NotificationEngine` ('Task Comment').
 * Exported for unit testing.
 */
export async function handleCommentSave(event: BaseEntityEvent): Promise<void> {
    if (event.saveSubType !== 'create') {
        return;
    }

    const comment = event.baseEntity as mjBizAppsTasksTaskCommentEntity | undefined;
    if (!comment) return;
    const contextUser = comment.ContextCurrentUser;
    if (!contextUser) return;

    const taskID = comment.TaskID;
    const authorPersonID = comment.PersonID;
    const content = comment.Content ?? '';
    if (!taskID || !IsValidUUID(taskID)) return;

    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
    const previewMax = limits.Briefing.NotificationPreviewMaxChars;
    const preview = content.length > previewMax ? content.substring(0, previewMax) + '...' : content;

    const rv = new RunView();
    const taskResult = await rv.RunView<{ Name: string }>(
        {
            EntityName: TASKS_ENTITY,
            ExtraFilter: `ID=${GuidLiteral(taskID, 'TaskID')}`,
            ResultType: 'simple',
            MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
        },
        contextUser,
    );
    const taskName = taskResult?.Results?.[0]?.Name ?? 'a task';

    const authorName = (authorPersonID ? await getPersonName(authorPersonID, contextUser) : null) ?? 'Someone';

    const allUserIDs = await getTaskAssigneeUserIDs(taskID, contextUser);
    const authorUserID = authorPersonID ? await getPersonUserID(authorPersonID, contextUser) : null;
    const notifyUserIDs = allUserIDs.filter((id) => !UUIDsEqual(id, authorUserID));

    if (notifyUserIDs.length === 0) return;

    const message = `${authorName} commented: "${preview}"`;
    const sent = await sendTaskNotifications(
        notifyUserIDs,
        {
            TypeName: TASK_COMMENT_NOTIFICATION_TYPE,
            Title: `Comment on: ${taskName}`,
            Message: message,
            Priority: 'Normal',
            NeedsAction: false,
            ResourceEntityName: TASKS_ENTITY,
            ResourceRecordID: taskID,
            ResourceConfiguration: {
                type: 'record',
                entity: TASKS_ENTITY,
                recordId: taskID,
                commentId: comment.ID ?? null,
            },
            TemplateData: {
                taskName,
                authorName,
                preview,
                message,
            },
        },
        contextUser,
    );
    LogStatus(`[BizAppsTasks] Sent comment notification for "${taskName}" to ${sent} of ${notifyUserIDs.length} assignee(s)`);
}

// ---------------------------------------------------------------------------
// TaskType Action Invocation (OnAssign)
// ---------------------------------------------------------------------------

/**
 * Looks up the TaskType for a task entity and invokes the specified action
 * FK column if it has a value.
 *
 * Post-commit and non-blocking: the action's result is consumed and logged on
 * failure, and a failed action does NOT roll back the assignment that triggered it.
 */
async function invokeTaskTypeAction(
    task: mjBizAppsTasksTaskEntity,
    actionColumn: TaskTypeActionColumn,
    contextUser: UserInfo,
    extraParams: ActionHookInput[] = [],
): Promise<ActionHookResult> {
    const typeID = task.TypeID;
    if (!typeID || !IsValidUUID(typeID)) return { Invoked: false };

    const rv = new RunView();
    const typeResult = await rv.RunView<Record<TaskTypeActionColumn, string | null>>(
        {
            EntityName: TASK_TYPES_ENTITY,
            ExtraFilter: `ID=${GuidLiteral(typeID, 'TypeID')}`,
            ResultType: 'simple',
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
        },
        contextUser,
    );

    const taskType = typeResult?.Results?.[0];
    if (!taskType) return { Invoked: false };

    const actionID = taskType[actionColumn];
    if (!actionID) return { Invoked: false };

    const taskName = task.Name;
    try {
        await ActionEngineServer.Instance.Config(false, contextUser);
        const action = ActionEngineServer.Instance.Actions.find((a) => UUIDsEqual(a.ID, actionID));
        if (!action) {
            const msg = `Action ${actionID} not found for TaskType ${actionColumn}`;
            LogError(`[BizAppsTasks] ${msg}`);
            return { Invoked: false, Message: msg };
        }

        const result = await ActionEngineServer.Instance.RunAction({
            Action: action,
            ContextUser: contextUser,
            Params: [
                { Name: 'TaskID', Value: task.ID, Type: 'Input' },
                { Name: 'TaskName', Value: taskName, Type: 'Input' },
                { Name: 'Status', Value: task.Status, Type: 'Input' },
                { Name: 'TaskTypeID', Value: typeID, Type: 'Input' },
                ...extraParams.map((p) => ({ ...p, Type: 'Input' as const })),
            ],
            Filters: [],
        });

        return interpretActionHookResult(result, actionColumn, taskName);
    } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        LogError(`[BizAppsTasks] Failed to invoke ${actionColumn}: ${msg}`);
        return { Invoked: true, Success: false, Message: msg };
    }
}

/**
 * Consumes an action's RunAction result: captures Success/Message and logs the
 * outcome (success via LogStatus, failure loudly via LogError). Post-commit and
 * non-blocking — a failed action does NOT roll back the task transition.
 *
 * Exported for unit testing the result-capture branch (issue #8, item 2).
 */
export function interpretActionHookResult(
    result: { Success?: boolean; Message?: string } | null | undefined,
    actionColumn: TaskTypeActionColumn,
    taskName: string,
): ActionHookResult {
    const success = result?.Success === true;
    const message = result?.Message ?? undefined;

    if (success) {
        LogStatus(`[BizAppsTasks] Invoked ${actionColumn} action for task "${taskName}"`);
    } else {
        LogError(`[BizAppsTasks] ${actionColumn} action for task "${taskName}" reported failure: ${message ?? 'no message'}`);
    }
    return { Invoked: true, Success: success, Message: message };
}

/**
 * Convenience wrapper: loads a task by ID, then invokes a TaskType action.
 */
async function invokeTaskTypeActionByTaskID(
    taskID: string,
    actionColumn: TaskTypeActionColumn,
    contextUser: UserInfo,
    extraParams: ActionHookInput[] = [],
): Promise<void> {
    if (!IsValidUUID(taskID)) return;
    const rv = new RunView();
    const result = await rv.RunView<mjBizAppsTasksTaskEntity>(
        {
            EntityName: TASKS_ENTITY,
            ExtraFilter: `ID=${GuidLiteral(taskID, 'TaskID')}`,
            ResultType: 'entity_object',
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
        },
        contextUser,
    );
    const task = result?.Results?.[0];
    if (task) {
        await invokeTaskTypeAction(task, actionColumn, contextUser, extraParams);
    }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/**
 * Returns MJ UserIDs for everyone assigned to a task, each once: the active holders of an assigned
 * MJ role, and the linked users of assigned people.
 */
async function getTaskAssigneeUserIDs(taskID: string, contextUser: UserInfo): Promise<string[]> {
    if (!IsValidUUID(taskID)) return [];
    const rv = new RunView();

    const assignments = await rv.RunView<{ AssigneeEntityID: string | null; AssigneeRecordID: string }>(
        {
            EntityName: TASK_ASSIGNMENTS_ENTITY,
            ExtraFilter: `TaskID=${GuidLiteral(taskID, 'TaskID')}`,
            ResultType: 'simple',
        },
        contextUser,
    );

    if (!assignments?.Success || assignments.Results.length === 0) {
        return [];
    }

    const roleIDs = assignments.Results.filter((a) => IsRoleEntityID(a.AssigneeEntityID)).map((a) => a.AssigneeRecordID);
    const personIDs = assignments.Results
        .filter((a) => !IsRoleEntityID(a.AssigneeEntityID) && !isAIAgentEntityID(a.AssigneeEntityID))
        .map((a) => a.AssigneeRecordID);
    const roleUserIDs = await getRoleAssigneeUserIDs(taskID, roleIDs, contextUser);
    const personUserIDs = await getPersonAssigneeUserIDs(taskID, personIDs, contextUser);
    return uniqueUserIDs([...roleUserIDs, ...personUserIDs]);
}

/** The active holders of the task's assigned MJ roles; empty, and logged, when the lookup fails. */
async function getRoleAssigneeUserIDs(taskID: string, mjRoleIDs: string[], contextUser: UserInfo): Promise<string[]> {
    if (mjRoleIDs.length === 0) return [];
    try {
        return await ResolveUserIDsForRoles(mjRoleIDs, contextUser);
    } catch (err) {
        LogError(`[BizAppsTasks] Could not resolve the members of task ${taskID}'s assigned roles: ${errorText(err)}`);
        return [];
    }
}

/** Each user ID once, compared case-insensitively. */
function uniqueUserIDs(userIDs: string[]): string[] {
    const seen = new Map<string, string>();
    for (const id of userIDs) {
        if (!seen.has(id.toLowerCase())) seen.set(id.toLowerCase(), id);
    }
    return [...seen.values()];
}

/** MJ UserIDs of the assigned people (see ResolveUserIDsForPeople); empty, and logged, when the lookup fails. */
async function getPersonAssigneeUserIDs(taskID: string, personIDs: string[], contextUser: UserInfo): Promise<string[]> {
    // AssigneeRecordID is free text (NVARCHAR, no FK); filter out non-UUIDs with logging before lookup.
    const validPersonIDs = personIDs.filter((id) => {
        if (IsValidUUID(id)) return true;
        LogError(`[BizAppsTasks] Skipping non-UUID AssigneeRecordID '${id}' on assignment for task ${taskID} — excluded from person lookup`);
        return false;
    });
    if (validPersonIDs.length === 0) return [];
    try {
        return [...(await ResolveUserIDsForPeople(validPersonIDs, Metadata.Provider, contextUser)).values()];
    } catch (error) {
        LogError(`[Tasks] Could not resolve the users of task ${taskID}'s assignees: ${errorText(error)}`);
        return [];
    }
}

/**
 * Resolves a PersonID to its MJ UserID (if any): the user's People link, else People.LinkedUserID.
 */
async function getPersonUserID(personID: string, contextUser: UserInfo): Promise<string | null> {
    // personID may originate from free-text AssigneeRecordID — validate before lookup.
    if (!personID || !IsValidUUID(personID)) {
        LogError(`[BizAppsTasks] Skipping non-UUID person ID '${personID}' — excluded from linked-user lookup`);
        return null;
    }
    try {
        return await ResolveUserIDForPerson(personID, Metadata.Provider, contextUser);
    } catch (error) {
        LogError(`[Tasks] Could not resolve the user of person ${personID}: ${errorText(error)}`);
        return null;
    }
}

function errorText(error: unknown): string {
    return error instanceof Error ? error.message : String(error);
}

/**
 * Resolves a PersonID to their display name.
 * Non-UUID values (such as a free-text polymorphic AssigneeRecordID) return null without
 * touching SQL so callers such as OnAssign hook dispatch can proceed safely.
 */
async function getPersonName(personID: string, contextUser: UserInfo): Promise<string | null> {
    if (!personID || !IsValidUUID(personID)) {
        LogError(`[BizAppsTasks] Skipping non-UUID person ID '${personID}' — excluded from person name lookup`);
        return null;
    }
    const rv = new RunView();
    const result = await rv.RunView<{ FirstName: string; LastName: string }>(
        {
            EntityName: 'MJ_BizApps_Common: People',
            ExtraFilter: `ID=${GuidLiteral(personID, 'PersonID')}`,
            Fields: ['ID', 'FirstName', 'LastName'],
            ResultType: 'simple',
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
        },
        contextUser,
    );

    const p = result?.Results?.[0];
    return p ? `${p.FirstName} ${p.LastName}` : null;
}

/**
 * Formats a Date to a readable string like "Mar 12, 2026"
 */
function formatDate(date: Date): string {
    if (!(date instanceof Date) || isNaN(date.getTime())) {
        return 'TBD';
    }
    return date.toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
    });
}
