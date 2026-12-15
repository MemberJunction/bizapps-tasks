import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    EventEmitter,
    HostListener,
    Input,
    OnChanges,
    Output,
    SimpleChanges,
    inject,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { CompositeKey, Metadata, type IMetadataProvider, type RunViewParams } from '@memberjunction/core';
import { EscapeSQLString, IsValidUUID, UUIDsEqual } from '@memberjunction/global';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import { ResolveTaskUiArchetype, TasksEngineBase, TasksSettings, type TaskUiArchetype } from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskRoleEntity,
    mjBizAppsTasksTaskTagEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    FilterGenericCreatableTaskTypes,
    HasTaskTypeExtensionEntity,
    IsGenericCreatableTaskType,
} from '@mj-biz-apps/tasks-entities';
import type {
    TaskCheckInCadenceValue,
    TaskMetricDirectionValue,
    TaskPriorityValue,
    TaskStatusValue,
    TaskWidgetLinkedRecord,
    TaskWidgetTypeStatus,
} from '@mj-biz-apps/tasks-ng-widgets';
import { RecordLinkPickerDialogComponent } from '../record-link-picker/record-link-picker-dialog.component';
import { ROLES_ENTITY } from '../../role-assignees';
import {
    CreateTasksRunView,
    EnsureTasksEngineLoaded,
    MapTaskTypeStatusesToWidget,
    RunViewsBatch,
} from '../../tasks-engine.helper';

interface AssigneeRow {
    AssigneeKind?: 'person' | 'role';
    AssigneeRecordID?: string;
    DisplayName?: string;
    PersonID?: string;
    PersonName?: string;
    RoleID: string;
    IsNew: boolean;
    ExistingID?: string;
}

interface PersonRow {
    ID: string;
    FirstName: string | null;
    LastName: string | null;
}

export interface TaskTypeOption {
    ID: string;
    Name: string;
    Code: string;
    IconClass: string | null;
    DefaultPriority: TaskPriorityValue;
    IsApproval: boolean;
    OnCompleteAction: string | null;
    OnRejectAction: string | null;
    OnCancelAction: string | null;
    ExtensionEntity?: string | null;
    IsActive?: boolean | null;
}

interface TagOption {
    ID: string;
    Name: string;
    ColorCode: string | null;
}

interface OrgOption {
    ID: string;
    Name: string;
    LinkedCompanyID: string | null;
}

export interface TaskEditFormData {
    Name: string;
    Description: string;
    Status: TaskStatusValue;
    Priority: TaskPriorityValue;
    StartedAt: string | null;
    DueAt: string | null;
    PercentComplete: number;
    HoursEstimated: number | null;
    HoursActual: number | null;
    BlockedReason: string;
    CompletionNotes: string;
    TypeID: string;
    TaskTypeStatusID: string | null;
    CategoryID: string | null;
    OrganizationID: string | null;
    ParentID: string | null;
    BaselineValue: number | null;
    TargetValue: number | null;
    CurrentValue: number | null;
    UnitOfMeasure: string;
    MetricDirection: TaskMetricDirectionValue;
    PlanningPeriod: string;
    CheckInCadence: TaskCheckInCadenceValue;
}

/**
 * Cancellable event emitted before a task is saved from the edit panel.
 * Set `Cancel = true` to prevent the save from proceeding.
 */
export class BeforeTaskSaveEvent {
    Cancel = false;
    constructor(
        public TaskID: string | null,
        public FormData: TaskEditFormData,
    ) {}
}

/**
 * TaskType-Adaptive Express Create & Edit Drawer (L3 Explorer component).
 *
 * Progressive disclosure by default:
 * - General tasks surface 4 calm controls (`Title`, `Description`, inline `Who / When / Priority / Category / Linked Record` strip) + `<details>` "More fields".
 * - Switching the top TaskType pill strip morphs the drawer cleanly for `Deliverable` (Start→Due, `TaskTypeStatus`, Effort, quick inline sub-tasks), `Approval Request` (Person/MJ Role Approver + Lifecycle Hook preview), and `Key Result` (Baseline/Target/Unit/Direction/Cadence/Period).
 * - Sticky MJ-ordered footer: Primary Confirm LEFT (`Cmd+Enter`), Cancel RIGHT.
 */
@Component({
    selector: 'bizapps-task-edit-panel',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [FormsModule, MJButtonDirective, RecordLinkPickerDialogComponent],
    template: `
        <div class="mjt-ep">
            @if (loading) {
                <div class="mjt-ep-loading">Loading task form...</div>
            } @else {
                <form class="mjt-ep-form" (ngSubmit)="save()">
                    <div class="mjt-ep-scroll">
                        <!-- 1. TaskType Pill Strip (excludes extension-managed & inactive types on create) -->
                        @if (isCurrentTypeLocked && activeTaskType) {
                            <div class="mjt-type-locked" role="status" aria-label="Task type">
                                <i [class]="activeTaskType.IconClass || 'fa-solid fa-bullseye'" aria-hidden="true"></i>
                                <span>{{ activeTaskType.Name }}</span>
                                <span class="mjt-type-locked-note">{{ currentTypeOwnershipNote }}</span>
                            </div>
                        } @else if (creatableTaskTypes.length > 0) {
                            <div class="mjt-type-strip" role="radiogroup" aria-label="Task type">
                                @for (tt of creatableTaskTypes; track tt.ID) {
                                    <button
                                        type="button"
                                        role="radio"
                                        class="mjt-type-pill"
                                        [class.is-active]="form.TypeID === tt.ID"
                                        [attr.aria-checked]="form.TypeID === tt.ID"
                                        [disabled]="ReadOnly"
                                        (click)="selectTaskType(tt)">
                                        <i [class]="tt.IconClass || 'fa-solid fa-circle-check'" aria-hidden="true"></i>
                                        <span>{{ tt.Name }}</span>
                                    </button>
                                }
                            </div>
                        }

                        <!-- 2. Primary Title (WCAG 3.3.2 persistent visible label) -->
                        <div class="mjt-ep-hero-fields">
                            <div class="mjt-ep-field">
                                <label for="mjtEpTitle">Task title <span class="mjt-req" aria-hidden="true">*</span></label>
                                <input
                                    id="mjtEpTitle"
                                    type="text"
                                    name="name"
                                    class="mjt-ep-title-input"
                                    [(ngModel)]="form.Name"
                                    [disabled]="ReadOnly"
                                    required
                                    placeholder="What needs to get done?" />
                            </div>
                        </div>

                        <!-- 3. Quick Metadata Strip (Due Date / Priority / Category / Status / Organization) -->
                        <div class="mjt-ep-quick-grid">
                            <div class="mjt-ep-field">
                                <label for="mjtEpDue">Due date</label>
                                <input id="mjtEpDue" type="date" name="dueAt" class="mjt-ep-input" [(ngModel)]="form.DueAt" [disabled]="ReadOnly" />
                            </div>
                            <div class="mjt-ep-field">
                                <label for="mjtEpPriority">Priority</label>
                                <select id="mjtEpPriority" name="priority" class="mjt-ep-input" [(ngModel)]="form.Priority" [disabled]="ReadOnly">
                                    <option value="Low">Low</option>
                                    <option value="Medium">Medium</option>
                                    <option value="High">High</option>
                                    <option value="Critical">Critical</option>
                                </select>
                            </div>
                            <div class="mjt-ep-field">
                                <label for="mjtEpCategory">Category</label>
                                <select id="mjtEpCategory" name="category" class="mjt-ep-input" [(ngModel)]="form.CategoryID" [disabled]="ReadOnly">
                                    <option [ngValue]="null">None</option>
                                    @for (cat of categories; track cat.ID) {
                                        <option [value]="cat.ID">{{ cat.Name }}</option>
                                    }
                                </select>
                            </div>
                            <div class="mjt-ep-field">
                                <label for="mjtEpStatus">Status</label>
                                <select id="mjtEpStatus" name="status" class="mjt-ep-input" [(ngModel)]="form.Status" [disabled]="ReadOnly">
                                    <option value="Open">Open</option>
                                    <option value="InProgress">In Progress</option>
                                    <option value="Blocked">Blocked</option>
                                    <option value="Completed">Completed</option>
                                    <option value="Cancelled">Cancelled</option>
                                </select>
                            </div>
                            @if (organizations.length > 0) {
                                <div class="mjt-ep-field mjt-span-2">
                                    <label for="mjtEpOrg">Organization / Company</label>
                                    <select id="mjtEpOrg" name="organization" class="mjt-ep-input" [(ngModel)]="form.OrganizationID" [disabled]="ReadOnly">
                                        <option [ngValue]="null">None (Global / Unscoped)</option>
                                        @for (org of organizations; track org.ID) {
                                            <option [value]="org.ID">{{ org.LinkedCompanyID ? '★ ' + org.Name + ' (Company)' : org.Name }}</option>
                                        }
                                    </select>
                                </div>
                            }
                        </div>

                        <!-- 4. Assigned To (Promoted to top of Details alongside Title / Status / Priority / Due Date; supports BOTH People AND MJ Roles) -->
                        <div class="mjt-ep-section" data-section="assigned-to">
                            <div class="mjt-ep-section-head">
                                <span class="mjt-ep-label">
                                    {{ ActiveArchetype === 'approval' ? 'Approvers (Person or MJ Role)' : 'Assigned To' }}
                                </span>
                                @if (!ReadOnly) {
                                    <div class="mjt-ep-btn-pair">
                                        <button type="button" mjButton variant="flat" size="sm" (click)="addAssignee('person')">
                                            <i class="fa-solid fa-user-plus" aria-hidden="true"></i> Person
                                        </button>
                                        @if (mjRoles.length > 0) {
                                            <button type="button" mjButton variant="flat" size="sm" (click)="addAssignee('role')">
                                                <i class="fa-solid fa-users" aria-hidden="true"></i> MJ Role
                                            </button>
                                        }
                                    </div>
                                }
                            </div>
                            @for (a of assignees; track a; let i = $index) {
                                <div class="mjt-assignee-row">
                                    @if (a.AssigneeKind === 'role') {
                                        <select class="mjt-ep-input mjt-grow" [(ngModel)]="a.AssigneeRecordID" [name]="'roleAssignee' + i" [disabled]="ReadOnly">
                                            <option value="">Select MJ Role...</option>
                                            @for (mr of mjRoles; track mr.ID) {
                                                <option [value]="mr.ID">{{ mr.Name }} (Role)</option>
                                            }
                                        </select>
                                    } @else {
                                        <select
                                            class="mjt-ep-input mjt-grow"
                                            [(ngModel)]="a.AssigneeRecordID"
                                            [name]="'person' + i"
                                            [disabled]="ReadOnly"
                                            (ngModelChange)="onAssigneePersonChanged(a)">
                                            <option value="">Select person...</option>
                                            @for (p of people; track p.ID) {
                                                <option [value]="p.ID">{{ p.FirstName }} {{ p.LastName }}</option>
                                            }
                                        </select>
                                    }
                                    <select class="mjt-ep-input mjt-role-sel" [(ngModel)]="a.RoleID" [name]="'taskRole' + i" [disabled]="ReadOnly">
                                        @for (r of roles; track r.ID) {
                                            <option [value]="r.ID">{{ r.Name }}</option>
                                        }
                                    </select>
                                    @if (!ReadOnly) {
                                        <button type="button" class="mjt-icon-btn" aria-label="Remove assignee" (click)="removeAssignee(i)">
                                            <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                                        </button>
                                    }
                                </div>
                            }
                        </div>

                        <!-- 5. Description -->
                        <div class="mjt-ep-field">
                            <label for="mjtEpDesc">Description (optional)</label>
                            <textarea
                                id="mjtEpDesc"
                                name="desc"
                                rows="2"
                                class="mjt-ep-desc-input"
                                [(ngModel)]="form.Description"
                                [disabled]="ReadOnly"
                                placeholder="Add context, links, or acceptance criteria..."></textarea>
                        </div>

                        <!-- 6. Connected Business Records (Task Links) -->
                        <div class="mjt-ep-section">
                            <div class="mjt-ep-section-head">
                                <span class="mjt-ep-label">Connected Business Records</span>
                                @if (!ReadOnly) {
                                    <button type="button" mjButton variant="flat" size="sm" (click)="showLinkPicker = true">
                                        <i class="fa-solid fa-link" aria-hidden="true"></i> Link Record
                                    </button>
                                }
                            </div>
                            @if (linkedRecords.length > 0) {
                                <div class="mjt-chip-row">
                                    @for (rec of linkedRecords; track rec.EntityName + ':' + rec.RecordID; let i = $index) {
                                        <span class="mjt-link-pill">
                                            <i [class]="rec.IconClass || 'fa-solid fa-link'" aria-hidden="true"></i>
                                            <span>{{ rec.DisplayName }}</span>
                                            @if (!ReadOnly) {
                                                <button type="button" class="mjt-chip-x" aria-label="Remove linked record" (click)="removeLinkedRecord(i)">
                                                    <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                                                </button>
                                            }
                                        </span>
                                    }
                                </div>
                            }
                        </div>

                        <!-- 6. Type-Adaptive Section: Deliverable -->
                        @if (ActiveArchetype === 'deliverable') {
                            <div class="mjt-ep-adaptive">
                                <div class="mjt-ep-adaptive-title">
                                    <i class="fa-solid fa-file-export" aria-hidden="true"></i> Deliverable Schedule &amp; Workflow
                                </div>
                                <div class="mjt-ep-quick-grid">
                                    <div class="mjt-ep-field">
                                        <label>Start Date</label>
                                        <input type="date" name="startedAt" class="mjt-ep-input" [(ngModel)]="form.StartedAt" [disabled]="ReadOnly" />
                                    </div>
                                    <div class="mjt-ep-field">
                                        <label>Estimated Hours</label>
                                        <input type="number" name="hoursEstDeliv" step="0.5" min="0" class="mjt-ep-input" [(ngModel)]="form.HoursEstimated" [disabled]="ReadOnly" />
                                    </div>
                                    @if (activeTypeStatuses.length > 0) {
                                        <div class="mjt-ep-field mjt-span-2">
                                            <label>Workflow Stage (TaskTypeStatus)</label>
                                            <select name="typeStatus" class="mjt-ep-input" [(ngModel)]="form.TaskTypeStatusID" [disabled]="ReadOnly" (ngModelChange)="onTypeStatusSelected($event)">
                                                <option [ngValue]="null">Default</option>
                                                @for (st of activeTypeStatuses; track st.ID) {
                                                    <option [value]="st.ID">{{ st.Name }} ({{ st.MacroStatus }})</option>
                                                }
                                            </select>
                                        </div>
                                    }
                                </div>

                                @if (isNew && !ReadOnly) {
                                    <div class="mjt-ep-subtasks">
                                        <label class="mjt-ep-label">Quick Sub-tasks (created with deliverable)</label>
                                        @for (st of draftSubtasks; track $index; let idx = $index) {
                                            <div class="mjt-sub-draft">
                                                <i class="fa-regular fa-circle" aria-hidden="true"></i>
                                                <span class="mjt-grow">{{ st }}</span>
                                                <button type="button" class="mjt-icon-btn" (click)="removeDraftSubtask(idx)">
                                                    <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                                                </button>
                                            </div>
                                        }
                                        <div class="mjt-sub-add-row">
                                            <input
                                                type="text"
                                                name="newSubtask"
                                                class="mjt-ep-input"
                                                [(ngModel)]="newSubtaskDraft"
                                                placeholder="Add a sub-task title and press Enter..."
                                                (keydown.enter)="addDraftSubtask(); $event.preventDefault()" />
                                            <button type="button" mjButton variant="outline" size="sm" [disabled]="!newSubtaskDraft.trim()" (click)="addDraftSubtask()">
                                                Add
                                            </button>
                                        </div>
                                    </div>
                                }
                            </div>
                        }

                        <!-- 7. Type-Adaptive Section: Approval Request -->
                        @if (ActiveArchetype === 'approval') {
                            <div class="mjt-ep-adaptive mjt-ep-adaptive--violet">
                                <div class="mjt-ep-adaptive-title">
                                    <i class="fa-solid fa-stamp" aria-hidden="true"></i> Approval Governance &amp; Lifecycle Hooks
                                </div>
                                <p class="mjt-ep-hint">
                                    Assign a Person or MJ Role above to route this decision to their Approvals inbox.
                                </p>
                                @if (activeTaskType?.OnCompleteAction || activeTaskType?.OnRejectAction || activeTaskType?.OnCancelAction) {
                                    <div class="mjt-hook-row">
                                        @if (activeTaskType?.OnCompleteAction) {
                                            <span class="mjt-hook-badge">OnApprove: {{ activeTaskType?.OnCompleteAction }}</span>
                                        }
                                        @if (activeTaskType?.OnRejectAction) {
                                            <span class="mjt-hook-badge">OnReject: {{ activeTaskType?.OnRejectAction }}</span>
                                        }
                                        @if (activeTaskType?.OnCancelAction) {
                                            <span class="mjt-hook-badge">OnCancel: {{ activeTaskType?.OnCancelAction }}</span>
                                        }
                                    </div>
                                }
                            </div>
                        }

                        <!-- 8. Type-Adaptive / Measurable Task Section: Metric & Check-In Cadence -->
                        @if (ActiveArchetype === 'key-result' || trackMetrics) {
                            <div class="mjt-ep-adaptive mjt-ep-adaptive--brand">
                                <div class="mjt-ep-adaptive-title">
                                    <i class="fa-solid fa-chart-line" aria-hidden="true"></i> Measurable Metric &amp; Check-In Cadence
                                </div>
                                <div class="mjt-ep-okr-grid">
                                    <div class="mjt-ep-field">
                                        <label for="mjtEpBaseline" title="Starting numeric value for measurable task progress tracking">Baseline</label>
                                        <input id="mjtEpBaseline" type="number" name="baseline" step="any" class="mjt-ep-input" [(ngModel)]="form.BaselineValue" [disabled]="ReadOnly" title="Starting numeric value for measurable task progress tracking" />
                                    </div>
                                    <div class="mjt-ep-field">
                                        <label for="mjtEpCurrent" title="Current measured value used to compute measurable task progress">Current</label>
                                        <input id="mjtEpCurrent" type="number" name="currentVal" step="any" class="mjt-ep-input" [(ngModel)]="form.CurrentValue" [disabled]="ReadOnly" title="Current measured value used to compute measurable task progress" />
                                    </div>
                                    <div class="mjt-ep-field">
                                        <label for="mjtEpTarget" title="Target numeric goal for measurable task completion">Target</label>
                                        <input id="mjtEpTarget" type="number" name="targetVal" step="any" class="mjt-ep-input" [(ngModel)]="form.TargetValue" [disabled]="ReadOnly" title="Target numeric goal for measurable task completion" />
                                    </div>
                                    <div class="mjt-ep-field">
                                        <label for="mjtEpUnit" title="Unit of measure for task metric tracking (e.g., %, $, deals, hours)">Unit</label>
                                        <input id="mjtEpUnit" type="text" name="unit" class="mjt-ep-input" [(ngModel)]="form.UnitOfMeasure" [disabled]="ReadOnly" placeholder="%, $, deals..." title="Unit of measure for task metric tracking (e.g., %, $, deals, hours)" />
                                    </div>
                                    <div class="mjt-ep-field">
                                        <label for="mjtEpDirection" title="Whether progress toward target increases, decreases, or maintains the baseline">Direction</label>
                                        <select id="mjtEpDirection" name="direction" class="mjt-ep-input" [(ngModel)]="form.MetricDirection" [disabled]="ReadOnly" title="Whether progress toward target increases, decreases, or maintains the baseline">
                                            <option [ngValue]="'Increase'">Increase</option>
                                            <option [ngValue]="'Decrease'">Decrease</option>
                                            <option [ngValue]="'Maintain'">Maintain</option>
                                        </select>
                                    </div>
                                    <div class="mjt-ep-field">
                                        <label for="mjtEpCadence" title="Recurring check-in frequency for measurable task progress updates">Check-In Cadence</label>
                                        <select id="mjtEpCadence" name="cadence" class="mjt-ep-input" [(ngModel)]="form.CheckInCadence" [disabled]="ReadOnly" title="Recurring check-in frequency for measurable task progress updates">
                                            <option [ngValue]="'Weekly'">Weekly</option>
                                            <option [ngValue]="'BiWeekly'">Bi-Weekly</option>
                                            <option [ngValue]="'Monthly'">Monthly</option>
                                            <option [ngValue]="'Quarterly'">Quarterly</option>
                                            <option [ngValue]="'Daily'">Daily</option>
                                            <option [ngValue]="'None'">None</option>
                                        </select>
                                    </div>
                                    <div class="mjt-ep-field mjt-span-2">
                                        <label for="mjtEpPeriod" title="Target time period label for this measurable task (e.g., Q4 2026)">Target Period</label>
                                        <input id="mjtEpPeriod" type="text" name="period" class="mjt-ep-input" [(ngModel)]="form.PlanningPeriod" [disabled]="ReadOnly" placeholder="e.g. Q4 2026" title="Target time period label for this measurable task (e.g., Q4 2026)" />
                                    </div>
                                </div>
                            </div>
                        }

                        <!-- 9. Conditional Status Notes -->
                        @if (form.Status === 'Blocked') {
                            <div class="mjt-ep-field">
                                <label>Blocked Reason</label>
                                <textarea name="blocked" rows="2" class="mjt-ep-input" [(ngModel)]="form.BlockedReason" [disabled]="ReadOnly"></textarea>
                            </div>
                        }
                        @if (form.Status === 'Completed') {
                            <div class="mjt-ep-field">
                                <label>Completion Notes</label>
                                <textarea name="completionNotes" rows="2" class="mjt-ep-input" [(ngModel)]="form.CompletionNotes" [disabled]="ReadOnly"></textarea>
                            </div>
                        }

                        <!-- 10. Progressive Disclosure: Advanced Fields inside native <details> -->
                        <details class="mjt-ep-details" [open]="!isNew">
                            <summary class="mjt-ep-details-sum">
                                <i class="fa-solid fa-sliders" aria-hidden="true"></i>
                                <span>More details (Parent task, Schedule, Effort, Tags)</span>
                            </summary>

                            <div class="mjt-ep-details-body">
                                <div class="mjt-ep-field">
                                    <label>Parent Task</label>
                                    <select name="parentTask" class="mjt-ep-input" [(ngModel)]="form.ParentID" [disabled]="ReadOnly">
                                        <option [ngValue]="null">None (top-level)</option>
                                        @for (t of availableTasks; track t.ID) {
                                            <option [value]="t.ID">{{ t.Name }}</option>
                                        }
                                    </select>
                                </div>

                                <div class="mjt-ep-quick-grid">
                                    @if (ActiveArchetype !== 'deliverable') {
                                        <div class="mjt-ep-field">
                                            <label>Start Date</label>
                                            <input type="date" name="startedAtAdv" class="mjt-ep-input" [(ngModel)]="form.StartedAt" [disabled]="ReadOnly" />
                                        </div>
                                        <div class="mjt-ep-field">
                                            <label>Hours Estimated</label>
                                            <input type="number" name="hoursEst" step="0.25" min="0" class="mjt-ep-input" [(ngModel)]="form.HoursEstimated" [disabled]="ReadOnly" />
                                        </div>
                                    }
                                    @if (!timeTrackingEnabled) {
                                        <div class="mjt-ep-field">
                                            <label>Hours Actual</label>
                                            <input type="number" name="hoursAct" step="0.25" min="0" class="mjt-ep-input" [(ngModel)]="form.HoursActual" [disabled]="ReadOnly" />
                                        </div>
                                    }
                                    <div class="mjt-ep-field">
                                        <label>% Complete</label>
                                        <input type="number" name="pct" min="0" max="100" class="mjt-ep-input" [(ngModel)]="form.PercentComplete" [disabled]="ReadOnly" />
                                    </div>
                                </div>

                                @if (ActiveArchetype !== 'key-result') {
                                    <label class="mjt-ep-metric-toggle" title="Set baseline, target, unit, and check-in cadence to track progress on any measurable task.">
                                        <input type="checkbox" name="trackMetrics" [(ngModel)]="trackMetrics" [disabled]="ReadOnly" />
                                        <span>Track measurable metric target &amp; check-in cadence</span>
                                    </label>
                                }

                                <!-- Tags -->
                                <div class="mjt-ep-field">
                                    <label>Tags</label>
                                    @if (selectedTags.length > 0) {
                                        <div class="mjt-chip-row">
                                            @for (t of selectedTags; track t.ID) {
                                                <span class="mjt-tag-chip" [style.borderColor]="t.ColorCode || 'var(--mj-brand-primary)'">
                                                    <span>{{ t.Name }}</span>
                                                    @if (!ReadOnly) {
                                                        <button type="button" class="mjt-chip-x" (click)="removeTag(t.ID)">&times;</button>
                                                    }
                                                </span>
                                            }
                                        </div>
                                    }
                                    @if (!ReadOnly) {
                                        <div class="mjt-tag-add-row">
                                            <select class="mjt-ep-input" (change)="onTagSelected($event)">
                                                <option value="">Add existing tag...</option>
                                                @for (t of availableTagsFiltered; track t.ID) {
                                                    <option [value]="t.ID">{{ t.Name }}</option>
                                                }
                                            </select>
                                            <input
                                                type="text"
                                                name="newTag"
                                                class="mjt-ep-input"
                                                [(ngModel)]="newTagName"
                                                placeholder="Or create tag..."
                                                (keydown.enter)="createAndAddTag(); $event.preventDefault()" />
                                            <button type="button" mjButton variant="outline" size="sm" [disabled]="!newTagName.trim() || creatingTag" (click)="createAndAddTag()">
                                                <i class="fa-solid fa-plus" aria-hidden="true"></i>
                                            </button>
                                        </div>
                                    }
                                </div>
                            </div>
                        </details>

                        @if (saveError) {
                            <div class="mjt-ep-error" role="alert">{{ saveError }}</div>
                        }
                    </div>

                    <!-- Sticky MJ-Ordered Footer (Confirm LEFT · Cancel RIGHT) -->
                    <div class="mjt-ep-footer">
                        <button
                            type="submit"
                            mjButton
                            variant="primary"
                            size="sm"
                            [disabled]="ReadOnly || saving || !form.Name.trim()">
                            @if (saving) {
                                <i class="fa-solid fa-spinner fa-spin" aria-hidden="true"></i>
                            } @else {
                                <i class="fa-solid fa-check" aria-hidden="true"></i>
                            }
                            <span>{{ saving ? 'Saving...' : (isNew ? 'Create Task' : 'Save Changes') }}</span>
                            <kbd class="mjt-kbd">⌘↵</kbd>
                        </button>
                        <button type="button" mjButton variant="outline" size="sm" (click)="Cancel.emit()">
                            Cancel
                        </button>
                    </div>
                </form>
            }

            <bizapps-record-link-picker-dialog
                [Visible]="showLinkPicker"
                (RecordSelected)="onLinkedRecordAdded($event)"
                (Cancelled)="showLinkPicker = false">
            </bizapps-record-link-picker-dialog>
        </div>
    `,
    styles: [`
        :host {
            display: flex;
            flex-direction: column;
            height: 100%;
            min-height: 0;
            font-family: var(--mj-font-family);
            color: var(--mj-text-primary);
        }
        .mjt-ep {
            display: flex;
            flex-direction: column;
            height: 100%;
            min-height: 0;
        }
        .mjt-ep-loading {
            padding: 48px 24px;
            text-align: center;
            color: var(--mj-text-muted);
            font-size: var(--mj-text-sm, 14px);
        }
        .mjt-ep-form {
            display: flex;
            flex-direction: column;
            height: 100%;
            min-height: 0;
        }
        .mjt-ep-scroll {
            flex: 1;
            min-height: 0;
            overflow-y: auto;
            padding: 16px 20px 24px;
            display: flex;
            flex-direction: column;
            gap: 16px;
        }
        .mjt-type-strip {
            display: flex;
            align-items: center;
            gap: 6px;
            flex-wrap: wrap;
        }
        .mjt-type-pill {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 5px 11px;
            min-height: 30px;
            border-radius: var(--mj-radius-full, 9999px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-secondary);
            font-family: inherit;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
            cursor: pointer;
            transition: all 140ms ease;
        }
        .mjt-type-pill:hover:not(:disabled) {
            border-color: var(--mj-brand-primary);
            color: var(--mj-text-primary);
        }
        .mjt-type-pill.is-active {
            background: var(--mj-brand-primary);
            border-color: var(--mj-brand-primary);
            color: var(--mj-text-inverse);
        }
        .mjt-type-locked {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            padding: 6px 12px;
            border-radius: var(--mj-radius-full, 9999px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-primary);
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
            align-self: flex-start;
        }
        .mjt-type-locked-note {
            color: var(--mj-text-muted);
            font-weight: var(--mj-font-normal, 400);
        }
        .mjt-ep-metric-toggle {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-medium, 500);
            color: var(--mj-text-secondary);
            cursor: pointer;
        }
        .mjt-ep-hero-fields {
            display: flex;
            flex-direction: column;
            gap: 10px;
        }
        .mjt-req { color: var(--mj-status-error-text); }
        .mjt-ep-title-input {
            width: 100%;
            padding: 8px 10px;
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-base, 16px);
            font-weight: var(--mj-font-semibold, 600);
            box-sizing: border-box;
        }
        .mjt-ep-title-input:focus,
        .mjt-ep-desc-input:focus,
        .mjt-ep-input:focus {
            outline: none;
            border-color: var(--mj-border-focus, var(--mj-brand-primary));
            box-shadow: 0 0 0 3px color-mix(in srgb, var(--mj-brand-primary) 15%, transparent);
        }
        .mjt-ep-desc-input {
            width: 100%;
            padding: 8px 10px;
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-sm, 14px);
            resize: vertical;
            box-sizing: border-box;
        }
        .mjt-ep-quick-grid {
            display: grid;
            grid-template-columns: repeat(2, minmax(0, 1fr));
            gap: 10px;
        }
        .mjt-ep-okr-grid {
            display: grid;
            grid-template-columns: repeat(3, minmax(0, 1fr));
            gap: 10px;
        }
        .mjt-span-2 {
            grid-column: span 2;
        }
        .mjt-ep-field {
            display: flex;
            flex-direction: column;
            gap: 4px;
            min-width: 0;
        }
        .mjt-ep-field label,
        .mjt-ep-label {
            font-size: 11.5px;
            font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-secondary);
        }
        .mjt-ep-input {
            width: 100%;
            padding: 7px 10px;
            min-height: 36px;
            border: 1px solid var(--mj-border-strong);
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-sm, 14px);
            box-sizing: border-box;
        }
        .mjt-ep-section {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }
        .mjt-ep-section-head {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
        }
        .mjt-ep-btn-pair {
            display: flex;
            align-items: center;
            gap: 4px;
        }
        .mjt-assignee-row {
            display: flex;
            align-items: center;
            gap: 6px;
        }
        .mjt-grow { flex: 1; min-width: 0; }
        .mjt-role-sel { width: 120px; flex-shrink: 0; }
        .mjt-icon-btn {
            width: 32px;
            height: 32px;
            border-radius: var(--mj-radius-md, 8px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-muted);
            cursor: pointer;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            flex-shrink: 0;
        }
        .mjt-icon-btn:hover {
            border-color: var(--mj-status-error);
            color: var(--mj-status-error-text);
            background: var(--mj-status-error-bg);
        }
        .mjt-ep-adaptive {
            padding: 12px 14px;
            border-radius: var(--mj-radius-md, 8px);
            border: 1px solid color-mix(in oklab, var(--mj-brand-primary) 26%, var(--mj-border-default));
            background: color-mix(in oklab, var(--mj-brand-primary) 4%, var(--mj-bg-surface-sunken));
            display: flex;
            flex-direction: column;
            gap: 10px;
        }
        .mjt-ep-adaptive--violet {
            border-color: color-mix(in oklab, var(--mj-brand-primary) 34%, var(--mj-border-default));
            background: color-mix(in oklab, var(--mj-brand-primary) 6%, var(--mj-bg-surface));
        }
        .mjt-ep-adaptive-title {
            display: flex;
            align-items: center;
            gap: 7px;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-bold, 700);
            color: var(--mj-text-primary);
        }
        .mjt-ep-hint {
            margin: 0;
            font-size: var(--mj-text-xs, 12px);
            color: var(--mj-text-secondary);
        }
        .mjt-hook-row,
        .mjt-chip-row {
            display: flex;
            align-items: center;
            gap: 6px;
            flex-wrap: wrap;
        }
        .mjt-hook-badge,
        .mjt-link-pill,
        .mjt-tag-chip {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 3px 9px;
            border-radius: var(--mj-radius-full, 9999px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-medium, 500);
        }
        .mjt-link-pill {
            color: var(--mj-text-link);
        }
        .mjt-chip-x {
            border: none;
            background: transparent;
            color: var(--mj-text-muted);
            cursor: pointer;
            padding: 0 2px;
            font-size: 12px;
        }
        .mjt-ep-subtasks {
            display: flex;
            flex-direction: column;
            gap: 6px;
        }
        .mjt-sub-draft {
            display: flex;
            align-items: center;
            gap: 8px;
            padding: 6px 10px;
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-sm, 4px);
            font-size: var(--mj-text-xs, 12px);
        }
        .mjt-sub-add-row,
        .mjt-tag-add-row {
            display: flex;
            align-items: center;
            gap: 6px;
        }
        .mjt-ep-details {
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface);
        }
        .mjt-ep-details-sum {
            padding: 10px 12px;
            cursor: pointer;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-secondary);
            display: flex;
            align-items: center;
            gap: 8px;
            list-style: none;
        }
        .mjt-ep-details-sum::-webkit-details-marker { display: none; }
        .mjt-ep-details-body {
            padding: 0 12px 12px;
            display: flex;
            flex-direction: column;
            gap: 10px;
            border-top: 1px solid var(--mj-border-subtle);
            padding-top: 12px;
        }
        .mjt-ep-error {
            padding: 10px 12px;
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border: 1px solid var(--mj-status-error-border);
            font-size: var(--mj-text-xs, 12px);
        }
        .mjt-ep-footer {
            display: flex;
            align-items: center;
            gap: 8px;
            padding: 12px 20px max(12px, env(safe-area-inset-bottom, 0px));
            border-top: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            flex-shrink: 0;
        }
        .mjt-kbd {
            font-family: var(--mj-font-family-mono, monospace);
            font-size: 10.5px;
            padding: 1px 5px;
            border-radius: 4px;
            background: color-mix(in srgb, var(--mj-text-inverse) 20%, transparent);
            color: inherit;
            margin-left: 4px;
        }
        @media (max-width: 540px) {
            .mjt-ep-quick-grid,
            .mjt-ep-okr-grid {
                grid-template-columns: minmax(0, 1fr);
            }
            .mjt-span-2 {
                grid-column: span 1;
            }
        }
    `],
})
export class TaskEditPanelComponent implements OnChanges {
    @Input() Provider: IMetadataProvider | null = null;
    @Input() TaskID: string | null = null;
    @Input() DefaultCategoryID: string | null = null;
    @Input() DefaultOrganizationID: string | null = null;
    @Input() DefaultTypeID: string | null = null;
    @Input() DefaultParentID: string | null = null;
    @Input() AssigneeScope: string | string[] | null = null;
    @Input() ParentTaskFilter: string | null = null;
    @Input() ReadOnly = false;

    public get ProviderToUse(): IMetadataProvider {
        return this.Provider ?? Metadata.Provider;
    }

    @Output() BeforeSave = new EventEmitter<BeforeTaskSaveEvent>();
    @Output() Saved = new EventEmitter<string>();
    @Output() Cancel = new EventEmitter<void>();

    public form: TaskEditFormData = this.defaultForm();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public loading = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public saving = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public saveError: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public showLinkPicker = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public taskTypes: TaskTypeOption[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public allTypeStatuses: TaskWidgetTypeStatus[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public categories: { ID: string; Name: string }[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public organizations: OrgOption[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public people: PersonRow[] = [];
    public mjRoles: { ID: string; Name: string }[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public roles: { ID: string; Name: string }[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public availableTasks: { ID: string; Name: string }[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public assignees: AssigneeRow[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public allTags: TagOption[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public selectedTags: TagOption[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public linkedRecords: TaskWidgetLinkedRecord[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public draftSubtasks: string[] = [];  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public newSubtaskDraft = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public newTagName = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public creatingTag = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public isNew = true;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public timeTrackingEnabled = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public trackMetrics = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    private peopleEntityID: string | null = null;
    private rolesEntityID: string | null = null;
    private cdr = inject(ChangeDetectorRef);

    /** Task types eligible for generic task creation (excludes extension-managed & inactive types). */
    public get creatableTaskTypes(): TaskTypeOption[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return FilterGenericCreatableTaskTypes(this.taskTypes);
    }

    public get activeTaskType(): TaskTypeOption | undefined {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.taskTypes.find((t) => UUIDsEqual(t.ID, this.form.TypeID));
    }

    /** True when editing an existing task whose Type is extension-managed or inactive. */
    public get isCurrentTypeLocked(): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return !this.isNew && Boolean(this.activeTaskType) && !IsGenericCreatableTaskType(this.activeTaskType);
    }

    public get currentTypeOwnershipNote(): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const tt = this.activeTaskType;
        if (!tt) return '';
        if (HasTaskTypeExtensionEntity(tt)) {
            return 'Managed by extension app (read-only)';
        }
        return 'Inactive type (read-only)';
    }

    private hasMetricValues(): boolean {
        return (
            this.form.BaselineValue != null ||
            this.form.TargetValue != null ||
            this.form.CurrentValue != null ||
            Boolean(this.form.UnitOfMeasure.trim()) ||
            Boolean(this.form.PlanningPeriod.trim())
        );
    }

    public get ActiveArchetype(): TaskUiArchetype {
        const tt = this.activeTaskType;
        return ResolveTaskUiArchetype(
            tt ? { Code: tt.Code, Name: tt.Name, IsApproval: tt.IsApproval } : null,
            { TargetValue: this.form.TargetValue },
        );
    }

    public get activeTypeStatuses(): TaskWidgetTypeStatus[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!this.form.TypeID) return [];
        return this.allTypeStatuses
            .filter((s) => UUIDsEqual(s.TaskTypeID, this.form.TypeID))
            .sort((a, b) => a.Sequence - b.Sequence);
    }

    public get availableTagsFiltered(): TagOption[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const selectedIds = new Set(this.selectedTags.map((t) => t.ID));
        return this.allTags.filter((t) => !selectedIds.has(t.ID));
    }

    @HostListener('keydown', ['$event'])
    public onHostKeydown(event: KeyboardEvent): void {
        if ((event.metaKey || event.ctrlKey) && event.key === 'Enter') {
            event.preventDefault();
            void this.save();
        }
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (
            changes['TaskID'] ||
            changes['DefaultCategoryID'] ||
            changes['DefaultOrganizationID'] ||
            changes['DefaultTypeID'] ||
            changes['DefaultParentID']
        ) {
            void this.init();
        }
    }

    private defaultForm(): TaskEditFormData {
        return {
            Name: '',
            Description: '',
            Status: 'Open',
            Priority: 'Medium',
            StartedAt: null,
            DueAt: null,
            PercentComplete: 0,
            HoursEstimated: null,
            HoursActual: null,
            BlockedReason: '',
            CompletionNotes: '',
            TypeID: this.DefaultTypeID ?? '',
            TaskTypeStatusID: null,
            CategoryID: this.DefaultCategoryID ?? null,
            OrganizationID: this.DefaultOrganizationID ?? null,
            ParentID: this.DefaultParentID ?? null,
            BaselineValue: null,
            TargetValue: null,
            CurrentValue: null,
            UnitOfMeasure: '',
            MetricDirection: 'Increase',
            PlanningPeriod: '',
            CheckInCadence: 'Weekly',
        };
    }

    private async init(): Promise<void> {
        this.isNew = !this.TaskID;
        this.saveError = null;
        this.trackMetrics = false;
        this.draftSubtasks = [];
        this.newSubtaskDraft = '';
        await this.loadLookups();
        if (this.TaskID) {
            await this.loadTask();
        } else {
            this.form = this.defaultForm();
            this.assignees = [];
            this.selectedTags = [];
            this.linkedRecords = [];
            const creatable = this.creatableTaskTypes;
            const matchedRequested = this.form.TypeID
                ? creatable.find((t) => UUIDsEqual(t.ID, this.form.TypeID))
                : undefined;
            if (matchedRequested) {
                this.form.TypeID = matchedRequested.ID;
            } else if (creatable.length > 0) {
                const general = creatable.find((t) => t.Code === 'GENERAL') ?? creatable[0];
                this.form.TypeID = general.ID;
            } else {
                this.form.TypeID = '';
            }
            this.cdr.markForCheck();
        }
    }

    public selectTaskType(tt: TaskTypeOption): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!IsGenericCreatableTaskType(tt)) {
            return;
        }
        this.form.TypeID = tt.ID;
        if (this.isNew && tt.DefaultPriority) {
            this.form.Priority = tt.DefaultPriority;
        }
        const statuses = this.activeTypeStatuses;
        const defaultStage = statuses.find((s) => s.IsDefault) ?? statuses[0] ?? null;
        this.form.TaskTypeStatusID = defaultStage?.ID ?? null;
        this.cdr.markForCheck();
    }

    public onTypeStatusSelected(statusId: string | null): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!statusId) return;
        const match = this.activeTypeStatuses.find((s) => s.ID === statusId);
        if (match) {
            this.form.Status = match.MacroStatus;
        }
    }

    public addDraftSubtask(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const title = this.newSubtaskDraft.trim();
        if (!title) return;
        this.draftSubtasks = [...this.draftSubtasks, title];
        this.newSubtaskDraft = '';
        this.cdr.markForCheck();
    }

    public removeDraftSubtask(index: number): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.draftSubtasks = this.draftSubtasks.filter((_, i) => i !== index);
        this.cdr.markForCheck();
    }

    public onLinkedRecordAdded(record: TaskWidgetLinkedRecord): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.showLinkPicker = false;
        const exists = this.linkedRecords.some(
            (r) => r.EntityName === record.EntityName && UUIDsEqual(r.RecordID, record.RecordID),
        );
        if (!exists) {
            this.linkedRecords = [...this.linkedRecords, record];
        }
        this.cdr.markForCheck();
    }

    public removeLinkedRecord(index: number): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.linkedRecords = this.linkedRecords.filter((_, i) => i !== index);
        this.cdr.markForCheck();
    }

    private async loadLookups(): Promise<void> {
        const provider = this.ProviderToUse;
        const rv = CreateTasksRunView(provider);
        const scopeFilter = this.buildAssigneeScopeFilter();

        const dynamicParams: RunViewParams[] = [
            {
                EntityName: 'MJ_BizApps_Tasks: Tasks',
                ExtraFilter: this.ParentTaskFilter || "Status <> 'Cancelled'",
                OrderBy: 'Name ASC',
                MaxRows: 250,
                ResultType: 'simple',
            },
        ];
        if (scopeFilter) {
            dynamicParams.push({
                EntityName: 'MJ_BizApps_Common: People',
                ExtraFilter: scopeFilter,
                OrderBy: 'FirstName ASC, LastName ASC',
                ResultType: 'simple',
            });
        }

        const [engine, orgs, allPeople, dynamicResults] = await Promise.all([
            EnsureTasksEngineLoaded(provider),
            TasksEngineBase.Instance.GetOrLoadActiveOrganizations(provider).catch(() => []),
            scopeFilter ? Promise.resolve(null) : TasksEngineBase.Instance.GetOrLoadAllPeople(provider).catch(() => []),
            RunViewsBatch(rv, dynamicParams).catch(() => []),
        ]);

        const tasksRes = dynamicResults[0];
        const scopedPeopleRes = scopeFilter ? dynamicResults[1] : undefined;

        const order = ['GENERAL', 'ACTION_ITEM', 'DELIVERABLE', 'APPROVAL_REQUEST', 'AGENT_TASK', 'FOLLOW_UP'];
        const rawTypes: TaskTypeOption[] = engine.TaskTypes.map((tt) => ({
            ID: tt.ID,
            Name: tt.Name,
            Code: tt.Code,
            IconClass: tt.IconClass,
            DefaultPriority: tt.DefaultPriority,
            IsApproval: tt.IsApproval,
            ExtensionEntity: tt.ExtensionEntity,
            IsActive: tt.IsActive,
            OnCompleteAction: tt.OnCompleteAction,
            OnRejectAction: tt.OnRejectAction,
            OnCancelAction: tt.OnCancelAction,
        }));
        this.taskTypes = [...rawTypes].sort((a, b) => {
            const ia = order.indexOf(a.Code);
            const ib = order.indexOf(b.Code);
            if (ia >= 0 && ib >= 0) return ia - ib;
            if (ia >= 0) return -1;
            if (ib >= 0) return 1;
            return a.Name.localeCompare(b.Name);
        });
        this.allTypeStatuses = MapTaskTypeStatusesToWidget(engine.ActiveTypeStatuses);
        this.categories = engine.ActiveCategories.map((c) => ({ ID: c.ID, Name: c.Name }));
        this.organizations = [...orgs];
        this.people = scopeFilter
            ? ((scopedPeopleRes?.Results ?? []) as PersonRow[])
            : (allPeople ?? []).map((p) => ({ ID: p.ID, FirstName: p.FirstName, LastName: p.LastName }));
        this.roles = engine.TaskRoles.map((r) => ({ ID: r.ID, Name: r.Name }));
        this.mjRoles = (provider.Roles ?? []).map((r) => ({ ID: r.ID, Name: r.Name }));
        this.availableTasks = ((tasksRes?.Results ?? []) as Array<{ ID: string; Name: string }>).filter(
            (t) => t.ID !== this.TaskID,
        );
        this.allTags = engine.TaskTags.map((t) => ({ ID: t.ID, Name: t.Name, ColorCode: t.ColorCode }));
        this.peopleEntityID = provider.EntityByName('MJ_BizApps_Common: People')?.ID ?? null;
        this.rolesEntityID = provider.EntityByName(ROLES_ENTITY)?.ID ?? null;
        try {
            await TasksSettings.Load(provider);
            this.timeTrackingEnabled = TasksSettings.TimeTrackingEnabled(provider);
        } catch {
            this.timeTrackingEnabled = TasksSettings.TimeTrackingEnabled(provider);
        }
        this.cdr.markForCheck();
    }

    private async loadTask(): Promise<void> {
        if (!this.TaskID) return;
        this.loading = true;
        this.cdr.markForCheck();
        try {
            const provider = this.ProviderToUse;
            const safeTaskId = EscapeSQLString(this.TaskID);
            const rv = CreateTasksRunView(provider);

            const entityPromise = (async () => {
                const entity = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
                await entity.InnerLoad(CompositeKey.FromID(this.TaskID!));
                return entity;
            })();

            const [entity, [assignRes, tagLinksRes, linksRes]] = await Promise.all([
                entityPromise,
                RunViewsBatch(rv, [
                    {
                        EntityName: 'MJ_BizApps_Tasks: Task Assignments',
                        ExtraFilter: `TaskID = '${safeTaskId}'`,
                        ResultType: 'simple',
                    },
                    {
                        EntityName: 'MJ_BizApps_Tasks: Task Tag Links',
                        ExtraFilter: `TaskID = '${safeTaskId}'`,
                        ResultType: 'simple',
                    },
                    {
                        EntityName: 'MJ_BizApps_Tasks: Task Links',
                        ExtraFilter: `TaskID = '${safeTaskId}'`,
                        ResultType: 'simple',
                    },
                ]),
            ]);

            this.form = {
                Name: entity.Name ?? '',
                Description: entity.Description ?? '',
                Status: entity.Status,
                Priority: entity.Priority,
                StartedAt: entity.StartedAt ? new Date(entity.StartedAt).toISOString().split('T')[0] : null,
                DueAt: entity.DueAt ? new Date(entity.DueAt).toISOString().split('T')[0] : null,
                PercentComplete: entity.PercentComplete ?? 0,
                HoursEstimated: entity.HoursEstimated,
                HoursActual: entity.HoursActual,
                BlockedReason: entity.BlockedReason ?? '',
                CompletionNotes: entity.CompletionNotes ?? '',
                TypeID: entity.TypeID,
                TaskTypeStatusID: entity.TaskTypeStatusID,
                CategoryID: entity.CategoryID,
                OrganizationID: entity.OrganizationID,
                ParentID: entity.ParentID,
                BaselineValue: entity.BaselineValue,
                TargetValue: entity.TargetValue,
                CurrentValue: entity.CurrentValue,
                UnitOfMeasure: entity.UnitOfMeasure ?? '',
                MetricDirection: entity.MetricDirection ?? 'Increase',
                PlanningPeriod: entity.PlanningPeriod ?? '',
                CheckInCadence: entity.CheckInCadence ?? 'Weekly',
            };
            this.trackMetrics = this.hasMetricValues();

            const assignmentRows = (assignRes?.Results ?? []) as Array<{
                ID: string;
                AssigneeEntityID: string;
                AssigneeRecordID: string;
                RoleID: string | null;
            }>;
            this.assignees = assignmentRows.map((a) => {
                const isRole = Boolean(this.rolesEntityID && UUIDsEqual(a.AssigneeEntityID, this.rolesEntityID));
                return {
                    AssigneeKind: isRole ? 'role' : 'person',
                    AssigneeRecordID: a.AssigneeRecordID,
                    DisplayName: '',
                    RoleID: a.RoleID ?? '',
                    IsNew: false,
                    ExistingID: a.ID,
                };
            });

            const tagLinkRows = (tagLinksRes?.Results ?? []) as Array<{ TagID: string }>;
            const tagIDs = new Set(tagLinkRows.map((l) => l.TagID.toLowerCase()));
            this.selectedTags = this.allTags.filter((t) => tagIDs.has(t.ID.toLowerCase()));

            const linkRows = (linksRes?.Results ?? []) as Array<{
                EntityID: string;
                RecordID: string;
                Description: string | null;
            }>;
            this.linkedRecords = linkRows.flatMap((l) => {
                const linkedEntity = provider.EntityByID(l.EntityID);
                if (!linkedEntity) return [];
                return [
                    {
                        EntityName: linkedEntity.Name,
                        RecordID: l.RecordID,
                        DisplayName: l.Description || linkedEntity.DisplayNameOrName,
                        IconClass: linkedEntity.Icon || 'fa-solid fa-link',
                    },
                ];
            });
        } finally {
            this.loading = false;
            this.cdr.markForCheck();
        }
    }

    private buildAssigneeScopeFilter(): string | undefined {
        if (!this.AssigneeScope) return undefined;
        if (Array.isArray(this.AssigneeScope)) {
            const validIDs = this.AssigneeScope.filter((id) => IsValidUUID(id));
            if (validIDs.length === 0) return undefined;
            return `ID IN (${validIDs.map((id) => `'${EscapeSQLString(id)}'`).join(',')})`;
        }
        return this.AssigneeScope;
    }

    public addAssignee(kind: 'person' | 'role' = 'person'): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.assignees = [
            ...this.assignees,
            {
                AssigneeKind: kind,
                AssigneeRecordID: '',
                DisplayName: '',
                RoleID: this.roles[0]?.ID ?? '',
                IsNew: true,
            },
        ];
        this.cdr.markForCheck();
    }

    public removeAssignee(index: number): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.assignees = this.assignees.filter((_, i) => i !== index);
        this.cdr.markForCheck();
    }

    public onAssigneePersonChanged(a: AssigneeRow): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const person = this.people.find((p) => p.ID === a.AssigneeRecordID);
        a.DisplayName = person ? `${person.FirstName ?? ''} ${person.LastName ?? ''}`.trim() : '';
    }

    public onTagSelected(event: Event): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const select = event.target as HTMLSelectElement;
        const tagID = select.value;
        if (!tagID) return;
        const tag = this.allTags.find((t) => t.ID === tagID);
        if (tag && !this.selectedTags.some((t) => t.ID === tagID)) {
            this.selectedTags = [...this.selectedTags, tag];
        }
        select.value = '';
        this.cdr.markForCheck();
    }

    public async createAndAddTag(): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const name = this.newTagName.trim();
        if (!name || this.creatingTag) return;

        const existing = this.allTags.find((t) => t.Name.toLowerCase() === name.toLowerCase());
        if (existing) {
            if (!this.selectedTags.some((t) => t.ID === existing.ID)) {
                this.selectedTags = [...this.selectedTags, existing];
            }
            this.newTagName = '';
            this.cdr.markForCheck();
            return;
        }

        this.creatingTag = true;
        this.cdr.markForCheck();
        try {
            const tag = await Metadata.Provider.GetEntityObject<mjBizAppsTasksTaskTagEntity>('MJ_BizApps_Tasks: Task Tags');
            tag.NewRecord();
            tag.Name = name;
            tag.ColorCode = null;
            const saved = await tag.Save();
            if (!saved) {
                this.saveError = tag.LatestResult?.CompleteMessage || 'The tag could not be saved.';
                return;
            }
            const created: TagOption = { ID: tag.ID, Name: tag.Name, ColorCode: tag.ColorCode };
            this.allTags = [...this.allTags, created];
            this.selectedTags = [...this.selectedTags, created];
            this.newTagName = '';
        } finally {
            this.creatingTag = false;
            this.cdr.markForCheck();
        }
    }

    public removeTag(tagID: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.selectedTags = this.selectedTags.filter((t) => t.ID !== tagID);
        this.cdr.markForCheck();
    }

    public async save(): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.ReadOnly || this.saving || !this.form.Name.trim()) return;

        const before = new BeforeTaskSaveEvent(this.TaskID, { ...this.form });
        this.BeforeSave.emit(before);
        if (before.Cancel) return;

        const hasPersonAssignees = this.assignees.some(
            (row) => (row.AssigneeKind ?? 'person') === 'person' && Boolean(row.AssigneeRecordID || row.PersonID),
        );
        if (!this.peopleEntityID && hasPersonAssignees) {
            this.saveError = 'People is not installed, so assignees cannot be saved.';
            this.cdr.markForCheck();
            return;
        }

        this.saving = true;
        this.saveError = null;
        this.cdr.markForCheck();

        try {
            const entity = await Metadata.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
            if (this.TaskID) {
                const loaded = await entity.InnerLoad(new CompositeKey([{ FieldName: 'ID', Value: this.TaskID }]));
                if (!loaded) {
                    this.saveError = 'Could not load the task for editing.';
                    return;
                }
                await Promise.all([
                    entity.Assignments.Load(true),
                    entity.TagLinks.Load(true),
                    entity.Links.Load(true),
                ]);
            } else {
                entity.NewRecord();
            }

            entity.Name = this.form.Name.trim();
            entity.Description = this.form.Description.trim() || null;
            entity.Status = this.form.Status;
            entity.Priority = this.form.Priority;
            entity.StartedAt = this.form.StartedAt ? new Date(`${this.form.StartedAt}T09:00:00`) : null;
            entity.DueAt = this.form.DueAt ? new Date(`${this.form.DueAt}T17:00:00`) : null;
            entity.PercentComplete = this.form.PercentComplete ?? 0;
            entity.HoursEstimated = this.form.HoursEstimated;
            entity.HoursActual = this.form.HoursActual;
            entity.BlockedReason = this.form.BlockedReason.trim() || null;
            entity.CompletionNotes = this.form.CompletionNotes.trim() || null;
            entity.ParentID = this.form.ParentID;
            if (this.form.TypeID) entity.TypeID = this.form.TypeID;
            entity.TaskTypeStatusID = this.form.TaskTypeStatusID;
            entity.CategoryID = this.form.CategoryID;
            entity.OrganizationID = this.form.OrganizationID;

            if (this.ActiveArchetype === 'key-result' || this.trackMetrics || this.hasMetricValues()) {
                entity.BaselineValue = this.form.BaselineValue;
                entity.TargetValue = this.form.TargetValue;
                entity.CurrentValue = this.form.CurrentValue;
                entity.UnitOfMeasure = this.form.UnitOfMeasure.trim() || null;
                entity.MetricDirection = this.form.MetricDirection;
                entity.PlanningPeriod = this.form.PlanningPeriod.trim() || null;
                entity.CheckInCadence = this.form.CheckInCadence;
            }

            // Compose Assignments onto entity.Assignments (atomic graph save)
            const retainedExistingIDs = new Set(
                this.assignees
                    .filter((a) => !a.IsNew && a.ExistingID)
                    .map((a) => a.ExistingID!.toLowerCase()),
            );
            for (const existing of [...entity.Assignments.Items]) {
                if (!retainedExistingIDs.has(existing.ID.toLowerCase())) {
                    entity.Assignments.Remove(existing);
                }
            }
            for (const a of this.assignees) {
                const recordID = a.AssigneeRecordID || a.PersonID;
                if (!recordID) continue;
                const entityID = a.AssigneeKind === 'role' ? this.rolesEntityID : this.peopleEntityID;
                if (!entityID) continue;

                if (!a.IsNew && a.ExistingID) {
                    const existing = entity.Assignments.Items.find((item) => UUIDsEqual(item.ID, a.ExistingID));
                    if (existing) {
                        existing.AssigneeEntityID = entityID;
                        existing.AssigneeRecordID = recordID;
                        if (a.RoleID) existing.RoleID = a.RoleID;
                    }
                } else {
                    const assignment = await entity.Assignments.Create();
                    assignment.AssigneeEntityID = entityID;
                    assignment.AssigneeRecordID = recordID;
                    if (a.RoleID) assignment.RoleID = a.RoleID;
                }
            }

            // Compose TagLinks onto entity.TagLinks (atomic graph save)
            const selectedTagIDs = new Set(this.selectedTags.map((t) => t.ID.toLowerCase()));
            for (const existing of [...entity.TagLinks.Items]) {
                if (!selectedTagIDs.has(existing.TagID.toLowerCase())) {
                    entity.TagLinks.Remove(existing);
                }
            }
            for (const tag of this.selectedTags) {
                const alreadyLinked = entity.TagLinks.Items.some((item) => UUIDsEqual(item.TagID, tag.ID));
                if (!alreadyLinked) {
                    const link = await entity.TagLinks.Create();
                    link.TagID = tag.ID;
                }
            }

            // Compose Linked Records onto entity.Links (atomic graph save)
            const desiredLinkKeys = new Set<string>();
            for (const rec of this.linkedRecords) {
                const targetEntity = Metadata.Provider.EntityByName(rec.EntityName);
                if (!targetEntity) continue;
                const key = `${targetEntity.ID.toLowerCase()}|${rec.RecordID.toLowerCase()}`;
                desiredLinkKeys.add(key);
                const already = entity.Links.Items.some(
                    (e) => `${e.EntityID.toLowerCase()}|${e.RecordID.toLowerCase()}` === key,
                );
                if (!already) {
                    const link = await entity.Links.Create();
                    link.EntityID = targetEntity.ID;
                    link.RecordID = rec.RecordID;
                    link.Description = rec.DisplayName;
                }
            }
            for (const existing of [...entity.Links.Items]) {
                const key = `${existing.EntityID.toLowerCase()}|${existing.RecordID.toLowerCase()}`;
                if (!desiredLinkKeys.has(key)) {
                    entity.Links.Remove(existing);
                }
            }

            const taskSaved = await entity.Save();
            if (!taskSaved) {
                this.saveError = entity.LatestResult?.CompleteMessage ?? 'Failed to save task.';
                return;
            }
            const savedID = entity.ID;

            await this.persistDraftSubtasks(savedID);
            this.Saved.emit(savedID);
        } finally {
            this.saving = false;
            this.cdr.markForCheck();
        }
    }

    private async persistDraftSubtasks(parentTaskID: string): Promise<void> {
        if (!this.isNew || this.draftSubtasks.length === 0) return;
        const generalType =
            this.creatableTaskTypes.find((t) => t.Code === 'GENERAL')?.ID ??
            this.creatableTaskTypes[0]?.ID ??
            this.form.TypeID;
        for (let i = 0; i < this.draftSubtasks.length; i++) {
            const child = await Metadata.Provider.GetEntityObject<mjBizAppsTasksTaskEntity>('MJ_BizApps_Tasks: Tasks');
            child.NewRecord();
            child.Name = this.draftSubtasks[i];
            child.ParentID = parentTaskID;
            child.TypeID = generalType;
            child.CategoryID = this.form.CategoryID;
            child.Status = 'Open';
            child.Priority = this.form.Priority;
            child.Sequence = (i + 1) * 10;
            await child.Save();
        }
    }

    public async createRole(roleName: string): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const name = roleName.trim();
        if (!name) return;
        const role = await Metadata.Provider.GetEntityObject<mjBizAppsTasksTaskRoleEntity>('MJ_BizApps_Tasks: Task Roles');
        role.NewRecord();
        role.Name = name;
        if (await role.Save()) {
            this.roles = [...this.roles, { ID: role.ID, Name: role.Name }];
            this.cdr.markForCheck();
        }
    }
}
