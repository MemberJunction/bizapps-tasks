# `BizAppsTasks.GetMyDay` Remote Operation Contract Specification

- **Epic**: `32FBA8E6` (`One-Contract Wave S1: RemoteOps — Tasks`)
- **Slice 1**: `45D9E747-53B5-449C-815C-CFC404CE15DA` (`Tasks-GetMyDay-Contract`)
- **Plan**: `AC5B9D64-6032-46DB-A935-162447CD5D63`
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

## 4. Verification Coverage

- **Unit Tests**: `packages/Core/src/__tests__/task-remote-operations.test.ts` validates operation key constants, `BaseRemotableOperation` inheritance, read-only metadata flags, `TaskUrgencyCounts` assignability, `.tasks-remote-operations.json` convention parity with `BizAppsTasks.BulkUpdateTasks`, and `@file` type parity.
- **Integration World & Checks**: `packages/IntegrationTests/src/world/get-my-day-world.ts` and `packages/IntegrationTests/src/checks/task-get-my-day-contract.checks.ts` (`task-get-my-day-contract` bundle, `GMD1`–`GMD4`) define multi-organization, multi-person, multi-bucket task seed fixtures, RLS isolation checks, and `BriefingLimitsHelper` adversarial boundary checks.
