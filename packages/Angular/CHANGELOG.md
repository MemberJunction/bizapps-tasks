# @mj-biz-apps/tasks-ng

## 7.2.0

### Minor Changes

- 52c8289: Add the canonical Meeting spine columns (`Meeting.CoreMeetingID`, `Meeting.SchedulingBookingID` with unique filtered index `UX_Meeting_SchedulingBookingID`, `Meeting.ICalUID`) and declarative IS-A subtype selector (`MeetingType.ExtensionEntity` + `SubtypeSelector: TypeID.ExtensionEntity` on `MJ_BizApps_Tasks: Meetings`) with paired SQL Server and PostgreSQL migrations, register the `tasks.party.meetings` Record Digest source provider (enforcing role-only audience ∩ builder RLS/FLS, unconditional Private exclusion, shared notes, confirmed decisions, and linked follow-up tasks), and wire ClassFactory-discoverable MJ Core adapters for scheduling booking lifecycle (`BizAppsTasksSchedulingBookingHandler` / `BaseSchedulingBookingCreatedHandler`), MJ Meet AI Memory follow-up tasks (`BizAppsTasksMeetingFollowUpTaskWriter` / `BaseMeetingFollowUpTaskWriter` + `BizAppsTasks.WriteMeetingFollowUpTask` remote op), and CRM Activity timeline projection (`ProjectTasksMeetingToActivityTimeline`).
- c8a526d: Scrub internal organization names, personal names, internal repository/issue references, and local machine paths from package comments, unit tests, settings metadata descriptions, scripts, and planning documentation.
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

- 4c24a58: Replace undefined `--mj-*` CSS custom properties (`--mj-text-md` -> `--mj-text-base` in `WIDGET_STYLES`, and `--mj-brand-primary-subtle` -> `color-mix(in srgb, var(--mj-brand-primary, #0076b6) 8%, transparent)` in `MEETING_TOKENS_CSS`) and add `check:mj-tokens` token-gate enforcement against MemberJunction's design token allowlist.
- Updated dependencies [1fffb45]
- Updated dependencies [52c8289]
- Updated dependencies [145c152]
- Updated dependencies [a45e233]
- Updated dependencies [79a5b55]
- Updated dependencies [4c24a58]
- Updated dependencies [ef09eb7]
- Updated dependencies [c8a526d]
- Updated dependencies [ee0f8cd]
- Updated dependencies [dacd888]
- Updated dependencies [0b58e3e]
- Updated dependencies [0e25896]
- Updated dependencies [7a0a09d]
  - @mj-biz-apps/tasks-entities@7.2.0
  - @mj-biz-apps/tasks-core@7.2.0
  - @mj-biz-apps/tasks-ng-widgets@7.2.0

## 7.1.0

### Minor Changes

- 49e5498: Assignee- and organization-scoped access for apps that do not give their users `UI`, and private assignees:

  - Roles `Tasks Assignee` (the tasks assigned to the user, as their BizApps Common person or as their user; only their own assignment row), `Tasks Organization Manager` and `Tasks Organization Viewer` (tasks whose `OrganizationID` is a BizApps Common organization the user belongs to through an Active Member/Employee/Board Member/Volunteer relationship), with fourteen `Tasks: …` row filters on Tasks, Task Assignments, Task Comments, Task Activities, Task Links and Task Check Ins (create and update filtered the same way) and unfiltered read of the Task Types, Task Roles and Task Type Status catalogs. Metadata only (`metadata/security-roles`, `row-level-security-filters/.scoped-roles-rls-filters.json`, `entities/.scoped-role-permissions.json`).
  - Migration `V202612180200__v7.1.x__TaskAssignment_Assignee_Privacy.sql`: `TaskAssignment.HideAssigneeIdentity` (default 0) and `TaskAssignment.AssigneeLabel`. A hidden assignment row is read only by its assignee and by readers allowed every assignment of the task; comments, activities and check-ins a hidden assignee wrote are withheld from the Assignee and Viewer roles.
  - Remote Operation `BizAppsTasks.GetTaskAssignees` (`BizAppsTasksGetTaskAssigneesOperation`): a task's assignees as the caller may see them, with a hidden assignee's label (`AssigneeLabel`, else `Reviewer 2`) and no IDs for anyone but the assignee and the organization's staff. Labels and the reveal rule are `TaskAssigneePrivacy` in `@mj-biz-apps/tasks-core`.
  - Standalone component `<bizapps-task-assignees [TaskID] [Provider]>` that shows that list and reads nothing else.
  - Integration bundle `task-scoped-roles` (SR1–SR6); `test-harnesses/integration.mjs` now refreshes the user cache through the provider.

  See `docs/scoped-roles-and-private-assignees.md`. The PostgreSQL counterparts are under `migrations-pg/`, stamped `needs-hand-rebaked` and not yet applied to PostgreSQL.

- 67ee27d: Expose task views, project progress, approvals, time tracking, key results and meetings as compiled Home and dashboard widgets (16 new widgets across Tasks and Meetings, metadata entries added).

### Patch Changes

- 97969f8: Improve mobile responsive layouts at narrow viewports (`<= 640px`) across `TaskDashboardComponent`, `TaskTimeEffortComponent`, `MyTimeComponent`, `MyTimePageComponent`, and `ApprovalInboxComponent` (full-width mobile template drawer, horizontal scroll wrapper and stacked form/entry rows for Time & Effort, responsive My Time banners/breakdowns/grid column sizing, and stacked mobile rows in Approval Inbox), and switch `KanbanTaskData` from an `interface` to a `type` alias for `Record<string, unknown>` compatibility with `@memberjunction/ng-kanban`.
- e7d3be3: Migrate `TaskKanbanComponent` to the unified L1 `<mj-kanban-board>` widget from `@memberjunction/ng-kanban`, removing bespoke drag-and-drop board/column boilerplate while unlocking horizontal swimlanes, WIP limits, column hours summaries, 44px collapsed column rails, inline quick-add, optimistic move rollback, and `ProviderToUse.CurrentUser` propagation.
- 18ece3a: Add `V202612180300__v7.1.x__Metadata_Sync.sql` (and `.pg.sql` counterpart) shipping all `metadata/` changes since `v7.0.0` (scoped roles, RLS filters, entity permissions, Meetings System-role permissions, and `BizAppsTasks.GetTaskAssignees` remote operation), and bump the MJ 6.3 peer dependency floor to `>=6.3.0-edge.5 <6.4.0` for unified `<mj-kanban-board>` compatibility.
- Updated dependencies [49e5498]
- Updated dependencies [2c5bfad]
- Updated dependencies [fd3e1f0]
- Updated dependencies [afa7ce7]
- Updated dependencies [18ece3a]
  - @mj-biz-apps/tasks-core@7.1.0
  - @mj-biz-apps/tasks-entities@7.1.0
  - @mj-biz-apps/tasks-ng-widgets@7.1.0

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

- 851a878: Wave 2 Chief of Staff integration hardening for BizApps Tasks:

  - Enforce `AgentUserPolicyEngine` and `TypedActionPolicyGuard` on all 3 Tasks Remotable Operations (`BizAppsTasks.BulkUpdateTasks`, `BizAppsTasks.InstantiateTemplate`, `BizAppsTasks.RunRecurringPlaybooks`) and `RunRecurringPlaybooksAction`, preserving zero-overhead pass-through for direct human UI calls while enforcing `ReadOnly`, `EntityAccessRules`, and `RequireApprovalForDestructiveActions` inside executing agent contexts.
  - Add canonical `OrganizationID` and case-insensitive `OrganizationName` scoping (covering both external organizations and mirrored `LinkedCompanyID` internal companies) to `Find Tasks`, `Create Task`, and `Get My Tasks Briefing`, and rename `Complete Task` to `Mark Task Complete` (preserving UUID and `CompleteTaskAction` driver class) to prevent tool-name collision with MJ's reserved native control tool `complete_task`.
  - Fix ref-counted re-entrancy in `composite-graph-scope.ts` (`WorkReportEntityServer.Save()` -> `ValidateAsync()`), set `RequestedAt` on supervisor review `AI Agent Requests` in `WorkReportService`, and add missing `UI` role permissions for `Task Check Ins` and `Task Links`.
  - Enrich `TSK-00` Task World with persistent CoS sample data (Organizations, Monthly Financial Close playbook template, submitted Weekly Work Report, and completed meeting with WebVTT transcript) and add deterministic `TSK-09` (`task-cos-typed-skills`) and live-LLM `TSK-10` (`task-cos-live`) integration suites.
  - Polish `ChiefOfStaffWorkReportsComponent` Calm-UX styling (remove decorative callout stripe and ensure 80px bottom scroll clearance).

- 6c62e38: Replace app-local `VideoProvider` table and `VideoProviderBase`/`ZoomVideoProvider` with real upward foreign keys to MJ Core `MJ: Meeting Providers` (`Meeting.MeetingProviderID`, `MeetingSeries.MeetingProviderID`, `MeetingType.DefaultMeetingProviderID`) and delegate platform meeting provisioning/updates/cancellation to `@memberjunction/core-actions`'s `BaseMeetingProvider` (MJ PR #7139 Wave 8).

  Requires MJ Core `>= 6.3.0-edge.4` (shipping MJ PR #7241 `MeetingProvider.MeetingDriverClass` and `BaseMeetingProvider`). Package pins and `mj-app.json` `mjVersionRange` will be bumped to `6.3.0-edge.4` alongside `pnpm-lock.yaml` once MJ publishes `6.3.0-edge.4` to npm.

- 22da2f2: Mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive (`IsActive = false`) in dual-dialect SQL migrations (`migrations/` and `migrations-pg/`) while preserving all existing OKR columns on `Task`, exclude inactive/legacy OKR types from active task type selectors and creation paths while keeping historical records readable, add the `GoalsViewComponent` empty state and in-app help text, and update `README.md`, `docs/`, guides, and the Chief of Staff Tasks skill to steer OKR workflows to **BizApps Planning** and reference the **`Import Tasks OKRs`** migration action.
- c8e0416: Set declarative `DefaultSequence` (`300` for `Tasks`, `480` for `Meetings`) and preserve `DefaultForNewUser` (`true` for `Tasks`, `false` for `Meetings`) in `metadata/applications/`.
- 9763345: Add additive dual-dialect SQL Server and PostgreSQL migrations for `MJ_BizApps_Tasks: Task Risk Assessments` and `Task.ForecastCompletionDate`, strongly typed `TaskRiskAssessmentEntity` and `TaskRiskAssessmentEntityServer` (atomic root task health/confidence/forecast synchronization), Angular Dual Form Registration Parity, the `Project Risk Analyst` High-tier agent metadata and `ProjectRiskAnalystService` (owner-user execution, batched RunView evidence, strict free/busy privacy guard, ML breach signal integration, and weekly-to-daily final-20% timeline cadence escalation), and typed `Get Project Risk` & `Request Project Risk Review` actions.
- 247b6e3: Upgrade `dhtmlx-gantt` to `^10.0.4` (MIT), group the Angular Approval Inbox (`ApprovalsPageComponent` and `ApprovalInboxComponent`) by `Task.OrganizationID` with `OnPush`, `UserInfoEngine` preference persistence, `--mj-*` CSS design tokens, and approval wait-latency indicators, align `mj-app.json` `mj-bizapps-common` dependency floor to `>=5.69.0 <6.0.0`, and enforce zero decision-feeding row caps across the repository.
- dc271fc: Standardize UI components, service copy, entity metadata, READMEs, and architectural guides on domain-neutral MemberJunction terminology (replacing third-party product and methodology branding with Board, Work Reports, and 2x HiDPI labels while preserving public TypeScript APIs and `--mj-*` CSS design tokens), repair broken documentation anchors, align accessibility citations to WCAG 2.1 AA (2.4.7 Focus Visible), and enforce ongoing compliance via automated CI verification guards (`check:trademarks`, `check:doc-anchors`, `test:scripts`).
- d3ed0e5: Wire `<mjt-wbs-tree>` (`TaskWbsTreeComponent`) and `<mjt-wbs-summary-strip>` into the standalone Tasks App (`TasksDashboardPageComponent` as the default `WBS` view mode alongside `List`, `Board`, and `Timeline`, and `MyTasksPageComponent` with a `List | WBS` view toggle), including `TasksEngineBase` + batched `RunViews` loading for tasks/assignees/dependencies, ancestor-preserving filtering across all active page filters, inline quick-add, status ring toggle, subtask creation, slide-over detail drawer wiring, and `<mjt-bulk-action-dock>` multi-select support.
- e5a73ce: Add `TasksEngineBase` (`BaseEngine` + `BaseSingleton`) with impersonation-safe `ProviderToUse`, `CanRead`-gated taxonomy caching (`Task Types`, `Task Type Status`, `Task Categories`, `Task Roles`, `Task Tags`), incremental `People`/`Organizations` directory helpers, and `ConversationEngine`-style bounded `LoadProjectSubtree(rootTaskId)` caching; refactor Angular components and pages to read taxonomy/directory data from `TasksEngineBase` and batch dynamic queries via single `rv.RunViews([...])` requests.
- eeb37b7: Prepare `bizapps-tasks` for BizApps Planning's IS-A `Priority Tasks` extension: rewrite Task metric and check-in metadata descriptions and TypeScript JSDoc to document generic measurable task usage without DDL changes, configure `ExtensionEntity: "MJ_BizApps_Planning: Priority Tasks"` on the `PRIORITY` task type (`metadata/task-types-planning/`, gated by `@env:MJ_BIZAPPS_PLANNING_INSTALLED`), mark legacy `PRIORITY_OBJECTIVE` and `KEY_RESULT` task types inactive, export generic task-type filtering helpers, filter Planning-owned and inactive OKR task types out of generic Tasks creation and bulk-reassignment menus, and restore workspace links in `pnpm-lock.yaml`.
- f24fa0d: Enforce clean upstream/downstream layering in BizApps Tasks and introduce a generic Task Detail Inspector contribution seam:

  - Remove the hardcoded **OKRs & Help** button, `'help'` drawer mode, `GoalsViewComponent`, and all hardcoded BizApps Planning UI references from `TasksDashboardPageComponent` and `TaskEditPanelComponent`.
  - Add `BaseTaskDetailContribution`, `DiscoverTaskDetailContributions`, `TASK_DETAIL_CONTRIBUTION_SURFACE`, and `<bizapps-task-detail-contributions>` inside `TaskDetailPanelComponent` so downstream Open Apps can register contextual cards via `MJGlobal.Instance.ClassFactory` (extending either `BaseFormPanel` or `BaseTaskDetailContribution`) that mount dynamically when a Task is tied to their entities.

- b133a82: Removes the unreleased, statement-free 1.15 Metadata_Sync placeholder (V202611231320). A database that already ran it keeps a history row for a file that no longer exists; Skyway still migrates it.

### Patch Changes

- c1c4cb0: Align `Tasks.PublishMeetingNoteAsMJDoc` action metadata (`MeetingNoteID` parameter `Type: "Both"`) and handler output echoing, add the dual-DBMS `artifact-convergence` integration suite and multi-domain SQL seed fixtures (`scripts/seed-artifact-convergence.sql`), document the Category A/B/C MJ Docs convergence rubric across packages, and enforce PostgreSQL split-bake provenance checks in CI.
- dffa7e0: Fix vertical scrolling on the Tasks All Work dashboard across WBS, List, and Board views.

  - Wrap the All Work stage inside `<mj-page-body-interior [Padding]="false" [Flex]="ViewMode === 'gantt'">` inside `<mj-left-nav-content>` so `<mj-left-nav-content>`'s `overflow: hidden` rule on direct non-interior children no longer clips WBS, List, or Board views when task rows exceed the viewport.
  - Preserve bounded full-height flex fill (`[Flex]="true"` + `.mjt-proj-stage--fill`) for Timeline (Gantt) so its internal vertical and horizontal scrollbars render cleanly without double scrollbars, and allow the mobile milestone stack inside `<bizapps-task-gantt>` to scroll vertically.

- 0d75869: Register all four compiled BizApps Tasks dashboard widgets (`BizAppsTasks.ApprovalsWaitingWidget`, `BizAppsTasks.MyDayWidget`, `BizAppsTasks.UrgencyStripWidget`, `BizAppsTasks.QuickAddWidget`) as `BaseDashboardPart` host wrappers in `@mj-biz-apps/tasks-ng` with complete `WidgetDiscoveryMetadata`, `WidgetHostProps` forwarding, Explorer record/tab navigation, Quick add task persistence, approval decision orchestration, and `LoadBizAppsTasksClient()` tree-shaking retention so MJ Explorer's `ComponentPartComponent` resolves, mounts, and renders them cleanly.
- c4ac4c8: Harden approval authorization across actions, entity servers, and services with typed `ApprovalAuthorizationError` and cross-organization isolation; add dual-dialect LIKE escaping (`BuildLikeClause`/`EscapeLikePattern`) and `TelemetryManager` (`RouteScrubber`-redacted) approval latency tracking; replace recurring-close text markers with an additive dual-dialect filtered unique index (`UX_Task_RecurringPlaybook_Org_Period`) registered edge-only in `release-lines.json`; seed `APPROVAL_REQUEST` approve-then-act hook metadata (`Process Approval Request Outcome`) and add automated end-to-end `AGENT_TASK` dispatch and concurrency tests.
- 56a38cc: Remove the standalone S6.1 Playwright visual harness script, committed baseline/after screenshots, and JSON reports from `@mj-biz-apps/tasks-ng`, and replace harness documentation references with live MJ Explorer verification notes.
- 771b00b: Migrate read-only and header form panels (`TaskHeaderPanel`, `TaskRiskAssessmentRisksPanel`, `WorkReportArtifactPanel`, and `SeriesOccurrencesPanel`) in `@mj-biz-apps/tasks-ng` to compose `@memberjunction/ui-primitives-core/angular` primitives (`mj-surface`, `mj-card`, `mj-stat-tile`, `mj-metric`, `mj-badge`, `mj-row`, `mj-icon`) with semantic `--mj-*` tokens, add pure typed tone helpers in `task-form.helpers.ts`, add co-located Vitest DOM/registration specs, and capture Playwright before/after screenshots.
- 45af913: Promote **Assigned To** to the top of Task form surfaces and include unassigned self-created tasks in **My Work**.

  - Add `TaskAssignedToPanel` (`inSectionKey: 'taskDetails'`, `sectionPosition: 'start'`) on the `MJ_BizApps_Tasks: Tasks` entity form so assignees (People and MJ Roles) are prominently visible and editable at the top of the primary `Task Details` section.
  - Surface **Assigned To** first in `TaskHeaderPanel` (`.mjt-hero__meta`, before Organization, Category, and Schedule) with live refresh when assignments change.
  - Promote **Assigned To** directly beneath the top Status / Priority / Due Date metadata bar (above Description and Connected Business Records) in both `<bizapps-task-detail-panel>` and `<bizapps-task-edit-panel>`.
  - Add RLS-safe `LoadMyWorkTaskIDs` in `role-assignees.ts` and wire it into `MyTasksPageComponent.LoadMyWork` and `MyTasksComponent` so unassigned tasks created by the current person (including tasks created by Chief of Staff) appear in **My Work**, while self-created tasks explicitly delegated to others stay excluded and explicitly assigned tasks remain deduplicated.

- e4d0eb3: Share a single pre-loaded task dataset (tasks, assignees, dependencies, tags, record links, pending field suggestions, and workflow stages) across WBS, List, Board (Kanban), Timeline (Gantt), and KPIs on `TasksDashboardPageComponent` so switching views and categories is instant with zero redundant `RunView` calls while preserving standalone self-loading behavior on child components.
- 6be43e2: Persist filters, view modes, sort/grouping, and UI preferences via `UserInfoEngine` (`MJ: User Settings`) across My Work and all sibling Tasks, Meetings, and Work Reports tabs.

  - Add `TasksUserPreferencesService` (with cold-load `EnsureReady` hydration guard, write protection before `UserInfoEngine` is loaded, multi-provider `[Provider]` propagation across all section resources/pages/sub-views, and `.catch(LogError)` on `FlushPendingSettings`) and strictly validated JSON schemas (`mj.tasks.*.prefs.v1`) for My Work, All Work, My Time, Approvals (`mj.tasks.approvalsPage.prefs.v1`, isolated from `ApprovalInboxComponent`'s `mj.tasks.approvalInbox.prefs.v1`), My Meetings, Meetings, Meeting Series, Chief of Staff Work Reports, Kanban, and Gantt (`highlightCriticalPath`).
  - Enforce URL query parameter precedence on initial load and `OnQueryParamsChanged` without leaking temporary URL overrides into saved `UserInfoEngine` state, and cleanly revert to saved preferences when URL params clear on Back/Home navigation.
  - Keep free-text search queries ephemeral and URL-scoped (`?search=`) rather than persisting across sessions, prune stale lookup IDs before initial KPI/view queries, and handle My Work horizon collapse clicks synchronously on `<summary>`.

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
- Updated dependencies [08404e2]
- Updated dependencies [3d568d2]
- Updated dependencies [b976cca]
- Updated dependencies [9ab19a3]
- Updated dependencies [6397031]
- Updated dependencies [09df0ec]
- Updated dependencies [96b578b]
- Updated dependencies [c4ac4c8]
- Updated dependencies [1a522c3]
- Updated dependencies [36a88c8]
- Updated dependencies [dc271fc]
- Updated dependencies [d3ed0e5]
- Updated dependencies [e5a73ce]
- Updated dependencies [eeb37b7]
- Updated dependencies [0df595b]
- Updated dependencies [b133a82]
  - @mj-biz-apps/tasks-core@7.0.0
  - @mj-biz-apps/tasks-entities@7.0.0
  - @mj-biz-apps/tasks-ng-widgets@7.0.0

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
