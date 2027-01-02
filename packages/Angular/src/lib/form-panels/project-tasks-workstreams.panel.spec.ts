import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it, vi, beforeEach } from 'vitest';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { MJGlobal } from '@memberjunction/global';
import type { IEntityDataProvider, IMetadataProvider, IRunViewProvider, RunViewParams, RunViewResult } from '@memberjunction/core';
import type { MJProjectEntity } from '@memberjunction/core-entities';
import { BaseFormPanel, type BaseFormComponent, type FormNavigationEvent } from '@memberjunction/ng-base-forms';
import {
    MJ_PROJECTS_ENTITY_NAME,
    MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
    TASKS_ENGINE_ENTITIES,
    TasksEngineBase,
} from '@mj-biz-apps/tasks-core';

vi.mock('@memberjunction/core-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core-entities')>();
    return {
        ...actual,
        UserInfoEngine: {
            Instance: {
                GetSetting: vi.fn(() => null),
                SetSettingDebounced: vi.fn(),
            },
        },
    };
});

import {
    PROJECT_TASKS_ROOTS_ONLY_SETTING_KEY,
    PROJECT_TASKS_WORKSTREAMS_PANEL_KEY,
    PROJECT_TASKS_WORKSTREAMS_SECTION_KEY,
    ProjectTasksWorkstreamsPanel,
} from './project-tasks-workstreams.panel';
import { UserInfoEngine } from '@memberjunction/core-entities';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);

const PROJ_ID = '11111111-1111-4111-8111-111111111111';
const TASK_DIRECT = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const TASK_LINKED = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const TYPE_TASK_ID = '22222222-2222-4222-8222-222222222222';
const TASKS_ENTITY_ID = 'b348ffa2-b1a7-4ac2-b6fd-f4e0c0697466';

const RAW_COLOR_LITERAL_RE = /#[0-9a-fA-F]{3,8}\b|\b(?:rgb|rgba|hsl|hsla)\s*\(/i;

interface MockTaskEntity {
    NewRecord: ReturnType<typeof vi.fn>;
    Save: ReturnType<typeof vi.fn>;
    Name: string;
    TypeID: string;
    Status: string;
    Priority: string;
    ProjectID: string | null;
    DueAt: Date | null;
    LatestResult?: { CompleteMessage?: string };
}

function createPanel(options?: {
    record?: Partial<MJProjectEntity>;
    provider?: IMetadataProvider;
    onNavigate?: (event: FormNavigationEvent) => void;
    setSectionRowCount?: (key: string, count: number) => void;
}): ProjectTasksWorkstreamsPanel {
    const cdr: ChangeDetectorRef = {
        markForCheck: vi.fn(),
        detach: vi.fn(),
        detectChanges: vi.fn(),
        checkNoChanges: vi.fn(),
        reattach: vi.fn(),
    };
    const injector = Injector.create({
        providers: [{ provide: ChangeDetectorRef, useValue: cdr }],
    });
    const panel = runInInjectionContext(injector, () => new ProjectTasksWorkstreamsPanel());
    panel.Record = (options?.record ?? {
        ID: PROJ_ID,
        Name: 'Global Launch',
        IsSaved: true,
    }) as MJProjectEntity;
    if (options?.provider) {
        panel.Provider = options.provider;
    }
    panel.FormComponent = {
        ProviderToUse: options?.provider,
        OnFormNavigate: options?.onNavigate ?? vi.fn(),
        SetSectionRowCount: options?.setSectionRowCount ?? vi.fn(),
    } as unknown as BaseFormComponent;
    return panel;
}

describe('ProjectTasksWorkstreamsPanel (MJ: Projects Form Contribution)', () => {
    beforeEach(() => {
        vi.restoreAllMocks();
    });

    it('registers as a Primary after-related BaseFormPanel contribution on MJ: Projects', () => {
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormPanel,
            PROJECT_TASKS_WORKSTREAMS_PANEL_KEY,
        );
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(ProjectTasksWorkstreamsPanel);

        const meta = reg?.Metadata as Record<string, unknown> | undefined;
        expect(meta?.['entity']).toBe(MJ_PROJECTS_ENTITY_NAME);
        expect(meta?.['slot']).toBe('after-related');
        expect(meta?.['contributionKey']).toBe(PROJECT_TASKS_WORKSTREAMS_SECTION_KEY);
        expect(meta?.['sectionKey']).toBe(PROJECT_TASKS_WORKSTREAMS_SECTION_KEY);
        expect(meta?.['inclusion']).toBe('Primary');
        expect(meta?.['visibleWhen']).toBe('saved');
        expect(meta?.['whenEmpty']).toBe('show');
        expect(meta?.['relatedEntity']).toBe(TASKS_ENGINE_ENTITIES.Tasks);
        expect(meta?.['relatedJoinField']).toBe('ProjectID');
    });

    it('loads direct and polymorphic tasks, updates left-nav section count, filters, and persists RootsOnly via UserInfoEngine', async () => {
        const setSectionRowCount = vi.fn();
        const onNavigate = vi.fn();
        const mockUser = { ID: '99999999-9999-4999-8999-999999999999' };

        const entitiesByName: Record<string, { ID: string; Name: string; Fields: Array<{ Name: string }>; GetUserPermisions: () => { CanRead: boolean; CanCreate: boolean } }> = {
            [TASKS_ENGINE_ENTITIES.Tasks]: {
                ID: TASKS_ENTITY_ID,
                Name: TASKS_ENGINE_ENTITIES.Tasks,
                Fields: [{ Name: 'ID' }, { Name: 'ProjectID' }],
                GetUserPermisions: () => ({ CanRead: true, CanCreate: true }),
            },
            [MJ_PROJECT_RECORD_LINKS_ENTITY_NAME]: {
                ID: 'f1111111-1111-4111-8111-111111111111',
                Name: MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
                Fields: [{ Name: 'ID' }],
                GetUserPermisions: () => ({ CanRead: true, CanCreate: false }),
            },
            [TASKS_ENGINE_ENTITIES.TaskAssignments]: {
                ID: 'f2222222-2222-4222-8222-222222222222',
                Name: TASKS_ENGINE_ENTITIES.TaskAssignments,
                Fields: [{ Name: 'ID' }],
                GetUserPermisions: () => ({ CanRead: true, CanCreate: false }),
            },
        };

        const mockProvider = {
            CurrentUser: mockUser,
            Roles: [],
            EntityByName: (name: string) => entitiesByName[name],
            EntityByID: (id: string) => Object.values(entitiesByName).find((e) => e.ID === id),
            RunView: vi.fn(),
            RunViews: vi.fn(async (params: RunViewParams[]): Promise<RunViewResult[]> =>
                params.map((p) => {
                    if (p.EntityName === TASKS_ENGINE_ENTITIES.Tasks && p.ExtraFilter?.includes('ProjectID =')) {
                        return {
                            Success: true,
                            Results: [
                                {
                                    ID: TASK_DIRECT,
                                    Name: 'Release Readiness Workstream',
                                    Status: 'InProgress',
                                    Priority: 'High',
                                    PercentComplete: 60,
                                    ParentID: null,
                                    Type: 'Workstream',
                                },
                            ],
                        } as RunViewResult;
                    }
                    if (p.EntityName === MJ_PROJECT_RECORD_LINKS_ENTITY_NAME) {
                        return {
                            Success: true,
                            Results: [
                                {
                                    ID: '90000000-0000-4000-8000-000000000001',
                                    RecordID: TASK_LINKED,
                                    IsPinned: true,
                                    ProjectLinkType: 'Deliverable',
                                },
                            ],
                        } as RunViewResult;
                    }
                    if (p.EntityName === TASKS_ENGINE_ENTITIES.Tasks && p.ExtraFilter?.includes('ID IN')) {
                        return {
                            Success: true,
                            Results: [
                                {
                                    ID: TASK_LINKED,
                                    Name: 'Launch Press Release',
                                    Status: 'Completed',
                                    Priority: 'Medium',
                                    PercentComplete: 100,
                                    ParentID: null,
                                    Type: 'Deliverable',
                                },
                            ],
                        } as RunViewResult;
                    }
                    return { Success: true, Results: [] } as RunViewResult;
                }),
            ),
        } as unknown as IMetadataProvider & IRunViewProvider;

        vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue(undefined);
        vi.spyOn(TasksEngineBase.Instance, 'CanReadEntity').mockReturnValue(true);
        vi.spyOn(TasksEngineBase.Instance, 'TaskTypes', 'get').mockReturnValue([
            { ID: TYPE_TASK_ID, Name: 'Task', Code: 'TASK', IsActive: true } as never,
        ]);

        const panel = createPanel({
            provider: mockProvider,
            onNavigate,
            setSectionRowCount,
        });
        await panel.RefreshTasks();

        expect(panel.Items).toHaveLength(2);
        expect(panel.CanCreateTasks).toBe(true);
        expect(setSectionRowCount).toHaveBeenCalledWith(PROJECT_TASKS_WORKSTREAMS_SECTION_KEY, 2);

        panel.SetFilter('completed');
        expect(panel.FilteredItems.map((i) => i.TaskID)).toEqual([TASK_LINKED]);

        panel.ToggleRootsOnly();
        expect(panel.RootsOnly).toBe(true);
        expect(UserInfoEngine.Instance.SetSettingDebounced).toHaveBeenCalledWith(
            PROJECT_TASKS_ROOTS_ONLY_SETTING_KEY,
            'true',
        );

        panel.OpenTask(TASK_DIRECT);
        expect(onNavigate).toHaveBeenCalledWith(
            expect.objectContaining({
                Kind: 'record',
                EntityName: TASKS_ENGINE_ENTITIES.Tasks,
            }),
        );
    });

    it('creates a new Task linked via ProjectID when submitting the 1-click Add Task / Workstream composer', async () => {
        const createdTask: MockTaskEntity = {
            NewRecord: vi.fn(),
            Save: vi.fn().mockResolvedValue(true),
            Name: '',
            TypeID: '',
            Status: '',
            Priority: '',
            ProjectID: null,
            DueAt: null,
        };

        const mockProvider = {
            CurrentUser: { ID: '99999999-9999-4999-8999-999999999999' },
            Roles: [],
            EntityByName: () => ({
                ID: TASKS_ENTITY_ID,
                Name: TASKS_ENGINE_ENTITIES.Tasks,
                Fields: [{ Name: 'ID' }, { Name: 'ProjectID' }],
                GetUserPermisions: () => ({ CanRead: true, CanCreate: true }),
            }),
            EntityByID: () => undefined,
            GetEntityObject: vi.fn().mockResolvedValue(createdTask),
            RunView: vi.fn(),
            RunViews: vi.fn().mockResolvedValue([{ Success: true, Results: [] }]),
        } as unknown as IMetadataProvider & IEntityDataProvider & IRunViewProvider;

        vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue(undefined);
        vi.spyOn(TasksEngineBase.Instance, 'CanReadEntity').mockReturnValue(true);
        vi.spyOn(TasksEngineBase.Instance, 'TaskTypes', 'get').mockReturnValue([
            { ID: TYPE_TASK_ID, Name: 'Task', Code: 'TASK', IsActive: true } as never,
        ]);

        const panel = createPanel({ provider: mockProvider });
        panel.OpenQuickAdd();
        panel.NewTaskTitle = 'Kickoff Security Review';
        panel.NewTaskPriority = 'High';
        panel.NewTaskDueDate = '2027-02-15';

        await panel.CreateTask();

        expect(createdTask.NewRecord).toHaveBeenCalledTimes(1);
        expect(createdTask.Name).toBe('Kickoff Security Review');
        expect(createdTask.TypeID).toBe(TYPE_TASK_ID);
        expect(createdTask.Status).toBe('Open');
        expect(createdTask.Priority).toBe('High');
        expect(createdTask.ProjectID).toBe(PROJ_ID);
        expect(createdTask.DueAt).toBeInstanceOf(Date);
        expect(createdTask.Save).toHaveBeenCalledTimes(1);
        expect(panel.ShowQuickAdd).toBe(false);
        expect(panel.CreateError).toBeNull();
    });

    it('enforces OnPush, 100% --mj-* semantic tokens (zero hardcoded colors), zero localStorage, and zero .Get()/.Set()', () => {
        const src = readFileSync(join(__dirname, 'project-tasks-workstreams.panel.ts'), 'utf8');
        expect(src).toContain('ChangeDetectionStrategy.OnPush');
        expect(src).not.toMatch(/\blocalStorage\s*[.\[]/);
        expect(src).not.toMatch(/\.\s*(?:Get|Set)\s*\(\s*['"]/);
        expect(src).not.toMatch(/\b(?:as\s+any|:\s*any)\b/);
        expect(src).not.toMatch(/\bas\s+unknown\b/);

        const stylesMatch = src.match(/styles:\s*\[`([\s\S]*?)`\]/);
        expect(stylesMatch).toBeTruthy();
        expect(stylesMatch?.[1]).toContain('--mj-');
        expect(stylesMatch?.[1]).not.toMatch(RAW_COLOR_LITERAL_RE);

        const templateMatch = src.match(/template:\s*`([\s\S]*?)`/);
        expect(templateMatch).toBeTruthy();
        expect(templateMatch?.[1]).not.toMatch(RAW_COLOR_LITERAL_RE);
    });
});
