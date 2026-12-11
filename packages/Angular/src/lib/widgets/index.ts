import { LoadTasksDashboardWidgets } from '@mj-biz-apps/tasks-ng-widgets';
import { TaskApprovalsWaitingWidgetPartComponent } from './task-approvals-waiting-widget-part.component';
import { TaskMyDayWidgetPartComponent } from './task-my-day-widget-part.component';
import { TaskQuickAddWidgetPartComponent } from './task-quick-add-widget-part.component';
import { TaskUrgencyStripWidgetPartComponent } from './task-urgency-strip-widget-part.component';

export * from './task-dashboard-widget-part-base';
export * from './task-approvals-waiting-widget-part.component';
export * from './task-my-day-widget-part.component';
export * from './task-urgency-strip-widget-part.component';
export * from './task-quick-add-widget-part.component';

/**
 * Tree-shaking retention anchor for all four compiled BizApps Tasks `BaseDashboardPart`
 * dashboard widgets (`BizAppsTasks.ApprovalsWaitingWidget`, `BizAppsTasks.MyDayWidget`,
 * `BizAppsTasks.UrgencyStripWidget`, `BizAppsTasks.QuickAddWidget`) and their underlying
 * L1/L2 `TaskDashboardWidgetBase` registrations.
 */
export function LoadTasksDashboardWidgetParts(): void {
    LoadTasksDashboardWidgets();
    void TaskApprovalsWaitingWidgetPartComponent;
    void TaskMyDayWidgetPartComponent;
    void TaskUrgencyStripWidgetPartComponent;
    void TaskQuickAddWidgetPartComponent;
}
