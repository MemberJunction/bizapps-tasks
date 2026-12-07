/**
 * Regression tests for TaskEntityServer.BuildSavePlan ordering on terminal approval decisions.
 *
 * When `TaskOrchestrationService.RecordDecision` saves an approval `Task` (`Status = 'Completed'`
 * or `'Cancelled'`) together with an unsaved `TaskDecision` in one atomic `task.Save()` graph,
 * `BuildSavePlan` must place `TaskDecision` save nodes BEFORE the root `Task` node so
 * `TaskDecisionEntityServer.ValidateAsync()` observes the task's pre-transition open DB status
 * instead of falsely failing with `CLOSED_TASK_DECISION_REFUSAL`.
 */
import { describe, expect, it, vi } from 'vitest';
import { EntityInfo, EntitySavePlan, type BaseEntity } from '@memberjunction/core';

vi.mock('@memberjunction/actions', () => ({
    ActionEngineServer: { Instance: { Config: vi.fn().mockResolvedValue(undefined), Actions: [], RunAction: vi.fn() } },
}));

vi.mock('@mj-biz-apps/tasks-core', async () => ({
    ...(await vi.importActual<typeof import('@mj-biz-apps/tasks-core')>('@mj-biz-apps/tasks-core')),
    TaskService: class { public async rollupParentProgress() { return true; } },
}));

const { TaskEntityServer } = await import('../TaskEntityServer.js');

const TASK_ENTITY_INFO = new EntityInfo({
    ID: '11111111-1111-4111-8111-111111111111',
    Name: 'MJ_BizApps_Tasks: Tasks',
    Status: 'Active',
    Fields: [],
});

/** Exposes protected BuildSavePlan for direct white-box verification without type casts to `any`. */
class TestableTaskEntityServer extends TaskEntityServer {
    constructor() {
        super(TASK_ENTITY_INFO);
    }
    public BuildPlanForTest(): EntitySavePlan {
        return this.BuildSavePlan(true);
    }
}

interface FakePlanNodeEntity {
    EntityInfo: { Name: string };
    OutcomeID?: string | null;
    IsSaved?: boolean;
}

function makeNodeEntity(entityName: string, outcomeID?: string | null): BaseEntity {
    const stub: FakePlanNodeEntity = {
        EntityInfo: { Name: entityName },
        OutcomeID: outcomeID ?? null,
        IsSaved: false,
    };
    return stub as BaseEntity;
}

describe('TaskEntityServer.BuildSavePlan — terminal RecordDecision ordering', () => {
    it('places TaskDecision save nodes BEFORE the root Task node for an existing saved Task', () => {
        const task = new TestableTaskEntityServer();
        vi.spyOn(task, 'IsSaved', 'get').mockReturnValue(true);

        const decisionNodeEntity = makeNodeEntity('MJ_BizApps_Tasks: Task Decisions', 'outcome-approved-id');
        const activityNodeEntity = makeNodeEntity('MJ_BizApps_Tasks: Task Activities');

        const defaultPlan = new EntitySavePlan(task);
        defaultPlan.AddSave(task, 'Task', undefined, true);
        defaultPlan.AddSave(decisionNodeEntity, 'Decisions[0]');
        defaultPlan.AddSave(activityNodeEntity, 'Activities[0]');

        const superProto = Object.getPrototypeOf(TaskEntityServer.prototype) as {
            BuildSavePlan: (includeRoot?: boolean) => EntitySavePlan;
        };
        const spy = vi.spyOn(superProto, 'BuildSavePlan').mockReturnValueOnce(defaultPlan);

        const ordered = task.BuildPlanForTest();
        spy.mockRestore();

        expect(ordered.Nodes.map((n) => n.Label)).toEqual(['Decisions[0]', 'Task', 'Activities[0]']);
        expect(ordered.Nodes[0].Entity).toBe(decisionNodeEntity);
        expect(ordered.Nodes[1].Entity).toBe(task);
        expect(ordered.Nodes[2].Entity).toBe(activityNodeEntity);
    });

    it('keeps root Task FIRST for a brand-new unsaved Task so FK parent exists before children', () => {
        const task = new TestableTaskEntityServer();
        vi.spyOn(task, 'IsSaved', 'get').mockReturnValue(false);

        const decisionNodeEntity = makeNodeEntity('MJ_BizApps_Tasks: Task Decisions', 'outcome-approved-id');
        const defaultPlan = new EntitySavePlan(task);
        defaultPlan.AddSave(task, 'Task', undefined, true);
        defaultPlan.AddSave(decisionNodeEntity, 'Decisions[0]');

        const superProto = Object.getPrototypeOf(TaskEntityServer.prototype) as {
            BuildSavePlan: (includeRoot?: boolean) => EntitySavePlan;
        };
        const spy = vi.spyOn(superProto, 'BuildSavePlan').mockReturnValueOnce(defaultPlan);

        const ordered = task.BuildPlanForTest();
        spy.mockRestore();

        expect(ordered.Nodes.map((n) => n.Label)).toEqual(['Task', 'Decisions[0]']);
    });

    it('leaves plan unchanged when there are no pending TaskDecision saves', () => {
        const task = new TestableTaskEntityServer();
        vi.spyOn(task, 'IsSaved', 'get').mockReturnValue(true);

        const activityNodeEntity = makeNodeEntity('MJ_BizApps_Tasks: Task Activities');
        const defaultPlan = new EntitySavePlan(task);
        defaultPlan.AddSave(task, 'Task', undefined, true);
        defaultPlan.AddSave(activityNodeEntity, 'Activities[0]');

        const superProto = Object.getPrototypeOf(TaskEntityServer.prototype) as {
            BuildSavePlan: (includeRoot?: boolean) => EntitySavePlan;
        };
        const spy = vi.spyOn(superProto, 'BuildSavePlan').mockReturnValueOnce(defaultPlan);

        const ordered = task.BuildPlanForTest();
        spy.mockRestore();

        expect(ordered).toBe(defaultPlan);
        expect(ordered.Nodes.map((n) => n.Label)).toEqual(['Task', 'Activities[0]']);
    });
});
