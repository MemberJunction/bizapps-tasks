import { Assert, IntegrationCheckRegistry, type NamedCheck } from '@memberjunction/testing-integration/registry';
import { mjBizAppsTasksTaskAssignmentEntity, mjBizAppsTasksTaskDecisionEntity } from '@mj-biz-apps/tasks-entities';
import { PERSON_ENTITY, TASK_ASSIGNMENT_ENTITY, TASK_DECISION_ENTITY } from '../entity-names.js';
import { FindRows, PersonaUser, RequireSave } from '../wire.js';
import { GetOrLoadWorld } from '../world/load-world.js';

async function assignApprover(
    ctx: Parameters<NamedCheck['Fn']>[0],
    taskID: string,
    personID: string,
    label: string,
): Promise<mjBizAppsTasksTaskAssignmentEntity> {
    const peopleEntity = ctx.Provider.Entities.find((e) => e.Name === PERSON_ENTITY);
    Assert(!!peopleEntity, `${label}: ${PERSON_ENTITY} entity metadata must exist`);
    const assignment = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
        TASK_ASSIGNMENT_ENTITY,
        ctx.User,
    );
    assignment.NewRecord();
    assignment.TaskID = taskID;
    assignment.AssigneeEntityID = peopleEntity!.ID;
    assignment.AssigneeRecordID = personID;
    assignment.Status = 'Assigned';
    await RequireSave(assignment, `${label} approver assignment`);
    return assignment;
}

const checks: NamedCheck[] = [
    {
        Id: 'task-decisions.TDN1',
        Name: 'TDN1 — record a decision on the Security Review task',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const world = await GetOrLoadWorld(ctx);
            const taskID = world.SeedTaskIDs['Security Review'];
            const outcome = world.DecisionOutcomes['Approved'] ?? Object.values(world.DecisionOutcomes)[0];
            const sarah = world.People['sarah.connor@task-world.test'];
            Assert(!!taskID && !!outcome, 'seed review + outcome');

            const assignment = await assignApprover(ctx, taskID, sarah.ID, 'TDN1');
            let decision: mjBizAppsTasksTaskDecisionEntity | null = null;
            try {
                const sarahUser = PersonaUser(ctx, sarah.ID, { canManage: false });
                decision = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskDecisionEntity>(TASK_DECISION_ENTITY, sarahUser);
                decision.NewRecord();
                decision.TaskID = taskID;
                decision.OutcomeID = outcome.ID;
                decision.DecidedByPersonID = sarah.ID;
                decision.DecisionNotes = 'Wire integration — approved for coverage';
                await RequireSave(decision, 'TDN1 decision');
                const rows = await FindRows<{ ID: string }>(ctx, TASK_DECISION_ENTITY, `TaskID = '${taskID}'`, ['ID']);
                Assert(rows.length >= 1, 'decision visible');
            } finally {
                if (decision?.IsSaved) {
                    const del = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskDecisionEntity>(TASK_DECISION_ENTITY, ctx.User);
                    if (await del.Load(decision.ID)) Assert(await del.Delete(), 'cleanup decision');
                }
                if (assignment.IsSaved) await assignment.Delete();
            }
        },
    },
    {
        Id: 'task-decisions.TDN2',
        Name: 'TDN2 — record a decision on Municipal Zoning Variance by Chief Architect',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const world = await GetOrLoadWorld(ctx);
            const taskID = world.SeedTaskIDs['Municipal Zoning Variance & Building Permits'];
            const outcome = world.DecisionOutcomes['Approved'] ?? Object.values(world.DecisionOutcomes)[0];
            const robert = world.People['robert.hayes@task-world.test'] ?? Object.values(world.People)[0];
            Assert(!!taskID && !!outcome && !!robert, 'seed permit task + outcome + architect');

            const assignment = await assignApprover(ctx, taskID, robert.ID, 'TDN2');
            let decision: mjBizAppsTasksTaskDecisionEntity | null = null;
            try {
                const robertUser = PersonaUser(ctx, robert.ID, { canManage: false });
                decision = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskDecisionEntity>(TASK_DECISION_ENTITY, robertUser);
                decision.NewRecord();
                decision.TaskID = taskID;
                decision.OutcomeID = outcome.ID;
                decision.DecidedByPersonID = robert.ID;
                decision.DecisionNotes = 'City council zoning variance approved without conditions';
                await RequireSave(decision, 'TDN2 zoning decision');

                const rows = await FindRows<{ ID: string }>(ctx, TASK_DECISION_ENTITY, `TaskID = '${taskID}'`, ['ID']);
                Assert(rows.length >= 1, 'zoning decision queryable');
            } finally {
                if (decision?.IsSaved) {
                    const del = await ctx.Provider.GetEntityObject<mjBizAppsTasksTaskDecisionEntity>(TASK_DECISION_ENTITY, ctx.User);
                    if (await del.Load(decision.ID)) Assert(await del.Delete(), 'cleanup decision');
                }
                if (assignment.IsSaved) await assignment.Delete();
            }
        },
    },
];

for (const check of checks) IntegrationCheckRegistry.Instance.Register(check);
IntegrationCheckRegistry.Instance.RegisterLifecycle('task-decisions', { Setup: async () => {}, Teardown: async () => {} });
