import { describe, it, expect, beforeEach, vi } from 'vitest';
import { UserInfo, type IMetadataProvider } from '@memberjunction/core';
import { callerAdministersMeetings } from '@mj-biz-apps/tasks-core';

const { runViewMock, getEntityObjectMock, FakeEntityBase } = vi.hoisted(() => {
    class FakeEntityBaseClass {
        public ID = '99999999-9999-4999-8999-999999999901';
        public MeetingID = '22222222-2222-4222-8222-222222222201';
        public MeetingNoteID: string | null = null;
        public AgendaItemID: string | null = null;
        public TranscriptSegmentID: string | null = null;
        public OwnerPersonID: string | null = null;
        public AuthorPersonID: string | null = null;
        public PublishedByUserID: string | null = null;
        public TranscriptID = '66666666-6666-4666-8666-666666666601';
        public LinkedByUserID: string | null = null;
        public Scope: 'Private' | 'Shared' = 'Private';
        public OwnerUserID: string | null = null;
        public IsSaved = false;
        public Fields: Array<{ CodeName: string; Dirty: boolean; OldValue: string | null; Value: string | null }> = [];
        public ContextCurrentUser: UserInfo | undefined = undefined;
        public ProviderToUse: IMetadataProvider | undefined = undefined;
        public RunViewProviderToUse = undefined;

        public async ValidateAsync() {
            return { Success: true, Errors: [] };
        }
        public async Save(): Promise<boolean> {
            this.IsSaved = true;
            return true;
        }
        public async Delete(): Promise<boolean> {
            return true;
        }
    }
    return {
        runViewMock: vi.fn(),
        getEntityObjectMock: vi.fn(),
        FakeEntityBase: FakeEntityBaseClass,
    };
});

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return { ...actual, RegisterClass: () => () => {} };
});

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class {
            public static FromMetadataProvider = () => ({ RunView: runViewMock });
            public RunView = runViewMock;
        },
    };
});

vi.mock('@mj-biz-apps/tasks-entities', () => ({
    mjBizAppsTasksMeetingDecisionEntity: FakeEntityBase,
    mjBizAppsTasksMeetingTranscriptEntity: FakeEntityBase,
    mjBizAppsTasksMeetingNoteEntity: FakeEntityBase,
}));

vi.mock('../after-commit.js', () => ({
    capturePostCommitToken: () => 'tok',
    runAfterCommit: vi.fn(),
}));
vi.mock('../cos-wake-helpers.js', () => ({
    wakeMeetingParticipantsForTranscript: vi.fn(),
}));

import { MeetingDecisionEntityServer } from '../MeetingDecisionEntityServer.js';
import { MeetingTranscriptEntityServer } from '../MeetingTranscriptEntityServer.js';
import { MeetingNoteEntityServer } from '../MeetingNoteEntityServer.js';

const USER_ORGANIZER = new UserInfo(null, { ID: 'aaaa1111-1111-4111-8111-111111111111', Name: 'Organizer', Type: 'User', UserRoles: [] });
const USER_ATTENDEE = new UserInfo(null, { ID: 'bbbb2222-2222-4222-8222-222222222222', Name: 'Attendee', Type: 'User', UserRoles: [] });
const USER_OUTSIDER = new UserInfo(null, { ID: 'cccc3333-3333-4333-8333-333333333333', Name: 'Outsider', Type: 'User', UserRoles: [] });
const USER_OWNER_SYSTEM = new UserInfo(null, { ID: '99999999-9999-4999-8999-999999999999', Name: 'System', Type: 'Owner', UserRoles: [] });

const PERSON_ORGANIZER = '11111111-1111-4111-8111-111111111111';
const PERSON_ATTENDEE = '11111111-1111-4111-8111-111111111112';
const PERSON_OUTSIDER = '11111111-1111-4111-8111-111111111113';
const MEETING_ID = '22222222-2222-4222-8222-222222222201';

function buildProvider(opts: {
    meetingReadable?: boolean;
    callerPersonId?: string | null;
    isAttendee?: boolean;
    transcriptReadable?: boolean;
}): IMetadataProvider {
    getEntityObjectMock.mockResolvedValue({
        ID: MEETING_ID,
        OrganizerPersonID: PERSON_ORGANIZER,
        Status: 'Completed',
        Load: vi.fn().mockResolvedValue(opts.meetingReadable !== false),
    });
    runViewMock.mockImplementation(async (params: { EntityName: string }) => {
        if (params.EntityName === 'MJ_BizApps_Common: People') {
            return { Success: true, Results: opts.callerPersonId ? [{ ID: opts.callerPersonId }] : [] };
        }
        if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
            return { Success: true, Results: opts.isAttendee ? [{ ID: 'att-1' }] : [] };
        }
        if (params.EntityName === 'MJ: Transcripts') {
            return { Success: true, Results: opts.transcriptReadable ? [{ ID: 'tr-1' }] : [] };
        }
        return { Success: true, Results: [] };
    });
    return {
        Entities: [],
        Roles: [],
        GetEntityObject: getEntityObjectMock,
        RunView: runViewMock,
    } as Partial<IMetadataProvider> as IMetadataProvider;
}

describe('Wave 6 Hardening (ADV-1, ADV-2, ADV-5)', () => {
    beforeEach(() => {
        vi.clearAllMocks();
    });

    it('ADV-1: callerAdministersMeetings grants system/Owner principal access even with Developer/Integration grants removed, while denying plain UI users', () => {
        const providerWithNoNonUiGrants = {
            Entities: [
                {
                    Name: 'MJ_BizApps_Tasks: Meetings',
                    Permissions: [{ RoleID: 'role-ui', CanRead: true, CanUpdate: true }],
                },
            ],
            Roles: [{ ID: 'role-ui', Name: 'UI' }],
        } as Partial<IMetadataProvider> as IMetadataProvider;

        expect(callerAdministersMeetings(providerWithNoNonUiGrants, USER_OWNER_SYSTEM)).toBe(true);
        expect(callerAdministersMeetings(providerWithNoNonUiGrants, USER_OUTSIDER)).toBe(false);
    });

    it('ADV-2: MeetingDecisionEntityServer refuses non-attendee create, non-organizer Shared create, and non-owner Private delete', async () => {
        // Non-attendee create refused
        const dec1 = new MeetingDecisionEntityServer();
        dec1.ContextCurrentUser = USER_OUTSIDER;
        dec1.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_OUTSIDER, isAttendee: false }) as never;
        dec1.Scope = 'Private';
        const r1 = await dec1.ValidateAsync();
        expect(r1.Success).toBe(false);

        // Non-organizer attendee creating Shared decision refused
        const dec2 = new MeetingDecisionEntityServer();
        dec2.ContextCurrentUser = USER_ATTENDEE;
        dec2.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true }) as never;
        dec2.Scope = 'Shared';
        const r2 = await dec2.ValidateAsync();
        expect(r2.Success).toBe(false);

        // Attendee creating own Private decision succeeds
        const dec3 = new MeetingDecisionEntityServer();
        dec3.ContextCurrentUser = USER_ATTENDEE;
        dec3.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true }) as never;
        dec3.Scope = 'Private';
        const r3 = await dec3.ValidateAsync();
        expect(r3.Success).toBe(true);
        expect(dec3.OwnerUserID).toBe(USER_ATTENDEE.ID);

        // Non-owner delete of Private decision refused
        const dec4 = new MeetingDecisionEntityServer();
        dec4.IsSaved = true;
        dec4.Scope = 'Private';
        dec4.OwnerUserID = USER_ORGANIZER.ID;
        dec4.ContextCurrentUser = USER_ATTENDEE;
        dec4.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true }) as never;
        await expect(dec4.Delete()).rejects.toThrow(/Only the owner/);
    });

    it('ADV-2: MeetingTranscriptEntityServer refuses non-attendee create, unreadable TranscriptID, and non-linker delete', async () => {
        // Non-attendee create refused
        const tr1 = new MeetingTranscriptEntityServer();
        tr1.ContextCurrentUser = USER_OUTSIDER;
        tr1.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_OUTSIDER, isAttendee: false, transcriptReadable: true }) as never;
        expect((await tr1.ValidateAsync()).Success).toBe(false);

        // Attendee linking unreadable transcript refused
        const tr2 = new MeetingTranscriptEntityServer();
        tr2.ContextCurrentUser = USER_ATTENDEE;
        tr2.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true, transcriptReadable: false }) as never;
        expect((await tr2.ValidateAsync()).Success).toBe(false);

        // Attendee linking readable transcript succeeds
        const tr3 = new MeetingTranscriptEntityServer();
        tr3.ContextCurrentUser = USER_ATTENDEE;
        tr3.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true, transcriptReadable: true }) as never;
        expect((await tr3.ValidateAsync()).Success).toBe(true);

        // Non-linker, non-organizer delete refused
        const tr4 = new MeetingTranscriptEntityServer();
        tr4.IsSaved = true;
        tr4.LinkedByUserID = USER_ORGANIZER.ID;
        tr4.ContextCurrentUser = USER_ATTENDEE;
        tr4.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true }) as never;
        await expect(tr4.Delete()).rejects.toThrow(/Only the user who linked/);
    });

    it('ADV-5: MeetingNoteEntityServer refuses non-organizer Private->Shared flip and checks persisted Scope on Delete', async () => {
        const note = new MeetingNoteEntityServer();
        note.IsSaved = true;
        note.Scope = 'Shared'; // attempting to flip Private -> Shared directly
        note.OwnerUserID = USER_ATTENDEE.ID;
        note.Fields = [
            { CodeName: 'Scope', Dirty: true, OldValue: 'Private', Value: 'Shared' },
            { CodeName: 'OwnerUserID', Dirty: false, OldValue: USER_ATTENDEE.ID, Value: USER_ATTENDEE.ID },
        ] as never;
        note.ContextCurrentUser = USER_ATTENDEE;
        note.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true }) as never;

        const res = await note.ValidateAsync();
        expect(res.Success).toBe(false);
        expect(res.Errors.some((e) => e.Source === 'Scope')).toBe(true);

        // Even if caller mutates in-memory Scope to 'Shared', Delete checks persisted 'Private' Scope & OwnerUserID
        const noteDel = new MeetingNoteEntityServer();
        noteDel.IsSaved = true;
        noteDel.Scope = 'Shared';
        noteDel.OwnerUserID = USER_ORGANIZER.ID;
        noteDel.Fields = [
            { CodeName: 'Scope', Dirty: true, OldValue: 'Private', Value: 'Shared' },
            { CodeName: 'OwnerUserID', Dirty: false, OldValue: USER_ORGANIZER.ID, Value: USER_ORGANIZER.ID },
        ] as never;
        noteDel.ContextCurrentUser = USER_ATTENDEE;
        noteDel.ProviderToUse = buildProvider({ meetingReadable: true, callerPersonId: PERSON_ATTENDEE, isAttendee: true }) as never;
        await expect(noteDel.Delete()).rejects.toThrow(/Only the owner/);
    });
});
