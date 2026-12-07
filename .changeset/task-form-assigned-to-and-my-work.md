---
"@mj-biz-apps/tasks-ng": patch
---

Promote **Assigned To** to the top of Task form surfaces and include unassigned self-created tasks in **My Work**.

- Add `TaskAssignedToPanel` (`inSectionKey: 'taskDetails'`, `sectionPosition: 'start'`) on the `MJ_BizApps_Tasks: Tasks` entity form so assignees (People and MJ Roles) are prominently visible and editable at the top of the primary `Task Details` section.
- Surface **Assigned To** first in `TaskHeaderPanel` (`.mjt-hero__meta`, before Organization, Category, and Schedule) with live refresh when assignments change.
- Promote **Assigned To** directly beneath the top Status / Priority / Due Date metadata bar (above Description and Connected Business Records) in both `<bizapps-task-detail-panel>` and `<bizapps-task-edit-panel>`.
- Add RLS-safe `LoadMyWorkTaskIDs` in `role-assignees.ts` and wire it into `MyTasksPageComponent.LoadMyWork` and `MyTasksComponent` so unassigned tasks created by the current person (including tasks created by Chief of Staff) appear in **My Work**, while self-created tasks explicitly delegated to others stay excluded and explicitly assigned tasks remain deduplicated.
