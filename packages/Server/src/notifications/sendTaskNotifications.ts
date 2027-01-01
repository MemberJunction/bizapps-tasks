/**
 * Sends task notifications through MJ's NotificationEngine, so each one carries a
 * notification type and the recipient's preferences for that type (in-app, email) apply.
 *
 * Also handles auto-stamping `ActionCompletedAt` on open action-needed `MJ: User Notifications`
 * rows when a task or approval decision settles so items immediately leave Unified Inbox's
 * "Needs you" group for every assignee/approver.
 *
 * Best-effort and never thrown: a task notification runs after the task change it reports
 * has been saved, so a failed send is logged and the caller carries on.
 */
import {
    LogError,
    Metadata,
    RunView,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import { UserInfoEngine, type MJUserNotificationEntity } from '@memberjunction/core-entities';
import { EscapeSQLString, IsValidUUID } from '@memberjunction/global';
import { NotificationEngine, type SendNotificationParams } from '@memberjunction/notifications';
import { UserCache } from '@memberjunction/sqlserver-dataprovider';

/** `MJ: User Notification Types` record shipped in this app's `metadata/notification-types/`. */
export const TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE = 'Task Approval Requested';

/** `MJ: User Notification Types` record shipped in this app's `metadata/notification-types/`. */
export const TASK_BLOCKED_NOTIFICATION_TYPE = 'Task Blocked';

/** `MJ: User Notification Types` record shipped in this app's `metadata/notification-types/`. */
export const TASK_COMMENT_NOTIFICATION_TYPE = 'Task Comment';

/** `MJ: User Notification Types` record shipped in this app's `metadata/notification-types/`. */
export const TASK_COMPLETED_NOTIFICATION_TYPE = 'Task Completed';

/** `MJ: User Notification Types` record shipped in this app's `metadata/notification-types/`. */
export const TASK_OVERDUE_NOTIFICATION_TYPE = 'Task Overdue';

/** `MJ: User Notification Types` record that MJ core ships; reused rather than duplicated here. */
export const TASK_ASSIGNMENT_NOTIFICATION_TYPE = 'Task Assignment';

/** Seeded `MJ: Applications` ID for the Tasks OpenApp (`metadata/applications/.tasks-application.json`). */
export const TASKS_APPLICATION_ID = '22541055-8ED4-4850-8ACD-E5EE1887B15B';

/** Notification types whose open rows represent pending user actions cleared when the task settles. */
const ACTION_NEEDED_TASK_NOTIFICATION_TYPES = new Set([
    TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE.toLowerCase(),
    TASK_ASSIGNMENT_NOTIFICATION_TYPE.toLowerCase(),
    TASK_OVERDUE_NOTIFICATION_TYPE.toLowerCase(),
    TASK_BLOCKED_NOTIFICATION_TYPE.toLowerCase(),
]);

/** Semantic priority levels aligned with Edge 10 `UserNotification.Priority`. */
export type TaskNotificationPriority = 'Low' | 'Normal' | 'High';

/** Values the type's email template renders. */
export type TaskNotificationTemplateData = Record<string, string | boolean | null>;

/** Forward-compatible entity projection for Edge 10's `MJUserNotificationEntity.ActionCompletedAt` accessor. */
type ActionCompletableNotification = MJUserNotificationEntity & {
    ActionCompletedAt?: Date | null;
};

/** Forward-compatible params surface carrying Edge 10 fields cleanly on both 6.3.0-edge.x and 6.3.0-edge.10+. */
interface ExtendedSendNotificationParams extends SendNotificationParams {
    priority?: TaskNotificationPriority;
    needsAction?: boolean;
    sourceApplicationId?: string;
}

/** One notification, sent alike to every recipient. */
export interface TaskNotification {
    /** Name of the `MJ: User Notification Types` record. */
    TypeName: string;
    /**
     * Optional fallback notification type (e.g. `'Task Assignment'`) used if `TypeName`
     * has not yet been seeded on a pre-Edge-10 host so approvers never silently miss alerts.
     */
    FallbackTypeName?: string;
    /** In-app title, and the email subject. */
    Title: string;
    /** In-app message. */
    Message: string;
    /** Data for the type's email template. */
    TemplateData: TaskNotificationTemplateData;
    /** Optional semantic priority override (`Low` | `Normal` | `High`). */
    Priority?: TaskNotificationPriority;
    /** Whether this notification requires explicit user action (`Needs you`). */
    NeedsAction?: boolean;
    /** Optional source entity name for deep linking (e.g. `'MJ_BizApps_Tasks: Tasks'`). */
    ResourceEntityName?: string;
    /** Optional source record ID for deep linking & `ActionCompletedAt` sync. */
    ResourceRecordID?: string;
    /** Optional structured navigation/card payload serialized to `ResourceConfiguration`. */
    ResourceConfiguration?: Record<string, unknown>;
    /** Optional originating `MJ: Applications` ID (defaults to Tasks app ID). */
    SourceApplicationID?: string;
}

/**
 * Sends `notification` to each user. Returns how many sends the engine accepted.
 * Never throws; every failure is one log line naming the type and the user.
 */
export async function sendTaskNotifications(
    userIDs: string[],
    notification: TaskNotification,
    contextUser: UserInfo,
): Promise<number> {
    if (userIDs.length === 0) {
        return 0;
    }
    if (!(await configureEngine(notification.TypeName, contextUser))) {
        return 0;
    }
    const sent = await Promise.all(userIDs.map((userID) => sendToUser(userID, notification, contextUser)));
    return sent.filter(Boolean).length;
}

/**
 * Stamps `ActionCompletedAt = now` on open action-needed `MJ: User Notifications` referencing `taskID`
 * (`ResourceRecordID = '<taskID>' AND ActionCompletedAt IS NULL` scoped to action-needed task notification
 * types) under the MJ system user (matching Wave 1's `agentRequestNotificationHandler`) so settled tasks
 * and approval decisions clear from Unified Inbox's `Needs you` section for every assignee/approver
 * regardless of per-user RLS — without touching FYI notifications (`Task Completed`, `Task Comment`).
 *
 * Safely checks whether the host schema includes `ActionCompletedAt` before querying so it
 * remains a clean no-op on pre-Edge-10 schemas and lights up automatically on Edge 10+.
 */
export async function StampTaskActionNotificationsCompleted(
    taskID: string,
    contextUser: UserInfo,
    provider?: IMetadataProvider,
): Promise<number> {
    if (!taskID || !IsValidUUID(taskID)) {
        return 0;
    }
    try {
        const mdProvider = provider ?? Metadata.Provider;
        const notifEntity =
            typeof mdProvider?.EntityByName === 'function'
                ? mdProvider.EntityByName('MJ: User Notifications')
                : undefined;
        const hasActionCompletedField = Boolean(
            notifEntity?.Fields?.some((f) => f.Name.toLowerCase() === 'actioncompletedat'),
        );
        if (!hasActionCompletedField) {
            return 0;
        }

        const effectiveUser = resolveSystemOrContextUser(contextUser);
        const actionTypeClause = buildActionNeededTypeFilter();
        const rv = provider ? RunView.FromMetadataProvider(provider) : new RunView();
        const res = await rv.RunView<MJUserNotificationEntity>(
            {
                EntityName: 'MJ: User Notifications',
                ExtraFilter: `ResourceRecordID='${EscapeSQLString(taskID)}' AND ActionCompletedAt IS NULL${actionTypeClause}`,
                ResultType: 'entity_object',
            },
            effectiveUser,
        );
        if (!res?.Success) {
            LogError(
                `[BizAppsTasks] Failed to load open notifications for task ${taskID}: ${res?.ErrorMessage ?? 'unknown error'}`,
            );
            return 0;
        }
        const now = new Date();
        let stamped = 0;
        for (const row of res.Results ?? []) {
            const target = row as ActionCompletableNotification;
            target.ActionCompletedAt = now;
            const saved = await row.Save();
            if (saved) {
                stamped++;
            } else {
                LogError(
                    `[BizAppsTasks] Failed to stamp ActionCompletedAt on notification ${row.ID}: ${row.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
        }
        return stamped;
    } catch (err) {
        LogError(`[BizAppsTasks] Failed to stamp ActionCompletedAt for task ${taskID}: ${errorText(err)}`);
        return 0;
    }
}

function resolveSystemOrContextUser(contextUser: UserInfo): UserInfo {
    try {
        const systemUser =
            typeof UserCache?.Instance?.GetSystemUser === 'function'
                ? UserCache.Instance.GetSystemUser()
                : undefined;
        return systemUser ?? contextUser;
    } catch {
        return contextUser;
    }
}

function buildActionNeededTypeFilter(): string {
    try {
        const types = UserInfoEngine?.Instance?.NotificationTypes ?? [];
        const matchingIds = types
            .filter((t) => Boolean(t.Name && ACTION_NEEDED_TASK_NOTIFICATION_TYPES.has(t.Name.trim().toLowerCase())))
            .map((t) => t.ID)
            .filter((id): id is string => Boolean(id && IsValidUUID(id)));
        if (matchingIds.length > 0) {
            const quoted = matchingIds.map((id) => `'${EscapeSQLString(id)}'`).join(',');
            return ` AND NotificationTypeID IN (${quoted})`;
        }
    } catch {
        // Fall back to NeedsAction = 1 when UserInfoEngine has not been configured yet.
    }
    return ' AND NeedsAction = 1';
}

async function configureEngine(typeName: string, contextUser: UserInfo): Promise<boolean> {
    try {
        await NotificationEngine.Instance.Config(false, contextUser);
        return true;
    } catch (err) {
        LogError(`[BizAppsTasks] Could not load the notification engine; no "${typeName}" notifications sent: ${errorText(err)}`);
        return false;
    }
}

function buildSendParams(userID: string, notification: TaskNotification, typeName: string): ExtendedSendNotificationParams {
    return {
        userId: userID,
        typeNameOrId: typeName,
        title: notification.Title,
        message: notification.Message,
        templateData: notification.TemplateData,
        sourceApplicationId: notification.SourceApplicationID ?? TASKS_APPLICATION_ID,
        ...(notification.ResourceEntityName !== undefined
            ? { resourceEntityName: notification.ResourceEntityName }
            : {}),
        ...(notification.ResourceRecordID !== undefined
            ? { resourceRecordId: notification.ResourceRecordID }
            : {}),
        ...(notification.ResourceConfiguration !== undefined
            ? { resourceConfiguration: notification.ResourceConfiguration }
            : {}),
        ...(notification.Priority !== undefined ? { priority: notification.Priority } : {}),
        ...(notification.NeedsAction !== undefined ? { needsAction: notification.NeedsAction } : {}),
    };
}

function isMissingTypeError(errors: string[] | undefined): boolean {
    if (!errors || errors.length === 0) return false;
    return errors.some((e) => /notification type.*not found/i.test(e));
}

async function sendToUser(userID: string, notification: TaskNotification, contextUser: UserInfo): Promise<boolean> {
    try {
        const result = await NotificationEngine.Instance.SendNotification(
            buildSendParams(userID, notification, notification.TypeName),
            contextUser,
        );
        if (!result.success) {
            if (notification.FallbackTypeName && isMissingTypeError(result.errors)) {
                const fallbackResult = await NotificationEngine.Instance.SendNotification(
                    buildSendParams(userID, notification, notification.FallbackTypeName),
                    contextUser,
                );
                if (fallbackResult.success) {
                    return true;
                }
                const fbReason = (fallbackResult.errors ?? []).join('; ') || 'no reason given';
                LogError(
                    `[BizAppsTasks] "${notification.TypeName}" (and fallback "${notification.FallbackTypeName}") notification to user ${userID} was not sent: ${fbReason}`,
                );
                return false;
            }
            const reason = (result.errors ?? []).join('; ') || 'no reason given';
            LogError(`[BizAppsTasks] "${notification.TypeName}" notification to user ${userID} was not sent: ${reason}`);
            return false;
        }
        return true;
    } catch (err) {
        LogError(`[BizAppsTasks] "${notification.TypeName}" notification to user ${userID} failed: ${errorText(err)}`);
        return false;
    }
}

function errorText(err: unknown): string {
    return err instanceof Error ? err.message : String(err);
}
