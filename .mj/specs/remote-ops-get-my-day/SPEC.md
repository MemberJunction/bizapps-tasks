# `BizAppsTasks.GetMyDay` Remote Operation Contract Specification

- **Epic**: `32FBA8E6` (`One-Contract Wave S1: RemoteOps — Tasks`)
- **Slice 1**: `45D9E747-53B5-449C-815C-CFC404CE15DA` (`Tasks-GetMyDay-Contract`, Plan `AC5B9D64-6032-46DB-A935-162447CD5D63`)
- **Slice 2**: `A5E4A7C3-D609-41B1-9536-31A8F0F31E4F` (`Tasks-GetMyDay-Server`, Plan `F501E89F-D9DC-4284-BB1C-FEBF3C6424D1`)
- **Repository**: `MemberJunction/bizapps-tasks`

## 1. Purpose & Consumer Contract

`BizAppsTasks.GetMyDay` establishes a single strongly-typed, read-only `BaseRemotableOperation` contract shared by:

- **Browser / Explorer UI (`@mj-biz-apps/tasks-ng`, `@mj-biz-apps/tasks-ng-widgets`, Wave S2 MJ UI Primitives)** via `GraphQLDataProvider`.
- **Server & AI Agents / MCP Tools (`@mj-biz-apps/tasks-actions`, `@mj-biz-apps/tasks-entities-server`, Chief of Staff briefings)** via `DatabaseProviderBase`.

## 2. Core TypeScript Contract (`packages/Core/src/tasks/task-remote-operations.ts`)

Exported from `@mj-biz-apps/tasks-core` (`packages/Core/src/index.ts`):

- `TASKS_GET_MY_DAY_OP_KEY = 'BizAppsTasks.GetMyDay'`
- `TasksGetMyDayInput`:
  - `HorizonDays?: number | null` — Lookahead window in days for `Upcoming` tasks (bounded server-side by `BriefingLimitsHelper` / `TasksLimitsResolver`).
  - `MaxItems?: number | null` — Per-bucket item cap (bounded server-side).
  - `OrganizationID?: string | null` — Optional `MJ_BizApps_Common: Organizations.ID` UUID filter.
  - `OrganizationName?: string | null` — Optional organization name filter resolved server-side when `OrganizationID` is omitted.
- `TasksGetMyDayOutput`:
  - `ApprovalsWaitingOnMe: TasksGetMyDayTaskItem[]`
  - `DueToday: TasksGetMyDayTaskItem[]`
  - `Overdue: TasksGetMyDayTaskItem[]`
  - `Upcoming: TasksGetMyDayTaskItem[]`
  - `WaitingOnOthers: TasksGetMyDayTaskItem[]`
  - `UrgencyCounts: TasksGetMyDayUrgencyCounts` (structurally assignable to `TaskUrgencyCounts` with `Overdue`, `DueToday`, `Upcoming`, `Blocked`, `WaitingOnOthers`, `PendingApprovals`, `SlaAtRisk`)
  - `CallerPersonID: string`
  - `ResolvedOrganization: TasksGetMyDayOrganization | null`
  - `AsOfIso: string`
- `TasksGetMyDayOperation extends BaseRemotableOperation<TasksGetMyDayInput, TasksGetMyDayOutput>`:
  - `OperationKey = TASKS_GET_MY_DAY_OP_KEY`
  - `ExecutionMode = 'Sync'`
  - `RequiresSystemUser = false`
  - `GrantsServerWriteAuthority = false` (read-only operation — never grants `ServerOperationOnly` write elevation)
  - `ExposeAsAgentTool = true`, `ExposeAsMCPTool = true`
  - Entity-derived value unions (`mjBizAppsTasksTaskEntity['Status']`, `['Priority']`, `['Visibility']`, `['HealthStatus']`, `['PredictedSLARiskBand']`) with zero `any`, zero lazy `unknown`, and zero cross-package re-exports.

## 3. Metadata Registration (`metadata/remote-operations/`)

- `metadata/remote-operations/.tasks-remote-operations.json` registers `BizAppsTasks.GetMyDay` (`ID: B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B04`) under `MJ: Remote Operation Categories.Name=Tasks and Playbooks` with `ExecutionMode: "Sync"`, `GenerationType: "Manual"`, `CodeApprovalStatus: "Approved"`, `Status: "Active"`.
- `InputTypeDefinition` references `@file:./types/bizapps-tasks-get-my-day.input.ts` (`TasksGetMyDayInput`).
- `OutputTypeDefinition` references `@file:./types/bizapps-tasks-get-my-day.output.ts` (`TasksGetMyDayOutput`).
- Both `@file` type definitions omit `import` statements so MetadataSync and verbatim emitters consume them cleanly.

## 4. Server Implementation & Action Delegation (Slice 2)

- **Server Operation (`packages/EntitiesServer/src/TasksRemoteOperationsServer.ts`, anchored in `packages/EntitiesServer/src/index.ts`)**:
  - `TasksGetMyDayServerOperation extends TasksGetMyDayOperation`, decorated with `@RegisterClass(BaseRemotableOperation, TASKS_GET_MY_DAY_OP_KEY)` and retained in `LoadBizAppsTasksEntitiesServer()`.
  - Enforces `enforceAgentPolicyForTasksRemoteOp` (`Read` on `MJ_BizApps_Tasks: Tasks`, `destructive: false`) prior to issuing any data queries.
  - Resolves caller `MJ_BizApps_Common: People` identity via `RunView.FromMetadataProvider(provider)` (`LinkedEntityRecordID` -> `LinkedUserID` -> safe `Email` match, returning structured `RemoteOperationError('NO_PERSON_RECORD', ...)` when missing).
  - Resolves optional `OrganizationID` / `OrganizationName` filter (`VALIDATION_ERROR`, `NOT_FOUND`, `AMBIGUOUS`) and clamps `HorizonDays` / `MaxItems` via `ResolveBriefingContributorBounds`.
  - Executes batched `RunViews` (`ResultType: 'simple'`, explicit field projections, chunked `IN (...)` queries via `SqlInClauseChunkSize`) to classify active non-planning tasks into `ApprovalsWaitingOnMe`, `DueToday`, `Overdue`, `Upcoming`, `WaitingOnOthers`, and full pre-truncation `UrgencyCounts`.
- **Action Delegation (`packages/Actions/src/custom/TaskTypedActions.ts`)**:
  - `GetMyTasksBriefingAction` delegates to `BizAppsTasks.GetMyDay` when registered in `MJGlobal.Instance.ClassFactory` (routing through `TasksGetMyDayOperation.Execute` when `Metadata.Provider` implements `RouteOperation`, or `ExecuteServer` otherwise), and falls back safely to direct `RunView` queries when unregistered.
  - Preserves 100% backward-compatible `Briefing` JSON and `Summary` action outputs (including `BlockedTasks`, `UnreviewedWorkReports`, `TypedActionPolicyGuard.MaskRows`, `Candidates` on `AMBIGUOUS`, and `SerializeBriefingPayloadWithLimit`).

## 5. Verification Coverage

- **Core Unit Tests**: `packages/Core/src/__tests__/task-remote-operations.test.ts` validates operation key constants, `BaseRemotableOperation` inheritance, read-only metadata flags, `TaskUrgencyCounts` assignability, `.tasks-remote-operations.json` convention parity with `BizAppsTasks.BulkUpdateTasks`, and `@file` type parity.
- **Server Unit Tests**: `packages/EntitiesServer/src/__tests__/TasksRemoteOperationsServer.test.ts` and `packages/EntitiesServer/src/__tests__/index.test.ts` verify `ClassFactory` registration, batched `RunViews` classification, `UrgencyCounts` accuracy, `enforceAgentPolicyForTasksRemoteOp` pre-query denial, `NO_PERSON_RECORD`, `OrganizationID`/`OrganizationName` resolution/filtering, and `HorizonDays`/`MaxItems` clamping.
- **Actions Delegation Unit Tests**: `packages/Actions/src/__tests__/GetMyTasksBriefingDelegation.test.ts`, `TaskTypedActions.test.ts`, and `actions-limits.test.ts` verify `RouteOperation` delegation, `ExecuteServer` fallback, error propagation, and backward-compatible legacy briefing outputs.
- **Integration World & Checks**: `packages/IntegrationTests/src/world/get-my-day-world.ts` and `packages/IntegrationTests/src/checks/task-get-my-day-contract.checks.ts` (`task-get-my-day-contract` bundle, `GMD1`–`GMD4`) define multi-organization, multi-person, multi-bucket task seed fixtures, RLS isolation checks, cross-stack `GetMyTasksBriefingAction` delegation execution, and `BriefingLimitsHelper` adversarial boundary checks.
