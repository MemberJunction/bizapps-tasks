import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import type { EntityInfo, IRunViewProvider, UserInfo } from '@memberjunction/core';
import { TasksLimitsResolver } from '@mj-biz-apps/tasks-core';

const H = vi.hoisted(() => ({
    runAction: vi.fn(),
    actions: [] as Array<{ ID: string; Name: string }>,
    config: vi.fn().mockResolvedValue(undefined),
    projectValues: vi.fn((_provider: unknown, _entityInfo: unknown, values: Record<string, unknown>) => {
        const out = { ...values };
        delete out['RestrictedField'];
        return out;
    }),
    logError: vi.fn(),
    logStatus: vi.fn(),
    runViewImpl: null as ((params: { EntityName?: string; ExtraFilter?: string; StartRow?: number; MaxRows?: number }, provider?: unknown) => Promise<{ Success: boolean; Results?: unknown[]; ErrorMessage?: string }>) | null,
    runViewCalls: [] as Array<{ EntityName?: string; ExtraFilter?: string; ContextUser?: unknown; Provider?: unknown; StartRow?: number; MaxRows?: number }>,
    fromMetadataProviderCalls: [] as unknown[],
    inTaskGraphChildScopeChecks: [] as boolean[],
}));

vi.mock('@memberjunction/actions', () => ({
    ActionEngineServer: {
        Instance: {
            Config: H.config,
            get Actions() {
                return H.actions;
            },
            RunAction: H.runAction,
        },
    },
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    class MockRunView {
        private readonly scopedProvider?: unknown;

        public constructor(provider?: unknown) {
            this.scopedProvider = provider;
        }

        public static FromMetadataProvider(provider: unknown): MockRunView {
            H.fromMetadataProviderCalls.push(provider);
            return new MockRunView(provider);
        }

        public async RunView(
            params: { EntityName?: string; ExtraFilter?: string; StartRow?: number; MaxRows?: number },
            contextUser?: unknown,
        ) {
            H.runViewCalls.push({ ...params, ContextUser: contextUser, Provider: this.scopedProvider });
            if (H.runViewImpl) {
                return H.runViewImpl(params, this.scopedProvider);
            }
            return { Success: true, Results: [] };
        }
    }

    return {
        ...actual,
        LogError: H.logError,
        LogStatus: H.logStatus,
        ProjectEntityValuesForUser: H.projectValues,
        RunView: MockRunView,
    };
});

import { IsChildInInFlightParentTaskGraph } from '../composite-graph-scope.js';
import {
    CaptureImmutableTaskHookSnapshot,
    NextTaskLogicalEventID,
    ShouldFireOnCancelOrRejectHook,
    ShouldFireOnCompleteHook,
    CaptureImmutableTaskHookSnapshot,
    ShouldFireOnCreateHook,
    TaskLifecycleHookEngine,
    TaskLifecycleHookError,
    type TaskHookSubject,
    type TaskLifecycleContext,
} from '../TaskLifecycleHookEngine.js';
import {
    DeduplicateArtifactSpecs,
    ExtractArtifactsDetailedFromActionResult,
    ExtractArtifactsFromActionResult,
    GetTaskLinkedArtifacts,
    LinkArtifactsToTask,
    type TaskArtifactLinkProvider,
    type TaskHookActionResultPayload,
} from '../TaskArtifactLinkHelper.js';

// Real hexadecimal UUIDs containing letters a-f so upper/lower case-insensitivity is genuinely exercised
const USER_A = { ID: 'a1b2c3d4-1111-4111-8111-abcdef010001', Name: 'User A' } as UserInfo;
const USER_B = { ID: 'b2c3d4e5-2222-4222-8222-abcdef010002', Name: 'User B' } as UserInfo;
const TASK_ID = 'c3d4e5f6-2222-4222-8222-abcdef020001';
const TASK_B_ID = 'c3d4e5f6-2222-4222-8222-abcdef020002';
const TASK_C_ID = 'c3d4e5f6-2222-4222-8222-abcdef020003';
const ACTION_CREATE_ID = 'd4e5f6a1-3333-4333-8333-abcdef030001';
const ACTION_COMPLETE_ID = 'd4e5f6a1-3333-4333-8333-abcdef030002';
const ARTIFACT_ENTITY_ID = 'e5f6a1b2-4444-4444-8444-abcdef040001';
const ARTIFACT_1_ID = 'f6a1b2c3-5555-4555-8555-abcdef050001';
const ARTIFACT_2_ID = 'f6a1b2c3-5555-4555-8555-abcdef050002';
const ARTIFACT_DENIED_ID = 'f6a1b2c3-5555-4555-8555-abcdef050003';

interface SavedEntityStub {
    EntityName: string;
    ContextUser: UserInfo | undefined;
    ID: string;
    TaskID?: string;
    EntityID?: string;
    RecordID?: string;
    Description?: string | null;
    ActivityType?: string;
    PreviousValue?: string;
    NewValue?: string;
    NewRecord: ReturnType<typeof vi.fn>;
    Save: ReturnType<typeof vi.fn>;
    LatestResult?: { CompleteMessage?: string };
}

function createFakeProvider(options?: {
    failLinkSave?: boolean;
    failLinkSaveAsRace?: boolean;
    omitArtifactsEntity?: boolean;
    omitTaskEntity?: boolean;
    omitRunViewMethod?: boolean;
}) {
    const savedEntities: SavedEntityStub[] = [];
    let counter = 0;

    const entityByName = vi.fn((name: string) => {
        if (name === 'MJ: Artifacts' && !options?.omitArtifactsEntity) {
            return { ID: ARTIFACT_ENTITY_ID, Name: 'MJ: Artifacts' } as EntityInfo;
        }
        if (name === 'MJ_BizApps_Tasks: Tasks' && !options?.omitTaskEntity) {
            return { ID: '9a8b7c6d-9999-4999-8999-abcdef090001', Name: 'MJ_BizApps_Tasks: Tasks' } as EntityInfo;
        }
        return undefined;
    });

    const getEntityObject = vi.fn(async (entityName: string, contextUser?: UserInfo) => {
        counter++;
        const stub: SavedEntityStub = {
            EntityName: entityName,
            ContextUser: contextUser,
            ID: `a9b8c7d6-6666-4666-8666-${String(counter).padStart(12, '0')}`,
            NewRecord: vi.fn(),
            Save: vi.fn(async () => {
                // Verify H1: neither TaskLink nor TaskActivity is registered inside TaskGraphChildScope
                if (stub.TaskID) {
                    H.inTaskGraphChildScopeChecks.push(IsChildInInFlightParentTaskGraph(stub.TaskID, stub));
                }
                if (options?.failLinkSave && entityName === 'MJ_BizApps_Tasks: Task Links') {
                    stub.LatestResult = { CompleteMessage: 'link write denied' };
                    return false;
                }
                if (options?.failLinkSaveAsRace && entityName === 'MJ_BizApps_Tasks: Task Links') {
                    stub.LatestResult = { CompleteMessage: 'UQ_TaskLink_Unique violation' };
                    return false;
                }
                savedEntities.push(stub);
                return true;
            }),
        };
        return stub;
    });

    const base: Partial<TaskArtifactLinkProvider> = {
        EntityByName: entityByName,
        GetEntityObject: getEntityObject as TaskArtifactLinkProvider['GetEntityObject'],
        ...(options?.omitRunViewMethod ? {} : { RunView: vi.fn(async () => ({ Success: true, Results: [] })) as TaskArtifactLinkProvider['RunView'] }),
    };

    return {
        provider: base as TaskArtifactLinkProvider,
        savedEntities,
        entityByName,
        getEntityObject,
    };
}

function createTaskSubject(overrides?: Partial<TaskHookSubject> & { ExtraFields?: Record<string, string | number | boolean | Date | null> }): TaskHookSubject {
    const id = overrides?.ID ?? TASK_ID;
    const name = overrides?.Name ?? 'Generate Document Package';
    const status = overrides?.Status ?? 'Open';
    const taskTypeStatusID = overrides?.TaskTypeStatusID ?? null;
    const percentComplete = overrides?.PercentComplete ?? 0;
    const priority = overrides?.Priority ?? 'High';
    const dueAt = overrides?.DueAt ?? null;
    const entityInfo =
        overrides && 'EntityInfo' in overrides
            ? overrides.EntityInfo
            : ({ ID: '9a8b7c6d-9999-4999-8999-abcdef090001', Name: 'MJ_BizApps_Tasks: Tasks' } as EntityInfo);

    return {
        ID: id,
        Name: name,
        Status: status,
        TaskTypeStatusID: taskTypeStatusID,
        PercentComplete: percentComplete,
        Priority: priority,
        DueAt: dueAt,
        EntityInfo: entityInfo,
        GetAll: () => ({
            ID: id,
            Name: name,
            Status: status,
            TaskTypeStatusID: taskTypeStatusID,
            PercentComplete: percentComplete,
            Priority: priority,
            DueAt: dueAt,
            RestrictedField: 'secret-value',
            ...(overrides?.ExtraFields ?? {}),
        }),
    };
}

function makeLifecycleContext(overrides?: Partial<TaskLifecycleContext>): TaskLifecycleContext {
    return {
        isNew: false,
        statusChanged: false,
        typeStatusChanged: false,
        pctChanged: false,
        priorityChanged: false,
        dueChanged: false,
        oldStatus: 'Open',
        newStatus: 'Open',
        oldTypeStatusID: null,
        newTypeStatusID: null,
        oldPct: 0,
        newPct: 0,
        oldPriority: 'Medium',
        newPriority: 'Medium',
        oldDue: null,
        newDue: null,
        typeID: '7a8b9c0d-7777-4777-8777-abcdef070001',
        ...overrides,
    };
}

describe('TaskLifecycleHookEngine & Transition Predicates', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        // Verify our UUID fixtures genuinely differ across cases (L2)
        expect(ACTION_CREATE_ID.toUpperCase()).not.toBe(ACTION_CREATE_ID.toLowerCase());
        expect(ARTIFACT_1_ID.toUpperCase()).not.toBe(ARTIFACT_1_ID.toLowerCase());

        H.actions = [
            { ID: ACTION_CREATE_ID.toUpperCase(), Name: 'Generate Checklist Artifact' },
            { ID: ACTION_COMPLETE_ID.toLowerCase(), Name: 'Post Completion Followup' },
        ];
        H.runAction.mockResolvedValue({ Success: true, Message: 'ok', Params: [] } satisfies TaskHookActionResultPayload);
        H.runViewImpl = null;
        H.runViewCalls.length = 0;
        H.fromMetadataProviderCalls.length = 0;
        H.inTaskGraphChildScopeChecks.length = 0;
        TasksLimitsResolver.Instance.ClearConfigOverrides();
        TasksLimitsResolver.Instance.InvalidateCache();
    });

    afterEach(() => {
        TasksLimitsResolver.Instance.ClearConfigOverrides();
        TasksLimitsResolver.Instance.InvalidateCache();
    });

    describe('Strict transition predicates (M1)', () => {
        it('ShouldFireOnCreateHook fires strictly when isNew=true', () => {
            expect(ShouldFireOnCreateHook(makeLifecycleContext({ isNew: true }))).toBe(true);
            expect(ShouldFireOnCreateHook(makeLifecycleContext({ isNew: false }))).toBe(false);
        });

        it('ShouldFireOnCompleteHook fires ONLY on transition from established non-Completed to Completed', () => {
            expect(
                ShouldFireOnCompleteHook(
                    makeLifecycleContext({ statusChanged: true, oldStatus: 'InProgress', newStatus: 'Completed' }),
                    'Completed',
                ),
            ).toBe(true);

            // Created directly as Completed or indeterminate oldStatus=null: does NOT fire OnComplete
            expect(
                ShouldFireOnCompleteHook(
                    makeLifecycleContext({ isNew: true, statusChanged: true, oldStatus: null, newStatus: 'Completed' }),
                    'Completed',
                ),
            ).toBe(false);
            expect(
                ShouldFireOnCompleteHook(
                    makeLifecycleContext({ isNew: false, statusChanged: true, oldStatus: null, newStatus: 'Completed' }),
                    'Completed',
                ),
            ).toBe(false);

            // Re-save of already-completed task (dirty or clean): NEVER fires
            expect(
                ShouldFireOnCompleteHook(
                    makeLifecycleContext({ statusChanged: false, oldStatus: 'Completed', newStatus: 'Completed' }),
                    'Completed',
                ),
            ).toBe(false);
            expect(
                ShouldFireOnCompleteHook(
                    makeLifecycleContext({ statusChanged: true, oldStatus: 'Completed', newStatus: 'Completed' }),
                    'Completed',
                ),
            ).toBe(false);

            // Terminal-to-terminal transition (Cancelled -> Completed): does NOT fire OnComplete (M1)
            expect(
                ShouldFireOnCompleteHook(
                    makeLifecycleContext({ statusChanged: true, oldStatus: 'Cancelled', newStatus: 'Completed' }),
                    'Completed',
                ),
            ).toBe(false);
        });

        it('ShouldFireOnCancelOrRejectHook blocks creation-in-cancelled, duplicate re-saves, and terminal-to-terminal transitions', () => {
            expect(
                ShouldFireOnCancelOrRejectHook(
                    makeLifecycleContext({ statusChanged: true, oldStatus: 'InProgress', newStatus: 'Cancelled' }),
                    'Cancelled',
                ),
            ).toBe(true);
            expect(
                ShouldFireOnCancelOrRejectHook(
                    makeLifecycleContext({ statusChanged: true, oldStatus: 'Cancelled', newStatus: 'Cancelled' }),
                    'Cancelled',
                ),
            ).toBe(false);
            expect(
                ShouldFireOnCancelOrRejectHook(
                    makeLifecycleContext({ statusChanged: true, oldStatus: 'Completed', newStatus: 'Cancelled' }),
                    'Cancelled',
                ),
            ).toBe(false);
            expect(
                ShouldFireOnCancelOrRejectHook(
                    makeLifecycleContext({ isNew: true, statusChanged: true, oldStatus: null, newStatus: 'Cancelled' }),
                    'Cancelled',
                ),
            ).toBe(false);
        });
    });

    describe('Security, FLS projection (H2), provider isolation (H5), and sanitized diagnostics (H1/H3/M4)', () => {
        it('refuses execution when ContextUser is missing', async () => {
            const { provider } = createFakeProvider();
            const res = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'CUSTOM_FLOW',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: null,
                Provider: provider,
            });

            expect(res.Invoked).toBe(false);
            expect(res.SkippedReason).toBe('missing_context_user');
            expect(H.runAction).not.toHaveBeenCalled();
        });

        it('fails closed when entity metadata is unavailable instead of leaking unprojected fields (H2)', async () => {
            const { provider } = createFakeProvider({ omitTaskEntity: true });
            const res = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject({ EntityInfo: null }),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'CUSTOM_FLOW',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(res.Invoked).toBe(false);
            expect(res.SkippedReason).toBe('missing_entity_metadata');
            expect(res.FailureCategory).toBe('fls_projection_failed');
            expect(H.runAction).not.toHaveBeenCalled();
        });

        it('derives ALL action params and payload fields from the FLS-projected snapshot, passes Provider to ActionEngineServer.Config, and preserves 0% (H2/H5/L2/L6)', async () => {
            const { provider } = createFakeProvider();
            H.projectValues.mockImplementationOnce((_p, _ei, values) => ({
                ID: values['ID'],
                Status: values['Status'],
                PercentComplete: 0,
                // Name, Priority, DueAt, RestrictedField stripped by FLS for this restricted user
            }));

            const res = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject({
                    Name: 'Confidential Task Title',
                    Priority: 'Critical',
                    PercentComplete: 0,
                    DueAt: new Date('2026-12-31T00:00:00.000Z'),
                }),
                ActionID: ACTION_COMPLETE_ID.toUpperCase(),
                HookType: 'OnComplete',
                TaskTypeCode: 'CUSTOM_FLOW',
                TaskTypeStatusCode: 'DONE',
                PreviousStatus: 'InProgress',
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(res.Invoked).toBe(true);
            expect(res.Success).toBe(true);
            expect(res.ActionName).toBe('Post Completion Followup');
            expect(H.config).toHaveBeenCalledWith(false, USER_A, provider);

            const runCall = H.runAction.mock.calls[0][0];
            const paramMap = new Map(
                (runCall.Params as Array<{ Name: string; Value: unknown }>).map((p) => [p.Name, p.Value]),
            );
            expect(paramMap.get('TaskName')).toBe('');
            expect(paramMap.get('Priority')).toBe('');
            expect(paramMap.get('DueAt')).toBeNull();
            expect(paramMap.get('PercentComplete')).toBe(0);
            expect(paramMap.get('Expression')).toBe('0 * 1');
            expect(paramMap.get('TaskRecord')).not.toHaveProperty('RestrictedField');
            expect(paramMap.get('TaskRecord')).not.toHaveProperty('Name');
            const payload = JSON.parse(String(paramMap.get('Payload')));
            expect(payload.taskName).toBe('');
            expect(payload.percentComplete).toBe(0);
            expect(payload.record).not.toHaveProperty('RestrictedField');
        });

        it('records sanitized diagnostic TaskActivity without raw secrets and without bypassing TaskGraphChildScope (H1/H3)', async () => {
            const { provider, savedEntities } = createFakeProvider();
            H.runAction.mockResolvedValueOnce({
                Success: false,
                Message: 'Upstream API failed with bearer=super-secret-token-12345',
            });

            const res = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(res.Invoked).toBe(true);
            expect(res.Success).toBe(false);
            expect(res.FailureCategory).toBe('action_failed');
            expect(res.CorrelationID).toMatch(/^hook-/);
            expect(res.DiagnosticLogged).toBe(true);

            // H1: TaskActivity was saved under normal authorization, NOT inside TaskGraphChildScope
            expect(H.inTaskGraphChildScopeChecks).toEqual([false]);

            const activities = savedEntities.filter((e) => e.EntityName === 'MJ_BizApps_Tasks: Task Activities');
            expect(activities).toHaveLength(1);
            expect(activities[0].Description).toContain('[Automation Hook Failed] OnCreate (action_failed, ref hook-');
            // H3: Raw secret error message must NEVER appear in shared TaskActivity.Description
            expect(activities[0].Description).not.toContain('super-secret-token-12345');
            expect(activities[0].Description).not.toContain('bearer=');
            expect(activities[0].NewValue).toBe('HookFailed');
        });

        it('catches errors from Task getter access in NonBlocking mode and throws TaskLifecycleHookError in Strict mode (M4)', async () => {
            const { provider } = createFakeProvider();
            const throwingTask: TaskHookSubject = {
                ...createTaskSubject(),
                GetAll: () => {
                    throw new Error('FLS getter denied');
                },
            };

            const nonBlocking = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: throwingTask,
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });
            expect(nonBlocking.Invoked).toBe(true);
            expect(nonBlocking.Success).toBe(false);
            expect(nonBlocking.FailureCategory).toBe('action_exception');

            await expect(
                TaskLifecycleHookEngine.Instance.InvokeAction({
                    Task: throwingTask,
                    ActionID: ACTION_CREATE_ID,
                    HookType: 'OnCreate',
                    TaskTypeCode: 'FULFILLMENT',
                    TaskTypeStatusCode: null,
                    PreviousStatus: null,
                    ContextUser: USER_A,
                    Provider: provider,
                    Options: { FailMode: 'Strict' },
                }),
            ).rejects.toBeInstanceOf(TaskLifecycleHookError);
        });

        it('CaptureImmutableTaskHookSnapshot freezes committed values so subsequent entity edits never corrupt delayed dispatch (H6)', () => {
            let liveName = 'Committed Title';
            let liveStatus: 'Open' | 'Completed' = 'Completed';
            const mutableTask: TaskHookSubject = {
                ID: TASK_ID,
                get Name() {
                    return liveName;
                },
                get Status() {
                    return liveStatus;
                },
                TaskTypeStatusID: null,
                PercentComplete: 100,
                Priority: 'High',
                DueAt: null,
                EntityInfo: { ID: '9a8b7c6d-9999-4999-8999-abcdef090001', Name: 'MJ_BizApps_Tasks: Tasks' } as EntityInfo,
                GetAll: () => ({
                    ID: TASK_ID,
                    Name: liveName,
                    Status: liveStatus,
                    PercentComplete: 100,
                    Priority: 'High',
                }),
            };

            const snapshot = CaptureImmutableTaskHookSnapshot(mutableTask);
            liveName = 'Mutated After Save';
            liveStatus = 'Open';

            expect(snapshot.Name).toBe('Committed Title');
            expect(snapshot.Status).toBe('Completed');
            expect(snapshot.GetAll()['Name']).toBe('Committed Title');
            expect(snapshot.GetAll()['Status']).toBe('Completed');
        });
    });

    describe('AsyncLocalStorage recursion guards (H9) and provider/user/event-scoped deduplication (H10)', () => {
        it('preserves recursion depth across multiple async awaits and blocks direct self-recursion', async () => {
            const { provider } = createFakeProvider();
            let nestedResult: Awaited<ReturnType<typeof TaskLifecycleHookEngine.Instance.InvokeAction>> | null = null;

            H.runAction.mockImplementationOnce(async () => {
                await new Promise((r) => setTimeout(r, 5));
                expect(TaskLifecycleHookEngine.Instance.GetCurrentDepth()).toBe(1);
                nestedResult = await TaskLifecycleHookEngine.Instance.InvokeAction({
                    Task: createTaskSubject(),
                    ActionID: ACTION_CREATE_ID.toLowerCase(),
                    HookType: 'OnCreate',
                    TaskTypeCode: 'FULFILLMENT',
                    TaskTypeStatusCode: null,
                    PreviousStatus: null,
                    ContextUser: USER_A,
                    Provider: provider,
                });
                return { Success: true, Message: 'outer finished' };
            });

            const outer = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID.toUpperCase(),
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(outer.Invoked).toBe(true);
            expect(outer.Success).toBe(true);
            expect(nestedResult?.Invoked).toBe(false);
            expect(nestedResult?.SkippedReason).toBe('recursion_guard');
            expect(H.runAction).toHaveBeenCalledTimes(1);
            expect(TaskLifecycleHookEngine.Instance.GetCurrentDepth()).toBe(0);
        });

        it('enforces MaxLifecycleHookDepth across multi-hop async chains', async () => {
            TasksLimitsResolver.Instance.RegisterConfigOverrides({
                RunawayGuards: { MaxLifecycleHookDepth: 2 },
            });
            const { provider } = createFakeProvider();
            let depth2Result: Awaited<ReturnType<typeof TaskLifecycleHookEngine.Instance.InvokeAction>> | null = null;
            let depth3Result: Awaited<ReturnType<typeof TaskLifecycleHookEngine.Instance.InvokeAction>> | null = null;

            H.runAction.mockImplementationOnce(async () => {
                await Promise.resolve();
                expect(TaskLifecycleHookEngine.Instance.GetCurrentDepth()).toBe(1);
                depth2Result = await TaskLifecycleHookEngine.Instance.InvokeAction({
                    Task: createTaskSubject({ ID: TASK_B_ID }),
                    ActionID: ACTION_CREATE_ID,
                    HookType: 'OnCreate',
                    TaskTypeCode: 'CHAIN',
                    TaskTypeStatusCode: null,
                    PreviousStatus: null,
                    ContextUser: USER_A,
                    Provider: provider,
                });
                return { Success: true };
            });
            H.runAction.mockImplementationOnce(async () => {
                await Promise.resolve();
                expect(TaskLifecycleHookEngine.Instance.GetCurrentDepth()).toBe(2);
                depth3Result = await TaskLifecycleHookEngine.Instance.InvokeAction({
                    Task: createTaskSubject({ ID: TASK_C_ID }),
                    ActionID: ACTION_CREATE_ID,
                    HookType: 'OnCreate',
                    TaskTypeCode: 'CHAIN',
                    TaskTypeStatusCode: null,
                    PreviousStatus: null,
                    ContextUser: USER_A,
                    Provider: provider,
                });
                return { Success: true };
            });

            const root = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'CHAIN',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(root.Success).toBe(true);
            expect(depth2Result?.Success).toBe(true);
            expect(depth3Result?.Invoked).toBe(false);
            expect(depth3Result?.SkippedReason).toBe('max_depth_exceeded');
            expect(H.runAction).toHaveBeenCalledTimes(2);
        });

        it('isolates in-flight deduplication across distinct providers, users, and logical events while blocking true duplicates (H10)', async () => {
            const { provider: provider1 } = createFakeProvider();
            const { provider: provider2 } = createFakeProvider();
            let releaseFirst: (() => void) | null = null;
            const gate = new Promise<void>((resolve) => {
                releaseFirst = resolve;
            });

            H.runAction.mockImplementationOnce(async () => {
                await gate;
                return { Success: true, Message: 'first' };
            });
            H.runAction.mockResolvedValue({ Success: true, Message: 'other' });

            const p1 = TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider1,
                Options: { LogicalEventID: 'evt-1' },
            });
            await Promise.resolve();

            // Exact duplicate (same provider, same user, same event): blocked
            const dup = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider1,
                Options: { LogicalEventID: 'evt-1' },
            });
            expect(dup.Invoked).toBe(false);
            expect(dup.SkippedReason).toBe('duplicate_in_flight');

            // Different logical event on same provider: allowed
            const diffEvent = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider1,
                Options: { LogicalEventID: 'evt-2' },
            });
            expect(diffEvent.Invoked).toBe(true);

            // Different provider: allowed
            const diffProvider = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider2,
                Options: { LogicalEventID: 'evt-1' },
            });
            expect(diffProvider.Invoked).toBe(true);

            // Different user on same provider: allowed
            const diffUser = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'FULFILLMENT',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_B,
                Provider: provider1,
                Options: { LogicalEventID: 'evt-1' },
            });
            expect(diffUser.Invoked).toBe(true);

            releaseFirst?.();
            const r1 = await p1;
            expect(r1.Success).toBe(true);
        });
    });

    describe('Linked artifact capture & TaskArtifactLinkHelper (H1/H4/H5/M3/M5/M6/M7/M8/M9)', () => {
        it('ignores Input-only params, handles malformed JSON null elements safely, normalizes UUIDs, and bounds count (M7/M8/M9)', () => {
            TasksLimitsResolver.Instance.RegisterConfigOverrides({
                RunawayGuards: { MaxHookArtifactsPerInvocation: 2 },
            });

            const specs = ExtractArtifactsFromActionResult({
                Success: true,
                Params: [
                    // Input-only MUST be ignored (M7)
                    { Name: 'ArtifactID', Value: ARTIFACT_DENIED_ID, Type: 'Input' },
                    { Name: 'ArtifactID', Value: ARTIFACT_1_ID.toUpperCase(), Type: 'Output' },
                    { Name: 'ArtifactName', Value: 'Generated Report PDF', Type: 'Output' },
                    // Malformed JSON array containing null, number, invalid UUID MUST NOT throw (M8)
                    {
                        Name: 'ArtifactIDs',
                        Value: JSON.stringify([null, 42, ARTIFACT_1_ID.toLowerCase(), ARTIFACT_2_ID.toUpperCase(), 'not-a-uuid']),
                        Type: 'Output',
                    },
                    {
                        Name: 'LinkedArtifacts',
                        Value: JSON.stringify([
                            null,
                            { ArtifactID: ARTIFACT_2_ID.toLowerCase(), Description: 'Summary Sheet' },
                            { ArtifactID: 'a0b1c2d3-5555-4555-8555-abcdef050099', Description: 'Exceeds max cap' },
                        ]),
                        Type: 'Both',
                    },
                ],
            });

            expect(specs).toEqual([
                {
                    ArtifactID: ARTIFACT_1_ID.toLowerCase(),
                    Label: 'Generated Report PDF',
                    Description: null,
                },
                {
                    ArtifactID: ARTIFACT_2_ID.toLowerCase(),
                    Label: null,
                    Description: 'Summary Sheet',
                },
            ]);
        });

        it('verifies MJ: Artifacts accessibility under ContextUser, skips existing & inaccessible links, and writes canonical UUIDs (H1/H4/M6)', async () => {
            const { provider, savedEntities } = createFakeProvider();
            H.runViewImpl = async (params) => {
                if (params.EntityName === 'MJ: Artifacts') {
                    // Only ARTIFACT_1 and ARTIFACT_2 are accessible; ARTIFACT_DENIED is filtered out
                    return {
                        Success: true,
                        Results: [{ ID: ARTIFACT_1_ID.toUpperCase() }, { ID: ARTIFACT_2_ID.toUpperCase() }],
                    };
                }
                // ARTIFACT_1 already linked
                return {
                    Success: true,
                    Results: [{ ID: 'existing-link-1', RecordID: ARTIFACT_1_ID.toUpperCase() }],
                };
            };

            H.runAction.mockResolvedValueOnce({
                Success: true,
                Message: 'Artifacts ready',
                Params: [
                    { Name: 'ArtifactID', Value: ARTIFACT_1_ID.toLowerCase(), Type: 'Output' },
                    {
                        Name: 'LinkedArtifacts',
                        Value: JSON.stringify([
                            { ArtifactID: ARTIFACT_2_ID.toUpperCase(), Label: 'Generated Document PDF' },
                            { ArtifactID: ARTIFACT_DENIED_ID, Label: 'Inaccessible Secret Doc' },
                        ]),
                        Type: 'Output',
                    },
                ],
            });

            const res = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'DOCUMENT_PACKAGE',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(res.Invoked).toBe(true);
            // ARTIFACT_DENIED was inaccessible -> PartialFailure is surfaced (M3) while accessible ARTIFACT_2 was still linked!
            expect(res.Success).toBe(false);
            expect(res.PartialFailure).toBe(true);
            expect(res.FailureCategory).toBe('artifact_link_failed');
            expect(res.LinkedArtifacts).toHaveLength(1);
            expect(res.LinkedArtifacts?.[0].ArtifactID).toBe(ARTIFACT_2_ID.toLowerCase());
            expect(res.LinkedArtifacts?.[0].Description).toBe('Generated Document PDF');
            expect(res.ArtifactLinkErrors?.[0]).toContain('not accessible');

            // H1: Both TaskLink and diagnostic TaskActivity saved under normal authorization, NOT inside TaskGraphChildScope
            expect(H.inTaskGraphChildScopeChecks).toEqual([false, false]);

            const taskLinks = savedEntities.filter((e) => e.EntityName === 'MJ_BizApps_Tasks: Task Links');
            expect(taskLinks).toHaveLength(1);
            expect(taskLinks[0].RecordID).toBe(ARTIFACT_2_ID.toLowerCase());
        });

        it('strips signed URLs from ArtifactDescription/Label before saving shared TaskLinks (H4) and generates globally unique logicalEventIDs (H10)', async () => {
            const { provider, savedEntities } = createFakeProvider();
            H.runViewImpl = async (params) => {
                if (params.EntityName === 'MJ: Artifacts') {
                    return { Success: true, Results: [{ ID: ARTIFACT_1_ID }] };
                }
                return { Success: true, Results: [] };
            };

            const res = await LinkArtifactsToTask({
                TaskID: TASK_ID,
                Artifacts: [
                    {
                        ArtifactID: ARTIFACT_1_ID,
                        Label: 'Document Label',
                        Description: 'Download at https://storage.example.test/doc.pdf?sig=secret123',
                    },
                ],
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(res.Errors).toEqual([]);
            expect(res.Linked).toHaveLength(1);
            expect(savedEntities[0].Description).not.toContain('https://');
            expect(savedEntities[0].Description).not.toContain('secret123');
            expect(savedEntities[0].Description).toContain('Document Label');

            // Globally unique event IDs across independent instances
            const id1 = NextTaskLogicalEventID(TASK_ID);
            const id2 = NextTaskLogicalEventID(TASK_ID);
            expect(id1).not.toBe(id2);
        });

        it('surfaces artifact link failures in NonBlocking mode and throws TaskLifecycleHookError in Strict mode (M3)', async () => {
            const { provider } = createFakeProvider({ failLinkSave: true });
            H.runViewImpl = async (params) => {
                if (params.EntityName === 'MJ: Artifacts') {
                    return { Success: true, Results: [{ ID: ARTIFACT_2_ID }] };
                }
                return { Success: true, Results: [] };
            };

            const actionPayload: TaskHookActionResultPayload = {
                Success: true,
                Message: 'ok',
                Params: [{ Name: 'ArtifactID', Value: ARTIFACT_2_ID, Type: 'Output' }],
            };

            H.runAction.mockResolvedValueOnce(actionPayload);
            const nonBlocking = await TaskLifecycleHookEngine.Instance.InvokeAction({
                Task: createTaskSubject(),
                ActionID: ACTION_CREATE_ID,
                HookType: 'OnCreate',
                TaskTypeCode: 'DOCUMENT_PACKAGE',
                TaskTypeStatusCode: null,
                PreviousStatus: null,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(nonBlocking.Invoked).toBe(true);
            expect(nonBlocking.Success).toBe(false);
            expect(nonBlocking.PartialFailure).toBe(true);
            expect(nonBlocking.FailureCategory).toBe('artifact_link_failed');
            expect(nonBlocking.ArtifactLinkErrors?.[0]).toContain('link write denied');

            H.runAction.mockResolvedValueOnce(actionPayload);
            await expect(
                TaskLifecycleHookEngine.Instance.InvokeAction({
                    Task: createTaskSubject(),
                    ActionID: ACTION_CREATE_ID,
                    HookType: 'OnCreate',
                    TaskTypeCode: 'DOCUMENT_PACKAGE',
                    TaskTypeStatusCode: null,
                    PreviousStatus: null,
                    ContextUser: USER_A,
                    Provider: provider,
                    Options: { FailMode: 'Strict' },
                }),
            ).rejects.toBeInstanceOf(TaskLifecycleHookError);
        });

        it('reconciles concurrent duplicate-key link races cleanly into SkippedExisting (M6)', async () => {
            const { provider } = createFakeProvider({ failLinkSaveAsRace: true });
            let linkLookupCount = 0;
            H.runViewImpl = async (params) => {
                if (params.EntityName === 'MJ: Artifacts') {
                    return { Success: true, Results: [{ ID: ARTIFACT_2_ID }] };
                }
                linkLookupCount++;
                // First lookup sees absent; second lookup (after duplicate-key save failure) sees it exists
                if (linkLookupCount === 1) {
                    return { Success: true, Results: [] };
                }
                return { Success: true, Results: [{ ID: 'raced-link', RecordID: ARTIFACT_2_ID.toUpperCase() }] };
            };

            const res = await LinkArtifactsToTask({
                TaskID: TASK_ID,
                Artifacts: [{ ArtifactID: ARTIFACT_2_ID.toLowerCase(), Label: 'Label' }],
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(res.Errors).toEqual([]);
            expect(res.Linked).toEqual([]);
            expect(res.SkippedExisting).toEqual([ARTIFACT_2_ID.toLowerCase()]);
        });

        it('GetTaskLinkedArtifacts uses RunView.FromMetadataProvider when RunViewProvider is omitted and filters inaccessible artifacts (H4/H5)', async () => {
            const { provider } = createFakeProvider({ omitRunViewMethod: true });
            H.runViewImpl = async (params) => {
                if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                    return {
                        Success: true,
                        Results: [
                            { ID: 'link-1', RecordID: ARTIFACT_1_ID.toUpperCase(), Description: 'Visible PDF' },
                            { ID: 'link-2', RecordID: ARTIFACT_DENIED_ID, Description: 'Hidden PDF' },
                        ],
                    };
                }
                return {
                    Success: true,
                    Results: [{ ID: ARTIFACT_1_ID.toLowerCase() }],
                };
            };

            const links = await GetTaskLinkedArtifacts({
                TaskID: TASK_ID,
                ContextUser: USER_A,
                Provider: provider,
            });

            expect(H.fromMetadataProviderCalls).toEqual([provider]);
            expect(links).toEqual([
                { TaskLinkID: 'link-1', TaskID: TASK_ID, ArtifactID: ARTIFACT_1_ID.toLowerCase(), Description: 'Visible PDF' },
            ]);
            expect(H.runViewCalls[0]?.ContextUser).toBe(USER_A);
        });

        it('DeduplicateArtifactSpecs normalizes mixed-case UUIDs and merges metadata', () => {
            expect(
                DeduplicateArtifactSpecs([
                    { ArtifactID: ARTIFACT_1_ID.toUpperCase(), Label: 'Doc A' },
                    { ArtifactID: ARTIFACT_1_ID.toLowerCase(), Description: 'Extra details' },
                    { ArtifactID: 'bad-id' },
                ]),
            ).toEqual([
                {
                    ArtifactID: ARTIFACT_1_ID.toLowerCase(),
                    Label: 'Doc A',
                    Description: 'Extra details',
                },
            ]);
        });

        it('strips relative signed URLs (H4), deep-clones Date fields in snapshots (H6), and bounds action-result array scans (M9)', () => {
            const detailed = ExtractArtifactsDetailedFromActionResult({
                Success: true,
                Params: [
                    { Name: 'ArtifactID', Value: ARTIFACT_1_ID, Type: 'Output' },
                    { Name: 'ArtifactDescription', Value: 'Confidential title — /files/read?sig=synthetic', Type: 'Output' },
                ],
            });
            expect(detailed.Specs[0]?.Description).toBe('Confidential title');

            // H6: Mutating original Date does not mutate captured snapshot
            const originalDue = new Date('2026-08-01T00:00:00Z');
            const task = createTaskSubject({ DueAt: originalDue });
            const snap = CaptureImmutableTaskHookSnapshot(task);
            originalDue.setUTCFullYear(2099);
            expect((snap.GetAll()['DueAt'] as Date).getUTCFullYear()).toBe(2026);

            // M9: Array of individual ActionResults containing ArtifactID respects scan budget
            const manyResults = Array.from({ length: 150 }, () => ({
                Success: true,
                Params: [{ Name: 'ArtifactID', Value: ARTIFACT_1_ID, Type: 'Output' as const }],
            }));
            const bounded = ExtractArtifactsDetailedFromActionResult(manyResults);
            expect(bounded.OversizedRejected).toBe(true);
            expect(bounded.TruncatedCount).toBeGreaterThan(0);
        });
    });
});
