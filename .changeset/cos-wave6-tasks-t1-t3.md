---
"@mj-biz-apps/tasks-core": minor
"@mj-biz-apps/tasks-entities-server": minor
"@mj-biz-apps/tasks-actions": minor
"@mj-biz-apps/tasks-server": minor
---

Implement Chief of Staff Tasks Plan Phases T1–T3 (Wave 6):

- **Phase T1 (Security & Foundations):**
  - Remove unfiltered `Developer` and `Integration` grants across all 9 meeting entities (D5) and bind dual-dialect (SQL Server + PostgreSQL) `Tasks: Visible Meeting Notes` (Notes + Decisions) and `Tasks: Visible Meeting Transcripts` RLS filters on the `UI` role.
  - Register `MeetingArtifactPermissionDelegate` (`BaseArtifactPermissionDelegate` for `MJ_BizApps_Tasks: Meetings`) and stamp `DelegateEntityID`/`DelegateRecordID` when publishing Shared meeting notes as MJ Docs so document visibility tracks the meeting audience.
  - Inherit `MeetingType.DefaultVisibility` (`'Private'` for 1:1 types) in `MeetingEntityServer` so GraphQL and direct CRUD creates match `MeetingService.create`.
  - Enforce `Scope = 'Private'` owner exclusivity in `MeetingNoteEntityServer`, front-load every authorization and target-task read check in `ProcessMeetingTranscriptAction` and `AcceptMeetingCommitmentsAction` before any external fetch or write, and redact attendee/inline emails before LLM prompt execution.
- **Phase T2 (Transcripts, Decisions & Notes Library):**
  - Open `ProcessMeetingTranscript` / `MeetingNotesService.draftFromTranscript` to any meeting attendee for their own `Scope = 'Private'` notes (D8) while keeping `Scope = 'Shared'` organizer/admin only, and add `PublishMeetingNoteToSharedAction` (`Publish Meeting Note to Shared`).
  - Chunk long transcripts across `MaxMeetingTranscriptChars` instead of rejecting them, persist structured `MeetingDecision` rows linked to `MJ: Transcript Segments` and `PassageRef`, and enable scoped search + Entity Documents for `Meeting Notes` and `Meeting Decisions`.
  - Add `MeetingEndedTranscriptPollJob` (`ScheduledJobMeetingEndedTranscriptPoll`, shipped `Paused` by default) to mark ended meetings `Completed` and poll platform transcript providers within a bounded retry window and attempt cap before issuing a one-time notice.
- **Phase T3 (Self-Maintaining Tasks):**
  - Opt `MJ_BizApps_Tasks: Tasks` into `'FIELD_SUGGESTION'` comments and add `MeetingTaskSuggestionService` + `ProposeTaskUpdatesFromTextAction` to extract task completion, due-date, and priority updates from meetings, email, SMS, and conversations into grouped `MJ: Field Suggestions` with opaque passage locators and polymorphic evidence references.
  - Verify completion claims against caller-visible child subtasks, blocking dependencies, and linked `bizapps-tasks-github` PRs/Issues (refreshing stale `LastSyncedAt` via `Sync GitHub Repository Tasks`), refusing auto-close on contradictions and supporting full undo restoration of `PreviousValue` under D9 (auto-apply off by default).
