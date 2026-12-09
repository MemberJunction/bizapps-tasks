import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ChangeDetectorRef, Injector, SimpleChange, runInInjectionContext } from '@angular/core';
import type {
    EntityInfo,
    IMetadataProvider,
    IRunViewProvider,
    RunViewParams,
    RunViewResult,
    UserInfo,
} from '@memberjunction/core';
import { Metadata } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import { TASKS_ENGINE_ENTITIES, TasksEngineBase } from '@mj-biz-apps/tasks-core';
import {
    ProjectFilteredFlatTasks,
    TasksDashboardPageComponent,
} from '../pages/tasks-dashboard.page';
import { TaskListComponent } from '../components/task-list/task-list.component';
import { TaskKanbanComponent } from '../components/task-kanban/task-kanban.component';
import { TaskGanttComponent } from '../components/task-gantt/task-gantt.component';
import { TASK_FIELD_SUGGESTIONS_ENTITY_NAME } from '../task-field-suggestions.helper';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const ANGULAR_LIB_DIR = join(__dirname, '..');

const PHASE_ID = '11111111-1111-4111-8111-111111111111';
const CHILD_ID = '22222222-2222-4222-8222-222222222222';
const DONE_ID = '33333333-3333-4333-8333-333333333333';
const TYPE_PHASE_ID = '55555555-5555-4555-8555-555555555551';
const TYPE_GENERAL_ID = '55555555-5555-4555-8555-555555555552';
const STAGE_REVIEW_ID = '55555555-5555-4555-8555-555555555561';
const STAGE_DONE_ID = '55555555-5555-4555-8555-555555555562';
const CAT_OPS_ID = '66666666-6666-4666-8666-666666666661';
const CAT_ENG_ID = '66666666-6666-4666-8666-666666666662';
const ORG_ACME_ID = '77777777-7777-4777-8777-777777777771';
const PERSON_JORDAN_ID = '88888888-8888-4888-8888-888888888881';
const PEOPLE_ENTITY_ID = '99999999-9999-4999-8999-999999999991';
const ROLES_ENTITY_ID = '99999999-9999-4999-8999-999999999992';
const TASKS_ENTITY_ID = '99999999-9999-4999-8999-999999999993';
const ORDER_ENTITY_ID = '99999999-9999-4999-8999-999999999994';
const ORDER_REC_ID = '99999999-9999-4999-8999-999999999995';
const TAG_URGENT_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1';
const ROLE_LEAD_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2';
const DEP_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1';

function createCdr(): ChangeDetectorRef {
    return {
        markForCheck: vi.fn(),
        detach: vi.fn(),
        detectChanges: vi.fn(),
        checkNoChanges: vi.fn(),
        reattach: vi.fn(),
    };
}

function createInInjector<T>(factory: () => T): T {
    const injector = Injector.create({
        providers: [{ provide: ChangeDetectorRef, useValue: createCdr() }],
    });
    return runInInjectionContext(injector, factory);
}

interface MockDatasetHarness {
    provider: IMetadataProvider & IRunViewProvider;
    singleCalls: string[];
    batchCalls: string[][];
    taskRows: Array<Record<string, unknown>>;
    savedEntities: Array<Record<string, unknown>>;
}

function createMockDatasetHarness(): MockDatasetHarness {
    const singleCalls: string[] = [];
    const batchCalls: string[][] = [];
    const savedEntities: Array<Record<string, unknown>> = [];

    const yesterday = new Date(Date.now() - 86_400_000).toISOString();
    const nextWeek = new Date(Date.now() + 7 * 86_400_000).toISOString();

    const taskRows: Array<Record<string, unknown>> = [
        {
            ID: PHASE_ID,
            Name: 'Phase 1: Foundation',
            Description: 'Core rollout',
            Status: 'InProgress',
            Priority: 'Medium',
            DueAt: nextWeek,
            StartedAt: '2026-11-01T00:00:00Z',
            PercentComplete: 40,
            HoursEstimated: 20,
            HoursActual: 8,
            LoggedMinutes: 90,
            ParentID: null,
            TypeID: TYPE_PHASE_ID,
            Type: 'Phase',
            CategoryID: CAT_ENG_ID,
            Category: 'Engineering',
            OrganizationID: ORG_ACME_ID,
            Organization: 'Acme Corp',
            TaskTypeStatusID: STAGE_REVIEW_ID,
            TaskTypeStatus: 'In Review',
            BlockedReason: null,
            Sequence: 10,
        },
        {
            ID: CHILD_ID,
            Name: 'Security Audit',
            Description: 'SOC2 scope',
            Status: 'Blocked',
            Priority: 'Critical',
            DueAt: yesterday,
            StartedAt: '2026-11-02T00:00:00Z',
            PercentComplete: 25,
            HoursEstimated: 10,
            HoursActual: 3,
            LoggedMinutes: 180,
            ParentID: PHASE_ID,
            TypeID: TYPE_GENERAL_ID,
            Type: 'General',
            CategoryID: CAT_OPS_ID,
            Category: 'Operations',
            OrganizationID: ORG_ACME_ID,
            Organization: 'Acme Corp',
            TaskTypeStatusID: STAGE_REVIEW_ID,
            TaskTypeStatus: 'In Review',
            BlockedReason: 'Waiting on vendor',
            Sequence: 20,
        },
        {
            ID: DONE_ID,
            Name: 'Kickoff Notes',
            Description: 'Done item',
            Status: 'Completed',
            Priority: 'Low',
            DueAt: yesterday,
            StartedAt: '2026-10-25T00:00:00Z',
            PercentComplete: 100,
            HoursEstimated: 2,
            HoursActual: 2,
            LoggedMinutes: 120,
            ParentID: null,
            TypeID: TYPE_GENERAL_ID,
            Type: 'General',
            CategoryID: CAT_OPS_ID,
            Category: 'Operations',
            OrganizationID: null,
            Organization: null,
            TaskTypeStatusID: STAGE_DONE_ID,
            TaskTypeStatus: 'Done',
            BlockedReason: null,
            Sequence: 30,
        },
    ];

    const entities: EntityInfo[] = [
        { ID: TASKS_ENTITY_ID, Name: TASKS_ENGINE_ENTITIES.Tasks, GetUserPermisions: () => ({ CanRead: true }) } as unknown as EntityInfo,
        { ID: PEOPLE_ENTITY_ID, Name: 'MJ_BizApps_Common: People', GetUserPermisions: () => ({ CanRead: true }) } as unknown as EntityInfo,
        { ID: ROLES_ENTITY_ID, Name: 'MJ: Roles', GetUserPermisions: () => ({ CanRead: true }) } as unknown as EntityInfo,
        { ID: ORDER_ENTITY_ID, Name: 'MJ_BizApps_Orders: Orders', GetUserPermisions: () => ({ CanRead: true }) } as unknown as EntityInfo,
        { ID: 'ent-fs', Name: TASK_FIELD_SUGGESTIONS_ENTITY_NAME, GetUserPermisions: () => ({ CanRead: true }) } as unknown as EntityInfo,
    ];

    const provider = {
        CurrentUser: { ID: 'user-shared-1', Email: 'u@example.com', UserRoles: [] } as unknown as UserInfo,
        Roles: [],
        Entities: entities,
        EntityByName: (name: string): EntityInfo | undefined => {
            const found = entities.find((e) => e.Name === name);
            if (found) return found;
            return { ID: `ent-${name}`, Name: name, GetUserPermisions: () => ({ CanRead: true }) } as unknown as EntityInfo;
        },
        EntityByID: (id: string): EntityInfo | undefined => entities.find((e) => e.ID === id),
        GetEntityRecordNames: vi.fn(async () => [
            {
                Success: true,
                EntityName: 'MJ_BizApps_Orders: Orders',
                RecordName: 'Order #1042',
                CompositeKey: { GetValueByIndex: () => ORDER_REC_ID },
            },
        ]),
        GetEntityObject: vi.fn(async () => {
            const state: Record<string, unknown> = {
                ID: CHILD_ID,
                Status: 'Blocked',
                Priority: 'Critical',
                PercentComplete: 25,
                TaskTypeStatusID: STAGE_REVIEW_ID,
                LatestResult: null,
                InnerLoad: vi.fn(async () => true),
                Save: vi.fn(async () => {
                    savedEntities.push({ ...state });
                    const row = taskRows.find((r) => r['ID'] === state['ID']);
                    if (row) {
                        row['Status'] = state['Status'];
                        row['Priority'] = state['Priority'];
                        row['PercentComplete'] = state['PercentComplete'];
                        row['TaskTypeStatusID'] = state['TaskTypeStatusID'];
                    }
                    return true;
                }),
            };
            return state;
        }),
        RunView: vi.fn(async (params: RunViewParams): Promise<RunViewResult> => {
            singleCalls.push(params.EntityName ?? '');
            if (params.EntityName === TASKS_ENGINE_ENTITIES.Tasks) {
                return { Success: true, Results: taskRows.map((r) => ({ ...r })) } as unknown as RunViewResult;
            }
            if (params.EntityName === TASK_FIELD_SUGGESTIONS_ENTITY_NAME) {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: 'fs-1',
                            LinkedEntityID: TASKS_ENTITY_ID,
                            LinkedRecordID: CHILD_ID,
                            AnchorKey: 'DueAt',
                            SuggestedValue: '"2026-12-30"',
                            Outcome: null,
                            IsResolved: 0,
                        },
                    ],
                } as unknown as RunViewResult;
            }
            return { Success: true, Results: [] } as unknown as RunViewResult;
        }),
        RunViews: vi.fn(async (paramsList: RunViewParams[]): Promise<RunViewResult[]> => {
            batchCalls.push(paramsList.map((p) => p.EntityName ?? ''));
            return paramsList.map((p) => {
                if (p.EntityName === TASKS_ENGINE_ENTITIES.TaskAssignments) {
                    return {
                        Success: true,
                        Results: [
                            {
                                TaskID: CHILD_ID,
                                AssigneeEntityID: PEOPLE_ENTITY_ID,
                                AssigneeRecordID: PERSON_JORDAN_ID,
                                RoleID: ROLE_LEAD_ID,
                                Status: 'InProgress',
                            },
                        ],
                    } as unknown as RunViewResult;
                }
                if (p.EntityName === TASKS_ENGINE_ENTITIES.TaskDependencies) {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: DEP_ID,
                                TaskID: CHILD_ID,
                                DependsOnTaskID: PHASE_ID,
                                DependencyType: 'FinishToStart',
                            },
                        ],
                    } as unknown as RunViewResult;
                }
                if (p.EntityName === 'MJ_BizApps_Tasks: Task Tag Links') {
                    return {
                        Success: true,
                        Results: [{ TaskID: CHILD_ID, TagID: TAG_URGENT_ID }],
                    } as unknown as RunViewResult;
                }
                if (p.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                    return {
                        Success: true,
                        Results: [
                            {
                                TaskID: CHILD_ID,
                                EntityID: ORDER_ENTITY_ID,
                                RecordID: ORDER_REC_ID,
                                Description: 'Primary order',
                            },
                        ],
                    } as unknown as RunViewResult;
                }
                return { Success: true, Results: [] } as unknown as RunViewResult;
            });
        }),
    } as unknown as IMetadataProvider & IRunViewProvider;

    return { provider, singleCalls, batchCalls, taskRows, savedEntities };
}

function seedTasksEngineMock(): void {
    const engine = TasksEngineBase.Instance;
    vi.spyOn(engine, 'Config').mockImplementation(async () => {
        const internal = engine as unknown as Record<string, unknown>;
        internal['_taskTypes'] = [
            { ID: TYPE_PHASE_ID, Name: 'Phase', Code: 'PHASE', IsActive: true, ExtensionEntity: null },
            { ID: TYPE_GENERAL_ID, Name: 'General', Code: 'GENERAL', IsActive: true, ExtensionEntity: null },
        ];
        internal['_taskCategories'] = [
            { ID: CAT_ENG_ID, Name: 'Engineering', ParentID: null, IsActive: true, Sequence: 1 },
            { ID: CAT_OPS_ID, Name: 'Operations', ParentID: null, IsActive: true, Sequence: 2 },
        ];
        internal['_taskTypeStatuses'] = [
            {
                ID: STAGE_REVIEW_ID,
                TaskTypeID: TYPE_GENERAL_ID,
                Name: 'In Review',
                Code: 'REVIEW',
                MacroStatus: 'InProgress',
                Sequence: 10,
                IsDefault: false,
                IsTerminal: false,
                IsActive: true,
                Color: '#2563eb',
                IconClass: null,
            },
            {
                ID: STAGE_DONE_ID,
                TaskTypeID: TYPE_GENERAL_ID,
                Name: 'Done',
                Code: 'DONE',
                MacroStatus: 'Completed',
                Sequence: 20,
                IsDefault: false,
                IsTerminal: true,
                IsActive: true,
                Color: '#16a34a',
                IconClass: null,
            },
        ];
        internal['_taskRoles'] = [{ ID: ROLE_LEAD_ID, Name: 'Lead', Sequence: 1 }];
        internal['_taskTags'] = [{ ID: TAG_URGENT_ID, Name: 'Urgent', ColorCode: '#ef4444' }];
        internal['_taskTypesById'] = null;
        internal['_categoriesById'] = null;
        internal['_rolesById'] = null;
        internal['_typeStatusesById'] = null;
        internal['_tagsById'] = null;
    });
    vi.spyOn(engine, 'GetOrLoadAllPeople').mockResolvedValue([
        { ID: PERSON_JORDAN_ID, FirstName: 'Jordan', LastName: 'Lee', FullName: 'Jordan Lee' },
    ]);
    vi.spyOn(engine, 'GetOrLoadActiveOrganizations').mockResolvedValue([
        { ID: ORG_ACME_ID, Name: 'Acme Corp', LinkedCompanyID: null },
    ]);
}

describe('All Work Shared-Dataset View Switching (WBS / List / Board / Timeline)', () => {
    let originalProvider: IMetadataProvider;

    beforeEach(() => {
        originalProvider = Metadata.Provider;
        TasksEngineBase.Instance.ClearUserScopedCaches();
        vi.spyOn(UserInfoEngine.Instance, 'Loaded', 'get').mockReturnValue(true);
        vi.spyOn(UserInfoEngine.Instance, 'GetSetting').mockReturnValue(undefined);
        vi.spyOn(UserInfoEngine.Instance, 'SetSettingDebounced').mockImplementation(() => {});
        vi.spyOn(UserInfoEngine.Instance, 'FlushPendingSettings').mockResolvedValue();
    });

    afterEach(() => {
        Metadata.Provider = originalProvider;
        TasksEngineBase.Instance.ClearUserScopedCaches();
        vi.restoreAllMocks();
    });

    it('loads Tasks ONCE on ngOnInit (zero duplicate LoadKPIs RunView) and fires ZERO additional RunViews across wbs -> list -> kanban -> gantt -> wbs and category/filter changes', async () => {
        seedTasksEngineMock();
        const harness = createMockDatasetHarness();

        const page = createInInjector(() => new TasksDashboardPageComponent());
        page.Provider = harness.provider;
        await page.ngOnInit();

        // Exactly ONE Tasks RunView + ONE Field Suggestions RunView + ONE batched RunViews call
        expect(harness.singleCalls.filter((e) => e === TASKS_ENGINE_ENTITIES.Tasks)).toHaveLength(1);
        expect(harness.batchCalls).toHaveLength(1);
        expect(page.DatasetLoaded).toBe(true);
        expect(page.WbsAllTasks).toHaveLength(3);
        expect(page.SharedDependencies).toHaveLength(1);
        expect(page.KanbanWorkflowStatuses).toHaveLength(2);
        expect(page.TotalPendingSuggestionsCount).toBe(1);

        // KPIs derived directly from shared dataset without any second Tasks query
        expect(page.KPIs.TotalActive).toBe(2);
        expect(page.KPIs.InProgress).toBe(1);
        expect(page.KPIs.Blocked).toBe(1);
        expect(page.KPIs.Overdue).toBe(1);

        // Reset counters — everything from here on MUST fire ZERO RunView / RunViews calls!
        harness.singleCalls.length = 0;
        harness.batchCalls.length = 0;

        // 1. Switch wbs -> list and mount TaskListComponent with shared inputs
        page.SetView('list');
        expect(page.ViewMode).toBe('list');
        const list = createInInjector(() => new TaskListComponent());
        list.Provider = harness.provider;
        list.Tasks = page.FilteredWbsTasks;
        list.PendingSuggestionsByTask = page.PendingSuggestionsByTask;
        list.SelectedIDs = [CHILD_ID];
        list.ngOnChanges({
            Tasks: new SimpleChange(null, list.Tasks, true),
            PendingSuggestionsByTask: new SimpleChange(null, list.PendingSuggestionsByTask, true),
            SelectedIDs: new SimpleChange(null, list.SelectedIDs, true),
        });
        list.ngOnInit();

        expect(list.tasks).toHaveLength(3);
        expect(list.selectedIDs).toEqual([CHILD_ID]);
        const listChild = list.tasks.find((t) => t.ID === CHILD_ID)!;
        expect(listChild.Depth).toBe(1);
        expect(listChild.Tags?.map((t) => t.Name)).toEqual(['Urgent']);
        expect(listChild.LinkedRecords?.map((l) => l.Name)).toEqual(['Order #1042']);
        expect(listChild.LoggedMinutes).toBe(180);
        expect(listChild.PendingSuggestionCount).toBe(1);

        // 2. Switch list -> kanban and mount TaskKanbanComponent with shared inputs + WorkflowStatuses
        page.SetView('kanban');
        expect(page.ViewMode).toBe('kanban');
        const kanban = createInInjector(() => new TaskKanbanComponent());
        kanban.Provider = harness.provider;
        kanban.Tasks = page.FilteredFlatTasks;
        kanban.WorkflowStatuses = page.KanbanWorkflowStatuses;
        kanban.PendingSuggestionsByTask = page.PendingSuggestionsByTask;
        kanban.ngOnInit();

        expect(kanban.cards).toHaveLength(3);
        expect(kanban.workflowStatuses).toHaveLength(2);
        // Workflow stage grouping works cleanly in controlled mode!
        kanban.onGroupByChange('workflow');
        expect(kanban.GroupBy).toBe('workflow');
        expect(kanban.columns.map((c) => c.Label)).toEqual(['In Review', 'Done', 'No Workflow Stage']);
        expect(kanban.CardsForColumn(STAGE_REVIEW_ID)).toHaveLength(2);
        expect(kanban.CardsForColumn(STAGE_DONE_ID)).toHaveLength(1);
        expect(kanban.rawTasks.find((t) => t.ID === CHILD_ID)?.LoggedMinutes).toBe(180);
        expect(kanban.rawTasks.find((t) => t.ID === CHILD_ID)?.PendingSuggestionCount).toBe(1);

        // 3. Switch kanban -> gantt and mount TaskGanttComponent with shared Tasks + Dependencies
        page.SetView('gantt');
        expect(page.ViewMode).toBe('gantt');
        const gantt = createInInjector(() => new TaskGanttComponent());
        gantt.Provider = harness.provider;
        gantt.Tasks = page.FilteredFlatTasks;
        gantt.Dependencies = page.SharedDependencies;
        gantt.ngOnInit();

        expect(gantt.items).toHaveLength(3);
        expect(gantt.links).toHaveLength(1);
        expect(gantt.links[0]).toMatchObject({
            ID: DEP_ID,
            SourceID: PHASE_ID,
            TargetID: CHILD_ID,
            Type: 'FS',
        });
        expect(gantt.CriticalPathIds.size).toBe(2);

        // 4. Switch gantt -> wbs
        page.SetView('wbs');
        expect(page.ViewMode).toBe('wbs');

        // 5. Filter by Category in left nav + Priority filter -> ZERO RunViews, KPIs & projections update in-memory!
        page.OnCategoryNavClicked({ id: CAT_OPS_ID, label: 'Operations' });
        expect(page.KPIs.TotalActive).toBe(1); // Only CHILD_ID is active in CAT_OPS_ID (DONE_ID is Completed)
        expect(page.FilteredWbsTasks.map((t) => t.ID)).toEqual([PHASE_ID, CHILD_ID, DONE_ID]); // WBS preserves PHASE_ID ancestor
        expect(page.FilteredFlatTasks.map((t) => t.ID)).toEqual([CHILD_ID, DONE_ID]); // Flat Board/Gantt excludes non-matching ancestor

        page.OnFilterValuesChange({ ...page.FilterValues, priority: 'Critical' });
        expect(page.FilteredWbsTasks.map((t) => t.ID)).toEqual([PHASE_ID, CHILD_ID]);
        expect(page.FilteredFlatTasks.map((t) => t.ID)).toEqual([CHILD_ID]);

        // Assert ZERO RunView or RunViews calls across ALL 4 view switches, child mounts, category click, and filter changes!
        expect(harness.singleCalls).toEqual([]);
        expect(harness.batchCalls).toEqual([]);
    });

    it('standalone TaskListComponent, TaskKanbanComponent, and TaskGanttComponent still self-load via RunView when Tasks === null', async () => {
        seedTasksEngineMock();
        const harness = createMockDatasetHarness();

        // 1. Standalone TaskListComponent
        const list = createInInjector(() => new TaskListComponent());
        list.Provider = harness.provider;
        list.ReadOnly = true;
        expect(list.Tasks).toBeNull();
        await list.loadTasks();
        expect(harness.singleCalls.filter((e) => e === TASKS_ENGINE_ENTITIES.Tasks)).toHaveLength(1);
        expect(list.tasks).toHaveLength(3);

        // 2. Standalone TaskKanbanComponent
        const kanban = createInInjector(() => new TaskKanbanComponent());
        kanban.Provider = harness.provider;
        expect(kanban.Tasks).toBeNull();
        await kanban.LoadTasks();
        expect(harness.singleCalls.filter((e) => e === TASKS_ENGINE_ENTITIES.Tasks)).toHaveLength(2);
        expect(kanban.cards).toHaveLength(3);
        expect(kanban.workflowStatuses).toHaveLength(2);

        // 3. Standalone TaskGanttComponent
        const gantt = createInInjector(() => new TaskGanttComponent());
        gantt.Provider = harness.provider;
        expect(gantt.Tasks).toBeNull();
        await gantt.LoadData();
        expect(harness.singleCalls.filter((e) => e === TASKS_ENGINE_ENTITIES.Tasks)).toHaveLength(3);
        expect(gantt.items).toHaveLength(3);
        expect(gantt.links).toHaveLength(1);
    });

    it('propagates Kanban drag (status + priority), List status toggle, and Gantt mobile toggle mutations into the shared dataset across all 4 views', async () => {
        seedTasksEngineMock();
        const harness = createMockDatasetHarness();

        const page = createInInjector(() => new TasksDashboardPageComponent());
        page.Provider = harness.provider;
        await page.ngOnInit();

        // 1. Kanban drag across Priority lanes updates shared dataset and refreshes once
        const kanban = createInInjector(() => new TaskKanbanComponent());
        kanban.Provider = harness.provider;
        kanban.Tasks = page.FilteredFlatTasks;
        kanban.WorkflowStatuses = page.KanbanWorkflowStatuses;
        kanban.ngOnInit();
        kanban.onGroupByChange('priority');

        const mutatedEvents: Array<{ TaskID: string; Priority?: string; Status?: string }> = [];
        kanban.AfterTaskMutated.subscribe((e) => mutatedEvents.push(e));

        const childCard = kanban.cards.find((c) => c.ID === CHILD_ID)!;
        await kanban.onCardMoved({ Card: childCard, FromColumn: 'Critical', ToColumn: 'High' });
        expect(mutatedEvents).toHaveLength(1);
        expect(mutatedEvents[0]).toEqual({ TaskID: CHILD_ID, Priority: 'High' });

        // Dashboard receives AfterTaskMutated -> shared dataset reflects 'High' immediately across all projections
        harness.singleCalls.length = 0;
        await page.OnKanbanTaskMutated({ TaskID: CHILD_ID, Priority: 'High' });
        expect(page.WbsAllTasks.find((t) => t.ID === CHILD_ID)?.Priority).toBe('High');
        expect(page.FilteredWbsTasks.find((t) => t.ID === CHILD_ID)?.Priority).toBe('High');
        expect(page.FilteredFlatTasks.find((t) => t.ID === CHILD_ID)?.Priority).toBe('High');
        // Exactly 1 Tasks refresh (not 2 for LoadKPIs + LoadWbsTasks!)
        expect(harness.singleCalls.filter((e) => e === TASKS_ENGINE_ENTITIES.Tasks)).toHaveLength(1);

        // 2. List status ring toggle marks CHILD_ID Completed -> KPIs & all views update consistently
        const list = createInInjector(() => new TaskListComponent());
        list.Provider = harness.provider;
        list.Tasks = page.FilteredWbsTasks;
        list.ngOnInit();

        const listChild = list.tasks.find((t) => t.ID === CHILD_ID)!;
        const statusEvents: Array<{ ID: string; Status: string }> = [];
        list.AfterStatusChange.subscribe((row) => statusEvents.push({ ID: row.ID, Status: row.Status }));

        harness.singleCalls.length = 0;
        await list.onRingToggle(listChild, 'Completed');
        // Child component fired ZERO RunViews because Tasks !== null!
        expect(harness.singleCalls).toEqual([]);
        expect(statusEvents).toEqual([{ ID: CHILD_ID, Status: 'Completed' }]);

        await page.OnListStatusChanged(listChild);
        expect(page.WbsAllTasks.find((t) => t.ID === CHILD_ID)?.Status).toBe('Completed');
        expect(page.KPIs.TotalActive).toBe(1);
        expect(page.KPIs.Blocked).toBe(0);
        expect(harness.singleCalls.filter((e) => e === TASKS_ENGINE_ENTITIES.Tasks)).toHaveLength(1);

        // 3. Gantt mobile status toggle emits AfterStatusChange without firing child RunView
        const gantt = createInInjector(() => new TaskGanttComponent());
        gantt.Provider = harness.provider;
        gantt.ReadOnly = false;
        gantt.Tasks = page.FilteredFlatTasks;
        gantt.Dependencies = page.SharedDependencies;
        gantt.ngOnInit();

        const ganttStatusEvents: Array<{ TaskID: string; NewStatus: string }> = [];
        gantt.AfterStatusChange.subscribe((e) => ganttStatusEvents.push(e));

        harness.singleCalls.length = 0;
        await gantt.onMobileStatusToggle({ TaskID: CHILD_ID, NewStatus: 'Open' });
        expect(harness.singleCalls).toEqual([]);
        expect(ganttStatusEvents).toEqual([{ TaskID: CHILD_ID, NewStatus: 'Open' }]);

        await page.OnGanttStatusChanged({ TaskID: CHILD_ID, NewStatus: 'Open' });
        expect(page.WbsAllTasks.find((t) => t.ID === CHILD_ID)?.Status).toBe('Open');
        expect(page.KPIs.TotalActive).toBe(2);
    });

    it('ProjectFilteredFlatTasks filters strictly without injecting non-matching ancestors', () => {
        const res = ProjectFilteredFlatTasks(
            [
                { ID: PHASE_ID, ParentID: null, Name: 'Phase 1', Status: 'InProgress', Priority: 'Medium' },
                { ID: CHILD_ID, ParentID: PHASE_ID, Name: 'Audit', Status: 'Blocked', Priority: 'Critical' },
            ],
            {
                CategoryID: null,
                SearchText: '',
                Status: null,
                Priority: 'Critical',
                TypeID: null,
                Assignee: null,
                DueDate: null,
                OrganizationID: null,
                CurrentPersonID: null,
                CurrentRoleIDs: [],
                OnlyPendingSuggestions: false,
                PendingSuggestionsByTask: new Map(),
            },
        );
        expect(res.map((t) => t.ID)).toEqual([CHILD_ID]);
    });

    it('wires controlled [Tasks], [Dependencies], [WorkflowStatuses], and [PendingSuggestionsByTask] bindings in tasks-dashboard.page.ts', () => {
        const source = readFileSync(join(ANGULAR_LIB_DIR, 'pages/tasks-dashboard.page.ts'), 'utf8');
        expect(source).toContain('[Tasks]="FilteredWbsTasks"');
        expect(source).toContain('[Tasks]="FilteredFlatTasks"');
        expect(source).toContain('[Dependencies]="SharedDependencies"');
        expect(source).toContain('[WorkflowStatuses]="KanbanWorkflowStatuses"');
        expect(source).toContain('[PendingSuggestionsByTask]="PendingSuggestionsByTask"');
        expect(source).toContain('(AfterTaskMutated)="OnKanbanTaskMutated($event)"');
        expect(source).toContain('(AfterStatusChange)="OnGanttStatusChanged($event)"');
        expect(source).not.toMatch(/\blocalStorage\s*[.\[]/);
    });
});
