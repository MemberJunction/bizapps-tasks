import { ChangeDetectionStrategy, ChangeDetectorRef, Component, EventEmitter, Input, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import { IsValidUUID } from '@memberjunction/global';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { BizAppsTasksGetTaskAssigneesOperation, type TaskAssigneeView } from '@mj-biz-apps/tasks-entities';

/**
 * A task's assignees, privacy-safe: it reads them through `BizAppsTasks.GetTaskAssignees`, so an assignee whose
 * identity is hidden from the viewer shows only its label (`Reviewer 2`) and no person, and the viewer's own
 * assignment is marked. Never reads Task Assignments or People directly, so it works for a host whose users
 * hold only the Tasks Assignee / Tasks Organization roles. Pass the host's data provider in `Provider`.
 */
@Component({
    selector: 'bizapps-task-assignees',
    standalone: true,
    imports: [CommonModule, SharedGenericModule],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        @if (IsLoading) {
            <mj-loading text="Loading assignees..." size="small"></mj-loading>
        } @else if (ErrorMessage) {
            <span class="mjta-error">{{ ErrorMessage }}</span>
        } @else {
            <ul class="mjta-list">
                @for (a of Assignees; track a.AssignmentID) {
                    <li class="mjta-item" [class.is-hidden]="a.IsIdentityHidden" [class.is-caller]="a.IsCaller">
                        <i class="fa-solid" [class.fa-user-secret]="a.IsIdentityHidden" [class.fa-user]="!a.IsIdentityHidden"></i>
                        <span class="mjta-name">{{ a.DisplayName }}</span>
                        @if (a.IsCaller) { <span class="mjta-you">(you)</span> }
                        @if (a.RoleName && !a.IsIdentityHidden) { <span class="mjta-role">{{ a.RoleName }}</span> }
                        <span class="mjta-status">{{ a.Status }}</span>
                    </li>
                }
            </ul>
        }
    `,
    styles: [`
        .mjta-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 4px; }
        .mjta-item { display: flex; align-items: center; gap: 6px; color: var(--mj-text-primary); font-size: var(--mj-text-sm, 13px); }
        .mjta-item.is-hidden .mjta-name { color: var(--mj-text-secondary); font-style: italic; }
        .mjta-you, .mjta-role, .mjta-status { color: var(--mj-text-muted); font-size: var(--mj-text-xs, 12px); }
        .mjta-error { color: var(--mj-status-error-text); }
    `],
})
export class TaskAssigneesComponent {
    private cdr = inject(ChangeDetectorRef);
    private _taskID: string | null = null;
    private loadVersion = 0;

    /** The data provider to call the operation through; the default provider when null. */
    @Input() Provider: IMetadataProvider | null = null;

    /** The task whose assignees to show. */
    @Input()
    set TaskID(value: string | null) {
        const previous = this._taskID;
        this._taskID = value;
        if (value !== previous) void this.load();
    }
    get TaskID(): string | null { return this._taskID; }

    /** Emitted with the assignees once loaded. */
    @Output() Loaded = new EventEmitter<TaskAssigneeView[]>();

    Assignees: TaskAssigneeView[] = [];
    ErrorMessage = '';
    /** True while the operation runs. */
    IsLoading = false;

    /** Reloads the assignees (after the host changed them). */
    public async Refresh(): Promise<void> {
        await this.load();
    }

    private async load(): Promise<void> {
        const version = ++this.loadVersion;
        this.Assignees = [];
        this.ErrorMessage = '';
        if (!IsValidUUID(this._taskID)) {
            this.IsLoading = false;
            this.cdr.markForCheck();
            return;
        }
        this.IsLoading = true;
        this.cdr.markForCheck();
        const result = await new BizAppsTasksGetTaskAssigneesOperation().Execute(
            { TaskID: this._taskID! },
            { provider: this.Provider ?? Metadata.Provider },
        );
        if (version !== this.loadVersion) return;
        this.IsLoading = false;
        if (result.Success && result.Output) {
            this.Assignees = result.Output.Assignees;
            this.Loaded.emit(this.Assignees);
        } else {
            this.ErrorMessage = result.ErrorMessage ?? 'The assignees could not be loaded.';
        }
        this.cdr.markForCheck();
    }
}
