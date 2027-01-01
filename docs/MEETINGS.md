# Canonical Meeting Spine, IS-A Subtypes, Record Digest & Bridges

**BizApps Tasks & Meetings** (`__mj_BizAppsTasks`) is the canonical business meeting spine across the MemberJunction BizApps suite. Vertical apps (`bizapps-committees`, `bizapps-planning`, `bizapps-credentialing`, `bizapps-ats`, `bizapps-forms`, `bizapps-collaboration`) extend or reference `MJ_BizApps_Tasks: Meetings` rather than duplicating agenda, attendee, note, decision, and follow-up tables.

## 1. Canonical Correlation Columns on `Meeting`

`[__mj_BizAppsTasks].[Meeting]` carries three additive nullable correlation columns (with filtered indexes across SQL Server and PostgreSQL, including a unique filtered index `UX_Meeting_SchedulingBookingID`):

| Column | Type (SQL Server / PG) | Purpose |
|---|---|---|
| `CoreMeetingID` | `UNIQUEIDENTIFIER NULL` / `UUID NULL` | Correlates a canonical business meeting to an MJ Core `MJ: Meetings` (MJ Meet) session record (system-maintained; direct non-sync mutations are rejected by `MeetingEntityServer`). |
| `SchedulingBookingID` | `UNIQUEIDENTIFIER NULL` / `UUID NULL` | 1:1 unique filtered correlation to the MJ Scheduling (`/book`) booking that originated it (system-maintained; direct non-sync mutations are rejected by `MeetingEntityServer`). |
| `ICalUID` | `NVARCHAR(255) NULL` / `VARCHAR(255) NULL` | Surrogate-safe lowercase RFC 5545 iCalendar UID (or deterministic `<head>~sha256:<hex>` form when >255 UTF-16 code units) matching `bizapps-common`'s `Activity.ICalUID` for cross-mailbox and CRM timeline correlation. |

`NormalizeMeetingICalUID` (exported from `@mj-biz-apps/tasks-entities-server`) is shared across `MeetingEntityServer`, calendar sync handlers, and bridges so every ingestion path produces identical normalized UIDs.

## 2. Declarative IS-A Subtypes via `MeetingType.ExtensionEntity`

`[__mj_BizAppsTasks].[MeetingType]` carries `ExtensionEntity NVARCHAR(255) NULL` (`VARCHAR(255) NULL` on PostgreSQL), paired with the declarative `SubtypeSelector` on `MJ_BizApps_Tasks: Meetings`:

```json
{
  "Path": "TypeID.ExtensionEntity",
  "AutoEnsureOnSave": true,
  "OnSubtypeChange": "Replace",
  "FoldIntoForm": true
}
```

This matches `TaskType.ExtensionEntity` on `MJ_BizApps_Tasks: Tasks`: vertical apps register a `MeetingType` naming their subtype entity (for example `MJ_BizApps_Committees: Meeting Governance` or `MJ_BizApps_Planning: Huddle Sessions`), and MJ ensures the disjoint IS-A child row and folds subtype fields into the Meeting form.

## 3. First-Class Record Digest Contributor (`tasks.party.meetings`)

`TasksPartyMeetingsDigestProvider` (`ProviderKey = 'tasks.party.meetings'`) registers into both:

- `common.person.professional` (`MJ_BizApps_Common: People`)
- `common.organization.profile` (`MJ_BizApps_Common: Organizations`)

Security and budgeting guarantees:

- **Database-enforced `ReaderRoleID` audience isolation ∩ `BuildUser` RLS**: every query runs under `BuildUser` (enforcing MJ's native `BuildUser` RLS, API-key, and tenant filters) conjoined at the SQL `WHERE` boundary with a dialect-aware `ReaderRoleID` audience predicate (`RecordAccessGrant` for `Public`/`Everyone`/`Role = ReaderRoleID`, `Containment` closure inheritance, and `Catalog` `EntityPermission` for `ReaderRoleID` — never admitting grants held exclusively by `BuildUser`'s personal user ID or additional non-audience roles!), alongside `BuildUser ∩ audienceUser` entity-permission and FLS projection.
- **Unconditional Private exclusion**: `excludePrivateVisibility: false` is rejected at configuration validation time; only `Visibility = 'Standard'` meetings and non-Private follow-up tasks are admitted.
- **Shared notes & confirmed decisions only**: `Meeting Notes` require `Scope = 'Shared'`, and `Meeting Decisions` require `Scope = 'Shared'` AND `Status = 'Confirmed'` (excluding `Private`, `Proposed`, `Superseded`, and `Revoked`).
- **Balanced enrichment budgets**: remaining examined-record capacity is partitioned fairly across enabled notes, decisions, and two-step follow-up task lookups so notes cannot starve decisions or action items.

## 4. Pluggable Bridges

The booking and follow-up bridges are exported from `@mj-biz-apps/tasks-server` and wired during startup in `LoadBizAppsTasksServer()`; timeline projection is exported as an explicit helper accepting a caller-supplied `Projector` delegate:

1. **`BizAppsTasksBookingCreatedBridge`** — Correlates `/book` scheduling events (`OnBookingCreated`, `OnBookingRescheduled`, `OnBookingCancelled`) onto `MJ_BizApps_Tasks: Meetings` by `SchedulingBookingID` or timestamped `ICalUID` (±60s, requiring positively verified organizer equality on `ICalUID` fallback), rejecting conflicting booking ownership, serializing concurrent create/reschedule/cancel deliveries across booking and UID locks with unique-constraint race recovery, applying authoritative booking-managed field updates on reschedule, reconciling `Visibility` (including `Standard -> Private`) and pruning stale booking-managed attendees and links without touching manually maintained entries, and supporting deferred startup registration via `RegisterBizAppsTasksBookingCreatedBridge` / `DrainPendingBookingHooks`.
2. **`BizAppsTasksMeetingFollowUpWriter`** — Materializes post-meeting / AI Memory action items as idempotent `MJ_BizApps_Tasks: Tasks` with mandatory `Task.TypeID` (`ACTION_ITEM` / `FOLLOW_UP`, reading cached `TasksEngineBase` taxonomies when loaded), durable `SourceItemKey` / hash provenance in `Task Links`, cross-instance + database transactional advisory locking (`sp_getapplock` / `pg_advisory_xact_lock`) inside `BeginEntityTransaction()` with in-transaction visibility revalidation and provenance re-checks, paginated duplicate detection with fail-closed unreadability checks, fail-closed Private visibility inheritance (rejecting widening overrides and never hijacking unrelated linked tasks), `Task Roles` lookup via `Name = 'Primary'`, and deferred startup registration via `RegisterBizAppsTasksMeetingFollowUpWriter` / `DrainPendingFollowUpWriters`.
3. **`ProjectTasksMeetingToActivityTimeline` / `BuildMeetingTimelineProjectionPayload`** — Builds a consumer-blind payload (skipping `Visibility = 'Private'` by default unless `AllowPrivateProjection: true` is explicitly passed, summarizing only shared notes and confirmed decisions, and propagating child read failures) and delegates to an explicitly supplied `Projector` delegate (such as `ProjectMeetingToActivityTimeline` from `@mj-biz-apps/common-activity-sync`).
