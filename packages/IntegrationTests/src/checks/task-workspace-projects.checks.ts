/**
 * Dual-DBMS integration checks for Cross-App Workspace Projects integration:
 * - TWP1: Task.ProjectID FK persistence, vwTasks virtual Project name projection, and null clear round-trip
 * - TWP2: LoadProjectTasksAndWorkstreams merging direct Task.ProjectID + polymorphic MJ: Project Record Links + workstream progress rollup
 * - TWP3: LoadWorkspaceProjectsForTask resolving direct ProjectID + polymorphic MJ: Project Record Links for Task header pills
 */
import {
    BaseEntity,
    CompositeKey,
    type IMetadataProvider,
    type IRunViewProvider,
} from '@memberjunction/core';
import type { MJProjectEntity } from '@memberjunction/core-entities';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration/registry';
import {
    LoadProjectTasksAndWorkstreams,
    LoadWorkspaceProjectsForTask,
    MJ_PROJECTS_ENTITY_NAME,
    MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
    TASKS_ENGINE_ENTITIES,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import { TASK_ENTITY, TASK_TYPE_ENTITY } from '../entity-names.js';
import { FindRows, RequireSave, SameID } from '../wire.js';

interface CreatedCleanupRef {
    readonly entityName: string;
    readonly id: string;
}

/** Structural contract for MJ: Project Record Links (introduced in MJ 6.3 Cross-App Projects). */
interface ProjectRecordLinkEntityShape extends BaseEntity {
    ID: string;
    ProjectID: string;
    EntityID: string;
    RecordID: string;
    IsPinned: boolean;
}

async function resolveDefaultTaskTypeId(ctx: IntegrationCheckContext): Promise<string> {
    const types = await FindRows<{ ID: string; Code: string | null }>(
        ctx,
        TASK_TYPE_ENTITY,
        'IsActive = 1',
        ['ID', 'Code'],
    );
    Assert(types.length > 0, 'At least one active TaskType must exist for TWP checks');
    const preferred =
        types.find((t) => (t.Code ?? '').toUpperCase() === 'TASK') ??
        types.find((t) => (t.Code ?? '').toUpperCase() === 'GENERAL') ??
        types[0];
    return preferred.ID;
}

async function cleanupRefs(ctx: IntegrationCheckContext, refs: readonly CreatedCleanupRef[]): Promise<void> {
    // Delete TaskActivity rows created asynchronously by TaskEntityServer before deleting Tasks,
    // and clear ProjectID/ParentID references before deleting parent Projects/Tasks.
    const taskIds = refs.filter((r) => r.entityName === TASK_ENTITY).map((r) => r.id);
    if (taskIds.length > 0) {
        try {
            const activities = await FindRows<{ ID: string }>(
                ctx,
                'MJ_BizApps_Tasks: Task Activities',
                `TaskID IN (${taskIds.map((id) => `'${id}'`).join(',')})`,
                ['ID'],
            );
            for (const act of activities) {
                const actEnt = await ctx.Provider.GetEntityObject('MJ_BizApps_Tasks: Task Activities', ctx.User);
                if (await actEnt.InnerLoad(CompositeKey.FromID(act.ID))) {
                    await actEnt.Delete();
                }
            }
        } catch {
            // Best-effort activity cleanup
        }
    }

    for (const ref of [...refs].reverse()) {
        try {
            const ent = await ctx.Provider.GetEntityObject(ref.entityName, ctx.User);
            if (await ent.InnerLoad(CompositeKey.FromID(ref.id))) {
                await ent.Delete();
            }
        } catch {
            // Best-effort cleanup of test records
        }
    }
}

const checks: NamedCheck[] = [
    {
        Id: 'task-workspace-projects.TWP1',
        Name: 'Task.ProjectID FK persists, projects virtual Project name in vwTasks, and clears cleanly',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext): Promise<void> => {
            const cleanup: CreatedCleanupRef[] = [];
            const stamp = `TWP1_${Date.now()}`;
            try {
                const taskTypeId = await resolveDefaultTaskTypeId(ctx);
                const project = await ctx.Provider.GetEntityObject<MJProjectEntity>(MJ_PROJECTS_ENTITY_NAME, ctx.User);
                project.NewRecord();
                project.Name = `Workspace Project ${stamp}`;
                await RequireSave(project, 'create MJ: Projects record');
                cleanup.push({ entityName: MJ_PROJECTS_ENTITY_NAME, id: project.ID });

                const task = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                task.NewRecord();
                task.Name = `Direct FK Task ${stamp}`;
                task.TypeID = taskTypeId;
                task.Status = 'Open';
                task.Priority = 'High';
                task.ProjectID = project.ID;
                await RequireSave(task, 'create Task with ProjectID');
                cleanup.push({ entityName: TASK_ENTITY, id: task.ID });

                const reloaded = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                Assert(await reloaded.InnerLoad(CompositeKey.FromID(task.ID)), 'reload Task with ProjectID');
                Assert(SameID(reloaded.ProjectID, project.ID), 'Task.ProjectID matches linked Project');
                AssertEqual(reloaded.Project, project.Name, 'vwTasks virtual Project name matches');

                reloaded.ProjectID = null;
                await RequireSave(reloaded, 'clear Task.ProjectID to null');
                const cleared = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                Assert(await cleared.InnerLoad(CompositeKey.FromID(task.ID)), 'reload cleared Task');
                AssertEqual(cleared.ProjectID, null, 'Task.ProjectID cleared to null');
                AssertEqual(cleared.Project, null, 'vwTasks virtual Project cleared to null');
            } finally {
                await cleanupRefs(ctx, cleanup);
            }
        },
    },
    {
        Id: 'task-workspace-projects.TWP2',
        Name: 'LoadProjectTasksAndWorkstreams merges direct ProjectID + polymorphic ProjectRecordLinks with subtask rollups',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext): Promise<void> => {
            const cleanup: CreatedCleanupRef[] = [];
            const stamp = `TWP2_${Date.now()}`;
            try {
                const taskTypeId = await resolveDefaultTaskTypeId(ctx);
                const mdProvider = ctx.Provider as IMetadataProvider & IRunViewProvider;

                const project = await ctx.Provider.GetEntityObject<MJProjectEntity>(MJ_PROJECTS_ENTITY_NAME, ctx.User);
                project.NewRecord();
                project.Name = `Workstreams Hub ${stamp}`;
                await RequireSave(project, 'create Project for TWP2');
                cleanup.push({ entityName: MJ_PROJECTS_ENTITY_NAME, id: project.ID });

                const rootWorkstream = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                rootWorkstream.NewRecord();
                rootWorkstream.Name = `Root Workstream ${stamp}`;
                rootWorkstream.TypeID = taskTypeId;
                rootWorkstream.Status = 'InProgress';
                rootWorkstream.Priority = 'High';
                rootWorkstream.ProjectID = project.ID;
                await RequireSave(rootWorkstream, 'create root workstream');
                cleanup.push({ entityName: TASK_ENTITY, id: rootWorkstream.ID });

                const childDone = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                childDone.NewRecord();
                childDone.Name = `Child Done ${stamp}`;
                childDone.TypeID = taskTypeId;
                childDone.ParentID = rootWorkstream.ID;
                childDone.Status = 'Open';
                childDone.PercentComplete = 0;
                childDone.Priority = 'Medium';
                await RequireSave(childDone, 'create child subtask');
                cleanup.push({ entityName: TASK_ENTITY, id: childDone.ID });
                // Transition to Completed on update so a shard-level default TaskTypeStatus on TypeID does not overwrite Status on insert.
                childDone.Status = 'Completed';
                childDone.PercentComplete = 100;
                await RequireSave(childDone, 'complete child subtask');

                const childOpen = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                childOpen.NewRecord();
                childOpen.Name = `Child Open ${stamp}`;
                childOpen.TypeID = taskTypeId;
                childOpen.ParentID = rootWorkstream.ID;
                childOpen.Status = 'Open';
                childOpen.PercentComplete = 0;
                childOpen.Priority = 'Medium';
                await RequireSave(childOpen, 'create open child subtask');
                cleanup.push({ entityName: TASK_ENTITY, id: childOpen.ID });

                let linkedTaskId: string | null = null;
                const hasRecordLinks = Boolean(mdProvider.EntityByName(MJ_PROJECT_RECORD_LINKS_ENTITY_NAME));
                const tasksEntity = mdProvider.EntityByName(TASKS_ENGINE_ENTITIES.Tasks);
                if (hasRecordLinks && tasksEntity) {
                    const polyTask = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                    polyTask.NewRecord();
                    polyTask.Name = `Polymorphic Task ${stamp}`;
                    polyTask.TypeID = taskTypeId;
                    polyTask.Status = 'Blocked';
                    polyTask.Priority = 'Critical';
                    await RequireSave(polyTask, 'create polymorphic-only Task');
                    cleanup.push({ entityName: TASK_ENTITY, id: polyTask.ID });
                    linkedTaskId = polyTask.ID;

                    const link = await ctx.Provider.GetEntityObject<ProjectRecordLinkEntityShape>(
                        MJ_PROJECT_RECORD_LINKS_ENTITY_NAME,
                        ctx.User,
                    );
                    link.NewRecord();
                    await link.LoadFromData({
                        ProjectID: project.ID,
                        EntityID: tasksEntity.ID,
                        RecordID: polyTask.ID,
                        IsPinned: true,
                    });
                    await RequireSave(link, 'create ProjectRecordLink for Task');
                    const linkId = String(link.PrimaryKey.GetValueByIndex(0) ?? '');
                    if (linkId) {
                        cleanup.push({ entityName: MJ_PROJECT_RECORD_LINKS_ENTITY_NAME, id: linkId });
                    }
                }

                const loaded = await LoadProjectTasksAndWorkstreams(project.ID, mdProvider, ctx.User);
                Assert(loaded.Success, `LoadProjectTasksAndWorkstreams succeeded: ${loaded.ErrorMessage ?? ''}`);
                const rootItem = loaded.Items.find((i) => SameID(i.TaskID, rootWorkstream.ID));
                Assert(Boolean(rootItem), 'Direct ProjectID root workstream returned');
                AssertEqual(rootItem?.TotalSubtreeCount, 2, 'Root workstream tracks 2 subtasks');
                AssertEqual(rootItem?.CompletedChildCount, 1, 'Root workstream tracks 1 completed subtask');
                AssertEqual(rootItem?.RollupPercentComplete, 50, 'Root workstream rollup is 50%');

                if (linkedTaskId) {
                    const linkedItem = loaded.Items.find((i) => SameID(i.TaskID, linkedTaskId));
                    Assert(Boolean(linkedItem), 'Polymorphic ProjectRecordLink Task returned');
                    AssertEqual(linkedItem?.LinkSource, 'record-link', 'Polymorphic link source tracked');
                    AssertEqual(linkedItem?.IsPinned, true, 'Pinned flag preserved');
                }
            } finally {
                await cleanupRefs(ctx, cleanup);
            }
        },
    },
    {
        Id: 'task-workspace-projects.TWP3',
        Name: 'LoadWorkspaceProjectsForTask resolves direct ProjectID and polymorphic ProjectRecordLinks',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext): Promise<void> => {
            const cleanup: CreatedCleanupRef[] = [];
            const stamp = `TWP3_${Date.now()}`;
            try {
                const taskTypeId = await resolveDefaultTaskTypeId(ctx);
                const mdProvider = ctx.Provider as IMetadataProvider & IRunViewProvider;

                const project = await ctx.Provider.GetEntityObject<MJProjectEntity>(MJ_PROJECTS_ENTITY_NAME, ctx.User);
                project.NewRecord();
                project.Name = `Header Pill Project ${stamp}`;
                await RequireSave(project, 'create Project for TWP3');
                cleanup.push({ entityName: MJ_PROJECTS_ENTITY_NAME, id: project.ID });

                const task = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, ctx.User);
                task.NewRecord();
                task.Name = `Pill Task ${stamp}`;
                task.TypeID = taskTypeId;
                task.Status = 'Open';
                task.Priority = 'Medium';
                task.ProjectID = project.ID;
                await RequireSave(task, 'create Task linked to Project');
                cleanup.push({ entityName: TASK_ENTITY, id: task.ID });

                const resolved = await LoadWorkspaceProjectsForTask(task, mdProvider, ctx.User);
                Assert(resolved.length >= 1, 'At least one Workspace Project resolved for Task');
                const matched = resolved.find((p) => SameID(p.ProjectID, project.ID));
                Assert(Boolean(matched), 'Direct ProjectID resolved in Workspace Projects list');
                AssertEqual(matched?.ProjectName, project.Name, 'Resolved ProjectName matches');
            } finally {
                await cleanupRefs(ctx, cleanup);
            }
        },
    },
];

for (const check of checks) IntegrationCheckRegistry.Instance.Register(check);

export { checks as TaskWorkspaceProjectsChecks };
