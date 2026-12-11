# @mj-biz-apps/tasks-ng

## 1.16.0

### Minor Changes

- 271f2b5: Declare 15 database-backed `RelatedRecordCollection` metadata relationships and strongly-typed `DeclareRelatedRecords` accessors across `Tasks`, `Task Types`, `Task Templates`, `Task Template Items`, and `Work Reports`; harden server transactional boundaries (`TransactionGroup` activity attachment, `BeginEntityTransaction()` around standalone check-in sync and template instantiation, single-owner lifecycle hook dispatch in `TaskEntityServer` with fixed `OnReject` vs `OnCancel` classification, composite-graph coordination for `Task.CheckIns` and `WorkReport.Items`, portable ISO timestamps in `OverdueTaskNotificationJob`); modernize core services (`WorkReportService`, `TaskOrchestrationService`, `TaskTemplateService`, `TaskAssignmentService`, `TaskService`) to use atomic composite saves and batched `IncludeRelatedRecords` loading; and fix Angular UX bugs (`TaskHeaderPanel` typed hours fields, atomic `TaskEditPanel`/`TaskList`/`TaskDetailPanel` graph saves/deletes, and scoped `People` queries).
- 4643986: Golden Hybrid Tasks UX redesign with canonical Organization scoping (`OrganizationID` on aggregate roots `Task`, `TaskCategory`, `TaskTemplate` + server parent-org inheritance in `TaskEntityServer`), unified Assignee / Due Date / Organization filters and indicators across Tree List, Smart Board (including Group by Organization / Company), and Gantt Timeline (`Assignee` & `Organization` columns), and authoritative server-side Remotable Operations (`BizAppsTasks.BulkUpdateTasks` for Asana-grade multi-field bulk editing and `BizAppsTasks.InstantiateTemplate` for hierarchical playbook launch).
- 0aae668: Add end-to-end Time Tracking, AI Agent Effort attribution, and Timesheets with per-project approval workflows:

  - **Schema & Entities**: 9 new entities (`TaskTimeEntry`, `TaskTimer`, `TaskAgentRun`, `Timesheet`, `TimesheetApproval`, `TimeApprover`, `TimesheetLink`, `TaskTimeEntryLink`, `TimesheetSchedule`), `TaskType.RequiresAssigneeDecision`, and `vwTasks` virtual effort columns (`LoggedMinutes`, `AgentRunCount`, `AgentCost`, `AgentTokens`).
  - **Core (`@mj-biz-apps/tasks-core`)**: Shared `TasksSettings` reader, pure functions for business-day timer splitting, period calculation across `Weekly`/`BiWeekly`/`SemiMonthly`/`Monthly` cadences, time-entry lock refusal, ancestor-deduplicated agent run rollups, approver resolution, deterministic SHA-256 part snapshot hashing, and `TimeTrackingService`.
  - **Server (`@mj-biz-apps/tasks-entities-server`, `@mj-biz-apps/tasks-actions`, `@mj-biz-apps/tasks-server`)**: `BaseTimeApproverResolver` extension point, 9 server entity classes, `LinkAgentRunToTaskAction`, 6 transactional Remote Operations (`Tasks.StartTimer`, `Tasks.StopTimer`, `Tasks.GetTaskEffort`, `Tasks.SubmitTimesheet`, `Tasks.WithdrawTimesheet`, `Tasks.ReopenTimesheet`), and `TimesheetApprovalReconcileJob`.
  - **Angular (`@mj-biz-apps/tasks-ng`)**: Running-timer header chip, Start/Stop timer controls, Log Time dialog, Task Effort section + Link Agent Run dialog, Task Time form panel, `MyTimeSectionResource` weekly & period timesheet view, `TimeApproversComponent`, and `BaseApprovalSubjectPanel` + `TimesheetPartApprovalPanelComponent`.

- 271f2b5: Add Work Bus IS-A subtype extension support (`TaskType.ExtensionEntity` + `SubtypeSelector`), enable core MJ `FIELD_SUGGESTION` comments and pending suggestion indicators on `Tasks`, and ship 15Five `Work Reports` / `Work Report Items` with server-side `WorkReportEntityServer`, RLS filters, Chief of Staff `Reports` resource, skill, and actions.

### Patch Changes

- Updated dependencies [5692b84]
- Updated dependencies [f0c1dca]
- Updated dependencies [349608c]
- Updated dependencies [271f2b5]
- Updated dependencies [df007b1]
- Updated dependencies [fcce69d]
- Updated dependencies [4643986]
- Updated dependencies [0aae668]
- Updated dependencies [271f2b5]
  - @mj-biz-apps/tasks-core@1.16.0
  - @mj-biz-apps/tasks-entities@1.16.0
  - @mj-biz-apps/tasks-ng-widgets@1.16.0

## 1.15.0

### Patch Changes

- Updated dependencies [01c8fdd]
  - @mj-biz-apps/tasks-entities@1.15.0
  - @mj-biz-apps/tasks-ng-widgets@1.15.0
  - @mj-biz-apps/tasks-core@1.15.0

## 1.14.0

### Minor Changes

- 934d7bb: Meetings, a first-class app in Tasks (T1 of the meetings plan): ten tables for meetings, series, attendees, agendas and their item types, notes, links, meeting types and video providers, with CodeGen's output; the rules on the server (times and zone, the status moving forward with starting, ending and cancelling the organizer's, the organizer's attendee row, a series' rule parsed and its occurrences made after the commit, an agenda's tree, an attendee's MJ user filled from the person); the services (a meeting from a type with its agenda template, start/end/cancel, series materialization, agenda carry-forward, the `.ics` file); the daily series job; and the metadata: meeting and agenda item types, the three video providers (inactive) and their credential type, the Meetings application, the UI role's grants and Tasks' first row-level security filters (a Private meeting is read by its attendees only).

  Needs MemberJunction 6.2.1, the repository's floor: the after-commit work (a series' occurrences, the video provider's delete) runs through the database provider's `RunAfterCommit`. While the PostgreSQL migration counterpart (`migrations-pg/`) and `PlatformVariants` on the row-level security filters are shipped for schema parity, runtime RLS evaluation for UI-role users requires SQL Server until MemberJunction Core wires `GetPlatformFilterText` into `MarkupFilterText`.

- 6e78703: Meetings T2, T3, and Video Conferencing: adds `MeetingNotesService` (`draftFromTranscript`, `acceptProposedTask`, `dismissProposedTask`) and `MeetingAgendaService.draftAgenda` backed by seeded `Tasks: Meeting Notes from Transcript` and `Tasks: Draft Meeting Agenda` AI prompts, `ZoomVideoProvider` (`VideoProviderBase` Server-to-Server OAuth via `CredentialEngine`), and `MeetingCalendarSyncService` / `MeetingCalendarEventLinkHandler` for `MJ: Calendar Event Links` synchronization.
- b816574: The Meetings app's screens (T4 of the meetings plan). A new widgets package, `@mj-biz-apps/tasks-ng-widgets`, holds the presentational pieces any host can place: the meeting list grouped by day, the meeting card and header, status and response chips, the attendee response control, the people, agenda, notes, follow-ups and links sections, the live meeting view with the item clock, the series editor with its rule in words, and the new meeting form. `@mj-biz-apps/tasks-ng` adds the three resources the Meetings application's navigation names (My meetings, Meetings, Series), the meeting page's hero panel with the organizer's actions and the live meeting, the section panels that stand in for the generated related-entity grids on the Meetings and Meeting Series forms, and the data layer that reads and changes meetings over the MJ provider. `tasks-core` reads rrule in a way that works both in Node and in a browser bundle.

### Patch Changes

- ad5b316: The message for a user with no linked Person now reads "Please ask your administrator to link one.", matching the permission wording in the other apps (bc-aidp-next-golive#493).
- Updated dependencies [2c415bc]
- Updated dependencies [934d7bb]
- Updated dependencies [6e78703]
- Updated dependencies [b816574]
  - @mj-biz-apps/tasks-entities@1.14.0
  - @mj-biz-apps/tasks-core@1.14.0
  - @mj-biz-apps/tasks-ng-widgets@1.14.0

## 1.13.0

### Minor Changes

- 8f15adc: A task can be assigned to an MJ role: a Task Assignment with `AssigneeEntityID` = `MJ: Roles` lists the task in every holder's My Tasks and approval inbox, notifies each active holder, and lets any holder decide an approval. The approval inbox also names and links the records each task is linked to, and takes `Title`, `EmptyText`, `ApproverRoleIDs` and `ShowLinkedRecords` inputs.

### Patch Changes

- edb5663: Assignment, comment and overdue notifications find the user to notify for a Person through the user's own People link first: a user whose `LinkedEntityID` is People or an IS-A subtype of it and whose `LinkedEntityRecordID` is the Person. `People.LinkedUserID`, which bizapps-common deprecated and a platform that binds users through a People subtype leaves empty, is the fallback. Before, those Persons got no in-app notification. An assignee with no linked user, and a failed lookup, are now logged. Both use bizapps-common's shared resolver (`@mj-biz-apps/common-entities` 5.55.0+), which the tasks pages now use too to find the signed-in user's Person.
  - @mj-biz-apps/tasks-core@1.13.0
  - @mj-biz-apps/tasks-entities@1.13.0

## 1.12.0

### Minor Changes

- 7b3ea77: Guard approval-task assignments on the server (bc-aidp-next-golive#389). When the new Tasks setting `ApprovalReassignRoles` names roles (comma-separated role names matched case-insensitively; a name that is not a role is logged), changing who an approval is assigned to, or removing its assignee, is refused unless the user holds one of them. Empty, the default, switches that rule off, so installing this release changes nothing until a host sets a value. Nobody may reassign an approval to themselves, whatever the setting. Creating an assignment is not checked, so workflow routing is unaffected, as are ordinary tasks. Deleting a task from the detail panel now removes its assignments first and stops at the first refused child delete, so a refused approval delete no longer destroys the task's activities, comments and tags.

### Patch Changes

- Updated dependencies [86d0081]
  - @mj-biz-apps/tasks-entities@1.12.0
  - @mj-biz-apps/tasks-core@1.12.0

## 1.11.1

### Patch Changes

- 9c81fd3: The Task form shows Sub-tasks as its own side-rail item after Details again. MJ 6.2 files every panel mounted at a field slot inside the Details item, so the Sub-tasks panel now mounts after related.
  - @mj-biz-apps/tasks-core@1.11.1
  - @mj-biz-apps/tasks-entities@1.11.1

## 1.11.0

### Patch Changes

- Updated dependencies [bd16eee]
- Updated dependencies [a2bab10]
- Updated dependencies [f50bd0d]
- Updated dependencies [55de4fa]
  - @mj-biz-apps/tasks-entities@1.11.0
  - @mj-biz-apps/tasks-core@1.11.0

## 1.10.0

### Minor Changes

- 49b744f: Add Priority/OKR tracking columns on `Task` (`HealthStatus`, `ConfidenceScore`, `BaselineValue`, `TargetValue`, `CurrentValue`, `UnitOfMeasure`, `MetricDirection`, `RollupWeight`, `PlanningPeriod`, `CheckInCadence`, `LastCheckInAt`, `NextCheckInDueAt`), the `TaskCheckIn` entity, and weighted health/confidence rollup in `TaskCheckInEntityServer` and `TaskService`.

### Patch Changes

- Updated dependencies [3ab8698]
- Updated dependencies [304ed58]
- Updated dependencies [8f2cc7b]
- Updated dependencies [86887d2]
- Updated dependencies [49b744f]
  - @mj-biz-apps/tasks-core@1.10.0
  - @mj-biz-apps/tasks-entities@1.10.0

## 1.9.0

### Patch Changes

- Updated dependencies [525d508]
  - @mj-biz-apps/tasks-entities@1.9.0
  - @mj-biz-apps/tasks-core@1.9.0

## 1.8.0

### Patch Changes

- Updated dependencies [4fa9ceb]
  - @mj-biz-apps/tasks-entities@1.8.0
  - @mj-biz-apps/tasks-core@1.8.0

## 1.7.2

### Patch Changes

- a4ad11a: The packages' dependencies on each other are caret ranges (`^1.7.1`) instead of exact versions. A host that pins or overrides one package of this app at a later compatible version no longer forces an exact-match copy of its siblings. Changesets keeps the caret and moves its floor on each release.
- Updated dependencies [a4ad11a]
  - @mj-biz-apps/tasks-core@1.7.2
  - @mj-biz-apps/tasks-entities@1.7.2

## 1.7.1

### Patch Changes

- Updated dependencies [cbdce43]
  - @mj-biz-apps/tasks-entities@1.7.1
  - @mj-biz-apps/tasks-core@1.7.1

## 1.7.0

### Minor Changes

- 884b8bc: The approvals inbox lists tasks of every task type flagged `IsApproval`, so an app's own approval type appears on the Approvals page. `ApprovalTypeName` now defaults to null; set it to list a single named type, as before. The seeded Approval Request type is flagged `IsApproval` in `metadata/task-types/`.
- 6a8c054: Collected migrations: `TaskType.IsApproval` (`BIT NOT NULL`, default 0) marks the task types whose tasks are approvals, so the approvals inbox can list every such type instead of only the seeded Approval Request. Includes the CodeGen output for the column: entity field, `vwTaskTypes`, the TaskType CRUD procedures, the entity class, GraphQL types and the TaskType form.

### Patch Changes

- adcf37d: The Approvals, My Tasks and dashboard pages now find the signed-in user's active People record and pass its ID. The user's own link is read first (`LinkedEntityRecordID`, when `LinkedEntityID` is People or an IS-A subtype such as BCSaaS's `BC: People`), then `People.LinkedUserID`, which bizapps-common has deprecated and BCSaaS leaves empty. They passed the user's email address, which never matches an assignment's `AssigneeRecordID`, so both lists were empty for every user and comments added from the dashboard's detail panel stored the email as their `PersonID`. A user with no active linked People record sees a message saying so instead of an empty list. If the lookup itself fails, Approvals and My Tasks say the lookup failed rather than that the user is not linked, and the dashboard loads without a Person ID.
- 209989d: MemberJunction and other BizApps packages are peer dependencies with caret ranges (nothing in `dependencies`), so a host keeps one copy of each. `@memberjunction/ng-hierarchy-tree` moved from `tasks-ng`'s `dependencies` to `peerDependencies`; every MemberJunction peer has an exact `devDependencies` anchor for local builds. Adds `check-dependency-model` to CI.
- Updated dependencies [884b8bc]
- Updated dependencies [209989d]
- Updated dependencies [6a8c054]
  - @mj-biz-apps/tasks-entities@1.7.0
  - @mj-biz-apps/tasks-core@1.7.0

## 1.6.2

### Patch Changes

- Updated dependencies [21ab9b0]
  - @mj-biz-apps/tasks-entities@1.6.2
  - @mj-biz-apps/tasks-core@1.6.2

## 1.6.1

### Patch Changes

- c568933: Support multi-view modes (list, kanban, gantt) in TaskPanelComponent via mj-view-toggle, unify status change hooks and read-only switches across all views. TaskRow's Assignees, Tags, and ChildCount are now optional to handle board moves where full sub-entities are not queried.
  - @mj-biz-apps/tasks-core@1.6.1
  - @mj-biz-apps/tasks-entities@1.6.1

## 1.6.0

### Minor Changes

- e9cf427: The UI role's task grants live in metadata/entities/.ui-role-permissions.json and are applied with mj sync push. Create and update cover tasks, comments, and assignments. Create covers tag links, tags, roles, decisions, and activities. Delete covers assignments and tag links. The list and board reload when their filter changes, and the list indents by depth. TaskClicked stays the task id. TaskRowClicked carries the id and name. The edit panel reads the People id from metadata before it saves, accepts a parent-list filter, and reports a refused save.

### Patch Changes

- Updated dependencies [e9cf427]
  - @mj-biz-apps/tasks-entities@1.6.0
  - @mj-biz-apps/tasks-core@1.6.0

## 1.5.0

### Minor Changes

- 66e1d7b: Add predictive SLA breach outcome columns, layered base views (vwTasksGenerated and vwTasks), and scoring binding write-back.

### Patch Changes

- Updated dependencies [66e1d7b]
  - @mj-biz-apps/tasks-entities@1.5.0
  - @mj-biz-apps/tasks-core@1.5.0

## 1.4.3

### Patch Changes

- 921648d: License declarations now agree on BUSL-1.1 everywhere.

  The README badge was the last thing in the repo still advertising ISC — `LICENSE`,
  `package.json`, `mj-app.json`, the README's own License section and every workspace package
  already declare BUSL-1.1. A green ISC badge at the top of the README is the first thing a
  reader sees, so it outranked all of them in practice. The badge now reads BUSL-1.1 and links
  to `LICENSE`.

- Updated dependencies [921648d]
  - @mj-biz-apps/tasks-core@1.4.3
  - @mj-biz-apps/tasks-entities@1.4.3

## 1.4.2

### Patch Changes

- Updated dependencies [a49f88a]
  - @mj-biz-apps/tasks-entities@1.4.2
  - @mj-biz-apps/tasks-core@1.4.2

## 1.4.1

### Patch Changes

- Updated dependencies [c2969c4]
  - @mj-biz-apps/tasks-entities@1.4.1
  - @mj-biz-apps/tasks-core@1.4.1

## 1.4.0

### Minor Changes

- 0064e26: Drop the form-chrome record naming `MJ_BizApps_Accounting: Journal Entry Batches` — Tasks metadata must not reference consumer apps, and the unresolvable `@lookup` rolled back the entire metadata push on any install without Accounting. Ship the v1.2.x metadata sync migration so a migrations-only install carries the full form chrome, display-name pins, and application settings with no `mj sync push` required.
- 0592ecc: Scope CodeGen heal EXECs with authored excludeSchemas plus `@IncludedSchemaNames` for the Tasks schema, instead of photographing sibling Open Apps.

### Patch Changes

- Updated dependencies [0064e26]
- Updated dependencies [0592ecc]
  - @mj-biz-apps/tasks-entities@1.4.0
  - @mj-biz-apps/tasks-core@1.4.0

## 1.3.0

### Minor Changes

- f49dd48: Open a Task record through SharedService (no optional NavigationService no-op). Generated Task form gets an identity header plus a Gantt/Kanban sub-task contribution and left-nav FormRole chrome.
- 52e9d2d: feat(tasks): TaskType Code, dynamic TaskTypeStatus, and workflow action triggers

  - Adds unique `Code` and event-driven action triggers (`OnCreateActionID`, `OnStatusChangeActionID`) to `TaskType`.
  - Introduces `TaskTypeStatus` entity for customizable per-type task stages with `OnEnterActionID` and `OnExitActionID` lifecycle hooks.
  - Extends `TaskEntityServer` with automated `TaskTypeStatus` synchronization and universal payload action execution for downstream workflows and AI Flow Agents.

### Patch Changes

- efe3791: feat(tasks-ng): add TaskCategoryHierarchyPanel with @memberjunction/ng-hierarchy-tree

  - Adds `TaskCategoryHierarchyPanel` to `MJ_BizApps_Tasks: Task Categories` in the `after-related` slot for interactive portfolio category hierarchy visualization.
  - Polishes Gantt flex layout and height responsiveness.

- d0f50a4: Gantt on the Tasks dashboard opens the detail slide-in only on double-click, so single-click stays available for native DHTMLX selection, drag, and zoom.
- 1c87a4a: Tasks Gantt persists grid pane width and column widths with zoom in `mj.tasks.gantt.v1` (still reads the old zoom-only key). Other apps keep their own settings.
- ec7cb35: Task Gantt status legend dots use MJ status/brand tokens instead of hardcoded hex.
- f7b01ea: Task Gantt starts one step zoomed out (month), adds +/- controls, and persists the preferred zoom level via UserInfoEngine (`mj.tasks.ganttZoom.v1`).
- 3431e79: Declare BUSL-1.1 in mj-app.json. The LICENSE file and every package
  already state BUSL-1.1; the app manifest still said ISC, so anything
  reading the manifest saw the wrong license.
- Updated dependencies [90418c2]
- Updated dependencies [178cced]
- Updated dependencies [f2a41f2]
- Updated dependencies [3431e79]
- Updated dependencies [52e9d2d]
  - @mj-biz-apps/tasks-entities@1.3.0
  - @mj-biz-apps/tasks-core@1.3.0

## 1.2.3

### Patch Changes

- Updated dependencies [256fea5]
  - @mj-biz-apps/tasks-entities@1.2.3
  - @mj-biz-apps/tasks-core@1.2.3

## 1.2.2

### Patch Changes

- 4a0fba5: Upgrade MemberJunction from 5.x to 6.1.0-edge.1.

  The whole workspace moves together because `BaseEntity` became generic in 6.x (`BaseEntity<unknown>`),
  so a package on 5.x consuming an entity class built against 6.x fails to compile. Leaving any one
  repo behind produced exactly that error.

- Updated dependencies [3f6aa3d]
- Updated dependencies [4a0fba5]
- Updated dependencies [835d116]
  - @mj-biz-apps/tasks-core@1.2.2
  - @mj-biz-apps/tasks-entities@1.2.2

## 1.2.1

### Patch Changes

- Updated dependencies [8487cf1]
  - @mj-biz-apps/tasks-entities@1.2.1
  - @mj-biz-apps/tasks-core@1.2.1

## 1.2.0

### Minor Changes

- d540e69: "PG Canonical Backfill"

### Patch Changes

- Updated dependencies [d540e69]
  - @mj-biz-apps/tasks-entities@1.2.0
  - @mj-biz-apps/tasks-core@1.2.0

## 1.1.2

### Patch Changes

- Updated dependencies [290772b]
  - @mj-biz-apps/tasks-core@1.1.2
  - @mj-biz-apps/tasks-entities@1.1.2

## 1.1.1

### Patch Changes

- fc7918b: Narrowed RunView types to remove any; converted manifest dependencies to object.
- Updated dependencies [fc7918b]
  - @mj-biz-apps/tasks-entities@1.1.1
  - @mj-biz-apps/tasks-core@1.1.1

## 1.1.0

### Minor Changes

- 160cf67: Approval/decision workflow primitives for tasks, plus MJ-token theming.

### Patch Changes

- Updated dependencies [160cf67]
  - @mj-biz-apps/tasks-entities@1.1.0
  - @mj-biz-apps/tasks-core@1.1.0

## 1.0.1

### Patch Changes

- 9f5e38a: Added class registration that was missed
  - @mj-biz-apps/tasks-core@1.0.1
  - @mj-biz-apps/tasks-entities@1.0.1
