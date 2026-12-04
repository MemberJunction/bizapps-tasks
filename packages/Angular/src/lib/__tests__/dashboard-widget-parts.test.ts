import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { ChangeDetectorRef } from '@angular/core';
import { MJGlobal } from '@memberjunction/global';
import type { WidgetHostProps, WidgetNotifyRequest, WidgetOpenRecordRequest } from '@memberjunction/interactive-component-types';
import {
    BaseDashboardPart,
    DiscoverCompiledWidgets,
    type DashboardNavRequestEvent,
    type DashboardPanel,
    type DashboardPartEventArgs,
    type PartDataChangeEvent,
} from '@memberjunction/ng-dashboard-viewer';
import type { TasksGetMyDayTaskItem } from '@mj-biz-apps/tasks-core';
import {
    TASK_APPROVALS_WAITING_WIDGET_KEY,
    TASK_MY_DAY_WIDGET_KEY,
    TASK_QUICK_ADD_WIDGET_KEY,
    TASK_URGENCY_STRIP_WIDGET_KEY,
    TaskApprovalsWaitingWidgetComponent,
    TaskDashboardWidgetBase,
    TaskMyDayWidgetComponent,
    TaskQuickAddWidgetComponent,
    TaskUrgencyStripWidgetComponent,
    TasksMyDayWidgetDataService,
} from '@mj-biz-apps/tasks-ng-widgets';
import { LoadBizAppsTasksClient } from '../tasks.module';
import {
    LoadTasksDashboardWidgetParts,
    TaskApprovalsWaitingWidgetPartComponent,
    TaskMyDayWidgetPartComponent,
    TaskQuickAddWidgetPartComponent,
    TaskUrgencyStripWidgetPartComponent,
} from '../widgets/index';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const ANGULAR_LIB_DIR = join(__dirname, '..');
const REPO_ROOT = resolve(__dirname, '../../../../..');

interface MetadataComponentEntry {
    fields: {
        Name: string;
        Title: string;
        ExecutionMode: string;
        DriverClass: string;
        Icon: string;
        Category: string;
        SupportedSurfaces: string;
        Specification?: {
            driverClass?: string;
            defaultColSpan?: number;
            supportedSurfaces?: string[];
        };
    };
}

interface TasksApplicationMetadataEntry {
    relatedEntities?: {
        'MJ: Components'?: MetadataComponentEntry[];
    };
}

function makeFakeCdr(): ChangeDetectorRef {
    return {
        markForCheck: vi.fn(),
        detach: vi.fn(),
        detectChanges: vi.fn(),
        checkNoChanges: vi.fn(),
        reattach: vi.fn(),
    } as ChangeDetectorRef;
}

function makeSampleTaskItem(overrides: Partial<TasksGetMyDayTaskItem> = {}): TasksGetMyDayTaskItem {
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

function makeWidgetHostProps(overrides: Partial<WidgetHostProps> = {}): WidgetHostProps {
    return {
        componentRole: 'widget',
        surface: 'dashboard',
        placementId: 'placement-default',
        sizeClass: 'md',
        hostContext: {},
        userSettings: {},
        onOpenRecord: () => undefined,
        onInvokeAction: async () => ({ success: true }),
        onNotify: () => undefined,
        onSaveUserSettings: async () => undefined,
        ...overrides,
    };
}

function makePanel(id: string, title: string, props: Record<string, string | number | boolean> = {}): DashboardPanel {
    return {
        id,
        title,
        partTypeId: 'part-type-component',
        config: {
            type: 'Component',
            props,
        },
    };
}

describe('Compiled Tasks Dashboard Widgets (BaseDashboardPart Registration & Host Wrappers)', () => {
    beforeEach(() => {
        LoadBizAppsTasksClient();
        TasksMyDayWidgetDataService.Instance.reset();
    });

    afterEach(() => {
        TasksMyDayWidgetDataService.Instance.reset();
        vi.restoreAllMocks();
    });

    it('registers all 4 compiled DriverClass keys under BaseDashboardPart and matches metadata/applications/.tasks-application.json', async () => {
        const raw = readFileSync(
            join(REPO_ROOT, 'metadata/applications/.tasks-application.json'),
            'utf8',
        );
        const parsed = JSON.parse(raw) as TasksApplicationMetadataEntry[];
        const components = parsed[0]?.relatedEntities?.['MJ: Components'] ?? [];
        const compiledComponents = components.filter((c) => c.fields.ExecutionMode === 'Compiled');

        expect(compiledComponents).toHaveLength(4);

        const expectedClassesByDriver: Record<string, unknown> = {
            [TASK_APPROVALS_WAITING_WIDGET_KEY]: TaskApprovalsWaitingWidgetPartComponent,
            [TASK_MY_DAY_WIDGET_KEY]: TaskMyDayWidgetPartComponent,
            [TASK_URGENCY_STRIP_WIDGET_KEY]: TaskUrgencyStripWidgetPartComponent,
            [TASK_QUICK_ADD_WIDGET_KEY]: TaskQuickAddWidgetPartComponent,
        };

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);

        for (const entry of compiledComponents) {
            const driverClass = entry.fields.DriverClass;
            expect(entry.fields.Specification?.driverClass).toBe(driverClass);

            // Synchronous ClassFactory lookup
            const syncReg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseDashboardPart, driverClass);
            expect(syncReg, `Missing BaseDashboardPart registration for ${driverClass}`).toBeDefined();
            expect(syncReg?.SubClass).toBe(expectedClassesByDriver[driverClass]);

            // Async ClassFactory lookup (exact call ComponentPartComponent makes at runtime)
            const asyncReg = await MJGlobal.Instance.ClassFactory.GetRegistrationAsync(
                BaseDashboardPart,
                driverClass,
            );
            expect(asyncReg, `Missing async BaseDashboardPart registration for ${driverClass}`).toBeDefined();
            expect(asyncReg?.SubClass).toBe(expectedClassesByDriver[driverClass]);

            // WidgetDiscoveryMetadata parity with metadata JSON
            const meta = discovered.find((d) => d.CompiledWidgetClassName === driverClass);
            expect(meta, `DiscoverCompiledWidgets missing ${driverClass}`).toBeDefined();
            expect(meta?.Kind).toBe('compiled-angular');
            expect(meta?.Name).toBe(entry.fields.Name);
            expect(meta?.Title).toBe(entry.fields.Title);
            expect(meta?.Icon).toBe(entry.fields.Icon);
            expect(meta?.Category).toBe(entry.fields.Category);
            expect(meta?.SelfHeaded).toBe(true);
            expect(meta?.DefaultColSpan).toBe(entry.fields.Specification?.defaultColSpan);
            expect(meta?.SupportedSurfaces).toEqual(entry.fields.Specification?.supportedSurfaces);
        }
    });

    it('preserves all 4 underlying TaskDashboardWidgetBase registrations alongside BaseDashboardPart wrappers', () => {
        LoadTasksDashboardWidgetParts();

        const pairs: ReadonlyArray<[string, unknown]> = [
            [TASK_APPROVALS_WAITING_WIDGET_KEY, TaskApprovalsWaitingWidgetComponent],
            [TASK_MY_DAY_WIDGET_KEY, TaskMyDayWidgetComponent],
            [TASK_URGENCY_STRIP_WIDGET_KEY, TaskUrgencyStripWidgetComponent],
            [TASK_QUICK_ADD_WIDGET_KEY, TaskQuickAddWidgetComponent],
        ];

        for (const [key, expectedWidget] of pairs) {
            const widgetReg = MJGlobal.Instance.ClassFactory.GetRegistration(TaskDashboardWidgetBase, key);
            expect(widgetReg).toBeDefined();
            expect(widgetReg?.SubClass).toBe(expectedWidget);
        }
    });

    it('forwards WidgetHostProps, UserStateScope, and panel config into stable widget inputs', () => {
        const part = new TaskMyDayWidgetPartComponent(makeFakeCdr());
        part.Panel = makePanel('panel-1', 'Focus Today', {
            maxItemsPerBucket: 4,
            horizonDays: 10,
            organizationId: 'org-panel',
        });
        part.UserStateScope = 'dashboard-widget-placement/panel-1';

        const hostProps = makeWidgetHostProps({
            surface: 'home',
            placementId: 'placement-home-1',
            sizeClass: 'lg',
            hostContext: {
                dashboardId: 'dash-1',
                organizationId: 'org-ctx',
                userId: 'user-1',
                themeMode: 'dark',
                isReadOnly: true,
                isCompact: false,
            },
            userSettings: {
                maxItemsPerBucket: 6,
                horizonDays: 14,
            },
        });
        part.WidgetHostProps = hostProps;

        expect(part.SurfaceKind).toBe('home');
        expect(part.SizeClass).toBe('lg');
        expect(part.PlacementId).toBe('placement-home-1');
        expect(part.UserStateScope).toBe('dashboard-widget-placement/panel-1');
        expect(part.WidgetTitle).toBe('Focus Today');
        expect(part.IsReadOnly).toBe(true);
        expect(part.MaxItemsPerBucket).toBe(6); // userSettings overrides panel props
        expect(part.QueryInput).toEqual({
            HorizonDays: 14,
            OrganizationID: 'org-panel',
        });
        expect(part.HostContext).toMatchObject({
            dashboardId: 'dash-1',
            organizationId: 'org-ctx',
            userId: 'user-1',
            themeMode: 'dark',
            isReadOnly: true,
            isCompact: false,
        });

        // QueryInput remains referentially stable across repeated reads
        const firstRef = part.QueryInput;
        expect(part.QueryInput).toBe(firstRef);
    });

    it('routes record-open intents through NavigationRequested when observed, else WidgetHostProps.onOpenRecord', () => {
        const part = new TaskMyDayWidgetPartComponent(makeFakeCdr());
        part.Panel = makePanel('panel-myday', 'My day');

        const openRequests: WidgetOpenRecordRequest[] = [];
        part.WidgetHostProps = makeWidgetHostProps({
            surface: 'dashboard',
            placementId: 'panel-myday',
            sizeClass: 'md',
            onOpenRecord: (req) => {
                openRequests.push(req);
            },
        });

        const item = makeSampleTaskItem({ ID: 'task-42' });

        // Without NavigationRequested subscribers -> falls back to WidgetHostProps.onOpenRecord
        part.OnTaskRecordOpen({
            entityName: 'MJ_BizApps_Tasks: Tasks',
            recordId: item.ID,
            primaryKey: [{ fieldName: 'ID', value: item.ID }],
            openMode: 'default',
            deepLink: item.DeepLink,
            item,
        });
        expect(openRequests).toHaveLength(1);
        expect(openRequests[0]).toMatchObject({
            entityName: 'MJ_BizApps_Tasks: Tasks',
            primaryKey: [{ fieldName: 'ID', value: 'task-42' }],
        });

        // With NavigationRequested subscriber -> emits DashboardNavRequestEvent + PartEvent
        const navEvents: DashboardNavRequestEvent[] = [];
        const partEvents: DashboardPartEventArgs[] = [];
        part.NavigationRequested.subscribe((e) => navEvents.push(e));
        part.PartEvent.subscribe((e) => partEvents.push(e));

        part.OnTaskRecordOpen({
            entityName: 'MJ_BizApps_Tasks: Tasks',
            recordId: item.ID,
            primaryKey: [{ fieldName: 'ID', value: item.ID }],
            openMode: 'tab',
            deepLink: item.DeepLink,
            item,
        });

        expect(navEvents).toHaveLength(1);
        expect(navEvents[0]?.request).toMatchObject({
            type: 'OpenEntityRecord',
            entityName: 'MJ_BizApps_Tasks: Tasks',
            recordId: 'task-42',
            openInNewTab: true,
        });
        expect(partEvents).toEqual([
            { Event: 'taskSelected', Values: { taskId: 'task-42' } },
        ]);
    });

    it('UrgencyStripWidgetPart adapts ClickMode to dashboard wiring and routes navigation to Tasks app tabs', () => {
        const part = new TaskUrgencyStripWidgetPartComponent(makeFakeCdr());
        part.Panel = makePanel('panel-urgency', 'Urgency strip');

        // Unwired standalone placement defaults to 'navigate'
        expect(part.ClickMode).toBe('navigate');

        // Wired dashboard placement defaults to 'filter'
        part.WiredEvents = ['urgencyBucketSelected'];
        expect(part.ClickMode).toBe('filter');

        // Explicit setting overrides default
        part.WidgetHostProps = makeWidgetHostProps({
            surface: 'home',
            placementId: 'panel-urgency',
            sizeClass: 'wide',
            userSettings: { clickMode: 'navigate' },
        });
        expect(part.ClickMode).toBe('navigate');

        const navEvents: DashboardNavRequestEvent[] = [];
        const partEvents: DashboardPartEventArgs[] = [];
        part.NavigationRequested.subscribe((e) => navEvents.push(e));
        part.PartEvent.subscribe((e) => partEvents.push(e));

        part.OnActionRequested({
            action: 'navigate',
            bucket: 'ApprovalsWaiting',
            activeBucket: null,
            count: 3,
            targetView: 'approvals',
            deepLink: '/resource/app/Tasks/Approvals',
            queryInput: {},
        });
        part.OnActionRequested({
            action: 'navigate',
            bucket: 'Overdue',
            activeBucket: null,
            count: 2,
            targetView: 'my-tasks',
            deepLink: '/resource/app/Tasks/MyTasks?bucket=overdue',
            queryInput: {},
        });
        part.OnFilterChanged('DueToday');
        part.OnFilterChanged(null);

        expect(navEvents.map((e) => e.request)).toEqual([
            {
                type: 'OpenNavItem',
                sourcePanelId: 'panel-urgency',
                appName: 'Tasks',
                navItemName: 'Approvals',
                queryParams: undefined,
                openInNewTab: false,
            },
            {
                type: 'OpenNavItem',
                sourcePanelId: 'panel-urgency',
                appName: 'Tasks',
                navItemName: 'My Work',
                queryParams: { bucket: 'overdue' },
                openInNewTab: false,
            },
        ]);
        expect(partEvents).toEqual([
            { Event: 'urgencyBucketSelected', Values: { bucket: 'DueToday' } },
            { Event: 'urgencyBucketSelected', Values: null },
        ]);
    });

    it('QuickAddWidgetPart maps due/priority settings and emits taskCreated part events', () => {
        const part = new TaskQuickAddWidgetPartComponent(makeFakeCdr());
        part.Panel = makePanel('panel-quickadd', 'Quick add', {
            defaultDueBucket: 'tomorrow',
            defaultPriority: 'High',
        });

        expect(part.DefaultDueBucket).toBe('tomorrow');
        expect(part.DefaultPriority).toBe('High');

        const partEvents: DashboardPartEventArgs[] = [];
        const dataEvents: PartDataChangeEvent[] = [];
        part.PartEvent.subscribe((e) => partEvents.push(e));
        part.DataChanged.subscribe((e) => dataEvents.push(e));

        const payload = {
            title: 'Draft Q4 board memo',
            dueBucket: 'tomorrow' as const,
            dueAtIso: '2026-12-01T17:00:00.000Z',
            priority: 'High' as const,
            queryInput: {},
            surfaceKind: 'dashboard' as const,
            placementId: 'panel-quickadd',
        };
        part.OnActionRequested({
            action: 'quick-add',
            title: payload.title,
            dueBucket: payload.dueBucket,
            dueAtIso: payload.dueAtIso,
            priority: payload.priority,
            taskId: 'new-task-1',
            deepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/new-task-1',
            queryInput: {},
            payload,
        });

        expect(partEvents).toEqual([
            { Event: 'taskCreated', Values: { taskId: 'new-task-1', title: 'Draft Q4 board memo' } },
        ]);
        expect(dataEvents).toHaveLength(1);
    });

    it('ApprovalsWaitingWidgetPart routes open actions and surfaces notification errors cleanly', () => {
        const part = new TaskApprovalsWaitingWidgetPartComponent(makeFakeCdr());
        part.Panel = makePanel('panel-approvals', 'Approvals waiting on me', {
            maxVisibleItems: 5,
        });

        const notifications: WidgetNotifyRequest[] = [];
        part.WidgetHostProps = makeWidgetHostProps({
            surface: 'home',
            placementId: 'panel-approvals',
            sizeClass: 'md',
            onNotify: (req) => {
                notifications.push(req);
            },
        });

        expect(part.MaxVisibleItems).toBe(5);

        const navEvents: DashboardNavRequestEvent[] = [];
        part.NavigationRequested.subscribe((e) => navEvents.push(e));

        const approvalItem = makeSampleTaskItem({
            ID: 'app-77',
            Name: 'Approve Q4 Audit',
            IsApproval: true,
        });
        part.OnActionRequested({
            action: 'open',
            taskId: approvalItem.ID,
            entityName: 'MJ_BizApps_Tasks: Tasks',
            deepLink: approvalItem.DeepLink,
            item: approvalItem,
        });

        expect(navEvents).toHaveLength(1);
        expect(navEvents[0]?.request).toMatchObject({
            type: 'OpenEntityRecord',
            entityName: 'MJ_BizApps_Tasks: Tasks',
            recordId: 'app-77',
        });
        expect(notifications).toHaveLength(0);
    });

    it('enforces OnPush, zero any, zero lazy unknown, zero Get/Set, zero localStorage, and token-only CSS across all widget part files', () => {
        const widgetPartFiles = [
            'widgets/task-dashboard-widget-part-base.ts',
            'widgets/task-approvals-waiting-widget-part.component.ts',
            'widgets/task-my-day-widget-part.component.ts',
            'widgets/task-urgency-strip-widget-part.component.ts',
            'widgets/task-quick-add-widget-part.component.ts',
            'widgets/index.ts',
        ];

        for (const relPath of widgetPartFiles) {
            const src = readFileSync(join(ANGULAR_LIB_DIR, relPath), 'utf8');
            expect(src).not.toMatch(/\bas\s+any\b|:\s*any\b|<any>/);
            expect(src).not.toMatch(/\bas\s+unknown\b/);
            expect(src).not.toMatch(/\blocalStorage\b|\bsessionStorage\b/);
            expect(src).not.toMatch(/\.\s*(?:Get|Set)\s*\(/);
            expect(src).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
            expect(src).not.toMatch(/\brgba?\s*\(|\bhsla?\s*\(/i);
            if (relPath.endsWith('.component.ts')) {
                expect(src).toContain('ChangeDetectionStrategy.OnPush');
                expect(src).toContain('standalone: true');
                expect(src).toContain('@RegisterClass(BaseDashboardPart,');
            }
        }
    });
});
