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
    MJStatTileComponent,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
    MJSurfaceHeaderDirective,
} from '@memberjunction/ui-primitives-core/angular';
import {
    GetTaskDashboardWidgetEntry,
    LoadTasksWidgets,
    TASK_URGENCY_STRIP_BUCKET_KEYS,
    TASK_URGENCY_STRIP_WIDGET_KEY,
    TaskDashboardWidgetBase,
    TaskUrgencyStripWidgetComponent,
    TasksMyDayWidgetDataService,
    type TaskUrgencyStripActionEvent,
    type TaskUrgencyStripBucketKey,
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

describe('TaskUrgencyStripWidgetComponent Primitives Composition (S4 Slice 1)', () => {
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
            imports: [TaskUrgencyStripWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });
    });

    afterEach(() => {
        TasksMyDayWidgetDataService.Instance.reset();
        vi.restoreAllMocks();
    });

    it('imports and composes MJSurfaceComponent, MJStatTileComponent, and MJBadgeComponent directly from @memberjunction/ui-primitives-core/angular', () => {
        const here = dirname(fileURLToPath(import.meta.url));
        const source = readFileSync(
            resolve(here, '../tasks/dashboard-widgets/task-urgency-strip-widget.component.ts'),
            'utf8',
        );

        expect(source).toContain("from '@memberjunction/ui-primitives-core/angular'");
        expect(source).toContain('<mj-surface');
        expect(source).toContain('mjSurfaceHeader');
        expect(source).toContain('mjSurfaceBody');
        expect(source).toContain('<mj-stat-tile');
        expect(source).toContain('<mj-badge');
        expect(source).not.toMatch(/\bas\s+any\b|:\s*any\b/);
        expect(source).not.toMatch(/\bas\s+unknown\b/);

        const fixture = TestBed.createComponent(TaskUrgencyStripWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.CountsOverride = {
            Overdue: 3,
            DueToday: 2,
            PendingApprovals: 4,
            WaitingOnOthers: 1,
            Upcoming: 5,
        };
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const surface = root.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface')).toBe(true);
        expect(surface?.querySelector('[mjSurfaceHeader]')).not.toBeNull();
        expect(surface?.querySelector('[mjSurfaceBody]')).not.toBeNull();

        const headerBadge = root.querySelector('header mj-badge');
        expect(headerBadge).not.toBeNull();
        expect(headerBadge?.classList.contains('mj-badge')).toBe(true);
        expect(headerBadge?.textContent?.trim()).toBe('15');

        const tiles = Array.from(root.querySelectorAll('mj-stat-tile'));
        expect(tiles).toHaveLength(5);
        expect(tiles.map((t) => t.getAttribute('data-bucket'))).toEqual([...TASK_URGENCY_STRIP_BUCKET_KEYS]);

        for (const tile of tiles) {
            expect(tile.classList.contains('mj-stat-tile')).toBe(true);
            expect(tile.getAttribute('role')).toBe('button');
            expect(tile.querySelector('mj-metric')).not.toBeNull();
            expect(tile.querySelector('mj-icon')).not.toBeNull();
        }

        expect(tiles[0]?.querySelector('.mj-metric-label')?.textContent?.trim()).toBe('Overdue');
        expect(tiles[0]?.querySelector('.mj-metric-value')?.textContent?.trim()).toBe('3');
        expect(tiles[2]?.querySelector('.mj-metric-label')?.textContent?.trim()).toBe('Approvals waiting');
        expect(tiles[2]?.querySelector('.mj-metric-value')?.textContent?.trim()).toBe('4');

        // Verify constructor exports referenced directly match Angular primitives
        expect(MJSurfaceComponent).toBeDefined();
        expect(MJSurfaceHeaderDirective).toBeDefined();
        expect(MJSurfaceBodyDirective).toBeDefined();
        expect(MJStatTileComponent).toBeDefined();
        expect(MJBadgeComponent).toBeDefined();
    });

    it('preserves TASK_URGENCY_STRIP_WIDGET_KEY, registry entry, compact surface modes, and upward intents in rendered DOM', () => {
        expect(TASK_URGENCY_STRIP_WIDGET_KEY).toBe('BizAppsTasks.UrgencyStripWidget');
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            TaskDashboardWidgetBase,
            TASK_URGENCY_STRIP_WIDGET_KEY,
        );
        expect(reg?.SubClass).toBe(TaskUrgencyStripWidgetComponent);
        expect(GetTaskDashboardWidgetEntry(TASK_URGENCY_STRIP_WIDGET_KEY)?.widgetClass).toBe(
            TaskUrgencyStripWidgetComponent,
        );

        const fixture = TestBed.createComponent(TaskUrgencyStripWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.QueryInput = { OrganizationID: 'org-icf' };
        cmp.CountsOverride = {
            Overdue: 2,
            DueToday: 1,
            PendingApprovals: 3,
            WaitingOnOthers: 0,
            Upcoming: 4,
        };

        const actions: TaskUrgencyStripActionEvent[] = [];
        const filters: Array<TaskUrgencyStripBucketKey | null> = [];
        cmp.actionRequested.subscribe((e) => actions.push(e));
        cmp.filterChanged.subscribe((f) => filters.push(f));

        fixture.detectChanges();
        const root = fixture.nativeElement as HTMLElement;

        // 1. Click Overdue stat tile -> activates filter & renders Active <mj-badge>
        const overdueTile = root.querySelector('mj-stat-tile[data-bucket="Overdue"]') as HTMLElement;
        expect(overdueTile).not.toBeNull();
        overdueTile.click();
        fixture.detectChanges();

        expect(cmp.ActiveBucket).toBe('Overdue');
        expect(filters).toEqual(['Overdue']);
        expect(actions[0]).toEqual({
            action: 'filter',
            bucket: 'Overdue',
            activeBucket: 'Overdue',
            count: 2,
            targetView: 'my-tasks',
            deepLink: '/resource/app/Tasks/MyTasks?bucket=overdue',
            queryInput: { OrganizationID: 'org-icf' },
        });
        expect(overdueTile.classList.contains('is-selected')).toBe(true);
        expect(overdueTile.getAttribute('aria-pressed')).toBe('true');
        expect(overdueTile.querySelector('mj-badge')?.textContent?.trim()).toBe('Active');

        // 2. Clear button resets active filter
        const clearBtn = root.querySelector('.mjt-usw-clear-btn') as HTMLButtonElement;
        expect(clearBtn).not.toBeNull();
        clearBtn.click();
        fixture.detectChanges();
        expect(cmp.ActiveBucket).toBeNull();
        expect(filters).toEqual(['Overdue', null]);

        // 3. Compact tray surface mode switches stat-tiles to xs/compact labels
        fixture.componentRef.setInput('SurfaceKind', 'tray');
        fixture.componentRef.setInput('SizeClass', 'compact');
        fixture.detectChanges();

        expect(cmp.IsCompactMode).toBe(true);
        const surface = root.querySelector('mj-surface');
        expect(surface?.getAttribute('data-compact')).toBe('true');
        expect(surface?.getAttribute('data-surface')).toBe('tray');
        const compactTiles = Array.from(root.querySelectorAll('mj-stat-tile'));
        expect(compactTiles[1]?.classList.contains('mj-stat-tile-xs')).toBe(true);
        expect(compactTiles[1]?.classList.contains('mj-stat-tile-compact')).toBe(true);
        expect(compactTiles[1]?.querySelector('.mj-metric-label')?.textContent?.trim()).toBe('Today');
        expect(compactTiles[2]?.querySelector('.mj-metric-label')?.textContent?.trim()).toBe('Approvals');

        // 4. Keyboard Enter/Space activation on <mj-stat-tile> toggles filter without double-firing
        const dueTodayTile = root.querySelector('mj-stat-tile[data-bucket="DueToday"]') as HTMLElement;
        dueTodayTile.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter', bubbles: true, cancelable: true }));
        fixture.detectChanges();
        expect(cmp.ActiveBucket).toBe('DueToday');
        dueTodayTile.dispatchEvent(new KeyboardEvent('keyup', { key: ' ', bubbles: true, cancelable: true }));
        fixture.detectChanges();
        expect(cmp.ActiveBucket).toBeNull();

        // 5. Navigate mode emits typed navigate intent
        fixture.componentRef.setInput('ClickMode', 'navigate');
        fixture.detectChanges();
        const approvalsTile = root.querySelector('mj-stat-tile[data-bucket="ApprovalsWaiting"]') as HTMLElement;
        approvalsTile.click();
        expect(actions[actions.length - 1]).toEqual({
            action: 'navigate',
            bucket: 'ApprovalsWaiting',
            activeBucket: null,
            count: 3,
            targetView: 'approvals',
            deepLink: '/resource/app/Tasks/Approvals',
            queryInput: { OrganizationID: 'org-icf' },
        });
    });

    it('disables interactive tile semantics when ReadOnly is true and renders loading/error states', () => {
        const fixture = TestBed.createComponent(TaskUrgencyStripWidgetComponent);
        const cmp = fixture.componentInstance;
        cmp.AutoLoad = false;
        cmp.ReadOnly = true;
        cmp.CountsOverride = {
            Overdue: 1,
            DueToday: 0,
            PendingApprovals: 0,
            WaitingOnOthers: 0,
            Upcoming: 0,
        };
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const tile = root.querySelector('mj-stat-tile[data-bucket="Overdue"]');
        expect(tile?.getAttribute('role')).toBe('region');
        expect(tile?.getAttribute('tabindex')).toBeNull();

        fixture.componentRef.setInput('CountsOverride', null);
        fixture.componentRef.setInput('LoadingOverride', true);
        fixture.detectChanges();
        expect(root.querySelector('.mjt-usw-skeleton')).not.toBeNull();

        fixture.componentRef.setInput('LoadingOverride', false);
        fixture.componentRef.setInput('ErrorOverride', 'Failed to load counts');
        fixture.detectChanges();
        expect(root.querySelector('[role="alert"]')?.textContent).toContain('Failed to load counts');
    });
});
