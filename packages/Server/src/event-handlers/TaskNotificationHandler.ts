/**
 * BizAppsTasks Notification Handler
 *
 * Subscribes to MJGlobal entity events and creates notifications
 * (MJ: User Notifications) for key task events:
 *
 * - Task assigned → notify the assignee, or every active holder when the assignee is an MJ role ('Task Assignment' type, through NotificationEngine), plus invoke TaskType.OnAssignActionID
 * - Task completed → notify all assignees ('Task Completed' type, through NotificationEngine)
 * - Task status changed to Blocked → notify all assignees
 * - Task comment created → notify all assignees except the commenter
 * - OnAssign TaskType action hook → invoked when a new assignment is created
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
import type { MJUserNotificationEntity } from '@memberjunction/core-entities';
import { ActionEngineServer } from '@memberjunction/actions';
import { IsValidUUID, MJEventType, MJGlobal, MJEvent, UUIDsEqual } from '@memberjunction/global';
import { Subscription } from 'rxjs';
import { ResolveUserIDForPerson, ResolveUserIDsForPeople } from '@mj-biz-apps/common-entities';
import { GuidLiteral, TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import {
    mjBizAppsTasksTaskEntity,
    type mjBizAppsTasksTaskAssignmentEntity,
    type mjBizAppsTasksTaskCommentEntity,
} from '@mj-biz-apps/tasks-entities';
import { IsRoleEntityID, ResolveUserIDsForRoles, RoleName } from '../role-assignees.js';
import { SettleHumanAsksForTask } from '../workflow/workflow-step-completion.js';
import {
    sendTaskNotifications,
    TASK_ASSIGNMENT_NOTIFICATION_TYPE,
    TASK_COMPLETED_NOTIFICATION_TYPE,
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
const AI_AGENTS_ENTITY = 'MJ: AI Agents';

function isAIAgentEntityID(entityID: string | null | undefined): boolean {
    if (!entityID) return false;
    const provider = Metadata.Provider;
    const entity =
        typeof provider?.EntityByName === 'function'
            ? provider.EntityByName(AI_AGENTS_ENTITY)
            : provider?.Entities?.find((e) => e.Name === AI_AGENTS_ENTITY);
    return Boolean(entity && UUIDsEqual(entity.ID, entityID));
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

export function handleEntityEvent(event: BaseEntityEvent): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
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
// Task Notifications (status changes)
// ---------------------------------------------------------------------------

/**
 * When a task is saved:
 * - If completed → notify all assignees: "Task Completed: {name}"
 * - If blocked → notify all assignees: "Task Blocked: {name}"
 * - If newly created → no notification (assignment creation handles that)
 *
 * Notification-only: lifecycle action hook dispatch (OnComplete/OnCancel/OnReject)
 * lives in TaskEntityServer, which fires on the status transition. Invoking hooks
 * here as well would double-fire them and replay them on later edits.
 */
async function handleTaskSave(event: BaseEntityEvent): Promise<void> {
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

    if (status === 'Completed') {
        const userIDs = await getTaskAssigneeUserIDs(taskID, contextUser);
        if (userIDs.length > 0) {
            const message = `"${taskName}" has been marked as completed.`;
            const sent = await sendTaskNotifications(userIDs, {
                TypeName: TASK_COMPLETED_NOTIFICATION_TYPE,
                Title: `Task Completed: ${taskName}`,
                Message: message,
                TemplateData: { taskName, message },
            }, contextUser);
            LogStatus(`[BizAppsTasks] Sent completion notification for "${taskName}" to ${sent} of ${userIDs.length} assignee(s)`);
        }
        // OnComplete action dispatch intentionally NOT here — TaskEntityServer owns it.
    }

    if (status === 'Blocked') {
        const blockedReason = task.BlockedReason;
        const userIDs = await getTaskAssigneeUserIDs(taskID, contextUser);
        if (userIDs.length > 0) {
            const reasonStr = blockedReason ? ` Reason: ${blockedReason}` : '';
            await createNotificationsForUsers(
                userIDs,
                `Task Blocked: ${taskName}`,
                `"${taskName}" has been blocked.${reasonStr}`,
                contextUser
            );
            LogStatus(`[BizAppsTasks] Sent blocked notification for "${taskName}" to ${userIDs.length} assignee(s)`);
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
 * "You've been assigned: {task name}"
 *
 * Also invokes the OnAssign action if configured on the task's TaskType, passing the
 * assignee's Person ID and name, whether or not the assignee has a linked MJ user.
 *
 * Exported for unit testing.
 */
export async function handleAssignmentSave(event: BaseEntityEvent): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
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
 * Sends the "You've been assigned" notification to the assignee's linked MJ user, if any.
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
 * Sends the "You've been assigned" notification to each user. `viaRoleName` names the MJ role the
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
    const taskResult = await rv.RunView<{ Name: string; Priority: mjBizAppsTasksTaskEntity['Priority']; DueAt: string | null }>({
        EntityName: TASKS_ENTITY,
        ExtraFilter: `ID=${GuidLiteral(taskID, 'TaskID')}`,
        ResultType: 'simple',
        MaxRows: singleRowMax,
    }, contextUser);

    const task = taskResult?.Results?.[0];
    if (!task) return;

    const taskName = task.Name;
    const priority = task.Priority;
    const dueAt = task.DueAt ? formatDate(new Date(task.DueAt)) : null;
    const dueStr = dueAt ? ` Due: ${dueAt}.` : '';

    let roleStr = '';
    if (roleID && IsValidUUID(roleID)) {
        const roleResult = await new RunView().RunView<{ Name: string }>({
            EntityName: 'MJ_BizApps_Tasks: Task Roles',
            ExtraFilter: `ID=${GuidLiteral(roleID, 'RoleID')}`,
            ResultType: 'simple',
            MaxRows: singleRowMax,
        }, contextUser);
        const roleName = roleResult?.Results?.[0]?.Name;
        if (roleName) roleStr = ` Role: ${roleName}.`;
    }

    const assignedStr = viaRoleName
        ? `"${taskName}" has been assigned to the ${viaRoleName} role, which you hold.`
        : `You've been assigned to "${taskName}".`;
    const message = `${assignedStr} Priority: ${priority}.${roleStr}${dueStr}`;
    const sent = await sendTaskNotifications(userIDs, {
        TypeName: TASK_ASSIGNMENT_NOTIFICATION_TYPE,
        Title: `Task Assigned: ${taskName}`,
        Message: message,
        TemplateData: { taskName, message, priority, dueDate: dueAt },
    }, contextUser);
    LogStatus(`[BizAppsTasks] Sent assignment notification for "${taskName}" to ${sent} of ${userIDs.length} user(s)`);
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
 * except the comment author.
 */
async function handleCommentSave(event: BaseEntityEvent): Promise<void> {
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
    const taskResult = await rv.RunView<{ Name: string }>({
        EntityName: TASKS_ENTITY,
        ExtraFilter: `ID=${GuidLiteral(taskID, 'TaskID')}`,
        ResultType: 'simple',
        MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
    }, contextUser);
    const taskName = taskResult?.Results?.[0]?.Name ?? 'a task';

    const authorName = (authorPersonID ? await getPersonName(authorPersonID, contextUser) : null) ?? 'Someone';

    const allUserIDs = await getTaskAssigneeUserIDs(taskID, contextUser);
    const authorUserID = authorPersonID ? await getPersonUserID(authorPersonID, contextUser) : null;
    const notifyUserIDs = allUserIDs.filter(id => !UUIDsEqual(id, authorUserID));

    if (notifyUserIDs.length === 0) return;

    await createNotificationsForUsers(
        notifyUserIDs,
        `Comment on: ${taskName}`,
        `${authorName} commented: "${preview}"`,
        contextUser
    );
    LogStatus(`[BizAppsTasks] Sent comment notification for "${taskName}" to ${notifyUserIDs.length} assignee(s)`);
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
    const typeResult = await rv.RunView<Record<TaskTypeActionColumn, string | null>>({
        EntityName: 'MJ_BizApps_Tasks: Task Types',
        ExtraFilter: `ID=${GuidLiteral(typeID, 'TypeID')}`,
        ResultType: 'simple',
        MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
    }, contextUser);

    const taskType = typeResult?.Results?.[0];
    if (!taskType) return { Invoked: false };

    const actionID = taskType[actionColumn];
    if (!actionID) return { Invoked: false };

    const taskName = task.Name;
    try {
        await ActionEngineServer.Instance.Config(false, contextUser);
        const action = ActionEngineServer.Instance.Actions.find(a => UUIDsEqual(a.ID, actionID));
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
export function interpretActionHookResult(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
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
    const result = await rv.RunView<mjBizAppsTasksTaskEntity>({
        EntityName: TASKS_ENTITY,
        ExtraFilter: `ID=${GuidLiteral(taskID, 'TaskID')}`,
        ResultType: 'entity_object',
        MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
    }, contextUser);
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

    const assignments = await rv.RunView<{ AssigneeEntityID: string | null; AssigneeRecordID: string }>({
        EntityName: TASK_ASSIGNMENTS_ENTITY,
        ExtraFilter: `TaskID=${GuidLiteral(taskID, 'TaskID')}`,
        ResultType: 'simple',
    }, contextUser);

    if (!assignments?.Success || assignments.Results.length === 0) {
        return [];
    }

    const roleIDs = assignments.Results.filter(a => IsRoleEntityID(a.AssigneeEntityID)).map(a => a.AssigneeRecordID);
    const personIDs = assignments.Results
        .filter(a => !IsRoleEntityID(a.AssigneeEntityID) && !isAIAgentEntityID(a.AssigneeEntityID))
        .map(a => a.AssigneeRecordID);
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
    const result = await rv.RunView<{ FirstName: string; LastName: string }>({
        EntityName: 'MJ_BizApps_Common: People',
        ExtraFilter: `ID=${GuidLiteral(personID, 'PersonID')}`,
        Fields: ['ID', 'FirstName', 'LastName'],
        ResultType: 'simple',
        MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
    }, contextUser);

    const p = result?.Results?.[0];
    return p ? `${p.FirstName} ${p.LastName}` : null;
}

/**
 * Creates an untyped in-app notification for each UserID in the list. Used for the blocked
 * and comment notices, which have no notification type yet; completion and assignment go
 * through {@link sendTaskNotifications}.
 */
async function createNotificationsForUsers(
    userIDs: string[],
    title: string,
    message: string,
    contextUser: UserInfo
): Promise<void> {
    const md = new Metadata();

    const saves = userIDs.map(async (userID) => {
        const notification = await md.GetEntityObject<MJUserNotificationEntity>(
            'MJ: User Notifications',
            contextUser
        );
        notification.NewRecord();
        notification.UserID = userID;
        notification.Title = title;
        notification.Message = message;
        notification.Unread = true;

        const saved = await notification.Save();
        if (!saved) {
            LogError(`[BizAppsTasks] Failed to save notification for user ${userID}: ${notification.LatestResult?.CompleteMessage ?? 'unknown error'}`);
        }
    });

    await Promise.all(saves);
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
