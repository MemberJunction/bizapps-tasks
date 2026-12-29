import {
    UpcomingMeetingsWidgetPartComponent,
    NextMeetingWidgetPartComponent,
    MeetingFollowUpsWidgetPartComponent,
} from './meeting-parts.component';
import {
    MyTimeWidgetPartComponent,
    RunningTimerWidgetPartComponent,
} from './time-parts.component';
import {
    ConnectedTasksWidgetPartComponent,
    ApprovalInboxWidgetPartComponent,
    AdaptiveSpotlightWidgetPartComponent,
    OkrCheckInWidgetPartComponent,
} from './personal-task-parts.component';
import {
    MyTasksWidgetPartComponent,
    TaskListWidgetPartComponent,
    TaskKanbanWidgetPartComponent,
    TaskGanttWidgetPartComponent,
    WbsTreeWidgetPartComponent,
    TaskOverviewWidgetPartComponent,
    MilestonesWidgetPartComponent,
} from './task-view-parts.component';
import { LoadTasksDashboardWidgets } from '@mj-biz-apps/tasks-ng-widgets';
import { TaskApprovalsWaitingWidgetPartComponent } from './task-approvals-waiting-widget-part.component';
import { TaskMyDayWidgetPartComponent } from './task-my-day-widget-part.component';
import { TaskQuickAddWidgetPartComponent } from './task-quick-add-widget-part.component';
import { TaskUrgencyStripWidgetPartComponent } from './task-urgency-strip-widget-part.component';

export * from './task-dashboard-widget-part-base';
export * from './task-approvals-waiting-widget-part.component';
export * from './task-my-day-widget-part.component';
export * from './task-urgency-strip-widget-part.component';
export * from './task-quick-add-widget-part.component';

export * from './task-view-parts.component';
export * from './personal-task-parts.component';
export * from './time-parts.component';
export * from './meeting-parts.component';

/** Retain compiled Tasks and Meetings parts and the underlying My Day widgets. */
export function LoadTasksDashboardWidgetParts(): void {
    LoadTasksDashboardWidgets();
    void TaskApprovalsWaitingWidgetPartComponent;
    void TaskMyDayWidgetPartComponent;
    void TaskUrgencyStripWidgetPartComponent;
    void TaskQuickAddWidgetPartComponent;
    void MyTasksWidgetPartComponent;
    void TaskListWidgetPartComponent;
    void TaskKanbanWidgetPartComponent;
    void TaskGanttWidgetPartComponent;
    void WbsTreeWidgetPartComponent;
    void TaskOverviewWidgetPartComponent;
    void MilestonesWidgetPartComponent;
    void ConnectedTasksWidgetPartComponent;
    void ApprovalInboxWidgetPartComponent;
    void AdaptiveSpotlightWidgetPartComponent;
    void OkrCheckInWidgetPartComponent;
    void MyTimeWidgetPartComponent;
    void RunningTimerWidgetPartComponent;
    void UpcomingMeetingsWidgetPartComponent;
    void NextMeetingWidgetPartComponent;
    void MeetingFollowUpsWidgetPartComponent;
}
