import { TaskApprovalsWaitingWidgetComponent } from './task-approvals-waiting-widget.component';
import { TaskMyDayWidgetComponent } from './task-my-day-widget.component';

export * from './task-widget-contract';
export * from './tasks-my-day-widget-data.service';
export * from './task-approvals-waiting-widget.component';
export * from './task-my-day-widget.component';

/**
 * Tree-shaking anchor retaining compiled dashboard widget `@RegisterClass` registrations.
 */
export function LoadTasksDashboardWidgets(): void {
    void TaskApprovalsWaitingWidgetComponent;
    void TaskMyDayWidgetComponent;
}
