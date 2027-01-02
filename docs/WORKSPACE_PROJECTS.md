# Cross-App Workspace Projects Integration

BizApps Tasks integrates natively with MemberJunction's Cross-App **Workspace Projects** (`MJ: Projects` / `[__mj].[Project]`), allowing teams to connect operational tasks and multi-level workstreams directly to cross-application project hubs without duplicating project structures.

## Schema & Dual-Database Parity

Migration `V202701011700__v7.2.x__Task_ProjectID_FK.sql` (with paired deterministic split-bake PostgreSQL counterpart `migrations-pg/V202701011700__v7.2.x__Task_ProjectID_FK.pg.sql`) adds:

- **Column:** `[${flyway:defaultSchema}].[Task].[ProjectID] UNIQUEIDENTIFIER NULL` (`UUID NULL` on PostgreSQL)
- **Foreign Key:** `CONSTRAINT [FK_Task_Project] FOREIGN KEY ([ProjectID]) REFERENCES [${mjSchema}].[Project]([ID])`
- **Index:** CodeGen-managed `IDX_AUTO_MJ_FKEY_Task_ProjectID`
- **Views & Stored Procedures:** `vwTasksGenerated` and the layered `vwTasks` base view project both `ProjectID` and the virtual `Project` name column (`MJProject_ProjectID.[Name] AS [Project]`); `spCreateTask` and `spUpdateTask` accept `@ProjectID` / `@ProjectID_Clear`.
- **Entity Relationship:** `MJ: Projects -> MJ_BizApps_Tasks: Tasks` (`One To Many` via `ProjectID`), enabling automatic discovery by MemberJunction's `ProjectHubEngine`.

`Task.ProjectID` is nullable and strictly additive: standalone tasks and existing WBS trees require no project assignment, while tasks linked to a Workspace Project gain bidirectional visibility across both applications.

## `MJ: Projects` Form Contribution (`Tasks & Workstreams` Tab)

`@mj-biz-apps/tasks-ng` registers `ProjectTasksWorkstreamsPanel` (`@RegisterClassEx(BaseFormPanel, ...)` with key `form-panel:MJ: Projects:tasks-workstreams`) into the `MJ: Projects` form's `after-related` slot as a `Primary` left-nav tab (`Tasks & Workstreams`, `visibleWhen: 'saved'`, `whenEmpty: 'show'`).

### Capabilities

- **Unified Direct + Polymorphic Discovery:** `LoadProjectTasksAndWorkstreams` (`@mj-biz-apps/tasks-core`) queries direct `Task.ProjectID` rows and—when installed on a MemberJunction `6.3.x` host shipping the Cross-App Projects schema (`MJ: Project Record Links`)—polymorphic `MJ: Project Record Links` rows in a single batched `rv.RunViews([...])` request, deduplicating overlapping links, preserving pins and link-type badges, and degrading gracefully to direct `Task.ProjectID` linking on hosts without `MJ: Project Record Links`.
- **Root Workstream Rollups:** Displays aggregate KPIs (`Linked Tasks`, `Root Workstreams`, `Avg Progress`, `Blocked / Overdue`), subtask progress bars (`CompletedChildCount / TotalSubtreeCount`), due dates with overdue indicators, status/priority badges, and clickable assignee chips.
- **1-Click Task / Workstream Creation:** Users with `CanCreate` permission on `MJ_BizApps_Tasks: Tasks` can click **Add Task / Workstream** to create a task linked directly via `Task.ProjectID` and refresh the tab immediately.
- **Permission & Caching Discipline:** Strictly obeys the 5-Rule BizApps Performance & Caching Standard (`CanReadEntity` gating for `Tasks`, `Task Assignments`, and `MJ: Project Record Links`, `ResultType: 'simple'` projections, `TasksEngineBase` cached People/TaskType lookups, zero `CacheLocal` on RLS entities, `UserInfoEngine` preference persistence, and 100% `--mj-*` semantic design tokens).

## Workspace Project Navigation on Task Headers

Both `TaskHeaderPanel` (full `MJ_BizApps_Tasks: Tasks` entity form hero) and `TaskDetailPanelComponent` (task/workstream slide-over inspector) resolve linked Workspace Projects via `LoadWorkspaceProjectsForTask` (combining direct `Task.ProjectID` and, when available on the host, polymorphic `MJ: Project Record Links`, gated on `MJ: Projects` read permission) and render clickable **Workspace Project** pills that navigate directly to the corresponding `MJ: Projects` record form.
