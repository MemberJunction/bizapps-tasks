import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    EventEmitter,
    Input,
    type OnChanges,
    type OnInit,
    Output,
    type SimpleChanges,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RegisterClass } from '@memberjunction/global';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJIconComponent,
} from '@memberjunction/ui-primitives-core/angular';
import type {
    TasksGetMyDayInput,
    TasksGetMyDayTaskItem,
} from '@mj-biz-apps/tasks-core';
import { TASKS_WIDGET_TOKENS_CSS } from '../task-tokens';
import {
    GetTaskPriorityBadgeTone,
    GetTaskPriorityPillClass,
    IsCompactTaskWidgetSurface,
    TASK_DASHBOARD_WIDGET_BASE_CSS,
    TaskDashboardWidgetBase,
    TryInjectOptional,
    type TaskDashboardWidgetMetadata,
    type TaskWidgetHostContext,
    type TaskWidgetPrimitiveTone,
    type TaskWidgetSizeClass,
    type TaskWidgetSurfaceKind,
} from './task-widget-contract';
import { TasksMyDayWidgetDataService } from './tasks-my-day-widget-data.service';

/** Registered ClassFactory key for {@link TaskQuickAddWidgetComponent}. */
export const TASK_QUICK_ADD_WIDGET_KEY = 'BizAppsTasks.QuickAddWidget';

/** P13 discovery metadata for the "Quick add" dashboard widget. */
export const TASK_QUICK_ADD_WIDGET_METADATA: TaskDashboardWidgetMetadata = {
    widgetId: TASK_QUICK_ADD_WIDGET_KEY,
    name: 'QuickAdd',
    title: 'Quick add',
    description: 'Keyboard-first task capture with Today, Tomorrow, and Next week due buckets and priority selection.',
    icon: 'fa-solid fa-circle-plus',
    kind: 'compiled-angular',
    compiledWidgetClassName: TASK_QUICK_ADD_WIDGET_KEY,
    supportedSurfaces: ['home', 'dashboard', 'tray', 'desktop-widget', 'companion'],
    defaultSizeClass: 'md',
    defaultColSpan: 6,
    defaultRowSpan: 2,
};

/** Canonical due-date bucket keys supported by {@link TaskQuickAddWidgetComponent}. */
export const TASK_QUICK_ADD_DUE_BUCKETS = ['today', 'tomorrow', 'next-week'] as const;

/** Due bucket selector value (`'today' | 'tomorrow' | 'next-week'`). */
export type TaskQuickAddDueBucket = (typeof TASK_QUICK_ADD_DUE_BUCKETS)[number];

/** Entity-derived task priority union (`mjBizAppsTasksTaskEntity['Priority']`). */
export type TaskQuickAddPriority = TasksGetMyDayTaskItem['Priority'];

/** Ordered priority choices presented in the Quick add selector. */
export const TASK_QUICK_ADD_PRIORITIES: readonly TaskQuickAddPriority[] = [
    'Low',
    'Medium',
    'High',
    'Critical',
] as const;

/** Display descriptor for a Quick add due bucket option. */
export interface TaskQuickAddDueBucketOption {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly key: TaskQuickAddDueBucket;
    readonly label: string;
    readonly compactLabel: string;
}

/** Ordered due bucket options rendered by {@link TaskQuickAddWidgetComponent}. */
export const TASK_QUICK_ADD_DUE_BUCKET_OPTIONS: readonly TaskQuickAddDueBucketOption[] = [
    { key: 'today', label: 'Today', compactLabel: 'Today' },
    { key: 'tomorrow', label: 'Tomorrow', compactLabel: 'Tmrw' },
    { key: 'next-week', label: 'Next week', compactLabel: '+7d' },
];

/** Typed payload emitted when a Quick add submission succeeds. */
export interface TaskQuickAddSubmitEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly title: string;
    readonly dueBucket: TaskQuickAddDueBucket;
    readonly dueAtIso: string;
    readonly priority: TaskQuickAddPriority;
    readonly queryInput: TasksGetMyDayInput;
    readonly surfaceKind: TaskWidgetSurfaceKind;
    readonly placementId: string;
}

/** Optional record metadata returned by a pluggable {@link TaskQuickAddCreateHandler}. */
export interface TaskQuickAddCreateResult {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly taskId?: string | null;
    readonly deepLink?: string | null;
}

/** Keyboard event shape accepted by {@link TaskQuickAddWidgetComponent.onKeyDown}. */
export interface TaskQuickAddKeyboardEventLike {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly key?: string;
    readonly shiftKey?: boolean;
    readonly isComposing?: boolean;
    readonly keyCode?: number;
    readonly preventDefault?: () => void;
}

/**
 * Pluggable task-creation handler invoked when {@link TaskQuickAddWidgetComponent} submits.
 * Throwing/rejecting surfaces an inline error without clearing the user's draft title.
 */
export type TaskQuickAddCreateHandler = (
    payload: TaskQuickAddSubmitEvent,
) => Promise<TaskQuickAddCreateResult | void> | TaskQuickAddCreateResult | void;

/** Upward `actionRequested` intent emitted when Quick add submits a task. */
export interface TaskQuickAddActionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly action: 'quick-add';
    readonly title: string;
    readonly dueBucket: TaskQuickAddDueBucket;
    readonly dueAtIso: string;
    readonly priority: TaskQuickAddPriority;
    readonly taskId: string | null;
    readonly deepLink: string | null;
    readonly queryInput: TasksGetMyDayInput;
    readonly payload: TaskQuickAddSubmitEvent;
}

/**
 * Resolves a {@link TaskQuickAddDueBucket} into a deterministic UTC `Date` aligned with
 * `BizAppsTasks.GetMyDay` UTC-day bucket boundaries (`today`, `tomorrow`, `next-week`).
 */
export function ResolveQuickAddDueDate(
    bucket: TaskQuickAddDueBucket,
    referenceNow: Date = new Date(),
): Date {
    let dayOffset = 0;
    if (bucket === 'tomorrow') {
        dayOffset = 1;
    } else if (bucket === 'next-week') {
        dayOffset = 7;
    }
    return new Date(
        Date.UTC(
            referenceNow.getUTCFullYear(),
            referenceNow.getUTCMonth(),
            referenceNow.getUTCDate() + dayOffset,
            17,
            0,
            0,
            0,
        ),
    );
}

/** Returns the human-readable label for a {@link TaskQuickAddDueBucket}. */
export function GetQuickAddDueBucketLabel(bucket: TaskQuickAddDueBucket): string {
    const match = TASK_QUICK_ADD_DUE_BUCKET_OPTIONS.find((opt) => opt.key === bucket);
    return match ? match.label : 'Today';
}

/**
 * L1/L2 "Quick add" widget providing keyboard-first task capture for Home, Dashboard,
 * Tray, Companion, and Desktop Widget surfaces.
 *
 * Applies `-webkit-app-region: no-drag` across all interactive controls for frameless
 * desktop surfaces, emits strongly-typed `quickAddSubmitted` and `actionRequested` intents,
 * invokes an optional pluggable {@link CreateHandler}, invalidates (and refreshes active)
 * {@link TasksMyDayWidgetDataService} cache entries on success, and registers via `@RegisterClass`.
 */
@RegisterClass(TaskDashboardWidgetBase, TASK_QUICK_ADD_WIDGET_KEY, 0, false, false, {
    widgetDiscovery: TASK_QUICK_ADD_WIDGET_METADATA,
})
@Component({
    selector: 'mjt-quick-add-widget',
    standalone: true,
    imports: [
        FormsModule,
        MJButtonDirective,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJBadgeComponent,
        MJIconComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-card
            class="mjt-dw-shell mjt-qaw-shell"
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
            [attr.aria-busy]="IsSubmitting">
            <header mjCardHeader class="mjt-dw-header">
                <div class="mjt-dw-title-wrap">
                    <mj-icon
                        Name="check"
                        Size="sm"
                        Tone="info"
                        [Decorative]="true"
                        class="mjt-dw-title-icon" />
                    <h3 class="mjt-dw-title">{{ Title }}</h3>
                </div>
                @if (!IsCompactMode) {
                    <mj-badge
                        class="mjt-qaw-hint"
                        Tone="neutral"
                        Variant="subtle"
                        Size="xs"
                        [Pill]="true">
                        Press Enter to add
                    </mj-badge>
                }
            </header>

            <div mjCardBody class="mjt-qaw-form">
                <div class="mjt-qaw-input-row">
                    <input
                        #quickAddTitleInput
                        type="text"
                        class="mjt-field-input mjt-qaw-input"
                        [ngModel]="TitleDraft"
                        (ngModelChange)="onTitleInputChange($event)"
                        [placeholder]="Placeholder"
                        [disabled]="EffectiveReadOnly || IsSubmitting"
                        [attr.aria-label]="Title + ' task title'"
                        [attr.aria-invalid]="ValidationMessage !== null"
                        (keydown)="onKeyDown($event)" />
                    <button
                        type="button"
                        mjButton
                        variant="primary"
                        size="sm"
                        class="mjt-qaw-submit-btn"
                        [disabled]="EffectiveReadOnly || IsSubmitting"
                        [attr.aria-label]="SubmitLabel"
                        (click)="submit()">
                        @if (IsSubmitting) {
                            <i class="fa-solid fa-spinner fa-spin" aria-hidden="true"></i>
                        } @else {
                            <i class="fa-solid fa-plus" aria-hidden="true"></i>
                        }
                        @if (!IsCompactMode) {
                            <span>{{ SubmitLabel }}</span>
                        }
                    </button>
                </div>

                <div class="mjt-qaw-controls">
                    <div
                        class="mjt-qaw-group"
                        role="radiogroup"
                        aria-label="Due bucket">
                        @for (opt of DueBucketOptions; track opt.key) {
                            <button
                                type="button"
                                role="radio"
                                class="mjt-qaw-chip-btn"
                                [class.is-selected]="SelectedDueBucket === opt.key"
                                [disabled]="EffectiveReadOnly || IsSubmitting"
                                [attr.aria-checked]="SelectedDueBucket === opt.key"
                                [attr.data-due-bucket]="opt.key"
                                (click)="setDueBucket(opt.key)">
                                <i class="fa-regular fa-calendar" aria-hidden="true"></i>
                                <span>{{ IsCompactMode ? opt.compactLabel : opt.label }}</span>
                            </button>
                        }
                    </div>

                    <div
                        class="mjt-qaw-group"
                        role="radiogroup"
                        aria-label="Priority">
                        @for (prio of Priorities; track prio) {
                            <button
                                type="button"
                                role="radio"
                                class="mjt-qaw-chip-btn mjt-qaw-prio-btn"
                                [class.is-selected]="SelectedPriority === prio"
                                [disabled]="EffectiveReadOnly || IsSubmitting"
                                [attr.aria-checked]="SelectedPriority === prio"
                                [attr.data-priority]="prio"
                                (click)="setPriority(prio)">
                                <mj-badge
                                    class="mjt-qaw-prio-badge"
                                    [Tone]="getPriorityBadgeTone(prio)"
                                    [Variant]="SelectedPriority === prio ? 'solid' : 'subtle'"
                                    Size="xs"
                                    [Pill]="true">
                                    {{ prio }}
                                </mj-badge>
                            </button>
                        }
                    </div>
                </div>

                @if (ValidationMessage) {
                    <div class="mjt-qaw-feedback mjt-qaw-feedback--warning" role="alert">
                        <mj-icon Name="info" Size="xs" Tone="warning" [Decorative]="true" />
                        <span>{{ ValidationMessage }}</span>
                    </div>
                } @else if (ErrorMessage) {
                    <div class="mjt-dw-error" role="alert">
                        <div class="mjt-dw-error-msg">
                            <mj-icon Name="alert-triangle" Size="xs" Tone="error" [Decorative]="true" />
                            <span>{{ ErrorMessage }}</span>
                        </div>
                    </div>
                } @else if (SuccessMessage) {
                    <div class="mjt-qaw-feedback mjt-qaw-feedback--success" role="status" aria-live="polite">
                        <mj-icon Name="check" Size="xs" Tone="success" [Decorative]="true" />
                        <span>{{ SuccessMessage }}</span>
                    </div>
                }
            </div>
        </mj-card>
    `,
    styles: [
        TASKS_WIDGET_TOKENS_CSS,
        TASK_DASHBOARD_WIDGET_BASE_CSS,
        `
        .mjt-qaw-shell input,
        .mjt-qaw-shell button,
        .mjt-qaw-shell select,
        .mjt-qaw-controls {
            -webkit-app-region: no-drag;
        }
        .mjt-qaw-hint {
            flex-shrink: 0;
        }
        .mjt-qaw-form {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }
        .mjt-qaw-input-row {
            display: flex;
            align-items: center;
            gap: 8px;
            min-width: 0;
        }
        .mjt-qaw-input {
            flex: 1 1 auto;
            min-width: 0;
        }
        .mjt-qaw-submit-btn {
            flex-shrink: 0;
        }
        .mjt-qaw-controls {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 8px;
            flex-wrap: wrap;
        }
        .mjt-qaw-group {
            display: flex;
            align-items: center;
            gap: 4px;
            flex-wrap: wrap;
        }
        .mjt-qaw-chip-btn {
            display: inline-flex;
            align-items: center;
            gap: 4px;
            padding: 3px 8px;
            min-height: 26px;
            border-radius: var(--mj-radius-full, 9999px);
            border: 1px solid var(--mj-border-default);
            background: var(--mj-bg-surface);
            color: var(--mj-text-secondary);
            font-family: inherit;
            font-size: 11.5px;
            font-weight: var(--mj-font-medium, 500);
            cursor: pointer;
            transition: border-color 140ms ease, background 140ms ease, color 140ms ease;
        }
        .mjt-qaw-chip-btn:hover:not(:disabled) {
            border-color: var(--mj-brand-primary);
            color: var(--mj-text-primary);
            background: var(--mj-bg-surface-hover);
        }
        .mjt-qaw-chip-btn:focus-visible {
            outline: 2px solid var(--mj-border-focus, var(--mj-brand-primary));
            outline-offset: 2px;
        }
        .mjt-qaw-chip-btn.is-selected {
            border-color: var(--mj-brand-primary);
            background: color-mix(in oklab, var(--mj-brand-primary) 12%, var(--mj-bg-surface));
            color: var(--mj-brand-primary);
            font-weight: var(--mj-font-semibold, 600);
        }
        .mjt-qaw-prio-btn {
            padding: 2px 3px;
        }
        .mjt-qaw-feedback {
            display: flex;
            align-items: center;
            gap: 6px;
            padding: 6px 10px;
            border-radius: var(--mj-radius-md, 8px);
            font-size: var(--mj-text-xs, 12px);
            font-weight: var(--mj-font-medium, 500);
        }
        .mjt-qaw-feedback--warning {
            background: var(--mj-status-warning-bg);
            color: var(--mj-status-warning-text);
            border: 1px solid var(--mj-status-warning-border, var(--mj-status-warning));
        }
        .mjt-qaw-feedback--success {
            background: var(--mj-status-success-bg);
            color: var(--mj-status-success-text);
            border: 1px solid var(--mj-status-success-border, var(--mj-status-success));
        }
        @container mjt-widget (max-width: 380px) {
            .mjt-qaw-controls {
                flex-direction: column;
                align-items: flex-start;
            }
        }
        `,
    ],
})
export class TaskQuickAddWidgetComponent
    extends TaskDashboardWidgetBase
    implements OnInit, OnChanges
{
    /** P13 widget metadata exposed statically for registry discovery. */
    public static readonly WidgetMetadata: TaskDashboardWidgetMetadata = TASK_QUICK_ADD_WIDGET_METADATA;
    public static readonly WidgetDiscoveryMetadata: TaskDashboardWidgetMetadata =
        TASK_QUICK_ADD_WIDGET_METADATA;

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
    /** Disables input and submission controls when true. */
    @Input() ReadOnly = false;
    /** Header title rendered above the Quick add form. */
    @Input() Title = TASK_QUICK_ADD_WIDGET_METADATA.title;
    /** Input placeholder hint for keyboard-first capture. */
    @Input() Placeholder = 'Add a task... press Enter to save';
    /** Label shown on the submit button in standard layout. */
    @Input() SubmitLabel = 'Add';
    /** Optional `BizAppsTasks.GetMyDay` query scoping parameters forwarded in intents and refresh. */
    @Input() QueryInput: TasksGetMyDayInput = {};
    /** Initial due bucket selected (`'today' | 'tomorrow' | 'next-week'`). */
    @Input() DefaultDueBucket: TaskQuickAddDueBucket = 'today';
    /** Initial priority selected (`'Low' | 'Medium' | 'High' | 'Critical'`). */
    @Input() DefaultPriority: TaskQuickAddPriority = 'Medium';
    /** When true (default) and a sibling snapshot is loaded, triggers a background refresh after cache invalidation. */
    @Input() RefreshOnSuccess = true;
    /** Optional pluggable handler invoked to persist the created task before invalidating cache. */
    @Input() CreateHandler: TaskQuickAddCreateHandler | null = null;
    /** Optional data service override (defaults to shared `TasksMyDayWidgetDataService`). */
    @Input() DataService: TasksMyDayWidgetDataService | null = null;

    /** Emitted with the typed Quick add payload when submission succeeds. */
    @Output() quickAddSubmitted = new EventEmitter<TaskQuickAddSubmitEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** Emitted with a structured `'quick-add'` action intent when submission succeeds. */
    @Output() actionRequested = new EventEmitter<TaskQuickAddActionEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public readonly DueBucketOptions = TASK_QUICK_ADD_DUE_BUCKET_OPTIONS;
    public readonly Priorities = TASK_QUICK_ADD_PRIORITIES;

    public TitleDraft = '';
    public SelectedDueBucket: TaskQuickAddDueBucket = 'today';
    public SelectedPriority: TaskQuickAddPriority = 'Medium';
    public IsSubmitting = false;
    public ValidationMessage: string | null = null;
    public ErrorMessage: string | null = null;
    public SuccessMessage: string | null = null;

    private readonly injectedDataService = TryInjectOptional(TasksMyDayWidgetDataService);
    private readonly cdr = TryInjectOptional(ChangeDetectorRef);
    private initialized = false;
    private userEditedSelection = false;

    public ngOnInit(): void {
        this.initialized = true;
        if (!this.userEditedSelection) {
            this.SelectedDueBucket = this.DefaultDueBucket;
            this.SelectedPriority = this.DefaultPriority;
        }
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!this.initialized) {
            return;
        }
        if (!this.userEditedSelection) {
            if (changes['DefaultDueBucket']) {
                this.SelectedDueBucket = this.DefaultDueBucket;
            }
            if (changes['DefaultPriority']) {
                this.SelectedPriority = this.DefaultPriority;
            }
        }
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

    /** True when Quick add controls must be disabled. */
    public get EffectiveReadOnly(): boolean {
        return this.ReadOnly || Boolean(this.HostContext?.isReadOnly);
    }

    /** Maps task priority to a semantic `--mj-*` pill class. */
    public getPriorityPillClass(priority: TaskQuickAddPriority): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return GetTaskPriorityPillClass(priority);
    }

    /** Maps task priority to a built-in `<mj-badge>` primitive tone. */
    public getPriorityBadgeTone(priority: TaskQuickAddPriority): TaskWidgetPrimitiveTone {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return GetTaskPriorityBadgeTone(priority);
    }

    /** Updates draft title and clears stale validation/error banners. */
    public onTitleInputChange(value: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.TitleDraft = value;
        if (value.trim().length > 0 && this.ValidationMessage !== null) {
            this.ValidationMessage = null;
        }
        if (this.ErrorMessage !== null) {
            this.ErrorMessage = null;
        }
        if (this.SuccessMessage !== null) {
            this.SuccessMessage = null;
        }
    }

    /** Selects the active due-date bucket (`'today' | 'tomorrow' | 'next-week'`). */
    public setDueBucket(bucket: TaskQuickAddDueBucket): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.userEditedSelection = true;
        this.SelectedDueBucket = bucket;
        this.ErrorMessage = null;
        this.SuccessMessage = null;
        this.cdr?.markForCheck();
    }

    /** Selects the active task priority (`'Low' | 'Medium' | 'High' | 'Critical'`). */
    public setPriority(priority: TaskQuickAddPriority): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.userEditedSelection = true;
        this.SelectedPriority = priority;
        this.ErrorMessage = null;
        this.SuccessMessage = null;
        this.cdr?.markForCheck();
    }

    /** Handles keyboard-first `Enter` submission and `Escape` feedback dismissal. */
    public onKeyDown(event: Event | TaskQuickAddKeyboardEventLike): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const kb: TaskQuickAddKeyboardEventLike = event;
        if (kb.isComposing || kb.keyCode === 229) {
            return;
        }
        if (kb.key === 'Enter' && !kb.shiftKey) {
            if (typeof kb.preventDefault === 'function') {
                kb.preventDefault();
            }
            void this.submit();
            return;
        }
        if (kb.key === 'Escape') {
            this.ValidationMessage = null;
            this.ErrorMessage = null;
            this.SuccessMessage = null;
            this.cdr?.markForCheck();
        }
    }

    /**
     * Validates and submits the Quick add task capture.
     *
     * @returns `true` when submission succeeded, `false` when blocked by validation/read-only/error.
     */
    public async submit(): Promise<boolean> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.EffectiveReadOnly || this.IsSubmitting) {
            return false;
        }

        const trimmedTitle = this.TitleDraft.trim();
        if (!trimmedTitle) {
            this.ValidationMessage = 'Enter a task title to add.';
            this.ErrorMessage = null;
            this.SuccessMessage = null;
            this.cdr?.markForCheck();
            return false;
        }

        const dueAtIso = ResolveQuickAddDueDate(this.SelectedDueBucket).toISOString();
        const payload: TaskQuickAddSubmitEvent = {
            title: trimmedTitle,
            dueBucket: this.SelectedDueBucket,
            dueAtIso,
            priority: this.SelectedPriority,
            queryInput: this.QueryInput,
            surfaceKind: this.SurfaceKind,
            placementId: this.PlacementId,
        };

        this.IsSubmitting = true;
        this.ValidationMessage = null;
        this.ErrorMessage = null;
        this.SuccessMessage = null;
        this.cdr?.markForCheck();

        try {
            let createResult: TaskQuickAddCreateResult | void = undefined;
            if (this.CreateHandler) {
                createResult = await this.CreateHandler(payload);
                const svc = this.EffectiveDataService;
                const hadActiveSnapshot = svc.getSnapshot(this.QueryInput).status !== 'idle';
                svc.invalidate();
                if (this.RefreshOnSuccess && hadActiveSnapshot) {
                    await svc.refresh(true, this.QueryInput);
                }
            }

            this.quickAddSubmitted.emit(payload);
            this.actionRequested.emit({
                action: 'quick-add',
                title: payload.title,
                dueBucket: payload.dueBucket,
                dueAtIso: payload.dueAtIso,
                priority: payload.priority,
                taskId: createResult?.taskId ?? null,
                deepLink: createResult?.deepLink ?? null,
                queryInput: this.QueryInput,
                payload,
            });

            this.TitleDraft = '';
            this.SuccessMessage = `Added "${payload.title}"`;
            return true;
        } catch (err) {
            this.ErrorMessage = err instanceof Error ? err.message : 'Unable to create task.';
            return false;
        } finally {
            this.IsSubmitting = false;
            this.cdr?.markForCheck();
        }
    }

    /**
     * Refreshes the shared {@link TasksMyDayWidgetDataService} briefing cache.
     */
    public override async refresh(force = true): Promise<void> {
        await this.EffectiveDataService.refresh(force, this.QueryInput);
    }
}
