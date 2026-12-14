---
"@mj-biz-apps/tasks-ng": patch
---

Improve mobile responsive layouts at narrow viewports (`<= 640px`) across `TaskDashboardComponent`, `TaskTimeEffortComponent`, `MyTimeComponent`, `MyTimePageComponent`, and `ApprovalInboxComponent` (full-width mobile template drawer, horizontal scroll wrapper and stacked form/entry rows for Time & Effort, responsive My Time banners/breakdowns/grid column sizing, and stacked mobile rows in Approval Inbox), and switch `KanbanTaskData` from an `interface` to a `type` alias for `Record<string, unknown>` compatibility with `@memberjunction/ng-kanban`.
