import { Component, Input, OnInit, OnChanges, OnDestroy, SimpleChanges, ChangeDetectorRef, inject } from '@angular/core';
import { Subscription } from 'rxjs';
import { CompositeKey, type IMetadataProvider } from '@memberjunction/core';
import { RegisterClassEx, UUIDsEqual } from '@memberjunction/global';
import { BaseFormPanel, type FormNavigationEvent } from '@memberjunction/ng-base-forms';
import { UserInfoEngine } from '@memberjunction/core-entities';
import {
    FormatTaskStatusLabel,
    LoadWorkspaceProjectsForTask,
    MJ_PROJECTS_ENTITY_NAME,
    TasksEngineBase,
    type WorkspaceProjectSummary,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import type { TaskStatusValue, TaskWidgetLinkedRecord, TaskWidgetTypeStatus } from '@mj-biz-apps/tasks-ng-widgets';
import { LoadTaskRecordLinks, type TaskRecordLink } from '../task-record-links';
import { EnsureTasksEngineLoaded, MapTaskTypeStatusesToWidget } from '../tasks-engine.helper';
import {
    LoadTaskAssigneesForForm,
    OnTaskAssignmentsChanged,
    ResolveTaskFormProvider,
    type TaskFormAssigneeItem,
} from './task-assignees.helper';
import {
    FormatTaskDate,
    TaskPriorityBadgeTone,
    TaskPriorityChipClass,
    TaskProgressLabel,
    TaskStatusBadgeTone,
    TaskStatusChipClass,
    type FormPanelBadgeTone,
} from './task-form.helpers';

/**
 * Context-Connected Living Task Header Panel (`slot: 'header'`).
 *
 * - Breadcrumb ancestry (`Parent` link via `mjRecordLink`)
 * - 1-click `<mjt-completion-ring>` to toggle Completed/Open directly from the form hero
 * - Clickable `<mjt-workflow-stepper>` for custom `TaskTypeStatus` stages
 * - Connected Business Records strip (`TaskLinks` resolved via `LoadTaskRecordLinks`)
 * - Strongly typed `Record.HoursEstimated` & `Record.HoursActual` (zero `.Get()`)
 * - Pure MJ semantic `--mj-*` tokens & `UserInfoEngine` collapse persistence
 */
@RegisterClassEx(BaseFormPanel, {
    key: 'form-panel:Tasks:header',
    metadata: {
        entity: 'MJ_BizApps_Tasks: Tasks',
        slot: 'header',
        sortKey: 100,
        contributionKey: 'header',
    },
})
@Component({
    standalone: false,
    selector: 'mjt-task-header-panel',
    templateUrl: './task-header.panel.html',
    styleUrls: ['./task-form.css'],
})
export class TaskHeaderPanel extends BaseFormPanel<mjBizAppsTasksTaskEntity> implements OnInit, OnChanges, OnDestroy {
    private cdr = inject(ChangeDetectorRef);

    /** Optional metadata/data provider override for multi-provider and impersonation hosts. */
    @Input() public Provider: IMetadataProvider | null = null;

    public IsCollapsed = false;
    public TypeStatuses: TaskWidgetTypeStatus[] = [];
    public LinkedRecords: TaskWidgetLinkedRecord[] = [];
    public WorkspaceProjects: WorkspaceProjectSummary[] = [];
    public Assignees: TaskFormAssigneeItem[] = [];
    public Busy = false;

    private initialized = false;
    private loadedTaskId: string | null = null;
    private loadSeq = 0;
    private unsubscribeAssignments: (() => void) | null = null;
    private recordSavedSub: Subscription | null = null;

    public get ProviderToUse(): IMetadataProvider {
        return ResolveTaskFormProvider(
            this.Provider,
            this.FormComponent?.ProviderToUse,
            this.Record?.ProviderToUse,
        );
    }

    private get StorageKey(): string {
        const id = this.Record?.ID ? String(this.Record.ID).toLowerCase() : 'new';
        return `mj.taskHero.collapsed.${id}`;
    }

    public ngOnInit(): void {
        this.initialized = true;
        const raw = UserInfoEngine.Instance.GetSetting(this.StorageKey);
        if (raw) {
            try {
                this.IsCollapsed = JSON.parse(raw) === true;
            } catch {
                this.IsCollapsed = false;
            }
        }
        this.unsubscribeAssignments = OnTaskAssignmentsChanged((changedTaskId) => {
            if (this.Record?.ID && UUIDsEqual(this.Record.ID, changedTaskId)) {
                void this.refreshAssignees();
            }
        });
        this.bindRecordSaved();
        void this.loadHeaderContext();
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) return;
        if (changes['FormComponent']) {
            this.bindRecordSaved();
        }
        if (
            (changes['Record'] && this.Record?.ID !== this.loadedTaskId) ||
            changes['Provider'] ||
            changes['FormComponent']
        ) {
            void this.loadHeaderContext();
        }
    }

    public override OnRecordRefreshed(_record: mjBizAppsTasksTaskEntity): void {
        void this.loadHeaderContext();
    }

    public ngOnDestroy(): void {
        this.unsubscribeAssignments?.();
        this.unsubscribeAssignments = null;
        this.recordSavedSub?.unsubscribe();
        this.recordSavedSub = null;
    }

    private bindRecordSaved(): void {
        this.recordSavedSub?.unsubscribe();
        this.recordSavedSub = null;
        const emitter = this.FormComponent?.RecordSaved;
        if (emitter && typeof emitter.subscribe === 'function') {
            this.recordSavedSub = emitter.subscribe(() => {
                void this.loadHeaderContext();
            });
        }
    }

    private async refreshAssignees(): Promise<void> {
        const seq = ++this.loadSeq;
        if (!this.Record?.IsSaved || !this.Record.ID) {
            this.Assignees = [];
            this.cdr.markForCheck();
            return;
        }
        try {
            const res = await LoadTaskAssigneesForForm(this.Record.ID, this.ProviderToUse);
            if (seq !== this.loadSeq) return;
            if (res.Success) {
                this.Assignees = res.Assignees;
            }
        } catch {
            // Keep existing assignees on transient refresh errors
        } finally {
            if (seq === this.loadSeq) {
                this.cdr.markForCheck();
            }
        }
    }

    private async loadHeaderContext(): Promise<void> {
        const seq = ++this.loadSeq;
        if (!this.Record?.IsSaved || !this.Record.ID) {
            this.loadedTaskId = null;
            this.TypeStatuses = [];
            this.LinkedRecords = [];
            this.WorkspaceProjects = [];
            this.Assignees = [];
            if (this.Record?.ProjectID) {
                const directProjects = await LoadWorkspaceProjectsForTask(this.Record, this.ProviderToUse).catch(() => []);
                if (seq === this.loadSeq) {
                    this.WorkspaceProjects = directProjects;
                }
            }
            if (seq === this.loadSeq) {
                this.cdr.markForCheck();
            }
            return;
        }
        const taskId = this.Record.ID;
        const provider = this.ProviderToUse;
        this.loadedTaskId = taskId;
        try {
            const [engine, linksMap, assigneesRes, workspaceProjects] = await Promise.all([
                this.Record.TypeID ? EnsureTasksEngineLoaded(provider) : Promise.resolve(TasksEngineBase.Instance),
                LoadTaskRecordLinks([taskId], provider).catch(() => new Map<string, TaskRecordLink[]>()),
                LoadTaskAssigneesForForm(taskId, provider),
                LoadWorkspaceProjectsForTask(this.Record, provider).catch(() => []),
            ]);
            if (seq !== this.loadSeq) return;

            this.Assignees = assigneesRes.Success ? assigneesRes.Assignees : [];
            this.WorkspaceProjects = workspaceProjects;
            this.TypeStatuses = this.Record.TypeID
                ? MapTaskTypeStatusesToWidget(engine.StatusesForType(this.Record.TypeID, true))
                : [];
            const links = linksMap.get(taskId.toLowerCase()) ?? [];
            this.LinkedRecords = links.map((l) => ({
                EntityName: l.EntityName,
                RecordID: l.RecordID,
                DisplayName: l.Name,
                IconClass: provider.EntityByName(l.EntityName)?.Icon || 'fa-solid fa-link',
            }));
        } finally {
            if (seq === this.loadSeq) {
                this.cdr.markForCheck();
            }
        }
    }

    public ToggleCollapse(): void {
        this.IsCollapsed = !this.IsCollapsed;
        UserInfoEngine.Instance.SetSettingDebounced(this.StorageKey, JSON.stringify(this.IsCollapsed));
        this.cdr.markForCheck();
    }

    public async OnCompletionToggled(nextStatus: TaskStatusValue): Promise<void> {
        if (!this.Record?.IsSaved || this.Busy) return;
        this.Busy = true;
        this.cdr.markForCheck();
        try {
            this.Record.Status = nextStatus;
            this.Record.PercentComplete = nextStatus === 'Completed' ? 100 : 0;
            await this.Record.Save();
        } finally {
            this.Busy = false;
            this.cdr.markForCheck();
        }
    }

    public async OnStageSelected(stage: TaskWidgetTypeStatus): Promise<void> {
        if (!this.Record?.IsSaved || this.Busy) return;
        this.Busy = true;
        this.cdr.markForCheck();
        try {
            this.Record.TaskTypeStatusID = stage.ID;
            this.Record.Status = stage.MacroStatus;
            if (stage.MacroStatus === 'Completed') {
                this.Record.PercentComplete = 100;
            }
            await this.Record.Save();
        } finally {
            this.Busy = false;
            this.cdr.markForCheck();
        }
    }

    public OpenLinkedRecord(rec: TaskWidgetLinkedRecord): void {
        this.FormComponent?.OnFormNavigate({
            Kind: 'record',
            EntityName: rec.EntityName,
            PrimaryKey: CompositeKey.FromID(rec.RecordID),
        });
    }

    public OpenWorkspaceProject(project: WorkspaceProjectSummary): void {
        this.FormComponent?.OnFormNavigate({
            Kind: 'record',
            EntityName: MJ_PROJECTS_ENTITY_NAME,
            PrimaryKey: CompositeKey.FromID(project.ProjectID),
        });
    }

    public OnNavigate(event: FormNavigationEvent): void {
        this.FormComponent?.OnFormNavigate(event);
    }

    public get Title(): string {
        return this.Record?.Name || 'New Task';
    }

    public get StatusLabel(): string {
        return FormatTaskStatusLabel(this.Record?.Status);
    }

    public get StatusClass(): string {
        return TaskStatusChipClass(this.Record?.Status);
    }

    public get StatusTone(): FormPanelBadgeTone {
        return TaskStatusBadgeTone(this.Record?.Status);
    }

    public get PriorityClass(): string {
        return TaskPriorityChipClass(this.Record?.Priority);
    }

    public get PriorityTone(): FormPanelBadgeTone {
        return TaskPriorityBadgeTone(this.Record?.Priority);
    }

    public get Progress(): string {
        return TaskProgressLabel(this.Record?.PercentComplete);
    }

    public get Schedule(): string {
        if (!this.Record?.StartedAt && !this.Record?.DueAt) return '—';
        return `${FormatTaskDate(this.Record?.StartedAt)} – ${FormatTaskDate(this.Record?.DueAt)}`;
    }

    public get DueLabel(): string {
        return FormatTaskDate(this.Record?.DueAt);
    }

    public get TypeName(): string {
        return this.Record?.Type || 'Task';
    }

    public get CategoryName(): string {
        return this.Record?.Category || 'General';
    }

    public get EstimatedHours(): number {
        return Number(this.Record?.HoursEstimated ?? 0);
    }

    public get ActualHours(): number {
        return Number(this.Record?.HoursActual ?? 0);
    }
}
