import { RunView, WellKnownUserSource, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { EscapeSQLString, IsValidUUID, UUIDsEqual } from '@memberjunction/global';
import type { mjBizAppsTasksMeetingEntity, mjBizAppsTasksMeetingNoteEntity } from '@mj-biz-apps/tasks-entities';
import { MEETING_ATTENDEE_ENTITY, MEETING_ENTITY } from './entity-names.js';
import { TasksLimitsResolver } from '../config/TasksLimits.js';

export const UI_ROLE = 'UI';

/**
 * Whether the caller may change every meeting, not only their own (the meetings plan, § 3): they hold a role other than
 * UI that may update Meetings. The UI role is what every signed-in person holds; once unfiltered Developer and
 * Integration grants are removed (D5), only explicit meetings administrator roles satisfy this check.
 */
export function callerAdministersMeetings(provider: IMetadataProvider, user: UserInfo): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    if (WellKnownUserSource.Instance.IsSystemUser(user) || user.Type?.trim().toLowerCase() === 'owner') {
        return true;
    }
    const meetings = (provider.Entities ?? []).find((entity) => entity.Name === MEETING_ENTITY);
    if (!meetings) return false;
    const uiRoleIds = new Set((provider.Roles ?? []).filter((role) => role.Name === UI_ROLE).map((role) => role.ID.toUpperCase()));
    const updating = new Set(
        (meetings.Permissions ?? []).filter((permission) => permission.CanUpdate && !uiRoleIds.has((permission.RoleID ?? '').toUpperCase())).map((permission) => (permission.RoleID ?? '').toUpperCase()),
    );
    return (user.UserRoles ?? []).some((userRole) => updating.has((userRole.RoleID ?? '').toUpperCase()));
}

/** Whether the caller is the meeting's organizer: their Person is the organizer's. */
export function callerIsOrganizer(callerPersonId: string | null, organizerPersonId: string | null | undefined): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    return !!callerPersonId && !!organizerPersonId && callerPersonId.toLowerCase() === organizerPersonId.toLowerCase();
}

/**
 * Returns true if `user` (or `callerPersonId`) is listed as an attendee on `meetingId`.
 * Fails closed (`false`) if `meetingId` is invalid or the query does not succeed.
 */
export async function callerIsMeetingAttendee(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    provider: IMetadataProvider,
    meetingId: string,
    user: UserInfo,
    callerPersonId: string | null,
): Promise<boolean> {
    if (!IsValidUUID(meetingId)) return false;
    const clauses: string[] = [];
    if (IsValidUUID(user.ID)) {
        clauses.push(`UserID = '${EscapeSQLString(user.ID)}'`);
    }
    if (callerPersonId && IsValidUUID(callerPersonId)) {
        clauses.push(`PersonID = '${EscapeSQLString(callerPersonId)}'`);
    }
    if (clauses.length === 0) return false;

    const rv = RunView.FromMetadataProvider(provider);
    const res = await rv.RunView<{ ID: string; UserID?: string | null; PersonID?: string | null }>(
        {
            EntityName: MEETING_ATTENDEE_ENTITY,
            ExtraFilter: `MeetingID = '${EscapeSQLString(meetingId)}' AND (${clauses.join(' OR ')})`,
            Fields: ['ID', 'UserID', 'PersonID'],
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
            ResultType: 'simple',
        },
        user,
    );
    if (!res?.Success || !Array.isArray(res.Results) || res.Results.length === 0) {
        return false;
    }
    return res.Results.some(
        (row) =>
            (row.UserID && UUIDsEqual(row.UserID, user.ID)) ||
            (callerPersonId && row.PersonID && UUIDsEqual(row.PersonID, callerPersonId)),
    );
}

/**
 * Evaluates D8 transcript-processing & AI note drafting authorization:
 * - `'Shared'` notes require the meeting organizer or a meetings administrator.
 * - `'Private'` notes (default) may be drafted by any meeting attendee, the organizer, or a meetings administrator.
 * - Non-attendees are always denied before any transcript retrieval, LLM call, or persistence.
 */
export async function ensureCallerMayProcessMeetingTranscript(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    provider: IMetadataProvider,
    meeting: Pick<mjBizAppsTasksMeetingEntity, 'ID' | 'OrganizerPersonID'>,
    user: UserInfo,
    callerPersonId: string | null,
    scope: mjBizAppsTasksMeetingNoteEntity['Scope'],
): Promise<void> {
    if (callerAdministersMeetings(provider, user)) {
        return;
    }
    if (callerIsOrganizer(callerPersonId, meeting.OrganizerPersonID)) {
        return;
    }
    if (scope === 'Shared') {
        throw new Error('Only the meeting organizer or a meetings administrator can draft shared AI meeting notes.');
    }
    const isAttendee = await callerIsMeetingAttendee(provider, meeting.ID, user, callerPersonId);
    if (!isAttendee) {
        throw new Error('Only a meeting attendee, organizer, or meetings administrator can process this meeting transcript.');
    }
}
