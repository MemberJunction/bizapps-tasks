# Scoped roles and private assignees

BizApps Tasks grants its tables to the `UI` role. Since Record Access those grants carry row filters of their own
(`Tasks: Writable Tasks` on a task update, for one), written for a host whose users all work in one place: they do
not separate organizations, and they do not hide an assignee. An app that isolates organizations from one another,
or hides who reviews what (BizApps Credentialing, for one), cannot give its users `UI`. These roles give such an
app's users Tasks without it. Every grant on a task table carries a row filter.

A user who holds `UI` and none of these roles is unaffected by them: the organization rules below apply only to a
holder of a scoped role, and such a user's own roles' filters decide what they may change, as before.

## Roles

| Role | Tasks | Task Assignments | Comments, Activities, Check Ins | Task Links |
|---|---|---|---|---|
| `Tasks Assignee` | read, update: tasks assigned to them | read, update: **their own row only** | read: on their tasks, except those written by another assignee whose identity is hidden; create: on their tasks, as themselves | read: of their tasks |
| `Tasks Organization Manager` | create, read, update, delete: tasks of their organizations | every operation, hidden assignees included | every operation | every operation |
| `Tasks Organization Viewer` | read: tasks of their organizations | read: those whose identity is not hidden, and their own | read: except those written by a hidden assignee | read |

All three read the catalogs `Task Types`, `Task Roles` and `Task Type Status` unfiltered (they name kinds of
work, not anyone's).

- **Assigned to me**: an assignment whose assignee is the user's BizApps Common person (People or an IS-A subtype;
  the person is the user's own People link, `LinkedEntityID` / `LinkedEntityRecordID`, else the person whose
  deprecated `LinkedUserID` names the user) or the user itself (`MJ: Users`).
- **Their organizations**: `Task.OrganizationID` is a BizApps Common organization the user's person has an
  Active, unended `Member`, `Employee`, `Board Member` or `Volunteer` relationship to. Child rows (assignments,
  comments, activities, links, check-ins) follow their task. A task with no `OrganizationID` belongs to no
  organization: only its assignees reach it through these roles.

Create and update filters are checked against the new values, so a manager cannot create a task in, or move one
to, another organization.

### What the row filters cannot decide

A user's filters for one operation are OR'd together, so a user holding two of these roles passes an update on
whichever filter is wider. The assignee filters say nothing about a task's organization or the task an assignment is
on, so three rules are enforced by the server subclasses in `@mj-biz-apps/tasks-entities-server` instead:

- **A task's organization** (`TaskEntityServer`): for a caller who holds one of the scoped roles, changing
  `Task.OrganizationID` of a saved task needs an organization-wide update: an unfiltered update grant on Tasks, or
  `Tasks Organization Manager` over both the old and the new organization. A `Tasks Assignee` cannot move their
  task anywhere. A caller who holds none of the scoped roles is not checked here: their own roles' row filters
  decide the update, as they did before these roles existed.
- **The task of an assignment** (`TaskAssignmentEntityServer`): moving an assignment onto another task needs the
  same, over both tasks' organizations. The tasks are read as the system user, so row-level security cannot hide
  the target (the approval-reassignment rule reads them the same way).
- **The author of an activity** (`TaskActivityEntityServer`): for a caller whose grant on Task Activities is
  row-filtered, a new activity's `PersonID` is the caller's person (stamped when unset), and any other person is
  refused. Comments and check-ins pin their author in their create filters.

The organization membership these read is the one the filters use (above), read as the system user.

### Hidden assignees' rows

The read filters withhold a hidden assignee's comments, activities and check-ins whether the assignee is a person
or a user (`MJ: Users`): a row is theirs when its author is that person, a person bound to that user, or, for a
check-in, that user (`AuthorUserID`) or a user bound to that person. The caller's own rows are kept. The exclusion is
`ID NOT IN (SELECT hx.ID …)` over the primary key, which is never NULL (a filter cannot name the outer row: MJ applies
it to the bare view, and on writes to a synthetic row), and every test of the caller inside it is a
`(SELECT COUNT(*) …) = 0`, so a NULL (a user whose People link has no record ID) can no longer empty the exclusion.

### Writing these filters

MJ screens a role filter's text when it is saved (`ScreenRoleRowFilterText`, through `SQLExpressionValidator`), and
`mj sync push` rolls back on a refusal. The screen allows subqueries and function calls but refuses `UNION`,
`INTERSECT`, `EXCEPT`, `IF` and `FOR`. (It also refused `EXISTS`, `ANY`, `ALL` and `SOME` when these filters were
written; MJ `next` allows them wherever subqueries are allowed. The `COUNT(*)` form below predates that and is
equivalent.) The filters write "the caller's person" as
`(X IN (SELECT <the user's People link>) OR X IN (SELECT <People linked back to the user>))`, and an existence test as
`(SELECT COUNT(*) FROM … WHERE …) > 0` (or `= 0` for its negation). `scoped-roles-rls-filters.test.ts` runs the
same screen on every filter.

## Private assignees

`TaskAssignment.HideAssigneeIdentity` (default 0) marks an assignment whose assignee some readers must not know,
and `TaskAssignment.AssigneeLabel` is what they see instead (`Reviewer 2`). A hidden assignment row is read only by
its assignee and by readers who may read every assignment of the task (`Tasks Organization Manager`, and roles with
unfiltered read such as `UI` — a host that must hide reviewers from its users does not give them `UI`).

`BizAppsTasks.GetTaskAssignees` (`BizAppsTasksGetTaskAssigneesOperation` in `@mj-biz-apps/tasks-entities`) returns a task's
assignees as the caller may see them:

```typescript
const r = await new BizAppsTasksGetTaskAssigneesOperation().Execute({ TaskID }, { provider });
// r.Output.Assignees: { AssignmentID, RoleName, Status, DisplayName, IsIdentityHidden, IsCaller,
//                       AssigneeEntityID, AssigneeRecordID }
```

The caller must be able to read the task (otherwise `NOT_FOUND`). A hidden assignee is revealed only to the
assignee and to a caller whose own permissions admit the assignment row; everyone else gets its label —
`AssigneeLabel`, else the role and its position among the task's assignments of that role (`Reviewer 2`) — and no
IDs.

The standalone component `<bizapps-task-assignees [TaskID] [Provider]>` (`@mj-biz-apps/tasks-ng`) shows that list.
It reads nothing but the operation, so it works for users who hold only these roles.

The integration bundle `task-scoped-roles` (SR1–SR6) proves the reads, the refused writes and the operation against
the database, as users who hold only the role under test.

## Not covered yet

- The existing list, kanban, gantt and detail components (`bizapps-task-list`, `bizapps-my-tasks`, …) accept a
  `Provider` and their task rows follow the user's row filters, but they also read whole tables these roles do not
  grant (People, Task Tags, Task Tag Links, Time Entries, Task Categories), and some write paths (quick add,
  assignment from the detail panel) use the default provider. They have not been made to degrade for these roles.
- No PostgreSQL `PlatformVariants` are authored for these filters.
