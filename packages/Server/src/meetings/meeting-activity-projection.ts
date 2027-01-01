/**
 * @fileoverview Meeting → `bizapps-common.Activity` CRM timeline projection helper for
 * `MJ_BizApps_Tasks: Meetings`.
 *
 * Projects a canonical BizApps Tasks meeting (with its attendees, linked organizations/records,
 * shared notes summary, confirmed decisions, and lowercase `ICalUID`) onto
 * `MJ_BizApps_Common: Activities` (`ActivityType = 'Meeting'`) by delegating to an explicitly
 * supplied `Projector` delegate (such as `ProjectMeetingToActivityTimeline(...)` from
 * `@mj-biz-apps/common-activity-sync`) so customer-facing meetings appear cleanly on CRM timelines
 * with zero duplicate cards across synced mailboxes.
 *
 * Privacy guard:
 * - Private meetings (`Visibility = 'Private'`) are NEVER projected as `'Internal'` Activities
 *   (and are skipped unless `AllowPrivateProjection: true` is explicitly passed, in which case
 *   `Visibility: 'Private'` is strictly enforced).
 * - Only `Scope = 'Shared'` `MeetingNotes` and `MeetingDecisions` are ever summarized into the
 *   CRM Activity timeline — private attendee drafts are strictly excluded.
 *
 * @module @mj-biz-apps/tasks-server
 */
import {
    RunView,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import {
    EscapeSQLString,
    IsValidUUID,
    NormalizeUUID,
} from '@memberjunction/global';
import {
    MEETING_ATTENDEE_ENTITY,
    MEETING_DECISION_ENTITY,
    MEETING_ENTITY,
    MEETING_LINK_ENTITY,
    MEETING_NOTE_ENTITY,
    TasksLimitsResolver,
} from '@mj-biz-apps/tasks-core';
import { NormalizeMeetingICalUID } from '@mj-biz-apps/tasks-entities-server';

export const BIZAPPS_TASKS_ACTIVITY_SOURCE_SYSTEM = 'BizAppsTasks';

export interface MeetingTimelineParticipantPayload {
    PersonID?: string | null;
    OrganizationID?: string | null;
    Email?: string | null;
    Role?: 'Organizer' | 'Attendee' | 'Participant';
}

export interface MeetingTimelineAdditionalLinkPayload {
    Role: 'Regarding';
    EntityName: string;
    RecordID: string;
}

/**
 * Structural input matching `@mj-biz-apps/common-activity-sync`'s `ProjectMeetingToActivityInput`.
 */
export interface TasksMeetingTimelineProjectionPayload {
    Title: string;
    StartedAt: Date;
    EndedAt?: Date | null;
    Description?: string | null;
    Location?: string | null;
    Status?: 'Scheduled' | 'Completed' | 'Cancelled' | 'Logged';
    Direction?: 'Internal' | 'Inbound' | 'Outbound';
    Visibility: 'Internal' | 'Private';
    SourceSystem: string;
    SourceRecordID: string;
    SourceEntityName: string;
    ICalUID: string | null;
    ExternalThreadID: string | null;
    Participants: MeetingTimelineParticipantPayload[];
    AdditionalLinks: MeetingTimelineAdditionalLinkPayload[];
    Details: Record<string, unknown>;
    EnrichExisting: boolean;
}

export interface MeetingActivityProjectionOutcome {
    Success: boolean;
    ActivityID: string | null;
    Action: 'Created' | 'Merged' | 'AlreadyPresent' | 'SkippedPrivate' | 'Failed';
    MatchedBy: 'ICalUID' | 'ExternalID' | 'SourceLink' | null;
    LinksAdded: number;
    Issues: string[];
}

export type ExternalMeetingTimelineProjector = (
    input: TasksMeetingTimelineProjectionPayload,
    provider: IMetadataProvider,
    contextUser: UserInfo,
) => Promise<{
    Success: boolean;
    ActivityID: string | null;
    Action: 'Created' | 'Merged' | 'AlreadyPresent' | 'Failed';
    MatchedBy: 'ICalUID' | 'ExternalID' | 'SourceLink' | null;
    LinksAdded: number;
    Issues: string[];
}>;

export interface ProjectTasksMeetingToActivityOptions {
    /** Canonical `MJ_BizApps_Tasks: Meetings` UUID to project. */
    MeetingID: string;
    /** When false (default), refuses to project `Visibility = 'Private'` meetings onto CRM timelines. */
    AllowPrivateProjection?: boolean;
    /** Activity direction (default `'Internal'`). */
    Direction?: 'Internal' | 'Inbound' | 'Outbound';
    /** Whether to enrich an existing calendar-synced Activity matched by `ICalUID` (default `true`). */
    EnrichExisting?: boolean;
    /** Optional `ProjectMeetingToActivityTimeline` delegate from `@mj-biz-apps/common-activity-sync`. */
    Projector?: ExternalMeetingTimelineProjector;
}

interface MeetingRow {
    ID: string;
    Name: string;
    Description: string | null;
    Status: string;
    StartsAt: Date | string;
    EndsAt: Date | string | null;
    Location: string | null;
    VideoJoinURL: string | null;
    Visibility: string;
    SeriesID: string | null;
    CoreMeetingID: string | null;
    SchedulingBookingID: string | null;
    ICalUID: string | null;
}

interface AttendeeRow {
    PersonID: string | null;
    Email: string | null;
    Role: string;
}

interface MeetingLinkRow {
    EntityID: string;
    Entity: string | null;
    RecordID: string;
    RecordUUID?: string | null;
}

/**
 * Extracts a canonical UUID from a MeetingLink row's `RecordUUID` projection or `RecordID`
 * (supporting both raw UUID strings and MJ canonical composite keys like `ID|<uuid>`).
 */
function extractLinkRecordUUID(recordUUID: string | null | undefined, recordID: string | null | undefined): string | null {
    if (recordUUID && IsValidUUID(recordUUID)) {
        return NormalizeUUID(recordUUID);
    }
    const raw = recordID?.trim();
    if (!raw) return null;
    if (IsValidUUID(raw)) {
        return NormalizeUUID(raw);
    }
    const compositeMatch = /^ID\|([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/i.exec(raw);
    if (compositeMatch && IsValidUUID(compositeMatch[1])) {
        return NormalizeUUID(compositeMatch[1]);
    }
    return null;
}

interface SharedNoteRow {
    Title: string | null;
    Body: string | null;
    Kind: string | null;
}

interface SharedDecisionRow {
    Title: string;
    Status: string;
}

function mapMeetingStatusToActivityStatus(
    status: string,
    endsAt: Date | null,
): 'Scheduled' | 'Completed' | 'Cancelled' {
    const lower = status.trim().toLowerCase();
    if (lower === 'cancelled') return 'Cancelled';
    if (lower === 'completed') return 'Completed';
    if (endsAt && endsAt.getTime() <= Date.now()) return 'Completed';
    return 'Scheduled';
}

function parseDate(val: Date | string | null | undefined): Date | null {
    if (!val) return null;
    const d = val instanceof Date ? val : new Date(val);
    return Number.isNaN(d.getTime()) ? null : d;
}

/**
 * Loads a canonical `MJ_BizApps_Tasks: Meetings` record plus its attendees, links, shared notes,
 * and shared confirmed decisions, then builds the consumer-blind `bizapps-common` projection payload.
 */
export async function BuildMeetingTimelineProjectionPayload(
    options: ProjectTasksMeetingToActivityOptions,
    provider: IMetadataProvider,
    contextUser: UserInfo,
): Promise<
    | { Status: 'Ready'; Payload: TasksMeetingTimelineProjectionPayload }
    | { Status: 'SkippedPrivate'; Reason: string }
    | { Status: 'Failed'; Issues: string[] }
> {
    if (!options.MeetingID || !IsValidUUID(options.MeetingID)) {
        return { Status: 'Failed', Issues: ['MeetingID must be a valid UUID.'] };
    }

    const rv = RunView.FromMetadataProvider(provider);
    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
    const safeId = EscapeSQLString(options.MeetingID);

    // Batched single round-trip read across Meeting + Attendees + Links + Shared Notes + Shared Decisions
    const [meetingRes, attRes, linkRes, noteRes, decRes] = await rv.RunViews(
        [
            {
                EntityName: MEETING_ENTITY,
                ExtraFilter: `ID = '${safeId}'`,
                Fields: [
                    'ID', 'Name', 'Description', 'Status', 'StartsAt', 'EndsAt', 'Location',
                    'VideoJoinURL', 'Visibility', 'SeriesID', 'CoreMeetingID', 'SchedulingBookingID', 'ICalUID',
                ],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
                CacheLocal: false,
            },
            {
                EntityName: MEETING_ATTENDEE_ENTITY,
                ExtraFilter: `MeetingID = '${safeId}'`,
                Fields: ['PersonID', 'Email', 'Role'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
                CacheLocal: false,
            },
            {
                EntityName: MEETING_LINK_ENTITY,
                ExtraFilter: `MeetingID = '${safeId}'`,
                Fields: ['EntityID', 'Entity', 'RecordID', 'RecordUUID'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
                CacheLocal: false,
            },
            {
                EntityName: MEETING_NOTE_ENTITY,
                ExtraFilter: `MeetingID = '${safeId}' AND Scope = 'Shared'`,
                Fields: ['Title', 'Body', 'Kind'],
                OrderBy: '__mj_UpdatedAt DESC, ID ASC',
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
                CacheLocal: false,
            },
            {
                EntityName: MEETING_DECISION_ENTITY,
                ExtraFilter: `MeetingID = '${safeId}' AND Scope = 'Shared' AND Status = 'Confirmed'`,
                Fields: ['Title', 'Status'],
                OrderBy: 'DecidedAt DESC, __mj_UpdatedAt DESC, ID ASC',
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
                CacheLocal: false,
            },
        ],
        contextUser,
    );

    if (!meetingRes?.Success) {
        return { Status: 'Failed', Issues: [`Failed loading Meeting ${options.MeetingID}: ${meetingRes?.ErrorMessage ?? 'unknown error'}`] };
    }
    const meeting = (meetingRes.Results as MeetingRow[] | undefined)?.[0];
    if (!meeting) {
        return { Status: 'Failed', Issues: [`Meeting ${options.MeetingID} was not found or is not readable.`] };
    }

    // H8: Fail closed on missing, null, or unrecognized Visibility (e.g. FLS-stripped Visibility)
    const normalizedVisibility = meeting.Visibility?.trim().toLowerCase() ?? '';
    const isStandardVisibility = normalizedVisibility === 'standard';
    if (!isStandardVisibility) {
        if (normalizedVisibility !== 'private' || options.AllowPrivateProjection !== true) {
            return {
                Status: 'SkippedPrivate',
                Reason:
                    normalizedVisibility === 'private'
                        ? `Meeting ${meeting.ID} has Visibility = 'Private' and AllowPrivateProjection is false.`
                        : `Meeting ${meeting.ID} does not have a positively established 'Standard' visibility and cannot be projected.`,
            };
        }
    }
    const isPrivate = !isStandardVisibility;

    // M5: Propagate child read failures instead of silently projecting partial data.
    const childReadErrors: string[] = [];
    if (!attRes?.Success) childReadErrors.push(`Failed loading Meeting Attendees: ${attRes?.ErrorMessage ?? 'unknown error'}`);
    if (!linkRes?.Success) childReadErrors.push(`Failed loading Meeting Links: ${linkRes?.ErrorMessage ?? 'unknown error'}`);
    if (!noteRes?.Success) childReadErrors.push(`Failed loading Meeting Notes: ${noteRes?.ErrorMessage ?? 'unknown error'}`);
    if (!decRes?.Success) childReadErrors.push(`Failed loading Meeting Decisions: ${decRes?.ErrorMessage ?? 'unknown error'}`);
    if (childReadErrors.length > 0) {
        return { Status: 'Failed', Issues: childReadErrors };
    }

    const startedAt = parseDate(meeting.StartsAt);
    if (!startedAt) {
        return { Status: 'Failed', Issues: [`Meeting ${meeting.ID} has an invalid StartsAt timestamp.`] };
    }
    const endedAt = parseDate(meeting.EndsAt);

    const attendees = (attRes.Results as AttendeeRow[] | undefined) ?? [];
    const participants: MeetingTimelineParticipantPayload[] = attendees
        .filter((a) => Boolean(a.PersonID || a.Email?.trim()))
        .map((a) => ({
            PersonID: a.PersonID && IsValidUUID(a.PersonID) ? a.PersonID : null,
            Email: a.Email?.trim().toLowerCase() || null,
            Role: a.Role === 'Organizer' ? 'Organizer' : 'Attendee',
        }));

    const links = (linkRes.Results as MeetingLinkRow[] | undefined) ?? [];
    const additionalLinks: MeetingTimelineAdditionalLinkPayload[] = [];
    for (const l of links) {
        const entityName = l.Entity?.trim() || provider.Entities?.find((e) => e.ID.toLowerCase() === l.EntityID?.toLowerCase())?.Name || null;
        const resolvedUuid = extractLinkRecordUUID(l.RecordUUID, l.RecordID);
        if (entityName && resolvedUuid) {
            additionalLinks.push({
                Role: 'Regarding',
                EntityName: entityName,
                RecordID: resolvedUuid,
            });
        }
    }

    const sharedNotes = (noteRes.Results as SharedNoteRow[] | undefined) ?? [];
    // M1: Enforce Confirmed-only decisions in memory as well as SQL
    const sharedDecisions = ((decRes.Results as SharedDecisionRow[] | undefined) ?? []).filter(
        (d) => d.Status?.trim().toLowerCase() === 'confirmed',
    );

    const maxExcerpt = limits.Tuning.FailureNotesMaxChars;
    const summaryParts: string[] = [];
    if (meeting.Description?.trim()) {
        summaryParts.push(meeting.Description.trim());
    }
    if (sharedNotes.length > 0 && sharedNotes[0].Body?.trim()) {
        summaryParts.push(sharedNotes[0].Body.trim().slice(0, maxExcerpt));
    }
    if (sharedDecisions.length > 0) {
        summaryParts.push(`Decisions: ${sharedDecisions.map((d) => d.Title.trim()).filter(Boolean).join('; ')}`);
    }
    const description = summaryParts.length > 0 ? summaryParts.join('\n\n').slice(0, maxExcerpt) : null;

    const payload: TasksMeetingTimelineProjectionPayload = {
        Title: meeting.Name.trim(),
        StartedAt: startedAt,
        EndedAt: endedAt,
        Description: description,
        Location: meeting.Location?.trim() || meeting.VideoJoinURL?.trim() || null,
        Status: mapMeetingStatusToActivityStatus(meeting.Status, endedAt),
        Direction: options.Direction ?? 'Internal',
        Visibility: isPrivate ? 'Private' : 'Internal',
        SourceSystem: BIZAPPS_TASKS_ACTIVITY_SOURCE_SYSTEM,
        SourceRecordID: NormalizeUUID(meeting.ID),
        SourceEntityName: MEETING_ENTITY,
        ICalUID: NormalizeMeetingICalUID(meeting.ICalUID),
        ExternalThreadID: meeting.SeriesID ? NormalizeUUID(meeting.SeriesID) : null,
        Participants: participants,
        AdditionalLinks: additionalLinks,
        Details: {
            BizAppsTasksMeetingID: NormalizeUUID(meeting.ID),
            CoreMeetingID: meeting.CoreMeetingID ? NormalizeUUID(meeting.CoreMeetingID) : null,
            SchedulingBookingID: meeting.SchedulingBookingID ? NormalizeUUID(meeting.SchedulingBookingID) : null,
            SharedNoteCount: sharedNotes.length,
            SharedDecisionCount: sharedDecisions.length,
            DecisionTitles: sharedDecisions.map((d) => d.Title.trim()).filter(Boolean),
        },
        EnrichExisting: options.EnrichExisting !== false,
    };

    return { Status: 'Ready', Payload: payload };
}

/**
 * Projects a canonical `MJ_BizApps_Tasks: Meetings` record onto `MJ_BizApps_Common: Activities`
 * with `ICalUID` deduplication by delegating to `bizapps-common`'s `ProjectMeetingToActivityTimeline`.
 */
export async function ProjectTasksMeetingToActivityTimeline(
    options: ProjectTasksMeetingToActivityOptions,
    provider: IMetadataProvider,
    contextUser: UserInfo,
): Promise<MeetingActivityProjectionOutcome> {
    const built = await BuildMeetingTimelineProjectionPayload(options, provider, contextUser);
    if (built.Status === 'SkippedPrivate') {
        return {
            Success: true,
            ActivityID: null,
            Action: 'SkippedPrivate',
            MatchedBy: null,
            LinksAdded: 0,
            Issues: [built.Reason],
        };
    }
    if (built.Status === 'Failed') {
        return {
            Success: false,
            ActivityID: null,
            Action: 'Failed',
            MatchedBy: null,
            LinksAdded: 0,
            Issues: built.Issues,
        };
    }

    if (!options.Projector) {
        return {
            Success: false,
            ActivityID: null,
            Action: 'Failed',
            MatchedBy: null,
            LinksAdded: 0,
            Issues: [
                'No ExternalMeetingTimelineProjector was provided. Pass ProjectMeetingToActivityTimeline from @mj-biz-apps/common-activity-sync.',
            ],
        };
    }

    const res = await options.Projector(built.Payload, provider, contextUser);
    return {
        Success: res.Success,
        ActivityID: res.ActivityID,
        Action: res.Action,
        MatchedBy: res.MatchedBy,
        LinksAdded: res.LinksAdded,
        Issues: res.Issues,
    };
}
