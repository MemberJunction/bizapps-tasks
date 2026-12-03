/**********************************************************************************
* GENERATED FILE - This file is automatically managed by the MJ CodeGen tool, 
* 
* DO NOT MODIFY THIS FILE - any changes you make will be wiped out the next time the file is
* generated
* 
**********************************************************************************/
import { NgModule } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';

// MemberJunction Imports
import { BaseFormsModule } from '@memberjunction/ng-base-forms';
import { EntityViewerModule } from '@memberjunction/ng-entity-viewer';
import { LinkDirectivesModule } from '@memberjunction/ng-link-directives';

// Import Generated Components
import { mjBizAppsTasksMeetingAgendaItemFormComponent } from "./Entities/mjBizAppsTasksMeetingAgendaItem/mjbizappstasksmeetingagendaitem.form.component";
import { mjBizAppsTasksMeetingAgendaItemTypeFormComponent } from "./Entities/mjBizAppsTasksMeetingAgendaItemType/mjbizappstasksmeetingagendaitemtype.form.component";
import { mjBizAppsTasksMeetingAttendeeFormComponent } from "./Entities/mjBizAppsTasksMeetingAttendee/mjbizappstasksmeetingattendee.form.component";
import { mjBizAppsTasksMeetingDecisionFormComponent } from "./Entities/mjBizAppsTasksMeetingDecision/mjbizappstasksmeetingdecision.form.component";
import { mjBizAppsTasksMeetingFormComponent } from "./Entities/mjBizAppsTasksMeeting/mjbizappstasksmeeting.form.component";
import { mjBizAppsTasksMeetingLinkFormComponent } from "./Entities/mjBizAppsTasksMeetingLink/mjbizappstasksmeetinglink.form.component";
import { mjBizAppsTasksMeetingNoteFormComponent } from "./Entities/mjBizAppsTasksMeetingNote/mjbizappstasksmeetingnote.form.component";
import { mjBizAppsTasksMeetingSeriesAttendeeFormComponent } from "./Entities/mjBizAppsTasksMeetingSeriesAttendee/mjbizappstasksmeetingseriesattendee.form.component";
import { mjBizAppsTasksMeetingSeriesFormComponent } from "./Entities/mjBizAppsTasksMeetingSeries/mjbizappstasksmeetingseries.form.component";
import { mjBizAppsTasksMeetingTranscriptFormComponent } from "./Entities/mjBizAppsTasksMeetingTranscript/mjbizappstasksmeetingtranscript.form.component";
import { mjBizAppsTasksMeetingTypeFormComponent } from "./Entities/mjBizAppsTasksMeetingType/mjbizappstasksmeetingtype.form.component";
import { mjBizAppsTasksTaskActivityFormComponent } from "./Entities/mjBizAppsTasksTaskActivity/mjbizappstaskstaskactivity.form.component";
import { mjBizAppsTasksTaskAgentRunFormComponent } from "./Entities/mjBizAppsTasksTaskAgentRun/mjbizappstaskstaskagentrun.form.component";
import { mjBizAppsTasksTaskAssignmentFormComponent } from "./Entities/mjBizAppsTasksTaskAssignment/mjbizappstaskstaskassignment.form.component";
import { mjBizAppsTasksTaskCategoryFormComponent } from "./Entities/mjBizAppsTasksTaskCategory/mjbizappstaskstaskcategory.form.component";
import { mjBizAppsTasksTaskCheckInFormComponent } from "./Entities/mjBizAppsTasksTaskCheckIn/mjbizappstaskstaskcheckin.form.component";
import { mjBizAppsTasksTaskCommentFormComponent } from "./Entities/mjBizAppsTasksTaskComment/mjbizappstaskstaskcomment.form.component";
import { mjBizAppsTasksTaskDecisionFormComponent } from "./Entities/mjBizAppsTasksTaskDecision/mjbizappstaskstaskdecision.form.component";
import { mjBizAppsTasksTaskDecisionOutcomeFormComponent } from "./Entities/mjBizAppsTasksTaskDecisionOutcome/mjbizappstaskstaskdecisionoutcome.form.component";
import { mjBizAppsTasksTaskDependencyFormComponent } from "./Entities/mjBizAppsTasksTaskDependency/mjbizappstaskstaskdependency.form.component";
import { mjBizAppsTasksTaskFormComponent } from "./Entities/mjBizAppsTasksTask/mjbizappstaskstask.form.component";
import { mjBizAppsTasksTaskLinkFormComponent } from "./Entities/mjBizAppsTasksTaskLink/mjbizappstaskstasklink.form.component";
import { mjBizAppsTasksTaskNotificationConfigFormComponent } from "./Entities/mjBizAppsTasksTaskNotificationConfig/mjbizappstaskstasknotificationconfig.form.component";
import { mjBizAppsTasksTaskNotificationLogFormComponent } from "./Entities/mjBizAppsTasksTaskNotificationLog/mjbizappstaskstasknotificationlog.form.component";
import { mjBizAppsTasksTaskRiskAssessmentFormComponent } from "./Entities/mjBizAppsTasksTaskRiskAssessment/mjbizappstaskstaskriskassessment.form.component";
import { mjBizAppsTasksTaskRoleFormComponent } from "./Entities/mjBizAppsTasksTaskRole/mjbizappstaskstaskrole.form.component";
import { mjBizAppsTasksTaskTagFormComponent } from "./Entities/mjBizAppsTasksTaskTag/mjbizappstaskstasktag.form.component";
import { mjBizAppsTasksTaskTagLinkFormComponent } from "./Entities/mjBizAppsTasksTaskTagLink/mjbizappstaskstasktaglink.form.component";
import { mjBizAppsTasksTaskTemplateFormComponent } from "./Entities/mjBizAppsTasksTaskTemplate/mjbizappstaskstasktemplate.form.component";
import { mjBizAppsTasksTaskTemplateItemDependencyFormComponent } from "./Entities/mjBizAppsTasksTaskTemplateItemDependency/mjbizappstaskstasktemplateitemdependency.form.component";
import { mjBizAppsTasksTaskTemplateItemFormComponent } from "./Entities/mjBizAppsTasksTaskTemplateItem/mjbizappstaskstasktemplateitem.form.component";
import { mjBizAppsTasksTaskTemplateItemRoleFormComponent } from "./Entities/mjBizAppsTasksTaskTemplateItemRole/mjbizappstaskstasktemplateitemrole.form.component";
import { mjBizAppsTasksTaskTimeEntryFormComponent } from "./Entities/mjBizAppsTasksTaskTimeEntry/mjbizappstaskstasktimeentry.form.component";
import { mjBizAppsTasksTaskTimeEntryLinkFormComponent } from "./Entities/mjBizAppsTasksTaskTimeEntryLink/mjbizappstaskstasktimeentrylink.form.component";
import { mjBizAppsTasksTaskTimerFormComponent } from "./Entities/mjBizAppsTasksTaskTimer/mjbizappstaskstasktimer.form.component";
import { mjBizAppsTasksTaskTypeFormComponent } from "./Entities/mjBizAppsTasksTaskType/mjbizappstaskstasktype.form.component";
import { mjBizAppsTasksTaskTypeStatusFormComponent } from "./Entities/mjBizAppsTasksTaskTypeStatus/mjbizappstaskstasktypestatus.form.component";
import { mjBizAppsTasksTimeApproverFormComponent } from "./Entities/mjBizAppsTasksTimeApprover/mjbizappstaskstimeapprover.form.component";
import { mjBizAppsTasksTimesheetApprovalFormComponent } from "./Entities/mjBizAppsTasksTimesheetApproval/mjbizappstaskstimesheetapproval.form.component";
import { mjBizAppsTasksTimesheetFormComponent } from "./Entities/mjBizAppsTasksTimesheet/mjbizappstaskstimesheet.form.component";
import { mjBizAppsTasksTimesheetLinkFormComponent } from "./Entities/mjBizAppsTasksTimesheetLink/mjbizappstaskstimesheetlink.form.component";
import { mjBizAppsTasksTimesheetScheduleFormComponent } from "./Entities/mjBizAppsTasksTimesheetSchedule/mjbizappstaskstimesheetschedule.form.component";
import { mjBizAppsTasksVideoProviderFormComponent } from "./Entities/mjBizAppsTasksVideoProvider/mjbizappstasksvideoprovider.form.component";
import { mjBizAppsTasksWorkReportFormComponent } from "./Entities/mjBizAppsTasksWorkReport/mjbizappstasksworkreport.form.component";
import { mjBizAppsTasksWorkReportItemFormComponent } from "./Entities/mjBizAppsTasksWorkReportItem/mjbizappstasksworkreportitem.form.component";
   

@NgModule({
declarations: [
    mjBizAppsTasksMeetingSeriesAttendeeFormComponent,
    mjBizAppsTasksTaskDependencyFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_0 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingTypeFormComponent,
    mjBizAppsTasksTaskDecisionOutcomeFormComponent,
    mjBizAppsTasksTaskTypeStatusFormComponent,
    mjBizAppsTasksTimesheetScheduleFormComponent,
    mjBizAppsTasksWorkReportFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
    mjBizAppsTasksWorkReportFormComponent
]
})
export class GeneratedForms_SubModule_1 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskTimeEntryFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_2 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingDecisionFormComponent,
    mjBizAppsTasksTaskCategoryFormComponent,
    mjBizAppsTasksTaskLinkFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_3 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskNotificationConfigFormComponent,
    mjBizAppsTasksTimeApproverFormComponent,
    mjBizAppsTasksWorkReportItemFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
    mjBizAppsTasksWorkReportItemFormComponent
]
})
export class GeneratedForms_SubModule_4 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTimesheetLinkFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_6 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskActivityFormComponent,
    mjBizAppsTasksTaskAssignmentFormComponent,
    mjBizAppsTasksTaskCommentFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_8 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_9 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskFormComponent,
    mjBizAppsTasksTaskRoleFormComponent,
    mjBizAppsTasksTaskTagLinkFormComponent,
    mjBizAppsTasksTaskTypeFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_11 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingNoteFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_13 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskTimeEntryLinkFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_14 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskTemplateItemDependencyFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_15 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskCheckInFormComponent,
    mjBizAppsTasksTaskNotificationLogFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_18 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingAttendeeFormComponent,
    mjBizAppsTasksTaskTagFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_19 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingAgendaItemTypeFormComponent,
    mjBizAppsTasksTaskTimerFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_20 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskDecisionFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_21 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTimesheetApprovalFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_23 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskTemplateItemRoleFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_24 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingLinkFormComponent,
    mjBizAppsTasksTaskTemplateFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_25 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTimesheetFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_26 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingAgendaItemFormComponent,
    mjBizAppsTasksTaskRiskAssessmentFormComponent,
    mjBizAppsTasksTaskTemplateItemFormComponent,
    mjBizAppsTasksVideoProviderFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
    mjBizAppsTasksTaskRiskAssessmentFormComponent
]
})
export class GeneratedForms_SubModule_28 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksTaskAgentRunFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_29 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingSeriesFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_30 { }
    


@NgModule({
declarations: [
    mjBizAppsTasksMeetingTranscriptFormComponent
],
imports: [
    CommonModule,
    FormsModule,
    BaseFormsModule,
    EntityViewerModule,
    LinkDirectivesModule
],
exports: [
]
})
export class GeneratedForms_SubModule_31 { }
    


@NgModule({
declarations: [
],
imports: [
    GeneratedForms_SubModule_0,
    GeneratedForms_SubModule_1,
    GeneratedForms_SubModule_2,
    GeneratedForms_SubModule_3,
    GeneratedForms_SubModule_4,
    GeneratedForms_SubModule_6,
    GeneratedForms_SubModule_8,
    GeneratedForms_SubModule_9,
    GeneratedForms_SubModule_11,
    GeneratedForms_SubModule_13,
    GeneratedForms_SubModule_14,
    GeneratedForms_SubModule_15,
    GeneratedForms_SubModule_18,
    GeneratedForms_SubModule_19,
    GeneratedForms_SubModule_20,
    GeneratedForms_SubModule_21,
    GeneratedForms_SubModule_23,
    GeneratedForms_SubModule_24,
    GeneratedForms_SubModule_25,
    GeneratedForms_SubModule_26,
    GeneratedForms_SubModule_28,
    GeneratedForms_SubModule_29,
    GeneratedForms_SubModule_30,
    GeneratedForms_SubModule_31
],
exports: [
    GeneratedForms_SubModule_1,
    GeneratedForms_SubModule_4,
    GeneratedForms_SubModule_28
]
})
export class GeneratedFormsModule { }

export { mjBizAppsTasksTaskRiskAssessmentFormComponent };
    
// Note: LoadXXXGeneratedForms() functions have been removed. Tree-shaking prevention
// is now handled by the pre-built class registration manifest system.
// See packages/CodeGenLib/CLASS_MANIFEST_GUIDE.md for details.
    