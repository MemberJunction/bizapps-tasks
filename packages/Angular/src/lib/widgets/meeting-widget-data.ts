import { GuidLiteral, MEETING_AGENDA_ITEM_ENTITY, MEETING_ATTENDEE_ENTITY, MEETING_ENTITY } from '@mj-biz-apps/tasks-core';
import type { AgendaItemModel, FollowUpModel, MeetingRow, ResponseStatus } from '@mj-biz-apps/tasks-ng-widgets';
import { PEOPLE_ENTITY, ResolveCurrentPersonID } from '../current-person';
import { MeetingData, MEETING_FIELDS, AGENDA_FIELDS, type AgendaRecordRow, type MeetingRecordRow } from '../meetings/meeting-data';
import { TASKS_ENTITY_NAME } from '../role-assignees';
import { RelatedRows, AssigneesByTask } from './task-widget-data';
import { IdFilters, WidgetReader } from './widget-reader';

interface FollowUpTask {
    ID: string;
    Name: string;
    Status: string;
    Priority: string;
    DueAt: string | null;
    AssignmentsCount: number;
}

interface Invitation {
    MeetingID: string;
    ResponseStatus: ResponseStatus;
}

/** Deduplicate organizers who also have an attendee row across the chunked reads. */
async function myMeetings<T extends Pick<MeetingRecordRow, 'ID'>>(reader: WidgetReader, window: string, fields: string[]) {
    reader.Require(MEETING_ENTITY);
    const person = reader.CanRead(PEOPLE_ENTITY) ? await ResolveCurrentPersonID(reader.User, reader.Provider) : null;
    const personId = person ? GuidLiteral(person, 'Person') : null;
    const userId = GuidLiteral(reader.User.ID, 'User');
    const invitations = reader.CanRead(MEETING_ATTENDEE_ENTITY)
        ? await reader.Rows<Invitation>(MEETING_ATTENDEE_ENTITY, ['MeetingID', 'ResponseStatus'],
            ['UserID = ' + userId + (personId ? ' OR PersonID = ' + personId : '')])
        : [];
    const responses = new Map(invitations.map(row => [row.MeetingID.toLowerCase(), row.ResponseStatus]));
    const filters = IdFilters('ID', [...responses.keys()]);
    if (personId) filters.push('OrganizerPersonID = ' + personId);
    const meetings = await reader.Rows<T>(MEETING_ENTITY, fields,
        filters.map(filter => filter + ' AND ' + window));
    const unique = new Map(meetings.map(row => [row.ID.toLowerCase(), row]));
    return { meetings: [...unique.values()], responses, person };
}

export async function UpcomingMeetings(reader: WidgetReader): Promise<MeetingRow[] | null> {
    const window = "Status IN ('Scheduled','InProgress') AND EndsAt >= '" + new Date().toISOString() + "'";
    const { meetings, responses, person } = await myMeetings<MeetingRecordRow>(reader, window, MEETING_FIELDS);
    const rows = meetings.map(row => MeetingData.ListRow(row, person, responses.get(row.ID.toLowerCase())))
        .filter(row => row.isMine || row.myResponse !== 'Declined')
        .sort((a, b) => a.startsAt.getTime() - b.startsAt.getTime());
    return rows.length ? rows : null;
}

function linkFilters(reader: WidgetReader, name: string, ids: string[]): string[] {
    const entity = reader.Provider.EntityByName(name);
    if (!entity) return [];
    const clause = 'EntityID = ' + GuidLiteral(entity.ID, 'Entity') + ' AND ';
    return IdFilters('RecordUUID', ids).map(filter => clause + filter);
}

/** Batch across the entire window instead of loading a detail page per meeting. */
export async function MeetingFollowUps(reader: WidgetReader): Promise<FollowUpModel[] | null> {
    const now = new Date();
    const since = new Date(now);
    since.setDate(since.getDate() - 30);
    const window = "Status <> 'Cancelled' AND StartsAt <= '" + now.toISOString() + "' AND EndsAt >= '" + since.toISOString() + "'";
    const { meetings } = await myMeetings(reader, window, ['ID']);
    if (!meetings.length) return null;
    const ids = meetings.map(row => row.ID);
    const agenda = reader.CanRead(MEETING_AGENDA_ITEM_ENTITY)
        ? await reader.Rows<{ ID: string }>(MEETING_AGENDA_ITEM_ENTITY, ['ID'], IdFilters('MeetingID', ids)) : [];
    const links = await reader.Rows<{ TaskID: string }>('MJ_BizApps_Tasks: Task Links', ['TaskID'], [
        ...linkFilters(reader, MEETING_ENTITY, ids),
        ...linkFilters(reader, MEETING_AGENDA_ITEM_ENTITY, agenda.map(item => item.ID)),
    ]);
    const filters = IdFilters('ID', links.map(link => link.TaskID));
    const tasks = await reader.Rows<FollowUpTask>(
        TASKS_ENTITY_NAME, ['ID', 'Name', 'Status', 'Priority', 'DueAt', 'AssignmentsCount'],
        filters.map(filter => filter + " AND Status NOT IN ('Completed','Cancelled')"));
    if (!tasks.length) return null;
    const { Assignments } = await RelatedRows(reader, tasks.map(task => task.ID), 'assignments');
    const names = await AssigneesByTask(reader, Assignments);
    const rows = tasks.map(task => ({
        id: task.ID, name: task.Name, status: task.Status, priority: task.Priority,
        dueAt: task.DueAt ? new Date(task.DueAt) : null, agendaItemId: null,
        assigneeNames: names.get(task.ID.toLowerCase())?.map(person => person.DisplayName)
            ?? (task.AssignmentsCount ? ['Assigned'] : []),
    }));
    return rows.sort((a, b) => (a.dueAt?.getTime() ?? Infinity) - (b.dueAt?.getTime() ?? Infinity));
}

export interface MeetingPreview {
    meeting: MeetingRow;
    agenda: AgendaItemModel[] | null;
    minutes: number;
}

/** Only the next meeting needs an agenda. Restricted viewers still get the meeting card. */
export async function NextMeeting(reader: WidgetReader): Promise<MeetingPreview | null> {
    const meeting = (await UpcomingMeetings(reader))?.[0];
    if (!meeting) return null;
    const agenda = reader.CanRead(MEETING_AGENDA_ITEM_ENTITY)
        ? MeetingData.AgendaRows(await reader.Rows<AgendaRecordRow>(MEETING_AGENDA_ITEM_ENTITY, AGENDA_FIELDS,
            IdFilters('MeetingID', [meeting.id]))) : null;
    const minutes = Math.round((meeting.endsAt.getTime() - meeting.startsAt.getTime()) / 60000);
    return { meeting, agenda, minutes };
}
