/**
 * @fileoverview Pluggable meeting follow-up task writer (`BizAppsTasksMeetingFollowUpWriter`)
 * so MJ Meet AI Memory / post-meeting note extractors write idempotent `MJ_BizApps_Tasks: Tasks`
 * linked via `MJ_BizApps_Tasks: Task Links` back to the canonical `MJ_BizApps_Tasks: Meetings`
 * record (and optional `Task Assignments` for resolved owners).
 *
 * Security, Correctness & Idempotency Guarantees:
 * - Resolves and assigns mandatory `Task.TypeID` (`ACTION_ITEM` / `FOLLOW_UP`) via taxonomy lookup
 *   and fails explicitly when unavailable (H6).
 * - Uses durable `SourceItemKey` (or deterministic hash) provenance in `TaskLink.Description`,
 *   per-meeting locking, transactional `Task + TaskLink` creation (zero orphan tasks on link failure),
 *   missing-assignment repair on replay, and aborts when duplicate detection fails (H7).
 * - Fails closed on missing/unrecognized Meeting visibility and unconditionally enforces
 *   `Visibility = 'Private'` for follow-ups originating from Private meetings (H8).
 * - Queries `Task Roles` by `Name IN ('Primary', 'Owner', 'Assignee')` (M2), requires timestamp
 *   disambiguation on ambiguous recurring `ICalUID` matches (M3), uses surrogate-safe
 *   `NormalizeMeetingICalUID` (M4), surfaces assignment failures (M5), and provides
 *   `DrainPendingFollowUpWriters` for startup-order independence (M6).
 *
 * @module @mj-biz-apps/tasks-server
 */
import { createHash } from 'node:crypto';
import {
    DatabaseProviderBase,
    LogError,
    RunView,
    type EntityTransactionScope,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import {
    EscapeSQLString,
    GetGlobalObjectStore,
    IsValidUUID,
    NormalizeUUID,
} from '@memberjunction/global';
import type {
    mjBizAppsTasksTaskAssignmentEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskLinkEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    ComputeMeetingFollowUpFingerprint,
    MEETING_ENTITY,
    PEOPLE_ENTITY,
    RegisterBizAppsTasksFollowUpTaskWriter,
    SetBizAppsTasksFollowUpWriterServerDelegate,
    TasksEngineBase,
    TasksLimitsResolver,
    type MeetActionExecutionResultLike,
    type MeetingFollowUpTaskInputLike,
} from '@mj-biz-apps/tasks-core';
import { NormalizeMeetingICalUID } from '@mj-biz-apps/tasks-entities-server';

const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_TYPE_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const TASK_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Links';
const TASK_ASSIGNMENT_ENTITY = 'MJ_BizApps_Tasks: Task Assignments';
const TASK_ROLE_ENTITY = 'MJ_BizApps_Tasks: Task Roles';

// ProtocolLimit: 60s occurrence correlation tolerance for recurring ICalUID disambiguation.
const ICAL_OCCURRENCE_WINDOW_MS = 60_000;
// ProtocolLimit: Max TaskLink pagination pages before failing closed against unbounded queries.
const MAX_TASK_LINK_PAGES = 20;
const FOLLOWUP_KEY_TAG_RE = /\[mj:followup-key=([a-f0-9]{16,64})\]/i;

export const FOLLOW_UP_WRITER_REGISTRY_GLOBAL_KEY = '___SINGLETON__MeetingFollowUpTaskWriterRegistry';
export const PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY = '___MJ_MEETING_FOLLOW_UP_PENDING_WRITERS__';
const FOLLOW_UP_LOCKS_GLOBAL_KEY = '___MJ_MEETING_FOLLOW_UP_LOCKS__';

const fallbackMeetingFollowUpLocks = new Map<string, Promise<void>>();

function getMeetingFollowUpLockMap(): Map<string, Promise<void>> {
    const store = GetGlobalObjectStore();
    if (!store) return fallbackMeetingFollowUpLocks;
    const existing = store[FOLLOW_UP_LOCKS_GLOBAL_KEY];
    if (existing instanceof Map) {
        return existing as Map<string, Promise<void>>;
    }
    const created = new Map<string, Promise<void>>();
    store[FOLLOW_UP_LOCKS_GLOBAL_KEY] = created;
    return created;
}

/**
 * H6: Global-store per-meeting lock so multiple writer instances or module loads in the same
 * process always serialize cleanly alongside database transactional locking.
 */
async function withMeetingFollowUpLock<T>(meetingID: string, fn: () => Promise<T>): Promise<T> {
    const lockMap = getMeetingFollowUpLockMap();
    const key = NormalizeUUID(meetingID);
    const prev = lockMap.get(key) ?? Promise.resolve();
    let release!: () => void;
    const next = new Promise<void>((resolve) => {
        release = resolve;
    });
    const chained = prev.then(() => next);
    lockMap.set(key, chained);
    await prev;
    try {
        return await fn();
    } finally {
        release();
        if (lockMap.get(key) === chained) {
            lockMap.delete(key);
        }
    }
}

interface TransactionalSqlProvider extends IMetadataProvider {
    SupportsEntityTransactions?: boolean;
    BeginEntityTransaction?: () => Promise<EntityTransactionScope>;
    PlatformKey?: string;
    ExecuteSQL?: <T>(
        query: string,
        parameters?: unknown[],
        options?: unknown,
        contextUser?: UserInfo,
    ) => Promise<Array<T>>;
}

/**
 * H6: Detects transaction-capable database providers structurally (matching `TaskCheckInEntityServer`)
 * so wrapped providers or duplicated `@memberjunction/core` class copies are never silently skipped.
 */
function asTransactionalProvider(provider: IMetadataProvider): TransactionalSqlProvider | null {
    const candidate = provider as TransactionalSqlProvider;
    if (provider instanceof DatabaseProviderBase) {
        return candidate;
    }
    if (candidate.SupportsEntityTransactions === true && typeof candidate.BeginEntityTransaction === 'function') {
        return candidate;
    }
    return null;
}

/**
 * H6: Acquires a database transaction-scoped advisory lock (`sp_getapplock` on SQL Server,
 * `pg_advisory_xact_lock` on PostgreSQL) inside an open `BeginEntityTransaction()` scope so
 * multi-process / multi-worker concurrent follow-up writes serialize atomically across workers.
 * Fails closed when a transactional provider does not expose `ExecuteSQL`!
 */
async function acquireMeetingFollowUpDbLock(
    dbProvider: TransactionalSqlProvider,
    meetingID: string,
    contextUser: UserInfo,
): Promise<{ Acquired: boolean; Error?: string }> {
    if (typeof dbProvider.ExecuteSQL !== 'function') {
        return {
            Acquired: false,
            Error: `Transactional follow-up write requires ExecuteSQL advisory-lock support for Meeting ${meetingID}.`,
        };
    }
    const resourceName = `mj:bizapps-tasks:followup:${NormalizeUUID(meetingID)}`;
    const isPg = String(dbProvider.PlatformKey ?? '').trim().toLowerCase().includes('postgre');
    try {
        if (isPg) {
            const digest = createHash('sha256').update(resourceName, 'utf8').digest();
            const lockKey = digest.readBigInt64BE(0);
            await dbProvider.ExecuteSQL<{ acquired: string }>(
                `SELECT pg_advisory_xact_lock(${lockKey.toString()}) AS acquired`,
                undefined,
                undefined,
                contextUser,
            );
            return { Acquired: true };
        }
        const safeResource = EscapeSQLString(resourceName);
        const rows = await dbProvider.ExecuteSQL<{ LockResult: number }>(
            `DECLARE @res INT; EXEC @res = sp_getapplock @Resource = N'${safeResource}', @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 10000; SELECT @res AS LockResult;`,
            undefined,
            undefined,
            contextUser,
        );
        const resultCode = Number(rows?.[0]?.LockResult);
        if (!Number.isFinite(resultCode) || resultCode < 0) {
            return {
                Acquired: false,
                Error: `Could not acquire SQL Server transaction lock for Meeting ${meetingID} (sp_getapplock returned ${String(rows?.[0]?.LockResult)}).`,
            };
        }
        return { Acquired: true };
    } catch (err) {
        return {
            Acquired: false,
            Error: `Could not acquire database transaction lock for Meeting ${meetingID}: ${err instanceof Error ? err.message : String(err)}`,
        };
    }
}

function canReadEntity(provider: IMetadataProvider, entityName: string, contextUser: UserInfo): boolean {
    const entity = provider.EntityByName(entityName);
    if (!entity) return false;
    return entity.GetUserPermisions(contextUser).CanRead;
}

function canReadField(provider: IMetadataProvider, entityName: string, fieldName: string, contextUser: UserInfo): boolean {
    const entity = provider.EntityByName(entityName);
    if (!entity) return false;
    if (!entity.GetUserPermisions(contextUser).CanRead) return false;
    if (typeof entity.GetDeniedReadFields === 'function') {
        const denied = entity.GetDeniedReadFields(contextUser);
        if (denied && denied.has(fieldName.toLowerCase())) {
            return false;
        }
    }
    return true;
}

function computeFollowUpFingerprint(item: MeetingFollowUpItemInput, trimmedTitle: string): string {
    return ComputeMeetingFollowUpFingerprint(item.SourceItemKey, trimmedTitle);
}

function extractFollowUpFingerprint(description: string | null | undefined): string | null {
    if (!description) return null;
    const match = FOLLOWUP_KEY_TAG_RE.exec(description);
    return match ? match[1].toLowerCase() : null;
}

export type TaskPriorityValue = mjBizAppsTasksTaskEntity['Priority'];
export type TaskVisibilityValue = mjBizAppsTasksTaskEntity['Visibility'];

export interface MeetingFollowUpItemInput {
    /** Optional durable source-item key (e.g. MJ Meet AI Memory action-item ID) for rename-safe idempotency (H7). */
    SourceItemKey?: string | null;
    /** Action-item title (`Task.Name`). */
    Title: string;
    /** Optional detailed description / transcript rationale (`Task.Description`). */
    Description?: string | null;
    /** Optional due date (`Task.DueAt`). */
    DueAt?: Date | null;
    /** Optional priority derived from `mjBizAppsTasksTaskEntity['Priority']`. */
    Priority?: TaskPriorityValue;
    /** Optional resolved `MJ_BizApps_Common: People` ID for assignment. */
    AssigneePersonID?: string | null;
    /** Optional assignee email fallback resolved via `MJ_BizApps_Common: People`. */
    AssigneeEmail?: string | null;
    /** Optional organization scope (`Task.OrganizationID`). */
    OrganizationID?: string | null;
    /** Optional visibility override (rejected if widening a Private meeting's follow-up to non-Private, H8). */
    Visibility?: TaskVisibilityValue;
}

export interface MeetingFollowUpWriteRequest {
    /** Canonical `MJ_BizApps_Tasks: Meetings` ID (when already known). */
    MeetingID?: string | null;
    /** Optional MJ Core Meeting (`CoreMeetingID`) fallback used to locate the canonical Meeting. */
    CoreMeetingID?: string | null;
    /** Optional RFC 5545 `ICalUID` fallback used to locate the canonical Meeting. */
    ICalUID?: string | null;
    /** Optional occurrence start timestamp used to disambiguate recurring `ICalUID` lookups (M3). */
    StartsAt?: Date | null;
    /** Follow-up items to materialize as linked Tasks. */
    Items: readonly MeetingFollowUpItemInput[];
}

export interface MeetingFollowUpItemOutcome {
    Title: string;
    TaskID: string | null;
    Action: 'Created' | 'AlreadyLinked' | 'Failed';
    Assigned: boolean;
    ErrorMessage?: string;
}

export interface MeetingFollowUpWriteResult {
    Success: boolean;
    MeetingID: string | null;
    CreatedCount: number;
    SkippedDuplicateCount: number;
    Outcomes: MeetingFollowUpItemOutcome[];
    Issues: string[];
}

/** Structural contract compatible with MJ Core's pluggable meeting follow-up task writer registry. */
export interface MeetingFollowUpWriterContract {
    readonly WriterKey: string;
    WriteFollowUpTasks(
        request: MeetingFollowUpWriteRequest,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<MeetingFollowUpWriteResult>;
}

export interface FollowUpWriterRegistryLike {
    Register(writer: MeetingFollowUpWriterContract): void;
}

interface ExistingFollowUpTaskInfo {
    TaskID: string;
    Visibility: string | null;
}

interface ExistingLinkedTaskMaps {
    ByFingerprint: Map<string, ExistingFollowUpTaskInfo>;
    Error?: string;
}

/**
 * Materializes meeting action items as idempotent `MJ_BizApps_Tasks: Tasks` linked to the
 * canonical `MJ_BizApps_Tasks: Meetings` record via `MJ_BizApps_Tasks: Task Links`.
 */
export class BizAppsTasksMeetingFollowUpWriter implements MeetingFollowUpWriterContract {
    public readonly WriterKey = 'bizapps-tasks.meeting-follow-up-writer';

    public async WriteFollowUpTasks(
        request: MeetingFollowUpWriteRequest,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<MeetingFollowUpWriteResult> {
        if (!request.Items || request.Items.length === 0) {
            return {
                Success: true,
                MeetingID: request.MeetingID ?? null,
                CreatedCount: 0,
                SkippedDuplicateCount: 0,
                Outcomes: [],
                Issues: [],
            };
        }

        const meetingInfo = await this.resolveCanonicalMeeting(request, provider, contextUser);
        if (meetingInfo.Error || !meetingInfo.ID) {
            return {
                Success: false,
                MeetingID: null,
                CreatedCount: 0,
                SkippedDuplicateCount: 0,
                Outcomes: [],
                Issues: [meetingInfo.Error ?? 'Unable to resolve canonical BizApps Tasks Meeting for follow-up items.'],
            };
        }

        return withMeetingFollowUpLock(meetingInfo.ID, () =>
            this.writeFollowUpsSerialized(request, meetingInfo.ID!, provider, contextUser),
        );
    }

    private async writeFollowUpsSerialized(
        request: MeetingFollowUpWriteRequest,
        meetingID: string,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<MeetingFollowUpWriteResult> {
        const issues: string[] = [];
        const outcomes: MeetingFollowUpItemOutcome[] = [];

        const meetingEntity = provider.EntityByName(MEETING_ENTITY);
        if (!meetingEntity) {
            return {
                Success: false,
                MeetingID: meetingID,
                CreatedCount: 0,
                SkippedDuplicateCount: 0,
                Outcomes: [],
                Issues: [`Entity '${MEETING_ENTITY}' is not available in metadata.`],
            };
        }

        // H8: Revalidate Meeting visibility INSIDE the per-meeting lock (never rely on stale pre-lock read!)
        const initialVis = await this.refreshMeetingVisibility(meetingID, provider, contextUser);
        if (initialVis.Error) {
            return {
                Success: false,
                MeetingID: meetingID,
                CreatedCount: 0,
                SkippedDuplicateCount: 0,
                Outcomes: [],
                Issues: [initialVis.Error],
            };
        }

        // H6 + M5: Resolve mandatory Task.TypeID & default TaskRole (provider-verified TasksEngineBase
        // cache first; cold-cache batched via single RunViews call!).
        const taxonomy = await this.resolveTaskTaxonomies(provider, contextUser);
        if (taxonomy.Error || !taxonomy.ActionTypeID) {
            return {
                Success: false,
                MeetingID: meetingID,
                CreatedCount: 0,
                SkippedDuplicateCount: 0,
                Outcomes: [],
                Issues: [taxonomy.Error ?? 'No active ACTION_ITEM or FOLLOW_UP Task Type is available.'],
            };
        }
        const actionTypeID = taxonomy.ActionTypeID;

        const peopleEntity = provider.EntityByName(PEOPLE_ENTITY);
        const defaultRoleID = taxonomy.DefaultRoleID;
        const dbProvider = asTransactionalProvider(provider);

        // When NOT running on a transactional DatabaseProviderBase, pre-load existing linked follow-ups
        // once inside the global lock; on DatabaseProviderBase, re-load INSIDE each item's transaction
        // after acquiring the DB advisory lock so cross-worker races cannot create duplicates (H6 + H8).
        let nonTxExisting: ExistingLinkedTaskMaps | null = null;
        if (!dbProvider) {
            nonTxExisting = await this.loadExistingLinkedTasks(meetingEntity.ID, meetingID, provider, contextUser);
            if (nonTxExisting.Error) {
                return {
                    Success: false,
                    MeetingID: meetingID,
                    CreatedCount: 0,
                    SkippedDuplicateCount: 0,
                    Outcomes: [],
                    Issues: [nonTxExisting.Error],
                };
            }
        }

        let createdCount = 0;
        let skippedDuplicateCount = 0;

        for (const item of request.Items) {
            const trimmedTitle = item.Title?.trim();
            if (!trimmedTitle) {
                const msg = 'Follow-up item title is required.';
                issues.push(msg);
                outcomes.push({
                    Title: '',
                    TaskID: null,
                    Action: 'Failed',
                    Assigned: false,
                    ErrorMessage: msg,
                });
                continue;
            }

            const fingerprint = computeFollowUpFingerprint(item, trimmedTitle);
            const titleKey = trimmedTitle.toLowerCase();

            // M3: Distinguish People lookup failure from genuinely absent person BEFORE creating any Task!
            const assigneeLookup = await this.resolveAssigneePersonID(item, provider, contextUser);
            if (assigneeLookup.Error) {
                issues.push(assigneeLookup.Error);
                outcomes.push({
                    Title: trimmedTitle,
                    TaskID: null,
                    Action: 'Failed',
                    Assigned: false,
                    ErrorMessage: assigneeLookup.Error,
                });
                continue;
            }

            const itemOutcome = await this.upsertSingleFollowUpItem(
                {
                    item,
                    trimmedTitle,
                    fingerprint,
                    titleKey,
                    actionTypeID,
                    meetingEntityID: meetingEntity.ID,
                    meetingID,
                    peopleEntityID: peopleEntity?.ID ?? null,
                    assigneePersonID: assigneeLookup.PersonID,
                    defaultRoleID,
                    dbProvider,
                    nonTxExisting,
                },
                provider,
                contextUser,
            );
            outcomes.push(itemOutcome);
            if (itemOutcome.Action === 'Created') {
                createdCount++;
            } else if (itemOutcome.Action === 'AlreadyLinked') {
                skippedDuplicateCount++;
            } else if (itemOutcome.ErrorMessage) {
                issues.push(itemOutcome.ErrorMessage);
            }
        }

        const failedCount = outcomes.filter((o) => o.Action === 'Failed').length;
        return {
            Success: failedCount === 0,
            MeetingID: meetingID,
            CreatedCount: createdCount,
            SkippedDuplicateCount: skippedDuplicateCount,
            Outcomes: outcomes,
            Issues: issues,
        };
    }

    /**
     * H6 + H7 + H8: Atomically serializes across workers (`BeginEntityTransaction` + DB advisory lock),
     * revalidates Meeting visibility inside the write boundary, checks follow-up provenance inside the
     * transaction, and creates `Task + TaskLink (+ TaskAssignment)` or repairs missing assignment on
     * verified follow-up provenance only.
     */
    private async upsertSingleFollowUpItem(
        params: {
            item: MeetingFollowUpItemInput;
            trimmedTitle: string;
            fingerprint: string;
            titleKey: string;
            actionTypeID: string;
            meetingEntityID: string;
            meetingID: string;
            peopleEntityID: string | null;
            assigneePersonID: string | null;
            defaultRoleID: string | null;
            dbProvider: TransactionalSqlProvider | null;
            nonTxExisting: ExistingLinkedTaskMaps | null;
        },
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<MeetingFollowUpItemOutcome> {
        const scope =
            params.dbProvider && typeof params.dbProvider.BeginEntityTransaction === 'function'
                ? await params.dbProvider.BeginEntityTransaction()
                : null;
        try {
            if (params.dbProvider && scope) {
                const dbLock = await acquireMeetingFollowUpDbLock(params.dbProvider, params.meetingID, contextUser);
                if (!dbLock.Acquired) {
                    await scope.Rollback();
                    return {
                        Title: params.trimmedTitle,
                        TaskID: null,
                        Action: 'Failed',
                        Assigned: false,
                        ErrorMessage: dbLock.Error ?? 'Failed acquiring follow-up DB transaction lock.',
                    };
                }
            }

            // H6 + H7: Load verified follow-up provenance inside the transaction (or shared non-tx map).
            const existing =
                params.dbProvider
                    ? await this.loadExistingLinkedTasks(params.meetingEntityID, params.meetingID, provider, contextUser)
                    : params.nonTxExisting!;
            if (existing.Error) {
                if (scope) await scope.Rollback();
                return {
                    Title: params.trimmedTitle,
                    TaskID: null,
                    Action: 'Failed',
                    Assigned: false,
                    ErrorMessage: existing.Error,
                };
            }

            // H8: Revalidate Meeting visibility AFTER provenance loading and RIGHT BEFORE creating or
            // mutating any Task so a concurrent Standard -> Private transition during provenance reads
            // is strictly observed!
            const currentVis = await this.refreshMeetingVisibility(params.meetingID, provider, contextUser);
            if (currentVis.Error) {
                if (scope) await scope.Rollback();
                return {
                    Title: params.trimmedTitle,
                    TaskID: null,
                    Action: 'Failed',
                    Assigned: false,
                    ErrorMessage: currentVis.Error,
                };
            }
            const meetingIsPrivate = currentVis.IsPrivate;

            // H8: Private meetings strictly forbid widening follow-up tasks to Organization or Team!
            if (meetingIsPrivate && params.item.Visibility && params.item.Visibility !== 'Private') {
                if (scope) await scope.Rollback();
                return {
                    Title: params.trimmedTitle,
                    TaskID: null,
                    Action: 'Failed',
                    Assigned: false,
                    ErrorMessage: `Refusing to create non-Private (${params.item.Visibility}) follow-up task from a Private meeting.`,
                };
            }

            // H7: Exact provenance fingerprint match ONLY — an unkeyed action (title fingerprint)
            // NEVER reuses or assigns a same-title task carrying a different SourceItemKey fingerprint!
            const existingInfo = existing.ByFingerprint.get(params.fingerprint);

            if (existingInfo) {
                // H7: Validate existing follow-up task visibility before repairing assignment!
                if (meetingIsPrivate && existingInfo.Visibility?.trim().toLowerCase() !== 'private') {
                    if (scope) await scope.Rollback();
                    return {
                        Title: params.trimmedTitle,
                        TaskID: existingInfo.TaskID,
                        Action: 'Failed',
                        Assigned: false,
                        ErrorMessage: `Refusing to mutate non-Private existing follow-up Task ${existingInfo.TaskID} for a Private meeting.`,
                    };
                }
                const repair = await this.ensureAssigneeOnTask(
                    existingInfo.TaskID,
                    params.assigneePersonID,
                    params.peopleEntityID,
                    params.defaultRoleID,
                    provider,
                    contextUser,
                );
                if (repair.Error) {
                    if (scope) await scope.Rollback();
                    return {
                        Title: params.trimmedTitle,
                        TaskID: existingInfo.TaskID,
                        Action: 'Failed',
                        Assigned: false,
                        ErrorMessage: repair.Error,
                    };
                }
                // H8: Final pre-commit visibility revalidation on existing-task assignment repair too,
                // so a concurrent Standard -> Private transition during assignment repair rolls back!
                if (existingInfo.Visibility?.trim().toLowerCase() !== 'private') {
                    const finalVis = await this.refreshMeetingVisibility(params.meetingID, provider, contextUser);
                    if (finalVis.Error || finalVis.IsPrivate) {
                        if (scope) await scope.Rollback();
                        return {
                            Title: params.trimmedTitle,
                            TaskID: existingInfo.TaskID,
                            Action: 'Failed',
                            Assigned: false,
                            ErrorMessage:
                                finalVis.Error ??
                                `Meeting ${params.meetingID} became Private before commit; rolled back non-Private Task ${existingInfo.TaskID} assignment repair.`,
                        };
                    }
                }
                if (scope) await scope.Commit();
                return {
                    Title: params.trimmedTitle,
                    TaskID: existingInfo.TaskID,
                    Action: 'AlreadyLinked',
                    Assigned: repair.Assigned,
                };
            }

            const taskVisibility: TaskVisibilityValue = meetingIsPrivate
                ? 'Private'
                : (params.item.Visibility ?? 'Organization');

            const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, contextUser);
            task.NewRecord();
            task.Name = params.trimmedTitle;
            task.Description = params.item.Description?.trim() || null;
            task.TypeID = params.actionTypeID;
            task.Status = 'Open';
            task.Priority = params.item.Priority ?? 'Medium';
            task.DueAt = params.item.DueAt ?? null;
            task.Visibility = taskVisibility;
            if (params.item.OrganizationID && IsValidUUID(params.item.OrganizationID)) {
                task.OrganizationID = params.item.OrganizationID;
            }

            if (!(await task.Save())) {
                if (scope) await scope.Rollback();
                const err = task.LatestResult?.CompleteMessage ?? 'Failed to save follow-up Task.';
                LogError(`BizAppsTasksMeetingFollowUpWriter: ${err}`);
                return { Title: params.trimmedTitle, TaskID: null, Action: 'Failed', Assigned: false, ErrorMessage: err };
            }

            const link = await provider.GetEntityObject<mjBizAppsTasksTaskLinkEntity>(TASK_LINK_ENTITY, contextUser);
            link.NewRecord();
            link.TaskID = task.ID;
            link.EntityID = params.meetingEntityID;
            link.RecordID = params.meetingID;
            link.Description = `Meeting follow-up action item [mj:followup-key=${params.fingerprint}]`;
            if (!(await link.Save())) {
                if (scope) await scope.Rollback();
                const err = link.LatestResult?.CompleteMessage ?? 'Failed to link follow-up Task to Meeting.';
                LogError(`BizAppsTasksMeetingFollowUpWriter: ${err}`);
                return {
                    Title: params.trimmedTitle,
                    TaskID: scope ? null : task.ID,
                    Action: 'Failed',
                    Assigned: false,
                    ErrorMessage: err,
                };
            }

            let assigned = false;
            if (params.assigneePersonID && params.peopleEntityID) {
                const assign = await provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
                    TASK_ASSIGNMENT_ENTITY,
                    contextUser,
                );
                assign.NewRecord();
                assign.TaskID = task.ID;
                assign.AssigneeEntityID = params.peopleEntityID;
                assign.AssigneeRecordID = params.assigneePersonID;
                if (params.defaultRoleID) {
                    assign.RoleID = params.defaultRoleID;
                }
                if (await assign.Save()) {
                    assigned = true;
                } else {
                    if (scope) await scope.Rollback();
                    const err = `Failed assigning person ${params.assigneePersonID} to follow-up Task: ${assign.LatestResult?.CompleteMessage ?? 'save failed'}`;
                    return {
                        Title: params.trimmedTitle,
                        TaskID: scope ? null : task.ID,
                        Action: 'Failed',
                        Assigned: false,
                        ErrorMessage: err,
                    };
                }
            }

            // H8: Final pre-commit visibility check inside transaction — if Meeting became Private
            // concurrently while we saved a non-Private Task, roll back immediately!
            if (scope && taskVisibility !== 'Private') {
                const postSaveVis = await this.refreshMeetingVisibility(params.meetingID, provider, contextUser);
                if (postSaveVis.Error || postSaveVis.IsPrivate) {
                    await scope.Rollback();
                    return {
                        Title: params.trimmedTitle,
                        TaskID: null,
                        Action: 'Failed',
                        Assigned: false,
                        ErrorMessage:
                            postSaveVis.Error ??
                            `Meeting ${params.meetingID} transitioned to Private concurrently; rolled back non-Private follow-up Task.`,
                    };
                }
            }

            if (scope) await scope.Commit();
            if (params.nonTxExisting) {
                const createdInfo: ExistingFollowUpTaskInfo = { TaskID: task.ID, Visibility: taskVisibility };
                params.nonTxExisting.ByFingerprint.set(params.fingerprint, createdInfo);
            }
            return { Title: params.trimmedTitle, TaskID: task.ID, Action: 'Created', Assigned: assigned };
        } catch (err) {
            if (scope) {
                try {
                    await scope.Rollback();
                } catch {
                    // Ignore secondary rollback failure
                }
            }
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`BizAppsTasksMeetingFollowUpWriter: ${msg}`);
            return { Title: params.trimmedTitle, TaskID: null, Action: 'Failed', Assigned: false, ErrorMessage: msg };
        }
    }

    private async refreshMeetingVisibility(
        meetingID: string,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<{ IsPrivate: boolean; Error?: string }> {
        const rv = RunView.FromMetadataProvider(provider);
        const res = await rv.RunView<{ ID: string; Visibility: string | null }>(
            {
                EntityName: MEETING_ENTITY,
                ExtraFilter: `ID = '${EscapeSQLString(meetingID)}'`,
                Fields: ['ID', 'Visibility'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
                CacheLocal: false,
            },
            contextUser,
        );
        if (!res.Success) {
            return { IsPrivate: true, Error: `Failed revalidating Meeting visibility: ${res.ErrorMessage ?? 'unknown error'}` };
        }
        const row = res.Results?.[0];
        if (!row?.ID) {
            return { IsPrivate: true, Error: `Meeting ${meetingID} is no longer readable during follow-up write.` };
        }
        return { IsPrivate: row.Visibility?.trim().toLowerCase() !== 'standard' };
    }

    private async ensureAssigneeOnTask(
        taskID: string,
        assigneePersonID: string | null,
        peopleEntityID: string | null,
        defaultRoleID: string | null,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<{ Assigned: boolean; Error?: string }> {
        if (!assigneePersonID || !peopleEntityID) {
            return { Assigned: false };
        }
        const rv = RunView.FromMetadataProvider(provider);
        const existingRes = await rv.RunView<{ ID: string }>(
            {
                EntityName: TASK_ASSIGNMENT_ENTITY,
                ExtraFilter:
                    `TaskID = '${EscapeSQLString(taskID)}' ` +
                    `AND AssigneeEntityID = '${EscapeSQLString(peopleEntityID)}' ` +
                    `AND AssigneeRecordID = '${EscapeSQLString(assigneePersonID)}'`,
                Fields: ['ID'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
                CacheLocal: false,
            },
            contextUser,
        );
        if (!existingRes.Success) {
            return { Assigned: false, Error: `Could not verify existing TaskAssignment: ${existingRes.ErrorMessage ?? 'unknown error'}` };
        }
        if ((existingRes.Results ?? []).length > 0) {
            return { Assigned: true };
        }
        const assign = await provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
            TASK_ASSIGNMENT_ENTITY,
            contextUser,
        );
        assign.NewRecord();
        assign.TaskID = taskID;
        assign.AssigneeEntityID = peopleEntityID;
        assign.AssigneeRecordID = assigneePersonID;
        if (defaultRoleID) {
            assign.RoleID = defaultRoleID;
        }
        if (!(await assign.Save())) {
            return {
                Assigned: false,
                Error: `Failed repairing missing TaskAssignment for Task ${taskID}: ${assign.LatestResult?.CompleteMessage ?? 'save failed'}`,
            };
        }
        return { Assigned: true };
    }

    private async resolveCanonicalMeeting(
        request: MeetingFollowUpWriteRequest,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<{ ID: string | null; IsPrivate: boolean; Error?: string }> {
        const rv = RunView.FromMetadataProvider(provider);
        const singleRow = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;

        let extraFilter: string | null = null;
        let maxRows = singleRow;
        if (request.MeetingID && IsValidUUID(request.MeetingID)) {
            extraFilter = `ID = '${EscapeSQLString(request.MeetingID)}'`;
        } else if (request.CoreMeetingID && IsValidUUID(request.CoreMeetingID)) {
            extraFilter = `CoreMeetingID = '${EscapeSQLString(request.CoreMeetingID)}'`;
            maxRows = singleRow + 1;
        } else if (request.ICalUID?.trim()) {
            const normICal = NormalizeMeetingICalUID(request.ICalUID);
            if (!normICal) {
                return { ID: null, IsPrivate: true, Error: 'ICalUID is empty after normalization.' };
            }
            let timeClause = '';
            if (request.StartsAt instanceof Date && !Number.isNaN(request.StartsAt.getTime())) {
                const minIso = new Date(request.StartsAt.getTime() - ICAL_OCCURRENCE_WINDOW_MS).toISOString();
                const maxIso = new Date(request.StartsAt.getTime() + ICAL_OCCURRENCE_WINDOW_MS).toISOString();
                timeClause = ` AND StartsAt >= '${minIso}' AND StartsAt <= '${maxIso}'`;
            }
            extraFilter = `ICalUID = '${EscapeSQLString(normICal)}'${timeClause}`;
            // M3: Fetch 2 rows so recurring ICalUID ambiguity fails loudly instead of guessing!
            maxRows = singleRow + 1;
        }

        if (!extraFilter) {
            return { ID: null, IsPrivate: true, Error: 'One of MeetingID, CoreMeetingID, or ICalUID is required.' };
        }

        const res = await rv.RunView<{ ID: string; Visibility: string | null }>(
            {
                EntityName: MEETING_ENTITY,
                ExtraFilter: extraFilter,
                Fields: ['ID', 'Visibility'],
                OrderBy: '__mj_CreatedAt DESC, ID ASC',
                MaxRows: maxRows,
                ResultType: 'simple',
                CacheLocal: false,
            },
            contextUser,
        );
        if (!res.Success) {
            return { ID: null, IsPrivate: true, Error: res.ErrorMessage || 'Failed querying canonical Meeting.' };
        }
        const rows = res.Results ?? [];
        if (rows.length > 1) {
            return {
                ID: null,
                IsPrivate: true,
                Error: 'Ambiguous Meeting lookup: multiple Meetings matched; supply MeetingID or StartsAt to disambiguate.',
            };
        }
        const row = rows[0];
        if (!row?.ID) {
            return { ID: null, IsPrivate: true, Error: 'No matching canonical BizApps Tasks Meeting was found.' };
        }
        // H8: Fail closed — treat missing/null/unrecognized Visibility as Private!
        const isPrivate = row.Visibility?.trim().toLowerCase() !== 'standard';
        return { ID: row.ID, IsPrivate: isPrivate };
    }

    /**
     * M5: Provider-verified `TasksEngineBase` taxonomy cache lookup with single batched `RunViews`
     * fallback when cold-cache or when `TasksEngineBase.Instance` is bound to a different provider.
     */
    private async resolveTaskTaxonomies(
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<{ ActionTypeID: string | null; DefaultRoleID: string | null; Error?: string }> {
        if (!canReadEntity(provider, TASK_TYPE_ENTITY, contextUser)) {
            return {
                ActionTypeID: null,
                DefaultRoleID: null,
                Error: `Cannot read '${TASK_TYPE_ENTITY}' to resolve mandatory Task.TypeID.`,
            };
        }
        const canReadRoles = canReadEntity(provider, TASK_ROLE_ENTITY, contextUser);

        let actionTypeID: string | null = null;
        let defaultRoleID: string | null = null;
        const engine = TasksEngineBase.Instance;
        const cacheMatchesProvider = Boolean(
            engine?.Loaded &&
            typeof engine.IsConfiguredFor === 'function' &&
            engine.IsConfiguredFor(provider, contextUser),
        );
        if (cacheMatchesProvider) {
            if (engine.ActiveTaskTypes.length > 0) {
                const cachedType =
                    engine.ActiveTaskTypes.find((t) => t.Code?.trim().toUpperCase() === 'ACTION_ITEM') ??
                    engine.ActiveTaskTypes.find((t) => t.Code?.trim().toUpperCase() === 'FOLLOW_UP');
                actionTypeID = cachedType?.ID ?? null;
            }
            if (canReadRoles && engine.TaskRoles.length > 0) {
                const cachedPrimary = engine.TaskRoles.find((r) => r.Name?.trim().toLowerCase() === 'primary');
                const cachedFallback = engine.TaskRoles.find((r) => {
                    const n = r.Name?.trim().toLowerCase();
                    return n === 'owner' || n === 'assignee';
                });
                defaultRoleID = cachedPrimary?.ID ?? cachedFallback?.ID ?? null;
            }
        }

        const needTypes = actionTypeID === null;
        const needRoles = canReadRoles && defaultRoleID === null;
        if (!needTypes && !needRoles) {
            return { ActionTypeID: actionTypeID, DefaultRoleID: defaultRoleID };
        }

        const rv = RunView.FromMetadataProvider(provider);
        const standardLimit = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardListMaxRows;
        const requests: Array<{
            EntityName: string;
            ExtraFilter: string;
            Fields: string[];
            OrderBy?: string;
            MaxRows: number;
            ResultType: 'simple';
            CacheLocal: false;
        }> = [];
        const typesIdx = needTypes ? requests.length : -1;
        if (needTypes) {
            requests.push({
                EntityName: TASK_TYPE_ENTITY,
                ExtraFilter: `Code IN ('ACTION_ITEM', 'FOLLOW_UP') AND IsActive = 1`,
                Fields: ['ID', 'Code'],
                MaxRows: standardLimit,
                ResultType: 'simple',
                CacheLocal: false,
            });
        }
        const rolesIdx = needRoles ? requests.length : -1;
        if (needRoles) {
            requests.push({
                EntityName: TASK_ROLE_ENTITY,
                ExtraFilter: `Name IN ('Primary', 'Owner', 'Assignee')`,
                Fields: ['ID', 'Name'],
                OrderBy: 'Sequence ASC, ID ASC',
                MaxRows: standardLimit,
                ResultType: 'simple',
                CacheLocal: false,
            });
        }

        const responses =
            typeof rv.RunViews === 'function'
                ? await rv.RunViews(requests, contextUser)
                : await Promise.all(requests.map((req) => rv.RunView(req, contextUser)));

        if (typesIdx >= 0) {
            const typeRes = responses[typesIdx];
            if (!typeRes?.Success) {
                return {
                    ActionTypeID: null,
                    DefaultRoleID: null,
                    Error: `Failed querying '${TASK_TYPE_ENTITY}': ${typeRes?.ErrorMessage ?? 'unknown error'}`,
                };
            }
            const rows = (typeRes.Results ?? []) as Array<{ ID: string; Code: string }>;
            const preferred =
                rows.find((r) => r.Code?.trim().toUpperCase() === 'ACTION_ITEM') ??
                rows.find((r) => r.Code?.trim().toUpperCase() === 'FOLLOW_UP') ??
                rows[0];
            actionTypeID = preferred?.ID ?? null;
        }
        if (!actionTypeID) {
            return {
                ActionTypeID: null,
                DefaultRoleID: null,
                Error: 'No active ACTION_ITEM or FOLLOW_UP Task Type is installed.',
            };
        }

        if (rolesIdx >= 0) {
            const roleRes = responses[rolesIdx];
            if (roleRes?.Success) {
                const rows = (roleRes.Results ?? []) as Array<{ ID: string; Name: string }>;
                const primary = rows.find((r) => r.Name?.trim().toLowerCase() === 'primary');
                defaultRoleID = primary?.ID ?? rows[0]?.ID ?? null;
            }
        }
        return { ActionTypeID: actionTypeID, DefaultRoleID: defaultRoleID };
    }

    private async loadExistingLinkedTasks(
        meetingEntityID: string,
        meetingID: string,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<ExistingLinkedTaskMaps> {
        const byFingerprint = new Map<string, ExistingFollowUpTaskInfo>();
        // M2: Fail closed if caller cannot read TaskLink.Description (follow-up provenance cannot be verified!)
        if (!canReadField(provider, TASK_LINK_ENTITY, 'Description', contextUser)) {
            return {
                ByFingerprint: byFingerprint,
                Error: `Cannot verify follow-up provenance because '${TASK_LINK_ENTITY}.Description' is not readable.`,
            };
        }

        const rv = RunView.FromMetadataProvider(provider);
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards;
        const safeMeetingId = EscapeSQLString(meetingID);
        const safeLowerMeetingId = EscapeSQLString(NormalizeUUID(meetingID));
        const pageSize = limits.LargeTreeQueryMaxRows;

        // M2 + M-04: Paginate Task Links until exhausted, preserving cumulative expectedTotal across
        // pages so a 1,001-row listing whose page 2 returns empty without TotalRowCount fails closed!
        const allLinkRows: Array<{ TaskID: string; Description?: string | null }> = [];
        let startRow = 0;
        let expectedTotal = 0;
        let truncated = false;
        for (let page = 0; page < MAX_TASK_LINK_PAGES; page++) {
            const linksRes = await rv.RunView<{ TaskID: string; Description?: string | null }>(
                {
                    EntityName: TASK_LINK_ENTITY,
                    ExtraFilter:
                        `EntityID = '${EscapeSQLString(meetingEntityID)}' ` +
                        `AND (RecordUUID = '${safeMeetingId}' OR RecordID = '${safeMeetingId}' OR LOWER(RecordID) = '${safeLowerMeetingId}')`,
                    Fields: ['TaskID', 'Description'],
                    OrderBy: '__mj_CreatedAt ASC, ID ASC',
                    StartRow: startRow,
                    MaxRows: pageSize,
                    ResultType: 'simple',
                    CacheLocal: false,
                },
                contextUser,
            );
            if (!linksRes.Success) {
                return {
                    ByFingerprint: byFingerprint,
                    Error: `Could not read existing meeting TaskLinks: ${linksRes.ErrorMessage ?? 'unknown error'}`,
                };
            }
            const pageRows = linksRes.Results ?? [];
            allLinkRows.push(...pageRows);
            if (typeof linksRes.TotalRowCount === 'number' && linksRes.TotalRowCount > expectedTotal) {
                expectedTotal = linksRes.TotalRowCount;
            }
            if (pageRows.length === 0) {
                if (allLinkRows.length < expectedTotal) {
                    return {
                        ByFingerprint: byFingerprint,
                        Error: `Incomplete TaskLink pagination: received empty page after ${allLinkRows.length} of ${expectedTotal} rows.`,
                    };
                }
                break;
            }
            if (pageRows.length < pageSize) {
                if (allLinkRows.length < expectedTotal) {
                    return {
                        ByFingerprint: byFingerprint,
                        Error: `Incomplete TaskLink pagination: loaded ${allLinkRows.length} of ${expectedTotal} rows.`,
                    };
                }
                break;
            }
            const hasMore = expectedTotal === 0 || allLinkRows.length < expectedTotal;
            if (!hasMore) {
                break;
            }
            startRow += pageRows.length;
            if (page === MAX_TASK_LINK_PAGES - 1) {
                truncated = true;
            }
        }
        if (truncated) {
            return {
                ByFingerprint: byFingerprint,
                Error: `Existing meeting TaskLinks exceeded pagination ceiling (${MAX_TASK_LINK_PAGES * pageSize} rows); refusing to risk duplicate follow-up creation.`,
            };
        }

        // H7: Track ONLY tasks carrying verified `[mj:followup-key=...]` provenance — NEVER hijack
        // unrelated manually-linked tasks or cross-fingerprint tasks by title match!
        const followUpTaskIDs: string[] = [];
        const fingerprintByTaskId = new Map<string, string[]>();
        for (const row of allLinkRows) {
            if (!row.TaskID || !IsValidUUID(row.TaskID)) continue;
            const fp = extractFollowUpFingerprint(row.Description);
            if (!fp) continue;
            const normTid = NormalizeUUID(row.TaskID);
            const fps = fingerprintByTaskId.get(normTid) ?? [];
            if (!fps.includes(fp)) fps.push(fp);
            fingerprintByTaskId.set(normTid, fps);
            if (fps.length === 1) {
                followUpTaskIDs.push(row.TaskID);
            }
        }
        if (followUpTaskIDs.length === 0) {
            return { ByFingerprint: byFingerprint };
        }

        // M5: Batch chunked Task reads via RunViews instead of sequential RunView calls!
        const chunkSize = limits.SqlInClauseChunkSize;
        const taskRequests: Array<{
            EntityName: string;
            ExtraFilter: string;
            Fields: string[];
            MaxRows: number;
            ResultType: 'simple';
            CacheLocal: false;
        }> = [];
        for (let i = 0; i < followUpTaskIDs.length; i += chunkSize) {
            const chunk = followUpTaskIDs.slice(i, i + chunkSize);
            taskRequests.push({
                EntityName: TASK_ENTITY,
                ExtraFilter: `ID IN (${chunk.map((id) => `'${EscapeSQLString(id)}'`).join(',')})`,
                Fields: ['ID', 'Visibility'],
                MaxRows: chunk.length,
                ResultType: 'simple',
                CacheLocal: false,
            });
        }

        const taskResponses =
            typeof rv.RunViews === 'function'
                ? await rv.RunViews(taskRequests, contextUser)
                : await Promise.all(taskRequests.map((req) => rv.RunView(req, contextUser)));

        const loadedTaskInfo = new Map<string, ExistingFollowUpTaskInfo>();
        for (const tasksRes of taskResponses) {
            if (!tasksRes?.Success) {
                return {
                    ByFingerprint: byFingerprint,
                    Error: `Could not read existing linked follow-up Tasks: ${tasksRes?.ErrorMessage ?? 'unknown error'}`,
                };
            }
            for (const raw of (tasksRes.Results ?? []) as Array<{ ID: string; Visibility?: string | null }>) {
                if (!raw.ID || !IsValidUUID(raw.ID)) continue;
                loadedTaskInfo.set(NormalizeUUID(raw.ID), {
                    TaskID: raw.ID,
                    Visibility: raw.Visibility ?? null,
                });
            }
        }

        for (const tid of followUpTaskIDs) {
            const normTid = NormalizeUUID(tid);
            const info = loadedTaskInfo.get(normTid);
            if (!info) {
                return {
                    ByFingerprint: byFingerprint,
                    Error: `Existing linked follow-up Task ${tid} is not readable; refusing unsafe assignment repair.`,
                };
            }
            for (const fp of fingerprintByTaskId.get(normTid) ?? []) {
                byFingerprint.set(fp, info);
            }
        }
        return { ByFingerprint: byFingerprint };
    }

    private async resolveAssigneePersonID(
        item: MeetingFollowUpItemInput,
        provider: IMetadataProvider,
        contextUser: UserInfo,
    ): Promise<{ PersonID: string | null; Error?: string }> {
        if (item.AssigneePersonID && IsValidUUID(item.AssigneePersonID)) {
            return { PersonID: item.AssigneePersonID };
        }
        const email = item.AssigneeEmail?.trim().toLowerCase();
        if (!email) {
            return { PersonID: null };
        }
        if (!canReadEntity(provider, PEOPLE_ENTITY, contextUser)) {
            return {
                PersonID: null,
                Error: `Cannot resolve assignee '${email}': caller lacks Read permission on '${PEOPLE_ENTITY}'.`,
            };
        }
        const rv = RunView.FromMetadataProvider(provider);
        const res = await rv.RunView<{ ID: string }>(
            {
                EntityName: PEOPLE_ENTITY,
                ExtraFilter: `LOWER(Email) = '${EscapeSQLString(email)}'`,
                Fields: ['ID'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
                CacheLocal: false,
            },
            contextUser,
        );
        // M3: Surface People lookup failures instead of silently creating an unassigned task!
        if (!res.Success) {
            return {
                PersonID: null,
                Error: `Failed resolving assignee '${email}' in '${PEOPLE_ENTITY}': ${res.ErrorMessage ?? 'unknown error'}`,
            };
        }
        return { PersonID: res.Results?.[0]?.ID ?? null };
    }
}

export function CreateBizAppsTasksMeetingFollowUpWriter(): BizAppsTasksMeetingFollowUpWriter {
    return new BizAppsTasksMeetingFollowUpWriter();
}

function isFollowUpRegistryLike(candidate: unknown): candidate is FollowUpWriterRegistryLike {
    return (
        typeof candidate === 'object' &&
        candidate !== null &&
        'Register' in candidate &&
        typeof (candidate as { Register: unknown }).Register === 'function'
    );
}

/**
 * Drains any follow-up task writers queued before the follow-up writer registry initialized (M6).
 */
export function DrainPendingFollowUpWriters(registry: FollowUpWriterRegistryLike): number {
    const store = GetGlobalObjectStore();
    if (!store) return 0;
    const pending = store[PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY];
    if (!(pending instanceof Map) || pending.size === 0) return 0;
    let drained = 0;
    for (const [key, writer] of [...pending.entries()]) {
        pending.delete(key);
        registry.Register(writer as MeetingFollowUpWriterContract);
        drained++;
    }
    return drained;
}

function buildSingleMeetActionDescription(input: MeetingFollowUpTaskInputLike): string | null {
    const parts: string[] = [];
    if (input.Action.Detail?.trim()) {
        parts.push(input.Action.Detail.trim());
    }
    if (input.Meeting?.Title?.trim()) {
        parts.push(`From meeting: ${input.Meeting.Title.trim()}`);
    }
    if (input.Action.ProposedBy?.trim()) {
        parts.push(`Proposed by: ${input.Action.ProposedBy.trim()}`);
    }
    return parts.length > 0 ? parts.join('\n\n') : null;
}

/**
 * Adapts MJ Core's singular `BaseMeetingFollowUpTaskWriter.WriteFollowUpTask(provider, input)`
 * call onto the server-side transactional {@link BizAppsTasksMeetingFollowUpWriter}.
 *
 * When `input.Meeting?.ID` correlates to a canonical `MJ_BizApps_Tasks: Meetings` record (either by
 * `CoreMeetingID` or direct `Meeting.ID`), delegates to `writer.WriteFollowUpTasks(...)` so full
 * advisory locking, atomic `Task + TaskLink`, Private visibility clamping, and idempotency apply.
 * When `input.Meeting` is omitted or has no canonical BizApps Tasks Meeting yet, creates a standalone
 * `MJ_BizApps_Tasks: Tasks` action item cleanly (clamping visibility to `'Private'` if a MeetingID
 * was given but not correlated).
 */
export async function WriteSingleMeetFollowUpTaskOnServer(
    writer: BizAppsTasksMeetingFollowUpWriter,
    provider: IMetadataProvider,
    input: MeetingFollowUpTaskInputLike,
    contextUser: UserInfo,
): Promise<MeetActionExecutionResultLike> {
    const title = input?.Action?.Title?.trim();
    if (!title) {
        return { Success: false, ErrorMessage: 'Action title is required.' };
    }

    const description = buildSingleMeetActionDescription(input);
    const rawMeetingId = input.Meeting?.ID?.trim() || null;

    if (rawMeetingId) {
        if (!IsValidUUID(rawMeetingId)) {
            return {
                Success: false,
                ErrorMessage: 'Meeting.ID must be a valid UUID when provided.',
            };
        }
        const rv = RunView.FromMetadataProvider(provider);
        const safeId = EscapeSQLString(NormalizeUUID(rawMeetingId));
        const configuredAmbiguous = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.AmbiguousLookupMaxRows;
        const ambiguousMaxRows = configuredAmbiguous < 2 ? 2 : configuredAmbiguous;
        const lookup = await rv.RunView<{ ID: string }>(
            {
                EntityName: MEETING_ENTITY,
                ExtraFilter: `CoreMeetingID = '${safeId}' OR ID = '${safeId}'`,
                Fields: ['ID'],
                MaxRows: ambiguousMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (!lookup.Success) {
            return {
                Success: false,
                ErrorMessage: lookup.ErrorMessage || 'Failed to resolve correlated BizApps Tasks Meeting.',
            };
        }
        const matches = lookup.Results ?? [];
        const totalMatched =
            typeof lookup.TotalRowCount === 'number' && lookup.TotalRowCount >= 0
                ? lookup.TotalRowCount
                : matches.length;
        // H-02: Refuse ambiguous CoreMeetingID correlation (including truncated TotalRowCount > 1).
        if (matches.length > 1 || totalMatched > 1) {
            return {
                Success: false,
                ErrorMessage: `Multiple BizApps Tasks Meetings matched meeting identifier ${rawMeetingId}; refusing ambiguous follow-up write.`,
            };
        }
        const canonicalMeetingId = matches[0]?.ID ?? null;
        if (canonicalMeetingId) {
            const batch = await writer.WriteFollowUpTasks(
                {
                    MeetingID: canonicalMeetingId,
                    Items: [
                        {
                            SourceItemKey: input.Action.ID?.trim() || null,
                            Title: title,
                            Description: description,
                        },
                    ],
                },
                provider,
                contextUser,
            );
            const first = batch.Outcomes[0];
            if (!batch.Success || !first || first.Action === 'Failed') {
                return {
                    Success: false,
                    ErrorMessage:
                        first?.ErrorMessage ||
                        batch.Issues.join('; ') ||
                        'Failed to persist BizApps Tasks follow-up task.',
                };
            }
            return {
                Success: true,
                TaskID: first.TaskID ?? undefined,
                TargetEntityName: TASK_ENTITY,
                Duplicate: first.Action === 'AlreadyLinked',
            };
        }
    }

    // Standalone MJ Meet session without a correlated BizApps Tasks Meeting: save directly into MJ_BizApps_Tasks: Tasks
    const rv = RunView.FromMetadataProvider(provider);
    const typesRes = await rv.RunView<{ ID: string; Code?: string | null }>(
        {
            EntityName: TASK_TYPE_ENTITY,
            ExtraFilter: `Code IN ('ACTION_ITEM', 'FOLLOW_UP', 'TASK')`,
            Fields: ['ID', 'Code'],
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardBatchMaxRows,
            ResultType: 'simple',
        },
        contextUser,
    );
    if (!typesRes.Success) {
        return {
            Success: false,
            ErrorMessage: typesRes.ErrorMessage || 'Failed resolving BizApps Tasks Task Type.',
        };
    }
    const types = typesRes.Results ?? [];
    const chosenType =
        types.find((t) => (t.Code ?? '').toUpperCase() === 'ACTION_ITEM') ??
        types.find((t) => (t.Code ?? '').toUpperCase() === 'FOLLOW_UP') ??
        types[0];
    if (!chosenType?.ID) {
        return {
            Success: false,
            ErrorMessage: 'No ACTION_ITEM or FOLLOW_UP Task Type is configured in BizApps Tasks.',
        };
    }

    const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, contextUser);
    task.NewRecord();
    task.Name = title;
    task.Description = description;
    task.TypeID = chosenType.ID;
    task.Status = 'Open';
    task.Priority = 'Medium';
    task.Visibility = rawMeetingId ? 'Private' : 'Organization';
    if (!(await task.Save())) {
        return {
            Success: false,
            ErrorMessage: task.LatestResult?.CompleteMessage || 'Failed to save follow-up task.',
        };
    }
    return {
        Success: true,
        TaskID: task.ID,
        TargetEntityName: TASK_ENTITY,
    };
}

/**
 * Registers `BizAppsTasksMeetingFollowUpWriter` in:
 * 1. `MJGlobal.Instance.ClassFactory` under `BaseMeetingFollowUpTaskWriter` (key `'BizAppsTasksFollowUpWriter'`,
 *    priority `100`) wired directly to this transactional server writer for MJ Core discovery.
 * 2. Any explicit/legacy meeting follow-up task writer registry (or pending drain queue).
 */
export function RegisterBizAppsTasksMeetingFollowUpWriter(
    registry?: FollowUpWriterRegistryLike,
): BizAppsTasksMeetingFollowUpWriter {
    const writer = CreateBizAppsTasksMeetingFollowUpWriter();
    SetBizAppsTasksFollowUpWriterServerDelegate((provider, input, contextUser) =>
        WriteSingleMeetFollowUpTaskOnServer(writer, provider, input, contextUser),
    );
    RegisterBizAppsTasksFollowUpTaskWriter();

    if (registry) {
        registry.Register(writer);
        return writer;
    }
    const store = GetGlobalObjectStore();
    if (!store) return writer;

    const live = store[FOLLOW_UP_WRITER_REGISTRY_GLOBAL_KEY];
    if (isFollowUpRegistryLike(live)) {
        live.Register(writer);
        return writer;
    }
    const pending =
        store[PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY] instanceof Map
            ? (store[PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY] as Map<string, MeetingFollowUpWriterContract>)
            : new Map<string, MeetingFollowUpWriterContract>();
    pending.set(writer.WriterKey, writer);
    store[PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY] = pending;
    return writer;
}
