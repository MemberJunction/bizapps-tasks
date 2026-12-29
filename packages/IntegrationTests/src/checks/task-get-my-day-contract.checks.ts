/**
 * Cross-stack integration checks for the `BizAppsTasks.GetMyDay` shared contract,
 * multi-entity seed world (`get-my-day-world`), `TasksEngineBase` taxonomy,
 * `BriefingLimitsHelper` boundary clamping, and RLS isolation across personas.
 */
import '@mj-biz-apps/tasks-actions';
import { BaseRemotableOperation, type IMetadataProvider } from '@memberjunction/core';
import { ActionEngineServer } from '@memberjunction/actions';
import { ActionParam, RunActionParams } from '@memberjunction/actions-base';
import {
    Assert,
    AssertEqual,
    IntegrationCheckRegistry,
    type IntegrationCheckContext,
    type NamedCheck,
} from '@memberjunction/testing-integration/registry';
import {
    ResolveBriefingContributorBounds,
    TASKS_GET_MY_DAY_OP_KEY,
    TasksEngineBase,
    TasksGetMyDayOperation,
    TasksLimitsResolver,
    type TaskUrgencyCounts,
    type TasksGetMyDayInput,
    type TasksGetMyDayOutput,
} from '@mj-biz-apps/tasks-core';
import { TASK_ENTITY } from '../entity-names.js';
import { FindRows, PersonaUser, Quote, SameID, View } from '../wire.js';
import { ACME_ORG_NAME } from '../world/load-world.js';
import {
    CleanupGetMyDayWorld,
    LoadGetMyDayWorld,
    type GetMyDayWorldState,
} from '../world/get-my-day-world.js';

let seededState: GetMyDayWorldState | null = null;

async function ensureSeeded(ctx: IntegrationCheckContext): Promise<GetMyDayWorldState> {
    if (!seededState) {
        seededState = await LoadGetMyDayWorld(ctx);
    }
    return seededState;
}

const checks: NamedCheck[] = [
    {
        Id: 'task-get-my-day-contract.GMD1',
        Name: 'GMD1 — Multi-entity GetMyDay world seeds Organizations, People, Roles, Dependencies, and TasksEngineBase taxonomy',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext) => {
            const state = await ensureSeeded(ctx);
            Assert(Object.keys(state.BaseWorld.Organizations).length >= 2, 'at least 2 Organizations must exist');
            Assert(Object.keys(state.BaseWorld.People).length >= 3, 'at least 3 People must exist');
            Assert(Object.keys(state.BaseWorld.Roles).length >= 1, 'at least 1 Task Role must exist');
            Assert(!!state.TaskIDs.Approval, 'Approval task missing');
            Assert(!!state.TaskIDs.Overdue, 'Overdue task missing');
            Assert(!!state.TaskIDs.DueToday, 'DueToday task missing');
            Assert(!!state.TaskIDs.Upcoming, 'Upcoming task missing');
            Assert(!!state.TaskIDs.Blocked, 'Blocked task missing');
            Assert(!!state.TaskIDs.Delegated, 'Delegated task missing');
            Assert(!!state.TaskIDs.Private, 'Private task missing');

            await TasksEngineBase.Instance.Config(false, ctx.User, ctx.Provider as IMetadataProvider);
            Assert(TasksEngineBase.Instance.TaskTypes.length > 0, 'TasksEngineBase TaskTypes must be populated');
            Assert(TasksEngineBase.Instance.TaskRoles.length > 0, 'TasksEngineBase TaskRoles must be populated');
        },
    },
    {
        Id: 'task-get-my-day-contract.GMD2',
        Name: 'GMD2 — TasksGetMyDayOperation extends BaseRemotableOperation with read-only contract metadata',
        RequiresMutation: false,
        Fn: async (ctx: IntegrationCheckContext) => {
            const op = new TasksGetMyDayOperation();
            Assert(op instanceof BaseRemotableOperation, 'TasksGetMyDayOperation must extend BaseRemotableOperation');
            AssertEqual(op.OperationKey, TASKS_GET_MY_DAY_OP_KEY, 'OperationKey');
            AssertEqual(op.OperationKey, 'BizAppsTasks.GetMyDay', 'OperationKey literal');
            AssertEqual(op.ExecutionMode, 'Sync', 'ExecutionMode');
            AssertEqual(op.RequiresSystemUser, false, 'RequiresSystemUser');
            AssertEqual(op.GrantsServerWriteAuthority, false, 'GrantsServerWriteAuthority must be false');
            AssertEqual(op.ExposeAsAgentTool, true, 'ExposeAsAgentTool');
            AssertEqual(op.ExposeAsMCPTool, true, 'ExposeAsMCPTool');
            Assert(op.AuthorizedWriteEntities === undefined, 'AuthorizedWriteEntities must be undefined on read-only contract');

            // Verify MJ: Remote Operations entity registration when metadata has been pushed to DB
            const remoteOpRows = await FindRows<{
                ID: string;
                OperationKey: string;
                InputTypeName: string;
                OutputTypeName: string;
                Status: string;
            }>(
                ctx,
                'MJ: Remote Operations',
                `OperationKey = '${Quote(TASKS_GET_MY_DAY_OP_KEY)}'`,
                ['ID', 'OperationKey', 'InputTypeName', 'OutputTypeName', 'Status'],
            );
            if (remoteOpRows.length > 0) {
                AssertEqual(remoteOpRows[0].InputTypeName, 'TasksGetMyDayInput', 'Remote Op InputTypeName');
                AssertEqual(remoteOpRows[0].OutputTypeName, 'TasksGetMyDayOutput', 'Remote Op OutputTypeName');
                AssertEqual(remoteOpRows[0].Status, 'Active', 'Remote Op Status');
            }

            // Verify UrgencyCounts structural compatibility with TaskUrgencyCounts
            const sampleOutput: TasksGetMyDayOutput = {
                ApprovalsWaitingOnMe: [],
                DueToday: [],
                Overdue: [],
                Upcoming: [],
                WaitingOnOthers: [],
                UrgencyCounts: {
                    Overdue: 1,
                    DueToday: 1,
                    Upcoming: 1,
                    Blocked: 1,
                    WaitingOnOthers: 1,
                    PendingApprovals: 1,
                    SlaAtRisk: 1,
                },
                CallerPersonID: ctx.User.ID,
                ResolvedOrganization: null,
                AsOfIso: new Date().toISOString(),
            };
            const stripCounts: TaskUrgencyCounts = sampleOutput.UrgencyCounts;
            AssertEqual(stripCounts.PendingApprovals, 1, 'TaskUrgencyCounts compatibility');
        },
    },
    {
        Id: 'task-get-my-day-contract.GMD3',
        Name: 'GMD3 — Cross-stack briefing action & RLS visibility isolation across Sarah Connor and David Miller',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext) => {
            const state = await ensureSeeded(ctx);
            const sarahUser = PersonaUser(ctx, state.SarahPersonID);

            // Adversarial RLS check: Sarah Connor must NOT see David Miller's Private task
            const sarahViewRes = await View(ctx).RunView<{ ID: string; Name: string }>(
                {
                    EntityName: TASK_ENTITY,
                    ExtraFilter: `ID = '${Quote(state.TaskIDs.Private)}'`,
                    Fields: ['ID', 'Name'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                sarahUser,
            );
            Assert(sarahViewRes.Success, 'Sarah RunView on Private task filter must succeed cleanly');
            AssertEqual(
                (sarahViewRes.Results ?? []).length,
                0,
                'RLS must hide David Private task from Sarah Connor',
            );

            // Sarah Connor CAN see her Team & Organization tasks
            const sarahTeamRes = await View(ctx).RunView<{ ID: string }>(
                {
                    EntityName: TASK_ENTITY,
                    ExtraFilter: `ID IN ('${Quote(state.TaskIDs.Approval)}', '${Quote(state.TaskIDs.DueToday)}', '${Quote(state.TaskIDs.Upcoming)}')`,
                    Fields: ['ID'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                sarahUser,
            );
            Assert(sarahTeamRes.Success, 'Sarah RunView on Team/Org tasks must succeed');
            AssertEqual((sarahTeamRes.Results ?? []).length, 3, 'Sarah sees all 3 visible tasks');

            // Cross-stack Action execution check (GetMyTasksBriefingAction) when action engine is loaded
            await ActionEngineServer.Instance.Config(false, sarahUser);
            const action = ActionEngineServer.Instance.Actions.find(
                (a) => a.DriverClass === 'GetMyTasksBriefingAction',
            );
            if (action) {
                const params: ActionParam[] = [
                    { Name: 'OrganizationName', Value: ACME_ORG_NAME, Type: 'Input' },
                ];
                const runParams = new RunActionParams();
                runParams.Action = action;
                runParams.ContextUser = sarahUser;
                runParams.Params = params;
                const result = await ActionEngineServer.Instance.RunAction(runParams);
                Assert(result.Success, `GetMyTasksBriefingAction failed: ${result.Message ?? 'unknown'}`);
                const briefingParam = result.Params?.find((p) => p.Name === 'Briefing');
                Assert(typeof briefingParam?.Value === 'string', 'Briefing JSON output must be string');
                const parsed = JSON.parse(String(briefingParam?.Value)) as {
                    OrganizationID: string | null;
                    UpcomingTasks: Array<{ ID: string }>;
                };
                Assert(
                    SameID(parsed.OrganizationID, state.AcmeOrgID),
                    'Briefing OrganizationID must match Acme Enterprise Corp',
                );
                Assert(
                    parsed.UpcomingTasks.some((t) => SameID(t.ID, state.TaskIDs.Upcoming)),
                    'Acme-scoped briefing must include Sarah Upcoming Acme task',
                );
            }
        },
    },
    {
        Id: 'task-get-my-day-contract.GMD4',
        Name: 'GMD4 — Adversarial boundary checks for HorizonDays/MaxItems clamping and input contracts',
        RequiresMutation: false,
        Fn: async () => {
            const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
            const negativeHorizon = -Math.max(1, limits.Briefing.DefaultBriefingHorizonDays);
            const minInput: TasksGetMyDayInput = { HorizonDays: negativeHorizon, MaxItems: 0 };
            const clampedLow = ResolveBriefingContributorBounds(minInput);
            AssertEqual(clampedLow.HorizonDays, 1, 'Negative HorizonDays clamps to 1');
            AssertEqual(clampedLow.MaxItems, 1, 'Zero MaxItems clamps to 1');

            const extremeInput: TasksGetMyDayInput = {
                HorizonDays: limits.RunawayGuards.BriefingMaxHorizonDays + 500,
                MaxItems: limits.RunawayGuards.BriefingMaxItemsCeiling + 500,
            };
            const clampedHigh = ResolveBriefingContributorBounds(extremeInput);
            AssertEqual(
                clampedHigh.HorizonDays,
                limits.RunawayGuards.BriefingMaxHorizonDays,
                'Excessive HorizonDays clamps to BriefingMaxHorizonDays',
            );
            AssertEqual(
                clampedHigh.MaxItems,
                limits.RunawayGuards.BriefingMaxItemsCeiling,
                'Excessive MaxItems clamps to BriefingMaxItemsCeiling',
            );
        },
    },
];

for (const check of checks) IntegrationCheckRegistry.Instance.Register(check);
IntegrationCheckRegistry.Instance.RegisterLifecycle('task-get-my-day-contract', {
    Setup: async (ctx) => {
        seededState = await LoadGetMyDayWorld(ctx);
    },
    Teardown: async (ctx) => {
        if (seededState) {
            await CleanupGetMyDayWorld(ctx, seededState);
            seededState = null;
        }
    },
});
