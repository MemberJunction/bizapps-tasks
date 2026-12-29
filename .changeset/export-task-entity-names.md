---
"@mj-biz-apps/tasks-entities": patch
"@mj-biz-apps/tasks-entities-server": patch
---

Export canonical `TASK_ENTITY_NAMES` constant (along with `TaskEntityKey` and `TaskEntityName` types) from `@mj-biz-apps/tasks-entities` covering all `MJ_BizApps_Tasks: *` entities, and adopt `TASK_ENTITY_NAMES` in `@mj-biz-apps/tasks-entities` custom subclasses and `@mj-biz-apps/tasks-entities-server` (`TaskEntityServer`, `TaskDecisionEntityServer`, `TaskCheckInEntityServer`).
