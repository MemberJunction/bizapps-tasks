# @mj-biz-apps/tasks-entities

## 1.16.0

### Minor Changes

- f0c1dca: Fix PostgreSQL 17 clean-room apply failures in `migrations-pg/V202611171200__v1.14.x__Meetings.pg.sql` (convert integer booleans `0`/`1` in `EntityPermission` inserts and `COALESCE(..., 0) = 0` checks to `FALSE`/`TRUE`).
- 349608c: Add missing PostgreSQL 17 migration counterparts for `V202611201500__v1.15.x__Time_Tracking_And_Timesheets` and `V202611201600__v1.15.x__Organization_Scoping`, fix PostgreSQL 17 compatibility issues in unreleased `V202611201400__v1.15.x__TaskType_ExtensionEntity_And_WorkReports.pg.sql` (inline TVFs, boolean literals, `__mj_UpdatedAt` triggers, and MJ 6.2-safe `EntityFieldValue.Source` guards), and add `V202612101500__v1.16.x__Metadata_Sync` (SQL Server + PostgreSQL) shipping all unshipped `lts/6.2` metadata changes since `v1.15.0`.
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

- 271f2b5: Add Work Bus IS-A subtype extension support (`TaskType.ExtensionEntity` + `SubtypeSelector`), enable core MJ `FIELD_SUGGESTION` comments and pending suggestion indicators on `Tasks`, and ship 15Five `Work Reports` / `Work Report Items` with server-side `WorkReportEntityServer`, RLS filters, Chief of Staff `Reports` resource, skill, and actions.

## 1.15.0

### Minor Changes

- 01c8fdd: Re-enable `SaveReturnMode: 'datestamps_only'` (and `TrackRecordChanges: false`) on `MJ_BizApps_Tasks: Task Activities` and `MJ_BizApps_Tasks: Task Notification Logs` with paired SQL Server and PostgreSQL migrations now that MJ 6.2.1 ships full runtime and CodeGen support, and restore integration benchmark check `task-action-hooks.AH4`.

## 1.14.0

### Minor Changes

- 2c415bc: Ships the Meetings metadata to installs and upgrades in the v1.14.x Metadata_Sync migration (SQL Server and PostgreSQL): the Meetings application, row-level security filters and the UI role's grants on the meeting entities, meeting types, agenda item types, video providers (inactive), the Video Provider OAuth credential type, the meeting notes and agenda prompts, the calendar settings (empty), and the daily meeting series job. Every record is create-only, so a host's own edits are kept.
- 934d7bb: Meetings, a first-class app in Tasks (T1 of the meetings plan): ten tables for meetings, series, attendees, agendas and their item types, notes, links, meeting types and video providers, with CodeGen's output; the rules on the server (times and zone, the status moving forward with starting, ending and cancelling the organizer's, the organizer's attendee row, a series' rule parsed and its occurrences made after the commit, an agenda's tree, an attendee's MJ user filled from the person); the services (a meeting from a type with its agenda template, start/end/cancel, series materialization, agenda carry-forward, the `.ics` file); the daily series job; and the metadata: meeting and agenda item types, the three video providers (inactive) and their credential type, the Meetings application, the UI role's grants and Tasks' first row-level security filters (a Private meeting is read by its attendees only).

  Needs MemberJunction 6.2.1, the repository's floor: the after-commit work (a series' occurrences, the video provider's delete) runs through the database provider's `RunAfterCommit`. While the PostgreSQL migration counterpart (`migrations-pg/`) and `PlatformVariants` on the row-level security filters are shipped for schema parity, runtime RLS evaluation for UI-role users requires SQL Server until MemberJunction Core wires `GetPlatformFilterText` into `MarkupFilterText`.

## 1.13.0

## 1.12.0

### Minor Changes

- 86d0081: Release seed for the approval reassignment guard: `V…__v1.12.x__Metadata_Sync` creates the Tasks application setting `ApprovalReassignRoles`, empty by default, so a host that upgrades by migration gets it as one that ran `mj sync push` does. It is create-only: a host that already set its roles keeps them. It has a Postgres counterpart.

## 1.11.1

## 1.11.0

### Minor Changes

- bd16eee: Move to MemberJunction's 6.2 LTS line: every `@memberjunction/*` range and the core/global overrides are `^6.2.1` (exact `6.2.1` devDependency anchors), and `mjVersionRange` is `>=6.2.1 <7.0.0`. Hosts must run MJ 6.2.1 or later to install this release.
- a2bab10: Populate `EntityField.EntityIDFieldName` metadata on polymorphic foreign-key record-ID fields so MemberJunction forms, grids, cards, and detail panels resolve target record names and render smart clickable record links.
- f50bd0d: `metadata/entities/.polymorphic-fk-entity-fields.json` gives every `MJ: Entity Fields` entry a `primaryKey` lookup (`@lookup:MJ: Entity Fields.EntityID=@lookup:MJ: Entities.Name=<entity>&Name=<field>`). The entries had none, and `mj sync push` creates a new row for any record without a `primaryKey`, so on a fresh database it tried to insert a second field row with a NULL `EntityID` and the app's whole metadata push rolled back. With the lookup, push updates the field row CodeGen created and sets its `EntityIDFieldName`.
- 55de4fa: Add the v1.11.x Metadata_Sync migration (with its PostgreSQL counterpart). It sets `EntityIDFieldName` on Task Assignments `AssigneeRecordID` and Task Links `RecordID`, so installs get the polymorphic record links that `metadata/entities/.polymorphic-fk-entity-fields.json` declares. The installer runs migrations and never reads `metadata/`, so without this migration the metadata change reached no one.

## 1.10.0

### Minor Changes

- 304ed58: Move to MemberJunction 6.1.6: every `@memberjunction/*` caret floor and exact devDependency anchor goes from 6.1.0-edge.5 to 6.1.6, and `mj-app.json`'s `mjVersionRange` becomes `>=6.1.6 <7.0.0`.
- 8f2cc7b: Ship the 1.10 metadata: a `Metadata_Sync` migration that seeds the PreventSelfApproval and SelfApprovalExemptRole application settings and the Priority Objective and Key Result task types, with its PostgreSQL counterpart, and the PostgreSQL counterpart of the Task priority / OKR and Task Check In migration (native PostgreSQL CodeGen from MJ 6.1.6), so a PostgreSQL install reaches the same schema and metadata as SQL Server. The credential type, action category and action the 1.8 seed created now carry their primary keys in `metadata/`, so a push against a database that ran that seed matches them instead of trying to create them again.
- 86887d2: Remove hand-authored PostgreSQL migration file so the release toolchain generates the PostgreSQL counterpart.
- 49b744f: Add Priority/OKR tracking columns on `Task` (`HealthStatus`, `ConfidenceScore`, `BaselineValue`, `TargetValue`, `CurrentValue`, `UnitOfMeasure`, `MetricDirection`, `RollupWeight`, `PlanningPeriod`, `CheckInCadence`, `LastCheckInAt`, `NextCheckInDueAt`), the `TaskCheckIn` entity, and weighted health/confidence rollup in `TaskCheckInEntityServer` and `TaskService`.

## 1.9.0

### Minor Changes

- 525d508: PostgreSQL counterparts for the five migrations from v1.2.x to v1.7.x (TaskType codes, statuses and workflow hooks; the scoped CodeGen objects; the v1.2.x metadata sync; the predictive SLA fields and layered `vwTasks`; `TaskType.IsApproval`). A PostgreSQL install now reaches the v1.7 schema instead of stopping at v1.1, and a database already at v1.1 upgrades with the same five files.

## 1.8.0

### Minor Changes

- 4fa9ceb: The 1.8 Metadata_Sync ships what metadata/ changed since the 1.2 seed, which no release carried until now: the Post Task Assignment to Teams action (with its Teams Channel Webhook credential type and Tasks action category), the UI role's create, update and delete grants on the records the task panels save, user search on the task entities, and Approval Request marked as an approval type. It has a Postgres counterpart. The ML bench under metadata/ is not included.

## 1.7.2

## 1.7.1

### Patch Changes

- cbdce43: `mj-app.json` now lists `@mj-biz-apps/tasks-actions` under `server` instead of `shared`. They use server-only code (Node built-ins, or MemberJunction's actions, AI engine, storage or server packages), and `shared` installs a package into MJExplorer too. The Open App client bootstrap imports every `shared` package, so Explorer's browser build failed on a host with this app installed (`Could not resolve "node:crypto"`, `"node:net"`, `"stream"`). The server still loads them exactly as before.

## 1.7.0

### Minor Changes

- 884b8bc: The approvals inbox lists tasks of every task type flagged `IsApproval`, so an app's own approval type appears on the Approvals page. `ApprovalTypeName` now defaults to null; set it to list a single named type, as before. The seeded Approval Request type is flagged `IsApproval` in `metadata/task-types/`.
- 6a8c054: Collected migrations: `TaskType.IsApproval` (`BIT NOT NULL`, default 0) marks the task types whose tasks are approvals, so the approvals inbox can list every such type instead of only the seeded Approval Request. Includes the CodeGen output for the column: entity field, `vwTaskTypes`, the TaskType CRUD procedures, the entity class, GraphQL types and the TaskType form.

### Patch Changes

- 209989d: MemberJunction and other BizApps packages are peer dependencies with caret ranges (nothing in `dependencies`), so a host keeps one copy of each. `@memberjunction/ng-hierarchy-tree` moved from `tasks-ng`'s `dependencies` to `peerDependencies`; every MemberJunction peer has an exact `devDependencies` anchor for local builds. Adds `check-dependency-model` to CI.

## 1.6.2

### Patch Changes

- 21ab9b0: `mj sync push --dir metadata` now succeeds on a fresh database.

  - `metadata/.mj-sync.json` lists `entities`, `entity-relationships`, `record-processes`, `ml-training-pipelines`, `ml-models` and `ml-model-scoring-bindings` in `directoryOrder`. Folders left out of the list are pushed afterwards in alphabetical order, so `ml-model-scoring-bindings` was pushed before the model and record process it references and the push rolled back on `FK_MLModelScoringBinding_MLModel`.
  - The SLA-breach model no longer carries `ArtifactFileID`. It pointed at a `__mj.File` row that nothing ships, so the push failed on `FK_MLModel_ArtifactFile`. The key is removed rather than set to null because push writes every key it finds, nulls included, so a null would clear the link on the host where the model was trained. `ml-models/.mj-sync.json` now excludes `ArtifactFileID` on pull so the next pull does not write it back. The trained artifact's bytes live on the machine that trained it, so shipping the File row would not make the model scorable either.

  On a database where the model has not been trained, scoring it fails with `has no ArtifactFileID`. The daily scoring Record Process ships `Active` with a nightly schedule, so each run marks every task `Failed` and logs an error per record until the model is trained on that host.

  The `Validate Changes` workflow now fails when a folder under `metadata/` is missing from `directoryOrder` in `metadata/.mj-sync.json`.

## 1.6.1

## 1.6.0

### Minor Changes

- e9cf427: The UI role's task grants live in metadata/entities/.ui-role-permissions.json and are applied with mj sync push. Create and update cover tasks, comments, and assignments. Create covers tag links, tags, roles, decisions, and activities. Delete covers assignments and tag links. The list and board reload when their filter changes, and the list indents by depth. TaskClicked stays the task id. TaskRowClicked carries the id and name. The edit panel reads the People id from metadata before it saves, accepts a parent-list filter, and reports a refused save.

## 1.5.0

### Minor Changes

- 66e1d7b: Add predictive SLA breach outcome columns, layered base views (vwTasksGenerated and vwTasks), and scoring binding write-back.

## 1.4.3

### Patch Changes

- 921648d: License declarations now agree on BUSL-1.1 everywhere.

  The README badge was the last thing in the repo still advertising ISC — `LICENSE`,
  `package.json`, `mj-app.json`, the README's own License section and every workspace package
  already declare BUSL-1.1. A green ISC badge at the top of the README is the first thing a
  reader sees, so it outranked all of them in practice. The badge now reads BUSL-1.1 and links
  to `LICENSE`.

## 1.4.2

### Patch Changes

- a49f88a: Move to MJ `6.1.0-edge.5` and drop the exact `ng-hierarchy-tree` pin.

  37 `@memberjunction/*` dependencies move to `^6.1.0-edge.5`, one of which was pinned **exactly** at
  `6.1.0-edge.3` — `ng-hierarchy-tree`, the same pin bizapps-orders removed because it _"forced two MJ
  copies into consumers' Explorer trees and split the ClassFactory registry"_. Caret, never exact.

  `@mj-biz-apps/common-entities` also moves to `>=5.37.0`, matching what is published.

  This matters to consumers: `tasks-*@1.4.1` publishes with `@memberjunction/*` at `^6.1.0-edge.3`, so
  anything installing bizapps-tasks beside an edge.5 app resolves two MJ trees.

  Verified after a clean install: a single `@memberjunction/core` at edge.5, zero packages at edge.2/3/4.

## 1.4.1

### Patch Changes

- c2969c4: Release 1.4.1 to align the open-app set.

  There is no functional change since 1.4.0. The only commit on `next` since the v1.4.0 tag is
  the lockfile catch-up that the 1.4.0 publish itself back-merged (internal workspace
  self-references 1.3.0 -> 1.4.0), so the shipped `dist` output is unchanged.

  This version exists so every open app AIDP consumes moves together and the platform
  manifest can state one coherent floor across the set, rather than pinning tasks a release
  behind its siblings.

## 1.4.0

### Minor Changes

- 0064e26: Drop the form-chrome record naming `MJ_BizApps_Accounting: Journal Entry Batches` — Tasks metadata must not reference consumer apps, and the unresolvable `@lookup` rolled back the entire metadata push on any install without Accounting. Ship the v1.2.x metadata sync migration so a migrations-only install carries the full form chrome, display-name pins, and application settings with no `mj sync push` required.
- 0592ecc: Scope CodeGen heal EXECs with authored excludeSchemas plus `@IncludedSchemaNames` for the Tasks schema, instead of photographing sibling Open Apps.

## 1.3.0

### Minor Changes

- 90418c2: Task and Person form chrome uses L1 inclusion. Tasks stay Primary on Person; comments, assignments, decisions, and activities are None.
- 178cced: Task form uses left-nav. Both Task Dependencies grids (TaskID and DependsOnTaskID) are None — the sub-tasks gantt already plots those links. Tag links and notification logs are None. Created-by Tasks on Person are None.
- f2a41f2: Park Tasks created by a Person (CreatedByPersonID) in More on the Person form. Assignee is polymorphic, so there is no People→Task Assignments PersonID relationship to mark.
- 52e9d2d: feat(tasks): TaskType Code, dynamic TaskTypeStatus, and workflow action triggers

  - Adds unique `Code` and event-driven action triggers (`OnCreateActionID`, `OnStatusChangeActionID`) to `TaskType`.
  - Introduces `TaskTypeStatus` entity for customizable per-type task stages with `OnEnterActionID` and `OnExitActionID` lifecycle hooks.
  - Extends `TaskEntityServer` with automated `TaskTypeStatus` synchronization and universal payload action execution for downstream workflows and AI Flow Agents.

### Patch Changes

- 3431e79: Declare BUSL-1.1 in mj-app.json. The LICENSE file and every package
  already state BUSL-1.1; the app manifest still said ISC, so anything
  reading the manifest saw the wrong license.

## 1.2.3

### Patch Changes

- 256fea5: Unify every `@memberjunction/*` range at the estate-wide floor `^6.1.0-edge.2`,
  replacing the `^6.1.0-edge.1` ranges this repo published in 1.2.2.

  A `patch`: the convention reserves `minor` for migration and metadata changes, and this
  carries neither — only dependency ranges move, and no application source changed.

  **Why this matters beyond tidiness.** Two of the ranges are declared on
  `@mj-biz-apps/tasks-ng` as _peer_ dependencies — `@memberjunction/ng-gantt` and
  `@memberjunction/ng-kanban` — so they are part of this package's published contract, not a
  private implementation detail. While they say `^6.1.0-edge.1`, every downstream consumer
  that installs `tasks-ng` resolves an edge.1 tree even when the consumer itself has moved to
  edge.2. In `bizapps-issues` that materialised ~244 `@memberjunction` packages at
  `6.1.0-edge.1` sitting alongside the edge.2 set, which is the duplicate-copy condition the
  one-copy census exists to catch. Bumping the consumer cannot fix it; the range has to move
  here and be republished.

## 1.2.2

### Patch Changes

- 4a0fba5: Upgrade MemberJunction from 5.x to 6.1.0-edge.1.

  The whole workspace moves together because `BaseEntity` became generic in 6.x (`BaseEntity<unknown>`),
  so a package on 5.x consuming an entity class built against 6.x fails to compile. Leaving any one
  repo behind produced exactly that error.

- 835d116: Migrate the workspace from npm to pnpm and remove the MJAPI/MJExplorer dev harness.

  No published package's code, types, metadata or migrations change — this is build tooling
  plus the deletion of two private, unpublished apps, which is why it is a patch.

  **pnpm migration.** `packageManager` moves to `pnpm@10.33.0`, `package-lock.json` is replaced
  by `pnpm-lock.yaml`, npm-only `.npmrc` keys are dropped, and CI installs with
  `pnpm install --frozen-lockfile`. Two workspace settings are load-bearing and mirror MJ core:
  `linkWorkspacePackages: true` (pnpm 10 defaults it false, which resolves this repo's
  exact-pinned internal packages from the registry instead of linking them locally) and an
  `onlyBuiltDependencies` allowlist (pnpm 10 runs no dependency build scripts without one).

  **The dev harness is gone.** `apps/MJAPI` and `apps/MJExplorer` were private and unpublished;
  the `@mj-biz-apps/tasks-*` packages are what this repo ships. They existed because there was
  no way to exercise the app against a real MJ instance, and MJ 6.x workspace linking now
  provides one. Removing them also retires a real failure: under pnpm's default layout an
  in-repo MJAPI cannot boot, because `@memberjunction/server` resolves to two physical copies
  (same version, different peer-resolution hashes) and type-graphql's process-global metadata
  storage then sees a duplicate `RunViewByIDInput`. With no app in the repo there is no process
  to fail, and pnpm's strict resolution is kept.

  **`mj:migrate` was broken and is fixed.** It was bare `mj migrate` with no `--schema` or
  `--dir`, so it reported "0 applied" and silently did nothing — the app's own migrations could
  not be applied through it at all. It is now
  `mj migrate --schema __mj_BizAppsTasks --dir ./migrations`, matching bizapps-common.

  **The publish step that derived `mj-app.json`'s bizapps-common range is deleted rather than
  repointed.** It read the range from `apps/MJAPI/package.json`, which no longer exists — and
  that was always the wrong source: it took an _npm_ dependency version and wrote it into a
  _schema-compatibility_ field. This repo has **zero** npm dependencies on bizapps-common; the
  coupling is four SQL foreign keys into `__mj_BizAppsCommon.Person`
  (`Task.CreatedByPersonID`, `TaskAssignment.AssignedByPersonID`, `TaskComment.PersonID`,
  `TaskDecision.DecidedByPersonID`). The manifest range stays `>=5.33.1 <6.0.0` and is now
  hand-maintained: it should change only when the referenced schema changes, not when a
  packaging release ships.

  Verified against a live database: 6/6 build, 65/65 tests, `pnpm install --frozen-lockfile`
  clean, app migrations apply (4 applied, 19 tables, `Person` foreign keys resolved), and
  CodeGen completes (412 entities, AFTER commands clean).

## 1.2.1

### Patch Changes

- 8487cf1: Upgrade to MemberJunction 6.1.0-edge.1.

  Every `@memberjunction/*` dependency and peer range moves from 5.44.0 to the
  exact `6.1.0-edge.1` prerelease, and the Open App manifest's `mjVersionRange`
  becomes `>=6.1.0-edge.1 <7.0.0`. **Hosts must be on a MemberJunction 6.x
  environment** — `latest` is still 5.51.0 and never resolves an edge build.

  `@mj-biz-apps/common-*` moves to 5.33.1, the first bizapps-common build that
  peers on the MJ 6.x line; anything older would pull a second MJ major into the
  tree.

  No source changes were required. Nothing between 5.44.0 and 5.51.0 was breaking,
  and 6.x's sole documented breaking change — removing the 36 vendor connectors
  from `@memberjunction/integration-connectors` — is in a package this app neither
  depends on nor imports.

  Bumped as a patch because this repo's release policy keys the version line to
  migrations: `publish.yml` reserves minor for releases that add migration files
  and major for explicit major changesets. This upgrade adds none.

## 1.2.0

### Minor Changes

- d540e69: "PG Canonical Backfill"

## 1.1.2

## 1.1.1

### Patch Changes

- fc7918b: Narrowed RunView types to remove any; converted manifest dependencies to object.

## 1.1.0

### Minor Changes

- 160cf67: Approval/decision workflow primitives for tasks, plus MJ-token theming.

## 1.0.1
