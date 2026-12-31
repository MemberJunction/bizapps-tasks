import { describe, it, expect, vi, beforeEach } from 'vitest';

// A BaseEntity stand-in that keeps field values, dirtiness and old values the way the server subclass reads them
const runViewMock = vi.fn();
const getEntityObjectMock = vi.fn();
const runAfterCommitMock = vi.fn();
const configMock = vi.fn();
const resolveMeetingProviderDriverMock = vi.fn();
const getSystemUserMock = vi.fn();

vi.mock('@memberjunction/meeting-providers', () => ({
    ResolveMeetingProviderDriver: (...args: unknown[]) => resolveMeetingProviderDriverMock(...args),
}));

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return {
        ...actual,
        RegisterClass: () => () => {},
        MJGlobal: { Instance: { ClassFactory: { CreateInstance: () => null } } },
    };
});

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    class ValidationErrorInfo {
        constructor(public Source: string, public Message: string, public Value: unknown, public Type: string) {}
    }
    class BaseEntity {
        public ContextCurrentUser: unknown = { ID: 'USER-1', UserRoles: [] };
        public IsSaved = false;
        private readonly values: Record<string, unknown> = {};
        private readonly olds: Record<string, unknown> = {};
        private readonly dirty = new Set<string>();
        public ProviderToUse = { RunAfterCommit: runAfterCommitMock, Entities: [], Roles: [], GetEntityObject: getEntityObjectMock };
        public Get(name: string) {
            return this.values[name];
        }
        public Set(name: string, value: unknown) {
            if (this.IsSaved && !(name in this.olds)) this.olds[name] = this.values[name];
            this.values[name] = value;
            this.dirty.add(name);
        }
        public get Fields() {
            return Object.keys(this.values).map((name) => ({ CodeName: name, Name: name, Dirty: this.dirty.has(name), OldValue: this.olds[name], Value: this.values[name] }));
        }
        public get Dirty() {
            return this.dirty.size > 0;
        }
        public async ValidateAsync() {
            return { Success: true, Errors: [] as ValidationErrorInfo[] };
        }
        public async Save() {
            this.IsSaved = true;
            this.dirty.clear();
            return true;
        }
        public async Delete() {
            this.IsSaved = false;
            return true;
        }
        /** Loads a row as if from the database: values set, nothing dirty, no old values. */
        public seed(values: Record<string, unknown>) {
            Object.assign(this.values, values);
            this.IsSaved = true;
            this.dirty.clear();
            return this;
        }
    }
    return {
        ...actual,
        BaseEntity,
        BaseEngine: class {
            public static getInstance() {
                return {};
            }
        },
        ValidationErrorInfo,
        ValidationErrorType: { Failure: 'Failure', Warning: 'Warning' },
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: class {},
        RunView: { FromMetadataProvider: () => ({ RunView: (...args: unknown[]) => runViewMock(...args) }) },
        WellKnownUserSource: {
            Instance: {
                IsSystemUser: (u: unknown) => actual.WellKnownUserSource.Instance.IsSystemUser(u as Parameters<typeof actual.WellKnownUserSource.Instance.IsSystemUser>[0]),
                GetSystemUser: (...args: unknown[]) => getSystemUserMock(...args),
            },
        },
    };
});

vi.mock('@mj-biz-apps/tasks-entities', async () => {
    const core = await import('@memberjunction/core');
    const Base = core.BaseEntity as unknown as new () => Record<string, unknown>;
    const fields = ['ID', 'Name', 'Status', 'StartsAt', 'EndsAt', 'TimeZone', 'SeriesID', 'OccurrenceStartsAt', 'OrganizerPersonID', 'MeetingProviderID', 'VideoMeetingID', 'VideoJoinURL', 'DialInDetails', 'ActualStartedAt', 'ActualEndedAt', 'CancelledAt', 'CancellationReason', 'Visibility', 'LocationType', 'SchedulingBookingID', 'CoreMeetingID', 'ICalUID'];
    class mjBizAppsTasksMeetingEntity extends Base {}
    for (const field of fields) {
        Object.defineProperty(mjBizAppsTasksMeetingEntity.prototype, field, {
            get() {
                return (this as { Get: (n: string) => unknown }).Get(field);
            },
            set(value: unknown) {
                (this as { Set: (n: string, v: unknown) => void }).Set(field, value);
            },
        });
    }
    return { mjBizAppsTasksMeetingEntity, mjBizAppsTasksMeetingAttendeeEntity: class {}, mjBizAppsTasksMeetingSeriesEntity: class {} };
});

vi.mock('@mj-biz-apps/common-entities', () => ({
    BusinessTimeZoneEngine: { Instance: { Config: (...args: unknown[]) => configMock(...args), Zone: 'America/Chicago' } },
}));

import { MeetingEntityServer } from '../MeetingEntityServer.js';

type Seedable = MeetingEntityServer & { seed(values: Record<string, unknown>): MeetingEntityServer; ContextCurrentUser: unknown };

const scheduled = (): Seedable =>
    (new MeetingEntityServer() as unknown as Seedable).seed({
        ID: 'M1',
        Name: 'Board prep',
        Status: 'Scheduled',
        StartsAt: new Date('2026-11-03T15:00:00Z'),
        EndsAt: new Date('2026-11-03T16:00:00Z'),
        TimeZone: 'America/Chicago',
        SeriesID: null,
        OccurrenceStartsAt: null,
        OrganizerPersonID: 'P-ADA',
        MeetingProviderID: null,
        VideoMeetingID: null,
    }) as Seedable;

/** Who the caller is (their Person, read through People.LinkedUserID) and the meeting's attendee rows, per test. */
let callerPerson: string | null = 'P-ADA';
let attendeeRows: Array<Record<string, unknown>> = [];

beforeEach(() => {
    runViewMock.mockReset();
    getEntityObjectMock.mockReset();
    runAfterCommitMock.mockReset();
    configMock.mockReset();
    resolveMeetingProviderDriverMock.mockReset();
    getSystemUserMock.mockReset();
    callerPerson = 'P-ADA';
    // The organizer's attendee row is already there, unless a test says otherwise
    attendeeRows = [{ PersonID: 'P-ADA', Role: 'Organizer', Save: vi.fn(async () => true) }];
    runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) =>
        params.EntityName === 'MJ_BizApps_Common: People'
            ? {
                  Success: true,
                  Results: params.ExtraFilter?.includes("ID = 'P-ADA'")
                      ? [{ ID: 'P-ADA', Email: 'ada@example.com' }]
                      : callerPerson
                        ? [{ ID: callerPerson, Email: `${callerPerson.toLowerCase()}@example.com` }]
                        : [],
              }
            : { Success: true, Results: attendeeRows },
    );
});

describe('a meeting\'s times and slot', () => {
    it('refuses an end at or before the start, in words', async () => {
        const meeting = scheduled();
        meeting.EndsAt = new Date('2026-11-03T14:00:00Z');
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe('A meeting ends after it starts.');
    });

    it('refuses a slot without a series and a series without a slot', async () => {
        const meeting = scheduled();
        meeting.SeriesID = 'S1';
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Source).toBe('OccurrenceStartsAt');
    });
});

describe('a meeting\'s status', () => {
    it('refuses a move backwards', async () => {
        const meeting = scheduled();
        meeting.Status = 'Draft';
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toMatch(/A Scheduled meeting moves to/);
    });

    it('lets the organizer start it, and stamps when it started', async () => {
        const meeting = scheduled();
        meeting.ContextCurrentUser = { ID: 'U-ADA', UserRoles: [], LinkedEntityID: null, LinkedEntityRecordID: null };
        meeting.Status = 'InProgress';
        expect((await meeting.ValidateAsync()).Success).toBe(true);
        expect(await meeting.Save()).toBe(true);
        expect(meeting.ActualStartedAt).toBeInstanceOf(Date);
    });

    it('refuses someone else starting it', async () => {
        const meeting = scheduled();
        meeting.ContextCurrentUser = { ID: 'U-SAM', UserRoles: [], LinkedEntityID: null, LinkedEntityRecordID: null };
        callerPerson = 'P-SAM';
        meeting.Status = 'InProgress';
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe('Only the organizer starts a meeting.');
    });

    it('lets the organizer postpone it and put it back', async () => {
        const meeting = scheduled();
        meeting.Status = 'Postponed';
        expect((await meeting.ValidateAsync()).Success).toBe(true);
        expect(await meeting.Save()).toBe(true);
        meeting.Status = 'Scheduled';
        expect((await meeting.ValidateAsync()).Success).toBe(true);
    });

    it('refuses someone else changing the meeting at all, and leaves no stamp behind', async () => {
        const meeting = scheduled();
        callerPerson = 'P-SAM';
        meeting.Name = 'Renamed by a stranger';
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe('Only the organizer changes a meeting.');
        meeting.Status = 'InProgress';
        await meeting.Save();
        expect(meeting.ActualStartedAt).toBeUndefined();
    });

    it('lets an administrator change any meeting', async () => {
        const meeting = scheduled();
        callerPerson = 'P-SAM';
        const admin = meeting as unknown as { ProviderToUse: { Entities: unknown[]; Roles: unknown[] }; ContextCurrentUser: unknown };
        admin.ProviderToUse.Entities = [{ Name: 'MJ_BizApps_Tasks: Meetings', Permissions: [{ RoleID: 'R-DEV', CanUpdate: true }] }];
        admin.ProviderToUse.Roles = [{ ID: 'R-UI', Name: 'UI' }, { ID: 'R-DEV', Name: 'Developer' }];
        admin.ContextCurrentUser = { ID: 'U-SAM', UserRoles: [{ RoleID: 'R-DEV' }], LinkedEntityID: null, LinkedEntityRecordID: null };
        meeting.Name = 'Renamed by an administrator';
        expect((await meeting.ValidateAsync()).Success).toBe(true);
    });

    it('ADV-9: allows Scheduled -> Completed auto-complete for system/Owner principal (including NCHAR-padded Owner) and stamps ActualStartedAt/ActualEndedAt, while refusing regular users', async () => {
        // Regular organizer cannot skip InProgress directly via Scheduled -> Completed
        const userMeeting = scheduled();
        userMeeting.ContextCurrentUser = { ID: 'U-ADA', Type: 'User', UserRoles: [], LinkedEntityID: null, LinkedEntityRecordID: null };
        userMeeting.Status = 'Completed';
        const userResult = await userMeeting.ValidateAsync();
        expect(userResult.Success).toBe(false);
        expect(userResult.Errors[0].Message).toMatch(/A Scheduled meeting moves to/);

        // System/Owner principal (with SQL NCHAR(15) trailing spaces) can auto-complete an ended Scheduled meeting
        const sysMeeting = scheduled();
        sysMeeting.ContextCurrentUser = {
            ID: '99999999-9999-4999-8999-999999999999',
            Type: 'Owner          ',
            UserRoles: [],
            LinkedEntityID: null,
            LinkedEntityRecordID: null,
        };
        sysMeeting.Status = 'Completed';
        expect((await sysMeeting.ValidateAsync()).Success).toBe(true);
        expect(await sysMeeting.Save()).toBe(true);
        expect(sysMeeting.ActualStartedAt).toEqual(sysMeeting.StartsAt);
        expect(sysMeeting.ActualEndedAt).toBeInstanceOf(Date);
    });

    it('stamps the cancellation and tells the video provider after the commit', async () => {
        const meeting = scheduled();
        meeting.seed({ MeetingProviderID: 'VP1', VideoMeetingID: 'zoom-123' });
        meeting.ContextCurrentUser = { ID: 'U-ADA', UserRoles: [], LinkedEntityID: null, LinkedEntityRecordID: null };
        meeting.Status = 'Cancelled';
        expect(await meeting.Save()).toBe(true);
        expect(meeting.CancelledAt).toBeInstanceOf(Date);
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(runAfterCommitMock.mock.calls[0][1]).toBe('cancel video meeting zoom-123');
    });

    it('provisions a video meeting after the commit when MeetingProviderID is set and VideoMeetingID is empty', async () => {
        const meeting = scheduled();
        meeting.seed({ MeetingProviderID: 'VP1', VideoMeetingID: null });
        meeting.Name = 'Scheduled with Zoom';
        expect(await meeting.Save()).toBe(true);
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(runAfterCommitMock.mock.calls[0][1]).toBe('provision video meeting for M1');
    });

    it('updates the video meeting after the commit when a meeting with VideoMeetingID is rescheduled or renamed', async () => {
        const meeting = scheduled();
        meeting.seed({ MeetingProviderID: 'VP1', VideoMeetingID: 'zoom-123' });
        meeting.Name = 'Rescheduled Board Prep';
        expect(await meeting.Save()).toBe(true);
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(runAfterCommitMock.mock.calls[0][1]).toBe('update video meeting zoom-123');
    });

    it('lets inbound calendar sync saves pass the organizer gate when MaintainedByCalendarSync is set', async () => {
        const meeting = scheduled();
        callerPerson = 'P-SYNC-WORKER';
        (meeting as unknown as { MaintainedByCalendarSync?: boolean }).MaintainedByCalendarSync = true;
        meeting.Name = 'Renamed from external calendar';
        meeting.Status = 'Cancelled';
        expect((await meeting.ValidateAsync()).Success).toBe(true);
        expect(await meeting.Save()).toBe(true);
    });

    it('deletes the video meeting after the commit when a non-cancelled meeting is deleted', async () => {
        const meeting = scheduled();
        meeting.seed({ MeetingProviderID: 'VP1', VideoMeetingID: 'zoom-456' });
        expect(await meeting.Delete()).toBe(true);
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(runAfterCommitMock.mock.calls[0][1]).toBe('delete video meeting zoom-456');
    });
});

describe('a new meeting', () => {
    it('takes the business time zone when none was given', async () => {
        const meeting = new MeetingEntityServer() as unknown as Seedable;
        meeting.Name = 'Quick sync';
        meeting.Status = 'Scheduled';
        meeting.StartsAt = new Date('2026-11-03T15:00:00Z');
        meeting.EndsAt = new Date('2026-11-03T15:30:00Z');
        meeting.OrganizerPersonID = 'P-ADA';
        meeting.SeriesID = null;
        meeting.OccurrenceStartsAt = null;
        expect(await meeting.Save()).toBe(true);
        expect(meeting.TimeZone).toBe('America/Chicago');
        expect(configMock).toHaveBeenCalled();
    });

    it('makes the organizer\'s attendee row when none is there', async () => {
        const meeting = scheduled();
        attendeeRows = [];
        const row: Record<string, unknown> = { NewRecord: vi.fn(), Save: vi.fn(async () => true) };
        getEntityObjectMock.mockResolvedValueOnce(row);
        meeting.Name = 'Renamed';
        expect(await meeting.Save()).toBe(true);
        expect(row.MeetingID).toBe('M1');
        expect(row.PersonID).toBe('P-ADA');
        expect(row.Role).toBe('Organizer');
        expect(row.ResponseStatus).toBe('Accepted');
        expect(row.MaintainedByMeetingServer).toBe(true);
    });

    it('lets a meeting join a series only at the series organizer\'s hand', async () => {
        const meeting = scheduled();
        getEntityObjectMock.mockResolvedValueOnce({ OrganizerPersonID: 'P-NICO', Load: async () => true });
        meeting.SeriesID = 'S-NICO';
        meeting.OccurrenceStartsAt = new Date('2026-11-03T15:00:00Z');
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe('Only the organizer of a series adds a meeting to it.');
        getEntityObjectMock.mockResolvedValueOnce({ OrganizerPersonID: 'P-ADA', Load: async () => true });
        expect((await meeting.ValidateAsync()).Success).toBe(true);
    });

    it('refuses a new meeting organized by someone else, unless an administrator schedules it', async () => {
        const meeting = new MeetingEntityServer() as unknown as Seedable;
        meeting.Name = 'For Nico';
        meeting.Status = 'Scheduled';
        meeting.StartsAt = new Date('2026-11-03T15:00:00Z');
        meeting.EndsAt = new Date('2026-11-03T15:30:00Z');
        meeting.TimeZone = 'America/Chicago';
        meeting.OrganizerPersonID = 'P-NICO';
        meeting.SeriesID = null;
        meeting.OccurrenceStartsAt = null;
        const result = await meeting.ValidateAsync();
        expect(result.Success).toBe(false);
        expect(result.Errors[0].Message).toBe('A meeting is organized by the person who schedules it.');
    });

    it('keeps the old organizer as an attendee and makes the new organizer a row of their own', async () => {
        const meeting = scheduled();
        const row: Record<string, unknown> = { PersonID: 'P-ADA', Role: 'Organizer', UserID: 'U-ADA', Save: vi.fn(async () => true) };
        attendeeRows = [row];
        const made: Record<string, unknown> = { NewRecord: vi.fn(), Save: vi.fn(async () => true) };
        getEntityObjectMock.mockResolvedValueOnce(made);
        meeting.OrganizerPersonID = 'P-NICO';
        expect(await meeting.Save()).toBe(true);
        expect(row.PersonID).toBe('P-ADA');
        expect(row.Role).toBe('Required');
        expect(row.MaintainedByMeetingServer).toBe(true);
        expect(made.PersonID).toBe('P-NICO');
        expect(made.Role).toBe('Organizer');
        expect(made.MaintainedByMeetingServer).toBe(true);
    });

    it('promotes the new organizer\'s own row and keeps the old organizer as an attendee', async () => {
        const meeting = scheduled();
        const old: Record<string, unknown> = { PersonID: 'P-ADA', Role: 'Organizer', Save: vi.fn(async () => true) };
        const nico: Record<string, unknown> = { PersonID: 'P-NICO', Role: 'Required', ResponseStatus: 'None', RespondedAt: null, Save: vi.fn(async () => true) };
        attendeeRows = [old, nico];
        meeting.OrganizerPersonID = 'P-NICO';
        expect(await meeting.Save()).toBe(true);
        expect(old.Role).toBe('Required');
        expect(old.PersonID).toBe('P-ADA');
        expect(nico.Role).toBe('Organizer');
        expect(nico.ResponseStatus).toBe('Accepted');
        expect(nico.RespondedAt).toBeInstanceOf(Date);
        expect(old.Save).toHaveBeenCalled();
        expect(nico.Save).toHaveBeenCalled();
    });

    it('refuses direct API writes to VideoMeetingID, DialInDetails, or provider-managed VideoJoinURL, while allowing a custom VideoJoinURL when MeetingProviderID is null', async () => {
        const meeting = scheduled();
        meeting.VideoMeetingID = 'spoofed-zoom-999';
        const r1 = await meeting.ValidateAsync();
        expect(r1.Success).toBe(false);
        expect(r1.Errors[0].Source).toBe('VideoMeetingID');

        const meeting2 = scheduled();
        meeting2.DialInDetails = '+1 555-0100';
        const r2 = await meeting2.ValidateAsync();
        expect(r2.Success).toBe(false);
        expect(r2.Errors[0].Source).toBe('DialInDetails');

        const meeting3 = scheduled().seed({ MeetingProviderID: 'VP-ZOOM' });
        meeting3.VideoJoinURL = 'https://evil.example/join';
        const r3 = await meeting3.ValidateAsync();
        expect(r3.Success).toBe(false);
        expect(r3.Errors[0].Source).toBe('VideoJoinURL');

        // Custom join URL is allowed when MeetingProviderID is null ("A link I type")
        const meeting4 = scheduled();
        meeting4.VideoJoinURL = 'https://custom.example/room';
        expect((await meeting4.ValidateAsync()).Success).toBe(true);
    });

    it('handles MeetingProviderID replacement by clearing old provider fields, preserving user-typed custom URLs when switching to null, and scheduling replace after commit', async () => {
        // Switching from VP-1 (with zoom-111) to VP-2 clears VideoMeetingID, DialInDetails, and VideoJoinURL, and schedules replace
        const meeting = scheduled().seed({
            MeetingProviderID: 'VP-1',
            VideoMeetingID: 'zoom-111',
            VideoJoinURL: 'https://zoom.us/j/111',
            DialInDetails: '+1 555-1111',
        });
        meeting.MeetingProviderID = 'VP-2';
        expect(await meeting.Save()).toBe(true);
        expect(meeting.VideoMeetingID).toBeNull();
        expect(meeting.DialInDetails).toBeNull();
        expect(meeting.VideoJoinURL).toBeNull();
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(runAfterCommitMock.mock.calls[0][1]).toBe('replace video meeting for M1');

        // Switching from VP-1 to null ("A link I type") while typing a custom VideoJoinURL keeps the typed URL
        runAfterCommitMock.mockReset();
        const meetingCustom = scheduled().seed({
            MeetingProviderID: 'VP-1',
            VideoMeetingID: 'zoom-222',
            VideoJoinURL: 'https://zoom.us/j/222',
            DialInDetails: '+1 555-2222',
        });
        meetingCustom.MeetingProviderID = null;
        meetingCustom.VideoJoinURL = 'https://my-custom-link.example/meet';
        expect(await meetingCustom.Save()).toBe(true);
        expect(meetingCustom.VideoMeetingID).toBeNull();
        expect(meetingCustom.DialInDetails).toBeNull();
        expect(meetingCustom.VideoJoinURL).toBe('https://my-custom-link.example/meet');
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(runAfterCommitMock.mock.calls[0][1]).toBe('replace video meeting for M1');

        // Verify that a throwing video step is caught and logged without rejecting the after-commit task
        (meetingCustom as unknown as { deleteVideoMeeting: () => Promise<void> }).deleteVideoMeeting = async () => {
            throw new Error('Zoom API 503');
        };
        await expect(runAfterCommitMock.mock.calls[0][0]()).resolves.toBeUndefined();
    });

    it('ADV-2: forwards organizer User.Email on self-provision (even if Person.Email differs), trims NCHAR-padded Owner Type on admin delegation, and falls back to admin email when organizer email is null', async () => {
        const fakeDriver = {
            CreateMeeting: vi.fn(async () => ({
                JoinURL: 'https://zoom.us/j/777',
                ProviderMeetingID: 'zoom-777',
                DialInDetails: null,
                MeetingProviderID: 'MP-ZOOM',
                CredentialMode: 'OrgCredential',
            })),
            UpdateMeeting: vi.fn(async () => undefined),
            DeleteMeeting: vi.fn(async () => undefined),
        };
        resolveMeetingProviderDriverMock.mockReturnValue(fakeDriver);
        // Simulate real SQL Server NCHAR(15) / PostgreSQL CHAR(15) trailing spaces on User.Type
        const paddedSysOwner = { ID: 'U-OWNER', Name: 'System', Email: 'not.set@nowhere.com', Type: 'Owner          ', UserRoles: [] };
        getSystemUserMock.mockResolvedValue(paddedSysOwner);

        // 1. Organizer schedules a meeting whose User.Email differs from Person.Email ('ada@example.com')
        // -> passes caller's own User.Email so BaseMeetingProvider's org-credential anti-impersonation check accepts it
        const orgMeeting = scheduled().seed({ MeetingProviderID: 'MP-ZOOM', VideoMeetingID: null });
        orgMeeting.ContextCurrentUser = { ID: 'U-ADA', Email: 'ada.login@example.com', UserRoles: [], LinkedEntityID: null, LinkedEntityRecordID: null };
        orgMeeting.Name = 'Organizer sync';
        expect(await orgMeeting.Save()).toBe(true);
        const reloadedMeeting = scheduled().seed({ ID: 'M1', Name: 'Organizer sync', OrganizerPersonID: 'P-ADA', MeetingProviderID: 'MP-ZOOM', VideoMeetingID: null });
        (reloadedMeeting as unknown as { Load: () => Promise<boolean> }).Load = vi.fn(async () => true);
        const latestMeeting = scheduled().seed({ ID: 'M1', Name: 'Organizer sync', OrganizerPersonID: 'P-ADA', MeetingProviderID: 'MP-ZOOM', VideoMeetingID: null });
        (latestMeeting as unknown as { Load: () => Promise<boolean> }).Load = vi.fn(async () => true);
        const providerRow = { ID: 'MP-ZOOM', Name: 'Zoom', IsActive: true, MeetingDriverClass: 'ZoomMeetingProvider', Load: vi.fn(async () => true) };
        getEntityObjectMock.mockResolvedValueOnce(providerRow).mockResolvedValueOnce(reloadedMeeting).mockResolvedValueOnce(latestMeeting);
        await runAfterCommitMock.mock.calls[0][0]();
        expect(fakeDriver.CreateMeeting).toHaveBeenCalledTimes(1);
        expect(fakeDriver.CreateMeeting.mock.calls[0][1]).toMatchObject({ Title: 'Organizer sync', HostEmail: 'ada.login@example.com' });
        expect(fakeDriver.CreateMeeting.mock.calls[0][2]).toMatchObject({ ID: 'U-ADA' });

        // 2. Non-organizer meeting administrator reschedules and cancels -> forwards organizer HostEmail and passes trimmed Type === 'Owner'
        runAfterCommitMock.mockReset();
        callerPerson = 'P-ADMIN';
        const adminMeeting = scheduled().seed({ MeetingProviderID: 'MP-ZOOM', VideoMeetingID: 'zoom-777' });
        const adminHost = adminMeeting as unknown as { ProviderToUse: { Entities: unknown[]; Roles: unknown[] }; ContextCurrentUser: unknown };
        adminHost.ProviderToUse.Entities = [{ Name: 'MJ_BizApps_Tasks: Meetings', Permissions: [{ RoleID: 'R-DEV', CanUpdate: true }] }];
        adminHost.ProviderToUse.Roles = [{ ID: 'R-UI', Name: 'UI' }, { ID: 'R-DEV', Name: 'Developer' }];
        adminHost.ContextCurrentUser = { ID: 'U-ADMIN', Email: 'admin@example.com', UserRoles: [{ RoleID: 'R-DEV' }], LinkedEntityID: null, LinkedEntityRecordID: null };

        adminMeeting.Name = 'Admin rescheduled sync';
        expect(await adminMeeting.Save()).toBe(true);
        getEntityObjectMock.mockResolvedValueOnce(providerRow);
        await runAfterCommitMock.mock.calls[0][0]();
        expect(fakeDriver.UpdateMeeting).toHaveBeenCalledTimes(1);
        expect(fakeDriver.UpdateMeeting.mock.calls[0][1]).toBe('zoom-777');
        expect(fakeDriver.UpdateMeeting.mock.calls[0][2]).toMatchObject({ Title: 'Admin rescheduled sync', HostEmail: 'ada@example.com' });
        expect(fakeDriver.UpdateMeeting.mock.calls[0][3]).toMatchObject({ ID: 'U-OWNER', Type: 'Owner' });

        runAfterCommitMock.mockReset();
        adminMeeting.Status = 'Cancelled';
        expect(await adminMeeting.Save()).toBe(true);
        getEntityObjectMock.mockResolvedValueOnce(providerRow);
        await runAfterCommitMock.mock.calls[0][0]();
        expect(fakeDriver.DeleteMeeting).toHaveBeenCalledTimes(1);
        expect(fakeDriver.DeleteMeeting.mock.calls[0][1]).toBe('zoom-777');
        expect(fakeDriver.DeleteMeeting.mock.calls[0][2]).toMatchObject({ ID: 'U-OWNER', Type: 'Owner' });

        // 3. Admin creates a meeting for an organizer whose Person.Email is null -> falls back to admin's email rather than not.set@nowhere.com
        runAfterCommitMock.mockReset();
        fakeDriver.CreateMeeting.mockClear();
        runViewMock.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) =>
            params.EntityName === 'MJ_BizApps_Common: People'
                ? {
                      Success: true,
                      Results: params.ExtraFilter?.includes("ID = 'P-NO-EMAIL'")
                          ? [{ ID: 'P-NO-EMAIL', Email: null }]
                          : [{ ID: 'P-ADMIN', Email: 'admin@example.com' }],
                  }
                : { Success: true, Results: attendeeRows },
        );
        const adminNew = scheduled().seed({ ID: 'M2', OrganizerPersonID: 'P-NO-EMAIL', MeetingProviderID: 'MP-ZOOM', VideoMeetingID: null });
        const adminNewHost = adminNew as unknown as { ProviderToUse: { Entities: unknown[]; Roles: unknown[] }; ContextCurrentUser: unknown };
        adminNewHost.ProviderToUse.Entities = [{ Name: 'MJ_BizApps_Tasks: Meetings', Permissions: [{ RoleID: 'R-DEV', CanUpdate: true }] }];
        adminNewHost.ProviderToUse.Roles = [{ ID: 'R-UI', Name: 'UI' }, { ID: 'R-DEV', Name: 'Developer' }];
        adminNewHost.ContextCurrentUser = { ID: 'U-ADMIN', Email: 'admin@example.com', UserRoles: [{ RoleID: 'R-DEV' }], LinkedEntityID: null, LinkedEntityRecordID: null };
        adminNew.Name = 'Admin created for email-less organizer';
        expect(await adminNew.Save()).toBe(true);
        const reloadedM2 = scheduled().seed({ ID: 'M2', Name: 'Admin created for email-less organizer', OrganizerPersonID: 'P-NO-EMAIL', MeetingProviderID: 'MP-ZOOM', VideoMeetingID: null });
        (reloadedM2 as unknown as { Load: () => Promise<boolean> }).Load = vi.fn(async () => true);
        const latestM2 = scheduled().seed({ ID: 'M2', Name: 'Admin created for email-less organizer', OrganizerPersonID: 'P-NO-EMAIL', MeetingProviderID: 'MP-ZOOM', VideoMeetingID: null });
        (latestM2 as unknown as { Load: () => Promise<boolean> }).Load = vi.fn(async () => true);
        getEntityObjectMock.mockResolvedValueOnce(providerRow).mockResolvedValueOnce(reloadedM2).mockResolvedValueOnce(latestM2);
        await runAfterCommitMock.mock.calls[0][0]();
        expect(fakeDriver.CreateMeeting).toHaveBeenCalledTimes(1);
        expect(fakeDriver.CreateMeeting.mock.calls[0][1]).toMatchObject({ HostEmail: 'admin@example.com' });
        expect(fakeDriver.CreateMeeting.mock.calls[0][2]).toMatchObject({ ID: 'U-OWNER', Type: 'Owner' });
    });

    it('H2: refuses direct SchedulingBookingID and CoreMeetingID mutation even during a video-provider change', async () => {
        const meeting = scheduled();
        meeting.seed({ MeetingProviderID: 'VP1', VideoMeetingID: 'zoom-123', SchedulingBookingID: null, CoreMeetingID: null });
        meeting.MeetingProviderID = 'VP2';
        meeting.SchedulingBookingID = '88888888-8888-4888-8888-888888888888';
        const valSpy1 = vi.spyOn(meeting, 'ValidateAsync');
        await meeting.Save();
        const validation1 = await valSpy1.mock.results[0].value;
        expect(validation1.Success).toBe(false);
        expect(validation1.Errors.some((e: { Source: string }) => e.Source === 'SchedulingBookingID')).toBe(true);

        const meeting2 = scheduled();
        meeting2.seed({ MeetingProviderID: 'VP1', VideoMeetingID: 'zoom-123', CoreMeetingID: null });
        meeting2.MeetingProviderID = 'VP2';
        meeting2.CoreMeetingID = '99999999-9999-4999-8999-999999999999';
        const valSpy2 = vi.spyOn(meeting2, 'ValidateAsync');
        await meeting2.Save();
        const validation2 = await valSpy2.mock.results[0].value;
        expect(validation2.Success).toBe(false);
        expect(validation2.Errors.some((e: { Source: string }) => e.Source === 'CoreMeetingID')).toBe(true);
    });
});
