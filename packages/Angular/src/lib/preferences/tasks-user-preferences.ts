import { IsValidUUID } from '@memberjunction/global';
import type {
    TaskDueDateFilterKey,
    WorkReportStatusFilter,
    WorkReportTabMode,
} from '@mj-biz-apps/tasks-core';
import type {
    MeetingStatus,
    TaskPriorityValue,
    TaskStatusValue,
    TaskUrgencyFilterKey,
} from '@mj-biz-apps/tasks-ng-widgets';
import {
    APPROVAL_INBOX_PREFS_SETTING,
    type ApprovalInboxPreferences,
    type ApprovalInboxSortMode,
    type ApprovalInboxTabMode,
} from '../components/approval-inbox/approval-inbox-grouping';
import type { TaskViewMode } from '../components/task-panel/task-panel.component';

/**
 * Canonical `UserInfoEngine` (`MJ: User Settings`) keys for BizApps Tasks & Meetings tabs.
 * Legacy keys are retained for read-backwards-compatibility and dual-write parity.
 */
export const TASKS_USER_PREF_KEYS = {
    MyWork: 'mj.tasks.myWork.prefs.v1',
    MyWorkLegacyViewMode: 'mj.tasks.myTasksViewMode.v1',
    AllWork: 'mj.tasks.allWork.prefs.v1',
    AllWorkLegacyViewMode: 'mj.tasks.dashboardViewMode.v1',
    AllWorkLegacyRailCollapsed: 'mj.tasks.categoryRailCollapsed.v1',
    MyTime: 'mj.tasks.myTime.prefs.v1',
    Approvals: APPROVAL_INBOX_PREFS_SETTING,
    Templates: 'mj.tasks.templates.prefs.v1',
    MyMeetings: 'mj.tasks.myMeetings.prefs.v1',
    Meetings: 'mj.tasks.meetings.prefs.v1',
    MeetingSeries: 'mj.tasks.meetingSeries.prefs.v1',
    WorkReports: 'mj.tasks.cosWorkReports.prefs.v1',
    WorkReportsLegacyDocumentView: 'mj.tasks.cosWorkReports.viewMode.v1',
} as const;

export type MyWorkViewModePref = 'list' | 'wbs';
export type MyWorkShowCompletedPref = 'hide' | 'show';
export type MyWorkHorizonKey = 'blocked' | 'coming-up' | 'completed';
export type AllWorkStatusFilter = Exclude<TaskStatusValue, 'Cancelled'>;
export type MyTimeViewModePref = 'week' | 'period';
export type MyMeetingsRangePref = 'upcoming' | 'past';
export type MeetingsStatusFilterPref = 'open' | MeetingStatus | 'all';
export type MeetingsWhenFilterPref = 'upcoming' | 'past' | 'all';
export type MeetingSeriesStatusFilterPref = 'Active' | 'all';
export type WorkReportsDocumentViewModePref = 'artifact' | 'body';

export interface MyWorkPreferences {
    ViewMode: MyWorkViewModePref;
    Priority: TaskPriorityValue | null;
    ShowCompleted: MyWorkShowCompletedPref;
    UrgencyFilter: TaskUrgencyFilterKey;
    SearchText: string;
    HorizonOpenState: Partial<Record<MyWorkHorizonKey, boolean>>;
}

export interface AllWorkPreferences {
    ViewMode: TaskViewMode;
    RailCollapsed: boolean;
    SelectedCategoryID: string | null;
    SearchText: string;
    Assignee: string | null;
    DueDate: TaskDueDateFilterKey | null;
    OrganizationID: string | null;
    Status: AllWorkStatusFilter | null;
    Priority: TaskPriorityValue | null;
    TypeID: string | null;
    OnlyPendingSuggestions: boolean;
    ActiveSavedViewID: string | null;
}

export interface MyTimePreferences {
    ViewMode: MyTimeViewModePref;
}

export interface TemplatesPreferences {
    SearchText: string;
}

export interface MyMeetingsPreferences {
    Range: MyMeetingsRangePref;
}

export interface MeetingsPreferences {
    Search: string;
    TypeID: string | null;
    Status: MeetingsStatusFilterPref;
    When: MeetingsWhenFilterPref;
}

export interface MeetingSeriesPreferences {
    Status: MeetingSeriesStatusFilterPref;
}

export interface WorkReportsPreferences {
    ActiveTab: WorkReportTabMode;
    StatusFilter: WorkReportStatusFilter;
    SearchText: string;
    DocumentViewMode: WorkReportsDocumentViewModePref;
}

export interface QueryParamResolution<T> {
    Prefs: T;
    HasUrlOverrides: boolean;
}

// ============================================================================
// Runtime validation sets & helpers
// ============================================================================

const MY_WORK_VIEW_MODES: ReadonlySet<string> = new Set<MyWorkViewModePref>(['list', 'wbs']);
const MY_WORK_SHOW_COMPLETED: ReadonlySet<string> = new Set<MyWorkShowCompletedPref>(['hide', 'show']);
const MY_WORK_HORIZON_KEYS: readonly MyWorkHorizonKey[] = ['blocked', 'coming-up', 'completed'];
const URGENCY_FILTERS: ReadonlySet<string> = new Set<TaskUrgencyFilterKey>(['', 'overdue', 'blocked', 'approvals', 'sla']);
const PRIORITIES: ReadonlySet<string> = new Set<TaskPriorityValue>(['Critical', 'High', 'Medium', 'Low']);
const ALL_WORK_VIEW_MODES: ReadonlySet<string> = new Set<TaskViewMode>(['wbs', 'list', 'kanban', 'gantt']);
const ALL_WORK_STATUSES: ReadonlySet<string> = new Set<AllWorkStatusFilter>(['Open', 'InProgress', 'Blocked', 'Completed']);
const DUE_DATE_FILTERS: ReadonlySet<string> = new Set<TaskDueDateFilterKey>(['overdue', 'today', 'week', 'month', 'none']);
const MY_TIME_VIEW_MODES: ReadonlySet<string> = new Set<MyTimeViewModePref>(['week', 'period']);
const APPROVAL_TABS: ReadonlySet<string> = new Set<ApprovalInboxTabMode>(['pending', 'decided']);
const APPROVAL_SORTS: ReadonlySet<string> = new Set<ApprovalInboxSortMode>(['due', 'latency', 'priority']);
const MY_MEETINGS_RANGES: ReadonlySet<string> = new Set<MyMeetingsRangePref>(['upcoming', 'past']);
const MEETINGS_STATUSES: ReadonlySet<string> = new Set<MeetingsStatusFilterPref>([
    'open',
    'Draft',
    'Scheduled',
    'InProgress',
    'Completed',
    'Cancelled',
    'Postponed',
    'all',
]);
const MEETINGS_WHEN_VALUES: ReadonlySet<string> = new Set<MeetingsWhenFilterPref>(['upcoming', 'past', 'all']);
const MEETING_SERIES_STATUSES: ReadonlySet<string> = new Set<MeetingSeriesStatusFilterPref>(['Active', 'all']);
const WORK_REPORT_TABS: ReadonlySet<string> = new Set<WorkReportTabMode>(['mine', 'team']);
const WORK_REPORT_STATUSES: ReadonlySet<string> = new Set<WorkReportStatusFilter>(['all', 'Draft', 'Submitted', 'Reviewed']);
const WORK_REPORT_DOC_MODES: ReadonlySet<string> = new Set<WorkReportsDocumentViewModePref>(['artifact', 'body']);

function parseJsonObject<T extends object>(raw: string | null | undefined): Partial<T> | null {
    if (!raw || typeof raw !== 'string') return null;
    try {
        const parsed = JSON.parse(raw) as Partial<T> | null;
        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
            return null;
        }
        return parsed;
    } catch {
        return null;
    }
}

function sanitizeSearch(value: string | null | undefined): string {
    return typeof value === 'string' ? value : '';
}

function sanitizeUuidOrNull(value: string | null | undefined): string | null {
    if (typeof value !== 'string') return null;
    const trimmed = value.trim();
    return IsValidUUID(trimmed) ? trimmed : null;
}

function sanitizeAssigneeFilter(value: string | null | undefined): string | null {
    if (typeof value !== 'string') return null;
    const trimmed = value.trim();
    if (trimmed === '__me__' || trimmed === '__unassigned__') return trimmed;
    if (trimmed.startsWith('person:') && IsValidUUID(trimmed.slice('person:'.length))) return trimmed;
    if (trimmed.startsWith('role:') && IsValidUUID(trimmed.slice('role:'.length))) return trimmed;
    return null;
}

function sanitizeOrganizationFilter(value: string | null | undefined): string | null {
    if (typeof value !== 'string') return null;
    const trimmed = value.trim();
    if (trimmed === '__none__') return '__none__';
    return IsValidUUID(trimmed) ? trimmed : null;
}

function parseQueryBoolean(raw: string | undefined): boolean | null {
    if (raw === undefined) return null;
    const lower = raw.trim().toLowerCase();
    if (lower === 'true' || lower === '1') return true;
    if (lower === 'false' || lower === '0') return false;
    return null;
}

function sanitizeHorizonOpenState(
    raw: Partial<Record<string, boolean>> | null | undefined,
): Partial<Record<MyWorkHorizonKey, boolean>> {
    const out: Partial<Record<MyWorkHorizonKey, boolean>> = {};
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return out;
    for (const key of MY_WORK_HORIZON_KEYS) {
        const val = raw[key];
        if (typeof val === 'boolean') {
            out[key] = val;
        }
    }
    return out;
}

// ============================================================================
// 1. My Work Preferences
// ============================================================================

export function DefaultMyWorkPreferences(): MyWorkPreferences {
    return {
        ViewMode: 'list',
        Priority: null,
        ShowCompleted: 'hide',
        UrgencyFilter: '',
        SearchText: '',
        HorizonOpenState: {},
    };
}

export function ParseMyWorkPreferences(
    raw: string | null | undefined,
    legacyViewModeRaw?: string | null,
): MyWorkPreferences {
    const defaults = DefaultMyWorkPreferences();
    if (typeof legacyViewModeRaw === 'string' && MY_WORK_VIEW_MODES.has(legacyViewModeRaw)) {
        defaults.ViewMode = legacyViewModeRaw as MyWorkViewModePref;
    }
    const parsed = parseJsonObject<MyWorkPreferences>(raw);
    if (!parsed) return defaults;

    return {
        ViewMode:
            typeof parsed.ViewMode === 'string' && MY_WORK_VIEW_MODES.has(parsed.ViewMode)
                ? (parsed.ViewMode as MyWorkViewModePref)
                : defaults.ViewMode,
        Priority:
            typeof parsed.Priority === 'string' && PRIORITIES.has(parsed.Priority)
                ? (parsed.Priority as TaskPriorityValue)
                : null,
        ShowCompleted:
            typeof parsed.ShowCompleted === 'string' && MY_WORK_SHOW_COMPLETED.has(parsed.ShowCompleted)
                ? (parsed.ShowCompleted as MyWorkShowCompletedPref)
                : defaults.ShowCompleted,
        UrgencyFilter:
            typeof parsed.UrgencyFilter === 'string' && URGENCY_FILTERS.has(parsed.UrgencyFilter)
                ? (parsed.UrgencyFilter as TaskUrgencyFilterKey)
                : defaults.UrgencyFilter,
        SearchText: sanitizeSearch(parsed.SearchText),
        HorizonOpenState: sanitizeHorizonOpenState(parsed.HorizonOpenState),
    };
}

export function SerializeMyWorkPreferences(prefs: MyWorkPreferences): string {
    const normalized: MyWorkPreferences = {
        ViewMode: MY_WORK_VIEW_MODES.has(prefs.ViewMode) ? prefs.ViewMode : 'list',
        Priority: prefs.Priority && PRIORITIES.has(prefs.Priority) ? prefs.Priority : null,
        ShowCompleted: MY_WORK_SHOW_COMPLETED.has(prefs.ShowCompleted) ? prefs.ShowCompleted : 'hide',
        UrgencyFilter: URGENCY_FILTERS.has(prefs.UrgencyFilter) ? prefs.UrgencyFilter : '',
        SearchText: sanitizeSearch(prefs.SearchText),
        HorizonOpenState: sanitizeHorizonOpenState(prefs.HorizonOpenState),
    };
    return JSON.stringify(normalized);
}

export function ApplyMyWorkQueryParams(
    base: MyWorkPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<MyWorkPreferences> {
    if (!params) return { Prefs: { ...base, HorizonOpenState: { ...base.HorizonOpenState } }, HasUrlOverrides: false };
    const next: MyWorkPreferences = { ...base, HorizonOpenState: { ...base.HorizonOpenState } };
    let overridden = false;

    if ('view' in params && MY_WORK_VIEW_MODES.has(params['view'])) {
        next.ViewMode = params['view'] as MyWorkViewModePref;
        overridden = true;
    }
    if ('priority' in params) {
        const raw = params['priority'].trim();
        if (raw === '' || raw.toLowerCase() === 'all') {
            next.Priority = null;
            overridden = true;
        } else if (PRIORITIES.has(raw)) {
            next.Priority = raw as TaskPriorityValue;
            overridden = true;
        }
    }
    if ('showCompleted' in params) {
        const raw = params['showCompleted'].trim().toLowerCase();
        if (raw === 'show' || raw === 'true' || raw === '1') {
            next.ShowCompleted = 'show';
            overridden = true;
        } else if (raw === 'hide' || raw === 'false' || raw === '0') {
            next.ShowCompleted = 'hide';
            overridden = true;
        }
    }
    if ('urgency' in params) {
        const raw = params['urgency'].trim();
        if (URGENCY_FILTERS.has(raw)) {
            next.UrgencyFilter = raw as TaskUrgencyFilterKey;
            overridden = true;
        }
    }
    if ('search' in params) {
        next.SearchText = sanitizeSearch(params['search']);
        overridden = true;
    }
    return { Prefs: next, HasUrlOverrides: overridden };
}

// ============================================================================
// 2. All Work (Tasks Dashboard) Preferences
// ============================================================================

export function DefaultAllWorkPreferences(): AllWorkPreferences {
    return {
        ViewMode: 'wbs',
        RailCollapsed: false,
        SelectedCategoryID: null,
        SearchText: '',
        Assignee: null,
        DueDate: null,
        OrganizationID: null,
        Status: null,
        Priority: null,
        TypeID: null,
        OnlyPendingSuggestions: false,
        ActiveSavedViewID: null,
    };
}

export function ParseAllWorkPreferences(
    raw: string | null | undefined,
    legacyViewModeRaw?: string | null,
    legacyRailCollapsedRaw?: string | null,
): AllWorkPreferences {
    const defaults = DefaultAllWorkPreferences();
    if (typeof legacyViewModeRaw === 'string' && ALL_WORK_VIEW_MODES.has(legacyViewModeRaw)) {
        defaults.ViewMode = legacyViewModeRaw as TaskViewMode;
    }
    if (legacyRailCollapsedRaw === 'true') {
        defaults.RailCollapsed = true;
    } else if (legacyRailCollapsedRaw === 'false') {
        defaults.RailCollapsed = false;
    }

    const parsed = parseJsonObject<AllWorkPreferences>(raw);
    if (!parsed) return defaults;

    const activeSavedViewId =
        typeof parsed.ActiveSavedViewID === 'string' && parsed.ActiveSavedViewID.trim().length > 0
            ? parsed.ActiveSavedViewID.trim()
            : null;

    return {
        ViewMode:
            typeof parsed.ViewMode === 'string' && ALL_WORK_VIEW_MODES.has(parsed.ViewMode)
                ? (parsed.ViewMode as TaskViewMode)
                : defaults.ViewMode,
        RailCollapsed:
            typeof parsed.RailCollapsed === 'boolean' ? parsed.RailCollapsed : defaults.RailCollapsed,
        SelectedCategoryID: sanitizeUuidOrNull(parsed.SelectedCategoryID),
        SearchText: sanitizeSearch(parsed.SearchText),
        Assignee: sanitizeAssigneeFilter(parsed.Assignee),
        DueDate:
            typeof parsed.DueDate === 'string' && DUE_DATE_FILTERS.has(parsed.DueDate)
                ? (parsed.DueDate as TaskDueDateFilterKey)
                : null,
        OrganizationID: sanitizeOrganizationFilter(parsed.OrganizationID),
        Status:
            typeof parsed.Status === 'string' && ALL_WORK_STATUSES.has(parsed.Status)
                ? (parsed.Status as AllWorkStatusFilter)
                : null,
        Priority:
            typeof parsed.Priority === 'string' && PRIORITIES.has(parsed.Priority)
                ? (parsed.Priority as TaskPriorityValue)
                : null,
        TypeID: sanitizeUuidOrNull(parsed.TypeID),
        OnlyPendingSuggestions:
            typeof parsed.OnlyPendingSuggestions === 'boolean' ? parsed.OnlyPendingSuggestions : false,
        ActiveSavedViewID: activeSavedViewId,
    };
}

export function SerializeAllWorkPreferences(prefs: AllWorkPreferences): string {
    const normalized: AllWorkPreferences = {
        ViewMode: ALL_WORK_VIEW_MODES.has(prefs.ViewMode) ? prefs.ViewMode : 'wbs',
        RailCollapsed: Boolean(prefs.RailCollapsed),
        SelectedCategoryID: sanitizeUuidOrNull(prefs.SelectedCategoryID),
        SearchText: sanitizeSearch(prefs.SearchText),
        Assignee: sanitizeAssigneeFilter(prefs.Assignee),
        DueDate: prefs.DueDate && DUE_DATE_FILTERS.has(prefs.DueDate) ? prefs.DueDate : null,
        OrganizationID: sanitizeOrganizationFilter(prefs.OrganizationID),
        Status: prefs.Status && ALL_WORK_STATUSES.has(prefs.Status) ? prefs.Status : null,
        Priority: prefs.Priority && PRIORITIES.has(prefs.Priority) ? prefs.Priority : null,
        TypeID: sanitizeUuidOrNull(prefs.TypeID),
        OnlyPendingSuggestions: Boolean(prefs.OnlyPendingSuggestions),
        ActiveSavedViewID:
            typeof prefs.ActiveSavedViewID === 'string' && prefs.ActiveSavedViewID.trim().length > 0
                ? prefs.ActiveSavedViewID.trim()
                : null,
    };
    return JSON.stringify(normalized);
}

export function ApplyAllWorkQueryParams(
    base: AllWorkPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<AllWorkPreferences> {
    if (!params) return { Prefs: { ...base }, HasUrlOverrides: false };
    const next: AllWorkPreferences = { ...base };
    let overridden = false;

    if ('view' in params && ALL_WORK_VIEW_MODES.has(params['view'])) {
        next.ViewMode = params['view'] as TaskViewMode;
        overridden = true;
    }
    if ('category' in params) {
        const raw = params['category'].trim();
        if (raw === '' || raw === '__all__') {
            next.SelectedCategoryID = null;
            overridden = true;
        } else if (IsValidUUID(raw)) {
            next.SelectedCategoryID = raw;
            overridden = true;
        }
    }
    if ('search' in params) {
        next.SearchText = sanitizeSearch(params['search']);
        overridden = true;
    }
    if ('assignee' in params) {
        const raw = params['assignee'].trim();
        const sanitized = raw === '' ? null : sanitizeAssigneeFilter(raw);
        if (raw === '' || sanitized !== null) {
            next.Assignee = sanitized;
            overridden = true;
        }
    }
    if ('dueDate' in params) {
        const raw = params['dueDate'].trim();
        if (raw === '') {
            next.DueDate = null;
            overridden = true;
        } else if (DUE_DATE_FILTERS.has(raw)) {
            next.DueDate = raw as TaskDueDateFilterKey;
            overridden = true;
        }
    }
    if ('org' in params) {
        const raw = params['org'].trim();
        const sanitized = raw === '' ? null : sanitizeOrganizationFilter(raw);
        if (raw === '' || sanitized !== null) {
            next.OrganizationID = sanitized;
            overridden = true;
        }
    }
    if ('status' in params) {
        const raw = params['status'].trim();
        if (raw === '') {
            next.Status = null;
            overridden = true;
        } else if (ALL_WORK_STATUSES.has(raw)) {
            next.Status = raw as AllWorkStatusFilter;
            overridden = true;
        }
    }
    if ('priority' in params) {
        const raw = params['priority'].trim();
        if (raw === '') {
            next.Priority = null;
            overridden = true;
        } else if (PRIORITIES.has(raw)) {
            next.Priority = raw as TaskPriorityValue;
            overridden = true;
        }
    }
    if ('type' in params) {
        const raw = params['type'].trim();
        if (raw === '') {
            next.TypeID = null;
            overridden = true;
        } else if (IsValidUUID(raw)) {
            next.TypeID = raw;
            overridden = true;
        }
    }
    if ('suggestions' in params) {
        const parsedBool = parseQueryBoolean(params['suggestions']);
        if (parsedBool !== null) {
            next.OnlyPendingSuggestions = parsedBool;
            overridden = true;
        }
    }
    if (overridden) {
        next.ActiveSavedViewID = null;
    }
    return { Prefs: next, HasUrlOverrides: overridden };
}

// ============================================================================
// 3. My Time Preferences
// ============================================================================

export function DefaultMyTimePreferences(): MyTimePreferences {
    return { ViewMode: 'week' };
}

export function ParseMyTimePreferences(raw: string | null | undefined): MyTimePreferences {
    const defaults = DefaultMyTimePreferences();
    if (typeof raw === 'string' && MY_TIME_VIEW_MODES.has(raw)) {
        return { ViewMode: raw as MyTimeViewModePref };
    }
    const parsed = parseJsonObject<MyTimePreferences>(raw);
    if (!parsed) return defaults;
    return {
        ViewMode:
            typeof parsed.ViewMode === 'string' && MY_TIME_VIEW_MODES.has(parsed.ViewMode)
                ? (parsed.ViewMode as MyTimeViewModePref)
                : defaults.ViewMode,
    };
}

export function SerializeMyTimePreferences(prefs: MyTimePreferences): string {
    return JSON.stringify({
        ViewMode: MY_TIME_VIEW_MODES.has(prefs.ViewMode) ? prefs.ViewMode : 'week',
    });
}

export function ApplyMyTimeQueryParams(
    base: MyTimePreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<MyTimePreferences> {
    if (!params) return { Prefs: { ...base }, HasUrlOverrides: false };
    if ('view' in params && MY_TIME_VIEW_MODES.has(params['view'])) {
        return { Prefs: { ViewMode: params['view'] as MyTimeViewModePref }, HasUrlOverrides: true };
    }
    return { Prefs: { ...base }, HasUrlOverrides: false };
}

// ============================================================================
// 4. Approvals Query Param Overlay (extends ApprovalInboxPreferences)
// ============================================================================

export function ApplyApprovalsQueryParams(
    base: ApprovalInboxPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<ApprovalInboxPreferences> {
    const next: ApprovalInboxPreferences = {
        ...base,
        collapsedOrgKeys: [...base.collapsedOrgKeys],
    };
    if (!params) return { Prefs: next, HasUrlOverrides: false };
    let overridden = false;

    if ('tab' in params && APPROVAL_TABS.has(params['tab'])) {
        next.activeTab = params['tab'] as ApprovalInboxTabMode;
        overridden = true;
    }
    if ('sort' in params && APPROVAL_SORTS.has(params['sort'])) {
        next.sortBy = params['sort'] as ApprovalInboxSortMode;
        overridden = true;
    }
    if ('groupByOrg' in params) {
        const parsedBool = parseQueryBoolean(params['groupByOrg']);
        if (parsedBool !== null) {
            next.groupByOrganization = parsedBool;
            overridden = true;
        }
    }
    if ('search' in params) {
        next.searchText = sanitizeSearch(params['search']);
        overridden = true;
    }
    return { Prefs: next, HasUrlOverrides: overridden };
}

// ============================================================================
// 5. Templates Preferences
// ============================================================================

export function DefaultTemplatesPreferences(): TemplatesPreferences {
    return { SearchText: '' };
}

export function ParseTemplatesPreferences(raw: string | null | undefined): TemplatesPreferences {
    const parsed = parseJsonObject<TemplatesPreferences>(raw);
    if (!parsed) return DefaultTemplatesPreferences();
    return { SearchText: sanitizeSearch(parsed.SearchText) };
}

export function SerializeTemplatesPreferences(prefs: TemplatesPreferences): string {
    return JSON.stringify({ SearchText: sanitizeSearch(prefs.SearchText) });
}

export function ApplyTemplatesQueryParams(
    base: TemplatesPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<TemplatesPreferences> {
    if (!params || !('search' in params)) {
        return { Prefs: { ...base }, HasUrlOverrides: false };
    }
    return { Prefs: { SearchText: sanitizeSearch(params['search']) }, HasUrlOverrides: true };
}

// ============================================================================
// 6. My Meetings Preferences
// ============================================================================

export function DefaultMyMeetingsPreferences(): MyMeetingsPreferences {
    return { Range: 'upcoming' };
}

export function ParseMyMeetingsPreferences(raw: string | null | undefined): MyMeetingsPreferences {
    const defaults = DefaultMyMeetingsPreferences();
    const parsed = parseJsonObject<MyMeetingsPreferences>(raw);
    if (!parsed) return defaults;
    return {
        Range:
            typeof parsed.Range === 'string' && MY_MEETINGS_RANGES.has(parsed.Range)
                ? (parsed.Range as MyMeetingsRangePref)
                : defaults.Range,
    };
}

export function SerializeMyMeetingsPreferences(prefs: MyMeetingsPreferences): string {
    return JSON.stringify({
        Range: MY_MEETINGS_RANGES.has(prefs.Range) ? prefs.Range : 'upcoming',
    });
}

export function ApplyMyMeetingsQueryParams(
    base: MyMeetingsPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<MyMeetingsPreferences> {
    if (!params) return { Prefs: { ...base }, HasUrlOverrides: false };
    if ('range' in params && MY_MEETINGS_RANGES.has(params['range'])) {
        return { Prefs: { Range: params['range'] as MyMeetingsRangePref }, HasUrlOverrides: true };
    }
    return { Prefs: { ...base }, HasUrlOverrides: false };
}

// ============================================================================
// 7. Meetings Preferences
// ============================================================================

export function DefaultMeetingsPreferences(): MeetingsPreferences {
    return {
        Search: '',
        TypeID: null,
        Status: 'open',
        When: 'upcoming',
    };
}

export function ParseMeetingsPreferences(raw: string | null | undefined): MeetingsPreferences {
    const defaults = DefaultMeetingsPreferences();
    const parsed = parseJsonObject<MeetingsPreferences>(raw);
    if (!parsed) return defaults;
    return {
        Search: sanitizeSearch(parsed.Search),
        TypeID: sanitizeUuidOrNull(parsed.TypeID),
        Status:
            typeof parsed.Status === 'string' && MEETINGS_STATUSES.has(parsed.Status)
                ? (parsed.Status as MeetingsStatusFilterPref)
                : defaults.Status,
        When:
            typeof parsed.When === 'string' && MEETINGS_WHEN_VALUES.has(parsed.When)
                ? (parsed.When as MeetingsWhenFilterPref)
                : defaults.When,
    };
}

export function SerializeMeetingsPreferences(prefs: MeetingsPreferences): string {
    return JSON.stringify({
        Search: sanitizeSearch(prefs.Search),
        TypeID: sanitizeUuidOrNull(prefs.TypeID),
        Status: MEETINGS_STATUSES.has(prefs.Status) ? prefs.Status : 'open',
        When: MEETINGS_WHEN_VALUES.has(prefs.When) ? prefs.When : 'upcoming',
    });
}

export function ApplyMeetingsQueryParams(
    base: MeetingsPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<MeetingsPreferences> {
    if (!params) return { Prefs: { ...base }, HasUrlOverrides: false };
    const next: MeetingsPreferences = { ...base };
    let overridden = false;

    if ('search' in params) {
        next.Search = sanitizeSearch(params['search']);
        overridden = true;
    }
    if ('type' in params) {
        const raw = params['type'].trim();
        if (raw === '') {
            next.TypeID = null;
            overridden = true;
        } else if (IsValidUUID(raw)) {
            next.TypeID = raw;
            overridden = true;
        }
    }
    if ('status' in params && MEETINGS_STATUSES.has(params['status'])) {
        next.Status = params['status'] as MeetingsStatusFilterPref;
        overridden = true;
    }
    if ('when' in params && MEETINGS_WHEN_VALUES.has(params['when'])) {
        next.When = params['when'] as MeetingsWhenFilterPref;
        overridden = true;
    }
    return { Prefs: next, HasUrlOverrides: overridden };
}

// ============================================================================
// 8. Meeting Series Preferences
// ============================================================================

export function DefaultMeetingSeriesPreferences(): MeetingSeriesPreferences {
    return { Status: 'Active' };
}

export function ParseMeetingSeriesPreferences(raw: string | null | undefined): MeetingSeriesPreferences {
    const defaults = DefaultMeetingSeriesPreferences();
    const parsed = parseJsonObject<MeetingSeriesPreferences>(raw);
    if (!parsed) return defaults;
    return {
        Status:
            typeof parsed.Status === 'string' && MEETING_SERIES_STATUSES.has(parsed.Status)
                ? (parsed.Status as MeetingSeriesStatusFilterPref)
                : defaults.Status,
    };
}

export function SerializeMeetingSeriesPreferences(prefs: MeetingSeriesPreferences): string {
    return JSON.stringify({
        Status: MEETING_SERIES_STATUSES.has(prefs.Status) ? prefs.Status : 'Active',
    });
}

export function ApplyMeetingSeriesQueryParams(
    base: MeetingSeriesPreferences,
    params: Record<string, string> | null | undefined,
): QueryParamResolution<MeetingSeriesPreferences> {
    if (!params) return { Prefs: { ...base }, HasUrlOverrides: false };
    if ('status' in params && MEETING_SERIES_STATUSES.has(params['status'])) {
        return {
            Prefs: { Status: params['status'] as MeetingSeriesStatusFilterPref },
            HasUrlOverrides: true,
        };
    }
    return { Prefs: { ...base }, HasUrlOverrides: false };
}

// ============================================================================
// 9. Work Reports (Chief of Staff) Preferences
// ============================================================================

export function DefaultWorkReportsPreferences(): WorkReportsPreferences {
    return {
        ActiveTab: 'mine',
        StatusFilter: 'all',
        SearchText: '',
        DocumentViewMode: 'artifact',
    };
}

export function ParseWorkReportsPreferences(
    raw: string | null | undefined,
    legacyDocViewRaw?: string | null,
): WorkReportsPreferences {
    const defaults = DefaultWorkReportsPreferences();
    if (typeof legacyDocViewRaw === 'string' && WORK_REPORT_DOC_MODES.has(legacyDocViewRaw)) {
        defaults.DocumentViewMode = legacyDocViewRaw as WorkReportsDocumentViewModePref;
    }
    const parsed = parseJsonObject<WorkReportsPreferences>(raw);
    if (!parsed) return defaults;

    return {
        ActiveTab:
            typeof parsed.ActiveTab === 'string' && WORK_REPORT_TABS.has(parsed.ActiveTab)
                ? (parsed.ActiveTab as WorkReportTabMode)
                : defaults.ActiveTab,
        StatusFilter:
            typeof parsed.StatusFilter === 'string' && WORK_REPORT_STATUSES.has(parsed.StatusFilter)
                ? (parsed.StatusFilter as WorkReportStatusFilter)
                : defaults.StatusFilter,
        SearchText: sanitizeSearch(parsed.SearchText),
        DocumentViewMode:
            typeof parsed.DocumentViewMode === 'string' && WORK_REPORT_DOC_MODES.has(parsed.DocumentViewMode)
                ? (parsed.DocumentViewMode as WorkReportsDocumentViewModePref)
                : defaults.DocumentViewMode,
    };
}

export function SerializeWorkReportsPreferences(prefs: WorkReportsPreferences): string {
    return JSON.stringify({
        ActiveTab: WORK_REPORT_TABS.has(prefs.ActiveTab) ? prefs.ActiveTab : 'mine',
        StatusFilter: WORK_REPORT_STATUSES.has(prefs.StatusFilter) ? prefs.StatusFilter : 'all',
        SearchText: sanitizeSearch(prefs.SearchText),
        DocumentViewMode: WORK_REPORT_DOC_MODES.has(prefs.DocumentViewMode) ? prefs.DocumentViewMode : 'artifact',
    });
}

export function ApplyWorkReportsQueryParams(
    base: WorkReportsPreferences,
    params: Record<string, string> | null | undefined,
    mode: 'initial' | 'navigate',
): QueryParamResolution<WorkReportsPreferences> {
    if (!params) return { Prefs: { ...base }, HasUrlOverrides: false };
    const defaults = DefaultWorkReportsPreferences();
    const next: WorkReportsPreferences =
        mode === 'navigate'
            ? { ...defaults, DocumentViewMode: base.DocumentViewMode }
            : { ...base };
    let overridden = false;

    if ('tab' in params && WORK_REPORT_TABS.has(params['tab'])) {
        next.ActiveTab = params['tab'] as WorkReportTabMode;
        overridden = true;
    }
    if ('status' in params && WORK_REPORT_STATUSES.has(params['status'])) {
        next.StatusFilter = params['status'] as WorkReportStatusFilter;
        overridden = true;
    }
    if ('search' in params) {
        next.SearchText = sanitizeSearch(params['search']);
        overridden = true;
    }
    return { Prefs: next, HasUrlOverrides: overridden };
}
