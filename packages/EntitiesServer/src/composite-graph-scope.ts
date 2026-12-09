import { NormalizeUUID } from '@memberjunction/global';
import type {
    mjBizAppsTasksTaskCheckInEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksWorkReportEntity,
    mjBizAppsTasksWorkReportItemEntity,
} from '@mj-biz-apps/tasks-entities';

/**
 * In-flight parent entities currently executing a composite graph ValidateAsync() / Save().
 *
 * Scoped strictly via try/finally around the parent's own ValidateAsync() and Save() calls
 * using per-entity reference counts so re-entrant nesting (e.g., Save() invoking ValidateAsync()
 * before validating/saving child RelatedRecordCollection items) keeps the parent registered
 * until the outermost Save() exits. Child entity server subclasses check member identity
 * (`parent.Collection.Items.includes(child)`) before consulting an in-flight parent, making
 * it impossible for an unrelated standalone child save to observe or spoof an in-flight parent.
 */
const activeTaskGraphSaves = new Map<string, Map<mjBizAppsTasksTaskCheckInEntity, number>>();
const activeTaskGraphs = new Map<string, Map<mjBizAppsTasksTaskEntity, number>>();
const activeTaskGraphChildren = new Map<string, Map<object, number>>();
const activeWorkReportGraphs = new Map<string, Map<mjBizAppsTasksWorkReportEntity, number>>();

/**
 * Registers the check-in entities participating in a parent Task's composite graph save.
 * Returns a cleanup callback that MUST be invoked in a `finally` block.
 */
export function EnterTaskCheckInGraphScope(
    taskID: string | null | undefined,
    checkIns: readonly mjBizAppsTasksTaskCheckInEntity[],
): () => void {
    if (!taskID || checkIns.length === 0) {
        return () => {};
    }
    const key = NormalizeUUID(taskID);
    let counts = activeTaskGraphSaves.get(key);
    if (!counts) {
        counts = new Map();
        activeTaskGraphSaves.set(key, counts);
    }
    for (const ci of checkIns) {
        counts.set(ci, (counts.get(ci) ?? 0) + 1);
    }
    let released = false;
    return () => {
        if (released) return;
        released = true;
        const current = activeTaskGraphSaves.get(key);
        if (!current) return;
        for (const ci of checkIns) {
            const next = (current.get(ci) ?? 0) - 1;
            if (next <= 0) {
                current.delete(ci);
            } else {
                current.set(ci, next);
            }
        }
        if (current.size === 0) {
            activeTaskGraphSaves.delete(key);
        }
    };
}

/**
 * Returns true when `checkIn` is currently being saved as part of its parent Task's
 * composite `task.Save()` graph (so TaskCheckInEntityServer must NOT issue a recursive `parentTask.Save()`).
 */
export function IsCheckInInParentTaskGraph(
    taskID: string | null | undefined,
    checkIn: mjBizAppsTasksTaskCheckInEntity,
): boolean {
    if (!taskID) return false;
    const counts = activeTaskGraphSaves.get(NormalizeUUID(taskID));
    return counts ? (counts.get(checkIn) ?? 0) > 0 : false;
}

/**
 * Registers a brand-new (unsaved) Task currently executing ValidateAsync() or Save() so child
 * entities directly attached to its RelatedRecordCollections (`Assignments`, `Comments`, `CheckIns`,
 * `Links`, `TagLinks`, `Dependencies`, `Decisions`, `Activities`, `NotificationLogs`, `SubTasks`)
 * can validate against the unsaved in-flight parent Task without failing a DB read check.
 *
 * Saved tasks (`task.IsSaved === true`) are NEVER registered: their rows already exist in the
 * database, so every child attached to a saved task must pass normal DB task-readability checks
 * (preventing a clean saved Task from skipping `VerifyTasksReadable` for companion children).
 * Returns a cleanup callback that MUST be invoked in a `finally` block.
 */
export function EnterTaskGraphScope(
    task: mjBizAppsTasksTaskEntity,
): () => void {
    const id = task.ID;
    if (!id || task.IsSaved) {
        return () => {};
    }
    const key = NormalizeUUID(id);
    let counts = activeTaskGraphs.get(key);
    if (!counts) {
        counts = new Map();
        activeTaskGraphs.set(key, counts);
    }
    counts.set(task, (counts.get(task) ?? 0) + 1);
    let released = false;
    return () => {
        if (released) return;
        released = true;
        const current = activeTaskGraphs.get(key);
        if (!current) return;
        const next = (current.get(task) ?? 0) - 1;
        if (next <= 0) {
            current.delete(task);
        } else {
            current.set(task, next);
        }
        if (current.size === 0) {
            activeTaskGraphs.delete(key);
        }
    };
}

/**
 * Registers a single server-created child entity (such as an audit `TaskActivity` written by
 * `TaskEntityServer.logActivity()` right after saving a `Task` inside a `TransactionGroup`)
 * by exact object identity so its save validates cleanly without weakening external callers.
 */
export function EnterTaskGraphChildScope(
    taskID: string | null | undefined,
    child: object,
): () => void {
    if (!taskID) {
        return () => {};
    }
    const key = NormalizeUUID(taskID);
    let counts = activeTaskGraphChildren.get(key);
    if (!counts) {
        counts = new Map();
        activeTaskGraphChildren.set(key, counts);
    }
    counts.set(child, (counts.get(child) ?? 0) + 1);
    let released = false;
    return () => {
        if (released) return;
        released = true;
        const current = activeTaskGraphChildren.get(key);
        if (!current) return;
        const next = (current.get(child) ?? 0) - 1;
        if (next <= 0) {
            current.delete(child);
        } else {
            current.set(child, next);
        }
        if (current.size === 0) {
            activeTaskGraphChildren.delete(key);
        }
    };
}

/**
 * Finds the brand-new (unsaved) in-flight parent Task for `child` ONLY when that exact child
 * instance is a direct member of one of the parent's RelatedRecordCollections during the
 * parent's composite ValidateAsync/Save.
 *
 * Saved tasks (`task.IsSaved === true`) are NEVER returned: their rows already exist in the
 * database, so every child attached to a saved task must pass normal DB RLS checks. Standalone
 * child saves always receive `null`.
 */
export function FindInFlightParentTaskForChild(
    taskID: string | null | undefined,
    child: object,
): mjBizAppsTasksTaskEntity | null {
    if (!taskID) return null;
    const key = NormalizeUUID(taskID);
    const parents = activeTaskGraphs.get(key);
    if (!parents) return null;
    for (const [task, depth] of parents.entries()) {
        if (depth <= 0 || task.IsSaved) continue;
        const collections: ReadonlyArray<{ Items?: ReadonlyArray<unknown> } | undefined> = [
            task.Assignments,
            task.TagLinks,
            task.Links,
            task.Dependencies,
            task.Decisions,
            task.Comments,
            task.CheckIns,
            task.Activities,
            task.NotificationLogs,
            task.SubTasks,
        ];
        for (const col of collections) {
            if (Array.isArray(col?.Items) && col.Items.includes(child)) {
                return task;
            }
        }
    }
    return null;
}

/**
 * Returns true ONLY when `child` is either explicitly registered for `taskID` via
 * {@link EnterTaskGraphChildScope} OR is a direct member of one of an in-flight parent Task's
 * RelatedRecordCollections during the parent's composite ValidateAsync/Save.
 * Standalone saves of unrelated child records always receive `false`.
 */
export function IsChildInInFlightParentTaskGraph(
    taskID: string | null | undefined,
    child: object,
): boolean {
    if (!taskID) return false;
    const key = NormalizeUUID(taskID);
    const direct = activeTaskGraphChildren.get(key);
    if (direct && (direct.get(child) ?? 0) > 0) {
        return true;
    }
    return FindInFlightParentTaskForChild(taskID, child) !== null;
}

/**
 * Registers a WorkReport currently running ValidateAsync() or Save() with its `Items` collection.
 * Returns a cleanup callback that MUST be invoked in a `finally` block.
 */
export function EnterWorkReportGraphScope(
    report: mjBizAppsTasksWorkReportEntity,
): () => void {
    const id = report.ID;
    if (!id) {
        return () => {};
    }
    const key = NormalizeUUID(id);
    let counts = activeWorkReportGraphs.get(key);
    if (!counts) {
        counts = new Map();
        activeWorkReportGraphs.set(key, counts);
    }
    counts.set(report, (counts.get(report) ?? 0) + 1);
    let released = false;
    return () => {
        if (released) return;
        released = true;
        const current = activeWorkReportGraphs.get(key);
        if (!current) return;
        const next = (current.get(report) ?? 0) - 1;
        if (next <= 0) {
            current.delete(report);
        } else {
            current.set(report, next);
        }
        if (current.size === 0) {
            activeWorkReportGraphs.delete(key);
        }
    };
}

/**
 * Finds the in-flight parent WorkReport for a WorkReportItem ONLY when that exact item instance
 * is a member of the parent's `Items` RelatedRecordCollection during the parent's composite ValidateAsync/Save.
 * Standalone saves of unrelated WorkReportItems always receive `null` and must resolve the parent from the DB.
 */
export function FindInFlightParentWorkReportForItem(
    workReportID: string | null | undefined,
    item: mjBizAppsTasksWorkReportItemEntity,
): mjBizAppsTasksWorkReportEntity | null {
    if (!workReportID) return null;
    const counts = activeWorkReportGraphs.get(NormalizeUUID(workReportID));
    if (!counts) return null;
    for (const [report, depth] of counts.entries()) {
        if (depth <= 0) continue;
        const items = report.Items?.Items;
        if (Array.isArray(items) && items.includes(item)) {
            return report;
        }
    }
    return null;
}
