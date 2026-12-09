import { Component } from '@angular/core';
import { mjBizAppsTasksTaskDecisionEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Task Decisions') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstaskstaskdecision-form',
    templateUrl: './mjbizappstaskstaskdecision.form.component.html'
})
export class mjBizAppsTasksTaskDecisionFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksTaskDecisionEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'decisionDetails', sectionName: 'Decision Details', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

