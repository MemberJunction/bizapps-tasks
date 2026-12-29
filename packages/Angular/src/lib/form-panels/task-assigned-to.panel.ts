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
import { FormsModule } from '@angular/forms';
import { Subscription } from 'rxjs';
import { CompositeKey, LogError, type IMetadataProvider } from '@memberjunction/core';
import { NormalizeUUID, RegisterClassEx, UUIDsEqual } from '@memberjunction/global';
import { BaseFormPanel, BaseFormsModule, type FormNavigationEvent } from '@memberjunction/ng-base-forms';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import { FormatTaskStatusLabel, TasksEngineBase, type TasksDirectoryPerson } from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskRoleEntity,
} from '@mj-biz-apps/tasks-entities';
import { PEOPLE_ENTITY } from '../current-person';
import { TASKS_ENTITY } from '../open-task-record';
import { ROLES_ENTITY, TASK_ASSIGNMENTS_ENTITY } from '../role-assignees';
import { EnsureTasksEngineLoaded } from '../tasks-engine.helper';
import {
    LoadTaskAssigneesForForm,
    NotifyTaskAssignmentsChanged,
    OnTaskAssignmentsChanged,
    ResolveTaskFormProvider,
    type TaskFormAssigneeItem,
} from './task-assignees.helper';

interface RoleOption {
    ID: string;
    Name: string;
}

/**
 * Promotes **Assigned To** to the very top of the primary `Task Details` section
 * (`inSectionKey: 'taskDetails'`, `sectionPosition: 'start'`) on the `MJ_BizApps_Tasks: Tasks`
 * entity form so assignees are immediately visible and editable alongside Name, Status, Priority,
 * and Due Date instead of buried in the related-entity grid.
 */
@RegisterClassEx(BaseFormPanel, {
    key: 'form-panel:Tasks:assigned-to',
    metadata: {
        entity: TASKS_ENTITY,
        slot: 'after-fields',
        sortKey: 100,
        contributionKey: 'assigned-to',
        inSectionKey: 'taskDetails',
        sectionPosition: 'start',
    },
})
@Component({
    standalone: true,
    selector: 'mjt-task-assigned-to-panel',
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [FormsModule, BaseFormsModule, MJButtonDirective],
    template: `
        <div class="mjt-assigned-field" data-field="assigned-to">
            <div class="mjt-assigned-field__header">
                <span class="mjt-assigned-field__label">Assigned To</span>
                @if (EditMode && !Adding && !Busy && CanCreateAssignments && (CanReadPeople || AvailableRoles.length > 0)) {
                    <div class="mjt-assigned-field__add-btns">
                        @if (CanReadPeople) {
                            <button
                                type="button"
                                mjButton
                                variant="flat"
                                size="sm"
                                (click)="OpenAddPicker('person')">
                                <i class="fa-solid fa-user-plus" aria-hidden="true"></i>
                                <span>Person</span>
                            </button>
                        }
                        @if (AvailableRoles.length > 0) {
                            <button
                                type="button"
                                mjButton
                                variant="flat"
                                size="sm"
                                (click)="OpenAddPicker('role')">
                                <i class="fa-solid fa-users" aria-hidden="true"></i>
                                <span>MJ Role</span>
                            </button>
                        }
                    </div>
                }
            </div>

            <div class="mjt-assigned-field__body">
                @if (Loading) {
                    <span class="mjt-assigned-field__muted">Loading assignees...</span>
                } @else if (Assignees.length === 0) {
                    <span class="mjt-assigned-field__muted">Unassigned</span>
                } @else {
                    <div class="mjt-assigned-chips">
                        @for (a of Assignees; track a.AssignmentID) {
                            <span class="mjt-assigned-chip" [class.mjt-assigned-chip--role]="a.IsRole">
                                <i
                                    class="fa-solid mjt-assigned-chip__icon"
                                    [class.fa-users]="a.IsRole"
                                    [class.fa-user]="!a.IsRole"
                                    aria-hidden="true"></i>
                                <span
                                    class="mjt-assigned-chip__name"
                                    mjRecordLink
                                    [EntityName]="a.AssigneeEntityName"
                                    [RecordID]="a.AssigneeRecordID"
                                    [DisplayName]="a.DisplayName"
                                    [Provider]="ProviderToUse"
                                    (Navigate)="OnNavigate($event)">
                                    {{ a.DisplayName }}
                                </span>
                                @if (a.RoleName) {
                                    <span class="mjt-assigned-chip__role">{{ a.RoleName }}</span>
                                }
                                <span class="mjt-assigned-chip__status">{{ FormatStatus(a.Status) }}</span>
                                @if (EditMode && CanDeleteAssignments) {
                                    <button
                                        type="button"
                                        class="mjt-assigned-chip__remove"
                                        [disabled]="Busy"
                                        [attr.aria-label]="'Remove ' + a.DisplayName"
                                        (click)="RemoveAssignee(a)">
                                        <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                                    </button>
                                }
                            </span>
                        }
                    </div>
                }

                @if (EditMode && Adding && CanCreateAssignments) {
                    <div class="mjt-assigned-picker">
                        @if (AddKind === 'role') {
                            <select
                                class="mjt-assigned-select mjt-assigned-select--grow"
                                [(ngModel)]="SelectedAssigneeID"
                                [disabled]="Busy"
                                aria-label="Select MJ Role to assign">
                                <option value="">Select MJ Role...</option>
                                @for (r of AvailableRoles; track r.ID) {
                                    <option [value]="r.ID">{{ r.Name }}</option>
                                }
                            </select>
                        } @else {
                            <select
                                class="mjt-assigned-select mjt-assigned-select--grow"
                                [(ngModel)]="SelectedAssigneeID"
                                [disabled]="Busy"
                                aria-label="Select person to assign">
                                <option value="">Select person...</option>
                                @for (p of AvailablePeople; track p.ID) {
                                    <option [value]="p.ID">{{ PersonDisplayName(p) }}</option>
                                }
                            </select>
                        }
                        @if (TaskRoles.length > 0) {
                            <select
                                class="mjt-assigned-select"
                                [(ngModel)]="SelectedTaskRoleID"
                                [disabled]="Busy"
                                aria-label="Task role">
                                @for (tr of TaskRoles; track tr.ID) {
                                    <option [value]="tr.ID">{{ tr.Name }}</option>
                                }
                            </select>
                        }
                        <button
                            type="button"
                            mjButton
                            variant="primary"
                            size="sm"
                            [disabled]="Busy || !SelectedAssigneeID"
                            (click)="ConfirmAddAssignee()">
                            Add
                        </button>
                        <button
                            type="button"
                            mjButton
                            variant="outline"
                            size="sm"
                            [disabled]="Busy"
                            (click)="CancelAddPicker()">
                            Cancel
                        </button>
                    </div>
                }

                @if (ErrorMessage) {
                    <div class="mjt-assigned-error" role="alert">{{ ErrorMessage }}</div>
                }
            </div>
        </div>
    `,
    styles: [`
        .mjt-assigned-field {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2);
            padding: var(--mj-space-3) var(--mj-space-3);
            margin-bottom: var(--mj-space-3);
            border: 1px solid var(--mj-border-subtle);
            border-radius: var(--mj-radius-md);
            background: var(--mj-bg-surface-sunken);
            grid-column: 1 / -1;
        }
        .mjt-assigned-field__header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-2);
            flex-wrap: wrap;
        }
        .mjt-assigned-field__label {
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-secondary);
            text-transform: uppercase;
            letter-spacing: 0.04em;
        }
        .mjt-assigned-field__add-btns {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
        }
        .mjt-assigned-field__body {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2);
        }
        .mjt-assigned-field__muted {
            font-size: var(--mj-text-sm);
            color: var(--mj-text-muted);
            font-style: italic;
        }
        .mjt-assigned-chips {
            display: flex;
            flex-wrap: wrap;
            gap: var(--mj-space-2);
            align-items: center;
        }
        .mjt-assigned-chip {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-2);
            padding: 4px 10px;
            border-radius: var(--mj-radius-full);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-medium);
        }
        .mjt-assigned-chip--role {
            border-color: color-mix(in srgb, var(--mj-brand-primary) 35%, var(--mj-border-default));
        }
        .mjt-assigned-chip__icon {
            color: var(--mj-brand-primary);
            font-size: 11px;
        }
        .mjt-assigned-chip__name {
            color: var(--mj-text-link);
            font-weight: var(--mj-font-semibold);
            cursor: pointer;
        }
        .mjt-assigned-chip__role {
            padding: 1px 6px;
            border-radius: var(--mj-radius-sm);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-secondary);
            font-size: 11px;
        }
        .mjt-assigned-chip__status {
            font-size: 11px;
            color: var(--mj-text-muted);
        }
        .mjt-assigned-chip__remove {
            border: none;
            background: transparent;
            color: var(--mj-text-muted);
            cursor: pointer;
            padding: 0 2px;
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-size: 12px;
        }
        .mjt-assigned-chip__remove:hover:not(:disabled) {
            color: var(--mj-status-error-text);
        }
        .mjt-assigned-picker {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2);
            flex-wrap: wrap;
            padding-top: var(--mj-space-1);
        }
        .mjt-assigned-select {
            min-height: 32px;
            padding: 4px 10px;
            border-radius: var(--mj-radius-md);
            border: 1px solid var(--mj-border-strong);
            background: var(--mj-bg-surface);
            color: var(--mj-text-primary);
            font-family: inherit;
            font-size: var(--mj-text-xs);
        }
        .mjt-assigned-select--grow {
            flex: 1;
            min-width: 180px;
        }
        .mjt-assigned-error {
            font-size: var(--mj-text-xs);
            color: var(--mj-status-error-text);
            background: var(--mj-status-error-bg);
            padding: 6px 10px;
            border-radius: var(--mj-radius-sm);
        }
    `],
})
export class TaskAssignedToPanel extends BaseFormPanel<mjBizAppsTasksTaskEntity> implements OnInit, OnChanges, OnDestroy {
    private readonly cdr = inject(ChangeDetectorRef);

    /** Optional metadata/data provider override for multi-provider and impersonation hosts. */
    @Input() public Provider: IMetadataProvider | null = null;

    public Assignees: TaskFormAssigneeItem[] = [];
    public AvailablePeople: TasksDirectoryPerson[] = [];
    public AvailableRoles: RoleOption[] = [];
    public TaskRoles: mjBizAppsTasksTaskRoleEntity[] = [];
    public Loading = false;
    public Busy = false;
    public Adding = false;
    public AddKind: 'person' | 'role' = 'person';
    public SelectedAssigneeID = '';
    public SelectedTaskRoleID = '';
    public ErrorMessage = '';

    private initialized = false;
    private loadedTaskId: string | null = null;
    private lookupsLoaded = false;
    private loadSeq = 0;
    private unsubscribeChanges: (() => void) | null = null;
    private recordSavedSub: Subscription | null = null;

    public get ProviderToUse(): IMetadataProvider {
        return ResolveTaskFormProvider(
            this.Provider,
            this.FormComponent?.ProviderToUse,
            this.Record?.ProviderToUse,
        );
    }

    public get CanCreateAssignments(): boolean {
        return this.hasEntityPermission(TASK_ASSIGNMENTS_ENTITY, 'CanCreate');
    }

    public get CanDeleteAssignments(): boolean {
        return this.hasEntityPermission(TASK_ASSIGNMENTS_ENTITY, 'CanDelete');
    }

    public get CanReadPeople(): boolean {
        return this.hasEntityPermission(PEOPLE_ENTITY, 'CanRead');
    }

    public ngOnInit(): void {
        this.initialized = true;
        this.unsubscribeChanges = OnTaskAssignmentsChanged((changedTaskId) => {
            if (this.Record?.ID && UUIDsEqual(this.Record.ID, changedTaskId)) {
                void this.ReloadAssignees();
            }
        });
        this.bindRecordSaved();
        this.syncAvailableRoles();
        void this.ReloadAssignees();
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) return;
        if (changes['FormComponent']) {
            this.bindRecordSaved();
        }
        if (changes['Provider'] || changes['FormComponent']) {
            this.lookupsLoaded = false;
            this.syncAvailableRoles();
        }
        if (changes['Record'] && this.Record?.ID !== this.loadedTaskId) {
            this.Adding = false;
            this.ErrorMessage = '';
            void this.ReloadAssignees();
        } else if (changes['Provider']) {
            void this.ReloadAssignees();
        }
    }

    public override OnRecordRefreshed(_record: mjBizAppsTasksTaskEntity): void {
        this.Adding = false;
        this.ErrorMessage = '';
        void this.ReloadAssignees();
    }

    public ngOnDestroy(): void {
        this.unsubscribeChanges?.();
        this.unsubscribeChanges = null;
        this.recordSavedSub?.unsubscribe();
        this.recordSavedSub = null;
    }

    public async ReloadAssignees(): Promise<void> {
        const seq = ++this.loadSeq;
        if (!this.Record?.IsSaved || !this.Record.ID) {
            this.loadedTaskId = null;
            this.ErrorMessage = '';
            const stagedCount = this.Record?.Assignments?.Items?.length ?? 0;
            if (stagedCount > 0 && !this.lookupsLoaded) {
                this.Loading = true;
                this.cdr.markForCheck();
                try {
                    await this.loadEditorLookups();
                    if (seq !== this.loadSeq) return;
                } catch (err) {
                    if (seq !== this.loadSeq) return;
                    LogError(err);
                    this.ErrorMessage = err instanceof Error ? err.message : 'Failed to load assignee directory.';
                } finally {
                    if (seq === this.loadSeq) {
                        this.Loading = false;
                    }
                }
            }
            if (seq !== this.loadSeq) return;
            this.Assignees = this.projectUnsavedAssignments();
            this.cdr.markForCheck();
            return;
        }

        const taskId = this.Record.ID;
        this.loadedTaskId = taskId;
        this.Loading = true;
        this.ErrorMessage = '';
        this.cdr.markForCheck();
        try {
            const res = await LoadTaskAssigneesForForm(taskId, this.ProviderToUse);
            if (seq !== this.loadSeq) return;
            if (!res.Success) {
                this.Assignees = [];
                this.ErrorMessage = res.ErrorMessage || 'Failed to load task assignees.';
                return;
            }
            this.Assignees = res.Assignees;
        } catch (err) {
            if (seq !== this.loadSeq) return;
            LogError(err);
            this.Assignees = [];
            this.ErrorMessage = err instanceof Error ? err.message : 'Failed to load task assignees.';
        } finally {
            if (seq === this.loadSeq) {
                this.Loading = false;
                this.cdr.markForCheck();
            }
        }
    }

    public async OpenAddPicker(kind: 'person' | 'role'): Promise<void> {
        if (!this.CanCreateAssignments) return;
        if (kind === 'person' && !this.CanReadPeople) return;
        this.AddKind = kind;
        this.SelectedAssigneeID = '';
        this.ErrorMessage = '';
        this.Adding = true;
        this.cdr.markForCheck();

        if (!this.lookupsLoaded) {
            try {
                await this.loadEditorLookups();
            } catch (err) {
                LogError(err);
                this.ErrorMessage = err instanceof Error ? err.message : 'Failed to load assignee options.';
            }
        }
        if (!this.SelectedTaskRoleID && this.TaskRoles.length > 0) {
            this.SelectedTaskRoleID = this.TaskRoles[0].ID;
        }
        this.cdr.markForCheck();
    }

    public CancelAddPicker(): void {
        this.Adding = false;
        this.SelectedAssigneeID = '';
        this.ErrorMessage = '';
        this.cdr.markForCheck();
    }

    public async ConfirmAddAssignee(): Promise<void> {
        if (!this.SelectedAssigneeID || this.Busy || !this.CanCreateAssignments) return;
        const provider = this.ProviderToUse;
        const targetEntityName = this.AddKind === 'role' ? ROLES_ENTITY : PEOPLE_ENTITY;
        const targetEntityID = provider?.EntityByName?.(targetEntityName)?.ID;
        if (!targetEntityID) {
            this.ErrorMessage = `Unable to resolve entity metadata for ${targetEntityName}.`;
            this.cdr.markForCheck();
            return;
        }

        const duplicate = this.Assignees.some(
            (a) =>
                UUIDsEqual(a.AssigneeEntityID, targetEntityID) &&
                UUIDsEqual(a.AssigneeRecordID, this.SelectedAssigneeID),
        );
        if (duplicate) {
            this.ErrorMessage = 'That assignee is already assigned to this task.';
            this.cdr.markForCheck();
            return;
        }

        this.Busy = true;
        this.ErrorMessage = '';
        this.cdr.markForCheck();
        try {
            if (this.Record?.IsSaved && this.Record.ID) {
                const assignment = await provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                    TASK_ASSIGNMENTS_ENTITY,
                );
                assignment.NewRecord();
                assignment.TaskID = this.Record.ID;
                assignment.AssigneeEntityID = targetEntityID;
                assignment.AssigneeRecordID = this.SelectedAssigneeID;
                assignment.RoleID = this.SelectedTaskRoleID || null;
                assignment.Status = 'Pending';

                const saved = await assignment.Save();
                if (!saved) {
                    this.ErrorMessage =
                        assignment.LatestResult?.CompleteMessage || 'Failed to add assignee.';
                    return;
                }
                this.Adding = false;
                this.SelectedAssigneeID = '';
                await this.ReloadAssignees();
                NotifyTaskAssignmentsChanged(this.Record.ID);
            } else if (this.Record?.Assignments) {
                const child = await this.Record.Assignments.Create();
                child.AssigneeEntityID = targetEntityID;
                child.AssigneeRecordID = this.SelectedAssigneeID;
                child.RoleID = this.SelectedTaskRoleID || null;
                child.Status = 'Pending';
                this.Adding = false;
                this.SelectedAssigneeID = '';
                this.Assignees = this.projectUnsavedAssignments();
            }
        } catch (err) {
            LogError(err);
            this.ErrorMessage = err instanceof Error ? err.message : 'Failed to add assignee.';
        } finally {
            this.Busy = false;
            this.cdr.markForCheck();
        }
    }

    public async RemoveAssignee(item: TaskFormAssigneeItem): Promise<void> {
        if (this.Busy || !this.CanDeleteAssignments) return;
        this.Busy = true;
        this.ErrorMessage = '';
        this.cdr.markForCheck();
        try {
            if (this.Record?.IsSaved && this.Record.ID) {
                const assignment = await this.ProviderToUse.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                    TASK_ASSIGNMENTS_ENTITY,
                );
                const loaded = await assignment.InnerLoad(CompositeKey.FromID(item.AssignmentID));
                if (!loaded) {
                    this.ErrorMessage = 'Could not load assignment to remove.';
                    return;
                }
                const deleted = await assignment.Delete();
                if (!deleted) {
                    this.ErrorMessage =
                        assignment.LatestResult?.CompleteMessage || 'Failed to remove assignee.';
                    return;
                }
                await this.ReloadAssignees();
                NotifyTaskAssignmentsChanged(this.Record.ID);
            } else if (this.Record?.Assignments) {
                const match = this.Record.Assignments.Items.find(
                    (row) =>
                        UUIDsEqual(row.AssigneeEntityID, item.AssigneeEntityID) &&
                        UUIDsEqual(row.AssigneeRecordID, item.AssigneeRecordID),
                );
                if (match) {
                    this.Record.Assignments.Remove(match);
                }
                this.Assignees = this.projectUnsavedAssignments();
            }
        } catch (err) {
            LogError(err);
            this.ErrorMessage = err instanceof Error ? err.message : 'Failed to remove assignee.';
        } finally {
            this.Busy = false;
            this.cdr.markForCheck();
        }
    }

    public FormatStatus(status: string | null | undefined): string {
        return FormatTaskStatusLabel(status);
    }

    public OnNavigate(event: FormNavigationEvent): void {
        this.FormComponent?.OnFormNavigate(event);
    }

    public PersonDisplayName(person: TasksDirectoryPerson): string {
        return person.FullName || `${person.FirstName ?? ''} ${person.LastName ?? ''}`.trim() || person.ID;
    }

    private bindRecordSaved(): void {
        this.recordSavedSub?.unsubscribe();
        this.recordSavedSub = null;
        const emitter = this.FormComponent?.RecordSaved;
        if (emitter && typeof emitter.subscribe === 'function') {
            this.recordSavedSub = emitter.subscribe(() => {
                void this.ReloadAssignees();
            });
        }
    }

    private syncAvailableRoles(): void {
        this.AvailableRoles = (this.ProviderToUse?.Roles ?? []).map((r) => ({ ID: r.ID, Name: r.Name }));
    }

    private hasEntityPermission(
        entityName: string,
        flag: 'CanRead' | 'CanCreate' | 'CanDelete',
    ): boolean {
        const provider = this.ProviderToUse;
        const user = provider?.CurrentUser;
        if (!user) return true;
        const entity = provider?.EntityByName?.(entityName);
        if (!entity) return false;
        return Boolean(entity.GetUserPermisions?.(user)?.[flag]);
    }

    private async loadEditorLookups(): Promise<void> {
        const provider = this.ProviderToUse;
        const [engine, people] = await Promise.all([
            EnsureTasksEngineLoaded(provider),
            this.CanReadPeople
                ? TasksEngineBase.Instance.GetOrLoadAllPeople(provider)
                : Promise.resolve([] as TasksDirectoryPerson[]),
        ]);
        this.AvailablePeople = [...people];
        this.TaskRoles = [...engine.TaskRoles];
        this.syncAvailableRoles();
        this.lookupsLoaded = true;
    }

    private projectUnsavedAssignments(): TaskFormAssigneeItem[] {
        const items = this.Record?.Assignments?.Items ?? [];
        if (items.length === 0) return [];
        const provider = this.ProviderToUse;
        const rolesEntityID = provider?.EntityByName?.(ROLES_ENTITY)?.ID ?? null;
        const peopleById = new Map<string, TasksDirectoryPerson>(
            this.AvailablePeople.map((p) => [NormalizeUUID(p.ID), p]),
        );
        const taskRolesById = new Map<string, string>(
            this.TaskRoles.map((r) => [NormalizeUUID(r.ID), r.Name]),
        );
        const mjRolesById = new Map<string, string>(
            this.AvailableRoles.map((r) => [NormalizeUUID(r.ID), r.Name]),
        );

        return items.map((row, index) => {
            const isRole = Boolean(rolesEntityID && UUIDsEqual(row.AssigneeEntityID, rolesEntityID));
            const normRec = NormalizeUUID(row.AssigneeRecordID ?? '');
            const person = peopleById.get(normRec);
            const displayName = isRole
                ? (mjRolesById.get(normRec) ?? row.AssigneeRecordID ?? '')
                : person
                  ? this.PersonDisplayName(person)
                  : (row.AssigneeRecordID ?? '');
            return {
                AssignmentID: row.ID || `staged-${index}`,
                AssigneeEntityID: row.AssigneeEntityID ?? '',
                AssigneeEntityName: isRole ? ROLES_ENTITY : PEOPLE_ENTITY,
                AssigneeRecordID: row.AssigneeRecordID ?? '',
                DisplayName: displayName,
                RoleID: row.RoleID ?? null,
                RoleName: row.RoleID ? (taskRolesById.get(NormalizeUUID(row.RoleID)) ?? '') : '',
                Status: row.Status ?? 'Pending',
                IsRole: isRole,
            };
        });
    }
}
