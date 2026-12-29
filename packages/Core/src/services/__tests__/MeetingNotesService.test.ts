import { describe, expect, it } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import {
    MEETING_AGENDA_ITEM_ENTITY,
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_NOTE_ENTITY,
    MEETING_TRANSCRIPT_ENTITY,
    MEETING_TYPE_ENTITY,
} from '../../meetings/entity-names.js';
import { PEOPLE_ENTITY } from '../../meetings/person-user.js';
import { parseProposedTasks } from '../../meetings/proposed-tasks.js';
import {
    defaultMeetingNotesPromptRunner,
    MAX_MEETING_TRANSCRIPT_CHARS,
    MeetingNotesService,
} from '../MeetingNotesService.js';

const USER = { ID: 'user-ivy' } as unknown as UserInfo;
const PERSON_IVY = '11111111-1111-4111-8111-111111111111';
const PERSON_JUN = '22222222-2222-4222-8222-222222222222';
const MEETING_ID = '33333333-3333-4333-8333-333333333333';
const AGENDA_ITEM_ID = '44444444-4444-4444-8444-444444444444';

function buildFakeWorld() {
    const savedNotes = new Map<string, Record<string, unknown>>();
    const savedTasks: Array<Record<string, unknown>> = [];
    const savedLinks: Array<Record<string, unknown>> = [];
    const savedAssignments: Array<Record<string, unknown>> = [];
    let counter = 0;

    const provider = {
        Entities: [
            { ID: 'ent-meeting', Name: MEETING_ENTITY, ParentID: null },
            { ID: 'ent-item', Name: MEETING_AGENDA_ITEM_ENTITY, ParentID: null },
            { ID: 'ent-people', Name: PEOPLE_ENTITY, ParentID: null },
        ],
        GetEntityObject: async (entityName: string) => {
            if (entityName === MEETING_ENTITY) {
                return {
                    ID: MEETING_ID,
                    Name: 'Q4 Budget Review',
                    Description: 'Quarterly review',
                    StartsAt: new Date('2026-11-10T15:00:00Z'),
                    EndsAt: new Date('2026-11-10T16:00:00Z'),
                    TimeZone: 'America/Chicago',
                    TypeID: 'type-team',
                    OrganizerPersonID: PERSON_IVY,
                    Load: async (id: string) => id === MEETING_ID,
                };
            }
            if (entityName === MEETING_TYPE_ENTITY) {
                return {
                    ID: 'type-team',
                    NotesPromptID: 'prompt-custom-notes',
                    Load: async (id: string) => id === 'type-team',
                };
            }
            if (entityName === MEETING_NOTE_ENTITY) {
                const row: Record<string, unknown> = {
                    ID: '',
                    MeetingID: '',
                    AgendaItemID: null,
                    Kind: 'Summary',
                    Title: null,
                    Body: '',
                    Source: 'Manual',
                    Status: 'Draft',
                    AuthorPersonID: null,
                    AIPromptRunID: null,
                    ProposedTasks: null,
                    NewRecord() {
                        row.ID = `note-${++counter}`;
                    },
                    Load: async (id: string) => {
                        const existing = savedNotes.get(id);
                        if (!existing) return false;
                        const { Load: _l, Save: _s, NewRecord: _n, ...data } = existing;
                        Object.assign(row, data);
                        return true;
                    },
                    Save: async () => {
                        savedNotes.set(String(row.ID), { ...row });
                        return true;
                    },
                };
                return row;
            }
            if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                const row: Record<string, unknown> = {
                    ID: '',
                    NewRecord() {
                        row.ID = `task-${++counter}`;
                    },
                    Load: async (id: string) => {
                        const existing = savedTasks.find((t) => t.ID === id);
                        if (!existing) return false;
                        Object.assign(row, existing);
                        return true;
                    },
                    Save: async () => {
                        const idx = savedTasks.findIndex((t) => t.ID === row.ID);
                        if (idx >= 0) savedTasks[idx] = { ...row };
                        else savedTasks.push({ ...row });
                        return true;
                    },
                };
                return row;
            }
            if (entityName === 'MJ_BizApps_Tasks: Task Links') {
                const row: Record<string, unknown> = {
                    ID: '',
                    NewRecord() {
                        row.ID = `link-${++counter}`;
                    },
                    Save: async () => {
                        savedLinks.push({ ...row });
                        return true;
                    },
                };
                return row;
            }
            if (entityName === 'MJ_BizApps_Tasks: Task Assignments') {
                const row: Record<string, unknown> = {
                    ID: '',
                    NewRecord() {
                        row.ID = `assign-${++counter}`;
                    },
                    Save: async () => {
                        savedAssignments.push({ ...row });
                        return true;
                    },
                };
                return row;
            }
            throw new Error(`Unexpected entity ${entityName}`);
        },
        RunView: async (params: { EntityName: string }) => {
            if (params.EntityName === MEETING_AGENDA_ITEM_ENTITY) {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: AGENDA_ITEM_ID,
                            Sequence: 100,
                            Name: 'Variance Analysis',
                            Description: null,
                            Status: 'Done',
                            Outcome: 'Approved',
                        },
                    ],
                };
            }
            if (params.EntityName === MEETING_ATTENDEE_ENTITY) {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: 'att-1',
                            PersonID: PERSON_JUN,
                            Person: 'Jun Park',
                            DisplayName: 'Jun Park',
                            Email: 'jun@example.com',
                            Role: 'Required',
                            AttendanceStatus: 'Present',
                        },
                    ],
                };
            }
            if (params.EntityName === PEOPLE_ENTITY) {
                return { Success: true, Results: [{ ID: PERSON_IVY }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: 'task-type-action-item' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [] };
        },
    } as unknown as IMetadataProvider;

    return { provider, savedNotes, savedTasks, savedLinks, savedAssignments };
}

describe('MeetingNotesService', () => {
    it('drafts an AI note with ProposedTasks from a transcript using a stub prompt runner, then accepts and dismisses proposals', async () => {
        const world = buildFakeWorld();
        const service = new MeetingNotesService(world.provider);

        const note = await service.draftFromTranscript(
            MEETING_ID,
            'Ivy opened the review. Jun agreed to circulate the Q4 variance sheet by Friday.',
            USER,
            {
                promptRunner: async (ctx) => {
                    expect(ctx.promptId).toBe('prompt-custom-notes');
                    expect(ctx.agendaItems).toHaveLength(1);
                    expect(ctx.attendees).toHaveLength(1);
                    return {
                        title: 'Q4 Budget Review — AI Summary',
                        summary: 'Reviewed Q4 variance and agreed on follow-ups.',
                        promptRunId: 'run-99',
                        proposedTasks: [
                            {
                                id: 'prop-1',
                                title: 'Circulate Q4 variance sheet',
                                description: 'Send to all attendees',
                                assigneePersonId: PERSON_JUN,
                                assigneeName: 'Jun Park',
                                dueAt: '2026-11-14T17:00:00.000Z',
                                agendaItemId: AGENDA_ITEM_ID,
                            },
                            {
                                id: 'prop-2',
                                title: 'Schedule optional follow-up',
                            },
                        ],
                    };
                },
            },
        );

        expect(note.Source).toBe('AI');
        expect(note.Status).toBe('Draft');
        expect(note.AIPromptRunID).toBe('run-99');

        const initialProposals = parseProposedTasks(note.ProposedTasks);
        expect(initialProposals).toHaveLength(2);
        expect(initialProposals[0].id).toBe('proposal-1');
        expect(initialProposals[0].status).toBe('Pending');

        // Accept proposal-1 -> files an ACTION_ITEM task, links to the agenda item, assigns Jun, and records taskId
        const accepted = await service.acceptProposedTask(note.ID, 'proposal-1', USER);
        expect(accepted.task.Name).toBe('Circulate Q4 variance sheet');
        expect(accepted.task.TypeID).toBe('task-type-action-item');
        expect(accepted.proposal.status).toBe('Accepted');
        expect(accepted.proposal.taskId).toBe(accepted.task.ID);
        expect(world.savedLinks).toHaveLength(1);
        expect(world.savedLinks[0].EntityID).toBe('ent-item');
        expect(world.savedLinks[0].RecordID).toBe(AGENDA_ITEM_ID);
        expect(world.savedAssignments).toHaveLength(1);
        expect(world.savedAssignments[0].AssigneeRecordID).toBe(PERSON_JUN);

        // Dismiss proposal-2 -> marks Dismissed and files no task
        const dismissed = await service.dismissProposedTask(note.ID, 'proposal-2', USER);
        expect(dismissed.proposal.status).toBe('Dismissed');
        expect(dismissed.proposal.taskId).toBeNull();
        expect(world.savedTasks).toHaveLength(1);
    });

    it('surfaces AI execution failures instead of silently saving a regex fallback, and supports explicit defaultMeetingNotesPromptRunner in tests', async () => {
        const world = buildFakeWorld();
        const service = new MeetingNotesService(world.provider);

        await expect(
            service.draftFromTranscript(
                MEETING_ID,
                'Discussion went well.\nACTION: Jun Park to send updated slides\nTODO: Archive old deck',
                USER,
            ),
        ).rejects.toThrow(/No AI prompt runtime is available|Could not resolve AI prompt/);

        const note = await service.draftFromTranscript(
            MEETING_ID,
            'Discussion went well.\nACTION: Jun Park to send updated slides\nTODO: Archive old deck',
            USER,
            { promptRunner: defaultMeetingNotesPromptRunner },
        );
        const proposals = parseProposedTasks(note.ProposedTasks);
        expect(proposals).toHaveLength(2);
        expect(proposals[0].title).toBe('Jun Park to send updated slides');
        expect(proposals[0].assigneePersonId).toBe(PERSON_JUN);
    });

    it('chunks long transcripts, enforces D8 attendee/organizer gates, redacts attendee emails, and recovers from task.Save() failures or expired in-flight claims', async () => {
        const world = buildFakeWorld();
        const service = new MeetingNotesService(world.provider);

        // Long transcripts (> MAX_MEETING_TRANSCRIPT_CHARS) are chunked instead of rejected (Phase T2)
        const chunkedNote = await service.draftFromTranscript(
            MEETING_ID,
            'x'.repeat(MAX_MEETING_TRANSCRIPT_CHARS + 1),
            USER,
            { promptRunner: defaultMeetingNotesPromptRunner },
        );
        expect(chunkedNote.Body).toContain('### Part 1 of 2');
        expect(chunkedNote.Body).toContain('### Part 2 of 2');

        // Transcripts exceeding MaxMeetingTranscriptChunks * MaxMeetingTranscriptChars are rejected (ADV-4 runaway cap)
        await expect(
            service.draftFromTranscript(
                MEETING_ID,
                'x'.repeat(MAX_MEETING_TRANSCRIPT_CHARS * 10 + 1),
                USER,
                { promptRunner: defaultMeetingNotesPromptRunner },
            ),
        ).rejects.toThrow(/exceeds the maximum allowed total length/);

        // Attendee emails are redacted before reaching the prompt runner (Phase T1) and restored in saved output (ADV-6)
        let seenTranscript = '';
        let seenAttendeeEmails: Array<string | null | undefined> = [];
        const redactionNote = await service.draftFromTranscript(
            MEETING_ID,
            'Reach out to jun@example.com and outside@partner.org for follow-up.',
            USER,
            {
                promptRunner: async (ctx) => {
                    seenTranscript = ctx.transcript;
                    seenAttendeeEmails = ctx.attendees.map((a) => a.Email);
                    return {
                        summary: 'Follow up with [ATTENDEE_EMAIL_1] and [EMAIL_REDACTED_1].',
                        proposedTasks: [{ title: 'Email [ATTENDEE_EMAIL_1] slides' }],
                    };
                },
            },
        );
        expect(seenTranscript).not.toContain('jun@example.com');
        expect(seenTranscript).not.toContain('outside@partner.org');
        expect(seenTranscript).toContain('[ATTENDEE_EMAIL_1]');
        expect(seenTranscript).toContain('[EMAIL_REDACTED_1]');
        expect(seenAttendeeEmails).toContain('[ATTENDEE_EMAIL_1]');
        expect(redactionNote.Body).toContain('jun@example.com');
        expect(redactionNote.Body).toContain('outside@partner.org');
        expect(redactionNote.Body).not.toContain('[ATTENDEE_EMAIL_1]');
        expect(parseProposedTasks(redactionNote.ProposedTasks)[0].title).toContain('jun@example.com');

        // Non-organizer attendee may draft Private notes (D8) but is rejected for Shared notes
        const junUser = { ID: '44444444-4444-4444-8444-444444444444' } as unknown as UserInfo;
        const baseRunView = world.provider.RunView.bind(world.provider);
        (world.provider as unknown as { RunView: typeof world.provider.RunView }).RunView = async (params) => {
            if (params.EntityName === PEOPLE_ENTITY) {
                return { Success: true, Results: [{ ID: PERSON_JUN }] } as never;
            }
            return baseRunView(params);
        };
        const junPrivateNote = await service.draftFromTranscript(
            MEETING_ID,
            'ACTION: Jun Park to send updated slides',
            junUser,
            { promptRunner: defaultMeetingNotesPromptRunner },
        );
        expect(junPrivateNote.Scope).toBe('Private');
        expect(junPrivateNote.OwnerUserID).toBe(junUser.ID);

        await expect(
            service.draftFromTranscript(
                MEETING_ID,
                'ACTION: Jun Park to send updated slides',
                junUser,
                { scope: 'Shared', promptRunner: defaultMeetingNotesPromptRunner },
            ),
        ).rejects.toThrow(/Only the meeting organizer/);

        // Non-attendee is rejected even for Private notes
        const outsiderUser = { ID: '55555555-5555-4555-8555-555555555555' } as unknown as UserInfo;
        (world.provider as unknown as { RunView: typeof world.provider.RunView }).RunView = async (params) => {
            if (params.EntityName === PEOPLE_ENTITY) {
                return { Success: true, Results: [{ ID: '66666666-6666-4666-8666-666666666666' }] } as never;
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return { Success: true, Results: [] } as never;
            }
            return baseRunView(params);
        };
        await expect(
            service.draftFromTranscript(
                MEETING_ID,
                'ACTION: Outsider snooping',
                outsiderUser,
                { scope: 'Private', promptRunner: defaultMeetingNotesPromptRunner },
            ),
        ).rejects.toThrow(/Only a meeting attendee/);

        // Restore organizer RunView and verify task.Save() failure rolls back the in-flight claim
        (world.provider as unknown as { RunView: typeof world.provider.RunView }).RunView = baseRunView;
        const note = await service.draftFromTranscript(
            MEETING_ID,
            'ACTION: Jun Park to send updated slides',
            USER,
            { promptRunner: defaultMeetingNotesPromptRunner },
        );
        const proposals = parseProposedTasks(note.ProposedTasks);
        expect(proposals).toHaveLength(1);

        let failNextTaskSave = true;
        const baseGetEntityObject = world.provider.GetEntityObject.bind(world.provider);
        (world.provider as unknown as { GetEntityObject: typeof world.provider.GetEntityObject }).GetEntityObject = async (
            entityName: string,
            user?: UserInfo,
        ) => {
            const obj = await baseGetEntityObject(entityName, user);
            if (entityName === 'MJ_BizApps_Tasks: Tasks' && failNextTaskSave) {
                failNextTaskSave = false;
                (obj as unknown as { Save: () => Promise<boolean> }).Save = async () => {
                    throw new Error('simulated transient DB failure');
                };
            }
            return obj;
        };

        await expect(service.acceptProposedTask(note.ID, proposals[0].id, USER)).rejects.toThrow(
            /simulated transient DB failure/,
        );

        // Claim was rolled back on failure, so retrying succeeds cleanly
        const recovered = await service.acceptProposedTask(note.ID, proposals[0].id, USER);
        expect(recovered.proposal.status).toBe('Accepted');
        expect(recovered.proposal.taskId).toBe(recovered.task.ID);
    });

    it('reads primary linked core Transcript and executes RunAIPrompt when no transcript string is passed', async () => {
        const world = buildFakeWorld();
        const executeGqlCalls: Array<{ query: string; variables?: Record<string, unknown> }> = [];
        const baseRunView = (world.provider as unknown as { RunView: (p: { EntityName: string }) => Promise<{ Success: boolean; Results: unknown[] }> }).RunView;
        (world.provider as unknown as { RunView: (p: { EntityName: string }) => Promise<{ Success: boolean; Results: unknown[] }> }).RunView = async (
            params: { EntityName: string },
        ) => {
            if (params.EntityName === MEETING_TRANSCRIPT_ENTITY) {
                return { Success: true, Results: [{ TranscriptID: 'tr-1', IsPrimary: true }] };
            }
            if (params.EntityName === 'MJ: Transcripts') {
                return {
                    Success: true,
                    Results: [{ ID: 'tr-1', Title: 'Q4 Forecast', Status: 'Ready', ActiveTranscriptionRunID: 'run-1' }],
                };
            }
            if (params.EntityName === 'MJ: Transcript Segments') {
                return {
                    Success: true,
                    Results: [{ SpeakerLabel: 'Ivy', Text: 'Ivy and Jun reviewed the Q4 forecast.' }],
                };
            }
            return baseRunView(params);
        };
        (world.provider as unknown as { ExecuteGQL: (query: string, variables?: Record<string, unknown>) => Promise<Record<string, unknown>> }).ExecuteGQL =
            async (query: string, variables?: Record<string, unknown>) => {
                executeGqlCalls.push({ query, variables });
                if (query.includes('RunAIPrompt')) {
                    return {
                        RunAIPrompt: {
                            success: true,
                            promptRunId: 'ai-run-777',
                            parsedResult: {
                                title: 'Q4 Forecast Notes',
                                summary: '### Key Outcomes\n- Forecast approved.',
                                proposedTasks: [
                                    {
                                        id: 'ai-prop-1',
                                        title: 'Publish approved forecast',
                                        assigneePersonId: PERSON_JUN,
                                        assigneeName: 'Jun Park',
                                    },
                                ],
                            },
                        },
                    };
                }
                return {};
            };

        const service = new MeetingNotesService(world.provider);
        const note = await service.draftFromTranscript(MEETING_ID, null, USER);
        expect(note.Title).toBe('Q4 Forecast Notes');
        expect(note.AIPromptRunID).toBe('ai-run-777');
        expect(note.Scope).toBe('Private');
        expect(note.OwnerUserID).toBe(USER.ID);
        expect(note.TranscriptID).toBe('tr-1');
        expect(executeGqlCalls).toHaveLength(1);
        const proposals = parseProposedTasks(note.ProposedTasks);
        expect(proposals).toHaveLength(1);
        expect(proposals[0].title).toBe('Publish approved forecast');

        // Idempotent accept: calling acceptProposedTask twice returns the same task without creating a duplicate
        const firstAccept = await service.acceptProposedTask(note.ID, 'proposal-1', USER);
        const secondAccept = await service.acceptProposedTask(note.ID, 'proposal-1', USER);
        expect(secondAccept.task.ID).toBe(firstAccept.task.ID);
        expect(world.savedTasks).toHaveLength(1);
    });

    it('drops non-attendee assigneePersonId and non-meeting agendaItemId, overrides assigneeName from the attendee list, and recovers from partial link/assignment or final note save failure without duplicating the task', async () => {
        const world = buildFakeWorld();
        const service = new MeetingNotesService(world.provider);

        const note = await service.draftFromTranscript(MEETING_ID, 'Transcript text', USER, {
            promptRunner: async () => ({
                summary: 'Summary',
                proposedTasks: [
                    {
                        id: 'dup-id',
                        title: 'Task with spoofed display name',
                        assigneePersonId: PERSON_JUN,
                        assigneeName: 'Spoofed Stranger Name',
                        dueAt: '2026-11-20',
                        agendaItemId: AGENDA_ITEM_ID,
                    },
                    {
                        id: 'dup-id',
                        title: 'Task with outsider person and foreign agenda item',
                        assigneePersonId: '99999999-9999-4999-8999-999999999999',
                        assigneeName: 'Outsider',
                        agendaItemId: '88888888-8888-4888-8888-888888888888',
                    },
                ],
            }),
        });

        const proposals = parseProposedTasks(note.ProposedTasks);
        expect(proposals.map((p) => p.id)).toEqual(['proposal-1', 'proposal-2']);
        expect(proposals[0].assigneePersonId).toBe(PERSON_JUN);
        expect(proposals[0].assigneeName).toBe('Jun Park');
        expect(proposals[0].agendaItemId).toBe(AGENDA_ITEM_ID);
        expect(proposals[1].assigneePersonId).toBeNull();
        expect(proposals[1].assigneeName).toBeNull();
        expect(proposals[1].agendaItemId).toBeNull();

        // Simulate a TaskAssignment save failure after Task and TaskLink have already been saved
        let failNextAssignment = true;
        const baseGetEntityObject = world.provider.GetEntityObject.bind(world.provider);
        (world.provider as unknown as { GetEntityObject: typeof world.provider.GetEntityObject }).GetEntityObject = async (
            entityName: string,
            user?: UserInfo,
        ) => {
            const obj = await baseGetEntityObject(entityName, user);
            if (entityName === 'MJ_BizApps_Tasks: Task Assignments' && failNextAssignment) {
                failNextAssignment = false;
                (obj as unknown as { Save: () => Promise<boolean> }).Save = async () => false;
            }
            return obj;
        };

        await expect(service.acceptProposedTask(note.ID, 'proposal-1', USER)).rejects.toThrow(
            /The task assignment was not saved/,
        );
        expect(world.savedTasks).toHaveLength(1);
        expect(world.savedLinks).toHaveLength(1);
        expect(world.savedAssignments).toHaveLength(0);

        // Immediate retry without waiting 60s: the catch block released the active lock window while keeping the pre-assigned task ID,
        // so retrying immediately reuses the pre-assigned task ID, skips the already-saved link, creates the missing assignment, and finalizes!
        const baseRunView = world.provider.RunView.bind(world.provider);
        (world.provider as unknown as { RunView: typeof world.provider.RunView }).RunView = async (params) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: world.savedLinks } as never;
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: world.savedAssignments } as never;
            }
            return baseRunView(params);
        };

        const retried = await service.acceptProposedTask(note.ID, 'proposal-1', USER);
        expect(retried.proposal.status).toBe('Accepted');
        expect(retried.proposal.taskId).toBe(world.savedTasks[0].ID);
        expect(world.savedTasks).toHaveLength(1);
        expect(world.savedLinks).toHaveLength(1);
        expect(world.savedAssignments).toHaveLength(1);
        // Date-only '2026-11-20' is parsed at 17:00 UTC so Americas time zones keep the same calendar day
        expect((world.savedTasks[0].DueAt as Date).toISOString()).toBe('2026-11-20T17:00:00.000Z');
    });
});

