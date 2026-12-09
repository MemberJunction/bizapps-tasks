---
"@mj-biz-apps/tasks-ng": patch
---

Share a single pre-loaded task dataset (tasks, assignees, dependencies, tags, record links, pending field suggestions, and workflow stages) across WBS, List, Board (Kanban), Timeline (Gantt), and KPIs on `TasksDashboardPageComponent` so switching views and categories is instant with zero redundant `RunView` calls while preserving standalone self-loading behavior on child components.
