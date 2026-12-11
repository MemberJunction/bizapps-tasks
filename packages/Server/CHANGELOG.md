# @mj-biz-apps/tasks-server

## 1.16.0

### Minor Changes

- 271f2b5: Declare 15 database-backed `RelatedRecordCollection` metadata relationships and strongly-typed `DeclareRelatedRecords` accessors across `Tasks`, `Task Types`, `Task Templates`, `Task Template Items`, and `Work Reports`; harden server transactional boundaries (`TransactionGroup` activity attachment, `BeginEntityTransaction()` around standalone check-in sync and template instantiation, single-owner lifecycle hook dispatch in `TaskEntityServer` with fixed `OnReject` vs `OnCancel` classification, composite-graph coordination for `Task.CheckIns` and `WorkReport.Items`, portable ISO timestamps in `OverdueTaskNotificationJob`); modernize core services (`WorkReportService`, `TaskOrchestrationService`, `TaskTemplateService`, `TaskAssignmentService`, `TaskService`) to use atomic composite saves and batched `IncludeRelatedRecords` loading; and fix Angular UX bugs (`TaskHeaderPanel` typed hours fields, atomic `TaskEditPanel`/`TaskList`/`TaskDetailPanel` graph saves/deletes, and scoped `People` queries).
- df007b1: Security hardening across Tasks entities, core services, server subclasses, notification handler, overdue scheduled job, and approval defaults:

  - **Secure-by-default `PreventSelfApproval`**: flipped the seeded default in `metadata/application-settings/.tasks-settings.json` and the `TasksSettings.PreventSelfApproval` code fallback from `false` to `true`, and hardened `asBoolean` so empty or unrecognized values retain the secure fallback rather than silently disabling the guard. Only an explicit `false` setting turns the guard off.
  - **Single lifecycle hook dispatch & corrected `OnReject`/`OnCancel` routing**: removed duplicate `OnComplete`/`OnCancel`/`OnReject` action invocations from `TaskNotificationHandler` so lifecycle hooks dispatch solely from `TaskEntityServer` on actual status transitions (preventing double execution and post-completion replays). Fixed `TaskEntityServer` so `Blocked` never fires `OnReject`, and `Cancelled` fires at most one hook — `OnReject` when landing on a `REJECTED` stage or when a `Rejected` `TaskDecision` exists, otherwise `OnCancel`.
  - **Unified UUID/SQL filter validation (`GuidLiteral` / `IsValidUUID`)**: exported a single shared `GuidLiteral` helper from `@mj-biz-apps/tasks-core` and routed interpolated `RunView` filter IDs through strict UUID validation across `TaskEntityServer` (including pre-save `loadDefaultTaskTypeStatus`), `TaskDependencyEntitySubclass` (with `ContextCurrentUser` threaded into cycle checks), `TaskService`, `TaskAssignmentService`, `TaskTemplateService`, `TaskNotificationHandler` (including polymorphic `AssigneeRecordID` guards), and `OverdueTaskNotificationJob`.
  - **Checked entity saves**: `TaskService.rollupParentProgress`, `TaskService.logActivity`, and `TaskAssignmentService.assignToTask` log `LatestResult.CompleteMessage` on failed saves (stopping parent rollup recursion on save failure).

- 4643986: Golden Hybrid Tasks UX redesign with canonical Organization scoping (`OrganizationID` on aggregate roots `Task`, `TaskCategory`, `TaskTemplate` + server parent-org inheritance in `TaskEntityServer`), unified Assignee / Due Date / Organization filters and indicators across Tree List, Smart Board (including Group by Organization / Company), and Gantt Timeline (`Assignee` & `Organization` columns), and authoritative server-side Remotable Operations (`BizAppsTasks.BulkUpdateTasks` for Asana-grade multi-field bulk editing and `BizAppsTasks.InstantiateTemplate` for hierarchical playbook launch).
- 0aae668: Add end-to-end Time Tracking, AI Agent Effort attribution, and Timesheets with per-project approval workflows:

  - **Schema & Entities**: 9 new entities (`TaskTimeEntry`, `TaskTimer`, `TaskAgentRun`, `Timesheet`, `TimesheetApproval`, `TimeApprover`, `TimesheetLink`, `TaskTimeEntryLink`, `TimesheetSchedule`), `TaskType.RequiresAssigneeDecision`, and `vwTasks` virtual effort columns (`LoggedMinutes`, `AgentRunCount`, `AgentCost`, `AgentTokens`).
  - **Core (`@mj-biz-apps/tasks-core`)**: Shared `TasksSettings` reader, pure functions for business-day timer splitting, period calculation across `Weekly`/`BiWeekly`/`SemiMonthly`/`Monthly` cadences, time-entry lock refusal, ancestor-deduplicated agent run rollups, approver resolution, deterministic SHA-256 part snapshot hashing, and `TimeTrackingService`.
  - **Server (`@mj-biz-apps/tasks-entities-server`, `@mj-biz-apps/tasks-actions`, `@mj-biz-apps/tasks-server`)**: `BaseTimeApproverResolver` extension point, 9 server entity classes, `LinkAgentRunToTaskAction`, 6 transactional Remote Operations (`Tasks.StartTimer`, `Tasks.StopTimer`, `Tasks.GetTaskEffort`, `Tasks.SubmitTimesheet`, `Tasks.WithdrawTimesheet`, `Tasks.ReopenTimesheet`), and `TimesheetApprovalReconcileJob`.
  - **Angular (`@mj-biz-apps/tasks-ng`)**: Running-timer header chip, Start/Stop timer controls, Log Time dialog, Task Effort section + Link Agent Run dialog, Task Time form panel, `MyTimeSectionResource` weekly & period timesheet view, `TimeApproversComponent`, and `BaseApprovalSubjectPanel` + `TimesheetPartApprovalPanelComponent`.

- 4eb5962: Task completed and task overdue notifications now carry a notification type and go through MJ's NotificationEngine, so users can filter them, mute them, and get them by email in Notification Preferences. `metadata/notification-types/` adds the "Task Completed" and "Task Overdue" types (in-app and email on by default, user preference allowed), each with an HTML email template in `metadata/templates/`. Task assignment notifications use MJ's existing "Task Assignment" type. Titles and messages are unchanged. A failed send is logged and does not stop the task's OnComplete action or the overdue job.

### Patch Changes

- 5692b84: Closes three ways around who may decide an approval task (bizapps-tasks#209). On a task whose type has `IsApproval` set, the server now checks these writes, whoever makes them:

  - **Adding an assignee.** Creating a Task Assignment was never checked, so a user could add themselves to an approval and then decide it. Now the person recorded as the task's creator names its approvers while the request is open; anyone else needs the reassign right (`ApprovalReassignRoles`, which everyone holds while the setting is empty) and can never add themselves, as a person, as a user or through a role they hold. Changing an assignment to a role the user holds is refused the same way.
  - **Closing the task.** `Completed` follows an approving decision and `Cancelled` a rejecting one. With no such decision, only someone who could record the decision can complete the task. A cancel is a withdrawal: the creator, an active assignee or a holder of the reassign right can make it, and it never approves a timesheet part, a workflow step or an agent's request. An approval task's type can no longer be changed to a type that is not an approval.
  - **Naming the creator.** A new task's `CreatedByPersonID` must be one of the saving user's own People, on every task type, and a user cannot record a creator on a task that was saved without one.

  A refused save returns `false` with the reason in `LatestResult.CompleteMessage`.

  Server code that decides these itself vouches for one save of one record with `SanctionOnBehalfCreator(task)`, `SanctionApprovalAssignment(assignment)` or `SanctionApprovalWithdrawal(task)` from `@mj-biz-apps/tasks-entities-server`. `TaskOrchestrationService.CreateTask` and `CreateApprovalRequest` take a `BeforeSave` callback, and `TaskAssignmentService.assignToTask` a `beforeSave` one, so a caller can vouch through the services. The MJ system user needs no vouching for these three. Nothing vouches for completing an approval.

  What an app built on Tasks has to change:

  - A flow that creates a task for someone other than the user running it, as a user who is not the system user, passes `BeforeSave: SanctionOnBehalfCreator`.
  - A flow that adds an assignee to an approval task someone else created, or cancels one, on an install that names roles in `ApprovalReassignRoles`, vouches for that save or runs as a user who holds one of the roles.
  - A flow that completes an approval task by setting its status, with no decision recorded, now needs the saving user to be one of its active assignees and not its creator. Record the decision (`TaskOrchestrationService.RecordDecision`) instead.

  Also: the Tasks human-task provider records no creator on a task raised for an agent's question to the user who ran the agent, so that user can answer it; and `MeetingNotesService.acceptProposedTask` records the accepting user as the task's creator instead of falling back to the note's author.

- fcce69d: Task saves, assignments, orchestration verbs (`CreateTask`, `CreateApprovalRequest`, `TransitionStatus`, `RecordDecision`), and activity rows now read and write on the provider passed or attached to the entity rather than the process-global provider. Lifecycle action hooks, parent-progress rollup, and task/assignment/comment notifications (`OnAssign`, `OnComplete`, `OnReject`, `OnCancel`) are scheduled via `RunAfterCommit` so they run after the caller's transaction commits and are dropped on rollback.
- Updated dependencies [5692b84]
- Updated dependencies [f0c1dca]
- Updated dependencies [349608c]
- Updated dependencies [271f2b5]
- Updated dependencies [df007b1]
- Updated dependencies [fcce69d]
- Updated dependencies [4643986]
- Updated dependencies [0aae668]
- Updated dependencies [271f2b5]
  - @mj-biz-apps/tasks-entities-server@1.16.0
  - @mj-biz-apps/tasks-core@1.16.0
  - @mj-biz-apps/tasks-entities@1.16.0
  - @mj-biz-apps/tasks-actions@1.16.0

## 1.15.0

### Patch Changes

- Updated dependencies [01c8fdd]
  - @mj-biz-apps/tasks-entities@1.15.0
  - @mj-biz-apps/tasks-actions@1.15.0
  - @mj-biz-apps/tasks-core@1.15.0
  - @mj-biz-apps/tasks-entities-server@1.15.0

## 1.14.0

### Minor Changes

- 934d7bb: Meetings, a first-class app in Tasks (T1 of the meetings plan): ten tables for meetings, series, attendees, agendas and their item types, notes, links, meeting types and video providers, with CodeGen's output; the rules on the server (times and zone, the status moving forward with starting, ending and cancelling the organizer's, the organizer's attendee row, a series' rule parsed and its occurrences made after the commit, an agenda's tree, an attendee's MJ user filled from the person); the services (a meeting from a type with its agenda template, start/end/cancel, series materialization, agenda carry-forward, the `.ics` file); the daily series job; and the metadata: meeting and agenda item types, the three video providers (inactive) and their credential type, the Meetings application, the UI role's grants and Tasks' first row-level security filters (a Private meeting is read by its attendees only).

  Needs MemberJunction 6.2.1, the repository's floor: the after-commit work (a series' occurrences, the video provider's delete) runs through the database provider's `RunAfterCommit`. While the PostgreSQL migration counterpart (`migrations-pg/`) and `PlatformVariants` on the row-level security filters are shipped for schema parity, runtime RLS evaluation for UI-role users requires SQL Server until MemberJunction Core wires `GetPlatformFilterText` into `MarkupFilterText`.

### Patch Changes

- Updated dependencies [2c415bc]
- Updated dependencies [934d7bb]
- Updated dependencies [6e78703]
- Updated dependencies [b816574]
  - @mj-biz-apps/tasks-entities@1.14.0
  - @mj-biz-apps/tasks-core@1.14.0
  - @mj-biz-apps/tasks-entities-server@1.14.0
  - @mj-biz-apps/tasks-actions@1.14.0

## 1.13.0

### Patch Changes

- edb5663: Assignment, comment and overdue notifications find the user to notify for a Person through the user's own People link first: a user whose `LinkedEntityID` is People or an IS-A subtype of it and whose `LinkedEntityRecordID` is the Person. `People.LinkedUserID`, which bizapps-common deprecated and a platform that binds users through a People subtype leaves empty, is the fallback. Before, those Persons got no in-app notification. An assignee with no linked user, and a failed lookup, are now logged. Both use bizapps-common's shared resolver (`@mj-biz-apps/common-entities` 5.55.0+), which the tasks pages now use too to find the signed-in user's Person.
  - @mj-biz-apps/tasks-actions@1.13.0
  - @mj-biz-apps/tasks-core@1.13.0
  - @mj-biz-apps/tasks-entities@1.13.0
  - @mj-biz-apps/tasks-entities-server@1.13.0

## 1.12.0

### Patch Changes

- Updated dependencies [7b3ea77]
- Updated dependencies [86d0081]
  - @mj-biz-apps/tasks-entities-server@1.12.0
  - @mj-biz-apps/tasks-entities@1.12.0
  - @mj-biz-apps/tasks-actions@1.12.0
  - @mj-biz-apps/tasks-core@1.12.0

## 1.11.1

### Patch Changes

- @mj-biz-apps/tasks-actions@1.11.1
- @mj-biz-apps/tasks-core@1.11.1
- @mj-biz-apps/tasks-entities@1.11.1
- @mj-biz-apps/tasks-entities-server@1.11.1

## 1.11.0

### Patch Changes

- Updated dependencies [bd16eee]
- Updated dependencies [a2bab10]
- Updated dependencies [f50bd0d]
- Updated dependencies [55de4fa]
  - @mj-biz-apps/tasks-entities@1.11.0
  - @mj-biz-apps/tasks-actions@1.11.0
  - @mj-biz-apps/tasks-core@1.11.0
  - @mj-biz-apps/tasks-entities-server@1.11.0

## 1.10.0

### Minor Changes

- 49b744f: Add Priority/OKR tracking columns on `Task` (`HealthStatus`, `ConfidenceScore`, `BaselineValue`, `TargetValue`, `CurrentValue`, `UnitOfMeasure`, `MetricDirection`, `RollupWeight`, `PlanningPeriod`, `CheckInCadence`, `LastCheckInAt`, `NextCheckInDueAt`), the `TaskCheckIn` entity, and weighted health/confidence rollup in `TaskCheckInEntityServer` and `TaskService`.

### Patch Changes

- Updated dependencies [20d8ecd]
- Updated dependencies [3ab8698]
- Updated dependencies [304ed58]
- Updated dependencies [8f2cc7b]
- Updated dependencies [86887d2]
- Updated dependencies [49b744f]
  - @mj-biz-apps/tasks-entities-server@1.10.0
  - @mj-biz-apps/tasks-core@1.10.0
  - @mj-biz-apps/tasks-entities@1.10.0
  - @mj-biz-apps/tasks-actions@1.10.0

## 1.9.0

### Patch Changes

- Updated dependencies [525d508]
  - @mj-biz-apps/tasks-entities@1.9.0
  - @mj-biz-apps/tasks-actions@1.9.0
  - @mj-biz-apps/tasks-core@1.9.0
  - @mj-biz-apps/tasks-entities-server@1.9.0

## 1.8.0

### Patch Changes

- Updated dependencies [4fa9ceb]
  - @mj-biz-apps/tasks-entities@1.8.0
  - @mj-biz-apps/tasks-actions@1.8.0
  - @mj-biz-apps/tasks-core@1.8.0
  - @mj-biz-apps/tasks-entities-server@1.8.0

## 1.7.2

### Patch Changes

- a4ad11a: The packages' dependencies on each other are caret ranges (`^1.7.1`) instead of exact versions. A host that pins or overrides one package of this app at a later compatible version no longer forces an exact-match copy of its siblings. Changesets keeps the caret and moves its floor on each release.
- Updated dependencies [a4ad11a]
  - @mj-biz-apps/tasks-core@1.7.2
  - @mj-biz-apps/tasks-entities-server@1.7.2
  - @mj-biz-apps/tasks-actions@1.7.2
  - @mj-biz-apps/tasks-entities@1.7.2

## 1.7.1

### Patch Changes

- Updated dependencies [cbdce43]
  - @mj-biz-apps/tasks-entities@1.7.1
  - @mj-biz-apps/tasks-core@1.7.1
  - @mj-biz-apps/tasks-entities-server@1.7.1
  - @mj-biz-apps/tasks-actions@1.7.1

## 1.7.0

### Minor Changes

- 8e01ce2: A task type can post each new assignment to a Microsoft Teams channel.

  - New action **Post Task Assignment to Teams** (`Tasks.PostAssignmentToTeams`). Set it as a Task Type's `OnAssignActionID`. It posts an Adaptive Card with the task, the assignee and, when the credential has an `explorerUrl`, a link to the task.
  - The webhook URL lives in a credential of the new **Teams Channel Webhook** type. The action uses the credential named in `CredentialName`, else the one named after the task type's `Code`, else the type's default. Office 365 connector and Power Automate Workflows webhook URLs are both accepted. A fallback to the default credential is logged. A `TaskTypeID` that is not a UUID fails with `INVALID_TASK_TYPE`. Task, type and assignee names are markdown-escaped on the card.
  - The OnAssign hook now also passes `TaskTypeID`, `AssigneePersonID` and `AssigneeName`. It runs whether or not the assignee has a linked MJ user, and when the in-app notification throws. Before, an assignee without one got neither the in-app notification nor the hook.
  - Metadata adds the `Tasks` action category, the action and the credential type. `mj sync push` orders them before the folders that reference them.

- 6a8c054: Collected migrations: `TaskType.IsApproval` (`BIT NOT NULL`, default 0) marks the task types whose tasks are approvals, so the approvals inbox can list every such type instead of only the seeded Approval Request. Includes the CodeGen output for the column: entity field, `vwTaskTypes`, the TaskType CRUD procedures, the entity class, GraphQL types and the TaskType form.

### Patch Changes

- 209989d: MemberJunction and other BizApps packages are peer dependencies with caret ranges (nothing in `dependencies`), so a host keeps one copy of each. `@memberjunction/ng-hierarchy-tree` moved from `tasks-ng`'s `dependencies` to `peerDependencies`; every MemberJunction peer has an exact `devDependencies` anchor for local builds. Adds `check-dependency-model` to CI.
- Updated dependencies [884b8bc]
- Updated dependencies [8e01ce2]
- Updated dependencies [209989d]
- Updated dependencies [6a8c054]
  - @mj-biz-apps/tasks-entities@1.7.0
  - @mj-biz-apps/tasks-actions@1.7.0
  - @mj-biz-apps/tasks-core@1.7.0
  - @mj-biz-apps/tasks-entities-server@1.7.0

## 1.6.2

### Patch Changes

- Updated dependencies [21ab9b0]
  - @mj-biz-apps/tasks-entities@1.6.2
  - @mj-biz-apps/tasks-core@1.6.2
  - @mj-biz-apps/tasks-entities-server@1.6.2
  - @mj-biz-apps/tasks-actions@1.6.2

## 1.6.1

### Patch Changes

- @mj-biz-apps/tasks-actions@1.6.1
- @mj-biz-apps/tasks-core@1.6.1
- @mj-biz-apps/tasks-entities@1.6.1
- @mj-biz-apps/tasks-entities-server@1.6.1

## 1.6.0

### Minor Changes

- e9cf427: The UI role's task grants live in metadata/entities/.ui-role-permissions.json and are applied with mj sync push. Create and update cover tasks, comments, and assignments. Create covers tag links, tags, roles, decisions, and activities. Delete covers assignments and tag links. The list and board reload when their filter changes, and the list indents by depth. TaskClicked stays the task id. TaskRowClicked carries the id and name. The edit panel reads the People id from metadata before it saves, accepts a parent-list filter, and reports a refused save.

### Patch Changes

- Updated dependencies [e9cf427]
  - @mj-biz-apps/tasks-entities@1.6.0
  - @mj-biz-apps/tasks-entities-server@1.6.0
  - @mj-biz-apps/tasks-core@1.6.0
  - @mj-biz-apps/tasks-actions@1.6.0

## 1.5.0

### Minor Changes

- 66e1d7b: Add predictive SLA breach outcome columns, layered base views (vwTasksGenerated and vwTasks), and scoring binding write-back.

### Patch Changes

- Updated dependencies [66e1d7b]
  - @mj-biz-apps/tasks-entities@1.5.0
  - @mj-biz-apps/tasks-core@1.5.0
  - @mj-biz-apps/tasks-entities-server@1.5.0
  - @mj-biz-apps/tasks-actions@1.5.0

## 1.4.3

### Patch Changes

- 921648d: License declarations now agree on BUSL-1.1 everywhere.

  The README badge was the last thing in the repo still advertising ISC — `LICENSE`,
  `package.json`, `mj-app.json`, the README's own License section and every workspace package
  already declare BUSL-1.1. A green ISC badge at the top of the README is the first thing a
  reader sees, so it outranked all of them in practice. The badge now reads BUSL-1.1 and links
  to `LICENSE`.

- Updated dependencies [921648d]
  - @mj-biz-apps/tasks-actions@1.4.3
  - @mj-biz-apps/tasks-core@1.4.3
  - @mj-biz-apps/tasks-entities@1.4.3
  - @mj-biz-apps/tasks-entities-server@1.4.3

## 1.4.2

### Patch Changes

- Updated dependencies [a49f88a]
  - @mj-biz-apps/tasks-entities@1.4.2
  - @mj-biz-apps/tasks-core@1.4.2
  - @mj-biz-apps/tasks-entities-server@1.4.2
  - @mj-biz-apps/tasks-actions@1.4.2

## 1.4.1

### Patch Changes

- Updated dependencies [c2969c4]
  - @mj-biz-apps/tasks-entities@1.4.1
  - @mj-biz-apps/tasks-core@1.4.1
  - @mj-biz-apps/tasks-entities-server@1.4.1
  - @mj-biz-apps/tasks-actions@1.4.1

## 1.4.0

### Minor Changes

- 0064e26: Drop the form-chrome record naming `MJ_BizApps_Accounting: Journal Entry Batches` — Tasks metadata must not reference consumer apps, and the unresolvable `@lookup` rolled back the entire metadata push on any install without Accounting. Ship the v1.2.x metadata sync migration so a migrations-only install carries the full form chrome, display-name pins, and application settings with no `mj sync push` required.
- 0592ecc: Scope CodeGen heal EXECs with authored excludeSchemas plus `@IncludedSchemaNames` for the Tasks schema, instead of photographing sibling Open Apps.

### Patch Changes

- Updated dependencies [0064e26]
- Updated dependencies [0592ecc]
  - @mj-biz-apps/tasks-entities@1.4.0
  - @mj-biz-apps/tasks-core@1.4.0
  - @mj-biz-apps/tasks-entities-server@1.4.0
  - @mj-biz-apps/tasks-actions@1.4.0

## 1.3.0

### Minor Changes

- 52e9d2d: feat(tasks): TaskType Code, dynamic TaskTypeStatus, and workflow action triggers

  - Adds unique `Code` and event-driven action triggers (`OnCreateActionID`, `OnStatusChangeActionID`) to `TaskType`.
  - Introduces `TaskTypeStatus` entity for customizable per-type task stages with `OnEnterActionID` and `OnExitActionID` lifecycle hooks.
  - Extends `TaskEntityServer` with automated `TaskTypeStatus` synchronization and universal payload action execution for downstream workflows and AI Flow Agents.

### Patch Changes

- 3431e79: Declare BUSL-1.1 in mj-app.json. The LICENSE file and every package
  already state BUSL-1.1; the app manifest still said ISC, so anything
  reading the manifest saw the wrong license.
- Updated dependencies [90418c2]
- Updated dependencies [178cced]
- Updated dependencies [f2a41f2]
- Updated dependencies [3431e79]
- Updated dependencies [52e9d2d]
  - @mj-biz-apps/tasks-entities@1.3.0
  - @mj-biz-apps/tasks-actions@1.3.0
  - @mj-biz-apps/tasks-core@1.3.0
  - @mj-biz-apps/tasks-entities-server@1.3.0

## 1.2.3

### Patch Changes

- Updated dependencies [256fea5]
  - @mj-biz-apps/tasks-entities@1.2.3
  - @mj-biz-apps/tasks-core@1.2.3
  - @mj-biz-apps/tasks-entities-server@1.2.3
  - @mj-biz-apps/tasks-actions@1.2.3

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
  - @mj-biz-apps/tasks-entities-server@1.2.2
  - @mj-biz-apps/tasks-actions@1.2.2

## 1.2.1

### Patch Changes

- Updated dependencies [8487cf1]
  - @mj-biz-apps/tasks-entities@1.2.1
  - @mj-biz-apps/tasks-core@1.2.1
  - @mj-biz-apps/tasks-entities-server@1.2.1
  - @mj-biz-apps/tasks-actions@1.2.1

## 1.2.0

### Minor Changes

- d540e69: "PG Canonical Backfill"

### Patch Changes

- Updated dependencies [d540e69]
  - @mj-biz-apps/tasks-entities-server@1.2.0
  - @mj-biz-apps/tasks-entities@1.2.0
  - @mj-biz-apps/tasks-actions@1.2.0
  - @mj-biz-apps/tasks-core@1.2.0

## 1.1.2

### Patch Changes

- Updated dependencies [290772b]
  - @mj-biz-apps/tasks-core@1.1.2
  - @mj-biz-apps/tasks-entities-server@1.1.2
  - @mj-biz-apps/tasks-actions@1.1.2
  - @mj-biz-apps/tasks-entities@1.1.2

## 1.1.1

### Patch Changes

- fc7918b: Narrowed RunView types to remove any; converted manifest dependencies to object.
- Updated dependencies [fc7918b]
  - @mj-biz-apps/tasks-entities-server@1.1.1
  - @mj-biz-apps/tasks-entities@1.1.1
  - @mj-biz-apps/tasks-actions@1.1.1
  - @mj-biz-apps/tasks-core@1.1.1

## 1.1.0

### Minor Changes

- 160cf67: Approval/decision workflow primitives for tasks, plus MJ-token theming.

### Patch Changes

- Updated dependencies [160cf67]
  - @mj-biz-apps/tasks-entities@1.1.0
  - @mj-biz-apps/tasks-core@1.1.0
  - @mj-biz-apps/tasks-entities-server@1.1.0
  - @mj-biz-apps/tasks-actions@1.1.0

## 1.0.1

### Patch Changes

- @mj-biz-apps/tasks-actions@1.0.1
- @mj-biz-apps/tasks-core@1.0.1
- @mj-biz-apps/tasks-entities@1.0.1
- @mj-biz-apps/tasks-entities-server@1.0.1
