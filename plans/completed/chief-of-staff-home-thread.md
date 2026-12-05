> **Status: ARCHIVED (COMPLETE — 2026-12-05).** All BizApps Tasks phases (T1–T3, TaskMeetingNotetaker / MJNotetakerTranscriptSource, and Core MeetingProvider migration) have been implemented and verified across PRs `#264`, `#265` (merged), and `#266`, `#267` (Local Fable 5.2 CLEAN, open awaiting MJ `6.3.0-edge.4`).
> See the permanent evergreen guide: **[Meetings, Notetaker & Conferencing Providers Guide](../../guides/MEETINGS_NOTETAKER_AND_PROVIDERS_GUIDE.md)**.

---

# Chief of Staff home thread: the Tasks plan

**This is the bizapps-tasks half of one epic.** The master plan, with the decisions, the framework security work and the wave order, is in `MemberJunction/MJ` at `plans/chief-of-staff-home-thread/README.md`. Where the two differ, the master plan wins.

| | |
|---|---|
| **Sponsor** | Amith Nagarajan |
| **Status** | Ruled 2026-12-02. Starts after MJ waves 3 and 4 merge (master plan section 10). |
| **Linked pull requests** | MJ: the master plan. bizapps-software-factory (internal): the Phase 0 report. Numbers are in the pull request descriptions. |
| **Depends on** | MJ: database-enforced RLS (`sensitive` switch), the home thread, Field Suggestion actions and groups, the notetaker. bizapps-tasks-github: issue and pull request state (read only). |

## 1. What exists today (checked in Phase 0, 2026-12-02)

- Meetings, meeting series, attendees, agenda items, meeting notes (`Body`, `Kind`, `Source`, `Status`, `ProposedTasks` JSON, nullable `ArtifactID`).
- `Process Meeting Transcript` (`packages/Actions/src/custom/MeetingTypedActions.ts`, `packages/Actions/src/meetings/MeetingTranscriptService.ts`): a transcript from pasted text, an attached file (`AttachedFileTranscriptSource`) or Zoom (`ZoomTranscriptSource`); notes drafted by the prompt `Tasks: Meeting Notes from Transcript`; decisions pulled from lines starting `DECISION:` and not stored; commitments proposed after a local text-similarity check against the open tasks the caller can see (up to 250).
- `Accept Meeting Commitments`, `Prepare Meeting Brief`, `Get Meeting Notes`, `Publish Meeting Note as MJ Doc`.
- `TranscriptSourceBase` with two implementations: attached file and Zoom.
- Private meetings limited to attendees by RLS (`Tasks: Visible Meetings`, `Tasks: Rows Of Visible Meetings`), bound on the `UI` role only.
- A `meetings-transcript` Chief of Staff wake when a meeting is completed or gets a transcript file. The "retry for 24 hours" is a sentence in `metadata/chief-of-staff-skills/templates/meetings.skill.md`, not code.

**Gaps to close in this plan:**

1. Developer and Integration hold unfiltered grants on meetings and notes, which exempts them from the meeting RLS (master plan D5 removes this).
2. A 1:1 created through generated CRUD keeps `Visibility = 'Standard'`; the Private default is applied only in `MeetingService.create`.
3. Processing and accepting are limited to the organizer and meetings administrators (D8 opens processing to any attendee for their own notes).
4. Some permission checks in the transcript and commitment actions run after work they should guard; move every check to the start of the action, before any external call or write.
5. The Zoom source uses one org-wide Server-to-Server credential; transcript sources use the person's own connected credentials.
6. The published MJ Doc is owned by the publisher with no permission delegate, so it does not follow the meeting's audience.
7. The whole transcript and the attendees' emails go to an unpinned model with no redaction.
8. Nothing signals that a meeting has ended.
9. Meeting notes are not indexed for search.

## 2. Phase T1: security and foundations

- Remove the unfiltered Developer and Integration grants on meetings, attendees, agenda items, notes, links and series (D5). Support access goes through the logged support role from the master plan.
- Apply the Private default for 1:1 meeting types in `MeetingEntityServer`, so every door gets it.
- Move every permission check in `Process Meeting Transcript` and `Accept Meeting Commitments` to the start, before transcript fetches and task links; check that the caller can read any existing task it links; check every save's result.
- Transcript files: a transcript file attached to a meeting is readable only by users who can read the meeting.
- Turn on database-enforced RLS (master plan section 4, `sensitive`) for meetings, attendees, agenda items, notes, links and transcripts. The meeting filters already carry PostgreSQL variants; the classifier decides native or view layer for each.
- An `IArtifactPermissionDelegate` for meetings: an MJ Doc made from a meeting's notes delegates to the meeting (`DelegateEntityID`, `DelegateRecordID`), so whoever can see the meeting can see the notes, and nobody else. `Publish Meeting Note as MJ Doc` sets the delegate.
- Least data to the model: attendee emails replaced by stable placeholders; the prompt pinned to a model chosen by configuration (a cheaper one in tests).

**Acceptance.** A user with `UI` and `Developer` who is not an attendee cannot read a Private meeting or its notes; a 1:1 created through GraphQL is Private; a non-organizer's call fails before any fetch or write; a notes MJ Doc is visible to attendees and not to others; every test passes on SQL Server and PostgreSQL.

## 3. Phase T2: transcripts and the notes library

- **Normalized MJ Core Transcript & Notetaker substrate (replaces duplicated transcript storage):**
  - `bizapps-tasks` adopts MJ Core's horizontal `MJ: Transcripts`, `MJ: Transcription Runs`, `MJ: Transcript Segments`, and `MJ: Notetaker Sessions` substrate (master plan section 8) rather than storing transcript text/JSON blobs in `__mj_BizAppsTasks`.
  - `MeetingTranscript` is a slim join/ownership table with **real upward SQL foreign keys**: `MeetingID` (FK → `Meeting`), `TranscriptID NOT NULL` (FK → `__mj.Transcript`), `NotetakerSessionID NULL` (FK → `__mj.NotetakerSession`), `SourceCode`, `OwnerUserID` (FK → `__mj.User`), and `Scope` (`Private` | `Shared`, with `CHECK (Scope <> 'Private' OR OwnerUserID IS NOT NULL)`). Multiple attendees can each hold private transcripts/notetaker sessions for the same meeting (D8), so no single `NotetakerSessionID` column is placed on `Meeting`.
  - `MeetingDecision` carries an optional `TranscriptSegmentID` FK → `__mj.TranscriptSegment` alongside `PassageRef`.
  - **Legacy column removed:** the previously shipped `Meeting.TranscriptFileID` column (`v1.14.x`) is dropped in a new forward migration, and all Phase T2/T3 code uses `__mj.Transcript` / `MeetingTranscript` (tagging `@izygmunt-BC` on the PR for visibility).
- **Meeting ended.** A scheduled check at each meeting's calendar end time (the calendar sync already knows it) marks the meeting ended and fires the wake; a code-level retry with a capped number of attempts runs until a transcript appears or the window closes. The skill text stops promising a retry the code does not do.
- **Transcript sources & `BaseNotetaker` plugin:** Each `TranscriptSourceBase` plug-in (Microsoft Teams through Graph `onlineMeetings/{id}/transcripts`, Zoom moved to per-user OAuth, Google Meet, attached files, and `MJNotetakerTranscriptSource`) writes/resolves normalized `__mj.Transcript` + `__mj.TranscriptSegment` rows linked via `MeetingTranscript`. In Wave 7, `TaskMeetingNotetaker extends BaseNotetaker` adds live agenda alignment, `MeetingNote`/`MeetingDecision` generation, and commitment extraction directly on top of MJ Core's notetaker lifecycle.
- **Transcript sources move to MJ Core (sponsor direction, 2026-12-04).** `TranscriptSourceBase`, `ZoomTranscriptSource` and `AttachedFileTranscriptSource` leave this repo for MJ Core's `BaseTranscriptSource` framework (master plan section 8: the shared `MJ: Meeting Providers` registry, base class, provider subclasses for Zoom, Teams, Google Meet and attached files, one `Get Meeting Transcript` action). This repo keeps: deciding when to fetch (meeting ended, an attendee asked), the `MeetingTranscript` join row, and everything built from a transcript. The existing actions here become thin callers of the core class, and their public names and parameters do not change. The moved classes and functions (`TranscriptSourceBase`, `ResolveTranscriptSource`, `ZoomTranscriptSource`, `AttachedFileTranscriptSource` and the Zoom helpers) are deleted from this repo, with nothing left behind. The next bizapps-tasks release is 6.x to match MJ, with per-app semver after that. Where the bullets below name a source or a notification, the provider work is done in MJ Core and this repo consumes it.
- **No backward compatibility in this repo for now (sponsor ruling, 2026-12-04).** The app has no users yet. Replaced columns and tables are dropped in new forward migrations, and moved code is deleted, with no deprecated shims and no 6.x retention. Shipped migrations are still never edited. This supersedes every "kept through 6.x" and "deprecated and throws" statement in this plan.
- **Organization-wide credentials (sponsor ruling, 2026-12-04).** Each meeting provider can be connected once by an administrator for the whole organization, as well as per user; MJ Core's base class checks that the person asking was host or attendee (master plan section 8). `TasksSettings` holds no provider credentials of its own.
- **Video providers move to MJ Core too, as the master plan's wave 8 (sponsor direction, 2026-12-04).** `VideoProviderBase` and `ZoomVideoProvider` become `BaseMeetingProvider` and `ZoomMeetingProvider` in core, resolved from the same `MJ: Meeting Providers` row the transcript sources use. Here: `Meeting.VideoProviderID` is replaced by `MeetingProviderID` to the core table; the `VideoProvider` table, `VideoProviderBase`, `resolveVideoProviderDriver` and `ZoomVideoProvider` are removed in a forward migration and the same PR; `MeetingEntityServer` calls the core class in the same three places, still after the commit. Calendar events, and the Teams or Google Meet link made with them, stay on `MeetingCalendarSyncService` and MJ's `CalendarEventLinks` unchanged. This runs after phases T1 to T3 and does not block them. Until wave 8, `ZoomVideoProvider` stays here and works as today.
- **Platform transcripts cover the meetings device capture cannot (sponsor direction, 2026-12-04).** The Teams, Zoom and Google Meet sources fetch the platform's own transcript after the meeting, with no bot and no audio handling on our side. They are the answer for a meeting room that joined through Zoom or Teams and for a meeting the person did not attend.
  - **"Transcript ready" notifications, not only the end-time check.** Zoom's `recording.transcript_completed` webhook and Microsoft Graph change notifications on meeting transcripts arrive through the MJ Comms ingress route (master plan section 6.3), with the same signature or client-state verification and subscription renewal as other inbound channels. The scheduled end-time check and capped retry stay as the fallback.
  - **Prerequisites, stated to the administrator.** The platform only has a transcript when cloud recording with transcript (Zoom) or transcription (Teams, Meet) was on for that meeting. Setup documentation says how to make that the tenant default. When a meeting ends and no transcript appears within the retry window, the person is told why, once, in their home thread.
  - **Whose transcript.** Only meetings hosted in the organization's own tenant are reachable. A meeting hosted by an outside party is not, and the source reports that instead of retrying.
  - **One meeting, several transcripts.** When a platform transcript and a device capture both exist for the same meeting, the platform transcript is preferred for speaker names; both stay as separate `Transcript` rows under their own owners and visibility, and notes cite the one they were built from.
  - **Out of scope for this epic:** joining a meeting as a bot only to capture a transcript. MJ's realtime bridges exist for agents that take part in meetings; using them for silent capture is a later decision.
- **Any attendee may process** a meeting for their own private notes (D8); the organizer publishes shared notes.
- **Notes as MJ Docs.** Each processed meeting produces a private MJ Doc (summary, decisions, action items, attendees, transcript link), delegated to the meeting. Decisions become rows, not only text.
- **Library.** A "Meeting Notes" view per person, grouped by date, series and people.
- **Search.** An Entity Document for meeting notes and transcripts, so scoped search finds them through the meeting's RLS. The Chief of Staff can answer "what did we decide about X with Y last month?"
- **Long transcripts** are chunked, not rejected at 100,000 characters.

**Acceptance.** A Teams meeting and a Zoom meeting both end up as normalized `__mj.Transcript`/`TranscriptSegment` rows and private notes in the library without the user asking; scoped search finds them for an attendee and returns nothing for a non-attendee.

## 4. Phase T3: self-maintaining tasks

Built on the MJ Field Suggestion actions and groups (master plan section 7).

- **Extraction.** Extend `MeetingTranscriptService`, plus a matching extractor for email and chat, to propose completions of existing tasks, due-date changes, reassignments and status changes, each matched to an existing task with a confidence score and a reference to the supporting passage. New tasks keep using commitment proposals and `Accept Meeting Commitments`.
- **Sources.** Meetings; inbound email and SMS to the Chief of Staff through MJ Comms (master plan section 6.3); the person's connected mailbox when that setting is on; MJ conversations.
- **Apply directly or suggest.** A change the policy allows and the evidence supports is applied directly, recording source and passage, with undo. Uncertain changes, missing or mixed evidence, and changes to someone else's task become Field Suggestions. Defaults: ask for everything until the person turns auto-apply on (D9).
- **Other people's tasks** become suggestions on that task, for its owner; their Chief of Staff can include them in its summary.
- **Evidence check before closing.** Before marking a task done the Chief of Staff looks for evidence, reading only what the requesting user can see: the user's work in MJ, related tasks and subtasks, and linked systems of record. For GitHub it reads the issue or pull request subtype from bizapps-tasks-github and checks `LastSyncedAt`, refreshing through `TasksGitHub.SyncRepositoryTasks` when stale, because freshness depends on webhooks. When the evidence contradicts the claim it says so instead of closing; when evidence is missing or mixed, it suggests.
- **Summaries** to the home thread after each meeting or email batch, with accept-all, review and undo; a daily digest for what is pending.
- **Undo and audit**: every applied change records its source and passage and can be undone.

**Acceptance.** After a recorded meeting where Amith says he finished X and asks to move Y to Friday, X is marked done and Y's due date changes (auto-apply on), or both appear as suggestions he accepts in one click (auto-apply off); a teammate's task touched in the same meeting shows a suggestion for that teammate only; a claim that a task is done whose linked pull request is still open is not closed, and Amith gets a message naming the open pull request.

## 5. Tests

Frozen with the master plan's tests and run on every later slice, on SQL Server and PostgreSQL:

1. A non-attendee, including one who holds Developer or Integration, cannot read a Private meeting, its notes, attendees, agenda items, transcript file or notes MJ Doc, through any read path in master plan section 9.
2. A non-organizer cannot cause a transcript fetch or write a task link by calling the actions with someone else's meeting or task.
3. A suggestion never shows a meeting passage to someone who cannot read the meeting.
4. Applied changes can be undone, and the undo restores the previous value.

## 6. Change log

- 2026-12-02: written from the ruled master plan and the Phase 0 findings.
- 2026-12-03: updated Phase T2 schema & runtime plan to adopt MJ Core's horizontal `Transcript`/`TranscriptionRun`/`TranscriptSegment` & `NotetakerSession` substrate (master plan section 8); `MeetingTranscript` slimmed to a normalized join/ownership table with real upward FKs to `__mj.Transcript` and `__mj.NotetakerSession`, `Meeting.TranscriptFileID` marked deprecated via `metadata/entities/` JSON for the 6.x lifecycle (kept physically intact until major bump; `@izygmunt-BC` tagged on PR), and `TaskMeetingNotetaker extends BaseNotetaker` added.
- 2026-12-04: Phase T2 extended per sponsor direction: platform transcript sources (Teams, Zoom, Meet) named as the cover for room and not-attended meetings, with transcript-ready notifications through the MJ Comms ingress route, stated prerequisites, the own-tenant limit, the rule when several transcripts exist, and bot-join capture recorded as out of scope.
- 2026-12-04: transcript sources (base class and the Zoom, Teams, Google Meet and attached-file providers) move to MJ Core per sponsor direction; this repo keeps when-to-fetch, the meeting join and what is built from transcripts.
- 2026-12-04: sponsor ruling: the transcript-source exports left behind are deprecated and throw; next release is 6.x to match MJ, per-app semver afterwards.
- 2026-12-04: video providers (create, change and cancel a platform meeting) move to MJ Core as the master plan's wave 8, on one shared `MJ: Meeting Providers` registry; calendar sync is unchanged.
- 2026-12-04: sponsor rulings: no backward compatibility kept here (no users yet), so `Meeting.TranscriptFileID`, `VideoProvider*` and the moved transcript-source code are removed outright; meeting providers support an organization-wide credential.
- 2026-12-04: the master plan gains section 8A (following a person across work surfaces) and wave 11, where bizapps-collaboration joins. For this repo: Collaboration's meetings-in-spaces code reads `Meeting`, `MeetingNote` and `MeetingLink` here, so dropping `Meeting.TranscriptFileID` and any change to `MeetingNote` ships in a release coordinated with Collaboration.
