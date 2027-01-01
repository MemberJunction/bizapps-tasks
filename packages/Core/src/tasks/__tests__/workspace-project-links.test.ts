import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, IRunViewProvider, RunViewParams, RunViewResult } from '@memberjunction/core';
import {
    ComputeProjectTasksRollup,
    FilterProjectWorkstreamItems,
    IsProjectTaskOverdue,
    LoadProjectTasksAndWorkstreams,
    LoadWorkspaceProjectsForTask,
    MJ_PROJECTS_ENTITY_NAME,
    MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
    MergeProjectLinkedTasks,
    MergeWorkspaceProjectsForTask,
    type ProjectTaskAssigneeSummary,
    type RawProjectRecordLinkToTaskRow,
    type RawProjectSubtaskRow,
    type RawProjectTaskRow,
} from '../workspace-project-links.js';
import { TASKS_ENGINE_ENTITIES, TasksEngineBase } from '../../engine/TasksEngineBase.js';

const PROJ_A = '11111111-1111-4111-8111-111111111111';
const PROJ_B = '22222222-2222-4222-8222-222222222222';
const TASK_1 = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const TASK_2 = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const TASK_3 = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const SUB_1 = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const SUB_2 = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
const TASKS_ENT_ID = 'b348ffa2-b1a7-4ac2-b6fd-f4e0c0697466';

describe('workspace-project-links pure helpers', () => {
    it('merges direct ProjectID tasks and polymorphic ProjectRecordLink tasks without duplicates and computes workstream rollups', () => {
        const directTasks: RawProjectTaskRow[] = [
            {
                ID: TASK_1,
                Name: 'Q4 Launch Workstream',
                Status: 'InProgress',
                Priority: 'High',
                DueAt: '2027-02-01T00:00:00.000Z',
                PercentComplete: 20,
                ParentID: null,
                Type: 'Project',
                Sequence: 1,
            },
            {
                ID: TASK_2,
                Name: 'Security Sign-Off',
                Status: 'Blocked',
                Priority: 'Critical',
                DueAt: '2027-01-15T00:00:00.000Z',
                PercentComplete: 0,
                ParentID: null,
                Type: 'Approval',
                Sequence: 2,
            },
        ];

        const linkedTasks: RawProjectTaskRow[] = [
            {
                ID: TASK_3,
                Name: 'Partner Briefing Deck',
                Status: 'Completed',
                Priority: 'Medium',
                DueAt: '2027-01-10T00:00:00.000Z',
                PercentComplete: 100,
                ParentID: null,
                Type: 'Deliverable',
                Sequence: 3,
            },
        ];

        const recordLinks: RawProjectRecordLinkToTaskRow[] = [
            {
                ID: '90000000-0000-4000-8000-000000000001',
                RecordID: TASK_1.toUpperCase(), // overlaps direct task
                IsPinned: true,
                ProjectLinkType: 'Deliverable',
            },
            {
                ID: '90000000-0000-4000-8000-000000000002',
                RecordID: TASK_3,
                IsPinned: false,
                ProjectLinkType: 'Reference',
            },
        ];

        const subtasks: RawProjectSubtaskRow[] = [
            { ID: SUB_1, ParentID: TASK_1, RootParentID: TASK_1, Status: 'Completed', PercentComplete: 100 },
            { ID: SUB_2, ParentID: TASK_1, RootParentID: TASK_1, Status: 'InProgress', PercentComplete: 50 },
        ];

        const assigneesByTaskId = new Map<string, readonly ProjectTaskAssigneeSummary[]>([
            [
                TASK_1,
                [
                    {
                        AssignmentID: '80000000-0000-4000-8000-000000000001',
                        AssigneeEntityName: TASKS_ENGINE_ENTITIES.People,
                        AssigneeRecordID: '70000000-0000-4000-8000-000000000001',
                        DisplayName: 'Alex Rivera',
                        IsRole: false,
                        RoleName: 'Owner',
                        Status: 'Accepted',
                    },
                ],
            ],
        ]);

        const merged = MergeProjectLinkedTasks({
            directTasks,
            linkedTasks,
            recordLinks,
            subtasks,
            assigneesByTaskId,
        });

        expect(merged).toHaveLength(3);
        // Pinned task sorts first
        expect(merged[0].TaskID).toBe(TASK_1);
        expect(merged[0].LinkSource).toBe('both');
        expect(merged[0].IsPinned).toBe(true);
        expect(merged[0].LinkTypeName).toBe('Deliverable');
        expect(merged[0].TotalSubtreeCount).toBe(2);
        expect(merged[0].CompletedChildCount).toBe(1);
        expect(merged[0].RollupPercentComplete).toBe(75); // avg(100, 50)
        expect(merged[0].Assignees).toHaveLength(1);
        expect(merged[0].Assignees[0].DisplayName).toBe('Alex Rivera');

        // Active Critical task next, completed task last
        expect(merged[1].TaskID).toBe(TASK_2);
        expect(merged[1].LinkSource).toBe('direct-fk');
        expect(merged[2].TaskID).toBe(TASK_3);
        expect(merged[2].LinkSource).toBe('record-link');

        const rollup = ComputeProjectTasksRollup(merged, new Date('2027-01-20T00:00:00.000Z'));
        expect(rollup.TotalTasks).toBe(3);
        expect(rollup.RootWorkstreamCount).toBe(3);
        expect(rollup.CompletedCount).toBe(1);
        expect(rollup.InProgressCount).toBe(1);
        expect(rollup.BlockedCount).toBe(1);
        expect(rollup.OverdueCount).toBe(1); // TASK_2 due Jan 15 < Jan 20
        expect(rollup.AveragePercentComplete).toBe(58); // round((75 + 0 + 100) / 3)
    });

    it('filters project workstream items by bucket, search text, and roots-only', () => {
        const items = MergeProjectLinkedTasks({
            directTasks: [
                {
                    ID: TASK_1,
                    Name: 'Alpha Launch',
                    Status: 'InProgress',
                    Priority: 'High',
                    ParentID: null,
                    Type: 'Workstream',
                },
                {
                    ID: SUB_1,
                    Name: 'Alpha Subtask',
                    Status: 'Blocked',
                    Priority: 'Medium',
                    ParentID: TASK_1,
                    RootParentID: TASK_1,
                    Type: 'Task',
                },
                {
                    ID: TASK_3,
                    Name: 'Beta Retrospective',
                    Status: 'Completed',
                    Priority: 'Low',
                    ParentID: null,
                    Type: 'Task',
                },
            ],
            linkedTasks: [],
            recordLinks: [],
        });

        expect(FilterProjectWorkstreamItems(items, 'all', '', true)).toHaveLength(2);
        expect(FilterProjectWorkstreamItems(items, 'blocked', '', false).map((i) => i.TaskID)).toEqual([SUB_1]);
        expect(FilterProjectWorkstreamItems(items, 'completed', '', false).map((i) => i.TaskID)).toEqual([TASK_3]);
        expect(FilterProjectWorkstreamItems(items, 'active', 'alpha', false)).toHaveLength(2);
        expect(IsProjectTaskOverdue({ Status: 'Completed', DueAt: '2020-01-01T00:00:00.000Z' })).toBe(false);
        expect(IsProjectTaskOverdue({ Status: 'Open', DueAt: '2020-01-01T00:00:00.000Z' })).toBe(true);
    });

    it('merges direct Task.ProjectID and polymorphic ProjectRecordLinks for a single Task without duplicates', () => {
        const merged = MergeWorkspaceProjectsForTask({
            directProjectId: PROJ_A,
            directProjectName: 'Platform Rollout',
            recordLinks: [
                { ID: '1', ProjectID: PROJ_A.toUpperCase(), Project: 'Platform Rollout', IsPinned: true },
                { ID: '2', ProjectID: PROJ_B, Project: 'Q1 Executive Goals', IsPinned: false },
            ],
        });

        expect(merged).toHaveLength(2);
        expect(merged[0].ProjectID).toBe(PROJ_A);
        expect(merged[0].Source).toBe('both');
        expect(merged[0].IsPinned).toBe(true);
        expect(merged[1].ProjectID).toBe(PROJ_B);
        expect(merged[1].Source).toBe('record-link');
    });

    it('computes transitive descendant progress rollups accurately for mid-tree linked tasks', () => {
        const topRoot = '10000000-0000-4000-8000-000000000001';
        const midNode = '10000000-0000-4000-8000-000000000002';
        const childA = '10000000-0000-4000-8000-000000000003';
        const grandChildB = '10000000-0000-4000-8000-000000000004';
        const siblingOutsideMid = '10000000-0000-4000-8000-000000000005';

        const merged = MergeProjectLinkedTasks({
            directTasks: [
                {
                    ID: midNode,
                    Name: 'Mid-Tree Workstream',
                    Status: 'InProgress',
                    Priority: 'High',
                    ParentID: topRoot,
                    RootParentID: topRoot,
                    PercentComplete: 10,
                },
            ],
            linkedTasks: [],
            recordLinks: [],
            subtasks: [
                { ID: topRoot, ParentID: null, RootParentID: topRoot, Status: 'InProgress', PercentComplete: 0 },
                { ID: midNode, ParentID: topRoot, RootParentID: topRoot, Status: 'InProgress', PercentComplete: 10 },
                { ID: childA, ParentID: midNode, RootParentID: topRoot, Status: 'Completed', PercentComplete: 100 },
                { ID: grandChildB, ParentID: childA, RootParentID: topRoot, Status: 'InProgress', PercentComplete: 50 },
                // Sibling under topRoot must NOT be counted under midNode
                { ID: siblingOutsideMid, ParentID: topRoot, RootParentID: topRoot, Status: 'Open', PercentComplete: 0 },
            ],
        });

        expect(merged).toHaveLength(1);
        expect(merged[0].TaskID).toBe(midNode);
        expect(merged[0].TotalSubtreeCount).toBe(2);
        expect(merged[0].CompletedChildCount).toBe(1);
        expect(merged[0].RollupPercentComplete).toBe(75); // avg(100, 50)
    });
});

describe('workspace-project-links batched RunView loaders', () => {
    it('gates LoadProjectTasksAndWorkstreams on CanReadEntity and batches direct + polymorphic queries into RunViews', async () => {
        const runViewsCalls: RunViewParams[][] = [];
        const mockUser = { ID: '99999999-9999-4999-8999-999999999999' };

        const entitiesByName: Record<string, { ID: string; Name: string; Fields: Array<{ Name: string }>; GetUserPermisions: () => { CanRead: boolean; CanCreate: boolean } }> = {
            [TASKS_ENGINE_ENTITIES.Tasks]: {
                ID: TASKS_ENT_ID,
                Name: TASKS_ENGINE_ENTITIES.Tasks,
                Fields: [{ Name: 'ID' }, { Name: 'ProjectID' }],
                GetUserPermisions: () => ({ CanRead: true, CanCreate: true }),
            },
            [MJ_PROJECT_RECORD_LINKS_ENTITY_NAME]: {
                ID: 'f1111111-1111-4111-8111-111111111111',
                Name: MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
                Fields: [{ Name: 'ID' }, { Name: 'ProjectID' }],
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
            RunViews: vi.fn(async (params: RunViewParams[]): Promise<RunViewResult[]> => {
                runViewsCalls.push(params);
                return params.map((p) => {
                    if (p.EntityName === TASKS_ENGINE_ENTITIES.Tasks && p.ExtraFilter?.includes('ProjectID =')) {
                        return {
                            Success: true,
                            Results: [
                                {
                                    ID: TASK_1,
                                    Name: 'Direct Task',
                                    Status: 'Open',
                                    Priority: 'High',
                                    PercentComplete: 0,
                                    ParentID: null,
                                },
                            ],
                        } as RunViewResult;
                    }
                    if (p.EntityName === MJ_PROJECT_RECORD_LINKS_ENTITY_NAME) {
                        return {
                            Success: true,
                            Results: [
                                {
                                    ID: '90000000-0000-4000-8000-000000000010',
                                    RecordID: TASK_2,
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
                                    ID: TASK_2,
                                    Name: 'Polymorphic Linked Task',
                                    Status: 'InProgress',
                                    Priority: 'Medium',
                                    PercentComplete: 40,
                                    ParentID: null,
                                },
                            ],
                        } as RunViewResult;
                    }
                    return { Success: true, Results: [] } as RunViewResult;
                });
            }),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const configSpy = vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue(undefined);
        const canReadSpy = vi.spyOn(TasksEngineBase.Instance, 'CanReadEntity').mockReturnValue(true);

        try {
            const result = await LoadProjectTasksAndWorkstreams(PROJ_A, mockProvider);
            expect(result.Success).toBe(true);
            expect(result.CanReadTasks).toBe(true);
            expect(result.CanCreateTasks).toBe(true);
            expect(result.Items).toHaveLength(2);
            expect(result.Items[0].TaskID).toBe(TASK_2); // Pinned polymorphic link first
            expect(result.Items[0].LinkSource).toBe('record-link');
            expect(result.Items[1].TaskID).toBe(TASK_1);
            expect(result.Items[1].LinkSource).toBe('direct-fk');
            // First batch combined direct tasks + project record links in a single RunViews call
            expect(runViewsCalls[0]).toHaveLength(2);
        } finally {
            configSpy.mockRestore();
            canReadSpy.mockRestore();
        }
    });

    it('resolves Workspace Projects for a Task via direct ProjectID and MJ: Project Record Links', async () => {
        const mockUser = { ID: '99999999-9999-4999-8999-999999999999' };
        const entitiesByName: Record<string, { ID: string; Name: string }> = {
            [TASKS_ENGINE_ENTITIES.Tasks]: { ID: TASKS_ENT_ID, Name: TASKS_ENGINE_ENTITIES.Tasks },
            [MJ_PROJECTS_ENTITY_NAME]: { ID: 'f3333333-3333-4333-8333-333333333333', Name: MJ_PROJECTS_ENTITY_NAME },
            [MJ_PROJECT_RECORD_LINKS_ENTITY_NAME]: {
                ID: 'f1111111-1111-4111-8111-111111111111',
                Name: MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
            },
        };

        const mockProvider = {
            CurrentUser: mockUser,
            EntityByName: (name: string) => entitiesByName[name],
            EntityByID: (id: string) => Object.values(entitiesByName).find((e) => e.ID === id),
            RunView: vi.fn(),
            RunViews: vi.fn(async (params: RunViewParams[]): Promise<RunViewResult[]> =>
                params.map((p) => {
                    if (p.EntityName === MJ_PROJECT_RECORD_LINKS_ENTITY_NAME) {
                        return {
                            Success: true,
                            Results: [{ ID: 'l1', ProjectID: PROJ_B, Project: 'Secondary Initiative', IsPinned: false }],
                        } as RunViewResult;
                    }
                    if (p.EntityName === MJ_PROJECTS_ENTITY_NAME && p.ExtraFilter?.includes(PROJ_A)) {
                        return {
                            Success: true,
                            Results: [{ ID: PROJ_A, Name: 'Primary Workspace Project', Color: 'blue', Icon: 'fa-solid fa-rocket' }],
                        } as RunViewResult;
                    }
                    if (p.EntityName === MJ_PROJECTS_ENTITY_NAME && p.ExtraFilter?.includes('ID IN')) {
                        return {
                            Success: true,
                            Results: [{ ID: PROJ_B, Name: 'Secondary Initiative', Color: 'emerald', Icon: 'fa-solid fa-folder' }],
                        } as RunViewResult;
                    }
                    return { Success: true, Results: [] } as RunViewResult;
                }),
            ),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const canReadSpy = vi.spyOn(TasksEngineBase.Instance, 'CanReadEntity').mockReturnValue(true);
        try {
            const projects = await LoadWorkspaceProjectsForTask(
                { ID: TASK_1, ProjectID: PROJ_A, Project: 'Primary Workspace Project' },
                mockProvider,
            );
            expect(projects).toHaveLength(2);
            expect(projects[0].ProjectID).toBe(PROJ_A);
            expect(projects[0].ProjectIcon).toBe('fa-solid fa-rocket');
            expect(projects[0].Source).toBe('direct-fk');
            expect(projects[1].ProjectID).toBe(PROJ_B);
            expect(projects[1].Source).toBe('record-link');
        } finally {
            canReadSpy.mockRestore();
        }
    });

    it('fails closed in LoadWorkspaceProjectsForTask when caller lacks Read permission on MJ: Projects', async () => {
        const mockProvider = {
            CurrentUser: { ID: '99999999-9999-4999-8999-999999999999' },
            EntityByName: (name: string) => ({ ID: 'f3333333-3333-4333-8333-333333333333', Name: name }),
            EntityByID: () => undefined,
            RunView: vi.fn(),
            RunViews: vi.fn(),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const canReadSpy = vi.spyOn(TasksEngineBase.Instance, 'CanReadEntity').mockReturnValue(false);
        try {
            const projects = await LoadWorkspaceProjectsForTask(
                { ID: TASK_1, ProjectID: PROJ_A, Project: 'Confidential Workspace Project' },
                mockProvider,
            );
            expect(projects).toEqual([]);
            expect(mockProvider.RunViews).not.toHaveBeenCalled();
        } finally {
            canReadSpy.mockRestore();
        }
    });
});
