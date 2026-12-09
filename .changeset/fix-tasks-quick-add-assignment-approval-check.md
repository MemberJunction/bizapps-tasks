---
"@mj-biz-apps/tasks-entities-server": patch
---

Allow `TaskAssignmentEntityServer.ValidateAsync()` to inspect an unsaved in-flight parent `Task` during composite `task.Save()` creation (such as Home dashboard Quick Add) instead of failing closed on a pre-insert database lookup, while preserving full approval-assignment authorization rules and RLS denial for standalone or saved-task assignment writes.
