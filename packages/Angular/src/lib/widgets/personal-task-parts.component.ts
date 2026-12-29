import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RegisterClass } from '@memberjunction/global';
import { BaseDashboardPart } from '@memberjunction/ng-dashboard-viewer';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import { DescribeWidget, LiveWidgetPart, WIDGET_END, WIDGET_START, WIDGET_STYLES } from './live-widget-part';
import { WidgetReader } from './widget-reader';
import { FormsModule } from '@angular/forms';
import {
    ConnectedTasksWidgetComponent, TaskAdaptiveSpotlightComponent, TaskOkrCheckInComponent,
    type TaskAdaptiveSpotlightInput, type TaskOkrCheckInSubmitEvent, type TaskWidgetItem, type TaskWidgetLinkedRecord,
} from '@mj-biz-apps/tasks-ng-widgets';
import { ApprovalInboxComponent, type ApprovalRow } from '../components/approval-inbox/approval-inbox.component';
import { ApprovalQueue, ConnectedTasks, Metrics, SaveMetric, Spotlight, type MetricQueue } from './personal-widget-data';

export const CONNECTED_TASKS_WIDGET_KEY = 'BizAppsTasks.ConnectedTasksWidget';

/** See your work linked to other records or enter an entity name and record ID to follow one record. */
@RegisterClass(BaseDashboardPart, CONNECTED_TASKS_WIDGET_KEY)
@Component({
    selector: 'bizapps-connected-tasks-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, ConnectedTasksWidgetComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <mjt-connected-tasks [Tasks]="data" [ReadOnly]="true" [ShowQuickAdd]="false"
            Title="Linked work" EmptyMessage="Show completed tasks to review past work."
            (TaskClicked)="OpenTask($event)" (LinkedRecordClicked)="OpenLink($event)" />
    ` + WIDGET_END,
})
export class ConnectedTasksWidgetPartComponent extends LiveWidgetPart<TaskWidgetItem[]> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        CONNECTED_TASKS_WIDGET_KEY, 'Connected tasks',
        'See your work linked to other records or enter an entity name and record ID to follow one record.',
        'fa-solid fa-link', false, ['entityName', 'recordId'],
    );
    protected readonly defaultTitle = 'Connected tasks';
    public readonly EmptyText = 'No linked tasks to show.';

    protected read(reader: WidgetReader): Promise<TaskWidgetItem[] | null> {
        return ConnectedTasks(reader, this.readTrimmedStringSetting('entityName'), this.idSetting('recordId'));
    }

    public OpenLink(link: TaskWidgetLinkedRecord): void {
        this.OnOpenTaskById(link.RecordID, link.EntityName);
    }
}

export const APPROVAL_INBOX_WIDGET_KEY = 'BizAppsTasks.ApprovalInboxWidget';

/** Search and sort outstanding approvals by organization, priority and waiting time. Open a task to decide. */
@RegisterClass(BaseDashboardPart, APPROVAL_INBOX_WIDGET_KEY)
@Component({
    selector: 'bizapps-approval-inbox-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, ApprovalInboxComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <bizapps-approval-inbox [Provider]="ProviderToUse" [Queue]="data" [ShowLinkedRecords]="false"
            Title="Pending decisions" (TaskRequested)="OpenTask($event)" />
    ` + WIDGET_END,
})
export class ApprovalInboxWidgetPartComponent extends LiveWidgetPart<ApprovalRow[]> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        APPROVAL_INBOX_WIDGET_KEY, 'Approval inbox',
        'Search and sort outstanding approvals by organization, priority and waiting time. Open a task to decide.',
        'fa-solid fa-inbox', true,
    );
    protected readonly defaultTitle = 'Approval inbox';
    public readonly EmptyText = 'No approvals waiting on you.';

    protected read(reader: WidgetReader): Promise<ApprovalRow[] | null> {
        return ApprovalQueue(reader);
    }
}

export const ADAPTIVE_SPOTLIGHT_WIDGET_KEY = 'BizAppsTasks.AdaptiveSpotlightWidget';

/** Focus on a blocked, at-risk or overdue task from your work queue. */
@RegisterClass(BaseDashboardPart, ADAPTIVE_SPOTLIGHT_WIDGET_KEY)
@Component({
    selector: 'bizapps-adaptive-spotlight-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskAdaptiveSpotlightComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <button type="button" mjButton variant="flat" (click)="OpenTask(data.TaskID)">{{ data.TaskName }}</button>
        <mjt-adaptive-spotlight [Data]="data" [ReadOnly]="true" />
    ` + WIDGET_END,
})
export class AdaptiveSpotlightWidgetPartComponent extends LiveWidgetPart<TaskAdaptiveSpotlightInput> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        ADAPTIVE_SPOTLIGHT_WIDGET_KEY, 'Task spotlight',
        'Focus on a blocked, at-risk or overdue task from your work queue.',
        'fa-solid fa-bullseye', false,
    );
    protected readonly defaultTitle = 'Task spotlight';
    public readonly EmptyText = 'No tasks need attention right now.';

    protected read(reader: WidgetReader): Promise<TaskAdaptiveSpotlightInput | null> {
        return Spotlight(reader);
    }
}

export const OKR_CHECK_IN_WIDGET_KEY = 'BizAppsTasks.OkrCheckInWidget';

/** Review active key results and record progress, confidence and blockers. */
@RegisterClass(BaseDashboardPart, OKR_CHECK_IN_WIDGET_KEY)
@Component({
    selector: 'bizapps-okr-check-in-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskOkrCheckInComponent, FormsModule],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <div class="controls">
            <select aria-label="Key result" class="mj-input" [(ngModel)]="data.Selected" [disabled]="Busy">
                @for (item of data.Items; track item.TaskID) { <option [ngValue]="item">{{ item.Name }}</option> }
            </select>
            <button type="button" mjButton variant="flat" (click)="OpenTask(data.Selected.TaskID)">Open task</button>
        </div>
        @for (metric of [data.Selected]; track metric.TaskID) {
            <mjt-okr-checkin [Snapshot]="metric" [Busy]="Busy" [ReadOnly]="IsReadOnly || !data.CanCreate"
                (CheckInSubmitted)="Save($event)" />
        }
    ` + WIDGET_END,
})
export class OkrCheckInWidgetPartComponent extends LiveWidgetPart<MetricQueue> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        OKR_CHECK_IN_WIDGET_KEY, 'OKR check-in',
        'Review active key results and record progress, confidence and blockers.',
        'fa-solid fa-crosshairs', false,
    );
    protected readonly defaultTitle = 'OKR check-in';
    public readonly EmptyText = 'No active key results in your work queue.';
    public Busy = false;

    protected read(reader: WidgetReader): Promise<MetricQueue | null> {
        return Metrics(reader);
    }

    public async Save(event: TaskOkrCheckInSubmitEvent): Promise<void> {
        if (this.Busy || this.IsReadOnly || !this.Data?.CanCreate || this.Data.Selected.TaskID !== event.TaskID) return;
        this.Busy = true;
        try {
            await SaveMetric(this.ProviderToUse, this.Data.Selected, event);
            this.NotifyHost('Check-in saved.', 'success');
            this.Changed(event);
        } catch (error) {
            this.NotifyHost(error instanceof Error ? error.message : 'Could not save the check-in.', 'error');
        } finally {
            this.Busy = false;
            this.cdr.markForCheck();
        }
    }
}
