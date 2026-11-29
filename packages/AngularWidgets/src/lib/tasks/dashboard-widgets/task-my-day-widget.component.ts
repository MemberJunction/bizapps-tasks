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
import type {
    TasksGetMyDayInput,
    TasksGetMyDayOutput,
    TasksGetMyDayTaskItem,
} from '@mj-biz-apps/tasks-core';
import { TASKS_WIDGET_TOKENS_CSS } from '../task-tokens';
import {
    BuildTaskOpenActionEvent,
    BuildTaskRecordOpenEvent,
    FormatTaskWidgetDueLabel,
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
    type TaskWidgetRecordOpenEvent,
    type TaskWidgetSizeClass,
    type TaskWidgetSurfaceKind,
} from './task-widget-contract';
import {
    TasksMyDayWidgetDataService,
    type TasksMyDayWidgetSnapshot,
} from './tasks-my-day-widget-data.service';

/** Registered ClassFactory key for {@link TaskMyDayWidgetComponent}. */
export const TASK_MY_DAY_WIDGET_KEY = 'BizAppsTasks.MyDayWidget';

/** P13 discovery metadata for the "My day" dashboard widget. */
export const TASK_MY_DAY_WIDGET_METADATA: TaskDashboardWidgetMetadata = {
    widgetId: TASK_MY_DAY_WIDGET_KEY,
    name: 'MyDay',
    title: 'My day',
    description: 'Grouped Overdue, Due today, and Upcoming personal task buckets with priority badges.',
    icon: 'fa-solid fa-sun',
    kind: 'compiled-angular',
    compiledWidgetClassName: TASK_MY_DAY_WIDGET_KEY,
    supportedSurfaces: ['home', 'dashboard', 'tray', 'desktop-widget', 'companion'],
    defaultSizeClass: 'md',
    defaultColSpan: 6,
    defaultRowSpan: 5,
};

/** Canonical bucket identifiers rendered by {@link TaskMyDayWidgetComponent}. */
export type TaskMyDayBucketKey = 'overdue' | 'dueToday' | 'upcoming';

/** Grouped bucket view model rendered by {@link TaskMyDayWidgetComponent}. */
export interface TaskMyDayBucketViewModel {
    readonly key: TaskMyDayBucketKey;
    readonly label: string;
    readonly tone: 'error' | 'warning' | 'info';
    readonly count: number;
    readonly items: readonly TasksGetMyDayTaskItem[];
    readonly collapsed: boolean;
}

/**
 * L1/L2 "My day" widget backed by {@link TasksMyDayWidgetDataService}.
 *
 * Groups the caller's active tasks from `BizAppsTasks.GetMyDay` into **Overdue**,
 * **Due today**, and **Upcoming** buckets with server-aligned counts, priority badges,
 * compact tray/desktop-widget adaptation, loading/empty/error states, `refresh()`,
 * and typed upward `recordOpenRequested` / `actionRequested` intents.
 */
@RegisterClass(TaskDashboardWidgetBase, TASK_MY_DAY_WIDGET_KEY, 0, false, false, {
    widgetDiscovery: TASK_MY_DAY_WIDGET_METADATA,
})
@Component({
    selector: 'mjt-my-day-widget',
    standalone: true,
    imports: [MJButtonDirective],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <section
            class="mjt-dw-shell mjt-mdw-shell"
            [class.is-compact]="IsCompactMode"
            [attr.data-surface]="SurfaceKind"
            [attr.data-size]="SizeClass"
            [attr.aria-label]="Title"
            [attr.aria-busy]="IsLoading">
            <header class="mjt-dw-header">
                <div class="mjt-dw-title-wrap">
                    <i class="fa-solid fa-sun mjt-dw-title-icon" aria-hidden="true"></i>
                    <h3 class="mjt-dw-title">{{ Title }}</h3>
                    <span
                        class="mjt-pill mjt-mono"
                        [class]="TotalBucketCount > 0 ? 'mjt-pill--brand' : 'mjt-pill--neutral'">
                        {{ TotalBucketCount }}
                    </span>
                </div>
                <div class="mjt-dw-header-actions">
                    <button
                        type="button"
                        class="mjt-dw-refresh-btn"
                        [disabled]="IsLoading"
                        [attr.aria-label]="'Refresh ' + Title"
                        title="Refresh My day"
                        (click)="refresh(true)">
                        <i class="fa-solid fa-arrows-rotate" [class.fa-spin]="IsLoading" aria-hidden="true"></i>
                    </button>
                </div>
            </header>

            @if (ErrorMessage && !HasAnyItems) {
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
            } @else if (IsLoading && !HasAnyItems) {
                <div class="mjt-dw-skeleton-list" role="status" aria-label="Loading My day tasks">
                    <div class="mjt-dw-skeleton-row"></div>
                    <div class="mjt-dw-skeleton-row"></div>
                    @if (!IsCompactMode) {
                        <div class="mjt-dw-skeleton-row"></div>
                    }
                </div>
            } @else if (!HasAnyItems) {
                <div class="mjt-dw-empty" role="status">
                    <i class="fa-regular fa-sun mjt-mdw-empty-icon" aria-hidden="true"></i>
                    <p class="mjt-dw-empty-title">Your day is clear</p>
                    @if (!IsCompactMode) {
                        <span>No overdue, due today, or upcoming tasks in this window.</span>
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

                <div class="mjt-mdw-summary" aria-label="Bucket counts">
                    @for (bucket of Buckets; track bucket.key) {
                        <span class="mjt-pill mjt-mono" [class]="getBucketPillClass(bucket)">
                            {{ bucket.label }}: {{ bucket.count }}
                        </span>
                    }
                </div>

                <div class="mjt-mdw-buckets">
                    @for (bucket of VisibleBuckets; track bucket.key) {
                        <section class="mjt-mdw-bucket" [attr.data-bucket]="bucket.key">
                            <button
                                type="button"
                                class="mjt-mdw-bucket-header"
                                [attr.aria-expanded]="!bucket.collapsed"
                                (click)="toggleBucket(bucket.key)">
                                <span class="mjt-mdw-bucket-left">
                                    <i
                                        class="fa-solid"
                                        [class]="bucket.collapsed ? 'fa-chevron-right' : 'fa-chevron-down'"
                                        aria-hidden="true"></i>
                                    <span class="mjt-mdw-bucket-title">{{ bucket.label }}</span>
                                </span>
                                <span class="mjt-pill mjt-mono" [class]="getBucketPillClass(bucket)">
                                    {{ bucket.count }}
                                </span>
                            </button>

                            @if (!bucket.collapsed) {
                                <ul class="mjt-mdw-list" role="list">
                                    @for (item of bucket.items; track item.ID) {
                                        @let due = getDueDisplay(item);
                                        <li class="mjt-mdw-row" [class.is-compact]="IsCompactMode">
                                            <div class="mjt-mdw-row-main">
                                                <div class="mjt-mdw-title-line">
                                                    <button
                                                        type="button"
                                                        class="mjt-dw-item-link mjt-mdw-item-btn"
                                                        (click)="emitOpenRecord(item)">
                                                        <span class="mjt-dw-item-name">{{ item.Name }}</span>
                                                    </button>
                                                    @if (item.Priority) {
                                                        <span class="mjt-pill" [class]="getPriorityPillClass(item.Priority)">
                                                            {{ item.Priority }}
                                                        </span>
                                                    }
                                                </div>

                                                <div class="mjt-mdw-meta">
                                                    <span
                                                        class="mjt-mdw-meta-chip"
                                                        [class.is-overdue]="due.isOverdue"
                                                        [class.is-today]="due.isDueToday">
                                                        <i class="fa-regular fa-calendar" aria-hidden="true"></i>
                                                        <span>{{ due.label }}</span>
                                                    </span>
                                                    @if (!IsCompactMode && item.Type) {
                                                        <span class="mjt-mdw-meta-chip">
                                                            <span>{{ item.Type }}</span>
                                                        </span>
                                                    }
                                                    @if (!IsCompactMode && item.Organization) {
                                                        <span class="mjt-mdw-meta-chip">
                                                            <i class="fa-regular fa-building" aria-hidden="true"></i>
                                                            <span>{{ item.Organization }}</span>
                                                        </span>
                                                    }
                                                    @if (item.Status === 'Blocked') {
                                                        <span class="mjt-pill mjt-pill--warning">Blocked</span>
                                                    }
                                                </div>
                                            </div>

                                            <button
                                                type="button"
                                                class="mjt-dw-icon-btn"
                                                [attr.aria-label]="'Open ' + item.Name"
                                                title="Open task"
                                                (click)="emitOpenAction(item, $event)">
                                                <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i>
                                            </button>
                                        </li>
                                    }
                                </ul>
                            }
                        </section>
                    }
                </div>
            }
        </section>
    `,
    styles: [
        TASKS_WIDGET_TOKENS_CSS,
        TASK_DASHBOARD_WIDGET_BASE_CSS,
        `
        .mjt-mdw-empty-icon {
            font-size: 20px;
            color: var(--mj-brand-primary);
        }
        .mjt-mdw-summary {
            display: flex;
            align-items: center;
            gap: 6px;
            flex-wrap: wrap;
        }
        .mjt-mdw-buckets {
            display: flex;
            flex-direction: column;
            gap: 10px;
        }
        .mjt-dw-shell.is-compact .mjt-mdw-buckets {
            gap: 8px;
        }
        .mjt-mdw-bucket {
            display: flex;
            flex-direction: column;
            gap: 6px;
        }
        .mjt-mdw-bucket-header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
            padding: 4px 6px;
            border: none;
            border-radius: var(--mj-radius-sm, 4px);
            background: var(--mj-bg-surface-sunken);
            color: var(--mj-text-secondary);
            font-family: inherit;
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-semibold, 600);
            cursor: pointer;
            text-align: left;
        }
        .mjt-mdw-bucket-header:hover {
            background: var(--mj-bg-surface-hover);
            color: var(--mj-text-primary);
        }
        .mjt-mdw-bucket-header:focus-visible {
            outline: 2px solid var(--mj-border-focus, var(--mj-brand-primary));
            outline-offset: 2px;
        }
        .mjt-mdw-bucket-left {
            display: inline-flex;
            align-items: center;
            gap: 6px;
        }
        .mjt-mdw-bucket-title {
            letter-spacing: 0.01em;
        }
        .mjt-mdw-list {
            list-style: none;
            margin: 0;
            padding: 0;
            display: flex;
            flex-direction: column;
            gap: 6px;
        }
        .mjt-mdw-row {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
            padding: 8px 10px;
            border-radius: var(--mj-radius-md, 8px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            transition: border-color 140ms ease, background 140ms ease;
        }
        .mjt-mdw-row:hover {
            border-color: var(--mj-brand-primary);
            background: var(--mj-bg-surface-hover);
        }
        .mjt-mdw-row.is-compact {
            padding: 6px 8px;
        }
        .mjt-mdw-row-main {
            flex: 1 1 auto;
            min-width: 0;
            display: flex;
            flex-direction: column;
            gap: 3px;
        }
        .mjt-mdw-title-line {
            display: flex;
            align-items: center;
            gap: 6px;
            min-width: 0;
        }
        .mjt-mdw-item-btn {
            flex: 1 1 auto;
            min-width: 0;
        }
        .mjt-mdw-meta {
            display: flex;
            align-items: center;
            gap: 8px;
            flex-wrap: wrap;
        }
        .mjt-mdw-meta-chip {
            display: inline-flex;
            align-items: center;
            gap: 4px;
            font-size: var(--mj-text-xs, 11.5px);
            color: var(--mj-text-muted);
            white-space: nowrap;
        }
        .mjt-mdw-meta-chip.is-overdue {
            color: var(--mj-status-error-text);
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-mdw-meta-chip.is-today {
            color: var(--mj-status-warning-text);
            font-weight: var(--mj-font-semibold, 600);
        }
        @container mjt-widget (max-width: 340px) {
            .mjt-mdw-meta {
                gap: 6px;
            }
        }
        `,
    ],
})
export class TaskMyDayWidgetComponent
    extends TaskDashboardWidgetBase
    implements OnInit, OnChanges, OnDestroy
{
    /** P13 widget metadata exposed statically for registry discovery. */
    public static readonly WidgetMetadata: TaskDashboardWidgetMetadata = TASK_MY_DAY_WIDGET_METADATA;
    public static readonly WidgetDiscoveryMetadata: TaskDashboardWidgetMetadata =
        TASK_MY_DAY_WIDGET_METADATA;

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
    /** Disables mutation-style controls when true. */
    @Input() ReadOnly = false;
    /** Header title rendered above the My day buckets. */
    @Input() Title = TASK_MY_DAY_WIDGET_METADATA.title;
    /** Optional `BizAppsTasks.GetMyDay` query scoping parameters. */
    @Input() QueryInput: TasksGetMyDayInput = {};
    /** Optional per-bucket item cap applied in addition to server `MaxItems`. */
    @Input() MaxItemsPerBucket: number | null = null;
    /** When true (default), subscribes and loads automatically on `ngOnInit()`. */
    @Input() AutoLoad = true;
    /** Optional externally supplied briefing payload (bypasses service data when non-null). */
    @Input() DataOverride: TasksGetMyDayOutput | null = null;
    /** Optional loading state override for controlled test/preview hosts. */
    @Input() LoadingOverride: boolean | null = null;
    /** Optional error message override for controlled test/preview hosts. */
    @Input() ErrorOverride: string | null = null;
    /** Optional data service override (defaults to shared `TasksMyDayWidgetDataService`). */
    @Input() DataService: TasksMyDayWidgetDataService | null = null;

    /** Emitted when a user clicks a task to open its record in the host shell. */
    @Output() recordOpenRequested = new EventEmitter<TaskWidgetRecordOpenEvent>();
    /** Emitted when a user triggers an upward action intent (`open`, etc.). */
    @Output() actionRequested = new EventEmitter<TaskWidgetActionEvent>();

    private readonly injectedDataService = TryInjectOptional(TasksMyDayWidgetDataService);
    private readonly cdr = TryInjectOptional(ChangeDetectorRef);
    private readonly collapsedBuckets = new Set<TaskMyDayBucketKey>();
    private snapshotSub: Subscription | null = null;
    private latestSnapshot: TasksMyDayWidgetSnapshot | null = null;
    private initialized = false;

    public ngOnInit(): void {
        this.initialized = true;
        if (this.AutoLoad && this.DataOverride === null) {
            this.bindToDataService(true);
        }
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) {
            return;
        }
        if (changes['DataService'] || changes['QueryInput'] || changes['DataOverride']) {
            if (this.DataOverride === null && this.AutoLoad) {
                this.bindToDataService(true);
            } else if (this.DataOverride !== null) {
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

    /** Effective `TasksGetMyDayOutput` from `DataOverride` or shared service snapshot. */
    public get EffectiveData(): TasksGetMyDayOutput | null {
        return this.DataOverride ?? this.latestSnapshot?.data ?? null;
    }

    /** Current reactive snapshot received from the shared data service. */
    public get Snapshot(): TasksMyDayWidgetSnapshot | null {
        return this.latestSnapshot;
    }

    /** All three canonical My Day buckets (`Overdue`, `Due today`, `Upcoming`) with counts. */
    public get Buckets(): readonly TaskMyDayBucketViewModel[] {
        const data = this.EffectiveData;
        if (!data) {
            return [
                {
                    key: 'overdue',
                    label: 'Overdue',
                    tone: 'error',
                    count: 0,
                    items: [],
                    collapsed: this.collapsedBuckets.has('overdue'),
                },
                {
                    key: 'dueToday',
                    label: 'Due today',
                    tone: 'warning',
                    count: 0,
                    items: [],
                    collapsed: this.collapsedBuckets.has('dueToday'),
                },
                {
                    key: 'upcoming',
                    label: 'Upcoming',
                    tone: 'info',
                    count: 0,
                    items: [],
                    collapsed: this.collapsedBuckets.has('upcoming'),
                },
            ];
        }

        const overdueItems = this.capBucketItems(data.Overdue);
        const dueTodayItems = this.capBucketItems(data.DueToday);
        const upcomingItems = this.capBucketItems(data.Upcoming);

        return [
            {
                key: 'overdue',
                label: 'Overdue',
                tone: 'error',
                count: data.UrgencyCounts?.Overdue ?? data.Overdue.length,
                items: overdueItems,
                collapsed: this.collapsedBuckets.has('overdue'),
            },
            {
                key: 'dueToday',
                label: 'Due today',
                tone: 'warning',
                count: data.UrgencyCounts?.DueToday ?? data.DueToday.length,
                items: dueTodayItems,
                collapsed: this.collapsedBuckets.has('dueToday'),
            },
            {
                key: 'upcoming',
                label: 'Upcoming',
                tone: 'info',
                count: data.UrgencyCounts?.Upcoming ?? data.Upcoming.length,
                items: upcomingItems,
                collapsed: this.collapsedBuckets.has('upcoming'),
            },
        ];
    }

    /** Non-empty buckets rendered as collapsible task groups. */
    public get VisibleBuckets(): readonly TaskMyDayBucketViewModel[] {
        return this.Buckets.filter((b) => b.items.length > 0);
    }

    /** Combined pre-truncation count across `Overdue`, `Due today`, and `Upcoming`. */
    public get TotalBucketCount(): number {
        return this.Buckets.reduce((sum, bucket) => sum + bucket.count, 0);
    }

    /** True when at least one task item exists across the three My Day buckets. */
    public get HasAnyItems(): boolean {
        return this.VisibleBuckets.length > 0;
    }

    /**
     * Triggers a refresh on the shared {@link TasksMyDayWidgetDataService}.
     * Defaults to `force = true` so user refresh clicks bypass the TTL cache.
     */
    public override async refresh(force = true): Promise<void> {
        if (this.DataOverride !== null) {
            return;
        }
        const snap = await this.EffectiveDataService.refresh(force, this.QueryInput);
        this.latestSnapshot = snap;
        this.cdr?.markForCheck();
    }

    /** Toggles collapsed state for one of the My Day buckets. */
    public toggleBucket(key: TaskMyDayBucketKey): void {
        if (this.collapsedBuckets.has(key)) {
            this.collapsedBuckets.delete(key);
        } else {
            this.collapsedBuckets.add(key);
        }
        this.cdr?.markForCheck();
    }

    /** Maps bucket state to a semantic `--mj-*` pill modifier class. */
    public getBucketPillClass(bucket: TaskMyDayBucketViewModel): string {
        if (bucket.count === 0) {
            return 'mjt-pill--neutral';
        }
        switch (bucket.tone) {
            case 'error':
                return 'mjt-pill--error';
            case 'warning':
                return 'mjt-pill--warning';
            default:
                return 'mjt-pill--info';
        }
    }

    /** Maps task priority to a semantic `--mj-*` pill class. */
    public getPriorityPillClass(priority: TasksGetMyDayTaskItem['Priority']): string {
        return GetTaskPriorityPillClass(priority);
    }

    /** Computes due-date label and overdue/today flags for a task row. */
    public getDueDisplay(item: TasksGetMyDayTaskItem): TaskWidgetDueDisplay {
        return FormatTaskWidgetDueLabel(item.DueAt);
    }

    /** Emits a typed `recordOpenRequested` intent for a task item. */
    public emitOpenRecord(
        item: TasksGetMyDayTaskItem,
        openMode: TaskWidgetOpenMode = 'default',
    ): void {
        this.recordOpenRequested.emit(BuildTaskRecordOpenEvent(item, openMode));
    }

    /** Emits a typed `actionRequested` (`action: 'open'`) intent for a task item. */
    public emitOpenAction(item: TasksGetMyDayTaskItem, event?: Event): void {
        event?.stopPropagation();
        this.actionRequested.emit(BuildTaskOpenActionEvent(item));
    }

    private capBucketItems(items: readonly TasksGetMyDayTaskItem[]): readonly TasksGetMyDayTaskItem[] {
        if (typeof this.MaxItemsPerBucket === 'number' && this.MaxItemsPerBucket >= 0) {
            return items.slice(0, this.MaxItemsPerBucket);
        }
        return items;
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
