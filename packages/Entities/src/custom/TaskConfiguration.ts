/**
 * Recursive JSON-compatible value type for `Task.Configuration`.
 * Eliminates `any` and `unknown` while supporting arbitrary structured JSON payloads.
 */
export type TaskJsonValue =
    | string
    | number
    | boolean
    | null
    | TaskJsonValue[]
    | { [key: string]: TaskJsonValue };

/** JSON object map whose values are strictly JSON-compatible. */
export type TaskJsonObject = Record<string, TaskJsonValue>;

/** Structured checklist item stored in `TaskConfiguration.Checklist`. */
export interface TaskConfigurationChecklistItem {
    ID: string;
    Title: string;
    Completed: boolean;
    CompletedAt?: string | null;
    CompletedByPersonID?: string | null;
    Sequence?: number;
    Notes?: string | null;
}

/** Optional UI presentation overrides for the task detail view. */
export interface TaskConfigurationDisplayOptions {
    /** Whether to display the "Show standard fields" toggle when a replace-body contribution is active. Defaults to `true`. */
    ShowStandardFieldsToggle?: boolean;
    HideDescription?: boolean;
    HideSubtasks?: boolean;
    HideTimeEffort?: boolean;
    AccentIcon?: string | null;
    SummaryLabel?: string | null;
}

/**
 * Structured configuration document persisted in `MJ_BizApps_Tasks: Tasks.Configuration`.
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

const FORBIDDEN_OBJECT_KEYS = new Set(['__proto__', 'constructor', 'prototype']);

function isPlainJsonObject(value: TaskJsonValue | undefined): value is TaskJsonObject {
    if (value === null || typeof value !== 'object' || Array.isArray(value)) {
        return false;
    }
    const proto = Object.getPrototypeOf(value);
    return proto === Object.prototype || proto === null;
}

/**
 * Recursively clones and sanitizes a JSON-compatible value, stripping non-finite numbers,
 * non-JSON runtime values, and prototype-pollution keys.
 */
export function CloneTaskJsonValue(value: TaskJsonValue | undefined): TaskJsonValue | undefined {
    if (value === null || typeof value === 'string' || typeof value === 'boolean') {
        return value;
    }
    if (typeof value === 'number') {
        return Number.isFinite(value) ? value : undefined;
    }
    if (Array.isArray(value)) {
        const result: TaskJsonValue[] = [];
        for (const item of value) {
            const cloned = CloneTaskJsonValue(item);
            if (cloned !== undefined) {
                result.push(cloned);
            }
        }
        return result;
    }
    if (isPlainJsonObject(value)) {
        const result: TaskJsonObject = {};
        for (const key of Object.keys(value)) {
            if (FORBIDDEN_OBJECT_KEYS.has(key)) {
                continue;
            }
            const cloned = CloneTaskJsonValue(value[key]);
            if (cloned !== undefined) {
                result[key] = cloned;
            }
        }
        return result;
    }
    return undefined;
}

function normalizeChecklistItem(entry: TaskJsonValue): TaskConfigurationChecklistItem | null {
    if (!isPlainJsonObject(entry)) {
        return null;
    }
    const id = entry['ID'];
    const title = entry['Title'];
    const completed = entry['Completed'];
    if (typeof id !== 'string' || id.trim().length === 0 || typeof title !== 'string' || typeof completed !== 'boolean') {
        return null;
    }

    const item: TaskConfigurationChecklistItem = {
        ID: id.trim(),
        Title: title,
        Completed: completed,
    };

    const completedAt = entry['CompletedAt'];
    if (completedAt === null) {
        item.CompletedAt = null;
    } else if (typeof completedAt === 'string') {
        item.CompletedAt = completedAt;
    }
    const completedBy = entry['CompletedByPersonID'];
    if (completedBy === null) {
        item.CompletedByPersonID = null;
    } else if (typeof completedBy === 'string') {
        item.CompletedByPersonID = completedBy;
    }
    const sequence = entry['Sequence'];
    if (typeof sequence === 'number' && Number.isFinite(sequence)) {
        item.Sequence = sequence;
    }
    const notes = entry['Notes'];
    if (notes === null) {
        item.Notes = null;
    } else if (typeof notes === 'string') {
        item.Notes = notes;
    }

    return item;
}

function normalizeDisplayOptions(raw: TaskJsonValue): TaskConfigurationDisplayOptions | undefined {
    if (!isPlainJsonObject(raw)) {
        return undefined;
    }
    const options: TaskConfigurationDisplayOptions = {};
    let hasAny = false;

    if (typeof raw['ShowStandardFieldsToggle'] === 'boolean') {
        options.ShowStandardFieldsToggle = raw['ShowStandardFieldsToggle'];
        hasAny = true;
    }
    if (typeof raw['HideDescription'] === 'boolean') {
        options.HideDescription = raw['HideDescription'];
        hasAny = true;
    }
    if (typeof raw['HideSubtasks'] === 'boolean') {
        options.HideSubtasks = raw['HideSubtasks'];
        hasAny = true;
    }
    if (typeof raw['HideTimeEffort'] === 'boolean') {
        options.HideTimeEffort = raw['HideTimeEffort'];
        hasAny = true;
    }
    const accentIcon = raw['AccentIcon'];
    if (accentIcon === null) {
        options.AccentIcon = null;
        hasAny = true;
    } else if (typeof accentIcon === 'string') {
        options.AccentIcon = accentIcon;
        hasAny = true;
    }
    const summaryLabel = raw['SummaryLabel'];
    if (summaryLabel === null) {
        options.SummaryLabel = null;
        hasAny = true;
    } else if (typeof summaryLabel === 'string') {
        options.SummaryLabel = summaryLabel;
        hasAny = true;
    }

    return hasAny ? options : undefined;
}

/**
 * Normalizes and defensively clones a {@link TaskConfiguration} object, discarding
 * invalid fields and prototype-pollution keys without mutating the input.
 */
export function NormalizeTaskConfigurationObject(config: TaskConfiguration | null | undefined): TaskConfiguration {
    if (!config || typeof config !== 'object' || Array.isArray(config)) {
        return {};
    }

    const normalized: TaskConfiguration = {};

    if (typeof config.SchemaVersion === 'number' && Number.isInteger(config.SchemaVersion) && config.SchemaVersion > 0) {
        normalized.SchemaVersion = config.SchemaVersion;
    }

    if (config.TypeAttributes !== undefined) {
        const clonedAttrs = CloneTaskJsonValue(config.TypeAttributes);
        if (clonedAttrs !== undefined && isPlainJsonObject(clonedAttrs)) {
            normalized.TypeAttributes = clonedAttrs;
        }
    }

    if (Array.isArray(config.Checklist)) {
        const items: TaskConfigurationChecklistItem[] = [];
        for (const rawItem of config.Checklist) {
            if (rawItem && typeof rawItem === 'object' && !Array.isArray(rawItem)) {
                const candidate: TaskJsonObject = {
                    ID: rawItem.ID,
                    Title: rawItem.Title,
                    Completed: rawItem.Completed,
                };
                if (rawItem.CompletedAt !== undefined) {
                    candidate['CompletedAt'] = rawItem.CompletedAt;
                }
                if (rawItem.CompletedByPersonID !== undefined) {
                    candidate['CompletedByPersonID'] = rawItem.CompletedByPersonID;
                }
                if (rawItem.Sequence !== undefined) {
                    candidate['Sequence'] = rawItem.Sequence;
                }
                if (rawItem.Notes !== undefined) {
                    candidate['Notes'] = rawItem.Notes;
                }
                const clean = normalizeChecklistItem(candidate);
                if (clean) {
                    items.push(clean);
                }
            }
        }
        normalized.Checklist = items;
    }

    if (config.DisplayOptions !== undefined && config.DisplayOptions !== null && typeof config.DisplayOptions === 'object' && !Array.isArray(config.DisplayOptions)) {
        const candidate: TaskJsonObject = {};
        if (config.DisplayOptions.ShowStandardFieldsToggle !== undefined) {
            candidate['ShowStandardFieldsToggle'] = config.DisplayOptions.ShowStandardFieldsToggle;
        }
        if (config.DisplayOptions.HideDescription !== undefined) {
            candidate['HideDescription'] = config.DisplayOptions.HideDescription;
        }
        if (config.DisplayOptions.HideSubtasks !== undefined) {
            candidate['HideSubtasks'] = config.DisplayOptions.HideSubtasks;
        }
        if (config.DisplayOptions.HideTimeEffort !== undefined) {
            candidate['HideTimeEffort'] = config.DisplayOptions.HideTimeEffort;
        }
        if (config.DisplayOptions.AccentIcon !== undefined) {
            candidate['AccentIcon'] = config.DisplayOptions.AccentIcon;
        }
        if (config.DisplayOptions.SummaryLabel !== undefined) {
            candidate['SummaryLabel'] = config.DisplayOptions.SummaryLabel;
        }
        const cleanDisplay = normalizeDisplayOptions(candidate);
        if (cleanDisplay) {
            normalized.DisplayOptions = cleanDisplay;
        }
    }

    return normalized;
}

/**
 * Defensively parses a raw `Task.Configuration` JSON string into a normalized
 * {@link TaskConfiguration}. Never throws on null, empty, corrupt, or non-object JSON.
 */
export function ParseTaskConfigurationJson(raw: string | null | undefined): TaskConfiguration {
    if (typeof raw !== 'string') {
        return {};
    }
    const trimmed = raw.trim();
    if (trimmed.length === 0) {
        return {};
    }

    let parsed: TaskJsonValue;
    try {
        parsed = JSON.parse(trimmed);
    } catch {
        return {};
    }

    if (!isPlainJsonObject(parsed)) {
        return {};
    }

    const result: TaskConfiguration = {};

    const schemaVersion = parsed['SchemaVersion'];
    if (typeof schemaVersion === 'number' && Number.isInteger(schemaVersion) && schemaVersion > 0) {
        result.SchemaVersion = schemaVersion;
    }

    const typeAttributes = parsed['TypeAttributes'];
    if (typeAttributes !== undefined && isPlainJsonObject(typeAttributes)) {
        const cloned = CloneTaskJsonValue(typeAttributes);
        if (cloned !== undefined && isPlainJsonObject(cloned)) {
            result.TypeAttributes = cloned;
        }
    }

    const checklist = parsed['Checklist'];
    if (Array.isArray(checklist)) {
        const items: TaskConfigurationChecklistItem[] = [];
        for (const entry of checklist) {
            const item = normalizeChecklistItem(entry);
            if (item) {
                items.push(item);
            }
        }
        result.Checklist = items;
    }

    const displayOptions = parsed['DisplayOptions'];
    if (displayOptions !== undefined) {
        const cleanDisplay = normalizeDisplayOptions(displayOptions);
        if (cleanDisplay) {
            result.DisplayOptions = cleanDisplay;
        }
    }

    return result;
}

/**
 * Serializes a {@link TaskConfiguration} object into a normalized JSON string.
 */
export function SerializeTaskConfigurationJson(config: TaskConfiguration): string {
    return JSON.stringify(NormalizeTaskConfigurationObject(config));
}
