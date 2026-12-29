export * from './task-tokens.js';
export * from './task-models.js';
export * from './task-completion-ring.component.js';
export * from './task-workflow-stepper.component.js';
export * from './task-quick-capture.component.js';
export * from './task-urgency-strip.component.js';
export * from './task-approval-card.component.js';
export * from './task-okr-checkin.component.js';
export * from './task-bulk-action-dock.component.js';
export * from './task-mobile-milestone-stack.component.js';
export * from './task-adaptive-spotlight.component.js';
export * from './task-connected-tasks.component.js';
export * from './task-command-palette.component.js';
export * from './task-wbs-summary-strip.component.js';
export * from './task-wbs-tree.component.js';
export * from './dashboard-widgets/index.js';

import { LoadTasksDashboardWidgets } from './dashboard-widgets/index.js';

/**
 * Tree-shaking anchor retaining all BizApps Tasks widgets and all four
 * `@RegisterClass`-registered dashboard widgets (`TASK_DASHBOARD_WIDGET_REGISTRY`).
 */
export function LoadTasksWidgets(): void {
    LoadTasksDashboardWidgets();
}
