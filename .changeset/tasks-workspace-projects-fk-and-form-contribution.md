---
"@mj-biz-apps/tasks-core": minor
"@mj-biz-apps/tasks-entities": minor
"@mj-biz-apps/tasks-ng": minor
"@mj-biz-apps/tasks-server": minor
---

Add Cross-App Workspace Projects integration for BizApps Tasks:

- **Database schema & dual-DB parity:** Add nullable `Task.ProjectID` (`UNIQUEIDENTIFIER NULL` / `UUID NULL`) with `CONSTRAINT [FK_Task_Project] FOREIGN KEY ([ProjectID]) REFERENCES [${mjSchema}].[Project]([ID])`, `MS_Description`, CodeGen-managed `IDX_AUTO_MJ_FKEY_Task_ProjectID`, `vwTasksGenerated` / layered `vwTasks` virtual `Project` projection, `spCreateTask`/`spUpdateTask` updates, and deterministic split-bake PostgreSQL parity (`V202701011700__v7.2.x__Task_ProjectID_FK`).
- **`MJ: Projects` Form Contribution (`Tasks & Workstreams` tab):** Register `ProjectTasksWorkstreamsPanel` (`@RegisterClassEx(BaseFormPanel, 'form-panel:MJ: Projects:tasks-workstreams')`) in `@mj-biz-apps/tasks-ng` displaying direct `Task.ProjectID` tasks (and, on MemberJunction `6.3.x` hosts with `MJ: Project Record Links`, polymorphically linked tasks) with root and mid-tree workstream progress rollups, statuses, due dates, assignees, truncation notice, and 1-click **Add Task / Workstream** creation using 100% `--mj-*` semantic tokens.
- **Workspace Project pills on Task surfaces:** Display clickable **Workspace Project** pills in `TaskHeaderPanel` and `TaskDetailPanelComponent` whenever `Task.ProjectID` (or, when available, `MJ: Project Record Links`) is set and the user has read access to `MJ: Projects`, navigating directly to the `MJ: Projects` record form.
- **Shared batched loaders & documentation:** Export `LoadProjectTasksAndWorkstreams`, `LoadWorkspaceProjectsForTask`, and pure merge/rollup/filter helpers from `@mj-biz-apps/tasks-core`, and add `docs/WORKSPACE_PROJECTS.md`.
