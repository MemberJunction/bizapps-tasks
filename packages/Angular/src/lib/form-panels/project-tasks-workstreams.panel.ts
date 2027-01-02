import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    Input,
    OnChanges,
    OnDestroy,
    OnInit,
    SimpleChanges,
    inject,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Subscription } from 'rxjs';
import {
    CompositeKey,
    LogError,
    Metadata,
    type IEntityDataProvider,
    type IMetadataProvider,
} from '@memberjunction/core';
import { MJProjectEntity, UserInfoEngine } from '@memberjunction/core-entities';
import { RegisterClassEx, UUIDsEqual } from '@memberjunction/global';
import { BaseFormPanel, BaseFormsModule } from '@memberjunction/ng-base-forms';
import { MJButtonDirective, MJProgressBarComponent } from '@memberjunction/ng-ui-components';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJStatTileComponent,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import {
    EmptyProjectTasksRollup,
    FilterProjectWorkstreamItems,
    FormatTaskStatusLabel,
    IsProjectTaskOverdue,
    LoadProjectTasksAndWorkstreams,
    MJ_PROJECTS_ENTITY_NAME,
    TASKS_ENGINE_ENTITIES,
    TasksEngineBase,
    type ProjectTaskAssigneeSummary,
    type ProjectTasksFilterBucket,
    type ProjectTasksRollup,
    type ProjectWorkstreamItem,
} from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskTypeEntity,
} from '@mj-biz-apps/tasks-entities';
import { EnsureTasksEngineLoaded } from '../tasks-engine.helper';
import { ResolveTaskFormProvider } from './task-assignees.helper';
import {
    FormatTaskDate,
    TaskPriorityBadgeTone,
    TaskStatusBadgeTone,
    type FormPanelBadgeTone,
} from './task-form.helpers';

/** Canonical Form Contribution section key registered on `MJ: Projects`. */
export const PROJECT_TASKS_WORKSTREAMS_SECTION_KEY = 'tasks-workstreams';

/** Canonical ClassFactory registration key for the `MJ: Projects` Tasks & Workstreams tab. */
export const PROJECT_TASKS_WORKSTREAMS_PANEL_KEY = 'form-panel:MJ: Projects:tasks-workstreams';

/** `UserInfoEngine` preference key persisting the `Root Workstreams Only` filter toggle. */
export const PROJECT_TASKS_ROOTS_ONLY_SETTING_KEY = 'mj.tasks.projectPanel.rootsOnly.v1';

const MAX_VISIBLE_ASSIGNEE_CHIPS = 3;

function isEntityDataProvider(
    provider: IMetadataProvider | IEntityDataProvider | null | undefined,
): provider is IEntityDataProvider {
    return Boolean(provider && 'GetEntityObject' in provider && typeof provider.GetEntityObject === 'function');
}

/**
 * First-class MemberJunction Form Contribution tab on `MJ: Projects` (`slot: 'after-related'`).
 *
 * - Aggregates all Tasks linked to the Project via direct `Task.ProjectID` OR polymorphic
 *   `MJ: Project Record Links` (deduplicated, preserving link badges and pins).
 * - Displays execution KPIs, root workstream progress rollups, statuses, priorities, due dates,
 *   and assignees (obeying the 5-Rule BizApps Performance & Caching Standard).
 * - Provides a 1-click **"Add Task / Workstream"** inline quick-create composer that persists a
 *   new `MJ_BizApps_Tasks: Tasks` record directly linked via `Task.ProjectID`.
 * - 100% official MJ semantic `--mj-*` design tokens (zero hardcoded colors), `OnPush`,
 *   `UserInfoEngine` preference storage (zero `localStorage`), and `CanRead`/`CanCreate` gating.
 */
@RegisterClassEx(BaseFormPanel, {
    key: PROJECT_TASKS_WORKSTREAMS_PANEL_KEY,
    skipNullKeyWarning: true,
    metadata: {
        entity: MJ_PROJECTS_ENTITY_NAME,
        slot: 'after-related',
        sortKey: 100,
        relatedEntity: TASKS_ENGINE_ENTITIES.Tasks,
        relatedJoinField: 'ProjectID',
        contributionKey: PROJECT_TASKS_WORKSTREAMS_SECTION_KEY,
        sectionKey: PROJECT_TASKS_WORKSTREAMS_SECTION_KEY,
        inclusion: 'Primary',
        visibleWhen: 'saved',
        whenEmpty: 'show',
        count: false,
    },
})
@Component({
    selector: 'mjt-project-tasks-workstreams-panel',
    standalone: true,
    imports: [
        CommonModule,
        FormsModule,
        BaseFormsModule,
        MJButtonDirective,
        MJProgressBarComponent,
        MJSurfaceComponent,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJStatTileComponent,
        MJBadgeComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-collapsible-panel
            [SectionKey]="SectionKey"
            SectionName="Tasks & Workstreams"
            Icon="fa-solid fa-list-check"
            [Order]="DisplayOrder"
            [Form]="FormComponent"
            [FormContext]="FormContext"
            [DefaultExpanded]="true">
            <mj-surface class="mjt-proj-panel" Level="bare" [Frameless]="true" Padding="none">
                <!-- Header Toolbar -->
                <div class="mjt-proj-panel__bar">
                    <div class="mjt-proj-panel__heading">
                        <h3 class="mjt-proj-panel__title">
                            <i class="fa-solid fa-diagram-project" aria-hidden="true"></i>
                            Tasks &amp; Workstreams
                        </h3>
                        <p class="mjt-proj-panel__subtitle">
                            Direct workspace tasks and polymorphically linked workstreams for this project.
                        </p>
                    </div>
                    <div class="mjt-proj-panel__actions">
                        <button
                            type="button"
                            mjButton
                            variant="outline"
                            size="sm"
                            [disabled]="Loading"
                            (click)="RefreshTasks()"
                            aria-label="Refresh project tasks">
                            <i class="fa-solid fa-arrows-rotate" [class.fa-spin]="Loading" aria-hidden="true"></i>
                            <span>Refresh</span>
                        </button>
                        @if (CanCreateTasks && Record.IsSaved) {
                            <button
                                type="button"
                                mjButton
                                variant="primary"
                                size="sm"
                                data-testid="add-project-task-btn"
                                (click)="ToggleQuickAdd()">
                                <i class="fa-solid" [class.fa-plus]="!ShowQuickAdd" [class.fa-xmark]="ShowQuickAdd" aria-hidden="true"></i>
                                <span>{{ ShowQuickAdd ? 'Close' : 'Add Task / Workstream' }}</span>
                            </button>
                        }
                    </div>
                </div>

                <!-- 1-Click Inline Quick-Create Composer -->
                @if (ShowQuickAdd && CanCreateTasks && Record.IsSaved) {
                    <mj-card
                        class="mjt-proj-composer"
                        Level="elevated"
                        Elevation="sm"
                        Padding="md"
                        Gap="sm"
                        aria-label="Add Task or Workstream to Project">
                        <div mjCardHeader class="mjt-proj-composer__head">
                            <span class="mjt-proj-composer__label">
                                <i class="fa-solid fa-circle-plus" aria-hidden="true"></i>
                                New Task / Workstream linked to {{ Record.Name || 'Project' }}
                            </span>
                        </div>
                        <div mjCardBody class="mjt-proj-composer__body">
                            <div class="mjt-proj-composer__row">
                                <input
                                    type="text"
                                    class="mjt-proj-input mjt-proj-input--title"
                                    [(ngModel)]="NewTaskTitle"
                                    [disabled]="CreatingTask"
                                    data-testid="new-project-task-title"
                                    placeholder="Task or workstream title..."
                                    aria-label="Task or workstream title"
                                    (keydown.enter)="CreateTask()" />

                                @if (AvailableTaskTypes.length > 0) {
                                    <select
                                        class="mjt-proj-input"
                                        [(ngModel)]="NewTaskTypeID"
                                        [disabled]="CreatingTask"
                                        aria-label="Task type">
                                        @for (tt of AvailableTaskTypes; track tt.ID) {
                                            <option [value]="tt.ID">{{ tt.Name }}</option>
                                        }
                                    </select>
                                }

                                <select
                                    class="mjt-proj-input"
                                    [(ngModel)]="NewTaskPriority"
                                    [disabled]="CreatingTask"
                                    aria-label="Task priority">
                                    <option value="Low">Low</option>
                                    <option value="Medium">Medium</option>
                                    <option value="High">High</option>
                                    <option value="Critical">Critical</option>
                                </select>

                                <input
                                    type="date"
                                    class="mjt-proj-input"
                                    [(ngModel)]="NewTaskDueDate"
                                    [disabled]="CreatingTask"
                                    aria-label="Due date" />
                            </div>

                            @if (CreateError) {
                                <div class="mjt-proj-alert mjt-proj-alert--error" role="alert">
                                    <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i>
                                    <span>{{ CreateError }}</span>
                                </div>
                            }

                            <div class="mjt-proj-composer__footer">
                                <button
                                    type="button"
                                    mjButton
                                    variant="primary"
                                    size="sm"
                                    data-testid="confirm-add-project-task-btn"
                                    [disabled]="!CanSubmitQuickAdd"
                                    (click)="CreateTask()">
                                    <i class="fa-solid fa-check" aria-hidden="true"></i>
                                    <span>{{ CreatingTask ? 'Creating...' : 'Create' }}</span>
                                </button>
                                <button
                                    type="button"
                                    mjButton
                                    variant="outline"
                                    size="sm"
                                    [disabled]="CreatingTask"
                                    (click)="CancelQuickAdd()">
                                    Cancel
                                </button>
                            </div>
                        </div>
                    </mj-card>
                }

                <!-- Permission / Error / Loading / Data States -->
                @if (!CanReadTasks && !Loading) {
                    <div class="mjt-proj-empty" role="status">
                        <i class="fa-solid fa-lock mjt-proj-empty__icon" aria-hidden="true"></i>
                        <p class="mjt-proj-empty__title">Tasks access unavailable</p>
                        <p class="mjt-proj-empty__copy">
                            Your current role does not have read access to BizApps Tasks.
                        </p>
                    </div>
                } @else if (LoadError) {
                    <div class="mjt-proj-alert mjt-proj-alert--error" role="alert">
                        <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                        <span>{{ LoadError }}</span>
                    </div>
                } @else {
                    <!-- Summary KPI Strip -->
                    @if (Items.length > 0) {
                        <div class="mjt-proj-stats">
                            <mj-stat-tile
                                Label="Linked Tasks"
                                [Value]="Rollup.TotalTasks"
                                IconName="layers"
                                IconTone="info"
                                Tone="info"
                                Size="sm"
                                Level="elevated"
                                Elevation="none" />
                            <mj-stat-tile
                                Label="Root Workstreams"
                                [Value]="Rollup.RootWorkstreamCount"
                                IconName="activity"
                                IconTone="neutral"
                                Tone="neutral"
                                Size="sm"
                                Level="elevated"
                                Elevation="none" />
                            <mj-stat-tile
                                Label="Avg Progress"
                                [Value]="Rollup.AveragePercentComplete + '%'"
                                IconName="check"
                                [IconTone]="Rollup.AveragePercentComplete >= 80 ? 'success' : 'info'"
                                [Tone]="Rollup.AveragePercentComplete >= 80 ? 'success' : 'info'"
                                Size="sm"
                                Level="elevated"
                                Elevation="none" />
                            <mj-stat-tile
                                Label="Blocked / Overdue"
                                [Value]="Rollup.BlockedCount + ' / ' + Rollup.OverdueCount"
                                IconName="alert-triangle"
                                [IconTone]="Rollup.BlockedCount > 0 || Rollup.OverdueCount > 0 ? 'warning' : 'success'"
                                [Tone]="Rollup.BlockedCount > 0 || Rollup.OverdueCount > 0 ? 'warning' : 'neutral'"
                                Size="sm"
                                Level="elevated"
                                Elevation="none" />
                        </div>

                        <!-- Filter & Search Controls -->
                        <div class="mjt-proj-filters">
                            <div class="mjt-proj-pills" role="tablist" aria-label="Filter project tasks by status">
                                @for (tab of FilterTabs; track tab.key) {
                                    <button
                                        type="button"
                                        role="tab"
                                        class="mjt-proj-pill"
                                        [class.mjt-proj-pill--active]="ActiveFilter === tab.key"
                                        [attr.aria-selected]="ActiveFilter === tab.key"
                                        (click)="SetFilter(tab.key)">
                                        {{ tab.label }}
                                    </button>
                                }
                            </div>

                            <div class="mjt-proj-filters__right">
                                <button
                                    type="button"
                                    class="mjt-proj-toggle"
                                    [class.mjt-proj-toggle--active]="RootsOnly"
                                    [attr.aria-pressed]="RootsOnly"
                                    (click)="ToggleRootsOnly()">
                                    <i class="fa-solid fa-diagram-project" aria-hidden="true"></i>
                                    <span>Workstreams only</span>
                                </button>
                                <div class="mjt-proj-search">
                                    <i class="fa-solid fa-magnifying-glass mjt-proj-search__icon" aria-hidden="true"></i>
                                    <input
                                        type="search"
                                        class="mjt-proj-search__input"
                                        [(ngModel)]="SearchText"
                                        placeholder="Filter tasks or assignees..."
                                        aria-label="Filter project tasks" />
                                </div>
                            </div>
                        </div>
                    }

                    @if (Loading && Items.length === 0) {
                        <div class="mjt-proj-loading" role="status">
                            <i class="fa-solid fa-spinner fa-spin" aria-hidden="true"></i>
                            <span>Loading tasks &amp; workstreams...</span>
                        </div>
                    } @else if (Items.length === 0) {
                        <div class="mjt-proj-empty">
                            <i class="fa-solid fa-list-check mjt-proj-empty__icon" aria-hidden="true"></i>
                            <p class="mjt-proj-empty__title">No tasks or workstreams linked yet</p>
                            <p class="mjt-proj-empty__copy">
                                Add a root workstream or task directly to this project, or link existing tasks via Project Record Links.
                            </p>
                            @if (CanCreateTasks && Record.IsSaved && !ShowQuickAdd) {
                                <button
                                    type="button"
                                    mjButton
                                    variant="primary"
                                    size="sm"
                                    (click)="OpenQuickAdd()">
                                    <i class="fa-solid fa-plus" aria-hidden="true"></i>
                                    <span>Add Task / Workstream</span>
                                </button>
                            }
                        </div>
                    } @else if (FilteredItems.length === 0) {
                        <div class="mjt-proj-empty mjt-proj-empty--compact">
                            <p class="mjt-proj-empty__copy">No tasks match the current filter.</p>
                        </div>
                    } @else {
                        <div class="mjt-proj-list" role="list" aria-label="Project tasks and workstreams">
                            @if (IsTruncated) {
                                <div class="mjt-proj-alert mjt-proj-alert--info" role="status">
                                    <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                                    <span>Showing the first {{ Items.length }} linked tasks. Open the Tasks app to browse all items.</span>
                                </div>
                            }
                            @for (item of FilteredItems; track item.TaskID) {
                                <div
                                    class="mjt-proj-row"
                                    role="listitem"
                                    [class.mjt-proj-row--done]="item.Status === 'Completed'"
                                    [class.mjt-proj-row--blocked]="item.Status === 'Blocked'">
                                    <div class="mjt-proj-row__main">
                                        <div class="mjt-proj-row__title-line">
                                            <i
                                                class="fa-solid mjt-proj-row__icon"
                                                [class.fa-diagram-project]="item.IsRootWorkstream && item.ChildCount > 0"
                                                [class.fa-list-check]="!(item.IsRootWorkstream && item.ChildCount > 0)"
                                                aria-hidden="true"></i>

                                            <button
                                                type="button"
                                                class="mjt-proj-row__link"
                                                (click)="OpenTask(item.TaskID)">
                                                {{ item.Name }}
                                            </button>

                                            @if (item.IsPinned) {
                                                <i
                                                    class="fa-solid fa-thumbtack mjt-proj-row__pin"
                                                    title="Pinned to project"
                                                    aria-label="Pinned to project"></i>
                                            }

                                            <mj-badge
                                                [Tone]="StatusTone(item.Status)"
                                                Variant="subtle"
                                                Size="xs"
                                                [Pill]="true">
                                                {{ StatusLabel(item.Status) }}
                                            </mj-badge>

                                            <mj-badge
                                                [Tone]="PriorityTone(item.Priority)"
                                                Variant="subtle"
                                                Size="xs"
                                                [Pill]="true">
                                                {{ item.Priority }}
                                            </mj-badge>

                                            @if (item.TypeName) {
                                                <mj-badge Tone="neutral" Variant="outline" Size="xs" [Pill]="true">
                                                    {{ item.TypeName }}
                                                </mj-badge>
                                            }

                                            @if (item.LinkSource === 'record-link') {
                                                <mj-badge Tone="info" Variant="outline" Size="xs" [Pill]="true">
                                                    {{ item.LinkTypeName || 'Record Link' }}
                                                </mj-badge>
                                            }
                                        </div>

                                        <div class="mjt-proj-row__meta">
                                            <!-- Due Date -->
                                            <span
                                                class="mjt-proj-meta-item"
                                                [class.mjt-proj-meta-item--overdue]="IsOverdue(item)">
                                                <i class="fa-regular fa-calendar" aria-hidden="true"></i>
                                                <span>{{ item.DueAt ? 'Due ' + FormatDate(item.DueAt) : 'No due date' }}</span>
                                            </span>

                                            <!-- Subtask rollup count -->
                                            @if (item.TotalSubtreeCount > 0 || item.ChildCount > 0) {
                                                <span class="mjt-proj-meta-item">
                                                    <i class="fa-solid fa-sitemap" aria-hidden="true"></i>
                                                    <span>
                                                        @if (item.TotalSubtreeCount > 0) {
                                                            {{ item.CompletedChildCount }}/{{ item.TotalSubtreeCount }} subtasks
                                                        } @else {
                                                            {{ item.ChildCount }} subtasks
                                                        }
                                                    </span>
                                                </span>
                                            }

                                            <!-- Assignees -->
                                            <span class="mjt-proj-assignees">
                                                @if (item.Assignees.length > 0) {
                                                    @for (assignee of VisibleAssignees(item); track assignee.AssignmentID) {
                                                        <button
                                                            type="button"
                                                            class="mjt-proj-assignee-chip"
                                                            (click)="OpenAssignee(assignee)">
                                                            <i
                                                                class="fa-solid"
                                                                [class.fa-users]="assignee.IsRole"
                                                                [class.fa-user]="!assignee.IsRole"
                                                                aria-hidden="true"></i>
                                                            <span>{{ assignee.DisplayName }}</span>
                                                        </button>
                                                    }
                                                    @if (OverflowAssigneeCount(item) > 0) {
                                                        <span class="mjt-proj-assignee-more">
                                                            +{{ OverflowAssigneeCount(item) }}
                                                        </span>
                                                    }
                                                } @else {
                                                    <span class="mjt-proj-unassigned">Unassigned</span>
                                                }
                                            </span>
                                        </div>
                                    </div>

                                    <!-- Progress Bar Column -->
                                    <div class="mjt-proj-row__progress" [attr.aria-label]="'Progress ' + item.RollupPercentComplete + '%'">
                                        <div class="mjt-proj-progress-head">
                                            <span class="mjt-proj-progress-pct">{{ item.RollupPercentComplete }}%</span>
                                        </div>
                                        <mj-progress-bar [Value]="item.RollupPercentComplete" Size="sm"></mj-progress-bar>
                                    </div>
                                </div>
                            }
                        </div>
                    }
                }
            </mj-surface>
        </mj-collapsible-panel>
    `,
    styles: [`
        :host {
            display: block;
        }

        .mjt-proj-panel {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-4);
            color: var(--mj-text-primary);
            font-family: var(--mj-font-family);
        }

        .mjt-proj-panel__bar {
            display: flex;
            align-items: flex-start;
            justify-content: space-between;
            gap: var(--mj-space-3);
            flex-wrap: wrap;
        }

        .mjt-proj-panel__heading {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-1);
            min-width: 0;
        }

        .mjt-proj-panel__title {
            margin: 0;
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-2);
            font-size: var(--mj-text-base);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
        }

        .mjt-proj-panel__subtitle {
            margin: 0;
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
        }

        .mjt-proj-panel__actions {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-2);
            flex-wrap: wrap;
        }

        .mjt-proj-composer__head {
            display: flex;
            align-items: center;
            justify-content: space-between;
        }

        .mjt-proj-composer__label {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-2);
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
        }

        .mjt-proj-composer__body {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-3);
        }

        .mjt-proj-composer__row {
            display: grid;
            grid-template-columns: minmax(220px, 2fr) repeat(3, minmax(120px, 1fr));
            gap: var(--mj-space-2);
        }

        @media (max-width: 760px) {
            .mjt-proj-composer__row {
                grid-template-columns: 1fr;
            }
        }

        .mjt-proj-input {
            width: 100%;
            box-sizing: border-box;
            padding: var(--mj-space-2) var(--mj-space-3);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-sm);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-sm);
        }

        .mjt-proj-input:focus {
            outline: none;
            border-color: var(--mj-border-focus);
        }

        .mjt-proj-composer__footer {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2);
        }

        .mjt-proj-stats {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
            gap: var(--mj-space-3);
        }

        .mjt-proj-filters {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-3);
            flex-wrap: wrap;
        }

        .mjt-proj-pills {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
            padding: var(--mj-space-1);
            border-radius: var(--mj-radius-md);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle);
        }

        .mjt-proj-pill {
            border: none;
            background: transparent;
            color: var(--mj-text-secondary);
            padding: var(--mj-space-1) var(--mj-space-3);
            border-radius: var(--mj-radius-sm);
            font-family: inherit;
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-medium);
            cursor: pointer;
            transition: background var(--mj-transition-fast), color var(--mj-transition-fast);
        }

        .mjt-proj-pill:hover {
            color: var(--mj-text-primary);
            background: var(--mj-bg-surface-hover);
        }

        .mjt-proj-pill--active {
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-weight: var(--mj-font-semibold);
        }

        .mjt-proj-filters__right {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-2);
            flex-wrap: wrap;
        }

        .mjt-proj-toggle {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1-5);
            padding: var(--mj-space-1-5) var(--mj-space-3);
            border-radius: var(--mj-radius-sm);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-secondary);
            font-family: inherit;
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-medium);
            cursor: pointer;
        }

        .mjt-proj-toggle:hover {
            color: var(--mj-text-primary);
            background: var(--mj-bg-surface-hover);
        }

        .mjt-proj-toggle--active {
            border-color: var(--mj-brand-primary);
            background: var(--mj-status-info-bg);
            color: var(--mj-status-info-text);
        }

        .mjt-proj-search {
            position: relative;
            display: inline-flex;
            align-items: center;
        }

        .mjt-proj-search__icon {
            position: absolute;
            left: var(--mj-space-2-5);
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
            pointer-events: none;
        }

        .mjt-proj-search__input {
            padding: var(--mj-space-1-5) var(--mj-space-3) var(--mj-space-1-5) var(--mj-space-7);
            border-radius: var(--mj-radius-sm);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-xs);
            min-width: 200px;
        }

        .mjt-proj-search__input:focus {
            outline: none;
            border-color: var(--mj-border-focus);
        }

        .mjt-proj-list {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2);
        }

        .mjt-proj-row {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-4);
            padding: var(--mj-space-3) var(--mj-space-4);
            border-radius: var(--mj-radius-md);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface-card);
            transition: border-color var(--mj-transition-fast), background var(--mj-transition-fast);
        }

        .mjt-proj-row:hover {
            border-color: var(--mj-border-strong);
            background: var(--mj-bg-surface-hover);
        }

        .mjt-proj-row--done {
            opacity: 0.82;
        }

        .mjt-proj-row--blocked {
            border-color: var(--mj-status-error-border);
        }

        .mjt-proj-row__main {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2);
            min-width: 0;
            flex: 1;
        }

        .mjt-proj-row__title-line {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2);
            flex-wrap: wrap;
        }

        .mjt-proj-row__icon {
            font-size: var(--mj-text-sm);
            color: var(--mj-brand-primary);
            flex-shrink: 0;
        }

        .mjt-proj-row__link {
            border: none;
            background: transparent;
            padding: 0;
            color: var(--mj-text-link);
            font-family: inherit;
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            cursor: pointer;
            text-align: left;
        }

        .mjt-proj-row__link:hover {
            color: var(--mj-text-link-hover);
            text-decoration: underline;
        }

        .mjt-proj-row__pin {
            font-size: var(--mj-text-xs);
            color: var(--mj-status-warning-text);
        }

        .mjt-proj-row__meta {
            display: flex;
            align-items: center;
            gap: var(--mj-space-3);
            flex-wrap: wrap;
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
        }

        .mjt-proj-meta-item {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
        }

        .mjt-proj-meta-item--overdue {
            color: var(--mj-status-error-text);
            font-weight: var(--mj-font-semibold);
        }

        .mjt-proj-assignees {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1-5);
            flex-wrap: wrap;
        }

        .mjt-proj-assignee-chip {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
            padding: var(--mj-space-0-5) var(--mj-space-2);
            border-radius: var(--mj-radius-pill);
            border: 1px solid var(--mj-border-subtle);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-secondary);
            font-family: inherit;
            font-size: var(--mj-text-xs);
            cursor: pointer;
        }

        .mjt-proj-assignee-chip:hover {
            border-color: var(--mj-brand-primary);
            color: var(--mj-text-link);
        }

        .mjt-proj-assignee-more {
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
            font-weight: var(--mj-font-medium);
        }

        .mjt-proj-unassigned {
            color: var(--mj-text-disabled);
            font-style: italic;
        }

        .mjt-proj-row__progress {
            width: 120px;
            flex-shrink: 0;
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-1);
        }

        .mjt-proj-progress-head {
            display: flex;
            justify-content: flex-end;
        }

        .mjt-proj-progress-pct {
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-secondary);
        }

        .mjt-proj-loading,
        .mjt-proj-empty {
            display: flex;
            flex-direction: column;
            align-items: center;
            justify-content: center;
            gap: var(--mj-space-2);
            padding: var(--mj-space-8) var(--mj-space-4);
            border-radius: var(--mj-radius-md);
            border: 1px dashed var(--mj-border-default);
            background: var(--mj-bg-surface-sunken);
            text-align: center;
            color: var(--mj-text-muted);
        }

        .mjt-proj-empty--compact {
            padding: var(--mj-space-5) var(--mj-space-4);
        }

        .mjt-proj-empty__icon {
            font-size: var(--mj-text-xl);
            color: var(--mj-text-muted);
        }

        .mjt-proj-empty__title {
            margin: 0;
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
        }

        .mjt-proj-empty__copy {
            margin: 0;
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
            max-width: 440px;
        }

        .mjt-proj-alert {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2);
            padding: var(--mj-space-2-5) var(--mj-space-3);
            border-radius: var(--mj-radius-sm);
            font-size: var(--mj-text-xs);
        }

        .mjt-proj-alert--error {
            background: var(--mj-status-error-bg);
            border: 1px solid var(--mj-status-error-border);
            color: var(--mj-status-error-text);
        }

        .mjt-proj-alert--info {
            background: var(--mj-status-info-bg);
            border: 1px solid var(--mj-status-info-border);
            color: var(--mj-status-info-text);
        }
    `],
})
export class ProjectTasksWorkstreamsPanel
    extends BaseFormPanel<MJProjectEntity>
    implements OnInit, OnChanges, OnDestroy
{
    private readonly cdr = inject(ChangeDetectorRef);

    /** Optional metadata/data provider override for multi-provider and impersonation hosts. */
    @Input() public Provider: IMetadataProvider | null = null;

    public readonly SectionKey = PROJECT_TASKS_WORKSTREAMS_SECTION_KEY;
    public readonly FilterTabs: ReadonlyArray<{ key: ProjectTasksFilterBucket; label: string }> = [
        { key: 'all', label: 'All' },
        { key: 'active', label: 'Active' },
        { key: 'blocked', label: 'Blocked' },
        { key: 'completed', label: 'Completed' },
    ];

    public Loading = false;
    public CanReadTasks = true;
    public CanCreateTasks = false;
    public IsTruncated = false;
    public LoadError: string | null = null;
    public Items: readonly ProjectWorkstreamItem[] = [];
    public Rollup: ProjectTasksRollup = EmptyProjectTasksRollup();

    public ActiveFilter: ProjectTasksFilterBucket = 'all';
    public RootsOnly = false;
    public SearchText = '';

    // 1-click inline Quick-Add state
    public ShowQuickAdd = false;
    public AvailableTaskTypes: readonly mjBizAppsTasksTaskTypeEntity[] = [];
    public NewTaskTitle = '';
    public NewTaskTypeID = '';
    public NewTaskPriority: mjBizAppsTasksTaskEntity['Priority'] = 'Medium';
    public NewTaskDueDate = '';
    public CreatingTask = false;
    public CreateError: string | null = null;

    private initialized = false;
    private loadedProjectId: string | null = null;
    private loadSeq = 0;
    private recordSavedSub: Subscription | null = null;

    public get ProviderToUse(): IMetadataProvider {
        return ResolveTaskFormProvider(
            this.Provider,
            this.FormComponent?.ProviderToUse,
            this.Record?.ProviderToUse,
        );
    }

    public get FilteredItems(): readonly ProjectWorkstreamItem[] {
        return FilterProjectWorkstreamItems(
            this.Items,
            this.ActiveFilter,
            this.SearchText,
            this.RootsOnly,
        );
    }

    public get CanSubmitQuickAdd(): boolean {
        return (
            !this.CreatingTask &&
            this.NewTaskTitle.trim().length > 0 &&
            (this.AvailableTaskTypes.length === 0 || this.NewTaskTypeID.length > 0)
        );
    }

    public ngOnInit(): void {
        this.initialized = true;
        const storedRootsOnly = UserInfoEngine.Instance.GetSetting(PROJECT_TASKS_ROOTS_ONLY_SETTING_KEY);
        if (storedRootsOnly) {
            try {
                this.RootsOnly = JSON.parse(storedRootsOnly) === true;
            } catch {
                this.RootsOnly = false;
            }
        }
        this.bindRecordSaved();
        void this.RefreshTasks();
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) return;
        if (changes['FormComponent']) {
            this.bindRecordSaved();
        }
        const currentId = this.Record?.ID ?? null;
        const idChanged =
            changes['Record'] &&
            !(
                currentId &&
                this.loadedProjectId &&
                UUIDsEqual(currentId, this.loadedProjectId)
            );
        if (idChanged || changes['Provider'] || changes['FormComponent']) {
            void this.RefreshTasks();
        }
    }

    public override OnRecordRefreshed(_record: MJProjectEntity): void {
        void this.RefreshTasks();
    }

    public ngOnDestroy(): void {
        this.recordSavedSub?.unsubscribe();
        this.recordSavedSub = null;
    }

    private bindRecordSaved(): void {
        this.recordSavedSub?.unsubscribe();
        this.recordSavedSub = null;
        const emitter = this.FormComponent?.RecordSaved;
        if (emitter && typeof emitter.subscribe === 'function') {
            this.recordSavedSub = emitter.subscribe(() => {
                void this.RefreshTasks();
            });
        }
    }

    public async RefreshTasks(): Promise<void> {
        const seq = ++this.loadSeq;
        if (!this.Record?.IsSaved || !this.Record.ID) {
            this.loadedProjectId = null;
            this.Items = [];
            this.IsTruncated = false;
            this.Rollup = EmptyProjectTasksRollup();
            this.LoadError = null;
            this.Loading = false;
            this.FormComponent?.SetSectionRowCount?.(this.SectionKey, 0);
            this.cdr.markForCheck();
            return;
        }

        const projectId = this.Record.ID;
        const provider = this.ProviderToUse;
        this.loadedProjectId = projectId;
        this.Loading = true;
        this.LoadError = null;
        this.cdr.markForCheck();

        try {
            const [result, engine] = await Promise.all([
                LoadProjectTasksAndWorkstreams(projectId, provider, provider.CurrentUser),
                EnsureTasksEngineLoaded(provider).catch(() => TasksEngineBase.Instance),
            ]);
            if (seq !== this.loadSeq) return;

            this.CanReadTasks = result.CanReadTasks;
            this.CanCreateTasks = result.CanCreateTasks;
            this.AvailableTaskTypes = engine.TaskTypes.filter((t) => t.IsActive !== false);
            if (!this.NewTaskTypeID && this.AvailableTaskTypes.length > 0) {
                this.NewTaskTypeID = this.pickDefaultTaskTypeId(this.AvailableTaskTypes);
            }

            if (result.Success) {
                this.Items = result.Items;
                this.IsTruncated = result.IsTruncated;
                this.Rollup = result.Rollup;
                this.LoadError = null;
                this.FormComponent?.SetSectionRowCount?.(this.SectionKey, result.Items.length);
            } else {
                this.IsTruncated = false;
                this.LoadError = result.ErrorMessage || 'Failed to load project tasks.';
            }
        } catch (err) {
            if (seq !== this.loadSeq) return;
            const msg = err instanceof Error ? err.message : 'Failed to load project tasks.';
            LogError(err);
            this.LoadError = msg;
        } finally {
            if (seq === this.loadSeq) {
                this.Loading = false;
                this.cdr.markForCheck();
            }
        }
    }

    public SetFilter(bucket: ProjectTasksFilterBucket): void {
        this.ActiveFilter = bucket;
        this.cdr.markForCheck();
    }

    public ToggleRootsOnly(): void {
        this.RootsOnly = !this.RootsOnly;
        UserInfoEngine.Instance.SetSettingDebounced(
            PROJECT_TASKS_ROOTS_ONLY_SETTING_KEY,
            JSON.stringify(this.RootsOnly),
        );
        this.cdr.markForCheck();
    }

    public OpenQuickAdd(): void {
        this.ShowQuickAdd = true;
        this.CreateError = null;
        if (!this.NewTaskTypeID && this.AvailableTaskTypes.length > 0) {
            this.NewTaskTypeID = this.pickDefaultTaskTypeId(this.AvailableTaskTypes);
        }
        this.cdr.markForCheck();
    }

    public ToggleQuickAdd(): void {
        if (this.ShowQuickAdd) {
            this.CancelQuickAdd();
        } else {
            this.OpenQuickAdd();
        }
    }

    public CancelQuickAdd(): void {
        this.ShowQuickAdd = false;
        this.CreateError = null;
        this.NewTaskTitle = '';
        this.NewTaskDueDate = '';
        this.NewTaskPriority = 'Medium';
        this.cdr.markForCheck();
    }

    public async CreateTask(): Promise<void> {
        const title = this.NewTaskTitle.trim();
        if (!this.Record?.IsSaved || !this.Record.ID || !title || this.CreatingTask) {
            return;
        }
        this.CreatingTask = true;
        this.CreateError = null;
        this.cdr.markForCheck();

        try {
            const mdProvider = this.ProviderToUse;
            const engine = await EnsureTasksEngineLoaded(mdProvider);
            const activeTypes = engine.TaskTypes.filter((t) => t.IsActive !== false);
            const typeId = this.NewTaskTypeID || this.pickDefaultTaskTypeId(activeTypes);
            if (!typeId) {
                this.CreateError = 'No active Task Type is configured in BizApps Tasks.';
                return;
            }

            const dataProvider = isEntityDataProvider(mdProvider) ? mdProvider : Metadata.Provider;
            const task = await dataProvider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                TASKS_ENGINE_ENTITIES.Tasks,
                mdProvider.CurrentUser,
            );
            task.NewRecord();
            task.Name = title;
            task.TypeID = typeId;
            task.Status = 'Open';
            task.Priority = this.NewTaskPriority;
            task.ProjectID = this.Record.ID;
            if (this.NewTaskDueDate) {
                const parsedDue = new Date(`${this.NewTaskDueDate}T00:00:00`);
                if (!Number.isNaN(parsedDue.getTime())) {
                    task.DueAt = parsedDue;
                }
            }

            const saved = await task.Save();
            if (!saved) {
                this.CreateError =
                    task.LatestResult?.CompleteMessage || 'Could not create task for this project.';
                return;
            }

            this.NewTaskTitle = '';
            this.NewTaskDueDate = '';
            this.NewTaskPriority = 'Medium';
            this.ShowQuickAdd = false;
            await this.RefreshTasks();
        } catch (err) {
            LogError(err);
            this.CreateError = err instanceof Error ? err.message : 'Could not create task.';
        } finally {
            this.CreatingTask = false;
            this.cdr.markForCheck();
        }
    }

    public OpenTask(taskId: string): void {
        this.FormComponent?.OnFormNavigate({
            Kind: 'record',
            EntityName: TASKS_ENGINE_ENTITIES.Tasks,
            PrimaryKey: CompositeKey.FromID(taskId),
        });
    }

    public OpenAssignee(assignee: ProjectTaskAssigneeSummary): void {
        this.FormComponent?.OnFormNavigate({
            Kind: 'record',
            EntityName: assignee.AssigneeEntityName,
            PrimaryKey: CompositeKey.FromID(assignee.AssigneeRecordID),
        });
    }

    public VisibleAssignees(item: ProjectWorkstreamItem): readonly ProjectTaskAssigneeSummary[] {
        return item.Assignees.slice(0, MAX_VISIBLE_ASSIGNEE_CHIPS);
    }

    public OverflowAssigneeCount(item: ProjectWorkstreamItem): number {
        return Math.max(0, item.Assignees.length - MAX_VISIBLE_ASSIGNEE_CHIPS);
    }

    public StatusLabel(status: mjBizAppsTasksTaskEntity['Status']): string {
        return FormatTaskStatusLabel(status);
    }

    public StatusTone(status: mjBizAppsTasksTaskEntity['Status']): FormPanelBadgeTone {
        return TaskStatusBadgeTone(status);
    }

    public PriorityTone(priority: mjBizAppsTasksTaskEntity['Priority']): FormPanelBadgeTone {
        return TaskPriorityBadgeTone(priority);
    }

    public FormatDate(iso: string | null): string {
        return FormatTaskDate(iso);
    }

    public IsOverdue(item: ProjectWorkstreamItem): boolean {
        return IsProjectTaskOverdue(item);
    }

    private pickDefaultTaskTypeId(types: readonly mjBizAppsTasksTaskTypeEntity[]): string {
        if (types.length === 0) return '';
        const preferred =
            types.find((t) => (t.Code ?? '').toUpperCase() === 'TASK') ??
            types.find((t) => (t.Code ?? '').toUpperCase() === 'GENERAL') ??
            types.find((t) => (t.Code ?? '').toUpperCase() === 'WORKSTREAM') ??
            types.find((t) => (t.Code ?? '').toUpperCase() === 'PROJECT') ??
            types[0];
        return preferred?.ID ?? '';
    }
}
