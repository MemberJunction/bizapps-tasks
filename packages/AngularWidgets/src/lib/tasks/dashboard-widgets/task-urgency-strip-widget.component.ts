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
    MJStatTileComponent,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
    MJSurfaceHeaderDirective,
} from '@memberjunction/ui-primitives-core/angular';
import type {
    TasksGetMyDayInput,
    TasksGetMyDayUrgencyCounts,
} from '@mj-biz-apps/tasks-core';
import { TASKS_WIDGET_TOKENS_CSS } from '../task-tokens';
import {
    IsCompactTaskWidgetSurface,
    TASK_DASHBOARD_WIDGET_BASE_CSS,
    TaskDashboardWidgetBase,
    TryInjectOptional,
    type TaskDashboardWidgetMetadata,
    type TaskWidgetHostContext,
    type TaskWidgetSizeClass,
    type TaskWidgetSurfaceKind,
} from './task-widget-contract';
import {
    TasksMyDayWidgetDataService,
    type TasksMyDayWidgetSnapshot,
} from './tasks-my-day-widget-data.service';

/** Registered ClassFactory key for {@link TaskUrgencyStripWidgetComponent}. */
export const TASK_URGENCY_STRIP_WIDGET_KEY = 'BizAppsTasks.UrgencyStripWidget';

/** P13 discovery metadata for the "Urgency strip" dashboard widget. */
export const TASK_URGENCY_STRIP_WIDGET_METADATA: TaskDashboardWidgetMetadata = {
    widgetId: TASK_URGENCY_STRIP_WIDGET_KEY,
    name: 'UrgencyStrip',
    title: 'Urgency strip',
    description: 'Clickable urgency summary pills for Overdue, Due today, Approvals waiting, Waiting on others, and Upcoming tasks.',
    icon: 'fa-solid fa-gauge-high',
    kind: 'compiled-angular',
    compiledWidgetClassName: TASK_URGENCY_STRIP_WIDGET_KEY,
    supportedSurfaces: ['home', 'dashboard', 'tray', 'desktop-widget', 'companion'],
    defaultSizeClass: 'wide',
    defaultColSpan: 12,
    defaultRowSpan: 1,
};

/** Canonical bucket keys surfaced as clickable urgency pills. */
export const TASK_URGENCY_STRIP_BUCKET_KEYS = [
    'Overdue',
    'DueToday',
    'ApprovalsWaiting',
    'WaitingOnOthers',
    'Upcoming',
] as const;

/** Urgency bucket identifier for {@link TaskUrgencyStripWidgetComponent}. */
export type TaskUrgencyStripBucketKey = (typeof TASK_URGENCY_STRIP_BUCKET_KEYS)[number];

/** Target Tasks view identifier emitted with navigation/filter intents. */
export type TaskUrgencyStripNavigationTarget = 'my-tasks' | 'approvals' | 'delegated';

/** Interaction mode when clicking an urgency pill (`'filter'` toggles active bucket; `'navigate'` emits route intent). */
export type TaskUrgencyStripClickMode = 'filter' | 'navigate';

/** Semantic visual tone applied to an urgency pill. */
export type TaskUrgencyStripPillTone = 'error' | 'warning' | 'brand' | 'neutral' | 'info';

/** Primitive tone axis values supported by `@memberjunction/ui-primitives-core/angular`. */
export type TaskUrgencyStripPrimitiveTone = 'neutral' | 'warning' | 'error' | 'info';

/** Primitive SVG icon slugs supported by `<mj-stat-tile>` / `<mj-icon>`. */
export type TaskUrgencyStripPrimitiveIcon =
    | 'alert-triangle'
    | 'activity'
    | 'check'
    | 'user'
    | 'chart-line';

/** Rendered view model for each of the five urgency pills. */
export interface TaskUrgencyStripPillViewModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly key: TaskUrgencyStripBucketKey;
    readonly label: string;
    readonly compactLabel: string;
    readonly icon: string;
    readonly tone: TaskUrgencyStripPillTone;
    readonly count: number;
    readonly active: boolean;
    readonly targetView: TaskUrgencyStripNavigationTarget;
    readonly deepLink: string;
}

/** Upward filter intent emitted when clicking an urgency pill in filter mode. */
export interface TaskUrgencyStripFilterActionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly action: 'filter';
    readonly bucket: TaskUrgencyStripBucketKey;
    readonly activeBucket: TaskUrgencyStripBucketKey | null;
    readonly count: number;
    readonly targetView: TaskUrgencyStripNavigationTarget;
    readonly deepLink: string;
    readonly queryInput: TasksGetMyDayInput;
}

/** Upward navigation intent emitted when clicking an urgency pill in navigation mode. */
export interface TaskUrgencyStripNavigateActionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly action: 'navigate';
    readonly bucket: TaskUrgencyStripBucketKey;
    readonly activeBucket: TaskUrgencyStripBucketKey | null;
    readonly count: number;
    readonly targetView: TaskUrgencyStripNavigationTarget;
    readonly deepLink: string;
    readonly queryInput: TasksGetMyDayInput;
}

/** Discriminated union of upward action intents emitted by {@link TaskUrgencyStripWidgetComponent}. */
export type TaskUrgencyStripActionEvent =
    | TaskUrgencyStripFilterActionEvent
    | TaskUrgencyStripNavigateActionEvent;

interface UrgencyPillDefinition {
    readonly key: TaskUrgencyStripBucketKey;
    readonly label: string;
    readonly compactLabel: string;
    readonly icon: string;
    readonly tone: TaskUrgencyStripPillTone;
    readonly targetView: TaskUrgencyStripNavigationTarget;
    readonly deepLink: string;
    readonly readCount: (counts: TasksGetMyDayUrgencyCounts) => number;
}

const EMPTY_URGENCY_COUNTS: TasksGetMyDayUrgencyCounts = {
    Overdue: 0,
    DueToday: 0,
    Upcoming: 0,
    Blocked: 0,
    WaitingOnOthers: 0,
    PendingApprovals: 0,
    SlaAtRisk: 0,
};

const URGENCY_PILL_DEFINITIONS: readonly UrgencyPillDefinition[] = [
    {
        key: 'Overdue',
        label: 'Overdue',
        compactLabel: 'Overdue',
        icon: 'fa-solid fa-clock',
        tone: 'error',
        targetView: 'my-tasks',
        deepLink: '/resource/app/Tasks/MyTasks?bucket=overdue',
        readCount: (c) => c.Overdue,
    },
    {
        key: 'DueToday',
        label: 'Due today',
        compactLabel: 'Today',
        icon: 'fa-regular fa-calendar-check',
        tone: 'warning',
        targetView: 'my-tasks',
        deepLink: '/resource/app/Tasks/MyTasks?bucket=due-today',
        readCount: (c) => c.DueToday,
    },
    {
        key: 'ApprovalsWaiting',
        label: 'Approvals waiting',
        compactLabel: 'Approvals',
        icon: 'fa-solid fa-stamp',
        tone: 'brand',
        targetView: 'approvals',
        deepLink: '/resource/app/Tasks/Approvals',
        readCount: (c) => c.PendingApprovals,
    },
    {
        key: 'WaitingOnOthers',
        label: 'Waiting on others',
        compactLabel: 'Waiting',
        icon: 'fa-solid fa-hourglass-half',
        tone: 'neutral',
        targetView: 'delegated',
        deepLink: '/resource/app/Tasks/MyTasks?bucket=waiting-on-others',
        readCount: (c) => c.WaitingOnOthers,
    },
    {
        key: 'Upcoming',
        label: 'Upcoming',
        compactLabel: 'Upcoming',
        icon: 'fa-regular fa-calendar',
        tone: 'info',
        targetView: 'my-tasks',
        deepLink: '/resource/app/Tasks/MyTasks?bucket=upcoming',
        readCount: (c) => c.Upcoming,
    },
];

/**
 * L1/L2 "Urgency strip" widget backed by {@link TasksMyDayWidgetDataService}.
 *
 * Renders all five `UrgencyCounts` pills (`Overdue`, `DueToday`, `ApprovalsWaiting`,
 * `WaitingOnOthers`, `Upcoming`), emits typed `'filter'` or `'navigate'` `actionRequested`
 * intents on click, adapts to compact/tray/desktop-widget surfaces, implements `refresh()`,
 * and registers with `ClassFactory` via `@RegisterClass`.
 */
@RegisterClass(TaskDashboardWidgetBase, TASK_URGENCY_STRIP_WIDGET_KEY, 0, false, false, {
    widgetDiscovery: TASK_URGENCY_STRIP_WIDGET_METADATA,
})
@Component({
    selector: 'mjt-urgency-strip-widget',
    standalone: true,
    imports: [
        MJButtonDirective,
        MJSurfaceComponent,
        MJSurfaceHeaderDirective,
        MJSurfaceBodyDirective,
        MJStatTileComponent,
        MJBadgeComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-surface
            class="mjt-dw-shell mjt-usw-shell"
            Level="base"
            Elevation="none"
            [Padding]="IsCompactMode ? 'sm' : 'md'"
            [Radius]="IsCompactMode ? 'md' : 'lg'"
            [class.is-compact]="IsCompactMode"
            [attr.data-compact]="IsCompactMode ? 'true' : null"
            [attr.data-surface]="SurfaceKind"
            [attr.data-size]="SizeClass"
            [attr.aria-label]="Title"
            [attr.aria-busy]="IsLoading">
            <header mjSurfaceHeader class="mjt-dw-header">
                <div class="mjt-dw-title-wrap">
                    <i class="fa-solid fa-gauge-high mjt-dw-title-icon" aria-hidden="true"></i>
                    <h3 class="mjt-dw-title">{{ Title }}</h3>
                    <mj-badge
                        class="mjt-mono"
                        [Tone]="TotalCount > 0 ? 'info' : 'neutral'"
                        Variant="subtle"
                        [Size]="IsCompactMode ? 'xs' : 'sm'"
                        [Pill]="true"
                        [AriaLabel]="'Total urgency items: ' + TotalCount">
                        {{ TotalCount }}
                    </mj-badge>
                </div>
                <div class="mjt-dw-header-actions">
                    @if (ActiveBucket && ClickMode === 'filter') {
                        <button
                            type="button"
                            class="mjt-dw-icon-btn mjt-usw-clear-btn"
                            aria-label="Clear urgency filter"
                            (click)="clearFilter()">
                            <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                            @if (!IsCompactMode) {
                                <span>Clear</span>
                            }
                        </button>
                    }
                    <button
                        type="button"
                        class="mjt-dw-refresh-btn"
                        [disabled]="IsLoading"
                        [attr.aria-label]="'Refresh ' + Title"
                        title="Refresh urgency counts"
                        (click)="refresh(true)">
                        <i class="fa-solid fa-arrows-rotate" [class.fa-spin]="IsLoading" aria-hidden="true"></i>
                    </button>
                </div>
            </header>

            <div mjSurfaceBody class="mjt-usw-body">
                @if (ErrorMessage && !HasResolvedData) {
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
                } @else if (IsLoading && !HasResolvedData) {
                    <div class="mjt-usw-skeleton" role="status" aria-label="Loading urgency counts">
                        @for (slot of [1, 2, 3, 4, 5]; track slot) {
                            <span class="mjt-usw-skeleton-pill"></span>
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

                    <div
                        class="mjt-usw-tiles"
                        [class.is-compact]="IsCompactMode"
                        role="group"
                        aria-label="Task urgency counts">
                        @for (pill of Pills; track pill.key) {
                            <mj-stat-tile
                                class="mjt-usw-tile"
                                [class.is-active]="pill.active"
                                [class.is-zero]="pill.count === 0"
                                [attr.data-bucket]="pill.key"
                                [attr.data-tone]="getStatTileTone(pill)"
                                [attr.data-active]="pill.active ? 'true' : null"
                                [attr.data-zero]="pill.count === 0 ? 'true' : null"
                                [attr.data-compact]="IsCompactMode ? 'true' : null"
                                Level="elevated"
                                [Elevation]="IsCompactMode ? 'none' : 'sm'"
                                [Size]="IsCompactMode ? 'xs' : 'sm'"
                                [Tone]="getStatTileTone(pill)"
                                [IconName]="getStatTileIcon(pill)"
                                [IconTone]="getStatTileTone(pill)"
                                [Label]="IsCompactMode ? pill.compactLabel : pill.label"
                                [Value]="pill.count"
                                [BadgeText]="getStatTileBadgeText(pill)"
                                [BadgeTone]="getStatTileTone(pill)"
                                BadgeVariant="subtle"
                                [Interactive]="!ReadOnly"
                                [Selected]="pill.active"
                                [Disabled]="ReadOnly"
                                [AriaLabel]="pill.label + ': ' + pill.count"
                                (click)="!ReadOnly && onPillClick(pill.key, $event)"
                                (keydown.enter)="!ReadOnly && onTileKeyActivate(pill.key, $event)"
                                (keyup.space)="!ReadOnly && onTileKeyActivate(pill.key, $event)" />
                        }
                    </div>
                }
            </div>
        </mj-surface>
    `,
    styles: [
        TASKS_WIDGET_TOKENS_CSS,
        TASK_DASHBOARD_WIDGET_BASE_CSS,
        `
        .mjt-usw-shell button {
            -webkit-app-region: no-drag;
        }
        .mjt-usw-body {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }
        .mjt-usw-skeleton {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(112px, 1fr));
            gap: 8px;
        }
        .mjt-usw-skeleton-pill {
            height: 64px;
            border-radius: var(--mj-radius-md, 8px);
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-subtle, var(--mj-border-default));
        }
        [data-compact='true'] .mjt-usw-skeleton-pill {
            height: 48px;
        }
        .mjt-usw-tiles {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(128px, 1fr));
            gap: 8px;
        }
        .mjt-usw-tiles.is-compact {
            grid-template-columns: repeat(auto-fit, minmax(104px, 1fr));
            gap: 6px;
        }
        .mjt-usw-tile {
            min-width: 0;
            -webkit-app-region: no-drag;
        }
        .mjt-usw-tile[data-zero='true'] {
            opacity: 0.78;
        }
        @container mjt-widget (max-width: 420px) {
            .mjt-usw-tiles {
                grid-template-columns: repeat(2, minmax(0, 1fr));
                gap: 6px;
            }
        }
        `,
    ],
})
export class TaskUrgencyStripWidgetComponent
    extends TaskDashboardWidgetBase
    implements OnInit, OnChanges, OnDestroy
{
    /** P13 widget metadata exposed statically for registry discovery. */
    public static readonly WidgetMetadata: TaskDashboardWidgetMetadata = TASK_URGENCY_STRIP_WIDGET_METADATA;
    public static readonly WidgetDiscoveryMetadata: TaskDashboardWidgetMetadata =
        TASK_URGENCY_STRIP_WIDGET_METADATA;

    /** Host surface where this widget is mounted (`home`, `dashboard`, `tray`, `desktop-widget`, `companion`). */
    @Input() SurfaceKind: TaskWidgetSurfaceKind = 'home';
    /** Layout size class assigned by the host (`compact`, `sm`, `md`, `lg`, `wide`, `tall`). */
    @Input() SizeClass: TaskWidgetSizeClass = 'wide';
    /** Stable host placement identifier. */
    @Input() PlacementId = '';
    /** Optional typed host environment context. */
    @Input() HostContext: TaskWidgetHostContext | null = null;
    /** Explicit compact density toggle. */
    @Input() Compact = false;
    /** Disables interactive navigation/filter mutation if desired by read-only hosts. */
    @Input() ReadOnly = false;
    /** Header title rendered beside the refresh action. */
    @Input() Title = TASK_URGENCY_STRIP_WIDGET_METADATA.title;
    /** Optional `BizAppsTasks.GetMyDay` query scoping parameters. */
    @Input() QueryInput: TasksGetMyDayInput = {};
    /** When true (default), subscribes and loads automatically on `ngOnInit()`. */
    @Input() AutoLoad = true;
    /** Click intent mode (`'filter'` toggles active bucket; `'navigate'` emits navigation intent). */
    @Input() ClickMode: TaskUrgencyStripClickMode = 'filter';
    /** Currently active urgency filter bucket when operating in `'filter'` mode. */
    @Input() ActiveBucket: TaskUrgencyStripBucketKey | null = null;
    /** Optional externally supplied urgency counts (bypasses service data when non-null). */
    @Input() CountsOverride: Partial<TasksGetMyDayUrgencyCounts> | null = null;
    /** Optional loading state override for controlled test/preview hosts. */
    @Input() LoadingOverride: boolean | null = null;
    /** Optional error message override for controlled test/preview hosts. */
    @Input() ErrorOverride: string | null = null;
    /** Optional data service override (defaults to shared `TasksMyDayWidgetDataService`). */
    @Input() DataService: TasksMyDayWidgetDataService | null = null;

    /** Emitted when a user clicks an urgency pill (`'filter'` or `'navigate'`). */
    @Output() actionRequested = new EventEmitter<TaskUrgencyStripActionEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** Emitted whenever the active urgency filter bucket changes in filter mode. */
    @Output() filterChanged = new EventEmitter<TaskUrgencyStripBucketKey | null>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    private readonly injectedDataService = TryInjectOptional(TasksMyDayWidgetDataService);
    private readonly cdr = TryInjectOptional(ChangeDetectorRef);
    private snapshotSub: Subscription | null = null;
    private latestSnapshot: TasksMyDayWidgetSnapshot | null = null;
    private initialized = false;

    public ngOnInit(): void {
        this.initialized = true;
        if (this.AutoLoad && this.CountsOverride === null) {
            this.bindToDataService(true);
        }
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) {
            return;
        }
        if (changes['DataService'] || changes['QueryInput'] || changes['CountsOverride']) {
            if (this.CountsOverride === null && this.AutoLoad) {
                this.bindToDataService(true);
            } else if (this.CountsOverride !== null) {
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

    /** True once counts are supplied via `CountsOverride` or a resolved service payload. */
    public get HasResolvedData(): boolean {
        return this.CountsOverride !== null || Boolean(this.latestSnapshot?.data);
    }

    /** Effective urgency counts resolved from `CountsOverride` or the shared My Day snapshot. */
    public get EffectiveCounts(): TasksGetMyDayUrgencyCounts {
        if (this.CountsOverride !== null) {
            return {
                ...EMPTY_URGENCY_COUNTS,
                ...this.CountsOverride,
            };
        }
        return this.latestSnapshot?.data?.UrgencyCounts ?? EMPTY_URGENCY_COUNTS;
    }

    /** All five canonical urgency pills ordered for dashboard and compact tray display. */
    public get Pills(): readonly TaskUrgencyStripPillViewModel[] {
        const counts = this.EffectiveCounts;
        return URGENCY_PILL_DEFINITIONS.map((def) => ({
            key: def.key,
            label: def.label,
            compactLabel: def.compactLabel,
            icon: def.icon,
            tone: def.tone,
            count: def.readCount(counts),
            active: this.ActiveBucket === def.key,
            targetView: def.targetView,
            deepLink: def.deepLink,
        }));
    }

    /** Combined total across the five surfaced urgency buckets. */
    public get TotalCount(): number {
        return this.Pills.reduce((sum, pill) => sum + pill.count, 0);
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
        if (this.CountsOverride !== null) {
            return;
        }
        const snap = await this.EffectiveDataService.refresh(force, this.QueryInput);
        this.latestSnapshot = snap;
        this.cdr?.markForCheck();
    }

    /** Resolves semantic `--mj-*` pill styling class for a pill view model. */
    public getPillToneClass(pill: TaskUrgencyStripPillViewModel): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (pill.count === 0 && !pill.active) {
            return 'mjt-usw-pill--neutral';
        }
        switch (pill.tone) {
            case 'error':
                return 'mjt-usw-pill--error';
            case 'warning':
                return 'mjt-usw-pill--warning';
            case 'brand':
                return 'mjt-usw-pill--brand';
            case 'info':
                return 'mjt-usw-pill--info';
            default:
                return 'mjt-usw-pill--neutral';
        }
    }

    /** Maps an urgency pill view model to a built-in `@memberjunction/ui-primitives-core` tone. */
    public getStatTileTone(pill: TaskUrgencyStripPillViewModel): TaskUrgencyStripPrimitiveTone {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (pill.count === 0 && !pill.active) {
            return 'neutral';
        }
        switch (pill.tone) {
            case 'error':
                return 'error';
            case 'warning':
                return 'warning';
            case 'brand':
            case 'info':
                return 'info';
            default:
                return 'neutral';
        }
    }

    /** Maps an urgency bucket to its built-in `<mj-stat-tile>` SVG icon slug. */
    public getStatTileIcon(pill: TaskUrgencyStripPillViewModel): TaskUrgencyStripPrimitiveIcon {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        switch (pill.key) {
            case 'Overdue':
                return 'alert-triangle';
            case 'DueToday':
                return 'activity';
            case 'ApprovalsWaiting':
                return 'check';
            case 'WaitingOnOthers':
                return 'user';
            case 'Upcoming':
                return 'chart-line';
        }
    }

    /** Returns an optional `<mj-badge>` label displayed inside `<mj-stat-tile>` when active. */
    public getStatTileBadgeText(pill: TaskUrgencyStripPillViewModel): string | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return pill.active ? 'Active' : null;
    }

    /** Handles Enter/Space keyboard activation on `<mj-stat-tile>` without double-firing click handlers. */
    public onTileKeyActivate(bucket: TaskUrgencyStripBucketKey, event: Event): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        event.preventDefault();
        this.onPillClick(bucket, event);
    }

    /**
     * Handles clicking an urgency pill. Uses `'navigate'` intent when `ClickMode === 'navigate'`
     * or Ctrl/Cmd modifier key is held; otherwise toggles the active filter and emits `'filter'`.
     */
    public onPillClick(bucket: TaskUrgencyStripBucketKey, event?: Event): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        event?.stopPropagation();
        const hasMeta = Boolean(
            event &&
                'metaKey' in event &&
                (event as { readonly metaKey?: boolean }).metaKey,
        );
        const hasCtrl = Boolean(
            event &&
                'ctrlKey' in event &&
                (event as { readonly ctrlKey?: boolean }).ctrlKey,
        );
        if (this.ClickMode === 'navigate' || hasMeta || hasCtrl) {
            this.emitNavigateAction(bucket);
            return;
        }
        this.emitFilterToggle(bucket);
    }

    /** Toggles `ActiveBucket` and emits typed `'filter'` `actionRequested` + `filterChanged` intents. */
    public emitFilterToggle(bucket: TaskUrgencyStripBucketKey): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const pill = this.findPill(bucket);
        this.ActiveBucket = this.ActiveBucket === bucket ? null : bucket;
        this.filterChanged.emit(this.ActiveBucket);
        this.actionRequested.emit({
            action: 'filter',
            bucket,
            activeBucket: this.ActiveBucket,
            count: pill.count,
            targetView: pill.targetView,
            deepLink: pill.deepLink,
            queryInput: this.QueryInput,
        });
        this.cdr?.markForCheck();
    }

    /** Emits a typed `'navigate'` `actionRequested` intent targeting the bucket's destination view. */
    public emitNavigateAction(bucket: TaskUrgencyStripBucketKey): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const pill = this.findPill(bucket);
        this.actionRequested.emit({
            action: 'navigate',
            bucket,
            activeBucket: this.ActiveBucket,
            count: pill.count,
            targetView: pill.targetView,
            deepLink: pill.deepLink,
            queryInput: this.QueryInput,
        });
    }

    /** Clears the active urgency filter bucket and notifies listeners. */
    public clearFilter(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.ActiveBucket === null) {
            return;
        }
        const previous = this.ActiveBucket;
        const pill = this.findPill(previous);
        this.ActiveBucket = null;
        this.filterChanged.emit(null);
        this.actionRequested.emit({
            action: 'filter',
            bucket: previous,
            activeBucket: null,
            count: pill.count,
            targetView: pill.targetView,
            deepLink: pill.deepLink,
            queryInput: this.QueryInput,
        });
        this.cdr?.markForCheck();
    }

    private findPill(bucket: TaskUrgencyStripBucketKey): TaskUrgencyStripPillViewModel {
        return (
            this.Pills.find((p) => p.key === bucket) ?? {
                key: bucket,
                label: bucket,
                compactLabel: bucket,
                icon: 'fa-solid fa-circle',
                tone: 'neutral',
                count: 0,
                active: false,
                targetView: 'my-tasks',
                deepLink: '/resource/app/Tasks/MyTasks',
            }
        );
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
