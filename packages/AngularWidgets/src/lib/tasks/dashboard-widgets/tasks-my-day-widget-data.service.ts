import { Injectable } from '@angular/core';
import { BehaviorSubject, type Observable } from 'rxjs';
import {
    Metadata,
    type IMetadataProvider,
    type RemoteOpInvokeOptions,
    type RemoteOpResult,
} from '@memberjunction/core';
import { BaseSingleton } from '@memberjunction/global';
import {
    TASKS_GET_MY_DAY_OP_KEY,
    TasksGetMyDayOperation,
    type TasksGetMyDayInput,
    type TasksGetMyDayOutput,
} from '@mj-biz-apps/tasks-core';

/** Default short TTL cache window (30 seconds) for `BizAppsTasks.GetMyDay` widget reads. */
export const TASKS_MY_DAY_DEFAULT_TTL_MS = 30_000;

/** Lifecycle state of a `TasksMyDayWidgetDataService` snapshot. */
export type TasksMyDayLoadStatus = 'idle' | 'loading' | 'loaded' | 'error';

/** Pluggable typed remote executor signature used by tests or custom hosts. */
export type TasksMyDayRemoteExecutor = (
    input: TasksGetMyDayInput,
    options?: RemoteOpInvokeOptions,
) => Promise<RemoteOpResult<TasksGetMyDayOutput>>;

/** Minimal provider interface supporting `ExecuteRemoteOperation` or `RouteOperation` dispatch. */
export type TasksMyDayRemoteProvider = Partial<IMetadataProvider> & {
    ExecuteRemoteOperation?: (
        operationKey: string,
        input: TasksGetMyDayInput,
        options?: RemoteOpInvokeOptions,
    ) => Promise<RemoteOpResult<TasksGetMyDayOutput>>;
    RouteOperation?: (
        operationKey: string,
        input: TasksGetMyDayInput,
        options?: RemoteOpInvokeOptions,
    ) => Promise<RemoteOpResult<TasksGetMyDayOutput>>;
};

/** Configuration options accepted by {@link TasksMyDayWidgetDataService.configure}. */
export interface TasksMyDayWidgetDataServiceConfig {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    /** Cache TTL in milliseconds (defaults to {@link TASKS_MY_DAY_DEFAULT_TTL_MS}). */
    ttlMs?: number;
    /** Optional custom remote executor (overrides `Metadata.Provider` routing). */
    executor?: TasksMyDayRemoteExecutor | null;
    /** Optional explicit metadata or remote-operation provider override. */
    provider?: IMetadataProvider | TasksMyDayRemoteProvider | null;
    /** Optional clock function (defaults to `() => Date.now()`). */
    clock?: () => number;
}

/** Reactive snapshot emitted to all subscribed dashboard widgets for a given input key. */
export interface TasksMyDayWidgetSnapshot {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly status: TasksMyDayLoadStatus;
    readonly data: TasksGetMyDayOutput | null;
    readonly error: string | null;
    readonly loading: boolean;
    readonly lastUpdatedAt: number | null;
    readonly cacheKey: string;
    readonly input: TasksGetMyDayInput;
    readonly isFromCache: boolean;
}

interface CachedMyDayEntry {
    readonly data: TasksGetMyDayOutput;
    readonly fetchedAt: number;
}

function safeGetMetadataProvider(): IMetadataProvider | null {
    try {
        return Metadata.Provider ?? null;
    } catch {
        return null;
    }
}

/**
 * Normalizes a {@link TasksGetMyDayInput} object so equivalent inputs share one
 * in-flight promise and TTL cache entry.
 */
export function NormalizeTasksMyDayInput(input?: TasksGetMyDayInput | null): TasksGetMyDayInput {
    if (!input) {
        return {};
    }
    const normalized: TasksGetMyDayInput = {};
    if (typeof input.HorizonDays === 'number' && Number.isFinite(input.HorizonDays)) {
        normalized.HorizonDays = Math.trunc(input.HorizonDays);
    }
    if (typeof input.MaxItems === 'number' && Number.isFinite(input.MaxItems)) {
        normalized.MaxItems = Math.trunc(input.MaxItems);
    }
    const trimmedOrgId = input.OrganizationID?.trim();
    if (trimmedOrgId) {
        normalized.OrganizationID = trimmedOrgId;
    }
    const trimmedOrgName = input.OrganizationName?.trim();
    if (trimmedOrgName) {
        normalized.OrganizationName = trimmedOrgName;
    }
    return normalized;
}

/**
 * Computes a deterministic cache key for a normalized {@link TasksGetMyDayInput}.
 */
export function BuildTasksMyDayCacheKey(input?: TasksGetMyDayInput | null): string {
    const n = NormalizeTasksMyDayInput(input);
    const horizon = n.HorizonDays !== undefined && n.HorizonDays !== null ? String(n.HorizonDays) : 'default';
    const maxItems = n.MaxItems !== undefined && n.MaxItems !== null ? String(n.MaxItems) : 'default';
    const orgId = n.OrganizationID ? n.OrganizationID.toLowerCase() : 'none';
    const orgName = n.OrganizationName ? n.OrganizationName.toLowerCase() : 'none';
    return `horizon=${horizon}|max=${maxItems}|orgId=${orgId}|orgName=${orgName}`;
}

function createInitialSnapshot(cacheKey: string, input: TasksGetMyDayInput): TasksMyDayWidgetSnapshot {
    return {
        status: 'idle',
        data: null,
        error: null,
        loading: false,
        lastUpdatedAt: null,
        cacheKey,
        input,
        isFromCache: false,
    };
}

/**
 * Shared L1/L2 widget data service for `BizAppsTasks.GetMyDay`.
 *
 * Guarantees single-read efficiency when multiple dashboard widgets (`Approvals waiting on me`,
 * `My day`, etc.) mount concurrently on the same Home/Dashboard/Tray surface by:
 * 1. Coalescing concurrent in-flight requests per normalized input key into a single RPC call.
 * 2. Serving warm responses from a configurable short-lived in-memory TTL cache (never browser Web Storage).
 * 3. Broadcasting reactive snapshots to all mounted subscribers and supporting `refresh(force)` / `invalidate()`.
 */
@Injectable({ providedIn: 'root' })
export class TasksMyDayWidgetDataService extends BaseSingleton<TasksMyDayWidgetDataService> {
    private _initialized!: boolean;
    private _cache!: Map<string, CachedMyDayEntry>;
    private _inFlight!: Map<string, Promise<TasksMyDayWidgetSnapshot>>;
    private _snapshots!: Map<string, BehaviorSubject<TasksMyDayWidgetSnapshot>>;
    private _globalSnapshotSubject!: BehaviorSubject<TasksMyDayWidgetSnapshot>;
    private _ttlMs!: number;
    private _customExecutor!: TasksMyDayRemoteExecutor | null;
    private _providerOverride!: IMetadataProvider | TasksMyDayRemoteProvider | null;
    private _clock!: () => number;
    private _globalEpoch!: number;
    private _keyEpochs!: Map<string, number>;

    public constructor() {
        super();
        if (!this._initialized) {
            this.initializeState();
        }
    }

    /** Returns the global singleton instance shared across DI and non-DI widget hosts. */
    public static get Instance(): TasksMyDayWidgetDataService {
        return super.getInstance<TasksMyDayWidgetDataService>();
    }

    private initializeState(): void {
        this._initialized = true;
        this._cache = new Map();
        this._inFlight = new Map();
        this._snapshots = new Map();
        const defaultInput = NormalizeTasksMyDayInput();
        const defaultKey = BuildTasksMyDayCacheKey(defaultInput);
        this._globalSnapshotSubject = new BehaviorSubject<TasksMyDayWidgetSnapshot>(
            createInitialSnapshot(defaultKey, defaultInput),
        );
        this._ttlMs = TASKS_MY_DAY_DEFAULT_TTL_MS;
        this._customExecutor = null;
        this._providerOverride = null;
        this._clock = () => Date.now();
        this._globalEpoch = 0;
        this._keyEpochs = new Map();
    }

    /** Stream of the most recently updated snapshot across any watched input key. */
    public get snapshot$(): Observable<TasksMyDayWidgetSnapshot> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._globalSnapshotSubject.asObservable();
    }

    /** Current configured cache TTL in milliseconds. */
    public get ttlMs(): number {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._ttlMs;
    }

    /** Applies runtime or test configuration overrides without recreating the singleton. */
    public configure(config: TasksMyDayWidgetDataServiceConfig): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (config.ttlMs !== undefined) {
            this.setTtlMs(config.ttlMs);
        }
        if (config.executor !== undefined) {
            this._customExecutor = config.executor;
        }
        if (config.provider !== undefined) {
            this._providerOverride = config.provider;
        }
        if (config.clock !== undefined) {
            this._clock = config.clock;
        }
    }

    /** Sets or clears a pluggable remote executor (primarily for deterministic unit testing). */
    public setExecutor(executor: TasksMyDayRemoteExecutor | null): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._customExecutor = executor;
    }

    /** Sets or clears an explicit `IMetadataProvider` or remote-operation provider override. */
    public setProvider(provider: IMetadataProvider | TasksMyDayRemoteProvider | null): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._providerOverride = provider;
    }

    /** Updates the in-memory TTL cache duration in milliseconds (clamped at `>= 0`). */
    public setTtlMs(ttlMs: number): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._ttlMs = Number.isFinite(ttlMs) && ttlMs >= 0 ? ttlMs : TASKS_MY_DAY_DEFAULT_TTL_MS;
    }

    /**
     * Clears all cached payloads, in-flight handles, and custom test overrides,
     * restoring initial idle state.
     */
    public reset(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._cache.clear();
        this._inFlight.clear();
        this._customExecutor = null;
        this._providerOverride = null;
        this._ttlMs = TASKS_MY_DAY_DEFAULT_TTL_MS;
        this._clock = () => Date.now();
        this._globalEpoch += 1;
        this._keyEpochs.clear();

        for (const [key, subject] of this._snapshots.entries()) {
            const current = subject.value;
            subject.next(createInitialSnapshot(key, current.input));
        }
        const defaultInput = NormalizeTasksMyDayInput();
        this._globalSnapshotSubject.next(
            createInitialSnapshot(BuildTasksMyDayCacheKey(defaultInput), defaultInput),
        );
    }

    /** Returns the synchronous current snapshot for `input`. */
    public getSnapshot(input?: TasksGetMyDayInput | null): TasksMyDayWidgetSnapshot {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const normalized = NormalizeTasksMyDayInput(input);
        const key = BuildTasksMyDayCacheKey(normalized);
        return this.getOrCreateSubject(key, normalized).value;
    }

    /**
     * Subscribes to reactive snapshot updates for `input` without triggering a fetch.
     */
    public watch(input?: TasksGetMyDayInput | null): Observable<TasksMyDayWidgetSnapshot> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const normalized = NormalizeTasksMyDayInput(input);
        const key = BuildTasksMyDayCacheKey(normalized);
        return this.getOrCreateSubject(key, normalized).asObservable();
    }

    /**
     * Subscribes to reactive snapshot updates for `input`, triggering `load(input)`
     * automatically by default when no warm data is available.
     */
    public observe(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        input?: TasksGetMyDayInput | null,
        options: { autoLoad?: boolean } = {},
    ): Observable<TasksMyDayWidgetSnapshot> {
        const normalized = NormalizeTasksMyDayInput(input);
        const key = BuildTasksMyDayCacheKey(normalized);
        const subject = this.getOrCreateSubject(key, normalized);
        if (options.autoLoad !== false) {
            void this.load(normalized);
        }
        return subject.asObservable();
    }

    /**
     * Loads `BizAppsTasks.GetMyDay` for `input`, serving from the TTL cache when warm
     * and coalescing concurrent in-flight requests into a single remote invocation.
     */
    public async load(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        input?: TasksGetMyDayInput | null,
        options: { force?: boolean } = {},
    ): Promise<TasksMyDayWidgetSnapshot> {
        const normalized = NormalizeTasksMyDayInput(input);
        const key = BuildTasksMyDayCacheKey(normalized);
        const subject = this.getOrCreateSubject(key, normalized);
        const force = options.force === true;

        if (!force) {
            const cached = this._cache.get(key);
            if (cached && this._clock() - cached.fetchedAt < this._ttlMs) {
                const warmSnapshot: TasksMyDayWidgetSnapshot = {
                    status: 'loaded',
                    data: cached.data,
                    error: null,
                    loading: false,
                    lastUpdatedAt: cached.fetchedAt,
                    cacheKey: key,
                    input: normalized,
                    isFromCache: true,
                };
                this.publishSnapshot(subject, warmSnapshot);
                return warmSnapshot;
            }

            const existingInFlight = this._inFlight.get(key);
            if (existingInFlight) {
                return existingInFlight;
            }
        } else {
            this._cache.delete(key);
            this._inFlight.delete(key);
            this.bumpKeyEpoch(key);
        }

        const requestGlobalEpoch = this._globalEpoch;
        const requestKeyEpoch = this.getKeyEpoch(key);
        const previous = subject.value;
        const loadingSnapshot: TasksMyDayWidgetSnapshot = {
            status: 'loading',
            data: previous.data,
            error: null,
            loading: true,
            lastUpdatedAt: previous.lastUpdatedAt,
            cacheKey: key,
            input: normalized,
            isFromCache: false,
        };
        this.publishSnapshot(subject, loadingSnapshot);

        const fetchPromise = this.executeFetch(
            normalized,
            key,
            subject,
            requestGlobalEpoch,
            requestKeyEpoch,
        );
        this._inFlight.set(key, fetchPromise);

        try {
            return await fetchPromise;
        } finally {
            if (this._inFlight.get(key) === fetchPromise) {
                this._inFlight.delete(key);
            }
        }
    }

    /**
     * Refreshes `BizAppsTasks.GetMyDay` for `input`.
     *
     * @param force When `true` (default), bypasses the TTL cache and triggers a fresh remote call.
     *              When `false`, respects warm TTL cache entries.
     */
    public async refresh(
        force = true,
        input?: TasksGetMyDayInput | null,
    ): Promise<TasksMyDayWidgetSnapshot> {
        return this.load(input, { force });
    }

    /**
     * Invalidates cached responses (and any superseded in-flight coalescing handles)
     * for a specific `input` or across all keys when `input` is omitted.
     */
    public invalidate(input?: TasksGetMyDayInput | null): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (input !== undefined && input !== null) {
            const key = BuildTasksMyDayCacheKey(input);
            this.bumpKeyEpoch(key);
            this._cache.delete(key);
            this._inFlight.delete(key);
            return;
        }
        this._globalEpoch += 1;
        this._keyEpochs.clear();
        this._cache.clear();
        this._inFlight.clear();
    }

    private getKeyEpoch(key: string): number {
        return this._keyEpochs.get(key) ?? 0;
    }

    private bumpKeyEpoch(key: string): number {
        const next = this.getKeyEpoch(key) + 1;
        this._keyEpochs.set(key, next);
        return next;
    }

    private isRequestCurrent(
        key: string,
        requestGlobalEpoch: number,
        requestKeyEpoch: number,
    ): boolean {
        return (
            this._globalEpoch === requestGlobalEpoch &&
            this.getKeyEpoch(key) === requestKeyEpoch
        );
    }

    private async executeFetch(
        normalized: TasksGetMyDayInput,
        key: string,
        subject: BehaviorSubject<TasksMyDayWidgetSnapshot>,
        requestGlobalEpoch: number,
        requestKeyEpoch: number,
    ): Promise<TasksMyDayWidgetSnapshot> {
        const previous = subject.value;
        try {
            const result = await this.invokeRemoteOperation(normalized);
            if (!result.Success || !result.Output) {
                const message =
                    result.ErrorMessage?.trim() ||
                    `Failed to load My Day briefing (${result.ResultCode || 'EXECUTION_ERROR'}).`;
                const errorSnapshot: TasksMyDayWidgetSnapshot = {
                    status: 'error',
                    data: previous.data,
                    error: message,
                    loading: false,
                    lastUpdatedAt: previous.lastUpdatedAt,
                    cacheKey: key,
                    input: normalized,
                    isFromCache: false,
                };
                if (this.isRequestCurrent(key, requestGlobalEpoch, requestKeyEpoch)) {
                    this.publishSnapshot(subject, errorSnapshot);
                }
                return errorSnapshot;
            }

            const fetchedAt = this._clock();
            const isCurrent = this.isRequestCurrent(key, requestGlobalEpoch, requestKeyEpoch);
            if (isCurrent) {
                this._cache.set(key, {
                    data: result.Output,
                    fetchedAt,
                });
            }

            const loadedSnapshot: TasksMyDayWidgetSnapshot = {
                status: 'loaded',
                data: result.Output,
                error: null,
                loading: false,
                lastUpdatedAt: fetchedAt,
                cacheKey: key,
                input: normalized,
                isFromCache: false,
            };
            if (isCurrent) {
                this.publishSnapshot(subject, loadedSnapshot);
            }
            return loadedSnapshot;
        } catch (err) {
            const message = err instanceof Error ? err.message : 'Unable to load My Day briefing.';
            const errorSnapshot: TasksMyDayWidgetSnapshot = {
                status: 'error',
                data: previous.data,
                error: message,
                loading: false,
                lastUpdatedAt: previous.lastUpdatedAt,
                cacheKey: key,
                input: normalized,
                isFromCache: false,
            };
            if (this.isRequestCurrent(key, requestGlobalEpoch, requestKeyEpoch)) {
                this.publishSnapshot(subject, errorSnapshot);
            }
            return errorSnapshot;
        }
    }

    private async invokeRemoteOperation(
        input: TasksGetMyDayInput,
    ): Promise<RemoteOpResult<TasksGetMyDayOutput>> {
        if (this._customExecutor) {
            return this._customExecutor(input);
        }

        const provider = this._providerOverride ?? safeGetMetadataProvider();
        if (provider) {
            const candidate: TasksMyDayRemoteProvider = provider;
            if (typeof candidate.ExecuteRemoteOperation === 'function') {
                return candidate.ExecuteRemoteOperation(TASKS_GET_MY_DAY_OP_KEY, input);
            }
            if (typeof candidate.RouteOperation === 'function') {
                return candidate.RouteOperation(TASKS_GET_MY_DAY_OP_KEY, input);
            }
        }

        const op = new TasksGetMyDayOperation();
        return op.Execute(input);
    }

    private getOrCreateSubject(
        key: string,
        normalized: TasksGetMyDayInput,
    ): BehaviorSubject<TasksMyDayWidgetSnapshot> {
        let existing = this._snapshots.get(key);
        if (!existing) {
            existing = new BehaviorSubject<TasksMyDayWidgetSnapshot>(
                createInitialSnapshot(key, normalized),
            );
            this._snapshots.set(key, existing);
        }
        return existing;
    }

    private publishSnapshot(
        subject: BehaviorSubject<TasksMyDayWidgetSnapshot>,
        snapshot: TasksMyDayWidgetSnapshot,
    ): void {
        subject.next(snapshot);
        this._globalSnapshotSubject.next(snapshot);
    }
}
