import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { JSDOM } from 'jsdom';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import type { RemoteOpResult } from '@memberjunction/core';
import type {
    TasksGetMyDayInput,
    TasksGetMyDayOutput,
    TasksGetMyDayTaskItem,
} from '@mj-biz-apps/tasks-core';
import {
    LoadTasksWidgets,
    TASK_DASHBOARD_WIDGET_BASE_CSS,
    TaskApprovalsWaitingWidgetComponent,
    TaskMyDayWidgetComponent,
    TaskQuickAddWidgetComponent,
    TaskUrgencyStripWidgetComponent,
    TasksMyDayWidgetDataService,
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
    return {
        ApprovalsWaitingOnMe: [
            makeTaskItem({
                ID: 'app-1',
                Name: 'Approve Cave Accreditation Audit',
                Priority: 'Critical',
                Type: 'Approval Request',
                IsApproval: true,
                PredictedSLARiskBand: 'High',
            }),
        ],
        Overdue: [
            makeTaskItem({
                ID: 'task-od-1',
                Name: 'Publish Q4 Allergen Guidance',
                Priority: 'Critical',
                DueAt: '2026-11-26T17:00:00.000Z',
            }),
        ],
        DueToday: [
            makeTaskItem({
                ID: 'task-dt-1',
                Name: 'Confirm Dairy Summit Schedule',
                Priority: 'High',
                DueAt: '2026-11-29T18:00:00.000Z',
            }),
        ],
        Upcoming: [
            makeTaskItem({
                ID: 'task-up-1',
                Name: 'Prepare Annual Compliance Brief',
                Priority: 'Low',
                DueAt: '2026-12-04T17:00:00.000Z',
            }),
        ],
        WaitingOnOthers: [],
        UrgencyCounts: {
            Overdue: 1,
            DueToday: 1,
            Upcoming: 1,
            Blocked: 0,
            WaitingOnOthers: 0,
            PendingApprovals: 1,
            SlaAtRisk: 1,
        },
        CallerPersonID: 'person-1',
        ResolvedOrganization: null,
        AsOfIso: '2026-11-29T12:00:00.000Z',
        ...overrides,
    };
}

describe('All 4 Tasks Home Widgets UI Primitives Contract (S4 Slice 2)', () => {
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
            imports: [
                TaskUrgencyStripWidgetComponent,
                TaskMyDayWidgetComponent,
                TaskQuickAddWidgetComponent,
                TaskApprovalsWaitingWidgetComponent,
            ],
            providers: [
                provideZonelessChangeDetection(),
                { provide: TasksMyDayWidgetDataService, useValue: TasksMyDayWidgetDataService.Instance },
            ],
        });
    });

    afterEach(() => {
        TasksMyDayWidgetDataService.Instance.reset();
        vi.restoreAllMocks();
    });

    it('verifies all 4 widget sources compose @memberjunction/ui-primitives-core/angular without re-exports or redundant card/badge CSS', () => {
        const here = dirname(fileURLToPath(import.meta.url));
        const widgetDir = resolve(here, '../tasks/dashboard-widgets');

        const widgetExpectations: ReadonlyArray<{
            file: string;
            requiredTags: readonly string[];
            forbiddenLegacyPatterns: readonly RegExp[];
        }> = [
            {
                file: 'task-urgency-strip-widget.component.ts',
                requiredTags: ['<mj-surface', '<mj-stat-tile', '<mj-badge'],
                forbiddenLegacyPatterns: [/\bmjt-pill\b/],
            },
            {
                file: 'task-my-day-widget.component.ts',
                requiredTags: ['<mj-card', '<mj-row', '<mj-badge'],
                forbiddenLegacyPatterns: [/<span[^>]*class="[^"]*mjt-pill/],
            },
            {
                file: 'task-quick-add-widget.component.ts',
                requiredTags: ['<mj-card', '<mj-badge', '<mj-icon'],
                forbiddenLegacyPatterns: [/\bmjt-qaw-prio-dot\b/, /<span[^>]*class="[^"]*mjt-pill/],
            },
            {
                file: 'task-approvals-waiting-widget.component.ts',
                requiredTags: ['<mj-card', '<mj-row', '<mj-badge'],
                forbiddenLegacyPatterns: [/<span[^>]*class="[^"]*mjt-pill/, /\.mjt-apw-row\s*\{[^}]*padding:/],
            },
        ];

        for (const entry of widgetExpectations) {
            const text = readFileSync(resolve(widgetDir, entry.file), 'utf8');
            expect(text).toContain("from '@memberjunction/ui-primitives-core/angular'");
            for (const tag of entry.requiredTags) {
                expect(text).toContain(tag);
            }
            for (const forbidden of entry.forbiddenLegacyPatterns) {
                expect(text).not.toMatch(forbidden);
            }
            expect(text).not.toMatch(/\bas\s+any\b|:\s*any\b/);
            expect(text).not.toMatch(/\bas\s+unknown\b/);
            expect(text).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
            expect(text).not.toMatch(/\brgba?\s*\(|\bhsla?\s*\(/i);
        }

        // Verify redundant hand-rolled card shell CSS was removed from task-widget-contract.ts
        expect(TASK_DASHBOARD_WIDGET_BASE_CSS).not.toMatch(/\.mjt-dw-shell\s*\{/);
        expect(TASK_DASHBOARD_WIDGET_BASE_CSS).not.toMatch(/\.mjt-dw-shell\.is-compact\s*\{/);
        expect(TASK_DASHBOARD_WIDGET_BASE_CSS).not.toMatch(/\.mjt-pill\b/);

        // Verify no re-exports of @memberjunction/ui-primitives-core from package entrypoints
        const publicApi = readFileSync(resolve(here, '../../public-api.ts'), 'utf8');
        const widgetsIndex = readFileSync(resolve(widgetDir, 'index.ts'), 'utf8');
        expect(publicApi).not.toContain('ui-primitives-core');
        expect(widgetsIndex).not.toContain('ui-primitives-core');
    });

    it('renders all 4 Tasks home widgets simultaneously in live DOM with cohesive single-read & QuickAdd refresh', async () => {
        const initialPayload = makeSampleMyDayOutput();
        const addedTask = makeTaskItem({
            ID: 'task-added-1',
            Name: 'Coordinate Winter Cheese Festival Logistics',
            Priority: 'High',
            DueAt: '2026-12-01T17:00:00.000Z',
        });
        const updatedPayload = makeSampleMyDayOutput({
            Upcoming: [...initialPayload.Upcoming, addedTask],
            UrgencyCounts: {
                ...initialPayload.UrgencyCounts,
                Upcoming: initialPayload.UrgencyCounts.Upcoming + 1,
            },
        });

        let callCount = 0;
        const executor = vi.fn<
            [TasksGetMyDayInput],
            Promise<RemoteOpResult<TasksGetMyDayOutput>>
        >(() => {
            callCount += 1;
            return Promise.resolve({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: callCount === 1 ? initialPayload : updatedPayload,
            });
        });
        TasksMyDayWidgetDataService.Instance.setExecutor(executor);

        const consoleErrorSpy = vi.spyOn(console, 'error');

        const urgencyFixture = TestBed.createComponent(TaskUrgencyStripWidgetComponent);
        const myDayFixture = TestBed.createComponent(TaskMyDayWidgetComponent);
        const approvalsFixture = TestBed.createComponent(TaskApprovalsWaitingWidgetComponent);
        const quickAddFixture = TestBed.createComponent(TaskQuickAddWidgetComponent);

        urgencyFixture.detectChanges();
        myDayFixture.detectChanges();
        approvalsFixture.detectChanges();
        quickAddFixture.detectChanges();

        await vi.waitFor(() => {
            expect(urgencyFixture.componentInstance.HasResolvedData).toBe(true);
            expect(myDayFixture.componentInstance.HasAnyItems).toBe(true);
            expect(approvalsFixture.componentInstance.HasVisibleItems).toBe(true);
        });

        urgencyFixture.detectChanges();
        myDayFixture.detectChanges();
        approvalsFixture.detectChanges();
        quickAddFixture.detectChanges();

        // Single shared RPC across all 4 widgets, zero console errors
        expect(executor).toHaveBeenCalledTimes(1);
        expect(consoleErrorSpy).not.toHaveBeenCalled();

        const urgencyRoot = urgencyFixture.nativeElement as HTMLElement;
        const myDayRoot = myDayFixture.nativeElement as HTMLElement;
        const approvalsRoot = approvalsFixture.nativeElement as HTMLElement;
        const quickAddRoot = quickAddFixture.nativeElement as HTMLElement;

        // Every widget renders its expected primitives in live DOM
        expect(urgencyRoot.querySelector('mj-surface.mj-surface')).not.toBeNull();
        expect(urgencyRoot.querySelectorAll('mj-stat-tile.mj-stat-tile')).toHaveLength(5);
        expect(urgencyRoot.querySelector('mj-badge.mj-badge')).not.toBeNull();

        expect(myDayRoot.querySelector('mj-card.mj-card')).not.toBeNull();
        expect(myDayRoot.querySelectorAll('mj-row.mj-row')).toHaveLength(3);
        expect(myDayRoot.querySelector('mj-badge.mj-badge')).not.toBeNull();

        expect(approvalsRoot.querySelector('mj-card.mj-card')).not.toBeNull();
        expect(approvalsRoot.querySelectorAll('mj-row.mj-row')).toHaveLength(1);
        expect(approvalsRoot.querySelector('mj-badge.mj-badge')).not.toBeNull();

        expect(quickAddRoot.querySelector('mj-card.mj-card')).not.toBeNull();
        expect(quickAddRoot.querySelector('mj-icon.mj-icon')).not.toBeNull();
        expect(quickAddRoot.querySelectorAll('mj-badge.mj-badge').length).toBeGreaterThanOrEqual(5);

        // QuickAdd submission invalidates and refreshes siblings cohesively
        quickAddFixture.componentInstance.CreateHandler = async () => ({
            taskId: addedTask.ID,
            deepLink: addedTask.DeepLink,
        });
        quickAddFixture.componentInstance.onTitleInputChange(addedTask.Name);
        await quickAddFixture.componentInstance.submit();

        urgencyFixture.detectChanges();
        myDayFixture.detectChanges();
        approvalsFixture.detectChanges();
        quickAddFixture.detectChanges();

        expect(executor).toHaveBeenCalledTimes(2);
        expect(
            urgencyRoot.querySelector('mj-stat-tile[data-bucket="Upcoming"] .mj-metric-value')?.textContent?.trim(),
        ).toBe('2');
        expect(myDayRoot.textContent).toContain('Coordinate Winter Cheese Festival Logistics');
        expect(quickAddRoot.querySelector('.mjt-qaw-feedback--success mj-icon')).not.toBeNull();

        urgencyFixture.destroy();
        myDayFixture.destroy();
        approvalsFixture.destroy();
        quickAddFixture.destroy();
    });
});
