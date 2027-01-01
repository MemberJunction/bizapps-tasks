# @mj-biz-apps/tasks-ng

Reusable Angular components, generated forms, custom form panels, and dashboard sections for BizApps Tasks.

## Task Management Components

- `<bizapps-tasks-dashboard-page>`: Projects & All Work shell built on `<mj-page-layout>` / `<mj-page-header>` / `<mj-page-body>`, collapsible `<mj-left-nav>` category rail, unified `<mj-filter-panel>` (**Assignee**, **Due Date**, **Organization / Company**, Status, Priority, Task Type), `⌘J` command palette, and `UserInfoEngine`-persisted view preferences.
- `<bizapps-task-list>`: Calm hierarchical WBS tree list with Organization badges, rich Assignee chips (avatar + short name + `+N` + MJ Role pills), completion rings, `TaskTypeStatus` stage pills, Shift+click range selection, and floating `<mjt-bulk-action-dock>` backed by `BizAppsTasks.BulkUpdateTasks`.
- `<bizapps-my-tasks>`: Action Horizons personal workspace (`Needs Your Decision`, `Focus Today`, `Blocked & Waiting`, `Coming Up`) with `<mjt-quick-capture>` and `<mjt-urgency-strip>`.
- `<bizapps-task-detail-panel>`: Zero-bounce slide-in inspector (`<mj-slide-panel>` on desktop, `<mj-bottom-sheet>` on phone) with inline Status, Priority, Due Date, and **Organization / Company** editing, `<mjt-workflow-stepper>`, Effort Burn, `<bizapps-task-time-effort>`, assignees, sub-tasks, and linked records.
- `<bizapps-task-edit-panel>`: Express Create drawer with TaskType progressive archetype disclosure, Organization / Company selector, and atomic `RelatedRecordCollection` saves.
- `<bizapps-task-kanban>`: 5-mode Kanban board (`<mj-kanban-board>`) grouped by **Organization / Company**, Macro Status, Workflow Stages (`TaskTypeStatus`), Priority, or Assignee.
- `<bizapps-task-gantt>`: Critical-path DHTMLX Gantt timeline (`<mj-gantt-chart>`) with dedicated **`Assignee`** and **`Organization`** columns, Finish-to-Start dependency arrows, unified filters, and automatic `<mjt-mobile-milestone-stack>` phone swap.
- `<bizapps-task-template-wizard>`: 1-screen Playbook Launcher with Organization / Company scoping, People/MJ Role pickers, and live offset schedule preview backed by `BizAppsTasks.InstantiateTemplate`.
- `<bizapps-task-dashboard>`: Comprehensive embeddable tasks application shell.

## Time Tracking, AI Agent Effort & Timesheet Components

- `<mj-tasks-running-timer-chip>` (`RunningTimerChipComponent`): Live `HH:MM:SS` running timer badge mounted in Tasks section headers with quick **Stop**, **Open Task**, and **Discard** actions.
- `<mj-tasks-time-and-effort-panel>` (`TaskTimeAndEffortPanelComponent`): Custom `BaseFormPanel` (`@RegisterClass(BaseFormPanel, 'MJ_BizApps_Tasks: Tasks.timeAndEffort')`) displaying human hours vs. estimate, start/stop timer button, manual time entry editor, logged entries table, and AI agent effort summary with run-linking picker.
- `<mj-tasks-my-time-section>` (`TasksMyTimeSectionComponent`): Full **My Time** dashboard section (`@RegisterClass(BaseResourceComponent, 'TasksMyTimeSection')`) featuring:
  - **Weekly Grid**: 7-day task-by-day editable time matrix with daily/weekly totals, add-task row, and timer controls.
  - **Timesheet Period View**: Period selector (`Weekly`, `BiWeekly`, `SemiMonthly`, `Monthly`), status badge, project approval parts breakdown, **Submit**, **Withdraw**, and **Reopen** (for `Manage Timesheets` holders) actions.
- `BaseApprovalSubjectPanel`: Abstract `ClassFactory` extension point rendered inside `<mj-tasks-approval-decision-panel>` when an approval task's `TaskType.Code` matches a registered panel key.
- `<mj-tasks-timesheet-part-approval-panel>` (`TimesheetPartApprovalPanelComponent`): `@RegisterClass(BaseApprovalSubjectPanel, 'TIMESHEET_APPROVAL')` displaying a timesheet part's worker, period, scope, entries table, and row-level-security hidden-entry notice inside Approvals.
- `TasksTimeTrackingService`: Shared Angular service wrapping `ExecuteRemoteOperation` (`Tasks.StartTimer`, `Tasks.StopTimer`, `Tasks.SubmitTimesheet`, `Tasks.WithdrawTimesheet`, `Tasks.ReopenTimesheet`, `Tasks.GetTaskEffort`) and reactive running-timer state.

## MJ Docs (`<mj-artifact-viewer-panel>`) Work Report & Meeting Note Panels

- `WorkReportArtifactPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:WorkReports:artifact')`): Renders linked Category A `WorkReport` MJ Docs inside `@memberjunction/ng-artifacts` `<mj-artifact-viewer-panel>`, falls back cleanly to formatted `<mj-markdown>` legacy `Body` when `ArtifactID` is null or inaccessible, persists view-mode preferences via `UserInfoEngine.Instance`, and retains full `BaseFormComponent` parity (`mjBizAppsTasksWorkReportFormComponent`).
- `MeetingNoteArtifactPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:MeetingNotes:artifact')`): Hybrid Category B view switching between **Published MJ Doc** (`<mj-artifact-viewer-panel>`) and **Live Scratchpad** (preserving `Body` + `ProposedTasks` JSON), exposing an in-flight-guarded **Publish as MJ Doc** / **Publish New Version** CTA wired to `Tasks.PublishMeetingNoteAsMJDoc` and an unpublished-edits indicator.
- `ChiefOfStaffWorkReportsResource` & `MeetingNotesPanel`: Batched dual-read integration via `ArtifactDualReadResolver` with `<mj-artifact-viewer-panel>` rendering, formatted `<mj-markdown>` fallback (zero raw Markdown leaks), `ChangeDetectionStrategy.OnPush`, and `--mj-*` semantic CSS tokens exclusively.

## Form Panels (`@memberjunction/ui-primitives-core` Composition)

`@mj-biz-apps/tasks-ng` declares `"@memberjunction/ui-primitives-core": "^6.3.0-edge.2"` as a peer dependency and composes `@memberjunction/ui-primitives-core/angular` directly across its read-only and header form panels (wrapping content in `<mj-surface Level="bare" [Frameless]="true" Padding="none">` while preserving all `BaseFormPanel` slot/sortKey metadata, `BaseFormComponent` parity, field order, labels, and `--mj-*` semantic tokens):

- `TaskHeaderPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:Tasks:header')`): Renders the header card via `<mj-card>`, task status/priority/type chips via `<mj-badge>`, and inline KPI stats (`Progress`, `Due Date`, `Estimated Effort`, `Actual Logged`) via `<mj-metric>`, backed by pure typed tone helpers in `task-form.helpers.ts` (`TaskPriorityBadgeTone` maps `Critical`/`High` to `'warning'` in 1:1 parity with `TaskPriorityChipClass`).
- `TaskRiskAssessmentRisksPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:TaskRiskAssessments:risks')`): Renders the summary card via `<mj-card>`, preserves the `fa-solid fa-shield-halved` header icon (brand-primary, 1:1 with baseline), health and severity pills via `<mj-badge>`, four forecast/cost KPI cards via `<mj-stat-tile>`, and structured risk rows via `<mj-row>`.
- `WorkReportArtifactPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:WorkReports:artifact')`): Renders the dual-read document card via `<mj-card>`, preserves the `fa-solid fa-file-lines` header icon (1:1 with baseline), version/legacy status via `<mj-badge>`, and inaccessible-artifact fallback notice via `<mj-row>` + `<mj-icon Name="info">`.
- `SeriesOccurrencesPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:MeetingSeries:occurrences')`): Renders the recurrence rule summary inside `<mj-surface>` and `<mj-row>` above `<bizapps-meeting-list>`.

Interactive form panels (`TaskOverviewPanel`, `TaskTimePanel`, `TaskSubtasksPanel`, `TaskCategoryHierarchyPanel`, `TaskTemplateItemHierarchyPanel`, `MeetingHeroPanel`, `MeetingAgendaPanel`, `MeetingPeoplePanel`, `MeetingNotesPanel`, `MeetingFollowUpsPanel`, `MeetingLinksPanel`, and `MeetingNoteArtifactPanel`) remain unchanged.
