import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import type { TasksGetMyDayOutput, TasksGetMyDayTaskItem } from '@mj-biz-apps/tasks-core';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJRowComponent,
    MJRowContentDirective,
    MJRowLeadingDirective,
    MJRowTrailingDirective,
} from '@memberjunction/ui-primitives-core/angular';
import {
    GetTaskDashboardWidgetEntry,
    LoadTasksWidgets,
    TASK_MY_DAY_WIDGET_KEY,
    TaskDashboardWidgetBase,
    TaskMyDayWidgetComponent,
    TasksMyDayWidgetDataService,
    type TaskWidgetActionEvent,
    type TaskWidgetRecordOpenEvent,
} from '../tasks/index.js';

interface DomGlobalsBackup {
    window?: unknown;
    document?: unknown;
    HTMLElement?: unknown;
    Element?: unknown;
    Node?: unknown;
    Event?: unknown;
    CustomEvent?: unknown;
    MouseEvent?: unknown;
    KeyboardEvent?: unknown;
    requestAnimationFrame?: unknown;
    cancelAnimationFrame?: unknown;
}

let testEnvInitialized = false;

function ensureAngularTestEnvironment(): void {
    if (testEnvInitialized) {
        return;
    }
    TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    testEnvInitialized = true;
}

function makeTaskItem(overrides: Partial<TasksGetMyDayTaskItem> = {}): TasksGetMyDayTaskItem {
    return {
        ID: '11111111-1111-4111-8111-111111111111',
        Name: 'Finalize ICF Global Labeling Specification',
        Status: 'Open',
        Priority: 'High',
        Visibility: 'Team',
        DueAt: '2026-11-29T17:00:00.000Z',
        PercentComplete: 0,
        TypeID: '22222222-2222-4222-8222-222222222222',
        Type: 'General Task',
        Category: 'Standards',
        OrganizationID: '33333333-3333-4333-8333-333333333333',
        Organization: 'International Cheese Federation',
        ParentID: null,
        BlockedReason: null,
        HealthStatus: 'OnTrack',
        PredictedSLARiskBand: 'Low',
        IsApproval: false,
        DeepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/11111111-1111-4111-8111-111111111111',
        ...overrides,
    };
}

function makeSampleMyDayOutput(overrides: Partial<TasksGetMyDayOutput> = {}): TasksGetMyDayOutput {
    const overdueTask = makeTaskItem({
        ID: 'task-od-1',
        Name: 'Submit Cave Accreditation Audit Evidence',
        Priority: 'Critical',
        Status: 'Blocked',
        BlockedReason: 'Awaiting lab certificate',
        DueAt: '2026-11-26T17:00:00.000Z',
    });
    const dueTodayTask = makeTaskItem({
        ID: 'task-dt-1',
        Name: 'Approve Q4 Dairy Expo Budget',
        Priority: 'High',
        DueAt: '2026-11-29T18:00:00.000Z',
    });
    const upcomingTask = makeTaskItem({
        ID: 'task-up-1',
        Name: 'Distribute Nordic Compliance Kits',
        Priority: 'Low',
        DueAt: '2026-12-04T17:00:00.000Z',
    });

    return {
        ApprovalsWaitingOnMe: [],
        Overdue: [overdueTask],
        DueToday: [dueTodayTask],
        Upcoming: [upcomingTask],
        WaitingOnOthers: [],
        UrgencyCounts: {
            Overdue: 1,
            DueToday: 1,
            Upcoming: 1,
            Blocked: 1,
            WaitingOnOthers: 0,
            PendingApprovals: 0,
            SlaAtRisk: 1,
        },
        CallerPersonID: 'person-1',
        ResolvedOrganization: null,
        AsOfIso: '2026-11-29T12:00:00.000Z',
        ...overrides,
    };
}

describe('TaskMyDayWidgetComponent Primitives Composition (S4 Slice 1)', () => {
    let dom: JSDOM;
    let backup: DomGlobalsBackup;

    beforeAll(() => {
        dom = new JSDOM('<!doctype html><html><body></body></html>', { url: 'http://localhost/' });
        const g = globalThis as Record<string, unknown>;
        backup = {
            window: g['window'],
            document: g['document'],
            HTMLElement: g['HTMLElement'],
            Element: g['Element'],
            Node: g['Node'],
            Event: g['Event'],
            CustomEvent: g['CustomEvent'],
            MouseEvent: g['MouseEvent'],
            KeyboardEvent: g['KeyboardEvent'],
            requestAnimationFrame: g['requestAnimationFrame'],
            cancelAnimationFrame: g['cancelAnimationFrame'],
        };
        g['window'] = dom.window;
        g['document'] = dom.window.document;
        g['HTMLElement'] = dom.window.HTMLElement;
        g['Element'] = dom.window.Element;
        g['Node'] = dom.window.Node;
        g['Event'] = dom.window.Event;
        g['CustomEvent'] = dom.window.CustomEvent;
        g['MouseEvent'] = dom.window.MouseEvent;
        g['KeyboardEvent'] = dom.window.KeyboardEvent;
        g['requestAnimationFrame'] = (cb: (time: number) => void) => setTimeout(() => cb(Date.now()), 0);
        g['cancelAnimationFrame'] = (id: ReturnType<typeof setTimeout>) => clearTimeout(id);
        ensureAngularTestEnvironment();
    });

    afterAll(() => {
        const g = globalThis as Record<string, unknown>;
        for (const [key, val] of Object.entries(backup)) {
            if (val === undefined) {
                delete g[key];
            } else {
                g[key] = val;
            }
        }
        dom.window.close();
    });

    beforeEach(() => {
        LoadTasksWidgets();
        TasksMyDayWidgetDataService.Instance.reset();
        TestBed.resetTestingModule();
        TestBed.configureTestingModule({
            imports: [TaskMyDayWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });
    });

    afterEach(() => {
        TasksMyDayWidgetDataService.Instance.reset();
        vi.restoreAllMocks();
    });

    it('imports and composes MJCardComponent, MJRowComponent, and MJBadgeComponent directly from @memberjunction/ui-primitives-core/angular', () => {
        const here = dirname(fileURLToPath(import.meta.url));
        const source = readFileSync(
            resolve(here, '../tasks/dashboard-widgets/task-my-day-widget.component.ts'),
            'utf8',
        );

        expect(source).toContain("from '@memberjunction/ui-primitives-core/angular'");
        expect(source).toContain('<mj-card');
        expect(source).toContain('mjCardHeader');
        expect(source).toContain('mjCardBody');
        expect(source).toContain('<mj-row');
        expect(source).toContain('mjRowLeading');
        expect(source).toContain('mjRowContent');
        expect(source).toContain('mjRowTrailing');
        expect(source).toContain('<mj-badge');
        expect(source).not.toMatch(/\bas\s+any\b|:\s*any\b/);
        expect(source).not.toMatch(/\bas\s+unknown\b/);

        const consoleErrorSpy = vi.spyOn(console, 'error');
        const fixture = TestBed.createComponent(TaskMyDayWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.DataOverride = makeSampleMyDayOutput();
        fixture.detectChanges();

        expect(consoleErrorSpy).not.toHaveBeenCalled();

        const root = fixture.nativeElement as HTMLElement;
        const card = root.querySelector('mj-card');
        expect(card).not.toBeNull();
        expect(card?.classList.contains('mj-card')).toBe(true);
        expect(card?.getAttribute('role')).toBe('region');
        expect(card?.getAttribute('aria-label')).toBe('My day');
        expect(card?.querySelector('[mjCardHeader]')).not.toBeNull();
        expect(card?.querySelector('[mjCardBody]')).not.toBeNull();

        const headerBadge = root.querySelector('header mj-badge');
        expect(headerBadge).not.toBeNull();
        expect(headerBadge?.classList.contains('mj-badge')).toBe(true);
        expect(headerBadge?.textContent?.trim()).toBe('3');

        const summaryBadges = Array.from(root.querySelectorAll('.mjt-mdw-summary mj-badge'));
        expect(summaryBadges.map((b) => b.textContent?.trim())).toEqual([
            'Overdue: 1',
            'Due today: 1',
            'Upcoming: 1',
        ]);

        const rows = Array.from(root.querySelectorAll('mj-row'));
        expect(rows).toHaveLength(3);
        for (const row of rows) {
            expect(row.classList.contains('mj-row')).toBe(true);
            expect(row.querySelector('[mjRowLeading]')).not.toBeNull();
            expect(row.querySelector('[mjRowContent]')).not.toBeNull();
            expect(row.querySelector('[mjRowTrailing]')).not.toBeNull();
        }

        // First row is Blocked + Critical priority -> trailing has both Blocked & Critical <mj-badge>s
        const firstRowTrailingBadges = Array.from(rows[0].querySelectorAll('[mjRowTrailing] mj-badge'));
        expect(firstRowTrailingBadges.map((b) => b.textContent?.trim())).toEqual(['Blocked', 'Critical']);

        expect(MJCardComponent).toBeDefined();
        expect(MJCardHeaderDirective).toBeDefined();
        expect(MJCardBodyDirective).toBeDefined();
        expect(MJRowComponent).toBeDefined();
        expect(MJRowLeadingDirective).toBeDefined();
        expect(MJRowContentDirective).toBeDefined();
        expect(MJRowTrailingDirective).toBeDefined();
        expect(MJBadgeComponent).toBeDefined();
    });

    it('preserves TASK_MY_DAY_WIDGET_KEY, upward intents, bucket collapse, and compact surface adaptation', () => {
        expect(TASK_MY_DAY_WIDGET_KEY).toBe('BizAppsTasks.MyDayWidget');
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            TaskDashboardWidgetBase,
            TASK_MY_DAY_WIDGET_KEY,
        );
        expect(reg?.SubClass).toBe(TaskMyDayWidgetComponent);
        expect(GetTaskDashboardWidgetEntry(TASK_MY_DAY_WIDGET_KEY)?.widgetClass).toBe(
            TaskMyDayWidgetComponent,
        );

        const fixture = TestBed.createComponent(TaskMyDayWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.DataOverride = makeSampleMyDayOutput();

        const openRecords: TaskWidgetRecordOpenEvent[] = [];
        const actions: TaskWidgetActionEvent[] = [];
        cmp.recordOpenRequested.subscribe((e) => openRecords.push(e));
        cmp.actionRequested.subscribe((e) => actions.push(e));

        fixture.detectChanges();
        const root = fixture.nativeElement as HTMLElement;

        // 1. Clicking task title emits recordOpenRequested
        const firstTitleBtn = root.querySelector('.mjt-mdw-item-btn') as HTMLButtonElement;
        expect(firstTitleBtn).not.toBeNull();
        firstTitleBtn.click();
        expect(openRecords).toHaveLength(1);
        expect(openRecords[0]).toMatchObject({
            entityName: 'MJ_BizApps_Tasks: Tasks',
            recordId: 'task-od-1',
            openMode: 'default',
        });

        // 2. Clicking trailing action button emits open action without double-triggering recordOpenRequested
        const firstOpenActionBtn = root.querySelector('mj-row [mjRowTrailing] .mjt-dw-icon-btn') as HTMLButtonElement;
        expect(firstOpenActionBtn).not.toBeNull();
        firstOpenActionBtn.click();
        expect(openRecords).toHaveLength(1);
        expect(actions).toHaveLength(1);
        expect(actions[0]).toMatchObject({
            action: 'open',
            taskId: 'task-od-1',
            entityName: 'MJ_BizApps_Tasks: Tasks',
        });

        // 3. Bucket toggle collapses & expands <mj-row> items
        const overdueBucketHeader = root.querySelector(
            '[data-bucket="overdue"] .mjt-mdw-bucket-header',
        ) as HTMLButtonElement;
        expect(overdueBucketHeader.getAttribute('aria-expanded')).toBe('true');
        overdueBucketHeader.click();
        fixture.detectChanges();
        expect(overdueBucketHeader.getAttribute('aria-expanded')).toBe('false');
        expect(root.querySelectorAll('mj-row')).toHaveLength(2);

        // 4. Compact tray adaptation updates <mj-card> and <mj-row> compact attributes and hides Type/Org chips
        fixture.componentRef.setInput('SurfaceKind', 'tray');
        fixture.componentRef.setInput('SizeClass', 'compact');
        fixture.detectChanges();

        expect(cmp.IsCompactMode).toBe(true);
        const card = root.querySelector('mj-card');
        expect(card?.getAttribute('data-compact')).toBe('true');
        expect(card?.getAttribute('data-surface')).toBe('tray');
        const remainingRows = Array.from(root.querySelectorAll('mj-row'));
        for (const row of remainingRows) {
            expect(row.getAttribute('data-compact')).toBe('true');
            expect(row.textContent).not.toContain('International Cheese Federation');
        }
    });

    it('renders loading skeleton, empty state, and error alert cleanly inside <mj-card>', () => {
        const fixture = TestBed.createComponent(TaskMyDayWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.LoadingOverride = true;
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        expect(root.querySelector('mj-card .mjt-dw-skeleton-list')).not.toBeNull();

        fixture.componentRef.setInput('LoadingOverride', false);
        fixture.detectChanges();
        expect(root.querySelector('mj-card .mjt-dw-empty')?.textContent).toContain('Your day is clear');

        fixture.componentRef.setInput('ErrorOverride', 'Unable to reach GetMyDay');
        fixture.detectChanges();
        expect(root.querySelector('mj-card [role="alert"]')?.textContent).toContain('Unable to reach GetMyDay');
    });
});
