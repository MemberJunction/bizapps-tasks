import { describe, it, expect, beforeEach, vi } from 'vitest';
import type { ActionParam, ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { MJAIAgentUserPolicyEntity } from '@memberjunction/core-entities';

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
    publishPrivateNoteToSharedMock,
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
    publishPrivateNoteToSharedMock: vi.fn(),
    retrieveMeetingTranscriptMock: vi.fn(),
    readPrimaryMeetingTranscriptTextMock: vi.fn(),
    personIdForUserMock: vi.fn(),
    entitiesList: [
        { ID: 'e0000010-0000-4000-8000-000000000010', Name: 'MJ_BizApps_Tasks: Meetings' },
        { ID: 'e0000011-0000-4000-8000-000000000011', Name: 'MJ_BizApps_Tasks: Tasks' },
        { ID: 'e0000012-0000-4000-8000-000000000012', Name: 'MJ: Transcript Segments' },
        { ID: 'e0000013-0000-4000-8000-000000000013', Name: 'MJ_BizApps_Tasks_GitHub: Git Hub Pull Request Tasks' },
        { ID: 'e0000014-0000-4000-8000-000000000014', Name: 'MJ_BizApps_Tasks_GitHub: Git Hub Issue Tasks' },
    ],
}));

vi.mock('@memberjunction/actions-base', () => ({}));
vi.mock('@memberjunction/actions', () => ({
    BaseAction: class {},
    ActionEngineServer: {
        Instance: {
            Config: vi.fn().mockResolvedValue(undefined),
            Actions: [],
            RunAction: vi.fn().mockResolvedValue({ Success: true }),
        },
    },
}));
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
    NormalizeTranscriptText: (text: string) => ({ Format: 'text', PlainText: text.trim(), Speakers: [], Segments: [] }),
    ExtractDecisionsFromText: () => [],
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
        WorkReportService: { Instance: { ResolvePersonForUser: resolvePersonForUserMock } },
        MeetingNotesService: class {
            public draftFromTranscript = draftFromTranscriptMock;
            public acceptProposedTask = acceptProposedTaskMock;
            public publishPrivateNoteToShared = publishPrivateNoteToSharedMock;
        },
    };
});

import { MeetingTranscriptService } from '../meetings/MeetingTranscriptService.js';
import {
    ExtractTaskUpdateProposalsFromText,
    MeetingTaskSuggestionService,
} from '../meetings/MeetingTaskSuggestionService.js';
import { AcceptMeetingCommitmentsAction } from '../custom/MeetingTypedActions.js';
import { PublishMeetingNoteToSharedAction } from '../custom/PublishMeetingNoteToSharedAction.js';

interface Invokable {
    InternalRunAction(params: RunActionParams): Promise<ActionResultSimple>;
}

const USER_AMITH = { ID: 'aaaa1111-1111-4111-8111-111111111111', Name: 'Amith' } as UserInfo;
const USER_OUTSIDER = { ID: 'bbbb2222-2222-4222-8222-222222222222', Name: 'Outsider' } as UserInfo;
const PERSON_AMITH = '11111111-1111-4111-8111-111111111111';
const PERSON_TEAMMATE = '11111111-1111-4111-8111-111111111112';
const PERSON_OUTSIDER = '11111111-1111-4111-8111-111111111113';
const MEETING_PRIVATE = '22222222-2222-4222-8222-222222222201';
const NOTE_PRIVATE = '33333333-3333-4333-8333-333333333301';
const NOTE_SHARED = '33333333-3333-4333-8333-333333333302';
const TASK_X = '44444444-4444-4444-8444-444444444401';
const TASK_Y = '44444444-4444-4444-8444-444444444402';
const TASK_TEAMMATE = '44444444-4444-4444-8444-444444444403';
const TASK_SECRET = '44444444-4444-4444-8444-444444444499';
const SEG_1 = '55555555-5555-4555-8555-555555555501';
const REPO_1 = '66666666-6666-4666-8666-666666666601';

function makeRunParams(inputs: Record<string, string>, user: UserInfo = USER_AMITH): RunActionParams {
    const Params: ActionParam[] = Object.entries(inputs).map(([Name, Value]) => ({ Name, Value, Type: 'Input' as const }));
    return { ContextUser: user, Params } as Partial<RunActionParams> as RunActionParams;
}

beforeEach(() => {
    vi.clearAllMocks();
    checkEntityAccessMock.mockResolvedValue({ Allowed: true, Active: true, DeniedFieldPatterns: [] });
    personIdForUserMock.mockResolvedValue(PERSON_AMITH);
    resolvePersonForUserMock.mockResolvedValue({ ID: PERSON_AMITH, Email: 'amith@example.com' });
    readPrimaryMeetingTranscriptTextMock.mockResolvedValue(null);
});

describe('Wave 6 — Frozen Tests #2, #3, #4 & Phase T1/T2/T3 Acceptance', () => {
    it('Frozen Test #2: non-attendee/non-organizer fails BEFORE any transcript fetch or TaskLink write', async () => {
        // 1. ProcessMeetingTranscript rejects non-attendee BEFORE calling RetrieveMeetingTranscript
        personIdForUserMock.mockResolvedValueOnce(PERSON_OUTSIDER);
        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockResolvedValue({
                ID: MEETING_PRIVATE,
                Name: 'Confidential 1:1',
                OrganizerPersonID: PERSON_AMITH,
                Load: vi.fn().mockResolvedValue(true),
            }),
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;
        runViewMock.mockResolvedValueOnce({ Success: true, Results: [] }); // not an attendee

        const fakeRetriever = vi.fn();
        const transcriptService = new MeetingTranscriptService(provider, fakeRetriever);
        await expect(
            transcriptService.ProcessMeetingTranscript({ MeetingID: MEETING_PRIVATE }, USER_OUTSIDER),
        ).rejects.toThrow(/Only a meeting attendee/);
        expect(fakeRetriever).not.toHaveBeenCalled();
        expect(draftFromTranscriptMock).not.toHaveBeenCalled();

        // 2. AcceptMeetingCommitmentsAction rejects caller passing an inaccessible ExistingTaskID BEFORE creating ANY TaskLink or mutating note
        personIdForUserMock.mockResolvedValueOnce(PERSON_AMITH);
        const noteSaveSpy = vi.fn().mockResolvedValue(true);
        const linkSaveSpy = vi.fn().mockResolvedValue(true);
        getEntityObjectMock.mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ_BizApps_Tasks: Meeting Notes') {
                return {
                    ID: NOTE_PRIVATE,
                    MeetingID: MEETING_PRIVATE,
                    Scope: 'Private',
                    OwnerUserID: USER_AMITH.ID,
                    ProposedTasks: JSON.stringify([{ id: 'p-1', title: 'Link secret task', status: 'Pending', taskId: null }]),
                    Load: vi.fn().mockResolvedValue(true),
                    Save: noteSaveSpy,
                };
            }
            return { NewRecord: vi.fn(), Save: linkSaveSpy };
        });
        runViewMock.mockResolvedValueOnce({ Success: true, Results: [] }); // TASK_SECRET not readable by caller!

        const accParams = makeRunParams({
            MeetingNoteID: NOTE_PRIVATE,
            LinkExistingMatches: JSON.stringify([{ ProposalID: 'p-1', ExistingTaskID: TASK_SECRET }]),
        });
        const accRes = await (new AcceptMeetingCommitmentsAction() as unknown as Invokable).InternalRunAction(accParams);
        expect(accRes.Success).toBe(false);
        expect(accRes.ResultCode).toBe('PERMISSION_DENIED');
        expect(linkSaveSpy).not.toHaveBeenCalled();
        expect(noteSaveSpy).not.toHaveBeenCalled();
    });

    it('Phase T2: PublishMeetingNoteToSharedAction publishes Private note to Shared cleanly and maps permission errors', async () => {
        publishPrivateNoteToSharedMock.mockResolvedValueOnce({
            ID: NOTE_SHARED,
            MeetingID: MEETING_PRIVATE,
            Scope: 'Shared',
        });
        const params = makeRunParams({ MeetingNoteID: NOTE_PRIVATE });
        const res = await (new PublishMeetingNoteToSharedAction() as unknown as Invokable).InternalRunAction(params);
        expect(res).toMatchObject({ Success: true, ResultCode: 'SUCCESS' });
        expect(params.Params.find((p) => p.Name === 'SharedNoteID')?.Value).toBe(NOTE_SHARED);

        publishPrivateNoteToSharedMock.mockRejectedValueOnce(
            new Error('Only the owner of a private meeting note can publish it to Shared.'),
        );
        const deniedRes = await (new PublishMeetingNoteToSharedAction() as unknown as Invokable).InternalRunAction(
            makeRunParams({ MeetingNoteID: NOTE_PRIVATE }, USER_OUTSIDER),
        );
        expect(deniedRes).toMatchObject({ Success: false, ResultCode: 'PERMISSION_DENIED' });
    });

    it('Frozen Test #3 + Phase T3 D9: defaults to pending suggestions with opaque passage refs (never leaking private prose), keeps teammate tasks as suggestions even with auto-apply ON, and auto-applies own tasks only when policy + evidence allow', async () => {
        const savedSuggestions: Array<Record<string, unknown>> = [];
        const savedTaskSnapshots: Array<Record<string, unknown>> = [];

        const tasksById = new Map<string, Record<string, unknown>>([
            [TASK_X, { ID: TASK_X, Name: 'Prepare Q4 board deck', Status: 'InProgress', Priority: 'Medium', DueAt: null }],
            [TASK_Y, { ID: TASK_Y, Name: 'Finalize vendor renewal', Status: 'Open', Priority: 'Medium', DueAt: new Date('2026-12-08T17:00:00.000Z') }],
            [TASK_TEAMMATE, { ID: TASK_TEAMMATE, Name: 'Audit billing webhook', Status: 'Open', Priority: 'Medium', DueAt: null }],
        ]);

        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockImplementation(async (entityName: string) => {
                if (entityName === 'MJ: Field Suggestions') {
                    const obj: Record<string, unknown> = {
                        ID: `sugg-${savedSuggestions.length + 1}`,
                        NewRecord: vi.fn(),
                        Save: vi.fn().mockImplementation(async () => {
                            savedSuggestions.push({ ...obj });
                            return true;
                        }),
                    };
                    return obj;
                }
                if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                    const taskObj: Record<string, unknown> = {
                        Load: vi.fn().mockImplementation(async (id: string) => {
                            const found = tasksById.get(id);
                            if (!found) return false;
                            Object.assign(taskObj, found);
                            return true;
                        }),
                        Save: vi.fn().mockImplementation(async () => {
                            savedTaskSnapshots.push({ ...taskObj });
                            return true;
                        }),
                    };
                    return taskObj;
                }
                throw new Error(`Unexpected entity ${entityName}`);
            }),
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const transcript = [
            'Amith: SECRET-SALARY-INFO I finished Prepare Q4 board deck earlier today.',
            'Amith: Let us move Finalize vendor renewal to Friday.',
            'Amith: Please escalate Audit billing webhook to High priority.',
        ].join('\n');

        const candidates = [
            { ID: TASK_X, Name: 'Prepare Q4 board deck', Status: 'InProgress', Priority: 'Medium', DueAt: null, AssigneePersonIDs: [PERSON_AMITH] },
            { ID: TASK_Y, Name: 'Finalize vendor renewal', Status: 'Open', Priority: 'Medium', DueAt: '2026-12-08T17:00:00.000Z', AssigneePersonIDs: [PERSON_AMITH] },
            { ID: TASK_TEAMMATE, Name: 'Audit billing webhook', Status: 'Open', Priority: 'Medium', DueAt: null, AssigneePersonIDs: [PERSON_TEAMMATE] },
        ];

        // Route RunView by entity name cleanly
        runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                if (params.ExtraFilter?.includes(TASK_TEAMMATE)) {
                    return { Success: true, Results: [{ AssigneeRecordID: PERSON_TEAMMATE }] };
                }
                return { Success: true, Results: [{ AssigneeRecordID: PERSON_AMITH }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                // Subtasks for TASK_X are all completed -> Supporting evidence!
                return { Success: true, Results: [{ ID: 'sub-1', Name: 'Draft charts', Status: 'Completed' }] };
            }
            return { Success: true, Results: [] };
        });

        const service = new MeetingTaskSuggestionService(provider);

        // 1. D9 default OFF (AgentUserPolicy = null): ALL 3 become pending suggestions, ZERO auto-applied
        const offRes = await service.ProcessTaskUpdatesFromText(
            {
                SourceKind: 'Meeting',
                Text: transcript,
                Evidence: {
                    EvidenceEntityName: 'MJ_BizApps_Tasks: Meetings',
                    EvidenceRecordID: MEETING_PRIVATE,
                    EvidencePassageRef: null,
                },
                TranscriptSegments: [
                    { ID: SEG_1, StartMs: 60000, EndMs: 80000, Text: 'Amith: SECRET-SALARY-INFO I finished Prepare Q4 board deck earlier today.' },
                ],
                TaskCandidates: candidates,
                AgentUserPolicy: null,
                ReferenceDate: new Date('2026-12-07T12:00:00.000Z'), // Monday -> Friday is 2026-12-11
            },
            USER_AMITH,
        );

        expect(offRes.AutoApplied).toHaveLength(0);
        expect(offRes.Suggested).toHaveLength(3);
        expect(offRes.Contradicted).toHaveLength(0);
        // Frozen Test #3: NEVER leak private meeting prose into FieldSuggestion Name or EvidencePassageRef!
        for (const s of savedSuggestions) {
            expect(String(s.Name)).not.toContain('SECRET-SALARY-INFO');
            expect(String(s.EvidencePassageRef)).not.toContain('SECRET-SALARY-INFO');
            expect(s.SuggestionGroupID).toBe(offRes.SuggestionGroupID);
        }
        // First suggestion cites the normalized TranscriptSegment with opaque timestamp ref
        expect(savedSuggestions[0].EvidenceRecordID).toBe(SEG_1);
        expect(savedSuggestions[0].EvidencePassageRef).toBe('t=00:01:00-00:01:20');

        // 2. With AutoApplyOwnTaskSuggestions = true: Amith's 2 own tasks auto-apply, teammate's task STAYS suggested!
        savedSuggestions.length = 0;
        savedTaskSnapshots.length = 0;
        const enabledPolicy = {
            AutoApplyOwnTaskSuggestions: true,
            AutoApplyConfidenceThreshold: 0.8,
            AutoApplyAllowedChangeTypesObject: [
                { changeType: 'Complete', minConfidence: 0.85 },
                { changeType: 'DueDate', minConfidence: 0.8 },
                { changeType: 'Priority', minConfidence: 0.8 },
            ],
        } as Partial<MJAIAgentUserPolicyEntity> as MJAIAgentUserPolicyEntity;

        const onRes = await service.ProcessTaskUpdatesFromText(
            {
                SourceKind: 'Meeting',
                Text: transcript,
                Evidence: {
                    EvidenceEntityName: 'MJ_BizApps_Tasks: Meetings',
                    EvidenceRecordID: MEETING_PRIVATE,
                    EvidencePassageRef: null,
                },
                TaskCandidates: candidates,
                AgentUserPolicy: enabledPolicy,
                ReferenceDate: new Date('2026-12-07T12:00:00.000Z'),
            },
            USER_AMITH,
        );
        expect(onRes.AutoApplied).toHaveLength(2);
        expect(onRes.Suggested).toHaveLength(1);
        expect(onRes.Suggested[0].TaskID).toBe(TASK_TEAMMATE);
        expect(onRes.Suggested[0].IsOwnTask).toBe(false);
        expect(savedTaskSnapshots).toHaveLength(2);
    });

    it('Phase T3 Evidence Check: refreshes stale GitHub PR sync and refuses to close a task whose linked PR is still open', async () => {
        const refreshRepoSpy = vi.fn().mockResolvedValue(true);
        let prLoadCount = 0;

        runViewMock.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: [{ AssigneeRecordID: PERSON_AMITH }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks_GitHub: Git Hub Pull Request Tasks') {
                prLoadCount += 1;
                return {
                    Success: true,
                    Results: [
                        {
                            ID: TASK_X,
                            Number: 42,
                            State: 'open',
                            MergedAt: null,
                            RepositoryID: REPO_1,
                            // First read is stale (2 hours old), second read is freshly synced
                            LastSyncedAt: prLoadCount === 1
                                ? new Date('2026-12-05T04:00:00.000Z')
                                : new Date('2026-12-05T06:00:00.000Z'),
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn(),
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const service = new MeetingTaskSuggestionService(
            provider,
            refreshRepoSpy,
            () => new Date('2026-12-05T06:05:00.000Z'),
        );

        const res = await service.ProcessTaskUpdatesFromText(
            {
                SourceKind: 'Meeting',
                Text: 'Amith: I finished Implement OAuth refresh token rotation.',
                Evidence: {
                    EvidenceEntityName: 'MJ_BizApps_Tasks: Meetings',
                    EvidenceRecordID: MEETING_PRIVATE,
                    EvidencePassageRef: 't=00:05:00-00:05:15',
                },
                TaskCandidates: [
                    { ID: TASK_X, Name: 'Implement OAuth refresh token rotation', Status: 'InProgress', Priority: 'High', DueAt: null, AssigneePersonIDs: [PERSON_AMITH] },
                ],
                AgentUserPolicy: {
                    AutoApplyOwnTaskSuggestions: true,
                    AutoApplyConfidenceThreshold: 0.8,
                    AutoApplyAllowedChangeTypesObject: [{ changeType: 'Complete', minConfidence: 0.8 }],
                } as Partial<MJAIAgentUserPolicyEntity> as MJAIAgentUserPolicyEntity,
            },
            USER_AMITH,
        );

        expect(refreshRepoSpy).toHaveBeenCalledWith(REPO_1, USER_AMITH);
        expect(prLoadCount).toBe(2);
        expect(res.AutoApplied).toHaveLength(0);
        expect(res.Contradicted).toHaveLength(1);
        expect(res.Contradicted[0].Reason).toContain('GitHub PR #42 is still open');
        expect(provider.GetEntityObject).not.toHaveBeenCalled(); // Task was NEVER mutated!
    });

    it('Frozen Test #4: UndoAppliedTaskSuggestion restores exact PreviousValue and marks suggestion Undone', async () => {
        const taskState = {
            ID: TASK_Y,
            Name: 'Finalize vendor renewal',
            Status: 'Completed',
            Priority: 'Medium',
            DueAt: new Date('2026-12-11T17:00:00.000Z'),
        };
        const suggestionState: Record<string, unknown> = {
            ID: 'sugg-undo-1',
            LinkedRecordID: TASK_Y,
            AnchorKey: 'Status',
            SuggestedValue: 'Completed',
            PreviousValue: 'InProgress',
            Outcome: 'Auto Applied',
            UndoneAt: null,
            UndoneByUserID: null,
        };

        const provider = {
            Entities: entitiesList,
            GetEntityObject: vi.fn().mockImplementation(async (entityName: string) => {
                if (entityName === 'MJ: Field Suggestions') {
                    return Object.assign(suggestionState, {
                        Load: vi.fn().mockResolvedValue(true),
                        Save: vi.fn().mockResolvedValue(true),
                    });
                }
                if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                    return Object.assign(taskState, {
                        Load: vi.fn().mockResolvedValue(true),
                        Save: vi.fn().mockResolvedValue(true),
                    });
                }
                throw new Error(`Unexpected entity ${entityName}`);
            }),
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const service = new MeetingTaskSuggestionService(provider);
        const undone = await service.UndoAppliedTaskSuggestion('sugg-undo-1', USER_AMITH);

        expect(undone.RestoredValue).toBe('InProgress');
        expect(taskState.Status).toBe('InProgress');
        expect(suggestionState.Outcome).toBe('Undone');
        expect(suggestionState.UndoneByUserID).toBe(USER_AMITH.ID);
        expect(suggestionState.UndoneAt).toBeInstanceOf(Date);
    });

    it('ExtractTaskUpdateProposalsFromText handles Email/SMS/Conversation text cleanly', () => {
        const proposals = ExtractTaskUpdateProposalsFromText(
            'Hi CoS, please push Prepare Q4 board deck to 2026-12-19 and mark Audit billing webhook Critical.',
            [
                { ID: TASK_X, Name: 'Prepare Q4 board deck', Status: 'Open', Priority: 'Medium', DueAt: null, AssigneePersonIDs: [] },
                { ID: TASK_TEAMMATE, Name: 'Audit billing webhook', Status: 'Open', Priority: 'Medium', DueAt: null, AssigneePersonIDs: [] },
            ],
        );
        expect(proposals.length).toBeGreaterThanOrEqual(1);
        expect(proposals[0].PassageRef).toBe('line=1');
    });
});
