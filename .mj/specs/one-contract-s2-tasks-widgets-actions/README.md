# One-Contract Wave S2: Tasks Dashboard Widgets Actions & Registry (`@mj-biz-apps/tasks-ng-widgets`)

- **Epic**: `B412DAF7` (`One-Contract Wave S2: Tasks Dashboard Widgets`)
- **Slice 2**: `FF7DEF1F-7456-4BAF-B376-9213551D00F1` (`Tasks-Widgets-Urgency-And-QuickAdd`, Plan `69CCB27F-884B-4738-8DFC-F9D0D806060F`)
- **Package**: `@mj-biz-apps/tasks-ng-widgets` (`packages/AngularWidgets`)

## 1. Overview & Architecture

Building on the Slice 1 contract and shared briefing service in `packages/AngularWidgets/src/lib/tasks/dashboard-widgets/`, Slice 2 delivers the remaining two BizApps Tasks dashboard widgets plus the unified discovery registry covering all four widgets:

- **Zero Explorer or Router dependencies** (no `@angular/router`, `@memberjunction/ng-explorer-*`, `@memberjunction/ng-shared`, or `@mj-biz-apps/tasks-ng`).
- **Zero browser Web Storage** (`localStorage` / `sessionStorage` are never referenced).
- **100% MemberJunction `--mj-*` CSS design tokens** with container-query responsiveness (`@container mjt-widget`) and `-webkit-app-region: no-drag` on interactive controls for frameless desktop widget surfaces.
- **Strict TypeScript safety** (zero `any`, zero lazy `unknown` casts, zero `BaseEntity.Get()/Set()`).

## 2. Exported Modules (Slice 2 Additions)

| File | Exports | Responsibility |
| --- | --- | --- |
| `task-urgency-strip-widget.component.ts` | `TaskUrgencyStripWidgetComponent`, `TASK_URGENCY_STRIP_WIDGET_KEY`, `TASK_URGENCY_STRIP_WIDGET_METADATA`, `TaskUrgencyStripBucketKey`, `TaskUrgencyStripActionEvent` | `"Urgency strip"` standalone Angular 21 widget (`@RegisterClass(TaskDashboardWidgetBase, 'BizAppsTasks.UrgencyStripWidget')`) rendering all five `UrgencyCounts` pills (`Overdue`, `DueToday`, `ApprovalsWaiting`, `WaitingOnOthers`, `Upcoming`), emitting typed `'filter'` and `'navigate'` `actionRequested` intents, and adapting to compact/tray/desktop-widget surfaces. |
| `task-quick-add-widget.component.ts` | `TaskQuickAddWidgetComponent`, `TASK_QUICK_ADD_WIDGET_KEY`, `TASK_QUICK_ADD_WIDGET_METADATA`, `ResolveQuickAddDueDate`, `TaskQuickAddDueBucket`, `TaskQuickAddSubmitEvent`, `TaskQuickAddActionEvent`, `TaskQuickAddCreateHandler` | `"Quick add"` standalone Angular 21 widget (`@RegisterClass(TaskDashboardWidgetBase, 'BizAppsTasks.QuickAddWidget')`) delivering keyboard-first capture (title, `today`/`tomorrow`/`next-week` due bucket, priority, `Enter` submission), `-webkit-app-region: no-drag` desktop safety, validation/error/success feedback, optional `CreateHandler`, and `TasksMyDayWidgetDataService` cache invalidation/refresh. |
| `task-dashboard-widget-registry.ts` | `TASK_DASHBOARD_WIDGET_REGISTRY`, `LoadTasksDashboardWidgets`, `GetTaskDashboardWidgetEntry`, `GetTaskDashboardWidgetsForSurface`, `GetTaskDashboardWidgetsForSize`, `TaskDashboardWidgetRegistryEntry`, `TaskDashboardWidgetActionEvent` | Unified typed discovery registry for all 4 BizApps Tasks widgets (`owningApp: 'BizAppsTasks'`, `category: 'Tasks'`, `supportedSizes`, `supportedSurfaces`, `remoteOperationKey: 'BizAppsTasks.GetMyDay'`), plus `LoadTasksDashboardWidgets()` tree-shake anchor invoked by `LoadTasksWidgets()`. |
| `dashboard-widgets/index.ts` & `tasks/index.ts` | Barrel re-exports + `LoadTasksWidgets()` | Re-exports all four widgets, registry metadata, contracts, and data service while retaining all `@RegisterClass` registrations. |

## 3. All Four Registered Dashboard Widgets

1. **Approvals waiting on me** (`BizAppsTasks.ApprovalsWaitingWidget`)
2. **My day** (`BizAppsTasks.MyDayWidget`)
3. **Urgency strip** (`BizAppsTasks.UrgencyStripWidget`)
4. **Quick add** (`BizAppsTasks.QuickAddWidget`)

## 4. Data Deduplication & Quick Add Cache Invalidation

- Mounting any combination of `Approvals waiting on me`, `My day`, and `Urgency strip` concurrently shares a single `TasksMyDayWidgetDataService` in-flight `BizAppsTasks.GetMyDay` invocation and 30-second in-memory TTL cache per normalized `TasksGetMyDayInput`.
- Submitting a task in `Quick add` with a configured `CreateHandler` clears `TasksMyDayWidgetDataService` via `invalidate()` on success and triggers a single coalesced `refresh(true)` when sibling snapshots are active, updating all mounted widgets immediately.

## 5. Verification

- `pnpm --filter @mj-biz-apps/tasks-ng-widgets build` (`ngc`)
- `pnpm --filter @mj-biz-apps/tasks-ng-widgets test` (`src/lib/__tests__/tasks-dashboard-widgets-actions.test.ts` + `src/lib/__tests__/tasks-dashboard-widgets-core.test.ts` + all existing widget unit tests)
- `npm run check:standards`, `npm run check:trademarks`, `npm run check:doc-anchors`, `npm run test:scripts`
