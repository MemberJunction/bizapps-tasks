---
"@mj-biz-apps/tasks-core": minor
"@mj-biz-apps/tasks-entities": minor
"@mj-biz-apps/tasks-entities-server": minor
"@mj-biz-apps/tasks-ng": minor
"@mj-biz-apps/tasks-server": minor
---

Add the canonical Meeting spine columns (`Meeting.CoreMeetingID`, `Meeting.SchedulingBookingID` with unique filtered index `UX_Meeting_SchedulingBookingID`, `Meeting.ICalUID`) and declarative IS-A subtype selector (`MeetingType.ExtensionEntity` + `SubtypeSelector: TypeID.ExtensionEntity` on `MJ_BizApps_Tasks: Meetings`) with paired SQL Server and PostgreSQL migrations, register the `tasks.party.meetings` Record Digest source provider (enforcing role-only audience ∩ builder RLS/FLS, unconditional Private exclusion, shared notes, confirmed decisions, and linked follow-up tasks), and wire ClassFactory-discoverable MJ Core adapters for scheduling booking lifecycle (`BizAppsTasksSchedulingBookingHandler` / `BaseSchedulingBookingCreatedHandler`), MJ Meet AI Memory follow-up tasks (`BizAppsTasksMeetingFollowUpTaskWriter` / `BaseMeetingFollowUpTaskWriter` + `BizAppsTasks.WriteMeetingFollowUpTask` remote op), and CRM Activity timeline projection (`ProjectTasksMeetingToActivityTimeline`).
