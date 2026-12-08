import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { afterEach, beforeEach, describe, expect, it, vi, type MockInstance } from 'vitest';
import type { IMetadataProvider } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import { TasksEngineBase } from '@mj-biz-apps/tasks-core';

const {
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
    DefaultTemplatesPreferences,
    DefaultWorkReportsPreferences,
    ParseAllWorkPreferences,
    ParseMeetingSeriesPreferences,
    ParseMeetingsPreferences,
    ParseMyMeetingsPreferences,
    ParseMyTimePreferences,
    ParseMyWorkPreferences,
    ParseTemplatesPreferences,
    ParseWorkReportsPreferences,
    SerializeAllWorkPreferences,
    SerializeMeetingSeriesPreferences,
    SerializeMeetingsPreferences,
    SerializeMyMeetingsPreferences,
    SerializeMyTimePreferences,
    SerializeMyWorkPreferences,
    SerializeTemplatesPreferences,
    SerializeWorkReportsPreferences,
    TASKS_USER_PREF_KEYS,
} from '../preferences/tasks-user-preferences';
import { TasksUserPreferencesService } from '../preferences/tasks-user-preferences.service';
import {
    APPROVAL_INBOX_PREFS_SETTING,
    DefaultApprovalInboxPreferences,
    ParseApprovalInboxPreferences,
    SerializeApprovalInboxPreferences,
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
import { MyMeetingsPageComponent } from '../pages/my-meetings.page';
import { MeetingsPageComponent } from '../pages/meetings.page';
import { MeetingSeriesPageComponent } from '../pages/meeting-series.page';
import { ChiefOfStaffWorkReportsResource } from '../chief-of-staff/chief-of-staff-work-reports.component';
import { TaskGanttComponent } from '../components/task-gantt/task-gantt.component';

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

function createInInjector<T>(factory: () => T): T {
    const injector = Injector.create({
        providers: [
            { provide: ChangeDetectorRef, useValue: createCdr() },
            { provide: TasksUserPreferencesService, useValue: new TasksUserPreferencesService() },
        ],
    });
    return runInInjectionContext(injector, factory);
}

describe('Tasks UserInfoEngine Preferences — Pure Schema Parse / Serialize / Sanitize', () => {
    it('round-trips and sanitizes MyWorkPreferences including legacy fallback and corrupt payloads', () => {
        const sample = {
            ViewMode: 'wbs' as const,
            Priority: 'High' as const,
            ShowCompleted: 'show' as const,
            UrgencyFilter: 'overdue' as const,
            SearchText: 'quarterly close',
            HorizonOpenState: { blocked: false, 'coming-up': true, completed: true },
        };
        const serialized = SerializeMyWorkPreferences(sample);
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
                    SearchText: 123,
                    HorizonOpenState: { blocked: 'yes', 'coming-up': false, bogus: true },
                }),
            ),
        ).toEqual({
            ViewMode: 'list',
            Priority: null,
            ShowCompleted: 'hide',
            UrgencyFilter: '',
            SearchText: '',
            HorizonOpenState: { 'coming-up': false },
        });
    });

    it('round-trips and sanitizes AllWorkPreferences including UUID validation and legacy fallbacks', () => {
        const sample = {
            ViewMode: 'kanban' as const,
            RailCollapsed: true,
            SelectedCategoryID: VALID_UUID_1,
            SearchText: 'audit',
            Assignee: `person:${VALID_UUID_2}`,
            DueDate: 'week' as const,
            OrganizationID: VALID_UUID_3,
            Status: 'InProgress' as const,
            Priority: 'Critical' as const,
            TypeID: VALID_UUID_4,
            OnlyPendingSuggestions: true,
            ActiveSavedViewID: 'view-123',
        };
        expect(ParseAllWorkPreferences(SerializeAllWorkPreferences(sample))).toEqual(sample);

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
                    SearchText: null,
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

    it('round-trips and sanitizes MyTime, Approvals, Templates, Meetings, MyMeetings, MeetingSeries, WorkReports, and Gantt prefs', () => {
        // My Time
        expect(ParseMyTimePreferences(SerializeMyTimePreferences({ ViewMode: 'period' }))).toEqual({ ViewMode: 'period' });
        expect(ParseMyTimePreferences('{bad')).toEqual(DefaultMyTimePreferences());
        expect(ParseMyTimePreferences(JSON.stringify({ ViewMode: 'month' }))).toEqual(DefaultMyTimePreferences());

        // Approvals
        const approvals = {
            groupByOrganization: false,
            collapsedOrgKeys: ['ORG-US', 'org-us', '  '],
            sortBy: 'priority' as const,
            activeTab: 'decided' as const,
            searchText: 'invoice',
        };
        expect(ParseApprovalInboxPreferences(SerializeApprovalInboxPreferences(approvals))).toEqual({
            groupByOrganization: false,
            collapsedOrgKeys: ['org-us'],
            sortBy: 'priority',
            activeTab: 'decided',
            searchText: 'invoice',
        });
        expect(ParseApprovalInboxPreferences('not-json')).toEqual(DefaultApprovalInboxPreferences());

        // Templates
        expect(ParseTemplatesPreferences(SerializeTemplatesPreferences({ SearchText: 'onboarding' }))).toEqual({
            SearchText: 'onboarding',
        });
        expect(ParseTemplatesPreferences('[]')).toEqual(DefaultTemplatesPreferences());

        // My Meetings
        expect(ParseMyMeetingsPreferences(SerializeMyMeetingsPreferences({ Range: 'past' }))).toEqual({ Range: 'past' });
        expect(ParseMyMeetingsPreferences(JSON.stringify({ Range: 'future' }))).toEqual(DefaultMyMeetingsPreferences());

        // Meetings
        const meetings = {
            Search: 'standup',
            TypeID: VALID_UUID_1,
            Status: 'Scheduled' as const,
            When: 'all' as const,
        };
        expect(ParseMeetingsPreferences(SerializeMeetingsPreferences(meetings))).toEqual(meetings);
        expect(
            ParseMeetingsPreferences(
                JSON.stringify({ Search: 99, TypeID: 'bad-id', Status: 'Unknown', When: 'never' }),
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
            SearchText: 'sprint',
            DocumentViewMode: 'body' as const,
        };
        expect(ParseWorkReportsPreferences(SerializeWorkReportsPreferences(reports))).toEqual(reports);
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

    it('enforces URL query param precedence over saved preferences across all tabs', () => {
        const myWorkBase = {
            ViewMode: 'wbs' as const,
            Priority: 'High' as const,
            ShowCompleted: 'show' as const,
            UrgencyFilter: 'overdue' as const,
            SearchText: 'saved',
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
        expect(myWorkResolved.Prefs).toEqual({
            ViewMode: 'list',
            Priority: 'Critical',
            ShowCompleted: 'hide',
            UrgencyFilter: 'blocked',
            SearchText: 'deeplink',
            HorizonOpenState: { blocked: false },
        });

        const allWorkResolved = ApplyAllWorkQueryParams(
            { ...DefaultAllWorkPreferences(), ViewMode: 'kanban', Status: 'Open', Priority: 'Low' },
            { view: 'gantt', status: 'Blocked', priority: 'Critical', category: VALID_UUID_1, suggestions: 'true' },
        );
        expect(allWorkResolved.HasUrlOverrides).toBe(true);
        expect(allWorkResolved.Prefs.ViewMode).toBe('gantt');
        expect(allWorkResolved.Prefs.Status).toBe('Blocked');
        expect(allWorkResolved.Prefs.Priority).toBe('Critical');
        expect(allWorkResolved.Prefs.SelectedCategoryID).toBe(VALID_UUID_1);
        expect(allWorkResolved.Prefs.OnlyPendingSuggestions).toBe(true);

        expect(ApplyMyTimeQueryParams({ ViewMode: 'week' }, { view: 'period' }).Prefs.ViewMode).toBe('period');
        expect(
            ApplyApprovalsQueryParams(DefaultApprovalInboxPreferences(), {
                tab: 'decided',
                sort: 'latency',
                groupByOrg: 'false',
                search: 'q4',
            }).Prefs,
        ).toMatchObject({
            activeTab: 'decided',
            sortBy: 'latency',
            groupByOrganization: false,
            searchText: 'q4',
        });
        expect(ApplyTemplatesQueryParams({ SearchText: 'old' }, { search: 'new' }).Prefs.SearchText).toBe('new');
        expect(ApplyMyMeetingsQueryParams({ Range: 'upcoming' }, { range: 'past' }).Prefs.Range).toBe('past');
        expect(
            ApplyMeetingsQueryParams(DefaultMeetingsPreferences(), {
                search: 'board',
                type: VALID_UUID_2,
                status: 'Completed',
                when: 'past',
            }).Prefs,
        ).toEqual({
            Search: 'board',
            TypeID: VALID_UUID_2,
            Status: 'Completed',
            When: 'past',
        });
        expect(ApplyMeetingSeriesQueryParams({ Status: 'Active' }, { status: 'all' }).Prefs.Status).toBe('all');
        expect(
            ApplyWorkReportsQueryParams(
                { ActiveTab: 'team', StatusFilter: 'Reviewed', SearchText: 'saved', DocumentViewMode: 'body' },
                { status: 'Draft' },
                'initial',
            ).Prefs,
        ).toEqual({
            ActiveTab: 'team',
            StatusFilter: 'Draft',
            SearchText: 'saved',
            DocumentViewMode: 'body',
        });
    });
});

describe('Tasks Tabs — UserInfoEngine Hydration, URL Precedence, Persistence & Destroy Flush', () => {
    let settingsStore: Map<string, string>;
    let getSettingSpy: MockInstance;
    let setSettingSpy: MockInstance;
    let flushSpy: MockInstance;

    beforeEach(() => {
        settingsStore = new Map<string, string>();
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
    });

    it('MyTasksPageComponent hydrates full prefs from UserInfoEngine, honors URL query param overrides, persists user changes, and flushes on destroy', async () => {
        settingsStore.set(
            TASKS_USER_PREF_KEYS.MyWork,
            SerializeMyWorkPreferences({
                ViewMode: 'wbs',
                Priority: 'High',
                ShowCompleted: 'show',
                UrgencyFilter: 'overdue',
                SearchText: 'budget',
                HorizonOpenState: { blocked: false, 'coming-up': true },
            }),
        );

        // 1. Hydrates saved prefs when no URL query params exist
        const page = createInInjector(() => new MyTasksPageComponent());
        await page.ngOnInit();

        expect(page.ViewMode).toBe('wbs');
        expect(page.FilterValues).toEqual({ priority: 'High', showCompleted: 'show' });
        expect(page.UrgencyFilter).toBe('overdue');
        expect(page.SearchText).toBe('budget');
        expect(page.IsHorizonOpen('blocked')).toBe(false);
        expect(page.IsHorizonOpen('coming-up')).toBe(true);
        expect(setSettingSpy).not.toHaveBeenCalled();

        // 2. Interactive changes persist via UserInfoEngine
        page.OnSearchTextChange('payroll');
        page.OnUrgencyFilterChange('approvals');
        page.OnFilterValuesChange({ priority: 'Critical', showCompleted: 'hide' });
        const openToggleEvent = {
            target: { open: true } as Partial<HTMLDetailsElement> as EventTarget,
        } as Partial<Event> as Event;
        page.OnHorizonToggle('blocked', openToggleEvent);
        expect(page.IsHorizonOpen('blocked')).toBe(true);

        const savedAfterChanges = ParseMyWorkPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.MyWork));
        expect(savedAfterChanges).toEqual({
            ViewMode: 'wbs',
            Priority: 'Critical',
            ShowCompleted: 'hide',
            UrgencyFilter: 'approvals',
            SearchText: 'payroll',
            HorizonOpenState: { blocked: true, 'coming-up': true },
        });

        // No-op DOM sync toggle event does not re-write
        const callCountBeforeNoOp = setSettingSpy.mock.calls.length;
        page.OnHorizonToggle('blocked', openToggleEvent);
        expect(setSettingSpy.mock.calls.length).toBe(callCountBeforeNoOp);

        // Destroy flushes pending debounced writes
        page.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalledTimes(1);

        // 3. Explicit URL query params win on initial load without overwriting saved prefs
        setSettingSpy.mockClear();
        const deepLinked = createInInjector(() => new MyTasksPageComponent());
        deepLinked.InitialQueryParams = { view: 'list', priority: 'Low', urgency: 'blocked', search: 'url-only' };
        await deepLinked.ngOnInit();

        expect(deepLinked.ViewMode).toBe('list');
        expect(deepLinked.FilterValues['priority']).toBe('Low');
        expect(deepLinked.UrgencyFilter).toBe('blocked');
        expect(deepLinked.SearchText).toBe('url-only');
        expect(setSettingSpy).not.toHaveBeenCalled();
    });

    it('TasksDashboardPageComponent hydrates filters/rail/view/category, prunes stale IDs, honors URL overrides, persists changes, and flushes on destroy', async () => {
        settingsStore.set(
            TASKS_USER_PREF_KEYS.AllWork,
            SerializeAllWorkPreferences({
                ViewMode: 'list',
                RailCollapsed: true,
                SelectedCategoryID: VALID_UUID_1,
                SearchText: 'roadmap',
                Assignee: '__me__',
                DueDate: 'today',
                OrganizationID: VALID_UUID_2,
                Status: 'Blocked',
                Priority: 'High',
                TypeID: VALID_UUID_3,
                OnlyPendingSuggestions: true,
                ActiveSavedViewID: null,
            }),
        );

        const page = createInInjector(() => new TasksDashboardPageComponent());
        page.Provider = { Roles: [], Entities: [] } as Partial<IMetadataProvider> as IMetadataProvider;
        vi.spyOn(page, 'LoadKPIs').mockResolvedValue();
        vi.spyOn(page, 'LoadWbsTasks').mockResolvedValue();
        vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue();
        vi.spyOn(TasksEngineBase.Instance, 'GetOrLoadAllPeople').mockResolvedValue([]);
        vi.spyOn(TasksEngineBase.Instance, 'GetOrLoadActiveOrganizations').mockResolvedValue([
            { ID: VALID_UUID_2, Name: 'Acme', LinkedCompanyID: null },
        ]);

        await page.ngOnInit();
        expect(page.ViewMode).toBe('list');
        expect(page.RailCollapsed).toBe(true);
        expect(page.SelectedCategoryID).toBe(VALID_UUID_1);
        expect(page.SearchText).toBe('roadmap');
        expect(page.AssigneeFilterValue).toBe('__me__');
        expect(page.DueDateFilterValue).toBe('today');
        expect(page.OrganizationFilterValue).toBe(VALID_UUID_2);
        expect(page.StatusFilterValue).toBe('Blocked');
        expect(page.PriorityFilterValue).toBe('High');
        expect(page.TypeFilterValue).toBe(VALID_UUID_3);
        expect(page.OnlyPendingSuggestions).toBe(true);

        // User edits persist
        page.OnSearchTextChange('release');
        page.OnFilterValuesChange({ ...page.FilterValues, status: 'InProgress', priority: 'Critical' });
        page.OnRailCollapsedChange(false);
        page.OnPendingSuggestionsChanged(false);

        const persisted = ParseAllWorkPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.AllWork));
        expect(persisted.SearchText).toBe('release');
        expect(persisted.Status).toBe('InProgress');
        expect(persisted.Priority).toBe('Critical');
        expect(persisted.RailCollapsed).toBe(false);
        expect(persisted.OnlyPendingSuggestions).toBe(false);

        page.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();

        // URL query param precedence on initial load
        const deepLinked = createInInjector(() => new TasksDashboardPageComponent());
        deepLinked.Provider = { Roles: [], Entities: [] } as Partial<IMetadataProvider> as IMetadataProvider;
        deepLinked.InitialQueryParams = { view: 'kanban', status: 'Open', search: 'from-url' };
        vi.spyOn(deepLinked, 'LoadKPIs').mockResolvedValue();
        vi.spyOn(deepLinked, 'LoadWbsTasks').mockResolvedValue();
        await deepLinked.ngOnInit();

        expect(deepLinked.ViewMode).toBe('kanban');
        expect(deepLinked.StatusFilterValue).toBe('Open');
        expect(deepLinked.SearchText).toBe('from-url');
    });

    it('MyTimeComponent hydrates viewMode, honors URL param precedence, persists changes, and flushes on destroy', () => {
        settingsStore.set(TASKS_USER_PREF_KEYS.MyTime, SerializeMyTimePreferences({ ViewMode: 'period' }));

        const comp = createInInjector(() => new MyTimeComponent());
        vi.spyOn(comp, 'Refresh').mockResolvedValue();
        comp.ngOnInit();
        expect(comp.viewMode).toBe('period');

        comp.setViewMode('week');
        expect(ParseMyTimePreferences(settingsStore.get(TASKS_USER_PREF_KEYS.MyTime)).ViewMode).toBe('week');

        comp.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();

        // URL query param wins over saved pref
        const deepLinked = createInInjector(() => new MyTimeComponent());
        vi.spyOn(deepLinked, 'Refresh').mockResolvedValue();
        deepLinked.InitialQueryParams = { view: 'period' };
        deepLinked.ngOnInit();
        expect(deepLinked.viewMode).toBe('period');
    });

    it('ApprovalsPageComponent and ApprovalInboxComponent hydrate/persist tab, search, sort, grouping, and respect URL params', async () => {
        settingsStore.set(
            APPROVAL_INBOX_PREFS_SETTING,
            SerializeApprovalInboxPreferences({
                groupByOrganization: false,
                collapsedOrgKeys: ['org-a'],
                sortBy: 'priority',
                activeTab: 'decided',
                searchText: 'vendor',
            }),
        );

        const page = createInInjector(() => new ApprovalsPageComponent());
        await page.ngOnInit();
        expect(page.ActiveTab).toBe('decided');
        expect(page.SearchText).toBe('vendor');
        expect(page.SortBy).toBe('priority');
        expect(page.GroupByOrganization).toBe(false);

        page.OnTabChange('pending');
        page.OnSearchChange('payroll');
        expect(ParseApprovalInboxPreferences(settingsStore.get(APPROVAL_INBOX_PREFS_SETTING))).toMatchObject({
            activeTab: 'pending',
            searchText: 'payroll',
        });

        // ApprovalInboxComponent preserves activeTab when persisting its own search/sort changes
        const inbox = createInInjector(() => new ApprovalInboxComponent());
        inbox.ngOnInit();
        inbox.OnSearchChange('wire');
        expect(ParseApprovalInboxPreferences(settingsStore.get(APPROVAL_INBOX_PREFS_SETTING))).toMatchObject({
            activeTab: 'pending',
            searchText: 'wire',
        });

        // URL query params override saved prefs on initial load
        const deepLinked = createInInjector(() => new ApprovalsPageComponent());
        deepLinked.InitialQueryParams = { tab: 'decided', sort: 'latency', groupByOrg: 'true', search: 'url-q' };
        await deepLinked.ngOnInit();
        expect(deepLinked.ActiveTab).toBe('decided');
        expect(deepLinked.SortBy).toBe('latency');
        expect(deepLinked.GroupByOrganization).toBe(true);
        expect(deepLinked.SearchText).toBe('url-q');

        page.ngOnDestroy();
        inbox.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('TemplatesPageComponent hydrates search, honors URL query param, persists changes, and flushes on destroy', () => {
        settingsStore.set(TASKS_USER_PREF_KEYS.Templates, SerializeTemplatesPreferences({ SearchText: 'release' }));

        const page = createInInjector(() => new TemplatesPageComponent());
        vi.spyOn(page, 'LoadTemplates').mockResolvedValue();
        page.ngOnInit();
        expect(page.SearchText).toBe('release');

        page.OnSearchTextChange('quarterly');
        expect(ParseTemplatesPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.Templates)).SearchText).toBe('quarterly');

        const deepLinked = createInInjector(() => new TemplatesPageComponent());
        vi.spyOn(deepLinked, 'LoadTemplates').mockResolvedValue();
        deepLinked.InitialQueryParams = { search: 'from-url' };
        deepLinked.ngOnInit();
        expect(deepLinked.SearchText).toBe('from-url');

        page.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('MyMeetingsPageComponent, MeetingsPageComponent, and MeetingSeriesPageComponent hydrate/persist prefs, prune stale typeId, and honor URL params', async () => {
        // My Meetings
        settingsStore.set(TASKS_USER_PREF_KEYS.MyMeetings, SerializeMyMeetingsPreferences({ Range: 'past' }));
        const myMeetings = createInInjector(() => new MyMeetingsPageComponent());
        await myMeetings.ngOnInit();
        expect(meetingDataLoadMeetingRowsMock).toHaveBeenCalledWith(expect.objectContaining({ mine: true, order: 'desc' }));
        myMeetings.ApplyQueryParams({ range: 'upcoming' });
        expect(meetingDataLoadMeetingRowsMock).toHaveBeenLastCalledWith(expect.objectContaining({ mine: true, order: 'asc' }));
        myMeetings.ngOnDestroy();

        // Meetings (including stale TypeID pruning after LoadTypes)
        settingsStore.set(
            TASKS_USER_PREF_KEYS.Meetings,
            SerializeMeetingsPreferences({
                Search: 'exec',
                TypeID: VALID_UUID_4, // stale: not in LoadTypes result below
                Status: 'Completed',
                When: 'past',
            }),
        );
        meetingDataLoadTypesMock.mockResolvedValue([{ id: VALID_UUID_1, name: '1:1' }]);
        const meetings = createInInjector(() => new MeetingsPageComponent());
        await meetings.ngOnInit();
        expect(meetingDataLoadMeetingRowsMock).toHaveBeenLastCalledWith(
            expect.objectContaining({ mine: false, order: 'desc' }),
        );
        // Stale typeId was pruned so filter does not contain VALID_UUID_4
        const lastCallArg = meetingDataLoadMeetingRowsMock.mock.calls.at(-1)?.[0] as { extraFilter?: string } | undefined;
        expect(lastCallArg?.extraFilter ?? '').not.toContain(VALID_UUID_4);
        meetings.ngOnDestroy();

        // Meetings URL override
        const meetingsDeepLink = createInInjector(() => new MeetingsPageComponent());
        meetingsDeepLink.InitialQueryParams = { when: 'upcoming', status: 'Scheduled', type: VALID_UUID_1 };
        await meetingsDeepLink.ngOnInit();
        const deepCallArg = meetingDataLoadMeetingRowsMock.mock.calls.at(-1)?.[0] as { extraFilter?: string; order?: string } | undefined;
        expect(deepCallArg?.order).toBe('asc');
        expect(deepCallArg?.extraFilter).toContain(VALID_UUID_1);

        // Meeting Series
        settingsStore.set(TASKS_USER_PREF_KEYS.MeetingSeries, SerializeMeetingSeriesPreferences({ Status: 'all' }));
        const series = createInInjector(() => new MeetingSeriesPageComponent());
        await series.ngOnInit();
        expect(meetingDataLoadSeriesMock).toHaveBeenCalledWith('');
        series.ApplyQueryParams({ status: 'Active' });
        expect(meetingDataLoadSeriesMock).toHaveBeenLastCalledWith("Status = 'Active'");
        series.ngOnDestroy();

        expect(flushSpy).toHaveBeenCalled();
    });

    it('ChiefOfStaffWorkReportsResource hydrates prefs when URL is empty, honors URL overrides, persists tab/status/search/docView, and flushes on destroy', async () => {
        settingsStore.set(
            TASKS_USER_PREF_KEYS.WorkReports,
            SerializeWorkReportsPreferences({
                ActiveTab: 'team',
                StatusFilter: 'Submitted',
                SearchText: 'q4',
                DocumentViewMode: 'body',
            }),
        );

        const resource = createInInjector(() => new ChiefOfStaffWorkReportsResource());
        vi.spyOn(resource, 'Load').mockResolvedValue();
        await resource.ngOnInit();

        expect(resource.ActiveTab).toBe('team');
        expect(resource.StatusFilter).toBe('Submitted');
        expect(resource.SearchText).toBe('q4');
        expect(resource.DocumentViewMode).toBe('body');

        resource.SwitchTab('mine');
        resource.OnStatusFilterChange('Draft');
        resource.OnSearchChange('sprint');
        resource.SetDocumentViewMode('artifact');

        expect(ParseWorkReportsPreferences(settingsStore.get(TASKS_USER_PREF_KEYS.WorkReports))).toEqual({
            ActiveTab: 'mine',
            StatusFilter: 'Draft',
            SearchText: 'sprint',
            DocumentViewMode: 'artifact',
        });
        expect(settingsStore.get(TASKS_USER_PREF_KEYS.WorkReportsLegacyDocumentView)).toBe('artifact');

        resource.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();

        // Explicit URL params override saved prefs on initial mount
        const deepLinked = createInInjector(() => new ChiefOfStaffWorkReportsResource());
        vi.spyOn(deepLinked, 'Load').mockResolvedValue();
        Object.defineProperty(deepLinked, 'GetQueryParams', {
            value: () => ({ tab: 'team', status: 'Reviewed', search: 'url-report' }),
        });
        await deepLinked.ngOnInit();

        expect(deepLinked.ActiveTab).toBe('team');
        expect(deepLinked.StatusFilter).toBe('Reviewed');
        expect(deepLinked.SearchText).toBe('url-report');
    });

    it('TaskGanttComponent hydrates and persists HighlightCriticalPath in UserInfoEngine', () => {
        settingsStore.set(
            TASKS_GANTT_PREF_SETTING,
            SerializeTasksGanttPref({ ...DefaultTasksGanttPref(), highlightCriticalPath: true }),
        );
        const gantt = createInInjector(() => new TaskGanttComponent());
        gantt.Tasks = [];
        gantt.ngOnInit();
        expect(gantt.HighlightCriticalPath).toBe(true);

        gantt.ToggleCriticalPath();
        expect(gantt.HighlightCriticalPath).toBe(false);
        expect(ParseTasksGanttPref(settingsStore.get(TASKS_GANTT_PREF_SETTING)).highlightCriticalPath).toBe(false);

        gantt.ngOnDestroy();
        expect(flushSpy).toHaveBeenCalled();
    });

    it('static guard: enforces zero localStorage/sessionStorage, zero any, zero BaseEntity.Get/Set, and OnPush across all touched preference and tab files', () => {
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
            // Strip comment lines before checking storage keywords so doc comments saying "never localStorage" don't false-positive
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
        expect(getSettingSpy).toBeDefined();
    });
});
