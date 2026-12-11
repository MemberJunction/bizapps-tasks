import { describe, it, expect, beforeEach, vi } from 'vitest';
import type { ActionParam, ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { PersistedTranscriptResult } from '@memberjunction/meeting-providers';

const {
    checkEntityAccessMock,
    maskRecordMock,
    maskRowsMock,
    resolvePersonForUserMock,
    resolveUserIDForPersonMock,
    triggerWakeMock,
    getSystemUserMock,
    runViewMock,
    getEntityObjectMock,
    draftFromTranscriptMock,
    acceptProposedTaskMock,
    retrieveMeetingTranscriptMock,
    readPrimaryMeetingTranscriptTextMock,
    personIdForUserMock,
    entitiesList,
} = vi.hoisted(() => ({
    checkEntityAccessMock: vi.fn(),
    maskRecordMock: vi.fn(<T extends object>(rec: T): T => rec),
    maskRowsMock: vi.fn(<T extends object>(rows: readonly T[]): T[] => [...rows]),
    resolvePersonForUserMock: vi.fn(),
    resolveUserIDForPersonMock: vi.fn(),
    triggerWakeMock: vi.fn(),
    getSystemUserMock: vi.fn(),
    runViewMock: vi.fn(),
    getEntityObjectMock: vi.fn(),
    draftFromTranscriptMock: vi.fn(),
    acceptProposedTaskMock: vi.fn(),
    retrieveMeetingTranscriptMock: vi.fn(),
    readPrimaryMeetingTranscriptTextMock: vi.fn(),
    personIdForUserMock: vi.fn(),
    entitiesList: [
        { ID: 'e0000010-0000-4000-8000-000000000010', Name: 'MJ_BizApps_Tasks: Meetings' },
        { ID: 'e0000011-0000-4000-8000-000000000011', Name: 'MJ_BizApps_Tasks: Tasks' },
    ],
}));

vi.mock('@memberjunction/actions-base', () => ({}));
vi.mock('@memberjunction/actions', () => ({ BaseAction: class {} }));
vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return {
        ...actual,
        RegisterClass: () => () => {},
    };
});
vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    const providerObj = {
        Entities: entitiesList,
        GetEntityObject: getEntityObjectMock,
        RunView: runViewMock,
    };
    return {
        ...actual,
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: class {
            public static Provider = providerObj;
            public Entities = entitiesList;
            public GetEntityObject = getEntityObjectMock;
        },
        RunView: class {
            public static FromMetadataProvider = () => ({ RunView: runViewMock });
            public RunView = runViewMock;
        },
    };
});
vi.mock('@memberjunction/meeting-providers', () => ({
    RetrieveMeetingTranscript: retrieveMeetingTranscriptMock,
    NormalizeTranscriptText: (text: string) => {
        const speakers = Array.from(
            new Set(
                text
                    .split(/\r?\n/)
                    .map((line) => /^([A-Za-z][A-Za-z0-9 .'-]{0,40}):\s+/.exec(line.trim())?.[1] ?? null)
                    .filter((s): s is string => Boolean(s)),
            ),
        );
        return { Format: 'text', PlainText: text.trim(), Speakers: speakers, Segments: [] };
    },
    ExtractDecisionsFromText: (text: string) => {
        const seen = new Set<string>();
        const out: string[] = [];
        for (const rawLine of text.split(/\r?\n/)) {
            const cleaned = rawLine.trim().replace(/^[-*•]\s*/, '');
            const stripped = /^(?:DECISION|DECIDED|AGREED|RESOLVED)\s*:/i.test(cleaned)
                ? cleaned
                : cleaned.replace(/^[A-Za-z][A-Za-z0-9 .'-]{0,40}:\s+/, '');
            const match = /^(?:DECISION|DECIDED|AGREED|RESOLVED)\s*:\s*(.+)$/i.exec(stripped);
            if (!match) continue;
            const decision = match[1].trim();
            if (decision && !seen.has(decision.toLowerCase())) {
                seen.add(decision.toLowerCase());
                out.push(decision);
            }
        }
        return out;
    },
}));
vi.mock('@memberjunction/ai-core-plus', () => ({
    TypedActionPolicyGuard: {
        CheckEntityAccess: checkEntityAccessMock,
        MaskRecord: maskRecordMock,
        MaskRows: maskRowsMock,
    },
}));
vi.mock('@memberjunction/ai-agents', () => ({
    AgentWakeTriggerService: { Instance: { TriggerWakeForWorkstream: triggerWakeMock } },
}));
vi.mock('@memberjunction/generic-database-provider', () => ({
    UserCache: { Instance: { GetSystemUser: getSystemUserMock } },
}));
vi.mock('@mj-biz-apps/common-entities', () => ({
    ResolveUserIDForPerson: resolveUserIDForPersonMock,
}));
vi.mock('@mj-biz-apps/tasks-core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/tasks-core')>();
    return {
        ...actual,
        personIdForUser: personIdForUserMock,
        readPrimaryMeetingTranscriptText: readPrimaryMeetingTranscriptTextMock,
        WorkReportService: {
            Instance: {
                ResolvePersonForUser: resolvePersonForUserMock,
            },
        },
        MeetingNotesService: class {
            public draftFromTranscript = draftFromTranscriptMock;
            public acceptProposedTask = acceptProposedTaskMock;
        },
    };
});

import { MeetingTranscriptService } from '../meetings/MeetingTranscriptService.js';
import {
    AcceptMeetingCommitmentsAction,
    GetMeetingNotesAction,
    GetMyMeetingsBriefingAction,
    GetMyUpcomingMeetingsAction,
    PrepareMeetingBriefAction,
    ProcessMeetingTranscriptAction,
} from '../custom/MeetingTypedActions.js';

interface Invokable {
    InternalRunAction(params: RunActionParams): Promise<ActionResultSimple>;
}

const USER_ALICE = 'aaaa1111-1111-4111-8111-111111111111';
const USER_BOB = 'bbbb2222-2222-4222-8222-222222222222';
const SYSTEM_USER_ID = '99999999-9999-4999-8999-999999999999';
const PERSON_ALICE = '11111111-1111-4111-8111-111111111111';
const PERSON_BOB = '11111111-1111-4111-8111-111111111112';
const MEETING_1 = '22222222-2222-4222-8222-222222222201';
const MEETING_2 = '22222222-2222-4222-8222-222222222202';
const NOTE_1 = '33333333-3333-4333-8333-333333333301';
const TASK_EXISTING = '44444444-4444-4444-8444-444444444401';
const TASK_NEW = '44444444-4444-4444-8444-444444444402';
const FILE_1 = '55555555-5555-4555-8555-555555555501';
const TRANSCRIPT_1 = '66666666-6666-4666-8666-666666666601';

const aliceUser = {
    ID: USER_ALICE,
    Name: 'Alice Ng',
    Email: 'alice@example.com',
} as Partial<UserInfo> as UserInfo;

function makeParams(inputs: Record<string, string | number | boolean | null | undefined>): ActionParam[] {
    return Object.entries(inputs).map(([Name, Value]) => ({ Name, Value, Type: 'Input' as const }));
}

function makeRunParams(params: ActionParam[]): RunActionParams {
    return { ContextUser: aliceUser, Params: params } as Partial<RunActionParams> as RunActionParams;
}

function run(action: object, params: RunActionParams): Promise<ActionResultSimple> {
    return (action as Invokable).InternalRunAction(params);
}

beforeEach(() => {
    vi.clearAllMocks();
    checkEntityAccessMock.mockResolvedValue({ Allowed: true, Active: true, DeniedFieldPatterns: [] });
    resolvePersonForUserMock.mockResolvedValue({ ID: PERSON_ALICE, Email: 'alice@example.com' });
    personIdForUserMock.mockResolvedValue(PERSON_ALICE);
    resolveUserIDForPersonMock.mockResolvedValue(null);
    getSystemUserMock.mockReturnValue({ ID: SYSTEM_USER_ID, Name: 'System', Email: 'system@mj.local' });
    triggerWakeMock.mockResolvedValue({ triggered: true, resultCode: 'WAKE_SCHEDULED' });
    readPrimaryMeetingTranscriptTextMock.mockResolvedValue(null);
});

describe('MeetingTranscriptService', () => {
    it('returns TRANSCRIPT_NOT_READY when core RetrieveMeetingTranscript reports NotReady', async () => {
        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockResolvedValue({
                ID: MEETING_1,
                Name: 'Zoom Sync',
                OrganizerPersonID: PERSON_ALICE,
                StartsAt: new Date('2026-11-20T15:00:00Z'),
                EndsAt: new Date('2026-11-20T15:30:00Z'),
                VideoJoinURL: 'https://us02web.zoom.us/j/12345678901',
                VideoMeetingID: '12345678901',
                Load: vi.fn().mockResolvedValue(true),
            }),
        } as Partial<IMetadataProvider> as IMetadataProvider;

        runViewMock.mockResolvedValueOnce({ Success: true, Results: [] }); // attendees

        const fakeRetriever = vi.fn().mockResolvedValue({
            Status: 'NotReady',
            TranscriptID: null,
            TranscriptionRunID: null,
            MeetingProviderID: null,
            ExternalTranscriptKey: null,
            CredentialMode: 'User',
            Deduplicated: false,
            SegmentCount: 0,
            WordCount: 0,
            DurationMs: null,
            Speakers: [],
            PlainText: null,
            Attempts: 3,
            Message: 'Transcript still processing on Zoom.',
        } satisfies PersistedTranscriptResult);

        const service = new MeetingTranscriptService(provider, fakeRetriever);
        const result = await service.ProcessMeetingTranscript({ MeetingID: MEETING_1 }, aliceUser);
        expect(result.Status).toBe('TRANSCRIPT_NOT_READY');
        expect(result.TranscriptID).toBeNull();
        expect(draftFromTranscriptMock).not.toHaveBeenCalled();
    });

    it('delegates to core RetrieveMeetingTranscript, links MeetingTranscript, extracts decisions, and deduplicates commitments against 30-day tasks', async () => {
        const savedLinks: Array<Record<string, unknown>> = [];
        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockImplementation(async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    return {
                        ID: MEETING_1,
                        Name: 'Exec Sync',
                        OrganizerPersonID: PERSON_ALICE,
                        StartsAt: new Date('2026-11-20T15:00:00Z'),
                        EndsAt: new Date('2026-11-20T15:30:00Z'),
                        VideoJoinURL: 'https://us02web.zoom.us/j/98765432101',
                        Load: vi.fn().mockResolvedValue(true),
                    };
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Transcripts') {
                    const linkObj: Record<string, unknown> = {
                        NewRecord: vi.fn(),
                        Save: vi.fn().mockImplementation(async () => {
                            savedLinks.push({ ...linkObj });
                            return true;
                        }),
                    };
                    return linkObj;
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Decisions') {
                    return {
                        ID: '88888888-8888-4888-8888-888888888801',
                        NewRecord: vi.fn(),
                        Save: vi.fn().mockResolvedValue(true),
                    };
                }
                throw new Error(`Unexpected entity ${entityName}`);
            }),
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const fakeRetriever = vi.fn().mockResolvedValue({
            Status: 'Ready',
            TranscriptID: TRANSCRIPT_1,
            TranscriptionRunID: '77777777-7777-4777-8777-777777777701',
            MeetingProviderID: null,
            ExternalTranscriptKey: `file:${FILE_1}`,
            CredentialMode: 'LocalFile',
            Deduplicated: false,
            SegmentCount: 3,
            WordCount: 25,
            DurationMs: 12000,
            Speakers: ['Alice', 'Bob'],
            PlainText:
                'Alice: DECISION: Approve Q4 rollout.\nAlice: ACTION: Send Q4 board deck to Amith\nBob: ACTION: Book customer advisory call',
            Attempts: 1,
            Message: 'Persisted transcript.',
        } satisfies PersistedTranscriptResult);

        draftFromTranscriptMock.mockResolvedValueOnce({
            ID: NOTE_1,
            Body: '## Exec Sync — Summary',
            ProposedTasks: JSON.stringify([
                { id: 'proposal-1', title: 'Send Q4 board deck to Amith', status: 'Pending', taskId: null },
                { id: 'proposal-2', title: 'Book customer advisory call', status: 'Pending', taskId: null },
            ]),
        });

        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [] }) // attendees
            .mockResolvedValueOnce({ Success: true, Results: [] }) // existing MeetingTranscript links
            .mockResolvedValueOnce({
                Success: true,
                Results: [{ ID: '99999999-1111-4111-8111-111111111101', StartMs: 12000, EndMs: 18000, Text: 'Alice: DECISION: Approve Q4 rollout.' }],
            }) // transcript segments
            .mockResolvedValueOnce({ Success: true, Results: [] }) // existing meeting decisions
            .mockResolvedValueOnce({
                Success: true,
                Results: [
                    { ID: TASK_EXISTING, Name: 'Send Q4 board deck to Amith', Description: null, Status: 'Open', Priority: 'High' },
                ],
            }) // recent tasks
            .mockResolvedValueOnce({ Success: true, Results: [] }); // task assignments

        const service = new MeetingTranscriptService(provider, fakeRetriever);
        const result = await service.ProcessMeetingTranscript(
            { MeetingID: MEETING_1, FileID: FILE_1, SourceDriver: 'AttachedFileTranscriptSource' },
            aliceUser,
        );

        expect(result.Status).toBe('PROCESSED');
        expect(result.TranscriptID).toBe(TRANSCRIPT_1);
        expect(result.SourceKey).toBe('AttachedFileTranscriptSource');
        expect(savedLinks).toHaveLength(1);
        expect(savedLinks[0]).toMatchObject({
            MeetingID: MEETING_1,
            TranscriptID: TRANSCRIPT_1,
            IsPrimary: true,
            LinkedByUserID: USER_ALICE,
        });
        expect(draftFromTranscriptMock).toHaveBeenCalledWith(
            MEETING_1,
            expect.stringContaining('Approve Q4 rollout'),
            aliceUser,
            expect.objectContaining({ transcriptId: TRANSCRIPT_1 }),
        );
        expect(result.Decisions).toEqual(['Approve Q4 rollout.']);
        expect(result.MatchedExistingTasks).toHaveLength(1);
        expect(result.MatchedExistingTasks[0].MatchedTask.TaskID).toBe(TASK_EXISTING);
        expect(result.ProposedNewCommitments).toHaveLength(1);
        expect(result.ProposedNewCommitments[0].ProposalID).toBe('proposal-2');
    });

    it('reuses an already-linked primary core transcript without calling RetrieveMeetingTranscript', async () => {
        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockImplementation(async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Meeting Decisions') {
                    return {
                        ID: '88888888-8888-4888-8888-888888888802',
                        NewRecord: vi.fn(),
                        Save: vi.fn().mockResolvedValue(true),
                    };
                }
                return {
                    ID: MEETING_1,
                    Name: 'Product Sync',
                    OrganizerPersonID: PERSON_ALICE,
                    StartsAt: new Date('2026-11-20T15:00:00Z'),
                    EndsAt: new Date('2026-11-20T15:30:00Z'),
                    Load: vi.fn().mockResolvedValue(true),
                };
            }),
        } as Partial<IMetadataProvider> as IMetadataProvider;

        readPrimaryMeetingTranscriptTextMock.mockResolvedValueOnce({
            TranscriptID: TRANSCRIPT_1,
            PlainText: 'Alice: DECISION: Launch beta on Monday.',
        });
        draftFromTranscriptMock.mockResolvedValueOnce({
            ID: NOTE_1,
            Body: 'Summary',
            ProposedTasks: null,
        });
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [] }) // attendees
            .mockResolvedValueOnce({ Success: true, Results: [] }) // transcript segments
            .mockResolvedValueOnce({ Success: true, Results: [] }) // existing meeting decisions
            .mockResolvedValueOnce({ Success: true, Results: [] }); // recent tasks

        const fakeRetriever = vi.fn();
        const service = new MeetingTranscriptService(provider, fakeRetriever);
        const result = await service.ProcessMeetingTranscript({ MeetingID: MEETING_1 }, aliceUser);

        expect(result.Status).toBe('PROCESSED');
        expect(result.TranscriptID).toBe(TRANSCRIPT_1);
        expect(result.SourceKey).toBe('LinkedTranscript');
        expect(fakeRetriever).not.toHaveBeenCalled();
        expect(result.Decisions).toEqual(['Launch beta on Monday.']);
    });

    it('throws when persisting the MeetingTranscript link fails (ADV-7)', async () => {
        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockImplementation(async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    return {
                        ID: MEETING_1,
                        Name: 'Exec Sync',
                        OrganizerPersonID: PERSON_ALICE,
                        StartsAt: new Date('2026-11-20T15:00:00Z'),
                        EndsAt: new Date('2026-11-20T15:30:00Z'),
                        VideoJoinURL: 'https://us02web.zoom.us/j/98765432101',
                        Load: vi.fn().mockResolvedValue(true),
                    };
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Transcripts') {
                    return {
                        NewRecord: vi.fn(),
                        LatestResult: { Message: 'Unique primary link violation' },
                        Save: vi.fn().mockResolvedValue(false),
                    };
                }
                throw new Error(`Unexpected entity ${entityName}`);
            }),
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const fakeRetriever = vi.fn().mockResolvedValue({
            Status: 'Ready',
            TranscriptID: TRANSCRIPT_1,
            TranscriptionRunID: '77777777-7777-4777-8777-777777777701',
            MeetingProviderID: null,
            ExternalTranscriptKey: `zoom:${MEETING_1}`,
            CredentialMode: 'User',
            Deduplicated: false,
            SegmentCount: 1,
            WordCount: 5,
            DurationMs: 5000,
            Speakers: ['Alice'],
            PlainText: 'Alice: DECISION: Ship Friday.',
            Attempts: 1,
            Message: 'OK',
        } satisfies PersistedTranscriptResult);

        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [] }) // attendees
            .mockResolvedValueOnce({ Success: true, Results: [] }); // existing MeetingTranscript links

        const service = new MeetingTranscriptService(provider, fakeRetriever);
        await expect(
            service.ProcessMeetingTranscript({ MeetingID: MEETING_1 }, aliceUser),
        ).rejects.toThrow(/Failed to link transcript.*Unique primary link violation/);
    });
});

describe('6 Typed Meetings Actions', () => {
    it('all 6 actions declare AuthorizesCaller = true', () => {
        expect(GetMyUpcomingMeetingsAction.AuthorizesCaller).toBe(true);
        expect(PrepareMeetingBriefAction.AuthorizesCaller).toBe(true);
        expect(ProcessMeetingTranscriptAction.AuthorizesCaller).toBe(true);
        expect(AcceptMeetingCommitmentsAction.AuthorizesCaller).toBe(true);
        expect(GetMeetingNotesAction.AuthorizesCaller).toBe(true);
        expect(GetMyMeetingsBriefingAction.AuthorizesCaller).toBe(true);
    });

    it('GetMyUpcomingMeetingsAction lists upcoming meetings with prep flags', async () => {
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_1 }] })
            .mockResolvedValueOnce({
                Success: true,
                Results: [
                    {
                        ID: MEETING_1,
                        Name: 'Product Review',
                        Status: 'Scheduled',
                        StartsAt: '2026-11-21T16:00:00Z',
                        EndsAt: '2026-11-21T17:00:00Z',
                        TimeZone: 'America/Chicago',
                        LocationType: 'Virtual',
                        Visibility: 'Standard',
                    },
                ],
            })
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_1 }] }) // agenda
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_1 }, { MeetingID: MEETING_1 }] }) // attendees
            .mockResolvedValueOnce({ Success: true, Results: [] }) // notes
            .mockResolvedValueOnce({ Success: true, Results: [] }); // meeting transcripts

        const params = makeParams({ DaysAhead: 7 });
        const res = await run(new GetMyUpcomingMeetingsAction(), makeRunParams(params));
        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        const meetings = JSON.parse(String(params.find((p) => p.Name === 'Meetings')?.Value));
        expect(meetings).toHaveLength(1);
        expect(meetings[0]).toMatchObject({ HasAgenda: true, AttendeeCount: 2, HasNotes: false, HasTranscript: false });
    });

    it('PrepareMeetingBriefAction returns live-calendar recheck metadata, attendees, and open tasks', async () => {
        runViewMock
            .mockResolvedValueOnce({
                Success: true,
                Results: [{ ID: MEETING_1, Name: '1:1 Sync', Status: 'Scheduled', StartsAt: '2026-11-21T16:00:00Z', EndsAt: '2026-11-21T16:30:00Z', TimeZone: 'UTC', LocationType: 'Virtual', Visibility: 'Private', SeriesID: null }],
            })
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: 'att-1', PersonID: PERSON_ALICE, DisplayName: 'Alice', Role: 'Organizer', ResponseStatus: 'Accepted' }] })
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: 'ag-1', Sequence: 1, Name: 'Q4 priorities', Status: 'Planned' }] })
            .mockResolvedValueOnce({ Success: true, Results: [] }) // current notes
            .mockResolvedValueOnce({ Success: true, Results: [] }) // task links
            .mockResolvedValueOnce({ Success: true, Results: [{ TaskID: TASK_EXISTING }] }) // attendee assignments
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: TASK_EXISTING, Name: 'Finish hiring plan', Status: 'Open', Priority: 'High', PercentComplete: 10 }] });

        const params = makeParams({ MeetingID: MEETING_1 });
        const res = await run(new PrepareMeetingBriefAction(), makeRunParams(params));
        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        const brief = JSON.parse(String(params.find((p) => p.Name === 'Brief')?.Value));
        expect(brief.LiveCalendarRecheck.Recommended).toBe(true);
        expect(brief.RelatedOpenTasks).toHaveLength(1);
    });

    it('ProcessMeetingTranscriptAction never auto-creates tasks unless AutoCreateCommitments is true', async () => {
        getEntityObjectMock.mockResolvedValueOnce({
            ID: MEETING_1,
            Name: 'Design Review',
            OrganizerPersonID: PERSON_ALICE,
            StartsAt: new Date('2026-11-20T15:00:00Z'),
            EndsAt: new Date('2026-11-20T15:30:00Z'),
            Load: vi.fn().mockResolvedValue(true),
        });
        draftFromTranscriptMock.mockResolvedValueOnce({
            ID: NOTE_1,
            Body: 'Summary',
            ProposedTasks: JSON.stringify([{ id: 'proposal-1', title: 'Update Figma spec', status: 'Pending', taskId: null }]),
        });
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [] })
            .mockResolvedValueOnce({ Success: true, Results: [] });

        const params = makeParams({
            MeetingID: MEETING_1,
            TranscriptText: 'Alice: ACTION: Update Figma spec',
        });
        const res = await run(new ProcessMeetingTranscriptAction(), makeRunParams(params));
        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(acceptProposedTaskMock).not.toHaveBeenCalled();
    });

    it('AcceptMeetingCommitmentsAction links existing duplicate matches and accepts new proposals', async () => {
        const noteEntity = {
            ID: NOTE_1,
            MeetingID: MEETING_1,
            Scope: 'Private',
            OwnerUserID: USER_ALICE,
            ProposedTasks: JSON.stringify([
                { id: 'proposal-1', title: 'Send Q4 deck', status: 'Pending', taskId: null },
                { id: 'proposal-2', title: 'Schedule vendor call', status: 'Pending', taskId: null },
            ]),
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const linkEntity = {
            NewRecord: vi.fn(),
            Save: vi.fn().mockResolvedValue(true),
        };
        getEntityObjectMock
            .mockResolvedValueOnce(noteEntity)
            .mockResolvedValueOnce(linkEntity);
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: TASK_EXISTING }] }) // readable existing task check
            .mockResolvedValueOnce({ Success: true, Results: [] }); // no existing link
        acceptProposedTaskMock.mockResolvedValueOnce({
            task: { ID: TASK_NEW, Name: 'Schedule vendor call' },
            proposal: { id: 'proposal-2', title: 'Schedule vendor call' },
        });

        const params = makeParams({
            MeetingNoteID: NOTE_1,
            LinkExistingMatches: JSON.stringify([{ ProposalID: 'proposal-1', ExistingTaskID: TASK_EXISTING }]),
        });
        const res = await run(new AcceptMeetingCommitmentsAction(), makeRunParams(params));
        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(JSON.parse(String(params.find((p) => p.Name === 'LinkedTasks')?.Value))).toHaveLength(1);
        expect(JSON.parse(String(params.find((p) => p.Name === 'AcceptedTasks')?.Value))).toHaveLength(1);
    });

    it('GetMeetingNotesAction returns saved notes, decisions, and linked tasks', async () => {
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: MEETING_1, Name: 'Board Prep', Status: 'Completed', StartsAt: '2026-11-20T15:00:00Z', EndsAt: '2026-11-20T16:00:00Z' }] })
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: NOTE_1, Kind: 'Summary', Title: 'Notes', Body: 'DECISION: Approve Q4 budget.', Source: 'AI', Status: 'Draft', ProposedTasks: null }] })
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: 'ag-1', Sequence: 1, Name: 'Budget', Status: 'Done', Outcome: 'Approved unanimously' }] })
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: 'mt-1' }] }) // meeting transcripts
            .mockResolvedValueOnce({ Success: true, Results: [] }) // persisted meeting decisions
            .mockResolvedValueOnce({ Success: true, Results: [{ TaskID: TASK_EXISTING }] })
            .mockResolvedValueOnce({ Success: true, Results: [{ ID: TASK_EXISTING, Name: 'Publish budget', Status: 'Open', DueAt: null }] });

        const params = makeParams({ MeetingID: MEETING_1 });
        const res = await run(new GetMeetingNotesAction(), makeRunParams(params));
        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        const payload = JSON.parse(String(params.find((p) => p.Name === 'MeetingNotes')?.Value));
        expect(payload.Meeting.HasTranscript).toBe(true);
        expect(payload.Notes).toHaveLength(1);
        expect(payload.Decisions).toContain('Approve Q4 budget.');
        expect(payload.Decisions).toContain('Budget: Approved unanimously');
        expect(payload.LinkedTasks).toHaveLength(1);
    });

    it('routes other attendees commitments to their CoS via coalesced tasks-inbox wake in ProcessMeetingTranscriptAction & AcceptMeetingCommitmentsAction', async () => {
        getEntityObjectMock.mockResolvedValueOnce({
            ID: MEETING_1,
            Name: 'Sprint Planning',
            OrganizerPersonID: PERSON_ALICE,
            StartsAt: new Date('2026-11-20T15:00:00Z'),
            EndsAt: new Date('2026-11-20T15:30:00Z'),
            Load: vi.fn().mockResolvedValue(true),
        });
        draftFromTranscriptMock.mockResolvedValueOnce({
            ID: NOTE_1,
            Body: 'Summary',
            ProposedTasks: JSON.stringify([
                { id: 'p-1', title: 'Alice drafts spec', assigneePersonId: PERSON_ALICE, status: 'Pending', taskId: null },
                { id: 'p-2', title: 'Bob benchmarks API', assigneePersonId: PERSON_BOB, status: 'Pending', taskId: null },
            ]),
        });
        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [] })
            .mockResolvedValueOnce({ Success: true, Results: [] });
        resolveUserIDForPersonMock.mockResolvedValueOnce(USER_BOB);

        const procParams = makeParams({
            MeetingID: MEETING_1,
            Scope: 'Shared',
            TranscriptText: 'Alice: ACTION: Alice drafts spec\nBob: ACTION: Bob benchmarks API',
        });
        const procRes = await run(new ProcessMeetingTranscriptAction(), makeRunParams(procParams));
        expect(procRes).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(triggerWakeMock).toHaveBeenCalledTimes(1);
        expect(triggerWakeMock).toHaveBeenCalledWith(
            expect.objectContaining({
                targetUserID: USER_BOB,
                workstreamKey: 'tasks-inbox',
                contextUser: expect.objectContaining({ ID: SYSTEM_USER_ID }),
            }),
        );

        triggerWakeMock.mockClear();
        const noteEntity = {
            ID: NOTE_1,
            MeetingID: MEETING_1,
            Meeting: 'Sprint Planning',
            Scope: 'Private',
            OwnerUserID: USER_ALICE,
            ProposedTasks: JSON.stringify([
                { id: 'p-2', title: 'Bob benchmarks API', assigneePersonId: PERSON_BOB, status: 'Pending', taskId: null },
            ]),
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        getEntityObjectMock.mockResolvedValueOnce(noteEntity);
        acceptProposedTaskMock.mockResolvedValueOnce({
            task: { ID: TASK_NEW, Name: 'Bob benchmarks API' },
            proposal: { id: 'p-2', title: 'Bob benchmarks API', assigneePersonId: PERSON_BOB },
        });
        resolveUserIDForPersonMock.mockResolvedValueOnce(USER_BOB);

        const accParams = makeParams({ MeetingNoteID: NOTE_1 });
        const accRes = await run(new AcceptMeetingCommitmentsAction(), makeRunParams(accParams));
        expect(accRes).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(triggerWakeMock).toHaveBeenCalledTimes(1);
        expect(triggerWakeMock).toHaveBeenCalledWith(
            expect.objectContaining({
                targetUserID: USER_BOB,
                workstreamKey: 'tasks-inbox',
            }),
        );
    });

    it('GetMyMeetingsBriefingAction returns upcoming meetings, completed meetings needing transcript/commitments, and open follow-up tasks', async () => {
        const tomorrowStart = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();
        const tomorrowEnd = new Date(Date.now() + 25 * 60 * 60 * 1000).toISOString();
        const yesterdayStart = new Date(Date.now() - 25 * 60 * 60 * 1000).toISOString();
        const yesterdayEnd = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();

        runViewMock
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_1 }, { MeetingID: MEETING_2 }] }) // attendees
            .mockResolvedValueOnce({
                Success: true,
                Results: [
                    {
                        ID: MEETING_1,
                        Name: 'Board Prep',
                        Status: 'Completed',
                        StartsAt: yesterdayStart,
                        EndsAt: yesterdayEnd,
                        TimeZone: 'UTC',
                        LocationType: 'Virtual',
                        Visibility: 'Standard',
                    },
                    {
                        ID: MEETING_2,
                        Name: 'Customer Sync',
                        Status: 'Scheduled',
                        StartsAt: tomorrowStart,
                        EndsAt: tomorrowEnd,
                        TimeZone: 'UTC',
                        LocationType: 'Virtual',
                        Visibility: 'Standard',
                    },
                ],
            }) // meetings
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_2 }] }) // agenda items
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_1 }, { MeetingID: MEETING_2 }] }) // attendee counts
            .mockResolvedValueOnce({
                Success: true,
                Results: [
                    {
                        ID: NOTE_1,
                        MeetingID: MEETING_1,
                        Kind: 'Summary',
                        Source: 'AI',
                        Status: 'Draft',
                        ProposedTasks: JSON.stringify([
                            { id: 'p-1', title: 'Send follow-up deck', status: 'Pending', taskId: null },
                        ]),
                    },
                ],
            }) // notes
            .mockResolvedValueOnce({ Success: true, Results: [{ MeetingID: MEETING_1 }] }) // meeting transcripts
            .mockResolvedValueOnce({ Success: true, Results: [{ TaskID: TASK_EXISTING, RecordID: MEETING_1 }] }) // task links
            .mockResolvedValueOnce({
                Success: true,
                Results: [
                    {
                        ID: TASK_EXISTING,
                        Name: 'Publish board packet',
                        Status: 'Open',
                        Priority: 'High',
                        Visibility: 'Standard',
                        DueAt: tomorrowEnd,
                        PercentComplete: 25,
                    },
                ],
            }); // open follow-up tasks

        const params = makeParams({ HorizonDays: 7, LookbackDays: 7 });
        const res = await run(new GetMyMeetingsBriefingAction(), makeRunParams(params));

        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        const briefing = JSON.parse(String(params.find((p) => p.Name === 'Briefing')?.Value));
        expect(briefing.Counts).toMatchObject({
            UpcomingMeetings: 1,
            RecentCompletedNeedingFollowUp: 1,
            NeedingTranscriptProcessing: 0,
            NeedingCommitmentAcceptance: 1,
            OpenMeetingFollowUpTasks: 1,
        });
        expect(briefing.UpcomingMeetings[0]).toMatchObject({ ID: MEETING_2, HasAgenda: true, HasTranscript: false });
        expect(briefing.RecentCompletedMeetingsNeedingFollowUp[0]).toMatchObject({
            ID: MEETING_1,
            HasTranscript: true,
            NeedsCommitmentAcceptance: true,
            PendingCommitmentsCount: 1,
        });
        expect(briefing.OpenMeetingFollowUpTasks[0]).toMatchObject({
            ID: TASK_EXISTING,
            MeetingID: MEETING_1,
            MeetingName: 'Board Prep',
        });
    });
});
