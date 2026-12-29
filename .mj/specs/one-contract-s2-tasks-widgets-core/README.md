# One-Contract Wave S2: Tasks Widgets Core (`@mj-biz-apps/tasks-ng-widgets`)

- **Epic**: `B412DAF7` (`One-Contract Wave S2: Tasks Dashboard Widgets`)
- **Slice 1**: `2888C41F-4BE9-4267-9B23-D1E89A0F065A` (`Tasks-Widgets-Data-And-Core`, Plan `7C433DCC-1234-4CA2-A195-F01C41DF998A`)
- **Package**: `@mj-biz-apps/tasks-ng-widgets` (`packages/AngularWidgets`)

## 1. Architecture & Layering

All artifacts live in L1/L2 `packages/AngularWidgets/src/lib/tasks/dashboard-widgets/` with:

- **Zero Explorer or Router dependencies** (no `@angular/router`, `@memberjunction/ng-explorer-*`, `@memberjunction/ng-shared`, or `@mj-biz-apps/tasks-ng`).
- **Zero browser Web Storage** (`localStorage` / `sessionStorage` are never touched).
- **100% MemberJunction `--mj-*` CSS design tokens** with container-query responsiveness (`@container mjt-widget`).
- **Strict TypeScript safety** (zero `any`, zero lazy `unknown` casts, zero `BaseEntity.Get()/Set()`).

## 2. Exported Modules

| File | Exports | Responsibility |
| --- | --- | --- |
| `task-widget-contract.ts` | `TaskWidgetSurfaceKind`, `TaskWidgetSizeClass`, `TaskWidgetHostContext`, `TaskWidgetHostProps`, `TaskWidgetRecordOpenEvent`, `TaskWidgetActionEvent`, `TaskDashboardWidgetMetadata`, `TaskDashboardWidgetBase`, `IsCompactTaskWidgetSurface`, `BuildTaskRecordOpenEvent`, `BuildTaskApproveActionEvent`, `BuildTaskRejectActionEvent`, `BuildTaskOpenActionEvent`, `GetTaskPriorityPillClass`, `FormatTaskWidgetDueLabel` | Surface-agnostic host props contract aligned with MJ `WidgetHostProps`, upward intent payloads, P13 registration base class, and shared pure formatting/style helpers. |
| `tasks-my-day-widget-data.service.ts` | `TasksMyDayWidgetDataService`, `TASKS_MY_DAY_DEFAULT_TTL_MS`, `NormalizeTasksMyDayInput`, `BuildTasksMyDayCacheKey` | `@Injectable({ providedIn: 'root' })` + `BaseSingleton` service invoking `BizAppsTasks.GetMyDay` (`TasksGetMyDayOperation` / `Metadata.Provider.ExecuteRemoteOperation` / `RouteOperation` or pluggable test executor) with concurrent in-flight promise deduplication, configurable in-memory TTL cache, reactive `BehaviorSubject` snapshots, `refresh(force?)`, and `invalidate()`. |
| `task-approvals-waiting-widget.component.ts` | `TaskApprovalsWaitingWidgetComponent`, `TASK_APPROVALS_WAITING_WIDGET_KEY`, `TASK_APPROVALS_WAITING_WIDGET_METADATA` | `"Approvals waiting on me"` standalone Angular 21 widget (`@RegisterClass(TaskDashboardWidgetBase, 'BizAppsTasks.ApprovalsWaitingWidget')`) rendering `ApprovalsWaitingOnMe` with requester/context and due metadata, loading/empty/error/compact states, `refresh()`, and upward `recordOpenRequested` / `actionRequested` (`approve`, `reject`, `open`) intents. |
| `task-my-day-widget.component.ts` | `TaskMyDayWidgetComponent`, `TASK_MY_DAY_WIDGET_KEY`, `TASK_MY_DAY_WIDGET_METADATA` | `"My day"` standalone Angular 21 widget (`@RegisterClass(TaskDashboardWidgetBase, 'BizAppsTasks.MyDayWidget')`) rendering grouped `Overdue`, `Due today`, and `Upcoming` buckets with server-aligned counts, priority badges, collapsible sections, compact tray/desktop-widget mode, loading/empty/error states, `refresh()`, and upward `recordOpenRequested` / `actionRequested` intents. |
| `index.ts` | Barrel re-exports + `LoadTasksDashboardWidgets()` | Re-exports all dashboard widget contracts, data service, and components and anchors `@RegisterClass` decorators against tree-shaking (wired through `LoadTasksWidgets()`). |

## 3. Single-Read Guarantee

When `TaskApprovalsWaitingWidgetComponent` and `TaskMyDayWidgetComponent` mount simultaneously on the same Home, Dashboard, Tray, or Desktop Widget surface with equivalent `TasksGetMyDayInput` parameters, both subscribe to the shared `TasksMyDayWidgetDataService` singleton. Concurrent in-flight calls coalesce into **1** `BizAppsTasks.GetMyDay` invocation, subsequent mounts within the TTL window (`30,000 ms` default) reuse the warm in-memory snapshot, and `refresh(true)` or `invalidate()` forces a fresh remote read that updates every subscribed widget.

## 4. Verification

- `pnpm --filter @mj-biz-apps/tasks-ng-widgets build` (`ngc`)
- `pnpm --filter @mj-biz-apps/tasks-ng-widgets test` (`src/lib/__tests__/tasks-dashboard-widgets-core.test.ts` + all existing widget unit tests)
- `npm run check:standards`, `npm run check:trademarks`, `npm run check:doc-anchors`, `npm run test:scripts`
