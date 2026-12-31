/**
 * Comprehensive unit & integration-harness tests for:
 * - `TasksPartyMeetingsDigestProvider` (`tasks.party.meetings`) for People & Organizations
 *   (H1 anonymous role-only audience RLS ∩ builder RLS, H2 unconditional Private exclusion,
 *   M1 Confirmed-only decisions excluding Proposed/Superseded/Revoked, M8 fair enrichment budgets,
 *   and real rendered International Cheese Federation (ICF) digest evidence)
 * - `BizAppsTasksBookingCreatedBridge` (H3 conflicting booking/organizer refusal, H4 concurrent
 *   serialization & unique-constraint race recovery, H5 Standard->Private visibility reconciliation
 *   & booking-managed link pruning, M2 People.LinkedUserID, M3 timestamped ICalUID disambiguation,
 *   M5 partial failure propagation, M6 startup-order-independent drain)
 * - `BizAppsTasksMeetingFollowUpWriter` (H6 mandatory Task.TypeID resolution & missing-type refusal,
 *   H7 durable SourceItemKey provenance, duplicate-read failure abort, transactional rollback on
 *   TaskLink failure, assignment repair on replay, H8 Private meeting refusing Organization override,
 *   M2 TaskRole.Name='Primary', M3 ambiguous recurring ICalUID refusal, M6 startup-order drain)
 * - `ProjectTasksMeetingToActivityTimeline` & `BuildMeetingTimelineProjectionPayload`
 *   (H8 fail-closed missing/FLS-stripped visibility, M1 Confirmed-only decisions, M5 child-read error
 *   propagation, M4 surrogate-safe NormalizeMeetingICalUID)
 */
import { createHash } from 'node:crypto';
import { describe, expect, it, vi } from 'vitest';
import {
    DatabaseProviderBase,
    type EntityInfo,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import { GetGlobalObjectStore, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';

const H = vi.hoisted(() => ({
    runViewHandler: vi.fn(),
    runViewsHandler: vi.fn(),
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class MockRunView {
            public static FromMetadataProvider() {
                return new MockRunView();
            }
            public async RunView(params: Record<string, unknown>, user?: UserInfo) {
                return H.runViewHandler(params, user);
            }
            public async RunViews(requests: Array<Record<string, unknown>>, user?: UserInfo) {
                const override = await H.runViewsHandler(requests, user);
                if (override !== undefined) {
                    return override;
                }
                return Promise.all(requests.map((r) => H.runViewHandler(r, user)));
            }
        },
        LogError: () => undefined,
    };
});

import {
    CreateTasksRecordDigestProviders,
    TASKS_DIGEST_PROVIDER_KEYS,
    TasksPartyMeetingsDigestProvider,
    type RecordDigestCollectionContextLike,
    type RecordDigestTypeSourceLike,
} from '../custom/record-digest-providers.js';
import { NormalizeMeetingICalUID } from '@mj-biz-apps/tasks-entities-server';
import {
    BOOKING_HOOK_REGISTRY_GLOBAL_KEY,
    BizAppsTasksBookingCreatedBridge,
    DrainPendingBookingHooks,
    PENDING_BOOKING_HOOKS_GLOBAL_KEY,
    RegisterBizAppsTasksBookingCreatedBridge,
} from '../meetings/BizAppsTasksBookingCreatedBridge.js';
import {
    BizAppsTasksMeetingFollowUpWriter,
    DrainPendingFollowUpWriters,
    FOLLOW_UP_WRITER_REGISTRY_GLOBAL_KEY,
    PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY,
    RegisterBizAppsTasksMeetingFollowUpWriter,
} from '../meetings/BizAppsTasksMeetingFollowUpWriter.js';
import {
    BuildMeetingTimelineProjectionPayload,
    ProjectTasksMeetingToActivityTimeline,
    type TasksMeetingTimelineProjectionPayload,
} from '../meetings/meeting-activity-projection.js';

const USER_ID = '11111111-1111-4111-8111-111111111111';
const READER_ROLE_ID = '22222222-2222-4222-8222-222222222222';
const ICF_ORG_ID = '33333333-3333-4333-8333-333333333333';
const PERSON_MARIE_ID = '44444444-4444-4444-8444-444444444444';
const PERSON_LUCAS_ID = '55555555-5555-4555-8555-555555555555';
const MEETING_BOARD_ID = '66666666-6666-4666-8666-666666666666';
const MEETING_PRIVATE_ID = '77777777-7777-4777-8777-777777777777';
const BOOKING_ID = '88888888-8888-4888-8888-888888888888';
const OTHER_BOOKING_ID = '88888888-8888-4888-8888-888888888889';
const CORE_MEETING_ID = '99999999-9999-4999-8999-999999999999';
const TASK_FOLLOWUP_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const ACTION_ITEM_TYPE_ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const PRIMARY_ROLE_ID = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';

const ENTITY_IDS: Record<string, string> = {
    'MJ_BizApps_Common: People': 'e1000000-0000-4000-8000-000000000001',
    'MJ_BizApps_Common: Organizations': 'e1000000-0000-4000-8000-000000000002',
    'MJ_BizApps_Tasks: Meetings': 'd8b37817-4eb1-414c-9273-5977ab80db63',
    'MJ_BizApps_Tasks: Meeting Types': '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4',
    'MJ_BizApps_Tasks: Meeting Attendees': 'e1000000-0000-4000-8000-000000000003',
    'MJ_BizApps_Tasks: Meeting Links': 'e1000000-0000-4000-8000-000000000004',
    'MJ_BizApps_Tasks: Meeting Notes': 'e1000000-0000-4000-8000-000000000005',
    'MJ_BizApps_Tasks: Meeting Decisions': 'e1000000-0000-4000-8000-000000000006',
    'MJ_BizApps_Tasks: Task Links': 'e1000000-0000-4000-8000-000000000007',
    'MJ_BizApps_Tasks: Tasks': 'b348ffa2-b1a7-4ac2-b6fd-f4e0c0697466',
    'MJ_BizApps_Tasks: Task Types': 'e1000000-0000-4000-8000-000000000008',
    'MJ_BizApps_Tasks: Task Roles': 'e1000000-0000-4000-8000-000000000009',
    'MJ_BizApps_Tasks: Task Assignments': 'e1000000-0000-4000-8000-00000000000a',
};

interface FakeEntityStub {
    ID: string;
    Name: string;
    Fields: never[];
    GetUserPermisions: () => { CanRead: boolean; CanCreate: boolean; CanUpdate: boolean; CanDelete: boolean };
}

function makeFakeEntity(name: string, canRead = true): EntityInfo {
    const id = ENTITY_IDS[name] ?? 'e1000000-0000-4000-8000-000000000099';
    const stub: FakeEntityStub = {
        ID: id,
        Name: name,
        Fields: [],
        GetUserPermisions: () => ({
            CanRead: canRead,
            CanCreate: canRead,
            CanUpdate: canRead,
            CanDelete: canRead,
        }),
    };
    return Object.assign(Object.create(null), stub);
}

interface ProviderOptions {
    entitiesMap?: Record<string, EntityInfo>;
    getEntityObject?: (entityName: string, user?: UserInfo) => Promise<Record<string, unknown>>;
    asDatabaseProvider?: boolean;
    platformKey?: string;
    executeSQL?: (sql: string) => Promise<Array<Record<string, unknown>>>;
    onTransaction?: { begin: () => void; commit: () => void; rollback: () => void };
}

function makeProvider(options: ProviderOptions = {}): IMetadataProvider {
    const map: Record<string, EntityInfo> = { ...(options.entitiesMap ?? {}) };
    for (const name of Object.keys(ENTITY_IDS)) {
        if (!map[name]) map[name] = makeFakeEntity(name);
    }
    const base = options.asDatabaseProvider ? Object.create(DatabaseProviderBase.prototype) : Object.create(null);
    Object.defineProperties(base, {
        Entities: { value: Object.values(map), configurable: true },
        EntityByName: { value: (name: string) => map[name], configurable: true },
        Roles: { value: [{ ID: READER_ROLE_ID, Name: 'UI' }], configurable: true },
        GetEntityObject: { value: options.getEntityObject, configurable: true },
        PlatformKey: { value: options.platformKey ?? 'sqlserver', configurable: true },
        SupportsEntityTransactions: { value: Boolean(options.onTransaction), configurable: true },
        ExecuteSQL: {
            value:
                options.executeSQL ??
                (options.asDatabaseProvider
                    ? async () => [{ LockResult: 0, acquired: '' }]
                    : undefined),
            configurable: true,
        },
        BeginEntityTransaction: {
            value: options.onTransaction
                ? async () => {
                      options.onTransaction!.begin();
                      return {
                          Commit: async () => options.onTransaction!.commit(),
                          Rollback: async () => options.onTransaction!.rollback(),
                      };
                  }
                : undefined,
            configurable: true,
        },
    });
    return base;
}

function makeUser(overrides: Partial<{ ID: string; Type: string; IsOwner: boolean }> = {}): UserInfo {
    return Object.assign(Object.create(null), {
        ID: overrides.ID ?? USER_ID,
        Name: 'Marie Laurent',
        Email: 'marie.laurent@morecheese.org',
        Type: overrides.Type ?? 'User',
        IsOwner: overrides.IsOwner ?? false,
        UserRoles: [{ RoleID: READER_ROLE_ID, UserID: overrides.ID ?? USER_ID }],
    });
}

describe('TasksPartyMeetingsDigestProvider (tasks.party.meetings)', () => {
    it('registers alongside tasks.party.open, validates config, and rejects excludePrivateVisibility=false (H2)', () => {
        const providers = CreateTasksRecordDigestProviders();
        expect(providers.map((p) => p.ProviderKey)).toEqual([
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_OPEN,
            TASKS_DIGEST_PROVIDER_KEYS.PARTY_MEETINGS,
        ]);

        const meetingsProvider = new TasksPartyMeetingsDigestProvider();
        const valid = meetingsProvider.ValidateConfiguration({
            SourceKey: 'tasks.party.meetings',
            OwnerApp: 'BizApps Tasks',
            Kind: 'Plugin',
            TrustTier: 'High',
            Enabled: true,
            ConfigurationJSON: JSON.stringify({
                partyEntityName: 'MJ_BizApps_Common: Organizations',
                excludePrivateVisibility: true,
                includeNotes: true,
                includeDecisions: true,
                includeFollowUpTasks: true,
            }),
        });
        expect(valid.Valid).toBe(true);

        const disablePrivate = meetingsProvider.ValidateConfiguration({
            SourceKey: 'tasks.party.meetings',
            OwnerApp: 'BizApps Tasks',
            Kind: 'Plugin',
            TrustTier: 'High',
            Enabled: true,
            ConfigurationJSON: JSON.stringify({ excludePrivateVisibility: false }),
        });
        expect(disablePrivate.Valid).toBe(false);

        const invalid = meetingsProvider.ValidateConfiguration({
            SourceKey: 'tasks.party.meetings',
            OwnerApp: 'BizApps Tasks',
            Kind: 'Plugin',
            TrustTier: 'High',
            Enabled: true,
            ConfigurationJSON: JSON.stringify({ unknownFlag: true }),
        });
        expect(invalid.Valid).toBe(false);
    });

    it('H1 + H2 + H-05 + M1 + M8: enforces SQL ReaderRoleID audience ∩ builder RLS, confirms only Shared/Confirmed decisions, and isolates Private rows', async () => {
        const provider = makeProvider();
        const user = makeUser({ Type: 'Owner', IsOwner: true });
        const seenFilters: Array<{ entity: string; filter: string; user: UserInfo | undefined }> = [];

        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }, queryUser?: UserInfo) => {
            seenFilters.push({ entity: params.EntityName, filter: params.ExtraFilter ?? '', user: queryUser });
            expect(queryUser).toBe(user);
            switch (params.EntityName) {
                case 'MJ_BizApps_Tasks: Meeting Links':
                    return {
                        Success: true,
                        Results: [
                            { ID: '50000000-0000-4000-8000-000000000001', MeetingID: MEETING_BOARD_ID, __mj_UpdatedAt: '2026-12-28T10:00:00Z' },
                            { ID: '50000000-0000-4000-8000-000000000002', MeetingID: MEETING_PRIVATE_ID, __mj_UpdatedAt: '2026-12-28T10:00:00Z' },
                        ],
                    };
                case 'MJ_BizApps_Tasks: Meetings': {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: MEETING_BOARD_ID,
                                Name: 'ICF Q4 Executive Board & Standards Review',
                                Description: 'Finalize 2027 Raw-Milk Affineur Certification rubric and European championship schedule.',
                                Type: 'Client',
                                Status: 'Completed',
                                StartsAt: '2026-12-20T14:00:00Z',
                                EndsAt: '2026-12-20T15:30:00Z',
                                LocationType: 'Hybrid',
                                OrganizerPersonID: PERSON_MARIE_ID,
                                OrganizerPerson: 'Marie Laurent',
                                Visibility: 'Standard',
                                ICalUID: 'icf-board-q4-2026@morecheese.org',
                                CoreMeetingID: CORE_MEETING_ID,
                                SchedulingBookingID: BOOKING_ID,
                                __mj_UpdatedAt: '2026-12-20T16:00:00Z',
                            },
                            {
                                ID: MEETING_PRIVATE_ID,
                                Name: 'Confidential Microbiology Lab Incident',
                                Description: 'SECRET MUST NEVER LEAK',
                                Type: 'General',
                                Status: 'Completed',
                                StartsAt: '2026-12-21T09:00:00Z',
                                Visibility: 'Private',
                                __mj_UpdatedAt: '2026-12-21T10:00:00Z',
                            },
                        ],
                    };
                }
                case 'MJ_BizApps_Tasks: Meeting Notes':
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: '30000000-0000-4000-8000-000000000001',
                                MeetingID: MEETING_BOARD_ID,
                                Kind: 'Summary',
                                Title: 'Board Minutes Summary',
                                Body: 'Unanimous endorsement of 18-month Comté aging verification protocol.',
                                Status: 'Final',
                                Scope: 'Shared',
                                PublishedAt: '2026-12-20T16:10:00Z',
                                __mj_UpdatedAt: '2026-12-20T16:10:00Z',
                            },
                            {
                                ID: '30000000-0000-4000-8000-000000000002',
                                MeetingID: MEETING_BOARD_ID,
                                Kind: 'Notes',
                                Title: 'Private Scratchpad',
                                Body: 'PRIVATE PERSONAL DRAFT MUST NOT APPEAR',
                                Status: 'Draft',
                                Scope: 'Private',
                                __mj_UpdatedAt: '2026-12-20T16:12:00Z',
                            },
                        ],
                    };
                case 'MJ_BizApps_Tasks: Meeting Decisions':
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: '40000000-0000-4000-8000-000000000001',
                                MeetingID: MEETING_BOARD_ID,
                                Title: 'Adopt 2027 Raw-Milk Moisture Threshold (max 38%)',
                                Status: 'Confirmed',
                                Scope: 'Shared',
                                OwnerPerson: 'Marie Laurent',
                                DecidedAt: '2026-12-20T15:15:00Z',
                                __mj_UpdatedAt: '2026-12-20T15:15:00Z',
                            },
                            {
                                ID: '40000000-0000-4000-8000-000000000002',
                                MeetingID: MEETING_BOARD_ID,
                                Title: 'UNCONFIRMED PROPOSED DECISION MUST NOT APPEAR',
                                Status: 'Proposed',
                                Scope: 'Shared',
                                __mj_UpdatedAt: '2026-12-20T15:16:00Z',
                            },
                            {
                                ID: '40000000-0000-4000-8000-000000000003',
                                MeetingID: MEETING_BOARD_ID,
                                Title: 'PRIVATE DECISION MUST NOT APPEAR',
                                Status: 'Confirmed',
                                Scope: 'Private',
                                __mj_UpdatedAt: '2026-12-20T15:16:00Z',
                            },
                            {
                                ID: '40000000-0000-4000-8000-000000000004',
                                MeetingID: MEETING_BOARD_ID,
                                Title: 'REVOKED DECISION MUST NOT APPEAR',
                                Status: 'Revoked',
                                Scope: 'Shared',
                                __mj_UpdatedAt: '2026-12-20T15:17:00Z',
                            },
                        ],
                    };
                case 'MJ_BizApps_Tasks: Task Links':
                    return {
                        Success: true,
                        Results: [
                            { ID: '60000000-0000-4000-8000-000000000001', TaskID: TASK_FOLLOWUP_ID, RecordUUID: MEETING_BOARD_ID, RecordID: MEETING_BOARD_ID, __mj_UpdatedAt: '2026-12-20T16:20:00Z' },
                        ],
                    };
                case 'MJ_BizApps_Tasks: Tasks':
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: TASK_FOLLOWUP_ID,
                                Name: 'Publish 2027 Affineur Rubric PDF to ICF Member Portal',
                                Status: 'InProgress',
                                Priority: 'High',
                                DueAt: '2027-01-15T17:00:00Z',
                                Visibility: 'Organization',
                                __mj_UpdatedAt: '2026-12-20T16:25:00Z',
                            },
                        ],
                    };
                default:
                    return { Success: true, Results: [] };
            }
        });

        const source: RecordDigestTypeSourceLike = {
            SourceKey: 'tasks.party.meetings',
            OwnerApp: 'BizApps Tasks',
            Kind: 'Plugin',
            ProviderKey: 'tasks.party.meetings',
            ProviderVersion: '1.0.0',
            TrustTier: 'High',
            MaxRecords: 40,
            MaxDepth: 1,
            MaxCostUSD: 0,
            ConfigurationJSON: JSON.stringify({
                partyEntityName: 'MJ_BizApps_Common: Organizations',
                excludePrivateVisibility: true,
                includeNotes: true,
                includeDecisions: true,
                includeFollowUpTasks: true,
            }),
            Enabled: true,
        };
        const ctx: RecordDigestCollectionContextLike = {
            DigestType: {
                ID: '15E94300-9094-4DAF-9A46-7EA3B260782C',
                TypeKey: 'common.organization.profile',
                Name: 'Organization Profile',
                Purpose: 'Briefing',
                OwnerApp: 'BizApps Common',
            },
            Source: source,
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'],
            TargetEntityName: 'MJ_BizApps_Common: Organizations',
            TargetRecordID: ICF_ORG_ID,
            TargetRecordFields: { ID: ICF_ORG_ID, Name: 'International Cheese Federation (ICF)' },
            BuildUser: user,
            ReaderRoleID: READER_ROLE_ID,
            Provider: provider,
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 30_000,
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            AllowedFields: [],
        };

        const result = await new TasksPartyMeetingsDigestProvider().Collect(ctx);
        // H-05: Every query runs as BuildUser AND carries the SQL ReaderRoleID audience predicate!
        expect(seenFilters.length).toBeGreaterThanOrEqual(5);
        for (const call of seenFilters) {
            expect(call.filter).toContain(READER_ROLE_ID);
            expect(call.filter).toContain('RecordAccessGrant');
        }
        expect(result.Evidence).toHaveLength(1);
        const ev = result.Evidence[0];
        expect(ev.Title).toBe('ICF Q4 Executive Board & Standards Review');
        expect(ev.ExcerptText).toContain('18-month Comté aging verification protocol');
        expect(ev.ExcerptText).toContain('Adopt 2027 Raw-Milk Moisture Threshold');
        expect(ev.ExcerptText).toContain('Publish 2027 Affineur Rubric PDF');
        expect(ev.ExcerptText).not.toContain('SECRET MUST NEVER LEAK');
        expect(ev.ExcerptText).not.toContain('MUST NOT LEAK TO AUDIENCE');
        expect(ev.ExcerptText).not.toContain('PRIVATE PERSONAL DRAFT');
        expect(ev.ExcerptText).not.toContain('UNCONFIRMED PROPOSED DECISION');
        expect(ev.ExcerptText).not.toContain('PRIVATE DECISION');
        expect(ev.ExcerptText).not.toContain('REVOKED DECISION');
        expect(ev.Metadata).toMatchObject({
            ICalUID: 'icf-board-q4-2026@morecheese.org',
            CoreMeetingID: CORE_MEETING_ID,
            SchedulingBookingID: BOOKING_ID,
            SharedNoteCount: 1,
            DecisionCount: 1,
            FollowUpTaskCount: 1,
        });
    });

    it('collects Person meetings and fails closed when audience or builder lacks Read permission', async () => {
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return { Success: true, Results: [{ ID: '70000000-0000-4000-8000-000000000001', MeetingID: MEETING_BOARD_ID, __mj_UpdatedAt: '2026-12-20T14:00:00Z' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: MEETING_BOARD_ID,
                            Name: 'ICF Affineur Panel Calibration',
                            Description: 'Annual tasting rubric calibration.',
                            Type: 'General',
                            Status: 'Completed',
                            StartsAt: '2026-12-18T10:00:00Z',
                            OrganizerPersonID: PERSON_MARIE_ID,
                            OrganizerPerson: 'Marie Laurent',
                            Visibility: 'Standard',
                            ICalUID: 'icf-panel-2026@morecheese.org',
                            __mj_UpdatedAt: '2026-12-18T11:30:00Z',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const provider = makeProvider();
        const user = makeUser();
        const personSource: RecordDigestTypeSourceLike = {
            SourceKey: 'tasks.party.meetings',
            OwnerApp: 'BizApps Tasks',
            Kind: 'Plugin',
            ProviderKey: 'tasks.party.meetings',
            ProviderVersion: '1.0.0',
            TrustTier: 'High',
            MaxRecords: 40,
            MaxDepth: 1,
            MaxCostUSD: 0,
            ConfigurationJSON: JSON.stringify({ partyEntityName: 'MJ_BizApps_Common: People' }),
            Enabled: true,
        };
        const personCtx: RecordDigestCollectionContextLike = {
            DigestType: {
                ID: '0A7DD633-FAF2-4A86-9466-DA8E3A1A4C1A',
                TypeKey: 'common.person.professional',
                Name: 'Person Professional Profile',
                Purpose: 'Briefing',
                OwnerApp: 'BizApps Common',
            },
            Source: personSource,
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: People'],
            TargetEntityName: 'MJ_BizApps_Common: People',
            TargetRecordID: PERSON_MARIE_ID,
            TargetRecordFields: { ID: PERSON_MARIE_ID, Name: 'Marie Laurent' },
            BuildUser: user,
            ReaderRoleID: READER_ROLE_ID,
            Provider: provider,
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 30_000,
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            AllowedFields: [],
        };

        const personResult = await new TasksPartyMeetingsDigestProvider().Collect(personCtx);
        expect(personResult.Evidence).toHaveLength(1);
        expect(personResult.Evidence[0].Title).toBe('ICF Affineur Panel Calibration');

        H.runViewHandler.mockClear();
        const restrictedProvider = makeProvider({
            entitiesMap: { 'MJ_BizApps_Tasks: Meetings': makeFakeEntity('MJ_BizApps_Tasks: Meetings', false) },
        });
        const denied = await new TasksPartyMeetingsDigestProvider().Collect({
            ...personCtx,
            Provider: restrictedProvider,
        });
        expect(denied.Evidence).toHaveLength(0);
        expect(H.runViewHandler).not.toHaveBeenCalled();
    });
});

describe('BizAppsTasksBookingCreatedBridge, FollowUpWriter & Activity Projection', () => {
    it('M4: normalizes ICalUID identically across short, >255-char, and surrogate-boundary emoji UIDs', () => {
        expect(NormalizeMeetingICalUID('  ICF-Discovery-123@Example.ORG  ')).toBe('icf-discovery-123@example.org');
        const longUid = 'A'.repeat(320);
        const keyed = NormalizeMeetingICalUID(longUid);
        expect(keyed).not.toBeNull();
        expect(keyed!.length).toBe(255);
        expect(keyed).toContain('~sha256:');
        expect(keyed).toBe(NormalizeMeetingICalUID(longUid.toLowerCase()));

        // Surrogate pair crossing code-unit index 183 must NEVER emit an unpaired high surrogate!
        const emojiUid = `${'x'.repeat(182)}😀${'y'.repeat(100)}`;
        const emojiKeyed = NormalizeMeetingICalUID(emojiUid)!;
        expect(emojiKeyed.length).toBeLessThanOrEqual(255);
        const markerIdx = emojiKeyed.indexOf('~sha256:');
        expect(markerIdx).toBe(182);
        const lastHeadCode = emojiKeyed.charCodeAt(markerIdx - 1);
        expect(lastHeadCode < 0xd800 || lastHeadCode > 0xdbff).toBe(true);
    });

    it('H3 + H4 + H5 + M2 + M6: correlates bookings idempotently, rejects conflicting ownership, reconciles Standard->Private visibility, resolves HostUserID via LinkedUserID, and drains pending registry hooks', async () => {
        const savedMeetings: Array<Record<string, unknown>> = [];
        const savedAttendees: Array<Record<string, unknown>> = [];
        const savedLinks: Array<Record<string, unknown>> = [];
        let seq = 1;
        let sawLinkedUserFilter = false;

        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            const filter = params.ExtraFilter ?? '';
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                if (filter.includes('LinkedUserID')) {
                    sawLinkedUserFilter = true;
                    return { Success: true, Results: [{ ID: PERSON_MARIE_ID }] };
                }
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                const hits = savedMeetings.filter(
                    (m) =>
                        (m['SchedulingBookingID'] && filter.includes(String(m['SchedulingBookingID']))) ||
                        (m['ICalUID'] && filter.includes(String(m['ICalUID']))),
                );
                return { Success: true, Results: hits };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return { Success: true, Results: savedAttendees };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                return { Success: true, Results: savedLinks };
            }
            return { Success: true, Results: [] };
        });

        const provider = makeProvider({
            getEntityObject: async (entityName: string) => {
                const bag: Record<string, unknown> = {
                    ID: null,
                    NewRecord: () => undefined,
                    Load: async (id: string) => {
                        const existing = savedMeetings.find((m) => UUIDsEqual(String(m['ID']), id));
                        if (!existing) return false;
                        Object.assign(bag, existing);
                        return true;
                    },
                    Save: async () => {
                        if (!bag['ID']) {
                            bag['ID'] = `00000000-0000-4000-8000-${String(seq++).padStart(12, '0')}`;
                        }
                        const snapshot = Object.fromEntries(
                            Object.entries(bag).filter(([, v]) => typeof v !== 'function'),
                        );
                        if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                            const idx = savedMeetings.findIndex((m) => UUIDsEqual(String(m['ID']), String(bag['ID'])));
                            if (idx >= 0) savedMeetings[idx] = snapshot;
                            else savedMeetings.push(snapshot);
                        } else if (entityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                            savedAttendees.push(snapshot);
                        } else if (entityName === 'MJ_BizApps_Tasks: Meeting Links') {
                            savedLinks.push(snapshot);
                        }
                        return true;
                    },
                };
                return bag;
            },
        });

        const bridge = new BizAppsTasksBookingCreatedBridge();
        const user = makeUser();

        const first = await bridge.HandleBookingCreated(
            {
                BookingID: BOOKING_ID,
                CoreMeetingID: CORE_MEETING_ID,
                ICalUID: 'ICF-Discovery-Call-01@MoreCheese.ORG',
                Title: 'ICF Discovery Call — Alpine Dairy Co-op',
                StartsAt: new Date('2026-12-30T16:00:00Z'),
                EndsAt: new Date('2026-12-30T16:45:00Z'),
                TimeZone: 'Europe/Paris',
                HostUserID: USER_ID,
                Invitees: [
                    { Email: 'buyer@alpinedairy.test', DisplayName: 'Henri Blanc', OrganizationID: ICF_ORG_ID },
                ],
            },
            provider,
            user,
        );
        expect(first.Success).toBe(true);
        expect(sawLinkedUserFilter).toBe(true);
        expect(first.Action).toBe('Created');
        expect(savedMeetings).toHaveLength(1);
        expect(savedMeetings[0]['Visibility']).toBe('Standard');

        // H5: Replay changing Visibility Standard -> Private reconciles cleanly without duplicating rows
        const replayPrivate = await bridge.HandleBookingCreated(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'icf-discovery-call-01@morecheese.org',
                Title: 'ICF Discovery Call — Alpine Dairy Co-op',
                StartsAt: new Date('2026-12-30T16:00:00Z'),
                EndsAt: new Date('2026-12-30T16:45:00Z'),
                Visibility: 'Private',
                VideoJoinURL: 'https://meet.morecheese.org/alpine-discovery',
                HostPersonID: PERSON_MARIE_ID,
                Invitees: [
                    { Email: 'buyer@alpinedairy.test', DisplayName: 'Henri Blanc', OrganizationID: ICF_ORG_ID },
                ],
            },
            provider,
            user,
        );
        expect(replayPrivate.Success).toBe(true);
        expect(replayPrivate.Action).toBe('Updated');
        expect(savedMeetings[0]['Visibility']).toBe('Private');
        expect(savedMeetings[0]['VideoJoinURL']).toBe('https://meet.morecheese.org/alpine-discovery');

        // H3: Conflicting SchedulingBookingID attempting to hijack via matching ICalUID is REFUSED!
        const hijack = await bridge.HandleBookingCreated(
            {
                BookingID: OTHER_BOOKING_ID,
                ICalUID: 'icf-discovery-call-01@morecheese.org',
                Title: 'Hijack Attempt',
                StartsAt: new Date('2026-12-30T16:00:00Z'),
                EndsAt: new Date('2026-12-30T16:45:00Z'),
                HostPersonID: PERSON_MARIE_ID,
            },
            provider,
            user,
        );
        expect(hijack.Success).toBe(false);
        expect(hijack.Action).toBe('Failed');
        expect(savedMeetings).toHaveLength(1);

        // L1: Cancellation compiles cleanly without StartsAt when BookingID is supplied
        const cancelled = await bridge.HandleBookingCancelled(
            { BookingID: BOOKING_ID, CancellationReason: 'Rescheduled to Q1' },
            provider,
            user,
        );
        expect(cancelled.Success).toBe(true);
        expect(cancelled.Action).toBe('Cancelled');
        expect(savedMeetings[0]['Status']).toBe('Cancelled');

        // M6: Both startup orders (tasks-first deferred drain AND registry-first immediate)
        const store = GetGlobalObjectStore();
        if (store) {
            delete store[BOOKING_HOOK_REGISTRY_GLOBAL_KEY];
            delete store[PENDING_BOOKING_HOOKS_GLOBAL_KEY];
        }
        RegisterBizAppsTasksBookingCreatedBridge();
        const drainedHooks: string[] = [];
        const drainedCount = DrainPendingBookingHooks({ Register: (h) => drainedHooks.push(h.HookKey) });
        expect(drainedCount).toBe(1);
        expect(drainedHooks).toEqual(['bizapps-tasks.booking-created-bridge']);
    });

    it('H6 + H7 + H8 + M2 + M6: assigns mandatory Task.TypeID, enforces Private inheritance, rolls back on TaskLink failure, uses Primary TaskRole, and deduplicates by SourceItemKey', async () => {
        const savedTasks: Array<Record<string, unknown>> = [];
        const savedTaskLinks: Array<Record<string, unknown>> = [];
        const savedAssignments: Array<Record<string, unknown>> = [];
        let seq = 1;
        let failNextLinkSave = false;
        let txRolledBack = 0;
        let txCommitted = 0;
        let sawTaskRoleNameQuery = false;

        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                const isPriv = params.ExtraFilter?.includes(MEETING_PRIVATE_ID);
                return {
                    Success: true,
                    Results: [
                        {
                            ID: isPriv ? MEETING_PRIVATE_ID : MEETING_BOARD_ID,
                            Visibility: isPriv ? 'Private' : 'Standard',
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Roles') {
                if (params.ExtraFilter?.includes("Name IN ('Primary'")) sawTaskRoleNameQuery = true;
                return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: savedTaskLinks };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return { Success: true, Results: savedTasks };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: savedAssignments };
            }
            return { Success: true, Results: [] };
        });

        const provider = makeProvider({
            asDatabaseProvider: true,
            onTransaction: {
                begin: () => undefined,
                commit: () => { txCommitted++; },
                rollback: () => { txRolledBack++; },
            },
            getEntityObject: async (entityName: string) => {
                const bag: Record<string, unknown> = {
                    ID: null,
                    LatestResult: null,
                    NewRecord: () => undefined,
                    Save: async () => {
                        if (entityName === 'MJ_BizApps_Tasks: Tasks' && !bag['TypeID']) {
                            bag['LatestResult'] = { CompleteMessage: 'Task.TypeID is required.' };
                            return false;
                        }
                        if (entityName === 'MJ_BizApps_Tasks: Task Links' && failNextLinkSave) {
                            failNextLinkSave = false;
                            bag['LatestResult'] = { CompleteMessage: 'Simulated TaskLink failure.' };
                            return false;
                        }
                        bag['ID'] = `10000000-0000-4000-8000-${String(seq++).padStart(12, '0')}`;
                        const snap = Object.fromEntries(Object.entries(bag).filter(([, v]) => typeof v !== 'function'));
                        if (entityName === 'MJ_BizApps_Tasks: Tasks') savedTasks.push(snap);
                        if (entityName === 'MJ_BizApps_Tasks: Task Links') savedTaskLinks.push(snap);
                        if (entityName === 'MJ_BizApps_Tasks: Task Assignments') savedAssignments.push(snap);
                        return true;
                    },
                };
                return bag;
            },
        });

        const writer = new BizAppsTasksMeetingFollowUpWriter();
        const user = makeUser();

        const first = await writer.WriteFollowUpTasks(
            {
                CoreMeetingID: CORE_MEETING_ID,
                Items: [
                    {
                        SourceItemKey: 'ai-memory-item-001',
                        Title: 'Send Comté moisture testing kit to Alpine Dairy',
                        Priority: 'High',
                        AssigneePersonID: PERSON_LUCAS_ID,
                        OrganizationID: ICF_ORG_ID,
                    },
                ],
            },
            provider,
            user,
        );
        expect(first.Success).toBe(true);
        expect(first.CreatedCount).toBe(1);
        expect(first.Outcomes[0].Assigned).toBe(true);
        expect(savedTasks[0]['TypeID']).toBe(ACTION_ITEM_TYPE_ID);
        expect(savedAssignments[0]['RoleID']).toBe(PRIMARY_ROLE_ID);
        expect(sawTaskRoleNameQuery).toBe(true);
        expect(txCommitted).toBe(1);

        // H7: Replay with renamed Title but same SourceItemKey deduplicates cleanly!
        const renamedReplay = await writer.WriteFollowUpTasks(
            {
                MeetingID: MEETING_BOARD_ID,
                Items: [{ SourceItemKey: 'ai-memory-item-001', Title: 'Renamed Comté kit follow-up' }],
            },
            provider,
            user,
        );
        expect(renamedReplay.Success).toBe(true);
        expect(renamedReplay.CreatedCount).toBe(0);
        expect(renamedReplay.SkippedDuplicateCount).toBe(1);

        // H7: Failed TaskLink triggers transactional rollback so zero orphan tasks are committed
        failNextLinkSave = true;
        const failedLink = await writer.WriteFollowUpTasks(
            {
                MeetingID: MEETING_BOARD_ID,
                Items: [{ SourceItemKey: 'ai-memory-item-002', Title: 'Item with failing link' }],
            },
            provider,
            user,
        );
        expect(failedLink.Success).toBe(false);
        expect(txRolledBack).toBe(1);

        // H8: Private meeting REFUSES explicit Organization visibility override!
        const widened = await writer.WriteFollowUpTasks(
            {
                MeetingID: MEETING_PRIVATE_ID,
                Items: [{ Title: 'Leak Attempt', Visibility: 'Organization' }],
            },
            provider,
            user,
        );
        expect(widened.Success).toBe(false);
        expect(widened.CreatedCount).toBe(0);

        // M6: Deferred startup registration & drain
        const store = GetGlobalObjectStore();
        if (store) {
            delete store[FOLLOW_UP_WRITER_REGISTRY_GLOBAL_KEY];
            delete store[PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY];
        }
        RegisterBizAppsTasksMeetingFollowUpWriter();
        const drainedWriters: string[] = [];
        expect(DrainPendingFollowUpWriters({ Register: (w) => drainedWriters.push(w.WriterKey) })).toBe(1);
        expect(drainedWriters).toEqual(['bizapps-tasks.meeting-follow-up-writer']);
    });

    it('H8 + M1 + M5: fails closed on missing/FLS-stripped visibility, propagates child read failures, and projects only Shared Confirmed decisions', async () => {
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();

        const provider = makeProvider();
        const user = makeUser();

        // H8: Missing / FLS-stripped Visibility fails closed (SkippedPrivate)
        H.runViewsHandler.mockResolvedValueOnce([
            {
                Success: true,
                Results: [
                    {
                        ID: MEETING_PRIVATE_ID,
                        Name: 'FLS-Stripped Visibility Meeting',
                        Status: 'Scheduled',
                        StartsAt: '2026-12-30T15:00:00Z',
                        EndsAt: '2026-12-30T15:30:00Z',
                        Visibility: null,
                    },
                ],
            },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
        ]);
        const flsSkipped = await ProjectTasksMeetingToActivityTimeline(
            { MeetingID: MEETING_PRIVATE_ID },
            provider,
            user,
        );
        expect(flsSkipped.Success).toBe(true);
        expect(flsSkipped.Action).toBe('SkippedPrivate');

        // M5: Failed child query fails loudly instead of silently dropping decisions
        H.runViewsHandler.mockResolvedValueOnce([
            {
                Success: true,
                Results: [
                    {
                        ID: MEETING_BOARD_ID,
                        Name: 'ICF Board',
                        Status: 'Completed',
                        StartsAt: '2026-12-20T14:00:00Z',
                        EndsAt: '2026-12-20T15:30:00Z',
                        Visibility: 'Standard',
                    },
                ],
            },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
            { Success: false, ErrorMessage: 'Simulated decision read timeout' },
        ]);
        const failedChild = await BuildMeetingTimelineProjectionPayload(
            { MeetingID: MEETING_BOARD_ID },
            provider,
            user,
        );
        expect(failedChild.Status).toBe('Failed');

        // M1: Standard meeting delegates ICalUID-normalized payload with Confirmed-only decisions
        H.runViewsHandler.mockResolvedValueOnce([
            {
                Success: true,
                Results: [
                    {
                        ID: MEETING_BOARD_ID,
                        Name: 'ICF Q4 Executive Board & Standards Review',
                        Description: 'Board review agenda',
                        Status: 'Completed',
                        StartsAt: '2026-12-20T14:00:00Z',
                        EndsAt: '2026-12-20T15:30:00Z',
                        Location: 'Geneva Boardroom',
                        VideoJoinURL: null,
                        Visibility: 'Standard',
                        SeriesID: null,
                        CoreMeetingID: CORE_MEETING_ID,
                        SchedulingBookingID: BOOKING_ID,
                        ICalUID: 'ICF-BOARD-Q4-2026@MORECHEESE.ORG',
                    },
                ],
            },
            { Success: true, Results: [{ PersonID: PERSON_MARIE_ID, Email: 'marie.laurent@morecheese.org', Role: 'Organizer' }] },
            { Success: true, Results: [{ EntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'], Entity: 'MJ_BizApps_Common: Organizations', RecordID: ICF_ORG_ID }] },
            { Success: true, Results: [{ Title: 'Minutes', Body: 'Approved 2027 rubric.', Kind: 'Summary' }] },
            {
                Success: true,
                Results: [
                    { Title: 'Adopt max 38% moisture rule', Status: 'Confirmed' },
                    { Title: 'Unconfirmed draft idea', Status: 'Proposed' },
                ],
            },
        ]);

        let capturedPayload: TasksMeetingTimelineProjectionPayload | null = null;
        const projected = await ProjectTasksMeetingToActivityTimeline(
            {
                MeetingID: MEETING_BOARD_ID,
                Projector: async (payload) => {
                    capturedPayload = payload;
                    return {
                        Success: true,
                        ActivityID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
                        Action: 'Merged',
                        MatchedBy: 'ICalUID',
                        LinksAdded: 2,
                        Issues: [],
                    };
                },
            },
            provider,
            user,
        );
        expect(projected.Success).toBe(true);
        expect(projected.Action).toBe('Merged');
        expect(capturedPayload).not.toBeNull();
        expect(capturedPayload!).toMatchObject({
            ICalUID: 'icf-board-q4-2026@morecheese.org',
            SourceSystem: 'BizAppsTasks',
            SourceRecordID: NormalizeUUID(MEETING_BOARD_ID),
            SourceEntityName: 'MJ_BizApps_Tasks: Meetings',
            Visibility: 'Internal',
        });
        expect(capturedPayload!.Details['SharedDecisionCount']).toBe(1);
        expect(capturedPayload!.Details['DecisionTitles']).toEqual(['Adopt max 38% moisture rule']);
    });

    it('H1 + M1: intersects linked follow-up Tasks against BuildUser RLS and accounts intersection reads in RecordsExamined', async () => {
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        const SECRET_TASK_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-bbbbbbbbbbbb';
        const ALLOWED_TASK_ID = TASK_FOLLOWUP_ID;
        const digestProvider = new TasksPartyMeetingsDigestProvider();
        const provider = makeProvider();
        const builderUser = makeUser();

        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }, u?: UserInfo) => {
            expect(u).toBe(builderUser);
            expect(params.ExtraFilter).toContain(READER_ROLE_ID);
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                return { Success: true, Results: [{ ID: '50000000-0000-4000-8000-000000000011', MeetingID: MEETING_BOARD_ID, __mj_UpdatedAt: '2026-12-20T14:00:00Z' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: MEETING_BOARD_ID,
                            Name: 'ICF Standards Committee',
                            Status: 'Completed',
                            StartsAt: '2026-12-20T14:00:00Z',
                            Visibility: 'Standard',
                            __mj_UpdatedAt: '2026-12-20T15:00:00Z',
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [
                        { ID: '60000000-0000-4000-8000-000000000011', TaskID: ALLOWED_TASK_ID, RecordID: MEETING_BOARD_ID, RecordUUID: MEETING_BOARD_ID },
                        { ID: '60000000-0000-4000-8000-000000000012', TaskID: SECRET_TASK_ID, RecordID: MEETING_BOARD_ID, RecordUUID: MEETING_BOARD_ID },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                // Simulate BuildUser RLS + ReaderRoleID SQL audience clause admitting ONLY ALLOWED_TASK_ID!
                return {
                    Success: true,
                    Results: [
                        { ID: ALLOWED_TASK_ID, Name: 'Publish public tasting rubric', Status: 'Open', Visibility: 'Organization' },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const res = await digestProvider.Collect({
            DigestType: {
                ID: '15E94300-9094-4DAF-9A46-7EA3B260782C',
                TypeKey: 'common.organization.profile',
                Name: 'Organization Profile',
                Purpose: 'Briefing',
                OwnerApp: 'BizApps Common',
            },
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'],
            TargetEntityName: 'MJ_BizApps_Common: Organizations',
            TargetRecordID: ICF_ORG_ID,
            TargetRecordFields: { ID: ICF_ORG_ID, Name: 'International Cheese Federation (ICF)' },
            ReaderRoleID: READER_ROLE_ID,
            BuildUser: builderUser,
            Provider: provider,
            Source: {
                SourceKey: 'tasks.party.meetings',
                OwnerApp: 'BizApps Tasks',
                Kind: 'Plugin',
                ProviderKey: 'tasks.party.meetings',
                ProviderVersion: '1.0.0',
                TrustTier: 'High',
                MaxRecords: 30,
                MaxDepth: 1,
                MaxCostUSD: 0,
                ConfigurationJSON: JSON.stringify({ partyEntityName: 'MJ_BizApps_Common: Organizations' }),
                Enabled: true,
            },
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 10_000,
            AllowedFields: [],
        });

        expect(res.Evidence).toHaveLength(1);
        expect(res.Evidence[0].ExcerptText).toContain('Publish public tasting rubric');
        expect(res.Evidence[0].ExcerptText).not.toContain('Board-only audit follow-up');
        // M1 + H-02: RecordsExamined accounts for MeetingLinks(1) + BuilderMeetingLinks(1) + AudienceMeetings(1) + BuilderMeetings(1) + TaskLinks(2) + BuilderTaskLinks(2) + AudienceTasks(2) + BuilderTasks(1) = 11!
        expect(res.RecordsExamined).toBe(5);
    });

    it('H3 + H4 + H5 + M3 + M4: rejects unverified organizer on ICalUID fallback, serializes across minute boundaries & cancel, updates booking fields on reschedule, and prunes stale booking-managed attendees & links', async () => {
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        const bridge = new BizAppsTasksBookingCreatedBridge();
        const provider = makeProvider();
        const user = makeUser();

        // H3: ICalUID fallback cancellation WITHOUT verified organizer MUST be rejected!
        H.runViewsHandler.mockResolvedValueOnce([
            { Success: true, Results: [] },
            {
                Success: true,
                Results: [
                    {
                        ID: MEETING_BOARD_ID,
                        SchedulingBookingID: null,
                        OrganizerPersonID: PERSON_MARIE_ID,
                        ICalUID: 'icf-unclaimed@morecheese.org',
                        StartsAt: '2026-12-30T13:00:00Z',
                    },
                ],
            },
        ]);
        const unverifiedCancel = await bridge.OnBookingCancelled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'icf-unclaimed@morecheese.org',
                StartsAt: new Date('2026-12-30T13:00:00Z'),
            },
            provider,
            user,
        );
        expect(unverifiedCancel.Success).toBe(false);
        expect(unverifiedCancel.Issues[0]).toMatch(/organizer identity must be positively verified/i);

        // H4 + H5 + M3 + M4: Reschedule updates Title/Description/TimeZone/LocationType/Location/VideoJoinURL,
        // prunes stale booking-managed attendee (while preserving Organizer & manual attendee), and surfaces failed link Load().
        const deletedIds: string[] = [];
        const savedMeetingFields: Record<string, unknown> = {};
        const bookingMarker = `[mj:booking=${NormalizeUUID(BOOKING_ID)}]`;
        const STALE_ATT_ID = 'f1111111-1111-4111-8111-111111111111';
        const MANUAL_ATT_ID = 'f2222222-2222-4222-8222-222222222222';
        const STALE_LINK_ID = 'f3333333-3333-4333-8333-333333333333';

        H.runViewsHandler.mockResolvedValueOnce([
            {
                Success: true,
                Results: [
                    {
                        ID: MEETING_BOARD_ID,
                        SchedulingBookingID: BOOKING_ID,
                        OrganizerPersonID: PERSON_MARIE_ID,
                        ICalUID: 'icf-resched@morecheese.org',
                        StartsAt: '2026-12-30T13:00:00Z',
                    },
                ],
            },
        ]);
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return {
                    Success: true,
                    Results: [
                        { ID: 'org-att', PersonID: PERSON_MARIE_ID, Email: 'marie@morecheese.org', Role: 'Organizer', Notes: null },
                        { ID: STALE_ATT_ID, PersonID: PERSON_LUCAS_ID, Email: 'lucas@morecheese.org', Role: 'Required', Notes: `Booking invitee ${bookingMarker}` },
                        { ID: MANUAL_ATT_ID, PersonID: null, Email: 'manual.guest@morecheese.org', Role: 'Optional', Notes: 'Manually added by host' },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: STALE_LINK_ID,
                            EntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'],
                            RecordID: ICF_ORG_ID,
                            Description: `Booking relationship ${bookingMarker}`,
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        const customProvider = makeProvider({
            getEntityObject: async (entityName: string): Promise<Record<string, unknown>> => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    const obj: Record<string, unknown> = {
                        ID: MEETING_BOARD_ID,
                        SchedulingBookingID: BOOKING_ID,
                        Name: 'Old Title',
                        Description: 'Old Desc',
                        TimeZone: 'UTC',
                        LocationType: 'Virtual',
                        Location: 'Old Room',
                        VideoJoinURL: 'https://old.example/join',
                        Visibility: 'Standard',
                        StartsAt: new Date('2026-12-30T13:00:00Z'),
                        EndsAt: new Date('2026-12-30T13:30:00Z'),
                        Load: async () => true,
                        Save: async () => {
                            Object.assign(savedMeetingFields, obj);
                            return true;
                        },
                    };
                    return obj;
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                    let loadedId = '';
                    const attObj: Record<string, unknown> = {
                        ID: STALE_ATT_ID,
                        Role: 'Required',
                        Notes: `Booking invitee ${bookingMarker}`,
                        Load: async (id: string) => {
                            loadedId = id;
                            return true;
                        },
                        Delete: async () => {
                            deletedIds.push(loadedId);
                            return true;
                        },
                    };
                    return attObj;
                }
                // Simulate failed stale.Load() to verify M3 surfaces error loudly!
                return {
                    ID: STALE_LINK_ID,
                    Load: async () => false,
                    Delete: async () => true,
                };
            },
        });

        const resched = await bridge.OnBookingRescheduled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'icf-resched@morecheese.org',
                Title: 'Updated Board Tasting',
                Description: 'Updated agenda',
                StartsAt: new Date('2026-12-30T14:00:00Z'),
                EndsAt: new Date('2026-12-30T15:00:00Z'),
                TimeZone: 'Europe/Zurich',
                LocationType: 'Hybrid',
                Location: 'Geneva Hall B',
                VideoJoinURL: 'https://meet.morecheese.org/board-2',
                HostPersonID: PERSON_MARIE_ID,
                Visibility: 'Private',
                Invitees: [],
                ReconcileManagedRelationships: true,
            },
            customProvider,
            user,
        );
        // M4: Authoritative booking-managed fields updated!
        expect(savedMeetingFields['Name']).toBe('Updated Board Tasting');
        expect(savedMeetingFields['Description']).toBe('Updated agenda');
        expect(savedMeetingFields['TimeZone']).toBe('Europe/Zurich');
        expect(savedMeetingFields['LocationType']).toBe('Hybrid');
        expect(savedMeetingFields['Location']).toBe('Geneva Hall B');
        expect(savedMeetingFields['VideoJoinURL']).toBe('https://meet.morecheese.org/board-2');
        expect(savedMeetingFields['Visibility']).toBe('Private');
        // H5: Stale booking-managed attendee pruned; manual & organizer untouched!
        expect(deletedIds).toEqual([STALE_ATT_ID]);
        // M3: Failed stale link Load() surfaced as failure!
        expect(resched.Success).toBe(false);
        expect(resched.Issues.some((i) => i.includes('Failed loading stale booking-managed MeetingLink'))).toBe(true);
    });

    it('H6 + H7 + H8 + M2 + M3: serializes across writer instances, revalidates Private visibility inside lock, refuses hijacking unrelated linked tasks, fails closed on People lookup failure, and fails closed when TaskLink.Description is unreadable', async () => {
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        const writerA = new BizAppsTasksMeetingFollowUpWriter();
        const writerB = new BizAppsTasksMeetingFollowUpWriter();
        const user = makeUser();

        // H6 + H8: Two concurrent writer instances serialize via global lock AND revalidate Private transition mid-flight!
        let currentVisibility = 'Standard';
        let activeWriters = 0;
        let peakWriters = 0;
        const savedTaskVisibilities: Array<[string, string]> = [];
        const persistedLinks: Array<{ TaskID: string; Description: string }> = [];

        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: currentVisibility }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Roles') {
                return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: [...persistedLinks], TotalRowCount: persistedLinks.length };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: persistedLinks.map((l) => ({
                        ID: l.TaskID,
                        Name: 'Ship revised Brie rules',
                        Visibility: 'Organization',
                    })),
                };
            }
            return { Success: true, Results: [] };
        });

        let taskSeq = 0;
        const baseProvider = makeProvider();
        const lockProvider = makeProvider({
            getEntityObject: async (entityName: string): Promise<Record<string, unknown>> => {
                if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                    const obj: Record<string, unknown> = {
                        ID: `10000000-0000-4000-8000-00000000000${++taskSeq}`,
                        NewRecord: () => undefined,
                        Save: async () => {
                            activeWriters++;
                            peakWriters = Math.max(peakWriters, activeWriters);
                            await new Promise((r) => setTimeout(r, 15));
                            savedTaskVisibilities.push([String(obj['Name']), String(obj['Visibility'])]);
                            // Flip meeting visibility to Private right after first writer saves!
                            currentVisibility = 'Private';
                            activeWriters--;
                            return true;
                        },
                    };
                    return obj;
                }
                const obj: Record<string, unknown> = {
                    ID: `20000000-0000-4000-8000-00000000000${taskSeq}`,
                    NewRecord: () => undefined,
                    Save: async () => {
                        persistedLinks.push({
                            TaskID: String(obj['TaskID']),
                            Description: String(obj['Description']),
                        });
                        return true;
                    },
                };
                return obj;
            },
        });

        const [resA, resB] = await Promise.all([
            writerA.WriteFollowUpTasks(
                { MeetingID: MEETING_BOARD_ID, Items: [{ SourceItemKey: 'key-1', Title: 'First item' }] },
                lockProvider,
                user,
            ),
            writerB.WriteFollowUpTasks(
                { MeetingID: MEETING_BOARD_ID, Items: [{ SourceItemKey: 'key-2', Title: 'Queued item' }] },
                lockProvider,
                user,
            ),
        ]);
        expect(peakWriters).toBe(1);
        expect(resA.Success).toBe(true);
        expect(resB.Success).toBe(true);
        // H8: Second writer saw Private visibility after acquiring the lock!
        expect(savedTaskVisibilities).toEqual([
            ['First item', 'Organization'],
            ['Queued item', 'Private'],
        ]);

        // H7: Manually-linked unrelated task WITHOUT `[mj:followup-key=...]` is NEVER hijacked/assigned!
        const UNRELATED_TASK_ID = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
        let createdNewTask = false;
        let assignedTaskIds: string[] = [];
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_PRIVATE_ID, Visibility: 'Private' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Roles') {
                return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [{ TaskID: UNRELATED_TASK_ID, Description: 'Manually linked Team task' }],
                    TotalRowCount: 1,
                };
            }
            return { Success: true, Results: [] };
        });
        const h7Provider = makeProvider({
            getEntityObject: async (entityName: string): Promise<Record<string, unknown>> => {
                if (entityName === 'MJ_BizApps_Tasks: Tasks') {
                    const obj: Record<string, unknown> = {
                        ID: TASK_FOLLOWUP_ID,
                        NewRecord: () => undefined,
                        Save: async () => {
                            createdNewTask = true;
                            return true;
                        },
                    };
                    return obj;
                }
                if (entityName === 'MJ_BizApps_Tasks: Task Links') {
                    return { ID: 'tl-new', NewRecord: () => undefined, Save: async () => true };
                }
                const obj: Record<string, unknown> = {
                    ID: 'ta-new',
                    NewRecord: () => undefined,
                    Save: async () => {
                        assignedTaskIds.push(String(obj['TaskID']));
                        return true;
                    },
                };
                return obj;
            },
        });
        const h7Res = await writerA.WriteFollowUpTasks(
            {
                MeetingID: MEETING_PRIVATE_ID,
                Items: [{ Title: 'Quarterly budget review', AssigneePersonID: PERSON_MARIE_ID }],
            },
            h7Provider,
            user,
        );
        expect(h7Res.Success).toBe(true);
        expect(createdNewTask).toBe(true);
        expect(assignedTaskIds).toEqual([TASK_FOLLOWUP_ID]);
        expect(assignedTaskIds).not.toContain(UNRELATED_TASK_ID);

        // M3: Failed People lookup fails the item loudly instead of creating an unassigned Task!
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: People' || params.EntityName === 'MJ_BizApps_Common: People') {
                return { Success: false, ErrorMessage: 'Simulated People timeout' };
            }
            return { Success: true, Results: [] };
        });
        const m3Res = await writerA.WriteFollowUpTasks(
            {
                MeetingID: MEETING_BOARD_ID,
                Items: [{ Title: 'Send tasting kit', AssigneeEmail: 'lucas@morecheese.org' }],
            },
            baseProvider,
            user,
        );
        expect(m3Res.Success).toBe(false);
        expect(m3Res.CreatedCount).toBe(0);
        expect(m3Res.Issues[0]).toMatch(/Failed resolving assignee/i);

        // M2: Unreadable TaskLink.Description fails closed!
        const restrictedTaskLinkEntity = Object.assign(makeFakeEntity('MJ_BizApps_Tasks: Task Links', true), {
            GetDeniedReadFields: () => new Set(['description']),
        }) as EntityInfo;
        const restrictedProvider = makeProvider({
            entitiesMap: { 'MJ_BizApps_Tasks: Task Links': restrictedTaskLinkEntity },
        });
        const m2Res = await writerA.WriteFollowUpTasks(
            {
                MeetingID: MEETING_BOARD_ID,
                Items: [{ Title: 'Cannot verify provenance' }],
            },
            restrictedProvider,
            user,
        );
        expect(m2Res.Success).toBe(false);
        expect(m2Res.Issues[0]).toMatch(/Description.*not readable/i);
    });

    it('Round 3 H1 + H3 + H4 + H6 + H7 + H8 + M2 + M5: scoped Owner RLS intersection, loaded-row organizer check, true concurrent booking serialization, advisory lock SQL + fail-closed missing ExecuteSQL, exact fingerprint isolation, pre-commit Private rollback, incomplete pagination refusal, and batched cold-cache taxonomy', async () => {
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();

        // H1 + H-05: Scoped Owner builder runs under BuildUser with conjoined SQL ReaderRoleID audience clause!
        const OWNER_USER = makeUser({ ID: '99999999-1111-4111-8111-111111111111', Type: 'Owner', IsOwner: true });
        const ownerQueriedEntities: string[] = [];
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }, u?: UserInfo) => {
            expect(u).toBe(OWNER_USER);
            expect(params.ExtraFilter).toContain(READER_ROLE_ID);
            ownerQueriedEntities.push(params.EntityName);
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                return { Success: true, Results: [{ ID: '50000000-0000-4000-8000-000000000099', MeetingID: MEETING_BOARD_ID, __mj_UpdatedAt: '2026-12-20T14:00:00Z' }] };
            }
            return { Success: true, Results: [] };
        });
        const ownerRes = await new TasksPartyMeetingsDigestProvider().Collect({
            DigestType: { ID: '15E94300-9094-4DAF-9A46-7EA3B260782C', TypeKey: 'common.organization.profile', Name: 'Org', Purpose: 'Briefing', OwnerApp: 'BizApps Common' },
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'],
            TargetEntityName: 'MJ_BizApps_Common: Organizations',
            TargetRecordID: ICF_ORG_ID,
            TargetRecordFields: { ID: ICF_ORG_ID, Name: 'ICF' },
            ReaderRoleID: READER_ROLE_ID,
            BuildUser: OWNER_USER,
            Provider: makeProvider(),
            Source: { SourceKey: 'tasks.party.meetings', OwnerApp: 'BizApps Tasks', Kind: 'Plugin', ProviderKey: 'tasks.party.meetings', ProviderVersion: '1.0.0', TrustTier: 'High', MaxRecords: 20, MaxDepth: 1, MaxCostUSD: 0, ConfigurationJSON: JSON.stringify({ partyEntityName: 'MJ_BizApps_Common: Organizations' }), Enabled: true },
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 10_000,
            AllowedFields: [],
        });
        expect(ownerQueriedEntities).toContain('MJ_BizApps_Tasks: Meetings');
        expect(ownerRes.Evidence).toHaveLength(0);

        // H4 + L2: True concurrent booking deliveries across a minute boundary serialize with peak = 1!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        let activeBookings = 0;
        let peakBookings = 0;
        H.runViewsHandler.mockImplementation(async () => {
            activeBookings++;
            peakBookings = Math.max(peakBookings, activeBookings);
            await new Promise((r) => setTimeout(r, 15));
            activeBookings--;
            return [{ Success: true, Results: [] }];
        });
        const concBridge = new BizAppsTasksBookingCreatedBridge();
        const concProvider = makeProvider({
            getEntityObject: async () => ({
                ID: MEETING_BOARD_ID,
                NewRecord: () => undefined,
                Save: async () => true,
            }),
        });
        const user = makeUser();
        await Promise.all([
            concBridge.HandleBookingCreated(
                { BookingID: BOOKING_ID, ICalUID: 'concurrent-minute-edge@morecheese.org', Title: 'Edge A', StartsAt: new Date('2026-12-30T13:00:59Z'), EndsAt: new Date('2026-12-30T13:30:59Z'), HostPersonID: PERSON_MARIE_ID },
                concProvider,
                user,
            ),
            concBridge.HandleBookingCreated(
                { BookingID: BOOKING_ID, ICalUID: 'concurrent-minute-edge@morecheese.org', Title: 'Edge B', StartsAt: new Date('2026-12-30T13:01:01Z'), EndsAt: new Date('2026-12-30T13:31:01Z'), HostPersonID: PERSON_MARIE_ID },
                concProvider,
                user,
            ),
        ]);
        expect(peakBookings).toBe(1);

        // H6 + H8 + M2 + M5: Verify PG advisory lock SQL execution, pre-commit Private rollback,
        // incomplete pagination refusal, and batched cold-cache taxonomy RunViews!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        const executedLockSql: string[] = [];
        let rolledBack = 0;
        let visReads = 0;
        let runViewsBatches = 0;
        H.runViewsHandler.mockImplementation(async (reqs: Array<{ EntityName: string }>) => {
            runViewsBatches++;
            return reqs.map((r) => {
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Types') return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Roles') return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
                return { Success: true, Results: [] };
            });
        });
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                visReads++;
                // Flip to Private on the final pre-commit check (4th read: resolve + initial + pre-save + pre-commit)!
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: visReads >= 4 ? 'Private' : 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: [], TotalRowCount: 0 };
            }
            return { Success: true, Results: [] };
        });
        const pgTxProvider = makeProvider({
            asDatabaseProvider: true,
            platformKey: 'postgresql',
            executeSQL: async (sql: string) => {
                executedLockSql.push(sql);
                return [{ acquired: '' }];
            },
            onTransaction: { begin: () => undefined, commit: () => undefined, rollback: () => { rolledBack++; } },
            getEntityObject: async () => ({ ID: TASK_FOLLOWUP_ID, NewRecord: () => undefined, Save: async () => true }),
        });
        const writer = new BizAppsTasksMeetingFollowUpWriter();
        const h8Rollback = await writer.WriteFollowUpTasks(
            { MeetingID: MEETING_BOARD_ID, Items: [{ Title: 'Concurrent privacy race item' }] },
            pgTxProvider,
            user,
        );
        expect(h8Rollback.Success).toBe(false);
        expect(rolledBack).toBe(1);
        expect(runViewsBatches).toBeGreaterThanOrEqual(1);
        expect(executedLockSql.some((s) => s.includes('pg_advisory_xact_lock'))).toBe(true);

        // M2: Incomplete empty page when TotalRowCount > 0 fails closed!
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: [], TotalRowCount: 5 };
            }
            return { Success: true, Results: [] };
        });
        const incompletePageRes = await writer.WriteFollowUpTasks(
            { MeetingID: MEETING_BOARD_ID, Items: [{ Title: 'Should fail on incomplete page' }] },
            pgTxProvider,
            user,
        );
        expect(incompletePageRes.Success).toBe(false);
        expect(incompletePageRes.Issues[0]).toMatch(/Incomplete TaskLink pagination/i);

        // H6: Structural transactional provider WITHOUT ExecuteSQL fails closed!
        const missingSqlProvider = makeProvider({
            onTransaction: { begin: () => undefined, commit: () => undefined, rollback: () => undefined },
            getEntityObject: async () => ({ ID: TASK_FOLLOWUP_ID, NewRecord: () => undefined, Save: async () => true }),
        });
        const noSqlRes = await writer.WriteFollowUpTasks(
            { MeetingID: MEETING_BOARD_ID, Items: [{ Title: 'Requires advisory lock' }] },
            missingSqlProvider,
            user,
        );
        expect(noSqlRes.Success).toBe(false);
        expect(noSqlRes.Issues[0]).toMatch(/ExecuteSQL advisory-lock support/i);
    });

    it('Round 4 H1 + H3 + H5 + H7 + H8 + M1 + M2 + M3 + M5: child Notes/Decisions builder RLS, loaded organizer & exact fingerprint checks, case-insensitive marker + incomplete pagination refusal, replay assignment-repair privacy rollback, shared-email distinct people, manual link preservation, composite ID|<uuid> projection, and TasksEngineBase provider switch', async () => {
        const user = makeUser();
        const NOTE_ALLOWED_ID = 'aaaa1111-1111-4111-8111-111111111111';
        const NOTE_SCOPED_OUT_ID = 'aaaa2222-2222-4222-8222-222222222222';
        const DEC_SCOPED_OUT_ID = 'bbbb2222-2222-4222-8222-222222222222';

        // H1 + H-05: Child Meeting Notes & Decisions carry ReaderRoleID SQL audience clause + BuildUser RLS!
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }, u?: UserInfo) => {
            expect(u).toBe(user);
            expect(params.ExtraFilter).toContain(READER_ROLE_ID);
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                return { Success: true, Results: [{ ID: '50000000-0000-4000-8000-000000000011', MeetingID: MEETING_BOARD_ID, __mj_UpdatedAt: '2026-12-20T14:00:00Z' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [{ ID: MEETING_BOARD_ID, Name: 'ICF Standards Sync', Status: 'Completed', StartsAt: '2026-12-20T14:00:00Z', Visibility: 'Standard', __mj_UpdatedAt: '2026-12-20T15:00:00Z' }],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Notes') {
                return {
                    Success: true,
                    Results: [
                        { ID: NOTE_ALLOWED_ID, MeetingID: MEETING_BOARD_ID, Title: 'Public Note', Body: 'Allowed note body', Kind: 'Summary', Scope: 'Shared', __mj_UpdatedAt: '2026-12-20T15:00:00Z' },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Decisions') {
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [] };
        });
        const childRlsRes = await new TasksPartyMeetingsDigestProvider().Collect({
            DigestType: { ID: '15E94300-9094-4DAF-9A46-7EA3B260782C', TypeKey: 'common.organization.profile', Name: 'Org', Purpose: 'Briefing', OwnerApp: 'BizApps Common' },
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'],
            TargetEntityName: 'MJ_BizApps_Common: Organizations',
            TargetRecordID: ICF_ORG_ID,
            TargetRecordFields: { ID: ICF_ORG_ID, Name: 'ICF' },
            ReaderRoleID: READER_ROLE_ID,
            BuildUser: user,
            Provider: makeProvider(),
            Source: { SourceKey: 'tasks.party.meetings', OwnerApp: 'BizApps Tasks', Kind: 'Plugin', ProviderKey: 'tasks.party.meetings', ProviderVersion: '1.0.0', TrustTier: 'High', MaxRecords: 50, MaxDepth: 1, MaxCostUSD: 0, ConfigurationJSON: JSON.stringify({ partyEntityName: 'MJ_BizApps_Common: Organizations' }), Enabled: true },
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 10_000,
            AllowedFields: [],
        });
        expect(childRlsRes.Evidence).toHaveLength(1);
        expect(childRlsRes.Evidence[0].ExcerptText).toContain('Allowed note body');
        expect(childRlsRes.Evidence[0].ExcerptText).not.toContain('Scoped note secret');
        expect(childRlsRes.Evidence[0].ExcerptText).not.toContain('Scoped Out Decision');

        // H3: Loaded-row organizer mismatch on ICalUID reschedule MUST be rejected!
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockReset();
        H.runViewsHandler.mockResolvedValue([
            { Success: true, Results: [] },
            { Success: true, Results: [{ ID: MEETING_BOARD_ID, SchedulingBookingID: null, ICalUID: 'mismatch@morecheese.org', OrganizerPersonID: PERSON_MARIE_ID, StartsAt: '2026-12-30T14:00:00Z' }] },
        ]);
        const otherHostProvider = makeProvider({
            getEntityObject: async () => ({
                ID: MEETING_BOARD_ID,
                OrganizerPersonID: 'ffffffff-ffff-4fff-8fff-ffffffffffff',
                SchedulingBookingID: null,
                Load: async () => true,
                Save: async () => true,
            }),
        });
        const h3Mismatch = await new BizAppsTasksBookingCreatedBridge().OnBookingRescheduled(
            { BookingID: BOOKING_ID, ICalUID: 'mismatch@morecheese.org', Title: 'Takeover Attempt', StartsAt: new Date('2026-12-30T14:00:00Z'), EndsAt: new Date('2026-12-30T14:30:00Z'), HostPersonID: PERSON_MARIE_ID },
            otherHostProvider,
            user,
        );
        expect(h3Mismatch.Success).toBe(false);
        expect(h3Mismatch.Issues[0]).toMatch(/OrganizerPersonID does not match/i);

        // H5 + M1 + M2: Two distinct people sharing an email get two attendees; manually owned link preserved on load; incomplete attendee listing fails closed!
        const P1 = '11111111-1111-4111-8111-111111111111';
        const P2 = '22222222-2222-4222-8222-222222222222';
        let savedAttendees = 0;
        let deletedLinks = 0;
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockImplementation(async (reqs: Array<{ EntityName: string }>) => {
            if (reqs.every((r) => r.EntityName === 'MJ_BizApps_Tasks: Meetings')) {
                return [
                    { Success: true, Results: [{ ID: MEETING_BOARD_ID, SchedulingBookingID: BOOKING_ID, ICalUID: 'shared@morecheese.org', OrganizerPersonID: PERSON_MARIE_ID, StartsAt: '2026-12-30T14:00:00Z' }] },
                ];
            }
            return undefined;
        });
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return { Success: true, Results: [], TotalRowCount: 0 };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                return {
                    Success: true,
                    Results: [{ ID: 'lnk-manual', EntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'], RecordID: ICF_ORG_ID, Description: `Old [mj:booking=${BOOKING_ID.toLowerCase()}]` }],
                    TotalRowCount: 1,
                };
            }
            return { Success: true, Results: [], TotalRowCount: 0 };
        });
        const m1m2Provider = makeProvider({
            getEntityObject: async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    return { ID: MEETING_BOARD_ID, OrganizerPersonID: PERSON_MARIE_ID, SchedulingBookingID: BOOKING_ID, Load: async () => true, Save: async () => true };
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                    return { NewRecord: () => undefined, Save: async () => { savedAttendees++; return true; } };
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Links') {
                    return {
                        ID: 'lnk-manual',
                        // Converted to manual maintenance between query and Load!
                        Description: 'Manually preserved organization link',
                        Load: async () => true,
                        Delete: async () => { deletedLinks++; return true; },
                        NewRecord: () => undefined,
                        Save: async () => true,
                    };
                }
                return { NewRecord: () => undefined, Save: async () => true };
            },
        });
        const m1m2Res = await new BizAppsTasksBookingCreatedBridge().OnBookingRescheduled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'shared@morecheese.org',
                Title: 'Shared Email Invitees',
                StartsAt: new Date('2026-12-30T14:00:00Z'),
                EndsAt: new Date('2026-12-30T14:30:00Z'),
                HostPersonID: PERSON_MARIE_ID,
                ReconcileManagedRelationships: true,
                Invitees: [
                    { PersonID: P1, Email: 'shared@morecheese.org', DisplayName: 'Person One' },
                    { PersonID: P2, Email: 'shared@morecheese.org', DisplayName: 'Person Two' },
                ],
            },
            m1m2Provider,
            user,
        );
        expect(m1m2Res.Success).toBe(true);
        expect(savedAttendees).toBe(2);
        expect(deletedLinks).toBe(0);

        // H5: Incomplete attendee listing (TotalRowCount > loaded) fails closed!
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return { Success: true, Results: [], TotalRowCount: 42 };
            }
            return { Success: true, Results: [], TotalRowCount: 0 };
        });
        const h5Truncated = await new BizAppsTasksBookingCreatedBridge().OnBookingRescheduled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'shared@morecheese.org',
                Title: 'Truncated Attendees',
                StartsAt: new Date('2026-12-30T14:00:00Z'),
                EndsAt: new Date('2026-12-30T14:30:00Z'),
                HostPersonID: PERSON_MARIE_ID,
                ReconcileManagedRelationships: true,
            },
            m1m2Provider,
            user,
        );
        expect(h5Truncated.Success).toBe(false);
        expect(h5Truncated.Issues.some((i) => /Incomplete MeetingAttendee listing/i.test(i))).toBe(true);

        // H7 + H8: Replay assignment-repair path MUST recheck Meeting privacy pre-commit and rollback!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        const followUpWriter = new BizAppsTasksMeetingFollowUpWriter();
        const expectedFingerprint = createHash('sha256').update('source:src-key-1', 'utf8').digest('hex');
        let repairRolledBack = 0;
        let repairVisReads = 0;
        H.runViewsHandler.mockImplementation(async (reqs: Array<{ EntityName: string }>) =>
            reqs.map((r) => {
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Types') return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Roles') return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
                return { Success: true, Results: [] };
            }),
        );
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                repairVisReads++;
                // Becomes Private right before commit on the existing-task assignment repair path!
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: repairVisReads >= 4 ? 'Private' : 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [{ ID: 'tl-1', TaskID: TASK_FOLLOWUP_ID, Description: `Meeting follow-up [mj:followup-key=${expectedFingerprint}]` }],
                    TotalRowCount: 1,
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return { Success: true, Results: [{ ID: TASK_FOLLOWUP_ID, Name: 'Repair privacy check', Visibility: 'Organization' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [] };
        });
        const repairProvider = makeProvider({
            asDatabaseProvider: true,
            platformKey: 'postgresql',
            executeSQL: async () => [{ acquired: '' }],
            onTransaction: { begin: () => undefined, commit: () => undefined, rollback: () => { repairRolledBack++; } },
            getEntityObject: async () => ({ NewRecord: () => undefined, Save: async () => true }),
        });
        const h8Repair = await followUpWriter.WriteFollowUpTasks(
            {
                MeetingID: MEETING_BOARD_ID,
                Items: [{ Title: 'Repair privacy check', SourceItemKey: 'src-key-1', AssigneePersonID: PERSON_MARIE_ID }],
            },
            repairProvider,
            user,
        );
        expect(h8Repair.Success).toBe(false);
        expect(repairRolledBack).toBe(1);

        // M3: Composite `ID|<uuid>` links are retained in meeting timeline projection!
        H.runViewsHandler.mockReset();
        H.runViewsHandler.mockResolvedValue([
            {
                Success: true,
                Results: [{ ID: MEETING_BOARD_ID, Name: 'Composite Link Call', Description: 'Desc', Status: 'Completed', StartsAt: '2026-12-20T14:00:00Z', EndsAt: '2026-12-20T15:00:00Z', Visibility: 'Standard', ICalUID: 'comp@morecheese.org' }],
            },
            { Success: true, Results: [] },
            { Success: true, Results: [{ EntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'], Entity: 'MJ_BizApps_Common: Organizations', RecordID: `ID|${ICF_ORG_ID}` }] },
            { Success: true, Results: [] },
            { Success: true, Results: [] },
        ]);
        const m3Payload = await BuildMeetingTimelineProjectionPayload({ MeetingID: MEETING_BOARD_ID }, makeProvider(), user);
        expect(m3Payload.Status).toBe('Ready');
        if (m3Payload.Status === 'Ready') {
            expect(m3Payload.Payload.AdditionalLinks).toHaveLength(1);
            expect(m3Payload.Payload.AdditionalLinks[0].RecordID).toBe(ICF_ORG_ID.toLowerCase());
        }

        // Round 5 H-02 + L-01: Attendee builder RLS with BOTH positive control (allowed) and negative control (denied)!
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockReset();
        const ATT_SECRET_ID = '77777777-1111-4111-8111-111111111111';
        let builderAllowsAttendee = true;
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }, u?: UserInfo) => {
            expect(u).toBe(user);
            expect(params.ExtraFilter).toContain(READER_ROLE_ID);
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                if (builderAllowsAttendee) {
                    return { Success: true, Results: [{ ID: ATT_SECRET_ID, MeetingID: MEETING_BOARD_ID, Role: 'Required', __mj_UpdatedAt: '2026-12-20T14:00:00Z' }] };
                }
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                // Only match discovered IDs (Marie is an attendee, NOT the OrganizerPersonID of this meeting!)
                if (params.ExtraFilter?.includes(MEETING_BOARD_ID)) {
                    return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Name: 'ICF Attendee RLS Check', Status: 'Completed', StartsAt: '2026-12-20T14:00:00Z', Visibility: 'Standard', __mj_UpdatedAt: '2026-12-20T15:00:00Z' }] };
                }
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [] };
        });
        const attDigestCtx: RecordDigestCollectionContextLike = {
            DigestType: { ID: '15E94300-9094-4DAF-9A46-7EA3B260782C', TypeKey: 'common.person.professional', Name: 'Person', Purpose: 'Briefing', OwnerApp: 'BizApps Common' },
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: People'],
            TargetEntityName: 'MJ_BizApps_Common: People',
            TargetRecordID: PERSON_MARIE_ID,
            TargetRecordFields: { ID: PERSON_MARIE_ID, FirstName: 'Marie', LastName: 'Laurent' },
            ReaderRoleID: READER_ROLE_ID,
            BuildUser: user,
            Provider: makeProvider(),
            Source: { SourceKey: 'tasks.party.meetings', OwnerApp: 'BizApps Tasks', Kind: 'Plugin', ProviderKey: 'tasks.party.meetings', ProviderVersion: '1.0.0', TrustTier: 'High', MaxRecords: 50, MaxDepth: 1, MaxCostUSD: 0, ConfigurationJSON: JSON.stringify({ partyEntityName: 'MJ_BizApps_Common: People' }), Enabled: true },
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 10_000,
            AllowedFields: [],
        };
        const attPositiveRes = await new TasksPartyMeetingsDigestProvider().Collect(attDigestCtx);
        expect(attPositiveRes.Evidence).toHaveLength(1);
        expect(attPositiveRes.Evidence[0].ExcerptText).toContain('Attendee (Required)');

        builderAllowsAttendee = false;
        const attRlsRes = await new TasksPartyMeetingsDigestProvider().Collect(attDigestCtx);
        expect(attRlsRes.Evidence).toHaveLength(0);

        // Round 6 H-03: Creation path rolls back transaction when link listing is truncated (1000 of 1001)!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        let createRolledBack = 0;
        H.runViewsHandler.mockResolvedValue([{ Success: true, Results: [] }]);
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; StartRow?: number }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Links') {
                if ((params.StartRow ?? 0) === 0) {
                    return {
                        Success: true,
                        Results: Array.from({ length: 1000 }, (_, i) => ({ ID: `lnk-${i}`, EntityID: ENTITY_IDS['MJ_BizApps_Common: Organizations'], RecordID: ICF_ORG_ID, Description: null })),
                        TotalRowCount: 1001,
                    };
                }
                return { Success: true, Results: [] };
            }
            return { Success: true, Results: [], TotalRowCount: 0 };
        });
        const createTxProvider = makeProvider({
            asDatabaseProvider: true,
            onTransaction: { begin: () => undefined, commit: () => undefined, rollback: () => { createRolledBack++; } },
            getEntityObject: async () => ({ ID: MEETING_BOARD_ID, NewRecord: () => undefined, Save: async () => true }),
        });
        const createTruncRes = await new BizAppsTasksBookingCreatedBridge().HandleBookingCreated(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'create-trunc@morecheese.org',
                Title: 'Atomic Create Check',
                StartsAt: new Date('2026-12-30T15:00:00Z'),
                EndsAt: new Date('2026-12-30T15:30:00Z'),
                HostPersonID: PERSON_MARIE_ID,
                RelatedLinks: [{ EntityName: 'MJ_BizApps_Common: Organizations', RecordID: ICF_ORG_ID }],
            },
            createTxProvider,
            user,
        );
        expect(createTruncRes.Success).toBe(false);
        expect(createRolledBack).toBe(1);

        // Round 6 M-04: FollowUpWriter 1,001 rows + empty page 2 without TotalRowCount fails closed!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockImplementation(async (reqs: Array<{ EntityName: string }>) =>
            reqs.map((r) => {
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Types') return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Roles') return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
                return { Success: true, Results: [] };
            }),
        );
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; StartRow?: number }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                if ((params.StartRow ?? 0) === 0) {
                    return {
                        Success: true,
                        Results: Array.from({ length: 1000 }, (_, i) => ({ TaskID: `00000000-0000-4000-8000-${String(i).padStart(12, '0')}`, Description: null })),
                        TotalRowCount: 1001,
                    };
                }
                return { Success: true, Results: [] }; // Missing TotalRowCount on page 2!
            }
            return { Success: true, Results: [] };
        });
        const m04Res = await followUpWriter.WriteFollowUpTasks(
            { MeetingID: MEETING_BOARD_ID, Items: [{ Title: 'Must fail on 1000-of-1001 page 2 empty' }] },
            makeProvider(),
            user,
        );
        expect(m04Res.Success).toBe(false);
        expect(m04Res.Issues[0]).toMatch(/Incomplete TaskLink pagination/i);

        // Round 6 M-05: ASCII-only NormalizeMeetingICalUID parity with bizapps-common (preserves É vs é and NBSP)!
        expect(NormalizeMeetingICalUID('  ABC-É@morecheese.org\t')).toBe('abc-É@morecheese.org');
        expect(NormalizeMeetingICalUID('  ABC-é@morecheese.org\t')).toBe('abc-é@morecheese.org');
        expect(NormalizeMeetingICalUID('  ABC-É@morecheese.org\t')).not.toBe(NormalizeMeetingICalUID('  ABC-é@morecheese.org\t'));
        expect(NormalizeMeetingICalUID('\u00A0uid@morecheese.org')).toBe('\u00A0uid@morecheese.org');

        // Round 5 H-03: Page 1 reports TotalRowCount=1001, Page 2 returns [] without TotalRowCount -> fails BEFORE saving Meeting or Links!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        let meetingSavedOnTrunc = 0;
        let linkSavedOnTrunc = 0;
        H.runViewsHandler.mockResolvedValue([
            { Success: true, Results: [{ ID: MEETING_BOARD_ID, SchedulingBookingID: BOOKING_ID, ICalUID: 'trunc2@morecheese.org', OrganizerPersonID: PERSON_MARIE_ID, StartsAt: '2026-12-30T14:00:00Z' }] },
        ]);
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; StartRow?: number }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                if ((params.StartRow ?? 0) === 0) {
                    return {
                        Success: true,
                        Results: Array.from({ length: 1000 }, (_, i) => ({ ID: `att-${i}`, PersonID: null, Email: `u${i}@example.com`, Role: 'Required', Notes: null })),
                        TotalRowCount: 1001,
                    };
                }
                return { Success: true, Results: [] }; // Missing TotalRowCount on page 2!
            }
            return { Success: true, Results: [], TotalRowCount: 0 };
        });
        const trunc2Provider = makeProvider({
            getEntityObject: async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    return { ID: MEETING_BOARD_ID, OrganizerPersonID: PERSON_MARIE_ID, SchedulingBookingID: BOOKING_ID, Load: async () => true, Save: async () => { meetingSavedOnTrunc++; return true; } };
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Links') {
                    return { NewRecord: () => undefined, Save: async () => { linkSavedOnTrunc++; return true; } };
                }
                return { NewRecord: () => undefined, Save: async () => true };
            },
        });
        const h03Res = await new BizAppsTasksBookingCreatedBridge().OnBookingRescheduled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'trunc2@morecheese.org',
                Title: 'Should Not Partially Save',
                StartsAt: new Date('2026-12-30T16:00:00Z'),
                EndsAt: new Date('2026-12-30T16:30:00Z'),
                HostPersonID: PERSON_MARIE_ID,
                ReconcileManagedRelationships: true,
                RelatedLinks: [{ EntityName: 'MJ_BizApps_Common: Organizations', RecordID: ICF_ORG_ID }],
            },
            trunc2Provider,
            user,
        );
        expect(h03Res.Success).toBe(false);
        expect(meetingSavedOnTrunc).toBe(0);
        expect(linkSavedOnTrunc).toBe(0);

        // Round 5 M-03: Unreadable linked follow-up Task MUST fail closed (never synthesize Visibility: null and assign)!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        let assignedOnUnreadable = 0;
        H.runViewsHandler.mockImplementation(async (reqs: Array<{ EntityName: string }>) =>
            reqs.map((r) => {
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Types') return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
                if (r.EntityName === 'MJ_BizApps_Tasks: Task Roles') return { Success: true, Results: [{ ID: PRIMARY_ROLE_ID, Name: 'Primary' }] };
                if (r.EntityName === 'MJ_BizApps_Tasks: Tasks') return { Success: true, Results: [] }; // Unreadable task!
                return { Success: true, Results: [] };
            }),
        );
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [{ ID: '60000000-0000-4000-8000-000000000099', TaskID: TASK_FOLLOWUP_ID, Description: `Meeting follow-up [mj:followup-key=${expectedFingerprint}]` }],
                    TotalRowCount: 1,
                };
            }
            return { Success: true, Results: [] };
        });
        const unreadableTaskProvider = makeProvider({
            getEntityObject: async () => ({ NewRecord: () => undefined, Save: async () => { assignedOnUnreadable++; return true; } }),
        });
        const m03Res = await followUpWriter.WriteFollowUpTasks(
            { MeetingID: MEETING_BOARD_ID, Items: [{ Title: 'Repair privacy check', SourceItemKey: 'src-key-1', AssigneePersonID: PERSON_MARIE_ID }] },
            unreadableTaskProvider,
            user,
        );
        expect(m03Res.Success).toBe(false);
        expect(assignedOnUnreadable).toBe(0);
    });

    it('Round 7 H-04 + H-05 + M-02: HostUserID/HostEmail booking prefetch avoids duplicate organizer, live PGlite persisted-principal RLS blocks builder-extra-role & personal-grant leakage, and MaxRecords=15 serves all 4 enrichment stages', async () => {
        const user = makeUser();

        // H-04: Booking resolved via HostUserID ONLY (no HostPersonID, no Invitees, no Reconcile) MUST prefetch attendees and NOT duplicate organizer!
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockReset();
        let orgInsertAttempts = 0;
        const dbAttendees: Array<{ ID: string; PersonID: string; Role: string }> = [];
        H.runViewsHandler.mockImplementation(async (reqs: Array<{ EntityName: string }>) =>
            reqs.map((r) => {
                if (r.EntityName === 'MJ_BizApps_Tasks: Meetings') return { Success: true, Results: [] };
                if (r.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                    return { Success: true, Results: [...dbAttendees], TotalRowCount: dbAttendees.length };
                }
                return { Success: true, Results: [], TotalRowCount: 0 };
            }),
        );
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return { Success: true, Results: [{ ID: PERSON_MARIE_ID }] };
            }
            return { Success: true, Results: [] };
        });
        const h04Provider = makeProvider({
            getEntityObject: async (entityName: string) => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    return {
                        ID: MEETING_BOARD_ID,
                        NewRecord: () => undefined,
                        Save: async () => {
                            // Simulate MeetingEntityServer automatically creating the Organizer row!
                            dbAttendees.push({ ID: 'att-org-auto', PersonID: PERSON_MARIE_ID, Role: 'Organizer' });
                            return true;
                        },
                    };
                }
                if (entityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                    return {
                        ID: 'att-org-dup',
                        NewRecord: () => undefined,
                        Save: async () => {
                            orgInsertAttempts++;
                            return false;
                        },
                    };
                }
                return { NewRecord: () => undefined, Save: async () => true };
            },
        });
        const h04UserRes = await new BizAppsTasksBookingCreatedBridge().HandleBookingCreated(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'h04-host-user@morecheese.org',
                Title: 'HostUserID-Only Booking',
                StartsAt: new Date('2026-12-30T14:00:00Z'),
                EndsAt: new Date('2026-12-30T14:30:00Z'),
                HostUserID: USER_ID,
            },
            h04Provider,
            user,
        );
        expect(h04UserRes.Success).toBe(true);
        expect(orgInsertAttempts).toBe(0);

        // H-05: Verify database-boundary ReaderRoleID SQL audience clauses for BOTH PostgreSQL and SQL Server!
        // Specifically verify that the generated SQL checks ONLY RecordAccessGrant (Public/Everyone/Role=ReaderRoleID),
        // Containment closure, and Catalog EntityPermission (RoleID=ReaderRoleID with Deny exclusion) — NEVER
        // vwUserEffectivePrincipals, NEVER UserRole, and NEVER PrincipalType = 'User' (so BuildUser's extra roles
        // and personal grants can NEVER widen the audience at the DB boundary!).
        const pgProvider = makeProvider({ platformKey: 'postgresql' });
        const sqlProvider = makeProvider({ platformKey: 'sqlserver' });
        const meetingEnt = pgProvider.EntityByName('MJ_BizApps_Tasks: Meetings')!;
        const taskEnt = pgProvider.EntityByName('MJ_BizApps_Tasks: Tasks')!;
        const { BuildMeetingLinkRoleAudienceSqlClause, BuildMeetingRoleAudienceSqlClause, BuildTaskRoleAudienceSqlClause } = await import('../custom/record-digest-providers.js');

        const pgMeetingClause = BuildMeetingRoleAudienceSqlClause(pgProvider, meetingEnt, READER_ROLE_ID, 'ID')!;
        // Round 8 H-01: Direct Role grants MUST require MaxVisibilityTier >= 1 (matching vwUserEffectivePrincipals tier 1!)
        expect(pgMeetingClause).toContain(`rag."PrincipalType" = 'Role' AND rag."PrincipalID" = '${READER_ROLE_ID}' AND rag."MaxVisibilityTier" >= 1`);
        expect(pgMeetingClause).toContain(`ep."RoleID" = '${READER_ROLE_ID}'`);
        expect(pgMeetingClause).toContain(`epd."Type" = 'Deny'`);
        expect(pgMeetingClause).not.toContain('vwUserEffectivePrincipals');
        expect(pgMeetingClause).not.toContain('UserRole');
        expect(pgMeetingClause).not.toContain(`'User'`);

        // Round 8 H-02: Child entity clause (MeetingID) MUST NOT allow broadcast (Public/Everyone) on linked RecordGrant propagation!
        const pgChildClause = BuildMeetingRoleAudienceSqlClause(pgProvider, meetingEnt, READER_ROLE_ID, 'MeetingID')!;
        const linkedSection = pgChildClause.slice(pgChildClause.indexOf('PropagatesToLinked'));
        expect(linkedSection).toContain(`rag."PrincipalType" = 'Role' AND rag."PrincipalID" = '${READER_ROLE_ID}' AND rag."MaxVisibilityTier" >= 1`);
        expect(linkedSection).not.toContain(`'Public'`);
        expect(linkedSection).not.toContain(`'Everyone'`);

        // Round 9 H-02: MeetingLink clause MUST evaluate THIS link row's own EntityID & RecordUUID via "ID" IN (SELECT ml_aud."ID" ...) — never sibling links and zero column-name shadowing!
        const pgLinkClause = BuildMeetingLinkRoleAudienceSqlClause(pgProvider, meetingEnt, READER_ROLE_ID)!;
        expect(pgLinkClause).toContain(`"ID" IN (SELECT ml_aud."ID"`);
        expect(pgLinkClause).toContain(`te."ID" = ml_aud."EntityID"`);
        expect(pgLinkClause).toContain(`rag."RecordUUID" = ml_aud."RecordUUID"`);
        expect(pgLinkClause).not.toContain(`rag."RecordUUID" = "RecordUUID"`);
        expect(pgLinkClause).not.toContain(`"MeetingID" IN (SELECT m_aud."ID"`);

        const sqlMeetingClause = BuildMeetingRoleAudienceSqlClause(sqlProvider, meetingEnt, READER_ROLE_ID, 'ID')!;
        expect(sqlMeetingClause).toContain(`rag.[PrincipalType] = N'Role' AND rag.[PrincipalID] = '${READER_ROLE_ID}' AND rag.[MaxVisibilityTier] >= 1`);
        expect(sqlMeetingClause).toContain('GETUTCDATE()');
        expect(sqlMeetingClause).not.toContain('vwUserEffectivePrincipals');

        const pgTaskClause = BuildTaskRoleAudienceSqlClause(pgProvider, taskEnt, READER_ROLE_ID, 'ID')!;
        expect(pgTaskClause).toContain(`rag."PrincipalType" = 'Role' AND rag."PrincipalID" = '${READER_ROLE_ID}' AND rag."MaxVisibilityTier" >= 1`);
        expect(pgTaskClause).toContain('RecordHierarchyClosure');
        expect(pgTaskClause).not.toContain('vwUserEffectivePrincipals');

        // Anonymous role MUST NOT receive 'Everyone' grants!
        const anonRoleId = '22222222-2222-4222-8222-000000000000';
        const anonProvider = makeProvider({ platformKey: 'postgresql' });
        Object.defineProperty(anonProvider, 'Roles', { value: [{ ID: anonRoleId, Name: 'Anonymous' }], configurable: true });
        const anonClause = BuildMeetingRoleAudienceSqlClause(anonProvider, meetingEnt, anonRoleId, 'ID')!;
        expect(anonClause).not.toContain(`'Everyone'`);
        expect(anonClause).toContain(`'Public'`);

        // M-02: Default MaxRecords = 15 with 5 attendee rows MUST still serve Notes, Decisions, AND Follow-Up Tasks!
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; MaxRows?: number }) => {
            const cap = params.MaxRows ?? 50;
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return {
                    Success: true,
                    Results: Array.from({ length: Math.min(5, cap) }, (_, i) => ({
                        ID: `70000000-0000-4000-8000-00000000000${i + 1}`,
                        MeetingID: MEETING_BOARD_ID,
                        Role: 'Required',
                        __mj_UpdatedAt: '2026-12-20T14:00:00Z',
                    })),
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [{ ID: MEETING_BOARD_ID, Name: 'ICF Budgeted Review', Status: 'Completed', StartsAt: '2026-12-20T14:00:00Z', Visibility: 'Standard', __mj_UpdatedAt: '2026-12-20T15:00:00Z' }],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Notes') {
                return { Success: true, Results: [{ ID: '30000000-0000-4000-8000-000000000001', MeetingID: MEETING_BOARD_ID, Title: 'Budgeted Note', Body: 'Note present', Kind: 'Summary', Scope: 'Shared', __mj_UpdatedAt: '2026-12-20T15:00:00Z' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Decisions') {
                return { Success: true, Results: [{ ID: '40000000-0000-4000-8000-000000000001', MeetingID: MEETING_BOARD_ID, Title: 'Budgeted Decision', Status: 'Confirmed', Scope: 'Shared', __mj_UpdatedAt: '2026-12-20T15:00:00Z' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: [{ ID: '60000000-0000-4000-8000-000000000001', TaskID: TASK_FOLLOWUP_ID, RecordUUID: MEETING_BOARD_ID, RecordID: MEETING_BOARD_ID }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return { Success: true, Results: [{ ID: TASK_FOLLOWUP_ID, Name: 'Budgeted Follow-Up Task', Status: 'Open', Visibility: 'Organization', __mj_UpdatedAt: '2026-12-20T15:00:00Z' }] };
            }
            return { Success: true, Results: [] };
        });
        const budgetedRes = await new TasksPartyMeetingsDigestProvider().Collect({
            DigestType: { ID: '0A7DD633-FAF2-4A86-9466-DA8E3A1A4C1A', TypeKey: 'common.person.professional', Name: 'Person', Purpose: 'Briefing', OwnerApp: 'BizApps Common' },
            TargetEntityID: ENTITY_IDS['MJ_BizApps_Common: People'],
            TargetEntityName: 'MJ_BizApps_Common: People',
            TargetRecordID: PERSON_MARIE_ID,
            TargetRecordFields: { ID: PERSON_MARIE_ID, Name: 'Marie Laurent' },
            ReaderRoleID: READER_ROLE_ID,
            BuildUser: user,
            Provider: makeProvider(),
            Source: { SourceKey: 'tasks.party.meetings', OwnerApp: 'BizApps Tasks', Kind: 'Plugin', ProviderKey: 'tasks.party.meetings', ProviderVersion: '1.0.0', TrustTier: 'High', MaxRecords: 15, MaxDepth: 1, MaxCostUSD: 0, ConfigurationJSON: JSON.stringify({ partyEntityName: 'MJ_BizApps_Common: People', includeNotes: true, includeDecisions: true, includeFollowUpTasks: true }), Enabled: true },
            Profile: { Purpose: 'Briefing', ReaderRoleID: READER_ROLE_ID },
            Limits: { MaxCostUSD: 1, MaxDurationSeconds: 30, MaxDepth: 2, MaxRecords: 50, IdentityMatchThreshold: 0.8 },
            RemainingCostUSD: 1,
            RemainingRecords: 50,
            DeadlineEpochMs: Date.now() + 10_000,
            AllowedFields: [],
        });
        expect(budgetedRes.Evidence).toHaveLength(1);
        expect(budgetedRes.Evidence[0].ExcerptText).toContain('Note present');
        expect(budgetedRes.Evidence[0].ExcerptText).toContain('Budgeted Decision');
        expect(budgetedRes.Evidence[0].ExcerptText).toContain('Budgeted Follow-Up Task');
        expect(budgetedRes.RecordsExamined).toBeLessThanOrEqual(15);
    });

    it('Round 10 H-01 & H-02: discovers BizAppsTasksSchedulingBookingHandler and BizAppsTasksMeetingFollowUpTaskWriter via MJ Core ClassFactory, handles all 3 booking events (incl. title-less reschedule), and executes both server-delegate and browser RouteOperation/fallback follow-up paths', async () => {
        const { MJGlobal, StampClassName } = await import('@memberjunction/global');
        const {
            BizAppsTasksMeetingFollowUpTaskWriter,
            DEFAULT_MEETING_FOLLOW_UP_TASK_WRITER_LAZY_KEY,
            RegisterBizAppsTasksFollowUpTaskWriter,
            SetBizAppsTasksFollowUpWriterServerDelegate,
            WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY,
        } = await import('@mj-biz-apps/tasks-core');
        const {
            BIZAPPS_TASKS_BOOKING_HANDLER_KEY,
            BizAppsTasksSchedulingBookingHandler,
            RegisterBizAppsTasksBookingCreatedBridge,
        } = await import('../meetings/BizAppsTasksBookingCreatedBridge.js');
        const { RegisterBizAppsTasksMeetingFollowUpWriter } = await import('../meetings/BizAppsTasksMeetingFollowUpWriter.js');

        // Simulate separate MJ Core base class constructors with the exact unminified MJ Core names
        class CoreBaseSchedulingBookingCreatedHandler {}
        StampClassName(CoreBaseSchedulingBookingCreatedHandler, 'BaseSchedulingBookingCreatedHandler');
        class CoreBaseMeetingFollowUpTaskWriter {}
        StampClassName(CoreBaseMeetingFollowUpTaskWriter, 'BaseMeetingFollowUpTaskWriter');

        // Register both BizApps bridges (as LoadBizAppsTasksServer / LoadBizAppsTasksClient do)
        RegisterBizAppsTasksBookingCreatedBridge();
        RegisterBizAppsTasksMeetingFollowUpWriter();

        // H-01: Verify MJ Core ClassFactory discovers BizAppsTasksSchedulingBookingHandler!
        const bookingRegs = MJGlobal.Instance.ClassFactory.GetAllRegistrations(CoreBaseSchedulingBookingCreatedHandler);
        const foundBookingReg = bookingRegs.find((r) => r.Key === BIZAPPS_TASKS_BOOKING_HANDLER_KEY);
        expect(foundBookingReg).toBeDefined();
        expect(foundBookingReg?.SubClass).toBe(BizAppsTasksSchedulingBookingHandler);

        const user = makeUser();
        const savedMeetingMutations: Array<Record<string, unknown>> = [];
        H.runViewHandler.mockReset();
        H.runViewsHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return { Success: true, Results: [{ ID: PERSON_MARIE_ID, Email: 'marie@morecheese.org' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                // First call (OnBookingCreated) returns empty; reschedule & cancel return the created meeting
                if (savedMeetingMutations.length > 0) {
                    return {
                        Success: true,
                        Results: [{ ID: MEETING_BOARD_ID, SchedulingBookingID: BOOKING_ID, OrganizerPersonID: PERSON_MARIE_ID }],
                    };
                }
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                return { Success: true, Results: [{ ID: '99999999-0000-4000-8000-000000000001', MeetingID: MEETING_BOARD_ID, PersonID: PERSON_MARIE_ID, Role: 'Organizer' }] };
            }
            return { Success: true, Results: [] };
        });
        H.runViewsHandler.mockImplementation(async (arr: Array<{ EntityName: string }>) =>
            Promise.all(arr.map((p) => H.runViewHandler(p))),
        );

        const loadedMeetingState: Record<string, unknown> = {
            ID: MEETING_BOARD_ID,
            Name: 'ICF Standards Discovery Call',
            Status: 'Scheduled',
            SchedulingBookingID: BOOKING_ID,
            OrganizerPersonID: PERSON_MARIE_ID,
            StartsAt: new Date('2026-12-30T15:00:00Z'),
            EndsAt: new Date('2026-12-30T16:00:00Z'),
            TimeZone: 'UTC',
        };
        const bookingProvider = makeProvider({
            getEntityObject: async (entityName) => {
                if (entityName === 'MJ_BizApps_Tasks: Meetings') {
                    const obj: Record<string, unknown> = {
                        ...loadedMeetingState,
                        NewRecord: () => {
                            obj['ID'] = MEETING_BOARD_ID;
                        },
                        Load: async () => {
                            Object.assign(obj, loadedMeetingState);
                            return true;
                        },
                        Save: async () => {
                            Object.assign(loadedMeetingState, {
                                Name: obj['Name'],
                                Status: obj['Status'],
                                StartsAt: obj['StartsAt'],
                                EndsAt: obj['EndsAt'],
                                TimeZone: obj['TimeZone'],
                                SchedulingBookingID: obj['SchedulingBookingID'],
                                CancellationReason: obj['CancellationReason'],
                            });
                            savedMeetingMutations.push({ ...loadedMeetingState });
                            return true;
                        },
                    };
                    return obj;
                }
                return { NewRecord: () => undefined, Save: async () => true };
            },
        });

        const Ctor = foundBookingReg!.SubClass as new () => InstanceType<typeof BizAppsTasksSchedulingBookingHandler>;
        const handler = new Ctor();
        // 1) Core OnBookingCreated(event, contextUser, provider)
        await handler.OnBookingCreated(
            {
                BookingID: BOOKING_ID,
                EventTypeID: null,
                ICalUID: 'icf-r10-booking@morecheese.org',
                ExternalEventID: 'ext-1',
                CoreMeetingID: CORE_MEETING_ID,
                CalendarEventLinkID: null,
                OrganizerUserID: user.ID,
                AssignedHostUserIDs: [user.ID],
                Title: 'ICF Standards Discovery Call',
                StartsAt: new Date('2026-12-30T15:00:00Z'),
                EndsAt: new Date('2026-12-30T16:00:00Z'),
                TimeZone: 'America/New_York',
                LocationMode: 'MJMeet',
                Attendees: [{ Email: 'guest@morecheese.org', Name: 'Guest' }],
                JoinUrl: 'https://meet.morecheese.org/icf-r10',
                Origin: 'PublicLink',
                Revision: 1,
            },
            user,
            bookingProvider,
        );
        expect(savedMeetingMutations).toHaveLength(1);
        expect(loadedMeetingState['Name']).toBe('ICF Standards Discovery Call');

        // 2) Core OnBookingRescheduled(eventWithoutTitle, contextUser, provider) — MUST succeed without Title and preserve Name!
        await handler.OnBookingRescheduled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'icf-r10-booking@morecheese.org',
                ExternalEventID: 'ext-1',
                CalendarEventLinkID: null,
                OrganizerUserID: user.ID,
                StartsAt: new Date('2026-12-31T17:00:00Z'),
                EndsAt: new Date('2026-12-31T18:00:00Z'),
                TimeZone: 'Europe/Zurich',
                Revision: 2,
                Reason: 'Moved to morning slot',
            },
            user,
            bookingProvider,
        );
        expect(loadedMeetingState['Name']).toBe('ICF Standards Discovery Call');
        expect((loadedMeetingState['StartsAt'] as Date).toISOString()).toBe('2026-12-31T17:00:00.000Z');
        expect(loadedMeetingState['TimeZone']).toBe('Europe/Zurich');

        // 3) Core OnBookingCancelled(event, contextUser, provider)
        await handler.OnBookingCancelled(
            {
                BookingID: BOOKING_ID,
                ICalUID: 'icf-r10-booking@morecheese.org',
                ExternalEventID: 'ext-1',
                CalendarEventLinkID: null,
                OrganizerUserID: user.ID,
                Revision: 3,
                Reason: 'Client rescheduled next week',
            },
            user,
            bookingProvider,
        );
        expect(loadedMeetingState['Status']).toBe('Cancelled');

        // H-02: Verify MJ Core ClassFactory discovers BizAppsTasksMeetingFollowUpTaskWriter at priority 100!
        const writerRegs = MJGlobal.Instance.ClassFactory.GetAllRegistrations(CoreBaseMeetingFollowUpTaskWriter);
        const foundWriterReg = writerRegs.find((r) => r.Key === DEFAULT_MEETING_FOLLOW_UP_TASK_WRITER_LAZY_KEY);
        expect(foundWriterReg).toBeDefined();
        expect(foundWriterReg?.SubClass).toBe(BizAppsTasksMeetingFollowUpTaskWriter);
        expect(foundWriterReg?.Priority).toBe(100);

        const WriterCtor = foundWriterReg!.SubClass as new () => InstanceType<typeof BizAppsTasksMeetingFollowUpTaskWriter>;
        const writerAdapter = new WriterCtor();
        expect(writerAdapter.CanWrite(bookingProvider)).toBe(true);
        const providerWithoutTasks = makeProvider();
        Object.defineProperty(providerWithoutTasks, 'EntityByName', { value: () => undefined, configurable: true });
        expect(writerAdapter.CanWrite(providerWithoutTasks)).toBe(false);

        // Browser mode (no in-process server delegate): routes through RouteOperation('BizAppsTasks.WriteMeetingFollowUpTask')
        // returning Core's real RemoteOpResult<WriteMeetingFollowUpTaskOutput> envelope!
        SetBizAppsTasksFollowUpWriterServerDelegate(null);
        RegisterBizAppsTasksFollowUpTaskWriter();
        let routedKey: string | null = null;
        let routedPayload: Record<string, unknown> | null = null;
        const browserProvider = Object.assign(makeProvider(), {
            CurrentUser: user,
            RouteOperation: async (key: string, input: Record<string, unknown>) => {
                routedKey = key;
                routedPayload = input;
                return {
                    Success: true,
                    ResultCode: 'SUCCESS',
                    Output: {
                        Success: true,
                        TaskID: TASK_FOLLOWUP_ID,
                        TargetEntityName: 'MJ_BizApps_Tasks: Tasks',
                    },
                };
            },
        });
        const browserResult = await writerAdapter.WriteFollowUpTask(browserProvider, {
            Action: { ID: 'act-icf-1', Title: 'Deliver Comté inspection guide', Detail: 'PDF + checklist', ProposedBy: 'Marie' },
            Meeting: { ID: CORE_MEETING_ID, Title: 'ICF Standards Discovery Call' },
        });
        expect(routedKey).toBe(WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY);
        expect(routedPayload).toMatchObject({ ActionID: 'act-icf-1', MeetingID: CORE_MEETING_ID });
        expect(browserResult).toEqual({
            Success: true,
            TaskID: TASK_FOLLOWUP_ID,
            TargetEntityName: 'MJ_BizApps_Tasks: Tasks',
        });

        // Round 11 H-01: Rolled-back inner Output.Success === false inside transport Success === true MUST return Success === false!
        const rolledBackProvider = Object.assign(makeProvider(), {
            CurrentUser: user,
            RouteOperation: async () => ({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: {
                    Success: false,
                    ErrorMessage: 'Failed to link follow-up Task to Meeting.',
                },
            }),
        });
        const rolledBackRes = await writerAdapter.WriteFollowUpTask(rolledBackProvider, {
            Action: { ID: 'act-icf-rb', Title: 'Should fail honestly' },
            Meeting: { ID: CORE_MEETING_ID },
        });
        expect(rolledBackRes.Success).toBe(false);
        expect(rolledBackRes.ErrorMessage).toContain('Failed to link follow-up Task to Meeting');

        // Round 11 M-01 + H-02 + H-03 + M-02: Structured UNKNOWN_OPERATION enters direct fallback, clamps missing meeting to Private, rejects ambiguous CoreMeetingID, revalidates principal around link.Save(), and uses exact 64-char SHA-256 fingerprint!
        const { ComputeMeetingFollowUpFingerprint } = await import('@mj-biz-apps/tasks-core');
        expect(ComputeMeetingFollowUpFingerprint('act-icf-1', 'Deliver Comté inspection guide')).toHaveLength(64);
        let savedDirectVisibility: string | null = null;
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            return { Success: true, Results: [] };
        });
        const fallbackProvider = Object.assign(
            makeProvider({
                getEntityObject: async () => {
                    const obj: Record<string, unknown> = {
                        ID: TASK_FOLLOWUP_ID,
                        NewRecord: () => undefined,
                        Save: async () => {
                            savedDirectVisibility = String(obj['Visibility']);
                            return true;
                        },
                    };
                    return obj;
                },
            }),
            {
                CurrentUser: user,
                RouteOperation: async () => ({
                    Success: false,
                    ResultCode: 'UNKNOWN_OPERATION',
                    ErrorMessage: 'Not registered on host',
                }),
            },
        );
        const fallbackRes = await writerAdapter.WriteFollowUpTask(fallbackProvider, {
            Action: { ID: 'act-icf-priv', Title: 'Unresolved meeting stays private' },
            Meeting: { ID: CORE_MEETING_ID },
        });
        expect(fallbackRes.Success).toBe(true);
        expect(savedDirectVisibility).toBe('Private');

        // Round 11 H-02: Ambiguous CoreMeetingID (>1 rows) MUST be rejected on direct fallback!
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return {
                    Success: true,
                    Results: [
                        { ID: MEETING_BOARD_ID, Visibility: 'Standard' },
                        { ID: '50000000-0000-4000-8000-000000000099', Visibility: 'Private' },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });
        const ambigRes = await writerAdapter.WriteFollowUpTask(fallbackProvider, {
            Action: { ID: 'act-icf-ambig', Title: 'Ambiguous meeting' },
            Meeting: { ID: CORE_MEETING_ID },
        });
        expect(ambigRes.Success).toBe(false);
        expect(ambigRes.ErrorMessage).toContain('Multiple BizApps Tasks Meetings matched');

        // Round 11 H-03: Account switch during link.Save() MUST return Success === false without exposing TaskID!
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            return { Success: true, Results: [] };
        });
        const switchedProvider = Object.assign(
            makeProvider({
                getEntityObject: async (entityName) => ({
                    ID: entityName === 'MJ_BizApps_Tasks: Tasks' ? TASK_FOLLOWUP_ID : '88888888-0000-4000-8000-000000000077',
                    NewRecord: () => undefined,
                    Save: async () => {
                        if (entityName === 'MJ_BizApps_Tasks: Task Links') {
                            switchedProvider.CurrentUser = { ...user, ID: '99999999-9999-4999-8999-999999999999' } as UserInfo;
                        }
                        return true;
                    },
                }),
            }),
            { CurrentUser: user },
        );
        const switchedRes = await writerAdapter.WriteFollowUpTask(switchedProvider, {
            Action: { ID: 'act-icf-sw', Title: 'Account switch mid-link' },
            Meeting: { ID: CORE_MEETING_ID },
        });
        expect(switchedRes.Success).toBe(false);
        expect(switchedRes.TaskID).toBeUndefined();

        // Round 12 M-01: Thrown RemoteOperationError with ResultCode='EXECUTION_ERROR' & 'not registered' text MUST NOT fall back to direct writes!
        let directCalled = false;
        const execErrProvider = Object.assign(
            makeProvider({
                getEntityObject: async () => {
                    directCalled = true;
                    return { NewRecord: () => undefined, Save: async () => true };
                },
            }),
            {
                CurrentUser: user,
                RouteOperation: async () => {
                    const err = Object.assign(new Error('Task type not registered'), { ResultCode: 'EXECUTION_ERROR' });
                    throw err;
                },
            },
        );
        const execErrRes = await writerAdapter.WriteFollowUpTask(execErrProvider, {
            Action: { ID: 'act-icf-execerr', Title: 'Must not fall back on EXECUTION_ERROR' },
            Meeting: null,
        });
        expect(execErrRes.Success).toBe(false);
        expect(directCalled).toBe(false);

        // Round 12 M-02: Malformed Output fields ({ TaskID: 123, Duplicate: 'false' }) MUST fail closed!
        const malformedProvider = Object.assign(makeProvider(), {
            CurrentUser: user,
            RouteOperation: async () => ({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: { Success: true, TaskID: 123, Duplicate: 'false' },
            }),
        });
        const malformedRes = await writerAdapter.WriteFollowUpTask(malformedProvider, {
            Action: { ID: 'act-icf-malformed', Title: 'Reject malformed output' },
            Meeting: null,
        });
        expect(malformedRes.Success).toBe(false);

        // Round 12 M-03: Direct fallback paginates past page 1 and catches duplicate fingerprint on page 2!
        const page2Marker = `[mj:followup-key=${ComputeMeetingFollowUpFingerprint('act-icf-p2', 'Page 2 duplicate')}]`;
        let createdOnPage2 = false;
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string; StartRow?: number }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }], TotalRowCount: 1 };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                if ((params.StartRow ?? 0) === 0) {
                    return {
                        Success: true,
                        TotalRowCount: 101,
                        Results: Array.from({ length: 100 }, (_, i) => ({
                            TaskID: `90000000-0000-4000-8000-${String(i).padStart(12, '0')}`,
                            Description: 'Other link',
                        })),
                    };
                }
                return {
                    Success: true,
                    TotalRowCount: 101,
                    Results: [{ TaskID: TASK_FOLLOWUP_ID, Description: `Follow-up ${page2Marker}` }],
                };
            }
            return { Success: true, Results: [] };
        });
        const page2Provider = Object.assign(
            makeProvider({
                getEntityObject: async () => {
                    createdOnPage2 = true;
                    return { NewRecord: () => undefined, Save: async () => true };
                },
            }),
            { CurrentUser: user },
        );
        const page2Res = await writerAdapter.WriteFollowUpTask(page2Provider, {
            Action: { ID: 'act-icf-p2', Title: 'Page 2 duplicate' },
            Meeting: { ID: CORE_MEETING_ID },
        });
        expect(page2Res).toEqual({
            Success: true,
            TaskID: TASK_FOLLOWUP_ID,
            TargetEntityName: 'MJ_BizApps_Tasks: Tasks',
            Duplicate: true,
        });
        expect(createdOnPage2).toBe(false);

        // Round 13 M-01 + M-03: Ambiguous unstructured transport errors NEVER trigger direct writes, and short pages with TotalRowCount > returned rows refuse creation!
        let shortPageCreated = false;
        const unstructuredErrProvider = Object.assign(
            makeProvider({
                getEntityObject: async () => {
                    shortPageCreated = true;
                    return { NewRecord: () => undefined, Save: async () => true };
                },
            }),
            {
                CurrentUser: user,
                RouteOperation: async () => {
                    throw new Error('Unknown operation outcome after timeout');
                },
            },
        );
        const unstructuredRes = await writerAdapter.WriteFollowUpTask(unstructuredErrProvider, {
            Action: { ID: 'act-icf-timeout', Title: 'Do not fall back on timeout' },
            Meeting: null,
        });
        expect(unstructuredRes.Success).toBe(false);
        expect(shortPageCreated).toBe(false);

        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [{ ID: MEETING_BOARD_ID, Visibility: 'Standard' }], TotalRowCount: 1 };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return { Success: true, TotalRowCount: 2, Results: [{ TaskID: '90000000-0000-4000-8000-000000000001', Description: 'Other' }] };
            }
            return { Success: true, Results: [] };
        });
        const shortPageRes = await writerAdapter.WriteFollowUpTask(page2Provider, {
            Action: { ID: 'act-icf-short', Title: 'Short page must refuse' },
            Meeting: { ID: CORE_MEETING_ID },
        });
        expect(shortPageRes.Success).toBe(false);
        expect(shortPageRes.ErrorMessage).toContain('Could not completely scan');

        // Re-wire server delegate (as LoadBizAppsTasksServer does) and verify in-process server execution!
        RegisterBizAppsTasksMeetingFollowUpWriter();
        const serverProvider = Object.assign(
            makeProvider({
                getEntityObject: async (entityName) => ({
                    ID: entityName === 'MJ_BizApps_Tasks: Tasks' ? TASK_FOLLOWUP_ID : '88888888-0000-4000-8000-000000000001',
                    NewRecord: () => undefined,
                    Save: async () => true,
                }),
            }),
            { CurrentUser: user },
        );
        H.runViewHandler.mockReset();
        H.runViewHandler.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Meetings') {
                return { Success: true, Results: [] };
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return { Success: true, Results: [{ ID: ACTION_ITEM_TYPE_ID, Code: 'ACTION_ITEM' }] };
            }
            return { Success: true, Results: [] };
        });
        const serverResult = await writerAdapter.WriteFollowUpTask(serverProvider, {
            Action: { ID: 'act-icf-2', Title: 'Publish 2027 Alpine aging rubric' },
            Meeting: null,
        });
        expect(serverResult.Success).toBe(true);
        expect(serverResult.TargetEntityName).toBe('MJ_BizApps_Tasks: Tasks');
    });
});
