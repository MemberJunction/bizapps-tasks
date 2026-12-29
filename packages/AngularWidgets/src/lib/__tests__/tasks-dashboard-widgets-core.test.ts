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
    BuildTasksMyDayCacheKey,
    LoadTasksWidgets,
    NormalizeTasksMyDayInput,
    TASK_APPROVALS_WAITING_WIDGET_KEY,
    TASK_MY_DAY_WIDGET_KEY,
    TaskApprovalsWaitingWidgetComponent,
    TaskDashboardWidgetBase,
    TaskMyDayWidgetComponent,
    TasksMyDayWidgetDataService,
    FormatTaskWidgetDueLabel,
    GetTaskPriorityPillClass,
    IsCompactTaskWidgetSurface,
    type TaskWidgetActionEvent,
    type TaskWidgetRecordOpenEvent,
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
    const approval2 = makeTaskItem({
        ID: 'app-2',
        Name: 'Sign Off Cloud Budget Increase',
        Priority: 'Medium',
        Type: 'Budget Sign-off',
        Category: 'Finance',
        Organization: null,
        DueAt: '2026-12-03T17:00:00.000Z',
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

    return {
        ApprovalsWaitingOnMe: [approval1, approval2],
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
            PendingApprovals: 2,
            SlaAtRisk: 1,
        },
        CallerPersonID: 'person-1',
        ResolvedOrganization: null,
        AsOfIso: '2026-11-29T12:00:00.000Z',
        ...overrides,
    };
}

function makeEmptyOutput(): TasksGetMyDayOutput {
    return {
        ApprovalsWaitingOnMe: [],
        Overdue: [],
        DueToday: [],
        Upcoming: [],
        WaitingOnOthers: [],
        UrgencyCounts: {
            Overdue: 0,
            DueToday: 0,
            Upcoming: 0,
            Blocked: 0,
            WaitingOnOthers: 0,
            PendingApprovals: 0,
            SlaAtRisk: 0,
        },
        CallerPersonID: 'person-1',
        ResolvedOrganization: null,
        AsOfIso: '2026-11-29T12:00:00.000Z',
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

describe('Tasks Dashboard Widgets Core (Slice 1)', () => {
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

    describe('Widget contract helpers', () => {
        it('detects compact surface mode across surface kinds, size classes, and host context', () => {
            expect(IsCompactTaskWidgetSurface('home', 'md')).toBe(false);
            expect(IsCompactTaskWidgetSurface('dashboard', 'lg')).toBe(false);
            expect(IsCompactTaskWidgetSurface('tray', 'md')).toBe(true);
            expect(IsCompactTaskWidgetSurface('desktop-widget', 'lg')).toBe(true);
            expect(IsCompactTaskWidgetSurface('home', 'compact')).toBe(true);
            expect(IsCompactTaskWidgetSurface('home', 'sm')).toBe(true);
            expect(IsCompactTaskWidgetSurface('home', 'md', true)).toBe(true);
            expect(IsCompactTaskWidgetSurface('home', 'md', false, { isCompact: true })).toBe(true);
        });

        it('maps task priorities and formats UTC due labels deterministically', () => {
            expect(GetTaskPriorityPillClass('Critical')).toBe('mjt-pill--error');
            expect(GetTaskPriorityPillClass('High')).toBe('mjt-pill--warning');
            expect(GetTaskPriorityPillClass('Medium')).toBe('mjt-pill--info');
            expect(GetTaskPriorityPillClass('Low')).toBe('mjt-pill--neutral');

            const ref = new Date('2026-11-29T12:00:00.000Z');
            expect(FormatTaskWidgetDueLabel(null, ref)).toEqual({
                label: 'No due date',
                isOverdue: false,
                isDueToday: false,
            });
            expect(FormatTaskWidgetDueLabel('2026-11-29T23:00:00.000Z', ref)).toEqual({
                label: 'Due today',
                isOverdue: false,
                isDueToday: true,
            });
            expect(FormatTaskWidgetDueLabel('2026-11-30T09:00:00.000Z', ref)).toEqual({
                label: 'Due tomorrow',
                isOverdue: false,
                isDueToday: false,
            });
            expect(FormatTaskWidgetDueLabel('2026-11-28T09:00:00.000Z', ref)).toEqual({
                label: 'Overdue (yesterday)',
                isOverdue: true,
                isDueToday: false,
            });
            expect(FormatTaskWidgetDueLabel('2026-11-20T09:00:00.000Z', ref)).toEqual({
                label: 'Overdue · Nov 20',
                isOverdue: true,
                isDueToday: false,
            });
        });
    });

    describe('TasksMyDayWidgetDataService (S1-AC-1)', () => {
        it('normalizes equivalent inputs into identical cache keys', () => {
            expect(BuildTasksMyDayCacheKey(undefined)).toBe(BuildTasksMyDayCacheKey({}));
            expect(
                BuildTasksMyDayCacheKey({ OrganizationID: '  ORG-ABC  ', HorizonDays: 7.9 }),
            ).toBe(BuildTasksMyDayCacheKey({ OrganizationID: 'org-abc', HorizonDays: 7 }));
            expect(NormalizeTasksMyDayInput({ OrganizationName: '  ' })).toEqual({});
        });

        it('coalesces concurrent in-flight requests into exactly 1 remote call', async () => {
            const deferred = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const executor = vi.fn<
                [TasksGetMyDayInput],
                Promise<RemoteOpResult<TasksGetMyDayOutput>>
            >(() => deferred.promise);
            dataService.setExecutor(executor);

            const p1 = dataService.load();
            const p2 = dataService.load({});
            const p3 = dataService.load({ OrganizationID: '  ' });

            expect(executor).toHaveBeenCalledTimes(1);
            expect(dataService.getSnapshot().loading).toBe(true);

            const payload = makeSampleMyDayOutput();
            deferred.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payload });

            const [s1, s2, s3] = await Promise.all([p1, p2, p3]);
            expect(s1.status).toBe('loaded');
            expect(s1.data).toEqual(payload);
            expect(s2.data).toEqual(payload);
            expect(s3.data).toEqual(payload);
            expect(executor).toHaveBeenCalledTimes(1);
        });

        it('serves warm responses within TTL and re-fetches after TTL expiry, refresh(true), or invalidate()', async () => {
            let nowMs = 1_000_000;
            const payload1 = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T10:00:00.000Z' });
            const payload2 = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T10:01:00.000Z' });
            const payload3 = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T10:02:00.000Z' });
            const payload4 = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T10:03:00.000Z' });

            const executor = vi
                .fn<[TasksGetMyDayInput], Promise<RemoteOpResult<TasksGetMyDayOutput>>>()
                .mockResolvedValueOnce({ Success: true, ResultCode: 'SUCCESS', Output: payload1 })
                .mockResolvedValueOnce({ Success: true, ResultCode: 'SUCCESS', Output: payload2 })
                .mockResolvedValueOnce({ Success: true, ResultCode: 'SUCCESS', Output: payload3 })
                .mockResolvedValueOnce({ Success: true, ResultCode: 'SUCCESS', Output: payload4 });

            dataService.configure({
                ttlMs: 10_000,
                clock: () => nowMs,
                executor,
            });

            // 1. Cold load -> remote call #1
            const first = await dataService.load();
            expect(first.isFromCache).toBe(false);
            expect(first.data?.AsOfIso).toBe('2026-11-29T10:00:00.000Z');
            expect(executor).toHaveBeenCalledTimes(1);

            // 2. Within TTL -> cached, 0 extra remote calls
            nowMs += 5_000;
            const cached = await dataService.load();
            expect(cached.isFromCache).toBe(true);
            expect(cached.data?.AsOfIso).toBe('2026-11-29T10:00:00.000Z');
            expect(executor).toHaveBeenCalledTimes(1);

            // refresh(false) respects TTL cache
            const softRefresh = await dataService.refresh(false);
            expect(softRefresh.isFromCache).toBe(true);
            expect(executor).toHaveBeenCalledTimes(1);

            // 3. TTL expired -> remote call #2
            nowMs += 6_000;
            const afterExpiry = await dataService.load();
            expect(afterExpiry.isFromCache).toBe(false);
            expect(afterExpiry.data?.AsOfIso).toBe('2026-11-29T10:01:00.000Z');
            expect(executor).toHaveBeenCalledTimes(2);

            // 4. refresh(true) forces remote call #3 despite warm cache
            nowMs += 1_000;
            const forced = await dataService.refresh(true);
            expect(forced.isFromCache).toBe(false);
            expect(forced.data?.AsOfIso).toBe('2026-11-29T10:02:00.000Z');
            expect(executor).toHaveBeenCalledTimes(3);

            // 5. invalidate() clears cache so next load() executes remote call #4
            dataService.invalidate();
            const afterInvalidate = await dataService.load();
            expect(afterInvalidate.isFromCache).toBe(false);
            expect(afterInvalidate.data?.AsOfIso).toBe('2026-11-29T10:03:00.000Z');
            expect(executor).toHaveBeenCalledTimes(4);
        });

        it('invokes ExecuteRemoteOperation or RouteOperation on configured provider and surfaces errors without caching', async () => {
            const executeRemoteOperation = vi.fn().mockResolvedValue({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: makeSampleMyDayOutput(),
            });
            const routeOperationSpy = vi.fn().mockResolvedValue({
                Success: false,
                ResultCode: 'FORBIDDEN',
                ErrorMessage: 'Access denied to GetMyDay',
            });

            dataService.setProvider({ ExecuteRemoteOperation: executeRemoteOperation });
            const okSnap = await dataService.load({ HorizonDays: 5 });
            expect(okSnap.status).toBe('loaded');
            expect(executeRemoteOperation).toHaveBeenCalledWith(TASKS_GET_MY_DAY_OP_KEY, {
                HorizonDays: 5,
            });

            dataService.reset();
            dataService.setProvider({ RouteOperation: routeOperationSpy });

            const errSnap = await dataService.load({ MaxItems: 10 });
            expect(errSnap.status).toBe('error');
            expect(errSnap.error).toBe('Access denied to GetMyDay');
            expect(routeOperationSpy).toHaveBeenCalledTimes(1);

            // Failed responses must NOT be cached — retry triggers another call
            routeOperationSpy.mockRejectedValueOnce(new Error('Network offline'));
            const thrownSnap = await dataService.load({ MaxItems: 10 });
            expect(thrownSnap.status).toBe('error');
            expect(thrownSnap.error).toBe('Network offline');
            expect(routeOperationSpy).toHaveBeenCalledTimes(2);
        });

        it('isolates per-key epochs so refresh(true) on one QueryInput never drops another concurrent key', async () => {
            const inputA: TasksGetMyDayInput = { OrganizationID: 'org-alpha' };
            const inputB: TasksGetMyDayInput = { OrganizationID: 'org-beta' };

            const deferredA1 = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const deferredA2 = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const deferredB = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();

            let alphaCalls = 0;
            const executor = vi.fn<
                [TasksGetMyDayInput],
                Promise<RemoteOpResult<TasksGetMyDayOutput>>
            >((input) => {
                if (input.OrganizationID === 'org-alpha') {
                    alphaCalls += 1;
                    return alphaCalls === 1 ? deferredA1.promise : deferredA2.promise;
                }
                return deferredB.promise;
            });
            dataService.setExecutor(executor);

            const publishedB: string[] = [];
            const subB = dataService.watch(inputB).subscribe((snap) => {
                publishedB.push(`${snap.status}:${snap.data?.AsOfIso ?? 'null'}`);
            });

            const pA1 = dataService.load(inputA);
            const pB = dataService.load(inputB);

            // Force refresh only on inputA while inputB is still in-flight
            const pA2 = dataService.refresh(true, inputA);

            const payloadB = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T11:00:00.000Z' });
            const payloadA1Stale = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T09:00:00.000Z' });
            const payloadA2Fresh = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T12:00:00.000Z' });

            // Resolve inputB first — must cache and publish normally despite inputA's force refresh
            deferredB.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payloadB });
            const snapB = await pB;
            expect(snapB.status).toBe('loaded');
            expect(snapB.data?.AsOfIso).toBe('2026-11-29T11:00:00.000Z');
            expect(dataService.getSnapshot(inputB).status).toBe('loaded');
            expect(dataService.getSnapshot(inputB).data?.AsOfIso).toBe('2026-11-29T11:00:00.000Z');
            expect(publishedB).toContain('loaded:2026-11-29T11:00:00.000Z');

            // Subsequent load(inputB) must be served from warm TTL cache (0 extra RPCs)
            const cachedB = await dataService.load(inputB);
            expect(cachedB.isFromCache).toBe(true);
            expect(cachedB.data?.AsOfIso).toBe('2026-11-29T11:00:00.000Z');
            expect(executor).toHaveBeenCalledTimes(3);

            // Fresh A2 resolves before stale A1, then stale A1 resolves — stale A1 must NOT overwrite A2
            deferredA2.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payloadA2Fresh });
            const snapA2 = await pA2;
            expect(snapA2.data?.AsOfIso).toBe('2026-11-29T12:00:00.000Z');

            deferredA1.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payloadA1Stale });
            await pA1;
            expect(dataService.getSnapshot(inputA).data?.AsOfIso).toBe('2026-11-29T12:00:00.000Z');

            const cachedA = await dataService.load(inputA);
            expect(cachedA.isFromCache).toBe(true);
            expect(cachedA.data?.AsOfIso).toBe('2026-11-29T12:00:00.000Z');
            expect(executor).toHaveBeenCalledTimes(3);

            subB.unsubscribe();
        });

        it('isolates per-key epochs so invalidate(input) drops only that key and lets concurrent keys cache and publish', async () => {
            const inputA: TasksGetMyDayInput = { HorizonDays: 3 };
            const inputB: TasksGetMyDayInput = { HorizonDays: 14 };

            const deferredA1 = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const deferredA2 = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const deferredB = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();

            let aCalls = 0;
            const executor = vi.fn<
                [TasksGetMyDayInput],
                Promise<RemoteOpResult<TasksGetMyDayOutput>>
            >((input) => {
                if (input.HorizonDays === 3) {
                    aCalls += 1;
                    return aCalls === 1 ? deferredA1.promise : deferredA2.promise;
                }
                return deferredB.promise;
            });
            dataService.setExecutor(executor);

            const pA1 = dataService.load(inputA);
            const pB = dataService.load(inputB);

            // Invalidate only inputA while both are in-flight
            dataService.invalidate(inputA);

            const payloadAStale = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T08:00:00.000Z' });
            const payloadB = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T13:00:00.000Z' });
            const payloadAFresh = makeSampleMyDayOutput({ AsOfIso: '2026-11-29T14:00:00.000Z' });

            deferredA1.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payloadAStale });
            deferredB.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payloadB });
            await Promise.all([pA1, pB]);

            // inputA was invalidated -> stale response must NOT be published or cached
            expect(dataService.getSnapshot(inputA).status).toBe('loading');
            expect(dataService.getSnapshot(inputA).data).toBeNull();

            // inputB was NOT invalidated -> response MUST be published and cached
            expect(dataService.getSnapshot(inputB).status).toBe('loaded');
            expect(dataService.getSnapshot(inputB).data?.AsOfIso).toBe('2026-11-29T13:00:00.000Z');
            const cachedB = await dataService.load(inputB);
            expect(cachedB.isFromCache).toBe(true);
            expect(cachedB.data?.AsOfIso).toBe('2026-11-29T13:00:00.000Z');

            // Loading inputA again triggers a fresh remote call and populates its cache
            const pA2 = dataService.load(inputA);
            deferredA2.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payloadAFresh });
            const snapA2 = await pA2;
            expect(snapA2.status).toBe('loaded');
            expect(snapA2.data?.AsOfIso).toBe('2026-11-29T14:00:00.000Z');
            expect(executor).toHaveBeenCalledTimes(3);
        });
    });

    describe('TaskApprovalsWaitingWidgetComponent (S1-AC-2)', () => {
        it('is registered via @RegisterClass under TaskDashboardWidgetBase with P13 metadata', () => {
            const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
                TaskDashboardWidgetBase,
                TASK_APPROVALS_WAITING_WIDGET_KEY,
            );
            expect(reg).toBeDefined();
            expect(reg?.SubClass).toBe(TaskApprovalsWaitingWidgetComponent);
            expect(TaskApprovalsWaitingWidgetComponent.WidgetMetadata.title).toBe(
                'Approvals waiting on me',
            );
            expect(TaskApprovalsWaitingWidgetComponent.WidgetMetadata.supportedSurfaces).toContain(
                'tray',
            );
            expect(TaskApprovalsWaitingWidgetComponent.WidgetMetadata.supportedSurfaces).toContain(
                'desktop-widget',
            );
        });

        it('renders requester/due metadata, handles loading/empty/error/compact states, and emits typed intents', async () => {
            const payload = makeSampleMyDayOutput();
            const executor = vi
                .fn<[TasksGetMyDayInput], Promise<RemoteOpResult<TasksGetMyDayOutput>>>()
                .mockResolvedValueOnce({ Success: true, ResultCode: 'SUCCESS', Output: payload })
                .mockResolvedValueOnce({
                    Success: false,
                    ResultCode: 'EXECUTION_ERROR',
                    ErrorMessage: 'Service temporarily unavailable',
                })
                .mockResolvedValueOnce({
                    Success: true,
                    ResultCode: 'SUCCESS',
                    Output: makeEmptyOutput(),
                });
            dataService.setExecutor(executor);

            const widget = new TaskApprovalsWaitingWidgetComponent();
            widget.ngOnInit();

            // Wait for initial async load triggered by ngOnInit
            await vi.waitFor(() => {
                expect(widget.HasVisibleItems).toBe(true);
            });

            expect(widget.TotalCount).toBe(2);
            expect(widget.VisibleItems.map((i) => i.ID)).toEqual(['app-1', 'app-2']);
            expect(widget.getRequesterLabel(widget.VisibleItems[0])).toBe(
                'Acme Enterprise · Legal',
            );
            expect(widget.getRequesterLabel(widget.VisibleItems[1])).toBe('Finance');

            // Custom requester resolver overrides default organization/category label
            widget.RequesterResolver = (item) =>
                item.ID === 'app-1' ? 'Jordan Patel' : null;
            expect(widget.getRequesterLabel(widget.VisibleItems[0])).toBe('Jordan Patel');
            expect(widget.getRequesterLabel(widget.VisibleItems[1])).toBe('Finance');

            // Compact tray adaptation
            expect(widget.IsCompactMode).toBe(false);
            widget.SurfaceKind = 'tray';
            widget.SizeClass = 'compact';
            expect(widget.IsCompactMode).toBe(true);

            // Typed recordOpenRequested and actionRequested (approve, reject, open)
            const openEvents: TaskWidgetRecordOpenEvent[] = [];
            const actionEvents: TaskWidgetActionEvent[] = [];
            widget.recordOpenRequested.subscribe((e) => openEvents.push(e));
            widget.actionRequested.subscribe((e) => actionEvents.push(e));

            const clickEvent = new Event('click');
            const stopSpy = vi.spyOn(clickEvent, 'stopPropagation');

            widget.emitOpenRecord(widget.VisibleItems[0]);
            widget.emitApprove(widget.VisibleItems[0], clickEvent);
            widget.emitReject(widget.VisibleItems[1], clickEvent);
            widget.emitOpenAction(widget.VisibleItems[0], clickEvent);

            expect(stopSpy).toHaveBeenCalledTimes(3);
            expect(openEvents).toHaveLength(1);
            expect(openEvents[0]).toMatchObject({
                entityName: 'MJ_BizApps_Tasks: Tasks',
                recordId: 'app-1',
                openMode: 'default',
            });
            expect(actionEvents.map((e) => e.action)).toEqual(['approve', 'reject', 'open']);
            expect(actionEvents[0]).toMatchObject({
                action: 'approve',
                taskId: 'app-1',
                outcomeCode: 'Approved',
            });
            expect(actionEvents[1]).toMatchObject({
                action: 'reject',
                taskId: 'app-2',
                outcomeCode: 'Rejected',
            });
            expect(actionEvents[2]).toMatchObject({
                action: 'open',
                taskId: 'app-1',
                entityName: 'MJ_BizApps_Tasks: Tasks',
            });

            // Error state on forced refresh failure
            await widget.refresh(true);
            expect(widget.ErrorMessage).toBe('Service temporarily unavailable');

            // Empty state after next refresh
            await widget.refresh(true);
            expect(widget.ErrorMessage).toBeNull();
            expect(widget.HasVisibleItems).toBe(false);
            expect(widget.TotalCount).toBe(0);

            widget.ngOnDestroy();
        });
    });

    describe('TaskMyDayWidgetComponent (S1-AC-3 & Single-Read Coalescing)', () => {
        it('is registered via @RegisterClass under TaskDashboardWidgetBase with P13 metadata', () => {
            const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
                TaskDashboardWidgetBase,
                TASK_MY_DAY_WIDGET_KEY,
            );
            expect(reg).toBeDefined();
            expect(reg?.SubClass).toBe(TaskMyDayWidgetComponent);
            expect(TaskMyDayWidgetComponent.WidgetMetadata.title).toBe('My day');
        });

        it('shares a single BizAppsTasks.GetMyDay call when mounted alongside Approvals widget and groups buckets', async () => {
            const deferred = createDeferred<RemoteOpResult<TasksGetMyDayOutput>>();
            const executor = vi.fn<
                [TasksGetMyDayInput],
                Promise<RemoteOpResult<TasksGetMyDayOutput>>
            >(() => deferred.promise);
            dataService.setExecutor(executor);

            const approvalsWidget = new TaskApprovalsWaitingWidgetComponent();
            const myDayWidget = new TaskMyDayWidgetComponent();

            approvalsWidget.ngOnInit();
            myDayWidget.ngOnInit();

            // Both widgets mounted concurrently -> strictly 1 RPC call, both in loading state
            expect(executor).toHaveBeenCalledTimes(1);
            expect(approvalsWidget.IsLoading).toBe(true);
            expect(myDayWidget.IsLoading).toBe(true);

            const payload = makeSampleMyDayOutput();
            deferred.resolve({ Success: true, ResultCode: 'SUCCESS', Output: payload });

            await vi.waitFor(() => {
                expect(myDayWidget.HasAnyItems).toBe(true);
                expect(approvalsWidget.HasVisibleItems).toBe(true);
            });

            expect(executor).toHaveBeenCalledTimes(1);
            expect(myDayWidget.IsLoading).toBe(false);
            expect(myDayWidget.TotalBucketCount).toBe(3);

            expect(
                myDayWidget.Buckets.map((b) => ({
                    key: b.key,
                    label: b.label,
                    count: b.count,
                    ids: b.items.map((i) => i.ID),
                })),
            ).toEqual([
                { key: 'overdue', label: 'Overdue', count: 1, ids: ['task-od-1'] },
                { key: 'dueToday', label: 'Due today', count: 1, ids: ['task-dt-1'] },
                { key: 'upcoming', label: 'Upcoming', count: 1, ids: ['task-up-1'] },
            ]);

            // Priority pill badges and bucket toggle
            expect(myDayWidget.getPriorityPillClass(myDayWidget.Buckets[0].items[0].Priority)).toBe(
                'mjt-pill--error',
            );
            myDayWidget.toggleBucket('overdue');
            expect(myDayWidget.Buckets[0].collapsed).toBe(true);

            // Compact surface adaptation
            myDayWidget.SurfaceKind = 'desktop-widget';
            expect(myDayWidget.IsCompactMode).toBe(true);

            // Upward intents
            const openRecords: TaskWidgetRecordOpenEvent[] = [];
            const actions: TaskWidgetActionEvent[] = [];
            myDayWidget.recordOpenRequested.subscribe((e) => openRecords.push(e));
            myDayWidget.actionRequested.subscribe((e) => actions.push(e));

            const overdueItem = myDayWidget.Buckets[0].items[0];
            myDayWidget.emitOpenRecord(overdueItem);
            myDayWidget.emitOpenAction(overdueItem);

            expect(openRecords[0]?.recordId).toBe('task-od-1');
            expect(actions[0]).toMatchObject({ action: 'open', taskId: 'task-od-1' });

            // Refresh on MyDayWidget re-fetches and propagates to sibling Approvals widget
            const refreshedPayload = makeEmptyOutput();
            executor.mockResolvedValueOnce({
                Success: true,
                ResultCode: 'SUCCESS',
                Output: refreshedPayload,
            });
            await myDayWidget.refresh(true);
            expect(executor).toHaveBeenCalledTimes(2);
            expect(myDayWidget.HasAnyItems).toBe(false);
            expect(approvalsWidget.HasVisibleItems).toBe(false);

            approvalsWidget.ngOnDestroy();
            myDayWidget.ngOnDestroy();
        });
    });

    describe('Layering, CSS token, and standards compliance (S1-AC-4)', () => {
        it('enforces zero Explorer/Router imports, zero localStorage, zero any, and zero raw color literals in dashboard-widgets', () => {
            const here = dirname(fileURLToPath(import.meta.url));
            const widgetDir = resolve(here, '../tasks/dashboard-widgets');
            const files = [
                'task-widget-contract.ts',
                'tasks-my-day-widget-data.service.ts',
                'task-approvals-waiting-widget.component.ts',
                'task-my-day-widget.component.ts',
                'index.ts',
            ];

            for (const name of files) {
                const text = readFileSync(resolve(widgetDir, name), 'utf8');
                expect(text).not.toMatch(/\blocalStorage\b/);
                expect(text).not.toMatch(/\bsessionStorage\b/);
                expect(text).not.toMatch(/@angular\/router/);
                expect(text).not.toMatch(/ng-explorer|tasks-ng['"]/);
                expect(text).not.toMatch(/\.\s*(?:Get|Set)\s*\(/);
                expect(text).not.toMatch(/\bas\s+any\b|:\s*any\b/);
                expect(text).not.toMatch(/\bas\s+unknown\b/);
                expect(text).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
                expect(text).not.toMatch(/\brgba?\s*\(|\bhsla?\s*\(/i);
            }
        });
    });
});
