import { Component } from '@angular/core';
import { mjBizAppsTasksTimesheetLinkEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Timesheet Links') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstaskstimesheetlink-form',
    templateUrl: './mjbizappstaskstimesheetlink.form.component.html'
})
export class mjBizAppsTasksTimesheetLinkFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksTimesheetLinkEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'linkDetails', sectionName: 'Link Details', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

