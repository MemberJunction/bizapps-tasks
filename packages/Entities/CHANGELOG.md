# @mj-biz-apps/tasks-entities

## 7.2.0

### Minor Changes

- 1fffb45: Add five Layer 2 built-in `MJ: User Views` for Tasks and Meetings (Execution Kanban Board, WBS Schedule Gantt, WBS Hierarchy & Execution Console, Meetings Agenda & Follow-Up Calendar, and Workload & Effort Heatmap) with paired `UI`-role `MJ: Resource Permissions`, sync ordering, and `docs/BUILT_IN_VIEWS.md`.
- 52c8289: Add the canonical Meeting spine columns (`Meeting.CoreMeetingID`, `Meeting.SchedulingBookingID` with unique filtered index `UX_Meeting_SchedulingBookingID`, `Meeting.ICalUID`) and declarative IS-A subtype selector (`MeetingType.ExtensionEntity` + `SubtypeSelector: TypeID.ExtensionEntity` on `MJ_BizApps_Tasks: Meetings`) with paired SQL Server and PostgreSQL migrations, register the `tasks.party.meetings` Record Digest source provider (enforcing role-only audience ∩ builder RLS/FLS, unconditional Private exclusion, shared notes, confirmed decisions, and linked follow-up tasks), and wire ClassFactory-discoverable MJ Core adapters for scheduling booking lifecycle (`BizAppsTasksSchedulingBookingHandler` / `BaseSchedulingBookingCreatedHandler`), MJ Meet AI Memory follow-up tasks (`BizAppsTasksMeetingFollowUpTaskWriter` / `BaseMeetingFollowUpTaskWriter` + `BizAppsTasks.WriteMeetingFollowUpTask` remote op), and CRM Activity timeline projection (`ProjectTasksMeetingToActivityTimeline`).
- ef09eb7: Require MJ 6.3.0-edge.8 or later on the 6.3 line for managed PostgreSQL installs. Complete meeting CRUD on PostgreSQL and recognize mixed-case organizer links for series, attendees and links. Disable Record Changes snapshots for meeting content on both databases. Existing history stays subject to MJ's target-record read checks.
- dacd888: Add structured `Task.Configuration` JSON support and custom Task Type UI takeover plugins for the Task Detail Inspector:

  - **Schema & ORM (`Task.Configuration`)**: Add additive `Configuration` (`NVARCHAR(MAX) NULL` / `TEXT NULL`) column on `Task` with dual-engine SQL Server + PostgreSQL migrations, `JSONType = 'TaskConfiguration'` entity field metadata, regenerated views/stored procedures/GraphQL types, and typed `GetParsedConfiguration()` / `SetParsedConfiguration()` accessors on `TaskEntity`.
  - **Core Helpers (`@mj-biz-apps/tasks-core`)**: Export `TaskJsonValue`, `TaskJsonObject`, `TaskConfigurationChecklistItem`, `TaskConfigurationDisplayOptions`, `TaskConfiguration`, plus pure defensive helpers `ParseTaskConfiguration`, `SerializeTaskConfiguration`, `GetTaskTypeAttributes`, `MergeTaskTypeAttributes`, and `MergeTaskConfiguration`.
  - **Task Detail Plugins (`@mj-biz-apps/tasks-ng`)**: Extend `TaskDetailContributionMetadata` with `taskTypeCodes` (case-insensitive matching) and `mode: 'append' | 'replace-body'` (defaulting to `'append'`), extend `TaskDetailContributionContext` with `TaskTypeCode`, `TaskConfiguration`, and `SaveTaskConfiguration`, add `MatchesTaskDetailContributionTypeCode` and `ResolveTaskDetailContributionPlan`, and update `TaskDetailPanelComponent` / `TaskDetailContributionsSlotComponent` to support body replacement with header chrome preservation, append contributions, optional standard-fields toggle, and graceful fallback.

- 0e25896: Add Cross-App Workspace Projects integration for BizApps Tasks:

  - **Database schema & dual-DB parity:** Add nullable `Task.ProjectID` (`UNIQUEIDENTIFIER NULL` / `UUID NULL`) with `CONSTRAINT [FK_Task_Project] FOREIGN KEY ([ProjectID]) REFERENCES [${mjSchema}].[Project]([ID])`, `MS_Description`, CodeGen-managed `IDX_AUTO_MJ_FKEY_Task_ProjectID`, `vwTasksGenerated` / layered `vwTasks` virtual `Project` projection, `spCreateTask`/`spUpdateTask` updates, and deterministic split-bake PostgreSQL parity (`V202701011700__v7.2.x__Task_ProjectID_FK`).
  - **`MJ: Projects` Form Contribution (`Tasks & Workstreams` tab):** Register `ProjectTasksWorkstreamsPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:MJ: Projects:tasks-workstreams')`) in `@mj-biz-apps/tasks-ng` displaying direct `Task.ProjectID` tasks (and, on MemberJunction `6.3.x` hosts with `MJ: Project Record Links`, polymorphically linked tasks) with root and mid-tree workstream progress rollups, statuses, due dates, assignees, truncation notice, and 1-click **Add Task / Workstream** creation using 100% `--mj-*` semantic tokens.
  - **Workspace Project pills on Task surfaces:** Display clickable **Workspace Project** pills in `TaskHeaderPanel` and `TaskDetailPanelComponent` whenever `Task.ProjectID` (or, when available, `MJ: Project Record Links`) is set and the user has read access to `MJ: Projects`, navigating directly to the `MJ: Projects` record form.
  - **Shared batched loaders & documentation:** Export `LoadProjectTasksAndWorkstreams`, `LoadWorkspaceProjectsForTask`, and pure merge/rollup/filter helpers from `@mj-biz-apps/tasks-core`, and add `docs/WORKSPACE_PROJECTS.md`.

### Patch Changes

- a45e233: Export canonical `TASK_ENTITY_NAMES` constant (along with `TaskEntityKey` and `TaskEntityName` types) from `@mj-biz-apps/tasks-entities` covering all `MJ_BizApps_Tasks: *` entities, and adopt `TASK_ENTITY_NAMES` in `@mj-biz-apps/tasks-entities` custom subclasses and `@mj-biz-apps/tasks-entities-server` (`TaskEntityServer`, `TaskDecisionEntityServer`, `TaskCheckInEntityServer`).

## 7.1.0

### Minor Changes

- 49e5498: Assignee- and organization-scoped access for apps that do not give their users `UI`, and private assignees:

  - Roles `Tasks Assignee` (the tasks assigned to the user, as their BizApps Common person or as their user; only their own assignment row), `Tasks Organization Manager` and `Tasks Organization Viewer` (tasks whose `OrganizationID` is a BizApps Common organization the user belongs to through an Active Member/Employee/Board Member/Volunteer relationship), with fourteen `Tasks: …` row filters on Tasks, Task Assignments, Task Comments, Task Activities, Task Links and Task Check Ins (create and update filtered the same way) and unfiltered read of the Task Types, Task Roles and Task Type Status catalogs. Metadata only (`metadata/security-roles`, `row-level-security-filters/.scoped-roles-rls-filters.json`, `entities/.scoped-role-permissions.json`).
  - Migration `V202612180200__v7.1.x__TaskAssignment_Assignee_Privacy.sql`: `TaskAssignment.HideAssigneeIdentity` (default 0) and `TaskAssignment.AssigneeLabel`. A hidden assignment row is read only by its assignee and by readers allowed every assignment of the task; comments, activities and check-ins a hidden assignee wrote are withheld from the Assignee and Viewer roles.
  - Remote Operation `BizAppsTasks.GetTaskAssignees` (`BizAppsTasksGetTaskAssigneesOperation`): a task's assignees as the caller may see them, with a hidden assignee's label (`AssigneeLabel`, else `Reviewer 2`) and no IDs for anyone but the assignee and the organization's staff. Labels and the reveal rule are `TaskAssigneePrivacy` in `@mj-biz-apps/tasks-core`.
  - Standalone component `<bizapps-task-assignees [TaskID] [Provider]>` that shows that list and reads nothing else.
  - Integration bundle `task-scoped-roles` (SR1–SR6); `test-harnesses/integration.mjs` now refreshes the user cache through the provider.

  See `docs/scoped-roles-and-private-assignees.md`. The PostgreSQL counterparts are under `migrations-pg/`, stamped `needs-hand-rebaked` and not yet applied to PostgreSQL.

- 2c5bfad: MJ's System role (held only by the system user) gets full, unfiltered access to the nine meetings entities, as it has on MJ core's own row-filtered entities. Since Wave 6 removed the Developer and Integration grants, a server routine acting as the system user could not read a Private meeting it does not attend, so an app scheduling a meeting on a person's behalf had its attendee rows refused ("The meeting was not found, or you may not see it.").
- fd3e1f0: Add PostgreSQL stored query variants, scoped-roles RLS PostgreSQL variants, and CI query/filter parity guard.
- 18ece3a: Add `V202612180300__v7.1.x__Metadata_Sync.sql` (and `.pg.sql` counterpart) shipping all `metadata/` changes since `v7.0.0` (scoped roles, RLS filters, entity permissions, Meetings System-role permissions, and `BizAppsTasks.GetTaskAssignees` remote operation), and bump the MJ 6.3 peer dependency floor to `>=6.3.0-edge.5 <6.4.0` for unified `<mj-kanban-board>` compatibility.

### Patch Changes

- afa7ce7: `vwTasks` reads `RootParentID` from the generated view. Record Access marks `Task.ParentID` as a hierarchy field, so CodeGen now projects `RootParentID` and the other hierarchy columns in `vwTasksGenerated`; the layered view also computed `RootParentID`, and the next CodeGen run failed to refresh it with a duplicate column. Tasks gain `ParentIDDepth`, `ParentIDPath`, `ParentIDIsLeaf` and `ParentIDChildCount`.

## 7.0.0

### Major Changes

- 320d2c3: Breaking (6.x): Move meeting transcript storage, source drivers, and transcript parsing onto MJ Core (`MJ: Transcripts`, `MJ: Transcription Runs`, `MJ: Transcript Segments`, `@memberjunction/core-actions`), drop `Meeting.TranscriptFileID` and legacy Tasks-local transcript source/parser classes (`TranscriptSourceBase`, `ZoomTranscriptSource`, `AttachedFileTranscriptSource`, `transcript-parsing.ts`), and add the slim `MeetingTranscript` join table, `MeetingDecision` table, `Meeting` retry/notetaker columns, and `MeetingNote` private/shared scope and publish provenance. Existing non-null `Meeting.TranscriptFileID` attachments are preserved as `MeetingLink` rows (`Description = 'Migrated legacy transcript file attachment'`) pointing at `MJ: Files` and can be re-ingested into `MJ: Transcripts` via `Process Meeting Transcript` with `FileID`.
- 79a7cf6: Release v7.0.0 for MemberJunction 6.3 (`>=6.3.0-edge.4 <6.4.0`) and `@mj-biz-apps/common-*` `7.x` (`>=7.0.0 <8.0.0`), publishing directly from `next` through `main` and transitioning the 6.2 line (`lts/6.2`) to formal LTS. Includes `V202612180100__v7.0.x__Metadata_Sync` shipping all `next`-only metadata changes since `v1.16.0`.

### Minor Changes

- 3233fd7: Add additive nullable `ArtifactID` foreign keys (`[__mj].[Artifact]([ID])`) and filtered non-clustered indexes (`WHERE [ArtifactID] IS NOT NULL`) to `[__mj_BizAppsTasks].[WorkReport]` (Category A MJ Doc backing) and `[__mj_BizAppsTasks].[MeetingNote]` (Category B hybrid scratchpad + publishable MJ Doc) with deterministic split-bake PostgreSQL parity, batched `ArtifactDualReadResolver` dual-read resolution, idempotent `Tasks.PublishMeetingNoteAsMJDoc` server action, and Angular `<mj-artifact-viewer-panel>` integration with legacy `Body` fallback and `'Publish as MJ Doc'` / `'Live Scratchpad'` UX.
- 4df66bf: Chief of Staff review hardening for BizApps Tasks — `Task.Visibility` + Tasks RLS, coalesced per-user event wakes, canonical `Agent Task` non-blocking dispatch, and Meetings/Work Reports briefings:

  - **Manifest version range**: Update `mj-app.json` `mjVersionRange` to `">=6.3.0-edge.1 <7.0.0"`.
  - **`Task.Visibility` & full Tasks RLS (SQL Server + PostgreSQL)**:
    - Add migration `V202611211100__v1.16.x__Task_Visibility.sql` adding `Visibility NVARCHAR(20) NOT NULL DEFAULT 'Standard'` (`'Standard' | 'Private'`) with CodeGen entity/schema/GraphQL/form updates.
    - Add `Tasks: Visible Tasks` and `Tasks: Rows Of Visible Tasks` RLS filters (both SQL Server `FilterText` and PostgreSQL `PlatformVariants`) and bind `ReadRLSFilterID` to the `UI` role on `Tasks`, `Task Assignments`, `Task Check Ins`, `Task Comments`, and `Task Activities`.
    - Wire strongly-typed `Visibility` into `Create Task`, `Update Task`, `Get Task`, and `Find Tasks` (including defense-in-depth `Scope = 'Team'` visibility filtering) and verify Private task isolation in unit tests and `TSK-09`.
  - **Coalesced per-user event wakes (`tasks-inbox`, `meetings-transcript`)**:
    - Replace per-task wake keys (`task-assigned-*`, `task-unblocked-*`, `agent-task-*`) with a single coalesced per-user `tasks-inbox` workstream key.
    - Trigger coalesced `tasks-inbox` wakes post-commit from `TaskAssignmentEntityServer` (new assignment/reassignment) and `TaskEntityServer` (direct unblock & downstream dependency unblock) via `ChiefOfStaffWakeRegistry` so UI edits, `BulkUpdateTasks`, and CoS actions all coalesce cleanly without duplicate per-task wakes.
    - Trigger coalesced `meetings-transcript` wakes post-commit from `MeetingEntityServer` (transition to `Completed` or transcript attached) and `MeetingNoteEntityServer` (transcript/note saved).
    - Route other attendees' meeting commitments in `ProcessMeetingTranscriptAction` and `AcceptMeetingCommitmentsAction` to each attendee's Chief of Staff via `tasks-inbox`.
  - **Canonical `Agent Task` (`AGENT_TASK`) & non-blocking execution**:
    - Seed the canonical `Agent Task` (`Code: 'AGENT_TASK'`) task type wired to `Execute Assigned Agent` on `OnAssignActionID`.
    - Add non-blocking `Async` dispatch mode (`ResultCode: 'DISPATCHED'`) to `ExecuteAssignedAgentAction` and pass `AgentID` + `Async: 'true'` from `TaskNotificationHandler.handleAssignmentSave` for AI Agent assignees so save hooks never stall on long-running agent runs.
  - **Deterministic Briefing Collectors for Meetings & Work Reports**:
    - Add `Get My Meetings Briefing` (`GetMyMeetingsBriefingAction`) and `Get My Work Reports Briefing` (`GetMyWorkReportsBriefingAction`), bind both to their respective CoS skills (`Role: 'Briefing'`, `ExposeToModel: false`), and update V2 teardown scripts.

- 6c62e38: Replace app-local `VideoProvider` table and `VideoProviderBase`/`ZoomVideoProvider` with real upward foreign keys to MJ Core `MJ: Meeting Providers` (`Meeting.MeetingProviderID`, `MeetingSeries.MeetingProviderID`, `MeetingType.DefaultMeetingProviderID`) and delegate platform meeting provisioning/updates/cancellation to `@memberjunction/core-actions`'s `BaseMeetingProvider` (MJ PR #7139 Wave 8).

  Requires MJ Core `>= 6.3.0-edge.4` (shipping MJ PR #7241 `MeetingProvider.MeetingDriverClass` and `BaseMeetingProvider`). Package pins and `mj-app.json` `mjVersionRange` will be bumped to `6.3.0-edge.4` alongside `pnpm-lock.yaml` once MJ publishes `6.3.0-edge.4` to npm.

- 22da2f2: Mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive (`IsActive = false`) in dual-dialect SQL migrations (`migrations/` and `migrations-pg/`) while preserving all existing OKR columns on `Task`, exclude inactive/legacy OKR types from active task type selectors and creation paths while keeping historical records readable, add the `GoalsViewComponent` empty state and in-app help text, and update `README.md`, `docs/`, guides, and the Chief of Staff Tasks skill to steer OKR workflows to **BizApps Planning** and reference the **`Import Tasks OKRs`** migration action.
- 9763345: Add additive dual-dialect SQL Server and PostgreSQL migrations for `MJ_BizApps_Tasks: Task Risk Assessments` and `Task.ForecastCompletionDate`, strongly typed `TaskRiskAssessmentEntity` and `TaskRiskAssessmentEntityServer` (atomic root task health/confidence/forecast synchronization), Angular Dual Form Registration Parity, the `Project Risk Analyst` High-tier agent metadata and `ProjectRiskAnalystService` (owner-user execution, batched RunView evidence, strict free/busy privacy guard, ML breach signal integration, and weekly-to-daily final-20% timeline cadence escalation), and typed `Get Project Risk` & `Request Project Risk Review` actions.
- 6a3c4b5: Expand `Task.Visibility` allowed values to `Team`, `Private`, and `Organization` with default `Team` via additive dual-dialect SQL Server and PostgreSQL migrations, entity and action metadata updates, and updated TypeScript/Zod entity definitions and typed action helpers.
- 662b039: Register `EntityField` metadata and refresh base views for the 6 persisted computed UUID columns (`TaskLink.RecordUUID`, `MeetingLink.RecordUUID`, `TimesheetLink.RecordUUID`, `TaskTimeEntryLink.RecordUUID`, `TimeApprover.ScopeRecordUUID`, `TimesheetSchedule.ScopeRecordUUID`) added in `V202612081200`.
- fb688b7: Enforce row-level write and delete authorization on `Tasks` and all task-scoped child entities (`TaskComments`, `TaskAssignments`, `TaskActivities`, `TaskTagLinks`, `TaskDependencies`, `TaskCheckIns`, `TaskRiskAssessments`, `TaskLinks`, `TaskDecisions`, `TaskAgentRuns`, `TaskTimers`, `TaskNotificationLogs`, `TaskTimeEntryLinks`, and `WorkReportItem.TaskID` references):

  - Add shared `TaskAccessGuard` (`VerifyTasksReadable`, `CheckTaskChildAccess`, `RecordEntityDeleteRefusal`) and exact-identity composite task-graph scoping (`EnterTaskGraphScope`, `EnterTaskGraphChildScope`).
  - Harden `TaskEntityServer` to verify task read access on update/delete and parent-task access on subtask creation or reparenting, failing closed when user context is absent or lookups fail.
  - Add server entity subclasses for `TaskComment`, `TaskActivity`, `TaskTagLink`, `TaskDependency`, and `TaskNotificationLog`, and close update/delete/reparenting/spoofed-`OldValues` gaps on existing sibling server classes (`TaskAssignment`, `TaskCheckIn`, `TaskRiskAssessment`, `TaskLink`, `TaskDecision`, `TaskAgentRun`, `TaskTimer`, `TaskTimeEntryLink`, `WorkReportItem`).
  - Add dual-dialect physical-column `Tasks: Writable Tasks` RLS filter and bind `CreateRLSFilterID`, `UpdateRLSFilterID`, `DeleteRLSFilterID` (and missing `ReadRLSFilterID`) across `Tasks` and task-scoped child entities in `metadata/entities/.ui-role-permissions.json`.

- 4b2679c: Fix two upgrade and metadata sync bugs in BizApps Tasks:

  1. **Migration FK cleanup (`V202612051000__v1.18.x__Replace_VideoProvider_With_Core_MeetingProvider`):** Clean up `UserApplicationEntity` (preventing `FK_UserApplicationEntity_Entity` on upgraded databases) and other dependent `Entity` metadata/user child tables (`EntityIndexField`, `EntityIndex`, `EntityUniqueKey`, `EntityField.RelatedEntityID`, `UserFavorite`, `UserRecordLog`, `AuditLog`, `VersionLabelItem`, `RecordChange.RestoredFromID`, `UserViewRunDetail`, `UserViewRun`, `UserViewCategory`) in both SQL Server and PostgreSQL migrations before deleting the dropped `VideoProvider` entity row.
  2. **Entity metadata reconciliation (`MJ_BizApps_Tasks: Tasks`):** Consolidate the conflicting `Configuration` JSON definitions from `metadata/entities/.entities.json` and `metadata/entities/.display-names.json` into a single canonical definition in `.entities.json` (preserving both `UI.Form` and `Comments` settings) so `mj sync push` validates cleanly with zero lost settings.

- 9ab19a3: Adopt the MJ Core Record Access & Hierarchy RLS Framework (Slice 5B):

  - Replace monolithic `vwPersonReportingChain` RLS SQL walls in `.row-level-security-filters.json` and `.work-report-rls-filters.json` with compact, dual-dialect `Native / Native` `RecordAccessGrant` + `vwUserEffectivePrincipals` + `RecordHierarchyClosure` predicates (including template-generated polymorphic `MeetingLink` filters supporting `Deals`, `Tasks`, and all `RecordGrant`/`Catalog` entities uniformly).
  - Add declarative `MJ: Entity Access Policies` metadata (`metadata/entity-access-policies/.tasks-entity-access-policies.json`) and enable `MaintainClosure` (`Containment`) with `ClosureInheritanceCondition` (`Visibility <> 'Private'`) on `Task.ParentID` so `Private` subtasks suppress `Depth > 0` ancestor edges and stay hidden from parent team peers.
  - Ship dual-DB migration (`V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill`) adding persisted/generated `RecordUUID` / `ScopeRecordUUID` columns and covering indexes on `TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, and `TimesheetSchedule`, dual-DB closure/projection triggers, and atomic single-transaction backfill-before-flip (`RecordAccessModel = 'RecordGrant'`, `HasContainmentClosure = 1` on `Tasks`).
  - Retire `MeetingArtifactPermissionDelegate` cleanly now that `MJ: Artifacts` resolves `DelegateEntityID = Meetings` natively via `__mj.RecordAccessGrant`.

- 09df0ec: Remove temporary `ai-policy-compat` shims now that CI builds directly against MJ `next`, and remove `metadata/task-types-planning/` so Planning owns the `PRIORITY` task-type `ExtensionEntity` metadata directly.
- c4ac4c8: Harden approval authorization across actions, entity servers, and services with typed `ApprovalAuthorizationError` and cross-organization isolation; add dual-dialect LIKE escaping (`BuildLikeClause`/`EscapeLikePattern`) and `TelemetryManager` (`RouteScrubber`-redacted) approval latency tracking; replace recurring-close text markers with an additive dual-dialect filtered unique index (`UX_Task_RecurringPlaybook_Org_Period`) registered edge-only in `release-lines.json`; seed `APPROVAL_REQUEST` approve-then-act hook metadata (`Process Approval Request Outcome`) and add automated end-to-end `AGENT_TASK` dispatch and concurrency tests.
- dc271fc: Standardize UI components, service copy, entity metadata, READMEs, and architectural guides on domain-neutral MemberJunction terminology (replacing third-party product and methodology branding with Board, Work Reports, and 2x HiDPI labels while preserving public TypeScript APIs and `--mj-*` CSS design tokens), repair broken documentation anchors, align accessibility citations to WCAG 2.1 AA (2.4.7 Focus Visible), and enforce ongoing compliance via automated CI verification guards (`check:trademarks`, `check:doc-anchors`, `test:scripts`).
- eeb37b7: Prepare `bizapps-tasks` for BizApps Planning's IS-A `Priority Tasks` extension: rewrite Task metric and check-in metadata descriptions and TypeScript JSDoc to document generic measurable task usage without DDL changes, configure `ExtensionEntity: "MJ_BizApps_Planning: Priority Tasks"` on the `PRIORITY` task type (`metadata/task-types-planning/`, gated by `@env:MJ_BIZAPPS_PLANNING_INSTALLED`), mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive, export generic task-type filtering helpers, filter Planning-owned and inactive OKR task types out of generic Tasks creation and bulk-reassignment menus, and restore workspace links in `pnpm-lock.yaml`.
- b133a82: Removes the unreleased, statement-free 1.15 Metadata_Sync placeholder (V202611231320). A database that already ran it keeps a history row for a file that no longer exists; Skyway still migrates it.

### Patch Changes

- c1c4cb0: Align `Tasks.PublishMeetingNoteAsMJDoc` action metadata (`MeetingNoteID` parameter `Type: "Both"`) and handler output echoing, add the dual-DBMS `artifact-convergence` integration suite and multi-domain SQL seed fixtures (`scripts/seed-artifact-convergence.sql`), document the Category A/B/C MJ Docs convergence rubric across packages, and enforce PostgreSQL split-bake provenance checks in CI.
- 570ba06: Sync TypeGraphQL output/input types (`mjBizAppsTasksTask_`, `CreatemjBizAppsTasksTaskInput`, `UpdatemjBizAppsTasksTaskInput`) and generated `mjBizAppsTasksTaskEntity` / Zod schema with the `RecurrenceTemplateID`, `RecurrencePeriodKey`, and virtual `RecurrenceTemplate` fields added in `V202611230210__v1.16.x__Recurring_Playbook_Unique_Index`.
- 37a73b8: The packages now pin MJ 6.3 (`6.3.0-edge.1`), matching `mj-app.json`'s `mjVersionRange` and every other BizApps Open App. They were still on 6.2.1.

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
