import { LogError, RunView, type UserInfo } from '@memberjunction/core';
import { BaseNotetaker, type INotetakerDependencies, type NotetakerDomainContext } from '@memberjunction/ai-agents';
import type { MJNotetakerNoteEntity, MJNotetakerSessionEntity } from '@memberjunction/core-entities';
import { EscapeSQLString, IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import {
    ChiefOfStaffWakeRegistry,
    COS_MEETINGS_TRANSCRIPT_WORKSTREAM_KEY,
    ensureCallerMayProcessMeetingTranscript,
    entityFailure,
    PEOPLE_ENTITY_NAME,
    personIdForUser,
    TasksLimitsResolver,
} from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksMeetingAgendaItemEntity,
    mjBizAppsTasksMeetingAttendeeEntity,
    mjBizAppsTasksMeetingEntity,
    mjBizAppsTasksMeetingNoteEntity,
    mjBizAppsTasksMeetingTranscriptEntity,
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskLinkEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    MEETING_AGENDA_ITEMS_ENTITY,
    MEETING_ATTENDEES_ENTITY,
    MEETING_NOTES_ENTITY,
    MEETING_TRANSCRIPTS_ENTITY,
    MEETINGS_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASK_LINKS_ENTITY,
    TASKS_ENTITY,
} from '../custom/action-helpers.js';

/** Marker appended to mirrored `MeetingNote.Body` so re-enhancement only updates notes created by the same Notetaker session (`ADV-2`). */
export function BuildNotetakerMirrorMarker(sessionId: string): string {
    return `<!-- mj-notetaker-session:${sessionId.toLowerCase()} -->`;
}

/**
 * BizApps Tasks Notetaker plugin (`Master Plan §8`, Wave 7).
 *
 * Inherits the entire capture, disclosure, dual-track `MJOPUS1` assembly, retention purge,
 * email-redacted note enhancement, and MJ Doc publishing lifecycle from MJ Core's {@link BaseNotetaker},
 * overriding only the 4 narrow domain hooks for `MJ_BizApps_Tasks: Meetings`:
 * - `resolveDomainContext`: enforces D8 authorization and supplies meeting agenda, redacted attendee hints, and meeting-scoped open tasks.
 * - `afterSessionTranscribed`: links `TranscriptID` + `NotetakerSessionID` via `MeetingTranscript`.
 * - `afterNotesGenerated`: mirrors enhanced notes to a private `MeetingNote` row scoped to this session without touching unrelated AI drafts.
 * - `afterSessionCompleted`: dispatches a Chief of Staff `meetings-transcript` wake with canonical payload keys.
 */
@RegisterClass(BaseNotetaker, 'TaskMeetingNotetaker')
export class TaskMeetingNotetaker extends BaseNotetaker {
    constructor(deps: INotetakerDependencies = {}) {
        super(deps);
    }

    /** Resolves Tasks meeting ID if this session is hosted on `MJ_BizApps_Tasks: Meetings`, else `null`. */
    private resolveHostedMeetingId(session: MJNotetakerSessionEntity): string | null {
        if (!session.HostEntityID || !session.HostRecordID || !IsValidUUID(session.HostRecordID)) {
            return null;
        }
        const meetingEntity = this.provider.Entities.find(
            (e) => e.Name.toLowerCase() === MEETINGS_ENTITY.toLowerCase(),
        );
        if (!meetingEntity || !UUIDsEqual(meetingEntity.ID, session.HostEntityID)) {
            return null;
        }
        return session.HostRecordID;
    }

    /** Loads the hosted meeting and checks D8 authorization, returning `null` if unavailable or unauthorized. */
    private async loadAuthorizedHostedMeeting(
        session: MJNotetakerSessionEntity,
        contextUser: UserInfo,
    ): Promise<{ Meeting: mjBizAppsTasksMeetingEntity; CallerPersonID: string | null } | null> {
        const meetingId = this.resolveHostedMeetingId(session);
        if (!meetingId) {
            return null;
        }
        const meeting = await this.provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETINGS_ENTITY, contextUser);
        if (!(await meeting.Load(meetingId))) {
            return null;
        }
        const callerPersonId = await personIdForUser(this.provider, contextUser);
        try {
            await ensureCallerMayProcessMeetingTranscript(
                this.provider,
                meeting,
                contextUser,
                callerPersonId,
                'Private',
            );
        } catch {
            return null;
        }
        return { Meeting: meeting, CallerPersonID: callerPersonId };
    }

    protected override async resolveDomainContext(
        session: MJNotetakerSessionEntity,
        contextUser: UserInfo,
    ): Promise<NotetakerDomainContext> {
        // ADV-3: Enforce D8 meeting access BEFORE injecting any agenda, attendees, or tasks into the LLM prompt
        const auth = await this.loadAuthorizedHostedMeeting(session, contextUser);
        if (!auth) {
            return {};
        }
        const meeting = auth.Meeting;
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const meetingEntity = this.provider.Entities.find(
            (e) => e.Name.toLowerCase() === MEETINGS_ENTITY.toLowerCase(),
        );
        const peopleEntity = this.provider.Entities.find(
            (e) => e.Name.toLowerCase() === PEOPLE_ENTITY_NAME.toLowerCase(),
        );

        const [agendaRes, attendeesRes, taskLinksRes] = await Promise.all([
            rv.RunView<Pick<mjBizAppsTasksMeetingAgendaItemEntity, 'Name' | 'Description'>>(
                {
                    EntityName: MEETING_AGENDA_ITEMS_ENTITY,
                    ExtraFilter: `MeetingID = '${EscapeSQLString(meeting.ID)}'`,
                    Fields: ['Name', 'Description'],
                    OrderBy: 'Sequence ASC',
                    MaxRows: limits.ResourceGuards.StandardListMaxRows,
                    ResultType: 'simple',
                },
                contextUser,
            ),
            rv.RunView<Pick<mjBizAppsTasksMeetingAttendeeEntity, 'PersonID' | 'DisplayName' | 'Role'>>(
                {
                    EntityName: MEETING_ATTENDEES_ENTITY,
                    ExtraFilter: `MeetingID = '${EscapeSQLString(meeting.ID)}'`,
                    Fields: ['PersonID', 'DisplayName', 'Role'],
                    MaxRows: limits.ResourceGuards.StandardListMaxRows,
                    ResultType: 'simple',
                },
                contextUser,
            ),
            meetingEntity
                ? rv.RunView<Pick<mjBizAppsTasksTaskLinkEntity, 'TaskID'>>(
                      {
                          EntityName: TASK_LINKS_ENTITY,
                          ExtraFilter:
                              `EntityID = '${EscapeSQLString(meetingEntity.ID)}' ` +
                              `AND RecordID = '${EscapeSQLString(meeting.ID)}'`,
                          Fields: ['TaskID'],
                          MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                          ResultType: 'simple',
                      },
                      contextUser,
                  )
                : Promise.resolve({ Success: true, Results: [] as Array<Pick<mjBizAppsTasksTaskLinkEntity, 'TaskID'>>, ErrorMessage: '' }),
        ]);

        if (agendaRes && !agendaRes.Success) {
            LogError(`TaskMeetingNotetaker: agenda lookup failed for meeting '${meeting.ID}': ${agendaRes.ErrorMessage}`);
        }
        if (attendeesRes && !attendeesRes.Success) {
            LogError(`TaskMeetingNotetaker: attendee lookup failed for meeting '${meeting.ID}': ${attendeesRes.ErrorMessage}`);
        }
        if (taskLinksRes && !taskLinksRes.Success) {
            LogError(`TaskMeetingNotetaker: task-link lookup failed for meeting '${meeting.ID}': ${taskLinksRes.ErrorMessage}`);
        }

        const agendaItems = (agendaRes?.Success ? (agendaRes.Results ?? []) : [])
            .map((a) => (a.Name ?? '').trim())
            .filter(Boolean);
        const attendeeRows = attendeesRes?.Success ? (attendeesRes.Results ?? []) : [];

        // ADV-3: Never include raw Email addresses in ParticipantHints (emails must not bypass redaction)
        const participantHints: Array<{ DisplayName: string; Email: null; Role: string | null }> = [];
        const attendeePersonIds: string[] = [];
        for (const row of attendeeRows) {
            const name = (row.DisplayName ?? '').trim();
            if (name) {
                participantHints.push({
                    DisplayName: name,
                    Email: null,
                    Role: row.Role ?? null,
                });
            }
            if (row.PersonID && IsValidUUID(row.PersonID)) {
                attendeePersonIds.push(row.PersonID);
            }
        }

        // ADV-3 & ADV-13: Scope open tasks strictly to tasks linked to this meeting or assigned to its attendees
        const candidateTaskIds = new Set<string>();
        for (const link of taskLinksRes?.Success ? (taskLinksRes.Results ?? []) : []) {
            if (link.TaskID && IsValidUUID(link.TaskID)) {
                candidateTaskIds.add(link.TaskID);
            }
        }
        if (attendeePersonIds.length > 0) {
            const inPeople = attendeePersonIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
            const entityClause = peopleEntity ? `AssigneeEntityID = '${EscapeSQLString(peopleEntity.ID)}' AND ` : '';
            const assignRes = await rv.RunView<Pick<mjBizAppsTasksTaskAssignmentEntity, 'TaskID'>>(
                {
                    EntityName: TASK_ASSIGNMENTS_ENTITY,
                    ExtraFilter: `${entityClause}AssigneeRecordID IN (${inPeople})`,
                    Fields: ['TaskID'],
                    MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                    ResultType: 'simple',
                },
                contextUser,
            );
            if (assignRes && !assignRes.Success) {
                LogError(`TaskMeetingNotetaker: task-assignment lookup failed for meeting '${meeting.ID}': ${assignRes.ErrorMessage}`);
            }
            for (const row of assignRes?.Success ? (assignRes.Results ?? []) : []) {
                if (row.TaskID && IsValidUUID(row.TaskID)) {
                    candidateTaskIds.add(row.TaskID);
                }
            }
        }

        const openTaskTitles: string[] = [];
        if (candidateTaskIds.size > 0) {
            const boundedTaskIds = Array.from(candidateTaskIds).slice(0, limits.ResourceGuards.CandidateLookupMaxRows);
            const inTasks = boundedTaskIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
            const tasksRes = await rv.RunView<Pick<mjBizAppsTasksTaskEntity, 'ID' | 'Name' | 'Status'>>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: `ID IN (${inTasks}) AND Status IN ('Open', 'InProgress', 'Blocked')`,
                    Fields: ['ID', 'Name', 'Status'],
                    OrderBy: '__mj_UpdatedAt DESC',
                    MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                    ResultType: 'simple',
                },
                contextUser,
            );
            if (tasksRes && !tasksRes.Success) {
                LogError(`TaskMeetingNotetaker: open-task lookup failed for meeting '${meeting.ID}': ${tasksRes.ErrorMessage}`);
            }
            for (const t of tasksRes?.Success ? (tasksRes.Results ?? []) : []) {
                const name = (t.Name ?? '').trim();
                if (name) {
                    openTaskTitles.push(`[${t.Status}] ${name}`);
                }
            }
        }

        const sections: string[] = [`Meeting: ${meeting.Name ?? meeting.ID}`];
        if (agendaItems.length > 0) {
            sections.push(`Agenda:\n- ${agendaItems.join('\n- ')}`);
        }
        if (openTaskTitles.length > 0) {
            sections.push(`Related Open Tasks:\n- ${openTaskTitles.join('\n- ')}`);
        }

        return {
            DomainLabel: 'BizApps Tasks Meeting',
            AdditionalPromptContext: sections.join('\n\n'),
            ParticipantHints: participantHints,
        };
    }

    protected override async afterSessionTranscribed(
        session: MJNotetakerSessionEntity,
        transcriptId: string,
        contextUser: UserInfo,
    ): Promise<void> {
        if (!IsValidUUID(transcriptId)) {
            return;
        }
        const auth = await this.loadAuthorizedHostedMeeting(session, contextUser);
        if (!auth) {
            return;
        }
        const meeting = auth.Meeting;

        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const existingRes = await rv.RunView<mjBizAppsTasksMeetingTranscriptEntity>(
            {
                EntityName: MEETING_TRANSCRIPTS_ENTITY,
                ExtraFilter: `MeetingID = '${EscapeSQLString(meeting.ID)}'`,
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'entity_object',
            },
            contextUser,
        );
        if (!existingRes?.Success) {
            LogError(
                `TaskMeetingNotetaker: failed to query MeetingTranscript links for meeting '${meeting.ID}': ${existingRes?.ErrorMessage ?? 'unknown error'}`,
            );
            return;
        }
        const rows = existingRes.Results ?? [];
        const match = rows.find((r) => UUIDsEqual(r.TranscriptID, transcriptId));
        if (match) {
            if (!match.NotetakerSessionID || !UUIDsEqual(match.NotetakerSessionID, session.ID)) {
                match.NotetakerSessionID = session.ID;
                if (!(await match.Save())) {
                    LogError(
                        `TaskMeetingNotetaker: failed to stamp NotetakerSessionID on MeetingTranscript '${match.ID}': ${entityFailure(match)}`,
                    );
                }
            }
            return;
        }

        const hasPrimary = rows.some((r) => Boolean(r.IsPrimary));
        const link = await this.provider.GetEntityObject<mjBizAppsTasksMeetingTranscriptEntity>(
            MEETING_TRANSCRIPTS_ENTITY,
            contextUser,
        );
        link.NewRecord();
        link.MeetingID = meeting.ID;
        link.TranscriptID = transcriptId;
        link.NotetakerSessionID = session.ID;
        link.IsPrimary = !hasPrimary;
        link.LinkedByUserID = contextUser.ID;
        link.LinkedAt = this.now();
        if (!(await link.Save())) {
            LogError(
                `TaskMeetingNotetaker: failed to create MeetingTranscript link for meeting '${meeting.ID}': ${entityFailure(link)}`,
            );
        }
    }

    protected override async afterNotesGenerated(
        session: MJNotetakerSessionEntity,
        note: MJNotetakerNoteEntity,
        contextUser: UserInfo,
    ): Promise<void> {
        // ADV-4: Never throw out of post-commit hook and fail an already-Committed GenerateEnhancedNotes call
        try {
            const auth = await this.loadAuthorizedHostedMeeting(session, contextUser);
            if (!auth) {
                return;
            }
            const meeting = auth.Meeting;
            const marker = BuildNotetakerMirrorMarker(session.ID);

            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const rv = RunView.FromMetadataProvider(this.provider);
            const transcriptClause =
                session.TranscriptID && IsValidUUID(session.TranscriptID)
                    ? `AND TranscriptID = '${EscapeSQLString(session.TranscriptID)}' `
                    : '';
            const existingRes = await rv.RunView<mjBizAppsTasksMeetingNoteEntity>(
                {
                    EntityName: MEETING_NOTES_ENTITY,
                    ExtraFilter:
                        `MeetingID = '${EscapeSQLString(meeting.ID)}' ` +
                        `AND Scope = 'Private' ` +
                        `AND Source = 'AI' ` +
                        `AND Kind = 'Summary' ` +
                        `AND Status = 'Draft' ` +
                        `AND AgendaItemID IS NULL ` +
                        transcriptClause +
                        `AND OwnerUserID = '${EscapeSQLString(contextUser.ID)}'`,
                    OrderBy: '__mj_CreatedAt DESC',
                    MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                    ResultType: 'entity_object',
                },
                contextUser,
            );
            if (!existingRes?.Success) {
                LogError(
                    `TaskMeetingNotetaker: failed to query existing MeetingNotes for meeting '${meeting.ID}': ${existingRes?.ErrorMessage ?? 'unknown error'}`,
                );
                return;
            }

            // ADV-2: Match ONLY a draft row provably created by THIS notetaker session; never overwrite unrelated ProcessMeetingTranscript drafts
            const ownedMirror = (existingRes.Results ?? []).find(
                (row) => typeof row.Body === 'string' && row.Body.includes(marker),
            );

            let targetNote: mjBizAppsTasksMeetingNoteEntity;
            if (ownedMirror) {
                targetNote = ownedMirror;
            } else {
                targetNote = await this.provider.GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(
                    MEETING_NOTES_ENTITY,
                    contextUser,
                );
                targetNote.NewRecord();
                targetNote.MeetingID = meeting.ID;
                targetNote.Kind = 'Summary';
                targetNote.Scope = 'Private';
                targetNote.Source = 'AI';
                targetNote.Status = 'Draft';
                targetNote.OwnerUserID = contextUser.ID;
                targetNote.AuthorPersonID = auth.CallerPersonID ?? null;
            }

            const bodyWithMarker = note.MarkdownBody.includes(marker)
                ? note.MarkdownBody
                : `${note.MarkdownBody}\n\n${marker}`;
            targetNote.Title = note.Title ?? session.Title ?? meeting.Name ?? 'Meeting Notes';
            targetNote.Body = bodyWithMarker;
            targetNote.TranscriptID = session.TranscriptID ?? null;
            targetNote.AIPromptRunID = note.AIPromptRunID ?? null;
            if (!(await targetNote.Save())) {
                LogError(
                    `TaskMeetingNotetaker: failed to mirror NotetakerNote '${note.ID}' into MeetingNote for meeting '${meeting.ID}': ${entityFailure(targetNote)}`,
                );
            }
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`TaskMeetingNotetaker.afterNotesGenerated error for session '${session.ID}': ${msg}`);
        }
    }

    protected override async afterSessionCompleted(
        session: MJNotetakerSessionEntity,
        note: MJNotetakerNoteEntity,
        contextUser: UserInfo,
    ): Promise<void> {
        // ADV-4 & ADV-6: Isolate wake dispatch and align resumeState keys with canonical meetings-transcript workstream
        try {
            const meetingId = this.resolveHostedMeetingId(session);
            if (!meetingId) {
                return;
            }

            await ChiefOfStaffWakeRegistry.Instance.Dispatch({
                targetUserID: session.OwnerUserID,
                workstreamKey: COS_MEETINGS_TRANSCRIPT_WORKSTREAM_KEY,
                wakeReason: `Notetaker completed enhanced notes for meeting '${session.Title ?? meetingId}'`,
                resumeState: {
                    eventType: 'NotetakerNotesCompleted',
                    meetingID: meetingId,
                    meetingName: session.Title ?? null,
                    noteID: note.ID,
                    transcriptID: session.TranscriptID ?? null,
                    notetakerSessionID: session.ID,
                },
                actingUser: contextUser,
                metadataProvider: this.provider,
            });
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`TaskMeetingNotetaker.afterSessionCompleted wake error for session '${session.ID}': ${msg}`);
        }
    }
}
