import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ContentChild,
    EventEmitter,
    Input,
    OnChanges,
    OnDestroy,
    OnInit,
    Output,
    SimpleChanges,
    TemplateRef,
    inject,
} from '@angular/core';
import { NgTemplateOutlet } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { CompositeKey, Metadata, RunView, type IMetadataProvider, type IRunViewProvider } from '@memberjunction/core';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import {
    MjKanbanBoardComponent,
    type KanbanAfterCardMoveEvent,
    type KanbanBeforeCardMoveEvent,
    type KanbanCardData,
    type KanbanCardMovedEvent,
    type KanbanColumnDef,
    type KanbanColumnSummary,
    type KanbanSwimlaneDefinition,
} from '@memberjunction/ng-kanban';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import {
    FormatDurationMinutes,
    MatchesAssigneeFilter,
    MatchesDueDateFilter,
    TasksEngineBase,
    type TaskAssigneeFilterRef,
    type TaskBadgeDescriptor,
    type TaskDueDateFilterKey,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import type {
    TaskPriorityValue,
    TaskStatusValue,
    TaskWidgetItem,
    TaskWidgetTypeStatus,
} from '@mj-biz-apps/tasks-ng-widgets';
import { CurrentUserRoleIDs, RoleAssigneeName } from '../../role-assignees';
import { EnsureTasksEngineLoaded, MapTaskTypeStatusesToWidget } from '../../tasks-engine.helper';
import {
    FilterTasksByPendingSuggestions,
    FormatPendingSuggestionTooltip,
    TaskFieldSuggestionsHelper,
    type TaskPendingSuggestionsSummary,
} from '../../task-field-suggestions.helper';
import { TASKS_USER_PREF_KEYS } from '../../preferences/tasks-user-preferences';
import { TasksUserPreferencesService } from '../../preferences/tasks-user-preferences.service';

export type KanbanGroupByMode = 'status' | 'workflow' | 'priority' | 'assignee' | 'organization';
export type KanbanSwimlaneMode = 'none' | 'organization' | 'assignee' | 'priority';

const KANBAN_GROUP_SETTING = TASKS_USER_PREF_KEYS.KanbanGroupBy;

export class BeforeKanbanStatusChangeEvent {
    Cancel = false;
    constructor(
        public TaskID: string,
        public OldStatus: string,
        public NewStatus: string,
        public Card?: KanbanCardData<KanbanTaskData>,
    ) {}
}

export interface TaskKanbanControlledItem extends TaskWidgetItem {
    LoggedMinutes?: number | null;
    PendingSuggestionCount?: number;
    PendingSuggestionFields?: string[];
    PendingSuggestionTooltip?: string;
}

export interface KanbanTaskMutatedEvent {
    TaskID: string;
    Status?: TaskStatusValue;
    Priority?: TaskPriorityValue;
    TaskTypeStatusID?: string | null;
    TaskTypeStatusName?: string | null;
    PercentComplete?: number;
}

export interface KanbanQuickAddTaskEvent {
    Title: string;
    ColumnKey: string;
    SwimlaneKey?: string;
    Status: TaskStatusValue;
    Priority: TaskPriorityValue;
    TaskTypeStatusID?: string | null;
}

export interface KanbanTaskData {
    ID: string;
    Name: string;
    Description: string | null;
    Status: TaskStatusValue;
    Priority: TaskPriorityValue;
    DueAt: string | null;
    PercentComplete: number | null;
    HoursEstimated: number | null;
    LoggedMinutes?: number | null;
    ParentID: string | null;
    TypeID?: string;
    Type?: string | null;
    TaskTypeStatusID?: string | null;
    TaskTypeStatus?: string | null;
    OrganizationID?: string | null;
    Organization?: string | null;
    PendingSuggestionCount?: number;
    PendingSuggestionFields?: string[];
    PendingSuggestionTooltip?: string;
}

export interface AfterKanbanStatusChangeEvent {
    TaskID: string;
    NewStatus: string;
    Card?: KanbanCardData<KanbanTaskData>;
}

export interface TaskClickRow {
    ID: string;
    Name: string;
}

export interface KanbanCardBadgeContext {  // case-violation-ok-legacy-back-compat: Published exported type contract — preserved for zero-breakage rollout
    $implicit: KanbanCardData<KanbanTaskData>;
    card: KanbanCardData<KanbanTaskData>;
    taskId: string;
}

const PRIORITY_COLORS: Record<string, string> = {
    Critical: 'var(--mj-status-error)',
    High: 'var(--mj-status-warning)',
    Medium: 'var(--mj-status-info)',
    Low: 'var(--mj-status-success)',
};

const PRIORITY_BADGE_COLORS: Record<string, string> = {
    Critical: 'var(--mj-status-error)',
    High: 'var(--mj-status-warning)',
    Medium: 'var(--mj-status-info)',
    Low: 'var(--mj-status-success)',
};

const MACRO_COLUMNS: KanbanColumnDef[] = [
    { Key: 'Open', Label: 'Open', Color: 'var(--mj-text-muted)', HollowDot: true },
    { Key: 'InProgress', Label: 'In Progress', Color: 'var(--mj-brand-primary)' },
    { Key: 'Blocked', Label: 'Blocked', Color: 'var(--mj-status-error)' },
    { Key: 'Completed', Label: 'Completed', Color: 'var(--mj-status-success)' },
];

const PRIORITY_COLUMNS: KanbanColumnDef[] = [
    { Key: 'Critical', Label: 'Critical', Color: 'var(--mj-status-error)' },
    { Key: 'High', Label: 'High', Color: 'var(--mj-status-warning)' },
    { Key: 'Medium', Label: 'Medium', Color: 'var(--mj-status-info)' },
    { Key: 'Low', Label: 'Low', Color: 'var(--mj-status-success)' },
];

/**
 * 5-Mode Task Kanban Board powered by the unified L1 `<mj-kanban-board>` widget.
 *
 * Supplies task-specific `#cardTemplate`, `#columnHeaderTemplate`, and `#columnFooterTemplate`
 * slots while inheriting calm-surface columns, 8px stage dots, horizontal swimlanes
 * (Organization / Assignee / Priority), WIP limit alerts, 44px collapsed rails, multi-select
 * + Shift+click range selection, keyboard column moves, inline quick-add, and optimistic
 * drag-and-drop updates with instant rollback on persistence failure.
 */
@Component({
    selector: 'bizapps-task-kanban',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [FormsModule, NgTemplateOutlet, MjKanbanBoardComponent, MJButtonDirective],
    template: `
        <div class="mjt-kb-wrap" [class.has-selection]="SelectedIDs.length > 0">
            @if (ShowGroupByBar) {
                <div class="mjt-kb-bar">
                    <div class="mjt-kb-group-ctl">
                        <label class="mjt-kb-label" for="mjtKbGroup">
                            <i class="fa-solid fa-layer-group" aria-hidden="true"></i> Group by
                        </label>
                        <select
                            id="mjtKbGroup"
                            class="mjt-kb-select"
                            [(ngModel)]="GroupBy"
                            (ngModelChange)="onGroupByChange($event)">
                            <option value="status">Macro Status</option>
                            @if (workflowStatuses.length > 0) {
                                <option value="workflow">Workflow Stages (TaskTypeStatus)</option>
                            }
                            <option value="priority">Priority</option>
                            <option value="assignee">Assignee</option>
                            <option value="organization">Organization / Company</option>
                        </select>

                        <label class="mjt-kb-label" for="mjtKbSwimlane">
                            <i class="fa-solid fa-bars-staggered" aria-hidden="true"></i> Swimlanes
                        </label>
                        <select
                            id="mjtKbSwimlane"
                            class="mjt-kb-select"
                            [(ngModel)]="SwimlaneBy"
                            (ngModelChange)="OnSwimlaneByChange($event)">
                            <option value="none">None</option>
                            @if (GroupBy !== 'organization') {
                                <option value="organization">Organization</option>
                            }
                            @if (GroupBy !== 'assignee') {
                                <option value="assignee">Assignee</option>
                            }
                            @if (GroupBy !== 'priority') {
                                <option value="priority">Priority</option>
                            }
                        </select>

                        @if (EnableBulkSelect && !ReadOnly && cards.length > 0) {
                            <label class="mjt-kb-select-all">
                                <input
                                    type="checkbox"
                                    [checked]="AllVisibleSelected"
                                    [indeterminate]="SelectedIDs.length > 0 && !AllVisibleSelected"
                                    (change)="ToggleSelectAllVisible()" />
                                <span>{{ SelectedIDs.length > 0 ? SelectedIDs.length + ' selected' : 'Select cards' }}</span>
                            </label>
                        }
                    </div>

                    <div class="mjt-kb-bar-right">
                        @if (TotalPendingSuggestions > 0) {
                            <span class="mjt-kb-ai-pill">
                                <i class="fa-solid fa-wand-magic-sparkles" aria-hidden="true"></i>
                                {{ TotalPendingSuggestions }} AI {{ TotalPendingSuggestions === 1 ? 'Suggestion' : 'Suggestions' }}
                            </span>
                        }
                        <span class="mjt-kb-hint">
                            @if (GroupBy === 'workflow') {
                                Drag cards between stages to update both TaskTypeStatus and Macro Status
                            } @else if (GroupBy === 'priority') {
                                Drag cards across lanes to reprioritize
                            } @else if (GroupBy === 'assignee') {
                                Grouped by primary assignee (drag disabled in assignee view)
                            } @else if (GroupBy === 'organization') {
                                Grouped by Organization / Company (drag disabled in organization view)
                            } @else {
                                Drag cards across columns to update task status
                            }
                        </span>
                    </div>
                </div>
            }

            @if (moveError) {
                <div class="mjt-kb-error" role="alert">
                    <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i>
                    <span>{{ moveError }}</span>
                    <button
                        mjButton
                        type="button"
                        Variant="icon"
                        Size="sm"
                        AriaLabel="Dismiss error"
                        (click)="DismissMoveError()">
                        <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                    </button>
                </div>
            }

            <mj-kanban-board
                [Columns]="columns"
                [Cards]="cards"
                [Swimlanes]="swimlanes"
                [ReadOnly]="!CanDrag"
                [EnableSelection]="EnableBulkSelect && !ReadOnly"
                [SelectedIDs]="SelectedIDs"
                [CollapsedColumns]="CollapsedColumns"
                [CollapsedSwimlanes]="CollapsedSwimlanes"
                [EnableQuickAdd]="false"
                EmptyColumnText="No tasks"
                EmptyColumnReadOnlyText="No tasks"
                (BeforeCardMove)="OnBeforeBoardCardMove($event)"
                (AfterCardMove)="OnAfterBoardCardMove($event)"
                (CardClicked)="onCardClicked($event)"
                (CardDoubleClicked)="onCardDoubleClicked($event)"
                (SelectedIDsChange)="OnBoardSelectedIDsChange($event)"
                (CollapsedColumnsChange)="OnCollapsedColumnsChange($event)"
                (CollapsedSwimlanesChange)="OnCollapsedSwimlanesChange($event)">
                <ng-template
                    #columnHeaderTemplate
                    let-col
                    let-count="count"
                    let-isOverWip="isOverWip"
                    let-isAtWip="isAtWip"
                    let-summary="summary"
                    let-toggleCollapse="toggleCollapse">
                    <div class="mjt-kb-col-head-top">
                        <div class="mjt-kb-col-title-row">
                            <span
                                class="mjt-kb-stage-dot"
                                [class.is-hollow]="col.HollowDot"
                                [style.--mjt-dot-color]="col.Color || 'var(--mj-brand-primary)'"
                                aria-hidden="true"></span>
                            <h3 class="mjt-kb-col-title">{{ col.Label }}</h3>
                        </div>
                        <div class="mjt-kb-col-head-right">
                            <span
                                class="mjt-kb-col-count"
                                [class.is-over-wip]="isOverWip"
                                [class.is-at-wip]="isAtWip">
                                @if (col.WipLimit && col.WipLimit > 0) {
                                    {{ count }} / {{ col.WipLimit }}
                                } @else {
                                    {{ count }}
                                }
                            </span>
                            <button
                                mjButton
                                type="button"
                                Variant="icon"
                                Size="sm"
                                [AriaLabel]="'Collapse ' + col.Label"
                                (click)="toggleCollapse()">
                                <i class="fa-solid fa-angles-left" aria-hidden="true"></i>
                            </button>
                        </div>
                    </div>

                    @if (summary) {
                        <div class="mjt-kb-col-summary">
                            <span>{{ summary.Label || 'Est.' }}</span>
                            <strong>{{ summary.FormattedValue }}</strong>
                        </div>
                    }

                    @if (isOverWip) {
                        <div class="mjt-kb-wip-strip mjt-kb-wip-strip--over" role="status">
                            <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                            <span>Over WIP limit ({{ count }} / {{ col.WipLimit }})</span>
                        </div>
                    } @else if (isAtWip) {
                        <div class="mjt-kb-wip-strip mjt-kb-wip-strip--at" role="status">
                            <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                            <span>At WIP limit ({{ count }} / {{ col.WipLimit }})</span>
                        </div>
                    }
                </ng-template>

                <ng-template #cardTemplate let-card let-selected="selected" let-toggleSelect="toggleSelect">
                    @let task = asTaskData(card);
                    <div class="mjt-kb-card-inner">
                        <div class="mjt-kb-card-top">
                            @if (card.BadgeText) {
                                <span class="mjt-kb-pri" [class]="priorityPillClass(card.BadgeText)">
                                    {{ card.BadgeText }}
                                </span>
                            }
                            @if (EnableBulkSelect && !ReadOnly) {
                                <input
                                    type="checkbox"
                                    class="mjt-kb-chk"
                                    [checked]="selected"
                                    [attr.aria-label]="'Select ' + card.Title"
                                    (click)="toggleSelect($event)" />
                            }
                        </div>

                        <div class="mjt-kb-card-title">{{ card.Title }}</div>

                        @if (card.Subtitle) {
                            <p class="mjt-kb-card-sub">{{ card.Subtitle }}</p>
                        }

                        @if (task || EffectiveCardBadgesTemplate || resolveCardBadges(card.ID).length > 0) {
                            <div class="mjt-kb-card-meta">
                                @if (task && (task.PendingSuggestionCount ?? 0) > 0) {
                                    <span
                                        class="mjt-kb-chip mjt-kb-chip--ai"
                                        [attr.title]="task.PendingSuggestionTooltip || 'Pending AI suggestions'">
                                        <i class="fa-solid fa-wand-magic-sparkles" aria-hidden="true"></i>
                                        <span>{{ task.PendingSuggestionCount }} AI</span>
                                    </span>
                                }
                                @if (EffectiveCardBadgesTemplate) {
                                    <span class="mjt-kb-slot-badges" (click)="$event.stopPropagation()">
                                        <ng-container
                                            *ngTemplateOutlet="
                                                EffectiveCardBadgesTemplate;
                                                context: { $implicit: card, card: card, taskId: card.ID }
                                            ">
                                        </ng-container>
                                    </span>
                                }
                                @for (badge of resolveCardBadges(card.ID); track badge.Label) {
                                    <span
                                        class="mjt-kb-badge"
                                        [class]="'mjt-kb-badge mjt-kb-badge--' + badge.Tone"
                                        [attr.title]="badge.Tooltip || badge.Label">
                                        @if (badge.Icon) {
                                            <i [class]="badge.Icon" aria-hidden="true"></i>
                                        }
                                        <span>{{ badge.Label }}</span>
                                    </span>
                                }
                                @if (task && GroupBy !== 'organization' && SwimlaneBy !== 'organization' && task.Organization) {
                                    <span class="mjt-kb-chip mjt-kb-chip--org" [title]="task.Organization">
                                        <i class="fa-solid fa-building" aria-hidden="true"></i>
                                        <span>{{ task.Organization }}</span>
                                    </span>
                                }
                                @if (task && GroupBy !== 'workflow' && task.TaskTypeStatus) {
                                    <span class="mjt-kb-chip mjt-kb-chip--stage">{{ task.TaskTypeStatus }}</span>
                                }
                            </div>
                        }

                        @if (task && (task.PercentComplete ?? 0) > 0 && (task.PercentComplete ?? 0) < 100) {
                            <div class="mjt-kb-progress" [attr.aria-label]="(task.PercentComplete ?? 0) + '% complete'">
                                <div class="mjt-kb-progress-track">
                                    <div
                                        class="mjt-kb-progress-fill"
                                        [style.width.%]="ClampPercent(task.PercentComplete ?? 0)"></div>
                                </div>
                                <span class="mjt-kb-progress-pct">{{ ClampPercent(task.PercentComplete ?? 0) }}%</span>
                            </div>
                        }

                        @if (card.FooterText) {
                            <div class="mjt-kb-card-foot">
                                @if (GroupBy !== 'assignee' && SwimlaneBy !== 'assignee' && PrimaryAssigneeName(card.ID)) {
                                    <span class="mjt-kb-assignee" [title]="PrimaryAssigneeName(card.ID)">
                                        <span class="mjt-kb-avatar">{{ AssigneeInitials(PrimaryAssigneeName(card.ID)) }}</span>
                                        <span class="mjt-kb-assignee-lbl">{{ PrimaryAssigneeShort(card.ID) }}</span>
                                    </span>
                                }
                                @if (task?.DueAt) {
                                    <span class="mjt-kb-due" [class.is-overdue]="isTaskOverdue(task)">
                                        <i class="fa-regular fa-calendar" aria-hidden="true"></i>
                                        {{ formatShortDate(task?.DueAt ?? null) }}
                                    </span>
                                }
                                @if (task?.LoggedMinutes && (task?.LoggedMinutes ?? 0) > 0) {
                                    <span class="mjt-kb-logged">
                                        <i class="fa-regular fa-clock" aria-hidden="true"></i>
                                        {{ formatLogged(task?.LoggedMinutes ?? 0) }}
                                    </span>
                                }
                            </div>
                        }
                    </div>
                </ng-template>

                <ng-template #columnFooterTemplate let-col let-lane="swimlane">
                    @if (EnableQuickAdd && CanDrag) {
                        @let cellKey = QuickAddCellKey(col.Key, lane?.Key);
                        @if (ActiveQuickAddKey === cellKey) {
                            <div class="mjt-kb-quick-add">
                                <input
                                    type="text"
                                    class="mjt-kb-quick-add-input"
                                    [placeholder]="'Task title for ' + col.Label + '...'"
                                    [(ngModel)]="QuickAddDraftTitle"
                                    (keydown.enter)="SubmitQuickAdd(col.Key, lane?.Key)"
                                    (keydown.escape)="CancelQuickAdd()" />
                                <div class="mjt-kb-quick-add-actions">
                                    <button
                                        mjButton
                                        type="button"
                                        Variant="primary"
                                        Size="sm"
                                        [disabled]="!QuickAddDraftTitle.trim() || IsQuickAdding"
                                        (click)="SubmitQuickAdd(col.Key, lane?.Key)">
                                        <i class="fa-solid fa-plus" aria-hidden="true"></i>
                                        Add
                                    </button>
                                    <button
                                        mjButton
                                        type="button"
                                        Variant="flat"
                                        Size="sm"
                                        (click)="CancelQuickAdd()">
                                        Cancel
                                    </button>
                                </div>
                            </div>
                        } @else {
                            <button
                                mjButton
                                type="button"
                                Variant="flat"
                                Size="sm"
                                class="mjt-kb-quick-add-btn"
                                (click)="OpenQuickAdd(col.Key, lane?.Key)">
                                <i class="fa-solid fa-plus" aria-hidden="true"></i>
                                <span>Add task to {{ col.Label }}</span>
                            </button>
                        }
                    }
                </ng-template>
            </mj-kanban-board>
        </div>
    `,
    styles: [`
        :host { display: block; width: 100%; min-width: 0; font-family: var(--mj-font-family); }
        .mjt-kb-wrap {
            display: flex; flex-direction: column; gap: 12px;
            width: 100%; min-width: 0; padding-bottom: 80px;
        }
        .mjt-kb-bar {
            display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap;
            padding: 6px 12px;
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-md, 8px);
        }
        .mjt-kb-group-ctl,
        .mjt-kb-bar-right { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
        .mjt-kb-label {
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-secondary);
            display: inline-flex; align-items: center; gap: 5px;
        }
        .mjt-kb-select {
            padding: 4px 10px; min-height: 30px;
            border: 1px solid var(--mj-border-strong);
            border-radius: var(--mj-radius-sm, 6px);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-kb-select-all {
            display: inline-flex; align-items: center; gap: 6px;
            font-size: 11.5px; color: var(--mj-text-secondary); cursor: pointer; user-select: none;
            padding-left: 6px; border-left: 1px solid var(--mj-border-default);
        }
        .mjt-kb-select-all input { accent-color: var(--mj-brand-primary); cursor: pointer; }
        .mjt-kb-hint { font-size: 11.5px; color: var(--mj-text-muted); }
        .mjt-kb-ai-pill {
            display: inline-flex; align-items: center; gap: 5px;
            padding: 2px 9px; border-radius: var(--mj-radius-full, 9999px);
            font-size: 11px; font-weight: var(--mj-font-semibold, 600);
            background: color-mix(in srgb, var(--mj-text-violet) 12%, var(--mj-bg-surface));
            color: var(--mj-text-violet);
            border: 1px solid color-mix(in srgb, var(--mj-text-violet) 26%, transparent);
        }
        .mjt-kb-error {
            display: flex; align-items: center; gap: 8px;
            padding: 8px 12px; border-radius: var(--mj-radius-sm, 6px);
            background: var(--mj-status-error-bg); color: var(--mj-status-error-text);
            font-size: var(--mj-text-xs, 12px);
        }
        .mjt-kb-error span { flex: 1 1 auto; }
        .mjt-kb-col-head-top {
            display: flex; align-items: center; justify-content: space-between; gap: 8px;
        }
        .mjt-kb-col-title-row { display: flex; align-items: center; gap: 8px; min-width: 0; }
        .mjt-kb-col-head-right { display: inline-flex; align-items: center; gap: 4px; flex-shrink: 0; }
        .mjt-kb-stage-dot {
            width: 8px; height: 8px; border-radius: 50%; flex-shrink: 0;
            background: var(--mjt-dot-color, var(--mj-brand-primary));
            box-sizing: border-box;
        }
        .mjt-kb-stage-dot.is-hollow {
            background: transparent;
            border: 2px solid var(--mj-text-muted);
        }
        .mjt-kb-col-title {
            margin: 0; font-size: 12.5px; font-weight: var(--mj-font-bold, 700);
            color: var(--mj-text-primary);
            white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
        }
        .mjt-kb-col-count {
            font-family: var(--mj-font-family-mono, monospace);
            font-size: 11px; font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-secondary);
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-full, 9999px);
            padding: 1px 7px; flex-shrink: 0;
        }
        .mjt-kb-col-count.is-at-wip {
            background: var(--mj-status-warning-bg);
            color: var(--mj-status-warning-text);
            border-color: color-mix(in srgb, var(--mj-status-warning) 45%, transparent);
        }
        .mjt-kb-col-count.is-over-wip {
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border-color: color-mix(in srgb, var(--mj-status-error) 45%, transparent);
        }
        .mjt-kb-col-summary {
            display: flex; align-items: center; justify-content: space-between;
            font-size: 11px; color: var(--mj-text-muted); font-variant-numeric: tabular-nums;
        }
        .mjt-kb-col-summary strong {
            font-family: var(--mj-font-family-mono, monospace);
            color: var(--mj-text-primary); font-size: 11.5px;
        }
        .mjt-kb-wip-strip {
            display: flex; align-items: center; gap: 5px;
            padding: 3px 8px; border-radius: var(--mj-radius-sm, 5px);
            font-size: 10.5px; font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-kb-wip-strip--at { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }
        .mjt-kb-wip-strip--over { background: var(--mj-status-error-bg); color: var(--mj-status-error-text); }
        .mjt-kb-card-inner { display: flex; flex-direction: column; gap: 7px; }
        .mjt-kb-card-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
        .mjt-kb-chk {
            width: 15px; height: 15px; accent-color: var(--mj-brand-primary);
            cursor: pointer; opacity: 0; transition: opacity 140ms ease; margin: 0;
        }
        .mjt-kb-wrap.has-selection .mjt-kb-chk,
        .mjt-kb-chk:checked,
        .mjt-kb-card-inner:hover .mjt-kb-chk,
        .mjt-kb-card-inner:focus-within .mjt-kb-chk { opacity: 1; }
        .mjt-kb-pri {
            display: inline-flex; align-items: center;
            padding: 2px 8px; border-radius: var(--mj-radius-full, 9999px);
            font-size: 11px; font-weight: var(--mj-font-semibold, 600);
            border: 1px solid transparent;
        }
        .mjt-kb-pri--critical {
            background: var(--mj-status-error-bg); color: var(--mj-status-error-text);
            border-color: color-mix(in srgb, var(--mj-status-error) 30%, transparent);
        }
        .mjt-kb-pri--high {
            background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text);
            border-color: color-mix(in srgb, var(--mj-status-warning) 32%, transparent);
        }
        .mjt-kb-pri--medium {
            background: var(--mj-status-info-bg); color: var(--mj-status-info-text);
            border-color: color-mix(in srgb, var(--mj-status-info) 28%, transparent);
        }
        .mjt-kb-pri--low {
            background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary);
            border-color: var(--mj-border-default);
        }
        .mjt-kb-card-title {
            font-size: 13.5px; font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-primary); line-height: 1.35;
        }
        .mjt-kb-card-sub {
            margin: 0; font-size: 12px; color: var(--mj-text-secondary); line-height: 1.4;
            display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
        }
        .mjt-kb-card-meta { display: flex; align-items: center; gap: 5px; flex-wrap: wrap; }
        .mjt-kb-slot-badges { display: inline-flex; align-items: center; gap: 5px; flex-wrap: wrap; }
        .mjt-kb-badge {
            display: inline-flex; align-items: center; gap: 4px; padding: 1px 7px;
            border-radius: var(--mj-radius-full, 9999px); font-size: 11px; font-weight: var(--mj-font-semibold, 600);
            border: 1px solid transparent; white-space: nowrap;
        }
        .mjt-kb-badge--neutral { background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary); border-color: var(--mj-border-default); }
        .mjt-kb-badge--info { background: var(--mj-status-info-bg); color: var(--mj-status-info-text); border-color: color-mix(in srgb, var(--mj-brand-primary) 26%, transparent); }
        .mjt-kb-badge--success { background: var(--mj-status-success-bg); color: var(--mj-status-success-text); border-color: color-mix(in srgb, var(--mj-status-success) 30%, transparent); }
        .mjt-kb-badge--warning { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); border-color: color-mix(in srgb, var(--mj-status-warning) 32%, transparent); }
        .mjt-kb-badge--error { background: var(--mj-status-error-bg); color: var(--mj-status-error-text); border-color: color-mix(in srgb, var(--mj-status-error) 32%, transparent); }
        .mjt-kb-chip {
            display: inline-flex; align-items: center; gap: 4px;
            padding: 1px 7px; border-radius: var(--mj-radius-sm, 4px);
            font-size: 11px; font-weight: var(--mj-font-medium, 500);
            max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
        }
        .mjt-kb-chip--org {
            background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary);
            border: 1px solid var(--mj-border-default);
        }
        .mjt-kb-chip--stage {
            background: color-mix(in srgb, var(--mj-brand-primary) 12%, var(--mj-bg-surface));
            color: var(--mj-brand-primary);
            border: 1px solid color-mix(in srgb, var(--mj-brand-primary) 26%, transparent);
        }
        .mjt-kb-chip--ai {
            background: color-mix(in srgb, var(--mj-text-violet) 12%, var(--mj-bg-surface));
            color: var(--mj-text-violet);
            border: 1px solid color-mix(in srgb, var(--mj-text-violet) 26%, transparent);
        }
        .mjt-kb-progress { display: flex; align-items: center; gap: 6px; }
        .mjt-kb-progress-track {
            flex: 1 1 auto; height: 4px; border-radius: var(--mj-radius-full, 9999px);
            background: var(--mj-bg-surface-sunken); overflow: hidden;
        }
        .mjt-kb-progress-fill {
            height: 100%; border-radius: var(--mj-radius-full, 9999px);
            background: var(--mj-brand-primary);
        }
        .mjt-kb-progress-pct {
            font-size: 10.5px; font-family: var(--mj-font-family-mono, monospace);
            color: var(--mj-text-muted);
        }
        .mjt-kb-card-foot {
            display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap;
            padding-top: 6px; border-top: 1px solid var(--mj-border-subtle);
            font-size: 11px; color: var(--mj-text-muted);
        }
        .mjt-kb-assignee {
            display: inline-flex; align-items: center; gap: 5px;
            color: var(--mj-text-secondary); font-weight: var(--mj-font-medium, 500);
            min-width: 0;
        }
        .mjt-kb-avatar {
            width: 20px; height: 20px; border-radius: 50%; flex-shrink: 0;
            background: color-mix(in srgb, var(--mj-brand-primary) 15%, var(--mj-bg-surface));
            color: var(--mj-brand-primary);
            font-size: 9.5px; font-weight: var(--mj-font-bold, 700);
            display: inline-flex; align-items: center; justify-content: center;
        }
        .mjt-kb-assignee-lbl { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; max-width: 120px; }
        .mjt-kb-due,
        .mjt-kb-logged { display: inline-flex; align-items: center; gap: 4px; white-space: nowrap; }
        .mjt-kb-due.is-overdue { color: var(--mj-status-error-text); font-weight: var(--mj-font-semibold, 600); }
        .mjt-kb-quick-add-btn { width: 100%; justify-content: flex-start; }
        .mjt-kb-quick-add {
            background: var(--mj-bg-surface);
            border: 1.5px solid var(--mj-brand-primary);
            border-radius: var(--mj-radius-md, 8px);
            padding: 8px; display: flex; flex-direction: column; gap: 6px;
        }
        .mjt-kb-quick-add-input {
            width: 100%; border: none; outline: none; background: transparent;
            color: var(--mj-text-primary); font-family: inherit; font-size: 12px;
        }
        .mjt-kb-quick-add-actions { display: flex; align-items: center; gap: 6px; }
        @media (max-width: 768px) {
            .mjt-kb-select-all,
            .mjt-kb-chk { display: none; }
        }
    `],
})
export class TaskKanbanComponent implements OnInit, OnChanges, OnDestroy {
    @Input() Provider: IMetadataProvider | null = null;
    /** Optional pre-loaded controlled tasks. When non-null, zero internal RunView queries fire. */
    @Input() Tasks: readonly TaskKanbanControlledItem[] | null = null;
    /** Optional pre-loaded workflow stage definitions paired with `[Tasks]` for `GroupBy === 'workflow'`. */
    @Input() WorkflowStatuses: readonly TaskWidgetTypeStatus[] | null = null;
    /** Optional pre-loaded pending field suggestions map paired with `[Tasks]`. */
    @Input() PendingSuggestionsByTask: ReadonlyMap<string, TaskPendingSuggestionsSummary> | null = null;
    /** Optional project root TaskID to share {@link TasksEngineBase.LoadProjectSubtree} across WBS/Kanban/Gantt. */
    @Input() ParentTaskID: string | null = null;
    @Input() CategoryID: string | null = null;
    @Input() ExtraFilter: string | null = null;
    @Input() SearchText = '';
    @Input() PriorityFilter: string | null = null;
    @Input() TypeIDFilter: string | null = null;
    @Input() AssigneeFilter: string | null = null;
    @Input() DueDateFilter: TaskDueDateFilterKey | null = null;
    @Input() OrganizationIDFilter: string | null = null;
    @Input() CurrentPersonID: string | null = null;
    @Input() ShowGroupByBar = true;
    @Input() ReadOnly = false;
    @Input() EnableBulkSelect = false;
    @Input() SelectedIDs: string[] = [];
    /** Optional horizontal swimlane mode (`'none' | 'organization' | 'assignee' | 'priority'`). */
    @Input() SwimlaneBy: KanbanSwimlaneMode = 'none';
    /** Optional per-column WIP limits keyed by column key. */
    @Input() WipLimits: Readonly<Record<string, number>> = {};
    /** Optional list of collapsed column keys rendered as 44px vertical rails. */
    @Input() CollapsedColumns: string[] = [];
    /** Optional list of collapsed swimlane keys. */
    @Input() CollapsedSwimlanes: string[] = [];
    /** Shows inline `+ Add task` quick-add footer inside each column when true and editable. */
    @Input() EnableQuickAdd = true;
    /** Optional resolver returning declarative badges rendered on each Kanban card. */
    @Input() CardBadgeResolver: ((taskId: string) => readonly TaskBadgeDescriptor[]) | null = null;
    /** Optional forwarded template for card badges (e.g. from TaskPanelComponent). */
    @Input() CardBadgesTemplate: TemplateRef<KanbanCardBadgeContext> | null = null;

    @ContentChild('cardBadges') public contentCardBadges?: TemplateRef<KanbanCardBadgeContext>;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public get EffectiveCardBadgesTemplate(): TemplateRef<KanbanCardBadgeContext> | null {
        return this.contentCardBadges ?? this.CardBadgesTemplate ?? null;
    }

    public resolveCardBadges(taskId: string): readonly TaskBadgeDescriptor[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.CardBadgeResolver ? this.CardBadgeResolver(taskId) : [];
    }

    private _pendingSuggestionsOnly = false;
    private isInitialized = false;

    @Input()
    public get PendingSuggestionsOnly(): boolean {
        return this._pendingSuggestionsOnly;
    }
    public set PendingSuggestionsOnly(value: boolean) {
        const next = Boolean(value);
        if (next !== this._pendingSuggestionsOnly) {
            this._pendingSuggestionsOnly = next;
            if (this.isInitialized) {
                this.rebuildBoard();
            }
        }
    }

    public get ProviderToUse(): IMetadataProvider {
        return this.Provider ?? Metadata.Provider;
    }

    @Output() BeforeStatusChange = new EventEmitter<BeforeKanbanStatusChangeEvent>();
    @Output() AfterStatusChange = new EventEmitter<AfterKanbanStatusChangeEvent>();
    @Output() AfterTaskMutated = new EventEmitter<KanbanTaskMutatedEvent>();
    @Output() TaskClicked = new EventEmitter<string>();
    @Output() TaskRowClicked = new EventEmitter<TaskClickRow>();
    @Output() TaskDoubleClicked = new EventEmitter<string>();
    @Output() SelectedIDsChange = new EventEmitter<string[]>();
    @Output() VisibleTaskIDsChange = new EventEmitter<string[]>();
    @Output() CollapsedColumnsChange = new EventEmitter<string[]>();
    @Output() CollapsedSwimlanesChange = new EventEmitter<string[]>();
    @Output() QuickAddTaskRequested = new EventEmitter<KanbanQuickAddTaskEvent>();

    public GroupBy: KanbanGroupByMode = 'status';
    public columns: KanbanColumnDef[] = [...MACRO_COLUMNS];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public cards: KanbanCardData<KanbanTaskData>[] = [];  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    public swimlanes: KanbanSwimlaneDefinition[] = [];  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    public workflowStatuses: TaskWidgetTypeStatus[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public rawTasks: KanbanTaskData[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public fieldSuggestionsAvailable = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public pendingSuggestionsByTask = new Map<string, TaskPendingSuggestionsSummary>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public moveError = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public ActiveQuickAddKey: string | null = null;
    public QuickAddDraftTitle = '';
    public IsQuickAdding = false;

    private assigneeByTask = new Map<string, string>();
    private assigneesByTask = new Map<string, Array<TaskAssigneeFilterRef & { DisplayName: string }>>();
    private readonly cdr = inject(ChangeDetectorRef);
    private readonly userPrefs = inject(TasksUserPreferencesService, { optional: true }) ?? new TasksUserPreferencesService();
    private userInteractedWithPrefs = false;
    private destroyed = false;

    public get CanDrag(): boolean {
        return !this.ReadOnly && this.GroupBy !== 'assignee' && this.GroupBy !== 'organization';
    }

    public get AllVisibleSelected(): boolean {
        return this.cards.length > 0 && this.cards.every((c) => this.IsSelected(c.ID));
    }

    public get TotalPendingSuggestions(): number {
        return this.cards.reduce((sum, card) => sum + (card.Data?.PendingSuggestionCount ?? 0), 0);
    }

    private parseGroupBy(saved: string | undefined): KanbanGroupByMode | null {
        return saved === 'status' ||
            saved === 'workflow' ||
            saved === 'priority' ||
            saved === 'assignee' ||
            saved === 'organization'
            ? saved
            : null;
    }

    public ngOnInit(): void {
        this.isInitialized = true;
        const saved = this.parseGroupBy(this.userPrefs.ReadRaw(KANBAN_GROUP_SETTING, this.Provider));
        if (saved) {
            this.GroupBy = saved;
        }
        if (!this.userPrefs.IsLoaded(this.Provider)) {
            void this.userPrefs.EnsureReady(this.Provider).then((ready) => {
                if (!ready || this.destroyed || this.userInteractedWithPrefs) return;
                const hydrated = this.parseGroupBy(this.userPrefs.ReadRaw(KANBAN_GROUP_SETTING, this.Provider));
                if (hydrated && hydrated !== this.GroupBy) {
                    this.GroupBy = hydrated;
                    this.rebuildBoard();
                    this.cdr.markForCheck();
                }
            });
        }
        if (this.Tasks !== null) {
            this.applyControlledTasks();
        } else {
            void this.LoadTasks();
        }
    }

    public ngOnDestroy(): void {
        this.destroyed = true;
        this.userPrefs.FlushPending(this.Provider);
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (
            changes['Tasks'] ||
            (this.Tasks !== null && (changes['WorkflowStatuses'] || changes['PendingSuggestionsByTask']))
        ) {
            if (this.Tasks !== null) {
                this.applyControlledTasks();
                return;
            } else if (changes['Tasks'] && !changes['Tasks'].firstChange) {
                void this.LoadTasks();
                return;
            }
        }
        const queryChanged =
            this.Tasks === null &&
            ((changes['ParentTaskID'] && !changes['ParentTaskID'].firstChange) ||
                (changes['ExtraFilter'] && !changes['ExtraFilter'].firstChange) ||
                (changes['CategoryID'] && !changes['CategoryID'].firstChange) ||
                (changes['PriorityFilter'] && !changes['PriorityFilter'].firstChange) ||
                (changes['TypeIDFilter'] && !changes['TypeIDFilter'].firstChange) ||
                (changes['OrganizationIDFilter'] && !changes['OrganizationIDFilter'].firstChange));
        if (queryChanged) {
            void this.LoadTasks();
        } else if (
            (changes['SearchText'] && !changes['SearchText'].firstChange) ||
            (changes['AssigneeFilter'] && !changes['AssigneeFilter'].firstChange) ||
            (changes['DueDateFilter'] && !changes['DueDateFilter'].firstChange) ||
            (changes['SwimlaneBy'] && !changes['SwimlaneBy'].firstChange) ||
            (changes['WipLimits'] && !changes['WipLimits'].firstChange)
        ) {
            this.rebuildBoard();
        }
    }

    public Refresh(): void {
        if (this.Tasks !== null) {
            this.applyControlledTasks();
            return;
        }
        void this.LoadTasks(true);
    }

    public onGroupByChange(mode: KanbanGroupByMode): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.userInteractedWithPrefs = true;
        this.GroupBy = mode;
        if (this.SwimlaneBy === mode) {
            this.SwimlaneBy = 'none';
        }
        this.userPrefs.WriteRawDebounced(KANBAN_GROUP_SETTING, mode, this.Provider);
        this.rebuildBoard();
    }

    public OnSwimlaneByChange(mode: KanbanSwimlaneMode): void {
        this.SwimlaneBy = mode;
        this.rebuildBoard();
    }

    public OnCollapsedColumnsChange(cols: string[]): void {
        this.CollapsedColumns = cols;
        this.CollapsedColumnsChange.emit([...cols]);
        this.cdr.markForCheck();
    }

    public OnCollapsedSwimlanesChange(lanes: string[]): void {
        this.CollapsedSwimlanes = lanes;
        this.CollapsedSwimlanesChange.emit([...lanes]);
        this.cdr.markForCheck();
    }

    public OnBoardSelectedIDsChange(ids: string[]): void {
        this.SelectedIDs = [...ids];
        this.SelectedIDsChange.emit([...ids]);
        this.cdr.markForCheck();
    }

    public DismissMoveError(): void {
        this.moveError = '';
        this.cdr.markForCheck();
    }

    public CardsForColumn(columnKey: string): KanbanCardData<KanbanTaskData>[] {
        return this.cards.filter((c) => c.ColumnKey === columnKey);
    }

    public IsSelected(taskID: string): boolean {
        return this.SelectedIDs.some((id) => UUIDsEqual(id, taskID));
    }

    public ToggleSelectAllVisible(): void {
        this.SelectedIDs = this.AllVisibleSelected ? [] : this.cards.map((c) => c.ID);
        this.SelectedIDsChange.emit([...this.SelectedIDs]);
        this.cdr.markForCheck();
    }

    public QuickAddCellKey(columnKey: string, swimlaneKey?: string | null): string {
        return swimlaneKey != null ? `${swimlaneKey}::${columnKey}` : columnKey;
    }

    public OpenQuickAdd(columnKey: string, swimlaneKey?: string | null): void {
        if (!this.CanDrag) return;
        this.ActiveQuickAddKey = this.QuickAddCellKey(columnKey, swimlaneKey);
        this.QuickAddDraftTitle = '';
        this.cdr.markForCheck();
    }

    public CancelQuickAdd(): void {
        this.ActiveQuickAddKey = null;
        this.QuickAddDraftTitle = '';
        this.cdr.markForCheck();
    }

    public async SubmitQuickAdd(columnKey: string, swimlaneKey?: string | null): Promise<void> {
        const title = this.QuickAddDraftTitle.trim();
        if (!title || !this.CanDrag) return;
        const laneKey = swimlaneKey ?? undefined;

        const targetStage =
            this.GroupBy === 'workflow'
                ? this.workflowStatuses.find((s) => UUIDsEqual(s.ID, columnKey))
                : undefined;
        const status: TaskStatusValue =
            this.GroupBy === 'status'
                ? (columnKey as TaskStatusValue)
                : targetStage?.MacroStatus ?? 'Open';
        const priority: TaskPriorityValue =
            this.GroupBy === 'priority'
                ? (columnKey as TaskPriorityValue)
                : this.SwimlaneBy === 'priority' && laneKey
                  ? (laneKey as TaskPriorityValue)
                  : 'Medium';

        const eventPayload: KanbanQuickAddTaskEvent = {
            Title: title,
            ColumnKey: columnKey,
            ...(laneKey ? { SwimlaneKey: laneKey } : {}),
            Status: status,
            Priority: priority,
            TaskTypeStatusID: targetStage?.ID ?? null,
        };

        this.QuickAddTaskRequested.emit(eventPayload);
        this.CancelQuickAdd();

        if (this.QuickAddTaskRequested.observed) {
            return;
        }

        // Default self-contained creation through ProviderToUse when host does not intercept.
        this.IsQuickAdding = true;
        this.cdr.markForCheck();
        try {
            const provider = this.ProviderToUse;
            const entity = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                'MJ_BizApps_Tasks: Tasks',
                provider.CurrentUser,
            );
            entity.NewRecord();
            entity.Name = title;
            entity.Status = status;
            entity.Priority = priority;
            if (targetStage) {
                entity.TaskTypeStatusID = targetStage.ID;
            }
            if (this.ParentTaskID) {
                entity.ParentID = this.ParentTaskID;
            }
            const saved = await entity.Save();
            if (!saved) {
                this.moveError = entity.LatestResult?.CompleteMessage || 'Failed to create task.';
                this.cdr.markForCheck();
                return;
            }
            this.moveError = '';
            this.AfterTaskMutated.emit({
                TaskID: entity.ID,
                Status: status,
                Priority: priority,
                TaskTypeStatusID: targetStage?.ID ?? null,
                TaskTypeStatusName: targetStage?.Name ?? null,
            });
            if (this.Tasks === null) {
                await this.LoadTasks(true);
            }
        } finally {
            this.IsQuickAdding = false;
            this.cdr.markForCheck();
        }
    }

    /** Synchronous veto check wired to `<mj-kanban-board (BeforeCardMove)>`. */
    public OnBeforeBoardCardMove(event: KanbanBeforeCardMoveEvent<KanbanTaskData>): void {
        if (!this.CanDrag) {
            event.Cancel = true;
            return;
        }
        const laneChanged = event.ToSwimlane !== undefined && event.ToSwimlane !== event.FromSwimlane;
        if (laneChanged && this.SwimlaneBy !== 'priority' && event.FromColumn === event.ToColumn) {
            event.Cancel = true;
            event.CancelReason = `Cross-swimlane drag is disabled when grouped by ${this.SwimlaneBy}.`;
            return;
        }
        if (this.GroupBy === 'status' || this.GroupBy === 'workflow') {
            const targetStatus =
                this.GroupBy === 'workflow'
                    ? (this.workflowStatuses.find((s) => UUIDsEqual(s.ID, event.ToColumn))?.MacroStatus ?? 'Open')
                    : (event.ToColumn as TaskStatusValue);
            const before = new BeforeKanbanStatusChangeEvent(event.Card.ID, event.FromColumn, targetStatus, event.Card);
            this.BeforeStatusChange.emit(before);
            if (before.Cancel) {
                event.Cancel = true;
            }
        }
    }

    /** Handles `<mj-kanban-board (AfterCardMove)>`. */
    public async OnAfterBoardCardMove(event: KanbanAfterCardMoveEvent<KanbanTaskData>): Promise<void> {
        await this.onCardMoved({
            Card: event.Card,
            FromColumn: event.FromColumn,
            ToColumn: event.ToColumn,
            FromSwimlane: event.FromSwimlane,
            ToSwimlane: event.ToSwimlane,
        }, true);
    }

    public asTaskData(card: KanbanCardData<KanbanTaskData>): KanbanTaskData | null {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        return card.Data ?? null;
    }

    public PrimaryAssigneeName(taskID: string): string {
        return this.assigneeByTask.get(taskID.toLowerCase()) ?? '';
    }

    public PrimaryAssigneeShort(taskID: string): string {
        const list = this.assigneesByTask.get(taskID.toLowerCase()) ?? [];
        if (list.length === 0) return '';
        const parts = list[0].DisplayName.trim().split(/\s+/).filter(Boolean);
        const short = parts.length <= 1 ? list[0].DisplayName.trim() : `${parts[0]} ${parts[parts.length - 1][0]}.`;
        return list.length > 1 ? `${short} +${list.length - 1}` : short;
    }

    public AssigneeInitials(name: string): string {
        const parts = name.trim().split(/\s+/).filter(Boolean);
        if (parts.length === 0) return '?';
        if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
        return (parts[0][0] + parts[parts.length - 1][0]).toUpperCase();
    }

    public priorityPillClass(priority: string): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return `mjt-kb-pri--${priority.toLowerCase()}`;
    }

    public formatShortDate(raw: string | null): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!raw) return '';
        return new Date(raw).toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
    }

    public formatLogged(minutes: number): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return FormatDurationMinutes(minutes);
    }

    public isTaskOverdue(task: KanbanTaskData | null): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!task?.DueAt || task.Status === 'Completed' || task.Status === 'Cancelled') return false;
        return new Date(task.DueAt) < new Date();
    }

    public ClampPercent(value: number): number {
        return Math.max(0, Math.min(100, Math.round(value)));
    }

    private createRunView(): RunView {
        const p = this.ProviderToUse;
        if (p && typeof (p as Partial<IRunViewProvider>).RunView === 'function') {
            return RunView.FromMetadataProvider(p);
        }
        return new RunView();
    }

    private applyControlledTasks(): void {
        const inputTasks = this.Tasks ?? [];
        if (this.PendingSuggestionsByTask !== null) {
            this.pendingSuggestionsByTask = new Map(this.PendingSuggestionsByTask);
            this.fieldSuggestionsAvailable = this.pendingSuggestionsByTask.size > 0;
        } else {
            this.fieldSuggestionsAvailable = false;
            this.pendingSuggestionsByTask.clear();
        }
        if (this.WorkflowStatuses !== null) {
            this.workflowStatuses = [...this.WorkflowStatuses];
        } else {
            const cachedStatuses = TasksEngineBase.Instance.ActiveTypeStatuses;
            this.workflowStatuses = cachedStatuses.length > 0 ? MapTaskTypeStatusesToWidget(cachedStatuses) : [];
        }
        this.assigneeByTask.clear();
        this.assigneesByTask.clear();

        this.rawTasks = inputTasks
            .filter((t) => t.Status !== 'Cancelled')
            .map((t) => {
                const dueRaw = t.DueAt ?? t.DueDate ?? null;
                const dueIso = dueRaw instanceof Date ? dueRaw.toISOString() : (dueRaw ?? null);
                const key = t.ID.toLowerCase();
                const summary = this.pendingSuggestionsByTask.get(NormalizeUUID(t.ID)) ?? null;

                if (t.Assignees && t.Assignees.length > 0) {
                    const list = t.Assignees.map((a) => ({
                        RecordID: a.RecordID,
                        EntityName: a.EntityName,
                        DisplayName: a.DisplayName,
                    }));
                    this.assigneesByTask.set(key, list);
                    this.assigneeByTask.set(key, list[0].DisplayName);
                } else if (t.AssigneeNames && t.AssigneeNames.length > 0) {
                    const list = t.AssigneeNames.map((name, idx) => ({
                        RecordID: `name:${idx}:${name}`,
                        DisplayName: name,
                    }));
                    this.assigneesByTask.set(key, list);
                    this.assigneeByTask.set(key, list[0].DisplayName);
                }

                return {
                    ID: t.ID,
                    Name: t.Name,
                    Description: t.Description ?? null,
                    Status: t.Status,
                    Priority: t.Priority ?? 'Medium',
                    DueAt: dueIso,
                    PercentComplete: t.PercentComplete ?? 0,
                    HoursEstimated: t.HoursEstimated ?? null,
                    LoggedMinutes: t.LoggedMinutes ?? null,
                    ParentID: t.ParentID ?? null,
                    TypeID: t.TypeID,
                    Type: t.TaskTypeName ?? t.TypeName ?? null,
                    TaskTypeStatusID: t.TaskTypeStatusID ?? null,
                    TaskTypeStatus: t.TaskTypeStatusName ?? null,
                    OrganizationID: t.OrganizationID ?? null,
                    Organization: t.OrganizationName ?? null,
                    PendingSuggestionCount: summary?.pendingCount ?? t.PendingSuggestionCount ?? 0,
                    PendingSuggestionFields: summary?.fieldNames ?? t.PendingSuggestionFields ?? [],
                    PendingSuggestionTooltip: summary
                        ? FormatPendingSuggestionTooltip(summary)
                        : t.PendingSuggestionTooltip,
                };
            });

        if (this.GroupBy === 'workflow' && this.workflowStatuses.length === 0) {
            this.GroupBy = 'status';
        }
        this.rebuildBoard();
    }

    public async LoadTasks(bypassCache = false): Promise<void> {
        if (this.Tasks !== null) {
            this.applyControlledTasks();
            return;
        }
        const provider = this.ProviderToUse;
        const rv = this.createRunView();
        const useProjectSubtree =
            Boolean(this.ParentTaskID && IsValidUUID(this.ParentTaskID)) &&
            !this.ExtraFilter &&
            !this.CategoryID &&
            !this.PriorityFilter &&
            !this.TypeIDFilter &&
            !this.OrganizationIDFilter;

        let loadedTasks: KanbanTaskData[] = [];
        let assignmentRows: Array<{ TaskID: string; AssigneeEntityID: string; AssigneeRecordID: string }> = [];

        const enginePromise = EnsureTasksEngineLoaded(provider);

        if (useProjectSubtree && this.ParentTaskID) {
            const bundle = await TasksEngineBase.Instance.LoadProjectSubtree(this.ParentTaskID, {
                provider,
                forceRefresh: bypassCache,
            });
            loadedTasks = bundle.Tasks.map((t) => ({
                ID: t.ID,
                Name: t.Name,
                Description: t.Description,
                Status: t.Status,
                Priority: t.Priority,
                DueAt: t.DueAt,
                PercentComplete: t.PercentComplete,
                HoursEstimated: t.HoursEstimated,
                LoggedMinutes: t.LoggedMinutes ?? null,
                ParentID: t.ParentID,
                TypeID: t.TypeID,
                Type: t.Type ?? null,
                TaskTypeStatusID: t.TaskTypeStatusID ?? null,
                TaskTypeStatus: t.TaskTypeStatus ?? null,
                OrganizationID: t.OrganizationID ?? null,
                Organization: t.Organization ?? null,
            }));
            assignmentRows = bundle.Assignments.map((a) => ({
                TaskID: a.TaskID,
                AssigneeEntityID: a.AssigneeEntityID,
                AssigneeRecordID: a.AssigneeRecordID,
            }));
        } else {
            const filters: string[] = ["Status <> 'Cancelled'"];
            if (this.CategoryID) filters.push(`CategoryID = '${EscapeSQLString(this.CategoryID)}'`);
            if (this.PriorityFilter) filters.push(`Priority = '${EscapeSQLString(this.PriorityFilter)}'`);
            if (this.TypeIDFilter) filters.push(`TypeID = '${EscapeSQLString(this.TypeIDFilter)}'`);
            if (this.OrganizationIDFilter === '__none__') {
                filters.push('OrganizationID IS NULL');
            } else if (this.OrganizationIDFilter) {
                filters.push(`OrganizationID = '${EscapeSQLString(this.OrganizationIDFilter)}'`);
            }
            if (this.ExtraFilter) filters.push(this.ExtraFilter);

            const tasksRes = await rv.RunView<KanbanTaskData>({
                EntityName: 'MJ_BizApps_Tasks: Tasks',
                ExtraFilter: filters.join(' AND '),
                OrderBy: 'Sequence ASC',
                ResultType: 'simple',
                BypassCache: bypassCache,
            });
            loadedTasks = tasksRes?.Results ?? [];
        }

        const taskIds = loadedTasks.map((t) => t.ID);
        const assignmentScopeFilter =
            taskIds.length > 0 && taskIds.length <= 500
                ? `TaskID IN (${taskIds.map((id) => `'${EscapeSQLString(id)}'`).join(',')})`
                : undefined;

        const [engine, assignmentsRes, suggestions] = await Promise.all([
            enginePromise,
            useProjectSubtree || taskIds.length === 0
                ? Promise.resolve({ Results: assignmentRows })
                : this.createRunView().RunView<{ TaskID: string; AssigneeEntityID: string; AssigneeRecordID: string }>({
                      EntityName: 'MJ_BizApps_Tasks: Task Assignments',
                      ExtraFilter: assignmentScopeFilter,
                      Fields: ['TaskID', 'AssigneeEntityID', 'AssigneeRecordID'],
                      ResultType: 'simple',
                      BypassCache: bypassCache,
                  }),
            taskIds.length === 0
                ? Promise.resolve({ available: false, byTaskId: new Map<string, TaskPendingSuggestionsSummary>() })
                : TaskFieldSuggestionsHelper.LoadPendingSuggestions(provider, { taskIds }),
        ]);

        const effectiveAssignments = useProjectSubtree ? assignmentRows : (assignmentsRes?.Results ?? []);
        const rolesEntityID = provider.EntityByName?.('MJ: Roles')?.ID ?? null;
        const assignedPersonIds = [
            ...new Set(
                effectiveAssignments
                    .filter((a) => !rolesEntityID || !UUIDsEqual(a.AssigneeEntityID, rolesEntityID))
                    .map((a) => a.AssigneeRecordID)
                    .filter(Boolean),
            ),
        ];

        const peopleMap =
            assignedPersonIds.length === 0
                ? new Map()
                : await TasksEngineBase.Instance.GetOrLoadPeopleByIds(assignedPersonIds, provider).catch(() => new Map());

        this.fieldSuggestionsAvailable = suggestions.available;
        this.pendingSuggestionsByTask = suggestions.byTaskId;

        this.rawTasks = loadedTasks.map((t) => {
            const summary = this.pendingSuggestionsByTask.get(NormalizeUUID(t.ID));
            return {
                ...t,
                PendingSuggestionCount: summary?.pendingCount ?? 0,
                PendingSuggestionFields: summary?.fieldNames ?? [],
                PendingSuggestionTooltip: FormatPendingSuggestionTooltip(summary ?? null),
            };
        });
        this.workflowStatuses = MapTaskTypeStatusesToWidget(engine.ActiveTypeStatuses);

        this.assigneeByTask.clear();
        this.assigneesByTask.clear();
        for (const a of effectiveAssignments) {
            const key = a.TaskID.toLowerCase();
            const displayName =
                peopleMap.get(a.AssigneeRecordID.toLowerCase())?.FullName ??
                RoleAssigneeName(a.AssigneeEntityID, a.AssigneeRecordID) ??
                'Assigned';
            const list = this.assigneesByTask.get(key) ?? [];
            list.push({ RecordID: a.AssigneeRecordID, DisplayName: displayName });
            this.assigneesByTask.set(key, list);
            if (!this.assigneeByTask.has(key)) {
                this.assigneeByTask.set(key, displayName);
            }
        }

        if (this.GroupBy === 'workflow' && this.workflowStatuses.length === 0) {
            this.GroupBy = 'status';
        }
        this.rebuildBoard();
    }

    private rebuildBoard(): void {
        const visible = this.filterVisibleTasks();
        const baseColumns = this.buildColumnsForVisible(visible);
        this.cards = visible.map((r) => this.toCard(r, this.resolveColumnKeyForTask(r), this.resolveSwimlaneKeyForTask(r)));
        this.columns = baseColumns.map((col) => ({
            ...col,
            WipLimit: this.WipLimits[col.Key],
            Summary: this.computeHoursSummary(this.cards.filter((c) => c.ColumnKey === col.Key)),
        }));
        this.swimlanes = this.buildSwimlanesForVisible(visible);
        this.VisibleTaskIDsChange.emit(visible.map((r) => r.ID));
        this.cdr.markForCheck();
    }

    private filterVisibleTasks(): KanbanTaskData[] {
        const q = this.SearchText.trim().toLowerCase();
        const currentRoles = CurrentUserRoleIDs();
        let visible = this.rawTasks.filter((t) => {
            if (
                q &&
                !t.Name.toLowerCase().includes(q) &&
                !(t.Description?.toLowerCase().includes(q) ?? false) &&
                !(t.TaskTypeStatus?.toLowerCase().includes(q) ?? false) &&
                !(t.Organization?.toLowerCase().includes(q) ?? false)
            ) {
                return false;
            }
            if (!MatchesDueDateFilter(t.DueAt, t.Status, this.DueDateFilter)) {
                return false;
            }
            if (!MatchesAssigneeFilter(this.assigneesByTask.get(t.ID.toLowerCase()), this.AssigneeFilter, this.CurrentPersonID, currentRoles)) {
                return false;
            }
            return true;
        });
        if (this._pendingSuggestionsOnly) {
            visible =
                this.pendingSuggestionsByTask.size > 0
                    ? FilterTasksByPendingSuggestions(visible, true, this.pendingSuggestionsByTask)
                    : visible.filter((t) => (t.PendingSuggestionCount ?? 0) > 0);
        }
        return visible;
    }

    private buildColumnsForVisible(visible: readonly KanbanTaskData[]): KanbanColumnDef[] {
        if (this.GroupBy === 'workflow' && this.workflowStatuses.length > 0) {
            return [
                ...this.workflowStatuses.map((s) => ({
                    Key: s.ID,
                    Label: s.Name,
                    Color: s.Color || 'var(--mj-brand-primary)',
                })),
                { Key: '__unassigned_stage__', Label: 'No Workflow Stage', Color: 'var(--mj-border-strong)' },
            ];
        }
        if (this.GroupBy === 'priority') {
            return [...PRIORITY_COLUMNS];
        }
        if (this.GroupBy === 'assignee') {
            const names = [...new Set(visible.map((r) => this.assigneeByTask.get(r.ID.toLowerCase()) || 'Unassigned'))].sort();
            return names.map((name) => ({
                Key: name,
                Label: name,
                Color: name === 'Unassigned' ? 'var(--mj-border-strong)' : 'var(--mj-brand-primary)',
            }));
        }
        if (this.GroupBy === 'organization') {
            const orgNames = [...new Set(visible.map((r) => r.Organization || 'No Organization'))].sort((a, b) => {
                if (a === 'No Organization') return 1;
                if (b === 'No Organization') return -1;
                return a.localeCompare(b);
            });
            return orgNames.map((name) => ({
                Key: name,
                Label: name,
                Color: name === 'No Organization' ? 'var(--mj-border-strong)' : 'var(--mj-brand-primary)',
            }));
        }
        return [...MACRO_COLUMNS];
    }

    private resolveColumnKeyForTask(r: KanbanTaskData): string {
        if (this.GroupBy === 'workflow' && this.workflowStatuses.length > 0) {
            return r.TaskTypeStatusID || '__unassigned_stage__';
        }
        if (this.GroupBy === 'priority') return r.Priority;
        if (this.GroupBy === 'assignee') return this.assigneeByTask.get(r.ID.toLowerCase()) || 'Unassigned';
        if (this.GroupBy === 'organization') return r.Organization || 'No Organization';
        return r.Status;
    }

    private resolveSwimlaneKeyForTask(r: KanbanTaskData): string | undefined {
        if (this.SwimlaneBy === 'none' || this.SwimlaneBy === this.GroupBy) return undefined;
        if (this.SwimlaneBy === 'organization') return r.Organization || 'No Organization';
        if (this.SwimlaneBy === 'assignee') return this.assigneeByTask.get(r.ID.toLowerCase()) || 'Unassigned';
        if (this.SwimlaneBy === 'priority') return r.Priority;
        return undefined;
    }

    private buildSwimlanesForVisible(visible: readonly KanbanTaskData[]): KanbanSwimlaneDefinition[] {
        if (this.SwimlaneBy === 'none' || this.SwimlaneBy === this.GroupBy) {
            return [];
        }
        const orderedKeys =
            this.SwimlaneBy === 'priority'
                ? PRIORITY_COLUMNS.map((c) => c.Key)
                : [...new Set(visible.map((r) => this.resolveSwimlaneKeyForTask(r) ?? 'Unassigned'))].sort((a, b) => {
                      if (a === 'Unassigned' || a === 'No Organization') return 1;
                      if (b === 'Unassigned' || b === 'No Organization') return -1;
                      return a.localeCompare(b);
                  });

        return orderedKeys.map((laneKey) => {
            const laneCards = this.cards.filter((c) => c.SwimlaneKey === laneKey);
            const colSummaries: Record<string, KanbanColumnSummary> = {};
            for (const col of this.columns) {
                const s = this.computeHoursSummary(laneCards.filter((c) => c.ColumnKey === col.Key));
                if (s) colSummaries[col.Key] = s;
            }
            return {
                Key: laneKey,
                Label: laneKey,
                Color: this.SwimlaneBy === 'priority' ? PRIORITY_COLORS[laneKey] : 'var(--mj-brand-primary)',
                Summary: this.computeHoursSummary(laneCards),
                ColumnSummaries: Object.keys(colSummaries).length > 0 ? colSummaries : undefined,
            };
        });
    }

    private computeHoursSummary(cards: readonly KanbanCardData<KanbanTaskData>[]): KanbanColumnSummary | undefined {
        let totalHours = 0;
        let hasAny = false;
        for (const card of cards) {
            const hrs = card.Data?.HoursEstimated;
            if (hrs != null && Number.isFinite(hrs) && hrs > 0) {
                totalHours += hrs;
                hasAny = true;
            }
        }
        if (!hasAny) return undefined;
        return {
            Label: 'Sum(HoursEst)',
            FormattedValue: `${Number.isInteger(totalHours) ? totalHours : totalHours.toFixed(1)}h`,
            RawValue: totalHours,
        };
    }

    private toCard(
        r: KanbanTaskData,
        columnKey: string,
        swimlaneKey?: string,
    ): KanbanCardData<KanbanTaskData> {
        const dueStr = r.DueAt ? new Date(r.DueAt).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) : '';
        const list = this.assigneesByTask.get(r.ID.toLowerCase()) ?? [];
        const assigneeStr =
            list.length > 1
                ? `${list[0].DisplayName} +${list.length - 1}`
                : list.length === 1
                  ? list[0].DisplayName
                  : '';
        const loggedStr = r.LoggedMinutes && r.LoggedMinutes > 0 ? FormatDurationMinutes(r.LoggedMinutes) : '';
        const footerParts = [
            this.GroupBy !== 'assignee' ? assigneeStr : '',
            this.GroupBy !== 'organization' ? r.Organization : null,
            this.GroupBy !== 'workflow' ? r.TaskTypeStatus : null,
            dueStr,
            loggedStr,
            r.PendingSuggestionTooltip || null,
        ].filter(Boolean);
        return {
            ID: r.ID,
            Title: r.Name,
            Subtitle: r.Description || undefined,
            ColumnKey: columnKey,
            ...(swimlaneKey !== undefined ? { SwimlaneKey: swimlaneKey } : {}),
            Color: PRIORITY_COLORS[r.Priority] || undefined,
            BadgeText: r.Priority,
            BadgeColor: PRIORITY_BADGE_COLORS[r.Priority] || undefined,
            FooterText: footerParts.length > 0 ? footerParts.join(' · ') : undefined,
            Data: r,
        };
    }

    /**
     * Persists drag-and-drop card updates with optimistic UI projection and automatic
     * snapshot rollback if `BaseEntity.Save()` fails or throws.
     */
    public async onCardMoved(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        event: KanbanCardMovedEvent<KanbanTaskData>,
        beforeAlreadyChecked = false,
    ): Promise<void> {
        if (this.GroupBy === 'assignee' || this.GroupBy === 'organization') return;

        const provider = this.ProviderToUse;
        const previousTasks = this.rawTasks.map((t) => ({ ...t }));
        const crossLanePriority =
            this.SwimlaneBy === 'priority' &&
            event.ToSwimlane &&
            event.ToSwimlane !== event.FromSwimlane
                ? (event.ToSwimlane as TaskPriorityValue)
                : undefined;

        const patch = this.buildMovePatch(event, crossLanePriority, beforeAlreadyChecked);
        if (!patch) return;

        // Optimistic update immediately before awaiting server Save().
        this.moveError = '';
        this.rawTasks = this.rawTasks.map((t) => (UUIDsEqual(t.ID, event.Card.ID) ? { ...t, ...patch.Optimistic } : t));
        this.rebuildBoard();

        try {
            const entity = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                'MJ_BizApps_Tasks: Tasks',
                provider.CurrentUser,
            );
            await entity.InnerLoad(CompositeKey.FromID(event.Card.ID));
            if (patch.Mutated.Priority !== undefined) entity.Priority = patch.Mutated.Priority;
            if (patch.Mutated.TaskTypeStatusID !== undefined) entity.TaskTypeStatusID = patch.Mutated.TaskTypeStatusID;
            if (patch.Mutated.Status !== undefined) entity.Status = patch.Mutated.Status;
            if (patch.Mutated.PercentComplete !== undefined) entity.PercentComplete = patch.Mutated.PercentComplete;

            const saved = await entity.Save();
            if (!saved) {
                this.rollbackMove(previousTasks, entity.LatestResult?.CompleteMessage || patch.FallbackError);
                return;
            }
        } catch (err) {
            const message = err instanceof Error ? err.message : patch.FallbackError;
            this.rollbackMove(previousTasks, message);
            return;
        }

        if (patch.EmitStatusAfter && patch.Mutated.Status) {
            this.AfterStatusChange.emit({
                TaskID: event.Card.ID,
                NewStatus: patch.Mutated.Status,
                Card: event.Card,
            });
        }
        this.AfterTaskMutated.emit(patch.Mutated);
        if (this.Tasks === null) {
            await this.LoadTasks(true);
        }
    }

    private buildMovePatch(
        event: KanbanCardMovedEvent<KanbanTaskData>,
        crossLanePriority: TaskPriorityValue | undefined,
        beforeAlreadyChecked: boolean,
    ): {
        Optimistic: Partial<KanbanTaskData>;
        Mutated: KanbanTaskMutatedEvent;
        EmitStatusAfter: boolean;
        FallbackError: string;
    } | null {
        if (this.GroupBy === 'priority') {
            const nextPriority = event.ToColumn as TaskPriorityValue;
            return {
                Optimistic: { Priority: nextPriority },
                Mutated: { TaskID: event.Card.ID, Priority: nextPriority },
                EmitStatusAfter: false,
                FallbackError: 'Priority update was refused.',
            };
        }

        if (this.GroupBy === 'workflow') {
            const stage = this.workflowStatuses.find((s) => UUIDsEqual(s.ID, event.ToColumn));
            const targetMacro: TaskStatusValue = stage ? stage.MacroStatus : 'Open';
            if (!beforeAlreadyChecked) {
                const before = new BeforeKanbanStatusChangeEvent(event.Card.ID, event.FromColumn, targetMacro, event.Card);
                this.BeforeStatusChange.emit(before);
                if (before.Cancel) return null;
            }
            return {
                Optimistic: {
                    Status: targetMacro,
                    TaskTypeStatusID: stage ? stage.ID : null,
                    TaskTypeStatus: stage ? stage.Name : null,
                    ...(targetMacro === 'Completed' ? { PercentComplete: 100 } : {}),
                    ...(crossLanePriority ? { Priority: crossLanePriority } : {}),
                },
                Mutated: {
                    TaskID: event.Card.ID,
                    Status: targetMacro,
                    TaskTypeStatusID: stage ? stage.ID : null,
                    TaskTypeStatusName: stage ? stage.Name : null,
                    ...(targetMacro === 'Completed' ? { PercentComplete: 100 } : {}),
                    ...(crossLanePriority ? { Priority: crossLanePriority } : {}),
                },
                EmitStatusAfter: true,
                FallbackError: 'The stage change was refused.',
            };
        }

        const nextStatus = event.ToColumn as TaskStatusValue;
        if (!beforeAlreadyChecked) {
            const before = new BeforeKanbanStatusChangeEvent(event.Card.ID, event.FromColumn, nextStatus, event.Card);
            this.BeforeStatusChange.emit(before);
            if (before.Cancel) return null;
        }
        return {
            Optimistic: {
                Status: nextStatus,
                ...(crossLanePriority ? { Priority: crossLanePriority } : {}),
            },
            Mutated: {
                TaskID: event.Card.ID,
                Status: nextStatus,
                ...(crossLanePriority ? { Priority: crossLanePriority } : {}),
            },
            EmitStatusAfter: true,
            FallbackError: 'The status change was refused.',
        };
    }

    private rollbackMove(previousTasks: KanbanTaskData[], message: string): void {
        this.rawTasks = previousTasks;
        this.moveError = message;
        this.rebuildBoard();
    }

    public onCardClicked(card: KanbanCardData<KanbanTaskData>): void {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        this.TaskClicked.emit(card.ID);
        this.TaskRowClicked.emit({ ID: card.ID, Name: card.Title });
    }

    public onCardDoubleClicked(card: KanbanCardData<KanbanTaskData>): void {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
        this.TaskDoubleClicked.emit(card.ID);
    }
}
