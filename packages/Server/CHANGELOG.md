# @mj-biz-apps/tasks-server

## 7.2.0

### Minor Changes

- 52c8289: Add the canonical Meeting spine columns (`Meeting.CoreMeetingID`, `Meeting.SchedulingBookingID` with unique filtered index `UX_Meeting_SchedulingBookingID`, `Meeting.ICalUID`) and declarative IS-A subtype selector (`MeetingType.ExtensionEntity` + `SubtypeSelector: TypeID.ExtensionEntity` on `MJ_BizApps_Tasks: Meetings`) with paired SQL Server and PostgreSQL migrations, register the `tasks.party.meetings` Record Digest source provider (enforcing role-only audience ∩ builder RLS/FLS, unconditional Private exclusion, shared notes, confirmed decisions, and linked follow-up tasks), and wire ClassFactory-discoverable MJ Core adapters for scheduling booking lifecycle (`BizAppsTasksSchedulingBookingHandler` / `BaseSchedulingBookingCreatedHandler`), MJ Meet AI Memory follow-up tasks (`BizAppsTasksMeetingFollowUpTaskWriter` / `BaseMeetingFollowUpTaskWriter` + `BizAppsTasks.WriteMeetingFollowUpTask` remote op), and CRM Activity timeline projection (`ProjectTasksMeetingToActivityTimeline`).
- 145c152: Add generic Chief of Staff email/chat task proposal guardrail skill instructions and native 1-click approve/dismiss task proposal actions and post-commit request handler.
- c8a526d: Scrub internal organization names, personal names, internal repository/issue references, and local machine paths from package comments, unit tests, settings metadata descriptions, scripts, and planning documentation.
- f9fb2b5: Add BizApps Tasks Record Digest source metadata (`tasks.party.open`) for Person and Organization profiles along with the `TasksPartyOpenDigestProvider` server plugin, builder-and-audience RLS/FLS intersection, and startup-order-independent registry hook.

  Prerequisites: requires MemberJunction `6.3.x` with Record Digests schema (`MJ: Record Digest Type Sources`) and `mj-bizapps-common >= 7.2.0` providing the canonical `common.person.professional` and `common.organization.profile` Record Digest Types.

- dacd888: Add structured `Task.Configuration` JSON support and custom Task Type UI takeover plugins for the Task Detail Inspector:

  - **Schema & ORM (`Task.Configuration`)**: Add additive `Configuration` (`NVARCHAR(MAX) NULL` / `TEXT NULL`) column on `Task` with dual-engine SQL Server + PostgreSQL migrations, `JSONType = 'TaskConfiguration'` entity field metadata, regenerated views/stored procedures/GraphQL types, and typed `GetParsedConfiguration()` / `SetParsedConfiguration()` accessors on `TaskEntity`.
  - **Core Helpers (`@mj-biz-apps/tasks-core`)**: Export `TaskJsonValue`, `TaskJsonObject`, `TaskConfigurationChecklistItem`, `TaskConfigurationDisplayOptions`, `TaskConfiguration`, plus pure defensive helpers `ParseTaskConfiguration`, `SerializeTaskConfiguration`, `GetTaskTypeAttributes`, `MergeTaskTypeAttributes`, and `MergeTaskConfiguration`.
  - **Task Detail Plugins (`@mj-biz-apps/tasks-ng`)**: Extend `TaskDetailContributionMetadata` with `taskTypeCodes` (case-insensitive matching) and `mode: 'append' | 'replace-body'` (defaulting to `'append'`), extend `TaskDetailContributionContext` with `TaskTypeCode`, `TaskConfiguration`, and `SaveTaskConfiguration`, add `MatchesTaskDetailContributionTypeCode` and `ResolveTaskDetailContributionPlan`, and update `TaskDetailPanelComponent` / `TaskDetailContributionsSlotComponent` to support body replacement with header chrome preservation, append contributions, optional standard-fields toggle, and graceful fallback.

- 0e25896: Add Cross-App Workspace Projects integration for BizApps Tasks:

  - **Database schema & dual-DB parity:** Add nullable `Task.ProjectID` (`UNIQUEIDENTIFIER NULL` / `UUID NULL`) with `CONSTRAINT [FK_Task_Project] FOREIGN KEY ([ProjectID]) REFERENCES [${mjSchema}].[Project]([ID])`, `MS_Description`, CodeGen-managed `IDX_AUTO_MJ_FKEY_Task_ProjectID`, `vwTasksGenerated` / layered `vwTasks` virtual `Project` projection, `spCreateTask`/`spUpdateTask` updates, and deterministic split-bake PostgreSQL parity (`V202701011700__v7.2.x__Task_ProjectID_FK`).
  - **`MJ: Projects` Form Contribution (`Tasks & Workstreams` tab):** Register `ProjectTasksWorkstreamsPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:MJ: Projects:tasks-workstreams')`) in `@mj-biz-apps/tasks-ng` displaying direct `Task.ProjectID` tasks (and, on MemberJunction `6.3.x` hosts with `MJ: Project Record Links`, polymorphically linked tasks) with root and mid-tree workstream progress rollups, statuses, due dates, assignees, truncation notice, and 1-click **Add Task / Workstream** creation using 100% `--mj-*` semantic tokens.
  - **Workspace Project pills on Task surfaces:** Display clickable **Workspace Project** pills in `TaskHeaderPanel` and `TaskDetailPanelComponent` whenever `Task.ProjectID` (or, when available, `MJ: Project Record Links`) is set and the user has read access to `MJ: Projects`, navigating directly to the `MJ: Projects` record form.
  - **Shared batched loaders & documentation:** Export `LoadProjectTasksAndWorkstreams`, `LoadWorkspaceProjectsForTask`, and pure merge/rollup/filter helpers from `@mj-biz-apps/tasks-core`, and add `docs/WORKSPACE_PROJECTS.md`.

- 7a0a09d: Wave 4 Unified Inbox notifications: add pluggable `TaskApprovalNotificationCard` (`BaseNotificationCardDriver` + `BaseNotificationCardComponent`) and `BaseTaskApprovalDetailPlugin` / `BaseTaskApprovalDetailComponent` plugin registry, add `Task Approval Requested` / `Task Blocked` / `Task Comment` notification types, flip `Task Completed` to `DefaultEmail: false` (`DefaultPriority: Low`), eliminate direct `MJ: User Notifications` writes in `TaskNotificationHandler`, suppress duplicate Collaboration Space task notifications, and auto-stamp `ActionCompletedAt` when a `TaskDecision` settles.

### Patch Changes

- 4eb9299: Preserve `@memberjunction/actions-base` exports (including `ActionResult`) via `importOriginal` in `project-risk-actions.integration.test.ts` so the test mock stays compatible with `@memberjunction/ai-agents`.
- Updated dependencies [1fffb45]
- Updated dependencies [52c8289]
- Updated dependencies [145c152]
- Updated dependencies [a45e233]
- Updated dependencies [f2f778d]
- Updated dependencies [ef09eb7]
- Updated dependencies [c8a526d]
- Updated dependencies [ee0f8cd]
- Updated dependencies [dacd888]
- Updated dependencies [0b58e3e]
- Updated dependencies [0e25896]
- Updated dependencies [7a0a09d]
  - @mj-biz-apps/tasks-entities@7.2.0
  - @mj-biz-apps/tasks-core@7.2.0
  - @mj-biz-apps/tasks-entities-server@7.2.0
  - @mj-biz-apps/tasks-actions@7.2.0

## 7.1.0

### Minor Changes

- 49e5498: Assignee- and organization-scoped access for apps that do not give their users `UI`, and private assignees:

  - Roles `Tasks Assignee` (the tasks assigned to the user, as their BizApps Common person or as their user; only their own assignment row), `Tasks Organization Manager` and `Tasks Organization Viewer` (tasks whose `OrganizationID` is a BizApps Common organization the user belongs to through an Active Member/Employee/Board Member/Volunteer relationship), with fourteen `Tasks: …` row filters on Tasks, Task Assignments, Task Comments, Task Activities, Task Links and Task Check Ins (create and update filtered the same way) and unfiltered read of the Task Types, Task Roles and Task Type Status catalogs. Metadata only (`metadata/security-roles`, `row-level-security-filters/.scoped-roles-rls-filters.json`, `entities/.scoped-role-permissions.json`).
  - Migration `V202612180200__v7.1.x__TaskAssignment_Assignee_Privacy.sql`: `TaskAssignment.HideAssigneeIdentity` (default 0) and `TaskAssignment.AssigneeLabel`. A hidden assignment row is read only by its assignee and by readers allowed every assignment of the task; comments, activities and check-ins a hidden assignee wrote are withheld from the Assignee and Viewer roles.
  - Remote Operation `BizAppsTasks.GetTaskAssignees` (`BizAppsTasksGetTaskAssigneesOperation`): a task's assignees as the caller may see them, with a hidden assignee's label (`AssigneeLabel`, else `Reviewer 2`) and no IDs for anyone but the assignee and the organization's staff. Labels and the reveal rule are `TaskAssigneePrivacy` in `@mj-biz-apps/tasks-core`.
  - Standalone component `<bizapps-task-assignees [TaskID] [Provider]>` that shows that list and reads nothing else.
  - Integration bundle `task-scoped-roles` (SR1–SR6); `test-harnesses/integration.mjs` now refreshes the user cache through the provider.

  See `docs/scoped-roles-and-private-assignees.md`. The PostgreSQL counterparts are under `migrations-pg/`, stamped `needs-hand-rebaked` and not yet applied to PostgreSQL.

### Patch Changes

- 375e632: Fix `teardown/` and `teardown-pg/` `V1`/`V2` scripts so `mj app remove mj-bizapps-tasks` cleanly removes `AIAgentRhythmTemplate` rows and clears `AIAgentContextItem`/`AIAgentLearningCycleProposal` references before deleting `AISkill`, covers the `daily-work-report` rhythm template key, and nulls Action FKs on `TaskType`/`TaskTypeStatus`/`TaskNotificationConfig` before deleting `Action` rows.
- Updated dependencies [49e5498]
- Updated dependencies [2c5bfad]
- Updated dependencies [fd3e1f0]
- Updated dependencies [07af238]
- Updated dependencies [e4a5672]
- Updated dependencies [afa7ce7]
- Updated dependencies [18ece3a]
- Updated dependencies [b0a0c24]
  - @mj-biz-apps/tasks-core@7.1.0
  - @mj-biz-apps/tasks-entities@7.1.0
  - @mj-biz-apps/tasks-entities-server@7.1.0
  - @mj-biz-apps/tasks-actions@7.1.0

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

- 485f834: Implement Chief of Staff Tasks Plan Phases T1–T3 (Wave 6):

  - **Phase T1 (Security & Foundations):**
    - Remove unfiltered `Developer` and `Integration` grants across all 9 meeting entities (D5) and bind dual-dialect (SQL Server + PostgreSQL) `Tasks: Visible Meeting Notes` (Notes + Decisions) and `Tasks: Visible Meeting Transcripts` RLS filters on the `UI` role.
    - Register `MeetingArtifactPermissionDelegate` (`BaseArtifactPermissionDelegate` for `MJ_BizApps_Tasks: Meetings`) and stamp `DelegateEntityID`/`DelegateRecordID` when publishing Shared meeting notes as MJ Docs so document visibility tracks the meeting audience.
    - Inherit `MeetingType.DefaultVisibility` (`'Private'` for 1:1 types) in `MeetingEntityServer` so GraphQL and direct CRUD creates match `MeetingService.create`.
    - Enforce `Scope = 'Private'` owner exclusivity in `MeetingNoteEntityServer`, front-load every authorization and target-task read check in `ProcessMeetingTranscriptAction` and `AcceptMeetingCommitmentsAction` before any external fetch or write, and redact attendee/inline emails before LLM prompt execution.
  - **Phase T2 (Transcripts, Decisions & Notes Library):**
    - Open `ProcessMeetingTranscript` / `MeetingNotesService.draftFromTranscript` to any meeting attendee for their own `Scope = 'Private'` notes (D8) while keeping `Scope = 'Shared'` organizer/admin only, and add `PublishMeetingNoteToSharedAction` (`Publish Meeting Note to Shared`).
    - Chunk long transcripts across `MaxMeetingTranscriptChars` instead of rejecting them, persist structured `MeetingDecision` rows linked to `MJ: Transcript Segments` and `PassageRef`, and enable scoped search + Entity Documents for `Meeting Notes` and `Meeting Decisions`.
    - Add `MeetingEndedTranscriptPollJob` (`ScheduledJobMeetingEndedTranscriptPoll`, shipped `Paused` by default) to mark ended meetings `Completed` and poll platform transcript providers within a bounded retry window and attempt cap before issuing a one-time notice.
  - **Phase T3 (Self-Maintaining Tasks):**
    - Opt `MJ_BizApps_Tasks: Tasks` into `'FIELD_SUGGESTION'` comments and add `MeetingTaskSuggestionService` + `ProposeTaskUpdatesFromTextAction` to extract task completion, due-date, and priority updates from meetings, email, SMS, and conversations into grouped `MJ: Field Suggestions` with opaque passage locators and polymorphic evidence references.
    - Verify completion claims against caller-visible child subtasks, blocking dependencies, and linked `bizapps-tasks-github` PRs/Issues (refreshing stale `LastSyncedAt` via `Sync GitHub Repository Tasks`), refusing auto-close on contradictions and supporting full undo restoration of `PreviousValue` under D9 (auto-apply off by default).

- 6c62e38: Replace app-local `VideoProvider` table and `VideoProviderBase`/`ZoomVideoProvider` with real upward foreign keys to MJ Core `MJ: Meeting Providers` (`Meeting.MeetingProviderID`, `MeetingSeries.MeetingProviderID`, `MeetingType.DefaultMeetingProviderID`) and delegate platform meeting provisioning/updates/cancellation to `@memberjunction/core-actions`'s `BaseMeetingProvider` (MJ PR #7139 Wave 8).

  Requires MJ Core `>= 6.3.0-edge.4` (shipping MJ PR #7241 `MeetingProvider.MeetingDriverClass` and `BaseMeetingProvider`). Package pins and `mj-app.json` `mjVersionRange` will be bumped to `6.3.0-edge.4` alongside `pnpm-lock.yaml` once MJ publishes `6.3.0-edge.4` to npm.

- ef2cc81: Distill the 9 MJ 6.3 (`next`-only) edge migrations into a single consolidated migration pair (`V202612180000__v7.0.x__MJ_6_3_Consolidated_Edge.sql` / `.pg.sql`) stamped +1 week after the latest `lts/6.2` migration (`V202612101500__v1.16.x__Metadata_Sync.sql`), fix pre-existing PG 17 SQL errors in the consolidated PostgreSQL counterpart, and port the band-aware migration timestamp watermark check to `changes.yml`.
- 1675071: Centralize all BizApps Tasks backend runaway guards, resource guards, briefing bounds, and tuning constants behind the strongly-typed `TasksLimitsResolver` and `BriefingLimitsHelper` in `@mj-biz-apps/tasks-core`, route all Core/Actions/EntitiesServer/Server limit sites through it, add the deterministic classified limits sweep (`scripts/sweep-limits.mjs`) and static standards/limits guard (`scripts/check-standards.mjs`, `npm run check:standards`) enforced in CI, and add comprehensive Vitest unit tests covering limits override propagation and standards validation.
- 9763345: Add additive dual-dialect SQL Server and PostgreSQL migrations for `MJ_BizApps_Tasks: Task Risk Assessments` and `Task.ForecastCompletionDate`, strongly typed `TaskRiskAssessmentEntity` and `TaskRiskAssessmentEntityServer` (atomic root task health/confidence/forecast synchronization), Angular Dual Form Registration Parity, the `Project Risk Analyst` High-tier agent metadata and `ProjectRiskAnalystService` (owner-user execution, batched RunView evidence, strict free/busy privacy guard, ML breach signal integration, and weekly-to-daily final-20% timeline cadence escalation), and typed `Get Project Risk` & `Request Project Risk Review` actions.
- 9ab19a3: Adopt the MJ Core Record Access & Hierarchy RLS Framework (Slice 5B):

  - Replace monolithic `vwPersonReportingChain` RLS SQL walls in `.row-level-security-filters.json` and `.work-report-rls-filters.json` with compact, dual-dialect `Native / Native` `RecordAccessGrant` + `vwUserEffectivePrincipals` + `RecordHierarchyClosure` predicates (including template-generated polymorphic `MeetingLink` filters supporting `Deals`, `Tasks`, and all `RecordGrant`/`Catalog` entities uniformly).
  - Add declarative `MJ: Entity Access Policies` metadata (`metadata/entity-access-policies/.tasks-entity-access-policies.json`) and enable `MaintainClosure` (`Containment`) with `ClosureInheritanceCondition` (`Visibility <> 'Private'`) on `Task.ParentID` so `Private` subtasks suppress `Depth > 0` ancestor edges and stay hidden from parent team peers.
  - Ship dual-DB migration (`V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill`) adding persisted/generated `RecordUUID` / `ScopeRecordUUID` columns and covering indexes on `TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, and `TimesheetSchedule`, dual-DB closure/projection triggers, and atomic single-transaction backfill-before-flip (`RecordAccessModel = 'RecordGrant'`, `HasContainmentClosure = 1` on `Tasks`).
  - Retire `MeetingArtifactPermissionDelegate` cleanly now that `MJ: Artifacts` resolves `DelegateEntityID = Meetings` natively via `__mj.RecordAccessGrant`.

- c4ac4c8: Harden approval authorization across actions, entity servers, and services with typed `ApprovalAuthorizationError` and cross-organization isolation; add dual-dialect LIKE escaping (`BuildLikeClause`/`EscapeLikePattern`) and `TelemetryManager` (`RouteScrubber`-redacted) approval latency tracking; replace recurring-close text markers with an additive dual-dialect filtered unique index (`UX_Task_RecurringPlaybook_Org_Period`) registered edge-only in `release-lines.json`; seed `APPROVAL_REQUEST` approve-then-act hook metadata (`Process Approval Request Outcome`) and add automated end-to-end `AGENT_TASK` dispatch and concurrency tests.
- dc271fc: Standardize UI components, service copy, entity metadata, READMEs, and architectural guides on domain-neutral MemberJunction terminology (replacing third-party product and methodology branding with Board, Work Reports, and 2x HiDPI labels while preserving public TypeScript APIs and `--mj-*` CSS design tokens), repair broken documentation anchors, align accessibility citations to WCAG 2.1 AA (2.4.7 Focus Visible), and enforce ongoing compliance via automated CI verification guards (`check:trademarks`, `check:doc-anchors`, `test:scripts`).
- eeb37b7: Prepare `bizapps-tasks` for BizApps Planning's IS-A `Priority Tasks` extension: rewrite Task metric and check-in metadata descriptions and TypeScript JSDoc to document generic measurable task usage without DDL changes, configure `ExtensionEntity: "MJ_BizApps_Planning: Priority Tasks"` on the `PRIORITY` task type (`metadata/task-types-planning/`, gated by `@env:MJ_BIZAPPS_PLANNING_INSTALLED`), mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive, export generic task-type filtering helpers, filter Planning-owned and inactive OKR task types out of generic Tasks creation and bulk-reassignment menus, and restore workspace links in `pnpm-lock.yaml`.
- b133a82: Removes the unreleased, statement-free 1.15 Metadata_Sync placeholder (V202611231320). A database that already ran it keeps a history row for a file that no longer exists; Skyway still migrates it.

### Patch Changes

- 570ba06: Sync TypeGraphQL output/input types (`mjBizAppsTasksTask_`, `CreatemjBizAppsTasksTaskInput`, `UpdatemjBizAppsTasksTaskInput`) and generated `mjBizAppsTasksTaskEntity` / Zod schema with the `RecurrenceTemplateID`, `RecurrencePeriodKey`, and virtual `RecurrenceTemplate` fields added in `V202611230210__v1.16.x__Recurring_Playbook_Unique_Index`.
- b976cca: Replace copied `@memberjunction/core` limits types and runtime reflection shims in `TasksLimits.ts` with direct imports of `LimitsConfigResolver`, `MJLimitsConfig`, and `MJLimitsOverride` from `@memberjunction/core@6.3.0-edge.2`, convert `TasksLimitsResolver` to extend `BaseSingleton<TasksLimitsResolver>`, bump `@memberjunction/*` pins to `6.3.0-edge.2`, and add a deterministic dual-dialect relational RLS integration test verifying Software Factory work items remain visible to the factory's `run-as` user under `Team` visibility RLS.
- a6db1af: Expose persisted computed `RecordUUID` / `ScopeRecordUUID` read-only GraphQL fields on the 6 link/scope ObjectTypes (`TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, `TimesheetSchedule`) matching the `EntityField` metadata added in PR #278.
- 52d4af0: Workflow Human steps and agents' questions can now be answered as Tasks tasks.

  - **Workflow steps.** Name `provider: 'BizAppsTasks'` on a Human step and, when the workflow reaches it, Tasks raises an approval task (assignees, the record it is about, a due date) linked to the step. Deciding the task completes the step and writes the decision into the workflow payload under `approval` (`Outcome`, `Approved`, `Notes`, `DecidedByPersonID`), so the workflow can branch on it. Only a recorded decision approves; a task closed without one completes the step with `Approved: false`.
  - **The install's default.** The provider declares `CanBeDefault`, so an install that sets `humanTasks.defaultProvider: 'BizAppsTasks'` in `mj.config.cjs` sends it every Human step that names no provider, and every agent's question (a Chat step's feedback request). Without that setting nothing changes.
  - **Agents' questions.** The task goes to the user the request names, else the user who ran the agent, and is linked to the `MJ: AI Agent Requests` row. Deciding it answers the request through MJ (`AnswerAgentRequestFromProvider`), which resumes the agent: an approving decision approves, a rejecting one rejects, a task completed without a decision responds with its completion notes. A task cancelled without a decision leaves the question open in MJ's inbox. Answering in MJ first cancels the task.
  - **Links.** A task can be linked to a workflow step or an agent request only by the provider that raised it.

  Requires a MemberJunction release that carries human-task providers in `@memberjunction/ai-core-plus` and `AnswerAgentRequestFromProvider` in `@memberjunction/ai-agents` (6.3 edge or later).

- Updated dependencies [c1c4cb0]
- Updated dependencies [3233fd7]
- Updated dependencies [ddc7357]
- Updated dependencies [4df66bf]
- Updated dependencies [320d2c3]
- Updated dependencies [851a878]
- Updated dependencies [485f834]
- Updated dependencies [b016491]
- Updated dependencies [6c62e38]
- Updated dependencies [22da2f2]
- Updated dependencies [1675071]
- Updated dependencies [9763345]
- Updated dependencies [6a3c4b5]
- Updated dependencies [2894c07]
- Updated dependencies [397f250]
- Updated dependencies [3c167ff]
- Updated dependencies [8007c11]
- Updated dependencies [570ba06]
- Updated dependencies [9df3ee7]
- Updated dependencies [662b039]
- Updated dependencies [fb688b7]
- Updated dependencies [4b2679c]
- Updated dependencies [37a73b8]
- Updated dependencies [79a7cf6]
- Updated dependencies [b976cca]
- Updated dependencies [9ab19a3]
- Updated dependencies [09df0ec]
- Updated dependencies [96b578b]
- Updated dependencies [c4ac4c8]
- Updated dependencies [dc271fc]
- Updated dependencies [e5a73ce]
- Updated dependencies [eeb37b7]
- Updated dependencies [0df595b]
- Updated dependencies [0a7310a]
- Updated dependencies [b133a82]
- Updated dependencies [52d4af0]
  - @mj-biz-apps/tasks-actions@7.0.0
  - @mj-biz-apps/tasks-core@7.0.0
  - @mj-biz-apps/tasks-entities@7.0.0
  - @mj-biz-apps/tasks-entities-server@7.0.0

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
