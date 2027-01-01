/**
 * @fileoverview Pluggable scheduling booking bridge (`BizAppsTasksBookingCreatedBridge`)
 * correlating MJ Scheduling (`/book`) booking lifecycle events idempotently onto canonical
 * `MJ_BizApps_Tasks: Meetings` records by `SchedulingBookingID` or timestamped lowercase `ICalUID`,
 * reconciling privacy/visibility, organizer + invitee `Meeting Attendees`, and polymorphic
 * `Meeting Links` cleanly.
 *
 * Security & Concurrency Guarantees:
 * - Rejects conflicting `SchedulingBookingID` ownership or mismatched organizer on `ICalUID`
 *   fallback before ever setting `MaintainedByCalendarSync` (H3).
 * - Serializes concurrent booking deliveries per key in-process AND recovers from database
 *   unique-constraint races on `UX_Meeting_SchedulingBookingID` (H4).
 * - Reconciles `Visibility` changes (including `Standard -> Private`) BEFORE adding or updating
 *   attendees/links, and supports removing stale booking-managed relationships (H5).
 * - Uses canonical surrogate-safe `NormalizeMeetingICalUID` shared with `MeetingEntityServer` (M4).
 * - Surfaces attendee/link persistence failures loudly via `Success: false` (M5).
 * - Provides startup-order-independent registration with explicit `DrainPendingBookingHooks` (M6).
 *
 * @module @mj-biz-apps/tasks-server
 */
import {
    LogError,
    RunView,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import {
    EscapeSQLString,
    GetGlobalObjectStore,
    IsValidUUID,
    MJGlobal,
    NormalizeUUID,
    StampClassName,
    UUIDsEqual,
} from '@memberjunction/global';
import type {
    mjBizAppsTasksMeetingAttendeeEntity,
    mjBizAppsTasksMeetingEntity,
    mjBizAppsTasksMeetingLinkEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_LINK_ENTITY,
    MEETING_TYPE_ENTITY,
    PEOPLE_ENTITY,
    TasksLimitsResolver,
} from '@mj-biz-apps/tasks-core';
import { NormalizeMeetingICalUID } from '@mj-biz-apps/tasks-entities-server';

// ProtocolLimit: 60s occurrence correlation tolerance matching RFC 5545 calendar sync window across providers.
const ICAL_OCCURRENCE_WINDOW_MS = 60_000;
const BOOKING_MANAGED_TAG_PREFIX = '[mj:booking=';

export const BOOKING_HOOK_REGISTRY_GLOBAL_KEY = '___SINGLETON__SchedulingBookingHookRegistry';
export const PENDING_BOOKING_HOOKS_GLOBAL_KEY = '___MJ_SCHEDULING_BOOKING_PENDING_HOOKS__';
const BOOKING_LOCKS_GLOBAL_KEY = '___MJ_SCHEDULING_BOOKING_LOCKS__';

const fallbackBookingKeyLocks = new Map<string, Promise<void>>();

function getBookingLockMap(): Map<string, Promise<void>> {
    const store = GetGlobalObjectStore();
    if (!store) return fallbackBookingKeyLocks;
    const existing = store[BOOKING_LOCKS_GLOBAL_KEY];
    if (existing instanceof Map) {
        return existing as Map<string, Promise<void>>;
    }
    const created = new Map<string, Promise<void>>();
    store[BOOKING_LOCKS_GLOBAL_KEY] = created;
    return created;
}

/**
 * H4: Acquires all booking-identity and ICalUID locks in deterministic sorted order across the
 * process-wide global store so concurrent create/reschedule/cancel deliveries (even across minute
 * boundaries or distinct module imports) NEVER overlap or deadlock.
 */
async function withOrderedBookingLocks<T>(keys: readonly string[], fn: () => Promise<T>): Promise<T> {
    const uniqueSorted = [...new Set(keys.filter((k) => k.length > 0))].sort();
    if (uniqueSorted.length === 0) return fn();
    const lockMap = getBookingLockMap();
    const acquisitions: Array<{ key: string; chained: Promise<void>; release: () => void }> = [];

    for (const key of uniqueSorted) {
        const prev = lockMap.get(key) ?? Promise.resolve();
        let release!: () => void;
        const next = new Promise<void>((resolve) => {
            release = resolve;
        });
        const chained = prev.then(() => next);
        lockMap.set(key, chained);
        acquisitions.push({ key, chained, release });
        await prev;
    }

    try {
        return await fn();
    } finally {
        for (let i = acquisitions.length - 1; i >= 0; i--) {
            const acq = acquisitions[i];
            acq.release();
            if (lockMap.get(acq.key) === acq.chained) {
                lockMap.delete(acq.key);
            }
        }
    }
}

function isUniqueConstraintFailure(message: string): boolean {
    const lower = message.toLowerCase();
    return (
        lower.includes('ux_meeting_schedulingbookingid') ||
        lower.includes('duplicate key') ||
        lower.includes('unique constraint') ||
        lower.includes('23505') ||
        lower.includes('2601') ||
        lower.includes('2627')
    );
}

function bookingManagedMarker(bookingID: string): string {
    return `${BOOKING_MANAGED_TAG_PREFIX}${NormalizeUUID(bookingID)}]`;
}

function canReadEntity(provider: IMetadataProvider, entityName: string, contextUser: UserInfo): boolean {
    const entity = provider.EntityByName(entityName);
    if (!entity) return false;
    return entity.GetUserPermisions(contextUser).CanRead;
}

export type MeetingLocationTypeValue = mjBizAppsTasksMeetingEntity['LocationType'];
export type MeetingVisibilityValue = mjBizAppsTasksMeetingEntity['Visibility'];
export type MeetingAttendeeRoleValue = Exclude<mjBizAppsTasksMeetingAttendeeEntity['Role'], 'Organizer'>;

export interface SchedulingBookingInviteeLike {
    Email?: string | null;
    DisplayName?: string | null;
    PersonID?: string | null;
    OrganizationID?: string | null;
    Role?: MeetingAttendeeRoleValue;
}

export interface SchedulingBookingLinkLike {
    EntityName: string;
    RecordID: string;
    Description?: string | null;
}

export interface SchedulingBookingEventPayload {
    /** Canonical `MJ: Scheduling Bookings` record UUID. */
    BookingID: string;
    /** Optional correlated `MJ: Meetings` (MJ Meet) session UUID. */
    CoreMeetingID?: string | null;
    /** Optional RFC 5545 iCalendar UID generated by calendar provisioning. */
    ICalUID?: string | null;
    /** Booking title (stored in `Meeting.Name`). */
    Title: string;
    /** Optional notes / agenda description from the booking form. */
    Description?: string | null;
    /** Booking start timestamp. */
    StartsAt: Date;
    /** Booking end timestamp (must be strictly after `StartsAt`). */
    EndsAt: Date;
    /** IANA time zone (defaults to `'UTC'`). */
    TimeZone?: string | null;
    /** Optional location type (defaults to `'Virtual'`). */
    LocationType?: MeetingLocationTypeValue;
    /** Optional physical room / address. */
    Location?: string | null;
    /** Optional conference join URL (e.g. MJ Meet / Teams / Zoom). */
    VideoJoinURL?: string | null;
    /** Optional meeting type code (e.g. `'Client'`, `'General'`). */
    MeetingTypeCode?: string | null;
    /** Host Person UUID when already resolved. */
    HostPersonID?: string | null;
    /** Host MJ User UUID used to resolve `OrganizerPersonID` via `People.LinkedUserID` when `HostPersonID` is omitted. */
    HostUserID?: string | null;
    /** Host email fallback used to resolve `OrganizerPersonID` from `MJ_BizApps_Common: People`. */
    HostEmail?: string | null;
    /** Booking visibility (default `'Standard'`). Applied before invitee/link updates on existing meetings (H5). */
    Visibility?: MeetingVisibilityValue;
    /** Invitees / guests from the booking. */
    Invitees?: readonly SchedulingBookingInviteeLike[];
    /** When true on update, removes stale booking-managed links no longer present in the payload (H5). */
    ReconcileManagedRelationships?: boolean;
    /** Additional polymorphic links (e.g. CRM Person, Organization, Deal). */
    RelatedLinks?: readonly SchedulingBookingLinkLike[];
    /** Optional cancellation reason (used by `HandleBookingCancelled`). */
    CancellationReason?: string | null;
}

export interface SchedulingBookingCancellationPayload {
    BookingID: string;
    ICalUID?: string | null;
    StartsAt?: Date | null;
    HostPersonID?: string | null;
    HostUserID?: string | null;
    HostEmail?: string | null;
    CancellationReason?: string | null;
}

export interface SchedulingBookingReschedulePayload {
    BookingID: string;
    ICalUID?: string | null;
    ExternalEventID?: string | null;
    StartsAt: Date;
    EndsAt: Date;
    TimeZone?: string | null;
    HostPersonID?: string | null;
    HostUserID?: string | null;
    HostEmail?: string | null;
    Reason?: string | null;
}

/** Normalized attendee descriptor matching MJ Core `SchedulingBookingAttendee`. */
export interface CoreSchedulingBookingAttendeeLike {
    Email: string;
    Name?: string | null;
}

/** Post-booking creation payload matching MJ Core `SchedulingBookingCreatedEvent`. */
export interface CoreSchedulingBookingCreatedEventLike {
    BookingID: string;
    EventTypeID: string | null;
    ICalUID: string | null;
    ExternalEventID: string | null;
    CoreMeetingID: string | null;
    CalendarEventLinkID: string | null;
    OrganizerUserID: string;
    AssignedHostUserIDs: readonly string[];
    Title: string;
    StartsAt: Date;
    EndsAt: Date;
    TimeZone: string;
    LocationMode: string | null;
    Attendees: readonly CoreSchedulingBookingAttendeeLike[];
    JoinUrl: string | null;
    Origin: string;
    Revision: number;
}

/** Post-booking reschedule payload matching MJ Core `SchedulingBookingRescheduledEvent` (no `Title`). */
export interface CoreSchedulingBookingRescheduledEventLike {
    BookingID: string;
    ICalUID: string | null;
    ExternalEventID: string | null;
    CalendarEventLinkID: string | null;
    OrganizerUserID: string;
    StartsAt: Date;
    EndsAt: Date;
    TimeZone: string;
    Revision: number;
    Reason: string | null;
}

/** Post-booking cancellation payload matching MJ Core `SchedulingBookingCancelledEvent`. */
export interface CoreSchedulingBookingCancelledEventLike {
    BookingID: string;
    ICalUID: string | null;
    ExternalEventID: string | null;
    CalendarEventLinkID: string | null;
    OrganizerUserID: string;
    Revision: number;
    Reason: string | null;
}

export const CORE_BOOKING_HANDLER_BASE_CLASS_NAME = 'BaseSchedulingBookingCreatedHandler';
export const BIZAPPS_TASKS_BOOKING_HANDLER_KEY = 'BizAppsTasksBookingCreatedHandler';
export const BIZAPPS_TASKS_BOOKING_HANDLER_PRIORITY = 100;

export interface BookingBridgeOutcome {
    Success: boolean;
    Action: 'Created' | 'Updated' | 'Cancelled' | 'Failed';
    MatchedBy: 'SchedulingBookingID' | 'ICalUID' | null;
    MeetingID: string | null;
    AttendeesAdded: number;
    LinksAdded: number;
    Issues: string[];
}

/** Structural contract compatible with MJ Core's scheduling booking hook registry. */
export interface SchedulingBookingHookContract {
    readonly HookKey: string;
    OnBookingCreated(
        payload: SchedulingBookingEventPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome>;
    OnBookingRescheduled?(
        payload: SchedulingBookingEventPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome>;
    OnBookingCancelled?(
        payload: SchedulingBookingCancellationPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome>;
}

export interface BookingHookRegistryLike {
    Register(hook: SchedulingBookingHookContract): void;
}

interface ExistingMeetingLookupRow {
    ID: string;
    SchedulingBookingID?: string | null;
    OrganizerPersonID?: string | null;
    ICalUID?: string | null;
    StartsAt?: Date | string | null;
}

/**
 * Idempotently correlates `/book` scheduling bookings onto canonical `MJ_BizApps_Tasks: Meetings`.
 */
export class BizAppsTasksBookingCreatedBridge implements SchedulingBookingHookContract {
    public readonly HookKey = 'bizapps-tasks.booking-created-bridge';

    public async OnBookingCreated(
        payload: SchedulingBookingEventPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        return this.HandleBookingCreated(payload, provider, contextUser);
    }

    public async OnBookingRescheduled(
        payload: SchedulingBookingEventPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        return this.HandleBookingCreated(payload, provider, contextUser);
    }

    public async OnBookingCancelled(
        payload: SchedulingBookingCancellationPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        return this.HandleBookingCancelled(payload, provider, contextUser);
    }

    /**
     * Creates or updates the canonical `MJ_BizApps_Tasks: Meetings` row for a scheduling booking.
     * Deduplication order: `SchedulingBookingID` exact match -> timestamped `ICalUID` (±60s window,
     * rejecting conflicting booking ownership or mismatched organizer).
     */
    public async HandleBookingCreated(
        payload: SchedulingBookingEventPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        if (!payload.BookingID || !IsValidUUID(payload.BookingID)) {
            return this.failedOutcome(null, null, ['BookingID must be a valid UUID.']);
        }
        if (!payload.Title?.trim()) {
            return this.failedOutcome(null, null, ['Booking Title is required.']);
        }
        if (
            !(payload.StartsAt instanceof Date) ||
            Number.isNaN(payload.StartsAt.getTime()) ||
            !(payload.EndsAt instanceof Date) ||
            Number.isNaN(payload.EndsAt.getTime()) ||
            payload.EndsAt.getTime() <= payload.StartsAt.getTime()
        ) {
            return this.failedOutcome(null, null, ['StartsAt and EndsAt must be valid Dates with EndsAt strictly after StartsAt.']);
        }
        if (payload.CoreMeetingID && !IsValidUUID(payload.CoreMeetingID)) {
            return this.failedOutcome(null, null, ['CoreMeetingID must be a valid UUID when provided.']);
        }

        const normICalUID = NormalizeMeetingICalUID(payload.ICalUID);
        // H4: Always lock on booking identity AND non-time-bucketed ICalUID (when present)
        // so reschedules across minute boundaries and competing create/cancel deliveries serialize.
        const lockKeys = [`booking:${NormalizeUUID(payload.BookingID)}`];
        if (normICalUID) {
            lockKeys.push(`booking-ical:${normICalUID}`);
        }

        return withOrderedBookingLocks(lockKeys, () => this.executeBookingUpsert(payload, normICalUID, provider, contextUser));
    }

    private async executeBookingUpsert(
        payload: SchedulingBookingEventPayload,
        normICalUID: string | null,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        const issues: string[] = [];
        const expectedOrganizerID = await this.resolveOrganizerPersonID(payload, provider, contextUser);

        const existing = await this.findExistingMeeting(
            payload.BookingID,
            normICalUID,
            payload.StartsAt,
            expectedOrganizerID,
            provider,
            contextUser,
        );
        if (existing.Error) {
            return this.failedOutcome(null, null, [existing.Error]);
        }

        if (existing.MeetingID) {
            return this.updateExistingMeeting(
                existing.MeetingID,
                existing.MatchedBy,
                expectedOrganizerID,
                payload,
                normICalUID,
                provider,
                contextUser,
                issues,
            );
        }

        if (!expectedOrganizerID) {
            return this.failedOutcome(null, null, [
                'Unable to resolve OrganizerPersonID from HostPersonID, HostUserID (LinkedUserID), or HostEmail.',
            ]);
        }

        const meetingTypeID = payload.MeetingTypeCode?.trim()
            ? await this.resolveMeetingTypeID(payload.MeetingTypeCode.trim(), provider, contextUser)
            : null;

        const meeting = await provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
        meeting.NewRecord();
        (meeting as mjBizAppsTasksMeetingEntity & { MaintainedByCalendarSync?: boolean }).MaintainedByCalendarSync = true;
        meeting.Name = payload.Title.trim();
        meeting.Description = payload.Description?.trim() || null;
        meeting.Status = 'Scheduled';
        meeting.StartsAt = payload.StartsAt;
        meeting.EndsAt = payload.EndsAt;
        meeting.TimeZone = payload.TimeZone?.trim() || 'UTC';
        meeting.LocationType = payload.LocationType ?? 'Virtual';
        meeting.Location = payload.Location?.trim() || null;
        meeting.VideoJoinURL = payload.VideoJoinURL?.trim() || null;
        meeting.OrganizerPersonID = expectedOrganizerID;
        meeting.Visibility = payload.Visibility ?? 'Standard';
        meeting.CoreMeetingID = payload.CoreMeetingID ?? null;
        meeting.SchedulingBookingID = payload.BookingID;
        meeting.ICalUID = normICalUID;
        if (meetingTypeID) {
            meeting.TypeID = meetingTypeID;
        }

        // H-03: Wrap Meeting creation + attendee + link writes in a transaction when the provider
        // supports `BeginEntityTransaction()` so an attendee/link failure or truncated listing NEVER
        // leaves an orphaned Meeting or partial attendee rows behind!
        const beginTx = Reflect.get(provider, 'BeginEntityTransaction');
        const txScope =
            typeof beginTx === 'function'
                ? await (beginTx.call(provider) as Promise<{ Commit: () => Promise<void>; Rollback: () => Promise<void> }>)
                : null;
        try {
            if (!(await meeting.Save())) {
                const msg = meeting.LatestResult?.CompleteMessage ?? 'Failed to create canonical Meeting.';
                if (txScope) await txScope.Rollback();
                // H4: Recover cleanly from cross-worker unique-constraint race on UX_Meeting_SchedulingBookingID
                if (isUniqueConstraintFailure(msg)) {
                    const winner = await this.findExistingMeeting(
                        payload.BookingID,
                        normICalUID,
                        payload.StartsAt,
                        expectedOrganizerID,
                        provider,
                        contextUser,
                    );
                    if (winner.MeetingID) {
                        return this.updateExistingMeeting(
                            winner.MeetingID,
                            winner.MatchedBy,
                            expectedOrganizerID,
                            payload,
                            normICalUID,
                            provider,
                            contextUser,
                            issues,
                        );
                    }
                }
                LogError(`BizAppsTasksBookingCreatedBridge: ${msg}`);
                return this.failedOutcome(null, null, [msg]);
            }

            // L-02 + H-04: Batch initial page-0 Attendee + Link reads in a single RunViews call, ALWAYS
            // prefetching attendees whenever an organizer was resolved (including via HostUserID or HostEmail)!
            const prefetched = await this.loadAttendeesAndLinksForReconciliation(
                meeting.ID,
                payload,
                expectedOrganizerID,
                provider,
                contextUser,
                issues,
            );
            if (!prefetched.Success) {
                if (txScope) await txScope.Rollback();
                return {
                    Success: false,
                    Action: 'Failed',
                    MatchedBy: null,
                    MeetingID: txScope ? null : meeting.ID,
                    AttendeesAdded: 0,
                    LinksAdded: 0,
                    Issues: issues,
                };
            }

            // H-03 + H-04: Verify Organizer MeetingAttendee row actually persisted (MeetingEntityServer swallows
            // organizer-attendee persistence errors, so explicitly create/verify it inside the transaction, and
            // append the recovered row to prefetched.AttendeeRows so reconciliation never duplicates it!).
            if (expectedOrganizerID) {
                const hasOrganizerRow = prefetched.AttendeeRows.some(
                    (row) =>
                        row.Role?.trim().toLowerCase() === 'organizer' &&
                        Boolean(row.PersonID && UUIDsEqual(row.PersonID, expectedOrganizerID)),
                );
                if (!hasOrganizerRow) {
                    const orgAtt = await provider.GetEntityObject<mjBizAppsTasksMeetingAttendeeEntity>(
                        MEETING_ATTENDEE_ENTITY,
                        contextUser,
                    );
                    orgAtt.NewRecord();
                    (orgAtt as mjBizAppsTasksMeetingAttendeeEntity & { MaintainedByMeetingServer?: boolean }).MaintainedByMeetingServer = true;
                    orgAtt.MeetingID = meeting.ID;
                    orgAtt.PersonID = expectedOrganizerID;
                    orgAtt.Role = 'Organizer';
                    orgAtt.ResponseStatus = 'Accepted';
                    if (!(await orgAtt.Save())) {
                        const err = orgAtt.LatestResult?.CompleteMessage ?? 'Failed to persist Organizer MeetingAttendee.';
                        issues.push(err);
                        if (txScope) await txScope.Rollback();
                        return {
                            Success: false,
                            Action: 'Failed',
                            MatchedBy: null,
                            MeetingID: txScope ? null : meeting.ID,
                            AttendeesAdded: 0,
                            LinksAdded: 0,
                            Issues: issues,
                        };
                    }
                    prefetched.AttendeeRows.push({
                        ID: orgAtt.ID,
                        PersonID: expectedOrganizerID,
                        Email: null,
                        Role: 'Organizer',
                        Notes: null,
                    });
                }
            }

            const attendeesOutcome = await this.reconcileAttendeesWithRows(
                meeting.ID,
                payload,
                prefetched.AttendeeRows,
                provider,
                contextUser,
                issues,
            );
            const linksOutcome = attendeesOutcome.Success
                ? await this.reconcileLinksWithRows(
                      meeting.ID,
                      payload,
                      prefetched.LinkRows,
                      provider,
                      contextUser,
                      issues,
                  )
                : { Success: false, Added: 0 };
            const allOk = attendeesOutcome.Success && linksOutcome.Success;
            if (txScope) {
                if (allOk) {
                    await txScope.Commit();
                } else {
                    await txScope.Rollback();
                }
            }
            return {
                Success: allOk,
                Action: allOk ? 'Created' : 'Failed',
                MatchedBy: null,
                MeetingID: allOk || !txScope ? meeting.ID : null,
                AttendeesAdded: allOk ? attendeesOutcome.Added : 0,
                LinksAdded: allOk ? linksOutcome.Added : 0,
                Issues: issues,
            };
        } catch (err) {
            if (txScope) {
                try {
                    await txScope.Rollback();
                } catch {
                    // Best-effort rollback on unexpected throw
                }
            }
            const msg = err instanceof Error ? err.message : String(err);
            issues.push(msg);
            return this.failedOutcome(null, null, issues);
        }
    }

    private async updateExistingMeeting(
        meetingID: string,
        matchedBy: 'SchedulingBookingID' | 'ICalUID' | null,
        expectedOrganizerID: string | null,
        payload: SchedulingBookingEventPayload,
        normICalUID: string | null,
        provider: IMetadataProvider,
        contextUser: UserInfo,
        issues: string[],
    ): Promise<BookingBridgeOutcome> {
        const meeting = await provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
        if (!(await meeting.Load(meetingID))) {
            return this.failedOutcome(matchedBy, meetingID, [`Correlated Meeting ${meetingID} could not be loaded.`]);
        }

        // H3: Defense-in-depth ownership & organizer revalidation on loaded row before enabling MaintainedByCalendarSync!
        if (meeting.SchedulingBookingID && !UUIDsEqual(meeting.SchedulingBookingID, payload.BookingID)) {
            return this.failedOutcome(matchedBy, meetingID, [
                `Refusing to mutate Meeting ${meetingID}: already owned by SchedulingBookingID ${meeting.SchedulingBookingID}.`,
            ]);
        }
        if (matchedBy === 'ICalUID') {
            if (!expectedOrganizerID || !meeting.OrganizerPersonID || !UUIDsEqual(meeting.OrganizerPersonID, expectedOrganizerID)) {
                return this.failedOutcome(matchedBy, meetingID, [
                    `Refusing to mutate Meeting ${meetingID}: loaded OrganizerPersonID does not match verified booking host.`,
                ]);
            }
        }

        (meeting as mjBizAppsTasksMeetingEntity & { MaintainedByCalendarSync?: boolean }).MaintainedByCalendarSync = true;
        let changed = false;
        // H5: Apply privacy/visibility changes FIRST before reconciling attendees or links!
        if (payload.Visibility && meeting.Visibility !== payload.Visibility) {
            meeting.Visibility = payload.Visibility;
            changed = true;
        }
        // M4: Apply authoritative booking-managed fields on reschedule/update!
        const nextTitle = payload.Title.trim();
        if (nextTitle && meeting.Name !== nextTitle) {
            meeting.Name = nextTitle;
            changed = true;
        }
        if (payload.Description !== undefined) {
            const nextDesc = payload.Description?.trim() || null;
            if ((meeting.Description ?? null) !== nextDesc) {
                meeting.Description = nextDesc;
                changed = true;
            }
        }
        if (payload.TimeZone?.trim() && meeting.TimeZone !== payload.TimeZone.trim()) {
            meeting.TimeZone = payload.TimeZone.trim();
            changed = true;
        }
        if (payload.LocationType !== undefined && meeting.LocationType !== payload.LocationType) {
            meeting.LocationType = payload.LocationType;
            changed = true;
        }
        if (payload.Location !== undefined) {
            const nextLocation = payload.Location?.trim() || null;
            if ((meeting.Location ?? null) !== nextLocation) {
                meeting.Location = nextLocation;
                changed = true;
            }
        }
        if (payload.VideoJoinURL !== undefined) {
            const nextJoinUrl = payload.VideoJoinURL?.trim() || null;
            if ((meeting.VideoJoinURL ?? null) !== nextJoinUrl) {
                meeting.VideoJoinURL = nextJoinUrl;
                changed = true;
            }
        }
        if (!meeting.SchedulingBookingID) {
            meeting.SchedulingBookingID = payload.BookingID;
            changed = true;
        }
        if (payload.CoreMeetingID && !meeting.CoreMeetingID) {
            meeting.CoreMeetingID = payload.CoreMeetingID;
            changed = true;
        }
        if (normICalUID && !meeting.ICalUID) {
            meeting.ICalUID = normICalUID;
            changed = true;
        }
        if (
            meeting.StartsAt?.getTime() !== payload.StartsAt.getTime() ||
            meeting.EndsAt?.getTime() !== payload.EndsAt.getTime()
        ) {
            meeting.StartsAt = payload.StartsAt;
            meeting.EndsAt = payload.EndsAt;
            changed = true;
        }

        // H-03 + L-02: Prefetch and verify completeness of existing Attendees & Links in a single batched
        // RunViews call BEFORE mutating the Meeting or any relationship row!
        const prefetched = await this.loadAttendeesAndLinksForReconciliation(
            meeting.ID,
            payload,
            null,
            provider,
            contextUser,
            issues,
        );
        if (!prefetched.Success) {
            return {
                Success: false,
                Action: 'Failed',
                MatchedBy: matchedBy,
                MeetingID: meeting.ID,
                AttendeesAdded: 0,
                LinksAdded: 0,
                Issues: issues,
            };
        }

        // H-03: Wrap Meeting + Attendee + Link mutations in a transaction when the provider supports it.
        const beginTx = Reflect.get(provider, 'BeginEntityTransaction');
        const txScope =
            typeof beginTx === 'function'
                ? await (beginTx.call(provider) as Promise<{ Commit: () => Promise<void>; Rollback: () => Promise<void> }>)
                : null;
        try {
            if (changed && !(await meeting.Save())) {
                const msg = meeting.LatestResult?.CompleteMessage ?? 'Failed to update correlated Meeting.';
                LogError(`BizAppsTasksBookingCreatedBridge: ${msg}`);
                if (txScope) await txScope.Rollback();
                return this.failedOutcome(matchedBy, meetingID, [msg]);
            }

            const attendeesOutcome = await this.reconcileAttendeesWithRows(
                meeting.ID,
                payload,
                prefetched.AttendeeRows,
                provider,
                contextUser,
                issues,
            );
            const linksOutcome = attendeesOutcome.Success
                ? await this.reconcileLinksWithRows(
                      meeting.ID,
                      payload,
                      prefetched.LinkRows,
                      provider,
                      contextUser,
                      issues,
                  )
                : { Success: false, Added: 0 };
            const allOk = attendeesOutcome.Success && linksOutcome.Success;
            if (txScope) {
                if (allOk) {
                    await txScope.Commit();
                } else {
                    await txScope.Rollback();
                }
            }
            return {
                Success: allOk,
                Action: allOk ? 'Updated' : 'Failed',
                MatchedBy: matchedBy,
                MeetingID: meeting.ID,
                AttendeesAdded: allOk ? attendeesOutcome.Added : 0,
                LinksAdded: allOk ? linksOutcome.Added : 0,
                Issues: issues,
            };
        } catch (err) {
            if (txScope) {
                try {
                    await txScope.Rollback();
                } catch {
                    // Best-effort rollback on unexpected throw
                }
            }
            const msg = err instanceof Error ? err.message : String(err);
            issues.push(msg);
            return this.failedOutcome(matchedBy, meeting.ID, issues);
        }
    }

    /**
     * Updates the correlated `MJ_BizApps_Tasks: Meetings` record's schedule window when a booking is
     * rescheduled via MJ Core `SchedulingBookingRescheduledEvent` (which intentionally omits `Title`).
     * Preserves the existing Meeting's `Name`, `Description`, `Attendees`, and `Links` cleanly.
     */
    public async HandleBookingRescheduled(
        payload: SchedulingBookingReschedulePayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        if (!payload.BookingID || !IsValidUUID(payload.BookingID)) {
            return this.failedOutcome(null, null, ['BookingID must be a valid UUID.']);
        }
        if (
            !(payload.StartsAt instanceof Date) ||
            Number.isNaN(payload.StartsAt.getTime()) ||
            !(payload.EndsAt instanceof Date) ||
            Number.isNaN(payload.EndsAt.getTime()) ||
            payload.EndsAt.getTime() <= payload.StartsAt.getTime()
        ) {
            return this.failedOutcome(null, null, ['StartsAt and EndsAt must be valid Dates with EndsAt strictly after StartsAt.']);
        }

        const normICalUID = NormalizeMeetingICalUID(payload.ICalUID);
        const lockKeys = [`booking:${NormalizeUUID(payload.BookingID)}`];
        if (normICalUID) {
            lockKeys.push(`booking-ical:${normICalUID}`);
        }

        return withOrderedBookingLocks(lockKeys, async () => {
            const expectedOrganizerID = await this.resolveOrganizerPersonID(payload, provider, contextUser);
            const existing = await this.findExistingMeeting(
                payload.BookingID,
                normICalUID,
                payload.StartsAt,
                expectedOrganizerID,
                provider,
                contextUser,
            );
            if (existing.Error) {
                return this.failedOutcome(null, null, [existing.Error]);
            }
            if (!existing.MeetingID) {
                return this.failedOutcome(null, null, [
                    `No canonical BizApps Tasks Meeting matched SchedulingBookingID ${payload.BookingID} for reschedule.`,
                ]);
            }

            const meeting = await provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
            if (!(await meeting.Load(existing.MeetingID))) {
                return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [
                    `Correlated Meeting ${existing.MeetingID} could not be loaded for reschedule.`,
                ]);
            }
            if (meeting.SchedulingBookingID && !UUIDsEqual(meeting.SchedulingBookingID, payload.BookingID)) {
                return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [
                    `Meeting ${existing.MeetingID} belongs to SchedulingBookingID ${meeting.SchedulingBookingID}, not ${payload.BookingID}.`,
                ]);
            }
            if (
                existing.MatchedBy === 'ICalUID' &&
                expectedOrganizerID &&
                meeting.OrganizerPersonID &&
                !UUIDsEqual(meeting.OrganizerPersonID, expectedOrganizerID)
            ) {
                return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [
                    `Refusing to reschedule Meeting ${existing.MeetingID} matched by ICalUID because OrganizerPersonID does not match booking host.`,
                ]);
            }

            (meeting as mjBizAppsTasksMeetingEntity & { MaintainedByCalendarSync?: boolean }).MaintainedByCalendarSync = true;
            let changed = false;
            if (!meeting.SchedulingBookingID) {
                meeting.SchedulingBookingID = payload.BookingID;
                changed = true;
            }
            if (normICalUID && !meeting.ICalUID) {
                meeting.ICalUID = normICalUID;
                changed = true;
            }
            if (
                meeting.StartsAt?.getTime() !== payload.StartsAt.getTime() ||
                meeting.EndsAt?.getTime() !== payload.EndsAt.getTime()
            ) {
                meeting.StartsAt = payload.StartsAt;
                meeting.EndsAt = payload.EndsAt;
                changed = true;
            }
            if (payload.TimeZone?.trim() && meeting.TimeZone !== payload.TimeZone.trim()) {
                meeting.TimeZone = payload.TimeZone.trim();
                changed = true;
            }
            if (changed && !(await meeting.Save())) {
                const msg = meeting.LatestResult?.CompleteMessage ?? 'Failed to persist rescheduled Meeting.';
                LogError(`BizAppsTasksBookingCreatedBridge: ${msg}`);
                return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [msg]);
            }

            return {
                Success: true,
                Action: 'Updated',
                MatchedBy: existing.MatchedBy,
                MeetingID: meeting.ID,
                AttendeesAdded: 0,
                LinksAdded: 0,
                Issues: [],
            };
        });
    }

    /**
     * Marks the correlated `MJ_BizApps_Tasks: Meetings` record as `'Cancelled'` when a booking is cancelled.
     * Requires either exact `SchedulingBookingID` or a valid `StartsAt` timestamp with `ICalUID` (M3).
     */
    public async HandleBookingCancelled(
        payload: SchedulingBookingCancellationPayload,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<BookingBridgeOutcome> {
        if (!payload.BookingID || !IsValidUUID(payload.BookingID)) {
            return this.failedOutcome(null, null, ['BookingID must be a valid UUID.']);
        }

        const normICalUID = NormalizeMeetingICalUID(payload.ICalUID);
        const lockKeys = [`booking:${NormalizeUUID(payload.BookingID)}`];
        if (normICalUID) {
            lockKeys.push(`booking-ical:${normICalUID}`);
        }

        // H4: Serialize cancellation against concurrent create/reschedule deliveries!
        return withOrderedBookingLocks(lockKeys, async () => {
            const validStartsAt =
                payload.StartsAt instanceof Date && !Number.isNaN(payload.StartsAt.getTime())
                    ? payload.StartsAt
                    : undefined;
            const expectedOrganizerID = await this.resolveOrganizerPersonID(payload, provider, contextUser);

            const existing = await this.findExistingMeeting(
                payload.BookingID,
                validStartsAt ? normICalUID : null,
                validStartsAt,
                expectedOrganizerID,
                provider,
                contextUser,
            );
            if (existing.Error) {
                return this.failedOutcome(null, null, [existing.Error]);
            }
            if (!existing.MeetingID) {
                return this.failedOutcome(null, null, [
                    `No canonical BizApps Tasks Meeting matched SchedulingBookingID ${payload.BookingID}.`,
                ]);
            }

            const meeting = await provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
            if (!(await meeting.Load(existing.MeetingID))) {
                return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [
                    `Correlated Meeting ${existing.MeetingID} could not be loaded.`,
                ]);
            }
            if (meeting.SchedulingBookingID && !UUIDsEqual(meeting.SchedulingBookingID, payload.BookingID)) {
                return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [
                    `Refusing to cancel Meeting ${existing.MeetingID}: owned by SchedulingBookingID ${meeting.SchedulingBookingID}.`,
                ]);
            }
            if (existing.MatchedBy === 'ICalUID') {
                if (!expectedOrganizerID || !meeting.OrganizerPersonID || !UUIDsEqual(meeting.OrganizerPersonID, expectedOrganizerID)) {
                    return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [
                        `Refusing to cancel Meeting ${existing.MeetingID}: loaded OrganizerPersonID does not match verified booking host.`,
                    ]);
                }
            }

            if (meeting.Status !== 'Cancelled') {
                (meeting as mjBizAppsTasksMeetingEntity & { MaintainedByCalendarSync?: boolean }).MaintainedByCalendarSync = true;
                meeting.Status = 'Cancelled';
                if (payload.CancellationReason?.trim()) {
                    meeting.CancellationReason = payload.CancellationReason.trim();
                }
                if (!(await meeting.Save())) {
                    const msg = meeting.LatestResult?.CompleteMessage ?? 'Failed to cancel correlated Meeting.';
                    return this.failedOutcome(existing.MatchedBy, existing.MeetingID, [msg]);
                }
            }

            return {
                Success: true,
                Action: 'Cancelled',
                MatchedBy: existing.MatchedBy,
                MeetingID: meeting.ID,
                AttendeesAdded: 0,
                LinksAdded: 0,
                Issues: [],
            };
        });
    }

    private failedOutcome(
        matchedBy: 'SchedulingBookingID' | 'ICalUID' | null,
        meetingID: string | null,
        issues: string[],
    ): BookingBridgeOutcome {
        return {
            Success: false,
            Action: 'Failed',
            MatchedBy: matchedBy,
            MeetingID: meetingID,
            AttendeesAdded: 0,
            LinksAdded: 0,
            Issues: issues,
        };
    }

    private async findExistingMeeting(
        bookingID: string,
        normICalUID: string | null,
        startsAt: Date | undefined,
        expectedOrganizerID: string | null,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<{ MeetingID: string | null; MatchedBy: 'SchedulingBookingID' | 'ICalUID' | null; Error?: string }> {
        const rv = RunView.FromMetadataProvider(provider);
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards;
        const safeBookingId = EscapeSQLString(bookingID);

        const requests: Array<{
            EntityName: string;
            ExtraFilter: string;
            Fields: string[];
            OrderBy?: string;
            MaxRows: number;
            ResultType: 'simple';
            CacheLocal: false;
        }> = [
            {
                EntityName: MEETING_ENTITY,
                ExtraFilter: `SchedulingBookingID = '${safeBookingId}'`,
                Fields: ['ID', 'SchedulingBookingID', 'OrganizerPersonID', 'ICalUID', 'StartsAt'],
                MaxRows: limits.DefaultLookupSingleRow,
                ResultType: 'simple',
                CacheLocal: false,
            },
        ];

        // M3: Only query by ICalUID when a valid StartsAt occurrence window is supplied; fetch up to 2 rows to detect ambiguity.
        if (normICalUID && startsAt instanceof Date && !Number.isNaN(startsAt.getTime())) {
            const safeICal = EscapeSQLString(normICalUID);
            const minIso = new Date(startsAt.getTime() - ICAL_OCCURRENCE_WINDOW_MS).toISOString();
            const maxIso = new Date(startsAt.getTime() + ICAL_OCCURRENCE_WINDOW_MS).toISOString();
            requests.push({
                EntityName: MEETING_ENTITY,
                ExtraFilter: `ICalUID = '${safeICal}' AND StartsAt >= '${minIso}' AND StartsAt <= '${maxIso}'`,
                Fields: ['ID', 'SchedulingBookingID', 'OrganizerPersonID', 'ICalUID', 'StartsAt'],
                OrderBy: '__mj_CreatedAt ASC, ID ASC',
                MaxRows: limits.DefaultLookupSingleRow + 1,
                ResultType: 'simple',
                CacheLocal: false,
            });
        }

        const responses = await rv.RunViews(requests, contextUser);
        const byBooking = responses[0];
        if (!byBooking?.Success) {
            return {
                MeetingID: null,
                MatchedBy: null,
                Error: `Failed querying Meeting by SchedulingBookingID: ${byBooking?.ErrorMessage ?? 'unknown error'}`,
            };
        }
        const bookingRow = (byBooking.Results as ExistingMeetingLookupRow[] | undefined)?.[0];
        if (bookingRow?.ID) {
            return { MeetingID: bookingRow.ID, MatchedBy: 'SchedulingBookingID' };
        }

        if (responses.length > 1) {
            const byICal = responses[1];
            if (!byICal?.Success) {
                return {
                    MeetingID: null,
                    MatchedBy: null,
                    Error: `Failed querying Meeting by ICalUID: ${byICal?.ErrorMessage ?? 'unknown error'}`,
                };
            }
            const icalRows = (byICal.Results as ExistingMeetingLookupRow[] | undefined) ?? [];
            if (icalRows.length > 1) {
                return {
                    MeetingID: null,
                    MatchedBy: null,
                    Error: `Ambiguous ICalUID correlation: multiple Meetings matched ${normICalUID} within the occurrence window.`,
                };
            }
            const icalRow = icalRows[0];
            if (icalRow?.ID) {
                // H3: Reject conflicting booking ownership or mismatched organizer!
                if (icalRow.SchedulingBookingID && !UUIDsEqual(icalRow.SchedulingBookingID, bookingID)) {
                    return {
                        MeetingID: null,
                        MatchedBy: null,
                        Error: `ICalUID ${normICalUID} matched Meeting ${icalRow.ID}, which already belongs to SchedulingBookingID ${icalRow.SchedulingBookingID}.`,
                    };
                }
                // H3: Require positively verified organizer equality for ICalUID fallback matches!
                // Missing, unresolved, or inaccessible organizer identity MUST NOT claim or cancel an
                // unclaimed meeting by ICalUID alone.
                if (!expectedOrganizerID || !icalRow.OrganizerPersonID) {
                    return {
                        MeetingID: null,
                        MatchedBy: null,
                        Error: `ICalUID ${normICalUID} fallback correlation rejected: organizer identity must be positively verified on both booking and Meeting ${icalRow.ID}.`,
                    };
                }
                if (!UUIDsEqual(icalRow.OrganizerPersonID, expectedOrganizerID)) {
                    return {
                        MeetingID: null,
                        MatchedBy: null,
                        Error: `ICalUID ${normICalUID} matched Meeting ${icalRow.ID} organized by a different person (${icalRow.OrganizerPersonID}).`,
                    };
                }
                return { MeetingID: icalRow.ID, MatchedBy: 'ICalUID' };
            }
        }

        return { MeetingID: null, MatchedBy: null };
    }

    private async resolveOrganizerPersonID(
        payload: Pick<SchedulingBookingEventPayload, 'HostPersonID' | 'HostUserID' | 'HostEmail'>,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<string | null> {
        if (payload.HostPersonID && IsValidUUID(payload.HostPersonID)) {
            return payload.HostPersonID;
        }
        if (!canReadEntity(provider, PEOPLE_ENTITY, contextUser)) {
            return null;
        }
        // M2: People links to MJ User via `LinkedUserID` (not `UserID`)!
        if (payload.HostUserID && IsValidUUID(payload.HostUserID)) {
            const rv = RunView.FromMetadataProvider(provider);
            const res = await rv.RunView<{ ID: string }>(
                {
                    EntityName: PEOPLE_ENTITY,
                    ExtraFilter: `LinkedUserID = '${EscapeSQLString(payload.HostUserID)}'`,
                    Fields: ['ID'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                    CacheLocal: false,
                },
                contextUser,
            );
            if (res.Success && res.Results?.[0]?.ID) {
                return res.Results[0].ID;
            }
        }
        const hostEmail = payload.HostEmail?.trim().toLowerCase();
        if (hostEmail) {
            const rv = RunView.FromMetadataProvider(provider);
            const res = await rv.RunView<{ ID: string }>(
                {
                    EntityName: PEOPLE_ENTITY,
                    ExtraFilter: `LOWER(Email) = '${EscapeSQLString(hostEmail)}'`,
                    Fields: ['ID'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                    CacheLocal: false,
                },
                contextUser,
            );
            if (res.Success && res.Results?.[0]?.ID) {
                return res.Results[0].ID;
            }
        }
        return null;
    }

    private async resolveMeetingTypeID(
        code: string,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<string | null> {
        if (!canReadEntity(provider, MEETING_TYPE_ENTITY, contextUser)) {
            return null;
        }
        const rv = RunView.FromMetadataProvider(provider);
        const res = await rv.RunView<{ ID: string }>(
            {
                EntityName: MEETING_TYPE_ENTITY,
                ExtraFilter: `Code = '${EscapeSQLString(code)}' AND IsActive = 1`,
                Fields: ['ID'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
                CacheLocal: false,
            },
            contextUser,
        );
        return res.Success ? (res.Results?.[0]?.ID ?? null) : null;
    }

    /**
     * L-02: Batches initial page-0 Attendee + Link reads in a single `RunViews` call and drains any
     * subsequent pages while preserving cumulative `expectedTotal` across pages (H-03).
     */
    private async loadAttendeesAndLinksForReconciliation(
        meetingID: string,
        payload: SchedulingBookingEventPayload,
        resolvedOrganizerID: string | null,
        provider: IMetadataProvider,
        contextUser: UserInfo,
        issues: string[],
    ): Promise<{
        Success: boolean;
        AttendeeRows: Array<{ ID: string; PersonID: string | null; Email: string | null; Role?: string | null; Notes?: string | null }>;
        LinkRows: Array<{ ID: string; EntityID: string; RecordID: string; Description?: string | null }>;
    }> {
        const needAttendees =
            Boolean(resolvedOrganizerID) ||
            Boolean(payload.HostPersonID) ||
            (payload.Invitees?.length ?? 0) > 0 ||
            Boolean(payload.ReconcileManagedRelationships);
        const plannedLinkCount =
            (payload.RelatedLinks?.length ?? 0) +
            (payload.Invitees ?? []).filter((inv) => Boolean(inv.OrganizationID && IsValidUUID(inv.OrganizationID))).length;
        const needLinks = plannedLinkCount > 0 || Boolean(payload.ReconcileManagedRelationships);

        if (!needAttendees && !needLinks) {
            return { Success: true, AttendeeRows: [], LinkRows: [] };
        }

        const rv = RunView.FromMetadataProvider(provider);
        const pageSize = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.LargeTreeQueryMaxRows;
        const safeMeetingId = EscapeSQLString(meetingID);
        // ProtocolLimit: Bounded pagination cap for meeting attendee & link reconciliation (fails closed if exceeded).
        const maxPages = 20;

        const batchRequests: Array<{
            EntityName: string;
            ExtraFilter: string;
            Fields: string[];
            OrderBy: string;
            StartRow: number;
            MaxRows: number;
            ResultType: 'simple';
            CacheLocal: false;
        }> = [];
        const attIdx = needAttendees ? batchRequests.length : -1;
        if (needAttendees) {
            batchRequests.push({
                EntityName: MEETING_ATTENDEE_ENTITY,
                ExtraFilter: `MeetingID = '${safeMeetingId}'`,
                Fields: ['ID', 'PersonID', 'Email', 'Role', 'Notes'],
                OrderBy: 'ID ASC',
                StartRow: 0,
                MaxRows: pageSize,
                ResultType: 'simple',
                CacheLocal: false,
            });
        }
        const linkIdx = needLinks ? batchRequests.length : -1;
        if (needLinks) {
            batchRequests.push({
                EntityName: MEETING_LINK_ENTITY,
                ExtraFilter: `MeetingID = '${safeMeetingId}'`,
                Fields: ['ID', 'EntityID', 'RecordID', 'Description'],
                OrderBy: 'ID ASC',
                StartRow: 0,
                MaxRows: pageSize,
                ResultType: 'simple',
                CacheLocal: false,
            });
        }

        const page0Responses =
            typeof rv.RunViews === 'function'
                ? await rv.RunViews(batchRequests, contextUser)
                : await Promise.all(batchRequests.map((req) => rv.RunView(req, contextUser)));

        const attendeeRows: Array<{ ID: string; PersonID: string | null; Email: string | null; Role?: string | null; Notes?: string | null }> = [];
        let attendeesOk = true;
        if (attIdx >= 0) {
            const firstRes = page0Responses[attIdx] as {
                Success?: boolean;
                ErrorMessage?: string;
                Results?: Array<{ ID: string; PersonID: string | null; Email: string | null; Role?: string | null; Notes?: string | null }>;
                TotalRowCount?: number;
            } | undefined;
            if (!firstRes?.Success) {
                issues.push(`Could not load existing MeetingAttendees: ${firstRes?.ErrorMessage ?? 'unknown error'}`);
                attendeesOk = false;
            } else {
                const page0 = firstRes.Results ?? [];
                let expectedTotal = typeof firstRes.TotalRowCount === 'number' ? firstRes.TotalRowCount : 0;
                attendeeRows.push(...page0);
                if (page0.length === 0 || page0.length < pageSize) {
                    if (expectedTotal > attendeeRows.length) {
                        issues.push(`Incomplete MeetingAttendee listing (loaded ${attendeeRows.length} of ${expectedTotal}); refusing partial reconciliation.`);
                        attendeesOk = false;
                    }
                } else if (!(expectedTotal > 0 && expectedTotal <= attendeeRows.length)) {
                    for (let page = 1; page < maxPages; page++) {
                        const nextRes = await rv.RunView<{ ID: string; PersonID: string | null; Email: string | null; Role?: string | null; Notes?: string | null }>(
                            {
                                EntityName: MEETING_ATTENDEE_ENTITY,
                                ExtraFilter: `MeetingID = '${safeMeetingId}'`,
                                Fields: ['ID', 'PersonID', 'Email', 'Role', 'Notes'],
                                OrderBy: 'ID ASC',
                                StartRow: page * pageSize,
                                MaxRows: pageSize,
                                ResultType: 'simple',
                                CacheLocal: false,
                            },
                            contextUser,
                        );
                        if (!nextRes.Success) {
                            issues.push(`Could not load existing MeetingAttendees: ${nextRes.ErrorMessage ?? 'unknown error'}`);
                            attendeesOk = false;
                            break;
                        }
                        const rows = nextRes.Results ?? [];
                        if (typeof nextRes.TotalRowCount === 'number' && nextRes.TotalRowCount > expectedTotal) {
                            expectedTotal = nextRes.TotalRowCount;
                        }
                        attendeeRows.push(...rows);
                        if (rows.length === 0 || rows.length < pageSize) {
                            if (expectedTotal > attendeeRows.length) {
                                issues.push(`Incomplete MeetingAttendee listing (loaded ${attendeeRows.length} of ${expectedTotal}); refusing partial reconciliation.`);
                                attendeesOk = false;
                            }
                            break;
                        }
                        if (expectedTotal > 0 && expectedTotal <= attendeeRows.length) {
                            break;
                        }
                        if (page === maxPages - 1) {
                            issues.push(`MeetingAttendee listing exceeded ${maxPages} pages (${attendeeRows.length} rows); refusing partial reconciliation.`);
                            attendeesOk = false;
                        }
                    }
                }
            }
        }

        const linkRows: Array<{ ID: string; EntityID: string; RecordID: string; Description?: string | null }> = [];
        let linksOk = true;
        if (linkIdx >= 0) {
            const firstRes = page0Responses[linkIdx] as {
                Success?: boolean;
                ErrorMessage?: string;
                Results?: Array<{ ID: string; EntityID: string; RecordID: string; Description?: string | null }>;
                TotalRowCount?: number;
            } | undefined;
            if (!firstRes?.Success) {
                issues.push(`Could not load existing MeetingLinks: ${firstRes?.ErrorMessage ?? 'unknown error'}`);
                linksOk = false;
            } else {
                const page0 = firstRes.Results ?? [];
                let expectedTotal = typeof firstRes.TotalRowCount === 'number' ? firstRes.TotalRowCount : 0;
                linkRows.push(...page0);
                if (page0.length === 0 || page0.length < pageSize) {
                    if (expectedTotal > linkRows.length) {
                        issues.push(`Incomplete MeetingLink listing (loaded ${linkRows.length} of ${expectedTotal}); refusing partial reconciliation.`);
                        linksOk = false;
                    }
                } else if (!(expectedTotal > 0 && expectedTotal <= linkRows.length)) {
                    for (let page = 1; page < maxPages; page++) {
                        const nextRes = await rv.RunView<{ ID: string; EntityID: string; RecordID: string; Description?: string | null }>(
                            {
                                EntityName: MEETING_LINK_ENTITY,
                                ExtraFilter: `MeetingID = '${safeMeetingId}'`,
                                Fields: ['ID', 'EntityID', 'RecordID', 'Description'],
                                OrderBy: 'ID ASC',
                                StartRow: page * pageSize,
                                MaxRows: pageSize,
                                ResultType: 'simple',
                                CacheLocal: false,
                            },
                            contextUser,
                        );
                        if (!nextRes.Success) {
                            issues.push(`Could not load existing MeetingLinks: ${nextRes.ErrorMessage ?? 'unknown error'}`);
                            linksOk = false;
                            break;
                        }
                        const rows = nextRes.Results ?? [];
                        if (typeof nextRes.TotalRowCount === 'number' && nextRes.TotalRowCount > expectedTotal) {
                            expectedTotal = nextRes.TotalRowCount;
                        }
                        linkRows.push(...rows);
                        if (rows.length === 0 || rows.length < pageSize) {
                            if (expectedTotal > linkRows.length) {
                                issues.push(`Incomplete MeetingLink listing (loaded ${linkRows.length} of ${expectedTotal}); refusing partial reconciliation.`);
                                linksOk = false;
                            }
                            break;
                        }
                        if (expectedTotal > 0 && expectedTotal <= linkRows.length) {
                            break;
                        }
                        if (page === maxPages - 1) {
                            issues.push(`MeetingLink listing exceeded ${maxPages} pages (${linkRows.length} rows); refusing partial reconciliation.`);
                            linksOk = false;
                        }
                    }
                }
            }
        }

        return { Success: attendeesOk && linksOk, AttendeeRows: attendeeRows, LinkRows: linkRows };
    }

    private async reconcileAttendeesWithRows(
        meetingID: string,
        payload: SchedulingBookingEventPayload,
        existingRows: ReadonlyArray<{
            ID: string;
            PersonID: string | null;
            Email: string | null;
            Role?: string | null;
            Notes?: string | null;
        }>,
        provider: IMetadataProvider,
        contextUser: UserInfo,
        issues: string[],
    ): Promise<{ Success: boolean; Added: number }> {
        const invitees = payload.Invitees ?? [];
        if (invitees.length === 0 && !payload.ReconcileManagedRelationships) {
            return { Success: true, Added: 0 };
        }
        const marker = bookingManagedMarker(payload.BookingID);

        const plannedPersons = new Set<string>();
        const plannedEmailOnlyGuests = new Set<string>();
        for (const inv of invitees) {
            const normPerson = inv.PersonID && IsValidUUID(inv.PersonID) ? NormalizeUUID(inv.PersonID) : null;
            const normEmail = inv.Email?.trim().toLowerCase() || null;
            if (normPerson) {
                plannedPersons.add(normPerson);
            } else if (normEmail) {
                plannedEmailOnlyGuests.add(normEmail);
            }
        }

        const existingPersons = new Set<string>();
        const existingEmailOnlyGuests = new Set<string>();
        const markerLower = marker.toLowerCase();
        const hasMarker = (text: string | null | undefined): boolean =>
            typeof text === 'string' && text.toLowerCase().includes(markerLower);
        let failed = false;
        for (const row of existingRows) {
            const normPerson = row.PersonID && IsValidUUID(row.PersonID) ? NormalizeUUID(row.PersonID) : null;
            const normEmail = row.Email?.trim().toLowerCase() || null;
            const isOrganizer = row.Role?.trim().toLowerCase() === 'organizer';
            const isBookingManaged = hasMarker(row.Notes);
            // H5: Strict identity check — if an existing attendee has a PersonID, retain it ONLY when
            // that exact PersonID is still in the invitee list (an address reused by a different person
            // MUST NOT preserve the removed person's access!).
            const stillPlanned = normPerson !== null
                ? plannedPersons.has(normPerson)
                : (normEmail !== null && plannedEmailOnlyGuests.has(normEmail));

            // H5: Remove stale booking-managed attendees when reconciling so dropped guests
            // lose direct Meeting access (including after Standard -> Private transitions),
            // without ever deleting the Organizer or manually maintained attendees!
            if (payload.ReconcileManagedRelationships && !isOrganizer && isBookingManaged && !stillPlanned) {
                const stale = await provider.GetEntityObject<mjBizAppsTasksMeetingAttendeeEntity>(
                    MEETING_ATTENDEE_ENTITY,
                    contextUser,
                );
                (stale as mjBizAppsTasksMeetingAttendeeEntity & { MaintainedByMeetingServer?: boolean }).MaintainedByMeetingServer = true;
                if (!(await stale.Load(row.ID))) {
                    failed = true;
                    issues.push(`Failed loading stale booking-managed MeetingAttendee ${row.ID} for removal.`);
                    if (normPerson) existingPersons.add(normPerson);
                    else if (normEmail) existingEmailOnlyGuests.add(normEmail);
                    continue;
                }
                // H5: Revalidate loaded attendee's Organizer role and booking-managed ownership BEFORE deleting!
                if (stale.Role?.trim().toLowerCase() === 'organizer') {
                    if (normPerson) existingPersons.add(normPerson);
                    else if (normEmail) existingEmailOnlyGuests.add(normEmail);
                    continue;
                }
                if (!hasMarker(stale.Notes)) {
                    if (normPerson) existingPersons.add(normPerson);
                    else if (normEmail) existingEmailOnlyGuests.add(normEmail);
                    continue;
                }
                if (!(await stale.Delete())) {
                    failed = true;
                    issues.push(`Failed removing stale booking-managed MeetingAttendee ${row.ID}.`);
                    if (normPerson) existingPersons.add(normPerson);
                    else if (normEmail) existingEmailOnlyGuests.add(normEmail);
                }
                continue;
            }

            if (normPerson) existingPersons.add(normPerson);
            else if (normEmail) existingEmailOnlyGuests.add(normEmail);
        }

        let added = 0;
        for (const inv of invitees) {
            const personID = inv.PersonID && IsValidUUID(inv.PersonID) ? inv.PersonID : null;
            const email = inv.Email?.trim().toLowerCase() || null;
            if (!personID && !email) continue;
            // M1: Reconcile person-backed invitees strictly by PersonID (two distinct people sharing
            // an email address must each receive an attendee row); use email dedup only for email-only guests.
            if (personID) {
                if (existingPersons.has(NormalizeUUID(personID))) continue;
            } else if (email && existingEmailOnlyGuests.has(email)) {
                continue;
            }

            const att = await provider.GetEntityObject<mjBizAppsTasksMeetingAttendeeEntity>(
                MEETING_ATTENDEE_ENTITY,
                contextUser,
            );
            att.NewRecord();
            (att as mjBizAppsTasksMeetingAttendeeEntity & { MaintainedByMeetingServer?: boolean }).MaintainedByMeetingServer = true;
            att.MeetingID = meetingID;
            att.PersonID = personID;
            att.Email = email;
            att.DisplayName = inv.DisplayName?.trim() || null;
            att.Role = inv.Role ?? 'Required';
            att.ResponseStatus = 'Accepted';
            att.Notes = `Booking invitee ${marker}`;
            if (await att.Save()) {
                added++;
                if (personID) existingPersons.add(NormalizeUUID(personID));
                else if (email) existingEmailOnlyGuests.add(email);
            } else {
                failed = true;
                issues.push(
                    `Failed adding invitee ${email ?? personID}: ${att.LatestResult?.CompleteMessage ?? 'save failed'}`,
                );
            }
        }
        return { Success: !failed, Added: added };
    }

    private async reconcileLinksWithRows(
        meetingID: string,
        payload: SchedulingBookingEventPayload,
        existingRows: ReadonlyArray<{ ID: string; EntityID: string; RecordID: string; Description?: string | null }>,
        provider: IMetadataProvider,
        contextUser: UserInfo,
        issues: string[],
    ): Promise<{ Success: boolean; Added: number }> {
        const marker = bookingManagedMarker(payload.BookingID);
        const markerLower = marker.toLowerCase();
        const hasMarker = (text: string | null | undefined): boolean =>
            typeof text === 'string' && text.toLowerCase().includes(markerLower);
        const planned: SchedulingBookingLinkLike[] = [...(payload.RelatedLinks ?? [])];
        for (const inv of payload.Invitees ?? []) {
            if (inv.OrganizationID && IsValidUUID(inv.OrganizationID)) {
                planned.push({
                    EntityName: 'MJ_BizApps_Common: Organizations',
                    RecordID: inv.OrganizationID,
                    Description: `Booking invitee organization ${marker}`,
                });
            }
        }
        if (planned.length === 0 && !payload.ReconcileManagedRelationships) {
            return { Success: true, Added: 0 };
        }

        const plannedKeys = new Set<string>();
        for (const spec of planned) {
            const entity = provider.EntityByName(spec.EntityName);
            if (!entity || !spec.RecordID?.trim()) continue;
            const normRec = IsValidUUID(spec.RecordID) ? NormalizeUUID(spec.RecordID) : spec.RecordID.trim().toLowerCase();
            plannedKeys.add(`${NormalizeUUID(entity.ID)}|${normRec}`);
        }

        const existingKeys = new Set<string>();
        let failed = false;
        for (const row of existingRows) {
            if (!row.EntityID || !row.RecordID) continue;
            const normRec = IsValidUUID(row.RecordID) ? NormalizeUUID(row.RecordID) : row.RecordID.trim().toLowerCase();
            const key = `${NormalizeUUID(row.EntityID)}|${normRec}`;
            // H5: When reconciling booking-managed relationships, delete ONLY links stamped with this booking's marker
            if (
                payload.ReconcileManagedRelationships &&
                hasMarker(row.Description) &&
                !plannedKeys.has(key)
            ) {
                const stale = await provider.GetEntityObject<mjBizAppsTasksMeetingLinkEntity>(MEETING_LINK_ENTITY, contextUser);
                if (!(await stale.Load(row.ID))) {
                    // M3: Surface failed stale-link load loudly instead of silently leaving the link in place.
                    failed = true;
                    issues.push(`Failed loading stale booking-managed MeetingLink ${row.ID} for removal.`);
                    existingKeys.add(key);
                    continue;
                }
                // M2: Revalidate loaded MeetingLink ownership marker BEFORE deleting so a link converted
                // to manual maintenance between query and load is never deleted!
                if (!hasMarker(stale.Description)) {
                    existingKeys.add(key);
                    continue;
                }
                if (!(await stale.Delete())) {
                    failed = true;
                    issues.push(`Failed removing stale booking-managed MeetingLink ${row.ID}.`);
                    existingKeys.add(key);
                }
                continue;
            }
            existingKeys.add(key);
        }

        let added = 0;
        for (const spec of planned) {
            const entity = provider.EntityByName(spec.EntityName);
            if (!entity || !spec.RecordID?.trim()) continue;
            const normRec = IsValidUUID(spec.RecordID) ? NormalizeUUID(spec.RecordID) : spec.RecordID.trim().toLowerCase();
            const key = `${NormalizeUUID(entity.ID)}|${normRec}`;
            if (existingKeys.has(key)) continue;

            const link = await provider.GetEntityObject<mjBizAppsTasksMeetingLinkEntity>(MEETING_LINK_ENTITY, contextUser);
            link.NewRecord();
            link.MeetingID = meetingID;
            link.EntityID = entity.ID;
            link.RecordID = spec.RecordID.trim();
            const baseDesc = spec.Description?.trim() || 'Booking relationship';
            link.Description = baseDesc.includes(marker) ? baseDesc : `${baseDesc} ${marker}`;
            if (await link.Save()) {
                added++;
                existingKeys.add(key);
            } else {
                failed = true;
                issues.push(
                    `Failed adding MeetingLink (${spec.EntityName}/${spec.RecordID}): ${link.LatestResult?.CompleteMessage ?? 'save failed'}`,
                );
            }
        }
        return { Success: !failed, Added: added };
    }
}

export function CreateBizAppsTasksBookingCreatedBridge(): BizAppsTasksBookingCreatedBridge {
    return new BizAppsTasksBookingCreatedBridge();
}

function isBookingRegistryLike(candidate: unknown): candidate is BookingHookRegistryLike {
    return (
        typeof candidate === 'object' &&
        candidate !== null &&
        'Register' in candidate &&
        typeof (candidate as { Register: unknown }).Register === 'function'
    );
}

/**
 * Drains any booking hooks queued before the scheduling hook registry initialized (M6).
 * Safe to invoke multiple times; drains each pending hook once.
 */
export function DrainPendingBookingHooks(registry: BookingHookRegistryLike): number {
    const store = GetGlobalObjectStore();
    if (!store) return 0;
    const pending = store[PENDING_BOOKING_HOOKS_GLOBAL_KEY];
    if (!(pending instanceof Map) || pending.size === 0) return 0;
    let drained = 0;
    for (const [key, hook] of [...pending.entries()]) {
        pending.delete(key);
        registry.Register(hook as SchedulingBookingHookContract);
        drained++;
    }
    return drained;
}

function mapCoreLocationModeToMeetingLocationType(locationMode: string | null | undefined): MeetingLocationTypeValue {
    switch ((locationMode ?? '').trim().toLowerCase()) {
        case 'inperson':
        case 'in_person':
        case 'in-person':
            return 'InPerson';
        case 'hybrid':
            return 'Hybrid';
        case 'phone':
            return 'Phone';
        default:
            return 'Virtual';
    }
}

/**
 * Runtime ClassFactory anchor matching MJ Core's `BaseSchedulingBookingCreatedHandler` by unminified
 * class name so `MJGlobal.Instance.ClassFactory.GetAllRegistrations(BaseSchedulingBookingCreatedHandler)`
 * discovers `BizAppsTasksSchedulingBookingHandler` with zero compile-time coupling to unpublished Core packages.
 */
export class BaseSchedulingBookingCreatedHandlerAnchor {}
StampClassName(BaseSchedulingBookingCreatedHandlerAnchor, CORE_BOOKING_HANDLER_BASE_CLASS_NAME);

/**
 * MJ Core `BaseSchedulingBookingCreatedHandler` ClassFactory adapter delegating all three scheduling
 * lifecycle events (`OnBookingCreated`, `OnBookingRescheduled`, `OnBookingCancelled`) with Core's
 * `(event, contextUser, provider)` argument order into {@link BizAppsTasksBookingCreatedBridge}.
 */
export class BizAppsTasksSchedulingBookingHandler {
    private readonly bridge = new BizAppsTasksBookingCreatedBridge();

    public async OnBookingCreated(
        event: CoreSchedulingBookingCreatedEventLike,
        contextUser: UserInfo,
        provider: IMetadataProvider,
    ): Promise<void> {
        const outcome = await this.bridge.HandleBookingCreated(
            {
                BookingID: event.BookingID,
                CoreMeetingID: event.CoreMeetingID,
                ICalUID: event.ICalUID,
                Title: event.Title,
                StartsAt: event.StartsAt instanceof Date ? event.StartsAt : new Date(event.StartsAt),
                EndsAt: event.EndsAt instanceof Date ? event.EndsAt : new Date(event.EndsAt),
                TimeZone: event.TimeZone,
                LocationType: mapCoreLocationModeToMeetingLocationType(event.LocationMode),
                VideoJoinURL: event.JoinUrl,
                HostUserID: event.OrganizerUserID,
                Invitees: (event.Attendees ?? []).map((a) => ({
                    Email: a.Email,
                    DisplayName: a.Name ?? null,
                })),
            },
            provider,
            contextUser,
        );
        if (!outcome.Success) {
            throw new Error(outcome.Issues.join('; ') || 'BizAppsTasksSchedulingBookingHandler.OnBookingCreated failed.');
        }
    }

    public async OnBookingRescheduled(
        event: CoreSchedulingBookingRescheduledEventLike,
        contextUser: UserInfo,
        provider: IMetadataProvider,
    ): Promise<void> {
        const outcome = await this.bridge.HandleBookingRescheduled(
            {
                BookingID: event.BookingID,
                ICalUID: event.ICalUID,
                ExternalEventID: event.ExternalEventID,
                StartsAt: event.StartsAt instanceof Date ? event.StartsAt : new Date(event.StartsAt),
                EndsAt: event.EndsAt instanceof Date ? event.EndsAt : new Date(event.EndsAt),
                TimeZone: event.TimeZone,
                HostUserID: event.OrganizerUserID,
                Reason: event.Reason,
            },
            provider,
            contextUser,
        );
        if (!outcome.Success) {
            throw new Error(outcome.Issues.join('; ') || 'BizAppsTasksSchedulingBookingHandler.OnBookingRescheduled failed.');
        }
    }

    public async OnBookingCancelled(
        event: CoreSchedulingBookingCancelledEventLike,
        contextUser: UserInfo,
        provider: IMetadataProvider,
    ): Promise<void> {
        const outcome = await this.bridge.HandleBookingCancelled(
            {
                BookingID: event.BookingID,
                ICalUID: event.ICalUID,
                HostUserID: event.OrganizerUserID,
                CancellationReason: event.Reason,
            },
            provider,
            contextUser,
        );
        if (!outcome.Success) {
            throw new Error(outcome.Issues.join('; ') || 'BizAppsTasksSchedulingBookingHandler.OnBookingCancelled failed.');
        }
    }
}
StampClassName(BizAppsTasksSchedulingBookingHandler, 'BizAppsTasksSchedulingBookingHandler');

function ensureSchedulingHandlerClassFactoryRegistered(): void {
    const existing = MJGlobal.Instance.ClassFactory.GetAllRegistrations(
        BaseSchedulingBookingCreatedHandlerAnchor,
        BIZAPPS_TASKS_BOOKING_HANDLER_KEY,
    );
    if (existing.some((r) => r.SubClass === BizAppsTasksSchedulingBookingHandler)) {
        return;
    }
    MJGlobal.Instance.ClassFactory.Register(
        BaseSchedulingBookingCreatedHandlerAnchor,
        BizAppsTasksSchedulingBookingHandler,
        BIZAPPS_TASKS_BOOKING_HANDLER_KEY,
        BIZAPPS_TASKS_BOOKING_HANDLER_PRIORITY,
    );
}

/**
 * Registers `BizAppsTasksSchedulingBookingHandler` with `MJGlobal.Instance.ClassFactory` under
 * `BaseSchedulingBookingCreatedHandler` (for direct MJ Core scheduling dispatch discovery) AND
 * registers `BizAppsTasksBookingCreatedBridge` into any explicit/legacy hook registry.
 */
export function RegisterBizAppsTasksBookingCreatedBridge(
    registry?: BookingHookRegistryLike,
): BizAppsTasksBookingCreatedBridge {
    ensureSchedulingHandlerClassFactoryRegistered();
    const bridge = CreateBizAppsTasksBookingCreatedBridge();
    if (registry) {
        registry.Register(bridge);
        return bridge;
    }
    const store = GetGlobalObjectStore();
    if (!store) return bridge;

    const live = store[BOOKING_HOOK_REGISTRY_GLOBAL_KEY];
    if (isBookingRegistryLike(live)) {
        live.Register(bridge);
        return bridge;
    }
    const pending =
        store[PENDING_BOOKING_HOOKS_GLOBAL_KEY] instanceof Map
            ? (store[PENDING_BOOKING_HOOKS_GLOBAL_KEY] as Map<string, SchedulingBookingHookContract>)
            : new Map<string, SchedulingBookingHookContract>();
    pending.set(bridge.HookKey, bridge);
    store[PENDING_BOOKING_HOOKS_GLOBAL_KEY] = pending;
    return bridge;
}
