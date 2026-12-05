---
"@mj-biz-apps/tasks-entities": major
"@mj-biz-apps/tasks-core": major
"@mj-biz-apps/tasks-server": major
"@mj-biz-apps/tasks-actions": major
"@mj-biz-apps/tasks-ng-widgets": major
"@mj-biz-apps/tasks-ng": major
---

Breaking (6.x): Move meeting transcript storage, source drivers, and transcript parsing onto MJ Core (`MJ: Transcripts`, `MJ: Transcription Runs`, `MJ: Transcript Segments`, `@memberjunction/core-actions`), drop `Meeting.TranscriptFileID` and legacy Tasks-local transcript source/parser classes (`TranscriptSourceBase`, `ZoomTranscriptSource`, `AttachedFileTranscriptSource`, `transcript-parsing.ts`), and add the slim `MeetingTranscript` join table, `MeetingDecision` table, `Meeting` retry/notetaker columns, and `MeetingNote` private/shared scope and publish provenance. Existing non-null `Meeting.TranscriptFileID` attachments are preserved as `MeetingLink` rows (`Description = 'Migrated legacy transcript file attachment'`) pointing at `MJ: Files` and can be re-ingested into `MJ: Transcripts` via `Process Meeting Transcript` with `FileID`.
