import { inject, type ProviderToken } from '@angular/core';
import type { TasksGetMyDayTaskItem } from '@mj-biz-apps/tasks-core';

/**
 * Canonical host surfaces where BizApps Tasks dashboard widgets can be mounted,
 * aligned with MemberJunction `WidgetHostProps.surface`.
 */
export const TASK_WIDGET_SURFACE_KINDS = [
    'home',
    'dashboard',
    'tray',
    'desktop-widget',
    'companion',
] as const;

/** Host surface identifier for dashboard widgets. */
export type TaskWidgetSurfaceKind = (typeof TASK_WIDGET_SURFACE_KINDS)[number];

/**
 * Canonical layout size classes supported by BizApps Tasks dashboard widgets,
 * combining compact tray sizing with standard MJ `WidgetSizeClass` tokens.
 */
export const TASK_WIDGET_SIZE_CLASSES = [
    'compact',
    'sm',
    'md',
    'lg',
    'wide',
    'tall',
] as const;

/** Layout size class assigned by the host container. */
export type TaskWidgetSizeClass = (typeof TASK_WIDGET_SIZE_CLASSES)[number];

/** Active visual theme mode communicated by the host shell. */
export type TaskWidgetThemeMode = 'light' | 'dark' | 'system';

/** Disposition hint when requesting the host shell to open a task record. */
export type TaskWidgetOpenMode = 'default' | 'tab' | 'drawer' | 'modal';

/** JSON-safe primitive type for per-placement widget settings. */
export type TaskWidgetSettingsPrimitive = string | number | boolean | null;

/** Strict JSON-safe settings map matching `WidgetHostProps.userSettings`. */
export interface TaskWidgetSettingsMap {
    [key: string]: TaskWidgetSettingsPrimitive | TaskWidgetSettingsPrimitive[] | TaskWidgetSettingsMap;
}

/**
 * Strongly-typed host environment context passed to mounted widgets,
 * aligned with MemberJunction `WidgetHostContext` without Explorer coupling.
 */
export interface TaskWidgetHostContext {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    /** Optional host application identifier. */
    applicationId?: string;
    /** Optional host application display name (e.g., `'MJExplorer'`, `'CompanionDesktop'`). */
    applicationName?: string;
    /** Optional dashboard or workspace identifier when mounted on a dashboard surface. */
    dashboardId?: string;
    /** Optional active organization/tenant identifier. */
    organizationId?: string;
    /** Optional active organization display name. */
    organizationName?: string;
    /** Optional active user identifier for display/scoping context. */
    userId?: string;
    /** Active theme mode resolved by the host shell. */
    themeMode?: TaskWidgetThemeMode;
    /** Optional BCP-47 locale tag (e.g., `'en-US'`). */
    locale?: string;
    /** Optional IANA timezone identifier (e.g., `'America/Chicago'`). */
    timezone?: string;
    /** Whether the host shell has placed the widget in read-only mode. */
    isReadOnly?: boolean;
    /** Whether the host container requests compact chrome (e.g., tray or companion rail). */
    isCompact?: boolean;
}

/**
 * Portable primary-key field/value pair matching `WidgetRecordKeyField`.
 */
export interface TaskWidgetRecordKeyField {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly fieldName: string;
    readonly value: string | number;
}

/**
 * Upward intent emitted when a user requests opening a task record in the host shell.
 * Structurally compatible with MemberJunction `WidgetOpenRecordRequest`.
 */
export interface TaskWidgetRecordOpenEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    /** Canonical MJ entity name (`'MJ_BizApps_Tasks: Tasks'`). */
    readonly entityName: string;
    /** Target record primary key (`TasksGetMyDayTaskItem.ID`). */
    readonly recordId: string;
    /** Portable primary-key descriptor for host navigation. */
    readonly primaryKey: readonly TaskWidgetRecordKeyField[];
    /** Optional host navigation disposition hint. */
    readonly openMode: TaskWidgetOpenMode;
    /** Canonical Explorer deep link returned by `BizAppsTasks.GetMyDay`. */
    readonly deepLink: string | null;
    /** Task item snapshot for immediate host preview/context. */
    readonly item: TasksGetMyDayTaskItem;
}

/** Upward intent emitted when an approver requests approving an approval task. */
export interface TaskWidgetApproveActionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly action: 'approve';
    readonly taskId: string;
    readonly outcomeCode: 'Approved';
    readonly notes: string | null;
    readonly item: TasksGetMyDayTaskItem;
}

/** Upward intent emitted when an approver requests rejecting an approval task. */
export interface TaskWidgetRejectActionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly action: 'reject';
    readonly taskId: string;
    readonly outcomeCode: 'Rejected';
    readonly notes: string | null;
    readonly item: TasksGetMyDayTaskItem;
}

/** Upward intent emitted when a user triggers an explicit open action on a widget item. */
export interface TaskWidgetOpenActionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly action: 'open';
    readonly taskId: string;
    readonly entityName: string;
    readonly deepLink: string | null;
    readonly item: TasksGetMyDayTaskItem;
}

/**
 * Discriminated union of upward action intents emitted by BizApps Tasks dashboard widgets.
 */
export type TaskWidgetActionEvent =
    | TaskWidgetApproveActionEvent
    | TaskWidgetRejectActionEvent
    | TaskWidgetOpenActionEvent;

/**
 * Host props contract mirrored by BizApps Tasks L1/L2 dashboard widgets,
 * aligned with `WidgetHostProps` (`componentRole: 'widget'`).
 */
export interface TaskWidgetHostProps<TSettings extends TaskWidgetSettingsMap = TaskWidgetSettingsMap> {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly componentRole: 'widget';
    readonly surface: TaskWidgetSurfaceKind;
    readonly placementId: string;
    readonly sizeClass: TaskWidgetSizeClass;
    readonly hostContext?: TaskWidgetHostContext;
    readonly userSettings?: Readonly<TSettings>;
}

/**
 * P13 discovery metadata describing a compiled Angular dashboard widget.
 */
export interface TaskDashboardWidgetMetadata {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly widgetId: string;
    readonly name: string;
    readonly title: string;
    readonly description: string;
    readonly icon: string;
    readonly kind: 'compiled-angular';
    readonly compiledWidgetClassName: string;
    readonly supportedSurfaces: readonly TaskWidgetSurfaceKind[];
    readonly defaultSizeClass: TaskWidgetSizeClass;
    readonly defaultColSpan: number;
    readonly defaultRowSpan: number;
}

/**
 * Lightweight L1/L2 registration base class for `@RegisterClass` P13 widget lookup
 * without introducing any Explorer or Router dependency.
 */
export abstract class TaskDashboardWidgetBase {
    /**
     * Refreshes widget data from the shared briefing data service.
     *
     * @param force When `true` (default), bypasses the short TTL cache and re-fetches.
     */
    public abstract refresh(force?: boolean): Promise<void>;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
}

/** Canonical entity name for `MJ_BizApps_Tasks: Tasks` used in upward record-open intents. */
export const TASKS_ENTITY_NAME = 'MJ_BizApps_Tasks: Tasks';

/**
 * Determines whether a widget should render in compact density mode based on explicit
 * compact flags, size class (`'compact'` / `'sm'`), or compact host surfaces (`'tray'` / `'desktop-widget'`).
 */
export function IsCompactTaskWidgetSurface(
    surfaceKind: TaskWidgetSurfaceKind,
    sizeClass: TaskWidgetSizeClass,
    explicitCompact = false,
    hostContext?: TaskWidgetHostContext | null,
): boolean {
    if (explicitCompact || hostContext?.isCompact) {
        return true;
    }
    if (sizeClass === 'compact' || sizeClass === 'sm') {
        return true;
    }
    return surfaceKind === 'tray' || surfaceKind === 'desktop-widget';
}

/**
 * Builds a typed {@link TaskWidgetRecordOpenEvent} payload from a {@link TasksGetMyDayTaskItem}.
 */
export function BuildTaskRecordOpenEvent(
    item: TasksGetMyDayTaskItem,
    openMode: TaskWidgetOpenMode = 'default',
): TaskWidgetRecordOpenEvent {
    return {
        entityName: TASKS_ENTITY_NAME,
        recordId: item.ID,
        primaryKey: [{ fieldName: 'ID', value: item.ID }],
        openMode,
        deepLink: item.DeepLink ?? null,
        item,
    };
}

/** Builds a typed `'approve'` action event for a task approval item. */
export function BuildTaskApproveActionEvent(
    item: TasksGetMyDayTaskItem,
    notes: string | null = null,
): TaskWidgetApproveActionEvent {
    return {
        action: 'approve',
        taskId: item.ID,
        outcomeCode: 'Approved',
        notes,
        item,
    };
}

/** Builds a typed `'reject'` action event for a task approval item. */
export function BuildTaskRejectActionEvent(
    item: TasksGetMyDayTaskItem,
    notes: string | null = null,
): TaskWidgetRejectActionEvent {
    return {
        action: 'reject',
        taskId: item.ID,
        outcomeCode: 'Rejected',
        notes,
        item,
    };
}

/** Builds a typed `'open'` action event for a task item. */
export function BuildTaskOpenActionEvent(item: TasksGetMyDayTaskItem): TaskWidgetOpenActionEvent {
    return {
        action: 'open',
        taskId: item.ID,
        entityName: TASKS_ENTITY_NAME,
        deepLink: item.DeepLink ?? null,
        item,
    };
}

/** Semantic tone axis values aligned with `@memberjunction/ui-primitives-core/angular`. */
export type TaskWidgetPrimitiveTone = 'neutral' | 'success' | 'warning' | 'error' | 'info';

/**
 * Maps a task priority value to a semantic `--mj-*` token pill modifier class.
 */
export function GetTaskPriorityPillClass(priority: TasksGetMyDayTaskItem['Priority'] | null | undefined): string {
    switch (priority) {
        case 'Critical':
            return 'mjt-pill--error';
        case 'High':
            return 'mjt-pill--warning';
        case 'Medium':
            return 'mjt-pill--info';
        default:
            return 'mjt-pill--neutral';
    }
}

/**
 * Maps a task priority value to a built-in `@memberjunction/ui-primitives-core/angular` `<mj-badge>` tone.
 */
export function GetTaskPriorityBadgeTone(
    priority: TasksGetMyDayTaskItem['Priority'] | null | undefined,
): TaskWidgetPrimitiveTone {
    switch (priority) {
        case 'Critical':
            return 'error';
        case 'High':
            return 'warning';
        case 'Medium':
            return 'info';
        default:
            return 'neutral';
    }
}

/** Formatted due-date metadata for dashboard widget task rows. */
export interface TaskWidgetDueDisplay {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly label: string;
    readonly isOverdue: boolean;
    readonly isDueToday: boolean;
}

/**
 * Formats an ISO due timestamp into a concise, deterministic UTC-day display label
 * aligned with `BizAppsTasks.GetMyDay` bucket boundaries.
 */
export function FormatTaskWidgetDueLabel(
    dueAt: string | null | undefined,
    referenceNow: Date = new Date(),
): TaskWidgetDueDisplay {
    if (!dueAt) {
        return { label: 'No due date', isOverdue: false, isDueToday: false };
    }
    const parsed = new Date(dueAt);
    if (Number.isNaN(parsed.getTime())) {
        return { label: dueAt, isOverdue: false, isDueToday: false };
    }

    const dueUtcDay = Date.UTC(parsed.getUTCFullYear(), parsed.getUTCMonth(), parsed.getUTCDate());
    const refUtcDay = Date.UTC(
        referenceNow.getUTCFullYear(),
        referenceNow.getUTCMonth(),
        referenceNow.getUTCDate(),
    );
    const dayDiff = Math.round((dueUtcDay - refUtcDay) / 86_400_000);

    if (dayDiff === 0) {
        return { label: 'Due today', isOverdue: false, isDueToday: true };
    }
    if (dayDiff === 1) {
        return { label: 'Due tomorrow', isOverdue: false, isDueToday: false };
    }
    if (dayDiff === -1) {
        return { label: 'Overdue (yesterday)', isOverdue: true, isDueToday: false };
    }

    const formatted = new Intl.DateTimeFormat('en-US', {
        month: 'short',
        day: 'numeric',
        timeZone: 'UTC',
    }).format(parsed);

    if (dayDiff < -1) {
        return { label: `Overdue · ${formatted}`, isOverdue: true, isDueToday: false };
    }
    return { label: `Due ${formatted}`, isOverdue: false, isDueToday: false };
}

/**
 * Safely resolves an optional Angular dependency, returning `null` instead of throwing
 * `NG0203` when instantiated outside an injection context (e.g., via `ClassFactory`).
 */
export function TryInjectOptional<T>(token: ProviderToken<T>): T | null {
    try {
        return inject(token, { optional: true });
    } catch {
        return null;
    }
}

/**
 * Shared token-only CSS chrome for BizApps Tasks dashboard widgets (`--mj-*` exclusively,
 * zero raw hex/rgb/hsl color literals, container-query responsive).
 */
export const TASK_DASHBOARD_WIDGET_BASE_CSS = `
    :host {
        display: block;
        container-type: inline-size;
        container-name: mjt-widget;
    }
    .mjt-dw-header {
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 10px;
        min-width: 0;
    }
    .mjt-dw-title-wrap {
        display: flex;
        align-items: center;
        gap: 8px;
        min-width: 0;
    }
    .mjt-dw-title-icon {
        color: var(--mj-brand-primary);
        font-size: 14px;
        flex-shrink: 0;
    }
    .mjt-dw-title {
        margin: 0;
        font-size: var(--mj-text-base, 15px);
        font-weight: var(--mj-font-semibold, 600);
        color: var(--mj-text-primary);
        white-space: nowrap;
        overflow: hidden;
        text-overflow: ellipsis;
    }
    .mjt-dw-shell.is-compact .mjt-dw-title {
        font-size: var(--mj-text-sm, 13.5px);
    }
    .mjt-dw-header-actions {
        display: flex;
        align-items: center;
        gap: 6px;
        flex-shrink: 0;
    }
    .mjt-dw-refresh-btn {
        display: inline-flex;
        align-items: center;
        justify-content: center;
        width: 28px;
        height: 28px;
        border-radius: var(--mj-radius-md, 8px);
        border: 1px solid var(--mj-border-default);
        background: var(--mj-bg-surface);
        color: var(--mj-text-secondary);
        cursor: pointer;
        transition: border-color 140ms ease, color 140ms ease, background 140ms ease;
    }
    .mjt-dw-refresh-btn:hover:not(:disabled) {
        border-color: var(--mj-brand-primary);
        color: var(--mj-brand-primary);
        background: var(--mj-bg-surface-hover);
    }
    .mjt-dw-refresh-btn:focus-visible,
    .mjt-dw-item-link:focus-visible,
    .mjt-dw-icon-btn:focus-visible {
        outline: 2px solid var(--mj-border-focus, var(--mj-brand-primary));
        outline-offset: 2px;
    }
    .mjt-dw-refresh-btn:disabled {
        opacity: 0.6;
        cursor: wait;
    }
    .mjt-dw-skeleton-list {
        display: flex;
        flex-direction: column;
        gap: 8px;
    }
    .mjt-dw-skeleton-row {
        height: 44px;
        border-radius: var(--mj-radius-md, 8px);
        background: var(--mj-bg-surface-sunken);
        border: 1px solid var(--mj-border-subtle, var(--mj-border-default));
    }
    .mjt-dw-shell.is-compact .mjt-dw-skeleton-row {
        height: 34px;
    }
    .mjt-dw-error {
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 10px;
        padding: 10px 12px;
        border-radius: var(--mj-radius-md, 8px);
        background: var(--mj-status-error-bg);
        color: var(--mj-status-error-text);
        border: 1px solid var(--mj-status-error-border, var(--mj-status-error));
        font-size: var(--mj-text-xs, 12px);
    }
    .mjt-dw-error-msg {
        display: flex;
        align-items: center;
        gap: 8px;
        min-width: 0;
    }
    .mjt-dw-empty {
        padding: 16px 12px;
        border-radius: var(--mj-radius-md, 8px);
        background: var(--mj-bg-surface-sunken);
        border: 1px dashed var(--mj-border-default);
        text-align: center;
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: 6px;
        color: var(--mj-text-muted);
        font-size: var(--mj-text-xs, 12px);
    }
    .mjt-dw-empty-title {
        margin: 0;
        color: var(--mj-text-primary);
        font-size: var(--mj-text-sm, 13px);
        font-weight: var(--mj-font-semibold, 600);
    }
    .mjt-dw-item-link {
        background: transparent;
        border: none;
        padding: 0;
        margin: 0;
        text-align: left;
        font-family: inherit;
        color: var(--mj-text-primary);
        cursor: pointer;
        min-width: 0;
    }
    .mjt-dw-item-link:hover .mjt-dw-item-name {
        color: var(--mj-brand-primary);
    }
    .mjt-dw-item-name {
        font-size: var(--mj-text-sm, 13.5px);
        font-weight: var(--mj-font-semibold, 600);
        color: var(--mj-text-primary);
        line-height: 1.35;
        overflow: hidden;
        text-overflow: ellipsis;
        white-space: nowrap;
        display: block;
    }
    .mjt-dw-shell.is-compact .mjt-dw-item-name {
        font-size: var(--mj-text-xs, 12.5px);
    }
    .mjt-dw-icon-btn {
        display: inline-flex;
        align-items: center;
        justify-content: center;
        min-width: 26px;
        height: 26px;
        padding: 0 6px;
        border-radius: var(--mj-radius-sm, 4px);
        border: 1px solid var(--mj-border-default);
        background: var(--mj-bg-surface);
        color: var(--mj-text-secondary);
        font-family: inherit;
        font-size: 11px;
        font-weight: var(--mj-font-medium, 500);
        cursor: pointer;
        gap: 4px;
        transition: border-color 140ms ease, color 140ms ease, background 140ms ease;
    }
    .mjt-dw-icon-btn:hover:not(:disabled) {
        border-color: var(--mj-brand-primary);
        color: var(--mj-brand-primary);
        background: var(--mj-bg-surface-hover);
    }
`;
