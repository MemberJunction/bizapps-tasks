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
    TASK_URGENCY_STRIP_WIDGET_KEY,
    TASK_URGENCY_STRIP_WIDGET_METADATA,
    TaskUrgencyStripWidgetComponent,
    type TaskDashboardWidgetBase,
    type TaskUrgencyStripActionEvent,
    type TaskUrgencyStripBucketKey,
    type TaskUrgencyStripClickMode,
    type TaskWidgetSizeClass,
} from '@mj-biz-apps/tasks-ng-widgets';
import { TaskDashboardWidgetPartBase } from './task-dashboard-widget-part-base';

/**
 * Compiled `BaseDashboardPart` host wrapper for the "Urgency strip" dashboard widget.
 *
 * Registered under `BaseDashboardPart` with key `'BizAppsTasks.UrgencyStripWidget'` so
 * MJ Explorer's `ComponentPartComponent` resolves, mounts, and renders `<mjt-urgency-strip-widget>`
 * with full `WidgetHostProps`, dashboard wire events, and Tasks app navigation.
 */
@RegisterClass(BaseDashboardPart, TASK_URGENCY_STRIP_WIDGET_KEY)
@Component({
    selector: 'bizapps-urgency-strip-widget-part',
    standalone: true,
    imports: [TaskUrgencyStripWidgetComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mjt-urgency-strip-widget
            #widget
            [SurfaceKind]="SurfaceKind"
            [SizeClass]="SizeClass"
            [PlacementId]="PlacementId"
            [HostContext]="HostContext"
            [Title]="WidgetTitle"
            [QueryInput]="QueryInput"
            [ClickMode]="ClickMode"
            [DataService]="DataService"
            (actionRequested)="OnActionRequested($event)"
            (filterChanged)="OnFilterChanged($event)">
        </mjt-urgency-strip-widget>
    `,
    styles: [`
        :host {
            display: block;
            width: 100%;
            height: 100%;
        }
    `],
})
export class TaskUrgencyStripWidgetPartComponent extends TaskDashboardWidgetPartBase {
    public static readonly WidgetDiscoveryMetadata: WidgetDiscoveryMetadata =
        BuildWidgetDiscoveryFromCompiledClass(TASK_URGENCY_STRIP_WIDGET_KEY, {
            Name: TASK_URGENCY_STRIP_WIDGET_METADATA.name,
            Title: TASK_URGENCY_STRIP_WIDGET_METADATA.title,
            Description: TASK_URGENCY_STRIP_WIDGET_METADATA.description,
            Icon: TASK_URGENCY_STRIP_WIDGET_METADATA.icon,
            SupportedSurfaces: [...TASK_URGENCY_STRIP_WIDGET_METADATA.supportedSurfaces],
            DefaultSizeClass: 'wide',
            DefaultColSpan: TASK_URGENCY_STRIP_WIDGET_METADATA.defaultColSpan,
            DefaultRowSpan: TASK_URGENCY_STRIP_WIDGET_METADATA.defaultRowSpan,
            SelfHeaded: true,
            ApplicationName: 'Tasks',
            ApplicationIcon: 'fa-solid fa-list-check',
            Category: 'Tasks',
            Properties: [
                {
                    name: 'clickMode',
                    type: 'string',
                    required: false,
                    defaultValue: 'navigate',
                    description: 'Pill click behavior: "navigate" opens the corresponding Tasks view; "filter" toggles active bucket selection.',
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
                    name: 'urgencyBucketSelected',
                    description: 'Fired when the user toggles or activates an urgency bucket pill.',
                    parameters: [
                        { name: 'bucket', type: 'string', description: 'Selected urgency bucket key.' },
                    ],
                },
            ],
            SettingsSchema: {
                type: 'object',
                title: 'Urgency Strip Settings',
                properties: {
                    clickMode: {
                        type: 'string',
                        title: 'Pill click behavior',
                        enum: ['navigate', 'filter'],
                        default: 'navigate',
                    },
                    horizonDays: {
                        type: 'number',
                        title: 'Upcoming horizon (days)',
                    },
                },
                additionalProperties: false,
            },
        });

    @ViewChild('widget') public WidgetComponent?: TaskUrgencyStripWidgetComponent;

    protected readonly defaultTitle = TASK_URGENCY_STRIP_WIDGET_METADATA.title;
    protected readonly defaultSizeClass: TaskWidgetSizeClass = 'wide';

    constructor(cdr: ChangeDetectorRef) {
        super(cdr);
    }

    /**
     * Resolves click mode for urgency pills: explicit setting wins; otherwise uses `'filter'`
     * when wired to a dashboard property, or `'navigate'` on standalone Home/Dashboard surfaces.
     */
    public get ClickMode(): TaskUrgencyStripClickMode {
        const configured = this.readTrimmedStringSetting('clickMode');
        if (configured === 'filter' || configured === 'navigate') {
            return configured;
        }
        if (this.WiredEvents?.includes('urgencyBucketSelected')) {
            return 'filter';
        }
        return 'navigate';
    }

    protected override getInnerWidget(): TaskDashboardWidgetBase | undefined {
        return this.WidgetComponent;
    }

    /** Routes `'navigate'` and `'filter'` intents emitted by `<mjt-urgency-strip-widget>`. */
    public OnActionRequested(event: TaskUrgencyStripActionEvent): void {
        this.emitDataChanged(event);
        if (event.action === 'navigate') {
            if (event.targetView === 'approvals') {
                this.OnOpenTasksNavItem('Approvals');
            } else {
                this.OnOpenTasksNavItem('My Work', { bucket: mapBucketToMyWorkQueryParam(event.bucket) });
            }
        }
    }

    /** Broadcasts active urgency bucket filter changes via `BaseDashboardPart.EmitPartEvent`. */
    public OnFilterChanged(bucket: TaskUrgencyStripBucketKey | null): void {
        this.EmitPartEvent('urgencyBucketSelected', bucket ? { bucket } : null);
    }
}

function mapBucketToMyWorkQueryParam(bucket: TaskUrgencyStripBucketKey): string {
    switch (bucket) {
        case 'Overdue':
            return 'overdue';
        case 'DueToday':
            return 'due-today';
        case 'ApprovalsWaiting':
            return 'approvals';
        case 'WaitingOnOthers':
            return 'waiting-on-others';
        case 'Upcoming':
            return 'upcoming';
    }
}
