---
"@mj-biz-apps/tasks-entities": minor
"@mj-biz-apps/tasks-core": minor
"@mj-biz-apps/tasks-server": minor
"@mj-biz-apps/tasks-ng": minor
---

Add structured `Task.Configuration` JSON support and custom Task Type UI takeover plugins for the Task Detail Inspector:

- **Schema & ORM (`Task.Configuration`)**: Add additive `Configuration` (`NVARCHAR(MAX) NULL` / `TEXT NULL`) column on `Task` with dual-engine SQL Server + PostgreSQL migrations, `JSONType = 'TaskConfiguration'` entity field metadata, regenerated views/stored procedures/GraphQL types, and typed `GetParsedConfiguration()` / `SetParsedConfiguration()` accessors on `TaskEntity`.
- **Core Helpers (`@mj-biz-apps/tasks-core`)**: Export `TaskJsonValue`, `TaskJsonObject`, `TaskConfigurationChecklistItem`, `TaskConfigurationDisplayOptions`, `TaskConfiguration`, plus pure defensive helpers `ParseTaskConfiguration`, `SerializeTaskConfiguration`, `GetTaskTypeAttributes`, `MergeTaskTypeAttributes`, and `MergeTaskConfiguration`.
- **Task Detail Plugins (`@mj-biz-apps/tasks-ng`)**: Extend `TaskDetailContributionMetadata` with `taskTypeCodes` (case-insensitive matching) and `mode: 'append' | 'replace-body'` (defaulting to `'append'`), extend `TaskDetailContributionContext` with `TaskTypeCode`, `TaskConfiguration`, and `SaveTaskConfiguration`, add `MatchesTaskDetailContributionTypeCode` and `ResolveTaskDetailContributionPlan`, and update `TaskDetailPanelComponent` / `TaskDetailContributionsSlotComponent` to support body replacement with header chrome preservation, append contributions, optional standard-fields toggle, and graceful fallback.
