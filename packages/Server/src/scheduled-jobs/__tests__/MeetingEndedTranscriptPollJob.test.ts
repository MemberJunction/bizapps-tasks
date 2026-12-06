import { describe, it, expect, beforeEach, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { ScheduledJobExecutionContext } from '@memberjunction/scheduling-engine';

const { runViewMock, wakeMock } = vi.hoisted(() => ({
    runViewMock: vi.fn(),
    wakeMock: vi.fn(),
}));

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return { ...actual, RegisterClass: () => () => {} };
});
vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        RunView: class {
            public static FromMetadataProvider = () => ({ RunView: runViewMock });
            public RunView = runViewMock;
        },
    };
});
vi.mock('@memberjunction/scheduling-engine', () => ({
    BaseScheduledJob: class {
        protected log = vi.fn();
        protected logError = vi.fn();
    },
}));
vi.mock('@mj-biz-apps/tasks-entities-server', () => ({
    wakeMeetingParticipantsForTranscript: wakeMock,
}));

import { MeetingEndedTranscriptPollJob } from '../MeetingEndedTranscriptPollJob.js';

const SYSTEM_USER = { ID: '99999999-9999-4999-8999-999999999999', Name: 'System', Type: 'Owner' } as UserInfo;
const MEETING_ENDED = '22222222-2222-4222-8222-222222222201';
const MEETING_RETRY = '22222222-2222-4222-8222-222222222202';
const MEETING_IN_PERSON = '22222222-2222-4222-8222-222222222203';
const TRANSCRIPT_1 = '66666666-6666-4666-8666-666666666601';

describe('MeetingEndedTranscriptPollJob (Phase T2)', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        wakeMock.mockResolvedValue(1);
    });

    it('marks past-EndsAt meetings Completed, skips in-person meetings, persists backoff/exhaustion state on Meeting across restarts, and avoids duplicate Ready wakes', async () => {
        // In-memory DB table backing Meeting persistence across simulated restarts (new job instances)
        const meetingsDb = new Map<string, Record<string, unknown>>([
            [
                MEETING_ENDED,
                {
                    ID: MEETING_ENDED,
                    Name: 'Ended Video Sync',
                    Status: 'Scheduled',
                    StartsAt: '2026-12-05T10:00:00Z',
                    EndsAt: '2026-12-05T11:00:00Z',
                    VideoJoinURL: 'https://zoom.us/j/111',
                    VideoMeetingID: '111',
                    OrganizerPersonID: 'p-1',
                    TranscriptFetchStatus: 'Not Started',
                    TranscriptFetchAttempts: 0,
                    TranscriptNextRetryAt: null,
                    TranscriptLastAttemptAt: null,
                    TranscriptLastError: null,
                },
            ],
            [
                MEETING_RETRY,
                {
                    ID: MEETING_RETRY,
                    Name: 'Retry Video Sync',
                    Status: 'Completed',
                    StartsAt: '2026-12-05T10:00:00Z',
                    EndsAt: '2026-12-05T11:00:00Z',
                    VideoJoinURL: 'https://zoom.us/j/222',
                    VideoMeetingID: '222',
                    OrganizerPersonID: 'p-1',
                    TranscriptFetchStatus: 'Not Started',
                    TranscriptFetchAttempts: 0,
                    TranscriptNextRetryAt: null,
                    TranscriptLastAttemptAt: null,
                    TranscriptLastError: null,
                },
            ],
            [
                MEETING_IN_PERSON,
                {
                    ID: MEETING_IN_PERSON,
                    Name: 'Coffee Walk',
                    Status: 'Completed',
                    StartsAt: '2026-12-05T10:00:00Z',
                    EndsAt: '2026-12-05T11:00:00Z',
                    VideoJoinURL: null,
                    VideoMeetingID: null,
                    MeetingProviderID: null,
                    OrganizerPersonID: 'p-1',
                    TranscriptFetchStatus: 'Not Started',
                    TranscriptFetchAttempts: 0,
                    TranscriptNextRetryAt: null,
                },
            ],
        ]);

        const provider = {
            Entities: [],
            GetEntityObject: vi.fn().mockImplementation(async () => {
                const holder: Record<string, unknown> = {
                    Load: vi.fn().mockImplementation(async (id: string) => {
                        const row = meetingsDb.get(id);
                        if (!row) return false;
                        Object.assign(holder, row);
                        return true;
                    }),
                    Save: vi.fn().mockImplementation(async () => {
                        const id = String(holder.ID);
                        const existing = meetingsDb.get(id);
                        if (existing) {
                            Object.assign(existing, {
                                Status: holder.Status,
                                TranscriptFetchStatus: holder.TranscriptFetchStatus,
                                TranscriptFetchAttempts: holder.TranscriptFetchAttempts,
                                TranscriptNextRetryAt: holder.TranscriptNextRetryAt,
                                TranscriptLastAttemptAt: holder.TranscriptLastAttemptAt,
                                TranscriptLastError: holder.TranscriptLastError,
                            });
                        }
                        return true;
                    }),
                };
                return holder;
            }),
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const pollFn = vi.fn()
            .mockResolvedValueOnce({ Status: 'Ready', TranscriptID: TRANSCRIPT_1, Message: 'Linked' })
            .mockResolvedValueOnce({ Status: 'NotReady', TranscriptID: null, Message: 'Still processing' })
            .mockResolvedValueOnce({ Status: 'NotReady', TranscriptID: null, Message: 'Still processing' });

        const ctx = {
            ContextUser: SYSTEM_USER,
            Configuration: { WindowHours: 24, MaxAttempts: 2 }, // 12h spacing per attempt
        } as unknown as ScheduledJobExecutionContext;

        const wireRunView = (): void => {
            runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
                if (params.EntityName === 'MJ_BizApps_Tasks: Meetings' && params.ExtraFilter?.includes("Status IN ('Scheduled', 'InProgress')")) {
                    return {
                        Success: true,
                        Results: Array.from(meetingsDb.values()).filter((m) => m.Status === 'Scheduled' || m.Status === 'InProgress'),
                    };
                }
                if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                    return {
                        Success: true,
                        Results: Array.from(meetingsDb.values()).filter(
                            (m) =>
                                m.Status === 'Completed' &&
                                !['Completed', 'Exhausted', 'Failed'].includes(String(m.TranscriptFetchStatus ?? '')),
                        ),
                    };
                }
                if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Transcripts') {
                    return { Success: true, Results: [] };
                }
                if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                    return { Success: true, Results: [{ Email: 'org@example.com' }] };
                }
                return { Success: true, Results: [] };
            });
        };
        wireRunView();

        // Run 1 at T=12:00Z: completes MEETING_ENDED, skips MEETING_IN_PERSON, links MEETING_ENDED (no duplicate wake!), schedules MEETING_RETRY for T+12h
        const job1 = new MeetingEndedTranscriptPollJob(provider, pollFn, () => new Date('2026-12-05T12:00:00.000Z'));
        const res1 = await job1.Execute(ctx);
        expect(res1.Success).toBe(true);
        expect(res1.Details).toMatchObject({
            markedCompleted: 1,
            polledMeetings: 2,
            skippedBackoffOrInPerson: 1, // MEETING_IN_PERSON skipped!
            transcriptsLinked: 1,
            stillPending: 1,
            exhaustedOrUnavailable: 0,
        });
        expect(meetingsDb.get(MEETING_ENDED)?.TranscriptFetchStatus).toBe('Completed');
        expect(meetingsDb.get(MEETING_RETRY)?.TranscriptFetchStatus).toBe('Pending');
        expect(meetingsDb.get(MEETING_RETRY)?.TranscriptFetchAttempts).toBe(1);
        expect(meetingsDb.get(MEETING_RETRY)?.TranscriptNextRetryAt).toEqual(new Date('2026-12-06T00:00:00.000Z'));
        // No wake fired on Ready (MeetingTranscriptEntityServer already handles it) and no wake for in-person meeting!
        expect(wakeMock).not.toHaveBeenCalled();

        // Run 2 at T=12:15Z (fresh job instance simulating restart, BEFORE TranscriptNextRetryAt): backoff skips MEETING_RETRY!
        const job2 = new MeetingEndedTranscriptPollJob(provider, pollFn, () => new Date('2026-12-05T12:15:00.000Z'));
        const res2 = await job2.Execute(ctx);
        expect(res2.Details).toMatchObject({
            polledMeetings: 0,
            skippedBackoffOrInPerson: 2, // MEETING_IN_PERSON + MEETING_RETRY (backoff)
        });
        expect(wakeMock).not.toHaveBeenCalled();

        // Run 3 at T=00:05Z next day (fresh job instance AFTER TranscriptNextRetryAt): hits MaxAttempts=2 -> Exhausted + ONE notice!
        const job3 = new MeetingEndedTranscriptPollJob(provider, pollFn, () => new Date('2026-12-06T00:05:00.000Z'));
        const res3 = await job3.Execute(ctx);
        expect(res3.Details).toMatchObject({
            polledMeetings: 1,
            exhaustedOrUnavailable: 1,
        });
        expect(meetingsDb.get(MEETING_RETRY)?.TranscriptFetchStatus).toBe('Exhausted');
        expect(wakeMock).toHaveBeenCalledTimes(1);
        expect(wakeMock).toHaveBeenCalledWith(expect.objectContaining({
            meetingID: MEETING_RETRY,
            eventType: 'MeetingTranscriptUnavailable',
        }));

        // Run 4 after restart: Exhausted is persisted in DB -> 0 polls, 0 duplicate notices!
        wakeMock.mockClear();
        const job4 = new MeetingEndedTranscriptPollJob(provider, pollFn, () => new Date('2026-12-06T04:00:00.000Z'));
        const res4 = await job4.Execute(ctx);
        expect(res4.Details).toMatchObject({ polledMeetings: 0, exhaustedOrUnavailable: 0 });
        expect(wakeMock).not.toHaveBeenCalled();

        // Step 1 query is bounded to the retry window (ADV-9)
        const step1Calls = runViewMock.mock.calls
            .map((c) => c[0] as { EntityName: string; ExtraFilter?: string })
            .filter((p) => p.EntityName === 'MJ_BizApps_Tasks: Meetings' && p.ExtraFilter?.includes("Status IN ('Scheduled', 'InProgress')"));
        expect(step1Calls.length).toBeGreaterThan(0);
        expect(step1Calls[0].ExtraFilter).toContain('EndsAt >=');
    });

    it('ADV-10 & ADV-11: suppresses unavailable wake when persistFetchState Save fails, and aborts cleanly when existing-transcript query fails', async () => {
        const provider = {
            Entities: [],
            GetEntityObject: vi.fn().mockImplementation(async () => ({
                Load: vi.fn().mockResolvedValue(true),
                Save: vi.fn().mockResolvedValue(false),
                LatestResult: { Message: 'Validation refused' },
            })),
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const pollFn = vi.fn().mockResolvedValue({ Status: 'NoSource', TranscriptID: null, Message: 'External host' });
        const ctx = {
            ContextUser: SYSTEM_USER,
            Configuration: { WindowHours: 24, MaxAttempts: 2 },
        } as unknown as ScheduledJobExecutionContext;

        // ADV-10: Save() returns false -> Exhausted not persisted -> NO MeetingTranscriptUnavailable wake sent, failure recorded
        runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings' && params.ExtraFilter?.includes("Status IN ('Scheduled', 'InProgress')")) {
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: MEETING_RETRY,
                            Name: 'External Call',
                            Status: 'Completed',
                            StartsAt: '2026-12-05T10:00:00Z',
                            EndsAt: '2026-12-05T11:00:00Z',
                            VideoJoinURL: 'https://zoom.us/j/222',
                            VideoMeetingID: '222',
                            OrganizerPersonID: 'p-1',
                            TranscriptFetchStatus: 'Not Started',
                            TranscriptFetchAttempts: 0,
                            TranscriptNextRetryAt: null,
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Transcripts') {
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [] };
        });

        const job = new MeetingEndedTranscriptPollJob(provider, pollFn, () => new Date('2026-12-05T12:00:00.000Z'));
        const res = await job.Execute(ctx);
        expect(res.Success).toBe(false);
        expect(wakeMock).not.toHaveBeenCalled();
        expect(res.ErrorMessage).toContain('PersistFetchState');

        // ADV-11: Existing Meeting Transcripts query fails -> aborts cleanly without polling providers
        pollFn.mockClear();
        runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings' && params.ExtraFilter?.includes("Status IN ('Scheduled', 'InProgress')")) {
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: MEETING_RETRY,
                            Name: 'External Call',
                            Status: 'Completed',
                            StartsAt: '2026-12-05T10:00:00Z',
                            EndsAt: '2026-12-05T11:00:00Z',
                            VideoJoinURL: 'https://zoom.us/j/222',
                            VideoMeetingID: '222',
                            OrganizerPersonID: 'p-1',
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Transcripts') {
                return { Success: false, ErrorMessage: 'Transient DB error', Results: [] };
            }
            return { Success: true, Results: [] };
        });

        const resFail = await job.Execute(ctx);
        expect(resFail.Success).toBe(false);
        expect(resFail.ErrorMessage).toContain('Could not query existing meeting transcripts');
        expect(pollFn).not.toHaveBeenCalled();
    });
});
