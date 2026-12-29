import { Component } from '@angular/core';
import { mjBizAppsTasksMeetingDecisionEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Meeting Decisions') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstasksmeetingdecision-form',
    templateUrl: './mjbizappstasksmeetingdecision.form.component.html'
})
export class mjBizAppsTasksMeetingDecisionFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksMeetingDecisionEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'details', sectionName: 'Details', isExpanded: true }
        ]);
    }
}

