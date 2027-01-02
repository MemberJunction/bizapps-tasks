# @mj-biz-apps/tasks-entities-server

## 7.2.0

### Minor Changes

- 52c8289: Add the canonical Meeting spine columns (`Meeting.CoreMeetingID`, `Meeting.SchedulingBookingID` with unique filtered index `UX_Meeting_SchedulingBookingID`, `Meeting.ICalUID`) and declarative IS-A subtype selector (`MeetingType.ExtensionEntity` + `SubtypeSelector: TypeID.ExtensionEntity` on `MJ_BizApps_Tasks: Meetings`) with paired SQL Server and PostgreSQL migrations, register the `tasks.party.meetings` Record Digest source provider (enforcing role-only audience ∩ builder RLS/FLS, unconditional Private exclusion, shared notes, confirmed decisions, and linked follow-up tasks), and wire ClassFactory-discoverable MJ Core adapters for scheduling booking lifecycle (`BizAppsTasksSchedulingBookingHandler` / `BaseSchedulingBookingCreatedHandler`), MJ Meet AI Memory follow-up tasks (`BizAppsTasksMeetingFollowUpTaskWriter` / `BaseMeetingFollowUpTaskWriter` + `BizAppsTasks.WriteMeetingFollowUpTask` remote op), and CRM Activity timeline projection (`ProjectTasksMeetingToActivityTimeline`).
- c8a526d: Scrub internal organization names, personal names, internal repository/issue references, and local machine paths from package comments, unit tests, settings metadata descriptions, scripts, and planning documentation.

### Patch Changes

- a45e233: Export canonical `TASK_ENTITY_NAMES` constant (along with `TaskEntityKey` and `TaskEntityName` types) from `@mj-biz-apps/tasks-entities` covering all `MJ_BizApps_Tasks: *` entities, and adopt `TASK_ENTITY_NAMES` in `@mj-biz-apps/tasks-entities` custom subclasses and `@mj-biz-apps/tasks-entities-server` (`TaskEntityServer`, `TaskDecisionEntityServer`, `TaskCheckInEntityServer`).
- 0b58e3e: Harden Task Type lifecycle automation hooks (`OnCreate`, `OnComplete`, and status transitions) with `TaskLifecycleHookEngine` and native `MJ: Artifacts` linking:

  - Enforce strict transition guards so `OnComplete` (and `OnCancel`/`OnReject`) never re-fire on subsequent edits to already-completed tasks.
  - Add `AsyncLocalStorage`-backed cycle/recursion protection bounded by `TasksLimits.RunawayGuards.MaxLifecycleHookDepth`, plus deterministic in-flight idempotency deduplication.
  - Enforce explicit `ContextUser`, case-insensitive UUID action lookup (`UUIDsEqual`), and FLS field projection (`ProjectEntityValuesForUser`) before constructing hook payloads.
  - Record non-blocking diagnostic `TaskActivity` audit entries on hook failure (with opt-in `Strict` fail mode via `TaskLifecycleHookError`).
  - Automatically capture and idempotently link generated `MJ: Artifacts` returned in hook action output parameters (`ArtifactID`, `ArtifactIDs`, `LinkedArtifacts`) via `MJ_BizApps_Tasks: Task Links`, and export reusable `LinkArtifactsToTask` / `GetTaskLinkedArtifacts` helpers.

- Updated dependencies [1fffb45]
- Updated dependencies [52c8289]
- Updated dependencies [145c152]
- Updated dependencies [a45e233]
- Updated dependencies [ef09eb7]
- Updated dependencies [c8a526d]
- Updated dependencies [ee0f8cd]
- Updated dependencies [dacd888]
- Updated dependencies [0b58e3e]
- Updated dependencies [0e25896]
- Updated dependencies [7a0a09d]
  - @mj-biz-apps/tasks-entities@7.2.0
  - @mj-biz-apps/tasks-core@7.2.0

## 7.1.0

### Minor Changes

- 07af238: Close the write holes the scoped Tasks roles' row filters left open, and fix the hidden-assignee read filters:

  - `TaskAssignmentEntityServer` refuses moving an assignment onto another task when the caller holds a scoped Tasks role, unless they also hold an organization-wide update (an unfiltered update grant, or `Tasks Organization Manager` over both tasks' organizations); a `Tasks Assignee` could move their own assignment onto any task. A caller who holds no scoped role is not affected: their own roles' row filters decide the update, as before. The tasks it checks, for this rule and the approval rule, are read as the system user, so row-level security no longer hides the target task and skips the check. UUIDs are compared with `UUIDsEqual`, and the provider is the entity's own.
  - `TaskEntityServer` refuses changing a saved task's `OrganizationID` under the same rule.
  - New `TaskActivityEntityServer`: for a row-filtered caller, a new activity's `PersonID` is the caller's person, and any other person is refused.
  - Row filters (`metadata/row-level-security-filters/.scoped-roles-rls-filters.json`): the six hidden-assignee exclusions on comments, activities and check-ins now cover assignees that are users (`MJ: Users`) as well as people, and test the caller with `(SELECT COUNT(*) …) = 0` instead of a `NOT IN` that one NULL emptied. All fourteen scoped filters now pass MJ's save-time row-filter screen, which refuses `UNION` (and refused `EXISTS` when these filters were written; MJ `next` now allows it): the caller's-person match is an OR of two `IN` subqueries, and existence tests compare a `COUNT(*)`. The filters are SQL Server text; no PostgreSQL variant is authored yet. They are metadata, so they reach a host with the release's metadata migration.

  See `docs/scoped-roles-and-private-assignees.md`.

- b0a0c24: A new test runs MJ's save-time row-filter screen on every row filter this app ships.

### Patch Changes

- e4a5672: Allow `TaskAccessGuard` (`VerifyTasksReadable` / `CheckTaskChildAccess`) to recognize unsaved `MJ_BizApps_Tasks: Tasks` records already queued as `Create` operations in the exact same active `TransactionGroup` for the exact same user, unblocking multi-level task hierarchy, dependency, and link creation in a single atomic transaction while preserving all RLS security invariants.

  Also ensure `TaskEntityServer` creates a direct `User` `MJ: Access Control Rules` row (projected by MJ Core into `RecordAccessGrant`) when a non-System user or service principal with no linked `Person` (`CreatedByPersonID = null`) creates a task, resolving MemberJunction/bizapps-tasks#296.

- Updated dependencies [49e5498]
- Updated dependencies [2c5bfad]
- Updated dependencies [fd3e1f0]
- Updated dependencies [afa7ce7]
- Updated dependencies [18ece3a]
  - @mj-biz-apps/tasks-core@7.1.0
  - @mj-biz-apps/tasks-entities@7.1.0

## 7.0.0

### Major Changes

- 79a7cf6: Release v7.0.0 for MemberJunction 6.3 (`>=6.3.0-edge.4 <6.4.0`) and `@mj-biz-apps/common-*` `7.x` (`>=7.0.0 <8.0.0`), publishing directly from `next` through `main` and transitioning the 6.2 line (`lts/6.2`) to formal LTS. Includes `V202612180100__v7.0.x__Metadata_Sync` shipping all `next`-only metadata changes since `v1.16.0`.

### Minor Changes

- ddc7357: Add Chief of Staff extensible skills (`Chief of Staff - Tasks`, `Chief of Staff - Work Reports`, `Chief of Staff - Meetings & Transcripts`), typed Task/WorkReport/Meeting actions with `TypedActionPolicyGuard` enforcement and `Role='Briefing'` contributor (`Get My Tasks Briefing`), `TranscriptSourceBase` plugin contract in `@mj-biz-apps/tasks-core` with Zoom and Attached File transcript sources, `Tasks.ExecuteAssignedAgent`, Tasks Rhythm Templates, Tasks Search Entity Document, and PG `PlatformVariants` on Work Report RLS filters.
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

- 851a878: Wave 2 Chief of Staff integration hardening for BizApps Tasks:

  - Enforce `AgentUserPolicyEngine` and `TypedActionPolicyGuard` on all 3 Tasks Remotable Operations (`BizAppsTasks.BulkUpdateTasks`, `BizAppsTasks.InstantiateTemplate`, `BizAppsTasks.RunRecurringPlaybooks`) and `RunRecurringPlaybooksAction`, preserving zero-overhead pass-through for direct human UI calls while enforcing `ReadOnly`, `EntityAccessRules`, and `RequireApprovalForDestructiveActions` inside executing agent contexts.
  - Add canonical `OrganizationID` and case-insensitive `OrganizationName` scoping (covering both external organizations and mirrored `LinkedCompanyID` internal companies) to `Find Tasks`, `Create Task`, and `Get My Tasks Briefing`, and rename `Complete Task` to `Mark Task Complete` (preserving UUID and `CompleteTaskAction` driver class) to prevent tool-name collision with MJ's reserved native control tool `complete_task`.
  - Fix ref-counted re-entrancy in `composite-graph-scope.ts` (`WorkReportEntityServer.Save()` -> `ValidateAsync()`), set `RequestedAt` on supervisor review `AI Agent Requests` in `WorkReportService`, and add missing `UI` role permissions for `Task Check Ins` and `Task Links`.
  - Enrich `TSK-00` Task World with persistent CoS sample data (Organizations, Monthly Financial Close playbook template, submitted Weekly Work Report, and completed meeting with WebVTT transcript) and add deterministic `TSK-09` (`task-cos-typed-skills`) and live-LLM `TSK-10` (`task-cos-live`) integration suites.
  - Polish `ChiefOfStaffWorkReportsComponent` Calm-UX styling (remove decorative callout stripe and ensure 80px bottom scroll clearance).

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

- 22da2f2: Mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive (`IsActive = false`) in dual-dialect SQL migrations (`migrations/` and `migrations-pg/`) while preserving all existing OKR columns on `Task`, exclude inactive/legacy OKR types from active task type selectors and creation paths while keeping historical records readable, add the `GoalsViewComponent` empty state and in-app help text, and update `README.md`, `docs/`, guides, and the Chief of Staff Tasks skill to steer OKR workflows to **BizApps Planning** and reference the **`Import Tasks OKRs`** migration action.
- 1675071: Centralize all BizApps Tasks backend runaway guards, resource guards, briefing bounds, and tuning constants behind the strongly-typed `TasksLimitsResolver` and `BriefingLimitsHelper` in `@mj-biz-apps/tasks-core`, route all Core/Actions/EntitiesServer/Server limit sites through it, add the deterministic classified limits sweep (`scripts/sweep-limits.mjs`) and static standards/limits guard (`scripts/check-standards.mjs`, `npm run check:standards`) enforced in CI, and add comprehensive Vitest unit tests covering limits override propagation and standards validation.
- 9763345: Add additive dual-dialect SQL Server and PostgreSQL migrations for `MJ_BizApps_Tasks: Task Risk Assessments` and `Task.ForecastCompletionDate`, strongly typed `TaskRiskAssessmentEntity` and `TaskRiskAssessmentEntityServer` (atomic root task health/confidence/forecast synchronization), Angular Dual Form Registration Parity, the `Project Risk Analyst` High-tier agent metadata and `ProjectRiskAnalystService` (owner-user execution, batched RunView evidence, strict free/busy privacy guard, ML breach signal integration, and weekly-to-daily final-20% timeline cadence escalation), and typed `Get Project Risk` & `Request Project Risk Review` actions.
- fb688b7: Enforce row-level write and delete authorization on `Tasks` and all task-scoped child entities (`TaskComments`, `TaskAssignments`, `TaskActivities`, `TaskTagLinks`, `TaskDependencies`, `TaskCheckIns`, `TaskRiskAssessments`, `TaskLinks`, `TaskDecisions`, `TaskAgentRuns`, `TaskTimers`, `TaskNotificationLogs`, `TaskTimeEntryLinks`, and `WorkReportItem.TaskID` references):

  - Add shared `TaskAccessGuard` (`VerifyTasksReadable`, `CheckTaskChildAccess`, `RecordEntityDeleteRefusal`) and exact-identity composite task-graph scoping (`EnterTaskGraphScope`, `EnterTaskGraphChildScope`).
  - Harden `TaskEntityServer` to verify task read access on update/delete and parent-task access on subtask creation or reparenting, failing closed when user context is absent or lookups fail.
  - Add server entity subclasses for `TaskComment`, `TaskActivity`, `TaskTagLink`, `TaskDependency`, and `TaskNotificationLog`, and close update/delete/reparenting/spoofed-`OldValues` gaps on existing sibling server classes (`TaskAssignment`, `TaskCheckIn`, `TaskRiskAssessment`, `TaskLink`, `TaskDecision`, `TaskAgentRun`, `TaskTimer`, `TaskTimeEntryLink`, `WorkReportItem`).
  - Add dual-dialect physical-column `Tasks: Writable Tasks` RLS filter and bind `CreateRLSFilterID`, `UpdateRLSFilterID`, `DeleteRLSFilterID` (and missing `ReadRLSFilterID`) across `Tasks` and task-scoped child entities in `metadata/entities/.ui-role-permissions.json`.

- 9ab19a3: Adopt the MJ Core Record Access & Hierarchy RLS Framework (Slice 5B):

  - Replace monolithic `vwPersonReportingChain` RLS SQL walls in `.row-level-security-filters.json` and `.work-report-rls-filters.json` with compact, dual-dialect `Native / Native` `RecordAccessGrant` + `vwUserEffectivePrincipals` + `RecordHierarchyClosure` predicates (including template-generated polymorphic `MeetingLink` filters supporting `Deals`, `Tasks`, and all `RecordGrant`/`Catalog` entities uniformly).
  - Add declarative `MJ: Entity Access Policies` metadata (`metadata/entity-access-policies/.tasks-entity-access-policies.json`) and enable `MaintainClosure` (`Containment`) with `ClosureInheritanceCondition` (`Visibility <> 'Private'`) on `Task.ParentID` so `Private` subtasks suppress `Depth > 0` ancestor edges and stay hidden from parent team peers.
  - Ship dual-DB migration (`V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill`) adding persisted/generated `RecordUUID` / `ScopeRecordUUID` columns and covering indexes on `TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, and `TimesheetSchedule`, dual-DB closure/projection triggers, and atomic single-transaction backfill-before-flip (`RecordAccessModel = 'RecordGrant'`, `HasContainmentClosure = 1` on `Tasks`).
  - Retire `MeetingArtifactPermissionDelegate` cleanly now that `MJ: Artifacts` resolves `DelegateEntityID = Meetings` natively via `__mj.RecordAccessGrant`.

- c4ac4c8: Harden approval authorization across actions, entity servers, and services with typed `ApprovalAuthorizationError` and cross-organization isolation; add dual-dialect LIKE escaping (`BuildLikeClause`/`EscapeLikePattern`) and `TelemetryManager` (`RouteScrubber`-redacted) approval latency tracking; replace recurring-close text markers with an additive dual-dialect filtered unique index (`UX_Task_RecurringPlaybook_Org_Period`) registered edge-only in `release-lines.json`; seed `APPROVAL_REQUEST` approve-then-act hook metadata (`Process Approval Request Outcome`) and add automated end-to-end `AGENT_TASK` dispatch and concurrency tests.
- dc271fc: Standardize UI components, service copy, entity metadata, READMEs, and architectural guides on domain-neutral MemberJunction terminology (replacing third-party product and methodology branding with Board, Work Reports, and 2x HiDPI labels while preserving public TypeScript APIs and `--mj-*` CSS design tokens), repair broken documentation anchors, align accessibility citations to WCAG 2.1 AA (2.4.7 Focus Visible), and enforce ongoing compliance via automated CI verification guards (`check:trademarks`, `check:doc-anchors`, `test:scripts`).
- 0a7310a: Implement `TasksGetMyDayServerOperation` (`BizAppsTasks.GetMyDay`) in `@mj-biz-apps/tasks-entities-server` with agent read policy enforcement, batched `RunView` queries, Person/Organization resolution, and bounded `HorizonDays`/`MaxItems` clamping, and delegate `GetMyTasksBriefingAction` in `@mj-biz-apps/tasks-actions` to `BizAppsTasks.GetMyDay` with a safe fallback when unregistered.
- b133a82: Removes the unreleased, statement-free 1.15 Metadata_Sync placeholder (V202611231320). A database that already ran it keeps a history row for a file that no longer exists; Skyway still migrates it.

### Patch Changes

- 397f250: Update meeting provider and transcript utility imports from `@memberjunction/core-actions` to `@memberjunction/meeting-providers` following MemberJunction/MJ#7504.
- 8007c11: Order pending `TaskDecision` saves before the root `Task` update inside `TaskEntityServer.BuildSavePlan()` when saving an existing approval task. This prevents `TaskOrchestrationService.RecordDecision` terminal decisions (`Approved` / `Rejected`) from hitting `CLOSED_TASK_DECISION_REFUSAL` inside the same transaction while preserving single-transaction atomicity and continuing to refuse decisions on already-closed tasks.
- 9df3ee7: Allow `TaskAssignmentEntityServer.ValidateAsync()` to inspect an unsaved in-flight parent `Task` during composite `task.Save()` creation (such as Home dashboard Quick Add) instead of failing closed on a pre-insert database lookup, while preserving full approval-assignment authorization rules and RLS denial for standalone or saved-task assignment writes.
- 09df0ec: Remove temporary `ai-policy-compat` shims now that CI builds directly against MJ `next`, and remove `metadata/task-types-planning/` so Planning owns the `PRIORITY` task-type `ExtensionEntity` metadata directly.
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
- Updated dependencies [6c62e38]
- Updated dependencies [22da2f2]
- Updated dependencies [1675071]
- Updated dependencies [9763345]
- Updated dependencies [6a3c4b5]
- Updated dependencies [2894c07]
- Updated dependencies [570ba06]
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
- Updated dependencies [b133a82]
  - @mj-biz-apps/tasks-core@7.0.0
  - @mj-biz-apps/tasks-entities@7.0.0

## 1.13.0

### Patch Changes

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

- 20d8ecd: Add an optional server-side check on who may decide an approval task (bc-aidp-next-golive#320 §3). A new `TaskDecisionEntityServer` refuses a Task Decision on an approval-type task (`TaskType.IsApproval`) unless the signed-in user holds an active (Pending or InProgress) assignment on the task (through a linked Person, or assigned as the user directly), the decision is attributed to their own Person or to nobody, a named `TaskAssignmentID` is their own, and they did not create the task. Holders of the role named by the new `SelfApprovalExemptRole` setting may decide a task they created, as an assignee. Controlled by the new Tasks application setting `PreventSelfApproval`, which is off by default, so existing installs behave as before. Adds `TasksSettings`, a read-only typed façade over MJ application settings for the Tasks app (no in-process override), and the two setting rows in `metadata/application-settings`.

  `TaskEntityServer` now records a new task's creator: when the caller leaves `CreatedByPersonID` unset, it is set to the signed-in user's Person (unchanged when the caller supplies one, or when the user has no Person), and a recorded creator can no longer be changed. Task creation fails if that Person lookup fails. This applies whether or not `PreventSelfApproval` is on.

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

### Patch Changes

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

### Patch Changes

- Updated dependencies [0064e26]
- Updated dependencies [0592ecc]
  - @mj-biz-apps/tasks-entities@1.4.0
  - @mj-biz-apps/tasks-core@1.4.0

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

### Patch Changes

- Updated dependencies [160cf67]
  - @mj-biz-apps/tasks-entities@1.1.0
  - @mj-biz-apps/tasks-core@1.1.0

## 1.0.1

### Patch Changes

- @mj-biz-apps/tasks-core@1.0.1
- @mj-biz-apps/tasks-entities@1.0.1
