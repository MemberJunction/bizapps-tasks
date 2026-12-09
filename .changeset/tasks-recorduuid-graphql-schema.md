---
"@mj-biz-apps/tasks-server": patch
---

Expose persisted computed `RecordUUID` / `ScopeRecordUUID` read-only GraphQL fields on the 6 link/scope ObjectTypes (`TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, `TimesheetSchedule`) matching the `EntityField` metadata added in PR #278.
