/**
 * Framework-agnostic L0 Notification Card Driver for `TaskApprovalNotificationCard`.
 *
 * Implements the exact Wave 1 `@memberjunction/notifications-core` `BaseNotificationCardDriver`
 * contract (`DriverKey`, `CanRender`, `BuildCardModel`, `ResolveAction`) while delegating
 * domain-specific summary enrichment to {@link TaskApprovalDetailPluginRegistry} so every
 * BizApp delegating approvals to `bizapps-tasks` renders rich domain context in Unified Inbox
 * across Angular Explorer, React, Desktop, and Mobile.
 */
import { MJGlobal, StampClassName } from '@memberjunction/global';
import { TasksLimitsResolver } from '../config/TasksLimits.js';
import {
    DefaultTaskApprovalDetailPluginRegistry,
    ParseTaskApprovalNotificationConfig,
    formatEntityDisplayName,
    type TaskApprovalBadgeTone,
    type TaskApprovalDetailContext,
    type TaskApprovalDetailPluginRegistry,
    type TaskApprovalNavigationIntent,
} from './task-approval-detail-plugin.js';

/** Canonical `MJ: User Notification Types.CardDriverClass` key for approval tasks. */
export const TASK_APPROVAL_CARD_DRIVER_KEY = 'TaskApprovalNotificationCard';

/** Canonical unminified base class name matching `@memberjunction/notifications-core`'s `BaseNotificationCardDriver`. */
export const CORE_NOTIFICATION_CARD_DRIVER_BASE_CLASS = 'BaseNotificationCardDriver';

export type TaskApprovalNotificationPriority = 'Low' | 'Normal' | 'High';

/** Structural L0 projection matching `@memberjunction/notifications-core`'s `NotificationFeedRecord`. */
export interface TaskApprovalNotificationFeedRecord {
    ID: string;
    UserID: string;
    Title: string | null;
    Message: string | null;
    Unread: boolean;
    ReadAt: string | null;
    CreatedAt: string;
    UpdatedAt: string | null;
    Priority: TaskApprovalNotificationPriority;
    EffectivePriority: TaskApprovalNotificationPriority;
    NeedsAction: boolean;
    ActionCompletedAt: string | null;
    NotificationTypeID: string | null;
    NotificationTypeName: string | null;
    NotificationTypeIcon: string | null;
    NotificationTypeColor: string | null;
    CardDriverClass: string | null;
    ResourceTypeID: string | null;
    ResourceTypeName: string | null;
    ResourceRecordID: string | null;
    ResourceConfiguration: string | null;
    SourceApplicationID: string | null;
    SourceApplicationName: string | null;
    SourceAgentID: string | null;
    SourceAgentName: string | null;
    SourceConversationDetailID: string | null;
    SourceInboxMessageID: string | null;
}

/** Structural match to `@memberjunction/notifications-core`'s `NotificationResolvedBanner`. */
export interface TaskApprovalResolvedBanner {
    Status: 'completed' | 'approved' | 'rejected' | 'responded' | 'canceled' | 'expired';
    Label: string;
    ResolvedByName: string | null;
    ResolvedAt: string | null;
    FallbackRoute: string | null;
    FallbackLabel: string | null;
}

/** Structural match to `@memberjunction/notifications-core`'s `NotificationCardAction`. */
export interface TaskApprovalCardAction {
    Key: string;
    Label: string;
    IconClass?: string;
    Variant: 'primary' | 'secondary' | 'danger' | 'ghost';
    Disabled?: boolean;
    NavigateIntent?: TaskApprovalNavigationIntent;
}

/** Structural match to `@memberjunction/notifications-core`'s `NotificationCardBadge`. */
export interface TaskApprovalCardBadge {
    Label: string;
    Tone: TaskApprovalBadgeTone;
    IconClass?: string;
}

/** Structural match to `@memberjunction/notifications-core`'s `NotificationCardModel`. */
export interface TaskApprovalNotificationCardModel {
    NotificationID: string;
    DriverKey: string;
    Title: string;
    Subtitle: string | null;
    MessageKind: 'html' | 'markdown' | 'text';
    Body: string;
    Preview: string;
    IconClass: string;
    AccentColor: string | null;
    Priority: TaskApprovalNotificationPriority;
    Bucket: 'needsYou' | 'fyi';
    IsUnread: boolean;
    ActionCompletedAt: string | null;
    RelativeTime: string;
    Badges: TaskApprovalCardBadge[];
    MetadataRows: Array<{ Label: string; Value: string }>;
    PrimaryAction: TaskApprovalCardAction | null;
    SecondaryActions: TaskApprovalCardAction[];
    ResolvedBanner: TaskApprovalResolvedBanner | null;
    AgentRequestForm?: null;
}

/** Structural match to `@memberjunction/notifications-core`'s `NotificationActionResult`. */
export interface TaskApprovalNotificationActionResult {
    Success: boolean;
    MarkActionCompleted?: boolean;
    MarkRead?: boolean;
    NavigateIntent?: TaskApprovalNavigationIntent | null;
    ToastMessage?: string | null;
    ToastStyle?: 'success' | 'info' | 'warning' | 'error';
    ErrorMessage?: string | null;
}

/** Structural match to `@memberjunction/notifications-core`'s `NotificationCardContext`. */
export interface TaskApprovalNotificationCardContext {
    NowMs?: number;
    ResolvedBanner?: TaskApprovalResolvedBanner | null;
    /**
     * True only when the host UI supplies a connected decision executor (e.g. Angular Explorer).
     * Non-connected L0/L1 hosts omit inline approve/reject buttons and guide users to open the task
     * instead of advertising actions that cannot persist a decision.
     */
    SupportsInlineDecision?: boolean;
}

/** Minimal registry contract matching `@memberjunction/notifications-core`'s `NotificationCardDriverRegistry`. */
export interface TaskApprovalCardDriverRegistryLike {
    Register(driver: TaskApprovalNotificationCardDriver): void;
}

/**
 * Runtime ClassFactory anchor matching `@memberjunction/notifications-core`'s
 * `BaseNotificationCardDriver` by unminified class name so Core discovers
 * {@link TaskApprovalNotificationCardDriver} with zero compile-time coupling to unpublished packages.
 */
export class BaseNotificationCardDriverAnchor {}
StampClassName(BaseNotificationCardDriverAnchor, CORE_NOTIFICATION_CARD_DRIVER_BASE_CLASS);

/**
 * Builds a {@link TaskApprovalDetailContext} from a Unified Inbox notification feed record.
 */
export function BuildTaskApprovalDetailContext(
    notification: TaskApprovalNotificationFeedRecord,
): TaskApprovalDetailContext {
    const config = ParseTaskApprovalNotificationConfig(
        notification.ResourceConfiguration,
        notification.ResourceRecordID,
    );
    return {
        NotificationID: notification.ID,
        TaskID: config.TaskID,
        TaskName: config.TaskName ?? notification.Title,
        TaskTypeID: config.TaskTypeID,
        TaskTypeCode: config.TaskTypeCode,
        TaskTypeName: config.TaskTypeName,
        LinkedEntityID: config.LinkedEntityID,
        LinkedEntityName: config.LinkedEntityName,
        LinkedRecordID: config.LinkedRecordID,
        LinkedRecordLabel: config.LinkedRecordLabel,
        Links: config.Links,
        Priority: config.Priority ?? notification.EffectivePriority,
        DueAt: config.DueAt,
        RequestedByName: config.RequestedByName,
        ViaRoleName: config.ViaRoleName,
        SourceAppName: config.SourceAppName ?? notification.SourceApplicationName,
        NotificationTitle: notification.Title,
        NotificationMessage: notification.Message,
        DomainPayload: config.DomainPayload,
    };
}

/**
 * Framework-agnostic L0 driver for `CardDriverClass = 'TaskApprovalNotificationCard'`.
 */
export class TaskApprovalNotificationCardDriver {
    public readonly DriverKey = TASK_APPROVAL_CARD_DRIVER_KEY;

    constructor(
        private readonly pluginRegistry: TaskApprovalDetailPluginRegistry = DefaultTaskApprovalDetailPluginRegistry,
    ) {}

    public CanRender(notification: TaskApprovalNotificationFeedRecord): boolean {
        if (
            typeof notification.CardDriverClass === 'string' &&
            notification.CardDriverClass.trim().toLowerCase() === this.DriverKey.toLowerCase()
        ) {
            return true;
        }
        if (
            typeof notification.NotificationTypeName === 'string' &&
            notification.NotificationTypeName.trim().toLowerCase() === 'task approval requested'
        ) {
            return true;
        }
        const cfg = ParseTaskApprovalNotificationConfig(
            notification.ResourceConfiguration,
            notification.ResourceRecordID,
        );
        return cfg.Type?.toLowerCase() === 'task-approval';
    }

    public BuildCardModel(
        notification: TaskApprovalNotificationFeedRecord,
        context?: TaskApprovalNotificationCardContext,
    ): TaskApprovalNotificationCardModel {
        const detailCtx = BuildTaskApprovalDetailContext(notification);
        const summary = this.pluginRegistry.BuildSummary(detailCtx);
        const resolvedBanner = context?.ResolvedBanner ?? null;
        const isResolved =
            Boolean(notification.ActionCompletedAt) ||
            resolvedBanner !== null;

        const badges: TaskApprovalCardBadge[] = [
            {
                Label: isResolved ? (resolvedBanner?.Label || 'Decided') : 'Approval needed',
                Tone: isResolved ? mapResolvedTone(resolvedBanner?.Status) : 'warning',
                IconClass: isResolved ? 'fa-solid fa-circle-check' : 'fa-solid fa-stamp',
            },
        ];

        if (summary.CategoryLabel) {
            badges.push({
                Label: summary.CategoryLabel,
                Tone: 'info',
            });
        }

        if (notification.EffectivePriority === 'High') {
            badges.push({
                Label: 'High priority',
                Tone: 'danger',
                IconClass: 'fa-solid fa-arrow-up',
            });
        }

        for (const badge of summary.Badges ?? []) {
            badges.push({ ...badge });
        }

        const metadataRows: Array<{ Label: string; Value: string }> = [];
        for (const metric of summary.Metrics ?? []) {
            metadataRows.push({ Label: metric.Label, Value: metric.Value });
        }
        for (const row of summary.MetadataRows ?? []) {
            if (!metadataRows.some((m) => m.Label.toLowerCase() === row.Label.toLowerCase())) {
                metadataRows.push({ Label: row.Label, Value: row.Value });
            }
        }
        if (detailCtx.SourceAppName && !metadataRows.some((m) => m.Label.toLowerCase() === 'app')) {
            metadataRows.push({ Label: 'App', Value: detailCtx.SourceAppName });
        }

        const primaryIntent: TaskApprovalNavigationIntent | null =
            summary.PrimaryNavigateIntent ??
            (detailCtx.LinkedEntityName && detailCtx.LinkedRecordID
                ? {
                      Kind: 'record',
                      EntityName: detailCtx.LinkedEntityName,
                      RecordID: detailCtx.LinkedRecordID,
                  }
                : detailCtx.TaskID
                  ? {
                        Kind: 'record',
                        EntityName: 'MJ_BizApps_Tasks: Tasks',
                        RecordID: detailCtx.TaskID,
                    }
                  : null);

        const primaryLabel =
            summary.PrimaryActionLabel ||
            (detailCtx.LinkedEntityName
                ? `Open ${formatEntityDisplayName(detailCtx.LinkedEntityName)}`
                : 'Open Approval Task');

        const primaryAction: TaskApprovalCardAction | null = primaryIntent
            ? {
                  Key: 'open-target',
                  Label: primaryLabel,
                  IconClass: 'fa-solid fa-arrow-up-right-from-square',
                  Variant: 'primary',
                  NavigateIntent: primaryIntent,
              }
            : null;

        const secondaryActions: TaskApprovalCardAction[] = [];
        if (!isResolved && detailCtx.TaskID && context?.SupportsInlineDecision === true) {
            secondaryActions.push({
                Key: 'approve',
                Label: summary.ApproveActionLabel || 'Approve',
                IconClass: 'fa-solid fa-check',
                Variant: 'primary',
            });
            secondaryActions.push({
                Key: 'reject',
                Label: summary.RejectActionLabel || 'Reject',
                IconClass: 'fa-solid fa-xmark',
                Variant: 'danger',
            });
        }
        if (detailCtx.TaskID && detailCtx.LinkedEntityName && detailCtx.LinkedRecordID) {
            secondaryActions.push({
                Key: 'open-task',
                Label: 'Open task',
                IconClass: 'fa-solid fa-list-check',
                Variant: 'secondary',
                NavigateIntent: {
                    Kind: 'record',
                    EntityName: 'MJ_BizApps_Tasks: Tasks',
                    RecordID: detailCtx.TaskID,
                },
            });
        }
        secondaryActions.push({
            Key: notification.Unread ? 'mark-read' : 'mark-unread',
            Label: notification.Unread ? 'Mark read' : 'Mark unread',
            IconClass: notification.Unread ? 'fa-regular fa-envelope-open' : 'fa-regular fa-envelope',
            Variant: 'ghost',
        });

        const bodyText = (summary.Description || notification.Message || '').trim();
        const previewMax = TasksLimitsResolver.Instance.GetCurrentLimits().Briefing.NotificationPreviewMaxChars;
        const preview = bodyText.length > previewMax ? `${bodyText.slice(0, previewMax)}...` : bodyText;

        return {
            NotificationID: notification.ID,
            DriverKey: this.DriverKey,
            Title: notification.Title?.trim() || detailCtx.TaskName || 'Approval Requested',
            Subtitle: summary.Subtitle || detailCtx.SourceAppName || detailCtx.TaskTypeName || 'Tasks Approval',
            MessageKind: 'text',
            Body: bodyText,
            Preview: preview,
            IconClass: summary.IconClass || notification.NotificationTypeIcon?.trim() || 'fa-solid fa-stamp',
            AccentColor: notification.NotificationTypeColor ?? '#7B1FA2',
            Priority: notification.EffectivePriority,
            Bucket: isResolved ? 'fyi' : 'needsYou',
            IsUnread: notification.Unread,
            ActionCompletedAt: notification.ActionCompletedAt,
            RelativeTime: formatRelativeTime(notification.CreatedAt, context?.NowMs),
            Badges: badges,
            MetadataRows: metadataRows,
            PrimaryAction: primaryAction,
            SecondaryActions: secondaryActions,
            ResolvedBanner: resolvedBanner,
            AgentRequestForm: null,
        };
    }

    public ResolveAction(
        actionKey: string,
        notification: TaskApprovalNotificationFeedRecord,
        _payload?: Record<string, unknown>,
    ): TaskApprovalNotificationActionResult {
        const detailCtx = BuildTaskApprovalDetailContext(notification);

        if (actionKey === 'mark-done') {
            return { Success: true, MarkActionCompleted: true, MarkRead: true };
        }
        if (actionKey === 'mark-read') {
            return { Success: true, MarkRead: true };
        }
        if (actionKey === 'mark-unread') {
            return { Success: true, MarkRead: false };
        }
        if (actionKey === 'open-task' && detailCtx.TaskID) {
            return {
                Success: true,
                MarkRead: true,
                NavigateIntent: {
                    Kind: 'record',
                    EntityName: 'MJ_BizApps_Tasks: Tasks',
                    RecordID: detailCtx.TaskID,
                },
            };
        }
        if (actionKey === 'open-target') {
            const summary = this.pluginRegistry.BuildSummary(detailCtx);
            const intent: TaskApprovalNavigationIntent | null =
                summary.PrimaryNavigateIntent ??
                (detailCtx.LinkedEntityName && detailCtx.LinkedRecordID
                    ? {
                          Kind: 'record',
                          EntityName: detailCtx.LinkedEntityName,
                          RecordID: detailCtx.LinkedRecordID,
                      }
                    : detailCtx.TaskID
                      ? {
                            Kind: 'record',
                            EntityName: 'MJ_BizApps_Tasks: Tasks',
                            RecordID: detailCtx.TaskID,
                        }
                      : null);
            return {
                Success: Boolean(intent),
                MarkRead: true,
                NavigateIntent: intent,
            };
        }
        if ((actionKey === 'approve' || actionKey === 'reject') && detailCtx.TaskID) {
            // L0 drivers are pure and never persist decisions. Return Success: false with a
            // NavigateIntent to the approval task so non-connected hosts never report false success.
            return {
                Success: false,
                NavigateIntent: {
                    Kind: 'record',
                    EntityName: 'MJ_BizApps_Tasks: Tasks',
                    RecordID: detailCtx.TaskID,
                },
                ErrorMessage:
                    'Inline approval decision requires a connected host component; open the approval task to record your decision.',
            };
        }
        return {
            Success: false,
            ErrorMessage: `Unsupported task approval card action '${actionKey}'.`,
        };
    }
}
StampClassName(TaskApprovalNotificationCardDriver, 'TaskApprovalNotificationCardDriver');

/**
 * Registers {@link TaskApprovalNotificationCardDriver} with `MJGlobal.Instance.ClassFactory`
 * under `BaseNotificationCardDriver` (`key = 'TaskApprovalNotificationCard'`) and optionally
 * into a live `NotificationCardDriverRegistry` (such as Core's `DefaultNotificationCardRegistry`).
 * Safe to call multiple times (idempotent).
 */
export function RegisterTaskApprovalNotificationCardDriver(
    registry?: TaskApprovalCardDriverRegistryLike,
): TaskApprovalNotificationCardDriver {
    const existing = MJGlobal.Instance.ClassFactory.GetAllRegistrations(
        BaseNotificationCardDriverAnchor,
        TASK_APPROVAL_CARD_DRIVER_KEY,
    );
    if (!existing.some((r) => r.SubClass === TaskApprovalNotificationCardDriver)) {
        MJGlobal.Instance.ClassFactory.Register(
            BaseNotificationCardDriverAnchor,
            TaskApprovalNotificationCardDriver,
            TASK_APPROVAL_CARD_DRIVER_KEY,
            10,
        );
    }
    const driver = new TaskApprovalNotificationCardDriver();
    if (registry) {
        registry.Register(driver);
    }
    return driver;
}

function mapResolvedTone(status: TaskApprovalResolvedBanner['Status'] | undefined): TaskApprovalBadgeTone {
    if (status === 'rejected' || status === 'canceled' || status === 'expired') {
        return 'neutral';
    }
    return 'success';
}

function formatRelativeTime(createdAt: string, nowMs?: number): string {
    const createdMs = Date.parse(createdAt);
    if (Number.isNaN(createdMs)) {
        return '';
    }
    const diffSec = Math.max(0, Math.floor(((nowMs ?? Date.now()) - createdMs) / 1000));
    if (diffSec < 60) return 'Just now';
    const diffMin = Math.floor(diffSec / 60);
    if (diffMin < 60) return `${diffMin}m ago`;
    const diffHr = Math.floor(diffMin / 60);
    if (diffHr < 24) return `${diffHr}h ago`;
    const diffDay = Math.floor(diffHr / 24);
    if (diffDay < 7) return `${diffDay}d ago`;
    return new Date(createdMs).toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
        timeZone: 'UTC',
    });
}
