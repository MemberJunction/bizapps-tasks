import { CompositeKey, Metadata, type IMetadataProvider } from '@memberjunction/core';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import { TasksEngineBase } from '@mj-biz-apps/tasks-core';
import type { TaskAssignmentStatusValue } from '@mj-biz-apps/tasks-ng-widgets';
import { PEOPLE_ENTITY } from '../current-person';
import { ROLES_ENTITY, RoleAssigneeName, TASK_ASSIGNMENTS_ENTITY } from '../role-assignees';
import { CreateTasksRunView, EnsureTasksEngineLoaded } from '../tasks-engine.helper';

/** Resolved display projection for a single `TaskAssignment` row inside Task form panels. */
export interface TaskFormAssigneeItem {
    AssignmentID: string;
    AssigneeEntityID: string;
    AssigneeEntityName: string;
    AssigneeRecordID: string;
    DisplayName: string;
    RoleID: string | null;
    RoleName: string;
    Status: TaskAssignmentStatusValue;
    IsRole: boolean;
}

interface RawTaskAssignmentRow {
    ID: string;
    AssigneeEntityID: string;
    AssigneeRecordID: string;
    RoleID: string | null;
    Status: TaskAssignmentStatusValue | null;
}

type TaskAssignmentsChangedListener = (taskId: string) => void;
const assignmentChangeListeners = new Set<TaskAssignmentsChangedListener>();

/** Subscribe to Task assignment changes made from inline Task form panels. */
export function OnTaskAssignmentsChanged(listener: TaskAssignmentsChangedListener): () => void {
    assignmentChangeListeners.add(listener);
    return () => {
        assignmentChangeListeners.delete(listener);
    };
}

/** Notify subscribed Task form panels (e.g. `TaskHeaderPanel`) that a task's assignments changed. */
export function NotifyTaskAssignmentsChanged(taskId: string): void {
    if (!taskId) return;
    for (const listener of assignmentChangeListeners) {
        try {
            listener(taskId);
        } catch {
            // Isolate listener errors so sibling panels still refresh
        }
    }
}

/**
 * Loads and resolves all assignees (`MJ_BizApps_Tasks: Task Assignments`) for a Task record
 * using RLS-safe `ResultType: 'simple'` queries and `TasksEngineBase` cached People/TaskRoles lookups.
 */
export async function LoadTaskAssigneesForForm(
    taskId: string | null | undefined,
    provider?: IMetadataProvider | null,
): Promise<TaskFormAssigneeItem[]> {
    if (!taskId || !IsValidUUID(taskId)) {
        return [];
    }

    const effectiveProvider = provider ?? Metadata.Provider;
    const engine = await EnsureTasksEngineLoaded(effectiveProvider);
    if (!engine.CanReadEntity(TASK_ASSIGNMENTS_ENTITY, effectiveProvider)) {
        return [];
    }

    const rv = CreateTasksRunView(effectiveProvider);
    const res = await rv.RunView<RawTaskAssignmentRow>({
        EntityName: TASK_ASSIGNMENTS_ENTITY,
        ExtraFilter: `TaskID = '${EscapeSQLString(taskId)}'`,
        Fields: ['ID', 'AssigneeEntityID', 'AssigneeRecordID', 'RoleID', 'Status'],
        OrderBy: '__mj_CreatedAt ASC',
        ResultType: 'simple',
    });
    if (!res?.Success || !Array.isArray(res.Results) || res.Results.length === 0) {
        return [];
    }

    const rows = res.Results;
    const peopleEntityID = effectiveProvider?.EntityByName?.(PEOPLE_ENTITY)?.ID ?? null;
    const rolesEntityID = effectiveProvider?.EntityByName?.(ROLES_ENTITY)?.ID ?? null;

    const personIds: string[] = [];
    const otherLookups: Array<{ EntityName: string; RecordID: string }> = [];

    for (const row of rows) {
        const isRole = Boolean(rolesEntityID && UUIDsEqual(row.AssigneeEntityID, rolesEntityID));
        const isPerson = !isRole && (!peopleEntityID || UUIDsEqual(row.AssigneeEntityID, peopleEntityID));
        if (isPerson) {
            if (IsValidUUID(row.AssigneeRecordID)) {
                personIds.push(row.AssigneeRecordID);
            }
        } else if (!isRole) {
            const entityName = effectiveProvider?.EntityByID?.(row.AssigneeEntityID)?.Name;
            if (entityName && row.AssigneeRecordID) {
                otherLookups.push({ EntityName: entityName, RecordID: row.AssigneeRecordID });
            }
        }
    }

    const [peopleMap, otherNamesMap] = await Promise.all([
        personIds.length > 0
            ? TasksEngineBase.Instance.GetOrLoadPeopleByIds(personIds, effectiveProvider).catch(() => new Map())
            : Promise.resolve(new Map()),
        resolveOtherAssigneeNames(otherLookups, effectiveProvider),
    ]);

    return rows.map((row) => {
        const entity = effectiveProvider?.EntityByID?.(row.AssigneeEntityID);
        const entityName = entity?.Name || PEOPLE_ENTITY;
        const isRole = Boolean(rolesEntityID && UUIDsEqual(row.AssigneeEntityID, rolesEntityID));
        const normRecordId = NormalizeUUID(row.AssigneeRecordID);
        const person = peopleMap.get(normRecordId);
        const personName = person ? (person.FullName || `${person.FirstName ?? ''} ${person.LastName ?? ''}`.trim()) : '';
        const roleName = isRole ? RoleAssigneeName(row.AssigneeEntityID, row.AssigneeRecordID, effectiveProvider) : null;
        const otherName = otherNamesMap.get(`${entityName.toLowerCase()}|${normRecordId}`);

        return {
            AssignmentID: row.ID,
            AssigneeEntityID: row.AssigneeEntityID,
            AssigneeEntityName: entityName,
            AssigneeRecordID: row.AssigneeRecordID,
            DisplayName: personName || roleName || otherName || row.AssigneeRecordID,
            RoleID: row.RoleID ?? null,
            RoleName: row.RoleID ? (engine.TaskRoleById(row.RoleID)?.Name ?? '') : '',
            Status: row.Status ?? 'Pending',
            IsRole: isRole,
        };
    });
}

async function resolveOtherAssigneeNames(
    lookups: ReadonlyArray<{ EntityName: string; RecordID: string }>,
    provider?: IMetadataProvider | null,
): Promise<Map<string, string>> {
    const map = new Map<string, string>();
    if (lookups.length === 0 || !provider || typeof provider.GetEntityRecordNames !== 'function') {
        return map;
    }
    try {
        const results = await provider.GetEntityRecordNames(
            lookups.map((item) => ({
                EntityName: item.EntityName,
                CompositeKey: CompositeKey.FromID(item.RecordID),
            })),
        );
        for (const r of results ?? []) {
            const id = r.CompositeKey?.GetValueByIndex(0);
            if (r.Success && r.RecordName && id != null) {
                map.set(`${r.EntityName.toLowerCase()}|${NormalizeUUID(String(id))}`, r.RecordName);
            }
        }
    } catch {
        // Fallback to raw ID if record-name resolution fails
    }
    return map;
}
