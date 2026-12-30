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
 * Iteratively clones and sanitizes a JSON-compatible value without recursion, stripping
 * non-finite numbers, non-JSON runtime values, circular references, and prototype-pollution keys.
 * Uses an explicit heap stack with active-ancestor cycle tracking so deeply nested valid JSON
 * documents never overflow the JavaScript call stack and cyclic object graphs terminate safely.
 */
export function CloneTaskJsonValue(value: TaskJsonValue | undefined): TaskJsonValue | undefined {
    if (value === null || typeof value === 'string' || typeof value === 'boolean') {
        return value;
    }
    if (typeof value === 'number') {
        return Number.isFinite(value) ? value : undefined;
    }
    if (!Array.isArray(value) && !isPlainJsonObject(value)) {
        return undefined;
    }

    type ArrayWorkItem = { kind: 'array'; source: TaskJsonValue[]; target: TaskJsonValue[]; index: number };
    type ObjectWorkItem = { kind: 'object'; source: TaskJsonObject; target: TaskJsonObject; keys: string[]; index: number };

    const activeAncestors = new Set<object>();
    const root: TaskJsonValue = Array.isArray(value) ? [] : {};
    activeAncestors.add(value);
    const stack: Array<ArrayWorkItem | ObjectWorkItem> = [
        Array.isArray(value)
            ? { kind: 'array', source: value, target: root as TaskJsonValue[], index: 0 }
            : { kind: 'object', source: value, target: root as TaskJsonObject, keys: Object.keys(value), index: 0 },
    ];

    while (stack.length > 0) {
        const frame = stack[stack.length - 1];
        if (frame.kind === 'array') {
            if (frame.index >= frame.source.length) {
                activeAncestors.delete(frame.source);
                stack.pop();
                continue;
            }
            const item = frame.source[frame.index++];
            if (item === null || typeof item === 'string' || typeof item === 'boolean') {
                frame.target.push(item);
            } else if (typeof item === 'number') {
                if (Number.isFinite(item)) {
                    frame.target.push(item);
                }
            } else if (Array.isArray(item)) {
                if (activeAncestors.has(item)) {
                    continue;
                }
                const child: TaskJsonValue[] = [];
                frame.target.push(child);
                activeAncestors.add(item);
                stack.push({ kind: 'array', source: item, target: child, index: 0 });
            } else if (isPlainJsonObject(item)) {
                if (activeAncestors.has(item)) {
                    continue;
                }
                const child: TaskJsonObject = {};
                frame.target.push(child);
                activeAncestors.add(item);
                stack.push({ kind: 'object', source: item, target: child, keys: Object.keys(item), index: 0 });
            }
        } else {
            if (frame.index >= frame.keys.length) {
                activeAncestors.delete(frame.source);
                stack.pop();
                continue;
            }
            const key = frame.keys[frame.index++];
            if (FORBIDDEN_OBJECT_KEYS.has(key)) {
                continue;
            }
            const entry = frame.source[key];
            if (entry === null || typeof entry === 'string' || typeof entry === 'boolean') {
                frame.target[key] = entry;
            } else if (typeof entry === 'number') {
                if (Number.isFinite(entry)) {
                    frame.target[key] = entry;
                }
            } else if (Array.isArray(entry)) {
                if (activeAncestors.has(entry)) {
                    continue;
                }
                const child: TaskJsonValue[] = [];
                frame.target[key] = child;
                activeAncestors.add(entry);
                stack.push({ kind: 'array', source: entry, target: child, index: 0 });
            } else if (isPlainJsonObject(entry)) {
                if (activeAncestors.has(entry)) {
                    continue;
                }
                const child: TaskJsonObject = {};
                frame.target[key] = child;
                activeAncestors.add(entry);
                stack.push({ kind: 'object', source: entry, target: child, keys: Object.keys(entry), index: 0 });
            }
        }
    }

    return root;
}

/**
 * Iteratively serializes a normalized, acyclic {@link TaskJsonValue} without recursion
 * so deeply nested valid configurations serialize cleanly without overflowing the call stack.
 */
function stringifyTaskJsonValueIteratively(root: TaskJsonValue): string {
    if (root === null || typeof root !== 'object') {
        return JSON.stringify(root);
    }

    type ArrayFrame = { kind: 'array'; source: TaskJsonValue[]; index: number };
    type ObjectFrame = { kind: 'object'; source: TaskJsonObject; keys: string[]; index: number; emitted: number };

    const chunks: string[] = [];
    const stack: Array<ArrayFrame | ObjectFrame> = [];

    if (Array.isArray(root)) {
        chunks.push('[');
        stack.push({ kind: 'array', source: root, index: 0 });
    } else {
        chunks.push('{');
        stack.push({ kind: 'object', source: root, keys: Object.keys(root), index: 0, emitted: 0 });
    }

    while (stack.length > 0) {
        const frame = stack[stack.length - 1];
        if (frame.kind === 'array') {
            if (frame.index >= frame.source.length) {
                chunks.push(']');
                stack.pop();
                continue;
            }
            if (frame.index > 0) {
                chunks.push(',');
            }
            const item = frame.source[frame.index++];
            if (item === null || typeof item !== 'object') {
                chunks.push(JSON.stringify(item));
            } else if (Array.isArray(item)) {
                chunks.push('[');
                stack.push({ kind: 'array', source: item, index: 0 });
            } else {
                chunks.push('{');
                stack.push({ kind: 'object', source: item, keys: Object.keys(item), index: 0, emitted: 0 });
            }
        } else {
            if (frame.index >= frame.keys.length) {
                chunks.push('}');
                stack.pop();
                continue;
            }
            const key = frame.keys[frame.index++];
            const val = frame.source[key];
            if (val === undefined) {
                continue;
            }
            if (frame.emitted > 0) {
                chunks.push(',');
            }
            frame.emitted++;
            chunks.push(JSON.stringify(key), ':');
            if (val === null || typeof val !== 'object') {
                chunks.push(JSON.stringify(val));
            } else if (Array.isArray(val)) {
                chunks.push('[');
                stack.push({ kind: 'array', source: val, index: 0 });
            } else {
                chunks.push('{');
                stack.push({ kind: 'object', source: val, keys: Object.keys(val), index: 0, emitted: 0 });
            }
        }
    }

    return chunks.join('');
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

    try {
        const parsed: TaskJsonValue = JSON.parse(trimmed);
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
    } catch {
        return {};
    }
}

/**
 * Serializes a {@link TaskConfiguration} object into a normalized JSON string
 * using iterative traversal so deeply nested configurations never overflow the stack.
 */
export function SerializeTaskConfigurationJson(config: TaskConfiguration): string {
    const normalized = NormalizeTaskConfigurationObject(config);
    const jsonRoot: TaskJsonObject = {};
    if (normalized.SchemaVersion !== undefined) {
        jsonRoot['SchemaVersion'] = normalized.SchemaVersion;
    }
    if (normalized.TypeAttributes !== undefined) {
        jsonRoot['TypeAttributes'] = normalized.TypeAttributes;
    }
    if (normalized.Checklist !== undefined) {
        jsonRoot['Checklist'] = normalized.Checklist.map((item) => {
            const row: TaskJsonObject = {
                ID: item.ID,
                Title: item.Title,
                Completed: item.Completed,
            };
            if (item.CompletedAt !== undefined) {
                row['CompletedAt'] = item.CompletedAt;
            }
            if (item.CompletedByPersonID !== undefined) {
                row['CompletedByPersonID'] = item.CompletedByPersonID;
            }
            if (item.Sequence !== undefined) {
                row['Sequence'] = item.Sequence;
            }
            if (item.Notes !== undefined) {
                row['Notes'] = item.Notes;
            }
            return row;
        });
    }
    if (normalized.DisplayOptions !== undefined) {
        const display: TaskJsonObject = {};
        if (normalized.DisplayOptions.ShowStandardFieldsToggle !== undefined) {
            display['ShowStandardFieldsToggle'] = normalized.DisplayOptions.ShowStandardFieldsToggle;
        }
        if (normalized.DisplayOptions.HideDescription !== undefined) {
            display['HideDescription'] = normalized.DisplayOptions.HideDescription;
        }
        if (normalized.DisplayOptions.HideSubtasks !== undefined) {
            display['HideSubtasks'] = normalized.DisplayOptions.HideSubtasks;
        }
        if (normalized.DisplayOptions.HideTimeEffort !== undefined) {
            display['HideTimeEffort'] = normalized.DisplayOptions.HideTimeEffort;
        }
        if (normalized.DisplayOptions.AccentIcon !== undefined) {
            display['AccentIcon'] = normalized.DisplayOptions.AccentIcon;
        }
        if (normalized.DisplayOptions.SummaryLabel !== undefined) {
            display['SummaryLabel'] = normalized.DisplayOptions.SummaryLabel;
        }
        jsonRoot['DisplayOptions'] = display;
    }
    return stringifyTaskJsonValueIteratively(jsonRoot);
}
