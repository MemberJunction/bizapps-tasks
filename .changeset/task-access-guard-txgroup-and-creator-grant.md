---
"@mj-biz-apps/tasks-entities-server": patch
---

Allow `TaskAccessGuard` (`VerifyTasksReadable` / `CheckTaskChildAccess`) to recognize unsaved `MJ_BizApps_Tasks: Tasks` records already queued as `Create` operations in the exact same active `TransactionGroup` for the exact same user, unblocking multi-level task hierarchy, dependency, and link creation in a single atomic transaction while preserving all RLS security invariants.

Also ensure `TaskEntityServer` creates a direct `User` `MJ: Access Control Rules` row (projected by MJ Core into `RecordAccessGrant`) when a non-System user or service principal with no linked `Person` (`CreatedByPersonID = null`) creates a task, resolving MemberJunction/bizapps-tasks#296.
