import type { IMetadataProvider } from '@memberjunction/core';
import { TaskService } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskCheckInEntity } from '@mj-biz-apps/tasks-entities';
import type { TaskOkrCheckInSubmitEvent, TaskOkrMetricSnapshot } from '@mj-biz-apps/tasks-ng-widgets';

export const CHECK_INS = 'MJ_BizApps_Tasks: Task Check Ins';

/** Persist only the check-in. The server propagates its metrics to the parent task. */
export async function SaveTaskCheckIn(
    provider: IMetadataProvider, personId: string | null,
    metric: Pick<TaskOkrMetricSnapshot, 'BaselineValue' | 'TargetValue' | 'CurrentValue' | 'MetricDirection' | 'PercentComplete'>,
    event: TaskOkrCheckInSubmitEvent,
): Promise<boolean> {
    const ci = await provider.GetEntityObject<mjBizAppsTasksTaskCheckInEntity>(CHECK_INS);
    ci.NewRecord();
    ci.TaskID = event.TaskID;
    ci.AuthorPersonID = personId;
    ci.AuthorUserID = provider.CurrentUser?.ID ?? null;
    ci.CheckInAt = new Date();
    ci.HealthStatus = event.HealthStatus;
    ci.ConfidenceScore = event.ConfidenceScore;
    ci.PreviousValue = metric.CurrentValue;
    ci.NewValue = event.NewValue;
    const computedPct = TaskService.computeQuantitativePercentComplete(
        metric.BaselineValue,
        metric.TargetValue,
        event.NewValue,
        metric.MetricDirection,
    );
    ci.PercentComplete = computedPct ?? metric.PercentComplete;
    ci.Summary = event.Summary;
    ci.Blockers = event.Blockers;
    ci.NextSteps = event.NextSteps;
    return ci.Save();
}
