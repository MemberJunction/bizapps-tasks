/**
 * Rich multi-entity domain seed fixtures for the `BizAppsTasks.GetMyDay` contract
 * integration suite (`task-get-my-day-contract`).
 *
 * Idempotently layers multi-organization, multi-person, multi-role, and multi-bucket
 * task fixtures (Approvals, Overdue, DueToday, Upcoming, Blocked, Delegated/WaitingOnOthers,
 * Private RLS-isolated tasks, TaskAssignments, and TaskDependencies) on top of the
 * canonical Task World baseline (`GetOrLoadWorld`).
 */
import type { IMetadataProvider } from '@memberjunction/core';
import type { IntegrationCheckContext } from '@memberjunction/testing-integration/registry';
import { Assert } from '@memberjunction/testing-integration/registry';
import {
    TaskEntity,
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskDependencyEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    PERSON_ENTITY,
    TASK_ASSIGNMENT_ENTITY,
    TASK_DEPENDENCY_ENTITY,
    TASK_ENTITY,
} from '../entity-names.js';
import { FindId, FindRows, Quote, RequireSave, VouchForSeed } from '../wire.js';
import { ACME_ORG_NAME, APEX_ORG_NAME, GetOrLoadWorld } from './load-world.js';
import type { WorldState } from './world.js';

export const GMD_APPROVAL_TASK_NAME = 'GMD Approval — Sign Off Q4 SOC2 Audit Report';
export const GMD_OVERDUE_TASK_NAME = 'GMD Overdue — Remediate Staging TLS Certificate';
export const GMD_DUE_TODAY_TASK_NAME = 'GMD DueToday — Publish Sprint 14 Release Notes';
export const GMD_UPCOMING_TASK_NAME = 'GMD Upcoming — Prepare Q1 Capacity Forecast';
export const GMD_BLOCKED_TASK_NAME = 'GMD Blocked — Migrate Legacy Webhook Gateway';
export const GMD_DELEGATED_TASK_NAME = 'GMD Delegated — Finalize Vendor Penetration Test';
export const GMD_PRIVATE_TASK_NAME = 'GMD Private — David Executive Compensation Review';

export interface GetMyDayWorldState {
    BaseWorld: WorldState;
    SarahPersonID: string;
    AlexPersonID: string;
    DavidPersonID: string;
    ApexOrgID: string;
    AcmeOrgID: string;
    PrimaryRoleID: string;
    TaskIDs: {
        Approval: string;
        Overdue: string;
        DueToday: string;
        Upcoming: string;
        Blocked: string;
        Delegated: string;
        Private: string;
    };
    CreatedTaskIDs: string[];
}

function utcOffsetDate(daysOffset: number, hourUtc = 17): Date {
    const now = new Date();
    return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + daysOffset, hourUtc, 0, 0, 0));
}

async function ensureTask(
    ctx: IntegrationCheckContext,
    createdTaskIDs: string[],
    spec: {
        Name: string;
        Description: string;
        TypeID: string;
        CategoryID: string | null;
        OrganizationID: string | null;
        Status: TaskEntity['Status'];
        Priority: TaskEntity['Priority'];
        Visibility: TaskEntity['Visibility'];
        DueAt: Date | null;
        CreatedByPersonID: string;
        BlockedReason?: string | null;
        PredictedSLARiskBand?: TaskEntity['PredictedSLARiskBand'];
    },
): Promise<string> {
    const existingId = await FindId(ctx, TASK_ENTITY, `Name = '${Quote(spec.Name)}'`);
    if (existingId) {
        return existingId;
    }

    const task = await ctx.Provider.GetEntityObject<TaskEntity>(TASK_ENTITY, ctx.User);
    task.NewRecord();
    task.Name = spec.Name;
    task.Description = spec.Description;
    task.TypeID = spec.TypeID;
    if (spec.CategoryID) task.CategoryID = spec.CategoryID;
    if (spec.OrganizationID) task.OrganizationID = spec.OrganizationID;
    task.Status = spec.Status;
    task.Priority = spec.Priority;
    task.Visibility = spec.Visibility;
    if (spec.DueAt) task.DueAt = spec.DueAt;
    task.CreatedByPersonID = spec.CreatedByPersonID;
    if (spec.BlockedReason) task.BlockedReason = spec.BlockedReason;
    if (spec.PredictedSLARiskBand) task.PredictedSLARiskBand = spec.PredictedSLARiskBand;
    VouchForSeed(task, 'AuthorizeCreatorOnBehalf');
    await RequireSave(task, `seed GetMyDay task ${spec.Name}`);
    createdTaskIDs.push(task.ID);
    return task.ID;
}

async function ensurePersonAssignment(
    ctx: IntegrationCheckContext,
    taskID: string,
    personID: string,
    roleID: string,
    isApproval: boolean,
): Promise<void> {
    const provider = ctx.Provider as IMetadataProvider;
    const peopleEntity = provider.EntityByName(PERSON_ENTITY);
    Assert(!!peopleEntity?.ID, `Entity metadata for '${PERSON_ENTITY}' must exist`);
    const existing = await FindRows<{ ID: string }>(
        ctx,
        TASK_ASSIGNMENT_ENTITY,
        `TaskID = '${Quote(taskID)}' AND AssigneeEntityID = '${Quote(peopleEntity.ID)}' AND AssigneeRecordID = '${Quote(personID)}'`,
        ['ID'],
    );
    if (existing.length > 0) {
        return;
    }

    const assignment = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
        TASK_ASSIGNMENT_ENTITY,
        ctx.User,
    );
    assignment.NewRecord();
    assignment.TaskID = taskID;
    assignment.AssigneeEntityID = peopleEntity.ID;
    assignment.AssigneeRecordID = personID;
    assignment.RoleID = roleID;
    assignment.Status = 'Pending';
    if (isApproval) {
        VouchForSeed(assignment, 'AuthorizeApprovalAssignment');
    }
    await RequireSave(assignment, `assign ${personID} to ${taskID}`);
}

async function ensureDependency(
    ctx: IntegrationCheckContext,
    taskID: string,
    dependsOnTaskID: string,
): Promise<void> {
    const existing = await FindRows<{ ID: string }>(
        ctx,
        TASK_DEPENDENCY_ENTITY,
        `TaskID = '${Quote(taskID)}' AND DependsOnTaskID = '${Quote(dependsOnTaskID)}'`,
        ['ID'],
    );
    if (existing.length > 0) {
        return;
    }

    const dep = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskDependencyEntity>(
        TASK_DEPENDENCY_ENTITY,
        ctx.User,
    );
    dep.NewRecord();
    dep.TaskID = taskID;
    dep.DependsOnTaskID = dependsOnTaskID;
    dep.DependencyType = 'FinishToStart';
    await RequireSave(dep, `dependency ${taskID} -> ${dependsOnTaskID}`);
}

/**
 * Seeds or resolves the multi-entity GetMyDay world state across Organizations, People, Roles,
 * multi-bucket Tasks, TaskAssignments, and TaskDependencies.
 */
export async function LoadGetMyDayWorld(ctx: IntegrationCheckContext): Promise<GetMyDayWorldState> {
    const baseWorld = await GetOrLoadWorld(ctx);

    const sarah = baseWorld.People['sarah.connor@task-world.test'];
    const alex = baseWorld.People['alex.chen@task-world.test'];
    const david = baseWorld.People['david.miller@task-world.test'];
    Assert(!!sarah?.ID, 'Sarah Connor must exist in Task World');
    Assert(!!alex?.ID, 'Alex Chen must exist in Task World');
    Assert(!!david?.ID, 'David Miller must exist in Task World');

    const apexOrg = baseWorld.Organizations[APEX_ORG_NAME];
    const acmeOrg = baseWorld.Organizations[ACME_ORG_NAME];
    Assert(!!apexOrg?.ID, `${APEX_ORG_NAME} must exist in Task World`);
    Assert(!!acmeOrg?.ID, `${ACME_ORG_NAME} must exist in Task World`);

    const approvalType = baseWorld.TaskTypes['APPROVAL_REQUEST'] ?? baseWorld.TaskTypes['Approval Request'];
    const actionItemType = baseWorld.TaskTypes['ACTION_ITEM'] ?? baseWorld.TaskTypes['Action Item'];
    const deliverableType = baseWorld.TaskTypes['DELIVERABLE'] ?? baseWorld.TaskTypes['Deliverable'];
    const generalType = baseWorld.TaskTypes['GENERAL'] ?? baseWorld.TaskTypes['General'];
    Assert(!!approvalType?.ID, 'Approval Request Task Type missing');
    Assert(!!actionItemType?.ID, 'Action Item Task Type missing');
    Assert(!!deliverableType?.ID, 'Deliverable Task Type missing');
    Assert(!!generalType?.ID, 'General Task Type missing');

    const primaryRole =
        baseWorld.Roles['Primary'] ??
        baseWorld.Roles['Assignee'] ??
        Object.values(baseWorld.Roles)[0];
    Assert(!!primaryRole?.ID, 'At least one Task Role must exist');

    const engCategory = baseWorld.Categories['Engineering & Development']?.ID ?? null;
    const acmeCategory = baseWorld.Categories['Client Delivery — Acme Enterprise']?.ID ?? engCategory;
    const createdTaskIDs: string[] = [];

    const approvalId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_APPROVAL_TASK_NAME,
        Description: 'Executive approval request waiting on Sarah Connor.',
        TypeID: approvalType.ID,
        CategoryID: engCategory,
        OrganizationID: apexOrg.ID,
        Status: 'Open',
        Priority: 'High',
        Visibility: 'Team',
        DueAt: utcOffsetDate(1),
        CreatedByPersonID: alex.ID,
    });
    await ensurePersonAssignment(ctx, approvalId, sarah.ID, primaryRole.ID, true);

    const overdueId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_OVERDUE_TASK_NAME,
        Description: 'Overdue security certificate rotation assigned to Sarah Connor.',
        TypeID: actionItemType.ID,
        CategoryID: engCategory,
        OrganizationID: apexOrg.ID,
        Status: 'InProgress',
        Priority: 'Critical',
        Visibility: 'Team',
        DueAt: utcOffsetDate(-2),
        CreatedByPersonID: sarah.ID,
        PredictedSLARiskBand: 'High',
    });
    await ensurePersonAssignment(ctx, overdueId, sarah.ID, primaryRole.ID, false);

    const dueTodayId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_DUE_TODAY_TASK_NAME,
        Description: 'Deliverable due today for Sprint 14.',
        TypeID: deliverableType.ID,
        CategoryID: engCategory,
        OrganizationID: apexOrg.ID,
        Status: 'InProgress',
        Priority: 'High',
        Visibility: 'Team',
        DueAt: utcOffsetDate(0, 22),
        CreatedByPersonID: sarah.ID,
    });
    await ensurePersonAssignment(ctx, dueTodayId, sarah.ID, primaryRole.ID, false);

    const upcomingId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_UPCOMING_TASK_NAME,
        Description: 'Upcoming Acme Enterprise capacity review within HorizonDays=7.',
        TypeID: generalType.ID,
        CategoryID: acmeCategory,
        OrganizationID: acmeOrg.ID,
        Status: 'Open',
        Priority: 'Medium',
        Visibility: 'Organization',
        DueAt: utcOffsetDate(4),
        CreatedByPersonID: sarah.ID,
    });
    await ensurePersonAssignment(ctx, upcomingId, sarah.ID, primaryRole.ID, false);

    const blockedId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_BLOCKED_TASK_NAME,
        Description: 'Blocked webhook cutover awaiting upstream approval.',
        TypeID: actionItemType.ID,
        CategoryID: engCategory,
        OrganizationID: apexOrg.ID,
        Status: 'Blocked',
        Priority: 'High',
        Visibility: 'Team',
        DueAt: utcOffsetDate(3),
        CreatedByPersonID: sarah.ID,
        BlockedReason: 'Waiting on upstream SOC2 approval sign-off.',
    });
    await ensurePersonAssignment(ctx, blockedId, sarah.ID, primaryRole.ID, false);
    await ensureDependency(ctx, blockedId, approvalId);

    const delegatedId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_DELEGATED_TASK_NAME,
        Description: 'Delegated by Sarah Connor to Alex Chen (WaitingOnOthers).',
        TypeID: deliverableType.ID,
        CategoryID: acmeCategory,
        OrganizationID: acmeOrg.ID,
        Status: 'InProgress',
        Priority: 'Medium',
        Visibility: 'Team',
        DueAt: utcOffsetDate(5),
        CreatedByPersonID: sarah.ID,
    });
    await ensurePersonAssignment(ctx, delegatedId, alex.ID, primaryRole.ID, false);

    const privateId = await ensureTask(ctx, createdTaskIDs, {
        Name: GMD_PRIVATE_TASK_NAME,
        Description: 'Private executive review owned by David Miller for RLS isolation checks.',
        TypeID: generalType.ID,
        CategoryID: engCategory,
        OrganizationID: apexOrg.ID,
        Status: 'Open',
        Priority: 'Medium',
        Visibility: 'Private',
        DueAt: utcOffsetDate(1),
        CreatedByPersonID: david.ID,
    });
    await ensurePersonAssignment(ctx, privateId, david.ID, primaryRole.ID, false);

    return {
        BaseWorld: baseWorld,
        SarahPersonID: sarah.ID,
        AlexPersonID: alex.ID,
        DavidPersonID: david.ID,
        ApexOrgID: apexOrg.ID,
        AcmeOrgID: acmeOrg.ID,
        PrimaryRoleID: primaryRole.ID,
        TaskIDs: {
            Approval: approvalId,
            Overdue: overdueId,
            DueToday: dueTodayId,
            Upcoming: upcomingId,
            Blocked: blockedId,
            Delegated: delegatedId,
            Private: privateId,
        },
        CreatedTaskIDs: createdTaskIDs,
    };
}

/** Removes any newly created ephemeral GetMyDay tasks and their child assignments/dependencies. */
export async function CleanupGetMyDayWorld(
    ctx: IntegrationCheckContext,
    state: GetMyDayWorldState,
): Promise<void> {
    for (const taskID of state.CreatedTaskIDs) {
        const depRows = await FindRows<{ ID: string }>(
            ctx,
            TASK_DEPENDENCY_ENTITY,
            `TaskID = '${Quote(taskID)}' OR DependsOnTaskID = '${Quote(taskID)}'`,
            ['ID'],
        );
        for (const row of depRows) {
            const dep = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskDependencyEntity>(
                TASK_DEPENDENCY_ENTITY,
                ctx.User,
            );
            if (await dep.Load(row.ID)) await dep.Delete();
        }

        const assignRows = await FindRows<{ ID: string }>(
            ctx,
            TASK_ASSIGNMENT_ENTITY,
            `TaskID = '${Quote(taskID)}'`,
            ['ID'],
        );
        for (const row of assignRows) {
            const assign = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                TASK_ASSIGNMENT_ENTITY,
                ctx.User,
            );
            if (await assign.Load(row.ID)) await assign.Delete();
        }

        const task = await ctx.Provider.GetEntityObject<TaskEntity>(TASK_ENTITY, ctx.User);
        if (await task.Load(taskID)) await task.Delete();
    }
}
