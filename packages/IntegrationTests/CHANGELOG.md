# @mj-biz-apps/tasks-integration-tests

## 7.2.0

### Patch Changes

- Updated dependencies [1fffb45]
- Updated dependencies [52c8289]
- Updated dependencies [145c152]
- Updated dependencies [a45e233]
- Updated dependencies [4eb9299]
- Updated dependencies [f2f778d]
- Updated dependencies [ef09eb7]
- Updated dependencies [c8a526d]
- Updated dependencies [f9fb2b5]
- Updated dependencies [ee0f8cd]
- Updated dependencies [dacd888]
- Updated dependencies [0b58e3e]
- Updated dependencies [0e25896]
- Updated dependencies [7a0a09d]
  - @mj-biz-apps/tasks-entities@7.2.0
  - @mj-biz-apps/tasks-core@7.2.0
  - @mj-biz-apps/tasks-entities-server@7.2.0
  - @mj-biz-apps/tasks-server@7.2.0
  - @mj-biz-apps/tasks-actions@7.2.0

## 7.1.0

### Minor Changes

- 49e5498: Assignee- and organization-scoped access for apps that do not give their users `UI`, and private assignees:

  - Roles `Tasks Assignee` (the tasks assigned to the user, as their BizApps Common person or as their user; only their own assignment row), `Tasks Organization Manager` and `Tasks Organization Viewer` (tasks whose `OrganizationID` is a BizApps Common organization the user belongs to through an Active Member/Employee/Board Member/Volunteer relationship), with fourteen `Tasks: …` row filters on Tasks, Task Assignments, Task Comments, Task Activities, Task Links and Task Check Ins (create and update filtered the same way) and unfiltered read of the Task Types, Task Roles and Task Type Status catalogs. Metadata only (`metadata/security-roles`, `row-level-security-filters/.scoped-roles-rls-filters.json`, `entities/.scoped-role-permissions.json`).
  - Migration `V202612180200__v7.1.x__TaskAssignment_Assignee_Privacy.sql`: `TaskAssignment.HideAssigneeIdentity` (default 0) and `TaskAssignment.AssigneeLabel`. A hidden assignment row is read only by its assignee and by readers allowed every assignment of the task; comments, activities and check-ins a hidden assignee wrote are withheld from the Assignee and Viewer roles.
  - Remote Operation `BizAppsTasks.GetTaskAssignees` (`BizAppsTasksGetTaskAssigneesOperation`): a task's assignees as the caller may see them, with a hidden assignee's label (`AssigneeLabel`, else `Reviewer 2`) and no IDs for anyone but the assignee and the organization's staff. Labels and the reveal rule are `TaskAssigneePrivacy` in `@mj-biz-apps/tasks-core`.
  - Standalone component `<bizapps-task-assignees [TaskID] [Provider]>` that shows that list and reads nothing else.
  - Integration bundle `task-scoped-roles` (SR1–SR6); `test-harnesses/integration.mjs` now refreshes the user cache through the provider.

  See `docs/scoped-roles-and-private-assignees.md`. The PostgreSQL counterparts are under `migrations-pg/`, stamped `needs-hand-rebaked` and not yet applied to PostgreSQL.

### Patch Changes

- Updated dependencies [49e5498]
- Updated dependencies [375e632]
- Updated dependencies [2c5bfad]
- Updated dependencies [fd3e1f0]
- Updated dependencies [07af238]
- Updated dependencies [e4a5672]
- Updated dependencies [afa7ce7]
- Updated dependencies [18ece3a]
- Updated dependencies [b0a0c24]
  - @mj-biz-apps/tasks-core@7.1.0
  - @mj-biz-apps/tasks-entities@7.1.0
  - @mj-biz-apps/tasks-server@7.1.0
  - @mj-biz-apps/tasks-entities-server@7.1.0
  - @mj-biz-apps/tasks-actions@7.1.0

## 7.0.0

### Patch Changes

- Updated dependencies [c1c4cb0]
- Updated dependencies [3233fd7]
- Updated dependencies [ddc7357]
- Updated dependencies [4df66bf]
- Updated dependencies [320d2c3]
- Updated dependencies [851a878]
- Updated dependencies [485f834]
- Updated dependencies [b016491]
- Updated dependencies [6c62e38]
- Updated dependencies [22da2f2]
- Updated dependencies [ef2cc81]
- Updated dependencies [1675071]
- Updated dependencies [9763345]
- Updated dependencies [6a3c4b5]
- Updated dependencies [2894c07]
- Updated dependencies [397f250]
- Updated dependencies [3c167ff]
- Updated dependencies [8007c11]
- Updated dependencies [570ba06]
- Updated dependencies [9df3ee7]
- Updated dependencies [662b039]
- Updated dependencies [fb688b7]
- Updated dependencies [4b2679c]
- Updated dependencies [37a73b8]
- Updated dependencies [79a7cf6]
- Updated dependencies [b976cca]
- Updated dependencies [9ab19a3]
- Updated dependencies [09df0ec]
- Updated dependencies [96b578b]
- Updated dependencies [c4ac4c8]
- Updated dependencies [dc271fc]
- Updated dependencies [e5a73ce]
- Updated dependencies [eeb37b7]
- Updated dependencies [0df595b]
- Updated dependencies [0a7310a]
- Updated dependencies [a6db1af]
- Updated dependencies [b133a82]
- Updated dependencies [52d4af0]
  - @mj-biz-apps/tasks-actions@7.0.0
  - @mj-biz-apps/tasks-core@7.0.0
  - @mj-biz-apps/tasks-entities@7.0.0
  - @mj-biz-apps/tasks-server@7.0.0
  - @mj-biz-apps/tasks-entities-server@7.0.0

## 1.13.0

### Patch Changes

- @mj-biz-apps/tasks-entities@1.13.0
- @mj-biz-apps/tasks-entities-server@1.13.0

## 1.12.0

### Patch Changes

- Updated dependencies [7b3ea77]
- Updated dependencies [86d0081]
  - @mj-biz-apps/tasks-entities-server@1.12.0
  - @mj-biz-apps/tasks-entities@1.12.0

## 1.11.1

### Patch Changes

- @mj-biz-apps/tasks-entities@1.11.1
- @mj-biz-apps/tasks-entities-server@1.11.1

## 1.11.0

### Patch Changes

- Updated dependencies [bd16eee]
- Updated dependencies [a2bab10]
- Updated dependencies [f50bd0d]
- Updated dependencies [55de4fa]
  - @mj-biz-apps/tasks-entities@1.11.0
  - @mj-biz-apps/tasks-entities-server@1.11.0

## 1.10.0

### Patch Changes

- Updated dependencies [20d8ecd]
- Updated dependencies [304ed58]
- Updated dependencies [8f2cc7b]
- Updated dependencies [86887d2]
- Updated dependencies [49b744f]
  - @mj-biz-apps/tasks-entities-server@1.10.0
  - @mj-biz-apps/tasks-entities@1.10.0

## 1.9.0

### Patch Changes

- Updated dependencies [525d508]
  - @mj-biz-apps/tasks-entities@1.9.0
  - @mj-biz-apps/tasks-entities-server@1.9.0

## 1.8.0

### Patch Changes

- Updated dependencies [4fa9ceb]
  - @mj-biz-apps/tasks-entities@1.8.0
  - @mj-biz-apps/tasks-entities-server@1.8.0

## 1.7.2

### Patch Changes

- Updated dependencies [a4ad11a]
  - @mj-biz-apps/tasks-entities-server@1.7.2
  - @mj-biz-apps/tasks-entities@1.7.2

## 1.7.1

### Patch Changes

- Updated dependencies [cbdce43]
  - @mj-biz-apps/tasks-entities@1.7.1
  - @mj-biz-apps/tasks-entities-server@1.7.1

## 1.7.0

### Patch Changes

- Updated dependencies [884b8bc]
- Updated dependencies [209989d]
- Updated dependencies [6a8c054]
  - @mj-biz-apps/tasks-entities@1.7.0
  - @mj-biz-apps/tasks-entities-server@1.7.0

## 1.6.2

### Patch Changes

- Updated dependencies [21ab9b0]
  - @mj-biz-apps/tasks-entities@1.6.2
  - @mj-biz-apps/tasks-entities-server@1.6.2

## 1.6.1

### Patch Changes

- @mj-biz-apps/tasks-entities@1.6.1
- @mj-biz-apps/tasks-entities-server@1.6.1

## 1.6.0

### Patch Changes

- Updated dependencies [e9cf427]
  - @mj-biz-apps/tasks-entities@1.6.0
  - @mj-biz-apps/tasks-entities-server@1.6.0

## 1.5.0

### Patch Changes

- Updated dependencies [66e1d7b]
  - @mj-biz-apps/tasks-entities@1.5.0
  - @mj-biz-apps/tasks-entities-server@1.5.0

## 1.4.3

### Patch Changes

- Updated dependencies [921648d]
  - @mj-biz-apps/tasks-entities@1.4.3
  - @mj-biz-apps/tasks-entities-server@1.4.3

## 1.4.2

### Patch Changes

- Updated dependencies [a49f88a]
  - @mj-biz-apps/tasks-entities@1.4.2
  - @mj-biz-apps/tasks-entities-server@1.4.2

## 1.4.1

### Patch Changes

- Updated dependencies [c2969c4]
  - @mj-biz-apps/tasks-entities@1.4.1
  - @mj-biz-apps/tasks-entities-server@1.4.1

## 1.4.0

### Patch Changes

- Updated dependencies [0064e26]
- Updated dependencies [0592ecc]
  - @mj-biz-apps/tasks-entities@1.4.0
  - @mj-biz-apps/tasks-entities-server@1.4.0

## 1.3.0

### Patch Changes

- Updated dependencies [90418c2]
- Updated dependencies [178cced]
- Updated dependencies [f2a41f2]
- Updated dependencies [3431e79]
- Updated dependencies [52e9d2d]
  - @mj-biz-apps/tasks-entities@1.3.0
  - @mj-biz-apps/tasks-entities-server@1.3.0
