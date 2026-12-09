import { Component } from '@angular/core';
import { mjBizAppsTasksTaskLinkEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Task Links') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstaskstasklink-form',
    templateUrl: './mjbizappstaskstasklink.form.component.html'
})
export class mjBizAppsTasksTaskLinkFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksTaskLinkEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'linkDetails', sectionName: 'Link Details', isExpanded: true },
            { sectionKey: 'systemMetadata', sectionName: 'System Metadata', isExpanded: false }
        ]);
    }
}

