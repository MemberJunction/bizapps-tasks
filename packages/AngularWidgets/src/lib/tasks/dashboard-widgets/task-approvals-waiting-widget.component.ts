import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    EventEmitter,
    Input,
    type OnChanges,
    type OnDestroy,
    type OnInit,
    Output,
    type SimpleChanges,
} from '@angular/core';
import type { Subscription } from 'rxjs';
import { RegisterClass } from '@memberjunction/global';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJRowComponent,
    MJRowContentDirective,
    MJRowLeadingDirective,
    MJRowTrailingDirective,
} from '@memberjunction/ui-primitives-core/angular';
import type { TasksGetMyDayInput, TasksGetMyDayTaskItem } from '@mj-biz-apps/tasks-core';
import { TASKS_WIDGET_TOKENS_CSS } from '../task-tokens';
import {
    BuildTaskApproveActionEvent,
    BuildTaskOpenActionEvent,
    BuildTaskRecordOpenEvent,
    BuildTaskRejectActionEvent,
    FormatTaskWidgetDueLabel,
    GetTaskPriorityBadgeTone,
    GetTaskPriorityPillClass,
    IsCompactTaskWidgetSurface,
    TASK_DASHBOARD_WIDGET_BASE_CSS,
    TaskDashboardWidgetBase,
    TryInjectOptional,
    type TaskDashboardWidgetMetadata,
    type TaskWidgetActionEvent,
    type TaskWidgetDueDisplay,
    type TaskWidgetHostContext,
    type TaskWidgetOpenMode,
    type TaskWidgetPrimitiveTone,
    type TaskWidgetRecordOpenEvent,
    type TaskWidgetSizeClass,
    type TaskWidgetSurfaceKind,
} from './task-widget-contract';
import {
    TasksMyDayWidgetDataService,
    type TasksMyDayWidgetSnapshot,
} from './tasks-my-day-widget-data.service';

/** Registered ClassFactory key for {@link TaskApprovalsWaitingWidgetComponent}. */
export const TASK_APPROVALS_WAITING_WIDGET_KEY = 'BizAppsTasks.ApprovalsWaitingWidget';

/** P13 discovery metadata for the "Approvals waiting on me" dashboard widget. */
export const TASK_APPROVALS_WAITING_WIDGET_METADATA: TaskDashboardWidgetMetadata = {
    widgetId: TASK_APPROVALS_WAITING_WIDGET_KEY,
    name: 'ApprovalsWaitingOnMe',
    title: 'Approvals waiting on me',
    description: 'Pending approval tasks assigned to you with one-click Approve, Reject, and Open actions.',
    icon: 'fa-solid fa-stamp',
    kind: 'compiled-angular',
    compiledWidgetClassName: TASK_APPROVALS_WAITING_WIDGET_KEY,
    supportedSurfaces: ['home', 'dashboard', 'tray', 'desktop-widget', 'companion'],
    defaultSizeClass: 'md',
    defaultColSpan: 6,
    defaultRowSpan: 4,
};

/** Optional custom resolver to enrich requester/origin labels on approval rows. */
export type TaskApprovalRequesterResolver = (item: TasksGetMyDayTaskItem) => string | null | undefined;

/**
 * L1/L2 "Approvals waiting on me" widget backed by {@link TasksMyDayWidgetDataService}.
 *
 * Renders `ApprovalsWaitingOnMe` items from `BizAppsTasks.GetMyDay` with requester/origin
 * and due metadata, loading/empty/error/compact states, manual `refresh()`, and upward
 * `recordOpenRequested` / `actionRequested` (`approve` | `reject` | `open`) intents.
 */
@RegisterClass(TaskDashboardWidgetBase, TASK_APPROVALS_WAITING_WIDGET_KEY, 0, false, false, {
    widgetDiscovery: TASK_APPROVALS_WAITING_WIDGET_METADATA,
})
@Component({
    selector: 'mjt-approvals-waiting-widget',
    standalone: true,
    imports: [
        MJButtonDirective,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJRowComponent,
        MJRowLeadingDirective,
        MJRowContentDirective,
        MJRowTrailingDirective,
        MJBadgeComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-card
            class="mjt-dw-shell mjt-apw-shell"
            Level="elevated"
            [Elevation]="IsCompactMode ? 'none' : 'sm'"
            [Padding]="IsCompactMode ? 'sm' : 'md'"
            [Gap]="IsCompactMode ? 'sm' : 'md'"
            [Radius]="IsCompactMode ? 'md' : 'lg'"
            [class.is-compact]="IsCompactMode"
            [attr.data-compact]="IsCompactMode ? 'true' : null"
            [attr.data-surface]="SurfaceKind"
            [attr.data-size]="SizeClass"
            [AriaLabel]="Title"
            [attr.aria-busy]="IsLoading">
            <header mjCardHeader class="mjt-dw-header">
                <div class="mjt-dw-title-wrap">
                    <i class="fa-solid fa-stamp mjt-dw-title-icon" aria-hidden="true"></i>
                    <h3 class="mjt-dw-title">{{ Title }}</h3>
                    <mj-badge
                        class="mjt-mono"
                        [Tone]="TotalCount > 0 ? 'info' : 'neutral'"
                        Variant="subtle"
                        [Size]="IsCompactMode ? 'xs' : 'sm'"
                        [Pill]="true"
                        [AriaLabel]="'Pending approvals count: ' + TotalCount">
                        {{ TotalCount }}
                    </mj-badge>
                </div>
                <div class="mjt-dw-header-actions">
                    <button
                        type="button"
                        class="mjt-dw-refresh-btn"
                        [disabled]="IsLoading"
                        [attr.aria-label]="'Refresh ' + Title"
                        title="Refresh approvals"
                        (click)="refresh(true)">
                        <i class="fa-solid fa-arrows-rotate" [class.fa-spin]="IsLoading" aria-hidden="true"></i>
                    </button>
                </div>
            </header>

            <div mjCardBody class="mjt-apw-card-body">
                @if (ErrorMessage && !HasVisibleItems) {
                    <div class="mjt-dw-error" role="alert">
                        <div class="mjt-dw-error-msg">
                            <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i>
                            <span>{{ ErrorMessage }}</span>
                        </div>
                        <button
                            type="button"
                            mjButton
                            variant="outline"
                            size="sm"
                            (click)="refresh(true)">
                            Retry
                        </button>
                    </div>
                } @else if (IsLoading && !HasVisibleItems) {
                    <div class="mjt-dw-skeleton-list" role="status" aria-label="Loading pending approvals">
                        <div class="mjt-dw-skeleton-row"></div>
                        <div class="mjt-dw-skeleton-row"></div>
                        @if (!IsCompactMode) {
                            <div class="mjt-dw-skeleton-row"></div>
                        }
                    </div>
                } @else if (!HasVisibleItems) {
                    <div class="mjt-dw-empty" role="status">
                        <i class="fa-regular fa-circle-check mjt-apw-empty-icon" aria-hidden="true"></i>
                        <p class="mjt-dw-empty-title">No approvals waiting on you</p>
                        @if (!IsCompactMode) {
                            <span>New approval requests assigned to you will appear here.</span>
                        }
                    </div>
                } @else {
                    @if (ErrorMessage) {
                        <div class="mjt-dw-error" role="alert">
                            <div class="mjt-dw-error-msg">
                                <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i>
                                <span>{{ ErrorMessage }}</span>
                            </div>
                            <button
                                type="button"
                                mjButton
                                variant="outline"
                                size="sm"
                                (click)="refresh(true)">
                                Retry
                            </button>
                        </div>
                    }

                    <ul class="mjt-apw-list" role="list">
                        @for (item of VisibleItems; track item.ID) {
                            @let due = getDueDisplay(item);
                            @let requester = getRequesterLabel(item);
                            <li class="mjt-apw-list-item">
                                <mj-row
                                    class="mjt-apw-row"
                                    [class.is-compact]="IsCompactMode"
                                    [attr.data-compact]="IsCompactMode ? 'true' : null"
                                    [Density]="IsCompactMode ? 'sm' : 'md'"
                                    Tone="neutral"
                                    [Interactive]="false">
                                    <span
                                        mjRowLeading
                                        class="mjt-apw-row-leading"
                                        [attr.data-tone]="getLeadingTone(item, due)"
                                        aria-hidden="true">
                                        <i class="fa-solid fa-stamp" aria-hidden="true"></i>
                                    </span>

                                    <div mjRowContent class="mjt-apw-row-main">
                                        <div class="mjt-apw-title-line">
                                            <button
                                                type="button"
                                                class="mjt-dw-item-link mjt-apw-item-btn"
                                                (click)="emitOpenRecord(item)">
                                                <span class="mjt-dw-item-name">{{ item.Name }}</span>
                                            </button>
                                            @if (item.Priority) {
                                                <mj-badge
                                                    [Tone]="getPriorityBadgeTone(item.Priority)"
                                                    Variant="subtle"
                                                    Size="xs"
                                                    [Pill]="true">
                                                    {{ item.Priority }}
                                                </mj-badge>
                                            }
                                        </div>

                                        <div class="mjt-apw-meta">
                                            @if (requester) {
                                                <span class="mjt-apw-meta-chip" title="Requester or organization context">
                                                    <i class="fa-regular fa-building" aria-hidden="true"></i>
                                                    <span>{{ requester }}</span>
                                                </span>
                                            }
                                            <span
                                                class="mjt-apw-meta-chip"
                                                [class.is-overdue]="due.isOverdue"
                                                [class.is-today]="due.isDueToday">
                                                <i class="fa-regular fa-calendar" aria-hidden="true"></i>
                                                <span>{{ due.label }}</span>
                                            </span>
                                            @if (!IsCompactMode && item.PredictedSLARiskBand && item.PredictedSLARiskBand !== 'Low') {
                                                <mj-badge
                                                    Tone="warning"
                                                    Variant="subtle"
                                                    Size="xs"
                                                    [Pill]="true">
                                                    SLA {{ item.PredictedSLARiskBand }}
                                                </mj-badge>
                                            }
                                        </div>
                                    </div>

                                    @if (!EffectiveReadOnly) {
                                        <div mjRowTrailing class="mjt-apw-actions" role="group" [attr.aria-label]="'Actions for ' + item.Name">
                                            <button
                                                type="button"
                                                mjButton
                                                variant="primary"
                                                size="sm"
                                                [attr.aria-label]="'Approve ' + item.Name"
                                                (click)="emitApprove(item, $event)">
                                                <i class="fa-solid fa-check" aria-hidden="true"></i>
                                                @if (!IsCompactMode) {
                                                    <span>Approve</span>
                                                }
                                            </button>
                                            <button
                                                type="button"
                                                mjButton
                                                variant="outline"
                                                size="sm"
                                                class="mjt-btn-danger-outline"
                                                [attr.aria-label]="'Reject ' + item.Name"
                                                (click)="emitReject(item, $event)">
                                                <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                                                @if (!IsCompactMode) {
                                                    <span>Reject</span>
                                                }
                                            </button>
                                            <button
                                                type="button"
                                                class="mjt-dw-icon-btn"
                                                [attr.aria-label]="'Open ' + item.Name"
                                                title="Open approval record"
                                                (click)="emitOpenAction(item, $event)">
                                                <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i>
                                                @if (!IsCompactMode) {
                                                    <span>Open</span>
                                                }
                                            </button>
                                        </div>
                                    }
                                </mj-row>
                            </li>
                        }
                    </ul>
                }
            </div>
        </mj-card>
    `,
    styles: [
        TASKS_WIDGET_TOKENS_CSS,
        TASK_DASHBOARD_WIDGET_BASE_CSS,
        `
        .mjt-apw-shell button {
            -webkit-app-region: no-drag;
        }
        .mjt-apw-card-body {
            display: flex;
            flex-direction: column;
            gap: 10px;
        }
        [data-compact='true'] .mjt-apw-card-body {
            gap: 8px;
        }
        .mjt-apw-empty-icon {
            font-size: 20px;
            color: var(--mj-status-success);
        }
        .mjt-apw-list {
            list-style: none;
            margin: 0;
            padding: 0;
            display: flex;
            flex-direction: column;
            gap: 8px;
        }
        .mjt-dw-shell.is-compact .mjt-apw-list {
            gap: 6px;
        }
        .mjt-apw-list-item {
            margin: 0;
            padding: 0;
        }
        .mjt-apw-row {
            --mj-row-bg: var(--mj-bg-surface);
            --mj-row-border: var(--mj-border-default);
        }
        .mjt-apw-row:hover {
            --mj-row-border: var(--mj-brand-primary);
            --mj-row-bg: var(--mj-bg-surface-hover);
        }
        .mjt-apw-row-leading {
            width: 24px;
            height: 24px;
            border-radius: var(--mj-radius-full, 9999px);
            display: inline-flex;
            align-items: center;
            justify-content: center;
            font-size: 11px;
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-secondary);
            flex-shrink: 0;
        }
        .mjt-apw-row-leading[data-tone='error'] {
            background: var(--mj-status-error-bg);
            color: var(--mj-status-error-text);
        }
        .mjt-apw-row-leading[data-tone='warning'] {
            background: var(--mj-status-warning-bg);
            color: var(--mj-status-warning-text);
        }
        .mjt-apw-row-leading[data-tone='info'] {
            background: var(--mj-status-info-bg);
            color: var(--mj-status-info-text);
        }
        .mjt-apw-row-main {
            flex: 1 1 auto;
            min-width: 0;
            display: flex;
            flex-direction: column;
            gap: 4px;
        }
        .mjt-apw-title-line {
            display: flex;
            align-items: center;
            gap: 6px;
            min-width: 0;
        }
        .mjt-apw-item-btn {
            flex: 1 1 auto;
            min-width: 0;
        }
        .mjt-apw-meta {
            display: flex;
            align-items: center;
            gap: 10px;
            flex-wrap: wrap;
        }
        .mjt-apw-meta-chip {
            display: inline-flex;
            align-items: center;
            gap: 4px;
            font-size: var(--mj-text-xs, 11.5px);
            color: var(--mj-text-muted);
            white-space: nowrap;
        }
        .mjt-apw-meta-chip.is-overdue {
            color: var(--mj-status-error-text);
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-apw-meta-chip.is-today {
            color: var(--mj-status-warning-text);
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-apw-actions {
            display: flex;
            align-items: center;
            gap: 6px;
            flex-shrink: 0;
        }
        @container mjt-widget (max-width: 420px) {
            .mjt-apw-row {
                flex-direction: column;
                align-items: stretch;
            }
            .mjt-apw-actions {
                justify-content: flex-start;
                flex-wrap: wrap;
            }
        }
        `,
    ],
})
export class TaskApprovalsWaitingWidgetComponent
    extends TaskDashboardWidgetBase
    implements OnInit, OnChanges, OnDestroy
{
    /** P13 widget metadata exposed statically for registry discovery. */
    public static readonly WidgetMetadata: TaskDashboardWidgetMetadata = TASK_APPROVALS_WAITING_WIDGET_METADATA;
    public static readonly WidgetDiscoveryMetadata: TaskDashboardWidgetMetadata =
        TASK_APPROVALS_WAITING_WIDGET_METADATA;

    /** Host surface where this widget is mounted (`home`, `dashboard`, `tray`, `desktop-widget`, `companion`). */
    @Input() SurfaceKind: TaskWidgetSurfaceKind = 'home';
    /** Layout size class assigned by the host (`compact`, `sm`, `md`, `lg`, `wide`, `tall`). */
    @Input() SizeClass: TaskWidgetSizeClass = 'md';
    /** Stable host placement identifier. */
    @Input() PlacementId = '';
    /** Optional typed host environment context. */
    @Input() HostContext: TaskWidgetHostContext | null = null;
    /** Explicit compact density toggle. */
    @Input() Compact = false;
    /** Disables interactive Approve/Reject/Open buttons when true. */
    @Input() ReadOnly = false;
    /** Header title rendered above the approval list. */
    @Input() Title = TASK_APPROVALS_WAITING_WIDGET_METADATA.title;
    /** Optional `BizAppsTasks.GetMyDay` query scoping parameters. */
    @Input() QueryInput: TasksGetMyDayInput = {};
    /** Optional max visible approval rows before truncation. */
    @Input() MaxVisibleItems: number | null = null;
    /** When true (default), subscribes and loads automatically on `ngOnInit()`. */
    @Input() AutoLoad = true;
    /** Optional externally supplied items (bypasses service data when non-null). */
    @Input() ApprovalsOverride: readonly TasksGetMyDayTaskItem[] | null = null;
    /** Optional loading state override for controlled test/preview hosts. */
    @Input() LoadingOverride: boolean | null = null;
    /** Optional error message override for controlled test/preview hosts. */
    @Input() ErrorOverride: string | null = null;
    /** Optional host resolver for requester/origin display names. */
    @Input() RequesterResolver: TaskApprovalRequesterResolver | null = null;
    /** Optional data service override (defaults to shared `TasksMyDayWidgetDataService`). */
    @Input() DataService: TasksMyDayWidgetDataService | null = null;

    /** Emitted when a user clicks an approval task to open its record. */
    @Output() recordOpenRequested = new EventEmitter<TaskWidgetRecordOpenEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** Emitted when a user triggers an upward `approve`, `reject`, or `open` action intent. */
    @Output() actionRequested = new EventEmitter<TaskWidgetActionEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    private readonly injectedDataService = TryInjectOptional(TasksMyDayWidgetDataService);
    private readonly cdr = TryInjectOptional(ChangeDetectorRef);
    private snapshotSub: Subscription | null = null;
    private latestSnapshot: TasksMyDayWidgetSnapshot | null = null;
    private initialized = false;

    public ngOnInit(): void {
        this.initialized = true;
        if (this.AutoLoad && this.ApprovalsOverride === null) {
            this.bindToDataService(true);
        }
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) {
            return;
        }
        if (changes['DataService'] || changes['QueryInput'] || changes['ApprovalsOverride']) {
            if (this.ApprovalsOverride === null && this.AutoLoad) {
                this.bindToDataService(true);
            } else if (this.ApprovalsOverride !== null) {
                this.teardownSubscription();
            }
            this.cdr?.markForCheck();
        }
    }

    public ngOnDestroy(): void {
        this.teardownSubscription();
    }

    /** Resolved `TasksMyDayWidgetDataService` shared with sibling My Day widgets. */
    public get EffectiveDataService(): TasksMyDayWidgetDataService {
        return this.DataService ?? this.injectedDataService ?? TasksMyDayWidgetDataService.Instance;
    }

    /** True when compact density mode applies (explicit, small size, or tray/desktop-widget surface). */
    public get IsCompactMode(): boolean {
        return IsCompactTaskWidgetSurface(
            this.SurfaceKind,
            this.SizeClass,
            this.Compact,
            this.HostContext,
        );
    }

    /** True when interactive approval controls should be hidden. */
    public get EffectiveReadOnly(): boolean {
        return this.ReadOnly || Boolean(this.HostContext?.isReadOnly);
    }

    /** Current loading indicator. */
    public get IsLoading(): boolean {
        if (this.LoadingOverride !== null) {
            return this.LoadingOverride;
        }
        return Boolean(this.latestSnapshot?.loading);
    }

    /** Current error message, if any. */
    public get ErrorMessage(): string | null {
        if (this.ErrorOverride !== null) {
            return this.ErrorOverride || null;
        }
        return this.latestSnapshot?.error ?? null;
    }

    /** All approval items resolved from `ApprovalsOverride` or the shared My Day snapshot. */
    public get AllItems(): readonly TasksGetMyDayTaskItem[] {
        if (this.ApprovalsOverride !== null) {
            return this.ApprovalsOverride;
        }
        return this.latestSnapshot?.data?.ApprovalsWaitingOnMe ?? [];
    }

    /** Pre-truncation count (prefers server `UrgencyCounts.PendingApprovals` when available). */
    public get TotalCount(): number {
        if (this.ApprovalsOverride !== null) {
            return this.ApprovalsOverride.length;
        }
        const serverCount = this.latestSnapshot?.data?.UrgencyCounts?.PendingApprovals;
        return typeof serverCount === 'number' ? serverCount : this.AllItems.length;
    }

    /** Items visible after applying optional `MaxVisibleItems` cap. */
    public get VisibleItems(): readonly TasksGetMyDayTaskItem[] {
        const items = this.AllItems;
        if (typeof this.MaxVisibleItems === 'number' && this.MaxVisibleItems >= 0) {
            return items.slice(0, this.MaxVisibleItems);
        }
        return items;
    }

    /** True when at least one approval item is available to render. */
    public get HasVisibleItems(): boolean {
        return this.VisibleItems.length > 0;
    }

    /** Current reactive snapshot received from the shared data service. */
    public get Snapshot(): TasksMyDayWidgetSnapshot | null {
        return this.latestSnapshot;
    }

    /**
     * Triggers a refresh on the shared {@link TasksMyDayWidgetDataService}.
     * Defaults to `force = true` so user refresh clicks bypass the TTL cache.
     */
    public override async refresh(force = true): Promise<void> {
        if (this.ApprovalsOverride !== null) {
            return;
        }
        const snap = await this.EffectiveDataService.refresh(force, this.QueryInput);
        this.latestSnapshot = snap;
        this.cdr?.markForCheck();
    }

    /** Resolves requester/context label for an approval row. */
    public getRequesterLabel(item: TasksGetMyDayTaskItem): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const custom = this.RequesterResolver?.(item)?.trim();
        if (custom) {
            return custom;
        }
        const parts: string[] = [];
        if (item.Organization) {
            parts.push(item.Organization);
        }
        if (item.Category) {
            parts.push(item.Category);
        }
        if (parts.length > 0) {
            return parts.join(' · ');
        }
        return item.Type || 'Approval';
    }

    /** Computes due-date label and overdue/today flags for an approval row. */
    public getDueDisplay(item: TasksGetMyDayTaskItem): TaskWidgetDueDisplay {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return FormatTaskWidgetDueLabel(item.DueAt);
    }

    /** Maps task priority to a semantic `--mj-*` pill class. */
    public getPriorityPillClass(priority: TasksGetMyDayTaskItem['Priority']): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return GetTaskPriorityPillClass(priority);
    }

    /** Maps task priority to a built-in `<mj-badge>` primitive tone. */
    public getPriorityBadgeTone(priority: TasksGetMyDayTaskItem['Priority']): TaskWidgetPrimitiveTone {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return GetTaskPriorityBadgeTone(priority);
    }

    /** Resolves semantic leading indicator tone for an approval row. */
    public getLeadingTone(item: TasksGetMyDayTaskItem, due: TaskWidgetDueDisplay): TaskWidgetPrimitiveTone {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (due.isOverdue) {
            return 'error';
        }
        if (due.isDueToday || (item.PredictedSLARiskBand && item.PredictedSLARiskBand !== 'Low')) {
            return 'warning';
        }
        return 'info';
    }

    /** Emits a typed `recordOpenRequested` intent for an approval item. */
    public emitOpenRecord(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        item: TasksGetMyDayTaskItem,
        openMode: TaskWidgetOpenMode = 'default',
    ): void {
        this.recordOpenRequested.emit(BuildTaskRecordOpenEvent(item, openMode));
    }

    /** Emits a typed `actionRequested` (`action: 'approve'`) intent. */
    public emitApprove(item: TasksGetMyDayTaskItem, event?: Event): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        event?.stopPropagation();
        if (this.EffectiveReadOnly) return;
        this.actionRequested.emit(BuildTaskApproveActionEvent(item, null));
    }

    /** Emits a typed `actionRequested` (`action: 'reject'`) intent. */
    public emitReject(item: TasksGetMyDayTaskItem, event?: Event): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        event?.stopPropagation();
        if (this.EffectiveReadOnly) return;
        this.actionRequested.emit(BuildTaskRejectActionEvent(item, null));
    }

    /** Emits a typed `actionRequested` (`action: 'open'`) intent. */
    public emitOpenAction(item: TasksGetMyDayTaskItem, event?: Event): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        event?.stopPropagation();
        this.actionRequested.emit(BuildTaskOpenActionEvent(item));
    }

    private bindToDataService(triggerLoad: boolean): void {
        this.teardownSubscription();
        const svc = this.EffectiveDataService;
        this.snapshotSub = svc.observe(this.QueryInput, { autoLoad: triggerLoad }).subscribe((snap) => {
            this.latestSnapshot = snap;
            this.cdr?.markForCheck();
        });
    }

    private teardownSubscription(): void {
        if (this.snapshotSub) {
            this.snapshotSub.unsubscribe();
            this.snapshotSub = null;
        }
    }
}
