# @mj-biz-apps/tasks-actions

## 7.2.0

### Minor Changes

- 145c152: Add generic Chief of Staff email/chat task proposal guardrail skill instructions and native 1-click approve/dismiss task proposal actions and post-commit request handler.
- f2f778d: Add shipped Guided Tours, Learning Paths, and UI tour anchors.
- c8a526d: Scrub internal organization names, personal names, internal repository/issue references, and local machine paths from package comments, unit tests, settings metadata descriptions, scripts, and planning documentation.

### Patch Changes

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

### Patch Changes

- Updated dependencies [49e5498]
- Updated dependencies [2c5bfad]
- Updated dependencies [fd3e1f0]
- Updated dependencies [afa7ce7]
- Updated dependencies [18ece3a]
  - @mj-biz-apps/tasks-core@7.1.0
  - @mj-biz-apps/tasks-entities@7.1.0

## 7.0.0

### Major Changes

- 320d2c3: Breaking (6.x): Move meeting transcript storage, source drivers, and transcript parsing onto MJ Core (`MJ: Transcripts`, `MJ: Transcription Runs`, `MJ: Transcript Segments`, `@memberjunction/core-actions`), drop `Meeting.TranscriptFileID` and legacy Tasks-local transcript source/parser classes (`TranscriptSourceBase`, `ZoomTranscriptSource`, `AttachedFileTranscriptSource`, `transcript-parsing.ts`), and add the slim `MeetingTranscript` join table, `MeetingDecision` table, `Meeting` retry/notetaker columns, and `MeetingNote` private/shared scope and publish provenance. Existing non-null `Meeting.TranscriptFileID` attachments are preserved as `MeetingLink` rows (`Description = 'Migrated legacy transcript file attachment'`) pointing at `MJ: Files` and can be re-ingested into `MJ: Transcripts` via `Process Meeting Transcript` with `FileID`.
- 79a7cf6: Release v7.0.0 for MemberJunction 6.3 (`>=6.3.0-edge.4 <6.4.0`) and `@mj-biz-apps/common-*` `7.x` (`>=7.0.0 <8.0.0`), publishing directly from `next` through `main` and transitioning the 6.2 line (`lts/6.2`) to formal LTS. Includes `V202612180100__v7.0.x__Metadata_Sync` shipping all `next`-only metadata changes since `v1.16.0`.

### Minor Changes

- c1c4cb0: Align `Tasks.PublishMeetingNoteAsMJDoc` action metadata (`MeetingNoteID` parameter `Type: "Both"`) and handler output echoing, add the dual-DBMS `artifact-convergence` integration suite and multi-domain SQL seed fixtures (`scripts/seed-artifact-convergence.sql`), document the Category A/B/C MJ Docs convergence rubric across packages, and enforce PostgreSQL split-bake provenance checks in CI.
- 3233fd7: Add additive nullable `ArtifactID` foreign keys (`[__mj].[Artifact]([ID])`) and filtered non-clustered indexes (`WHERE [ArtifactID] IS NOT NULL`) to `[__mj_BizAppsTasks].[WorkReport]` (Category A MJ Doc backing) and `[__mj_BizAppsTasks].[MeetingNote]` (Category B hybrid scratchpad + publishable MJ Doc) with deterministic split-bake PostgreSQL parity, batched `ArtifactDualReadResolver` dual-read resolution, idempotent `Tasks.PublishMeetingNoteAsMJDoc` server action, and Angular `<mj-artifact-viewer-panel>` integration with legacy `Body` fallback and `'Publish as MJ Doc'` / `'Live Scratchpad'` UX.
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

- b016491: Add `TaskMeetingNotetaker` (`BaseNotetaker` subclass), `MJNotetakerTranscriptSource` core-transcript reader, and `TaskMeeting` NotetakerType metadata seed (Wave 7).
- 22da2f2: Mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive (`IsActive = false`) in dual-dialect SQL migrations (`migrations/` and `migrations-pg/`) while preserving all existing OKR columns on `Task`, exclude inactive/legacy OKR types from active task type selectors and creation paths while keeping historical records readable, add the `GoalsViewComponent` empty state and in-app help text, and update `README.md`, `docs/`, guides, and the Chief of Staff Tasks skill to steer OKR workflows to **BizApps Planning** and reference the **`Import Tasks OKRs`** migration action.
- 1675071: Centralize all BizApps Tasks backend runaway guards, resource guards, briefing bounds, and tuning constants behind the strongly-typed `TasksLimitsResolver` and `BriefingLimitsHelper` in `@mj-biz-apps/tasks-core`, route all Core/Actions/EntitiesServer/Server limit sites through it, add the deterministic classified limits sweep (`scripts/sweep-limits.mjs`) and static standards/limits guard (`scripts/check-standards.mjs`, `npm run check:standards`) enforced in CI, and add comprehensive Vitest unit tests covering limits override propagation and standards validation.
- 9763345: Add additive dual-dialect SQL Server and PostgreSQL migrations for `MJ_BizApps_Tasks: Task Risk Assessments` and `Task.ForecastCompletionDate`, strongly typed `TaskRiskAssessmentEntity` and `TaskRiskAssessmentEntityServer` (atomic root task health/confidence/forecast synchronization), Angular Dual Form Registration Parity, the `Project Risk Analyst` High-tier agent metadata and `ProjectRiskAnalystService` (owner-user execution, batched RunView evidence, strict free/busy privacy guard, ML breach signal integration, and weekly-to-daily final-20% timeline cadence escalation), and typed `Get Project Risk` & `Request Project Risk Review` actions.
- 6a3c4b5: Expand `Task.Visibility` allowed values to `Team`, `Private`, and `Organization` with default `Team` via additive dual-dialect SQL Server and PostgreSQL migrations, entity and action metadata updates, and updated TypeScript/Zod entity definitions and typed action helpers.
- 9ab19a3: Adopt the MJ Core Record Access & Hierarchy RLS Framework (Slice 5B):

  - Replace monolithic `vwPersonReportingChain` RLS SQL walls in `.row-level-security-filters.json` and `.work-report-rls-filters.json` with compact, dual-dialect `Native / Native` `RecordAccessGrant` + `vwUserEffectivePrincipals` + `RecordHierarchyClosure` predicates (including template-generated polymorphic `MeetingLink` filters supporting `Deals`, `Tasks`, and all `RecordGrant`/`Catalog` entities uniformly).
  - Add declarative `MJ: Entity Access Policies` metadata (`metadata/entity-access-policies/.tasks-entity-access-policies.json`) and enable `MaintainClosure` (`Containment`) with `ClosureInheritanceCondition` (`Visibility <> 'Private'`) on `Task.ParentID` so `Private` subtasks suppress `Depth > 0` ancestor edges and stay hidden from parent team peers.
  - Ship dual-DB migration (`V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill`) adding persisted/generated `RecordUUID` / `ScopeRecordUUID` columns and covering indexes on `TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, and `TimesheetSchedule`, dual-DB closure/projection triggers, and atomic single-transaction backfill-before-flip (`RecordAccessModel = 'RecordGrant'`, `HasContainmentClosure = 1` on `Tasks`).
  - Retire `MeetingArtifactPermissionDelegate` cleanly now that `MJ: Artifacts` resolves `DelegateEntityID = Meetings` natively via `__mj.RecordAccessGrant`.

- c4ac4c8: Harden approval authorization across actions, entity servers, and services with typed `ApprovalAuthorizationError` and cross-organization isolation; add dual-dialect LIKE escaping (`BuildLikeClause`/`EscapeLikePattern`) and `TelemetryManager` (`RouteScrubber`-redacted) approval latency tracking; replace recurring-close text markers with an additive dual-dialect filtered unique index (`UX_Task_RecurringPlaybook_Org_Period`) registered edge-only in `release-lines.json`; seed `APPROVAL_REQUEST` approve-then-act hook metadata (`Process Approval Request Outcome`) and add automated end-to-end `AGENT_TASK` dispatch and concurrency tests.
- dc271fc: Standardize UI components, service copy, entity metadata, READMEs, and architectural guides on domain-neutral MemberJunction terminology (replacing third-party product and methodology branding with Board, Work Reports, and 2x HiDPI labels while preserving public TypeScript APIs and `--mj-*` CSS design tokens), repair broken documentation anchors, align accessibility citations to WCAG 2.1 AA (2.4.7 Focus Visible), and enforce ongoing compliance via automated CI verification guards (`check:trademarks`, `check:doc-anchors`, `test:scripts`).
- b133a82: Removes the unreleased, statement-free 1.15 Metadata_Sync placeholder (V202611231320). A database that already ran it keeps a history row for a file that no longer exists; Skyway still migrates it.

### Patch Changes

- 397f250: Update meeting provider and transcript utility imports from `@memberjunction/core-actions` to `@memberjunction/meeting-providers` following MemberJunction/MJ#7504.
- 3c167ff: Align TaskMeetingNotetaker unit test provider stub and clock injection with MJ Core BaseNotetaker host-record read checks and 24-hour disclosure age bounds.
- 09df0ec: Remove temporary `ai-policy-compat` shims now that CI builds directly against MJ `next`, and remove `metadata/task-types-planning/` so Planning owns the `PRIORITY` task-type `ExtensionEntity` metadata directly.
- 0a7310a: Implement `TasksGetMyDayServerOperation` (`BizAppsTasks.GetMyDay`) in `@mj-biz-apps/tasks-entities-server` with agent read policy enforcement, batched `RunView` queries, Person/Organization resolution, and bounded `HorizonDays`/`MaxItems` clamping, and delegate `GetMyTasksBriefingAction` in `@mj-biz-apps/tasks-actions` to `BizAppsTasks.GetMyDay` with a safe fallback when unregistered.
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

## 1.12.0

## 1.11.1

## 1.11.0

## 1.10.0

## 1.9.0

## 1.8.0

## 1.7.2

## 1.7.1

## 1.7.0

### Minor Changes

- 8e01ce2: A task type can post each new assignment to a Microsoft Teams channel.

  - New action **Post Task Assignment to Teams** (`Tasks.PostAssignmentToTeams`). Set it as a Task Type's `OnAssignActionID`. It posts an Adaptive Card with the task, the assignee and, when the credential has an `explorerUrl`, a link to the task.
  - The webhook URL lives in a credential of the new **Teams Channel Webhook** type. The action uses the credential named in `CredentialName`, else the one named after the task type's `Code`, else the type's default. Office 365 connector and Power Automate Workflows webhook URLs are both accepted. A fallback to the default credential is logged. A `TaskTypeID` that is not a UUID fails with `INVALID_TASK_TYPE`. Task, type and assignee names are markdown-escaped on the card.
  - The OnAssign hook now also passes `TaskTypeID`, `AssigneePersonID` and `AssigneeName`. It runs whether or not the assignee has a linked MJ user, and when the in-app notification throws. Before, an assignee without one got neither the in-app notification nor the hook.
  - Metadata adds the `Tasks` action category, the action and the credential type. `mj sync push` orders them before the folders that reference them.

### Patch Changes

- 209989d: MemberJunction and other BizApps packages are peer dependencies with caret ranges (nothing in `dependencies`), so a host keeps one copy of each. `@memberjunction/ng-hierarchy-tree` moved from `tasks-ng`'s `dependencies` to `peerDependencies`; every MemberJunction peer has an exact `devDependencies` anchor for local builds. Adds `check-dependency-model` to CI.

## 1.6.2

## 1.6.1

## 1.6.0

### Minor Changes

- e9cf427: The UI role's task grants live in metadata/entities/.ui-role-permissions.json and are applied with mj sync push. Create and update cover tasks, comments, and assignments. Create covers tag links, tags, roles, decisions, and activities. Delete covers assignments and tag links. The list and board reload when their filter changes, and the list indents by depth. TaskClicked stays the task id. TaskRowClicked carries the id and name. The edit panel reads the People id from metadata before it saves, accepts a parent-list filter, and reports a refused save.

## 1.5.0

## 1.4.3

### Patch Changes

- 921648d: License declarations now agree on BUSL-1.1 everywhere.

  The README badge was the last thing in the repo still advertising ISC — `LICENSE`,
  `package.json`, `mj-app.json`, the README's own License section and every workspace package
  already declare BUSL-1.1. A green ISC badge at the top of the README is the first thing a
  reader sees, so it outranked all of them in practice. The badge now reads BUSL-1.1 and links
  to `LICENSE`.

## 1.4.2

## 1.4.1

## 1.4.0

## 1.3.0

### Patch Changes

- 3431e79: Declare BUSL-1.1 in mj-app.json. The LICENSE file and every package
  already state BUSL-1.1; the app manifest still said ISC, so anything
  reading the manifest saw the wrong license.

## 1.2.3

## 1.2.2

### Patch Changes

- 4a0fba5: Upgrade MemberJunction from 5.x to 6.1.0-edge.1.

  The whole workspace moves together because `BaseEntity` became generic in 6.x (`BaseEntity<unknown>`),
  so a package on 5.x consuming an entity class built against 6.x fails to compile. Leaving any one
  repo behind produced exactly that error.

## 1.2.1

## 1.2.0

### Minor Changes

- d540e69: "PG Canonical Backfill"

## 1.1.2

## 1.1.1

### Patch Changes

- fc7918b: Narrowed RunView types to remove any; converted manifest dependencies to object.

## 1.1.0

## 1.0.1
