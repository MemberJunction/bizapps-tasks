---
"@mj-biz-apps/tasks-core": minor
"@mj-biz-apps/tasks-ng": minor
"@mj-biz-apps/tasks-server": minor
---

Wave 4 Unified Inbox notifications: add pluggable `TaskApprovalNotificationCard` (`BaseNotificationCardDriver` + `BaseNotificationCardComponent`) and `BaseTaskApprovalDetailPlugin` / `BaseTaskApprovalDetailComponent` plugin registry, add `Task Approval Requested` / `Task Blocked` / `Task Comment` notification types, flip `Task Completed` to `DefaultEmail: false` (`DefaultPriority: Low`), eliminate direct `MJ: User Notifications` writes in `TaskNotificationHandler`, suppress duplicate Collaboration Space task notifications, and auto-stamp `ActionCompletedAt` when a `TaskDecision` settles.
