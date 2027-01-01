/**
 * Pluggable Unified Inbox Notification Card for `CardDriverClass = 'TaskApprovalNotificationCard'`.
 *
 * Implements the exact `@memberjunction/ng-notifications` `BaseNotificationCardComponent`
 * input/output contract (`Notification`, `ResolvedBanner`, `Busy`, `Navigate`, `MarkReadChange`,
 * `MarkDone`, `ActionCompleted`) and registers itself in `MJGlobal.Instance.ClassFactory` under
 * `'BaseNotificationCardComponent'` / `'TaskApprovalNotificationCard'` so Unified Inbox mounts
 * it automatically for every approval task across all delegating BizApps.
 *
 * Domain-specific summary data and custom UX plug in via:
 * - {@link BaseTaskApprovalDetailPlugin} (`@mj-biz-apps/tasks-core`, L0 sync + optional async enrichment)
 * - {@link BaseTaskApprovalDetailComponent} (Angular custom detail slot via `ClassFactory`)
 * - {@link BaseApprovalSubjectPanel} (automatic fallback for existing approval panels like Timesheets)
 */
import { CommonModule } from '@angular/common';
import {
    AfterViewInit,
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    type ComponentRef,
    EventEmitter,
    inject,
    Input,
    OnDestroy,
    Output,
    ViewChild,
    ViewContainerRef,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Metadata, RunView } from '@memberjunction/core';
import { IsValidUUID, MJGlobal, StampClassName } from '@memberjunction/global';
import {
    BuildTaskApprovalDetailContext,
    DefaultTaskApprovalDetailPluginRegistry,
    GuidLiteral,
    RegisterTaskApprovalNotificationCardDriver,
    TASK_APPROVAL_CARD_DRIVER_KEY,
    TasksLimitsResolver,
    TaskOrchestrationService,
    type TaskApprovalDetailContext,
    type TaskApprovalDetailPluginRegistry,
    type TaskApprovalDetailSummary,
    type TaskApprovalNavigationIntent,
    type TaskApprovalNotificationFeedRecord,
    type TaskApprovalResolvedBanner,
    type TaskDecisionOutcomeCode,
} from '@mj-biz-apps/tasks-core';
import { BaseApprovalSubjectPanel } from '../components/approval-decision-panel/base-approval-subject-panel';
import { ResolveCurrentPersonID } from '../current-person';
import {
    BaseTaskApprovalDetailComponent,
    ResolveTaskApprovalDetailComponent,
} from './base-task-approval-detail.component';

/** Canonical unminified base class name matching `@memberjunction/ng-notifications`'s `BaseNotificationCardComponent`. */
export const CORE_NOTIFICATION_CARD_COMPONENT_BASE_CLASS = 'BaseNotificationCardComponent';

/**
 * Runtime ClassFactory anchor matching `@memberjunction/ng-notifications`'s
 * `BaseNotificationCardComponent` by unminified class name so Unified Inbox discovers
 * {@link TaskApprovalNotificationCardComponent} with zero compile-time coupling to unpublished Edge 10 packages.
 */
export class BaseNotificationCardComponentAnchor {}
StampClassName(BaseNotificationCardComponentAnchor, CORE_NOTIFICATION_CARD_COMPONENT_BASE_CLASS);

@Component({
    selector: 'bizapps-task-approval-notification-card',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [CommonModule, FormsModule],
    template: `
        <article
            class="approval-card"
            data-testid="task-approval-notification-card"
            [attr.data-task-id]="DetailContext?.TaskID || null">
            @if (EffectiveBanner; as banner) {
                <div
                    class="approval-banner"
                    [class.approval-banner--rejected]="banner.Status === 'rejected' || banner.Status === 'canceled'"
                    role="status"
                    data-testid="task-approval-resolved-banner">
                    <i
                        class="fa-solid"
                        [class.fa-circle-check]="banner.Status !== 'rejected' && banner.Status !== 'canceled'"
                        [class.fa-circle-xmark]="banner.Status === 'rejected' || banner.Status === 'canceled'"
                        aria-hidden="true"></i>
                    <div class="approval-banner-body">
                        <strong>{{ banner.Label }}</strong>
                        @if (banner.ResolvedByName || banner.ResolvedAt) {
                            <span class="approval-banner-meta">
                                @if (banner.ResolvedByName) {
                                    by {{ banner.ResolvedByName }}
                                }
                                @if (banner.ResolvedAt) {
                                    · {{ formatDate(banner.ResolvedAt) }}
                                }
                            </span>
                        }
                    </div>
                </div>
            }

            <header class="approval-header">
                <div class="approval-header-icon" [style.color]="Notification.NotificationTypeColor || null">
                    <i [class]="EffectiveIconClass" aria-hidden="true"></i>
                </div>
                <div class="approval-header-text">
                    <div class="approval-badges">
                        <span class="approval-badge approval-badge--category">
                            {{ Summary?.CategoryLabel || DetailContext?.TaskTypeName || 'Approval Request' }}
                        </span>
                        @if (Notification.EffectivePriority === 'High') {
                            <span class="approval-badge approval-badge--danger">
                                <i class="fa-solid fa-arrow-up" aria-hidden="true"></i> High Priority
                            </span>
                        }
                        @for (badge of Summary?.Badges ?? []; track badge.Label) {
                            <span
                                class="approval-badge"
                                [class.approval-badge--info]="badge.Tone === 'info'"
                                [class.approval-badge--warning]="badge.Tone === 'warning'"
                                [class.approval-badge--danger]="badge.Tone === 'danger'"
                                [class.approval-badge--success]="badge.Tone === 'success'">
                                @if (badge.IconClass) {
                                    <i [class]="badge.IconClass" aria-hidden="true"></i>
                                }
                                {{ badge.Label }}
                            </span>
                        }
                    </div>
                    <h3 class="approval-title" data-testid="task-approval-card-title">
                        {{ Notification.Title || DetailContext?.TaskName || 'Approval Requested' }}
                    </h3>
                    @if (Summary?.Subtitle || DetailContext?.SourceAppName) {
                        <p class="approval-subtitle">
                            {{ Summary?.Subtitle || DetailContext?.SourceAppName }}
                        </p>
                    }
                </div>
            </header>

            @if (Summary?.Description || Notification.Message) {
                <p class="approval-message" data-testid="task-approval-card-message">
                    {{ Summary?.Description || Notification.Message }}
                </p>
            }

            @if ((Summary?.Metrics?.length ?? 0) > 0) {
                <section class="approval-metrics" aria-label="Approval summary metrics" data-testid="task-approval-metrics">
                    @for (metric of Summary!.Metrics!; track metric.Label) {
                        <div class="approval-metric" [attr.data-tone]="metric.Tone || 'neutral'">
                            <span class="approval-metric-label">{{ metric.Label }}</span>
                            <span class="approval-metric-value">
                                @if (metric.IconClass) {
                                    <i [class]="metric.IconClass" aria-hidden="true"></i>
                                }
                                {{ metric.Value }}
                            </span>
                        </div>
                    }
                </section>
            }

            @if ((Summary?.MetadataRows?.length ?? 0) > 0) {
                <dl class="approval-meta-list" data-testid="task-approval-metadata">
                    @for (row of Summary!.MetadataRows!; track row.Label) {
                        <div class="approval-meta-row">
                            <dt>{{ row.Label }}</dt>
                            <dd>{{ row.Value }}</dd>
                        </div>
                    }
                </dl>
            }

            <div class="approval-plugin-slot" data-testid="task-approval-plugin-slot">
                <ng-container #pluginDetailHost></ng-container>
            </div>

            @if (ActionError) {
                <div class="approval-error" role="alert" data-testid="task-approval-error">
                    <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                    <span>{{ ActionError }}</span>
                </div>
            }

            @if (!IsResolved && DetailContext?.TaskID) {
                <section class="approval-decision-box" data-testid="task-approval-decision-controls">
                    <label class="approval-notes-label" for="task-approval-notes">
                        Decision notes <span class="approval-notes-optional">(optional)</span>
                    </label>
                    <textarea
                        id="task-approval-notes"
                        class="approval-notes-input"
                        rows="2"
                        [(ngModel)]="DecisionNotes"
                        [disabled]="IsActionDisabled"
                        data-testid="task-approval-notes-input"
                        placeholder="Add rationale or approval conditions..."></textarea>

                    <div class="approval-decision-buttons">
                        <button
                            type="button"
                            class="approval-btn approval-btn--primary"
                            [disabled]="IsActionDisabled"
                            data-testid="task-approval-btn-approve"
                            (click)="RecordDecision('Approved')">
                            <i class="fa-solid fa-check" aria-hidden="true"></i>
                            {{ SavingOutcome === 'Approved' ? 'Approving...' : (Summary?.ApproveActionLabel || 'Approve') }}
                        </button>
                        <button
                            type="button"
                            class="approval-btn approval-btn--secondary"
                            [disabled]="IsActionDisabled"
                            data-testid="task-approval-btn-approve-conditions"
                            (click)="RecordDecision('ApprovedWithConditions')">
                            <i class="fa-solid fa-clipboard-check" aria-hidden="true"></i>
                            {{ SavingOutcome === 'ApprovedWithConditions' ? 'Saving...' : 'Approve w/ Conditions' }}
                        </button>
                        <button
                            type="button"
                            class="approval-btn approval-btn--danger"
                            [disabled]="IsActionDisabled"
                            data-testid="task-approval-btn-reject"
                            (click)="RecordDecision('Rejected')">
                            <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                            {{ SavingOutcome === 'Rejected' ? 'Rejecting...' : (Summary?.RejectActionLabel || 'Reject') }}
                        </button>
                    </div>
                </section>
            }

            <footer class="approval-footer">
                @if (PrimaryNavigationIntent; as primaryIntent) {
                    <button
                        type="button"
                        class="approval-btn approval-btn--ghost"
                        data-testid="task-approval-btn-open-target"
                        (click)="EmitNavigate(primaryIntent)">
                        <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i>
                        {{ Summary?.PrimaryActionLabel || 'Open Record' }}
                    </button>
                }
                @if (DetailContext?.TaskID && DetailContext?.LinkedEntityName && DetailContext?.LinkedRecordID) {
                    <button
                        type="button"
                        class="approval-btn approval-btn--ghost"
                        data-testid="task-approval-btn-open-task"
                        (click)="OpenApprovalTask()">
                        <i class="fa-solid fa-list-check" aria-hidden="true"></i>
                        Open Approval Task
                    </button>
                }
            </footer>
        </article>
    `,
    styles: [`
        :host {
            display: block;
            font-family: var(--mj-font-family);
        }
        .approval-card {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-4);
            padding: var(--mj-space-5);
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-lg);
        }
        .approval-banner {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2-5);
            padding: var(--mj-space-2-5) var(--mj-space-3-5);
            border-radius: var(--mj-radius-md);
            background: var(--mj-status-success-bg);
            color: var(--mj-status-success-text);
            border: 1px solid var(--mj-status-success-border);
            font-size: var(--mj-text-sm);
        }
        .approval-banner--rejected {
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border-color: var(--mj-status-error-border);
        }
        .approval-banner-body {
            display: flex;
            flex-wrap: wrap;
            gap: var(--mj-space-1-5);
            align-items: baseline;
        }
        .approval-banner-meta {
            opacity: 0.85;
            font-size: var(--mj-text-xs);
        }
        .approval-header {
            display: flex;
            align-items: flex-start;
            gap: var(--mj-space-3);
        }
        .approval-header-icon {
            width: 38px;
            height: 38px;
            border-radius: var(--mj-radius-md);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle);
            display: flex;
            align-items: center;
            justify-content: center;
            color: var(--mj-brand-primary);
            flex-shrink: 0;
            font-size: var(--mj-text-base);
        }
        .approval-header-text {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-1);
            min-width: 0;
            flex: 1;
        }
        .approval-badges {
            display: flex;
            flex-wrap: wrap;
            gap: var(--mj-space-1-5);
        }
        .approval-badge {
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
            padding: 2px var(--mj-space-2);
            border-radius: var(--mj-radius-pill);
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-semibold);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-secondary);
            border: 1px solid var(--mj-border-subtle);
        }
        .approval-badge--category,
        .approval-badge--info {
            background: var(--mj-status-info-bg);
            color: var(--mj-status-info-text);
            border-color: var(--mj-status-info-border);
        }
        .approval-badge--warning {
            background: var(--mj-status-warning-bg);
            color: var(--mj-status-warning-text);
            border-color: var(--mj-status-warning-border);
        }
        .approval-badge--danger {
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border-color: var(--mj-status-error-border);
        }
        .approval-badge--success {
            background: var(--mj-status-success-bg);
            color: var(--mj-status-success-text);
            border-color: var(--mj-status-success-border);
        }
        .approval-title {
            margin: 0;
            font-size: var(--mj-text-lg);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
            line-height: 1.3;
        }
        .approval-subtitle {
            margin: 0;
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
        }
        .approval-message {
            margin: 0;
            font-size: var(--mj-text-sm);
            color: var(--mj-text-secondary);
            line-height: 1.5;
            white-space: pre-wrap;
        }
        .approval-metrics {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
            gap: var(--mj-space-2-5);
        }
        .approval-metric {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-0-5);
            padding: var(--mj-space-2-5) var(--mj-space-3);
            border-radius: var(--mj-radius-md);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle);
        }
        .approval-metric-label {
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
        }
        .approval-metric-value {
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
            display: inline-flex;
            align-items: center;
            gap: var(--mj-space-1);
        }
        .approval-meta-list {
            margin: 0;
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(180px, 1fr));
            gap: var(--mj-space-2) var(--mj-space-4);
            padding: var(--mj-space-3);
            border-radius: var(--mj-radius-md);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle);
        }
        .approval-meta-row {
            display: flex;
            flex-direction: column;
            gap: 2px;
        }
        .approval-meta-row dt {
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
        }
        .approval-meta-row dd {
            margin: 0;
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-medium);
            color: var(--mj-text-primary);
        }
        .approval-plugin-slot:empty {
            display: none;
        }
        .approval-error {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2);
            padding: var(--mj-space-2-5) var(--mj-space-3);
            border-radius: var(--mj-radius-sm);
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border: 1px solid var(--mj-status-error-border);
            font-size: var(--mj-text-sm);
        }
        .approval-decision-box {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2-5);
            padding-top: var(--mj-space-3);
            border-top: 1px solid var(--mj-border-subtle);
        }
        .approval-notes-label {
            font-size: var(--mj-text-xs);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-secondary);
        }
        .approval-notes-optional {
            font-weight: var(--mj-font-normal);
            color: var(--mj-text-muted);
        }
        .approval-notes-input {
            width: 100%;
            box-sizing: border-box;
            padding: var(--mj-space-2) var(--mj-space-3);
            font-family: inherit;
            font-size: var(--mj-text-sm);
            color: var(--mj-text-primary);
            background: var(--mj-bg-surface);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-sm);
            resize: vertical;
        }
        .approval-notes-input:focus-visible {
            outline: 2px solid var(--mj-border-focus);
            outline-offset: 1px;
        }
        .approval-decision-buttons {
            display: flex;
            flex-wrap: wrap;
            gap: var(--mj-space-2);
        }
        .approval-footer {
            display: flex;
            flex-wrap: wrap;
            gap: var(--mj-space-2);
            padding-top: var(--mj-space-2);
            border-top: 1px solid var(--mj-border-subtle);
        }
        .approval-btn {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            gap: var(--mj-space-1-5);
            padding: var(--mj-space-2) var(--mj-space-3-5);
            border-radius: var(--mj-radius-control);
            border: 1px solid transparent;
            font-family: inherit;
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            cursor: pointer;
            transition: background 150ms ease, border-color 150ms ease;
        }
        .approval-btn:disabled {
            opacity: 0.55;
            cursor: not-allowed;
        }
        .approval-btn:focus-visible {
            outline: 2px solid var(--mj-border-focus);
            outline-offset: 2px;
        }
        .approval-btn--primary {
            background: var(--mj-brand-primary);
            color: var(--mj-brand-on-primary);
            border-color: var(--mj-brand-primary);
        }
        .approval-btn--primary:hover:not(:disabled) {
            background: var(--mj-brand-primary-hover);
            border-color: var(--mj-brand-primary-hover);
        }
        .approval-btn--secondary {
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-primary);
            border-color: var(--mj-border-default);
        }
        .approval-btn--secondary:hover:not(:disabled) {
            background: var(--mj-bg-surface-hover);
            border-color: var(--mj-border-strong);
        }
        .approval-btn--danger {
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
            border-color: var(--mj-status-error-border);
        }
        .approval-btn--danger:hover:not(:disabled) {
            border-color: var(--mj-border-error);
        }
        .approval-btn--ghost {
            background: transparent;
            color: var(--mj-brand-primary);
            border-color: transparent;
            padding-left: var(--mj-space-2);
            padding-right: var(--mj-space-2);
        }
        .approval-btn--ghost:hover:not(:disabled) {
            background: var(--mj-bg-surface-hover);
        }
    `],
})
export class TaskApprovalNotificationCardComponent implements AfterViewInit, OnDestroy {
    private readonly cdr = inject(ChangeDetectorRef);
    private orchestration = new TaskOrchestrationService();
    private pluginRegistry: TaskApprovalDetailPluginRegistry = DefaultTaskApprovalDetailPluginRegistry;

    @ViewChild('pluginDetailHost', { read: ViewContainerRef })
    private pluginDetailHost?: ViewContainerRef;

    private _notification!: TaskApprovalNotificationFeedRecord;
    private _resolvedBanner: TaskApprovalResolvedBanner | null = null;
    private _busy = false;
    private loadSeq = 0;
    private mountedRef: ComponentRef<BaseTaskApprovalDetailComponent | BaseApprovalSubjectPanel> | null = null;
    private mountedNavSub: { unsubscribe: () => void } | null = null;
    private viewInitialized = false;

    /** Standard `BaseNotificationCardComponent` inputs. */
    @Input()
    public get Notification(): TaskApprovalNotificationFeedRecord {
        return this._notification;
    }
    public set Notification(value: TaskApprovalNotificationFeedRecord) {
        const changed = value !== this._notification;
        this._notification = value;
        if (changed && value) {
            this.rebuildFromNotification();
        }
    }

    @Input()
    public get ResolvedBanner(): TaskApprovalResolvedBanner | null {
        return this._resolvedBanner;
    }
    public set ResolvedBanner(value: TaskApprovalResolvedBanner | null) {
        this._resolvedBanner = value;
        this.cdr.markForCheck();
    }

    @Input()
    public get Busy(): boolean {
        return this._busy;
    }
    public set Busy(value: boolean) {
        this._busy = value;
        this.cdr.markForCheck();
    }

    /** Optional override for unit tests or host customization. */
    @Input()
    public set PluginRegistry(registry: TaskApprovalDetailPluginRegistry | null) {
        this.pluginRegistry = registry ?? DefaultTaskApprovalDetailPluginRegistry;
        if (this._notification) {
            this.rebuildFromNotification();
        }
    }

    /** Standard `BaseNotificationCardComponent` outputs. */
    @Output() public Navigate = new EventEmitter<TaskApprovalNavigationIntent>();
    @Output() public MarkReadChange = new EventEmitter<{ NotificationID: string; Unread: boolean }>();
    @Output() public MarkDone = new EventEmitter<{ NotificationID: string }>();
    @Output() public ActionCompleted = new EventEmitter<{ NotificationID: string }>();

    // View state
    public DetailContext: TaskApprovalDetailContext | null = null;
    public Summary: TaskApprovalDetailSummary | null = null;
    public LocalResolvedBanner: TaskApprovalResolvedBanner | null = null;
    public DecisionNotes = '';
    public SavingOutcome: TaskDecisionOutcomeCode | null = null;
    public ActionError: string | null = null;

    public get EffectiveBanner(): TaskApprovalResolvedBanner | null {
        return this.LocalResolvedBanner ?? this._resolvedBanner;
    }

    public get IsResolved(): boolean {
        return Boolean(this._notification?.ActionCompletedAt) || this.EffectiveBanner !== null;
    }

    public get IsActionDisabled(): boolean {
        return this._busy || this.SavingOutcome !== null;
    }

    public get EffectiveIconClass(): string {
        return (
            this.Summary?.IconClass ||
            this._notification?.NotificationTypeIcon?.trim() ||
            'fa-solid fa-stamp'
        );
    }

    public get PrimaryNavigationIntent(): TaskApprovalNavigationIntent | null {
        if (this.Summary?.PrimaryNavigateIntent) {
            return this.Summary.PrimaryNavigateIntent;
        }
        const ctx = this.DetailContext;
        if (ctx?.LinkedEntityName && ctx.LinkedRecordID) {
            return {
                Kind: 'record',
                EntityName: ctx.LinkedEntityName,
                RecordID: ctx.LinkedRecordID,
            };
        }
        if (ctx?.TaskID) {
            return {
                Kind: 'record',
                EntityName: 'MJ_BizApps_Tasks: Tasks',
                RecordID: ctx.TaskID,
            };
        }
        return null;
    }

    public ngAfterViewInit(): void {
        this.viewInitialized = true;
        this.mountDetailComponent();
    }

    public ngOnDestroy(): void {
        this.loadSeq++;
        this.teardownMountedDetail();
    }

    /** Records an approval decision through `TaskOrchestrationService` and notifies Unified Inbox. */
    public async RecordDecision(outcomeCode: TaskDecisionOutcomeCode): Promise<void> {
        const taskId = this.DetailContext?.TaskID;
        const notification = this._notification;
        if (!taskId || !notification || this.IsActionDisabled) {
            return;
        }
        const capturedNotificationId = notification.ID;
        const capturedSeq = this.loadSeq;
        this.SavingOutcome = outcomeCode;
        this.ActionError = null;
        this.cdr.markForCheck();

        try {
            const personId = await this.resolveDeciderPersonId();
            const result = await this.orchestration.RecordDecision({
                TaskID: taskId,
                OutcomeCode: outcomeCode,
                DecidedByPersonID: personId ?? undefined,
                Notes: this.DecisionNotes.trim() || undefined,
            });
            // Always emit lifecycle events for the notification that was actually decided.
            this.ActionCompleted.emit({ NotificationID: capturedNotificationId });
            if (result.NewStatus) {
                this.MarkReadChange.emit({ NotificationID: capturedNotificationId, Unread: false });
            }
            // Only update local card presentation if the Notification input did not change mid-save.
            if (capturedSeq === this.loadSeq) {
                const status: TaskApprovalResolvedBanner['Status'] =
                    outcomeCode === 'Rejected' ? 'rejected' : 'approved';
                const label =
                    outcomeCode === 'Approved'
                        ? 'Approved'
                        : outcomeCode === 'ApprovedWithConditions'
                          ? 'Approved with conditions'
                          : 'Rejected';
                this.LocalResolvedBanner = {
                    Status: status,
                    Label: label,
                    ResolvedByName: Metadata.Provider?.CurrentUser?.Name ?? null,
                    ResolvedAt: new Date().toISOString(),
                    FallbackRoute: null,
                    FallbackLabel: null,
                };
                this.DecisionNotes = '';
            }
        } catch (err) {
            if (capturedSeq === this.loadSeq) {
                this.ActionError = err instanceof Error ? err.message : String(err);
            }
        } finally {
            if (capturedSeq === this.loadSeq) {
                this.SavingOutcome = null;
                this.cdr.markForCheck();
            }
        }
    }

    public EmitNavigate(intent: TaskApprovalNavigationIntent): void {
        this.Navigate.emit(intent);
    }

    public OpenApprovalTask(): void {
        if (!this.DetailContext?.TaskID) return;
        this.Navigate.emit({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Tasks: Tasks',
            RecordID: this.DetailContext.TaskID,
        });
    }

    public formatDate(raw: string): string {
        const d = new Date(raw);
        if (Number.isNaN(d.getTime())) return raw;
        return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
    }

    /** Exposed for unit tests to inject a mock orchestration service. */
    public SetOrchestrationServiceForTest(service: TaskOrchestrationService): void {
        this.orchestration = service;
    }

    private rebuildFromNotification(): void {
        const seq = ++this.loadSeq;
        this.ActionError = null;
        this.LocalResolvedBanner = null;
        this.SavingOutcome = null;
        this.DecisionNotes = '';
        this.DetailContext = BuildTaskApprovalDetailContext(this._notification);

        const plugin = this.pluginRegistry.Resolve(this.DetailContext);
        this.Summary = plugin.BuildSummary(this.DetailContext);
        this.cdr.markForCheck();

        if (this.viewInitialized) {
            this.mountDetailComponent();
        }

        // Optional async hydration: enrich domain summary and check live task status
        void this.hydrateAsync(seq, plugin, this.DetailContext);
    }

    private async hydrateAsync(
        seq: number,
        plugin: ReturnType<TaskApprovalDetailPluginRegistry['Resolve']>,
        context: TaskApprovalDetailContext,
    ): Promise<void> {
        const tasks: Array<Promise<void>> = [];

        if (typeof plugin.LoadEnrichedSummary === 'function') {
            tasks.push(
                plugin
                    .LoadEnrichedSummary(context, Metadata.Provider)
                    .then((enriched) => {
                        if (seq !== this.loadSeq || !enriched) return;
                        this.Summary = mergeDetailSummary(this.Summary, enriched);
                        this.syncMountedDetailInputs();
                        this.cdr.markForCheck();
                    })
                    .catch(() => {
                        // Graceful degradation: keep synchronous L0 summary when enrichment fails.
                    }),
            );
        }

        if (context.TaskID && IsValidUUID(context.TaskID) && !this.IsResolved) {
            tasks.push(
                this.checkLiveTaskStatus(seq, context.TaskID).catch(() => {
                    // Best-effort status check.
                }),
            );
        }

        await Promise.all(tasks);
    }

    private async checkLiveTaskStatus(seq: number, taskId: string): Promise<void> {
        const rv = new RunView();
        const res = await rv.RunView<{ Status: string; CompletedAt: string | null }>({
            EntityName: 'MJ_BizApps_Tasks: Tasks',
            ExtraFilter: `ID = ${GuidLiteral(taskId, 'TaskID')}`,
            Fields: ['Status', 'CompletedAt'],
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
            ResultType: 'simple',
        });
        if (seq !== this.loadSeq || !res?.Success) return;
        const row = res.Results?.[0];
        if (!row) return;
        if (row.Status === 'Completed' || row.Status === 'Cancelled') {
            this.LocalResolvedBanner = {
                Status: row.Status === 'Cancelled' ? 'canceled' : 'completed',
                Label: row.Status === 'Cancelled' ? 'Task rejected or cancelled' : 'Approval completed',
                ResolvedByName: null,
                ResolvedAt: row.CompletedAt ?? null,
                FallbackRoute: null,
                FallbackLabel: null,
            };
            this.cdr.markForCheck();
        }
    }

    private async resolveDeciderPersonId(): Promise<string | null> {
        try {
            return await ResolveCurrentPersonID();
        } catch {
            return null;
        }
    }

    private mountDetailComponent(): void {
        this.teardownMountedDetail();
        if (!this.pluginDetailHost || !this.DetailContext) {
            return;
        }

        const alternateEntities = this.DetailContext.Links.map((l) => l.EntityName);
        const resolved = ResolveTaskApprovalDetailComponent(
            this.DetailContext.LinkedEntityName,
            this.DetailContext.TaskTypeCode,
            alternateEntities,
        );
        if (!resolved) {
            return;
        }

        if (resolved.Kind === 'detail') {
            const ref = this.pluginDetailHost.createComponent(resolved.ComponentType);
            this.mountedRef = ref;
            const inst = ref.instance;
            inst.TaskID = this.DetailContext.TaskID;
            inst.LinkedEntityName = this.DetailContext.LinkedEntityName;
            inst.LinkedRecordID = this.DetailContext.LinkedRecordID;
            inst.TaskTypeCode = this.DetailContext.TaskTypeCode;
            inst.Context = this.DetailContext;
            inst.Summary = this.Summary;
            this.mountedNavSub = inst.Navigate.subscribe((intent) => this.Navigate.emit(intent));
            ref.changeDetectorRef.detectChanges();
        } else {
            const ref = this.pluginDetailHost.createComponent(resolved.ComponentType);
            this.mountedRef = ref;
            const inst = ref.instance;
            inst.SubjectRecordID = this.DetailContext.LinkedRecordID;
            inst.ApprovalTaskID = this.DetailContext.TaskID;
            ref.changeDetectorRef.detectChanges();
        }
    }

    private syncMountedDetailInputs(): void {
        if (!this.mountedRef) return;
        const inst = this.mountedRef.instance;
        if (inst instanceof BaseTaskApprovalDetailComponent) {
            inst.Summary = this.Summary;
            this.mountedRef.changeDetectorRef.markForCheck();
        }
    }

    private teardownMountedDetail(): void {
        this.mountedNavSub?.unsubscribe();
        this.mountedNavSub = null;
        if (this.mountedRef) {
            this.mountedRef.destroy();
            this.mountedRef = null;
        }
        this.pluginDetailHost?.clear();
    }
}
StampClassName(TaskApprovalNotificationCardComponent, 'TaskApprovalNotificationCardComponent');

/** Merges an async enriched summary onto the synchronous L0 summary without overwriting defined keys with `undefined`. */
function mergeDetailSummary(
    base: TaskApprovalDetailSummary | null,
    enriched: TaskApprovalDetailSummary,
): TaskApprovalDetailSummary {
    const merged: TaskApprovalDetailSummary = { ...(base ?? {}) };
    for (const [key, value] of Object.entries(enriched) as Array<
        [keyof TaskApprovalDetailSummary, TaskApprovalDetailSummary[keyof TaskApprovalDetailSummary]]
    >) {
        if (value !== undefined) {
            (merged as Record<string, unknown>)[key] = value;
        }
    }
    return merged;
}

/**
 * Registers {@link TaskApprovalNotificationCardComponent} in `MJGlobal.Instance.ClassFactory`
 * under `BaseNotificationCardComponent` (`key = 'TaskApprovalNotificationCard'`) and also
 * ensures the L0 `TaskApprovalNotificationCardDriver` is registered. Idempotent.
 */
export function RegisterTaskApprovalNotificationCardComponent(): void {
    RegisterTaskApprovalNotificationCardDriver();
    const existing = MJGlobal.Instance.ClassFactory.GetAllRegistrations(
        BaseNotificationCardComponentAnchor,
        TASK_APPROVAL_CARD_DRIVER_KEY,
    );
    if (!existing.some((r) => r.SubClass === TaskApprovalNotificationCardComponent)) {
        MJGlobal.Instance.ClassFactory.Register(
            BaseNotificationCardComponentAnchor,
            TaskApprovalNotificationCardComponent,
            TASK_APPROVAL_CARD_DRIVER_KEY,
            10,
        );
    }
}

// Auto-register when @mj-biz-apps/tasks-ng loads.
RegisterTaskApprovalNotificationCardComponent();
