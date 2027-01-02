/**
 * @fileoverview Server-side execution engine for Task Type lifecycle automation hooks.
 *
 * Supports declarative `OnCreate`, `OnComplete`, `OnStatusChange`, `OnEnterStatus`, `OnExitStatus`,
 * `OnCancel`, `OnReject`, and `OnPercentChange` hooks configured on `MJ_BizApps_Tasks: Task Types`
 * and `MJ_BizApps_Tasks: Task Type Status` with:
 * - Strict status-transition predicates (`OnComplete` / `OnCancel` / `OnReject` fire strictly when
 *   transitioning from an established non-terminal status, never on re-saves or terminal-to-terminal edits).
 * - Cycle & recursion protection via native `node:async_hooks` `AsyncLocalStorage` (direct re-entry
 *   guard + configurable `TasksLimits.RunawayGuards.MaxLifecycleHookDepth` ceiling).
 * - Provider-isolated, user-and-event-scoped in-flight deduplication (`WeakMap<object, Set<string>>`
 *   keyed by provider, cleaned unconditionally in `finally`).
 * - Provider-scoped Action resolution (never leaks another provider's cached Action metadata).
 * - Explicit `ContextUser` enforcement and fail-closed FLS projection (`ProjectEntityValuesForUser`)
 *   against the authoritative Tasks `EntityInfo`, applied to EVERY task-derived action parameter
 *   and envelope field.
 * - Configurable fail mode (`'NonBlocking'` default with sanitized diagnostic `TaskActivity` audit
 *   recording, or `'Strict'` throwing {@link TaskLifecycleHookError}).
 * - Automatic idempotent capture of accessible `MJ: Artifacts` from hook output parameters into
 *   `MJ_BizApps_Tasks: Task Links`.
 *
 * @module @mj-biz-apps/tasks-entities-server
 */

import { AsyncLocalStorage } from 'node:async_hooks';
import {
    LogError,
    LogStatus,
    ProjectEntityValuesForUser,
    type EntityInfo,
    type IEntityDataProvider,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { ActionEngineServer } from '@memberjunction/actions';
import { BaseSingleton, GetGlobalObjectStore, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import { TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import {
    TASK_ENTITY_NAMES,
    type mjBizAppsTasksTaskActivityEntity,
    type mjBizAppsTasksTaskEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    ExtractArtifactsDetailedFromActionResult,
    LinkArtifactsToTask,
    type TaskArtifactLinkProvider,
    type TaskHookActionResultPayload,
    type TaskLinkedArtifactRecord,
} from './TaskArtifactLinkHelper.js';

/** Action hook trigger types supported on `TaskType` and `TaskTypeStatus`. */
export type TaskActionHookType =
    | 'OnCreate'
    | 'OnStatusChange'
    | 'OnEnterStatus'
    | 'OnExitStatus'
    | 'OnComplete'
    | 'OnCancel'
    | 'OnReject'
    | 'OnPercentChange';

/** Failure propagation strategy for lifecycle hook invocations. */
export type TaskHookFailMode = 'NonBlocking' | 'Strict';

/** Structured reason a lifecycle hook invocation was skipped without running the Action. */
export type TaskHookSkipReason =
    | 'missing_context_user'
    | 'missing_entity_metadata'
    | 'action_not_found'
    | 'recursion_guard'
    | 'max_depth_exceeded'
    | 'duplicate_in_flight';

/** Sanitized failure category persisted to shared `TaskActivity` records without exposing raw errors. */
export type TaskHookFailureCategory =
    | 'action_not_found'
    | 'action_failed'
    | 'action_exception'
    | 'artifact_link_failed'
    | 'fls_projection_failed';

/** Lifecycle snapshot captured pre-save to drive post-save audit logging and action triggers. */
export interface TaskLifecycleContext {
    isNew: boolean;
    statusChanged: boolean;
    typeStatusChanged: boolean;
    pctChanged: boolean;
    priorityChanged: boolean;
    dueChanged: boolean;
    oldStatus: mjBizAppsTasksTaskEntity['Status'] | null;
    newStatus: mjBizAppsTasksTaskEntity['Status'];
    oldTypeStatusID: string | null;
    newTypeStatusID: string | null;
    oldPct: number | null;
    newPct: number | null;
    oldPriority: mjBizAppsTasksTaskEntity['Priority'] | null;
    newPriority: mjBizAppsTasksTaskEntity['Priority'];
    oldDue: Date | null;
    newDue: Date | null;
    typeID: string | null;
    /** Globally unique logical save identity scoping in-flight deduplication to one committed transition. */
    logicalEventID?: string;
}

/** Result of a single lifecycle action hook invocation. */
export interface TaskActionHookResult {
    Invoked: boolean;
    Success?: boolean;
    PartialFailure?: boolean;
    Message?: string;
    HookType?: TaskActionHookType;
    ActionID?: string;
    ActionName?: string;
    SkippedReason?: TaskHookSkipReason;
    FailureCategory?: TaskHookFailureCategory;
    CorrelationID?: string;
    LinkedArtifacts?: TaskLinkedArtifactRecord[];
    ArtifactLinkErrors?: string[];
    DiagnosticLogged?: boolean;
}

/** Optional behavioral overrides for executing a lifecycle hook. */
export interface TaskLifecycleHookOptions {
    /** `'NonBlocking'` (default) logs diagnostics without throwing; `'Strict'` throws {@link TaskLifecycleHookError}. */
    FailMode?: TaskHookFailMode;
    /** When true (default), writes a sanitized diagnostic `TaskActivity` row when a hook fails. */
    RecordDiagnosticOnFailure?: boolean;
    /** When true (default), automatically links accessible `MJ: Artifacts` emitted by hook output parameters. */
    AutoLinkArtifacts?: boolean;
    /** Optional caller-provided idempotency key namespaced onto the provider/user/task/hook/action/event tuple. */
    IdempotencyKey?: string;
    /** Optional logical event identifier distinguishing distinct sequential or cross-instance transitions. */
    LogicalEventID?: string;
}

/** Field value bag captured from a committed task record. */
export type TaskFieldValueBag = Record<string, string | number | boolean | Date | null | undefined>;

/** Minimal immutable task snapshot required by {@link TaskLifecycleHookEngine.InvokeAction}. */
export interface TaskHookSubject {
    ID: string;
    Name: string;
    Status: mjBizAppsTasksTaskEntity['Status'];
    TaskTypeStatusID: string | null;
    PercentComplete: number | null;
    Priority: mjBizAppsTasksTaskEntity['Priority'];
    DueAt: Date | null;
    EntityInfo?: EntityInfo | null;
    GetAll(): TaskFieldValueBag;
}

/** Parameters for {@link TaskLifecycleHookEngine.InvokeAction}. */
export interface InvokeTaskLifecycleHookParams {
    Task: TaskHookSubject;
    ActionID: string;
    HookType: TaskActionHookType;
    TaskTypeCode: string;
    TaskTypeStatusCode: string | null;
    PreviousStatus: string | null;
    ContextUser: UserInfo | null | undefined;
    Provider: IEntityDataProvider & IMetadataProvider & IRunViewProvider;
    RunViewProvider?: IRunViewProvider;
    Options?: TaskLifecycleHookOptions;
}

/** Typed error thrown when a lifecycle hook fails under `FailMode: 'Strict'`. */
export class TaskLifecycleHookError extends Error {
    public readonly HookType: TaskActionHookType;
    public readonly ActionID: string;
    public readonly TaskID: string;
    public readonly FailureCategory: TaskHookFailureCategory;
    public readonly CorrelationID: string;
    public readonly CauseMessage: string;

    public constructor(
        hookType: TaskActionHookType,
        actionID: string,
        taskID: string,
        causeMessage: string,
        failureCategory: TaskHookFailureCategory = 'action_failed',
        correlationID = '',
    ) {
        super(`Task lifecycle hook ${hookType} (action ${actionID}) failed for task ${taskID}: ${causeMessage}`);
        this.name = 'TaskLifecycleHookError';
        this.HookType = hookType;
        this.ActionID = actionID;
        this.TaskID = taskID;
        this.FailureCategory = failureCategory;
        this.CorrelationID = correlationID;
        this.CauseMessage = causeMessage;
    }
}

interface HookExecutionFrame {
    readonly Depth: number;
    readonly ActiveCycles: ReadonlySet<string>;
}

const hookExecutionContext = new AsyncLocalStorage<HookExecutionFrame>();
const SINGLETON_KEY = '___SINGLETON__TaskLifecycleHookEngine';
const ACTIONS_ENTITY_NAME = 'MJ: Actions';
const TERMINAL_TASK_STATUSES: ReadonlySet<string> = new Set(['Completed', 'Cancelled']);

let correlationCounter = 0;
let logicalEventCounter = 0;

function generateCorrelationID(): string {
    correlationCounter = (correlationCounter + 1) % 1_000_000;
    return `hook-${Date.now().toString(36)}-${correlationCounter.toString(36)}`;
}

/**
 * Generates a process-wide unique logical event identifier for a committed task save so
 * two separately loaded instances of the same task never collide on event identity.
 */
export function NextTaskLogicalEventID(taskID: string): string {
    logicalEventCounter++;
    return `${normalizeKeyPart(taskID)}:${Date.now().toString(36)}:${logicalEventCounter.toString(36)}`;
}

function normalizeKeyPart(value: string | null | undefined): string {
    if (typeof value !== 'string' || value.trim().length === 0) {
        return '';
    }
    return IsValidUUID(value) ? NormalizeUUID(value) : value.trim().toLowerCase();
}

function buildCycleKey(
    providerId: number,
    taskID: string,
    hookType: TaskActionHookType,
    actionID: string,
): string {
    return `${providerId}|${normalizeKeyPart(taskID)}|${hookType}|${normalizeKeyPart(actionID)}`;
}

function buildInFlightKey(
    userID: string,
    taskID: string,
    hookType: TaskActionHookType,
    actionID: string,
    logicalEventID?: string,
    idempotencyKey?: string,
): string {
    const base = `${normalizeKeyPart(userID)}|${normalizeKeyPart(taskID)}|${hookType}|${normalizeKeyPart(actionID)}`;
    const eventPart = logicalEventID?.trim() ? `evt:${logicalEventID.trim()}` : 'evt:none';
    const idemPart = idempotencyKey?.trim() ? `|idem:${idempotencyKey.trim()}` : '';
    return `${base}|${eventPart}${idemPart}`;
}

function diagnosticActivityTypeForHook(
    hookType: TaskActionHookType,
): mjBizAppsTasksTaskActivityEntity['ActivityType'] {
    switch (hookType) {
        case 'OnCreate':
            return 'Created';
        case 'OnComplete':
            return 'Completed';
        default:
            return 'StatusChange';
    }
}

function asStringOrEmpty(value: TaskFieldValueBag[string]): string {
    return typeof value === 'string' ? value : '';
}

function asNullableString(value: TaskFieldValueBag[string]): string | null {
    return typeof value === 'string' ? value : null;
}

function asNullableNumber(value: TaskFieldValueBag[string]): number | null {
    return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

function asNullableDate(value: TaskFieldValueBag[string]): Date | null {
    if (value instanceof Date) {
        return value;
    }
    if (typeof value === 'string' && value.trim().length > 0) {
        const parsed = new Date(value);
        return Number.isNaN(parsed.getTime()) ? null : parsed;
    }
    return null;
}

function hasProjectedField(bag: TaskFieldValueBag, fieldName: string): boolean {
    return Object.prototype.hasOwnProperty.call(bag, fieldName);
}

/**
 * Pure transition predicate for `OnCreate`: fires strictly on newly created tasks.
 */
export function ShouldFireOnCreateHook(ctx: TaskLifecycleContext): boolean {
    return ctx.isNew;
}

/**
 * Pure transition predicate for `OnComplete`: fires strictly when an existing task transitions
 * INTO `'Completed'` from an established non-terminal status (`Open`, `InProgress`, `Blocked`, etc.).
 *
 * Rejects creation-in-Completed, indeterminate `oldStatus === null`, already-Completed re-saves,
 * and terminal-to-terminal (`Cancelled -> Completed`) transitions.
 */
export function ShouldFireOnCompleteHook(
    ctx: TaskLifecycleContext,
    currentStatus: mjBizAppsTasksTaskEntity['Status'],
): boolean {
    if (ctx.isNew || !ctx.statusChanged) {
        return false;
    }
    if (currentStatus !== 'Completed') {
        return false;
    }
    return ctx.oldStatus !== null && !TERMINAL_TASK_STATUSES.has(ctx.oldStatus);
}

/**
 * Pure transition predicate for `OnCancel` / `OnReject`: fires strictly when an existing task
 * transitions INTO `'Cancelled'` from an established non-terminal status.
 *
 * Rejects creation-in-Cancelled, indeterminate `oldStatus === null`, already-Cancelled re-saves,
 * and terminal-to-terminal (`Completed -> Cancelled`) transitions.
 */
export function ShouldFireOnCancelOrRejectHook(
    ctx: TaskLifecycleContext,
    currentStatus: mjBizAppsTasksTaskEntity['Status'],
): boolean {
    if (ctx.isNew || !ctx.statusChanged) {
        return false;
    }
    if (currentStatus !== 'Cancelled') {
        return false;
    }
    return ctx.oldStatus !== null && !TERMINAL_TASK_STATUSES.has(ctx.oldStatus);
}

/**
 * Captures an immutable {@link TaskHookSubject} snapshot of a task entity's committed fields
 * right after persistence so deferred post-commit hook dispatch never observes later mutations.
 */
export function CaptureImmutableTaskHookSnapshot(
    task: TaskHookSubject,
    entityInfo?: EntityInfo | null,
): TaskHookSubject {
    // fls-guard: raw snapshot is immediately projected through ProjectEntityValuesForUser inside TaskLifecycleHookEngine before any external use
    const sourceBag: TaskFieldValueBag =
        typeof task.GetAll === 'function'
            ? task.GetAll()
            : {
                  ID: task.ID,
                  Name: task.Name,
                  Status: task.Status,
                  TaskTypeStatusID: task.TaskTypeStatusID,
                  PercentComplete: task.PercentComplete,
                  Priority: task.Priority,
                  DueAt: task.DueAt,
              };
    const rawValues: TaskFieldValueBag = {};
    for (const [k, v] of Object.entries(sourceBag)) {
        rawValues[k] = v instanceof Date ? new Date(v.getTime()) : v;
    }
    const frozenBag: TaskFieldValueBag = Object.freeze(rawValues);
    const capturedEntityInfo = entityInfo ?? task.EntityInfo ?? null;
    const id = asStringOrEmpty(frozenBag['ID']) || task.ID;
    const name = asStringOrEmpty(frozenBag['Name']);
    const status = (asStringOrEmpty(frozenBag['Status']) || task.Status) as mjBizAppsTasksTaskEntity['Status'];
    const taskTypeStatusID = asNullableString(frozenBag['TaskTypeStatusID']);
    const percentComplete = asNullableNumber(frozenBag['PercentComplete']);
    const priority = (asStringOrEmpty(frozenBag['Priority']) || task.Priority) as mjBizAppsTasksTaskEntity['Priority'];
    const dueAt = asNullableDate(frozenBag['DueAt']);

    return {
        ID: id,
        Name: name,
        Status: status,
        TaskTypeStatusID: taskTypeStatusID,
        PercentComplete: percentComplete,
        Priority: priority,
        DueAt: dueAt,
        EntityInfo: capturedEntityInfo,
        GetAll: () => ({ ...frozenBag }),
    };
}

/**
 * Singleton execution engine for Task Type lifecycle automation hooks.
 *
 * Uses lazy initialization of its internal WeakMaps so even reflective re-construction
 * (`Reflect.construct`) returning the cached singleton instance can never reset in-flight state.
 */
export class TaskLifecycleHookEngine extends BaseSingleton<TaskLifecycleHookEngine> {
    private inFlightByProvider?: WeakMap<object, Set<string>>;
    private providerIds?: WeakMap<object, number>;
    private nextProviderId?: number;

    protected constructor() {
        super();
        this.inFlightByProvider ??= new WeakMap<object, Set<string>>();
        this.providerIds ??= new WeakMap<object, number>();
        this.nextProviderId ??= 1;
    }

    public static get Instance(): TaskLifecycleHookEngine {
        const g = GetGlobalObjectStore();
        if (g && g[SINGLETON_KEY]) {
            return g[SINGLETON_KEY] as TaskLifecycleHookEngine;
        }
        return new TaskLifecycleHookEngine();
    }

    /** Returns the current nested hook execution depth in this async call chain (`0` at top level). */
    public GetCurrentDepth(): number {
        return hookExecutionContext.getStore()?.Depth ?? 0;
    }

    /**
     * Executes a single configured lifecycle Action with recursion/cycle guards, provider-scoped
     * in-flight deduplication, explicit `ContextUser` + fail-closed FLS projection, provider-isolated
     * Action resolution, accessible linked-artifact capture, and sanitized diagnostic logging.
     */
    public async InvokeAction(params: InvokeTaskLifecycleHookParams): Promise<TaskActionHookResult> {
        const failMode: TaskHookFailMode = params.Options?.FailMode ?? 'NonBlocking';
        const recordDiagnosticOnFailure = params.Options?.RecordDiagnosticOnFailure !== false;
        const autoLinkArtifacts = params.Options?.AutoLinkArtifacts !== false;
        const correlationID = generateCorrelationID();

        const contextUser = params.ContextUser;
        if (!contextUser) {
            return {
                Invoked: false,
                HookType: params.HookType,
                ActionID: params.ActionID,
                SkippedReason: 'missing_context_user',
                Message: `Lifecycle hook ${params.HookType} requires an explicit ContextUser.`,
            };
        }

        let taskID = '';
        let inFlightSet: Set<string> | null = null;
        let inFlightKey = '';

        try {
            taskID = params.Task.ID;
            const providerId = this.getProviderId(params.Provider);
            const cycleKey = buildCycleKey(providerId, taskID, params.HookType, params.ActionID);
            inFlightKey = buildInFlightKey(
                contextUser.ID ?? '',
                taskID,
                params.HookType,
                params.ActionID,
                params.Options?.LogicalEventID,
                params.Options?.IdempotencyKey,
            );
            inFlightSet = this.getInFlightSet(params.Provider);

            const guardResult = this.evaluateExecutionGuards(params, taskID, cycleKey, inFlightKey, inFlightSet);
            if (guardResult) {
                return guardResult;
            }

            const parentFrame = hookExecutionContext.getStore();
            const nextCycles = new Set<string>(parentFrame?.ActiveCycles);
            nextCycles.add(cycleKey);
            const nextFrame: HookExecutionFrame = {
                Depth: (parentFrame?.Depth ?? 0) + 1,
                ActiveCycles: nextCycles,
            };

            inFlightSet.add(inFlightKey);
            try {
                return await hookExecutionContext.run(nextFrame, () =>
                    this.executeGuardedAction(
                        params,
                        taskID,
                        contextUser,
                        failMode,
                        recordDiagnosticOnFailure,
                        autoLinkArtifacts,
                        correlationID,
                    ),
                );
            } finally {
                inFlightSet.delete(inFlightKey);
            }
        } catch (err) {
            if (err instanceof TaskLifecycleHookError) {
                if (failMode === 'Strict') {
                    throw err;
                }
                return {
                    Invoked: true,
                    Success: false,
                    Message: err.CauseMessage,
                    HookType: params.HookType,
                    ActionID: params.ActionID,
                    FailureCategory: err.FailureCategory,
                    CorrelationID: err.CorrelationID || correlationID,
                };
            }
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[BizAppsTasks] [${correlationID}] Error invoking ${params.HookType} action ${params.ActionID} for task ${taskID}: ${msg}`);
            const diagnosticLogged = recordDiagnosticOnFailure
                ? await this.recordSanitizedFailureActivity(params, taskID, contextUser, 'action_exception', correlationID)
                : false;

            if (failMode === 'Strict') {
                throw new TaskLifecycleHookError(
                    params.HookType,
                    params.ActionID,
                    taskID,
                    msg,
                    'action_exception',
                    correlationID,
                );
            }

            return {
                Invoked: true,
                Success: false,
                Message: msg,
                HookType: params.HookType,
                ActionID: params.ActionID,
                FailureCategory: 'action_exception',
                CorrelationID: correlationID,
                DiagnosticLogged: diagnosticLogged,
            };
        }
    }

    private getProviderId(provider: object): number {
        this.providerIds ??= new WeakMap<object, number>();
        this.nextProviderId ??= 1;
        const existing = this.providerIds.get(provider);
        if (existing !== undefined) {
            return existing;
        }
        const assigned = this.nextProviderId++;
        this.providerIds.set(provider, assigned);
        return assigned;
    }

    private getInFlightSet(provider: object): Set<string> {
        this.inFlightByProvider ??= new WeakMap<object, Set<string>>();
        let set = this.inFlightByProvider.get(provider);
        if (!set) {
            set = new Set<string>();
            this.inFlightByProvider.set(provider, set);
        }
        return set;
    }

    private evaluateExecutionGuards(
        params: InvokeTaskLifecycleHookParams,
        taskID: string,
        cycleKey: string,
        inFlightKey: string,
        inFlightSet: ReadonlySet<string>,
    ): TaskActionHookResult | null {
        const currentFrame = hookExecutionContext.getStore();
        if (currentFrame?.ActiveCycles.has(cycleKey)) {
            const msg = `Skipped recursive ${params.HookType} hook (${params.ActionID}) for task ${taskID}.`;
            LogStatus(`[BizAppsTasks] ${msg}`);
            return {
                Invoked: false,
                HookType: params.HookType,
                ActionID: params.ActionID,
                SkippedReason: 'recursion_guard',
                Message: msg,
            };
        }

        const maxDepth = TasksLimitsResolver.Instance.GetCurrentLimits().RunawayGuards.MaxLifecycleHookDepth;
        const currentDepth = currentFrame?.Depth ?? 0;
        if (currentDepth >= maxDepth) {
            const msg =
                `Skipped ${params.HookType} hook (${params.ActionID}) for task ${taskID}: ` +
                `nested hook depth ${currentDepth} reached MaxLifecycleHookDepth (${maxDepth}).`;
            LogError(`[BizAppsTasks] ${msg}`);
            return {
                Invoked: false,
                HookType: params.HookType,
                ActionID: params.ActionID,
                SkippedReason: 'max_depth_exceeded',
                Message: msg,
            };
        }

        if (inFlightSet.has(inFlightKey)) {
            const msg = `Skipped duplicate in-flight ${params.HookType} hook (${params.ActionID}) for task ${taskID}.`;
            LogStatus(`[BizAppsTasks] ${msg}`);
            return {
                Invoked: false,
                HookType: params.HookType,
                ActionID: params.ActionID,
                SkippedReason: 'duplicate_in_flight',
                Message: msg,
            };
        }

        return null;
    }

    /**
     * Resolves an Action from the caller's explicit Provider context.
     * Because `ActionEngineServer` is a process-wide BaseEngine singleton that retains its initial
     * provider binding once loaded, whenever `ActionEngineServer.Instance.ProviderToUse` is bound
     * to a DIFFERENT provider, we load the Action directly from `provider` instead of trusting
     * another provider's cached action list.
     */
    private async resolveActionForProvider(
        actionID: string,
        contextUser: UserInfo,
        provider: IEntityDataProvider & IMetadataProvider & IRunViewProvider,
    ): Promise<typeof ActionEngineServer.Instance.Actions[number] | null> {
        const engine = ActionEngineServer.Instance;
        const readBoundProvider = (): object | null | undefined => {
            const baseObj: object | null | undefined =
                typeof engine === 'object' && engine !== null && 'base' in engine
                    ? (Reflect.get(engine, 'base') as object | null | undefined)
                    : undefined;
            if (typeof baseObj === 'object' && baseObj !== null && 'ProviderToUse' in baseObj) {
                return Reflect.get(baseObj, 'ProviderToUse') as object | null | undefined;
            }
            if (typeof engine === 'object' && engine !== null && 'ProviderToUse' in engine) {
                return Reflect.get(engine, 'ProviderToUse') as object | null | undefined;
            }
            return undefined;
        };

        const boundProvider = readBoundProvider();
        const engineMatchesProvider = !boundProvider || boundProvider === provider;

        if (engineMatchesProvider) {
            await engine.Config(false, contextUser, provider);
            const postConfigProvider = readBoundProvider();
            if (!postConfigProvider || postConfigProvider === provider) {
                return engine.Actions.find((a) => UUIDsEqual(a.ID, actionID)) ?? null;
            }
        }

        // Cross-provider isolation: load directly from the caller's explicit provider
        const actionEntity = await provider.GetEntityObject<typeof ActionEngineServer.Instance.Actions[number]>(
            ACTIONS_ENTITY_NAME,
            contextUser,
        );
        const loaded = await actionEntity.Load(actionID);
        return loaded ? actionEntity : null;
    }

    private async executeGuardedAction(
        params: InvokeTaskLifecycleHookParams,
        taskID: string,
        contextUser: UserInfo,
        failMode: TaskHookFailMode,
        recordDiagnosticOnFailure: boolean,
        autoLinkArtifacts: boolean,
        correlationID: string,
    ): Promise<TaskActionHookResult> {
        const { Task, ActionID, HookType, TaskTypeCode, TaskTypeStatusCode, PreviousStatus, Provider } = params;

        // 1. Project the task record under ContextUser against authoritative Tasks EntityInfo (fail-closed)
        const projection = this.projectTaskValuesForUser(Task, Provider, contextUser);
        if ('errorMessage' in projection) {
            LogError(`[BizAppsTasks] [${correlationID}] FLS projection failed for ${HookType} on task ${taskID}: ${projection.errorMessage}`);
            const diagnosticLogged = recordDiagnosticOnFailure
                ? await this.recordSanitizedFailureActivity(params, taskID, contextUser, 'fls_projection_failed', correlationID)
                : false;
            if (failMode === 'Strict') {
                throw new TaskLifecycleHookError(
                    HookType,
                    ActionID,
                    taskID,
                    projection.errorMessage,
                    'fls_projection_failed',
                    correlationID,
                );
            }
            return {
                Invoked: false,
                Success: false,
                HookType,
                ActionID,
                SkippedReason: 'missing_entity_metadata',
                FailureCategory: 'fls_projection_failed',
                CorrelationID: correlationID,
                Message: projection.errorMessage,
                DiagnosticLogged: diagnosticLogged,
            };
        }

        const recordBag = projection.projected;
        const projectedTaskID = hasProjectedField(recordBag, 'ID') ? asStringOrEmpty(recordBag['ID']) : '';
        const projectedName = asStringOrEmpty(recordBag['Name']);
        const projectedStatus = asStringOrEmpty(recordBag['Status']);
        const projectedTypeStatusID = asNullableString(recordBag['TaskTypeStatusID']);
        const projectedPercentComplete = asNullableNumber(recordBag['PercentComplete']);
        const projectedPriority = asStringOrEmpty(recordBag['Priority']);
        const projectedDueAt = asNullableDate(recordBag['DueAt']);
        const projectedTypeCode =
            hasProjectedField(recordBag, 'TypeID') &&
            recordBag['TypeID'] !== null &&
            recordBag['TypeID'] !== undefined
                ? TaskTypeCode
                : '';
        const projectedTypeStatusCode =
            hasProjectedField(recordBag, 'TaskTypeStatusID') &&
            recordBag['TaskTypeStatusID'] !== null &&
            recordBag['TaskTypeStatusID'] !== undefined
                ? TaskTypeStatusCode
                : null;
        const previousStatusAllowed = hasProjectedField(recordBag, 'Status') ? PreviousStatus : null;

        // 2. Resolve action strictly within Provider context (case-insensitive UUID match)
        const action = await this.resolveActionForProvider(ActionID, contextUser, Provider);
        if (!action) {
            const msg = `Action ${ActionID} not found for hook ${HookType}`;
            LogError(`[BizAppsTasks] [${correlationID}] ${msg}`);
            const diagnosticLogged = recordDiagnosticOnFailure
                ? await this.recordSanitizedFailureActivity(params, taskID, contextUser, 'action_not_found', correlationID)
                : false;
            if (failMode === 'Strict') {
                throw new TaskLifecycleHookError(HookType, ActionID, taskID, msg, 'action_not_found', correlationID);
            }
            return {
                Invoked: false,
                HookType,
                ActionID,
                SkippedReason: 'action_not_found',
                FailureCategory: 'action_not_found',
                CorrelationID: correlationID,
                Message: msg,
                DiagnosticLogged: diagnosticLogged,
            };
        }

        const payloadObject = {
            taskID: projectedTaskID,
            taskName: projectedName,
            taskTypeCode: projectedTypeCode,
            taskTypeStatusID: projectedTypeStatusID,
            taskTypeStatusCode: projectedTypeStatusCode,
            status: projectedStatus,
            previousStatus: previousStatusAllowed,
            percentComplete: projectedPercentComplete,
            priority: projectedPriority,
            dueAt: projectedDueAt,
            record: recordBag,
        };

        const rawResult = await ActionEngineServer.Instance.RunAction({
            Action: action,
            ContextUser: contextUser,
            Provider,
            Params: [
                { Name: 'TaskID', Value: projectedTaskID, Type: 'Input' },
                { Name: 'RecordID', Value: projectedTaskID, Type: 'Input' },
                { Name: 'TaskName', Value: projectedName, Type: 'Input' },
                { Name: 'TaskTypeCode', Value: projectedTypeCode, Type: 'Input' },
                { Name: 'TaskTypeStatusID', Value: projectedTypeStatusID, Type: 'Input' },
                { Name: 'TaskTypeStatusCode', Value: projectedTypeStatusCode ?? '', Type: 'Input' },
                { Name: 'Status', Value: projectedStatus, Type: 'Input' },
                { Name: 'PreviousStatus', Value: previousStatusAllowed ?? '', Type: 'Input' },
                { Name: 'PercentComplete', Value: projectedPercentComplete, Type: 'Input' },
                { Name: 'Priority', Value: projectedPriority, Type: 'Input' },
                { Name: 'DueAt', Value: projectedDueAt, Type: 'Input' },
                { Name: 'TaskRecord', Value: recordBag, Type: 'Input' },
                { Name: 'Payload', Value: JSON.stringify(payloadObject), Type: 'Input' },
                // Generic utility action compatibility bindings (strictly derived from projected fields; nullish fallback preserves 0%)
                { Name: 'Expression', Value: `${projectedPercentComplete ?? 100} * 1`, Type: 'Input' },
                { Name: 'Color', Value: '#2563eb', Type: 'Input' },
                { Name: 'Text', Value: projectedName, Type: 'Input' },
                { Name: 'Input', Value: projectedName, Type: 'Input' },
            ],
            Filters: [],
        });

        const success = Array.isArray(rawResult)
            ? rawResult.length > 0 && rawResult.every((r) => r?.Success === true)
            : rawResult?.Success === true;
        const message = Array.isArray(rawResult)
            ? rawResult.map((r) => r?.Message).filter(Boolean).join('; ') || undefined
            : rawResult?.Message ?? undefined;

        if (success) {
            LogStatus(`[BizAppsTasks] [${correlationID}] Invoked ${HookType} action "${action.Name}" for task ${taskID}`);
            const artifactOutcome = autoLinkArtifacts
                ? await this.linkReturnedArtifacts(params, taskID, contextUser, rawResult)
                : { Linked: [], Errors: [] };

            if (artifactOutcome.Errors.length > 0) {
                const linkErrSummary = artifactOutcome.Errors.join('; ');
                LogError(`[BizAppsTasks] [${correlationID}] Artifact linking failed/partial after ${HookType} on task ${taskID}: ${linkErrSummary}`);
                const diagnosticLogged = recordDiagnosticOnFailure
                    ? await this.recordSanitizedFailureActivity(params, taskID, contextUser, 'artifact_link_failed', correlationID)
                    : false;
                if (failMode === 'Strict') {
                    throw new TaskLifecycleHookError(
                        HookType,
                        ActionID,
                        taskID,
                        linkErrSummary,
                        'artifact_link_failed',
                        correlationID,
                    );
                }
                return {
                    Invoked: true,
                    Success: false,
                    PartialFailure: true,
                    Message: message,
                    HookType,
                    ActionID,
                    ActionName: action.Name,
                    FailureCategory: 'artifact_link_failed',
                    CorrelationID: correlationID,
                    LinkedArtifacts: artifactOutcome.Linked,
                    ArtifactLinkErrors: artifactOutcome.Errors,
                    DiagnosticLogged: diagnosticLogged,
                };
            }

            return {
                Invoked: true,
                Success: true,
                Message: message,
                HookType,
                ActionID,
                ActionName: action.Name,
                CorrelationID: correlationID,
                LinkedArtifacts: artifactOutcome.Linked,
            };
        }

        const failureMessage = message ?? 'no message';
        LogError(`[BizAppsTasks] [${correlationID}] ${HookType} action "${action.Name}" for task ${taskID} failed: ${failureMessage}`);
        const diagnosticLogged = recordDiagnosticOnFailure
            ? await this.recordSanitizedFailureActivity(params, taskID, contextUser, 'action_failed', correlationID)
            : false;

        if (failMode === 'Strict') {
            throw new TaskLifecycleHookError(HookType, ActionID, taskID, failureMessage, 'action_failed', correlationID);
        }

        return {
            Invoked: true,
            Success: false,
            Message: message,
            HookType,
            ActionID,
            ActionName: action.Name,
            FailureCategory: 'action_failed',
            CorrelationID: correlationID,
            DiagnosticLogged: diagnosticLogged,
        };
    }

    private projectTaskValuesForUser(
        task: TaskHookSubject,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): { ok: true; projected: TaskFieldValueBag } | { ok: false; errorMessage: string } {
        // Strictly require the provider's authoritative Tasks EntityInfo (never trust unverified fallback metadata)
        const entityInfo = provider.EntityByName?.(TASK_ENTITY_NAMES.Task) ?? null;

        if (!entityInfo) {
            return {
                ok: false,
                errorMessage: `Authoritative entity metadata for '${TASK_ENTITY_NAMES.Task}' is unavailable; refusing unprojected hook payload.`,
            };
        }

        // fls-guard: immediately projected via ProjectEntityValuesForUser for contextUser below; fails closed if unavailable
        const rawBag = task.GetAll();
        if (typeof ProjectEntityValuesForUser !== 'function') {
            return {
                ok: false,
                errorMessage: 'ProjectEntityValuesForUser is unavailable; refusing unprojected hook payload.',
            };
        }
        const projected = ProjectEntityValuesForUser(provider, entityInfo, rawBag, contextUser);
        if (!projected) {
            return {
                ok: false,
                errorMessage: `FLS projection returned no data for '${TASK_ENTITY_NAMES.Task}'.`,
            };
        }
        return { ok: true, projected };
    }

    private async linkReturnedArtifacts(
        params: InvokeTaskLifecycleHookParams,
        taskID: string,
        contextUser: UserInfo,
        rawResult: TaskHookActionResultPayload | ReadonlyArray<TaskHookActionResultPayload> | null | undefined,
    ): Promise<{ Linked: TaskLinkedArtifactRecord[]; Errors: string[] }> {
        const extracted = ExtractArtifactsDetailedFromActionResult(rawResult);
        const errors: string[] = [];
        if (extracted.OversizedRejected) {
            errors.push('Artifact output payload exceeded configured maximum size or scan budget.');
        }
        if (extracted.TruncatedCount > 0) {
            errors.push(`${extracted.TruncatedCount} artifact output(s) exceeded MaxHookArtifactsPerInvocation.`);
        }

        if (extracted.Specs.length === 0) {
            return { Linked: [], Errors: errors };
        }

        const provider: TaskArtifactLinkProvider = params.Provider;
        const outcome = await LinkArtifactsToTask({
            TaskID: taskID,
            Artifacts: extracted.Specs,
            ContextUser: contextUser,
            Provider: provider,
            RunViewProvider: params.RunViewProvider ?? params.Provider,
        });
        errors.push(...outcome.Errors);
        if (outcome.SkippedInaccessible.length > 0) {
            errors.push(
                `${outcome.SkippedInaccessible.length} referenced artifact(s) were not found or not accessible for ContextUser.`,
            );
        }
        if (outcome.TruncatedCount > 0) {
            errors.push(`${outcome.TruncatedCount} artifact(s) exceeded MaxHookArtifactsPerInvocation.`);
        }
        return {
            Linked: outcome.Linked,
            Errors: errors,
        };
    }

    /**
     * Records a sanitized diagnostic `TaskActivity` row via normal `TaskActivityEntityServer`
     * authorization (never bypasses parent-task access checks, never persists raw exception strings).
     */
    private async recordSanitizedFailureActivity(
        params: InvokeTaskLifecycleHookParams,
        taskID: string,
        contextUser: UserInfo,
        category: TaskHookFailureCategory,
        correlationID: string,
    ): Promise<boolean> {
        if (!taskID || !IsValidUUID(taskID)) {
            return false;
        }
        try {
            const activity = await params.Provider.GetEntityObject<mjBizAppsTasksTaskActivityEntity>(
                TASK_ENTITY_NAMES.TaskActivity,
                contextUser,
            );
            activity.NewRecord();
            activity.TaskID = taskID;
            activity.ActivityType = diagnosticActivityTypeForHook(params.HookType);
            const maxChars = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.FailureNotesMaxChars;
            const summary = `[Automation Hook Failed] ${params.HookType} (${category}, ref ${correlationID})`;
            activity.Description = summary.length > maxChars ? summary.slice(0, maxChars) : summary;
            activity.PreviousValue = params.HookType;
            activity.NewValue = 'HookFailed';

            const saved = await activity.Save();
            if (!saved) {
                LogError(
                    `[BizAppsTasks] [${correlationID}] Failed to record hook failure activity for task ${taskID}: ` +
                        `${activity.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
            return saved;
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[BizAppsTasks] [${correlationID}] Could not record hook failure activity for task ${taskID}: ${msg}`);
            return false;
        }
    }
}
