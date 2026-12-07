---
"@mj-biz-apps/tasks-ng": patch
---

Register all four compiled BizApps Tasks dashboard widgets (`BizAppsTasks.ApprovalsWaitingWidget`, `BizAppsTasks.MyDayWidget`, `BizAppsTasks.UrgencyStripWidget`, `BizAppsTasks.QuickAddWidget`) as `BaseDashboardPart` host wrappers in `@mj-biz-apps/tasks-ng` with complete `WidgetDiscoveryMetadata`, `WidgetHostProps` forwarding, Explorer record/tab navigation, Quick add task persistence, approval decision orchestration, and `LoadBizAppsTasksClient()` tree-shaking retention so MJ Explorer's `ComponentPartComponent` resolves, mounts, and renders them cleanly.
