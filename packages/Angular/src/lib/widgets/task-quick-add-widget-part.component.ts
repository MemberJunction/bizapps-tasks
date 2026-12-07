import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ViewChild,
} from '@angular/core';
import { Metadata } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    BaseDashboardPart,
    BuildWidgetDiscoveryFromCompiledClass,
    type WidgetDiscoveryMetadata,
} from '@memberjunction/ng-dashboard-viewer';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    TASK_QUICK_ADD_WIDGET_KEY,
    TASK_QUICK_ADD_WIDGET_METADATA,
    TASKS_ENTITY_NAME,
    TaskQuickAddWidgetComponent,
    type TaskDashboardWidgetBase,
    type TaskQuickAddActionEvent,
    type TaskQuickAddCreateHandler,
    type TaskQuickAddCreateResult,
    type TaskQuickAddDueBucket,
    type TaskQuickAddPriority,
    type TaskQuickAddSubmitEvent,
    type TaskWidgetSizeClass,
} from '@mj-biz-apps/tasks-ng-widgets';
import { PEOPLE_ENTITY, ResolveCurrentPersonID } from '../current-person';
import {
    ResolveDefaultGenericTaskTypeID,
    SelectGenericQuickAddTaskTypeID,
} from '../task-type-filter.helper';
import { CreateTasksRunView, EnsureTasksEngineLoaded } from '../tasks-engine.helper';
import { TaskDashboardWidgetPartBase } from './task-dashboard-widget-part-base';

/**
 * Compiled `BaseDashboardPart` host wrapper for the "Quick add" dashboard widget.
 *
 * Registered under `BaseDashboardPart` with key `'BizAppsTasks.QuickAddWidget'` so
 * MJ Explorer's `ComponentPartComponent` resolves, mounts, and renders `<mjt-quick-add-widget>`
 * wired to live MJ entity persistence and shared `TasksMyDayWidgetDataService` invalidation.
 */
@RegisterClass(BaseDashboardPart, TASK_QUICK_ADD_WIDGET_KEY)
@Component({
    selector: 'bizapps-quick-add-widget-part',
    standalone: true,
    imports: [TaskQuickAddWidgetComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mjt-quick-add-widget
            #widget
            [SurfaceKind]="SurfaceKind"
            [SizeClass]="SizeClass"
            [PlacementId]="PlacementId"
            [HostContext]="HostContext"
            [ReadOnly]="IsReadOnly"
            [Title]="WidgetTitle"
            [QueryInput]="QueryInput"
            [DefaultDueBucket]="DefaultDueBucket"
            [DefaultPriority]="DefaultPriority"
            [CreateHandler]="BoundCreateHandler"
            [DataService]="DataService"
            (quickAddSubmitted)="OnQuickAddSubmitted($event)"
            (actionRequested)="OnActionRequested($event)">
        </mjt-quick-add-widget>
    `,
    styles: [`
        :host {
            display: block;
            width: 100%;
            height: 100%;
        }
    `],
})
export class TaskQuickAddWidgetPartComponent extends TaskDashboardWidgetPartBase {
    public static readonly WidgetDiscoveryMetadata: WidgetDiscoveryMetadata =
        BuildWidgetDiscoveryFromCompiledClass(TASK_QUICK_ADD_WIDGET_KEY, {
            Name: TASK_QUICK_ADD_WIDGET_METADATA.name,
            Title: TASK_QUICK_ADD_WIDGET_METADATA.title,
            Description: TASK_QUICK_ADD_WIDGET_METADATA.description,
            Icon: TASK_QUICK_ADD_WIDGET_METADATA.icon,
            SupportedSurfaces: [...TASK_QUICK_ADD_WIDGET_METADATA.supportedSurfaces],
            DefaultSizeClass: 'md',
            DefaultColSpan: TASK_QUICK_ADD_WIDGET_METADATA.defaultColSpan,
            DefaultRowSpan: TASK_QUICK_ADD_WIDGET_METADATA.defaultRowSpan,
            SelfHeaded: true,
            ApplicationName: 'Tasks',
            ApplicationIcon: 'fa-solid fa-list-check',
            Category: 'Tasks',
            Properties: [
                {
                    name: 'defaultDueBucket',
                    type: 'string',
                    required: false,
                    defaultValue: 'today',
                    description: 'Default due bucket selected ("today", "tomorrow", or "next-week").',
                },
                {
                    name: 'defaultPriority',
                    type: 'string',
                    required: false,
                    defaultValue: 'Medium',
                    description: 'Default task priority ("Low", "Medium", "High", or "Critical").',
                },
                {
                    name: 'organizationId',
                    type: 'string',
                    required: false,
                    description: 'Optional default organization ID applied to created tasks.',
                },
            ],
            Events: [
                {
                    name: 'taskCreated',
                    description: 'Fired after Quick add successfully saves a new task.',
                    parameters: [
                        { name: 'taskId', type: 'string', description: 'Created task ID.' },
                        { name: 'title', type: 'string', description: 'Created task title.' },
                    ],
                },
            ],
            SettingsSchema: {
                type: 'object',
                title: 'Quick Add Settings',
                properties: {
                    defaultDueBucket: {
                        type: 'string',
                        title: 'Default due date',
                        enum: ['today', 'tomorrow', 'next-week'],
                        default: 'today',
                    },
                    defaultPriority: {
                        type: 'string',
                        title: 'Default priority',
                        enum: ['Low', 'Medium', 'High', 'Critical'],
                        default: 'Medium',
                    },
                },
                additionalProperties: false,
            },
        });

    @ViewChild('widget') public WidgetComponent?: TaskQuickAddWidgetComponent;

    protected readonly defaultTitle = TASK_QUICK_ADD_WIDGET_METADATA.title;
    protected readonly defaultSizeClass: TaskWidgetSizeClass = 'md';

    /** Bound create handler passed to `<mjt-quick-add-widget>` to persist tasks via MJ metadata provider. */
    public readonly BoundCreateHandler: TaskQuickAddCreateHandler = (payload) =>
        this.createTaskFromQuickAdd(payload);

    constructor(cdr: ChangeDetectorRef) {
        super(cdr);
    }

    /** Initial due bucket configured via settings/props (defaults to `'today'`). */
    public get DefaultDueBucket(): TaskQuickAddDueBucket {
        const configured = this.readTrimmedStringSetting('defaultDueBucket');
        if (configured === 'today' || configured === 'tomorrow' || configured === 'next-week') {
            return configured;
        }
        return 'today';
    }

    /** Initial priority configured via settings/props (defaults to `'Medium'`). */
    public get DefaultPriority(): TaskQuickAddPriority {
        const configured = this.readTrimmedStringSetting('defaultPriority');
        if (
            configured === 'Low' ||
            configured === 'Medium' ||
            configured === 'High' ||
            configured === 'Critical'
        ) {
            return configured;
        }
        return 'Medium';
    }

    protected override getInnerWidget(): TaskDashboardWidgetBase | undefined {
        return this.WidgetComponent;
    }

    /** Hook invoked when `<mjt-quick-add-widget>` emits `quickAddSubmitted`. */
    public OnQuickAddSubmitted(_payload: TaskQuickAddSubmitEvent): void {
        this.cdr?.markForCheck();
    }

    /** Broadcasts `taskCreated` part event and data change when Quick add succeeds. */
    public OnActionRequested(event: TaskQuickAddActionEvent): void {
        this.EmitPartEvent('taskCreated', {
            taskId: event.taskId ?? '',
            title: event.title,
        });
        this.emitDataChanged(event);
    }

    private async createTaskFromQuickAdd(
        payload: TaskQuickAddSubmitEvent,
    ): Promise<TaskQuickAddCreateResult> {
        const provider = this.ProviderToUse ?? Metadata.Provider;
        if (!provider || typeof provider.GetEntityObject !== 'function') {
            throw new Error('Metadata provider is not initialized.');
        }

        const engine = await EnsureTasksEngineLoaded(provider);
        const typeID =
            engine.TaskTypes.length > 0
                ? SelectGenericQuickAddTaskTypeID(engine.TaskTypes)
                : await ResolveDefaultGenericTaskTypeID(CreateTasksRunView(provider));
        if (!typeID) {
            throw new Error('No creatable Task Type is available.');
        }

        const entity = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
            TASKS_ENTITY_NAME,
            provider.CurrentUser,
        );
        entity.NewRecord();
        entity.Name = payload.title;
        entity.TypeID = typeID;
        entity.Status = 'Open';
        entity.Priority = payload.priority;
        entity.DueAt = new Date(payload.dueAtIso);
        if (payload.queryInput.OrganizationID) {
            entity.OrganizationID = payload.queryInput.OrganizationID;
        }

        let currentPersonID: string | null = null;
        try {
            currentPersonID = await ResolveCurrentPersonID(provider.CurrentUser);
        } catch {
            currentPersonID = null;
        }

        if (currentPersonID) {
            entity.CreatedByPersonID = currentPersonID;
            const peopleEntityID = provider.EntityByName?.(PEOPLE_ENTITY)?.ID;
            if (peopleEntityID && entity.Assignments) {
                const assignment = await entity.Assignments.Create();
                assignment.AssigneeEntityID = peopleEntityID;
                assignment.AssigneeRecordID = currentPersonID;
                assignment.AssignedByPersonID = currentPersonID;
                assignment.Status = 'Pending';
            }
        }

        const saved = await entity.Save();
        if (!saved) {
            throw new Error(entity.LatestResult?.CompleteMessage || 'Unable to create task.');
        }

        const deepLink = `/resource/record/${encodeURIComponent(TASKS_ENTITY_NAME)}/${encodeURIComponent(entity.ID)}`;
        return {
            taskId: entity.ID,
            deepLink,
        };
    }
}
