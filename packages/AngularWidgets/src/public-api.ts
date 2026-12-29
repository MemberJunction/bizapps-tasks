/**
 * BizApps Tasks meeting widgets (the meetings plan, § 5): the parts of the Meetings app that any host composes, with no
 * Explorer dependency. The host reads the records and hands them in as the models in `types`; the widgets draw them and
 * ask for changes through their outputs.
 */
export * from './lib/types.js';
export * from './lib/format.js';
export * from './lib/series-rule.js';
export * from './lib/tokens.js';
export * from './lib/meeting-chips.component.js';
export * from './lib/attendee-response.component.js';
export * from './lib/meeting-list.component.js';
export * from './lib/meeting-card.component.js';
export * from './lib/meeting-header.component.js';
export * from './lib/meeting-people.component.js';
export * from './lib/meeting-agenda.component.js';
export * from './lib/meeting-notes.component.js';
export * from './lib/meeting-followups.component.js';
export * from './lib/meeting-links.component.js';
export * from './lib/meeting-live.component.js';
export * from './lib/meeting-series-editor.component.js';
export * from './lib/new-meeting-dialog.component.js';

export function LoadTasksMeetingWidgets(): void {}

// Reusable Tasks L1/L2 widgets (zero Explorer or Router dependencies).
// NOTE: For pure WBS tree types & algorithms (TaskWbsNodeInput, TaskWbsNode, TaskWbsSummaryMetrics,
// TaskWbsFlatRow, TaskBadgeDescriptor, BuildWbsTree, etc.), import directly from '@mj-biz-apps/tasks-core'.
export * from './lib/tasks/index.js';
