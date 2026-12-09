---
"@mj-biz-apps/tasks-core": minor
"@mj-biz-apps/tasks-entities": minor
"@mj-biz-apps/tasks-server": minor
"@mj-biz-apps/tasks-ng": minor
"@mj-biz-apps/tasks-integration-tests": minor
---

Assignee- and organization-scoped access for apps that do not give their users `UI`, and private assignees:

- Roles `Tasks Assignee` (the tasks assigned to the user, as their BizApps Common person or as their user; only their own assignment row), `Tasks Organization Manager` and `Tasks Organization Viewer` (tasks whose `OrganizationID` is a BizApps Common organization the user belongs to through an Active Member/Employee/Board Member/Volunteer relationship), with fourteen `Tasks: …` row filters on Tasks, Task Assignments, Task Comments, Task Activities, Task Links and Task Check Ins (create and update filtered the same way) and unfiltered read of the Task Types, Task Roles and Task Type Status catalogs. Metadata only (`metadata/security-roles`, `row-level-security-filters/.scoped-roles-rls-filters.json`, `entities/.scoped-role-permissions.json`).
- Migration `V202612081201__v1.16.x__TaskAssignment_Assignee_Privacy.sql`: `TaskAssignment.HideAssigneeIdentity` (default 0) and `TaskAssignment.AssigneeLabel`. A hidden assignment row is read only by its assignee and by readers allowed every assignment of the task; comments, activities and check-ins a hidden assignee wrote are withheld from the Assignee and Viewer roles.
- Remote Operation `BizAppsTasks.GetTaskAssignees` (`BizAppsTasksGetTaskAssigneesOperation`): a task's assignees as the caller may see them, with a hidden assignee's label (`AssigneeLabel`, else `Reviewer 2`) and no IDs for anyone but the assignee and the organization's staff. Labels and the reveal rule are `TaskAssigneePrivacy` in `@mj-biz-apps/tasks-core`.
- Standalone component `<bizapps-task-assignees [TaskID] [Provider]>` that shows that list and reads nothing else.
- Integration bundle `task-scoped-roles` (SR1–SR5); `test-harnesses/integration.mjs` now refreshes the user cache through the provider.

See `docs/scoped-roles-and-private-assignees.md`. The PostgreSQL counterparts are under `migrations-pg/`, stamped `needs-hand-rebaked` and not yet applied to PostgreSQL.
