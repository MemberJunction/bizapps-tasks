import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { afterEach, beforeEach, describe, expect, it, vi, type MockInstance } from 'vitest';
import { Metadata, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import type {
    mjBizAppsTasksTaskCategoryEntity,
    mjBizAppsTasksTaskTypeEntity,
} from '@mj-biz-apps/tasks-entities';
import { TasksEngineBase } from '@mj-biz-apps/tasks-core';

const {
    logErrorMock,
    resolveCurrentPersonIdMock,
    meetingDataCurrentPersonIdMock,
    meetingDataLoadMeetingRowsMock,
    meetingDataLoadTypesMock,
    meetingDataTypesWithTemplateMock,
    meetingDataLoadSeriesMock,
    updateQueryParamsMock,
    setAgentContextMock,
    setAgentClientToolsMock,
} = vi.hoisted(() => ({
    logErrorMock: vi.fn(),
    resolveCurrentPersonIdMock: vi.fn(),
    meetingDataCurrentPersonIdMock: vi.fn(),
    meetingDataLoadMeetingRowsMock: vi.fn(),
    meetingDataLoadTypesMock: vi.fn(),
    meetingDataTypesWithTemplateMock: vi.fn(),
    meetingDataLoadSeriesMock: vi.fn(),
    updateQueryParamsMock: vi.fn(),
    setAgentContextMock: vi.fn(),
    setAgentClientToolsMock: vi.fn(),
}));

vi.mock('@memberjunction/core', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/core')>()),
    LogError: (...args: unknown[]) => logErrorMock(...args),
}));

vi.mock('@memberjunction/ng-artifacts', () => ({
    ArtifactsModule: class {},
}));

vi.mock('@memberjunction/ng-shared', () => ({
    BaseResourceComponent: class {
        protected navigationService = {
            SetAgentClientTools: setAgentClientToolsMock,
            SetAgentContext: setAgentContextMock,
        };
        protected ProviderToUse = {
            CurrentUser: { ID: 'aaaa1111-1111-4111-8111-111111111111', Email: 'alice@example.com' },
            Entities: [],
            Roles: [],
        };
        protected queryParams: Record<string, string> = {};
        ngOnInit(): void {}
        ngOnDestroy(): void {}
        NotifyLoadComplete(): void {}
        GetQueryParams(): Record<string, string> {
            return { ...this.queryParams };
        }
        UpdateQueryParams(params: Record<string, string | null>): void {
            updateQueryParamsMock(params);
        }
    },
    SharedService: {
        Instance: {
            OpenEntityRecord: vi.fn(),
        },
    },
}));

vi.mock('../current-person', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../current-person')>()),
    ResolveCurrentPersonID: (...args: unknown[]) => resolveCurrentPersonIdMock(...args),
}));

vi.mock('../meetings/meeting-data', () => ({
    MeetingData: class {
        static Message(e: unknown): string {
            return e instanceof Error ? e.message : String(e);
        }
        CurrentPersonId = meetingDataCurrentPersonIdMock;
        LoadMeetingRows = meetingDataLoadMeetingRowsMock;
        LoadTypes = meetingDataLoadTypesMock;
        TypesWithTemplate = meetingDataTypesWithTemplateMock;
        LoadSeries = meetingDataLoadSeriesMock;
    },
}));

import {
    ApplyAllWorkQueryParams,
    ApplyApprovalsQueryParams,
    ApplyMeetingSeriesQueryParams,
    ApplyMeetingsQueryParams,
    ApplyMyMeetingsQueryParams,
    ApplyMyTimeQueryParams,
    ApplyMyWorkQueryParams,
    ApplyTemplatesQueryParams,
    ApplyWorkReportsQueryParams,
    DefaultAllWorkPreferences,
    DefaultMeetingSeriesPreferences,
    DefaultMeetingsPreferences,
    DefaultMyMeetingsPreferences,
    DefaultMyTimePreferences,
    DefaultMyWorkPreferences,
    DefaultWorkReportsPreferences,
    ParseAllWorkPreferences,
    ParseMeetingSeriesPreferences,
    ParseMeetingsPreferences,
    ParseMyMeetingsPreferences,
    ParseMyTimePreferences,
    ParseMyWorkPreferences,
    ParseWorkReportsPreferences,
    SerializeAllWorkPreferences,
    SerializeMeetingSeriesPreferences,
    SerializeMeetingsPreferences,
    SerializeMyMeetingsPreferences,
    SerializeMyTimePreferences,
    SerializeMyWorkPreferences,
    SerializeWorkReportsPreferences,
    TASKS_USER_PREF_KEYS,
} from '../preferences/tasks-user-preferences';
import { TasksUserPreferencesService } from '../preferences/tasks-user-preferences.service';
import {
    APPROVAL_INBOX_PREFS_SETTING,
    DefaultApprovalInboxPreferences,
    DefaultApprovalsPagePreferences,
    ParseApprovalInboxPreferences,
    ParseApprovalsPagePreferences,
    SerializeApprovalInboxPreferences,
    SerializeApprovalsPagePreferences,
} from '../components/approval-inbox/approval-inbox-grouping';
import {
    DefaultTasksGanttPref,
    ParseTasksGanttPref,
    SerializeTasksGanttPref,
    TASKS_GANTT_PREF_SETTING,
} from '../components/task-gantt/gantt-zoom-pref';
import { MyTasksPageComponent } from '../pages/my-tasks.page';
import { TasksDashboardPageComponent } from '../pages/tasks-dashboard.page';
import { ApprovalsPageComponent } from '../pages/approvals.page';
import { ApprovalInboxComponent } from '../components/approval-inbox/approval-inbox.component';
import { TemplatesPageComponent } from '../pages/templates.page';
import { MyTimeComponent } from '../components/my-time/my-time.component';
import { MyTimePageComponent } from '../pages/my-time.page';
import { MyMeetingsPageComponent } from '../pages/my-meetings.page';
import { MeetingsPageComponent } from '../pages/meetings.page';
import { MeetingSeriesPageComponent } from '../pages/meeting-series.page';
import { ChiefOfStaffWorkReportsResource } from '../chief-of-staff/chief-of-staff-work-reports.component';
import { TaskGanttComponent } from '../components/task-gantt/task-gantt.component';
import { TaskKanbanComponent } from '../components/task-kanban/task-kanban.component';

const HERE = dirname(fileURLToPath(import.meta.url));
const SRC_LIB = resolve(HERE, '..');

const VALID_UUID_1 = '11111111-1111-4111-8111-111111111111';
const VALID_UUID_2 = '22222222-2222-4222-8222-222222222222';
const VALID_UUID_3 = '33333333-3333-4333-8333-333333333333';
const VALID_UUID_4 = '44444444-4444-4444-8444-444444444444';

function createCdr(): ChangeDetectorRef {
    return {
        markForCheck: vi.fn(),
        detach: vi.fn(),
        detectChanges: vi.fn(),
        checkNoChanges: vi.fn(),
        reattach: vi.fn(),
    };
}

function createInInjector<T>(factory: () => T, cdr: ChangeDetectorRef = createCdr()): T {
    const injector = Injector.create({
        providers: [
            { provide: ChangeDetectorRef, useValue: cdr },
            { provide: TasksUserPreferencesService, useValue: new TasksUserPreferencesService() },
        ],
    });
    return runInInjectionContext(injector, factory);
}

describe('Tasks UserInfoEngine Preferences — Pure Schema Parse / Serialize / Sanitize', () => {
    it('round-trips and sanitizes MyWorkPreferences including legacy fallback and corrupt payloads (no persisted SearchText)', () => {
        const sample = {
            ViewMode: 'wbs' as const,
            Priority: 'High' as const,
            ShowCompleted: 'show' as const,
            UrgencyFilter: 'overdue' as const,
            HorizonOpenState: { blocked: false, 'coming-up': true, completed: true },
        };
        const serialized = SerializeMyWorkPreferences(sample);
        expect(serialized).not.toContain('SearchText');
        expect(ParseMyWorkPreferences(serialized)).toEqual(sample);

        // Legacy viewMode fallback when unified pref is missing
        expect(ParseMyWorkPreferences(undefined, 'wbs')).toEqual({
            ...DefaultMyWorkPreferences(),
            ViewMode: 'wbs',
        });

        // Corrupt JSON / arrays / primitives / invalid enums / invalid horizon keys
        expect(ParseMyWorkPreferences('{broken json')).toEqual(DefaultMyWorkPreferences());
        expect(ParseMyWorkPreferences('null')).toEqual(DefaultMyWorkPreferences());
        expect(ParseMyWorkPreferences('[1,2,3]')).toEqual(DefaultMyWorkPreferences());
        expect(
            ParseMyWorkPreferences(
                JSON.stringify({
                    ViewMode: 'bogus',
                    Priority: 'Urgent',
                    ShowCompleted: 'maybe',
                    UrgencyFilter: 'unknown',
                    HorizonOpenState: { blocked: 'yes', 'coming-up': false, bogus: true },
                }),
            ),
        ).toEqual({
            ViewMode: 'list',
            Priority: null,
            ShowCompleted: 'hide',
            UrgencyFilter: '',
            HorizonOpenState: { 'coming-up': false },
        });
    });

    it('round-trips and sanitizes AllWorkPreferences including UUID validation and legacy fallbacks (no persisted SearchText)', () => {
        const sample = {
            ViewMode: 'kanban' as const,
            RailCollapsed: true,
            SelectedCategoryID: VALID_UUID_1,
            Assignee: `person:${VALID_UUID_2}`,
            DueDate: 'week' as const,
            OrganizationID: VALID_UUID_3,
            Status: 'InProgress' as const,
            Priority: 'Critical' as const,
            TypeID: VALID_UUID_4,
            OnlyPendingSuggestions: true,
            ActiveSavedViewID: 'view-123',
        };
        const serialized = SerializeAllWorkPreferences(sample);
        expect(serialized).not.toContain('SearchText');
        expect(ParseAllWorkPreferences(serialized)).toEqual(sample);

        // Legacy fallbacks when unified key is absent
        expect(ParseAllWorkPreferences(undefined, 'gantt', 'true')).toEqual({
            ...DefaultAllWorkPreferences(),
            ViewMode: 'gantt',
            RailCollapsed: true,
        });

        // Invalid UUIDs and invalid enum values are rejected cleanly
        expect(
            ParseAllWorkPreferences(
                JSON.stringify({
                    ViewMode: 'calendar',
                    RailCollapsed: 'true',
                    SelectedCategoryID: 'not-a-uuid',
                    Assignee: 'person:not-a-uuid',
                    DueDate: 'next-decade',
                    OrganizationID: 'invalid-org-id',
                    Status: 'Cancelled',
                    Priority: 'P0',
                    TypeID: 'bad-type-id',
                    OnlyPendingSuggestions: 'yes',
                    ActiveSavedViewID: '   ',
                }),
            ),
        ).toEqual(DefaultAllWorkPreferences());

        // Special sentinel tokens remain valid
        const sentinels = ParseAllWorkPreferences(
            JSON.stringify({
                Assignee: '__unassigned__',
                OrganizationID: '__none__',
            }),
        );
        expect(sentinels.Assignee).toBe('__unassigned__');
        expect(sentinels.OrganizationID).toBe('__none__');
    });

    it('round-trips and sanitizes MyTime, ApprovalsPage/ApprovalInbox, Meetings, MyMeetings, MeetingSeries, WorkReports, and Gantt prefs', () => {
        // My Time
        expect(ParseMyTimePreferences(SerializeMyTimePreferences({ ViewMode: 'period' }))).toEqual({ ViewMode: 'period' });
        expect(ParseMyTimePreferences('{bad')).toEqual(DefaultMyTimePreferences());
        expect(ParseMyTimePreferences(JSON.stringify({ ViewMode: 'month' }))).toEqual(DefaultMyTimePreferences());

        // ApprovalInbox (widget key)
        const inbox = {
            groupByOrganization: false,
            collapsedOrgKeys: ['ORG-US', 'org-us', '  '],
            sortBy: 'priority' as const,
        };
        expect(ParseApprovalInboxPreferences(SerializeApprovalInboxPreferences(inbox))).toEqual({
            groupByOrganization: false,
            collapsedOrgKeys: ['org-us'],
            sortBy: 'priority',
        });
        expect(ParseApprovalInboxPreferences('not-json')).toEqual(DefaultApprovalInboxPreferences());

        // ApprovalsPage (isolated page key with fallback from ApprovalInbox)
        const approvalsPage = {
            groupByOrganization: false,
            collapsedOrgKeys: ['ORG-UK'],
            sortBy: 'latency' as const,
            activeTab: 'decided' as const,
        };
        expect(ParseApprovalsPagePreferences(SerializeApprovalsPagePreferences(approvalsPage))).toEqual({
            groupByOrganization: false,
            collapsedOrgKeys: ['org-uk'],
            sortBy: 'latency',
            activeTab: 'decided',
        });
        // Falls back to legacy approvalInbox key on first read when page key is absent
        expect(ParseApprovalsPagePreferences(undefined, SerializeApprovalInboxPreferences(inbox))).toEqual({
            groupByOrganization: false,
            collapsedOrgKeys: ['org-us'],
            sortBy: 'priority',
            activeTab: 'pending',
        });
        expect(ParseApprovalsPagePreferences('not-json')).toEqual(DefaultApprovalsPagePreferences());

        // My Meetings
        expect(ParseMyMeetingsPreferences(SerializeMyMeetingsPreferences({ Range: 'past' }))).toEqual({ Range: 'past' });
        expect(ParseMyMeetingsPreferences(JSON.stringify({ Range: 'future' }))).toEqual(DefaultMyMeetingsPreferences());

        // Meetings
        const meetings = {
            TypeID: VALID_UUID_1,
            Status: 'Scheduled' as const,
            When: 'all' as const,
        };
        const meetingsSerialized = SerializeMeetingsPreferences(meetings);
        expect(meetingsSerialized).not.toContain('Search');
        expect(ParseMeetingsPreferences(meetingsSerialized)).toEqual(meetings);
        expect(
            ParseMeetingsPreferences(
                JSON.stringify({ TypeID: 'bad-id', Status: 'Unknown', When: 'never' }),
            ),
        ).toEqual(DefaultMeetingsPreferences());

        // Meeting Series
        expect(ParseMeetingSeriesPreferences(SerializeMeetingSeriesPreferences({ Status: 'all' }))).toEqual({
            Status: 'all',
        });
        expect(ParseMeetingSeriesPreferences(JSON.stringify({ Status: 'Paused' }))).toEqual(
            DefaultMeetingSeriesPreferences(),
        );

        // Work Reports
        const reports = {
            ActiveTab: 'team' as const,
            StatusFilter: 'Submitted' as const,
            DocumentViewMode: 'body' as const,
        };
        const reportsSerialized = SerializeWorkReportsPreferences(reports);
        expect(reportsSerialized).not.toContain('SearchText');
        expect(ParseWorkReportsPreferences(reportsSerialized)).toEqual(reports);
        expect(ParseWorkReportsPreferences(undefined, 'body')).toEqual({
            ...DefaultWorkReportsPreferences(),
            DocumentViewMode: 'body',
        });
        expect(ParseWorkReportsPreferences('{oops')).toEqual(DefaultWorkReportsPreferences());

        // Gantt highlightCriticalPath
        const gantt = {
            ...DefaultTasksGanttPref(),
            highlightCriticalPath: true,
        };
        expect(ParseTasksGanttPref(SerializeTasksGanttPref(gantt)).highlightCriticalPath).toBe(true);
        expect(ParseTasksGanttPref('{bad').highlightCriticalPath).toBe(false);
    });

    it('enforces URL query param precedence over saved preferences across all tabs including ephemeral ?search=', () => {
        const myWorkBase = {
            ViewMode: 'wbs' as const,
            Priority: 'High' as const,
            ShowCompleted: 'show' as const,
            UrgencyFilter: 'overdue' as const,
            HorizonOpenState: { blocked: false },
        };
        const myWorkResolved = ApplyMyWorkQueryParams(myWorkBase, {
            view: 'list',
            priority: 'Critical',
            showCompleted: 'hide',
            urgency: 'blocked',
            search: 'deeplink',
        });
        expect(myWorkResolved.HasUrlOverrides).toBe(true);
        expect(myWorkResolved.SearchText).toBe('deeplink');
        expect(myWorkResolved.Prefs).toEqual({
            ViewMode: 'list',
            Priority: 'Critical',
            ShowCompleted: 'hide',
            UrgencyFilter: 'blocked',
            HorizonOpenState: { blocked: false },
        });

        const allWorkResolved = ApplyAllWorkQueryParams(
            { ...DefaultAllWorkPreferences(), ViewMode: 'kanban', Status: 'Open', Priority: 'Low' },
            { view: 'gantt', status: 'Blocked', priority: 'Critical', category: VALID_UUID_1, suggestions: 'true', search: 'q' },
        );
        expect(allWorkResolved.HasUrlOverrides).toBe(true);
        expect(allWorkResolved.SearchText).toBe('q');
        expect(allWorkResolved.Prefs.ViewMode).toBe('gantt');
        expect(allWorkResolved.Prefs.Status).toBe('Blocked');
        expect(allWorkResolved.Prefs.Priority).toBe('Critical');
        expect(allWorkResolved.Prefs.SelectedCategoryID).toBe(VALID_UUID_1);
        expect(allWorkResolved.Prefs.OnlyPendingSuggestions).toBe(true);

        expect(ApplyMyTimeQueryParams({ ViewMode: 'week' }, { view: 'period' }).Prefs.ViewMode).toBe('period');
        const approvalsResolved = ApplyApprovalsQueryParams(DefaultApprovalsPagePreferences(), {
            tab: 'decided',
            sort: 'latency',
            groupByOrg: 'false',
            search: 'q4',
        });
        expect(approvalsResolved.SearchText).toBe('q4');
        expect(approvalsResolved.Prefs).toMatchObject({
            activeTab: 'decided',
            sortBy: 'latency',
            groupByOrganization: false,
        });
        expect(ApplyTemplatesQueryParams({ search: 'new' })).toEqual({ SearchText: 'new', HasUrlOverrides: true });
        expect(ApplyTemplatesQueryParams({})).toEqual({ SearchText: '', HasUrlOverrides: false });
        expect(ApplyMyMeetingsQueryParams({ Range: 'upcoming' }, { range: 'past' }).Prefs.Range).toBe('past');
        const meetingsResolved = ApplyMeetingsQueryParams(DefaultMeetingsPreferences(), {
            search: 'board',
            type: VALID_UUID_2,
            status: 'Completed',
            when: 'past',
        });
        expect(meetingsResolved.SearchText).toBe('board');
        expect(meetingsResolved.Prefs).toEqual({
            TypeID: VALID_UUID_2,
            Status: 'Completed',
            When: 'past',
        });
        expect(ApplyMeetingSeriesQueryParams({ Status: 'Active' }, { status: 'all' }).Prefs.Status).toBe('all');
        const reportsResolved = ApplyWorkReportsQueryParams(
            { ActiveTab: 'team', StatusFilter: 'Reviewed', DocumentViewMode: 'body' },
            { status: 'Draft', search: 'weekly' },
        );
        expect(reportsResolved.SearchText).toBe('weekly');
        expect(reportsResolved.Prefs).toEqual({
            ActiveTab: 'team',
            StatusFilter: 'Draft',
            DocumentViewMode: 'body',
        });
    });
});

describe('TasksUserPreferencesService — Cold-Load Guard & FlushPending Error Handling', () => {
    afterEach(() => {
        vi.restoreAllMocks();
    });

    it('blocks writes when UserInfoEngine is unconfigured for a signed-in user, hydrates via EnsureReady(), and blocks writes if Config() fails', async () => {
        const service = new TasksUserPreferencesService();
        const engine = UserInfoEngine.Instance;
        let loaded = false;
        const loadedSpy = vi.spyOn(engine, 'Loaded', 'get').mockImplementation(() => loaded);
        const setSpy = vi.spyOn(engine, 'SetSettingDebounced').mockImplementation(() => {});
        logErrorMock.mockReset();
        const currentUser = {
            ID: VALID_UUID_1,
            Email: 'alice@example.com',
        } as Partial<UserInfo> as UserInfo;
        const provider = {
            CurrentUser: currentUser,
            Entities: [],
            Roles: [],
        } as Partial<IMetadataProvider> as IMetadataProvider;

        // 1. Before EnsureReady, Loaded === false with a live CurrentUser -> Save is blocked (no clobber!)
        service.SaveMyWork(DefaultMyWorkPreferences(), provider);
        expect(setSpy).not.toHaveBeenCalled();

        // 2. If Config() rejects, EnsureReady() logs error, returns false, and writes remain blocked
        const configSpy = vi.spyOn(engine, 'Config').mockRejectedValueOnce(new Error('Network offline'));
        const failedReady = await service.EnsureReady(provider);
        expect(failedReady).toBe(false);
        expect(logErrorMock).toHaveBeenCalled();
        service.SaveMyWork(DefaultMyWorkPreferences(), provider);
        expect(setSpy).not.toHaveBeenCalled();

        // 3. When Config() succeeds and marks Loaded = true, EnsureReady() returns true and writes proceed
        configSpy.mockImplementationOnce(async () => {
            loaded = true;
        });
        const ready = await service.EnsureReady(provider);
        expect(ready).toBe(true);
        expect(configSpy).toHaveBeenLastCalledWith(false, provider.CurrentUser, provider);
        service.SaveMyWork({ ...DefaultMyWorkPreferences(), ViewMode: 'wbs' }, provider);
        expect(setSpy).toHaveBeenCalledWith(
            TASKS_USER_PREF_KEYS.MyWork,
            expect.stringContaining('"ViewMode":"wbs"'),
        );

        loadedSpy.mockRestore();
    });

    it('catches and logs rejections from FlushPendingSettings() without producing unhandled rejections', async () => {
        const service = new TasksUserPreferencesService();
        logErrorMock.mockReset();
        const flushSpy = vi
            .spyOn(UserInfoEngine.Instance, 'FlushPendingSettings')
            .mockRejectedValue(new Error('DB write failed'));

        service.FlushPending();
        await new Promise((r) => setTimeout(r, 0));

        expect(flushSpy).toHaveBeenCalledTimes(1);
        expect(logErrorMock).toHaveBeenCalledWith(expect.any(Error));
    });
});

describe('Tasks Tabs — UserInfoEngine Hydration, URL Precedence, Isolation, Back/Home Revert & Ephemeral Search', () => {
    let settingsStore: Map<string, string>;
    let getSettingSpy: MockInstance;
    let setSettingSpy: MockInstance;
    let flushSpy: MockInstance;
    let loadedSpy: MockInstance;

    beforeEach(() => {
        settingsStore = new Map<string, string>();
        loadedSpy = vi.spyOn(UserInfoEngine.Instance, 'Loaded', 'get').mockReturnValue(true);
        getSettingSpy = vi
            .spyOn(UserInfoEngine.Instance, 'GetSetting')
            .mockImplementation((key: string) => settingsStore.get(key));
        setSettingSpy = vi
            .spyOn(UserInfoEngine.Instance, 'SetSettingDebounced')
            .mockImplementation((key: string, value: string) => {
                settingsStore.set(key, value);
            });
        flushSpy = vi.spyOn(UserInfoEngine.Instance, 'FlushPendingSettings').mockResolvedValue();
        resolveCurrentPersonIdMock.mockReset().mockResolvedValue(null);
        meetingDataCurrentPersonIdMock.mockReset().mockResolvedValue(VALID_UUID_1);
        meetingDataLoadMeetingRowsMock.mockReset().mockResolvedValue([]);
        meetingDataLoadTypesMock.mockReset().mockResolvedValue([]);
        meetingDataTypesWithTemplateMock.mockReset().mockReturnValue([]);
        meetingDataLoadSeriesMock.mockReset().mockResolvedValue([]);
        updateQueryParamsMock.mockReset();
        setAgentContextMock.mockReset();
        setAgentClientToolsMock.mockReset();
    });

    afterEach(() => {
        vi.restoreAllMocks();
        vi.useRealTimers();
    });

    it('MyTasksPageComponent hydrates prefs, keeps SearchText ephemeral, toggles horizon via summary click without leaking URL overrides, and reverts on ApplyQueryParams({})', async () => {
        settingsStore.set(
            TASKS_USER_PREF_KEYS.MyWork,
            SerializeMyWorkPreferences({
                ViewMode: 'wbs',
                Priority: 'High',
                ShowCompleted: 'show',
                UrgencyFilter: 'overdue',
                HorizonOpenState: { blocked: false, 'coming-up': true },
            }),
        );

        // 1. Hydrates saved prefs when no URL query params exist
        const page = createInInjector(() => new MyTasksPageComponent());
        await page.ngOnInit();

        expect(page.ViewMode).toBe('wbs');
        expect(page.FilterValues).toEqual({ priority: 'High', showCompleted: 'show' });
        expect(page.UrgencyFilter).toBe('overdue');
        expect(page.SearchText).toBe('');
        expect(page.IsHorizonOpen('blocked')).toBe(false);
        expect(page.IsHorizonOpen('coming-up')).toBe(true);
        expect(setSettingSpy).not.toHaveBeenCalled();

        // 2. Typing search does NOT write to UserInfoEngine
        page.OnSearchTextChange('payroll');
        expect(page.SearchText).toBe('payroll');
        expect(setSettingSpy).not.toHaveBeenCalled();

        // 3. Explicit summary click toggles HorizonOpenState synchronously with preventDefault
        const preventDefault = vi.fn();
        page.OnHorizonSummaryClick('blocked', { preventDefault } as Partial<Event> as Event);
        expect(preventDefault).toHaveBeenCalledTimes(1);
        expect(page.IsHorizonOpen('blocked')).toBe(true);

        // 4. Deep-link URL overrides do NOT leak into UserInfoEngine when toggling an unrelated control
        setSettingSpy.mockClear();
        const deepLinked = createInInjector(() => new MyTasksPageComponent());
        deepLinked.InitialQueryParams = { view: 'list', priority: 'Low', urgency: 'blocked', search: 'url-only' };
        await deepLinked.ngOnInit();

        expect(deepLinked.ViewMode).toBe('list');
        expect(deepLinked.FilterValues['priority']).toBe('Low');
        expect(deepLinked.UrgencyFilter).toBe('blocked');
        expect(deepLinked.SearchText).toBe('url-only');
        expect(setSettingSpy).not.toHaveBeenCalled();

        // Toggle only 'coming-up' horizon -> saved ViewMode ('wbs'), Priority ('High'), UrgencyFilter ('overdue') are preserved!
        deepLinked.OnHorizonSummaryClick('coming-up');
        const savedAfterUnrelatedToggle = ParseMyWorkPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.MyWork));
        expect(savedAfterUnrelatedToggle.ViewMode).toBe('wbs');
        expect(savedAfterUnrelatedToggle.Priority).toBe('High');
        expect(savedAfterUnrelatedToggle.UrgencyFilter).toBe('overdue');
        expect(savedAfterUnrelatedToggle.HorizonOpenState['coming-up']).toBe(false);

        // 5. Back/Home navigation ApplyQueryParams({}) reverts temporary URL overrides back to saved prefs
        deepLinked.ApplyQueryParams({});
        expect(deepLinked.ViewMode).toBe('wbs');
        expect(deepLinked.FilterValues['priority']).toBe('High');
        expect(deepLinked.UrgencyFilter).toBe('overdue');
        expect(deepLinked.SearchText).toBe('');

        deepLinked.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('TasksDashboardPageComponent prunes stale lookup IDs BEFORE LoadKPIs(), does not leak URL overrides on RailCollapsed toggle, keeps SearchText ephemeral, and reverts cleanly on ApplyQueryParams({})', async () => {
        const deletedCategoryId = VALID_UUID_4;
        settingsStore.set(
            TASKS_USER_PREF_KEYS.AllWork,
            SerializeAllWorkPreferences({
                ViewMode: 'wbs',
                RailCollapsed: false,
                SelectedCategoryID: deletedCategoryId,
                Assignee: '__me__',
                DueDate: 'today',
                OrganizationID: VALID_UUID_2,
                Status: 'Blocked',
                Priority: 'Low',
                TypeID: VALID_UUID_3,
                OnlyPendingSuggestions: false,
                ActiveSavedViewID: null,
            }),
        );

        const page = createInInjector(() => new TasksDashboardPageComponent());
        page.Provider = { Roles: [], Entities: [] } as Partial<IMetadataProvider> as IMetadataProvider;

        // Track SelectedCategoryID and PrefsReady AT THE MOMENT LoadKPIs runs
        let categorySeenByLoadKPIs: string | null | undefined;
        let prefsReadySeenByLoadKPIs: boolean | undefined;
        vi.spyOn(page, 'LoadKPIs').mockImplementation(async () => {
            categorySeenByLoadKPIs = page.SelectedCategoryID;
            prefsReadySeenByLoadKPIs = page.PrefsReady;
        });
        vi.spyOn(page, 'LoadWbsTasks').mockResolvedValue();
        vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue();
        vi.spyOn(TasksEngineBase.Instance, 'ActiveCategories', 'get').mockReturnValue([
            { ID: VALID_UUID_1, Name: 'Valid Cat', ParentID: null, ColorCode: null } as Partial<mjBizAppsTasksTaskCategoryEntity> as mjBizAppsTasksTaskCategoryEntity,
        ]);
        vi.spyOn(TasksEngineBase.Instance, 'ActiveTaskTypes', 'get').mockReturnValue([
            { ID: VALID_UUID_3, Name: 'Task', Code: 'TASK', ExtensionEntity: null, IsActive: true } as Partial<mjBizAppsTasksTaskTypeEntity> as mjBizAppsTasksTaskTypeEntity,
        ]);
        vi.spyOn(TasksEngineBase.Instance, 'GetOrLoadAllPeople').mockResolvedValue([]);
        vi.spyOn(TasksEngineBase.Instance, 'GetOrLoadActiveOrganizations').mockResolvedValue([
            { ID: VALID_UUID_2, Name: 'Acme', LinkedCompanyID: null },
        ]);

        expect(page.PrefsReady).toBe(false);
        await page.ngOnInit();

        // Stale deletedCategoryId MUST already be pruned to null BEFORE LoadKPIs() ran
        expect(categorySeenByLoadKPIs).toBeNull();
        expect(prefsReadySeenByLoadKPIs).toBe(true);
        expect(page.SelectedCategoryID).toBeNull();
        expect(page.OrganizationFilterValue).toBe(VALID_UUID_2);
        expect(page.TypeFilterValue).toBe(VALID_UUID_3);

        // Typing SearchText is ephemeral (never written to UserInfoEngine)
        setSettingSpy.mockClear();
        page.OnSearchTextChange('temporary search');
        expect(page.SearchText).toBe('temporary search');
        expect(setSettingSpy).not.toHaveBeenCalled();

        // Deep link (?view=kanban&priority=Critical) + unrelated RailCollapsed toggle does NOT leak URL overrides!
        const deepLinked = createInInjector(() => new TasksDashboardPageComponent());
        deepLinked.Provider = { Roles: [], Entities: [] } as Partial<IMetadataProvider> as IMetadataProvider;
        deepLinked.InitialQueryParams = {
            view: 'kanban',
            priority: 'Critical',
            category: VALID_UUID_1,
            search: 'deep-search',
        };
        const onCatSpy = vi.spyOn(deepLinked, 'OnCategoryChanged').mockImplementation(() => {});
        vi.spyOn(deepLinked, 'LoadKPIs').mockResolvedValue();
        vi.spyOn(deepLinked, 'LoadWbsTasks').mockResolvedValue();
        await deepLinked.ngOnInit();

        expect(deepLinked.ViewMode).toBe('kanban');
        expect(deepLinked.PriorityFilterValue).toBe('Critical');
        expect(deepLinked.SelectedCategoryID).toBe(VALID_UUID_1);
        expect(deepLinked.SearchText).toBe('deep-search');

        // Toggle unrelated RailCollapsed -> saved ViewMode ('wbs') & Priority ('Low') MUST NOT be overwritten!
        deepLinked.OnRailCollapsedChange(true);
        const persistedAfterRail = ParseAllWorkPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.AllWork));
        expect(persistedAfterRail.RailCollapsed).toBe(true);
        expect(persistedAfterRail.ViewMode).toBe('wbs');
        expect(persistedAfterRail.Priority).toBe('Low');
        expect(persistedAfterRail.SelectedCategoryID).toBeNull();

        // Changing ONLY Status via FilterPanel persists Status without leaking URL-overridden Priority ('Critical')
        deepLinked.OnFilterValuesChange({ ...deepLinked.FilterValues, status: 'Open' });
        const persistedAfterStatus = ParseAllWorkPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.AllWork));
        expect(persistedAfterStatus.Status).toBe('Open');
        expect(persistedAfterStatus.Priority).toBe('Low');

        // ApplyQueryParams with same category in uppercase uses UUIDsEqual -> does NOT call OnCategoryChanged
        onCatSpy.mockClear();
        deepLinked.ApplyQueryParams({
            view: 'kanban',
            priority: 'Critical',
            category: VALID_UUID_1.toUpperCase(),
        });
        expect(onCatSpy).not.toHaveBeenCalled();

        // ApplyQueryParams({}) on Back/Home navigation reverts temporary URL overrides back to saved prefs
        deepLinked.ApplyQueryParams({});
        expect(deepLinked.ViewMode).toBe('wbs');
        expect(deepLinked.PriorityFilterValue).toBe('Low');
        expect(deepLinked.StatusFilterValue).toBe('Open');
        expect(deepLinked.RailCollapsed).toBe(true);
        expect(deepLinked.SelectedCategoryID).toBeNull();
        expect(deepLinked.SearchText).toBe('');
        expect(onCatSpy).toHaveBeenCalledTimes(1);

        deepLinked.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('ApprovalsPageComponent and ApprovalInboxComponent use isolated UserInfoEngine keys, keep SearchText ephemeral, and revert on ApplyQueryParams({})', async () => {
        // Seed legacy approvalInbox key; ApprovalsPage falls back to it when its own key is absent
        settingsStore.set(
            APPROVAL_INBOX_PREFS_SETTING,
            SerializeApprovalInboxPreferences({
                groupByOrganization: false,
                collapsedOrgKeys: ['org-a'],
                sortBy: 'priority',
            }),
        );

        const page = createInInjector(() => new ApprovalsPageComponent());
        await page.ngOnInit();
        expect(page.GroupByOrganization).toBe(false);
        expect(page.SortBy).toBe('priority');
        expect(page.ActiveTab).toBe('pending');

        // Saving on ApprovalsPage writes to mj.tasks.approvalsPage.prefs.v1, NOT approvalInbox.prefs.v1
        page.OnTabChange('decided');
        expect(settingsStore.has(TASKS_USER_PREF_KEYS.ApprovalsPage)).toBe(true);
        expect(ParseApprovalsPagePreferences(settingsStore.get(TASKS_USER_PREF_KEYS.ApprovalsPage)).activeTab).toBe('decided');

        // SearchText is ephemeral on both components
        setSettingSpy.mockClear();
        page.OnSearchChange('payroll');
        expect(page.SearchText).toBe('payroll');
        expect(setSettingSpy).not.toHaveBeenCalled();

        // Changing ApprovalInboxComponent sort/grouping writes ONLY to approvalInbox.prefs.v1 and never clobbers ApprovalsPageComponent!
        const inbox = createInInjector(() => new ApprovalInboxComponent());
        inbox.ngOnInit();
        inbox.OnSortChange('latency');
        inbox.ToggleGroupByOrganization();
        inbox.OnSearchChange('wire');

        expect(ParseApprovalInboxPreferences(settingsStore.get(APPROVAL_INBOX_PREFS_SETTING))).toEqual({
            groupByOrganization: true,
            collapsedOrgKeys: ['org-a'],
            sortBy: 'latency',
        });
        expect(ParseApprovalsPagePreferences(settingsStore.get(TASKS_USER_PREF_KEYS.ApprovalsPage))).toEqual({
            groupByOrganization: false,
            collapsedOrgKeys: ['org-a'],
            sortBy: 'priority',
            activeTab: 'decided',
        });

        // Deep link + ApplyQueryParams({}) revert on ApprovalsPageComponent
        const deepLinked = createInInjector(() => new ApprovalsPageComponent());
        deepLinked.InitialQueryParams = { tab: 'pending', sort: 'due', groupByOrg: 'true', search: 'url-q' };
        await deepLinked.ngOnInit();
        expect(deepLinked.ActiveTab).toBe('pending');
        expect(deepLinked.SortBy).toBe('due');
        expect(deepLinked.GroupByOrganization).toBe(true);
        expect(deepLinked.SearchText).toBe('url-q');

        deepLinked.ApplyQueryParams({});
        expect(deepLinked.ActiveTab).toBe('decided');
        expect(deepLinked.SortBy).toBe('priority');
        expect(deepLinked.GroupByOrganization).toBe(false);
        expect(deepLinked.SearchText).toBe('');

        page.ngOnDestroy();
        inbox.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('MyTimeComponent & MyTimePageComponent hydrate, call cdr.markForCheck() on ApplyQueryParams, and revert on ApplyQueryParams({})', () => {
        settingsStore.set(TASKS_USER_PREF_KEYS.MyTime, SerializeMyTimePreferences({ ViewMode: 'period' }));

        const gridCdr = createCdr();
        const comp = createInInjector(() => new MyTimeComponent(), gridCdr);
        const refreshSpy = vi.spyOn(comp, 'Refresh').mockResolvedValue();
        comp.InitialQueryParams = { view: 'week' };
        comp.ngOnInit();
        expect(comp.viewMode).toBe('week');

        // Back/Home clears ?view= -> reverts to saved 'period' and marks CDR for check
        refreshSpy.mockClear();
        comp.ApplyQueryParams({});
        expect(comp.viewMode).toBe('period');
        expect(gridCdr.markForCheck).toHaveBeenCalled();
        expect(refreshSpy).toHaveBeenCalledTimes(1);

        // Repeated ApplyQueryParams({}) skips redundant Refresh()
        refreshSpy.mockClear();
        comp.ApplyQueryParams({});
        expect(refreshSpy).not.toHaveBeenCalled();

        // MyTimePageComponent forwards ApplyQueryParams and marks CDR for check
        const pageCdr = createCdr();
        const timePage = createInInjector(() => new MyTimePageComponent(), pageCdr);
        timePage.myTimeGrid = comp;
        timePage.ApplyQueryParams({ view: 'week' });
        expect(comp.viewMode).toBe('week');
        expect(pageCdr.markForCheck).toHaveBeenCalled();

        comp.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('TemplatesPageComponent keeps SearchText ephemeral, honors ?search=, and clears on ApplyQueryParams({})', () => {
        const page = createInInjector(() => new TemplatesPageComponent());
        vi.spyOn(page, 'LoadTemplates').mockResolvedValue();
        page.InitialQueryParams = { search: 'onboarding' };
        page.ngOnInit();
        expect(page.SearchText).toBe('onboarding');

        page.OnSearchTextChange('quarterly');
        expect(page.SearchText).toBe('quarterly');
        expect(setSettingSpy).not.toHaveBeenCalled();

        page.ApplyQueryParams({});
        expect(page.SearchText).toBe('');
    });

    it('MyMeetingsPageComponent, MeetingsPageComponent, and MeetingSeriesPageComponent hydrate/persist, keep search ephemeral, and revert on ApplyQueryParams({})', async () => {
        // My Meetings
        settingsStore.set(TASKS_USER_PREF_KEYS.MyMeetings, SerializeMyMeetingsPreferences({ Range: 'past' }));
        const myMeetings = createInInjector(() => new MyMeetingsPageComponent());
        myMeetings.InitialQueryParams = { range: 'upcoming' };
        await myMeetings.ngOnInit();
        expect(meetingDataLoadMeetingRowsMock).toHaveBeenLastCalledWith(expect.objectContaining({ mine: true, order: 'asc' }));
        myMeetings.ApplyQueryParams({});
        expect(meetingDataLoadMeetingRowsMock).toHaveBeenLastCalledWith(expect.objectContaining({ mine: true, order: 'desc' }));
        myMeetings.ngOnDestroy();

        // Meetings (stale TypeID pruning + ephemeral search + Back/Home revert)
        settingsStore.set(
            TASKS_USER_PREF_KEYS.Meetings,
            SerializeMeetingsPreferences({
                TypeID: VALID_UUID_4, // stale
                Status: 'Completed',
                When: 'past',
            }),
        );
        meetingDataLoadTypesMock.mockResolvedValue([{ id: VALID_UUID_1, name: '1:1' }]);
        const meetings = createInInjector(() => new MeetingsPageComponent());
        meetings.InitialQueryParams = { search: 'board', type: VALID_UUID_1, status: 'Scheduled', when: 'upcoming' };
        await meetings.ngOnInit();
        const deepArg = meetingDataLoadMeetingRowsMock.mock.calls.at(-1)?.[0] as { extraFilter?: string; order?: string } | undefined;
        expect(deepArg?.order).toBe('asc');
        expect(deepArg?.extraFilter).toContain(VALID_UUID_1);

        // ApplyQueryParams({}) reverts to saved prefs (When: 'past', Status: 'Completed', pruned TypeID: null, Search: '')
        meetings.ApplyQueryParams({});
        const revertedArg = meetingDataLoadMeetingRowsMock.mock.calls.at(-1)?.[0] as { extraFilter?: string; order?: string } | undefined;
        expect(revertedArg?.order).toBe('desc');
        expect(revertedArg?.extraFilter ?? '').toContain("Status = 'Completed'");
        expect(revertedArg?.extraFilter ?? '').not.toContain(VALID_UUID_1);
        expect(revertedArg?.extraFilter ?? '').not.toContain(VALID_UUID_4);
        meetings.ngOnDestroy();

        // Meeting Series
        settingsStore.set(TASKS_USER_PREF_KEYS.MeetingSeries, SerializeMeetingSeriesPreferences({ Status: 'all' }));
        const series = createInInjector(() => new MeetingSeriesPageComponent());
        series.InitialQueryParams = { status: 'Active' };
        await series.ngOnInit();
        expect(meetingDataLoadSeriesMock).toHaveBeenLastCalledWith("Status = 'Active'");
        series.ApplyQueryParams({});
        expect(meetingDataLoadSeriesMock).toHaveBeenLastCalledWith('');
        series.ngOnDestroy();

        expect(flushSpy).toHaveBeenCalled();
    });

    it('ChiefOfStaffWorkReportsResource reverts to saved prefs on navigate with {}, preserves DocumentViewMode, re-selects first report, keeps SearchText ephemeral, and debounces URL updates', async () => {
        vi.useFakeTimers();
        settingsStore.set(
            TASKS_USER_PREF_KEYS.WorkReports,
            SerializeWorkReportsPreferences({
                ActiveTab: 'team',
                StatusFilter: 'Submitted',
                DocumentViewMode: 'body',
            }),
        );

        class TestableWorkReportsResource extends ChiefOfStaffWorkReportsResource {
            public TriggerQueryParamsChanged(params: Record<string, string>, source: 'popstate' | 'deeplink'): void {
                this.OnQueryParamsChanged(params, source);
            }
        }
        const resource = createInInjector(() => new TestableWorkReportsResource());
        vi.spyOn(resource, 'Load').mockResolvedValue();
        Object.defineProperty(resource, 'GetQueryParams', {
            value: () => ({ tab: 'mine', status: 'Draft', search: 'url-q', report: VALID_UUID_2 }),
        });
        await resource.ngOnInit();

        // Populated reports for selection fallback
        resource.TeamReports = [
            {
                ID: VALID_UUID_1,
                PersonID: VALID_UUID_3,
                PersonName: 'Bob',
                PeriodStart: '2026-12-01',
                PeriodEnd: '2026-12-07',
                Title: 'Team Report 1',
                Body: 'Body',
                ArtifactID: null,
                ArtifactName: null,
                ArtifactVersionNumber: null,
                ResolvedContentSource: 'body',
                Status: 'Submitted',
                SupervisorFeedback: null,
                ReviewedByPersonID: null,
                ReviewedByName: null,
                ReviewedAt: null,
                Items: [],
            },
        ];

        // URL params won on initial mount while DocumentViewMode came from UserInfoEngine
        expect(resource.ActiveTab).toBe('mine');
        expect(resource.StatusFilter).toBe('Draft');
        expect(resource.SearchText).toBe('url-q');
        expect(resource.SelectedReportID).toBe(VALID_UUID_2);
        expect(resource.DocumentViewMode).toBe('body');

        // Toggling DocumentViewMode does NOT leak URL overrides (mine/Draft) into UserInfoEngine!
        resource.SetDocumentViewMode('artifact');
        expect(ParseWorkReportsPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.WorkReports))).toEqual({
            ActiveTab: 'team',
            StatusFilter: 'Submitted',
            DocumentViewMode: 'artifact',
        });

        // Typing SearchText does NOT write UserInfoEngine and debounces UpdateQueryParams
        setSettingSpy.mockClear();
        updateQueryParamsMock.mockClear();
        resource.OnSearchChange('s');
        resource.OnSearchChange('sp');
        resource.OnSearchChange('sprint');
        expect(setSettingSpy).not.toHaveBeenCalled();
        expect(updateQueryParamsMock).not.toHaveBeenCalled();
        vi.advanceTimersByTime(250);
        expect(updateQueryParamsMock).toHaveBeenCalledTimes(1);
        expect(updateQueryParamsMock).toHaveBeenLastCalledWith(expect.objectContaining({ search: 'sprint' }));

        // Navigate back to {} -> falls back to saved prefs (team / Submitted), preserves live DocumentViewMode ('artifact'), and re-selects FilteredReports[0]
        resource.TriggerQueryParamsChanged({}, 'popstate');

        expect(resource.ActiveTab).toBe('team');
        expect(resource.StatusFilter).toBe('Submitted');
        expect(resource.SearchText).toBe('');
        expect(resource.DocumentViewMode).toBe('artifact');
        expect(resource.SelectedReportID).toBe(VALID_UUID_1);

        resource.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('TaskGanttComponent and TaskKanbanComponent route persistence and destroy flush through TasksUserPreferencesService', () => {
        settingsStore.set(
            TASKS_GANTT_PREF_SETTING,
            SerializeTasksGanttPref({ ...DefaultTasksGanttPref(), highlightCriticalPath: true }),
        );
        settingsStore.set(TASKS_USER_PREF_KEYS.KanbanGroupBy, 'priority');

        const gantt = createInInjector(() => new TaskGanttComponent());
        gantt.Tasks = [];
        gantt.ngOnInit();
        expect(gantt.HighlightCriticalPath).toBe(true);
        gantt.ToggleCriticalPath();
        expect(gantt.HighlightCriticalPath).toBe(false);
        expect(ParseTasksGanttPref(settingsStore.get(TASKS_GANTT_PREF_SETTING)).highlightCriticalPath).toBe(false);
        gantt.ngOnDestroy();

        const kanban = createInInjector(() => new TaskKanbanComponent());
        kanban.Tasks = [];
        kanban.ngOnInit();
        expect(kanban.GroupBy).toBe('priority');
        kanban.onGroupByChange('assignee');
        expect(settingsStore.get(TASKS_USER_PREF_KEYS.KanbanGroupBy)).toBe('assignee');
        kanban.ngOnDestroy();

        expect(flushSpy).toHaveBeenCalledTimes(2);
    });

    it('static guard: enforces zero localStorage/sessionStorage, zero any, zero BaseEntity.Get/Set, OnPush, [Provider] bindings, and no direct UserInfoEngine in Gantt/Kanban', () => {
        const files = [
            resolve(SRC_LIB, 'preferences/tasks-user-preferences.ts'),
            resolve(SRC_LIB, 'preferences/tasks-user-preferences.service.ts'),
            resolve(SRC_LIB, 'pages/my-tasks.page.ts'),
            resolve(SRC_LIB, 'pages/tasks-dashboard.page.ts'),
            resolve(SRC_LIB, 'pages/approvals.page.ts'),
            resolve(SRC_LIB, 'pages/templates.page.ts'),
            resolve(SRC_LIB, 'pages/my-time.page.ts'),
            resolve(SRC_LIB, 'pages/my-meetings.page.ts'),
            resolve(SRC_LIB, 'pages/meetings.page.ts'),
            resolve(SRC_LIB, 'pages/meeting-series.page.ts'),
            resolve(SRC_LIB, 'chief-of-staff/chief-of-staff-work-reports.component.ts'),
            resolve(SRC_LIB, 'sections/tasks-sections.component.ts'),
            resolve(SRC_LIB, 'sections/meetings-sections.component.ts'),
            resolve(SRC_LIB, 'components/my-time/my-time.component.ts'),
            resolve(SRC_LIB, 'components/approval-inbox/approval-inbox.component.ts'),
            resolve(SRC_LIB, 'components/approval-inbox/approval-inbox-grouping.ts'),
            resolve(SRC_LIB, 'components/task-gantt/gantt-zoom-pref.ts'),
            resolve(SRC_LIB, 'components/task-gantt/task-gantt.component.ts'),
            resolve(SRC_LIB, 'components/task-kanban/task-kanban.component.ts'),
        ];

        const storageRe = /\b(?:localStorage|sessionStorage)\b/g;
        const anyTypeRe = /:\s*any\b|\bas\s+any\b|<any>/g;
        const baseEntityGetSetRe = /\.(?:Get|Set)\(\s*['"]/g;

        for (const file of files) {
            const src = readFileSync(file, 'utf8');
            const codeOnly = src
                .replace(/\/\*[\s\S]*?\*\//g, '')
                .replace(/\/\/.*$/gm, '');
            expect(codeOnly.match(storageRe) ?? [], `Browser storage usage in ${file}`).toEqual([]);
            expect(codeOnly.match(anyTypeRe) ?? [], `Forbidden any type in ${file}`).toEqual([]);
            expect(codeOnly.match(baseEntityGetSetRe) ?? [], `Forbidden BaseEntity.Get/Set in ${file}`).toEqual([]);
            if (src.includes('@Component(')) {
                expect(src, `Missing OnPush in ${file}`).toContain('ChangeDetectionStrategy.OnPush');
            }
        }

        // Verify all 8 section resources bind [Provider]="Provider" and call cdr.markForCheck()
        const tasksSectionsSrc = readFileSync(resolve(SRC_LIB, 'sections/tasks-sections.component.ts'), 'utf8');
        const meetingsSectionsSrc = readFileSync(resolve(SRC_LIB, 'sections/meetings-sections.component.ts'), 'utf8');
        expect((tasksSectionsSrc.match(/\[Provider\]="Provider"/g) ?? []).length).toBe(5);
        expect((meetingsSectionsSrc.match(/\[Provider\]="Provider"/g) ?? []).length).toBe(3);

        // Verify TaskGanttComponent and TaskKanbanComponent no longer call UserInfoEngine.Instance directly
        const ganttSrc = readFileSync(resolve(SRC_LIB, 'components/task-gantt/task-gantt.component.ts'), 'utf8');
        const kanbanSrc = readFileSync(resolve(SRC_LIB, 'components/task-kanban/task-kanban.component.ts'), 'utf8');
        expect(ganttSrc).not.toContain('UserInfoEngine.Instance');
        expect(kanbanSrc).not.toContain('UserInfoEngine.Instance');

        // Verify MyTasksPageComponent uses summary click handler instead of async <details (toggle)>
        const myTasksSrc = readFileSync(resolve(SRC_LIB, 'pages/my-tasks.page.ts'), 'utf8');
        expect(myTasksSrc).not.toContain('(toggle)=');
        expect(myTasksSrc).toContain('OnHorizonSummaryClick(');

        expect(getSettingSpy).toBeDefined();
        expect(loadedSpy).toBeDefined();
        expect(Metadata).toBeDefined();
    });
});
