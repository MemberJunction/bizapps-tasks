import '@angular/compiler';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import type { IMetadataProvider, IRunViewProvider, RunViewParams, RunViewResult } from '@memberjunction/core';
import { TasksEngineBase } from '@mj-biz-apps/tasks-core';
import { TaskEditPanelComponent } from '../components/task-edit-panel/task-edit-panel.component';
import { TaskListComponent } from '../components/task-list/task-list.component';

/**
 * The parent-task and assignee pickers only read a few columns. MJ's
 * GenericDatabaseProvider emits SELECT * when RunViewParams.Fields is omitted
 * (even with ResultType 'simple'), so each picker query must name its columns.
 */

const PERSON_ID = '66666666-6666-4666-8666-666666666666';
const TASK_ID = '11111111-1111-4111-8111-111111111111';
const OTHER_TASK_ID = '22222222-2222-4222-8222-222222222222';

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

function resultFor(params: RunViewParams): RunViewResult {
    if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
        return {
            Success: true,
            Results: [
                { ID: TASK_ID, Name: 'Current task' },
                { ID: OTHER_TASK_ID, Name: 'Parent candidate' },
            ],
        } as unknown as RunViewResult;
    }
    if (params.EntityName === 'MJ_BizApps_Common: People') {
        return { Success: true, Results: [{ ID: PERSON_ID, FirstName: 'Ada', LastName: 'Lovelace' }] } as unknown as RunViewResult;
    }
    return { Success: true, Results: [] } as unknown as RunViewResult;
}

/** Fake provider that records every RunViewParams sent through RunView or RunViews. */
function createRecordingProvider(): { provider: IMetadataProvider & IRunViewProvider; calls: RunViewParams[] } {
    const calls: RunViewParams[] = [];
    const provider = {
        CurrentUser: undefined,
        Roles: [],
        Entities: [],
        EntityByName: (name: string) => ({ ID: `ent-${name}`, Name: name }),
        RunView: vi.fn(async (params: RunViewParams): Promise<RunViewResult> => {
            calls.push(params);
            return resultFor(params);
        }),
        RunViews: vi.fn(async (paramsList: RunViewParams[]): Promise<RunViewResult[]> => {
            calls.push(...paramsList);
            return paramsList.map(resultFor);
        }),
    } as unknown as IMetadataProvider & IRunViewProvider;
    return { provider, calls };
}

function findCall(calls: RunViewParams[], entityName: string): RunViewParams {
    const match = calls.find((c) => c.EntityName === entityName);
    if (!match) {
        throw new Error(`No RunView call for ${entityName}; saw: ${calls.map((c) => c.EntityName).join(', ')}`);
    }
    return match;
}

describe('picker queries fetch only the columns the pickers read', () => {
    beforeEach(() => {
        TasksEngineBase.Instance.ClearUserScopedCaches();
        vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue(undefined);
        vi.spyOn(TasksEngineBase.Instance, 'GetOrLoadActiveOrganizations').mockResolvedValue([]);
    });

    afterEach(() => {
        TasksEngineBase.Instance.ClearUserScopedCaches();
        vi.restoreAllMocks();
    });

    it('TaskEditPanelComponent parent-task and scoped-people lookups request only ID/Name and ID/FirstName/LastName', async () => {
        const { provider, calls } = createRecordingProvider();
        const panel = createInInjector(() => new TaskEditPanelComponent());
        panel.Provider = provider;
        panel.TaskID = TASK_ID;
        panel.AssigneeScope = [PERSON_ID];

        await (panel as unknown as { loadLookups(): Promise<void> }).loadLookups();

        expect(findCall(calls, 'MJ_BizApps_Tasks: Tasks').Fields).toEqual(['ID', 'Name']);
        expect(findCall(calls, 'MJ_BizApps_Common: People').Fields).toEqual(['ID', 'FirstName', 'LastName']);
        // The pickers still get what they render.
        expect(panel.availableTasks).toEqual([{ ID: OTHER_TASK_ID, Name: 'Parent candidate' }]);
        expect(panel.people).toEqual([{ ID: PERSON_ID, FirstName: 'Ada', LastName: 'Lovelace' }]);
    });

    it('TaskListComponent scoped quick-add people lookup requests only ID/FirstName/LastName', async () => {
        const { provider, calls } = createRecordingProvider();
        const list = createInInjector(() => new TaskListComponent());
        list.Provider = provider;
        list.AssigneeScope = [PERSON_ID];

        await (list as unknown as { loadQuickAddPeople(): Promise<void> }).loadQuickAddPeople();

        expect(findCall(calls, 'MJ_BizApps_Common: People').Fields).toEqual(['ID', 'FirstName', 'LastName']);
        expect(list.quickAddPeople).toEqual([{ ID: PERSON_ID, FirstName: 'Ada', LastName: 'Lovelace' }]);
    });
});
