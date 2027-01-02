import {
    CloneTaskJsonValue,
    NormalizeTaskConfigurationObject,
    ParseTaskConfigurationJson,
    SerializeTaskConfigurationJson,
    type TaskConfiguration,
    type TaskConfigurationChecklistItem,
    type TaskConfigurationDisplayOptions,
    type TaskJsonObject,
    type TaskJsonValue,
} from '@mj-biz-apps/tasks-entities';

export type {
    TaskJsonValue,
    TaskJsonObject,
    TaskConfigurationChecklistItem,
    TaskConfigurationDisplayOptions,
    TaskConfiguration,
};

/**
 * Defensively parses a raw `Task.Configuration` JSON string into a normalized
 * {@link TaskConfiguration}. Never throws on null, empty, malformed, or non-object JSON.
 */
export function ParseTaskConfiguration(raw: string | null | undefined): TaskConfiguration {
    return ParseTaskConfigurationJson(raw);
}

/**
 * Serializes a {@link TaskConfiguration} into a clean, normalized JSON string.
 */
export function SerializeTaskConfiguration(config: TaskConfiguration): string {
    return SerializeTaskConfigurationJson(config);
}

/**
 * Returns a defensive deep-cloned view of `config.TypeAttributes` narrowed to `Partial<T>`.
 * Mutating the returned object never mutates `config`.
 */
export function GetTaskTypeAttributes<T extends Record<string, TaskJsonValue>>(
    config: TaskConfiguration | null | undefined,
): Partial<T> {
    const normalized = NormalizeTaskConfigurationObject(config);
    if (!normalized.TypeAttributes) {
        return {};
    }
    return normalized.TypeAttributes as Partial<T>;
}

/**
 * Immutably merges `patch` entries into `config.TypeAttributes`, preserving all other
 * `TaskConfiguration` fields (`SchemaVersion`, `Checklist`, `DisplayOptions`) and never
 * mutating `config` or `patch`.
 */
export function MergeTaskTypeAttributes(
    config: TaskConfiguration | null | undefined,
    patch: Record<string, TaskJsonValue>,
): TaskConfiguration {
    const base = NormalizeTaskConfigurationObject(config);
    const clonedPatch = CloneTaskJsonValue(patch);
    const nextAttributes: TaskJsonObject = {
        ...(base.TypeAttributes ?? {}),
    };

    if (clonedPatch !== undefined && clonedPatch !== null && typeof clonedPatch === 'object' && !Array.isArray(clonedPatch)) {
        for (const key of Object.keys(clonedPatch)) {
            nextAttributes[key] = clonedPatch[key];
        }
    }

    return {
        ...base,
        TypeAttributes: nextAttributes,
    };
}

/**
 * Immutably merges a partial {@link TaskConfiguration} patch into an existing configuration:
 * - `SchemaVersion` replaces if provided
 * - `TypeAttributes` merges key-by-key into existing attributes (preserving untouched keys)
 * - `Checklist` replaces with a normalized copy if provided
 * - `DisplayOptions` shallow-merges into existing display options if provided
 */
export function MergeTaskConfiguration(
    config: TaskConfiguration | null | undefined,
    patch: Partial<TaskConfiguration> | null | undefined,
): TaskConfiguration {
    let next = NormalizeTaskConfigurationObject(config);
    if (!patch || typeof patch !== 'object') {
        return next;
    }

    const normalizedPatch = NormalizeTaskConfigurationObject(patch);

    if (normalizedPatch.SchemaVersion !== undefined) {
        next = { ...next, SchemaVersion: normalizedPatch.SchemaVersion };
    }
    if (patch.TypeAttributes !== undefined) {
        next = MergeTaskTypeAttributes(next, patch.TypeAttributes);
    }
    if (patch.Checklist !== undefined) {
        next = { ...next, Checklist: normalizedPatch.Checklist ?? [] };
    }
    if (patch.DisplayOptions !== undefined && normalizedPatch.DisplayOptions !== undefined) {
        next = {
            ...next,
            DisplayOptions: {
                ...(next.DisplayOptions ?? {}),
                ...normalizedPatch.DisplayOptions,
            },
        };
    }

    return next;
}
