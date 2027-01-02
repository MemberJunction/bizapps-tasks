import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ContentChild,
    EventEmitter,
    Input,
    OnChanges,
    OnDestroy,
    Output,
    SimpleChanges,
    TemplateRef,
    inject,
} from '@angular/core';
import { DatePipe, NgTemplateOutlet } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { CompositeKey, Metadata, RunView, type IMetadataProvider, type IRunViewProvider, type RunViewParams } from '@memberjunction/core';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import { BaseFormsModule } from '@memberjunction/ng-base-forms';
import { SharedService } from '@memberjunction/ng-shared';
import {
    MJButtonDirective,
    MJProgressBarComponent,
    MJTabNavComponent,
    type TabConfig,
} from '@memberjunction/ng-ui-components';
import {
    FormatTaskActivityTypeLabel,
    FormatTaskStatusLabel,
    LoadWorkspaceProjectsForTask,
    MJ_PROJECTS_ENTITY_NAME,
    MergeTaskConfiguration,
    ParseTaskConfiguration,
    ResolveTaskUiArchetype,
    SerializeTaskConfiguration,
    TaskOrchestrationService,
    TasksEngineBase,
    type TaskConfiguration,
    type WorkspaceProjectSummary,
} from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskCommentEntity,
    mjBizAppsTasksTaskDependencyEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskLinkEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    TaskAdaptiveSpotlightComponent,
    TaskCompletionRingComponent,
    TaskWorkflowStepperComponent,
    type TaskAdaptiveSpotlightInput,
    type TaskApprovalActionEvent,
    type TaskAssignmentStatusValue,
    type TaskOkrCheckInSubmitEvent,
    type TaskPriorityValue,
    type TaskStatusValue,
    type TaskWidgetLinkedRecord,
    type TaskWidgetTypeStatus,
} from '@mj-biz-apps/tasks-ng-widgets';
import { SaveTaskCheckIn } from '../../save-task-check-in';
import { OpenTaskRecord } from '../../open-task-record';
import { RoleAssigneeName } from '../../role-assignees';
import { LoadTaskRecordLinks, ResolveTaskRecordLinksFromRows, type TaskLinkRow, type TaskRecordLink } from '../../task-record-links';
import {
    EnsureTasksEngineLoaded,
    MapTaskTypeStatusesToWidget,
    RunViewsBatch,
} from '../../tasks-engine.helper';
import {
    FormatPendingSuggestionTooltip,
    TaskFieldSuggestionsHelper,
    type TaskPendingSuggestionsSummary,
} from '../../task-field-suggestions.helper';
import { RecordLinkPickerDialogComponent } from '../record-link-picker/record-link-picker-dialog.component';
import { TaskTimeEffortComponent } from '../task-time-effort/task-time-effort.component';
import type { TaskAssigneeInfo } from '../task-assignee-list/task-assignee-list.component';
import type { TaskDetailContributionLink } from '../../task-detail-contribution';
import { TaskDetailContributionsSlotComponent } from './task-detail-contributions-slot.component';

export interface ActivityEntry {
    Type: 'activity' | 'comment';
    Timestamp: Date;
    PersonName?: string;
    Content: string;
    ActivityType?: string;
}

interface DetailAssignmentRow {
    ID: string;
    AssigneeEntityID: string;
    AssigneeRecordID: string;
    RoleID: string | null;
    Status: TaskAssignmentStatusValue;
}

interface DetailActivityRow {
    __mj_CreatedAt: Date;
    PersonID: string | null;
    ActivityType: string;
    Description: string | null;
}

interface DetailCommentRow {
    __mj_CreatedAt: Date;
    PersonID: string;
    Content: string;
}

interface DetailDependencyRow {
    DependsOnTask: string;
}

interface InspectorAssigneeRow extends TaskAssigneeInfo {
    AssignmentID: string;
    AssigneeEntityName: string;
}

interface ChildSubtaskRow {
    ID: string;
    Name: string;
    Status: TaskStatusValue;
    Priority: TaskPriorityValue;
    PercentComplete: number;
}

export class BeforeCommentPostedEvent {
    Cancel = false;
    constructor(
        public TaskID: string,
        public Content: string,
    ) {}
}

/** Template context passed to `<bizapps-task-detail-panel>` `#detailTopExtension`. */
export interface TaskDetailTopExtensionContext {
    $implicit: string;
    taskId: string;
}

/**
 * Zero-Bounce Inline Task Inspector (L3 Explorer component).
 *
 * Single-click any task anywhere to inspect AND edit in place without a
 * View → Edit detour: 1-click completion ring, inline editable title, clickable
 * `TaskTypeStatus` stepper, Adaptive Spotlight (Approval gate / OKR Check-In /
 * Blocker & Effort / SLA Risk), Connected Business Records, per-assignee status
 * cycling, inline sub-tasks, tabbed Comments | Activity, and non-shifting delete confirm.
 */
@Component({
    selector: 'bizapps-task-detail-panel',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [
        DatePipe,
        NgTemplateOutlet,
        FormsModule,
        BaseFormsModule,
        MJButtonDirective,
        MJProgressBarComponent,
        MJTabNavComponent,
        TaskCompletionRingComponent,
        TaskWorkflowStepperComponent,
        TaskAdaptiveSpotlightComponent,
        RecordLinkPickerDialogComponent,
        TaskTimeEffortComponent,
        TaskDetailContributionsSlotComponent,
    ],
    template: `
        @if (TaskID) {
            <div class="mjt-insp">
                @if (loading) {
                    <div class="mjt-insp-loading">Loading task...</div>
                } @else if (taskEntity) {
                    <!-- Top Action Bar -->
                    <div class="mjt-insp-topbar">
                        <div class="mjt-insp-crumbs">
                            @if (parentTaskName && taskEntity.ParentID) {
                                <span
                                    class="mjt-crumb-link"
                                    mjRecordLink
                                    [EntityName]="'MJ_BizApps_Tasks: Tasks'"
                                    [RecordID]="taskEntity.ParentID"
                                    [DisplayName]="parentTaskName">
                                    <i class="fa-solid fa-folder-open" aria-hidden="true"></i>
                                    {{ parentTaskName }}
                                </span>
                                <i class="fa-solid fa-chevron-right mjt-crumb-sep" aria-hidden="true"></i>
                            }
                            <span class="mjt-type-tag">{{ taskEntity.Type || 'Task' }}</span>
                            @for (proj of workspaceProjects; track proj.ProjectID) {
                                <span
                                    class="mjt-workspace-project-pill"
                                    data-field="workspace-project"
                                    mjRecordLink
                                    [EntityName]="ProjectsEntityName"
                                    [RecordID]="proj.ProjectID"
                                    [DisplayName]="proj.ProjectName"
                                    [Provider]="ProviderToUse"
                                    [attr.aria-label]="'Open Workspace Project: ' + proj.ProjectName">
                                    <i [class]="proj.ProjectIcon || 'fa-solid fa-folder-open'" aria-hidden="true"></i>
                                    <span class="mjt-workspace-project-pill__label">Workspace Project:</span>
                                    <span class="mjt-workspace-project-pill__name">{{ proj.ProjectName }}</span>
                                </span>
                            }
                        </div>

                        <div class="mjt-insp-actions">
                            @if (!ReadOnly) {
                                <span
                                    class="mjt-autosave-pill"
                                    [class.is-saving]="autoSaveState === 'saving'"
                                    [class.is-error]="autoSaveState === 'error'"
                                    role="status">
                                    <i
                                        class="fa-solid"
                                        [class.fa-spinner]="autoSaveState === 'saving'"
                                        [class.fa-spin]="autoSaveState === 'saving'"
                                        [class.fa-triangle-exclamation]="autoSaveState === 'error'"
                                        [class.fa-check]="autoSaveState !== 'saving' && autoSaveState !== 'error'"
                                        aria-hidden="true"></i>
                                    <span>{{ autoSaveState === 'saving' ? 'Saving...' : autoSaveState === 'error' ? 'Save failed' : 'Auto-saved' }}</span>
                                </span>
                            }
                            @if (showStandardFieldsToggle) {
                                <button
                                    type="button"
                                    mjButton
                                    variant="flat"
                                    size="sm"
                                    data-testid="toggle-standard-fields"
                                    (click)="toggleStandardBodyView()">
                                    <i class="fa-solid" [class.fa-sliders]="!showStandardBodyOverride" [class.fa-layer-group]="showStandardBodyOverride" aria-hidden="true"></i>
                                    <span>{{ showStandardBodyOverride ? 'Show custom view' : 'Show standard fields' }}</span>
                                </button>
                            }
                            @if (ShowOpenForm) {
                                <button type="button" mjButton variant="outline" size="sm" (click)="onOpenFullRecord()" title="Open full Task record">
                                    <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i>
                                    <span>Open Form</span>
                                </button>
                            }
                            @if (ShowDelete && !ReadOnly) {
                                @if (!confirmingDelete) {
                                    <button type="button" mjButton variant="flat" size="sm" aria-label="Delete task" (click)="confirmingDelete = true">
                                        <i class="fa-solid fa-trash" aria-hidden="true"></i>
                                    </button>
                                } @else {
                                    <span class="mjt-del-inline">
                                        <button type="button" mjButton variant="danger" size="sm" (click)="onDelete()">Delete</button>
                                        <button type="button" mjButton variant="flat" size="sm" (click)="confirmingDelete = false">Cancel</button>
                                    </span>
                                }
                            }
                        </div>
                    </div>

                    <!-- Tactile Ring + Inline Editable Title -->
                    <div class="mjt-insp-hero">
                        <mjt-completion-ring
                            [Status]="taskEntity.Status"
                            [TaskName]="taskEntity.Name"
                            Size="lg"
                            [Disabled]="ReadOnly || busy"
                            (Toggled)="onToggleComplete($event)">
                        </mjt-completion-ring>
                        <input
                            type="text"
                            class="mjt-insp-title-input"
                            [(ngModel)]="draftTitle"
                            [disabled]="ReadOnly"
                            aria-label="Task title"
                            (blur)="saveInlineTitle()"
                            (keydown.enter)="saveInlineTitle()" />
                    </div>

                    <!-- Clickable TaskTypeStatus Stepper -->
                    @if (typeStatuses.length > 0) {
                        <mjt-workflow-stepper
                            [Statuses]="typeStatuses"
                            [ActiveStatusID]="taskEntity.TaskTypeStatusID"
                            [ReadOnly]="ReadOnly || busy"
                            (StageSelected)="onStageSelected($event)">
                        </mjt-workflow-stepper>
                    }

                    <!-- Optional Host Extension Slot (e.g. linked PR/Issue badge) -->
                    @if (EffectiveDetailTopExtensionTemplate && TaskID) {
                        <div class="mjt-insp-top-ext">
                            <ng-container
                                *ngTemplateOutlet="
                                    EffectiveDetailTopExtensionTemplate;
                                    context: { $implicit: TaskID, taskId: TaskID }
                                ">
                            </ng-container>
                        </div>
                    }

                    <!-- Inline Editable Meta Strip (Status / Priority / Due) -->
                    <div class="mjt-meta-bar">
                        <select
                            class="mjt-meta-sel"
                            [ngModel]="taskEntity.Status"
                            [disabled]="ReadOnly || busy"
                            aria-label="Status"
                            (ngModelChange)="updateScalarField('Status', $event)">
                            <option value="Open">Open</option>
                            <option value="InProgress">In Progress</option>
                            <option value="Blocked">Blocked</option>
                            <option value="Completed">Completed</option>
                            <option value="Cancelled">Cancelled</option>
                        </select>

                        <select
                            class="mjt-meta-sel"
                            [ngModel]="taskEntity.Priority"
                            [disabled]="ReadOnly || busy"
                            aria-label="Priority"
                            (ngModelChange)="updateScalarField('Priority', $event)">
                            <option value="Low">Low Priority</option>
                            <option value="Medium">Medium Priority</option>
                            <option value="High">High Priority</option>
                            <option value="Critical">Critical Priority</option>
                        </select>

                        <input
                            type="date"
                            class="mjt-meta-sel"
                            [ngModel]="dueDateInput"
                            [disabled]="ReadOnly || busy"
                            aria-label="Due date"
                            (ngModelChange)="updateDueDate($event)" />

                        @if (organizations.length > 0) {
                            <select
                                class="mjt-meta-sel"
                                [ngModel]="taskEntity.OrganizationID"
                                [disabled]="ReadOnly || busy"
                                aria-label="Organization"
                                (ngModelChange)="updateOrganization($event)">
                                <option [ngValue]="null">No organization</option>
                                @for (org of organizations; track org.ID) {
                                    <option [value]="org.ID">{{ org.LinkedCompanyID ? '★ ' + org.Name : org.Name }}</option>
                                }
                            </select>
                        }
                    </div>

                    <!-- Body Takeover Plugin Slot (mode: 'replace-body' — 0px when no replacement matches) -->
                    <div
                        class="mjt-body-replacement"
                        data-section="body-replacement"
                        [hidden]="!bodyReplacementMounted || showStandardBodyOverride">
                        <bizapps-task-detail-contributions
                            ModeFilter="replace-body"
                            [TaskID]="TaskID"
                            [TaskEntity]="taskEntity"
                            [TaskLinks]="contributionLinks"
                            [TaskTypeCode]="taskTypeCode"
                            [TaskConfiguration]="parsedTaskConfiguration"
                            [SaveTaskConfiguration]="activeSaveTaskConfiguration"
                            [Provider]="ProviderToUse"
                            [ReadOnly]="ReadOnly"
                            [OpenEntityRecord]="openEntityRecordByName"
                            (MountedCountChange)="onBodyReplacementMountedCountChange($event)">
                        </bizapps-task-detail-contributions>
                    </div>

                    @if (showStandardBody) {
                        <!-- Assigned To (promoted alongside Status / Priority / Due Date at top of primary details) -->
                        <div class="mjt-block" data-section="assigned-to">
                            <span class="mjt-block-label">Assigned To</span>
                            @if (assignees.length === 0) {
                                <span class="mjt-muted">Unassigned</span>
                            } @else {
                                <div class="mjt-assignee-list">
                                    @for (a of assignees; track a.AssignmentID) {
                                        <div class="mjt-assignee-row">
                                            <span
                                                class="mjt-assignee-name"
                                                mjRecordLink
                                                [EntityName]="a.AssigneeEntityName"
                                                [RecordID]="a.AssigneeRecordID"
                                                [DisplayName]="a.DisplayName"
                                                [Provider]="ProviderToUse">
                                                {{ a.DisplayName }}
                                            </span>
                                            @if (a.RoleName) {
                                                <span class="mjt-role-tag">{{ a.RoleName }}</span>
                                            }
                                            <button
                                                type="button"
                                                class="mjt-assignee-status-pill"
                                                [class]="'mjt-status-pill--' + a.Status.toLowerCase()"
                                                [disabled]="ReadOnly || busy"
                                                [title]="'Assignee status: ' + formatStatus(a.Status) + ' — click to cycle'"
                                                (click)="cycleAssigneeStatus(a)">
                                                <span class="mjt-status-dot" aria-hidden="true"></span>
                                                <span>{{ formatStatus(a.Status) }}</span>
                                                <i class="fa-solid fa-caret-down mjt-status-caret" aria-hidden="true"></i>
                                            </button>
                                        </div>
                                    }
                                </div>
                            }
                        </div>

                        <!-- Adaptive Spotlight (0px on simple General tasks!) -->
                        <mjt-adaptive-spotlight
                            [Data]="spotlightData"
                            [Busy]="busy"
                            [ReadOnly]="ReadOnly"
                            (ApprovalSubmitted)="onApprovalSubmitted($event)"
                            (CheckInSubmitted)="onCheckInSubmitted($event)"
                            (LinkedRecordClicked)="openLinkedRecord($event)">
                        </mjt-adaptive-spotlight>

                        <!-- Pending AI / Ambient Field Suggestions -->
                        @if (pendingSuggestionSummary && pendingSuggestionSummary.pendingCount > 0) {
                            <div class="mjt-suggestions-banner" [attr.title]="pendingSuggestionTooltip">
                                <i class="fa-solid fa-wand-magic-sparkles" aria-hidden="true"></i>
                                <div class="mjt-suggestions-body">
                                    <strong>{{ pendingSuggestionTooltip }}</strong>
                                    @if (pendingSuggestionSummary.topPreviewLabel) {
                                        <p>{{ pendingSuggestionSummary.topPreviewLabel }}</p>
                                    }
                                </div>
                                @if (ShowOpenForm) {
                                    <button type="button" mjButton variant="outline" size="sm" (click)="onOpenFullRecord()">
                                        Review
                                    </button>
                                }
                            </div>
                        }

                        <!-- Inline Editable Description -->
                        @if (!parsedTaskConfiguration.DisplayOptions?.HideDescription) {
                            <div class="mjt-block">
                                <label class="mjt-block-label" for="mjtInspDesc">Description</label>
                                @if (ReadOnly) {
                                    <p class="mjt-desc">{{ taskEntity.Description || 'No description yet.' }}</p>
                                } @else {
                                    <textarea
                                        id="mjtInspDesc"
                                        rows="3"
                                        class="mjt-desc-input"
                                        [(ngModel)]="draftDescription"
                                        [disabled]="busy"
                                        placeholder="Add context, links, or acceptance criteria..."
                                        (blur)="saveInlineDescription()"></textarea>
                                }
                            </div>
                        }

                        <!-- Connected Business Records -->
                        <div class="mjt-block">
                            <div class="mjt-block-head">
                                <span class="mjt-block-label">Connected Business Records</span>
                                @if (!ReadOnly) {
                                    <button type="button" mjButton variant="flat" size="sm" (click)="showLinkPicker = true">
                                        <i class="fa-solid fa-link" aria-hidden="true"></i> Link
                                    </button>
                                }
                            </div>
                            @if (linkedRecords.length === 0) {
                                <span class="mjt-muted">No connected records yet.</span>
                            } @else {
                                <div class="mjt-links-wrap">
                                    @for (rec of linkedRecords; track rec.EntityName + ':' + rec.RecordID) {
                                        <button type="button" class="mjt-rec-chip" (click)="openLinkedRecord(rec)">
                                            <i [class]="rec.IconClass || 'fa-solid fa-arrow-up-right-from-square'" aria-hidden="true"></i>
                                            <span>{{ rec.DisplayName }}</span>
                                        </button>
                                    }
                                </div>
                            }
                        </div>

                        <!-- Time & Effort -->
                        @if (ShowTimeEffort && !parsedTaskConfiguration.DisplayOptions?.HideTimeEffort) {
                            <bizapps-task-time-effort
                                [TaskID]="TaskID"
                                [PersonID]="PersonID"
                                [ReadOnly]="ReadOnly">
                            </bizapps-task-time-effort>
                        }

                        <!-- Work Breakdown (Sub-tasks) -->
                        @if (!parsedTaskConfiguration.DisplayOptions?.HideSubtasks) {
                            <div class="mjt-block">
                                <div class="mjt-block-head">
                                    <span class="mjt-block-label">Sub-tasks ({{ completedSubtasksCount }}/{{ subtasks.length }})</span>
                                </div>
                                @if (subtasks.length > 0) {
                                    <mj-progress-bar [Value]="subtasksPercent"></mj-progress-bar>
                                    <div class="mjt-sub-list">
                                        @for (child of subtasks; track child.ID) {
                                            <div class="mjt-sub-row">
                                                <mjt-completion-ring
                                                    [Status]="child.Status"
                                                    [TaskName]="child.Name"
                                                    [Disabled]="ReadOnly || busy"
                                                    (Toggled)="toggleSubtaskComplete(child, $event)">
                                                </mjt-completion-ring>
                                                <span
                                                    class="mjt-sub-name"
                                                    [class.is-done]="child.Status === 'Completed'"
                                                    (click)="openSubtask(child.ID)">
                                                    {{ child.Name }}
                                                </span>
                                            </div>
                                        }
                                    </div>
                                }
                                @if (!ReadOnly) {
                                    <div class="mjt-inline-add">
                                        <input
                                            type="text"
                                            class="mjt-inline-inp"
                                            [(ngModel)]="newSubtaskTitle"
                                            placeholder="Break down into a sub-task..."
                                            aria-label="New sub-task title"
                                            (keydown.enter)="addSubtask()" />
                                        <button type="button" mjButton variant="outline" size="sm" [disabled]="!newSubtaskTitle.trim() || busy" (click)="addSubtask()">
                                            Add
                                        </button>
                                    </div>
                                }
                            </div>
                        }

                        <!-- Tabbed Comments | Activity Stream -->
                        <div class="mjt-block">
                            <mj-tab-nav
                                [Tabs]="streamTabs"
                                [ActiveKey]="activeStreamTab"
                                (TabChange)="activeStreamTab = $event">
                            </mj-tab-nav>

                            @if (activeStreamTab === 'comments' && !ReadOnly) {
                                <div class="mjt-inline-add">
                                    <input
                                        type="text"
                                        class="mjt-inline-inp"
                                        [(ngModel)]="newComment"
                                        placeholder="Write a comment..."
                                        (keydown.enter)="PostComment()" />
                                    <button type="button" mjButton variant="primary" size="sm" [disabled]="!newComment.trim()" (click)="PostComment()">
                                        Post
                                    </button>
                                </div>
                                @if (commentError) {
                                    <div class="mjt-err" role="alert">{{ commentError }}</div>
                                }
                            }

                            <div class="mjt-stream">
                                @for (entry of filteredTimeline; track entry.Timestamp.getTime() + entry.Content) {
                                    <div class="mjt-stream-item" [class.is-comment]="entry.Type === 'comment'">
                                        <div class="mjt-stream-meta">
                                            <span class="mjt-stream-who">{{ entry.PersonName || 'System' }}</span>
                                            <span class="mjt-stream-when">{{ entry.Timestamp | date:'MMM d, h:mm a' }}</span>
                                        </div>
                                        <div class="mjt-stream-text">{{ entry.Content }}</div>
                                    </div>
                                }
                                @if (filteredTimeline.length === 0) {
                                    <span class="mjt-muted">
                                        {{ activeStreamTab === 'comments' ? 'No comments yet.' : 'No activity logged yet.' }}
                                    </span>
                                }
                            </div>
                        </div>
                    }

                    <!-- Dynamic Downstream App Contributions (mode: 'append' — rendered below body; 0px when no contributions match) -->
                    <bizapps-task-detail-contributions
                        ModeFilter="append"
                        [TaskID]="TaskID"
                        [TaskEntity]="taskEntity"
                        [TaskLinks]="contributionLinks"
                        [TaskTypeCode]="taskTypeCode"
                        [TaskConfiguration]="parsedTaskConfiguration"
                        [SaveTaskConfiguration]="activeSaveTaskConfiguration"
                        [Provider]="ProviderToUse"
                        [ReadOnly]="ReadOnly"
                        [OpenEntityRecord]="openEntityRecordByName">
                    </bizapps-task-detail-contributions>
                }

                <bizapps-record-link-picker-dialog
                    [Visible]="showLinkPicker"
                    (RecordSelected)="onLinkRecordSelected($event)"
                    (Cancelled)="showLinkPicker = false">
                </bizapps-record-link-picker-dialog>
            </div>
        }
    `,
    styles: [`
        :host {
            display: block;
            font-family: var(--mj-font-family);
            color: var(--mj-text-primary);
        }
        .mjt-insp {
            padding: 16px 20px 80px;
            display: flex;
            flex-direction: column;
            gap: 14px;
        }
        .mjt-autosave-pill {
            display: inline-flex;
            align-items: center;
            gap: 5px;
            padding: 3px 9px;
            border-radius: var(--mj-radius-full, 9999px);
            background: var(--mj-status-success-bg);
            color: var(--mj-status-success-text);
            border: 1px solid color-mix(in oklab, var(--mj-status-success) 28%, transparent);
            font-size: 11px;
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-autosave-pill.is-saving {
            background: var(--mj-status-info-bg);
            color: var(--mj-status-info-text);
            border-color: color-mix(in oklab, var(--mj-status-info) 28%, transparent);
        }
        .mjt-autosave-pill.is-error {
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border-color: color-mix(in oklab, var(--mj-status-error) 28%, transparent);
        }
        .mjt-insp-loading {
            padding: 48px 16px;
            text-align: center;
            color: var(--mj-text-muted);
        }
        .mjt-insp-topbar {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
            flex-wrap: wrap;
        }
        .mjt-insp-crumbs {
            display: flex;
            align-items: center;
            gap: 6px;
            min-width: 0;
            flex-wrap: wrap;
        }
        .mjt-crumb-link {
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-medium, 500);
            color: var(--mj-text-link);
            cursor: pointer;
            display: inline-flex;
            align-items: center;
            gap: 4px;
        }
        .mjt-crumb-sep {
            font-size: 9px;
            color: var(--mj-text-disabled);
        }
        .mjt-type-tag {
            font-size: 11px;
            font-weight: var(--mj-font-semibold, 600);
            padding: 2px 8px;
            border-radius: var(--mj-radius-full, 9999px);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-secondary);
            border: 1px solid var(--mj-border-default);
        }
        .mjt-insp-actions,
        .mjt-del-inline {
            display: flex;
            align-items: center;
            gap: 6px;
        }
        .mjt-insp-hero {
            display: flex;
            align-items: center;
            gap: 10px;
            min-width: 0;
            width: 100%;
        }
        .mjt-insp-title-input {
            flex: 1 1 0%;
            min-width: 0;
            width: 100%;
            box-sizing: border-box;
            border: 1px solid transparent;
            border-radius: var(--mj-radius-md, 8px);
            background: transparent;
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: clamp(15px, 4vw, 18px);
            font-weight: var(--mj-font-bold, 700);
            padding: 4px 6px;
            margin-left: -6px;
            text-overflow: ellipsis;
            transition: border-color 140ms ease, background 140ms ease;
        }
        .mjt-insp-title-input:hover:not(:disabled) {
            background: var(--mj-bg-surface-sunken);
        }
        .mjt-insp-title-input:focus {
            outline: none;
            background: var(--mj-bg-surface);
            border-color: var(--mj-brand-primary);
        }
        .mjt-meta-bar {
            display: flex;
            align-items: center;
            gap: 8px;
            flex-wrap: wrap;
        }
        .mjt-workspace-project-pill {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
            padding: var(--mj-space-0-5) var(--mj-space-2);
            border-radius: var(--mj-radius-pill);
            border: 1px solid var(--mj-status-info-border);
            background: var(--mj-status-info-bg);
            color: var(--mj-status-info-text);
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-medium);
            cursor: pointer;
        }
        .mjt-workspace-project-pill:hover {
            border-color: var(--mj-brand-primary);
            color: var(--mj-text-link);
            background: var(--mj-bg-surface-hover);
        }
        .mjt-workspace-project-pill__label {
            color: var(--mj-text-muted);
            font-weight: var(--mj-font-normal);
        }
        .mjt-workspace-project-pill__name {
            font-weight: var(--mj-font-semibold);
        }
        .mjt-meta-sel {
            padding: 5px 10px;
            min-height: 32px;
            border-radius: var(--mj-radius-md, 8px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-block {
            display: flex;
            flex-direction: column;
            gap: 8px;
            padding-top: 10px;
            border-top: 1px solid var(--mj-border-subtle);
        }
        .mjt-block-head {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
        }
        .mjt-block-label {
            font-size: 11px;
            font-weight: var(--mj-font-bold, 700);
            text-transform: uppercase;
            letter-spacing: 0.05em;
            color: var(--mj-text-muted);
        }
        .mjt-hint {
            font-weight: var(--mj-font-normal, 400);
            text-transform: none;
            letter-spacing: 0;
        }
        .mjt-desc {
            margin: 0;
            font-size: var(--mj-text-sm, 14px);
            color: var(--mj-text-secondary);
            line-height: 1.5;
            white-space: pre-wrap;
        }
        .mjt-desc-input {
            width: 100%;
            box-sizing: border-box;
            padding: 8px 10px;
            border: 1px solid var(--mj-border-subtle);
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-sm, 14px);
            line-height: 1.5;
            resize: vertical;
            transition: border-color 140ms ease, background 140ms ease;
        }
        .mjt-desc-input:hover:not(:disabled) {
            border-color: var(--mj-border-strong);
        }
        .mjt-desc-input:focus {
            outline: none;
            background: var(--mj-bg-surface);
            border-color: var(--mj-brand-primary);
            box-shadow: 0 0 0 3px color-mix(in oklab, var(--mj-brand-primary) 16%, transparent);
        }
        .mjt-muted {
            font-size: var(--mj-text-xs, 12px);
            color: var(--mj-text-muted);
            font-style: italic;
        }
        .mjt-suggestions-banner {
            display: flex;
            align-items: center;
            gap: 10px;
            padding: 10px 12px;
            background: var(--mj-status-info-bg);
            border-radius: var(--mj-radius-md, 8px);
            border: 1px solid color-mix(in srgb, var(--mj-status-info) 30%, transparent);
        }
        .mjt-suggestions-banner i { color: var(--mj-status-info); font-size: 14px; flex-shrink: 0; }
        .mjt-suggestions-body { flex: 1; min-width: 0; }
        .mjt-suggestions-body strong { display: block; font-size: 12px; color: var(--mj-status-info-text); }
        .mjt-suggestions-body p { margin: 2px 0 0; font-size: 11.5px; color: var(--mj-text-secondary); }
        .mjt-links-wrap {
            display: flex;
            align-items: center;
            gap: 6px;
            flex-wrap: wrap;
        }
        .mjt-rec-chip {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 4px 10px;
            border-radius: var(--mj-radius-sm, 4px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-link);
            font-family: inherit;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-medium, 500);
            cursor: pointer;
        }
        .mjt-rec-chip:hover {
            border-color: var(--mj-brand-primary);
            background: var(--mj-bg-surface-hover);
        }
        .mjt-assignee-list,
        .mjt-sub-list,
        .mjt-stream {
            display: flex;
            flex-direction: column;
            gap: 6px;
        }
        .mjt-assignee-row,
        .mjt-sub-row {
            display: flex;
            align-items: center;
            gap: 8px;
            padding: 6px 8px;
            border-radius: var(--mj-radius-sm, 6px);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle);
        }
        .mjt-assignee-status-pill {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            min-height: 32px;
            padding: 4px 10px;
            border-radius: var(--mj-radius-full, 9999px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: 11.5px;
            font-weight: var(--mj-font-semibold, 600);
            cursor: pointer;
            flex-shrink: 0;
            transition: border-color 140ms ease, background 140ms ease;
        }
        .mjt-assignee-status-pill:hover:not(:disabled) {
            border-color: var(--mj-brand-primary);
        }
        .mjt-assignee-status-pill:disabled { opacity: 0.6; cursor: not-allowed; }
        .mjt-status-dot {
            width: 8px; height: 8px; border-radius: 50%; flex-shrink: 0;
            background: var(--mj-text-muted);
        }
        .mjt-status-caret { font-size: 10px; opacity: 0.7; }
        .mjt-status-pill--pending {
            background: var(--mj-bg-surface);
            color: var(--mj-text-secondary);
        }
        .mjt-status-pill--pending .mjt-status-dot {
            background: transparent;
            border: 2px solid var(--mj-text-muted);
            box-sizing: border-box;
        }
        .mjt-status-pill--inprogress {
            background: var(--mj-status-info-bg);
            color: var(--mj-status-info-text);
            border-color: color-mix(in oklab, var(--mj-status-info) 30%, transparent);
        }
        .mjt-status-pill--inprogress .mjt-status-dot { background: var(--mj-brand-primary); }
        .mjt-status-pill--completed {
            background: var(--mj-status-success-bg);
            color: var(--mj-status-success-text);
            border-color: color-mix(in oklab, var(--mj-status-success) 30%, transparent);
        }
        .mjt-status-pill--completed .mjt-status-dot { background: var(--mj-status-success); }
        @media (max-width: 640px) {
            .mjt-assignee-status-pill { min-height: 34px; padding: 5px 12px; }
        }
        .mjt-assignee-name,
        .mjt-sub-name {
            flex: 1;
            min-width: 0;
            font-size: var(--mj-text-sm, 14px);
            font-weight: var(--mj-font-medium, 500);
            color: var(--mj-text-primary);
            cursor: pointer;
        }
        .mjt-sub-name.is-done {
            text-decoration: line-through;
            color: var(--mj-text-muted);
        }
        .mjt-role-tag {
            font-size: 11px;
            padding: 1px 7px;
            border-radius: var(--mj-radius-full, 9999px);
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            color: var(--mj-text-secondary);
        }
        .mjt-assignee-status {
            font-size: 11px;
            color: var(--mj-text-muted);
        }
        .mjt-inline-add {
            display: flex;
            align-items: center;
            gap: 6px;
        }
        .mjt-inline-inp {
            flex: 1;
            min-width: 0;
            padding: 7px 10px;
            border: 1px solid var(--mj-border-strong);
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-sm, 14px);
        }
        .mjt-stream-item {
            padding: 8px 10px;
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle);
            display: flex;
            flex-direction: column;
            gap: 4px;
        }
        .mjt-stream-item.is-comment {
            background: var(--mj-bg-surface);
            border-color: var(--mj-border-default);
        }
        .mjt-stream-meta {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
            font-size: 11px;
            color: var(--mj-text-muted);
        }
        .mjt-stream-who {
            font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-secondary);
        }
        .mjt-stream-text {
            font-size: var(--mj-text-xs, 12px);
            color: var(--mj-text-primary);
            line-height: 1.45;
        }
        .mjt-body-replacement {
            display: flex;
            flex-direction: column;
            gap: 12px;
        }
        .mjt-body-replacement[hidden] {
            display: none;
        }
        .mjt-err {
            padding: 8px 10px;
            border-radius: var(--mj-radius-sm, 4px);
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            font-size: var(--mj-text-xs, 12px);
        }
    `],
})
export class TaskDetailPanelComponent implements OnChanges, OnDestroy {
    @Input() Provider: IMetadataProvider | null = null;
    @Input() TaskID: string | null = null;
    @Input() PersonID: string | null = null;
    @Input() ShowDelete = false;
    @Input() ReadOnly = false;
    /** Controls visibility of the Explorer "Open Form" button. */
    @Input() ShowOpenForm = true;
    /** Controls visibility of the Time & Effort tracking section. */
    @Input() ShowTimeEffort = true;
    /** Optional forwarded template for `#detailTopExtension` (e.g. from TaskPanelComponent). */
    @Input() DetailTopExtensionTemplate: TemplateRef<TaskDetailTopExtensionContext> | null = null;

    @ContentChild('detailTopExtension') public contentDetailTopExtension?: TemplateRef<TaskDetailTopExtensionContext>;

    public get EffectiveDetailTopExtensionTemplate(): TemplateRef<TaskDetailTopExtensionContext> | null {
        return this.contentDetailTopExtension ?? this.DetailTopExtensionTemplate ?? null;
    }

    public get ProviderToUse(): IMetadataProvider {
        return this.Provider ?? Metadata.Provider;
    }

    @Output() OpenRecordRequested = new EventEmitter<string>();
    @Output() EditRequested = new EventEmitter<string>();
    @Output() BeforeCommentPosted = new EventEmitter<BeforeCommentPostedEvent>();
    @Output() AfterCommentPosted = new EventEmitter<void>();
    @Output() TaskMutated = new EventEmitter<string>();
    @Output() Close = new EventEmitter<void>();
    @Output() DeleteRequested = new EventEmitter<string>();

    public taskEntity: mjBizAppsTasksTaskEntity | null = null;
    public draftTitle = '';
    public draftDescription = '';
    public autoSaveState: 'idle' | 'saving' | 'saved' | 'error' = 'saved';
    public confirmingDelete = false;
    public readonly ProjectsEntityName = MJ_PROJECTS_ENTITY_NAME;
    public parentTaskName: string | null = null;
    public workspaceProjects: WorkspaceProjectSummary[] = [];
    public assignees: InspectorAssigneeRow[] = [];
    public linkedRecords: TaskWidgetLinkedRecord[] = [];
    public contributionLinks: TaskDetailContributionLink[] = [];
    public taskTypeCode: string | null = null;
    public parsedTaskConfiguration: TaskConfiguration = {};
    public activeSaveTaskConfiguration: ((patch: Partial<TaskConfiguration>) => Promise<boolean>) | undefined = undefined;
    public bodyReplacementMounted = false;
    public showStandardBodyOverride = false;
    public subtasks: ChildSubtaskRow[] = [];
    public organizations: { ID: string; Name: string; LinkedCompanyID: string | null }[] = [];
    public typeStatuses: TaskWidgetTypeStatus[] = [];
    public spotlightData: TaskAdaptiveSpotlightInput | null = null;
    public timeline: ActivityEntry[] = [];
    public pendingSuggestionSummary: TaskPendingSuggestionsSummary | null = null;
    public pendingSuggestionTooltip = '';
    public loading = false;
    public busy = false;
    public showLinkPicker = false;
    public newSubtaskTitle = '';
    public newComment = '';
    public commentError = '';
    public activeStreamTab = 'comments';

    public readonly streamTabs: TabConfig[] = [
        { key: 'comments', label: 'Comments', icon: 'fa-regular fa-comments' },
        { key: 'activity', label: 'Activity', icon: 'fa-solid fa-clock-rotate-left' },
    ];

    private orchestration = new TaskOrchestrationService();
    private cdr = inject(ChangeDetectorRef);
    private destroyed = false;
    private contextGeneration = 0;
    private loadGeneration = 0;
    private mutationVersion = 0;
    private pendingEntityMutations = 0;
    private hadFailedMutationInBatch = false;
    private dirtyDraftTitle = false;
    private dirtyDraftDescription = false;
    private deferredSameTaskReloadGeneration: number | null = null;
    private entitySaveQueue: Promise<void> = Promise.resolve();

    public get showStandardBody(): boolean {
        return !this.bodyReplacementMounted || this.showStandardBodyOverride;
    }

    public get showStandardFieldsToggle(): boolean {
        return (
            this.bodyReplacementMounted &&
            this.parsedTaskConfiguration.DisplayOptions?.ShowStandardFieldsToggle !== false
        );
    }

    public onBodyReplacementMountedCountChange(count: number): void {
        const nextMounted = count > 0;
        if (this.bodyReplacementMounted !== nextMounted) {
            this.bodyReplacementMounted = nextMounted;
            if (!nextMounted) {
                this.showStandardBodyOverride = false;
            }
            this.cdr.markForCheck();
        }
    }

    public toggleStandardBodyView(): void {
        this.showStandardBodyOverride = !this.showStandardBodyOverride;
        this.cdr.markForCheck();
    }

    private invalidateTaskContext(): void {
        this.contextGeneration++;
        this.loadGeneration++;
        this.hadFailedMutationInBatch = false;
        this.dirtyDraftTitle = false;
        this.dirtyDraftDescription = false;
        this.deferredSameTaskReloadGeneration = null;
        this.taskEntity = null;
        this.workspaceProjects = [];
        this.activeSaveTaskConfiguration = undefined;
        this.bodyReplacementMounted = false;
        this.showStandardBodyOverride = false;
        this.taskTypeCode = null;
        this.parsedTaskConfiguration = {};
        this.busy = false;
        this.autoSaveState = 'saved';
    }

    private isConfigurationReadable(entity: mjBizAppsTasksTaskEntity): boolean {
        if (typeof entity.IsFieldReadableByActiveUser === 'function') {
            return entity.IsFieldReadableByActiveUser('Configuration');
        }
        return true;
    }

    private isConfigurationUpdatable(entity: mjBizAppsTasksTaskEntity): boolean {
        if (!this.isConfigurationReadable(entity)) {
            return false;
        }
        const configField = entity.Fields?.find((f) => f.CodeName === 'Configuration');
        if (configField?.ReadOnly) {
            return false;
        }
        const activeUser = entity.ContextCurrentUser ?? this.ProviderToUse.CurrentUser;
        if (entity.EntityInfo && typeof entity.EntityInfo.IsFieldUpdatableByUser === 'function' && activeUser) {
            return entity.EntityInfo.IsFieldUpdatableByUser('Configuration', activeUser);
        }
        return true;
    }

    private readParsedConfigurationSafely(entity: mjBizAppsTasksTaskEntity): TaskConfiguration {
        if (!this.isConfigurationReadable(entity)) {
            return {};
        }
        try {
            return ParseTaskConfiguration(entity.Configuration);
        } catch {
            return {};
        }
    }

    private enqueueTaskEntityMutation<T>(
        boundEntity: mjBizAppsTasksTaskEntity,
        boundContextGeneration: number,
        work: () => Promise<T>,
        fallbackValue: T,
    ): Promise<T> {
        if (this.pendingEntityMutations === 0) {
            this.hadFailedMutationInBatch = false;
        }
        this.pendingEntityMutations++;
        this.mutationVersion++;
        const run = this.entitySaveQueue.then(async (): Promise<T> => {
            try {
                if (
                    this.destroyed ||
                    this.ReadOnly ||
                    this.contextGeneration !== boundContextGeneration ||
                    this.taskEntity !== boundEntity
                ) {
                    return fallbackValue;
                }
                const result = await work();
                this.mutationVersion++;
                return result;
            } finally {
                this.pendingEntityMutations = Math.max(0, this.pendingEntityMutations - 1);
                if (this.pendingEntityMutations === 0) {
                    const shouldReload =
                        !this.destroyed &&
                        !this.hadFailedMutationInBatch &&
                        this.deferredSameTaskReloadGeneration === this.contextGeneration &&
                        Boolean(this.TaskID);
                    this.deferredSameTaskReloadGeneration = null;
                    this.hadFailedMutationInBatch = false;
                    if (shouldReload) {
                        void this.LoadTask(true);
                    }
                }
            }
        });
        this.entitySaveQueue = run.then(
            () => undefined,
            () => undefined,
        );
        return run;
    }

    private createSaveTaskConfigurationCallback(
        boundEntity: mjBizAppsTasksTaskEntity,
        boundContextGeneration: number,
    ): (patch: Partial<TaskConfiguration>) => Promise<boolean> {
        return (patch: Partial<TaskConfiguration>): Promise<boolean> => {
            if (this.ReadOnly || this.contextGeneration !== boundContextGeneration || this.taskEntity !== boundEntity) {
                return Promise.resolve(false);
            }
            return this.enqueueTaskEntityMutation(
                boundEntity,
                boundContextGeneration,
                async (): Promise<boolean> => {
                    if (!this.isConfigurationUpdatable(boundEntity)) {
                        return false;
                    }

                    let previousRaw: string | null = null;
                    let capturedPrevious = false;
                    this.autoSaveState = 'saving';
                    this.cdr.markForCheck();
                    try {
                        previousRaw = boundEntity.Configuration;
                        capturedPrevious = true;
                        const currentConfig = ParseTaskConfiguration(previousRaw);
                        const nextConfig = MergeTaskConfiguration(currentConfig, patch);
                        const nextRaw = SerializeTaskConfiguration(nextConfig);

                        boundEntity.Configuration = nextRaw;
                        const saved = await boundEntity.Save();
                        if (!saved) {
                            boundEntity.Configuration = previousRaw;
                            this.hadFailedMutationInBatch = true;
                            if (!this.destroyed && this.contextGeneration === boundContextGeneration && this.taskEntity === boundEntity) {
                                this.autoSaveState = 'error';
                                this.cdr.markForCheck();
                            }
                            return false;
                        }

                        if (!this.destroyed && this.contextGeneration === boundContextGeneration && this.taskEntity === boundEntity) {
                            this.parsedTaskConfiguration = nextConfig;
                            this.autoSaveState = 'saved';
                            this.TaskMutated.emit(boundEntity.ID);
                            this.cdr.markForCheck();
                        }
                        return true;
                    } catch {
                        this.hadFailedMutationInBatch = true;
                        if (capturedPrevious) {
                            try {
                                boundEntity.Configuration = previousRaw;
                            } catch {
                                // Ignore rollback failures if the field itself is write-denied.
                            }
                        }
                        if (!this.destroyed && this.contextGeneration === boundContextGeneration && this.taskEntity === boundEntity) {
                            this.autoSaveState = 'error';
                            this.cdr.markForCheck();
                        }
                        return false;
                    }
                },
                false,
            );
        };
    }

    public readonly saveTaskConfiguration = (patch: Partial<TaskConfiguration>): Promise<boolean> => {
        if (this.activeSaveTaskConfiguration) {
            return this.activeSaveTaskConfiguration(patch);
        }
        if (this.ReadOnly || !this.taskEntity) {
            return Promise.resolve(false);
        }
        return this.createSaveTaskConfigurationCallback(this.taskEntity, this.contextGeneration)(patch);
    };

    public get dueDateInput(): string {
        if (!this.taskEntity?.DueAt) return '';
        return new Date(this.taskEntity.DueAt).toISOString().split('T')[0];
    }

    public get completedSubtasksCount(): number {
        return this.subtasks.filter((s) => s.Status === 'Completed').length;
    }

    public get subtasksPercent(): number {
        if (this.subtasks.length === 0) return 0;
        return Math.round((this.completedSubtasksCount / this.subtasks.length) * 100);
    }

    public get filteredTimeline(): ActivityEntry[] {
        if (this.activeStreamTab === 'comments') {
            return this.timeline.filter((e) => e.Type === 'comment');
        }
        return this.timeline.filter((e) => e.Type === 'activity');
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (changes['TaskID'] || changes['Provider']) {
            this.invalidateTaskContext();
            if (this.TaskID) {
                void this.LoadTask();
            } else {
                this.loading = false;
                this.cdr.markForCheck();
            }
        }
    }

    public ngOnDestroy(): void {
        this.destroyed = true;
        this.invalidateTaskContext();
    }

    public formatStatus(status: string): string {
        return FormatTaskStatusLabel(status);
    }

    private createRunView(): RunView {
        const p = this.ProviderToUse;
        if (p && typeof (p as Partial<IRunViewProvider>).RunView === 'function') {
            return RunView.FromMetadataProvider(p);
        }
        return new RunView();
    }

    private async loadPeopleByIDs(ids: (string | null | undefined)[]): Promise<Map<string, string>> {
        const people = await TasksEngineBase.Instance.GetOrLoadPeopleByIds(ids, this.ProviderToUse);
        const map = new Map<string, string>();
        for (const [key, person] of people.entries()) {
            map.set(key, person.FullName);
        }
        return map;
    }

    public async LoadTask(isSameTaskRefresh = false): Promise<void> {
        if (this.destroyed || !this.TaskID) return;
        if (!isSameTaskRefresh) {
            this.contextGeneration++;
            this.hadFailedMutationInBatch = false;
            this.dirtyDraftTitle = false;
            this.dirtyDraftDescription = false;
            this.deferredSameTaskReloadGeneration = null;
            this.bodyReplacementMounted = false;
            this.showStandardBodyOverride = false;
            this.taskEntity = null;
            this.activeSaveTaskConfiguration = undefined;
            this.taskTypeCode = null;
            this.parsedTaskConfiguration = {};
            this.busy = false;
            this.autoSaveState = 'saved';
        }
        const activeContextGeneration = this.contextGeneration;
        const startingMutationVersion = this.mutationVersion;
        const generation = ++this.loadGeneration;
        const requestedTaskId = this.TaskID;
        const p = this.ProviderToUse;

        this.loading = !isSameTaskRefresh;
        this.confirmingDelete = false;
        this.pendingSuggestionSummary = null;
        this.pendingSuggestionTooltip = '';
        this.cdr.markForCheck();
        try {
            const loadEntityPromise = (async (): Promise<{ entity: mjBizAppsTasksTaskEntity | null; explicitlyFailed: boolean }> => {
                if (typeof p.GetEntityObject === 'function') {
                    const entity = await p.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
                    if (entity && typeof entity.InnerLoad === 'function') {
                        const ok = await entity.InnerLoad(CompositeKey.FromID(requestedTaskId));
                        if (ok === false) {
                            return { entity: null, explicitlyFailed: true };
                        }
                        return { entity, explicitlyFailed: false };
                    }
                }
                return { entity: null, explicitlyFailed: false };
            })();

            const [engine, orgs, entityLoadResult, suggestionResult] = await Promise.all([
                EnsureTasksEngineLoaded(p),
                TasksEngineBase.Instance.GetOrLoadActiveOrganizations(p).catch(() => []),
                loadEntityPromise,
                this.fetchPendingSuggestionsForTask(requestedTaskId, p).catch(() => null),
            ]);

            if (this.destroyed || this.loadGeneration !== generation || this.contextGeneration !== activeContextGeneration) {
                return;
            }
            if (isSameTaskRefresh && (this.pendingEntityMutations > 0 || this.mutationVersion !== startingMutationVersion)) {
                if (this.pendingEntityMutations > 0) {
                    this.deferredSameTaskReloadGeneration = activeContextGeneration;
                } else if (!this.hadFailedMutationInBatch && this.autoSaveState !== 'error') {
                    void this.LoadTask(true);
                }
                return;
            }

            this.organizations = [...orgs];
            this.pendingSuggestionSummary = suggestionResult?.summary ?? null;
            this.pendingSuggestionTooltip = suggestionResult?.tooltip ?? '';

            if (entityLoadResult.explicitlyFailed) {
                this.taskEntity = null;
                this.activeSaveTaskConfiguration = undefined;
                this.parsedTaskConfiguration = {};
                this.taskTypeCode = null;
                this.bodyReplacementMounted = false;
                this.parentTaskName = null;
                this.workspaceProjects = [];
                this.assignees = [];
                this.linkedRecords = [];
                this.contributionLinks = [];
                this.subtasks = [];
                this.timeline = [];
                this.typeStatuses = [];
                this.spotlightData = null;
                return;
            }

            const resolvedEntity = entityLoadResult.entity;
            if (resolvedEntity) {
                this.taskEntity = resolvedEntity;
                if (!isSameTaskRefresh || !this.dirtyDraftTitle) {
                    this.draftTitle = resolvedEntity.Name ?? '';
                }
                if (!isSameTaskRefresh || !this.dirtyDraftDescription) {
                    this.draftDescription = resolvedEntity.Description ?? '';
                }
                this.parsedTaskConfiguration = this.readParsedConfigurationSafely(resolvedEntity);
                this.activeSaveTaskConfiguration = this.createSaveTaskConfigurationCallback(
                    resolvedEntity,
                    activeContextGeneration,
                );
                if (!isSameTaskRefresh || (!this.dirtyDraftTitle && !this.dirtyDraftDescription)) {
                    this.autoSaveState = 'saved';
                }
                this.parentTaskName = resolvedEntity.Parent ?? null;
            } else {
                this.parentTaskName = null;
            }

            // Single batched rv.RunViews([...]) for all dynamic per-task reads
            const taskId = requestedTaskId;
            const safeTaskId = EscapeSQLString(taskId);
            const isValidTaskId = IsValidUUID(taskId);
            type BatchSlot = 'assignments' | 'activities' | 'comments' | 'subtasks' | 'dependencies' | 'links';
            const batchParams: RunViewParams[] = [];
            const batchSlots: BatchSlot[] = [];

            if (isValidTaskId && engine.CanReadEntity('MJ_BizApps_Tasks: Task Assignments', p)) {
                batchParams.push({
                    EntityName: 'MJ_BizApps_Tasks: Task Assignments',
                    ExtraFilter: `TaskID = '${safeTaskId}'`,
                    ResultType: 'simple',
                });
                batchSlots.push('assignments');
            }
            if (isValidTaskId && engine.CanReadEntity('MJ_BizApps_Tasks: Task Activities', p)) {
                batchParams.push({
                    EntityName: 'MJ_BizApps_Tasks: Task Activities',
                    ExtraFilter: `TaskID = '${safeTaskId}'`,
                    OrderBy: '__mj_CreatedAt DESC',
                    ResultType: 'simple',
                });
                batchSlots.push('activities');
            }
            if (isValidTaskId && engine.CanReadEntity('MJ_BizApps_Tasks: Task Comments', p)) {
                batchParams.push({
                    EntityName: 'MJ_BizApps_Tasks: Task Comments',
                    ExtraFilter: `TaskID = '${safeTaskId}'`,
                    OrderBy: '__mj_CreatedAt DESC',
                    ResultType: 'simple',
                });
                batchSlots.push('comments');
            }
            if (engine.CanReadEntity('MJ_BizApps_Tasks: Tasks', p)) {
                batchParams.push({
                    EntityName: 'MJ_BizApps_Tasks: Tasks',
                    ExtraFilter: `ParentID = '${safeTaskId}' AND Status <> 'Cancelled'`,
                    Fields: ['ID', 'Name', 'Status', 'Priority', 'PercentComplete'],
                    OrderBy: 'Sequence ASC',
                    ResultType: 'simple',
                });
                batchSlots.push('subtasks');
            }
            if (resolvedEntity && engine.CanReadEntity('MJ_BizApps_Tasks: Task Dependencies', p)) {
                batchParams.push({
                    EntityName: 'MJ_BizApps_Tasks: Task Dependencies',
                    ExtraFilter: `TaskID = '${EscapeSQLString(resolvedEntity.ID)}'`,
                    Fields: ['DependsOnTask'],
                    ResultType: 'simple',
                });
                batchSlots.push('dependencies');
            }
            if (isValidTaskId && engine.CanReadEntity('MJ_BizApps_Tasks: Task Links', p)) {
                batchParams.push({
                    EntityName: 'MJ_BizApps_Tasks: Task Links',
                    ExtraFilter: `TaskID = '${safeTaskId}'`,
                    Fields: ['TaskID', 'EntityID', 'RecordID', 'Description'],
                    ResultType: 'simple',
                });
                batchSlots.push('links');
            }

            const [batchResults, resolvedWorkspaceProjects] = await Promise.all([
                batchParams.length > 0
                    ? RunViewsBatch(this.createRunView(), batchParams).catch(() => [])
                    : Promise.resolve([]),
                resolvedEntity
                    ? LoadWorkspaceProjectsForTask(resolvedEntity, p).catch(() => [])
                    : Promise.resolve([]),
            ]);

            if (this.destroyed || this.loadGeneration !== generation || this.contextGeneration !== activeContextGeneration) {
                return;
            }
            this.workspaceProjects = resolvedWorkspaceProjects;

            let assignmentRows: DetailAssignmentRow[] = [];
            let activityRows: DetailActivityRow[] = [];
            let commentRows: DetailCommentRow[] = [];
            let subtaskRows: ChildSubtaskRow[] = [];
            let dependencyRows: DetailDependencyRow[] = [];
            let linkRows: TaskLinkRow[] = [];

            for (let i = 0; i < batchSlots.length; i++) {
                const res = batchResults[i];
                if (!res?.Success) continue;
                switch (batchSlots[i]) {
                    case 'assignments':
                        assignmentRows = (res.Results ?? []) as DetailAssignmentRow[];
                        break;
                    case 'activities':
                        activityRows = (res.Results ?? []) as DetailActivityRow[];
                        break;
                    case 'comments':
                        commentRows = (res.Results ?? []) as DetailCommentRow[];
                        break;
                    case 'subtasks':
                        subtaskRows = (res.Results ?? []) as ChildSubtaskRow[];
                        break;
                    case 'dependencies':
                        dependencyRows = (res.Results ?? []) as DetailDependencyRow[];
                        break;
                    case 'links':
                        linkRows = (res.Results ?? []) as TaskLinkRow[];
                        break;
                }
            }

            // Collect all referenced PersonIDs across assignees, activities, and comments in one cached directory call
            const peopleEntityID = p.EntityByName('MJ_BizApps_Common: People')?.ID;
            const assigneePersonIds = assignmentRows
                .filter((a) => !peopleEntityID || UUIDsEqual(a.AssigneeEntityID, peopleEntityID))
                .map((a) => a.AssigneeRecordID);
            const allPersonIds = [
                ...assigneePersonIds,
                ...activityRows.map((a) => a.PersonID),
                ...commentRows.map((c) => c.PersonID),
            ];

            const [personMap, resolvedLinksByTask] = await Promise.all([
                this.loadPeopleByIDs(allPersonIds).catch(() => new Map<string, string>()),
                ResolveTaskRecordLinksFromRows(linkRows, p).catch(() => new Map<string, TaskRecordLink[]>()),
            ]);

            if (this.destroyed || this.loadGeneration !== generation || this.contextGeneration !== activeContextGeneration) {
                return;
            }

            this.subtasks = subtaskRows;

            const links = resolvedLinksByTask.get(taskId.toLowerCase()) ?? [];
            const entityIdByKey = new Map<string, string>();
            for (const row of linkRows) {
                const entity = p.EntityByID?.(row.EntityID);
                if (entity) {
                    entityIdByKey.set(`${entity.Name.toLowerCase()}|${row.RecordID.toLowerCase()}`, row.EntityID);
                }
            }
            this.linkedRecords = links.map((l) => ({
                EntityName: l.EntityName,
                RecordID: l.RecordID,
                DisplayName: l.Name,
                IconClass: p.EntityByName(l.EntityName)?.Icon || 'fa-solid fa-link',
            }));
            this.contributionLinks = this.linkedRecords.map((rec) => ({
                EntityName: rec.EntityName,
                EntityID:
                    entityIdByKey.get(`${rec.EntityName.toLowerCase()}|${rec.RecordID.toLowerCase()}`) ??
                    p.EntityByName(rec.EntityName)?.ID,
                RecordID: rec.RecordID,
                DisplayName: rec.DisplayName,
                IconClass: rec.IconClass,
            }));

            this.assignees = assignmentRows.map((a) => {
                const entity = p.EntityByID?.(a.AssigneeEntityID);
                return {
                    AssignmentID: a.ID,
                    AssigneeEntityName: entity?.Name || 'MJ_BizApps_Common: People',
                    AssigneeRecordID: a.AssigneeRecordID,
                    DisplayName:
                        personMap.get(a.AssigneeRecordID.toLowerCase()) ??
                        RoleAssigneeName(a.AssigneeEntityID, a.AssigneeRecordID, p) ??
                        a.AssigneeRecordID,
                    RoleName: a.RoleID ? (engine.TaskRoleById(a.RoleID)?.Name ?? '') : '',
                    Status: a.Status ?? 'Pending',
                };
            });

            this.buildTimeline(activityRows, commentRows, personMap);
            this.buildTypeAndSpotlight(engine, dependencyRows);
        } finally {
            if (!this.destroyed && this.loadGeneration === generation && this.contextGeneration === activeContextGeneration) {
                this.loading = false;
                this.cdr.markForCheck();
            }
        }
    }

    private async fetchPendingSuggestionsForTask(
        taskId: string,
        provider: IMetadataProvider,
    ): Promise<{ summary: TaskPendingSuggestionsSummary | null; tooltip: string }> {
        const res = await TaskFieldSuggestionsHelper.LoadPendingSuggestions(provider, {
            taskIds: [taskId],
        });
        const summary = res.byTaskId.get(NormalizeUUID(taskId)) ?? null;
        return {
            summary,
            tooltip: FormatPendingSuggestionTooltip(summary),
        };
    }

    private buildTypeAndSpotlight(engine: TasksEngineBase, deps: readonly DetailDependencyRow[]): void {
        if (!this.taskEntity) {
            this.taskTypeCode = null;
            this.typeStatuses = [];
            this.spotlightData = null;
            return;
        }
        const tt = engine.TaskTypeById(this.taskEntity.TypeID);
        this.taskTypeCode = tt?.Code ?? null;
        this.typeStatuses = MapTaskTypeStatusesToWidget(engine.StatusesForType(this.taskEntity.TypeID, true));

        const archetype = ResolveTaskUiArchetype(
            tt ? { Code: tt.Code, Name: tt.Name, IsApproval: tt.IsApproval } : null,
            { TargetValue: this.taskEntity.TargetValue, HealthStatus: this.taskEntity.HealthStatus },
        );

        this.spotlightData = {
            TaskID: this.taskEntity.ID,
            TaskName: this.taskEntity.Name,
            Archetype: archetype,
            Status: this.taskEntity.Status,
            DueAt: this.taskEntity.DueAt,
            PercentComplete: this.taskEntity.PercentComplete ?? 0,
            HoursEstimated: this.taskEntity.HoursEstimated,
            HoursActual: this.taskEntity.HoursActual,
            BlockedReason: this.taskEntity.BlockedReason,
            BlockingDependencyNames: deps.map((d) => d.DependsOnTask),
            PredictedSLARiskBand: this.taskEntity.PredictedSLARiskBand,
            PredictedSLABreachProbability: this.taskEntity.PredictedSLABreachProbability,
            OkrSnapshot:
                archetype === 'key-result'
                    ? {
                          TaskID: this.taskEntity.ID,
                          BaselineValue: this.taskEntity.BaselineValue,
                          TargetValue: this.taskEntity.TargetValue,
                          CurrentValue: this.taskEntity.CurrentValue,
                          UnitOfMeasure: this.taskEntity.UnitOfMeasure,
                          MetricDirection: this.taskEntity.MetricDirection,
                          PercentComplete: this.taskEntity.PercentComplete ?? 0,
                          HealthStatus: this.taskEntity.HealthStatus,
                          ConfidenceScore: this.taskEntity.ConfidenceScore,
                          PlanningPeriod: this.taskEntity.PlanningPeriod,
                          CheckInCadence: this.taskEntity.CheckInCadence,
                          LastCheckInAt: this.taskEntity.LastCheckInAt,
                          NextCheckInDueAt: this.taskEntity.NextCheckInDueAt,
                      }
                    : null,
            ApprovalTask:
                archetype === 'approval'
                    ? {
                          ID: this.taskEntity.ID,
                          Name: this.taskEntity.Name,
                          Description: this.taskEntity.Description,
                          ParentID: this.taskEntity.ParentID,
                          Status: this.taskEntity.Status,
                          Priority: this.taskEntity.Priority,
                          DueAt: this.taskEntity.DueAt,
                          PercentComplete: this.taskEntity.PercentComplete ?? 0,
                          IsApproval: true,
                          LinkedRecords: this.linkedRecords,
                          OnCompleteActionName: tt?.OnCompleteAction ?? null,
                          OnRejectActionName: tt?.OnRejectAction ?? null,
                          OnCancelActionName: tt?.OnCancelAction ?? null,
                      }
                    : null,
        };
    }

    private async loadLinkedRecords(): Promise<void> {
        if (!this.TaskID) {
            this.linkedRecords = [];
            this.contributionLinks = [];
            return;
        }
        try {
            const p = this.ProviderToUse;
            const byTask = await LoadTaskRecordLinks([this.TaskID], p);
            const links = byTask.get(this.TaskID.toLowerCase()) ?? [];
            this.linkedRecords = links.map((l) => ({
                EntityName: l.EntityName,
                RecordID: l.RecordID,
                DisplayName: l.Name,
                IconClass: p.EntityByName(l.EntityName)?.Icon || 'fa-solid fa-link',
            }));
            this.contributionLinks = this.linkedRecords.map((rec) => ({
                EntityName: rec.EntityName,
                EntityID: p.EntityByName(rec.EntityName)?.ID,
                RecordID: rec.RecordID,
                DisplayName: rec.DisplayName,
                IconClass: rec.IconClass,
            }));
        } catch {
            this.linkedRecords = [];
            this.contributionLinks = [];
        }
    }

    private async loadSubtasks(
        taskId: string | null = this.TaskID,
        expectedContextGeneration: number = this.contextGeneration,
        provider: IMetadataProvider = this.ProviderToUse,
    ): Promise<void> {
        if (!taskId) return;
        const rv =
            provider && typeof (provider as Partial<IRunViewProvider>).RunView === 'function'
                ? RunView.FromMetadataProvider(provider)
                : new RunView();
        const res = await rv.RunView<ChildSubtaskRow>({
            EntityName: 'MJ_BizApps_Tasks: Tasks',
            ExtraFilter: `ParentID = '${EscapeSQLString(taskId)}' AND Status <> 'Cancelled'`,
            Fields: ['ID', 'Name', 'Status', 'Priority', 'PercentComplete'],
            OrderBy: 'Sequence ASC',
            ResultType: 'simple',
        });
        if (this.destroyed || this.contextGeneration !== expectedContextGeneration) {
            return;
        }
        this.subtasks = res?.Results ?? [];
    }

    private buildTimeline(
        activityRows: readonly DetailActivityRow[],
        commentRows: readonly DetailCommentRow[],
        personMap: ReadonlyMap<string, string>,
    ): void {
        const entries: ActivityEntry[] = [];
        for (const a of activityRows) {
            entries.push({
                Type: 'activity',
                Timestamp: new Date(a.__mj_CreatedAt),
                PersonName: a.PersonID ? personMap.get(a.PersonID.toLowerCase()) : undefined,
                ActivityType: FormatTaskActivityTypeLabel(a.ActivityType),
                Content: a.Description ?? FormatTaskActivityTypeLabel(a.ActivityType),
            });
        }
        for (const c of commentRows) {
            entries.push({
                Type: 'comment',
                Timestamp: new Date(c.__mj_CreatedAt),
                PersonName: c.PersonID ? (personMap.get(c.PersonID.toLowerCase()) ?? c.PersonID) : undefined,
                Content: c.Content,
            });
        }
        this.timeline = entries.sort((a, b) => b.Timestamp.getTime() - a.Timestamp.getTime());
    }

    private async loadTimeline(): Promise<void> {
        if (!this.TaskID || !IsValidUUID(this.TaskID)) return;
        const safeTaskId = EscapeSQLString(this.TaskID);
        const [activities, comments] = await RunViewsBatch(this.createRunView(), [
            {
                EntityName: 'MJ_BizApps_Tasks: Task Activities',
                ExtraFilter: `TaskID = '${safeTaskId}'`,
                OrderBy: '__mj_CreatedAt DESC',
                ResultType: 'simple',
            },
            {
                EntityName: 'MJ_BizApps_Tasks: Task Comments',
                ExtraFilter: `TaskID = '${safeTaskId}'`,
                OrderBy: '__mj_CreatedAt DESC',
                ResultType: 'simple',
            },
        ]);

        const activityRows = (activities?.Results ?? []) as DetailActivityRow[];
        const commentRows = (comments?.Results ?? []) as DetailCommentRow[];
        const personMap = await this.loadPeopleByIDs([
            ...activityRows.map((a) => a.PersonID),
            ...commentRows.map((c) => c.PersonID),
        ]);
        this.buildTimeline(activityRows, commentRows, personMap);
    }

    public async onToggleComplete(nextStatus: TaskStatusValue): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousStatus = entity.Status;
                const previousPercent = entity.PercentComplete;
                const previousStartedAt = entity.StartedAt;
                const previousCompletedAt = entity.CompletedAt;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    entity.Status = nextStatus;
                    entity.PercentComplete = nextStatus === 'Completed' ? 100 : 0;
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.Status = previousStatus;
                        entity.PercentComplete = previousPercent;
                        entity.StartedAt = previousStartedAt;
                        entity.CompletedAt = previousCompletedAt;
                        this.hadFailedMutationInBatch = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'saved';
                        this.TaskMutated.emit(entity.ID);
                        this.deferredSameTaskReloadGeneration = generation;
                    }
                } catch {
                    entity.Status = previousStatus;
                    entity.PercentComplete = previousPercent;
                    entity.StartedAt = previousStartedAt;
                    entity.CompletedAt = previousCompletedAt;
                    this.hadFailedMutationInBatch = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async saveInlineTitle(): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const clean = this.draftTitle.trim();
        if (!clean || clean === this.taskEntity.Name) {
            this.draftTitle = this.taskEntity.Name;
            return;
        }
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousName = entity.Name;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    entity.Name = clean;
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.Name = previousName;
                        this.hadFailedMutationInBatch = true;
                        this.dirtyDraftTitle = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    this.dirtyDraftTitle = false;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = this.dirtyDraftDescription ? 'error' : 'saved';
                        this.TaskMutated.emit(entity.ID);
                    }
                } catch {
                    entity.Name = previousName;
                    this.hadFailedMutationInBatch = true;
                    this.dirtyDraftTitle = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async saveInlineDescription(): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const next = this.draftDescription.trim() || null;
        if (next === (this.taskEntity.Description?.trim() || null)) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousDescription = entity.Description;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    entity.Description = next;
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.Description = previousDescription;
                        this.hadFailedMutationInBatch = true;
                        this.dirtyDraftDescription = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    this.dirtyDraftDescription = false;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = this.dirtyDraftTitle ? 'error' : 'saved';
                        this.TaskMutated.emit(entity.ID);
                    }
                } catch {
                    entity.Description = previousDescription;
                    this.hadFailedMutationInBatch = true;
                    this.dirtyDraftDescription = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async onStageSelected(stage: TaskWidgetTypeStatus): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousTypeStatusID = entity.TaskTypeStatusID;
                const previousStatus = entity.Status;
                const previousPercent = entity.PercentComplete;
                const previousStartedAt = entity.StartedAt;
                const previousCompletedAt = entity.CompletedAt;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    entity.TaskTypeStatusID = stage.ID;
                    entity.Status = stage.MacroStatus;
                    if (stage.MacroStatus === 'Completed') {
                        entity.PercentComplete = 100;
                    }
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.TaskTypeStatusID = previousTypeStatusID;
                        entity.Status = previousStatus;
                        entity.PercentComplete = previousPercent;
                        entity.StartedAt = previousStartedAt;
                        entity.CompletedAt = previousCompletedAt;
                        this.hadFailedMutationInBatch = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'saved';
                        this.TaskMutated.emit(entity.ID);
                        this.deferredSameTaskReloadGeneration = generation;
                    }
                } catch {
                    entity.TaskTypeStatusID = previousTypeStatusID;
                    entity.Status = previousStatus;
                    entity.PercentComplete = previousPercent;
                    entity.StartedAt = previousStartedAt;
                    entity.CompletedAt = previousCompletedAt;
                    this.hadFailedMutationInBatch = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async updateScalarField(field: 'Status' | 'Priority', value: string): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousStatus = entity.Status;
                const previousPriority = entity.Priority;
                const previousPercent = entity.PercentComplete;
                const previousStartedAt = entity.StartedAt;
                const previousCompletedAt = entity.CompletedAt;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    if (field === 'Status') {
                        entity.Status = value as TaskStatusValue;
                        if (value === 'Completed') entity.PercentComplete = 100;
                    } else {
                        entity.Priority = value as TaskPriorityValue;
                    }
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.Status = previousStatus;
                        entity.Priority = previousPriority;
                        entity.PercentComplete = previousPercent;
                        entity.StartedAt = previousStartedAt;
                        entity.CompletedAt = previousCompletedAt;
                        this.hadFailedMutationInBatch = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'saved';
                        this.TaskMutated.emit(entity.ID);
                        this.deferredSameTaskReloadGeneration = generation;
                    }
                } catch {
                    entity.Status = previousStatus;
                    entity.Priority = previousPriority;
                    entity.PercentComplete = previousPercent;
                    entity.StartedAt = previousStartedAt;
                    entity.CompletedAt = previousCompletedAt;
                    this.hadFailedMutationInBatch = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async updateOrganization(orgId: string | null): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousOrgID = entity.OrganizationID;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    entity.OrganizationID = orgId || null;
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.OrganizationID = previousOrgID;
                        this.hadFailedMutationInBatch = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'saved';
                        this.TaskMutated.emit(entity.ID);
                    }
                } catch {
                    entity.OrganizationID = previousOrgID;
                    this.hadFailedMutationInBatch = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async updateDueDate(dateStr: string): Promise<void> {
        if (!this.taskEntity || this.ReadOnly) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        await this.enqueueTaskEntityMutation(
            entity,
            generation,
            async () => {
                const previousDueAt = entity.DueAt;
                this.busy = true;
                this.autoSaveState = 'saving';
                this.cdr.markForCheck();
                try {
                    entity.DueAt = dateStr ? new Date(`${dateStr}T17:00:00`) : null;
                    const saved = await entity.Save();
                    if (!saved) {
                        entity.DueAt = previousDueAt;
                        this.hadFailedMutationInBatch = true;
                        if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                            this.autoSaveState = 'error';
                        }
                        return;
                    }
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'saved';
                        this.TaskMutated.emit(entity.ID);
                    }
                } catch {
                    entity.DueAt = previousDueAt;
                    this.hadFailedMutationInBatch = true;
                    if (!this.destroyed && this.contextGeneration === generation && this.taskEntity === entity) {
                        this.autoSaveState = 'error';
                    }
                } finally {
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.busy = false;
                        this.cdr.markForCheck();
                    }
                }
            },
            undefined,
        );
    }

    public async cycleAssigneeStatus(row: InspectorAssigneeRow): Promise<void> {
        if (this.ReadOnly || this.busy) return;
        const next: TaskAssignmentStatusValue =
            row.Status === 'Pending' ? 'InProgress' : row.Status === 'InProgress' ? 'Completed' : 'Pending';
        this.busy = true;
        this.cdr.markForCheck();
        try {
            const entity = await this.ProviderToUse.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>('MJ_BizApps_Tasks: Task Assignments');
            await entity.InnerLoad(CompositeKey.FromID(row.AssignmentID));
            entity.Status = next;
            if (await entity.Save()) {
                row.Status = next;
                this.TaskMutated.emit(this.TaskID!);
            }
        } finally {
            this.busy = false;
            this.cdr.markForCheck();
        }
    }

    public async onLinkRecordSelected(rec: TaskWidgetLinkedRecord): Promise<void> {
        this.showLinkPicker = false;
        if (!this.TaskID) return;
        const entity = this.ProviderToUse.EntityByName(rec.EntityName);
        if (!entity) return;

        const link = await this.ProviderToUse.GetEntityObject<mjBizAppsTasksTaskLinkEntity>('MJ_BizApps_Tasks: Task Links');
        link.NewRecord();
        link.TaskID = this.TaskID;
        link.EntityID = entity.ID;
        link.RecordID = rec.RecordID;
        link.Description = rec.DisplayName;
        if (await link.Save()) {
            await this.loadLinkedRecords();
            this.cdr.markForCheck();
        }
    }

    public readonly openEntityRecordByName = (entityName: string, recordId: string): void => {
        if (!entityName || !recordId) return;
        SharedService.Instance.OpenEntityRecord(entityName, CompositeKey.FromID(recordId));
    };

    public openLinkedRecord(rec: TaskWidgetLinkedRecord): void {
        this.openEntityRecordByName(rec.EntityName, rec.RecordID);
    }

    public async toggleSubtaskComplete(child: ChildSubtaskRow, nextStatus: TaskStatusValue): Promise<void> {
        this.busy = true;
        this.cdr.markForCheck();
        try {
            const entity = await this.ProviderToUse.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
            await entity.InnerLoad(CompositeKey.FromID(child.ID));
            entity.Status = nextStatus;
            entity.PercentComplete = nextStatus === 'Completed' ? 100 : 0;
            if (await entity.Save()) {
                child.Status = nextStatus;
                child.PercentComplete = entity.PercentComplete;
                this.TaskMutated.emit(this.TaskID!);
            }
        } finally {
            this.busy = false;
            this.cdr.markForCheck();
        }
    }

    public async addSubtask(): Promise<void> {
        const title = this.newSubtaskTitle.trim();
        const parentEntity = this.taskEntity;
        if (!title || !parentEntity || this.ReadOnly) return;
        const generation = this.contextGeneration;
        const provider = this.ProviderToUse;
        const nextSequence = (this.subtasks.length + 1) * 10;

        this.busy = true;
        this.cdr.markForCheck();
        try {
            const child = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
            child.NewRecord();
            child.Name = title;
            child.ParentID = parentEntity.ID;
            child.TypeID = parentEntity.TypeID;
            child.CategoryID = parentEntity.CategoryID;
            child.Status = 'Open';
            child.Priority = parentEntity.Priority;
            child.Sequence = nextSequence;
            if (await child.Save()) {
                if (!this.destroyed && this.contextGeneration === generation) {
                    this.newSubtaskTitle = '';
                    await this.loadSubtasks(parentEntity.ID, generation, provider);
                    if (!this.destroyed && this.contextGeneration === generation) {
                        this.TaskMutated.emit(parentEntity.ID);
                    }
                }
            }
        } finally {
            if (!this.destroyed && this.contextGeneration === generation) {
                this.busy = false;
                this.cdr.markForCheck();
            }
        }
    }

    public openSubtask(childID: string): void {
        this.TaskID = childID;
        void this.LoadTask();
    }

    public async onApprovalSubmitted(event: TaskApprovalActionEvent): Promise<void> {
        const generation = this.contextGeneration;
        this.busy = true;
        this.cdr.markForCheck();
        try {
            await this.orchestration.RecordDecision({
                TaskID: event.TaskID,
                OutcomeCode: event.OutcomeCode,
                DecidedByPersonID: this.PersonID ?? undefined,
                Notes: event.Notes ?? undefined,
            });
            if (this.destroyed || this.contextGeneration !== generation) {
                return;
            }
            this.TaskMutated.emit(event.TaskID);
            if (this.pendingEntityMutations > 0) {
                this.deferredSameTaskReloadGeneration = generation;
            } else {
                await this.LoadTask(true);
            }
        } finally {
            if (!this.destroyed && this.contextGeneration === generation) {
                this.busy = false;
                this.cdr.markForCheck();
            }
        }
    }

    public async onCheckInSubmitted(event: TaskOkrCheckInSubmitEvent): Promise<void> {
        if (!this.taskEntity) return;
        const entity = this.taskEntity;
        const generation = this.contextGeneration;
        const provider = this.ProviderToUse;
        this.busy = true;
        this.cdr.markForCheck();
        try {
            const saved = await SaveTaskCheckIn(provider, this.PersonID, entity, event);
            if (saved && !this.destroyed && this.contextGeneration === generation) {
                // Server-side TaskCheckIn save updates the parent Task metrics & check-in timestamps.
                // Reload fresh state rather than double-saving a stale entity instance.
                this.TaskMutated.emit(event.TaskID);
                if (this.pendingEntityMutations > 0) {
                    this.deferredSameTaskReloadGeneration = generation;
                } else {
                    await this.LoadTask(true);
                }
            }
        } finally {
            if (!this.destroyed && this.contextGeneration === generation) {
                this.busy = false;
                this.cdr.markForCheck();
            }
        }
    }

    public async PostComment(): Promise<void> {
        if (this.ReadOnly || !this.newComment.trim() || !this.TaskID) return;
        const before = new BeforeCommentPostedEvent(this.TaskID, this.newComment.trim());
        this.BeforeCommentPosted.emit(before);
        if (before.Cancel) return;

        const comment = await this.ProviderToUse.GetEntityObject<mjBizAppsTasksTaskCommentEntity>('MJ_BizApps_Tasks: Task Comments');
        comment.NewRecord();
        comment.TaskID = this.TaskID;
        if (this.PersonID) comment.PersonID = this.PersonID;
        comment.Content = this.newComment.trim();
        const saved = await comment.Save();
        if (!saved) {
            this.commentError = comment.LatestResult?.CompleteMessage || 'The comment was refused.';
            this.cdr.markForCheck();
            return;
        }
        this.commentError = '';
        this.newComment = '';
        await this.loadTimeline();
        this.cdr.markForCheck();
        this.AfterCommentPosted.emit();
    }

    public async onDelete(): Promise<void> {
        this.confirmingDelete = false;
        if (!this.TaskID || !IsValidUUID(this.TaskID)) return;
        const entity = await this.ProviderToUse.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
        const pk = new CompositeKey([{ FieldName: 'ID', Value: this.TaskID }]);
        const loaded = await entity.InnerLoad(pk);
        if (!loaded) return;

        await Promise.all([
            entity.Assignments.Load(true),
            entity.TagLinks.Load(true),
            entity.Links.Load(true),
            entity.Dependencies.Load(true),
            entity.Comments.Load(true),
            entity.CheckIns.Load(true),
            entity.Activities.Load(true),
            entity.NotificationLogs.Load(true),
            entity.SubTasks.Load(true),
        ]);

        if (entity.SubTasks.Items.length > 0) {
            entity.SubTasks.Clear();
            if (!(await entity.Save())) return;
        }

        const rv = this.createRunView();
        const incomingDeps = await rv.RunView<mjBizAppsTasksTaskDependencyEntity>({
            EntityName: 'MJ_BizApps_Tasks: Task Dependencies',
            ExtraFilter: `DependsOnTaskID = '${EscapeSQLString(this.TaskID)}'`,
            ResultType: 'entity_object',
        });
        for (const dep of incomingDeps?.Results ?? []) {
            if (!UUIDsEqual(dep.TaskID, this.TaskID) && !(await dep.Delete())) return;
        }

        if (await entity.Delete()) {
            this.DeleteRequested.emit(this.TaskID);
        }
    }

    public onOpenFullRecord(): void {
        if (this.TaskID) {
            this.OpenRecordRequested.emit(this.TaskID);
            OpenTaskRecord(this.TaskID);
        }
    }
}
