import { Component } from '@angular/core';
import { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Tasks') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstaskstask-form',
    templateUrl: './mjbizappstaskstask.form.component.html'
})
export class mjBizAppsTasksTaskFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksTaskEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'taskDetails', sectionName: 'Task Details', isExpanded: true },
            { sectionKey: 'statusAndPriority', sectionName: 'Status and Priority', isExpanded: true },
            { sectionKey: 'timelineAndProgress', sectionName: 'Timeline and Progress', isExpanded: true },
            { sectionKey: 'ownershipAndAudit', sectionName: 'Ownership and Audit', isExpanded: true },
            { sectionKey: 'predictiveSLAMetrics', sectionName: 'Predictive SLA Metrics', isExpanded: true },
            { sectionKey: 'performanceAndMetrics', sectionName: 'Performance and Metrics', isExpanded: true },
            { sectionKey: 'aIAndAutomation', sectionName: 'AI and Automation', isExpanded: true },
            { sectionKey: 'details', sectionName: 'Details', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskDependenciesDependsOnTaskID', sectionName: 'Task Dependencies (Depends On Task ID)', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskDependenciesTaskID', sectionName: 'Task Dependencies (Task ID)', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTasks', sectionName: 'Sub-tasks', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskAssignments', sectionName: 'Task Assignments', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskLinks', sectionName: 'Task Links', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskComments', sectionName: 'Task Comments', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskActivities', sectionName: 'Task Activities', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskTagLinks', sectionName: 'Task Tag Links', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskNotificationLogs', sectionName: 'Task Notification Logs', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskDecisions', sectionName: 'Task Decisions', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskCheckIns', sectionName: 'Task Check Ins', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskAgentRuns', sectionName: 'Task Agent Runs', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskTimers', sectionName: 'Task Timers', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTimesheetApprovalsScopeTaskID', sectionName: 'Timesheet Approvals (Scope Task ID)', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTimesheetApprovalsApprovalTaskID', sectionName: 'Timesheet Approvals (Approval Task ID)', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskTimeEntries', sectionName: 'Task Time Entries', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksWorkReportItems', sectionName: 'Work Report Items', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskRiskAssessments', sectionName: 'Task Risk Assessments', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTimeApprovers', sectionName: 'Time Approvers', isExpanded: false }
        ]);
    }
}

