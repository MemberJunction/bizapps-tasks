import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ViewChild,
} from '@angular/core';
import { RegisterClass } from '@memberjunction/global';
import {
    BaseDashboardPart,
    BuildWidgetDiscoveryFromCompiledClass,
    type WidgetDiscoveryMetadata,
} from '@memberjunction/ng-dashboard-viewer';
import {
    TASK_MY_DAY_WIDGET_KEY,
    TASK_MY_DAY_WIDGET_METADATA,
    TaskMyDayWidgetComponent,
    type TaskDashboardWidgetBase,
    type TaskWidgetActionEvent,
    type TaskWidgetRecordOpenEvent,
    type TaskWidgetSizeClass,
} from '@mj-biz-apps/tasks-ng-widgets';
import { TaskDashboardWidgetPartBase } from './task-dashboard-widget-part-base';

/**
 * Compiled `BaseDashboardPart` host wrapper for the "My day" dashboard widget.
 *
 * Registered under `BaseDashboardPart` with key `'BizAppsTasks.MyDayWidget'` so
 * MJ Explorer's `ComponentPartComponent` resolves, mounts, and renders `<mjt-my-day-widget>`
 * with full `WidgetHostProps` and record-open navigation.
 */
@RegisterClass(BaseDashboardPart, TASK_MY_DAY_WIDGET_KEY)
@Component({
    selector: 'bizapps-my-day-widget-part',
    standalone: true,
    imports: [TaskMyDayWidgetComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mjt-my-day-widget
            #widget
            [SurfaceKind]="SurfaceKind"
            [SizeClass]="SizeClass"
            [PlacementId]="PlacementId"
            [HostContext]="HostContext"
            [Title]="WidgetTitle"
            [QueryInput]="QueryInput"
            [MaxItemsPerBucket]="MaxItemsPerBucket"
            [DataService]="DataService"
            (recordOpenRequested)="OnTaskRecordOpen($event)"
            (actionRequested)="OnActionRequested($event)">
        </mjt-my-day-widget>
    `,
    styles: [`
        :host {
            display: block;
            width: 100%;
            height: 100%;
        }
    `],
})
export class TaskMyDayWidgetPartComponent extends TaskDashboardWidgetPartBase {
    public static readonly WidgetDiscoveryMetadata: WidgetDiscoveryMetadata =
        BuildWidgetDiscoveryFromCompiledClass(TASK_MY_DAY_WIDGET_KEY, {
            Name: TASK_MY_DAY_WIDGET_METADATA.name,
            Title: TASK_MY_DAY_WIDGET_METADATA.title,
            Description: TASK_MY_DAY_WIDGET_METADATA.description,
            Icon: TASK_MY_DAY_WIDGET_METADATA.icon,
            SupportedSurfaces: [...TASK_MY_DAY_WIDGET_METADATA.supportedSurfaces],
            DefaultSizeClass: 'md',
            DefaultColSpan: TASK_MY_DAY_WIDGET_METADATA.defaultColSpan,
            DefaultRowSpan: TASK_MY_DAY_WIDGET_METADATA.defaultRowSpan,
            SelfHeaded: true,
            ApplicationName: 'Tasks',
            ApplicationIcon: 'fa-solid fa-list-check',
            Category: 'Tasks',
            Properties: [
                {
                    name: 'maxItemsPerBucket',
                    type: 'number',
                    required: false,
                    description: 'Optional maximum number of tasks displayed per bucket.',
                },
                {
                    name: 'horizonDays',
                    type: 'number',
                    required: false,
                    description: 'Optional upcoming horizon in days.',
                },
                {
                    name: 'organizationId',
                    type: 'string',
                    required: false,
                    description: 'Optional organization ID filter.',
                },
            ],
            Events: [
                {
                    name: 'taskSelected',
                    description: 'Fired when the user opens a task from My day.',
                    parameters: [{ name: 'taskId', type: 'string', description: 'Selected task ID.' }],
                },
            ],
            SettingsSchema: {
                type: 'object',
                title: 'My Day Settings',
                properties: {
                    maxItemsPerBucket: {
                        type: 'number',
                        title: 'Maximum tasks per bucket',
                    },
                    horizonDays: {
                        type: 'number',
                        title: 'Upcoming horizon (days)',
                    },
                },
                additionalProperties: false,
            },
        });

    @ViewChild('widget') public WidgetComponent?: TaskMyDayWidgetComponent;

    protected readonly defaultTitle = TASK_MY_DAY_WIDGET_METADATA.title;
    protected readonly defaultSizeClass: TaskWidgetSizeClass = 'md';

    constructor(cdr: ChangeDetectorRef) {
        super(cdr);
    }

    /** Optional per-bucket item cap configured via user settings or panel props. */
    public get MaxItemsPerBucket(): number | null {
        return this.readPositiveIntSetting('maxItemsPerBucket');
    }

    protected override getInnerWidget(): TaskDashboardWidgetBase | undefined {
        return this.WidgetComponent;
    }

    /** Emits `taskSelected` part event and routes record navigation to the host. */
    public OnTaskRecordOpen(event: TaskWidgetRecordOpenEvent): void {
        this.EmitPartEvent('taskSelected', { taskId: event.recordId });
        this.OnRecordOpenRequested(event);
    }

    /** Routes upward `open` action intents from `<mjt-my-day-widget>`. */
    public OnActionRequested(event: TaskWidgetActionEvent): void {
        if (event.action === 'open') {
            this.EmitPartEvent('taskSelected', { taskId: event.taskId });
            this.OnOpenTaskById(event.taskId, event.entityName);
        }
    }
}
