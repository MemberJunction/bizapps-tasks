/**
 * Recursive JSON-compatible value type for `Task.Configuration`.
 */
export type TaskJsonValue =
    | string
    | number
    | boolean
    | null
    | TaskJsonValue[]
    | { [key: string]: TaskJsonValue };

/**
 * Structured checklist item stored in `TaskConfiguration.Checklist`.
 */
export interface TaskConfigurationChecklistItem {
    ID: string;
    Title: string;
    Completed: boolean;
    CompletedAt?: string | null;
    CompletedByPersonID?: string | null;
    Sequence?: number;
    Notes?: string | null;
}

/**
 * Optional UI presentation overrides for the task detail view.
 */
export interface TaskConfigurationDisplayOptions {
    ShowStandardFieldsToggle?: boolean;
    HideDescription?: boolean;
    HideSubtasks?: boolean;
    HideTimeEffort?: boolean;
    AccentIcon?: string | null;
    SummaryLabel?: string | null;
}

/**
 * Structured JSON configuration document stored in `MJ_BizApps_Tasks: Tasks.Configuration`.
 *
 * Enables custom Task Types to persist lightweight type-specific attributes,
 * structured checklists, and UI display options without requiring a dedicated IS-A child table.
 */
export interface TaskConfiguration {
    SchemaVersion?: number;
    /** Optional lightweight key/value or structured type-specific attributes for custom Task Types that do not require a dedicated IS-A child table. */
    TypeAttributes?: Record<string, TaskJsonValue>;
    /** Optional structured checklist items for operational/fulfillment task types. */
    Checklist?: TaskConfigurationChecklistItem[];
    /** Optional UI presentation overrides for the task detail view. */
    DisplayOptions?: TaskConfigurationDisplayOptions;
}
