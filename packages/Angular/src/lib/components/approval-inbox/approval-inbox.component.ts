import { ChangeDetectionStrategy, ChangeDetectorRef, Component, EventEmitter, inject, Input, OnDestroy, OnInit, Output } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { CompositeKey, RunView, type IMetadataProvider } from '@memberjunction/core';
import { SharedService } from '@memberjunction/ng-shared';
import { FormatDurationClock, TaskOrchestrationService } from '@mj-biz-apps/tasks-core';
import { ApprovalDecisionPanelComponent, DecisionRecordedEvent } from '../approval-decision-panel/approval-decision-panel.component';
import { ApprovalTypePredicate } from './approval-type-predicate';
import {
    ComputeApprovalLatencyIndicator,
    DefaultApprovalInboxPreferences,
    GroupApprovalsByOrganization,
    MatchesApprovalSearchQuery,
    SortApprovalItems,
    StripRawMarkdownForExcerpt,
    type ApprovalInboxPreferences,
    type ApprovalInboxSortMode,
    type ApprovalLatencyIndicator,
    type OrganizationApprovalGroup,
} from './approval-inbox-grouping';
import { BuildTaskIDsInFilter, CurrentUserRoleIDs, LoadAssignedTaskIDs } from '../../role-assignees';
import { LoadTaskRecordLinks, type TaskRecordLink } from '../../task-record-links';
import { TasksUserPreferencesService } from '../../preferences/tasks-user-preferences.service';

/** A pending approval-request task shown in the inbox. */
export interface ApprovalRow {
    ID: string;
    Name: string;
    Description: string | null;
    Priority: string;
    DueAt: Date | null;
    Status: string;
    OrganizationID?: string | null;
    Organization?: string | null;
    __mj_CreatedAt?: Date | string | null;
}

/**
 * Group of pending timesheet part approval tasks sharing the same project/scope label (§8.5).
 */
export interface ApprovalProjectGroup {
    ScopeLabel: string;
    Approvals: ApprovalRow[];
    TotalMinutes: number;
    TotalFormatted: string;
}

/**
 * Approval inbox — lists the approval-request tasks awaiting a decision from a
 * given approver, groups items by `Task.OrganizationID` with persisted collapse/sort
 * preferences in `UserInfoEngine`, surfaces approval wait-latency indicators, and
 * embeds {@link ApprovalDecisionPanelComponent} for recording the outcome.
 *
 * Standalone and Router-free so any Explorer or app can embed it.
 */
@Component({
    selector: 'bizapps-approval-inbox',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [CommonModule, FormsModule, ApprovalDecisionPanelComponent],
    template: `
        <div class="approval-inbox">
            <div class="inbox-card">
                <div class="inbox-card-header">
                    <h3 class="inbox-title"><i class="fa-solid fa-stamp" aria-hidden="true"></i> {{ Title }}</h3>
                    <div class="inbox-header-actions">
                        @if (!Loading && !LoadError && (Approvals.length > 0 || SearchText.trim().length > 0)) {
                            <span class="inbox-count">{{ FilteredApprovals.length }} pending</span>
                        }
                        <button
                            type="button"
                            class="inbox-toggle-btn"
                            [class.is-active]="GroupByOrganization"
                            [attr.aria-pressed]="GroupByOrganization"
                            (click)="ToggleGroupByOrganization()">
                            <i class="fa-solid fa-building" aria-hidden="true"></i>
                            Group by Org
                        </button>
                    </div>
                </div>

                @if (!Loading && !LoadError && (Approvals.length > 0 || SearchText.trim().length > 0)) {
                    <div class="inbox-toolbar">
                        <input
                            type="search"
                            class="inbox-search"
                            placeholder="Filter approvals by title, notes, or organization…"
                            aria-label="Filter approvals"
                            [ngModel]="SearchText"
                            (ngModelChange)="OnSearchChange($event)" />
                        <select
                            class="inbox-sort"
                            aria-label="Sort approvals"
                            [ngModel]="SortBy"
                            (ngModelChange)="OnSortChange($event)">
                            <option value="due">Sort: Due Date</option>
                            <option value="latency">Sort: Wait Latency</option>
                            <option value="priority">Sort: Priority</option>
                        </select>
                    </div>
                }

                @if (Loading) {
                    <div class="inbox-empty">Loading…</div>
                } @else if (LoadError) {
                    <div class="inbox-error">{{ LoadError }}</div>
                } @else if (FilteredApprovals.length === 0) {
                    <div class="inbox-empty"><i class="fa-regular fa-circle-check" aria-hidden="true"></i> {{ EmptyText }}</div>
                } @else {
                    @if (ProjectGroups.length > 0) {
                        @for (group of ProjectGroups; track group.ScopeLabel) {
                            <div class="inbox-group">
                                <div class="inbox-group-header">
                                    <div class="group-meta">
                                        <span class="group-label">
                                            <i class="fa-solid fa-folder-tree" aria-hidden="true"></i> {{ group.ScopeLabel }}
                                        </span>
                                        <span class="group-sub">
                                            {{ group.Approvals.length }} {{ group.Approvals.length === 1 ? 'part' : 'parts' }}
                                            · {{ group.TotalFormatted }}
                                        </span>
                                    </div>
                                    <button
                                        type="button"
                                        class="btn-approve-all"
                                        [disabled]="BatchApprovingLabel === group.ScopeLabel"
                                        (click)="ApproveAllInGroup(group); $event.stopPropagation()">
                                        <i class="fa-solid fa-check-double" aria-hidden="true"></i>
                                        {{ BatchApprovingLabel === group.ScopeLabel ? 'Approving…' : 'Approve all' }}
                                    </button>
                                </div>
                                <ul class="inbox-list">
                                    @for (a of group.Approvals; track a.ID) {
                                        <li class="inbox-row"
                                            [class.selected]="a.ID === SelectedApprovalID"
                                            (click)="Select(a.ID)" (keydown.enter)="Select(a.ID)" tabindex="0">
                                            <div class="row-main">
                                                <span class="row-name">{{ a.Name }}</span>
                                                @if (ExcerptFor(a.Description)) { <span class="row-desc">{{ ExcerptFor(a.Description) }}</span> }
                                                @if (ShowLinkedRecords) {
                                                    @for (link of LinksFor(a.ID); track link.EntityName + link.RecordID) {
                                                        <a href="#" class="row-link" (click)="OpenLinkedRecord($event, link)">
                                                            <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i> {{ link.Name }}
                                                        </a>
                                                    }
                                                }
                                            </div>
                                            <div class="row-badges">
                                                <span class="latency-pill" [class]="'latency-pill--' + LatencyFor(a).Tier">
                                                    <i class="fa-regular fa-clock" aria-hidden="true"></i> {{ LatencyFor(a).Label }}
                                                </span>
                                                <span class="badge" [class]="priorityBadgeClass(a.Priority)">{{ a.Priority }}</span>
                                            </div>
                                        </li>
                                    }
                                </ul>
                            </div>
                        }
                    }

                    @if (GroupByOrganization && OrganizationGroups.length > 0) {
                        @for (orgGroup of OrganizationGroups; track orgGroup.OrganizationKey) {
                            <div class="inbox-group" [attr.data-org-key]="orgGroup.OrganizationKey">
                                <button
                                    type="button"
                                    class="inbox-org-header"
                                    [attr.aria-expanded]="!IsOrganizationCollapsed(orgGroup.OrganizationKey)"
                                    (click)="ToggleOrganizationGroup(orgGroup.OrganizationKey)">
                                    <div class="group-meta">
                                        <i
                                            class="fa-solid"
                                            [class.fa-chevron-right]="IsOrganizationCollapsed(orgGroup.OrganizationKey)"
                                            [class.fa-chevron-down]="!IsOrganizationCollapsed(orgGroup.OrganizationKey)"
                                            aria-hidden="true"></i>
                                        <span class="group-label">
                                            <i class="fa-solid fa-building" aria-hidden="true"></i> {{ orgGroup.OrganizationName }}
                                        </span>
                                        <span class="group-count-pill">{{ orgGroup.Count }}</span>
                                    </div>
                                    <div class="group-latency" [class]="'group-latency--' + orgGroup.HighestTier">
                                        <i class="fa-solid fa-gauge-high" aria-hidden="true"></i>
                                        <span>Avg {{ orgGroup.AvgWaitFormatted }} · Max {{ orgGroup.MaxWaitFormatted }}</span>
                                    </div>
                                </button>
                                @if (!IsOrganizationCollapsed(orgGroup.OrganizationKey)) {
                                    <ul class="inbox-list">
                                        @for (a of orgGroup.Items; track a.ID) {
                                            <li class="inbox-row"
                                                [class.selected]="a.ID === SelectedApprovalID"
                                                (click)="Select(a.ID)" (keydown.enter)="Select(a.ID)" tabindex="0">
                                                <div class="row-main">
                                                    <span class="row-name">{{ a.Name }}</span>
                                                    @if (ExcerptFor(a.Description)) { <span class="row-desc">{{ ExcerptFor(a.Description) }}</span> }
                                                    @if (ShowLinkedRecords) {
                                                        @for (link of LinksFor(a.ID); track link.EntityName + link.RecordID) {
                                                            <a href="#" class="row-link" (click)="OpenLinkedRecord($event, link)">
                                                                <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i> {{ link.Name }}
                                                            </a>
                                                        }
                                                    }
                                                </div>
                                                <div class="row-badges">
                                                    <span class="latency-pill" [class]="'latency-pill--' + LatencyFor(a).Tier">
                                                        <i class="fa-regular fa-clock" aria-hidden="true"></i> {{ LatencyFor(a).Label }}
                                                    </span>
                                                    <span class="badge" [class]="priorityBadgeClass(a.Priority)">{{ a.Priority }}</span>
                                                </div>
                                            </li>
                                        }
                                    </ul>
                                }
                            </div>
                        }
                    } @else if (FlatUngroupedApprovals.length > 0) {
                        <ul class="inbox-list">
                            @for (a of FlatUngroupedApprovals; track a.ID) {
                                <li class="inbox-row"
                                    [class.selected]="a.ID === SelectedApprovalID"
                                    (click)="Select(a.ID)" (keydown.enter)="Select(a.ID)" tabindex="0">
                                    <div class="row-main">
                                        <span class="row-name">{{ a.Name }}</span>
                                        @if (ExcerptFor(a.Description)) { <span class="row-desc">{{ ExcerptFor(a.Description) }}</span> }
                                        @if (ShowLinkedRecords) {
                                            @for (link of LinksFor(a.ID); track link.EntityName + link.RecordID) {
                                                <a href="#" class="row-link" (click)="OpenLinkedRecord($event, link)">
                                                    <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i> {{ link.Name }}
                                                </a>
                                            }
                                        }
                                    </div>
                                    <div class="row-badges">
                                        <span class="latency-pill" [class]="'latency-pill--' + LatencyFor(a).Tier">
                                            <i class="fa-regular fa-clock" aria-hidden="true"></i> {{ LatencyFor(a).Label }}
                                        </span>
                                        <span class="badge" [class]="priorityBadgeClass(a.Priority)">{{ a.Priority }}</span>
                                    </div>
                                </li>
                            }
                        </ul>
                    }
                }
            </div>

            @if (SelectedApprovalID) {
                <bizapps-approval-decision-panel
                    [TaskID]="SelectedApprovalID"
                    [DecidedByPersonID]="ApproverPersonID"
                    (DecisionRecorded)="onDecisionRecorded($event)"
                    (TaskClosed)="onTaskClosed()"
                    (Cancelled)="SelectedApprovalID = null; cdr.markForCheck()">
                </bizapps-approval-decision-panel>
            }
        </div>
    `,
    styles: [`
        :host { display: block; }
        .approval-inbox { display: flex; flex-direction: column; gap: var(--mj-space-4, 16px); }

        .inbox-card {
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-lg, 12px);
            box-shadow: var(--mj-shadow-sm);
            overflow: hidden;
            min-width: 0;
        }
        .inbox-card-header {
            display: flex; align-items: center; justify-content: space-between; gap: var(--mj-space-2, 8px); flex-wrap: wrap;
            padding: var(--mj-space-3, 12px) var(--mj-space-4, 16px);
            border-bottom: 1px solid var(--mj-border-subtle);
        }
        .inbox-header-actions { display: inline-flex; align-items: center; gap: var(--mj-space-2, 8px); }
        .inbox-title {
            margin: 0; font-size: var(--mj-text-base, 1rem); font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-primary); display: flex; align-items: center; gap: var(--mj-space-2, 8px);
        }
        .inbox-title i { color: var(--mj-brand-primary); }
        .inbox-count { font-size: var(--mj-text-sm, 0.875rem); color: var(--mj-text-muted); }
        .inbox-toggle-btn {
            display: inline-flex; align-items: center; gap: 5px;
            padding: 4px 10px; border-radius: var(--mj-radius-sm, 4px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary);
            font-family: inherit; font-size: var(--mj-text-xs, 0.75rem); font-weight: var(--mj-font-semibold, 600);
            cursor: pointer;
        }
        .inbox-toggle-btn.is-active {
            border-color: var(--mj-brand-primary);
            color: var(--mj-brand-primary);
            background: color-mix(in srgb, var(--mj-brand-primary) 10%, var(--mj-bg-surface));
        }
        .inbox-toolbar {
            display: flex; align-items: center; gap: var(--mj-space-2, 8px); flex-wrap: wrap;
            padding: var(--mj-space-2, 8px) var(--mj-space-4, 16px);
            background: var(--mj-bg-surface-sunken);
            border-bottom: 1px solid var(--mj-border-subtle);
        }
        .inbox-search {
            flex: 1 1 220px; min-width: 0; padding: 6px 10px;
            border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-sm, 4px);
            background: var(--mj-bg-surface); color: var(--mj-text-primary);
            font-family: inherit; font-size: var(--mj-text-sm, 0.875rem);
        }
        .inbox-sort {
            padding: 6px 10px; border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-sm, 4px);
            background: var(--mj-bg-surface); color: var(--mj-text-primary);
            font-family: inherit; font-size: var(--mj-text-xs, 0.75rem);
        }

        .inbox-empty {
            color: var(--mj-text-muted); padding: var(--mj-space-5, 20px) var(--mj-space-4, 16px);
            font-size: var(--mj-text-sm, 0.875rem); display: flex; align-items: center; gap: var(--mj-space-2, 8px);
        }
        .inbox-error {
            color: var(--mj-status-error-text); background: var(--mj-status-error-bg);
            border-top: 1px solid var(--mj-status-error-border);
            padding: var(--mj-space-3, 12px) var(--mj-space-4, 16px); font-size: var(--mj-text-sm, 0.875rem);
        }

        .inbox-list { list-style: none; margin: 0; padding: 0; }
        .inbox-row {
            display: flex; align-items: center; justify-content: space-between; gap: var(--mj-space-3, 12px);
            padding: var(--mj-space-3, 12px) var(--mj-space-4, 16px);
            border-bottom: 1px solid var(--mj-border-subtle); cursor: pointer;
            transition: background 150ms ease; border-left: 3px solid transparent;
        }
        .inbox-row:last-child { border-bottom: none; }
        .inbox-row:hover { background: var(--mj-bg-surface-hover); }
        .inbox-row.selected {
            background: color-mix(in srgb, var(--mj-brand-primary) 8%, var(--mj-bg-surface));
            border-left-color: var(--mj-brand-primary);
        }
        .row-main { display: flex; flex-direction: column; gap: 2px; min-width: 0; flex: 1; }
        .row-name { color: var(--mj-text-primary); font-weight: var(--mj-font-medium, 500); }
        .row-link {
            color: var(--mj-text-link); font-size: var(--mj-text-sm, 0.875rem); text-decoration: none;
            display: inline-flex; align-items: center; gap: var(--mj-space-1, 4px); width: fit-content;
        }
        .row-link:hover { text-decoration: underline; }
        .row-link i { font-size: var(--mj-text-xs, 0.75rem); }
        .row-desc {
            color: var(--mj-text-muted); font-size: var(--mj-text-sm, 0.875rem);
            overflow: hidden; text-overflow: ellipsis; white-space: nowrap;
        }
        .row-badges { display: inline-flex; align-items: center; gap: var(--mj-space-2, 8px); flex-shrink: 0; }
        .latency-pill {
            display: inline-flex; align-items: center; gap: 4px;
            padding: 2px 8px; border-radius: var(--mj-radius-full, 9999px);
            font-size: var(--mj-text-xs, 0.75rem); font-weight: var(--mj-font-medium, 500);
            background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary);
            border: 1px solid var(--mj-border-default);
        }
        .latency-pill--elevated { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }
        .latency-pill--overdue { background: var(--mj-status-error-bg); color: var(--mj-status-error-text); }

        /* ── priority badge (token pill) ── */
        .badge {
            flex-shrink: 0; display: inline-block; padding: 3px 10px; border-radius: var(--mj-radius-full, 9999px);
            font-size: var(--mj-text-xs, 0.75rem); font-weight: var(--mj-font-bold, 700);
            text-transform: uppercase; letter-spacing: 0.04em; line-height: 1.4;
            color: var(--mj-text-primary); background: var(--mj-bg-surface-sunken);
        }
        .badge--critical { color: var(--mj-status-error-text); background: var(--mj-status-error-bg); }
        .badge--high { color: var(--mj-status-warning-text); background: var(--mj-status-warning-bg); }
        .badge--medium { color: var(--mj-status-info-text); background: var(--mj-status-info-bg); }
        .badge--low { color: var(--mj-text-secondary); background: var(--mj-bg-surface-sunken); }

        .inbox-group { border-bottom: 1px solid var(--mj-border-default); }
        .inbox-group:last-child { border-bottom: none; }
        .inbox-group-header {
            display: flex; align-items: center; justify-content: space-between; gap: 12px;
            padding: 8px 16px;
            background: var(--mj-bg-surface-sunken);
            border-bottom: 1px solid var(--mj-border-subtle);
        }
        .inbox-org-header {
            width: 100%; display: flex; align-items: center; justify-content: space-between; gap: 12px;
            padding: 9px 16px; border: none; border-bottom: 1px solid var(--mj-border-subtle);
            background: var(--mj-bg-surface-sunken); color: var(--mj-text-primary);
            font-family: inherit; text-align: left; cursor: pointer;
        }
        .inbox-org-header:hover { background: var(--mj-bg-surface-hover); }
        .group-meta { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
        .group-label {
            font-size: var(--mj-text-xs, 0.75rem); font-weight: var(--mj-font-bold, 700);
            color: var(--mj-text-primary); display: inline-flex; align-items: center; gap: 6px;
        }
        .group-count-pill {
            display: inline-flex; align-items: center; justify-content: center;
            min-width: 20px; padding: 1px 7px; border-radius: var(--mj-radius-full, 9999px);
            font-size: var(--mj-text-xs, 0.75rem); font-weight: var(--mj-font-semibold, 600);
            background: color-mix(in srgb, var(--mj-brand-primary) 14%, var(--mj-bg-surface));
            color: var(--mj-brand-primary);
        }
        .group-latency {
            display: inline-flex; align-items: center; gap: 5px;
            font-size: var(--mj-text-xs, 0.75rem); color: var(--mj-text-muted);
        }
        .group-latency--elevated { color: var(--mj-status-warning-text); }
        .group-latency--overdue { color: var(--mj-status-error-text); }
        .group-sub { font-size: var(--mj-text-xs, 0.75rem); color: var(--mj-text-muted); }
        .btn-approve-all {
            display: inline-flex; align-items: center; gap: 6px;
            padding: 4px 10px; border-radius: var(--mj-radius-sm, 4px);
            background: var(--mj-brand-primary); color: var(--mj-text-inverse);
            border: 1px solid var(--mj-brand-primary);
            font-size: var(--mj-text-xs, 0.75rem); font-weight: var(--mj-font-semibold, 600);
            font-family: inherit; cursor: pointer;
            white-space: nowrap; flex-shrink: 0;
        }
        .btn-approve-all:disabled { opacity: 0.5; cursor: not-allowed; }
        @media (max-width: 640px) {
            .inbox-card-header { padding: var(--mj-space-3, 12px); }
            .inbox-toolbar { padding: var(--mj-space-2, 8px) var(--mj-space-3, 12px); }
            .inbox-sort { width: 100%; }
            .inbox-group-header,
            .inbox-org-header { flex-wrap: wrap; gap: 8px; padding: 10px 12px; }
            .inbox-row { flex-direction: column; align-items: flex-start; gap: 8px; padding: 12px; }
            .row-main { width: 100%; }
            .row-badges { flex-wrap: wrap; }
        }
    `]
})
export class ApprovalInboxComponent implements OnInit, OnDestroy {
    @Input() Provider: IMetadataProvider | null = null;
    public cdr = inject(ChangeDetectorRef);
    private orchestration = new TaskOrchestrationService();
    private prefsLoaded = false;
    private userInteractedWithPrefs = false;
    private destroyed = false;

    // ── Inputs ──────────────────────────────────────────────

    /** Controlled queue for dashboard hosts that handle record navigation and decisions. */
    @Input()
    public set Queue(rows: ApprovalRow[]) {
        this.Approvals = rows;
        this.UngroupedApprovals = rows;
        this.rebuildGroups();
    }
    public get Queue(): ApprovalRow[] { return this.Approvals; }
    @Output() public TaskRequested = new EventEmitter<string>();

    /** The approver's Person ID. Required — scopes the inbox to that person. */
    @Input()
    set ApproverPersonID(value: string) {
        const changed = value !== this._approverPersonID;
        this._approverPersonID = value;
        if (changed && value) {
            void this.Refresh();
        }
    }
    get ApproverPersonID(): string {
        return this._approverPersonID;
    }
    private _approverPersonID = '';

    /**
     * Name of a single TaskType to list. When null (the default), every task type flagged
     * `IsApproval` is listed, so an app's own approval type appears without configuring the inbox.
     */
    @Input() ApprovalTypeName: string | null = null;

    /**
     * MJ role IDs whose assignments count as the approver's (bc-aidp-next-golive#442). When null (the
     * default), the signed-in user's roles are used; pass `[]` to list only the approver's own assignments.
     */
    @Input() ApproverRoleIDs: string[] | null = null;

    /** The card heading. */
    @Input() Title = 'Approvals';

    /** Shown when nothing is waiting. */
    @Input() EmptyText = 'No approvals waiting on you.';

    /** Whether each row names, and links to, the records its task is linked to. */
    @Input() ShowLinkedRecords = true;

    // ── Outputs ─────────────────────────────────────────────

    /** Re-emitted from the embedded decision panel after a decision is recorded. */
    @Output() DecisionRecorded = new EventEmitter<DecisionRecordedEvent>();

    // ── State ───────────────────────────────────────────────

    public Loading = false;
    public LoadError: string | null = null;
    public Approvals: ApprovalRow[] = [];
    public FilteredApprovals: ApprovalRow[] = [];
    public ProjectGroups: ApprovalProjectGroup[] = [];
    public UngroupedApprovals: ApprovalRow[] = [];
    public FlatUngroupedApprovals: ApprovalRow[] = [];
    public OrganizationGroups: OrganizationApprovalGroup<ApprovalRow>[] = [];
    public SelectedApprovalID: string | null = null;
    public BatchApprovingLabel: string | null = null;
    public GroupByOrganization = true;
    public SortBy: ApprovalInboxSortMode = 'due';
    public SearchText = '';
    public CollapsedOrgKeys = new Set<string>();
    /** Linked records per task, keyed by lower-cased task ID. */
    public Links = new Map<string, TaskRecordLink[]>();

    ngOnInit(): void {
        this.ensurePrefsLoaded();
        if (this.Approvals.length) this.rebuildGroups();
        if (!this.userPrefs.IsLoaded(this.Provider)) {
            void this.userPrefs.EnsureReady(this.Provider).then((ready) => {
                if (!ready || this.destroyed || this.userInteractedWithPrefs) return;
                this.prefsLoaded = false;
                this.ensurePrefsLoaded();
                this.rebuildGroups();
                this.cdr.markForCheck();
            });
        }
        if (this._approverPersonID) {
            void this.Refresh();
        }
    }

    // ── Public API ──────────────────────────────────────────

    /** Reloads the pending approvals from the server. */
    async Refresh(): Promise<void> {
        this.ensurePrefsLoaded();
        if (!this._approverPersonID) {
            this.Approvals = [];
            this.FilteredApprovals = [];
            this.ProjectGroups = [];
            this.UngroupedApprovals = [];
            this.FlatUngroupedApprovals = [];
            this.OrganizationGroups = [];
            return;
        }
        this.Loading = true;
        this.LoadError = null;
        this.cdr.markForCheck();
        try {
            const roleIDs = this.ApproverRoleIDs ?? CurrentUserRoleIDs();
            const assignedRes = await LoadAssignedTaskIDs(this._approverPersonID, roleIDs);
            if (!assignedRes.Success) {
                throw new Error(assignedRes.ErrorMessage || 'Failed to load task assignments');
            }
            if (assignedRes.TaskIDs.length === 0) {
                this.Approvals = [];
                this.ProjectGroups = [];
                this.UngroupedApprovals = [];
                this.Links = new Map();
                this.rebuildGroups();
                return;
            }
            const filter = this.buildPendingFilter(assignedRes.TaskIDs);
            const result = await new RunView().RunView<ApprovalRow>({
                EntityName: 'MJ_BizApps_Tasks: Tasks',
                ExtraFilter: filter,
                OrderBy: 'DueAt ASC',
                Fields: ['ID', 'Name', 'Description', 'Priority', 'DueAt', 'Status', 'OrganizationID', 'Organization', '__mj_CreatedAt'],
                ResultType: 'simple',
            });
            if (!result?.Success) {
                throw new Error(result?.ErrorMessage || 'Failed to load approvals');
            }
            this.Approvals = result.Results ?? [];
            await this.partitionTimesheetGroups();
            this.Links = this.ShowLinkedRecords ? await this.loadLinks(this.Approvals) : new Map();
            this.rebuildGroups();
        } catch (err) {
            this.LoadError = err instanceof Error ? err.message : String(err);
        } finally {
            this.Loading = false;
            this.cdr.markForCheck();
        }
    }

    public ToggleGroupByOrganization(): void {
        this.userInteractedWithPrefs = true;
        this.GroupByOrganization = !this.GroupByOrganization;
        this.persistPreferences();
        this.rebuildGroups();
        this.cdr.markForCheck();
    }

    public ToggleOrganizationGroup(orgKey: string): void {
        this.userInteractedWithPrefs = true;
        const normalized = orgKey.trim().toLowerCase();
        if (this.CollapsedOrgKeys.has(normalized)) {
            this.CollapsedOrgKeys.delete(normalized);
        } else {
            this.CollapsedOrgKeys.add(normalized);
        }
        this.persistPreferences();
        this.cdr.markForCheck();
    }

    public IsOrganizationCollapsed(orgKey: string): boolean {
        return this.CollapsedOrgKeys.has(orgKey.trim().toLowerCase());
    }

    private readonly userPrefs = inject(TasksUserPreferencesService, { optional: true }) ?? new TasksUserPreferencesService();

    public ngOnDestroy(): void {
        this.destroyed = true;
        this.userPrefs.FlushPending(this.Provider);
    }

    public OnSearchChange(value: string): void {
        this.SearchText = value ?? '';
        this.rebuildGroups();
        this.cdr.markForCheck();
    }

    public OnSortChange(mode: ApprovalInboxSortMode): void {
        this.userInteractedWithPrefs = true;
        this.SortBy = mode;
        this.persistPreferences();
        this.rebuildGroups();
        this.cdr.markForCheck();
    }

    public LatencyFor(row: ApprovalRow): ApprovalLatencyIndicator {
        return ComputeApprovalLatencyIndicator(row.__mj_CreatedAt, row.DueAt);
    }

    public ExcerptFor(raw: string | null | undefined): string {
        return StripRawMarkdownForExcerpt(raw);
    }

    /**
     * Records an `Approved` decision for every approval task in the given project group (§8.5).
     */
    public async ApproveAllInGroup(group: ApprovalProjectGroup): Promise<void> {
        if (!this._approverPersonID || this.BatchApprovingLabel) {
            return;
        }
        this.BatchApprovingLabel = group.ScopeLabel;
        this.LoadError = null;
        this.cdr.markForCheck();
        try {
            for (const row of group.Approvals) {
                const res = await this.orchestration.RecordDecision({
                    TaskID: row.ID,
                    OutcomeCode: 'Approved',
                    DecidedByPersonID: this._approverPersonID,
                });
                this.DecisionRecorded.emit({
                    TaskID: row.ID,
                    OutcomeCode: 'Approved',
                    OutcomeName: 'Approved',
                    Notes: null,
                    NewStatus: res.NewStatus as 'Completed' | 'Cancelled' | null,
                });
            }
            await this.Refresh();
        } catch (err) {
            this.LoadError = err instanceof Error ? err.message : String(err);
        } finally {
            this.BatchApprovingLabel = null;
            this.cdr.markForCheck();
        }
    }

    // ── Internal ────────────────────────────────────────────

    private ensurePrefsLoaded(): void {
        if (this.prefsLoaded) return;
        this.prefsLoaded = true;
        const parsed = this.userPrefs.LoadApprovalInbox(this.Provider);
        this.GroupByOrganization = parsed.groupByOrganization;
        this.SortBy = parsed.sortBy;
        this.CollapsedOrgKeys = new Set(parsed.collapsedOrgKeys);
    }

    private persistPreferences(): void {
        const prefs: ApprovalInboxPreferences = {
            groupByOrganization: this.GroupByOrganization,
            collapsedOrgKeys: [...this.CollapsedOrgKeys],
            sortBy: this.SortBy,
        };
        this.userPrefs.SaveApprovalInbox(prefs, this.Provider);
    }

    /** The records a listed task is linked to. */
    LinksFor(taskID: string): TaskRecordLink[] {
        return this.Links.get(taskID.toLowerCase()) ?? [];
    }

    /** Opens a linked record without selecting the row it sits in. */
    OpenLinkedRecord(event: Event, link: TaskRecordLink): void {
        event.preventDefault();
        event.stopPropagation();
        SharedService.Instance.OpenEntityRecord(link.EntityName, CompositeKey.FromID(link.RecordID));
    }

    /** Linked records for the listed tasks; a failure leaves the rows without links rather than failing the inbox. */
    private async loadLinks(approvals: ApprovalRow[]): Promise<Map<string, TaskRecordLink[]>> {
        try {
            return await LoadTaskRecordLinks(approvals.map(a => a.ID));
        } catch {
            return new Map();
        }
    }

    Select(approvalID: string): void {
        if (this.TaskRequested.observed) {
            this.TaskRequested.emit(approvalID);
            return;
        }
        this.SelectedApprovalID = approvalID;
        this.cdr.markForCheck();
    }

    /** Maps a task priority to its badge modifier class (token-driven status colors). */
    priorityBadgeClass(priority: string): string {
        switch ((priority || '').toLowerCase()) {
            case 'critical': return 'badge--critical';
            case 'high': return 'badge--high';
            case 'medium': return 'badge--medium';
            default: return 'badge--low';
        }
    }

    onDecisionRecorded(event: DecisionRecordedEvent): void {
        // Clear the decided row from the inbox and re-emit for consumers.
        this.Approvals = this.Approvals.filter(a => a.ID !== event.TaskID);
        this.UngroupedApprovals = this.UngroupedApprovals.filter(a => a.ID !== event.TaskID);
        this.ProjectGroups = this.ProjectGroups
            .map((g) => ({
                ...g,
                Approvals: g.Approvals.filter((a) => a.ID !== event.TaskID),
            }))
            .filter((g) => g.Approvals.length > 0);
        this.SelectedApprovalID = null;
        this.rebuildGroups();
        this.DecisionRecorded.emit(event);
        this.cdr.markForCheck();
    }

    private rebuildGroups(): void {
        const query = this.SearchText.trim();
        this.FilteredApprovals = this.Approvals.filter((row) => MatchesApprovalSearchQuery(row, query));
        const filteredUngrouped = this.UngroupedApprovals.filter((row) => MatchesApprovalSearchQuery(row, query));
        this.FlatUngroupedApprovals = SortApprovalItems(filteredUngrouped, this.SortBy);
        this.OrganizationGroups = this.GroupByOrganization
            ? GroupApprovalsByOrganization(filteredUngrouped, { sortBy: this.SortBy })
            : [];
    }

    private async partitionTimesheetGroups(): Promise<void> {
        if (this.Approvals.length === 0) {
            this.ProjectGroups = [];
            this.UngroupedApprovals = [];
            return;
        }
        const taskIDs = this.Approvals.map((a) => `'${a.ID}'`).join(',');
        const partRes = await new RunView().RunView<{
            ApprovalTaskID: string | null;
            ScopeLabel: string | null;
            Minutes: number;
        }>({
            EntityName: 'MJ_BizApps_Tasks: Timesheet Approvals',
            ExtraFilter: `ApprovalTaskID IN (${taskIDs})`,
            Fields: ['ApprovalTaskID', 'ScopeLabel', 'Minutes'],
            ResultType: 'simple',
        });

        const partByTaskID = new Map<string, { ScopeLabel: string; TotalMinutes: number }>();
        for (const p of partRes?.Results ?? []) {
            if (p.ApprovalTaskID) {
                partByTaskID.set(p.ApprovalTaskID.toLowerCase(), {
                    ScopeLabel: p.ScopeLabel || 'Timesheet',
                    TotalMinutes: Number(p.Minutes ?? 0),
                });
            }
        }

        const groupsMap = new Map<string, { Approvals: ApprovalRow[]; TotalMinutes: number }>();
        const ungrouped: ApprovalRow[] = [];

        for (const row of this.Approvals) {
            const part = partByTaskID.get(row.ID.toLowerCase());
            if (part) {
                const existing = groupsMap.get(part.ScopeLabel) ?? { Approvals: [], TotalMinutes: 0 };
                existing.Approvals.push(row);
                existing.TotalMinutes += part.TotalMinutes;
                groupsMap.set(part.ScopeLabel, existing);
            } else {
                ungrouped.push(row);
            }
        }

        this.ProjectGroups = Array.from(groupsMap.entries()).map(([label, data]) => ({
            ScopeLabel: label,
            Approvals: data.Approvals,
            TotalMinutes: data.TotalMinutes,
            TotalFormatted: FormatDurationClock(data.TotalMinutes),
        }));
        this.UngroupedApprovals = ungrouped;
    }

    /**
     * The selected task was closed elsewhere and the panel refused the decision. Reload the
     * list so the closed task drops out; the panel stays open showing why until dismissed.
     */
    onTaskClosed(): void {
        void this.Refresh();
    }

    /**
     * Builds the RLS-safe ExtraFilter for pending approvals: tasks of an approval TaskType,
     * pre-resolved from `MJ_BizApps_Tasks: Task Assignments`, still open, and without any terminal decision yet.
     */
    private buildPendingFilter(assignedTaskIDs: readonly string[]): string {
        const clauses = [
            `TypeID IN (SELECT ID FROM __mj_BizAppsTasks.vwTaskTypes WHERE ${ApprovalTypePredicate(this.ApprovalTypeName)})`,
            `Status NOT IN ('Completed', 'Cancelled')`,
            BuildTaskIDsInFilter(assignedTaskIDs),
            `ID NOT IN (SELECT d.TaskID FROM __mj_BizAppsTasks.vwTaskDecisions d INNER JOIN __mj_BizAppsTasks.vwTaskDecisionOutcomes o ON d.OutcomeID = o.ID WHERE o.IsTerminal = 1)`,
        ];
        return clauses.join(' AND ');
    }
}
