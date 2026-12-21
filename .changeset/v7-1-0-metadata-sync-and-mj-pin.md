---
"@mj-biz-apps/tasks-entities": minor
"@mj-biz-apps/tasks-ng": patch
---

Add `V202612180300__v7.1.x__Metadata_Sync.sql` (and `.pg.sql` counterpart) shipping all `metadata/` changes since `v7.0.0` (scoped roles, RLS filters, entity permissions, Meetings System-role permissions, and `BizAppsTasks.GetTaskAssignees` remote operation), and bump the MJ 6.3 peer dependency floor to `>=6.3.0-edge.5 <6.4.0` for unified `<mj-kanban-board>` compatibility.
