export * from './task-tokens';
export * from './task-models';
export * from './task-completion-ring.component';
export * from './task-workflow-stepper.component';
export * from './task-quick-capture.component';
export * from './task-urgency-strip.component';
export * from './task-approval-card.component';
export * from './task-okr-checkin.component';
export * from './task-bulk-action-dock.component';
export * from './task-mobile-milestone-stack.component';
export * from './task-adaptive-spotlight.component';
export * from './task-connected-tasks.component';
export * from './task-command-palette.component';
export * from './task-wbs-summary-strip.component';
export * from './task-wbs-tree.component';
export * from './dashboard-widgets/index';

import { LoadTasksDashboardWidgets } from './dashboard-widgets/index';

/**
 * Tree-shaking anchor retaining all BizApps Tasks widgets and all four
 * `@RegisterClass`-registered dashboard widgets (`TASK_DASHBOARD_WIDGET_REGISTRY`).
 */
export function LoadTasksWidgets(): void {
    LoadTasksDashboardWidgets();
}
