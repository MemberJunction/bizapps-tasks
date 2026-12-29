import { Component } from '@angular/core';
import { mjBizAppsTasksMeetingTranscriptEntity } from '@mj-biz-apps/tasks-entities';
import { RegisterClass } from '@memberjunction/global';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Tasks: Meeting Transcripts') // Tell MemberJunction about this class
@Component({
    standalone: false,
    selector: 'gen-mjbizappstasksmeetingtranscript-form',
    templateUrl: './mjbizappstasksmeetingtranscript.form.component.html'
})
export class mjBizAppsTasksMeetingTranscriptFormComponent extends BaseFormComponent {
    public record!: mjBizAppsTasksMeetingTranscriptEntity;

    override async ngOnInit() {
        await super.ngOnInit();
        this.initSections([
            { sectionKey: 'details', sectionName: 'Details', isExpanded: true }
        ]);
    }
}

