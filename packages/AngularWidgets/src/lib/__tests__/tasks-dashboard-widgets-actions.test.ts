import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { RemoteOpResult } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import {
    TASKS_GET_MY_DAY_OP_KEY,
    type TasksGetMyDayInput,
    type TasksGetMyDayOutput,
    type TasksGetMyDayTaskItem,
} from '@mj-biz-apps/tasks-core';
import {
    BIZAPPS_TASKS_OWNING_APP,
    BIZAPPS_TASKS_WIDGET_CATEGORY,
    FormatTaskWidgetDueLabel,
    GetQuickAddDueBucketLabel,
    GetTaskDashboardWidgetEntry,
    GetTaskDashboardWidgetsForSize,
    GetTaskDashboardWidgetsForSurface,
    LoadTasksDashboardWidgets,
    LoadTasksWidgets,
    ResolveQuickAddDueDate,
    TASK_APPROVALS_WAITING_WIDGET_KEY,
    TASK_DASHBOARD_WIDGET_REGISTRY,
    TASK_MY_DAY_WIDGET_KEY,
    TASK_QUICK_ADD_DUE_BUCKETS,
    TASK_QUICK_ADD_PRIORITIES,
    TASK_QUICK_ADD_WIDGET_KEY,
    TASK_URGENCY_STRIP_BUCKET_KEYS,
    TASK_URGENCY_STRIP_WIDGET_KEY,
    TaskApprovalsWaitingWidgetComponent,
    TaskDashboardWidgetBase,
    TaskMyDayWidgetComponent,
    TaskQuickAddWidgetComponent,
    TaskUrgencyStripWidgetComponent,
    TasksMyDayWidgetDataService,
    type TaskQuickAddActionEvent,
    type TaskQuickAddSubmitEvent,
    type TaskUrgencyStripActionEvent,
    type TaskUrgencyStripBucketKey,
} from '../tasks/index.js';

function makeTaskItem(overrides: Partial<TasksGetMyDayTaskItem> = {}): TasksGetMyDayTaskItem {
    return {
        ID: '11111111-1111-4111-8111-111111111111',
        Name: 'Review Q4 Vendor Renewal',
        Status: 'Open',
        Priority: 'High',
        Visibility: 'Team',
        DueAt: '2026-11-29T17:00:00.000Z',
        PercentComplete: 0,
        TypeID: '22222222-2222-4222-8222-222222222222',
        Type: 'General Task',
        Category: 'Operations',
        OrganizationID: '33333333-3333-4333-8333-333333333333',
        Organization: 'Northwind Holdings',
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
    const approval1 = makeTaskItem({
        ID: 'app-1',
        Name: 'Approve Master Services Agreement',
        Priority: 'Critical',
        Type: 'Approval Request',
        Category: 'Legal',
        Organization: 'Acme Enterprise',
        DueAt: '2026-11-28T17:00:00.000Z',
        PredictedSLARiskBand: 'High',
        IsApproval: true,
    });
    const overdueTask = makeTaskItem({
        ID: 'task-od-1',
        Name: 'Submit Security Audit Evidence',
        Priority: 'Critical',
        DueAt: '2026-11-26T17:00:00.000Z',
        Status: 'Blocked',
        BlockedReason: 'Waiting on SOC2 PDF',
    });
    const dueTodayTask = makeTaskItem({
        ID: 'task-dt-1',
        Name: 'Finalize Sprint Release Notes',
        Priority: 'High',
        DueAt: '2026-11-29T18:00:00.000Z',
    });
    const upcomingTask = makeTaskItem({
        ID: 'task-up-1',
        Name: 'Prepare Board Operations Deck',
        Priority: 'Low',
        DueAt: '2026-12-04T17:00:00.000Z',
    });
    const waitingTask = makeTaskItem({
        ID: 'task-wait-1',
        Name: 'Confirm Vendor Compliance Questionnaire',
        Priority: 'Medium',
        DueAt: '2026-12-02T17:00:00.000Z',
    });

    return {
        ApprovalsWaitingOnMe: [approval1],
        Overdue: [overdueTask],
        DueToday: [dueTodayTask],
        Upcoming: [upcomingTask],
        WaitingOnOthers: [waitingTask],
        UrgencyCounts: {
            Overdue: 2,
            DueToday: 3,
            Upcoming: 4,
            Blocked: 1,
            WaitingOnOthers: 5,
            PendingApprovals: 1,
            SlaAtRisk: 1,
        },
        CallerPersonID: 'person-1',
        ResolvedOrganization: null,
        AsOfIso: '2026-11-29T12:00:00.000Z',
        ...overrides,
    };
}

interface Deferred<T> {
    promise: Promise<T>;
    resolve: (value: T) => void;
    reject: (reason: Error) => void;
}

function createDeferred<T>(): Deferred<T> {
    let resolveFn: (value: T) => void = () => undefined;
    let rejectFn: (reason: Error) => void = () => undefined;
    const promise = new Promise<T>((resolve, reject) => {
        resolveFn = resolve;
        rejectFn = reject;
    });
    return { promise, resolve: resolveFn, reject: rejectFn };
}

describe('Tasks Dashboard Widgets Actions & Registry (Slice 2)', () => {
    let dataService: TasksMyDayWidgetDataService;

    beforeEach(() => {
        LoadTasksWidgets();
        dataService = TasksMyDayWidgetDataService.Instance;
        dataService.reset();
    });

    afterEach(() => {
        dataService.reset();
        vi.restoreAllMocks();
    });

    describe('TaskUrgencyStripWidgetComponent (S2-AC-1)', () => {
        it('is registered via @RegisterClass under TaskDashboardWidgetBase with P13 metadata', () => {
            const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
                TaskDashboardWidgetBase,
                TASK_URGENCY_STRIP_WIDGET_KEY,
            );
            expect(reg).toBeDefined();
            expect(reg?.SubClass).toBe(TaskUrgencyStripWidgetComponent);
            expect(TaskUrgencyStripWidgetComponent.WidgetMetadata.title).toBe('Urgency strip');
            expect(TaskUrgencyStripWidgetComponent.WidgetMetadata.supportedSurfaces).toContain('tray');
            expect(TaskUrgencyStripWidgetComponent.WidgetMetadata.supportedSurfaces).toContain(
                'desktop-widget',
            );
        });

        it('renders all five UrgencyCounts pills from TasksMyDayWidgetDataService and maps semantic tones', async () => {
            const payload = makeSampleMyDayOutput();
            const executor = vi.fn<
                [TasksGetMyDayInput],
                Promise<RemoteOpResult<TasksGetMyDayOutput>>
            >().mockResolvedValue({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: payload,
            });
            dataService.setExecutor(executor);

            const widget = new TaskUrgencyStripWidgetComponent();
            widget.ngOnInit();

            await vi.waitFor(() => {
                expect(widget.HasResolvedData).toBe(true);
            });

            expect(widget.Pills.map((p) => p.key)).toEqual([...TASK_URGENCY_STRIP_BUCKET_KEYS]);
            expect(widget.Pills.map((p) => ({ key: p.key, count: p.count }))).toEqual([
                { key: 'Overdue', count: 2 },
                { key: 'DueToday', count: 3 },
                { key: 'ApprovalsWaiting', count: 1 },
                { key: 'WaitingOnOthers', count: 5 },
                { key: 'Upcoming', count: 4 },
            ]);
            expect(widget.TotalCount).toBe(15);

            expect(widget.getPillToneClass(widget.Pills[0])).toBe('mjt-usw-pill--error');
            expect(widget.getPillToneClass(widget.Pills[1])).toBe('mjt-usw-pill--warning');
            expect(widget.getPillToneClass(widget.Pills[2])).toBe('mjt-usw-pill--brand');
            expect(widget.getPillToneClass(widget.Pills[3])).toBe('mjt-usw-pill--neutral');
            expect(widget.getPillToneClass(widget.Pills[4])).toBe('mjt-usw-pill--info');

            // Zero counts fall back to neutral tone when inactive
            widget.CountsOverride = {
                Overdue: 0,
                DueToday: 0,
                PendingApprovals: 0,
                WaitingOnOthers: 0,
                Upcoming: 0,
            };
            expect(widget.TotalCount).toBe(0);
            for (const pill of widget.Pills) {
                expect(widget.getPillToneClass(pill)).toBe('mjt-usw-pill--neutral');
            }

            widget.ngOnDestroy();
        });

        it('emits typed filter and navigate actionRequested intents on click and adapts to compact layouts', () => {
            const widget = new TaskUrgencyStripWidgetComponent();
            widget.AutoLoad = false;
            widget.QueryInput = { OrganizationID: 'org-1' };
            widget.CountsOverride = {
                Overdue: 4,
                DueToday: 2,
                PendingApprovals: 3,
                WaitingOnOthers: 1,
                Upcoming: 6,
            };
            widget.ngOnInit();

            const actions: TaskUrgencyStripActionEvent[] = [];
            const filters: Array<TaskUrgencyStripBucketKey | null> = [];
            widget.actionRequested.subscribe((e) => actions.push(e));
            widget.filterChanged.subscribe((f) => filters.push(f));

            const clickEvent = new Event('click');
            const stopSpy = vi.spyOn(clickEvent, 'stopPropagation');

            // 1. Click Overdue pill in default filter mode
            widget.onPillClick('Overdue', clickEvent);
            expect(stopSpy).toHaveBeenCalledTimes(1);
            expect(widget.ActiveBucket).toBe('Overdue');
            expect(filters).toEqual(['Overdue']);
            expect(actions[0]).toEqual({
                action: 'filter',
                bucket: 'Overdue',
                activeBucket: 'Overdue',
                count: 4,
                targetView: 'my-tasks',
                deepLink: '/resource/app/Tasks/MyTasks?bucket=overdue',
                queryInput: { OrganizationID: 'org-1' },
            });

            // 2. Clicking same pill again clears the active filter
            widget.onPillClick('Overdue');
            expect(widget.ActiveBucket).toBeNull();
            expect(filters).toEqual(['Overdue', null]);
            expect(actions[1]).toMatchObject({
                action: 'filter',
                bucket: 'Overdue',
                activeBucket: null,
            });

            // 3. ClickMode = 'navigate' emits typed navigation intent
            widget.ClickMode = 'navigate';
            widget.onPillClick('ApprovalsWaiting');
            expect(actions[2]).toEqual({
                action: 'navigate',
                bucket: 'ApprovalsWaiting',
                activeBucket: null,
                count: 3,
                targetView: 'approvals',
                deepLink: '/resource/app/Tasks/Approvals',
                queryInput: { OrganizationID: 'org-1' },
            });

            // 4. clearFilter() resets active bucket in filter mode & modifier-click emits navigate
            widget.ClickMode = 'filter';
            widget.onPillClick('DueToday');
            expect(widget.ActiveBucket).toBe('DueToday');
            widget.clearFilter();
            expect(widget.ActiveBucket).toBeNull();
            expect(actions[4]).toMatchObject({
                action: 'filter',
                bucket: 'DueToday',
                activeBucket: null,
            });

            const metaClick = Object.assign(new Event('click'), { metaKey: true });
            widget.onPillClick('WaitingOnOthers', metaClick);
            expect(actions[5]).toMatchObject({
                action: 'navigate',
                bucket: 'WaitingOnOthers',
                targetView: 'delegated',
            });

            // 5. Compact tray & desktop-widget adaptation
            expect(widget.IsCompactMode).toBe(false);
            widget.SurfaceKind = 'tray';
            expect(widget.IsCompactMode).toBe(true);
            widget.SurfaceKind = 'desktop-widget';
            expect(widget.IsCompactMode).toBe(true);
            widget.SurfaceKind = 'home';
            widget.SizeClass = 'compact';
            expect(widget.IsCompactMode).toBe(true);

            widget.ngOnDestroy();
        });

        it('supports manual refresh(true) and surfaces loading and error states', async () => {
            const executor = vi
                .fn<[TasksGetMyDayInput], Promise<RemoteOpResult<TasksGetMyDayOutput>>>()
                .mockResolvedValueOnce({
                    Success: false,
                    ResultCode: 'SERVICE_UNAVAILABLE',
                    ErrorMessage: 'Urgency service offline',
                })
                .mockResolvedValueOnce({
                    Success: true,
                    ResultCode: 'SUCCESS',
                    Output: makeSampleMyDayOutput(),
                });
            dataService.setExecutor(executor);

            const widget = new TaskUrgencyStripWidgetComponent();
            widget.AutoLoad = false;
            widget.ngOnInit();

            await widget.refresh(true);
            expect(widget.ErrorMessage).toBe('Urgency service offline');
            expect(widget.HasResolvedData).toBe(false);

            await widget.refresh(true);
            expect(widget.ErrorMessage).toBeNull();
            expect(widget.HasResolvedData).toBe(true);
            expect(widget.TotalCount).toBe(15);

            widget.ngOnDestroy();
        });
    });

    describe('TaskQuickAddWidgetComponent (S2-AC-2)', () => {
        it('is registered via @RegisterClass under TaskDashboardWidgetBase with P13 metadata', () => {
            const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
                TaskDashboardWidgetBase,
                TASK_QUICK_ADD_WIDGET_KEY,
            );
            expect(reg).toBeDefined();
            expect(reg?.SubClass).toBe(TaskQuickAddWidgetComponent);
            expect(TaskQuickAddWidgetComponent.WidgetMetadata.title).toBe('Quick add');
            expect(TaskQuickAddWidgetComponent.WidgetMetadata.supportedSurfaces).toContain(
                'desktop-widget',
            );
        });

        it('computes deterministic UTC due dates for today, tomorrow, and next-week buckets', () => {
            expect(TASK_QUICK_ADD_DUE_BUCKETS).toEqual(['today', 'tomorrow', 'next-week']);
            expect(TASK_QUICK_ADD_PRIORITIES).toEqual(['Low', 'Medium', 'High', 'Critical']);
            expect(GetQuickAddDueBucketLabel('today')).toBe('Today');
            expect(GetQuickAddDueBucketLabel('tomorrow')).toBe('Tomorrow');
            expect(GetQuickAddDueBucketLabel('next-week')).toBe('Next week');

            const ref = new Date('2026-11-29T12:00:00.000Z');
            const today = ResolveQuickAddDueDate('today', ref);
            const tomorrow = ResolveQuickAddDueDate('tomorrow', ref);
            const nextWeek = ResolveQuickAddDueDate('next-week', ref);

            expect(FormatTaskWidgetDueLabel(today.toISOString(), ref).label).toBe('Due today');
            expect(FormatTaskWidgetDueLabel(tomorrow.toISOString(), ref).label).toBe('Due tomorrow');
            expect(nextWeek.toISOString()).toBe('2026-12-06T17:00:00.000Z');
        });

        it('applies -webkit-app-region: no-drag for desktop surface safety and supports compact layouts', () => {
            const here = dirname(fileURLToPath(import.meta.url));
            const source = readFileSync(
                resolve(here, '../tasks/dashboard-widgets/task-quick-add-widget.component.ts'),
                'utf8',
            );
            expect(source).toMatch(/-webkit-app-region:\s*no-drag/);

            const widget = new TaskQuickAddWidgetComponent();
            expect(widget.IsCompactMode).toBe(false);
            widget.SurfaceKind = 'desktop-widget';
            expect(widget.IsCompactMode).toBe(true);
            widget.SurfaceKind = 'tray';
            expect(widget.IsCompactMode).toBe(true);
        });

        it('validates empty titles, blocks read-only/IME submits, and submits on Enter with pluggable CreateHandler + cache invalidation', async () => {
            const widget = new TaskQuickAddWidgetComponent();
            widget.SurfaceKind = 'desktop-widget';
            widget.PlacementId = 'tray-quick-add-1';
            widget.QueryInput = { OrganizationID: 'org-northwind' };
            widget.ngOnInit();

            const submitted: TaskQuickAddSubmitEvent[] = [];
            const actions: TaskQuickAddActionEvent[] = [];
            widget.quickAddSubmitted.subscribe((e) => submitted.push(e));
            widget.actionRequested.subscribe((e) => actions.push(e));

            // 1. Blank/whitespace title -> inline validation, no emission
            widget.onTitleInputChange('   ');
            expect(await widget.submit()).toBe(false);
            expect(widget.ValidationMessage).toBe('Enter a task title to add.');
            expect(submitted).toHaveLength(0);

            // 2. IME composition Enter is ignored
            widget.onTitleInputChange('Draft title');
            widget.onKeyDown({
                key: 'Enter',
                shiftKey: false,
                isComposing: true,
                keyCode: 229,
            });
            expect(submitted).toHaveLength(0);

            // 3. Pluggable CreateHandler succeeds, emits typed events, resets input, invalidates cache
            const createHandler = vi.fn().mockResolvedValue({
                taskId: 'task-new-99',
                deepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/task-new-99',
            });
            widget.CreateHandler = createHandler;
            const invalidateSpy = vi.spyOn(dataService, 'invalidate');

            widget.onTitleInputChange('  Finalize Q4 budget review  ');
            widget.setDueBucket('tomorrow');
            widget.setPriority('High');

            const preventDefault = vi.fn();
            widget.onKeyDown({
                key: 'Enter',
                shiftKey: false,
                isComposing: false,
                keyCode: 13,
                preventDefault,
            });

            await vi.waitFor(() => {
                expect(submitted).toHaveLength(1);
            });

            expect(preventDefault).toHaveBeenCalledTimes(1);
            expect(createHandler).toHaveBeenCalledTimes(1);
            expect(invalidateSpy).toHaveBeenCalledTimes(1);
            expect(submitted[0]).toMatchObject({
                title: 'Finalize Q4 budget review',
                dueBucket: 'tomorrow',
                priority: 'High',
                queryInput: { OrganizationID: 'org-northwind' },
                surfaceKind: 'desktop-widget',
                placementId: 'tray-quick-add-1',
            });
            expect(actions[0]).toMatchObject({
                action: 'quick-add',
                title: 'Finalize Q4 budget review',
                dueBucket: 'tomorrow',
                priority: 'High',
                taskId: 'task-new-99',
                deepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/task-new-99',
            });
            expect(widget.TitleDraft).toBe('');
            expect(widget.SuccessMessage).toBe('Added "Finalize Q4 budget review"');
            expect(widget.ErrorMessage).toBeNull();
        });

        it('surfaces CreateHandler failures without clearing user draft and skips cache invalidation', async () => {
            const widget = new TaskQuickAddWidgetComponent();
            widget.ngOnInit();
            const invalidateSpy = vi.spyOn(dataService, 'invalidate');
            widget.CreateHandler = vi.fn().mockRejectedValue(new Error('Permission denied to create task'));

            const submitted: TaskQuickAddSubmitEvent[] = [];
            widget.quickAddSubmitted.subscribe((e) => submitted.push(e));

            widget.onTitleInputChange('Prepare quarterly risk memo');
            const ok = await widget.submit();

            expect(ok).toBe(false);
            expect(widget.ErrorMessage).toBe('Permission denied to create task');
            expect(widget.TitleDraft).toBe('Prepare quarterly risk memo');
            expect(submitted).toHaveLength(0);
            expect(invalidateSpy).not.toHaveBeenCalled();
            expect(widget.IsSubmitting).toBe(false);
        });

        it('blocks submission when ReadOnly is true', async () => {
            const widget = new TaskQuickAddWidgetComponent();
            widget.ReadOnly = true;
            widget.ngOnInit();
            widget.onTitleInputChange('Blocked read-only task');

            expect(widget.EffectiveReadOnly).toBe(true);
            expect(await widget.submit()).toBe(false);
        });
    });

    describe('TASK_DASHBOARD_WIDGET_REGISTRY & ClassFactory Discovery (S2-AC-3)', () => {
        it('exports complete typed metadata for all 4 BizApps Tasks widgets', () => {
            expect(TASK_DASHBOARD_WIDGET_REGISTRY).toHaveLength(4);
            expect(TASK_DASHBOARD_WIDGET_REGISTRY.map((w) => w.title)).toEqual([
                'Approvals waiting on me',
                'My day',
                'Urgency strip',
                'Quick add',
            ]);

            for (const entry of TASK_DASHBOARD_WIDGET_REGISTRY) {
                expect(entry.owningApp).toBe(BIZAPPS_TASKS_OWNING_APP);
                expect(entry.owningApp).toBe('BizAppsTasks');
                expect(entry.category).toBe(BIZAPPS_TASKS_WIDGET_CATEGORY);
                expect(entry.category).toBe('Tasks');
                expect(entry.remoteOperationKey).toBe(TASKS_GET_MY_DAY_OP_KEY);
                expect(entry.remoteOperationKey).toBe('BizAppsTasks.GetMyDay');
                expect(entry.supportedSizes.length).toBeGreaterThan(0);
                expect(entry.supportedSurfaces).toEqual(
                    expect.arrayContaining(['home', 'dashboard', 'tray', 'desktop-widget', 'companion']),
                );
                expect(GetTaskDashboardWidgetEntry(entry.widgetId)).toBe(entry);
                expect(GetTaskDashboardWidgetEntry(entry.name)).toBe(entry);
            }

            expect(GetTaskDashboardWidgetsForSurface('desktop-widget')).toHaveLength(4);
            expect(GetTaskDashboardWidgetsForSize('tall')).toHaveLength(2);
            expect(GetTaskDashboardWidgetsForSize('compact')).toHaveLength(4);
        });

        it('retains and resolves all 4 @RegisterClass registrations via LoadTasksWidgets() and LoadTasksDashboardWidgets()', () => {
            LoadTasksDashboardWidgets();
            const expectedKeys = [
                TASK_APPROVALS_WAITING_WIDGET_KEY,
                TASK_MY_DAY_WIDGET_KEY,
                TASK_URGENCY_STRIP_WIDGET_KEY,
                TASK_QUICK_ADD_WIDGET_KEY,
            ];

            for (const key of expectedKeys) {
                const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
                    TaskDashboardWidgetBase,
                    key,
                );
                expect(reg).toBeDefined();
                const instance = MJGlobal.Instance.ClassFactory.CreateInstance<TaskDashboardWidgetBase>(
                    TaskDashboardWidgetBase,
                    key,
                );
                expect(instance).toBeInstanceOf(TaskDashboardWidgetBase);
            }
        });
    });

    describe('Cross-Widget Integration Fixture (S2-ART-3)', () => {
        it('shares 1 BizAppsTasks.GetMyDay read across all 4 widgets and updates all siblings cohesively after Quick add', async () => {
            const initialDeferred = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const updatedTask = makeTaskItem({
                ID: 'task-created-1',
                Name: 'Finalize Q4 budget review',
                Priority: 'High',
                DueAt: '2026-11-30T17:00:00.000Z',
            });

            const initialPayload = makeSampleMyDayOutput();
            const updatedPayload = makeSampleMyDayOutput({
                Upcoming: [...initialPayload.Upcoming, updatedTask],
                UrgencyCounts: {
                    ...initialPayload.UrgencyCounts,
                    Upcoming: initialPayload.UrgencyCounts.Upcoming + 1,
                },
                AsOfIso: '2026-11-29T12:05:00.000Z',
            });

            let callCount = 0;
            const executor = vi.fn<
                [TasksGetMyDayInput],
                Promise<RemoteOpResult<TasksGetMyDayOutput>>
            >(() => {
                callCount += 1;
                if (callCount === 1) {
                    return initialDeferred.promise;
                }
                return Promise.resolve({
                    Success: true,
                    ResultCode: 'SUCCESS',
                    Output: updatedPayload,
                });
            });
            dataService.setExecutor(executor);

            // Mount all 4 widgets concurrently
            const approvalsWidget = new TaskApprovalsWaitingWidgetComponent();
            const myDayWidget = new TaskMyDayWidgetComponent();
            const urgencyWidget = new TaskUrgencyStripWidgetComponent();
            const quickAddWidget = new TaskQuickAddWidgetComponent();

            approvalsWidget.ngOnInit();
            myDayWidget.ngOnInit();
            urgencyWidget.ngOnInit();
            quickAddWidget.ngOnInit();

            // Strictly 1 RPC call shared across Approvals, MyDay, and UrgencyStrip
            expect(executor).toHaveBeenCalledTimes(1);

            initialDeferred.resolve({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: initialPayload,
            });

            await vi.waitFor(() => {
                expect(approvalsWidget.HasVisibleItems).toBe(true);
                expect(myDayWidget.HasAnyItems).toBe(true);
                expect(urgencyWidget.HasResolvedData).toBe(true);
            });

            expect(executor).toHaveBeenCalledTimes(1);
            expect(urgencyWidget.Pills.find((p) => p.key === 'Upcoming')?.count).toBe(4);
            expect(myDayWidget.Buckets.find((b) => b.key === 'upcoming')?.items).toHaveLength(1);

            // User submits Quick add via keyboard Enter with pluggable create handler
            const quickAddEvents: TaskQuickAddSubmitEvent[] = [];
            quickAddWidget.quickAddSubmitted.subscribe((e) => quickAddEvents.push(e));
            quickAddWidget.CreateHandler = async (payload) => ({
                taskId: updatedTask.ID,
                deepLink: `/resource/record/MJ_BizApps_Tasks%3A%20Tasks/${updatedTask.ID}`,
            });

            quickAddWidget.onTitleInputChange('Finalize Q4 budget review');
            quickAddWidget.setDueBucket('tomorrow');
            quickAddWidget.setPriority('High');
            quickAddWidget.onKeyDown({
                key: 'Enter',
                shiftKey: false,
                isComposing: false,
                keyCode: 13,
            });

            await vi.waitFor(() => {
                expect(quickAddEvents).toHaveLength(1);
                expect(urgencyWidget.Pills.find((p) => p.key === 'Upcoming')?.count).toBe(5);
            });

            // Exactly 1 additional RPC refreshed all sibling widgets
            expect(executor).toHaveBeenCalledTimes(2);
            expect(
                myDayWidget.Buckets.find((b) => b.key === 'upcoming')?.items.map((i) => i.Name),
            ).toContain('Finalize Q4 budget review');
            expect(approvalsWidget.TotalCount).toBe(1);
            expect(quickAddWidget.TitleDraft).toBe('');

            approvalsWidget.ngOnDestroy();
            myDayWidget.ngOnDestroy();
            urgencyWidget.ngOnDestroy();
        });
    });

    describe('Layering, CSS token, trademark, and standards compliance (S2-AC-4)', () => {
        it('enforces zero Explorer/Router imports, zero localStorage, zero any/unknown casts, zero raw colors, and zero prohibited terms', () => {
            const here = dirname(fileURLToPath(import.meta.url));
            const widgetDir = resolve(here, '../tasks/dashboard-widgets');
            const files = [
                'task-widget-contract.ts',
                'tasks-my-day-widget-data.service.ts',
                'task-approvals-waiting-widget.component.ts',
                'task-my-day-widget.component.ts',
                'task-urgency-strip-widget.component.ts',
                'task-quick-add-widget.component.ts',
                'task-dashboard-widget-registry.ts',
                'index.ts',
            ];

            const prohibitedBrandTerms = new RegExp(
                `\\b(?:${[
                    'Asa' + 'na',
                    '15' + 'Five',
                    'Ret' + 'ina',
                    'E' + 'OS',
                    'L' + '10',
                    'I' + 'DS',
                    'OP' + 'SP',
                    'Rhy' + 'thm',
                ].join('|')})\\b`,
            );

            for (const name of files) {
                const text = readFileSync(resolve(widgetDir, name), 'utf8');
                expect(text).not.toMatch(/\blocalStorage\b/);
                expect(text).not.toMatch(/\bsessionStorage\b/);
                expect(text).not.toMatch(/@angular\/router/);
                expect(text).not.toMatch(/ng-explorer|ng-shared|tasks-ng['"]/);
                expect(text).not.toMatch(/\.\s*(?:Get|Set)\s*\(/);
                expect(text).not.toMatch(/\bas\s+any\b|:\s*any\b/);
                expect(text).not.toMatch(/\bas\s+unknown\b/);
                expect(text).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
                expect(text).not.toMatch(/\brgba?\s*\(|\bhsla?\s*\(/i);
                expect(text).not.toMatch(prohibitedBrandTerms);
            }
        });
    });
});
