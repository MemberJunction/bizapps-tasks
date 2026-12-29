/**
 * Server-side row-level write and delete authorization helpers for `MJ_BizApps_Tasks: Tasks`
 * and all task-scoped child entities (`TaskComment`, `TaskAssignment`, `TaskActivity`,
 * `TaskCheckIn`, `TaskLink`, `TaskRiskAssessment`, `TaskTagLink`, `TaskDependency`,
 * `TaskDecision`, `TaskAgentRun`, `TaskTimer`, `TaskTimeEntry`, `TaskNotificationLog`).
 *
 * Why this exists alongside database RLS metadata:
 * - Every `RunView` against `MJ_BizApps_Tasks: Tasks` with `contextUser` enforces the
 *   active `ReadRLSFilterID` (`Tasks: Visible Tasks`) at the database layer:
 *   - `Private`: creator and direct assignees only;
 *   - `Team`: creator, assignees, root-task owner/assignees, and supervisors up `vwPersonReportingChain`;
 *   - `Organization`: Team visibility plus active members of `Task.OrganizationID`;
 *   - Administrators / Owners (roles without an RLS restriction) see all tasks normally.
 * - Verifying task readability here closes blind cross-user updates, blind deletes, parent-task
 *   hijacking, reparenting across tasks, and spoofed `OldValues___` payloads even before or
 *   independently of database metadata sync.
 *
 * Fail-closed contract:
 * - Only {@link IsSystemActor} bypasses task-visibility checks.
 * - Missing `ContextCurrentUser`, malformed UUIDs, failed `RunView` lookups, or missing rows
 *   always refuse the write or delete.
 */
import {
    BaseEntityResult,
    LogError,
    RunView,
    ValidationErrorInfo,
    ValidationErrorType,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import { GuidLiteral, TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import { IsSystemActor } from './ApprovalActor.js';
import { IsChildInInFlightParentTaskGraph } from './composite-graph-scope.js';

export const TASK_ENTITY_NAME = 'MJ_BizApps_Tasks: Tasks';

export interface EntityFieldSnapshot {
    CodeName: string;
    Name?: string;
    Dirty: boolean;
    OldValue: unknown;
    Value: unknown;
}

export interface GuardableEntityShape {
    ID?: string | null;
    IsSaved: boolean;
    EntityInfo?: { ID?: string; Name?: string } | null;
    ContextCurrentUser?: UserInfo | null;
    RunViewProviderToUse?: IRunViewProvider;
    TransactionGroup?: unknown;
    Fields?: ReadonlyArray<EntityFieldSnapshot>;
    GetFieldByName?: (name: string) => EntityFieldSnapshot | undefined;
    ResultHistory?: BaseEntityResult[];
    RegisterResultHistoryEntry?: (entry: BaseEntityResult) => void;
}

export interface VerifyTasksReadableParams {
    TaskIDs: ReadonlyArray<string | null | undefined>;
    User: UserInfo | null | undefined;
    RunViewProvider: IRunViewProvider | undefined;
    ChildEntity?: object;
    TransactionGroup?: unknown;
    OperationLabel?: string;
}

interface PendingTransactionItemShape {
    OperationType?: string;
    BaseEntity?: GuardableEntityShape | null;
    ExtraData?: { entityName?: string } | null;
}

interface TransactionGroupLike {
    Status?: string;
    PendingTransactions?: ReadonlyArray<PendingTransactionItemShape>;
    _pendingTransactions?: ReadonlyArray<PendingTransactionItemShape>;
}

export interface TaskChildAccessParams {
    Entity: GuardableEntityShape;
    ChildEntityName: string;
    TaskIdFields?: ReadonlyArray<string>;
    Operation: 'create' | 'update' | 'delete';
    Source: string;
}

/**
 * Reads a field's prior value (`OldValue`) when the field is dirty on a saved entity,
 * or null when the field has not changed.
 */
export function ReadPriorFieldValue(
    entity: GuardableEntityShape,
    fieldName: string,
): string | null {
    const field = findField(entity, fieldName);
    if (!entity.IsSaved || !field?.Dirty || field.OldValue == null) {
        return null;
    }
    const text = String(field.OldValue).trim();
    return text.length > 0 ? text : null;
}

/**
 * Reads the current string value of a named field on an entity.
 */
export function ReadCurrentFieldValue(
    entity: GuardableEntityShape,
    fieldName: string,
): string | null {
    const field = findField(entity, fieldName);
    if (field) {
        if (field.Value == null) return null;
        const text = String(field.Value).trim();
        return text.length > 0 ? text : null;
    }
    return null;
}

/**
 * Verifies that every non-empty task ID in `TaskIDs` exists and is readable by `User`
 * under `MJ_BizApps_Tasks: Tasks` row-level security.
 *
 * Returns `null` when allowed, or a refusal message when denied. Throws on infrastructure
 * errors so callers can fail closed with logging.
 */
export async function VerifyTasksReadable(
    params: VerifyTasksReadableParams,
): Promise<string | null> {
    const { User, RunViewProvider, ChildEntity, OperationLabel = 'modify' } = params;
    if (IsSystemActor(User)) {
        return null;
    }
    if (!User) {
        return `Cannot ${OperationLabel} this record without a signed-in user context.`;
    }

    const dedupedIds = collectDistinctIds(params.TaskIDs);
    if (dedupedIds.length === 0) {
        return `Cannot ${OperationLabel} this record: a valid TaskID is required.`;
    }

    for (const id of dedupedIds) {
        if (!IsValidUUID(id)) {
            return `Cannot ${OperationLabel} this record: TaskID '${id}' is not a valid ID.`;
        }
    }

    const txGroup =
        OperationLabel === 'delete'
            ? null
            : (params.TransactionGroup ?? readEntityTransactionGroup(ChildEntity));

    // Filter out any TaskID whose brand-new parent Task is either executing an in-flight
    // composite graph save owning `ChildEntity` or already queued as an unsaved Create in the
    // exact same TransactionGroup for the exact same user.
    const idsToQuery = dedupedIds.filter((id) => {
        if (ChildEntity && IsChildInInFlightParentTaskGraph(id, ChildEntity)) {
            return false;
        }
        if (txGroup && isPendingNewTaskInTransactionGroup(id, txGroup, User, ChildEntity)) {
            return false;
        }
        return true;
    });

    if (idsToQuery.length === 0) {
        return null;
    }

    const inList = idsToQuery.map((id) => GuidLiteral(id, 'TaskID')).join(', ');
    const res = await new RunView(RunViewProvider).RunView<{ ID: string }>(
        {
            EntityName: TASK_ENTITY_NAME,
            ExtraFilter: `ID IN (${inList})`,
            Fields: ['ID'],
            ResultType: 'simple',
            BypassCache: true,
        },
        User,
    );
    if (!res?.Success) {
        throw new Error(res?.ErrorMessage ?? 'the parent task access lookup returned no result');
    }

    const readable = new Set((res.Results ?? []).map((row) => NormalizeUUID(row.ID)));
    for (const id of idsToQuery) {
        if (!readable.has(NormalizeUUID(id))) {
            return 'The referenced task was not found, or you do not have access to it.';
        }
    }
    return null;
}

/**
 * Verifies create, update, or delete authorization for any task-scoped child entity
 * (`TaskComment`, `TaskAssignment`, `TaskActivity`, `TaskCheckIn`, `TaskLink`,
 * `TaskRiskAssessment`, `TaskTagLink`, `TaskDependency`, `TaskDecision`, `TaskAgentRun`,
 * `TaskTimer`, `TaskNotificationLog`).
 *
 * - On **create**: checks all current task FK columns (`TaskID`, plus `DependsOnTaskID` for dependencies).
 * - On **update / delete**: loads the authoritative existing child row from the database by `ID`
 *   (defeating spoofed `OldValues___` payloads), verifies the row is accessible, and checks ALL
 *   involved task IDs (DB values + prior dirty values + current values) so neither blind writes nor
 *   cross-task reparenting can bypass task visibility.
 */
export async function CheckTaskChildAccess(
    params: TaskChildAccessParams,
): Promise<string | null> {
    const { Entity, ChildEntityName, Operation, Source } = params;
    const taskIdFields = params.TaskIdFields ?? ['TaskID'];
    const user = Entity.ContextCurrentUser;

    if (IsSystemActor(user)) {
        return null;
    }
    if (!user) {
        return `Cannot ${Operation} this record without a signed-in user context.`;
    }

    try {
        const taskIdsToCheck: string[] = [];

        if (Operation === 'update' || Operation === 'delete') {
            const dbCheck = await loadAuthoritativeChildTaskIds(
                Entity,
                ChildEntityName,
                taskIdFields,
                user,
            );
            if (dbCheck.refusal) {
                return dbCheck.refusal;
            }
            taskIdsToCheck.push(...dbCheck.taskIds);
        }

        for (const fieldName of taskIdFields) {
            const currentVal = readEntityTaskIdField(Entity, fieldName);
            if (!currentVal) {
                return `Cannot ${Operation} this record: ${fieldName} is required.`;
            }
            taskIdsToCheck.push(currentVal);

            if (Operation === 'update') {
                const priorVal = ReadPriorFieldValue(Entity, fieldName);
                if (priorVal && !UUIDsEqual(priorVal, currentVal)) {
                    taskIdsToCheck.push(priorVal);
                }
            }
        }

        return await VerifyTasksReadable({
            TaskIDs: taskIdsToCheck,
            User: user,
            RunViewProvider: Entity.RunViewProviderToUse,
            ChildEntity: Operation === 'create' ? Entity : undefined,
            TransactionGroup: Operation === 'create' ? Entity.TransactionGroup : undefined,
            OperationLabel: Operation,
        });
    } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        LogError(`${Source}: task access check failed for ${ChildEntityName} (${Entity.ID ?? 'new'}): ${msg}`);
        return `Cannot ${Operation} this record: parent task access could not be verified (${msg}).`;
    }
}

/**
 * Records a refused delete on `entity.LatestResult` (so `LatestResult.CompleteMessage` carries
 * the reason to callers) and returns `false`.
 */
export function RecordEntityDeleteRefusal(
    entity: GuardableEntityShape,
    source: string,
    message: string,
): false {
    const entry = new BaseEntityResult(false, message, 'delete');
    entry.StartedAt = new Date();
    entry.EndedAt = new Date();
    entry.Errors = [new ValidationErrorInfo(source, message, null, ValidationErrorType.Failure)];
    entry.MessageIncludesErrors = true;
    if (typeof entity.RegisterResultHistoryEntry === 'function') {
        entity.RegisterResultHistoryEntry(entry);
    } else if (Array.isArray(entity.ResultHistory)) {
        entity.ResultHistory.push(entry);
    }
    return false;
}

/**
 * Loads the authoritative DB row for an existing child record so a caller cannot spoof
 * `OldValues___` to hide the true parent task ID during a blind update or delete.
 */
async function loadAuthoritativeChildTaskIds(
    entity: GuardableEntityShape,
    childEntityName: string,
    taskIdFields: ReadonlyArray<string>,
    user: UserInfo,
): Promise<{ taskIds: string[]; refusal: string | null }> {
    const id = entity.ID?.trim();
    if (!id || !IsValidUUID(id)) {
        return {
            taskIds: [],
            refusal: 'The record could not be verified: a valid record ID is required.',
        };
    }

    const res = await new RunView(entity.RunViewProviderToUse).RunView<Record<string, string | null>>(
        {
            EntityName: childEntityName,
            ExtraFilter: `ID = ${GuidLiteral(id, 'ID')}`,
            Fields: ['ID', ...taskIdFields],
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!res?.Success) {
        throw new Error(res?.ErrorMessage ?? `the ${childEntityName} lookup returned no result`);
    }

    const row = res.Results?.[0];
    if (!row) {
        return {
            taskIds: [],
            refusal: 'The record was not found, or you do not have access to its parent task.',
        };
    }

    const taskIds: string[] = [];
    for (const fieldName of taskIdFields) {
        const val = row[fieldName];
        if (typeof val === 'string' && val.trim().length > 0) {
            taskIds.push(val.trim());
        }
    }
    return { taskIds, refusal: null };
}

function findField(
    entity: GuardableEntityShape,
    fieldName: string,
): EntityFieldSnapshot | undefined {
    const fromGetter = typeof entity.GetFieldByName === 'function' ? entity.GetFieldByName(fieldName) : undefined;
    if (fromGetter) return fromGetter;
    return entity.Fields?.find((f) => f.CodeName === fieldName || f.Name === fieldName);
}

function readEntityTaskIdField(
    entity: GuardableEntityShape,
    fieldName: string,
): string | null {
    const fromField = ReadCurrentFieldValue(entity, fieldName);
    if (fromField) return fromField;
    // Fallback for test doubles or entity subclasses whose strongly-typed property is set
    // directly without populating `Fields`.
    const prop = Reflect.get(entity, fieldName);
    if (typeof prop === 'string' && prop.trim().length > 0) {
        return prop.trim();
    }
    return null;
}

function readEntityTransactionGroup(entity: object | undefined): unknown {
    if (!entity || typeof entity !== 'object') {
        return null;
    }
    return (entity as GuardableEntityShape).TransactionGroup ?? null;
}

/**
 * Returns true when `taskId` matches an unsaved `MJ_BizApps_Tasks: Tasks` entity already queued
 * as a `Create` item in the exact same active `TransactionGroup` for the exact same user.
 */
function isPendingNewTaskInTransactionGroup(
    taskId: string,
    txGroup: unknown,
    user: UserInfo,
    childEntity: object | undefined,
): boolean {
    if (!txGroup || typeof txGroup !== 'object') {
        return false;
    }
    const userId = user.ID?.trim();
    if (!userId) {
        return false;
    }
    const group = txGroup as TransactionGroupLike;
    if (typeof group.Status === 'string' && group.Status !== 'Pending' && group.Status !== 'In Progress') {
        return false;
    }
    const pendingItems = Array.isArray(group.PendingTransactions)
        ? group.PendingTransactions
        : Array.isArray(group._pendingTransactions)
          ? group._pendingTransactions
          : null;
    if (!pendingItems || pendingItems.length === 0) {
        return false;
    }

    for (const item of pendingItems) {
        if (!item || item.OperationType !== 'Create') {
            continue;
        }
        const pendingEntity = item.BaseEntity;
        if (!pendingEntity || typeof pendingEntity !== 'object' || pendingEntity === childEntity) {
            continue;
        }
        if (pendingEntity.IsSaved !== false) {
            continue;
        }
        if (pendingEntity.TransactionGroup !== txGroup) {
            continue;
        }
        const entityName = pendingEntity.EntityInfo?.Name ?? item.ExtraData?.entityName;
        if (entityName !== TASK_ENTITY_NAME) {
            continue;
        }
        const pendingUserId = pendingEntity.ContextCurrentUser?.ID?.trim();
        if (!pendingUserId || !UUIDsEqual(pendingUserId, userId)) {
            continue;
        }
        const pendingTaskId = readEntityTaskIdField(pendingEntity, 'ID');
        if (pendingTaskId && UUIDsEqual(pendingTaskId, taskId)) {
            return true;
        }
    }
    return false;
}

function collectDistinctIds(ids: ReadonlyArray<string | null | undefined>): string[] {
    const seen = new Set<string>();
    const out: string[] = [];
    for (const raw of ids) {
        if (!raw) continue;
        const trimmed = raw.trim();
        if (trimmed.length === 0) continue;
        const key = NormalizeUUID(trimmed);
        if (seen.has(key)) continue;
        seen.add(key);
        out.push(trimmed);
    }
    return out;
}
