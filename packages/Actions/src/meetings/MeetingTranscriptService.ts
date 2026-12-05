import { Metadata, RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import {
    ExtractDecisionsFromText,
    NormalizeTranscriptText,
    RetrieveMeetingTranscript,
    type PersistedTranscriptResult,
    type TranscriptMeetingRequest,
    type TranscriptRetrievalOptions,
} from '@memberjunction/core-actions';
import { EscapeSQLString, IsValidUUID } from '@memberjunction/global';
import {
    defaultMeetingNotesPromptRunner,
    deduplicateCommitmentsAgainstTasks,
    entityFailure,
    MeetingNotesService,
    parseProposedTasks,
    readPrimaryMeetingTranscriptText,
    TasksLimitsResolver,
    type CommitmentCandidate,
    type DeduplicatedMatchedCommitment,
    type DeduplicatedNewCommitment,
    type MeetingNotesPromptRunner,
    type TaskSimilarityCandidate,
} from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksMeetingAttendeeEntity,
    mjBizAppsTasksMeetingEntity,
    mjBizAppsTasksMeetingNoteEntity,
    mjBizAppsTasksMeetingTranscriptEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    MEETING_ATTENDEES_ENTITY,
    MEETING_TRANSCRIPTS_ENTITY,
    MEETINGS_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASKS_ENTITY,
    toIsoOrNull,
} from '../custom/action-helpers.js';

export type TranscriptProcessingStatus = 'PROCESSED' | 'TRANSCRIPT_NOT_READY' | 'NO_SOURCE';

export type TranscriptRetrieverFn = (
    request: TranscriptMeetingRequest,
    contextUser: UserInfo,
    options?: TranscriptRetrievalOptions,
) => Promise<PersistedTranscriptResult>;

export interface ProcessMeetingTranscriptInput {
    MeetingID: string;
    /** Optional raw transcript text supplied directly (skips provider discovery when non-empty). */
    TranscriptText?: string | null;
    /** Optional attached `MJ: Files` ID to ingest through `AttachedFileTranscriptSource`. */
    FileID?: string | null;
    /** Optional explicit core `BaseTranscriptSource` driver key override (e.g. 'ZoomTranscriptSource'). */
    SourceDriver?: string | null;
    /** Deduplication lookback window in days. Default 30. */
    WindowDays?: number;
    /** Similarity threshold `[0, 1]` for classifying a commitment as an existing task duplicate. Default 0.55. */
    DuplicateThreshold?: number;
    /** Optional custom prompt runner (primarily for testing or custom extraction pipelines). */
    PromptRunner?: MeetingNotesPromptRunner;
    /** When true (default), falls back to deterministic heuristic extraction if no AI runtime is configured. */
    AllowHeuristicFallback?: boolean;
}

export interface ProcessMeetingTranscriptResult {
    Status: TranscriptProcessingStatus;
    MeetingID: string;
    MeetingName: string;
    TranscriptID: string | null;
    SourceKey: string | null;
    NoteID: string | null;
    Summary: string | null;
    Speakers: string[];
    Decisions: string[];
    MatchedExistingTasks: DeduplicatedMatchedCommitment[];
    ProposedNewCommitments: DeduplicatedNewCommitment[];
    Message: string;
}

interface RawCandidateTaskRow {
    ID: string;
    Name: string;
    Description?: string | null;
    Status: string;
    Priority?: string | null;
    DueAt?: string | Date | null;
    __mj_UpdatedAt?: string | Date | null;
}

interface RawCandidateAssignmentRow {
    TaskID: string;
    AssigneeRecordID: string;
}

/**
 * Orchestrates meeting transcript ingestion on top of MJ Core's unified transcript framework:
 * 1. Reuses an already-linked primary `MJ: Transcripts` row when present, or delegates retrieval and
 *    persistence to `@memberjunction/core-actions`'s `RetrieveMeetingTranscript` and links the
 *    persisted `TranscriptID` via `MJ_BizApps_Tasks: Meeting Transcripts`.
 * 2. Drafts a structured private `MeetingNote` via `MeetingNotesService.draftFromTranscript` (falling back
 *    to `defaultMeetingNotesPromptRunner` when no AI prompt runtime is reachable and fallback is enabled).
 * 3. Extracts decisions and deduplicates proposed commitments against open/recent tasks within a
 *    configurable window (default 30 days) so existing commitments are linked rather than duplicated.
 */
export class MeetingTranscriptService {
    constructor(
        private readonly provider: IMetadataProvider = Metadata.Provider,
        private readonly retrieveTranscript: TranscriptRetrieverFn = RetrieveMeetingTranscript,
    ) {}

    public async ProcessMeetingTranscript(
        input: ProcessMeetingTranscriptInput,
        contextUser: UserInfo,
    ): Promise<ProcessMeetingTranscriptResult> {
        const meeting = await this.provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(
            MEETINGS_ENTITY,
            contextUser,
        );
        if (!(await meeting.Load(input.MeetingID))) {
            throw new Error(`Meeting '${input.MeetingID}' was not found or is not accessible.`);
        }

        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const attendeesRes = await rv.RunView<
            Pick<mjBizAppsTasksMeetingAttendeeEntity, 'PersonID' | 'Email' | 'DisplayName' | 'Role'>
        >(
            {
                EntityName: MEETING_ATTENDEES_ENTITY,
                ExtraFilter: `MeetingID = '${EscapeSQLString(meeting.ID)}'`,
                Fields: ['PersonID', 'Email', 'DisplayName', 'Role'],
                ResultType: 'simple',
                MaxRows: limits.ResourceGuards.WorkflowBatchMaxRows,
            },
            contextUser,
        );
        const attendees = attendeesRes.Success ? (attendeesRes.Results ?? []) : [];
        const organizer = attendees.find((a) => a.Role === 'Organizer');

        let plainText: string | null = null;
        let speakers: string[] = [];
        let sourceKey: string | null = null;
        let transcriptId: string | null = null;
        let notReadyStatus: TranscriptProcessingStatus | null = null;
        let notReadyMessage: string | null = null;

        if (input.TranscriptText?.trim()) {
            const normalized = NormalizeTranscriptText(input.TranscriptText);
            sourceKey = 'InlineTranscript';
            plainText = normalized.PlainText;
            speakers = normalized.Speakers;
        } else {
            const hasExplicitOverride = Boolean(input.FileID?.trim() || input.SourceDriver?.trim());
            if (!hasExplicitOverride) {
                const existingPrimary = await readPrimaryMeetingTranscriptText(this.provider, meeting.ID, contextUser);
                if (existingPrimary && existingPrimary.PlainText.trim()) {
                    plainText = existingPrimary.PlainText;
                    transcriptId = existingPrimary.TranscriptID;
                    sourceKey = 'LinkedTranscript';
                    speakers = NormalizeTranscriptText(existingPrimary.PlainText).Speakers;
                }
            }

            if (!plainText) {
                const meetingEntity = this.provider.Entities.find(
                    (e) => e.Name.toLowerCase() === MEETINGS_ENTITY.toLowerCase(),
                );
                const retrieved = await this.retrieveTranscript(
                    {
                        Title: meeting.Name,
                        JoinUrl: meeting.VideoJoinURL ?? null,
                        ExternalMeetingID: meeting.VideoMeetingID ?? null,
                        TranscriptFileID: input.FileID ?? null,
                        OrganizerEmail: organizer?.Email ?? null,
                        StartsAt: meeting.StartsAt ?? null,
                        EndsAt: meeting.EndsAt ?? null,
                        HostEntityID: meetingEntity?.ID ?? null,
                        HostRecordID: meetingEntity?.ID ? meeting.ID : null,
                        DriverClassOverride: input.SourceDriver ?? null,
                    },
                    contextUser,
                    { MetadataProvider: this.provider },
                );

                if (retrieved.Status === 'Ready' && retrieved.PlainText?.trim()) {
                    plainText = retrieved.PlainText;
                    speakers = retrieved.Speakers ?? [];
                    transcriptId = retrieved.TranscriptID ?? null;
                    sourceKey =
                        input.SourceDriver?.trim() ||
                        (retrieved.ExternalTranscriptKey?.includes(':')
                            ? retrieved.ExternalTranscriptKey.split(':')[0]
                            : null) ||
                        'CoreTranscriptSource';
                    if (transcriptId && IsValidUUID(transcriptId)) {
                        await this.ensureMeetingTranscriptLink(meeting.ID, transcriptId, contextUser);
                    }
                } else if (retrieved.Status === 'NotReady') {
                    notReadyStatus = 'TRANSCRIPT_NOT_READY';
                    notReadyMessage =
                        retrieved.Message ||
                        `No transcript is ready yet for meeting "${meeting.Name}". Retry on the next wake.`;
                } else {
                    notReadyStatus = 'NO_SOURCE';
                    notReadyMessage =
                        retrieved.Message ||
                        `No configured transcript source matched meeting "${meeting.Name}" (attach a transcript file or configure a meeting provider credential).`;
                }
            }
        }

        if (!plainText) {
            const status: TranscriptProcessingStatus = notReadyStatus ?? 'NO_SOURCE';
            return {
                Status: status,
                MeetingID: meeting.ID,
                MeetingName: meeting.Name,
                TranscriptID: null,
                SourceKey: null,
                NoteID: null,
                Summary: null,
                Speakers: [],
                Decisions: [],
                MatchedExistingTasks: [],
                ProposedNewCommitments: [],
                Message:
                    notReadyMessage ??
                    (status === 'TRANSCRIPT_NOT_READY'
                        ? `No transcript is ready yet for meeting "${meeting.Name}". Retry on the next wake.`
                        : `No configured transcript source matched meeting "${meeting.Name}" (attach a transcript file or configure a meeting provider credential).`),
            };
        }

        const note = await this.draftMeetingNote(meeting.ID, plainText, transcriptId, input, contextUser);
        const proposals = parseProposedTasks(note.ProposedTasks);
        const decisions = ExtractDecisionsFromText(`${plainText}\n${note.Body ?? ''}`);

        const windowDays = Math.max(
            1,
            Math.min(
                limits.RunawayGuards.FindSimilarTasksMaxWindowDays,
                input.WindowDays ?? limits.Tuning.FindSimilarDefaultWindowDays,
            ),
        );
        const existingTasks = await this.loadRecentTaskCandidates(windowDays, contextUser);

        const commitmentCandidates: CommitmentCandidate[] = proposals.map((p) => ({
            ProposalID: p.id,
            Title: p.title,
            Description: p.description,
            AssigneePersonID: p.assigneePersonId,
            AssigneeName: p.assigneeName,
            DueAt: p.dueAt,
            AgendaItemID: p.agendaItemId,
        }));

        const dedup = deduplicateCommitmentsAgainstTasks(commitmentCandidates, existingTasks, {
            duplicateThreshold: input.DuplicateThreshold ?? 0.55,
        });

        return {
            Status: 'PROCESSED',
            MeetingID: meeting.ID,
            MeetingName: meeting.Name,
            TranscriptID: transcriptId,
            SourceKey: sourceKey,
            NoteID: note.ID,
            Summary: note.Body,
            Speakers: speakers,
            Decisions: decisions,
            MatchedExistingTasks: dedup.MatchedExistingTasks,
            ProposedNewCommitments: dedup.ProposedNewCommitments,
            Message:
                `Processed transcript for "${meeting.Name}" (${sourceKey}): ` +
                `${dedup.ProposedNewCommitments.length} new commitment(s) proposed, ` +
                `${dedup.MatchedExistingTasks.length} matched existing task(s).`,
        };
    }

    /**
     * Idempotently links a persisted core `MJ: Transcripts` row to this meeting via
     * `MJ_BizApps_Tasks: Meeting Transcripts`, marking it primary when no primary link exists yet.
     */
    private async ensureMeetingTranscriptLink(
        meetingId: string,
        transcriptId: string,
        contextUser: UserInfo,
    ): Promise<void> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const existingRes = await rv.RunView<
            Pick<mjBizAppsTasksMeetingTranscriptEntity, 'ID' | 'TranscriptID' | 'IsPrimary'>
        >(
            {
                EntityName: MEETING_TRANSCRIPTS_ENTITY,
                ExtraFilter: `MeetingID = '${EscapeSQLString(meetingId)}'`,
                Fields: ['ID', 'TranscriptID', 'IsPrimary'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const rows = existingRes.Success ? (existingRes.Results ?? []) : [];
        if (rows.some((r) => r.TranscriptID.toLowerCase() === transcriptId.toLowerCase())) {
            return;
        }
        const hasPrimary = rows.some((r) => Boolean(r.IsPrimary));
        const link = await this.provider.GetEntityObject<mjBizAppsTasksMeetingTranscriptEntity>(
            MEETING_TRANSCRIPTS_ENTITY,
            contextUser,
        );
        link.NewRecord();
        link.MeetingID = meetingId;
        link.TranscriptID = transcriptId;
        link.IsPrimary = !hasPrimary;
        link.LinkedByUserID = contextUser.ID;
        link.LinkedAt = new Date();
        if (!(await link.Save())) {
            throw new Error(
                `Failed to link transcript '${transcriptId}' to meeting '${meetingId}': ${entityFailure(link)}`,
            );
        }
    }

    private async draftMeetingNote(
        meetingID: string,
        plainText: string,
        transcriptId: string | null,
        input: ProcessMeetingTranscriptInput,
        contextUser: UserInfo,
    ): Promise<mjBizAppsTasksMeetingNoteEntity> {
        const notesService = new MeetingNotesService(this.provider);
        if (input.PromptRunner) {
            return notesService.draftFromTranscript(meetingID, plainText, contextUser, {
                transcriptId,
                promptRunner: input.PromptRunner,
            });
        }

        try {
            return await notesService.draftFromTranscript(meetingID, plainText, contextUser, {
                transcriptId,
            });
        } catch (err) {
            const allowFallback = input.AllowHeuristicFallback !== false;
            const msg = err instanceof Error ? err.message : String(err);
            const isNoRuntime =
                /No AI prompt runtime|not configured or active|did not return a valid meeting summary/i.test(msg);
            if (!allowFallback || !isNoRuntime) {
                throw err;
            }
            return notesService.draftFromTranscript(meetingID, plainText, contextUser, {
                transcriptId,
                promptRunner: defaultMeetingNotesPromptRunner,
            });
        }
    }

    private async loadRecentTaskCandidates(
        windowDays: number,
        contextUser: UserInfo,
    ): Promise<TaskSimilarityCandidate[]> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const cutoff = new Date(Date.now() - windowDays * 24 * 60 * 60 * 1000).toISOString();
        const tasksRes = await rv.RunView<RawCandidateTaskRow>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `Status IN ('Open', 'InProgress', 'Blocked') OR __mj_UpdatedAt >= '${EscapeSQLString(cutoff)}'`,
                Fields: ['ID', 'Name', 'Description', 'Status', 'Priority', 'DueAt', '__mj_UpdatedAt'],
                OrderBy: '__mj_UpdatedAt DESC',
                MaxRows: limits.ResourceGuards.BriefingTasksMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const rows = tasksRes.Success ? (tasksRes.Results ?? []) : [];
        if (rows.length === 0) return [];

        const validIds = rows.map((r) => r.ID).filter((id) => IsValidUUID(id));
        const assigneesByTask = new Map<string, string[]>();
        if (validIds.length > 0) {
            const inList = validIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
            const assignRes = await rv.RunView<RawCandidateAssignmentRow>(
                {
                    EntityName: TASK_ASSIGNMENTS_ENTITY,
                    ExtraFilter: `TaskID IN (${inList})`,
                    Fields: ['TaskID', 'AssigneeRecordID'],
                    ResultType: 'simple',
                    MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
                },
                contextUser,
            );
            for (const row of assignRes.Success ? (assignRes.Results ?? []) : []) {
                const key = row.TaskID.toLowerCase();
                const list = assigneesByTask.get(key) ?? [];
                list.push(row.AssigneeRecordID);
                assigneesByTask.set(key, list);
            }
        }

        return rows.map((r) => ({
            ID: r.ID,
            Name: r.Name,
            Description: r.Description ?? null,
            Status: r.Status,
            Priority: r.Priority ?? null,
            DueAt: toIsoOrNull(r.DueAt),
            UpdatedAt: toIsoOrNull(r.__mj_UpdatedAt),
            AssigneePersonIDs: assigneesByTask.get(r.ID.toLowerCase()) ?? [],
        }));
    }
}
