---
"@mj-biz-apps/tasks-entities-server": minor
"@mj-biz-apps/tasks-actions": patch
---

Implement `TasksGetMyDayServerOperation` (`BizAppsTasks.GetMyDay`) in `@mj-biz-apps/tasks-entities-server` with agent read policy enforcement, batched `RunView` queries, Person/Organization resolution, and bounded `HorizonDays`/`MaxItems` clamping, and delegate `GetMyTasksBriefingAction` in `@mj-biz-apps/tasks-actions` to `BizAppsTasks.GetMyDay` with a safe fallback when unregistered.
