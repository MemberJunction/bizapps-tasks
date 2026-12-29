# Meetings, Notetaker & Conferencing Providers Guide (`bizapps-tasks`)

**Read this before working with BizApps Tasks meetings (`MJ_BizApps_Tasks: Meetings`), meeting notes and decisions, transcript polling, `TaskMeetingNotetaker`, or conferencing provider integration.**

- **Packages**:
  - [`@mj-biz-apps/tasks-entities`](../packages/Entities/package.json) — Generated entity classes for `MJ_BizApps_Tasks: Meetings`, `Meeting Series`, `Meeting Types`, `Meeting Attendees`, `Meeting Agenda Items`, `Meeting Notes`, `Meeting Decisions`, `Meeting Links`, and `Meeting Transcripts`
  - [`@mj-biz-apps/tasks-entities-server`](../packages/EntitiesServer/package.json) — Server entity subclasses (`MeetingEntityServer`, `MeetingNoteEntityServer`, `MeetingDecisionEntityServer`, `MeetingTranscriptEntityServer`, `MeetingAttendeeEntityServer`, `MeetingSeriesEntityServer`, `MeetingAgendaItemEntityServer`, `MeetingLinkEntityServer`)
  - [`@mj-biz-apps/tasks-actions`](../packages/Actions/package.json) — Meeting transcript processing, task suggestions, notetaker plugin, and publishing actions (`MeetingTranscriptService`, `MeetingTaskSuggestionService`, `TaskMeetingNotetaker`, `MJNotetakerTranscriptSource`, `PublishMeetingNoteAsMJDocAction`, `PublishMeetingNoteToSharedAction`, `GetMyUpcomingMeetingsAction`)
  - [`@mj-biz-apps/tasks-server`](../packages/Server/package.json) — Scheduled background transcript polling (`MeetingEndedTranscriptPollJob`, `@RegisterClass(BaseScheduledJob, 'ScheduledJobMeetingEndedTranscriptPoll')`)
  - [`@mj-biz-apps/tasks-core`](../packages/Core/package.json) — Transcript PII redaction helpers (`transcript-redaction.ts`) and commitment similarity utilities

---

## 1. Architecture Overview

BizApps Tasks builds on MemberJunction Core's shared transcript, notetaker, and meeting-provider substrate rather than duplicating storage or OAuth credentials:

```mermaid
flowchart TB
    subgraph Core["MemberJunction Core (__mj.*)"]
        MP["MJ: Meeting Providers<br/>(BaseMeetingProvider / BaseTranscriptSource)"]
        TR["MJ: Transcripts<br/>+ Transcription Runs + Segments"]
        NT["MJ: Notetaker Sessions<br/>(BaseNotetaker)"]
        FS["MJ: Field Suggestions"]
    end

    subgraph Tasks["BizApps Tasks (__mj_BizApps_Tasks.*)"]
        MTG["Meetings + Meeting Series + Meeting Types<br/>(MeetingProviderID → __mj.MeetingProvider)"]
        MTR["MeetingTranscript<br/>(Links Meeting → Core Transcript / NotetakerSession)"]
        MN["MeetingNote (Scope = Private | Shared)<br/>+ MeetingDecision"]
        TNP["TaskMeetingNotetaker<br/>+ MJNotetakerTranscriptSource"]
        POLL["MeetingEndedTranscriptPollJob<br/>+ MeetingTranscriptService + MeetingTaskSuggestionService"]
    end

    MTG --> MP
    MTR --> TR
    MTR --> NT
    TNP --> NT
    TNP --> MN
    POLL --> TR
    POLL --> FS
```

---

## 2. Meeting Visibility, Security & RLS

1. **Private default for 1:1 meetings:** `MeetingEntityServer` enforces `Visibility = 'Private'` on 1:1 meeting types across every write entry point (UI, GraphQL, actions, and imports), not just service helpers.
2. **Attendee-scoped RLS (`Tasks: Visible Meetings`, `Tasks: Rows Of Visible Meetings`):** Private meetings and their child rows (`MeetingAttendee`, `MeetingAgendaItem`, `MeetingNote`, `MeetingDecision`, `MeetingLink`, `MeetingTranscript`) are readable only by their attendees and organizer — with zero unfiltered `Developer` or `Integration` role grants bypassing meeting RLS.
3. **Private-by-default notes & decisions (`Scope`):** Both `MJ_BizApps_Tasks: Meeting Notes` and `MJ_BizApps_Tasks: Meeting Decisions` carry `Scope` (`'Private'` default vs. `'Shared'`) and `OwnerUserID`. Any attendee may generate private notes from a transcript they can read; promoting a private note to `'Shared'` is an explicit action (`PublishMeetingNoteToSharedAction`).
4. **Published MJ Doc delegation (`__mj.RecordAccessGrant` Native RLS):** `PublishMeetingNoteAsMJDocAction` binds the created `MJ: Artifacts` document to the meeting via `DelegateEntityID` + `DelegateRecordID` so MJ Core's native `RecordAccessGrant` RLS enforces the meeting's live audience without a JS permission delegate.

---

## 3. Conferencing Providers (`MJ: Meeting Providers`)

Meetings, series, and meeting types reference MemberJunction Core's **`MJ: Meeting Providers`** (`Meeting.MeetingProviderID`, `MeetingSeries.MeetingProviderID`, `MeetingType.DefaultMeetingProviderID`) instead of maintaining an app-local provider table.

- When a virtual meeting is created, updated, or canceled in `MeetingEntityServer`, the server resolves the configured core `MJ: Meeting Providers` row and delegates to its registered `BaseMeetingProvider` driver (`MeetingDriverClass`).
- Credentials resolve first through the organizer's own `MJ: User Connected Accounts` entry, falling back to an explicitly configured org-level credential on `MJ: Meeting Providers` (with normalized `UserInfo` delegation) when permitted by policy.

---

## 4. Transcripts, Notetaker & Task Update Suggestions

### 4.1 Linking Core Transcripts (`MeetingTranscript`)

`MJ_BizApps_Tasks: Meeting Transcripts` joins a `Meeting` to one or more core `MJ: Transcripts` rows (and optionally an `MJ: Notetaker Sessions` row), with a unique filtered primary constraint (`UQ_MeetingTranscript_Meeting_Primary`) ensuring at most one primary transcript per meeting. `MeetingTranscriptEntityServer` validates caller authorization on both the meeting and the referenced transcript before saving.

### 4.2 `TaskMeetingNotetaker` & `MJNotetakerTranscriptSource`

- **`TaskMeetingNotetaker`** (`@RegisterClass(BaseNotetaker, 'TaskMeetingNotetaker')`): Extends core `BaseNotetaker` for `TaskMeeting` sessions. After transcription completes, it links the resulting core `MJ: Transcripts` row via `MeetingTranscript`, generates structured `MeetingNote` and `MeetingDecision` rows, and proposes task updates through `MeetingTaskSuggestionService`.
- **`MJNotetakerTranscriptSource`**: Reads transcripts captured by core `MJ: Notetaker Sessions` for a meeting under caller RLS so `MeetingTranscriptService` can process locally captured meetings through the same pipeline as external conferencing platforms.

### 4.3 Background Polling & Redaction

- **`MeetingEndedTranscriptPollJob`** (`ScheduledJobMeetingEndedTranscriptPoll`): Polls completed virtual meetings whose `TranscriptFetchStatus` is retryable (`IDX_Meeting_TranscriptRetry`), advancing `TranscriptFetchAttempts` and `TranscriptNextRetryAt` with bounded backoff.
- **Minimal data to models (`transcript-redaction.ts`):** Before sending transcript text to note/commitment extraction prompts, attendee email addresses are replaced with stable deterministic placeholders.

### 4.4 Self-Maintaining Tasks via `MJ: Field Suggestions`

`MeetingTaskSuggestionService` analyzes meeting transcripts and notes against the caller's visible open tasks and proposes status, due-date, assignee, and description updates as grouped **`MJ: Field Suggestions`** (`SuggestionGroupID`, `EvidenceEntityID`, `EvidenceRecordID`, `EvidencePassageRef`).

- Every suggestion starts in `Status = 'Pending'` for explicit review (accept, reject, group accept/reject, or undo) unless the user has explicitly opted into bounded auto-apply for their own tasks (`AIAgentUserPolicy.AutoApplyOwnTaskSuggestions`).
- Authorization checks run before any external fetch or write, and every referenced task is verified readable by `contextUser`.
