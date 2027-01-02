/**
 * BizApps Tasks Angular Bootstrap
 *
 * Client-side bootstrap package for the BizApps Tasks Open App.
 * Imports the entity classes, generated form components, and the class
 * registration manifest so every @RegisterClass decorator fires and nothing
 * gets tree-shaken out of consumer builds.
 */

// Import entity package to trigger @RegisterClass decorators for entity
// subclasses (incl. the custom priority-1 TaskEntity / TaskDependencyEntity).
import '@mj-biz-apps/tasks-entities';

// Import generated form components (triggers @RegisterClass for form components).
import './lib/generated/generated-forms.module.js';

// Import section resources
import './lib/sections/tasks-sections.component.js';
import { LoadTasksSectionResources } from './lib/sections/tasks-sections.component.js';

// Form contributions (header + sub-task gantt/kanban)
import './lib/form-panels/task-forms.module.js';

// Meetings: the app's section resources and the meeting form's panels
import './lib/sections/meetings-sections.component.js';
import './lib/form-panels/meeting-forms.module.js';

// Compiled dashboard widget parts (@RegisterClass(BaseDashboardPart, ...))
import './lib/widgets/index.js';

// Import the class registrations manifest (static code path the bundler can't
// tree-shake — anchors every @RegisterClass class from tasks-entities).
import { CLASS_REGISTRATIONS } from './lib/generated/class-registrations-manifest.js';

// Re-export for consumers.
export { CLASS_REGISTRATIONS } from './lib/generated/class-registrations-manifest.js';

// Generated forms
export * from './lib/generated/generated-forms.module.js';

// Module + bootstrap
export * from './lib/tasks.module.js';

// Standalone components
// NOTE: For pure WBS tree types/algorithms import from '@mj-biz-apps/tasks-core';
// for L1/L2 presentational widgets (TaskWbsTreeComponent, TaskWbsSummaryStripComponent,
// TaskWidgetItem, TaskWbsGroup, etc.) import directly from '@mj-biz-apps/tasks-ng-widgets'.
export * from './lib/components/task-priority-badge/task-priority-badge.component.js';
export * from './lib/components/task-assignee-list/task-assignee-list.component.js';
export * from './lib/components/task-bulk-actions-bar/task-bulk-actions-bar.component.js';
export * from './lib/components/task-list/task-list.component.js';
export * from './lib/components/my-tasks/my-tasks.component.js';
export * from './lib/components/task-assignees/task-assignees.component.js';
export * from './lib/components/task-detail-panel/task-detail-panel.component.js';
export * from './lib/components/task-detail-panel/task-detail-contributions-slot.component.js';
export * from './lib/components/task-edit-panel/task-edit-panel.component.js';
export * from './lib/components/task-kanban/task-kanban.component.js';
export * from './lib/components/task-gantt/task-gantt.component.js';
export * from './lib/components/task-template-wizard/task-template-wizard.component.js';
export * from './lib/components/task-dashboard/task-dashboard.component.js';
export * from './lib/components/task-panel/task-panel.component.js';
export * from './lib/task-detail-contribution.js';
export * from './lib/components/task-drawer-shell/task-drawer-shell.component.js';
export * from './lib/components/record-link-picker/record-link-picker-dialog.component.js';
export * from './lib/components/connected-tasks-host/connected-tasks-host.component.js';
export * from './lib/components/approval-decision-panel/approval-decision-panel.component.js';
export * from './lib/components/approval-decision-panel/base-approval-subject-panel.js';
export * from './lib/components/approval-decision-panel/timesheet-part-approval-panel.component.js';
export * from './lib/notifications/index.js';
export * from './lib/components/approval-inbox/approval-inbox.component.js';
export * from './lib/components/approval-inbox/approval-inbox-grouping.js';
export * from './lib/current-person.js';
export * from './lib/role-assignees.js';
export * from './lib/task-record-links.js';
export * from './lib/components/running-timer-chip/running-timer-chip.component.js';
export * from './lib/components/task-time-effort/task-time-effort.component.js';
export * from './lib/components/time-approvers/time-approvers.component.js';
export * from './lib/components/my-time/my-time.component.js';
export * from './lib/components/task-overview/task-overview.component.js';
export * from './lib/form-panels/task-assignees.helper.js';
export * from './lib/form-panels/task-assigned-to.panel.js';
export * from './lib/form-panels/task-overview.panel.js';
export * from './lib/form-panels/task-time.panel.js';
export * from './lib/form-panels/task-header.panel.js';
export * from './lib/form-panels/task-category-hierarchy.panel.js';
export * from './lib/form-panels/task-template-item-hierarchy.panel.js';
export * from './lib/form-panels/task-risk-assessment.panel.js';
export * from './lib/form-panels/work-report-artifact.panel.js';
export * from './lib/form-panels/meeting-note-artifact.panel.js';
export * from './lib/form-panels/project-tasks-workstreams.panel.js';
export { mjBizAppsTasksWorkReportFormComponent } from './lib/generated/Entities/mjBizAppsTasksWorkReport/mjbizappstasksworkreport.form.component.js';
export { mjBizAppsTasksMeetingNoteFormComponent } from './lib/generated/Entities/mjBizAppsTasksMeetingNote/mjbizappstasksmeetingnote.form.component.js';

// Pages & Section Resources
export * from './lib/pages/tasks-dashboard.page.js';
export * from './lib/pages/my-tasks.page.js';
export * from './lib/pages/my-time.page.js';
export * from './lib/pages/approvals.page.js';
export * from './lib/pages/templates.page.js';
export * from './lib/sections/tasks-sections.component.js';
export * from './lib/chief-of-staff/chief-of-staff-work-reports.component.js';

// Cross-version helpers
export * from './lib/task-field-suggestions.helper.js';
export * from './lib/task-type-filter.helper.js';
export * from './lib/preferences/tasks-user-preferences.js';
export * from './lib/preferences/tasks-user-preferences.service.js';

// Meetings (the meetings plan, § 5)
export * from './lib/meetings/meeting-data.js';
export * from './lib/pages/meetings-shared.js';
export * from './lib/pages/my-meetings.page.js';
export * from './lib/pages/meetings.page.js';
export * from './lib/pages/meeting-series.page.js';
export * from './lib/sections/meetings-sections.component.js';
export * from './lib/form-panels/meeting-hero.panel.js';
export * from './lib/form-panels/meeting-sections.panels.js';
export * from './lib/form-panels/meeting-forms.module.js';

// Compiled Tasks and Meetings dashboard parts, discovery keys and bootstrap loader.
export * from './lib/widgets/index.js';

// Register MJ Meet AI Memory follow-up task writer adapter & TaskApprovalNotificationCard on client bundle load.
import { RegisterBizAppsTasksFollowUpTaskWriter } from '@mj-biz-apps/tasks-core';
import { RegisterTaskApprovalNotificationCardComponent } from './lib/notifications/task-approval-notification-card.component.js';
RegisterBizAppsTasksFollowUpTaskWriter();
RegisterTaskApprovalNotificationCardComponent();
