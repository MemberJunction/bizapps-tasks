import type {
    TaskRiskHealthStatus,
    TaskRiskSeverity,
    mjBizAppsTasksTaskEntity,
} from '@mj-biz-apps/tasks-entities';

/** Semantic tone axis values supported by `@memberjunction/ui-primitives-core/angular` badges and icons. */
export type FormPanelBadgeTone = 'neutral' | 'success' | 'warning' | 'error' | 'info';

/** Maps a Task `Status` field to a semantic `@memberjunction/ui-primitives-core` badge tone. */
export function TaskStatusBadgeTone(
    status: mjBizAppsTasksTaskEntity['Status'] | string | null | undefined,
): FormPanelBadgeTone {
    switch (status) {
        case 'Completed':
            return 'success';
        case 'InProgress':
            return 'info';
        case 'Blocked':
            return 'error';
        case 'Cancelled':
        case 'Open':
        default:
            return 'neutral';
    }
}

/**
 * Maps a Task `Priority` field to a semantic `@memberjunction/ui-primitives-core` badge tone.
 * Preserves 1:1 color-semantic parity with `TaskPriorityChipClass` (`Critical` and `High` -> `'warning'`).
 */
export function TaskPriorityBadgeTone(
    priority: mjBizAppsTasksTaskEntity['Priority'] | string | null | undefined,
): FormPanelBadgeTone {
    switch (priority) {
        case 'Critical':
        case 'High':
            return 'warning';
        case 'Medium':
        case 'Low':
        default:
            return 'neutral';
    }
}

/** Maps a TaskRiskAssessment `HealthStatus` field to a semantic `@memberjunction/ui-primitives-core` badge tone. */
export function TaskRiskHealthBadgeTone(
    health: TaskRiskHealthStatus | string | null | undefined,
): FormPanelBadgeTone {
    switch (health) {
        case 'OnTrack':
        case 'Completed':
            return 'success';
        case 'AtRisk':
            return 'warning';
        case 'OffTrack':
            return 'error';
        case 'Paused':
            return 'neutral';
        default:
            return 'info';
    }
}

/** Maps a structured `TaskRiskSeverity` value to a semantic `@memberjunction/ui-primitives-core` badge tone. */
export function TaskRiskSeverityBadgeTone(
    severity: TaskRiskSeverity | string | null | undefined,
): FormPanelBadgeTone {
    switch (severity) {
        case 'high':
        case 'critical':
            return 'error';
        case 'medium':
            return 'warning';
        case 'low':
            return 'info';
        default:
            return 'neutral';
    }
}

export function TaskStatusChipClass(status: mjBizAppsTasksTaskEntity['Status'] | undefined): string {
    switch (status) {
        case 'Completed':
            return 'mjt-chip mjt-chip--ok';
        case 'InProgress':
            return 'mjt-chip mjt-chip--info';
        case 'Blocked':
            return 'mjt-chip mjt-chip--error';
        case 'Cancelled':
            return 'mjt-chip mjt-chip--muted';
        case 'Open':
        default:
            return 'mjt-chip';
    }
}

export function TaskPriorityChipClass(priority: mjBizAppsTasksTaskEntity['Priority'] | undefined): string {
    switch (priority) {
        case 'Critical':
        case 'High':
            return 'mjt-chip mjt-chip--warn';
        case 'Low':
            return 'mjt-chip mjt-chip--muted';
        case 'Medium':
        default:
            return 'mjt-chip';
    }
}

export function FormatTaskDate(value: Date | string | null | undefined): string {
    if (!value) return '—';
    return new Date(value).toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
    });
}

export function TaskProgressLabel(percent: number | null | undefined): string {
    return `${Math.round(percent ?? 0)}%`;
}
