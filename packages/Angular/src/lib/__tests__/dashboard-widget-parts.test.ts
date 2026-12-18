import '@angular/compiler';
import { readFileSync, readdirSync } from 'node:fs';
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
import * as Client from '../../public-api';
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
    primaryKey: { ID: string };
    fields: {
        Namespace: string;
        Version: string;
        Description: string;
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

describe('Compiled Tasks and Meetings Dashboard Widgets (BaseDashboardPart Registration & Host Wrappers)', () => {
    beforeEach(() => {
        LoadBizAppsTasksClient();
        TasksMyDayWidgetDataService.Instance.reset();
    });

    afterEach(() => {
        TasksMyDayWidgetDataService.Instance.reset();
        vi.restoreAllMocks();
    });

    it('matches both application catalogs, public exports, module wiring and bootstrap retention exactly', async () => {
        const rows = ['Tasks', 'Meetings'].flatMap(application => {
            const file = join(REPO_ROOT, 'metadata/applications/.' + application.toLowerCase() + '-application.json');
            const parsed = JSON.parse(readFileSync(file, 'utf8')) as TasksApplicationMetadataEntry[];
            const entries = parsed.flatMap(app => app.relatedEntities?.['MJ: Components'] ?? []);
            expect(entries.length).toBe(application === 'Tasks' ? 17 : 3);
            for (const { fields } of entries) {
                expect(fields).toMatchObject({
                    ApplicationID: '@parent:ID', Category: application, Namespace: application + '/Widgets',
                    Version: '1.0.0', Type: 'Widget', ExecutionMode: 'Compiled', ApprovalStatus: 'Approved', Status: 'Published',
                });
            }
            return entries;
        });
        const keys = rows.map(row => row.fields.DriverClass).sort();
        const expected = [
            TASK_APPROVALS_WAITING_WIDGET_KEY, TASK_MY_DAY_WIDGET_KEY, TASK_URGENCY_STRIP_WIDGET_KEY, TASK_QUICK_ADD_WIDGET_KEY,
            ...['MyTasks', 'TaskList', 'TaskKanban', 'TaskGantt', 'WbsTree', 'TaskOverview', 'Milestones', 'MyTime',
                'RunningTimer', 'ApprovalInbox', 'AdaptiveSpotlight', 'OkrCheckIn', 'ConnectedTasks']
                .map(name => 'BizAppsTasks.' + name + 'Widget'),
            ...['UpcomingMeetings', 'NextMeeting', 'MeetingFollowUps'].map(name => 'BizAppsMeetings.' + name + 'Widget'),
        ];
        expect(keys).toEqual(expected.sort());
        expect(new Set(keys).size).toBe(rows.length);
        expect(new Set(rows.map(row => row.primaryKey.ID.toLowerCase())).size).toBe(rows.length);
        const discovered = DiscoverCompiledWidgets(BaseDashboardPart)
            .filter(meta => meta.CompiledWidgetClassName?.startsWith('BizApps'));
        expect(discovered.map(meta => meta.CompiledWidgetClassName).sort()).toEqual(keys);
        const factory = MJGlobal.Instance.ClassFactory;
        const registered = factory.GetAllRegistrations(BaseDashboardPart).filter(reg => reg.Key?.startsWith('BizApps'));
        expect(registered.map(reg => reg.Key).sort()).toEqual(keys);
        const module = readFileSync(join(ANGULAR_LIB_DIR, 'tasks.module.ts'), 'utf8');
        const retention = readFileSync(join(ANGULAR_LIB_DIR, 'widgets/index.ts'), 'utf8');
        expect(module.split('function LoadBizAppsTasksClient()')[1]).toContain('LoadTasksDashboardWidgetParts();');
        for (const row of rows) {
            expect(row.primaryKey.ID).toMatch(/^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/i);
            const key = row.fields.DriverClass;
            const part = factory.GetRegistration(BaseDashboardPart, key)?.SubClass;
            expect(part).toBeDefined();
            expect((await factory.GetRegistrationAsync(BaseDashboardPart, key))?.SubClass).toBe(part);
            const name = Object.entries(Client).find(([, value]) => value === part)?.[0];
            expect(name).toBeTruthy();
            expect(retention.split('function LoadTasksDashboardWidgetParts()')[1]).toContain('void ' + name + ';');
            expect(module.split('imports: [')[1].split('exports: [')[0]).toContain(name + ',');
            expect(module.split('exports: [')[1]).toContain(name + ',');
            checkMetadata(row, discovered);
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
        const widgetPartFiles = readdirSync(join(ANGULAR_LIB_DIR, 'widgets'))
            .filter(file => file.endsWith('.ts')).map(file => 'widgets/' + file);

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

function checkMetadata({ fields }: MetadataComponentEntry, discovered: ReturnType<typeof DiscoverCompiledWidgets>): void {
    const meta = discovered.find(item => item.CompiledWidgetClassName === fields.DriverClass);
    const wide = ['MyTasks', 'TaskList', 'TaskKanban', 'TaskGantt', 'WbsTree', 'MyTime', 'ApprovalInbox'].includes(fields.Name);
    const surfaces = wide ? ['home', 'dashboard'] : ['home', 'dashboard', 'tray', 'desktop-widget', 'companion'];
    expect(fields.SupportedSurfaces.split(',')).toEqual(surfaces);
    expect(fields.Specification).toMatchObject({
        name: fields.Name, title: fields.Title, namespace: fields.Namespace, description: fields.Description,
        version: fields.Version, type: 'widget', driverClass: fields.DriverClass, supportedSurfaces: surfaces,
        defaultColSpan: wide || fields.Name === 'UrgencyStrip' ? 12 : 6,
    });
    expect(meta).toMatchObject({
        WidgetId: fields.DriverClass, Kind: 'compiled-angular', Name: fields.Name, Title: fields.Title,
        Description: fields.Description, Icon: fields.Icon, Category: fields.Category, ApplicationName: fields.Category,
        SelfHeaded: true, DefaultColSpan: fields.Specification?.defaultColSpan, SupportedSurfaces: surfaces,
    });
    if (['WbsTree', 'TaskList', 'TaskKanban', 'TaskGantt', 'Milestones', 'TaskOverview'].includes(fields.Name)) {
        expect(meta?.Properties).toContainEqual(expect.objectContaining({ name: 'rootTaskId', required: false }));
        expect(meta?.SettingsSchema?.properties).toHaveProperty('rootTaskId');
    }
    expect(meta?.Title).toBeTruthy();
    expect(meta?.Description).toBeTruthy();
    expect(meta?.ApplicationIcon).toBeTruthy();
    expect(meta?.DefaultSizeClass).toBeTruthy();
    expect(meta?.DefaultRowSpan).toBeGreaterThan(0);
    expect(meta?.Icon).toMatch(/^fa-solid fa-/);
    expect(meta?.Events?.length).toBeGreaterThan(0);
}
