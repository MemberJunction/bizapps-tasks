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
import type { TasksGetMyDayTaskItem } from '@mj-biz-apps/tasks-core';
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
    TASK_APPROVALS_WAITING_WIDGET_KEY,
    TaskApprovalsWaitingWidgetComponent,
    TaskDashboardWidgetBase,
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

function makeApprovalItem(overrides: Partial<TasksGetMyDayTaskItem> = {}): TasksGetMyDayTaskItem {
    return {
        ID: 'app-1',
        Name: 'Approve Global Cave Labeling Standard',
        Status: 'Open',
        Priority: 'Critical',
        Visibility: 'Team',
        DueAt: '2026-11-28T17:00:00.000Z',
        PercentComplete: 0,
        TypeID: '22222222-2222-4222-8222-222222222222',
        Type: 'Approval Request',
        Category: 'Compliance',
        OrganizationID: '33333333-3333-4333-8333-333333333333',
        Organization: 'International Cheese Federation',
        ParentID: null,
        BlockedReason: null,
        HealthStatus: 'AtRisk',
        PredictedSLARiskBand: 'High',
        IsApproval: true,
        DeepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/app-1',
        ...overrides,
    };
}

describe('TaskApprovalsWaitingWidgetComponent Primitives Composition (S4 Slice 2)', () => {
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
            imports: [TaskApprovalsWaitingWidgetComponent],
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
            resolve(here, '../tasks/dashboard-widgets/task-approvals-waiting-widget.component.ts'),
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
        const fixture = TestBed.createComponent(TaskApprovalsWaitingWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.ApprovalsOverride = [
            makeApprovalItem(),
            makeApprovalItem({
                ID: 'app-2',
                Name: 'Sign Off Q4 Packaging Budget',
                Priority: 'Medium',
                Organization: null,
                Category: 'Finance',
                DueAt: '2026-12-03T17:00:00.000Z',
                PredictedSLARiskBand: 'Low',
            }),
        ];
        fixture.detectChanges();

        expect(consoleErrorSpy).not.toHaveBeenCalled();

        const root = fixture.nativeElement as HTMLElement;
        const card = root.querySelector('mj-card');
        expect(card).not.toBeNull();
        expect(card?.classList.contains('mj-card')).toBe(true);
        expect(card?.getAttribute('role')).toBe('region');
        expect(card?.getAttribute('aria-label')).toBe('Approvals waiting on me');
        expect(card?.querySelector('[mjCardHeader]')).not.toBeNull();
        expect(card?.querySelector('[mjCardBody]')).not.toBeNull();

        const headerBadge = root.querySelector('header mj-badge');
        expect(headerBadge).not.toBeNull();
        expect(headerBadge?.classList.contains('mj-badge')).toBe(true);
        expect(headerBadge?.textContent?.trim()).toBe('2');

        const rows = Array.from(root.querySelectorAll('mj-row'));
        expect(rows).toHaveLength(2);
        for (const row of rows) {
            expect(row.classList.contains('mj-row')).toBe(true);
            expect(row.querySelector('[mjRowLeading]')).not.toBeNull();
            expect(row.querySelector('[mjRowContent]')).not.toBeNull();
            expect(row.querySelector('[mjRowTrailing]')).not.toBeNull();
        }

        // First row has Critical priority + High SLA risk -> 2 <mj-badge>s in content
        const firstRowBadges = Array.from(rows[0].querySelectorAll('[mjRowContent] mj-badge'));
        expect(firstRowBadges.map((b) => b.textContent?.trim())).toEqual(['Critical', 'SLA High']);

        expect(MJCardComponent).toBeDefined();
        expect(MJCardHeaderDirective).toBeDefined();
        expect(MJCardBodyDirective).toBeDefined();
        expect(MJRowComponent).toBeDefined();
        expect(MJRowLeadingDirective).toBeDefined();
        expect(MJRowContentDirective).toBeDefined();
        expect(MJRowTrailingDirective).toBeDefined();
        expect(MJBadgeComponent).toBeDefined();
    });

    it('preserves TASK_APPROVALS_WAITING_WIDGET_KEY, approval row interactions, upward intents, ReadOnly, and compact mode', () => {
        expect(TASK_APPROVALS_WAITING_WIDGET_KEY).toBe('BizAppsTasks.ApprovalsWaitingWidget');
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            TaskDashboardWidgetBase,
            TASK_APPROVALS_WAITING_WIDGET_KEY,
        );
        expect(reg?.SubClass).toBe(TaskApprovalsWaitingWidgetComponent);
        expect(GetTaskDashboardWidgetEntry(TASK_APPROVALS_WAITING_WIDGET_KEY)?.widgetClass).toBe(
            TaskApprovalsWaitingWidgetComponent,
        );

        const fixture = TestBed.createComponent(TaskApprovalsWaitingWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.ApprovalsOverride = [makeApprovalItem()];

        const openRecords: TaskWidgetRecordOpenEvent[] = [];
        const actions: TaskWidgetActionEvent[] = [];
        cmp.recordOpenRequested.subscribe((e) => openRecords.push(e));
        cmp.actionRequested.subscribe((e) => actions.push(e));

        fixture.detectChanges();
        const root = fixture.nativeElement as HTMLElement;

        // 1. Clicking item title emits recordOpenRequested
        const titleBtn = root.querySelector('.mjt-apw-item-btn') as HTMLButtonElement;
        expect(titleBtn).not.toBeNull();
        titleBtn.click();
        expect(openRecords).toHaveLength(1);
        expect(openRecords[0]).toMatchObject({
            entityName: 'MJ_BizApps_Tasks: Tasks',
            recordId: 'app-1',
            openMode: 'default',
        });

        // 2. Clicking Approve, Reject, Open buttons inside [mjRowTrailing] emits typed intents without double-triggering recordOpenRequested
        const approveBtn = root.querySelector('[aria-label="Approve Approve Global Cave Labeling Standard"]') as HTMLButtonElement;
        const rejectBtn = root.querySelector('[aria-label="Reject Approve Global Cave Labeling Standard"]') as HTMLButtonElement;
        const openBtn = root.querySelector('[aria-label="Open Approve Global Cave Labeling Standard"]') as HTMLButtonElement;

        approveBtn.click();
        rejectBtn.click();
        openBtn.click();

        expect(openRecords).toHaveLength(1);
        expect(actions.map((a) => a.action)).toEqual(['approve', 'reject', 'open']);
        expect(actions[0]).toMatchObject({
            action: 'approve',
            taskId: 'app-1',
            outcomeCode: 'Approved',
        });
        expect(actions[1]).toMatchObject({
            action: 'reject',
            taskId: 'app-1',
            outcomeCode: 'Rejected',
        });
        expect(actions[2]).toMatchObject({
            action: 'open',
            taskId: 'app-1',
        });

        // 3. Compact mode sets data-compact="true" on <mj-card> and <mj-row> and hides SLA badge
        fixture.componentRef.setInput('SurfaceKind', 'tray');
        fixture.componentRef.setInput('SizeClass', 'compact');
        fixture.detectChanges();

        expect(cmp.IsCompactMode).toBe(true);
        expect(root.querySelector('mj-card')?.getAttribute('data-compact')).toBe('true');
        expect(root.querySelector('mj-row')?.getAttribute('data-compact')).toBe('true');
        expect(root.querySelector('[mjRowContent]')?.textContent).not.toContain('SLA High');

        // 4. ReadOnly removes [mjRowTrailing] action controls
        fixture.componentRef.setInput('ReadOnly', true);
        fixture.detectChanges();
        expect(root.querySelector('[mjRowTrailing]')).toBeNull();
    });

    it('renders loading skeleton, empty state, and error alert cleanly inside <mj-card>', () => {
        const fixture = TestBed.createComponent(TaskApprovalsWaitingWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.LoadingOverride = true;
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        expect(root.querySelector('mj-card .mjt-dw-skeleton-list')).not.toBeNull();

        fixture.componentRef.setInput('LoadingOverride', false);
        fixture.detectChanges();
        expect(root.querySelector('mj-card .mjt-dw-empty')?.textContent).toContain(
            'No approvals waiting on you',
        );

        fixture.componentRef.setInput('ErrorOverride', 'Unable to reach approvals');
        fixture.detectChanges();
        expect(root.querySelector('mj-card [role="alert"]')?.textContent).toContain(
            'Unable to reach approvals',
        );
    });
});
