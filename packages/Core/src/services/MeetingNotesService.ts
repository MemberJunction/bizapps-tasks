import { Metadata, RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import type {
    mjBizAppsTasksMeetingAgendaItemEntity,
    mjBizAppsTasksMeetingAttendeeEntity,
    mjBizAppsTasksMeetingEntity,
    mjBizAppsTasksMeetingNoteEntity,
    mjBizAppsTasksMeetingTypeEntity,
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskLinkEntity,
    TaskEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    executeMeetingAIPrompt,
    readPrimaryMeetingTranscriptText,
    resolveMeetingPromptId,
} from '../meetings/ai-prompt-execution.js';
import {
    MEETING_AGENDA_ITEM_ENTITY,
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_NOTE_ENTITY,
    MEETING_TYPE_ENTITY,
    entityFailure,
} from '../meetings/entity-names.js';
import {
    callerAdministersMeetings,
    callerIsOrganizer,
    ensureCallerMayProcessMeetingTranscript,
} from '../meetings/meeting-access.js';
import { chunkTranscriptText, redactAttendeeEmails, restoreRedactedEmails } from '../meetings/transcript-redaction.js';
import { UUIDsEqual } from '@memberjunction/global';
import { PEOPLE_ENTITY, personIdForUser } from '../meetings/person-user.js';
import {
    extractClaimedProposedTaskId,
    isActiveProposedTaskClaim,
    isFinalizedProposedTaskId,
    markProposedTaskAccepted,
    markProposedTaskDismissed,
    parseDueDate,
    parseProposedTasks,
    serializeProposedTasks,
    type ProposedTask,
} from '../meetings/proposed-tasks.js';
import { TasksLimitsResolver } from '../config/TasksLimits.js';

const TASKS_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_LINKS_ENTITY = 'MJ_BizApps_Tasks: Task Links';
const TASK_TYPES_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const ACTION_ITEM_CODE = 'ACTION_ITEM';

export const DEFAULT_MEETING_NOTES_PROMPT_NAME = 'Tasks: Meeting Notes from Transcript';
export const MAX_MEETING_TRANSCRIPT_CHARS: number =
    TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.MaxMeetingTranscriptChars;

export interface MeetingTranscriptContext {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    meeting: Pick<mjBizAppsTasksMeetingEntity, 'ID' | 'Name' | 'Description' | 'StartsAt' | 'EndsAt' | 'TimeZone' | 'TypeID'>;
    promptId: string | null;
    promptName: string;
    agendaItems: Array<Pick<mjBizAppsTasksMeetingAgendaItemEntity, 'ID' | 'Sequence' | 'Name' | 'Description' | 'Status' | 'Outcome'>>;
    attendees: Array<Pick<mjBizAppsTasksMeetingAttendeeEntity, 'ID' | 'PersonID' | 'Person' | 'DisplayName' | 'Email' | 'Role' | 'AttendanceStatus'>>;
    transcript: string;
}

export interface DraftedMeetingNotesOutput {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    title?: string | null;
    summary: string;
    proposedTasks?: Array<{
        id?: string | null;
        title: string;
        description?: string | null;
        assigneePersonId?: string | null;
        assigneeName?: string | null;
        dueAt?: string | null;
        agendaItemId?: string | null;
    }>;
    promptRunId?: string | null;
}

export type MeetingNotesPromptRunner = (
    input: MeetingTranscriptContext,
    contextUser: UserInfo,
) => Promise<DraftedMeetingNotesOutput>;

export interface DraftFromTranscriptOptions {  // case-violation-ok-legacy-back-compat: Published exported type contract — preserved for zero-breakage rollout
    title?: string | null;
    kind?: 'Notes' | 'Summary' | 'Decision';
    agendaItemId?: string | null;
    authorPersonId?: string | null;
    transcriptId?: string | null;
    scope?: mjBizAppsTasksMeetingNoteEntity['Scope'];
    promptRunner?: MeetingNotesPromptRunner;
}

export interface AcceptProposedTaskOverrides {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    title?: string | null;
    description?: string | null;
    assigneePersonId?: string | null;
    dueAt?: Date | string | null;
    agendaItemId?: string | null;
    priority?: 'Low' | 'Medium' | 'High' | 'Critical';
    createdByPersonId?: string | null;
}

export interface AcceptedProposedTaskResult {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    note: mjBizAppsTasksMeetingNoteEntity;
    task: TaskEntity;
    proposal: ProposedTask;
}

/**
 * Built-in fallback extractor used when no external AI prompt runner or AI model is reachable: builds a clean Markdown
 * summary of the meeting and extracts any explicit `ACTION:` / `TODO:` / `- [ ]` lines from the transcript as proposed tasks.
 */
export async function defaultMeetingNotesPromptRunner(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    ctx: MeetingTranscriptContext,
): Promise<DraftedMeetingNotesOutput> {
    const attendeeNames = ctx.attendees
        .map((a) => a.DisplayName || a.Person || a.Email)
        .filter((v): v is string => !!v);
    const agendaSummary = ctx.agendaItems.length
        ? ctx.agendaItems.map((item) => `- **${item.Name}** (${item.Status})${item.Outcome ? `: ${item.Outcome}` : ''}`).join('\n')
        : '- General discussion';

    const proposedTasks: NonNullable<DraftedMeetingNotesOutput['proposedTasks']> = [];
    const lines = ctx.transcript
        .split(/\r?\n/)
        .map((l) => l.trim())
        .filter(Boolean);

    for (const line of lines) {
        const match = /^(?:ACTION(?:\s+ITEM)?|TODO|FOLLOW[- ]UP|-\s*\[\s*\])\s*:?\s*(.+)$/i.exec(line);
        if (!match) continue;
        const rawTitle = match[1].trim();
        if (!rawTitle) continue;
        // Match an attendee name if mentioned in the action line
        const matchedAttendee = ctx.attendees.find((a) => {
            const label = (a.DisplayName || a.Person || '').trim();
            return label.length > 1 && rawTitle.toLowerCase().includes(label.toLowerCase());
        });
        proposedTasks.push({
            id: `proposal-${proposedTasks.length + 1}`,
            title: rawTitle,
            assigneePersonId: matchedAttendee?.PersonID ?? null,
            assigneeName: matchedAttendee ? (matchedAttendee.DisplayName || matchedAttendee.Person || null) : null,
        });
    }

    const excerptLines = TasksLimitsResolver.Instance.GetCurrentLimits().Briefing.TranscriptExcerptMaxLines;
    const transcriptExcerpt = lines.slice(0, excerptLines).join('\n');
    const summary = [
        `## ${ctx.meeting.Name} — Summary`,
        attendeeNames.length ? `**Participants:** ${attendeeNames.join(', ')}` : null,
        `### Agenda Covered\n${agendaSummary}`,
        transcriptExcerpt ? `### Discussion Notes\n${transcriptExcerpt}` : null,
    ]
        .filter(Boolean)
        .join('\n\n');

    return {
        title: `${ctx.meeting.Name} — AI Notes`,
        summary,
        proposedTasks,
        promptRunId: null,
    };
}

/**
 * AI-assisted meeting notes and proposed tasks (the meetings plan, § 8):
 * - drafts a `MeetingNote` (`Source = 'AI'`, `Status = 'Draft'`, `Scope = 'Private'` by default) with `ProposedTasks`
 *   from a transcript (or the meeting's primary linked `MJ: Transcripts` record) and the meeting's structured agenda and attendees;
 * - accepts a proposed task into a real `ACTION_ITEM` task with a `TaskLink` to the meeting or agenda item and
 *   an optional `TaskAssignment`, recording the created `taskId` on the proposal idempotently;
 * - dismisses a proposed task so it is never filed.
 */
export class MeetingNotesService {
    constructor(
        private readonly provider: IMetadataProvider = Metadata.Provider,
        private readonly defaultRunner: MeetingNotesPromptRunner = defaultMeetingNotesPromptRunner,
    ) {}

    /**
     * Drafts an AI note with proposed tasks from a meeting's transcript (passed directly or read from the primary
     * linked `MJ_BizApps_Tasks: Meeting Transcripts` -> `MJ: Transcripts` record).
     * Uses the meeting type's `NotesPromptID` when present, otherwise looks up `Tasks: Meeting Notes from Transcript` in `MJ: AI Prompts`.
     */
    async draftFromTranscript(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        meetingId: string,
        transcript: string | null | undefined,
        contextUser: UserInfo,
        options: DraftFromTranscriptOptions = {},
    ): Promise<mjBizAppsTasksMeetingNoteEntity> {
        const meeting = await this.provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
        if (!(await meeting.Load(meetingId))) {
            throw new Error('The meeting was not found, or you may not see it.');
        }

        const requestedScope: mjBizAppsTasksMeetingNoteEntity['Scope'] = options.scope ?? 'Private';
        const callerPersonId = await personIdForUser(this.provider, contextUser);
        await ensureCallerMayProcessMeetingTranscript(
            this.provider,
            meeting,
            contextUser,
            callerPersonId,
            requestedScope,
        );

        let cleanTranscript = transcript?.trim() ?? '';
        let linkedTranscriptId: string | null = null;
        if (!cleanTranscript) {
            const primary = await readPrimaryMeetingTranscriptText(this.provider, meetingId, contextUser);
            if (primary) {
                cleanTranscript = primary.PlainText;
                linkedTranscriptId = primary.TranscriptID;
            }
        }
        if (!cleanTranscript) {
            throw new Error('A transcript is required to draft AI meeting notes.');
        }
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const maxTranscriptChars = limits.ResourceGuards.MaxMeetingTranscriptChars;
        const maxChunks = limits.RunawayGuards.MaxMeetingTranscriptChunks;
        const maxTotalChars = maxTranscriptChars * maxChunks;
        if (cleanTranscript.length > maxTotalChars) {
            throw new Error(
                `Transcript exceeds the maximum allowed total length of ${maxTotalChars} characters (${maxChunks} chunks of ${maxTranscriptChars}).`,
            );
        }

        let typePromptId: string | null = null;
        if (meeting.TypeID) {
            const type = await this.provider.GetEntityObject<mjBizAppsTasksMeetingTypeEntity>(MEETING_TYPE_ENTITY, contextUser);
            if (await type.Load(meeting.TypeID)) {
                typePromptId = type.NotesPromptID ?? null;
            }
        }
        const promptId = await resolveMeetingPromptId(
            this.provider,
            typePromptId,
            DEFAULT_MEETING_NOTES_PROMPT_NAME,
            contextUser,
        );

        const largeTreeMaxRows = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.LargeTreeQueryMaxRows;
        const rv = RunView.FromMetadataProvider(this.provider);
        const [agendaRes, attendeeRes] = await Promise.all([
            rv.RunView<Pick<mjBizAppsTasksMeetingAgendaItemEntity, 'ID' | 'Sequence' | 'Name' | 'Description' | 'Status' | 'Outcome'>>(
                {
                    EntityName: MEETING_AGENDA_ITEM_ENTITY,
                    ExtraFilter: `MeetingID = '${meetingId}'`,
                    Fields: ['ID', 'Sequence', 'Name', 'Description', 'Status', 'Outcome'],
                    OrderBy: 'Sequence ASC',
                    ResultType: 'simple',
                    MaxRows: largeTreeMaxRows,
                },
                contextUser,
            ),
            rv.RunView<Pick<mjBizAppsTasksMeetingAttendeeEntity, 'ID' | 'PersonID' | 'Person' | 'DisplayName' | 'Email' | 'Role' | 'AttendanceStatus'>>(
                {
                    EntityName: MEETING_ATTENDEE_ENTITY,
                    ExtraFilter: `MeetingID = '${meetingId}'`,
                    Fields: ['ID', 'PersonID', 'Person', 'DisplayName', 'Email', 'Role', 'AttendanceStatus'],
                    ResultType: 'simple',
                    MaxRows: largeTreeMaxRows,
                },
                contextUser,
            ),
        ]);

        const rawAttendees = attendeeRes.Success ? attendeeRes.Results : [];
        const agendaItems = agendaRes.Success ? agendaRes.Results : [];

        // Redact once across the entire transcript so placeholder numbering stays consistent across all chunks.
        const globalRedacted = redactAttendeeEmails(cleanTranscript, rawAttendees);
        const transcriptChunks = chunkTranscriptText(globalRedacted.redactedTranscript, maxTranscriptChars);
        if (transcriptChunks.length > maxChunks) {
            throw new Error(
                `Transcript split into ${transcriptChunks.length} chunks, exceeding the maximum allowed ${maxChunks} chunks.`,
            );
        }

        const runSingleChunk = async (chunkText: string): Promise<DraftedMeetingNotesOutput> => {
            const chunkContext: MeetingTranscriptContext = {
                meeting,
                promptId,
                promptName: DEFAULT_MEETING_NOTES_PROMPT_NAME,
                agendaItems,
                attendees: globalRedacted.redactedAttendees,
                transcript: chunkText,
            };

            if (options.promptRunner) {
                return options.promptRunner(chunkContext, contextUser);
            }

            const aiResult = await executeMeetingAIPrompt<DraftedMeetingNotesOutput>(
                this.provider,
                promptId,
                {
                    meetingName: meeting.Name,
                    meetingDescription: meeting.Description ?? '',
                    startsAt: meeting.StartsAt instanceof Date ? meeting.StartsAt.toISOString() : String(meeting.StartsAt ?? ''),
                    endsAt: meeting.EndsAt instanceof Date ? meeting.EndsAt.toISOString() : String(meeting.EndsAt ?? ''),
                    timeZone: meeting.TimeZone ?? 'UTC',
                    agendaItemsJson: JSON.stringify(chunkContext.agendaItems, null, 2),
                    attendeesJson: JSON.stringify(chunkContext.attendees, null, 2),
                    transcript: chunkContext.transcript,
                },
                contextUser,
            );
            if (!aiResult?.parsed || typeof aiResult.parsed.summary !== 'string' || !aiResult.parsed.summary.trim()) {
                throw new Error('The AI prompt did not return a valid meeting summary.');
            }
            return {
                ...aiResult.parsed,
                promptRunId: aiResult.promptRunId ?? aiResult.parsed.promptRunId ?? null,
            };
        };

        let drafted: DraftedMeetingNotesOutput;
        if (transcriptChunks.length <= 1) {
            drafted = await runSingleChunk(transcriptChunks[0] ?? globalRedacted.redactedTranscript);
        } else {
            const chunkSummaries: string[] = [];
            const mergedTasks: NonNullable<DraftedMeetingNotesOutput['proposedTasks']> = [];
            const seenTaskKeys = new Set<string>();
            let firstTitle: string | null | undefined;
            let lastPromptRunId: string | null = null;

            for (let i = 0; i < transcriptChunks.length; i += 1) {
                const part = await runSingleChunk(transcriptChunks[i]);
                if (!firstTitle && part.title) firstTitle = part.title;
                if (part.promptRunId) lastPromptRunId = part.promptRunId;
                chunkSummaries.push(`### Part ${i + 1} of ${transcriptChunks.length}\n\n${part.summary.trim()}`);
                for (const task of part.proposedTasks ?? []) {
                    const dedupKey = `${(task.title ?? '').trim().toLowerCase()}|${(task.assigneePersonId ?? '').trim().toLowerCase()}`;
                    if (!dedupKey || seenTaskKeys.has(dedupKey)) continue;
                    seenTaskKeys.add(dedupKey);
                    mergedTasks.push(task);
                }
            }

            drafted = {
                title: firstTitle ?? `${meeting.Name} — AI Notes`,
                summary: chunkSummaries.join('\n\n'),
                proposedTasks: mergedTasks,
                promptRunId: lastPromptRunId,
            };
        }

        // Restore any echoed placeholders back to original emails in the persisted note and cap merged summary length.
        const maxBodyChars = limits.ResourceGuards.MaxMeetingNoteBodyChars;
        const restoredSummary = restoreRedactedEmails(drafted.summary.trim(), globalRedacted.emailToPlaceholder);
        const boundedSummary =
            restoredSummary.length > maxBodyChars
                ? `${restoredSummary.slice(0, maxBodyChars - 16)}\n\n[Truncated]`
                : restoredSummary;
        drafted = {
            ...drafted,
            title: drafted.title ? restoreRedactedEmails(drafted.title, globalRedacted.emailToPlaceholder) : drafted.title,
            summary: boundedSummary,
            proposedTasks: (drafted.proposedTasks ?? []).map((p) => ({
                ...p,
                title: restoreRedactedEmails(p.title, globalRedacted.emailToPlaceholder),
                description: p.description
                    ? restoreRedactedEmails(p.description, globalRedacted.emailToPlaceholder)
                    : p.description,
            })),
        };

        const attendeeNameByPersonId = new Map<string, string>();
        for (const att of rawAttendees) {
            if (!att.PersonID) continue;
            const label = (att.DisplayName || att.Person || att.Email || '').trim();
            attendeeNameByPersonId.set(att.PersonID.toLowerCase(), label);
        }
        const validAgendaItemIds = new Set(agendaItems.map((item) => item.ID.toLowerCase()));

        const proposals = parseProposedTasks(
            JSON.stringify(
                (drafted.proposedTasks ?? []).map((p, index) => {
                    const rawPersonId = p.assigneePersonId?.trim() || null;
                    const validPersonId =
                        rawPersonId && attendeeNameByPersonId.has(rawPersonId.toLowerCase()) ? rawPersonId : null;
                    const resolvedName = validPersonId
                        ? attendeeNameByPersonId.get(validPersonId.toLowerCase()) || null
                        : null;
                    const candidateItemId = (p.agendaItemId ?? options.agendaItemId)?.trim() || null;
                    const validAgendaItemId =
                        candidateItemId && validAgendaItemIds.has(candidateItemId.toLowerCase())
                            ? candidateItemId
                            : null;
                    return {
                        id: `proposal-${index + 1}`,
                        title: p.title,
                        description: p.description ?? null,
                        assigneePersonId: validPersonId,
                        assigneeName: resolvedName,
                        dueAt: p.dueAt ?? null,
                        agendaItemId: validAgendaItemId,
                        status: 'Pending',
                        taskId: null,
                    };
                }),
            ),
        );

        const authorPersonId = options.authorPersonId ?? callerPersonId ?? meeting.OrganizerPersonID;
        const note = await this.provider.GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(MEETING_NOTE_ENTITY, contextUser);
        note.NewRecord();
        note.MeetingID = meeting.ID;
        note.AgendaItemID = options.agendaItemId ?? null;
        note.Kind = options.kind ?? 'Summary';
        note.Title = options.title ?? drafted.title ?? `${meeting.Name} — AI Notes`;
        note.Body = drafted.summary.trim();
        note.Source = 'AI';
        note.Status = 'Draft';
        note.Scope = requestedScope;
        note.OwnerUserID = contextUser.ID;
        note.TranscriptID = options.transcriptId ?? linkedTranscriptId ?? null;
        note.AuthorPersonID = authorPersonId;
        note.AIPromptRunID = drafted.promptRunId ?? null;
        note.ProposedTasks = proposals.length ? serializeProposedTasks(proposals) : null;

        if (!(await note.Save())) {
            throw new Error(`The AI meeting note was not saved: ${entityFailure(note)}`);
        }
        return note;
    }

    /**
     * Accepts one proposed task on a note idempotently: verifies the caller is the meeting's organizer, the note's author,
     * or a meetings administrator; marks the proposal `Accepted` on the note before filing the `ACTION_ITEM` task so a
     * retry never creates a duplicate task; and links and assigns the created task.
     */
    async acceptProposedTask(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        noteId: string,
        proposalId: string,
        contextUser: UserInfo,
        overrides: AcceptProposedTaskOverrides = {},
    ): Promise<AcceptedProposedTaskResult> {
        const note = await this.provider.GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(MEETING_NOTE_ENTITY, contextUser);
        if (!(await note.Load(noteId))) {
            throw new Error('The meeting note was not found, or you may not see it.');
        }

        const callerPersonId = await this.ensureCallerMayManageProposals(note, contextUser);

        const proposals = parseProposedTasks(note.ProposedTasks);
        const existing = proposals.find((p) => p.id.toLowerCase() === proposalId.trim().toLowerCase());
        if (!existing) throw new Error(`Proposed task "${proposalId}" was not found on this note.`);
        if (existing.status === 'Dismissed') {
            throw new Error(`Proposed task "${existing.title}" was already dismissed.`);
        }
        if (existing.status === 'Accepted') {
            if (isFinalizedProposedTaskId(existing.taskId)) {
                const existingTask = await this.provider.GetEntityObject<TaskEntity>(TASKS_ENTITY, contextUser);
                if (typeof existingTask.Load === 'function') {
                    await existingTask.Load(existing.taskId!);
                }
                if (!existingTask.ID) {
                    (existingTask as { ID: string }).ID = existing.taskId!;
                }
                return { note, task: existingTask, proposal: existing };
            }
            if (isActiveProposedTaskClaim(existing.taskId)) {
                throw new Error(`Proposed task "${existing.title}" is already being accepted.`);
            }
        }

        const singleRowMax = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;
        const rv = RunView.FromMetadataProvider(this.provider);
        const typeRes = await rv.RunView<{ ID: string }>(
            {
                EntityName: TASK_TYPES_ENTITY,
                ExtraFilter: `Code = '${ACTION_ITEM_CODE}'`,
                Fields: ['ID'],
                ResultType: 'simple',
                MaxRows: singleRowMax,
            },
            contextUser,
        );
        const actionTypeId = typeRes.Success ? typeRes.Results[0]?.ID : undefined;
        if (!actionTypeId) {
            throw new Error('The Action Item task type (ACTION_ITEM) is not installed.');
        }

        const priorClaimedTaskId = extractClaimedProposedTaskId(existing.taskId);
        const task = await this.provider.GetEntityObject<TaskEntity>(TASKS_ENTITY, contextUser);
        let taskAlreadySaved = false;
        if (priorClaimedTaskId && typeof task.Load === 'function') {
            taskAlreadySaved = await task.Load(priorClaimedTaskId);
        }
        if (!taskAlreadySaved) {
            task.NewRecord();
            if (priorClaimedTaskId) {
                (task as { ID: string }).ID = priorClaimedTaskId;
            }
        }

        // Claim the proposal on the note first with an expiring timestamp and the pre-assigned task ID so a concurrent call is refused
        // while an interrupted call (or a retry after an expired claim) reuses the exact same task ID and never creates a duplicate task.
        const previousProposedTasks = note.ProposedTasks;
        const claimedProposals = markProposedTaskAccepted(proposals, proposalId, `in-flight:${Date.now()}:${task.ID}`);
        note.ProposedTasks = serializeProposedTasks(claimedProposals);
        if (!(await note.Save())) {
            throw new Error(`The note's proposed tasks were not updated: ${entityFailure(note)}`);
        }

        // The task's creator is whoever accepts the proposal, not the note's author: the tasks server
        // refuses a task created in someone else's name (bizapps-tasks#209). A caller with no Person
        // leaves it empty, and the server records nobody.
        const createdByPersonId = overrides.createdByPersonId ?? callerPersonId ?? null;

        const dueAtRaw = overrides.dueAt !== undefined ? overrides.dueAt : existing.dueAt;
        const dueAt = parseDueDate(dueAtRaw);

        if (!taskAlreadySaved) {
            task.Name = (overrides.title ?? existing.title).trim();
            task.Description = overrides.description !== undefined ? overrides.description : existing.description;
            task.TypeID = actionTypeId;
            task.Status = 'Open';
            task.Priority = overrides.priority ?? 'Medium';
            task.PercentComplete = 0;
            task.DueAt = dueAt;
            task.CreatedByPersonID = createdByPersonId;
            let taskSaved = false;
            try {
                taskSaved = await task.Save();
            } catch (saveError) {
                note.ProposedTasks = previousProposedTasks;
                await note.Save();
                throw saveError;
            }
            if (!taskSaved) {
                note.ProposedTasks = previousProposedTasks;
                await note.Save();
                throw new Error(`The action item task was not saved: ${entityFailure(task)}`);
            }
        }

        try {
            const targetAgendaItemId =
                overrides.agendaItemId !== undefined ? overrides.agendaItemId : (existing.agendaItemId ?? note.AgendaItemID);
            const targetEntityName = targetAgendaItemId ? MEETING_AGENDA_ITEM_ENTITY : MEETING_ENTITY;
            const targetRecordId = targetAgendaItemId ?? note.MeetingID;
            const targetEntity = this.provider.Entities.find((e) => e.Name === targetEntityName);
            if (targetEntity) {
                const existingLinkRes = await rv.RunView<{ ID: string }>(
                    {
                        EntityName: TASK_LINKS_ENTITY,
                        ExtraFilter: `TaskID = '${task.ID.replace(/'/g, "''")}' AND EntityID = '${targetEntity.ID.replace(/'/g, "''")}' AND RecordID = '${targetRecordId.replace(/'/g, "''")}'`,
                        Fields: ['ID'],
                        ResultType: 'simple',
                        MaxRows: singleRowMax,
                    },
                    contextUser,
                );
                const hasExistingLink = existingLinkRes.Success && (existingLinkRes.Results?.length ?? 0) > 0;
                if (!hasExistingLink) {
                    const link = await this.provider.GetEntityObject<mjBizAppsTasksTaskLinkEntity>(TASK_LINKS_ENTITY, contextUser);
                    link.NewRecord();
                    link.TaskID = task.ID;
                    link.EntityID = targetEntity.ID;
                    link.RecordID = targetRecordId;
                    link.Description = 'Action item accepted from meeting notes';
                    if (!(await link.Save())) {
                        throw new Error(`The task link was not saved: ${entityFailure(link)}`);
                    }
                }
            }

            const assigneePersonId =
                overrides.assigneePersonId !== undefined ? overrides.assigneePersonId : existing.assigneePersonId;
            if (assigneePersonId) {
                const peopleEntity = this.provider.Entities.find((e) => e.Name === PEOPLE_ENTITY);
                if (peopleEntity) {
                    const existingAssignRes = await rv.RunView<{ ID: string }>(
                        {
                            EntityName: 'MJ_BizApps_Tasks: Task Assignments',
                            ExtraFilter: `TaskID = '${task.ID.replace(/'/g, "''")}' AND AssigneeEntityID = '${peopleEntity.ID.replace(/'/g, "''")}' AND AssigneeRecordID = '${assigneePersonId.replace(/'/g, "''")}'`,
                            Fields: ['ID'],
                            ResultType: 'simple',
                            MaxRows: singleRowMax,
                        },
                        contextUser,
                    );
                    const hasExistingAssign = existingAssignRes.Success && (existingAssignRes.Results?.length ?? 0) > 0;
                    if (!hasExistingAssign) {
                        const assignment = await this.provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                            'MJ_BizApps_Tasks: Task Assignments',
                            contextUser,
                        );
                        assignment.NewRecord();
                        assignment.TaskID = task.ID;
                        assignment.AssigneeEntityID = peopleEntity.ID;
                        assignment.AssigneeRecordID = assigneePersonId;
                        assignment.AssignedByPersonID = createdByPersonId;
                        if (!(await assignment.Save())) {
                            throw new Error(`The task assignment was not saved: ${entityFailure(assignment)}`);
                        }
                    }
                }
            }
        } catch (postTaskError) {
            note.ProposedTasks = serializeProposedTasks(
                markProposedTaskAccepted(proposals, proposalId, `in-flight:0:${task.ID}`),
            );
            await note.Save();
            throw postTaskError;
        }

        // Finalize the proposal on the note only after Task, TaskLink, and TaskAssignment have all succeeded
        const updatedProposals = markProposedTaskAccepted(proposals, proposalId, task.ID);
        note.ProposedTasks = serializeProposedTasks(updatedProposals);
        if (!(await note.Save())) {
            throw new Error(`The note's proposed tasks were not updated: ${entityFailure(note)}`);
        }

        const acceptedProposal = updatedProposals.find((p) => p.id.toLowerCase() === proposalId.trim().toLowerCase())!;
        return { note, task, proposal: acceptedProposal };
    }

    /** Dismisses one proposed task on a note so it will not be filed. */
    async dismissProposedTask(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        noteId: string,
        proposalId: string,
        contextUser: UserInfo,
    ): Promise<{ note: mjBizAppsTasksMeetingNoteEntity; proposal: ProposedTask }> {
        const note = await this.provider.GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(MEETING_NOTE_ENTITY, contextUser);
        if (!(await note.Load(noteId))) {
            throw new Error('The meeting note was not found, or you may not see it.');
        }
        await this.ensureCallerMayManageProposals(note, contextUser);
        const proposals = parseProposedTasks(note.ProposedTasks);
        const updatedProposals = markProposedTaskDismissed(proposals, proposalId);
        note.ProposedTasks = serializeProposedTasks(updatedProposals);
        if (!(await note.Save())) {
            throw new Error(`The note's proposed tasks were not updated: ${entityFailure(note)}`);
        }
        const dismissedProposal = updatedProposals.find((p) => p.id.toLowerCase() === proposalId.trim().toLowerCase())!;
        return { note, proposal: dismissedProposal };
    }

    /**
     * Explicitly publishes a Private meeting note into a new Shared meeting note visible to all meeting
     * attendees (`PublishedFromNoteID = privateNote.ID`), leaving the private source note untouched (D8).
     * Requires the caller to own the private note (or administer meetings) AND be the meeting organizer
     * (or administer meetings).
     */
    async publishPrivateNoteToShared(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        privateNoteId: string,
        contextUser: UserInfo,
        options: { title?: string | null; body?: string | null } = {},
    ): Promise<mjBizAppsTasksMeetingNoteEntity> {
        const sourceNote = await this.provider.GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(
            MEETING_NOTE_ENTITY,
            contextUser,
        );
        if (!(await sourceNote.Load(privateNoteId))) {
            throw new Error('The meeting note was not found, or you may not see it.');
        }

        const isAdmin = callerAdministersMeetings(this.provider, contextUser);
        if (sourceNote.Scope !== 'Private') {
            throw new Error('Only a Private meeting note can be published to Shared.');
        }
        if (!isAdmin && (!sourceNote.OwnerUserID || !UUIDsEqual(sourceNote.OwnerUserID, contextUser.ID))) {
            throw new Error('Only the owner of a private meeting note can publish it to Shared.');
        }

        const meeting = await this.provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
        if (!(await meeting.Load(sourceNote.MeetingID))) {
            throw new Error('The meeting was not found, or you may not see it.');
        }
        const callerPersonId = await personIdForUser(this.provider, contextUser);
        if (!isAdmin && !callerIsOrganizer(callerPersonId, meeting.OrganizerPersonID)) {
            throw new Error('Only the meeting organizer or a meetings administrator can publish shared meeting notes.');
        }

        const sharedNote = await this.provider.GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(
            MEETING_NOTE_ENTITY,
            contextUser,
        );
        sharedNote.NewRecord();
        sharedNote.MeetingID = sourceNote.MeetingID;
        sharedNote.AgendaItemID = sourceNote.AgendaItemID ?? null;
        sharedNote.Kind = sourceNote.Kind;
        sharedNote.Title = options.title?.trim() || sourceNote.Title || `${meeting.Name} — Shared Notes`;
        sharedNote.Body = options.body?.trim() || sourceNote.Body;
        sharedNote.Source = sourceNote.Source;
        sharedNote.Status = 'Final';
        sharedNote.Scope = 'Shared';
        sharedNote.OwnerUserID = contextUser.ID;
        sharedNote.PublishedAt = new Date();
        sharedNote.PublishedByUserID = contextUser.ID;
        sharedNote.TranscriptID = sourceNote.TranscriptID ?? null;
        sharedNote.AuthorPersonID = callerPersonId ?? sourceNote.AuthorPersonID ?? meeting.OrganizerPersonID;
        sharedNote.AIPromptRunID = sourceNote.AIPromptRunID ?? null;
        sharedNote.ProposedTasks = sourceNote.ProposedTasks ?? null;

        if (!(await sharedNote.Save())) {
            throw new Error(`The shared meeting note was not saved: ${entityFailure(sharedNote)}`);
        }
        return sharedNote;
    }

    private async ensureCallerMayManageProposals(
        note: mjBizAppsTasksMeetingNoteEntity,
        contextUser: UserInfo,
    ): Promise<string | null> {
        const callerPersonId = await personIdForUser(this.provider, contextUser);
        if (callerAdministersMeetings(this.provider, contextUser)) return callerPersonId;

        if (note.Scope === 'Private') {
            if (note.OwnerUserID && UUIDsEqual(note.OwnerUserID, contextUser.ID)) {
                return callerPersonId;
            }
            throw new Error('Only the owner of a private meeting note or a meetings administrator can accept or dismiss its proposed tasks.');
        }

        const isNoteAuthor =
            Boolean(callerPersonId && note.AuthorPersonID) &&
            callerPersonId!.toLowerCase() === note.AuthorPersonID!.toLowerCase();
        if (isNoteAuthor) return callerPersonId;

        if (note.MeetingID) {
            const meeting = await this.provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
            if (await meeting.Load(note.MeetingID)) {
                if (callerIsOrganizer(callerPersonId, meeting.OrganizerPersonID)) {
                    return callerPersonId;
                }
            }
        }

        throw new Error('Only the meeting organizer, the note author, or a meetings administrator can accept or dismiss proposed tasks.');
    }
}
