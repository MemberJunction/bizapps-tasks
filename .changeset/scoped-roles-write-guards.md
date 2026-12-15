---
"@mj-biz-apps/tasks-entities-server": minor
---

Close the write holes the scoped Tasks roles' row filters left open, and fix the hidden-assignee read filters:

- `TaskAssignmentEntityServer` refuses moving an assignment onto another task when the caller holds a scoped Tasks role, unless they also hold an organization-wide update (an unfiltered update grant, or `Tasks Organization Manager` over both tasks' organizations); a `Tasks Assignee` could move their own assignment onto any task. A caller who holds no scoped role is not affected: their own roles' row filters decide the update, as before. The tasks it checks, for this rule and the approval rule, are read as the system user, so row-level security no longer hides the target task and skips the check. UUIDs are compared with `UUIDsEqual`, and the provider is the entity's own.
- `TaskEntityServer` refuses changing a saved task's `OrganizationID` under the same rule.
- New `TaskActivityEntityServer`: for a row-filtered caller, a new activity's `PersonID` is the caller's person, and any other person is refused.
- Row filters (`metadata/row-level-security-filters/.scoped-roles-rls-filters.json`): the six hidden-assignee exclusions on comments, activities and check-ins now cover assignees that are users (`MJ: Users`) as well as people, and test the caller with `(SELECT COUNT(*) …) = 0` instead of a `NOT IN` that one NULL emptied. All fourteen scoped filters now pass MJ's save-time row-filter screen, which refuses `UNION` (and refused `EXISTS` when these filters were written; MJ `next` now allows it): the caller's-person match is an OR of two `IN` subqueries, and existence tests compare a `COUNT(*)`. The filters are SQL Server text; no PostgreSQL variant is authored yet. They are metadata, so they reach a host with the release's metadata migration.

See `docs/scoped-roles-and-private-assignees.md`.
