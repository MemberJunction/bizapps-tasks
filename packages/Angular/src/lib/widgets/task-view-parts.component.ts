import { ChangeDetectionStrategy, Component, Directive } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RegisterClass } from '@memberjunction/global';
import { BaseDashboardPart } from '@memberjunction/ng-dashboard-viewer';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import type { TaskDueDateFilterKey } from '@mj-biz-apps/tasks-core';
import { TaskMobileMilestoneStackComponent, TaskWbsSummaryStripComponent, TaskWbsTreeComponent,
    type TaskPriorityValue, type TaskWidgetItem } from '@mj-biz-apps/tasks-ng-widgets';
import { TaskGanttComponent } from '../components/task-gantt/task-gantt.component';
import { TaskKanbanComponent } from '../components/task-kanban/task-kanban.component';
import { TaskListComponent } from '../components/task-list/task-list.component';
import { DescribeWidget, WIDGET_END, WIDGET_START, WIDGET_STYLES } from './live-widget-part';
import { TaskViewPart } from './task-widget-data';

const LIST = WIDGET_START + `
    <div class="controls">
        <select class="mj-input" aria-label="Priority" [ngModel]="Priority" (ngModelChange)="Filter(data.Items, $event)">
            <option value="">All priorities</option>
            @for (priority of Priorities; track priority) { <option [value]="priority">{{ priority }}</option> }
        </select>
        <select class="mj-input" aria-label="Due date" [(ngModel)]="Due">
            <option [ngValue]="null">All due dates</option>
            <option value="overdue">Overdue</option><option value="today">Today</option>
            <option value="week">Next 7 days</option><option value="month">Next 30 days</option>
            <option value="none">No due date</option>
        </select>
    </div>
    <bizapps-task-list [Provider]="ProviderToUse" [Tasks]="Filtered ?? data.Items" [Compact]="true"
        [ReadOnly]="IsReadOnly" [DueDateFilter]="Due" (AfterTaskSelected)="OpenTask($event.ID)"
        (AfterStatusChange)="Changed($event)" />
` + WIDGET_END;

@Directive()
abstract class FilterableListPart extends TaskViewPart {
    public readonly Priorities: TaskPriorityValue[] = ['Critical', 'High', 'Medium', 'Low'];
    public Priority: TaskPriorityValue | '' = '';
    public Due: TaskDueDateFilterKey | null = null;
    public Filtered: TaskWidgetItem[] | null = null;

    public Filter(items: TaskWidgetItem[], priority: TaskPriorityValue | ''): void {
        this.Priority = priority;
        this.Filtered = priority ? items.filter(item => item.Priority === priority) : null;
    }

    public override async loadContent(): Promise<void> {
        this.Filtered = null;
        await super.loadContent();
        if (this.Data && this.Priority) this.Filter(this.Data.Items, this.Priority);
    }
}

export const MY_TASKS_WIDGET_KEY = 'BizAppsTasks.MyTasksWidget';

/** Search and filter personal and role assignments and unassigned tasks you created. */
@RegisterClass(BaseDashboardPart, MY_TASKS_WIDGET_KEY)
@Component({
    selector: 'bizapps-my-tasks-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, FormsModule, TaskListComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: LIST,
})
export class MyTasksWidgetPartComponent extends FilterableListPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        MY_TASKS_WIDGET_KEY, 'My tasks',
        'Search and filter personal and role assignments and unassigned tasks you created.',
        'fa-solid fa-user-check', true,
    );
    protected readonly defaultTitle = 'My tasks';
    protected override readonly scope = 'personal' as const;
}

export const TASK_LIST_WIDGET_KEY = 'BizAppsTasks.TaskListWidget';

/** Search visible tasks by status, priority and due date, optionally within a project. */
@RegisterClass(BaseDashboardPart, TASK_LIST_WIDGET_KEY)
@Component({
    selector: 'bizapps-task-list-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, FormsModule, TaskListComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: LIST,
})
export class TaskListWidgetPartComponent extends FilterableListPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        TASK_LIST_WIDGET_KEY, 'Task list',
        'Search visible tasks by status, priority and due date, optionally within a project.',
        'fa-solid fa-list-check', true, ['rootTaskId'],
    );
    protected readonly defaultTitle = 'Task list';
}

export const TASK_KANBAN_WIDGET_KEY = 'BizAppsTasks.TaskKanbanWidget';

/** Move task cards between statuses and group work by priority, organization or assignee. */
@RegisterClass(BaseDashboardPart, TASK_KANBAN_WIDGET_KEY)
@Component({
    selector: 'bizapps-task-kanban-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskKanbanComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <bizapps-task-kanban [Provider]="ProviderToUse" [Tasks]="data.Items" [ReadOnly]="IsReadOnly"
            [WorkflowStatuses]="data.Statuses" [EnableQuickAdd]="false" (TaskClicked)="OpenTask($event)" (AfterTaskMutated)="Changed($event)" />
    ` + WIDGET_END,
})
export class TaskKanbanWidgetPartComponent extends TaskViewPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        TASK_KANBAN_WIDGET_KEY, 'Task board',
        'Move task cards between statuses and group work by priority, organization or assignee.',
        'fa-solid fa-table-columns', true, ['rootTaskId'],
    );
    protected readonly defaultTitle = 'Task board';
    protected override readonly details = 'board' as const;
}

export const TASK_GANTT_WIDGET_KEY = 'BizAppsTasks.TaskGanttWidget';

/** Explore task schedules, progress and dependencies on a zoomable timeline. */
@RegisterClass(BaseDashboardPart, TASK_GANTT_WIDGET_KEY)
@Component({
    selector: 'bizapps-task-gantt-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskGanttComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <bizapps-task-gantt [Provider]="ProviderToUse" [Tasks]="data.Items" [Dependencies]="data.Dependencies"
            [ReadOnly]="true" (TaskClicked)="OpenTask($event)" />
    ` + WIDGET_END,
})
export class TaskGanttWidgetPartComponent extends TaskViewPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        TASK_GANTT_WIDGET_KEY, 'Task timeline',
        'Explore task schedules, progress and dependencies on a zoomable timeline.',
        'fa-solid fa-chart-gantt', true, ['rootTaskId'],
    );
    protected readonly defaultTitle = 'Task timeline';
    protected override readonly details = 'timeline' as const;
}

export const WBS_TREE_WIDGET_KEY = 'BizAppsTasks.WbsTreeWidget';

/** Browse the task hierarchy of your active work or a selected project. */
@RegisterClass(BaseDashboardPart, WBS_TREE_WIDGET_KEY)
@Component({
    selector: 'bizapps-wbs-tree-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskWbsTreeComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <mjt-wbs-tree [Tasks]="data.Items" [ReadOnly]="true" (TaskClicked)="OpenTask($event.ID)" />
    ` + WIDGET_END,
})
export class WbsTreeWidgetPartComponent extends TaskViewPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        WBS_TREE_WIDGET_KEY, 'Work breakdown',
        'Browse the task hierarchy of your active work or a selected project.',
        'fa-solid fa-sitemap', true, ['rootTaskId'],
    );
    protected readonly defaultTitle = 'Work breakdown';
    protected override readonly scope = 'projects' as const;
}

export const TASK_OVERVIEW_WIDGET_KEY = 'BizAppsTasks.TaskOverviewWidget';

/** Review completion, in-progress and blocked counts and inspect the tasks behind each total. */
@RegisterClass(BaseDashboardPart, TASK_OVERVIEW_WIDGET_KEY)
@Component({
    selector: 'bizapps-task-overview-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskWbsSummaryStripComponent, TaskWbsTreeComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <mjt-wbs-summary-strip [Summary]="data.Summary" [ActiveFilterKey]="Active"
            (TileClicked)="Inspect(data.Items, $event)" />
        @if (Active) {
            <mjt-wbs-tree [Tasks]="Matching" [ShowToolbar]="false" [ReadOnly]="true"
                EmptyTitle="No tasks in this group" EmptyMessage="Select another total."
                (TaskClicked)="OpenTask($event.ID)" />
        }
    ` + WIDGET_END,
})
export class TaskOverviewWidgetPartComponent extends TaskViewPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        TASK_OVERVIEW_WIDGET_KEY, 'Task overview',
        'Review completion, in-progress and blocked counts and inspect the tasks behind each total.',
        'fa-solid fa-chart-pie', false, ['rootTaskId'],
    );
    protected readonly defaultTitle = 'Task overview';
    protected override readonly details = 'summary' as const;
    public Active: string | null = null;
    public Matching: TaskWidgetItem[] = [];

    public Inspect(items: TaskWidgetItem[], key: string): void {
        this.Active = this.Active === key ? null : key;
        this.Matching = items.filter(item => key === 'all' || item.Status.toLowerCase() === key.replace('-', ''));
    }

    public override async loadContent(): Promise<void> {
        this.Active = null;
        this.Matching = [];
        await super.loadContent();
    }
}

export const MILESTONES_WIDGET_KEY = 'BizAppsTasks.MilestonesWidget';

/** Scan your work or a selected project by due period with progress for each task. */
@RegisterClass(BaseDashboardPart, MILESTONES_WIDGET_KEY)
@Component({
    selector: 'bizapps-milestones-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, TaskMobileMilestoneStackComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <mjt-mobile-milestone-stack [Tasks]="data.Items" [ReadOnly]="true" (TaskClicked)="OpenTask($event)" />
    ` + WIDGET_END,
})
export class MilestonesWidgetPartComponent extends TaskViewPart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        MILESTONES_WIDGET_KEY, 'Milestones',
        'Scan your work or a selected project by due period with progress for each task.',
        'fa-solid fa-flag-checkered', false, ['rootTaskId'],
    );
    protected readonly defaultTitle = 'Milestones';
    protected override readonly scope = 'projects' as const;
    protected override readonly details = 'milestones' as const;
}
