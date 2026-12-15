/**
 * Meeting Ended & Bounded Transcript Retry Poller Scheduled Job (Chief of Staff Tasks plan, Phase T2).
 *
 * Responsibilities:
 * 1. Marks meetings whose `EndsAt <= now` and `Status IN ('Scheduled', 'InProgress')` as `'Completed'`
 *    (which also triggers `MeetingEntityServer`'s after-commit transcript wake).
 * 2. Polls recently completed video meetings (`VideoJoinURL`, `VideoMeetingID`, or `MeetingProviderID`
 *    present; in-person meetings without a video source are skipped without notifying participants)
 *    that do not yet have a linked `MJ_BizApps_Tasks: Meeting Transcripts` row.
 * 3. Persists retry state (`TranscriptFetchAttempts`, `TranscriptLastAttemptAt`, `TranscriptNextRetryAt`,
 *    `TranscriptFetchStatus`, `TranscriptLastError`) directly on `MJ_BizApps_Tasks: Meetings` so retry
 *    counts and one-time exhaustion notices survive MJAPI restarts and multi-instance deployments.
 * 4. Spaces attempts evenly across the configured window (`windowMs / maxAttempts`, default 24h / 6 = 4h)
 *    and skips meetings until `TranscriptNextRetryAt <= now`.
 * 5. On `Ready`, relies on `MeetingTranscriptEntityServer`'s post-commit wake (no duplicate wake); on
 *    `NoSource` or attempt exhaustion, persists `TranscriptFetchStatus = 'Exhausted'` and sends ONE
 *    `MeetingTranscriptUnavailable` notice explaining platform recording/transcription prerequisites.
 *
 * Configuration (optional): `{ "WindowHours": 24, "MaxAttempts": 6 }`.
 */
import { Metadata, RunView, ValidationResult, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import type { MJScheduledJobEntity } from '@memberjunction/core-entities';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, RegisterClass } from '@memberjunction/global';
import { BaseScheduledJob, type ScheduledJobExecutionContext } from '@memberjunction/scheduling-engine';
import type { NotificationContent, ScheduledJobResult } from '@memberjunction/scheduling-base-types';
import {
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_TRANSCRIPT_ENTITY,
    TasksLimitsResolver,
    entityFailure,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksMeetingEntity } from '@mj-biz-apps/tasks-entities';
import { wakeMeetingParticipantsForTranscript } from '@mj-biz-apps/tasks-entities-server';
import {
    MeetingTranscriptService,
    type PollMeetingTranscriptResult,
} from '@mj-biz-apps/tasks-actions';

export type PollMeetingTranscriptFn = (
    meeting: Pick<mjBizAppsTasksMeetingEntity, 'ID' | 'Name' | 'StartsAt' | 'EndsAt' | 'VideoJoinURL' | 'VideoMeetingID'>,
    organizerEmail: string | null,
    contextUser: UserInfo,
) => Promise<PollMeetingTranscriptResult>;

interface RawEndedMeetingRow {
    ID: string;
    Name: string;
    Status: mjBizAppsTasksMeetingEntity['Status'];
    StartsAt: Date | string;
    EndsAt: Date | string;
    VideoJoinURL?: string | null;
    VideoMeetingID?: string | null;
    MeetingProviderID?: string | null;
    OrganizerPersonID: string;
    TranscriptFetchStatus?: mjBizAppsTasksMeetingEntity['TranscriptFetchStatus'] | null;
    TranscriptFetchAttempts?: number | null;
    TranscriptNextRetryAt?: Date | string | null;
}

export interface MeetingEndedPollDetails {  // case-violation-ok-legacy-back-compat: Published exported type contract — preserved for zero-breakage rollout
    markedCompleted: number;
    polledMeetings: number;
    skippedBackoffOrInPerson: number;
    transcriptsLinked: number;
    stillPending: number;
    exhaustedOrUnavailable: number;
    failures: string[];
}

@RegisterClass(BaseScheduledJob, 'ScheduledJobMeetingEndedTranscriptPoll')
export class MeetingEndedTranscriptPollJob extends BaseScheduledJob {
    constructor(
        private readonly providerOverride?: IMetadataProvider,
        private readonly pollMeetingFn?: PollMeetingTranscriptFn,
        private readonly nowProvider: () => Date = () => new Date(),
    ) {
        super();
    }

    async Execute(context: ScheduledJobExecutionContext): Promise<ScheduledJobResult> {
        const { ContextUser } = context;
        const provider = this.providerOverride ?? Metadata.Provider;
        const { windowHours, maxAttempts } = this.resolveConfig(context);
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const now = this.nowProvider();
        const nowMs = now.getTime();
        const nowIso = now.toISOString();
        const windowMs = windowHours * 60 * 60 * 1000;
        const windowStartIso = new Date(nowMs - windowMs).toISOString();
        const retrySpacingMs = Math.max(
            limits.Tuning.TranscriptPollMinSpacingMs,
            Math.floor(windowMs / Math.max(1, maxAttempts)),
        );

        const details: MeetingEndedPollDetails = {
            markedCompleted: 0,
            polledMeetings: 0,
            skippedBackoffOrInPerson: 0,
            transcriptsLinked: 0,
            stillPending: 0,
            exhaustedOrUnavailable: 0,
            failures: [],
        };

        try {
            const rv = RunView.FromMetadataProvider(provider);

            // 1. Mark past-EndsAt Scheduled/InProgress meetings within the retry window as Completed
            const openEndedRes = await rv.RunView<Pick<RawEndedMeetingRow, 'ID' | 'Name'>>(
                {
                    EntityName: MEETING_ENTITY,
                    ExtraFilter:
                        `Status IN ('Scheduled', 'InProgress') ` +
                        `AND EndsAt >= '${EscapeSQLString(windowStartIso)}' ` +
                        `AND EndsAt <= '${EscapeSQLString(nowIso)}'`,
                    Fields: ['ID', 'Name'],
                    OrderBy: 'EndsAt DESC',
                    MaxRows: limits.ResourceGuards.StandardBatchMaxRows,
                    ResultType: 'simple',
                },
                ContextUser,
            );
            if (!openEndedRes.Success) {
                throw new Error(`Could not query ended meetings: ${openEndedRes.ErrorMessage}`);
            }

            for (const row of openEndedRes.Results ?? []) {
                try {
                    const meeting = await provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(
                        MEETING_ENTITY,
                        ContextUser,
                    );
                    if (await meeting.Load(row.ID)) {
                        if (meeting.Status === 'Scheduled' || meeting.Status === 'InProgress') {
                            meeting.Status = 'Completed';
                            if (await meeting.Save()) {
                                details.markedCompleted += 1;
                            } else {
                                details.failures.push(`Complete ${row.ID}: ${entityFailure(meeting)}`);
                            }
                        }
                    }
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    details.failures.push(`Complete ${row.ID}: ${msg}`);
                }
            }

            // 2. Poll recently Completed meetings within the bounded window that have not reached terminal fetch state
            const recentCompletedRes = await rv.RunView<RawEndedMeetingRow>(
                {
                    EntityName: MEETING_ENTITY,
                    ExtraFilter:
                        `Status = 'Completed' ` +
                        `AND EndsAt >= '${EscapeSQLString(windowStartIso)}' ` +
                        `AND EndsAt <= '${EscapeSQLString(nowIso)}' ` +
                        `AND (TranscriptFetchStatus IS NULL OR TranscriptFetchStatus NOT IN ('Completed', 'Exhausted', 'Failed'))`,
                    Fields: [
                        'ID',
                        'Name',
                        'Status',
                        'StartsAt',
                        'EndsAt',
                        'VideoJoinURL',
                        'VideoMeetingID',
                        'MeetingProviderID',
                        'OrganizerPersonID',
                        'TranscriptFetchStatus',
                        'TranscriptFetchAttempts',
                        'TranscriptNextRetryAt',
                    ],
                    OrderBy: 'EndsAt DESC',
                    MaxRows: limits.ResourceGuards.StandardBatchMaxRows,
                    ResultType: 'simple',
                },
                ContextUser,
            );
            if (!recentCompletedRes.Success) {
                throw new Error(`Could not query completed meetings for transcript polling: ${recentCompletedRes.ErrorMessage}`);
            }

            const completedMeetings = recentCompletedRes.Results ?? [];
            const validIds = completedMeetings.map((m) => m.ID).filter((id) => IsValidUUID(id));
            const meetingsWithTranscript = new Set<string>();
            if (validIds.length > 0) {
                const inList = validIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
                const existingLinksRes = await rv.RunView<{ MeetingID: string }>(
                    {
                        EntityName: MEETING_TRANSCRIPT_ENTITY,
                        ExtraFilter: `MeetingID IN (${inList})`,
                        Fields: ['MeetingID'],
                        MaxRows: limits.ResourceGuards.WorkflowBatchMaxRows,
                        ResultType: 'simple',
                    },
                    ContextUser,
                );
                if (!existingLinksRes.Success) {
                    throw new Error(`Could not query existing meeting transcripts: ${existingLinksRes.ErrorMessage}`);
                }
                for (const link of existingLinksRes.Results ?? []) {
                    meetingsWithTranscript.add(NormalizeUUID(link.MeetingID));
                }
            }

            const transcriptService = new MeetingTranscriptService(provider);
            const poller: PollMeetingTranscriptFn =
                this.pollMeetingFn ??
                ((m, email, user) => transcriptService.PollMeetingTranscript(m, email, user));

            for (const row of completedMeetings) {
                const normId = NormalizeUUID(row.ID);

                // Skip in-person / non-video meetings completely (never notify participants about missing platform transcripts)
                const hasVideoSource = Boolean(
                    row.VideoJoinURL?.trim() || row.VideoMeetingID?.trim() || row.MeetingProviderID?.trim(),
                );
                if (!hasVideoSource) {
                    details.skippedBackoffOrInPerson += 1;
                    continue;
                }

                // Already linked via webhook or manual upload -> mark TranscriptFetchStatus = 'Completed'
                if (meetingsWithTranscript.has(normId)) {
                    await this.persistFetchState(provider, row.ID, ContextUser, {
                        status: 'Completed',
                        attempts: row.TranscriptFetchAttempts ?? 0,
                        lastAttemptAt: now,
                        nextRetryAt: null,
                        lastError: null,
                    }, details.failures);
                    continue;
                }

                // Respect persisted terminal state or attempt cap
                const priorAttempts = Math.max(0, Number(row.TranscriptFetchAttempts ?? 0));
                if (
                    row.TranscriptFetchStatus === 'Completed' ||
                    row.TranscriptFetchStatus === 'Exhausted' ||
                    row.TranscriptFetchStatus === 'Failed' ||
                    priorAttempts >= maxAttempts
                ) {
                    continue;
                }

                // Respect persisted backoff spacing across the retry window
                if (row.TranscriptNextRetryAt) {
                    const nextRetryMs = new Date(row.TranscriptNextRetryAt).getTime();
                    if (!Number.isNaN(nextRetryMs) && nowMs < nextRetryMs) {
                        details.skippedBackoffOrInPerson += 1;
                        continue;
                    }
                }

                details.polledMeetings += 1;
                const nextAttempts = priorAttempts + 1;

                try {
                    const organizerEmail = await this.resolveOrganizerEmail(provider, row.ID, ContextUser);
                    const pollResult = await poller(
                        {
                            ID: row.ID,
                            Name: row.Name,
                            StartsAt: new Date(row.StartsAt),
                            EndsAt: new Date(row.EndsAt),
                            VideoJoinURL: row.VideoJoinURL ?? null,
                            VideoMeetingID: row.VideoMeetingID ?? null,
                        },
                        organizerEmail,
                        ContextUser,
                    );

                    if (pollResult.Status === 'Ready' && pollResult.TranscriptID) {
                        details.transcriptsLinked += 1;
                        // MeetingTranscriptEntityServer already triggers MeetingTranscriptAttached wake on link Save (no duplicate wake).
                        await this.persistFetchState(provider, row.ID, ContextUser, {
                            status: 'Completed',
                            attempts: nextAttempts,
                            lastAttemptAt: now,
                            nextRetryAt: null,
                            lastError: null,
                        }, details.failures);
                    } else if (pollResult.Status === 'NotReady' && nextAttempts < maxAttempts) {
                        details.stillPending += 1;
                        await this.persistFetchState(provider, row.ID, ContextUser, {
                            status: 'Pending',
                            attempts: nextAttempts,
                            lastAttemptAt: now,
                            nextRetryAt: new Date(nowMs + retrySpacingMs),
                            lastError: pollResult.Message,
                        }, details.failures);
                    } else {
                        // Either NoSource (e.g. external tenant) OR attempt cap reached -> persist Exhausted FIRST, then notify ONCE
                        const reason =
                            pollResult.Status === 'NotReady'
                                ? `No transcript appeared for "${row.Name}" after ${nextAttempts} check(s) across the ${windowHours}-hour retry window. Ensure cloud recording with transcription is enabled in Zoom/Teams/Meet, or upload a transcript manually.`
                                : pollResult.Message;
                        const persisted = await this.persistFetchState(provider, row.ID, ContextUser, {
                            status: 'Exhausted',
                            attempts: nextAttempts,
                            lastAttemptAt: now,
                            nextRetryAt: null,
                            lastError: reason,
                        }, details.failures);
                        if (persisted) {
                            details.exhaustedOrUnavailable += 1;
                            await wakeMeetingParticipantsForTranscript({
                                meetingID: row.ID,
                                meetingName: row.Name,
                                organizerPersonID: row.OrganizerPersonID,
                                eventType: 'MeetingTranscriptUnavailable',
                                hasTranscriptFile: false,
                                excludeActingUser: false,
                                customWakeReason: reason,
                                actingUser: ContextUser,
                                provider,
                            });
                        }
                    }
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    details.failures.push(`Poll ${row.ID}: ${msg}`);
                    await this.persistFetchState(provider, row.ID, ContextUser, {
                        status: nextAttempts >= maxAttempts ? 'Failed' : 'Pending',
                        attempts: nextAttempts,
                        lastAttemptAt: now,
                        nextRetryAt: nextAttempts >= maxAttempts ? null : new Date(nowMs + retrySpacingMs),
                        lastError: msg,
                    }, details.failures);
                }
            }

            this.log(
                `MeetingEndedTranscriptPollJob: completed=${details.markedCompleted}, polled=${details.polledMeetings}, ` +
                `skipped=${details.skippedBackoffOrInPerson}, linked=${details.transcriptsLinked}, ` +
                `pending=${details.stillPending}, exhausted=${details.exhaustedOrUnavailable}, failures=${details.failures.length}`,
            );

            return {
                Success: details.failures.length === 0,
                ErrorMessage: details.failures.length ? details.failures.join('; ') : undefined,
                Details: {
                    markedCompleted: details.markedCompleted,
                    polledMeetings: details.polledMeetings,
                    skippedBackoffOrInPerson: details.skippedBackoffOrInPerson,
                    transcriptsLinked: details.transcriptsLinked,
                    stillPending: details.stillPending,
                    exhaustedOrUnavailable: details.exhaustedOrUnavailable,
                    failures: details.failures,
                },
            };
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            this.logError('MeetingEndedTranscriptPollJob failed', err);
            return { Success: false, ErrorMessage: msg };
        }
    }

    ValidateConfiguration(_schedule: MJScheduledJobEntity): ValidationResult {
        const result = new ValidationResult();
        result.Success = true;
        return result;
    }

    FormatNotification(_context: ScheduledJobExecutionContext, result: ScheduledJobResult): NotificationContent {
        const d = (result.Details ?? {}) as Partial<MeetingEndedPollDetails>;
        const failures = d.failures?.length ?? 0;
        return {
            Subject: `Meeting transcript poll: ${d.transcriptsLinked ?? 0} linked, ${d.markedCompleted ?? 0} ended`,
            Body: failures
                ? `${failures} error(s) occurred: ${d.failures?.join('; ')}`
                : `Completed ${d.markedCompleted ?? 0} meeting(s), polled ${d.polledMeetings ?? 0}, linked ${d.transcriptsLinked ?? 0} transcript(s).`,
            Priority: failures ? 'High' : 'Low',
        };
    }

    private resolveConfig(context: ScheduledJobExecutionContext): { windowHours: number; maxAttempts: number } {
        const configuration = (context as { Configuration?: unknown }).Configuration;
        let parsed: Record<string, unknown> | null = null;
        if (typeof configuration === 'string') {
            try {
                parsed = JSON.parse(configuration) as Record<string, unknown>;
            } catch {
                parsed = null;
            }
        } else if (configuration && typeof configuration === 'object') {
            parsed = configuration as Record<string, unknown>;
        }
        const tuning = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning;
        const rawWindow = Number(parsed?.WindowHours);
        const rawAttempts = Number(parsed?.MaxAttempts);
        return {
            windowHours:
                Number.isFinite(rawWindow) && rawWindow > 0
                    ? Math.min(rawWindow, tuning.TranscriptPollMaxWindowHours)
                    : tuning.TranscriptPollDefaultWindowHours,
            maxAttempts:
                Number.isFinite(rawAttempts) && rawAttempts > 0
                    ? Math.min(Math.floor(rawAttempts), tuning.TranscriptPollMaxAttemptsCeiling)
                    : tuning.TranscriptPollDefaultMaxAttempts,
        };
    }

    private async persistFetchState(
        provider: IMetadataProvider,
        meetingId: string,
        contextUser: UserInfo,
        state: {
            status: mjBizAppsTasksMeetingEntity['TranscriptFetchStatus'];
            attempts: number;
            lastAttemptAt: Date;
            nextRetryAt: Date | null;
            lastError: string | null;
        },
        failures: string[],
    ): Promise<boolean> {
        try {
            const meeting = await provider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, contextUser);
            if (!(await meeting.Load(meetingId))) {
                failures.push(`PersistFetchState ${meetingId}: could not load meeting`);
                return false;
            }
            meeting.TranscriptFetchStatus = state.status;
            meeting.TranscriptFetchAttempts = state.attempts;
            meeting.TranscriptLastAttemptAt = state.lastAttemptAt;
            meeting.TranscriptNextRetryAt = state.nextRetryAt;
            meeting.TranscriptLastError = state.lastError;
            if (!(await meeting.Save())) {
                failures.push(`PersistFetchState ${meetingId}: ${entityFailure(meeting)}`);
                return false;
            }
            return true;
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            failures.push(`PersistFetchState ${meetingId}: ${msg}`);
            return false;
        }
    }

    private async resolveOrganizerEmail(
        provider: IMetadataProvider,
        meetingId: string,
        contextUser: UserInfo,
    ): Promise<string | null> {
        const rv = RunView.FromMetadataProvider(provider);
        const res = await rv.RunView<{ Email?: string | null }>(
            {
                EntityName: MEETING_ATTENDEE_ENTITY,
                ExtraFilter: `MeetingID = '${EscapeSQLString(meetingId)}' AND Role = 'Organizer'`,
                Fields: ['Email'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            contextUser,
        );
        return res.Success ? (res.Results?.[0]?.Email ?? null) : null;
    }
}
