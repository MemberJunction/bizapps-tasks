import '@angular/compiler';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { KanbanBeforeCardMoveEvent } from '@memberjunction/ng-kanban';
import {
    TaskKanbanComponent,
    type KanbanQuickAddTaskEvent,
    type KanbanTaskData,
    type TaskKanbanControlledItem,
} from '../components/task-kanban/task-kanban.component';
import { TasksUserPreferencesService } from '../preferences/tasks-user-preferences.service';

function createCdr(): ChangeDetectorRef {
    return {
        markForCheck: vi.fn(),
        detach: vi.fn(),
        detectChanges: vi.fn(),
        checkNoChanges: vi.fn(),
        reattach: vi.fn(),
    };
}

function createNoopPrefs(): TasksUserPreferencesService {
    return {
        ReadRaw: vi.fn().mockReturnValue(undefined),
        IsLoaded: vi.fn().mockReturnValue(true),
        EnsureReady: vi.fn().mockResolvedValue(true),
        WriteRawDebounced: vi.fn(),
        FlushPending: vi.fn(),
    } as unknown as TasksUserPreferencesService;
}

function createKanban(): TaskKanbanComponent {
    const injector = Injector.create({
        providers: [
            { provide: ChangeDetectorRef, useValue: createCdr() },
            { provide: TasksUserPreferencesService, useValue: createNoopPrefs() },
        ],
    });
    return runInInjectionContext(injector, () => new TaskKanbanComponent());
}

const SAMPLE_TASKS: TaskKanbanControlledItem[] = [
    {
        ID: '11111111-1111-4111-8111-111111111111',
        Name: 'Finalize cold-chain webhook policy',
        Description: 'Retry with exponential backoff',
        Status: 'Open',
        Priority: 'Critical',
        DueAt: '2026-12-10T00:00:00.000Z',
        PercentComplete: 25,
        HoursEstimated: 6,
        LoggedMinutes: 90,
        ParentID: null,
        OrganizationID: 'org-mc',
        OrganizationName: 'MoreCheese',
        AssigneeNames: ['Alex Morgan'],
        PendingSuggestionCount: 2,
    },
    {
        ID: '22222222-2222-4222-8222-222222222222',
        Name: 'Migrate TaskKanbanComponent to mj-kanban-board',
        Description: 'Delete duplicate drag-drop boilerplate',
        Status: 'InProgress',
        Priority: 'High',
        DueAt: '2026-12-20T00:00:00.000Z',
        PercentComplete: 60,
        HoursEstimated: 8,
        LoggedMinutes: 240,
        ParentID: null,
        OrganizationID: 'org-ns',
        OrganizationName: 'Northstar Industrial',
        AssigneeNames: ['Kai Lin', 'Priya Shah'],
    },
    {
        ID: '33333333-3333-4333-8333-333333333333',
        Name: 'Approve carrier credentials',
        Description: null,
        Status: 'Blocked',
        Priority: 'Critical',
        DueAt: '2026-12-01T00:00:00.000Z',
        PercentComplete: 0,
        HoursEstimated: 2.5,
        LoggedMinutes: 0,
        ParentID: null,
        OrganizationID: 'org-mc',
        OrganizationName: 'MoreCheese',
        AssigneeNames: ['Alex Morgan'],
    },
];

describe('TaskKanbanComponent (Unified <mj-kanban-board> migration)', () => {
    it('builds swimlanes by Organization, Assignee, and Priority with column hours summaries and WIP limits', () => {
        const comp = createKanban();
        comp.Tasks = SAMPLE_TASKS;
        comp.WipLimits = { InProgress: 3, Blocked: 1 };
        comp.SwimlaneBy = 'organization';
        comp.ngOnInit();

        expect(comp.swimlanes.map((s) => s.Key)).toEqual(['MoreCheese', 'Northstar Industrial']);
        expect(comp.cards.find((c) => c.ID === SAMPLE_TASKS[0].ID)?.SwimlaneKey).toBe('MoreCheese');
        expect(comp.cards.find((c) => c.ID === SAMPLE_TASKS[1].ID)?.SwimlaneKey).toBe('Northstar Industrial');

        const inProgressCol = comp.columns.find((c) => c.Key === 'InProgress');
        expect(inProgressCol?.WipLimit).toBe(3);
        expect(inProgressCol?.Summary?.FormattedValue).toBe('8h');
        expect(comp.TotalPendingSuggestions).toBe(2);

        comp.OnSwimlaneByChange('priority');
        expect(comp.swimlanes.map((s) => s.Key)).toEqual(['Critical', 'High', 'Medium', 'Low']);
        expect(comp.cards.find((c) => c.ID === SAMPLE_TASKS[0].ID)?.SwimlaneKey).toBe('Critical');
    });

    it('applies optimistic status update and rolls back cleanly if entity.Save() returns false', async () => {
        const fakeUser = { ID: 'u-1', Name: 'Alex' } as UserInfo;
        const fakeEntity = {
            InnerLoad: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(false),
            LatestResult: { CompleteMessage: 'Transition denied by policy' },
            Status: 'Open',
            Priority: 'Critical',
        };
        const getEntityObject = vi.fn().mockResolvedValue(fakeEntity);
        const provider = {
            CurrentUser: fakeUser,
            GetEntityObject: getEntityObject,
        } as unknown as IMetadataProvider;

        const comp = createKanban();
        comp.Provider = provider;
        comp.Tasks = SAMPLE_TASKS;
        comp.ngOnInit();

        const card = comp.cards.find((c) => c.ID === SAMPLE_TASKS[0].ID)!;
        await comp.onCardMoved({ Card: card, FromColumn: 'Open', ToColumn: 'Completed' });

        // ProviderToUse.CurrentUser must be forwarded to GetEntityObject
        expect(getEntityObject).toHaveBeenCalledWith('MJ_BizApps_Tasks: Tasks', fakeUser);
        // Optimistic move rolled back cleanly on save refusal
        expect(comp.rawTasks.find((t) => t.ID === SAMPLE_TASKS[0].ID)?.Status).toBe('Open');
        expect(comp.CardsForColumn('Open').map((c) => c.ID)).toContain(SAMPLE_TASKS[0].ID);
        expect(comp.moveError).toContain('Transition denied by policy');
    });

    it('persists cross-swimlane priority + status move in a single save when SwimlaneBy === "priority"', async () => {
        const fakeUser = { ID: 'u-1', Name: 'Alex' } as UserInfo;
        const fakeEntity = {
            InnerLoad: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
            Status: 'Open',
            Priority: 'Critical',
        };
        const provider = {
            CurrentUser: fakeUser,
            GetEntityObject: vi.fn().mockResolvedValue(fakeEntity),
        } as unknown as IMetadataProvider;

        const comp = createKanban();
        comp.Provider = provider;
        comp.Tasks = SAMPLE_TASKS;
        comp.SwimlaneBy = 'priority';
        comp.ngOnInit();

        const mutated: Array<Record<string, unknown>> = [];
        comp.AfterTaskMutated.subscribe((e) => mutated.push(e as unknown as Record<string, unknown>));

        const card = comp.cards.find((c) => c.ID === SAMPLE_TASKS[0].ID)!;
        await comp.onCardMoved({
            Card: card,
            FromColumn: 'Open',
            ToColumn: 'InProgress',
            FromSwimlane: 'Critical',
            ToSwimlane: 'High',
        });

        expect(fakeEntity.Status).toBe('InProgress');
        expect(fakeEntity.Priority).toBe('High');
        expect(fakeEntity.Save).toHaveBeenCalledTimes(1);
        expect(mutated).toHaveLength(1);
        expect(mutated[0]).toMatchObject({
            TaskID: SAMPLE_TASKS[0].ID,
            Status: 'InProgress',
            Priority: 'High',
        });
    });

    it('vetoes cross-swimlane move via BeforeCardMove when SwimlaneBy is non-editable (organization)', () => {
        const comp = createKanban();
        comp.Tasks = SAMPLE_TASKS;
        comp.SwimlaneBy = 'organization';
        comp.ngOnInit();

        const card = comp.cards[0];
        const before: KanbanBeforeCardMoveEvent<KanbanTaskData> = {
            Card: card,
            FromColumn: 'Open',
            ToColumn: 'Open',
            FromSwimlane: 'MoreCheese',
            ToSwimlane: 'Northstar Industrial',
            Cancel: false,
        };
        comp.OnBeforeBoardCardMove(before);
        expect(before.Cancel).toBe(true);
    });

    it('tracks collapsed columns and emits QuickAddTaskRequested on inline quick-add submit', async () => {
        const comp = createKanban();
        comp.Tasks = SAMPLE_TASKS;
        comp.ngOnInit();

        const collapsedChanges: string[][] = [];
        comp.CollapsedColumnsChange.subscribe((c) => collapsedChanges.push(c));
        comp.OnCollapsedColumnsChange(['Completed']);
        expect(comp.CollapsedColumns).toEqual(['Completed']);
        expect(collapsedChanges).toEqual([['Completed']]);

        const quickAdded: KanbanQuickAddTaskEvent[] = [];
        comp.QuickAddTaskRequested.subscribe((e) => quickAdded.push(e));

        comp.OpenQuickAdd('InProgress');
        comp.QuickAddDraftTitle = '  Ship unified Kanban  ';
        await comp.SubmitQuickAdd('InProgress');

        expect(quickAdded).toHaveLength(1);
        expect(quickAdded[0]).toEqual({
            Title: 'Ship unified Kanban',
            ColumnKey: 'InProgress',
            Status: 'InProgress',
            Priority: 'Medium',
            TaskTypeStatusID: null,
        });
        expect(comp.ActiveQuickAddKey).toBeNull();
    });
});
