import { TASKS_GET_MY_DAY_OP_KEY } from '@mj-biz-apps/tasks-core';
import {
    TaskApprovalsWaitingWidgetComponent,
    TASK_APPROVALS_WAITING_WIDGET_METADATA,
} from './task-approvals-waiting-widget.component';
import {
    TaskMyDayWidgetComponent,
    TASK_MY_DAY_WIDGET_METADATA,
} from './task-my-day-widget.component';
import {
    TaskQuickAddWidgetComponent,
    TASK_QUICK_ADD_WIDGET_METADATA,
    type TaskQuickAddActionEvent,
} from './task-quick-add-widget.component';
import {
    TaskUrgencyStripWidgetComponent,
    TASK_URGENCY_STRIP_WIDGET_METADATA,
    type TaskUrgencyStripActionEvent,
} from './task-urgency-strip-widget.component';
import type {
    TaskDashboardWidgetBase,
    TaskDashboardWidgetMetadata,
    TaskWidgetActionEvent,
    TaskWidgetSizeClass,
    TaskWidgetSurfaceKind,
} from './task-widget-contract';

/** Canonical owning application identifier for all BizApps Tasks dashboard widgets. */
export const BIZAPPS_TASKS_OWNING_APP = 'BizAppsTasks' as const;

/** Canonical widget gallery category for all BizApps Tasks dashboard widgets. */
export const BIZAPPS_TASKS_WIDGET_CATEGORY = 'Tasks' as const;

/** Constructor signature for compiled BizApps Tasks dashboard widgets registered under {@link TaskDashboardWidgetBase}. */
export type TaskDashboardWidgetConstructor = new () => TaskDashboardWidgetBase;

/**
 * Unified discovery registry entry describing one compiled BizApps Tasks dashboard widget
 * across Home, Dashboard, Tray, Companion, and Desktop Widget host surfaces.
 */
export interface TaskDashboardWidgetRegistryEntry extends TaskDashboardWidgetMetadata {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly owningApp: typeof BIZAPPS_TASKS_OWNING_APP;
    readonly category: typeof BIZAPPS_TASKS_WIDGET_CATEGORY;
    readonly supportedSizes: readonly TaskWidgetSizeClass[];
    readonly remoteOperationKey: typeof TASKS_GET_MY_DAY_OP_KEY;
    readonly widgetClass: TaskDashboardWidgetConstructor;
}

/** Combined union of upward `actionRequested` intents emitted across all four BizApps Tasks dashboard widgets. */
export type TaskDashboardWidgetActionEvent =
    | TaskWidgetActionEvent
    | TaskUrgencyStripActionEvent
    | TaskQuickAddActionEvent;

/**
 * Complete typed discovery registry covering all four BizApps Tasks dashboard widgets:
 * 1. `'Approvals waiting on me'` (`BizAppsTasks.ApprovalsWaitingWidget`)
 * 2. `'My day'` (`BizAppsTasks.MyDayWidget`)
 * 3. `'Urgency strip'` (`BizAppsTasks.UrgencyStripWidget`)
 * 4. `'Quick add'` (`BizAppsTasks.QuickAddWidget`)
 */
export const TASK_DASHBOARD_WIDGET_REGISTRY: readonly TaskDashboardWidgetRegistryEntry[] = [
    {
        ...TASK_APPROVALS_WAITING_WIDGET_METADATA,
        owningApp: BIZAPPS_TASKS_OWNING_APP,
        category: BIZAPPS_TASKS_WIDGET_CATEGORY,
        supportedSizes: ['compact', 'sm', 'md', 'lg', 'wide', 'tall'],
        remoteOperationKey: TASKS_GET_MY_DAY_OP_KEY,
        widgetClass: TaskApprovalsWaitingWidgetComponent,
    },
    {
        ...TASK_MY_DAY_WIDGET_METADATA,
        owningApp: BIZAPPS_TASKS_OWNING_APP,
        category: BIZAPPS_TASKS_WIDGET_CATEGORY,
        supportedSizes: ['compact', 'sm', 'md', 'lg', 'wide', 'tall'],
        remoteOperationKey: TASKS_GET_MY_DAY_OP_KEY,
        widgetClass: TaskMyDayWidgetComponent,
    },
    {
        ...TASK_URGENCY_STRIP_WIDGET_METADATA,
        owningApp: BIZAPPS_TASKS_OWNING_APP,
        category: BIZAPPS_TASKS_WIDGET_CATEGORY,
        supportedSizes: ['compact', 'sm', 'md', 'lg', 'wide'],
        remoteOperationKey: TASKS_GET_MY_DAY_OP_KEY,
        widgetClass: TaskUrgencyStripWidgetComponent,
    },
    {
        ...TASK_QUICK_ADD_WIDGET_METADATA,
        owningApp: BIZAPPS_TASKS_OWNING_APP,
        category: BIZAPPS_TASKS_WIDGET_CATEGORY,
        supportedSizes: ['compact', 'sm', 'md', 'lg', 'wide'],
        remoteOperationKey: TASKS_GET_MY_DAY_OP_KEY,
        widgetClass: TaskQuickAddWidgetComponent,
    },
] as const;

/** Looks up a registered BizApps Tasks dashboard widget descriptor by `widgetId` or `name`. */
export function GetTaskDashboardWidgetEntry(
    widgetIdOrName: string,
): TaskDashboardWidgetRegistryEntry | undefined {
    return TASK_DASHBOARD_WIDGET_REGISTRY.find(
        (entry) => entry.widgetId === widgetIdOrName || entry.name === widgetIdOrName,
    );
}

/** Filters {@link TASK_DASHBOARD_WIDGET_REGISTRY} to widgets supporting a given host surface. */
export function GetTaskDashboardWidgetsForSurface(
    surface: TaskWidgetSurfaceKind,
): readonly TaskDashboardWidgetRegistryEntry[] {
    return TASK_DASHBOARD_WIDGET_REGISTRY.filter((entry) =>
        entry.supportedSurfaces.includes(surface),
    );
}

/** Filters {@link TASK_DASHBOARD_WIDGET_REGISTRY} to widgets supporting a given layout size class. */
export function GetTaskDashboardWidgetsForSize(
    size: TaskWidgetSizeClass,
): readonly TaskDashboardWidgetRegistryEntry[] {
    return TASK_DASHBOARD_WIDGET_REGISTRY.filter((entry) =>
        entry.supportedSizes.includes(size),
    );
}

/**
 * Tree-shaking anchor retaining all four compiled BizApps Tasks dashboard widget
 * `@RegisterClass` registrations (`ApprovalsWaitingWidget`, `MyDayWidget`,
 * `UrgencyStripWidget`, `QuickAddWidget`) and registry metadata.
 */
export function LoadTasksDashboardWidgets(): void {
    void TaskApprovalsWaitingWidgetComponent;
    void TaskMyDayWidgetComponent;
    void TaskUrgencyStripWidgetComponent;
    void TaskQuickAddWidgetComponent;
    void TASK_DASHBOARD_WIDGET_REGISTRY;
}
