import { LogError, Metadata, RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import {
    ExtractDecisionsFromText,
    NormalizeTranscriptText,
    RetrieveMeetingTranscript,
    type PersistedTranscriptResult,
    type TranscriptMeetingRequest,
    type TranscriptRetrievalOptions,
} from '@memberjunction/meeting-providers';
import { EscapeSQLString, IsValidUUID } from '@memberjunction/global';
import {
    CORE_TRANSCRIPT_SEGMENT_ENTITY,
    defaultMeetingNotesPromptRunner,
    deduplicateCommitmentsAgainstTasks,
    ensureCallerMayProcessMeetingTranscript,
    entityFailure,
    MeetingNotesService,
    parseProposedTasks,
    personIdForUser,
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
    mjBizAppsTasksMeetingDecisionEntity,
    mjBizAppsTasksMeetingEntity,
    mjBizAppsTasksMeetingNoteEntity,
    mjBizAppsTasksMeetingTranscriptEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    MEETING_ATTENDEES_ENTITY,
    MEETING_DECISIONS_ENTITY,
    MEETING_TRANSCRIPTS_ENTITY,
    MEETINGS_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASKS_ENTITY,
    toIsoOrNull,
} from '../custom/action-helpers.js';
import {
    MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
    MJNotetakerTranscriptSource,
} from './MJNotetakerTranscriptSource.js';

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
    /** Optional note & decision visibility scope: 'Private' (default, any attendee per D8) or 'Shared' (organizer/admin). */
    Scope?: mjBizAppsTasksMeetingNoteEntity['Scope'];
    /** Optional custom prompt runner (primarily for testing or custom extraction pipelines). */
    PromptRunner?: MeetingNotesPromptRunner;
    /** When true (default), falls back to deterministic heuristic extraction if no AI runtime is configured. */
    AllowHeuristicFallback?: boolean;
}

export interface ProcessMeetingTranscriptResult {
    Status: TranscriptProcessingStatus;
    MeetingID: string;
    MeetingName: string;
    Scope: mjBizAppsTasksMeetingNoteEntity['Scope'];
    TranscriptID: string | null;
    SourceKey: string | null;
    NoteID: string | null;
    Summary: string | null;
    Speakers: string[];
    Decisions: string[];
    PersistedDecisionIDs: string[];
    MatchedExistingTasks: DeduplicatedMatchedCommitment[];
    ProposedNewCommitments: DeduplicatedNewCommitment[];
    Message: string;
}

interface RawTranscriptSegmentRow {
    ID: string;
    StartMs: number;
    EndMs: number;
    Text: string;
}

function formatMsAsTimestamp(ms: number): string {
    const safeSec = Math.max(0, Math.floor(ms / 1000));
    const hrs = Math.floor(safeSec / 3600);
    const mins = Math.floor((safeSec % 3600) / 60);
    const secs = safeSec % 60;
    const pad = (n: number): string => String(n).padStart(2, '0');
    return `${pad(hrs)}:${pad(mins)}:${pad(secs)}`;
}

function findMatchingSegmentForText(
    needle: string,
    segments: ReadonlyArray<RawTranscriptSegmentRow>,
): RawTranscriptSegmentRow | null {
    if (segments.length === 0) return null;
    const cleanNeedle = needle.trim().toLowerCase();
    if (!cleanNeedle) return null;

    // 1. Direct substring match (strongest)
    const prefixChars = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.TranscriptSegmentMatchPrefixChars;
    const prefix = cleanNeedle.slice(0, prefixChars);
    for (const seg of segments) {
        if ((seg.Text ?? '').toLowerCase().includes(prefix)) {
            return seg;
        }
    }

    // 2. Token overlap fallback
    const tokens = cleanNeedle
        .split(/[^a-z0-9]+/)
        .filter((t) => t.length >= 4);
    if (tokens.length === 0) return null;

    let best: RawTranscriptSegmentRow | null = null;
    let bestScore = 0;
    for (const seg of segments) {
        const segLower = (seg.Text ?? '').toLowerCase();
        if (!segLower) continue;
        let hits = 0;
        for (const token of tokens) {
            if (segLower.includes(token)) hits += 1;
        }
        const score = hits / tokens.length;
        if (score >= 0.4 && score > bestScore) {
            bestScore = score;
            best = seg;
        }
    }
    return best;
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
 *    persistence to `@memberjunction/meeting-providers`'s `RetrieveMeetingTranscript` and links the
 *    persisted `TranscriptID` via `MJ_BizApps_Tasks: Meeting Transcripts`.
 * 2. Drafts a structured private `MeetingNote` via `MeetingNotesService.draftFromTranscript` (falling back
 *    to `defaultMeetingNotesPromptRunner` when no AI prompt runtime is reachable and fallback is enabled).
 * 3. Extracts decisions and deduplicates proposed commitments against open/recent tasks within a
 *    configurable window (default 30 days) so existing commitments are linked rather than duplicated.
 */
export interface PollMeetingTranscriptResult {
    Status: 'Ready' | 'NotReady' | 'NoSource';
    TranscriptID: string | null;
    Message: string;
}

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

        // Front-load D8 authorization BEFORE any transcript lookup, external provider fetch, LLM call, or write (T1 Gap #4).
        const requestedScope: mjBizAppsTasksMeetingNoteEntity['Scope'] = input.Scope ?? 'Private';
        const callerPersonId = await personIdForUser(this.provider, contextUser);
        await ensureCallerMayProcessMeetingTranscript(
            this.provider,
            meeting,
            contextUser,
            callerPersonId,
            requestedScope,
        );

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
            const wantsNotetakerSource = input.SourceDriver?.trim() === MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY;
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

            if (!plainText && wantsNotetakerSource) {
                const notetakerSource = new MJNotetakerTranscriptSource(this.provider);
                const ntRes = await notetakerSource.ReadForMeeting(meeting.ID, contextUser);
                if (ntRes.Status === 'Ready' && ntRes.PlainText?.trim()) {
                    plainText = ntRes.PlainText;
                    transcriptId = ntRes.TranscriptID;
                    sourceKey = ntRes.SourceKey;
                    speakers = ntRes.Speakers;
                    if (transcriptId && IsValidUUID(transcriptId)) {
                        await this.ensureMeetingTranscriptLink(
                            meeting.ID,
                            transcriptId,
                            contextUser,
                            ntRes.NotetakerSessionID,
                        );
                    }
                } else {
                    notReadyStatus = ntRes.Status === 'NotReady' ? 'TRANSCRIPT_NOT_READY' : 'NO_SOURCE';
                    notReadyMessage = ntRes.Message;
                }
            }

            if (!plainText && !wantsNotetakerSource) {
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
                } else {
                    // Fallback: check unlinked MJ Notetaker sessions hosted directly on this meeting when no explicit override was requested
                    if (!hasExplicitOverride) {
                        const ntRes = await new MJNotetakerTranscriptSource(this.provider).ReadForMeeting(
                            meeting.ID,
                            contextUser,
                        );
                        if (ntRes.Status === 'Ready' && ntRes.PlainText?.trim()) {
                            plainText = ntRes.PlainText;
                            transcriptId = ntRes.TranscriptID;
                            sourceKey = ntRes.SourceKey;
                            speakers = ntRes.Speakers;
                            if (transcriptId && IsValidUUID(transcriptId)) {
                                await this.ensureMeetingTranscriptLink(
                                    meeting.ID,
                                    transcriptId,
                                    contextUser,
                                    ntRes.NotetakerSessionID,
                                );
                            }
                        } else if (ntRes.Status === 'NotReady') {
                            notReadyStatus = 'TRANSCRIPT_NOT_READY';
                            notReadyMessage = ntRes.Message;
                        }
                    }
                    if (!plainText && !notReadyStatus) {
                        if (retrieved.Status === 'NotReady') {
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
            }
        }

        if (!plainText) {
            const status: TranscriptProcessingStatus = notReadyStatus ?? 'NO_SOURCE';
            return {
                Status: status,
                MeetingID: meeting.ID,
                MeetingName: meeting.Name,
                Scope: requestedScope,
                TranscriptID: null,
                SourceKey: null,
                NoteID: null,
                Summary: null,
                Speakers: [],
                Decisions: [],
                PersistedDecisionIDs: [],
                MatchedExistingTasks: [],
                ProposedNewCommitments: [],
                Message:
                    notReadyMessage ??
                    (status === 'TRANSCRIPT_NOT_READY'
                        ? `No transcript is ready yet for meeting "${meeting.Name}". Retry on the next wake.`
                        : `No configured transcript source matched meeting "${meeting.Name}" (attach a transcript file or configure a meeting provider credential).`),
            };
        }

        const note = await this.draftMeetingNote(
            meeting.ID,
            plainText,
            transcriptId,
            requestedScope,
            input,
            contextUser,
        );
        const proposals = parseProposedTasks(note.ProposedTasks);
        const decisions = Array.from(
            new Set(ExtractDecisionsFromText(`${plainText}\n${note.Body ?? ''}`).map((d) => d.trim()).filter(Boolean)),
        );
        const persistedDecisionIDs = await this.persistMeetingDecisions(
            meeting,
            note,
            transcriptId,
            requestedScope,
            callerPersonId,
            decisions,
            contextUser,
        );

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
            Scope: requestedScope,
            TranscriptID: transcriptId,
            SourceKey: sourceKey,
            NoteID: note.ID,
            Summary: note.Body,
            Speakers: speakers,
            Decisions: decisions,
            PersistedDecisionIDs: persistedDecisionIDs,
            MatchedExistingTasks: dedup.MatchedExistingTasks,
            ProposedNewCommitments: dedup.ProposedNewCommitments,
            Message:
                `Processed transcript for "${meeting.Name}" (${sourceKey}): ` +
                `${persistedDecisionIDs.length} decision(s) recorded, ` +
                `${dedup.ProposedNewCommitments.length} new commitment(s) proposed, ` +
                `${dedup.MatchedExistingTasks.length} matched existing task(s).`,
        };
    }

    /**
     * Polls configured core transcript providers for a completed meeting without drafting notes yet.
     * Used by `MeetingEndedTranscriptPollJob` during its bounded retry window; idempotently links
     * any newly retrieved `MJ: Transcripts` row via `MJ_BizApps_Tasks: Meeting Transcripts`.
     */
    public async PollMeetingTranscript(
        meeting: Pick<mjBizAppsTasksMeetingEntity, 'ID' | 'Name' | 'StartsAt' | 'EndsAt' | 'VideoJoinURL' | 'VideoMeetingID'>,
        organizerEmail: string | null,
        contextUser: UserInfo,
    ): Promise<PollMeetingTranscriptResult> {
        const meetingEntity = (this.provider.Entities ?? []).find(
            (e) => e.Name.toLowerCase() === MEETINGS_ENTITY.toLowerCase(),
        );
        const retrieved = await this.retrieveTranscript(
            {
                Title: meeting.Name,
                JoinUrl: meeting.VideoJoinURL ?? null,
                ExternalMeetingID: meeting.VideoMeetingID ?? null,
                OrganizerEmail: organizerEmail,
                StartsAt: meeting.StartsAt ? new Date(meeting.StartsAt) : null,
                EndsAt: meeting.EndsAt ? new Date(meeting.EndsAt) : null,
                HostEntityID: meetingEntity?.ID ?? null,
                HostRecordID: meetingEntity?.ID ? meeting.ID : null,
            },
            contextUser,
            { MetadataProvider: this.provider },
        );

        if (retrieved.Status === 'Ready' && retrieved.TranscriptID && IsValidUUID(retrieved.TranscriptID)) {
            await this.ensureMeetingTranscriptLink(meeting.ID, retrieved.TranscriptID, contextUser);
            return {
                Status: 'Ready',
                TranscriptID: retrieved.TranscriptID,
                Message: retrieved.Message || `Transcript linked for "${meeting.Name}".`,
            };
        }

        if (retrieved.Status === 'NotReady') {
            return {
                Status: 'NotReady',
                TranscriptID: null,
                Message: retrieved.Message || `Transcript not ready yet for "${meeting.Name}".`,
            };
        }

        return {
            Status: 'NoSource',
            TranscriptID: null,
            Message:
                retrieved.Message ||
                `No platform transcript is available for "${meeting.Name}" (meetings hosted in external tenants or without recording/transcription enabled cannot be fetched automatically).`,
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
        notetakerSessionId: string | null = null,
    ): Promise<void> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const existingRes = await rv.RunView<
            Pick<mjBizAppsTasksMeetingTranscriptEntity, 'ID' | 'TranscriptID' | 'NotetakerSessionID' | 'IsPrimary'>
        >(
            {
                EntityName: MEETING_TRANSCRIPTS_ENTITY,
                ExtraFilter: `MeetingID = '${EscapeSQLString(meetingId)}'`,
                Fields: ['ID', 'TranscriptID', 'NotetakerSessionID', 'IsPrimary'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const rows = existingRes.Success ? (existingRes.Results ?? []) : [];
        const existingMatch = rows.find((r) => r.TranscriptID.toLowerCase() === transcriptId.toLowerCase());
        if (existingMatch) {
            // ADV-8 & ADV-11: Best-effort backfill of NotetakerSessionID when an existing link lacked it
            if (notetakerSessionId && IsValidUUID(notetakerSessionId) && !existingMatch.NotetakerSessionID) {
                try {
                    const linkEntity = await this.provider.GetEntityObject<mjBizAppsTasksMeetingTranscriptEntity>(
                        MEETING_TRANSCRIPTS_ENTITY,
                        contextUser,
                    );
                    if (await linkEntity.Load(existingMatch.ID)) {
                        linkEntity.NotetakerSessionID = notetakerSessionId;
                        if (!(await linkEntity.Save())) {
                            LogError(
                                `MeetingTranscriptService: best-effort NotetakerSessionID backfill declined for link '${existingMatch.ID}': ${entityFailure(linkEntity)}`,
                            );
                        }
                    }
                } catch (err) {
                    LogError(
                        `MeetingTranscriptService: best-effort NotetakerSessionID backfill error for link '${existingMatch.ID}': ${err instanceof Error ? err.message : String(err)}`,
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
        link.MeetingID = meetingId;
        link.TranscriptID = transcriptId;
        if (notetakerSessionId && IsValidUUID(notetakerSessionId)) {
            link.NotetakerSessionID = notetakerSessionId;
        }
        link.IsPrimary = !hasPrimary;
        link.LinkedByUserID = contextUser.ID;
        link.LinkedAt = new Date();
        if (!(await link.Save())) {
            throw new Error(
                `Failed to link transcript '${transcriptId}' to meeting '${meetingId}': ${entityFailure(link)}`,
            );
        }
    }

    private async persistMeetingDecisions(
        meeting: mjBizAppsTasksMeetingEntity,
        note: mjBizAppsTasksMeetingNoteEntity,
        transcriptId: string | null,
        scope: mjBizAppsTasksMeetingNoteEntity['Scope'],
        callerPersonId: string | null,
        decisions: ReadonlyArray<string>,
        contextUser: UserInfo,
    ): Promise<string[]> {
        if (decisions.length === 0) return [];
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);

        // Load normalized transcript segments when available so decisions carry real TranscriptSegmentID & PassageRef citations.
        let segments: RawTranscriptSegmentRow[] = [];
        if (transcriptId && IsValidUUID(transcriptId)) {
            const segRes = await rv.RunView<RawTranscriptSegmentRow>(
                {
                    EntityName: CORE_TRANSCRIPT_SEGMENT_ENTITY,
                    ExtraFilter: `TranscriptID = '${EscapeSQLString(transcriptId)}'`,
                    Fields: ['ID', 'StartMs', 'EndMs', 'Text'],
                    OrderBy: 'Sequence ASC',
                    MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
                    ResultType: 'simple',
                },
                contextUser,
            );
            if (segRes.Success && Array.isArray(segRes.Results)) {
                segments = segRes.Results;
            }
        }

        // Load existing decisions for this meeting + scope + owner to keep repeated processing idempotent.
        const existingRes = await rv.RunView<Pick<mjBizAppsTasksMeetingDecisionEntity, 'ID' | 'DecisionText' | 'Scope' | 'OwnerUserID'>>(
            {
                EntityName: MEETING_DECISIONS_ENTITY,
                ExtraFilter:
                    `MeetingID = '${EscapeSQLString(meeting.ID)}' ` +
                    `AND Scope = '${EscapeSQLString(scope)}'`,
                Fields: ['ID', 'DecisionText', 'Scope', 'OwnerUserID'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const existingNormalized = new Map<string, string>();
        for (const row of existingRes.Success ? (existingRes.Results ?? []) : []) {
            if (scope === 'Private' && row.OwnerUserID && row.OwnerUserID.toLowerCase() !== contextUser.ID.toLowerCase()) {
                continue;
            }
            const key = (row.DecisionText ?? '').trim().toLowerCase();
            if (key) existingNormalized.set(key, row.ID);
        }

        const persistedIds: string[] = [];
        const decidedAt = meeting.EndsAt ? new Date(meeting.EndsAt) : new Date();

        for (const rawDecision of decisions) {
            const cleanText = rawDecision.trim();
            if (!cleanText) continue;
            const normKey = cleanText.toLowerCase();
            const existingId = existingNormalized.get(normKey);
            if (existingId) {
                persistedIds.push(existingId);
                continue;
            }

            const matchedSegment = findMatchingSegmentForText(cleanText, segments);
            const decision = await this.provider.GetEntityObject<mjBizAppsTasksMeetingDecisionEntity>(
                MEETING_DECISIONS_ENTITY,
                contextUser,
            );
            decision.NewRecord();
            decision.MeetingID = meeting.ID;
            decision.MeetingNoteID = note.ID;
            decision.Scope = scope;
            decision.OwnerUserID = contextUser.ID;
            decision.OwnerPersonID = callerPersonId ?? null;
            decision.Status = 'Proposed';
            const maxTitleChars = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.MeetingDecisionTitleMaxChars;
            decision.Title =
                cleanText.length > maxTitleChars ? `${cleanText.slice(0, maxTitleChars - 3)}...` : cleanText;
            decision.DecisionText = cleanText;
            decision.DecidedAt = Number.isNaN(decidedAt.getTime()) ? new Date() : decidedAt;
            decision.TranscriptSegmentID = matchedSegment?.ID ?? null;
            decision.PassageRef = matchedSegment
                ? `t=${formatMsAsTimestamp(matchedSegment.StartMs)}-${formatMsAsTimestamp(matchedSegment.EndMs)}`
                : null;

            if (!(await decision.Save())) {
                throw new Error(
                    `Failed to persist meeting decision for meeting '${meeting.ID}': ${entityFailure(decision)}`,
                );
            }
            persistedIds.push(decision.ID);
            existingNormalized.set(normKey, decision.ID);
        }

        return persistedIds;
    }

    private async draftMeetingNote(
        meetingID: string,
        plainText: string,
        transcriptId: string | null,
        scope: mjBizAppsTasksMeetingNoteEntity['Scope'],
        input: ProcessMeetingTranscriptInput,
        contextUser: UserInfo,
    ): Promise<mjBizAppsTasksMeetingNoteEntity> {
        const notesService = new MeetingNotesService(this.provider);
        if (input.PromptRunner) {
            return notesService.draftFromTranscript(meetingID, plainText, contextUser, {
                transcriptId,
                scope,
                promptRunner: input.PromptRunner,
            });
        }

        try {
            return await notesService.draftFromTranscript(meetingID, plainText, contextUser, {
                transcriptId,
                scope,
            });
        } catch (err) {
            const allowFallback = input.AllowHeuristicFallback !== false;
            const msg = err instanceof Error ? err.message : String(err);
            const isNoRuntime =
                /No AI prompt runtime|not configured or active|did not return a valid meeting summary|No suitable model found|No valid API credentials/i.test(
                    msg,
                );
            if (!allowFallback || !isNoRuntime) {
                throw err;
            }
            return notesService.draftFromTranscript(meetingID, plainText, contextUser, {
                transcriptId,
                scope,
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
