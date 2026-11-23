import { Component } from '@angular/core';
import { mjBizAppsTasksTaskAssignmentEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import {  } from "@memberjunction/ng-entity-viewer"

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Task Assignments') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstaskstaskassignment-form',
    templateUrl: './mjbizappstaskstaskassignment.form.component.html'
})
export class mjBizAppsTasksTaskAssignmentFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksTaskAssignmentEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'taskAssignment', sectionName: 'Task Assignment', isExpanded: true },
            { sectionKey: 'assigneeDetails', sectionName: 'Assignee Details', isExpanded: true },
            { sectionKey: 'roleAndStatus', sectionName: 'Role and Status', isExpanded: true },
            { sectionKey: 'assignmentTracking', sectionName: 'Assignment Tracking', isExpanded: true },
            { sectionKey: 'assigneeDisplaySettings', sectionName: 'Assignee Display Settings', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false },
            { sectionKey: 'mJBizAppsTasksTaskDecisions', sectionName: 'Task Decisions', isExpanded: false }
        ]);
    }
}

