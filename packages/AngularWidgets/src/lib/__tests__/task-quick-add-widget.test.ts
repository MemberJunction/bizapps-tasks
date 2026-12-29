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
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJIconComponent,
} from '@memberjunction/ui-primitives-core/angular';
import {
    GetTaskDashboardWidgetEntry,
    LoadTasksWidgets,
    TASK_QUICK_ADD_WIDGET_KEY,
    TaskDashboardWidgetBase,
    TaskQuickAddWidgetComponent,
    TasksMyDayWidgetDataService,
    type TaskQuickAddActionEvent,
    type TaskQuickAddSubmitEvent,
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

describe('TaskQuickAddWidgetComponent Primitives Composition (S4 Slice 2)', () => {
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
            imports: [TaskQuickAddWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });
    });

    afterEach(() => {
        TasksMyDayWidgetDataService.Instance.reset();
        vi.restoreAllMocks();
    });

    it('imports and composes MJCardComponent, MJBadgeComponent, and MJIconComponent directly from @memberjunction/ui-primitives-core/angular', () => {
        const here = dirname(fileURLToPath(import.meta.url));
        const source = readFileSync(
            resolve(here, '../tasks/dashboard-widgets/task-quick-add-widget.component.ts'),
            'utf8',
        );

        expect(source).toContain("from '@memberjunction/ui-primitives-core/angular'");
        expect(source).toContain('<mj-card');
        expect(source).toContain('mjCardHeader');
        expect(source).toContain('mjCardBody');
        expect(source).toContain('<mj-badge');
        expect(source).toContain('<mj-icon');
        expect(source).toMatch(/-webkit-app-region:\s*no-drag/);
        expect(source).not.toMatch(/\bas\s+any\b|:\s*any\b/);
        expect(source).not.toMatch(/\bas\s+unknown\b/);

        const consoleErrorSpy = vi.spyOn(console, 'error');
        const fixture = TestBed.createComponent(TaskQuickAddWidgetComponent);
        fixture.detectChanges();

        expect(consoleErrorSpy).not.toHaveBeenCalled();

        const root = fixture.nativeElement as HTMLElement;
        const card = root.querySelector('mj-card');
        expect(card).not.toBeNull();
        expect(card?.classList.contains('mj-card')).toBe(true);
        expect(card?.getAttribute('role')).toBe('region');
        expect(card?.getAttribute('aria-label')).toBe('Quick add');
        expect(card?.querySelector('[mjCardHeader]')).not.toBeNull();
        expect(card?.querySelector('[mjCardBody]')).not.toBeNull();

        const headerIcon = root.querySelector('header mj-icon');
        expect(headerIcon).not.toBeNull();
        expect(headerIcon?.classList.contains('mj-icon')).toBe(true);
        expect(headerIcon?.querySelector('svg')).not.toBeNull();

        const hintBadge = root.querySelector('header mj-badge');
        expect(hintBadge).not.toBeNull();
        expect(hintBadge?.classList.contains('mj-badge')).toBe(true);
        expect(hintBadge?.textContent?.trim()).toBe('Press Enter to add');

        const priorityBadges = Array.from(root.querySelectorAll('[aria-label="Priority"] mj-badge'));
        expect(priorityBadges.map((b) => b.textContent?.trim())).toEqual([
            'Low',
            'Medium',
            'High',
            'Critical',
        ]);
        // Default priority is Medium -> rendered with solid variant class
        expect(priorityBadges[1]?.classList.contains('mj-badge-solid')).toBe(true);
        expect(priorityBadges[0]?.classList.contains('mj-badge-subtle')).toBe(true);

        expect(MJCardComponent).toBeDefined();
        expect(MJCardHeaderDirective).toBeDefined();
        expect(MJCardBodyDirective).toBeDefined();
        expect(MJBadgeComponent).toBeDefined();
        expect(MJIconComponent).toBeDefined();
    });

    it('preserves TASK_QUICK_ADD_WIDGET_KEY, priority/bucket DOM controls, feedback icons, compact mode, and upward intents', async () => {
        expect(TASK_QUICK_ADD_WIDGET_KEY).toBe('BizAppsTasks.QuickAddWidget');
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            TaskDashboardWidgetBase,
            TASK_QUICK_ADD_WIDGET_KEY,
        );
        expect(reg?.SubClass).toBe(TaskQuickAddWidgetComponent);
        expect(GetTaskDashboardWidgetEntry(TASK_QUICK_ADD_WIDGET_KEY)?.widgetClass).toBe(
            TaskQuickAddWidgetComponent,
        );

        const fixture = TestBed.createComponent(TaskQuickAddWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.QueryInput = { OrganizationID: 'org-icf' };

        const submitted: TaskQuickAddSubmitEvent[] = [];
        const actions: TaskQuickAddActionEvent[] = [];
        cmp.quickAddSubmitted.subscribe((e) => submitted.push(e));
        cmp.actionRequested.subscribe((e) => actions.push(e));

        fixture.detectChanges();
        const root = fixture.nativeElement as HTMLElement;

        // 1. Blank submission renders warning feedback with <mj-icon Name="info">
        const submitBtn = root.querySelector('.mjt-qaw-submit-btn') as HTMLButtonElement;
        expect(submitBtn).not.toBeNull();
        submitBtn.click();
        await vi.waitFor(() => {
            fixture.detectChanges();
            expect(cmp.ValidationMessage).toBe('Enter a task title to add.');
        });
        const warningIcon = root.querySelector('.mjt-qaw-feedback--warning mj-icon');
        expect(warningIcon?.getAttribute('data-icon-name')).toBe('info');

        // 2. Selecting due bucket and priority via DOM buttons updates selection and badge variant
        const tomorrowBtn = root.querySelector('button[data-due-bucket="tomorrow"]') as HTMLButtonElement;
        const criticalBtn = root.querySelector('button[data-priority="Critical"]') as HTMLButtonElement;
        tomorrowBtn.click();
        criticalBtn.click();
        fixture.detectChanges();

        expect(cmp.SelectedDueBucket).toBe('tomorrow');
        expect(cmp.SelectedPriority).toBe('Critical');
        expect(tomorrowBtn.getAttribute('aria-checked')).toBe('true');
        expect(criticalBtn.getAttribute('aria-checked')).toBe('true');
        expect(criticalBtn.querySelector('mj-badge')?.classList.contains('mj-badge-solid')).toBe(true);

        // 3. Failed CreateHandler renders error <mj-icon Name="alert-triangle"> and preserves draft
        cmp.CreateHandler = vi.fn().mockRejectedValue(new Error('Permission denied'));
        cmp.onTitleInputChange('Review ICF Labeling Draft');
        fixture.detectChanges();
        await cmp.submit();
        fixture.detectChanges();

        expect(cmp.TitleDraft).toBe('Review ICF Labeling Draft');
        const errorIcon = root.querySelector('.mjt-dw-error mj-icon');
        expect(errorIcon?.getAttribute('data-icon-name')).toBe('alert-triangle');

        // 4. Successful CreateHandler emits typed intents, invalidates cache, and renders success <mj-icon Name="check">
        const createHandler = vi.fn().mockResolvedValue({
            taskId: 'task-qa-1',
            deepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/task-qa-1',
        });
        cmp.CreateHandler = createHandler;
        const invalidateSpy = vi.spyOn(TasksMyDayWidgetDataService.Instance, 'invalidate');

        const inputEl = root.querySelector('.mjt-qaw-input') as HTMLInputElement;
        inputEl.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true }));

        await vi.waitFor(() => {
            expect(submitted).toHaveLength(1);
        });
        fixture.detectChanges();

        expect(invalidateSpy).toHaveBeenCalledTimes(1);
        expect(submitted[0]).toMatchObject({
            title: 'Review ICF Labeling Draft',
            dueBucket: 'tomorrow',
            priority: 'Critical',
            queryInput: { OrganizationID: 'org-icf' },
        });
        expect(actions[0]).toMatchObject({
            action: 'quick-add',
            taskId: 'task-qa-1',
            priority: 'Critical',
        });
        const successIcon = root.querySelector('.mjt-qaw-feedback--success mj-icon');
        expect(successIcon?.getAttribute('data-icon-name')).toBe('check');

        // 5. Compact tray adaptation updates <mj-card> compact attributes and short labels
        fixture.componentRef.setInput('SurfaceKind', 'tray');
        fixture.componentRef.setInput('SizeClass', 'compact');
        fixture.detectChanges();

        expect(cmp.IsCompactMode).toBe(true);
        const card = root.querySelector('mj-card');
        expect(card?.getAttribute('data-compact')).toBe('true');
        expect(card?.getAttribute('data-surface')).toBe('tray');
        expect(root.querySelector('header mj-badge.mjt-qaw-hint')).toBeNull();
        expect(tomorrowBtn.textContent?.trim()).toBe('Tmrw');
    });
});
