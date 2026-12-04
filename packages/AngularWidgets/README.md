# @mj-biz-apps/tasks-ng-widgets

The meeting widgets of BizApps Tasks (the meetings plan, § 5), with no Explorer dependency, so the Meetings app in
`@mj-biz-apps/tasks-ng` and other apps (Collaboration's Meetings tab) compose the same parts. A widget takes the models in
`types.ts`, which the host builds from the records, and asks for every change through an output; the host saves it.

| Widget | Shows |
|---|---|
| `bizapps-meeting-list` | Meetings grouped by day in the viewer's zone, with the meeting's own time when it differs, type, status, place or Join, and the viewer's answer |
| `bizapps-meeting-card` | A meeting as a small card, for a *Coming up* strip |
| `bizapps-meeting-header` | The meeting page's header: time in both zones, status, place, the organizer's actions (start, run, end, cancel), *Add to calendar*, the viewer's answer |
| `bizapps-attendee-response`, `bizapps-response-chip`, `bizapps-meeting-status-chip` | The answer control and the chips |
| `bizapps-meeting-people` | Who is invited, their answers and attendance; invite a person or a guest; remove |
| `bizapps-meeting-agenda` | The agenda builder: nesting, order, type, presenter, durations added up against the meeting's length, the type's template |
| `bizapps-meeting-notes` | Notes by hand, on the meeting or on an item, Draft or Final, with linked MJ Doc badge (`ArtifactID`) and `PublishAsMJDocRequested` / `OpenArtifactRequested` outputs for Category B MJ Docs promotion |
| `bizapps-meeting-followups` | The tasks linked to the meeting, and a form that files a new one |
| `bizapps-meeting-links` | What the meeting belongs to |
| `bizapps-meeting-live` | The live meeting: the current item and its timer, next and previous, attendance, a quick note, a follow-up, End |
| `bizapps-meeting-series-editor` | A series: when, how long, the rule (daily, weekly on days, monthly; an interval; an end) and a preview of the next occurrences |
| `bizapps-new-meeting-form` | A new meeting from a type, with its people and the type's template |

`format.ts` says when a meeting is in two zones through Intl; `series-rule.ts` writes and reads the editor's RRULE subset.
Colours come from MemberJunction's semantic tokens (`tokens.ts`), so light and dark follow the host.

## Tasks Widgets (`src/lib/tasks`)

Standalone, Router-free, `@memberjunction/ng-shared`-free task UI primitives styled exclusively with `--mj-*` design tokens and CSS `@container` queries:

| Widget | Selector | Purpose |
|---|---|---|
| `TaskBulkActionDockComponent` | `<mjt-bulk-action-dock>` | Single-row floating bulk action bar with upward popovers for **Reassign** (Person / MJ Role replace/add/clear), **Redate** (set date, shift ±N days, clear), **Status**, **Org**, and **More Fields** |
| `TaskQuickCaptureComponent` | `<mjt-quick-capture>` | Natural-language quick capture input with live parsed preview chips |
| `TaskCompletionRingComponent` | `<mjt-completion-ring>` | Tactile 1-click completion ring separate from bulk-select checkboxes |
| `TaskWorkflowStepperComponent` | `<mjt-workflow-stepper>` | Interactive `TaskTypeStatus` stage pipeline stepper |
| `TaskUrgencyStripComponent` | `<mjt-urgency-strip>` | Conditional KPI pill strip (Overdue, Blocked, Pending Approvals, SLA Risk) |
| `TaskApprovalCardComponent` | `<mjt-approval-card>` | Inline decision card (`Approve` / `Approve with Conditions` / `Reject`) |
| `TaskAdaptiveSpotlightComponent` | `<mjt-adaptive-spotlight>` | Archetype-aware form spotlight (Effort Burn, SLA Risk, Blockers; 0px collapse on plain General tasks) |
| `TaskOkrCheckInComponent` | `<mjt-okr-checkin>` | Metric progress display + inline `TaskCheckIn` composer for OKR Key Results |
| `TaskCommandPaletteComponent` | `<mjt-command-palette>` | `⌘J` keyboard quick-jump palette built on `<mj-dialog>` |
| `TaskMobileMilestoneStackComponent` | `<mjt-mobile-milestone-stack>` | Chronological mobile milestone cards replacing wide Gantt charts on phones |
| `ConnectedTasksWidgetComponent` | `<mjt-connected-tasks>` | Embeddable task list widget for attaching tasks to any MJ entity form |

## Dashboard Widgets (`src/lib/tasks/dashboard-widgets`)

Surface-agnostic, Explorer-free, Router-free L1/L2 dashboard widgets designed for Home, Dashboard, Tray, Companion, and Desktop Widget surfaces. All four widgets are registered via `@RegisterClass(TaskDashboardWidgetBase, ...)` and retained against tree-shaking by calling `LoadTasksWidgets()` (or `LoadTasksDashboardWidgets()`).

| Widget | Selector | Registry Key (`ClassFactory`) | Primitives & Purpose |
|---|---|---|---|
| `TaskApprovalsWaitingWidgetComponent` | `<mjt-approvals-waiting-widget>` | `BizAppsTasks.ApprovalsWaitingWidget` | Composes `<mj-card>` (`[mjCardHeader]`/`[mjCardBody]`), `<mj-row>` (`[mjRowLeading]`/`[mjRowContent]`/`[mjRowTrailing]`), and `<mj-badge>` from `@memberjunction/ui-primitives-core/angular` to render pending approval tasks (`ApprovalsWaitingOnMe`) with requester/due metadata and upward `approve`, `reject`, `open`, and `recordOpenRequested` intents |
| `TaskMyDayWidgetComponent` | `<mjt-my-day-widget>` | `BizAppsTasks.MyDayWidget` | Composes `<mj-card>` (`[mjCardHeader]`/`[mjCardBody]`), `<mj-row>` (`[mjRowLeading]`/`[mjRowContent]`/`[mjRowTrailing]`), and `<mj-badge>` from `@memberjunction/ui-primitives-core/angular` to render collapsible **Overdue**, **Due today**, and **Upcoming** personal task buckets with server-aligned counts and priority badges |
| `TaskUrgencyStripWidgetComponent` | `<mjt-urgency-strip-widget>` | `BizAppsTasks.UrgencyStripWidget` | Composes `<mj-surface>` (`[mjSurfaceHeader]`/`[mjSurfaceBody]`), `<mj-stat-tile>`, and `<mj-badge>` from `@memberjunction/ui-primitives-core/angular` to render five `UrgencyCounts` tiles (`Overdue`, `DueToday`, `ApprovalsWaiting`, `WaitingOnOthers`, `Upcoming`) emitting typed `'filter'` or `'navigate'` `actionRequested` intents |
| `TaskQuickAddWidgetComponent` | `<mjt-quick-add-widget>` | `BizAppsTasks.QuickAddWidget` | Composes `<mj-card>` (`[mjCardHeader]`/`[mjCardBody]`), `<mj-badge>`, and `<mj-icon>` from `@memberjunction/ui-primitives-core/angular` for keyboard-first task capture (title, `today` / `tomorrow` / `next-week` due bucket, priority badges, `Enter` submission), `-webkit-app-region: no-drag` desktop safety, optional pluggable `CreateHandler`, and cache invalidation |

### Shared UI Primitives Integration

- **Required Peer Dependency**: `@mj-biz-apps/tasks-ng-widgets` declares `"@memberjunction/ui-primitives-core": "^6.3.0-edge.2"` in `peerDependencies` (and `"6.3.0-edge.2"` in `devDependencies`). Host applications must install `@memberjunction/ui-primitives-core` and include its token/primitive stylesheets.
- **Direct Composition Across All Four Tasks Home Widgets**: All four dashboard widgets import standalone Angular primitives directly from `@memberjunction/ui-primitives-core/angular` without re-exporting them from `@mj-biz-apps/tasks-ng-widgets`:
  - `TaskUrgencyStripWidgetComponent`: `MJSurfaceComponent`, `MJSurfaceHeaderDirective`, `MJSurfaceBodyDirective`, `MJStatTileComponent`, `MJBadgeComponent`
  - `TaskMyDayWidgetComponent`: `MJCardComponent`, `MJCardHeaderDirective`, `MJCardBodyDirective`, `MJRowComponent`, `MJRowLeadingDirective`, `MJRowContentDirective`, `MJRowTrailingDirective`, `MJBadgeComponent`
  - `TaskQuickAddWidgetComponent`: `MJCardComponent`, `MJCardHeaderDirective`, `MJCardBodyDirective`, `MJBadgeComponent`, `MJIconComponent`
  - `TaskApprovalsWaitingWidgetComponent`: `MJCardComponent`, `MJCardHeaderDirective`, `MJCardBodyDirective`, `MJRowComponent`, `MJRowLeadingDirective`, `MJRowContentDirective`, `MJRowTrailingDirective`, `MJBadgeComponent`
- **Token-Driven CSS Contract**: Redundant hand-rolled card shell (`.mjt-dw-shell`) and priority badge CSS rules were removed from `TASK_DASHBOARD_WIDGET_BASE_CSS` in `task-widget-contract.ts` so `<mj-card>`, `<mj-surface>`, `<mj-row>`, `<mj-badge>`, and `<mj-icon>` apply `@layer primitives` `--mj-*` token styling without unlayered specificity overrides.

### Discovery Registry & Single-Read Deduplication

- **`TASK_DASHBOARD_WIDGET_REGISTRY`**: Exports typed metadata (`owningApp: 'BizAppsTasks'`, `category: 'Tasks'`, `supportedSizes`, `supportedSurfaces`, `remoteOperationKey: 'BizAppsTasks.GetMyDay'`, and `widgetClass`) for all four dashboard widgets, alongside lookup helpers (`GetTaskDashboardWidgetEntry`, `GetTaskDashboardWidgetsForSurface`, `GetTaskDashboardWidgetsForSize`).
- **`TasksMyDayWidgetDataService`**: Shared `@Injectable({ providedIn: 'root' })` + `BaseSingleton` briefing data service that coalesces concurrent `BizAppsTasks.GetMyDay` calls into a single remote invocation per normalized `TasksGetMyDayInput` key and serves warm in-memory TTL snapshots (`30_000 ms` default, zero browser Web Storage).
- **Quick add cohesion**: When `TaskQuickAddWidgetComponent` succeeds via its optional `CreateHandler`, it calls `TasksMyDayWidgetDataService.invalidate()` and refreshes active briefings so sibling `My day`, `Urgency strip`, and `Approvals waiting on me` widgets immediately reflect the new task.
