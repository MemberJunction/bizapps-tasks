import { AsyncLocalStorage } from 'node:async_hooks';
import {
    BaseEntity,
    BaseEntityEvent,
    BaseEntityResult,
    EntityDeleteOptions,
    EntitySaveOptions,
    EntitySavePlan,
    IEntityDataProvider,
    IMetadataProvider,
    IRunViewProvider,
    LogError,
    Metadata,
    RunView,
    TransactionGroupBase,
    UserInfo,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    WellKnownUserSource,
} from '@memberjunction/core';
import type { MJAccessControlRuleEntity } from '@memberjunction/core-entities';
import { IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import {
    TASK_ENTITY_NAMES,
    TaskEntity,
    mjBizAppsTasksTaskActivityEntity,
    mjBizAppsTasksTaskCheckInEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskTimeEntryEntity,
    mjBizAppsTasksTaskTypeEntity,
    mjBizAppsTasksTaskTypeStatusEntity,
} from '@mj-biz-apps/tasks-entities';
import { GuidLiteral, IsTaskDecisionOutcomeCode, TaskDecisionOutcomes, TaskService, TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import { ApprovalActor, IsSystemActor } from './ApprovalActor.js';
import {
    ApprovalOrganizationChangeRefusal,
    ApprovalStatusChangeRefusal,
    ApprovalTypeChangeRefusal,
    TaskCreatorRefusal,
    type ApprovalClosingStatus,
} from './ApprovalTaskAuthority.js';
import { ACTIVE_ASSIGNMENT_STATUSES, TaskDecisionRefusal, type DecisionAssignmentFact } from './TaskDecisionAuthority.js';
import { IsPeopleEntity, PrimaryPersonIDForUser } from './UserPeople.js';
import { MayUpdateAcrossOrganizations, MetadataProviderOf } from './OrganizationScope.js';
import {
    ApplyTimesheetApprovalOutcomeForTask,
    TIMESHEET_APPROVAL_TASK_TYPE_CODE,
} from './TimesheetApprovalOutcome.js';
import { EnterTaskCheckInGraphScope, EnterTaskGraphChildScope, EnterTaskGraphScope } from './composite-graph-scope.js';
import { wakeAssigneesForTaskUnblock } from './cos-wake-helpers.js';
import { RecordEntityDeleteRefusal, TASK_ENTITY_NAME, VerifyTasksReadable } from './TaskAccessGuard.js';
import {
    CaptureImmutableTaskHookSnapshot,
    NextTaskLogicalEventID,
    ShouldFireOnCancelOrRejectHook,
    ShouldFireOnCompleteHook,
    ShouldFireOnCreateHook,
    TaskLifecycleHookEngine,
    type TaskActionHookResult,
    type TaskActionHookType,
    type TaskHookSubject,
    type TaskLifecycleContext,
    type TaskLifecycleHookOptions,
} from './TaskLifecycleHookEngine.js';

export type { TaskActionHookResult, TaskActionHookType, TaskLifecycleContext, TaskLifecycleHookOptions };

interface CommittedHookInvocation {
    readonly Owner: TaskEntityServer;
    readonly Snapshot: TaskHookSubject;
    readonly ContextUser: UserInfo | null;
    readonly Provider: TaskSaveProvider;
    readonly RunViewProvider: IRunViewProvider;
}

interface PendingTransactionGroupDispatch {
    readonly Group: TransactionGroupBase;
    readonly Dispatch: () => void;
    readonly UsesNotificationsObservable: boolean;
    readonly Unsubscribe?: () => void;
}

const committedDispatchContext = new AsyncLocalStorage<CommittedHookInvocation>();

const ACCESS_CONTROL_RULE_ENTITY = 'MJ: Access Control Rules';

/**
 * Conventional TaskTypeStatus.Code for a task type's "rejected" stage (a convention deployments
 * opt into when defining TaskTypeStatus rows with MacroStatus = 'Cancelled'; stock installs seed
 * no TaskTypeStatus rows). Landing on a stage with this Code is treated as a rejection for
 * OnReject/OnCancel routing even when no TaskDecision row was recorded.
 */
export const REJECTED_STAGE_CODE = 'REJECTED';

export const ORGANIZATION_CHANGE_REFUSAL = "You cannot change this task's organization: that needs permission to manage the tasks of both organizations.";
const ORGANIZATION_CHANGE_NO_USER_REFUSAL = "A task's organization cannot be changed without a signed-in user.";

/**
 * A provider that can create entities and run views: what every server-side MJ data provider is.
 */
type TaskSaveProvider = IEntityDataProvider & IMetadataProvider & IRunViewProvider;

/**
 * The post-commit scheduling surface of MJ's `DatabaseProviderBase` (MJ 6.1.3 and later). Declared
 * here so this package keeps building against older MJ versions, where the provider has no
 * scheduler and post-save work starts right away as before.
 */
interface PostCommitScheduler {
    RunAfterCommit(task: () => Promise<void>, description?: string, token?: object): void;
    CapturePostCommitToken(): object | undefined;
}

function isTaskSaveProvider(provider: IEntityDataProvider | null | undefined): provider is TaskSaveProvider {
    const candidate = provider as Partial<TaskSaveProvider> | null | undefined;
    return typeof candidate?.GetEntityObject === 'function' && typeof candidate?.RunView === 'function';
}

function isPostCommitScheduler(provider: IEntityDataProvider | null | undefined): provider is IEntityDataProvider & PostCommitScheduler {
    const candidate = provider as Partial<PostCommitScheduler> | null | undefined;
    return typeof candidate?.RunAfterCommit === 'function' && typeof candidate?.CapturePostCommitToken === 'function';
}

/** What lets a user close an approval task with no decision behind them: the actor facts of {@link ApprovalStatusChangeRefusal}. */
type ClosingStanding = { ActorMayDecide: boolean; ActorIsTaskCreator: boolean; ActorHoldsActiveAssignment: boolean; ActorMayReassign: boolean };

const NO_CLOSING_STANDING: ClosingStanding = { ActorMayDecide: false, ActorIsTaskCreator: false, ActorHoldsActiveAssignment: false, ActorMayReassign: false };

/**
 * Server-side subclass of {@link TaskEntity}.
 *
 * Holds the SERVER-ONLY task side-effects that must run exactly once and
 * authoritatively on the backend:
 *   - Dynamic TaskTypeStatus & MacroStatus synchronization
 *   - Server-authoritative activity audit logging (MJ_BizApps_Tasks: Task Activities)
 *   - Parent sub-task progress rollup
 *   - Event-driven Action & Workflow hook execution (OnCreate, OnStatusChange, OnEnterStatus, OnExitStatus, OnComplete, OnCancel, OnReject, OnPercentChange)
 *   - Creator integrity: a new task with no `CreatedByPersonID` records the signed-in user's Person,
 *     a creator the caller names must be the caller, and a recorded creator cannot be changed. The
 *     no-self-approval rule (TaskDecisionEntityServer) compares deciders against this column, so it
 *     must not depend on every caller remembering to pass it, be nameable as someone else, nor be
 *     editable away afterwards. Server code raising a task for someone else vouches for one save
 *     with {@link TaskEntityServer.AuthorizeCreatorOnBehalf}.
 *   - Approval outcomes (bizapps-tasks#209): an approval task (`TaskType.IsApproval`) reaches
 *     `Completed` only with an approving decision standing on it or from someone who could have
 *     recorded one, is cancelled only by someone who may withdraw it, and cannot be turned into an
 *     ordinary task. Timesheets, OnComplete actions and workflow steps read the status as the
 *     outcome, so the status must not be settable around the decision rule. The rules are in
 *     ./ApprovalTaskAuthority.ts; this class gathers their facts.
 *
 * Lifecycle hook dispatch lives HERE and only here — it fires on the status
 * TRANSITION captured pre-save. TaskNotificationHandler (tasks-server) must not
 * invoke these hooks again, or one transition would fire them twice and later
 * edits of a terminal task would replay them.
 *
 * Compiler/import order ensures this server subclass takes effect.
 */
@RegisterClass(BaseEntity, TASK_ENTITY_NAMES.Task)
export class TaskEntityServer extends TaskEntity {
    private _rollupHandlerRegistered = false;
    private creatorOnBehalfAuthorized = false;
    private approvalWithdrawalAuthorized = false;
    /** The creator this class recorded itself on this object, which needs no second look. */
    private stampedCreatorPersonID: string | null = null;
    /** Tracks active super.Save() persistence nesting/debounce so IS-A re-entry or concurrent debounced saves dispatch once without suppressing subsequent saves. */
    private activePersistDepth = 0;
    /** Pending lifecycle hook dispatches bound to their originating TransactionGroup until commit. */
    private pendingTxGroupDispatches: PendingTransactionGroupDispatch[] = [];

    /**
     * Lets the next save record the creator exactly as the caller left it: someone other than the
     * user saving, or nobody at all (the user saving is then not recorded either). Called only by
     * server code raising a task on someone's behalf (a workflow for its owner, a manager submitting
     * a report's timesheet) or for no Person (an agent asking its own user), never to pass along a
     * creator a caller supplied. See `SanctionOnBehalfCreator` (./ApprovalSanctions.ts).
     */
    public AuthorizeCreatorOnBehalf(): void {
        this.creatorOnBehalfAuthorized = true;
    }

    /**
     * Lets the next save move an approval task to `Cancelled` with no rejecting decision, whoever is
     * saving. Called only by server code withdrawing a request it raised (a workflow withdrawing its
     * ask, a resubmitted timesheet). It never lets an approval be `Completed`: that takes an
     * approving decision, or someone who could record one. See `SanctionApprovalWithdrawal`
     * (./ApprovalSanctions.ts).
     */
    public AuthorizeApprovalWithdrawal(): void {
        this.approvalWithdrawalAuthorized = true;
    }

    /** Async validation carries the creator and approval rules, so it must run on every save. */
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    /**
     * OutcomeID of the latest unsaved `TaskDecision` reordered before the root `Task` node by
     * {@link BuildSavePlan}. Preserved across the single graph save so `standingDecisionStatus()`
     * still sees the travelling decision after its node commits (`IsSaved = true`) without an
     * extra round-trip query; cleared in `Save()`'s `finally` block.
     */
    private planTravellingDecisionOutcomeID: string | null = null;

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        try {
            return await this.saveWithLifecycle(options);
        } finally {
            // Each authorization covers one save, never a later one made through the same object.
            this.creatorOnBehalfAuthorized = false;
            this.approvalWithdrawalAuthorized = false;
            this.planTravellingDecisionOutcomeID = null;
        }
    }

    /**
     * When an existing Task is saved alongside unsaved `Decisions` (such as
     * `TaskOrchestrationService.RecordDecision` setting `Status = 'Completed'` or `'Cancelled'`
     * in the same atomic `task.Save()` graph), persist the `TaskDecision` node(s) BEFORE the root
     * `Task` node inside the same SQL transaction.
     *
     * `TaskDecisionEntityServer.ValidateAsync()` reads `Task.Status` inside the transaction to
     * enforce `CLOSED_TASK_DECISION_REFUSAL`. If the root `Task` row updated to `'Completed'` or
     * `'Cancelled'` first, every terminal approval decision would observe the newly closed status
     * and be refused. Ordering `TaskDecision` first lets it validate against the task's
     * pre-transition DB status (still rejecting genuinely already-closed tasks) while keeping the
     * full Task + Decision + Activity unit in one atomic transaction.
     */
    protected override BuildSavePlan(includeRoot = true, saveOptions?: EntitySaveOptions): EntitySavePlan {
        const plan = super.BuildSavePlan(includeRoot, saveOptions);
        if (!this.IsSaved) {
            return plan;
        }
        const decisionSaveNodes = plan.Nodes.filter(
            (n) => n.Operation === 'Save' && n.Entity.EntityInfo?.Name === TASK_ENTITY_NAMES.TaskDecision,
        );
        if (decisionSaveNodes.length === 0) {
            return plan;
        }

        const lastDecision = decisionSaveNodes[decisionSaveNodes.length - 1].Entity as { OutcomeID?: string | null };
        this.planTravellingDecisionOutcomeID = lastDecision.OutcomeID ?? null;

        const reordered = new EntitySavePlan(this);
        for (const node of decisionSaveNodes) {
            reordered.Add(node);
        }
        const decisionSet = new Set(decisionSaveNodes);
        for (const node of plan.Nodes) {
            if (!decisionSet.has(node)) {
                reordered.Add(node);
            }
        }
        return reordered;
    }

    private async saveWithLifecycle(options?: EntitySaveOptions): Promise<boolean> {
        // Prune Failed TransactionGroup dispatches and unsubscribe their listeners cleanly.
        if (this.pendingTxGroupDispatches.length > 0) {
            const surviving: PendingTransactionGroupDispatch[] = [];
            for (const entry of this.pendingTxGroupDispatches) {
                if (entry.Group.Status === 'Failed') {
                    entry.Unsubscribe?.();
                } else {
                    surviving.push(entry);
                }
            }
            this.pendingTxGroupDispatches = surviving;
        }

        // Captured before the first await so the post-commit hooks follow the caller's
        // transaction, if one is open on this Task's provider.
        const postCommitToken = this.capturePostCommitToken();
        this.ensureRollupHandler();

        // 0. Record the creator when the caller did not (fails closed: throws if it cannot be looked up)
        await this.stampCreatorPreSave();

        // 0b. Inherit parent task's OrganizationID for new child sub-tasks when left unset
        await this.inheritParentOrganizationPreSave();

        // 1. Pre-Save Sync: Synchronize TaskTypeStatusID <-> Status and defaults
        await this.syncTaskTypeStatusPreSave();

        // 1b. Pre-Save CheckIn Sync: if CheckIns are attached on the composite Task graph,
        // apply their derived values and propagate the latest check-in onto this Task before saving
        // so TaskCheckInEntityServer does not trigger a redundant recursive Task.Save().
        const pendingCheckIns = this.prepareCompositeCheckInsPreSave();

        // 2. Snapshot dirty flags and old values BEFORE super.Save resets them
        const lifecycleContext = this.captureLifecycleContext();
        const txGroupAtSave = this.TransactionGroup ?? null;

        // 3. Persist record tightly wrapped by activePersistDepth (released immediately after super.Save
        //    so a subsequent legitimate save during post-persistence logging is never suppressed).
        const isOuterPersist = this.activePersistDepth === 0;
        this.activePersistDepth++;
        const exitTaskScope = !this.IsSaved ? EnterTaskGraphScope(this) : () => {};
        const exitCheckInScope = EnterTaskCheckInGraphScope(this.ID, pendingCheckIns);
        let result: boolean;
        let committedInvocation: CommittedHookInvocation | null = null;
        try {
            result = await super.Save(options);
            if (result && isOuterPersist) {
                committedInvocation = {
                    Owner: this,
                    Snapshot: CaptureImmutableTaskHookSnapshot(this, this.EntityInfo),
                    ContextUser: this.ContextCurrentUser ?? null,
                    Provider: this.saveProvider,
                    RunViewProvider: this.RunViewProviderToUse,
                };
            }
        } finally {
            exitCheckInScope();
            exitTaskScope();
            this.activePersistDepth = Math.max(0, this.activePersistDepth - 1);
        }
        if (!result) return false;

        // 3b. Creator access grant for users/service principals with no linked Person
        try {
            await this.ensureCreatorAccessGrant(lifecycleContext);
        } catch (e) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: creator access grant failed for task ${this.ID}: ${msg}`);
        }

        // 4. Activity logging — server-only audit trail
        try {
            await this.logActivities(lifecycleContext);
        } catch (e) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: activity logging failed for task ${this.ID}: ${msg}`);
        }

        // 5. Timesheet approval outcome reconciliation (§6.5, awaited)
        try {
            await this.applyTimesheetApprovalOutcomeIfApplicable(lifecycleContext);
        } catch (e) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: timesheet approval outcome failed for task ${this.ID}: ${msg}`);
        }

        // 6. Post-Save Lifecycle Action & Workflow Dispatcher (asynchronous, non-blocking).
        //    - Uses the immutable committed snapshot captured immediately after super.Save().
        //    - Uses a globally unique logicalEventID across all instances.
        //    - When queued in a TransactionGroup, binds dispatch to that specific group until commit.
        if (committedInvocation) {
            const captured = committedInvocation;
            const committedTaskID = captured.Snapshot.ID;
            const committedContext: TaskLifecycleContext = {
                ...lifecycleContext,
                logicalEventID: NextTaskLogicalEventID(committedTaskID),
            };

            const scheduleDispatch = () => {
                this.runAfterCommit('Task lifecycle action hooks', postCommitToken, () =>
                    this.dispatchLifecycleActionHooks(committedContext, captured).catch((err) => {
                        const msg = err instanceof Error ? err.message : String(err);
                        LogError(`TaskEntityServer: action hook dispatch error for task ${committedTaskID}: ${msg}`);
                    }),
                );
            };

            if (txGroupAtSave) {
                this.registerTransactionGroupDispatch(txGroupAtSave, scheduleDispatch);
            } else {
                scheduleDispatch();
            }
        }

        // 7. Coalesced Chief of Staff `tasks-inbox` wake on direct unblock (Blocked -> Open/InProgress)
        // or prerequisite completion unblocking downstream tasks (covers UI, BulkUpdateTasks, and CoS actions).
        const actingUser = this.ContextCurrentUser;
        if (actingUser && lifecycleContext.statusChanged && !lifecycleContext.isNew) {
            const taskID = this.ID;
            const taskName = this.Name;
            const oldStatus = lifecycleContext.oldStatus;
            const newStatus = lifecycleContext.newStatus;
            const candidateProvider = this.ProviderToUse as Partial<IMetadataProvider> | undefined;
            const metadataProvider =
                typeof candidateProvider?.EntityByName === 'function'
                    ? (candidateProvider as IMetadataProvider)
                    : Metadata.Provider;
            const runViewProvider = this.RunViewProviderToUse;

            this.runAfterCommit('Task unblock CoS tasks-inbox wake', postCommitToken, () =>
                wakeAssigneesForTaskUnblock({
                    taskID,
                    taskName,
                    oldStatus,
                    newStatus,
                    actingUser,
                    provider: metadataProvider,
                    runViewProvider,
                }).then(() => undefined).catch((err) => {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: CoS unblock wake error for task ${taskID}: ${msg}`);
                })
            );
        }

        return true;
    }

    /**
     * Refuses deleting a task when `TaskTimeEntry` rows exist for the task, reporting
     * the exact entry count (§6.1). Time entries are permanent records of work and never cascade.
     */
    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        if (this.ID) {
            try {
                const accessRefusal = await VerifyTasksReadable({
                    TaskIDs: [this.ID],
                    User: this.ContextCurrentUser,
                    RunViewProvider: this.RunViewProviderToUse,
                    OperationLabel: 'delete',
                });
                if (accessRefusal) {
                    return RecordEntityDeleteRefusal(this, 'TaskEntityServer.Delete', accessRefusal);
                }
            } catch (e) {
                const msg = e instanceof Error ? e.message : String(e);
                LogError(`TaskEntityServer: checking who may delete task ${this.ID} failed: ${msg}`);
                return RecordEntityDeleteRefusal(
                    this,
                    'TaskEntityServer.Delete',
                    `The task was not deleted: whether this change is allowed could not be checked (${msg}).`,
                );
            }

            const entryCount = await this.countLoggedTimeEntries();
            if (entryCount > 0) {
                const noun = entryCount === 1 ? 'time entry' : 'time entries';
                const msg = `Cannot delete task "${this.Name || this.ID}": it has ${entryCount} logged ${noun}.`;
                let latest = this.LatestResult;
                if (!latest) {
                    latest = new BaseEntityResult();
                    latest.Type = 'delete';
                    this.ResultHistory.push(latest);
                }
                latest.Success = false;
                latest.Message = msg;
                latest.Errors.push(new ValidationErrorInfo(
                    'ID',
                    msg,
                    this.ID,
                    ValidationErrorType.Failure,
                ));
                return false;
            }
        }
        return super.Delete(options);
    }

    /**
     * Counts `TaskTimeEntry` rows logged against this task.
     */
    protected async countLoggedTimeEntries(): Promise<number> {
        const rv = new RunView(this.RunViewProviderToUse);
        const safeID = this.ID.replace(/'/g, "''");
        const res = await rv.RunView<mjBizAppsTasksTaskTimeEntryEntity>({
            EntityName: TASK_ENTITY_NAMES.TaskTimeEntry,
            ExtraFilter: `TaskID='${safeID}'`,
            Fields: ['ID'],
            ResultType: 'simple',
        }, this.ContextCurrentUser);
        if (!res.Success) {
            return 0;
        }
        return res.Results?.length ?? res.TotalRowCount ?? 0;
    }

    /**
     * When a task of type `TIMESHEET_APPROVAL` reaches a terminal status (`Completed`,
     * `Cancelled`, or `Blocked`), applies the outcome to its `TimesheetApproval` part
     * and parent `Timesheet` (§6.5).
     */
    protected async applyTimesheetApprovalOutcomeIfApplicable(ctx: TaskLifecycleContext): Promise<void> {
        if (!this.ContextCurrentUser || !ctx.typeID) {
            return;
        }
        if (!ctx.statusChanged && !ctx.isNew) {
            return;
        }
        if (this.Status !== 'Completed' && this.Status !== 'Cancelled' && this.Status !== 'Blocked') {
            return;
        }

        const taskType = await this.loadTaskType(ctx.typeID);
        if (!taskType || taskType.Code !== TIMESHEET_APPROVAL_TASK_TYPE_CODE) {
            return;
        }

        await ApplyTimesheetApprovalOutcomeForTask(
            this.ID,
            this.Status,
            this.ContextCurrentUser,
            this.saveProvider,
            this.RunViewProviderToUse,
        );
    }

    /**
     * Why this task's organization change must not be saved, or null (it is not changing, or may).
     *
     * Refuses a holder of a scoped Tasks role moving a saved task to another organization (or out of
     * one) unless they hold an organization-wide update: an unfiltered update grant on Tasks, or Tasks
     * Organization Manager over both the old and the new organization. A caller who holds no scoped role
     * is not refused here; their own roles' row filters decide the update. Tasks Assignee's update filter is the caller's assignment,
     * which says nothing about the organization, so without this an assignee could move their task
     * into any organization. Fails closed when the check cannot be completed.
     */
    private async organizationChangeRefusal(): Promise<string | null> {
        const field = this.Fields.find((f) => f.CodeName === 'OrganizationID');
        const oldOrganizationID = (field?.OldValue as string | null | undefined) ?? null;
        if (!this.IsSaved || !field?.Dirty || UUIDsEqual(oldOrganizationID, this.OrganizationID)) return null;
        const user = this.ContextCurrentUser;
        if (!user) return ORGANIZATION_CHANGE_NO_USER_REFUSAL;
        try {
            const may = await MayUpdateAcrossOrganizations(
                { Entity: this.EntityInfo, User: user, Provider: MetadataProviderOf(this.ProviderToUse), RunViewProvider: this.RunViewProviderToUse },
                async () => [oldOrganizationID, this.OrganizationID],
            );
            return may ? null : ORGANIZATION_CHANGE_REFUSAL;
        } catch (e: unknown) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: checking the organization change of task ${this.ID} failed: ${msg}`);
            return `The task was not saved: whether you may change its organization could not be checked (${msg}).`;
        }
    }

    /** Refuses changing a recorded creator, on top of the client-safe field rules. */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        const creator = this.Fields.find(f => f.CodeName === 'CreatedByPersonID');
        if (this.IsSaved && creator?.Dirty && creator.OldValue != null && String(creator.OldValue).toLowerCase() !== String(creator.Value ?? '').toLowerCase()) {
            result.Errors.push(new ValidationErrorInfo(
                'CreatedByPersonID',
                "A task's creator cannot be changed once it is recorded.",
                creator.Value,
                ValidationErrorType.Failure,
            ));
            result.Success = false;
        }
        return result;
    }

    /**
     * The rules that need a read: who a task's creator may be, how an approval task may close
     * (./ApprovalTaskAuthority.ts), and who may move a task across organizations
     * ({@link organizationChangeRefusal}). Runs after the status sync in {@link Save}, so it sees the
     * status the task will be saved with. A check that cannot be completed refuses the save.
     */
    public override async ValidateAsync(): Promise<ValidationResult> {
        const exitTaskScope = !this.IsSaved ? EnterTaskGraphScope(this) : () => {};
        let result: ValidationResult;
        try {
            result = await super.ValidateAsync();
        } finally {
            exitTaskScope();
        }
        try {
            const accessRefusal = await this.taskAccessRefusal();
            if (accessRefusal) {
                this.addRefusal(result, accessRefusal);
                return result;
            }
            const refusals = [await this.creatorRefusal(), ...(await this.approvalRefusals())];
            for (const refusal of refusals) {
                if (refusal) this.addRefusal(result, refusal);
            }
        } catch (e) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: checking who may save task ${this.ID ?? '(new)'} failed: ${msg}`);
            this.addRefusal(result, `The task was not saved: whether this change is allowed could not be checked (${msg}).`);
        }
        const organizationRefusal = await this.organizationChangeRefusal();
        if (organizationRefusal) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('OrganizationID', organizationRefusal, this.OrganizationID, ValidationErrorType.Failure));
        }
        return result;
    }

    /**
     * Enforces row-level write authorization on `Tasks`:
     * - On update (`this.IsSaved`): the acting user must be able to read `this.ID` under
     *   `MJ_BizApps_Tasks: Tasks` RLS (preventing blind cross-user updates even when `UpdateRLSFilterID`
     *   is unset or `OldValues___` is supplied). If `ParentID` is dirty and non-empty, also verifies
     *   the acting user can read the new parent task.
     * - On create (`!this.IsSaved`): if `ParentID` is set, verifies the acting user can read the parent
     *   task (unless this task is attached to that parent's in-flight `SubTasks` composite graph),
     *   preventing unauthorized subtask attachment and parent progress-rollup tampering.
     */
    private async taskAccessRefusal(): Promise<string | null> {
        const user = this.ContextCurrentUser;
        if (IsSystemActor(user)) {
            return null;
        }
        if (this.IsSaved) {
            const taskIds: Array<string | null | undefined> = [this.ID];
            const parentField = this.Fields.find((f) => f.CodeName === 'ParentID');
            if (parentField?.Dirty && this.ParentID) {
                taskIds.push(this.ParentID);
            }
            return VerifyTasksReadable({
                TaskIDs: taskIds,
                User: user,
                RunViewProvider: this.RunViewProviderToUse,
                OperationLabel: 'update',
            });
        }
        if (this.ParentID) {
            return VerifyTasksReadable({
                TaskIDs: [this.ParentID],
                User: user,
                RunViewProvider: this.RunViewProviderToUse,
                ChildEntity: this,
                TransactionGroup: this.TransactionGroup,
                OperationLabel: 'create',
            });
        }
        return null;
    }

    private addRefusal(result: ValidationResult, message: string): void {
        result.Errors.push(new ValidationErrorInfo('TaskEntityServer.ValidateAsync', message, null, ValidationErrorType.Failure));
        result.Success = false;
    }

    /** Why the creator must not be recorded as it stands, or null. Reads nothing unless a caller named one. */
    private async creatorRefusal(): Promise<string | null> {
        const creator = this.CreatedByPersonID;
        const field = this.Fields.find(f => f.CodeName === 'CreatedByPersonID');
        const recordingNow = !this.IsSaved || (!!field?.Dirty && field.OldValue == null);
        if (!creator || !recordingNow) return null;
        if (!this.IsSaved && this.stampedCreatorPersonID && UUIDsEqual(creator, this.stampedCreatorPersonID)) return null;
        const user = this.ContextCurrentUser;
        const isSystem = IsSystemActor(user);
        const checksActor = !this.creatorOnBehalfAuthorized && !isSystem && !!user && !this.IsSaved;
        return TaskCreatorRefusal({
            CreatorPersonID: creator,
            TaskIsSaved: this.IsSaved,
            ActorPersonIDs: checksActor && user ? await this.approvalActor(user).PersonIDs() : [],
            OnBehalfSanctioned: this.creatorOnBehalfAuthorized,
            ActorIsSystem: isSystem,
            HasActor: !!user,
        });
    }

    /**
     * Why this save must not go through under the approval rules; empty when it may. Reads nothing
     * unless the task is closing or changing type, so an ordinary save costs nothing.
     */
    private async approvalRefusals(): Promise<Array<string | null>> {
        const closing = this.closingStatusBeingSet();
        const previousTypeID = this.previousTypeID();
        const previousOrgID = this.previousOrganizationID();
        if (!closing && !previousTypeID && previousOrgID === undefined) return [];
        const user = this.ContextCurrentUser;
        const isSystem = IsSystemActor(user);
        const approvalTypeIDs = await this.approvalTypeIDs([this.TypeID, previousTypeID]);
        const isApproval = approvalTypeIDs.some((id) => UUIDsEqual(id, this.TypeID));
        const wasApproval = previousTypeID ? approvalTypeIDs.some((id) => UUIDsEqual(id, previousTypeID)) : isApproval;
        return [
            previousTypeID ? ApprovalTypeChangeRefusal({ WasApprovalType: wasApproval, IsApprovalType: isApproval, ActorIsSystem: isSystem }) : null,
            previousOrgID !== undefined
                ? ApprovalOrganizationChangeRefusal({
                    WasApprovalType: wasApproval,
                    IsApprovalType: isApproval,
                    PreviousOrganizationID: previousOrgID,
                    NewOrganizationID: this.OrganizationID ?? null,
                    ActorIsSystem: isSystem,
                })
                : null,
            closing && (isApproval || wasApproval) ? await this.closingRefusal(closing, user, isSystem) : null,
        ];
    }

    /** Returns old OrganizationID when an existing task is modifying OrganizationID, else undefined. */
    private previousOrganizationID(): string | null | undefined {
        const field = this.Fields.find((f) => f.CodeName === 'OrganizationID');
        if (!this.IsSaved || !field?.Dirty || field.OldValue == null) return undefined;
        const previous = String(field.OldValue);
        return UUIDsEqual(previous, this.OrganizationID ?? '') ? undefined : previous;
    }

    /** The closing status this save moves the task to, or null when it does not close it. */
    private closingStatusBeingSet(): ApprovalClosingStatus | null {
        const status = this.Status;
        if (status !== 'Completed' && status !== 'Cancelled') return null;
        if (!this.IsSaved) return status;
        const field = this.Fields.find(f => f.CodeName === 'Status');
        return field?.Dirty && field.OldValue !== status ? status : null;
    }

    /** The type a saved task is being moved off, or null when its type is not changing. */
    private previousTypeID(): string | null {
        const field = this.Fields.find(f => f.CodeName === 'TypeID');
        if (!this.IsSaved || !field?.Dirty || field.OldValue == null) return null;
        const previous = String(field.OldValue);
        return UUIDsEqual(previous, this.TypeID) ? null : previous;
    }

    /** Which of these task types are approval types. */
    private async approvalTypeIDs(typeIDs: Array<string | null | undefined>): Promise<string[]> {
        const ids = typeIDs.filter((id): id is string => !!id);
        if (ids.length === 0) return [];
        const rows = await this.readRuleRows<{ ID: string; IsApproval: boolean }>(
            TASK_ENTITY_NAMES.TaskType,
            `ID IN (${ids.map((id) => GuidLiteral(id, 'TypeID')).join(', ')})`,
            ['ID', 'IsApproval'],
        );
        return rows.filter((t) => t.IsApproval === true).map((t) => t.ID);
    }

    /** Why this approval task must not move to `newStatus`, or null. */
    private async closingRefusal(newStatus: ApprovalClosingStatus, user: UserInfo | null, isSystem: boolean): Promise<string | null> {
        const decided = await this.standingDecisionStatus();
        // Who is saving only matters when the status does not follow a decision.
        const standing = decided !== newStatus && user ? await this.closingStanding(newStatus, user, isSystem) : NO_CLOSING_STANDING;
        const needsOrgCheck =
            decided !== newStatus &&
            !!this.OrganizationID &&
            !isSystem &&
            !this.approvalWithdrawalAuthorized &&
            !!user;
        const actorOrgs = needsOrgCheck && user ? await this.approvalActor(user).OrganizationIDs() : undefined;
        return ApprovalStatusChangeRefusal({
            NewStatus: newStatus,
            DecidedStatus: decided,
            WithdrawalSanctioned: this.approvalWithdrawalAuthorized,
            ActorIsSystem: isSystem,
            HasActor: !!user,
            TaskOrganizationID: this.OrganizationID ?? null,
            ActorOrganizationIDs: actorOrgs,
            ...standing,
        });
    }

    /** What the user holds that lets them close this approval, reading only what `newStatus` turns on. */
    private async closingStanding(newStatus: ApprovalClosingStatus, user: UserInfo, isSystem: boolean): Promise<ClosingStanding> {
        if (newStatus === 'Completed') return { ...NO_CLOSING_STANDING, ActorMayDecide: await this.actorMayDecide(user) };
        // A withdrawal somebody vouched for is accepted whoever saves it.
        if (this.approvalWithdrawalAuthorized || isSystem) return NO_CLOSING_STANDING;
        return this.withdrawalStanding(user);
    }

    /**
     * The status the decision standing on this task leads to: the one being saved with the task
     * (`RecordDecision` saves both as one unit, and the decision's own save checks who decided), else
     * the latest one recorded. Null when there is none, or its outcome is not one that closes a task.
     */
    private async standingDecisionStatus(): Promise<ApprovalClosingStatus | null> {
        const pending = (this.Decisions?.Items ?? []).filter((d) => !d.IsSaved);
        const pendingOutcomeID =
            pending.length > 0
                ? pending[pending.length - 1].OutcomeID
                : this.planTravellingDecisionOutcomeID;
        const outcomeID = pendingOutcomeID ?? (this.IsSaved ? await this.latestRecordedOutcomeID() : null);
        if (!outcomeID) return null;
        const outcomes = await this.readRuleRows<{ Code: string | null }>(
            TASK_ENTITY_NAMES.TaskDecisionOutcome,
            `ID = ${GuidLiteral(outcomeID, 'OutcomeID')}`,
            ['ID', 'Code'],
        );
        const code = outcomes[0]?.Code ?? null;
        return IsTaskDecisionOutcomeCode(code) ? TaskDecisionOutcomes[code].Status : null;
    }

    /** The outcome of the latest decision recorded on this task, or null when it has none. */
    private async latestRecordedOutcomeID(): Promise<string | null> {
        const rows = await this.readRuleRows<{ OutcomeID: string | null }>(
            TASK_ENTITY_NAMES.TaskDecision,
            `TaskID = ${GuidLiteral(this.ID, 'TaskID')}`,
            ['ID', 'OutcomeID'],
            { OrderBy: 'DecidedAt DESC, __mj_CreatedAt DESC', MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow },
        );
        return rows[0]?.OutcomeID ?? null;
    }

    /**
     * Whether the user could record a decision on this task themselves: the decision rule, asked
     * with the self-approval guard on whatever the `PreventSelfApproval` setting says, so a
     * completion always comes from an active assignee who did not ask for the approval. A task
     * that is being created has no assignee yet.
     */
    private async actorMayDecide(user: UserInfo): Promise<boolean> {
        if (!this.IsSaved) return false;
        const provider = this.ruleMetadataProvider;
        const actor = this.approvalActor(user);
        const creatorIsActor = await actor.IsPerson(this.CreatedByPersonID);
        const actorOrganizationIDs = this.OrganizationID ? await actor.OrganizationIDs() : undefined;
        const refusal = TaskDecisionRefusal({
            PreventSelfApproval: true,
            IsApprovalTask: true,
            TaskOrganizationID: this.OrganizationID ?? null,
            ActorOrganizationIDs: actorOrganizationIDs,
            DeciderUserID: user.ID,
            DeciderPersonIDs: await actor.PersonIDs(),
            DecidedByPersonID: null,
            TaskAssignmentID: null,
            TaskCreatedByPersonID: this.CreatedByPersonID ?? null,
            Assignments: await this.assignmentRows(),
            IsPeopleEntityID: (entityID: string) => IsPeopleEntity(provider, entityID),
            UsersEntityID: provider.EntityByName('MJ: Users')?.ID ?? null,
            RolesEntityID: provider.EntityByName('MJ: Roles')?.ID ?? null,
            DeciderRoleIDs: await actor.RoleIDs(),
            // Only read when it matters: the user asked for this approval themselves.
            DeciderIsExempt: creatorIsActor ? await actor.HoldsSelfApprovalExemptRole() : false,
        });
        return refusal === null;
    }

    /** What lets the user withdraw this approval, each read only until one of them does. */
    private async withdrawalStanding(user: UserInfo): Promise<ClosingStanding> {
        const actor = this.approvalActor(user);
        // A task created already cancelled is its creator's own.
        const isCreator = !this.IsSaved || (await actor.IsPerson(this.CreatedByPersonID));
        const holdsAssignment = !isCreator && (await this.holdsActiveAssignment(actor));
        const mayReassign = !isCreator && !holdsAssignment && (await actor.MayReassignApprovals());
        return { ...NO_CLOSING_STANDING, ActorIsTaskCreator: isCreator, ActorHoldsActiveAssignment: holdsAssignment, ActorMayReassign: mayReassign };
    }

    /** Whether one of this task's Pending or InProgress assignments is the user's. */
    private async holdsActiveAssignment(actor: ApprovalActor): Promise<boolean> {
        const active = (await this.assignmentRows()).filter((a) => ACTIVE_ASSIGNMENT_STATUSES.includes(a.Status));
        for (const assignment of active) {
            if (await actor.IsAssignee(assignment.AssigneeEntityID, assignment.AssigneeRecordID)) return true;
        }
        return false;
    }

    /** This task's assignments, in every status. */
    private assignmentRows(): Promise<DecisionAssignmentFact[]> {
        return this.readRuleRows<DecisionAssignmentFact>(
            TASK_ENTITY_NAMES.TaskAssignment,
            `TaskID = ${GuidLiteral(this.ID, 'TaskID')}`,
            ['ID', 'AssigneeEntityID', 'AssigneeRecordID', 'Status'],
        );
    }

    private approvalActor(user: UserInfo): ApprovalActor {
        return new ApprovalActor(user, this.ruleMetadataProvider, this.RunViewProviderToUse);
    }

    /** The provider this task was created on when it carries metadata, else the process default. */
    private get ruleMetadataProvider(): IMetadataProvider {
        const candidate = this.ProviderToUse as Partial<IMetadataProvider> | undefined;
        return typeof candidate?.EntityByName === 'function' ? (candidate as IMetadataProvider) : Metadata.Provider;
    }

    /** A fresh read for a rule, as the user saving. Throws when it fails, so the rule fails closed. */
    private async readRuleRows<T>(
        entityName: string,
        filter: string,
        fields: string[],
        options: { OrderBy?: string; MaxRows?: number } = {},
    ): Promise<T[]> {
        const res = await new RunView(this.RunViewProviderToUse).RunView<T>(
            { EntityName: entityName, ExtraFilter: filter, Fields: fields, ResultType: 'simple', BypassCache: true, ...options },
            this.ContextCurrentUser,
        );
        if (!res?.Success) throw new Error(res?.ErrorMessage ?? `the ${entityName} lookup returned no result`);
        return res.Results ?? [];
    }

    /**
     * On create, records the signed-in user's Person as the creator when the caller left it unset.
     * A caller-supplied creator is kept here and checked in {@link ValidateAsync}: it must be the
     * caller, unless server code vouched for it or the system user is saving. A user with no Person
     * (a service account) leaves it unset.
     */
    private async stampCreatorPreSave(): Promise<void> {
        const user = this.ContextCurrentUser;
        // Server code that vouched for the creator decided it, an empty one included.
        if (this.IsSaved || this.CreatedByPersonID || !user || this.creatorOnBehalfAuthorized) return;
        try {
            const metadataProvider = MetadataProviderOf(this.ProviderToUse);
            // The People read runs as the system user: a role confined to its own tasks (Tasks Organization
            // Manager, Tasks Assignee) holds no read on People, and the filter names only the caller's own People.
            const system = await WellKnownUserSource.Instance.GetSystemUser(metadataProvider);
            const personID = await PrimaryPersonIDForUser(metadataProvider, this.RunViewProviderToUse, user, system ?? undefined);
            if (personID) {
                this.CreatedByPersonID = personID;
                this.stampedCreatorPersonID = personID;
            }
        } catch (e: unknown) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: could not record the creator of task "${this.Name}": ${msg}`);
            throw new Error(`The task was not created: its creator could not be recorded (${msg}).`);
        }
    }

    /**
     * On create, defaults a child sub-task's OrganizationID from its parent task
     * when the caller did not specify one explicitly.
     */
    private async inheritParentOrganizationPreSave(): Promise<void> {
        if (this.IsSaved || this.OrganizationID || !this.ParentID) {
            return;
        }
        const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
        if (!uuidPattern.test(this.ParentID)) {
            return;
        }
        try {
            const rv = new RunView(this.RunViewProviderToUse);
            const res = await rv.RunView<{ OrganizationID: string | null }>(
                {
                    EntityName: TASK_ENTITY_NAMES.Task,
                    ExtraFilter: `ID = '${this.ParentID}'`,
                    Fields: ['OrganizationID'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                },
                this.ContextCurrentUser,
            );
            const parentOrgID = res.Success ? res.Results?.[0]?.OrganizationID ?? null : null;
            if (parentOrgID) {
                this.OrganizationID = parentOrgID;
            }
        } catch (e) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskEntityServer: could not inherit OrganizationID from parent ${this.ParentID}: ${msg}`);
        }
    }

    /**
     * Synchronizes TaskTypeStatusID and MacroStatus before saving.
     */
    private async syncTaskTypeStatusPreSave(): Promise<void> {
        const isNew = !this.IsSaved;
        const typeStatusField = this.Fields.find(f => f.CodeName === 'TaskTypeStatusID');
        const typeStatusDirty = typeStatusField?.Dirty ?? false;

        if (this.TaskTypeStatusID && (typeStatusDirty || isNew)) {
            const statusRecord = await this.loadTaskTypeStatus(this.TaskTypeStatusID);
            if (statusRecord) {
                this.Status = statusRecord.MacroStatus;
                if (statusRecord.IsTerminal) {
                    if (!this.CompletedAt) {
                        this.CompletedAt = new Date();
                    }
                    if (this.PercentComplete !== 100) {
                        this.PercentComplete = 100;
                    }
                }
            }
        } else if (isNew && !this.TaskTypeStatusID && this.TypeID) {
            const defaultStatus = await this.loadDefaultTaskTypeStatus(this.TypeID);
            if (defaultStatus) {
                this.TaskTypeStatusID = defaultStatus.ID;
                this.Status = defaultStatus.MacroStatus;
                if (defaultStatus.IsTerminal) {
                    if (!this.CompletedAt) {
                        this.CompletedAt = new Date();
                    }
                    if (this.PercentComplete !== 100) {
                        this.PercentComplete = 100;
                    }
                }
            }
        }
    }

    /**
     * Captures a snapshot of entity changes prior to saving.
     */
    private captureLifecycleContext(): TaskLifecycleContext {
        const statusField = this.Fields.find(f => f.CodeName === 'Status');
        const typeStatusField = this.Fields.find(f => f.CodeName === 'TaskTypeStatusID');
        const pctField = this.Fields.find(f => f.CodeName === 'PercentComplete');
        const priorityField = this.Fields.find(f => f.CodeName === 'Priority');
        const dueField = this.Fields.find(f => f.CodeName === 'DueAt');

        return {
            isNew: !this.IsSaved,
            statusChanged: statusField?.Dirty ?? false,
            typeStatusChanged: typeStatusField?.Dirty ?? false,
            pctChanged: pctField?.Dirty ?? false,
            priorityChanged: priorityField?.Dirty ?? false,
            dueChanged: dueField?.Dirty ?? false,
            oldStatus: (statusField?.OldValue as mjBizAppsTasksTaskEntity['Status']) ?? null,
            newStatus: this.Status,
            oldTypeStatusID: (typeStatusField?.OldValue as string) ?? null,
            newTypeStatusID: this.TaskTypeStatusID,
            oldPct: (pctField?.OldValue as number) ?? null,
            newPct: this.PercentComplete,
            oldPriority: (priorityField?.OldValue as mjBizAppsTasksTaskEntity['Priority']) ?? null,
            newPriority: this.Priority,
            oldDue: (dueField?.OldValue as Date) ?? null,
            newDue: this.DueAt,
            typeID: this.TypeID,
        };
    }

    /**
     * Grants direct `User` access to the creating non-System user when the task has no
     * `CreatedByPersonID`, so MJ Core projects a `RecordAccessGrant` for creators without a
     * linked `Person` record.
     */
    private async ensureCreatorAccessGrant(ctx: TaskLifecycleContext): Promise<void> {
        if (!ctx.isNew || this.CreatedByPersonID) {
            return;
        }
        const actingUser = this.ContextCurrentUser;
        if (!actingUser?.ID || !IsValidUUID(actingUser.ID) || IsSystemActor(actingUser)) {
            return;
        }
        const taskID = this.ID?.trim();
        if (!taskID) {
            return;
        }
        const taskEntityID =
            this.EntityInfo?.ID ?? this.ruleMetadataProvider.EntityByName?.(TASK_ENTITY_NAME)?.ID ?? null;
        if (!taskEntityID) {
            return;
        }

        const systemUser =
            typeof WellKnownUserSource.Instance?.GetSystemUser === 'function'
                ? await WellKnownUserSource.Instance.GetSystemUser(this.ruleMetadataProvider)
                : null;
        const grantSaveUser = systemUser ?? actingUser;

        const rule = await this.saveProvider.GetEntityObject<MJAccessControlRuleEntity>(
            ACCESS_CONTROL_RULE_ENTITY,
            grantSaveUser,
        );
        rule.NewRecord();
        rule.EntityID = taskEntityID;
        rule.RecordID = taskID;
        rule.GranteeType = 'User';
        rule.GranteeID = actingUser.ID;
        rule.CanRead = true;
        rule.CanCreate = false;
        rule.CanUpdate = true;
        rule.CanDelete = true;
        rule.CanShare = true;
        rule.GrantedByUserID = actingUser.ID;
        if (this.TransactionGroup) {
            rule.TransactionGroup = this.TransactionGroup;
        }
        const saved = await rule.Save();
        if (!saved) {
            LogError(
                `TaskEntityServer: failed to save creator AccessControlRule for task ${taskID}: ${rule.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
    }

    /**
     * Writes server-side audit log entries for task mutations.
     */
    private async logActivities(ctx: TaskLifecycleContext): Promise<void> {
        const taskID = this.ID;

        if (ctx.isNew) {
            await this.logActivity(taskID, 'Created', `Task created: ${this.Name}`);
        }
        if (ctx.statusChanged && !ctx.isNew) {
            await this.logActivity(
                taskID,
                'StatusChange',
                `Status changed from ${ctx.oldStatus} to ${this.Status}`,
                ctx.oldStatus ?? undefined,
                this.Status
            );
        }
        if (ctx.typeStatusChanged && !ctx.isNew) {
            await this.logActivity(
                taskID,
                'StatusChange',
                `Task stage updated`,
                ctx.oldTypeStatusID ?? undefined,
                this.TaskTypeStatusID ?? undefined
            );
        }
        if (ctx.pctChanged && !ctx.isNew) {
            await this.logActivity(
                taskID,
                'PercentCompleteChanged',
                `Progress updated to ${this.PercentComplete}%`,
                String(ctx.oldPct ?? 0),
                String(this.PercentComplete ?? 0)
            );
        }
        if (ctx.priorityChanged && !ctx.isNew) {
            await this.logActivity(
                taskID,
                'PriorityChanged',
                `Priority changed from ${ctx.oldPriority} to ${this.Priority}`,
                ctx.oldPriority ?? undefined,
                this.Priority
            );
        }
        if (ctx.dueChanged && !ctx.isNew) {
            await this.logActivity(
                taskID,
                'DueDateChanged',
                `Due date changed`,
                String(ctx.oldDue ?? ''),
                String(this.DueAt ?? '')
            );
        }
        if (ctx.statusChanged && this.Status === 'Completed') {
            await this.logActivity(taskID, 'Completed', `Task completed: ${this.Name}`);
        }
    }

    private async logActivity(
        taskID: string,
        activityType: mjBizAppsTasksTaskActivityEntity['ActivityType'],
        description: string,
        previousValue?: string,
        newValue?: string,
    ): Promise<void> {
        const activity = await this.saveProvider.GetEntityObject<mjBizAppsTasksTaskActivityEntity>(
            TASK_ENTITY_NAMES.TaskActivity,
            this.ContextCurrentUser
        );
        activity.NewRecord();
        activity.TaskID = taskID;
        activity.ActivityType = activityType;
        activity.Description = description;
        if (previousValue != null) activity.PreviousValue = previousValue;
        if (newValue != null) activity.NewValue = newValue;
        // When this Task is queued inside a caller's TransactionGroup, attach the activity
        // to the SAME TransactionGroup so both INSERTs commit atomically in order (preventing
        // FK_TaskActivity_Task violations against a not-yet-submitted Task row).
        if (this.TransactionGroup) {
            activity.TransactionGroup = this.TransactionGroup;
        }
        const exitChildScope = EnterTaskGraphChildScope(taskID, activity);
        let saved: boolean;
        try {
            saved = await activity.Save();
        } finally {
            exitChildScope();
        }
        if (!saved) {
            LogError(`TaskEntityServer: failed to save TaskActivity (${activityType}) for task ${taskID}: ${activity.LatestResult?.CompleteMessage ?? 'unknown error'}`);
        }
    }

    /**
     * Dispatches configured lifecycle action hooks asynchronously after commit.
     * Uses AsyncLocalStorage to bind each committed invocation independently so overlapping
     * deferred callbacks on the same entity instance can never corrupt each other's snapshot.
     */
    public async dispatchLifecycleActionHooks(
        ctx: TaskLifecycleContext,
        committed?: CommittedHookInvocation,
    ): Promise<void> {
        const runBody = async (): Promise<void> => {
            const effectiveUser = committed ? committed.ContextUser : this.ContextCurrentUser;
            if (!effectiveUser || !ctx.typeID) {
                return;
            }

            const effectiveStatus = committed ? committed.Snapshot.Status : this.Status;
            const effectiveTypeStatusID = committed ? committed.Snapshot.TaskTypeStatusID : this.TaskTypeStatusID;
            const effectiveTaskID = committed ? committed.Snapshot.ID : this.ID;

            const taskType = await this.loadTaskType(ctx.typeID);
            if (!taskType) return;

            let currentStatusEntity: mjBizAppsTasksTaskTypeStatusEntity | null = null;
            let currentTypeStatusCode: string | null = null;
            if (effectiveTypeStatusID) {
                try {
                    currentStatusEntity = await this.loadTaskTypeStatus(effectiveTypeStatusID);
                    currentTypeStatusCode = currentStatusEntity?.Code ?? null;
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: failed to load current TaskTypeStatus ${effectiveTypeStatusID} for task ${effectiveTaskID}: ${msg}`);
                }
            }

            const safeInvoke = async (
                actionID: string,
                hookType: TaskActionHookType,
                taskTypeStatusCode: string | null,
                previousStatus: string | null,
            ): Promise<void> => {
                try {
                    if (ctx.logicalEventID) {
                        await this.invokeAction(
                            actionID,
                            hookType,
                            taskType.Code,
                            taskTypeStatusCode,
                            previousStatus,
                            { LogicalEventID: ctx.logicalEventID },
                        );
                    } else {
                        await this.invokeAction(
                            actionID,
                            hookType,
                            taskType.Code,
                            taskTypeStatusCode,
                            previousStatus,
                        );
                    }
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: ${hookType} hook failed for task ${effectiveTaskID}: ${msg}`);
                }
            };

            // 1. OnCreate hook
            if (ShouldFireOnCreateHook(ctx) && taskType.OnCreateActionID) {
                await safeInvoke(taskType.OnCreateActionID, 'OnCreate', currentTypeStatusCode, null);
            }

            // 2. OnStatusChange hook (macro or type status changed)
            if ((ctx.statusChanged || ctx.typeStatusChanged) && !ctx.isNew && taskType.OnStatusChangeActionID) {
                await safeInvoke(taskType.OnStatusChangeActionID, 'OnStatusChange', currentTypeStatusCode, ctx.oldStatus);
            }

            // 3. OnExitStatus hook (when exiting an old TaskTypeStatus)
            if (ctx.typeStatusChanged && ctx.oldTypeStatusID) {
                try {
                    const oldStatusRecord = await this.loadTaskTypeStatus(ctx.oldTypeStatusID);
                    if (oldStatusRecord?.OnExitActionID) {
                        await safeInvoke(oldStatusRecord.OnExitActionID, 'OnExitStatus', oldStatusRecord.Code, ctx.oldStatus);
                    }
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: OnExitStatus dispatch failed for task ${effectiveTaskID}: ${msg}`);
                }
            }

            // 4. OnEnterStatus hook (when entering a new TaskTypeStatus; reuse currentStatusEntity when same ID)
            if (ctx.typeStatusChanged && ctx.newTypeStatusID) {
                try {
                    const newStatusRecord =
                        currentStatusEntity && effectiveTypeStatusID && UUIDsEqual(ctx.newTypeStatusID, effectiveTypeStatusID)
                            ? currentStatusEntity
                            : await this.loadTaskTypeStatus(ctx.newTypeStatusID);
                    if (newStatusRecord?.OnEnterActionID) {
                        await safeInvoke(newStatusRecord.OnEnterActionID, 'OnEnterStatus', newStatusRecord.Code, ctx.oldStatus);
                    }
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: OnEnterStatus dispatch failed for task ${effectiveTaskID}: ${msg}`);
                }
            }

            // 5. Specific status milestone hooks (strict transition guards prevent duplicate re-firing on re-saves)
            if (ShouldFireOnCompleteHook(ctx, effectiveStatus) && taskType.OnCompleteActionID) {
                await safeInvoke(taskType.OnCompleteActionID, 'OnComplete', currentTypeStatusCode, ctx.oldStatus);
            }

            if (ShouldFireOnCancelOrRejectHook(ctx, effectiveStatus)) {
                try {
                    await this.dispatchCancelOrRejectHook(taskType, currentTypeStatusCode, ctx);
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: OnCancel/OnReject dispatch failed for task ${effectiveTaskID}: ${msg}`);
                }
            }

            // 6. OnPercentChange hook
            if (ctx.pctChanged && !ctx.isNew && taskType.OnPercentChangeActionID) {
                await safeInvoke(taskType.OnPercentChangeActionID, 'OnPercentChange', currentTypeStatusCode, ctx.oldStatus);
            }
        };

        if (committed) {
            await committedDispatchContext.run(committed, runBody);
        } else {
            await runBody();
        }
    }

    private getCommittedDispatchContext(): CommittedHookInvocation | undefined {
        const store = committedDispatchContext.getStore();
        return store && store.Owner === this ? store : undefined;
    }

    /**
     * Executes a configured Action through {@link TaskLifecycleHookEngine} with recursion guards,
     * provider-scoped in-flight idempotency, fail-closed FLS projection, sanitized diagnostic logging,
     * and accessible linked-artifact capture.
     */
    public async invokeAction(
        actionID: string,
        hookType: TaskActionHookType,
        taskTypeCode: string,
        taskTypeStatusCode: string | null,
        previousStatus: string | null,
        options?: TaskLifecycleHookOptions,
    ): Promise<TaskActionHookResult> {
        const committed = this.getCommittedDispatchContext();
        return TaskLifecycleHookEngine.Instance.InvokeAction({
            Task: committed ? committed.Snapshot : this,
            ActionID: actionID,
            HookType: hookType,
            TaskTypeCode: taskTypeCode,
            TaskTypeStatusCode: taskTypeStatusCode,
            PreviousStatus: previousStatus,
            ContextUser: committed ? committed.ContextUser : this.ContextCurrentUser,
            Provider: committed ? committed.Provider : this.saveProvider,
            RunViewProvider: committed ? committed.RunViewProvider : this.RunViewProviderToUse,
            Options: options,
        });
    }

    /**
     * Routes a Cancelled transition to exactly one of OnReject / OnCancel.
     *
     * A cancellation is a REJECTION when either signal is present:
     *   (a) the task landed on a stage whose TaskTypeStatus.Code === REJECTED_STAGE_CODE
     *       (a convention a deployment opts into when defining custom TaskTypeStatus stages,
     *       reachable via status dropdown / bulk change with no TaskDecision row), or
     *   (b) a TaskDecision with the Rejected outcome exists (the RecordDecision path, which saves the
     *       decision before transitioning the task).
     * Otherwise it is a plain cancel. Never both, and Blocked never fires OnReject.
     * When a rejection occurs on a type that wires OnCancelActionID but not OnRejectActionID,
     * nothing fires (by design — cancel-shaped cleanup must not run for a rejection).
     *
     * The decision query is skipped entirely when the type wires neither hook.
     */
    protected async dispatchCancelOrRejectHook(
        taskType: mjBizAppsTasksTaskTypeEntity,
        currentTypeStatusCode: string | null,
        ctx: TaskLifecycleContext,
    ): Promise<void> {
        if (!taskType.OnRejectActionID && !taskType.OnCancelActionID) return;

        const rejected = this.isRejectedStage(currentTypeStatusCode) || await this.taskHasRejectedDecision();
        const [actionID, hook] = rejected
            ? [taskType.OnRejectActionID, 'OnReject' as const]
            : [taskType.OnCancelActionID, 'OnCancel' as const];
        if (!actionID) return;

        if (ctx.logicalEventID) {
            await this.invokeAction(actionID, hook, taskType.Code, currentTypeStatusCode, ctx.oldStatus, {
                LogicalEventID: ctx.logicalEventID,
            });
        } else {
            await this.invokeAction(actionID, hook, taskType.Code, currentTypeStatusCode, ctx.oldStatus);
        }
    }

    /** True when the task's current TaskTypeStatus is the conventional rejected stage. */
    protected isRejectedStage(currentTypeStatusCode: string | null): boolean {
        return (currentTypeStatusCode ?? '').trim().toUpperCase() === REJECTED_STAGE_CODE;
    }

    /**
     * Returns true when this task has a TaskDecision with the 'Rejected' outcome.
     * Used to distinguish a rejection from a plain cancellation when routing the
     * OnReject vs. OnCancel hooks.
     *
     * Resolves the rejected outcome by its stable Code, then matches decisions by
     * OutcomeID — so renaming the outcome's display Name doesn't break routing.
     * A failed query is logged and treated as "no rejected decision" — the stage
     * check above still routes deployments using a REJECTED stage correctly.
     */
    protected async taskHasRejectedDecision(): Promise<boolean> {
        const committed = this.getCommittedDispatchContext();
        const taskID = committed ? committed.Snapshot.ID : this.ID;
        const rvProvider = committed ? committed.RunViewProvider : this.RunViewProviderToUse;
        const user = committed ? committed.ContextUser : this.ContextCurrentUser;
        const singleRowMax = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;
        const rv = new RunView(rvProvider);
        const outcomeResult = await rv.RunView<{ ID: string }>({
            EntityName: TASK_ENTITY_NAMES.TaskDecisionOutcome,
            ExtraFilter: `Code = 'Rejected'`,
            Fields: ['ID'],
            ResultType: 'simple',
            MaxRows: singleRowMax,
        }, user);
        if (!outcomeResult?.Success) {
            LogError(`TaskEntityServer: could not resolve the Rejected outcome for task ${taskID}: ${outcomeResult?.ErrorMessage ?? 'unknown error'}`);
            return false;
        }
        const rejectedOutcomeID = outcomeResult.Results?.[0]?.ID;
        if (!rejectedOutcomeID) return false;

        const result = await rv.RunView<{ ID: string }>({
            EntityName: TASK_ENTITY_NAMES.TaskDecision,
            ExtraFilter: `TaskID = ${GuidLiteral(taskID, 'TaskID')} AND OutcomeID = ${GuidLiteral(rejectedOutcomeID, 'OutcomeID')}`,
            Fields: ['ID'],
            ResultType: 'simple',
            MaxRows: singleRowMax,
        }, user);
        if (!result?.Success) {
            LogError(`TaskEntityServer: could not load decisions for task ${taskID}: ${result?.ErrorMessage ?? 'unknown error'}`);
            return false;
        }
        return (result.Results?.length ?? 0) > 0;
    }

    /**
     * Loads a TaskTypeStatus entity by ID.
     */
    protected async loadTaskTypeStatus(statusID: string): Promise<mjBizAppsTasksTaskTypeStatusEntity | null> {
        const committed = this.getCommittedDispatchContext();
        const provider = committed ? committed.Provider : this.saveProvider;
        const user = committed ? committed.ContextUser : this.ContextCurrentUser;
        const statusEntity = await provider.GetEntityObject<mjBizAppsTasksTaskTypeStatusEntity>(
            TASK_ENTITY_NAMES.TaskTypeStatus,
            user
        );
        const loaded = await statusEntity.Load(statusID);
        return loaded ? statusEntity : null;
    }

    /**
     * Prepares any new or dirty check-ins attached via `this.CheckIns` before the parent Task saves:
     * backfills PreviousValue / quantitative PercentComplete on each check-in and applies the newest
     * check-in's progress/health/timestamps directly onto this Task so everything persists in one pass.
     */
    private prepareCompositeCheckInsPreSave(): mjBizAppsTasksTaskCheckInEntity[] {
        const items = this.CheckIns?.Items;
        if (!Array.isArray(items) || items.length === 0) {
            return [];
        }
        const pending = items.filter(ci => !ci.IsSaved || ci.Dirty);
        if (pending.length === 0) {
            return [];
        }

        // Apply derived defaults in chronological order, tracking CurrentValue progression
        const ordered = [...pending].sort((a, b) => {
            const ta = a.CheckInAt ? new Date(a.CheckInAt).getTime() : 0;
            const tb = b.CheckInAt ? new Date(b.CheckInAt).getTime() : 0;
            return ta - tb;
        });

        let runningValue = this.CurrentValue;
        for (const ci of ordered) {
            if (ci.PreviousValue == null && runningValue != null) {
                ci.PreviousValue = runningValue;
            }
            if (ci.PercentComplete == null && ci.NewValue != null && this.TargetValue != null) {
                const computedPct = TaskService.computeQuantitativePercentComplete(
                    this.BaselineValue,
                    this.TargetValue,
                    ci.NewValue,
                    this.MetricDirection,
                );
                if (computedPct != null) {
                    ci.PercentComplete = computedPct;
                }
            }
            if (ci.NewValue != null) {
                runningValue = ci.NewValue;
            }
        }

        const latest = ordered[ordered.length - 1];
        const checkInTime = latest.CheckInAt ?? new Date();
        this.HealthStatus = latest.HealthStatus;
        if (latest.ConfidenceScore != null) {
            this.ConfidenceScore = latest.ConfidenceScore;
        }
        if (latest.NewValue != null) {
            this.CurrentValue = latest.NewValue;
        }
        if (latest.PercentComplete != null) {
            this.PercentComplete = latest.PercentComplete;
        }
        this.LastCheckInAt = checkInTime;
        if (this.CheckInCadence) {
            const nextDue = TaskService.computeNextCheckInDueAt(checkInTime, this.CheckInCadence);
            if (nextDue) {
                this.NextCheckInDueAt = nextDue;
            }
        }
        return pending;
    }

    /**
     * Loads the default TaskTypeStatus for a given TaskType.
     *
     * @throws when `typeID` is not a UUID — on a new, unsaved task it is caller-supplied and reaches
     * SQL text before `super.Save()` FK validation, so an invalid value fails the save loudly.
     */
    protected async loadDefaultTaskTypeStatus(typeID: string): Promise<mjBizAppsTasksTaskTypeStatusEntity | null> {
        const typeLiteral = GuidLiteral(typeID, 'TypeID');
        const rv = new RunView(this.RunViewProviderToUse);
        const result = await rv.RunView<mjBizAppsTasksTaskTypeStatusEntity>({
            EntityName: TASK_ENTITY_NAMES.TaskTypeStatus,
            ExtraFilter: `TaskTypeID=${typeLiteral} AND IsDefault=1 AND IsActive=1`,
            ResultType: 'entity_object',
            MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
        }, this.ContextCurrentUser);
        return result?.Results?.[0] ?? null;
    }

    /**
     * Loads a TaskType entity by ID.
     */
    protected async loadTaskType(typeID: string): Promise<mjBizAppsTasksTaskTypeEntity | null> {
        const committed = this.getCommittedDispatchContext();
        const provider = committed ? committed.Provider : this.saveProvider;
        const user = committed ? committed.ContextUser : this.ContextCurrentUser;
        const typeEntity = await provider.GetEntityObject<mjBizAppsTasksTaskTypeEntity>(
            TASK_ENTITY_NAMES.TaskType,
            user
        );
        const loaded = await typeEntity.Load(typeID);
        return loaded ? typeEntity : null;
    }

    /**
     * Binds a post-commit hook dispatch directly to a `TransactionGroup`'s commit notification.
     *
     * Real `TransactionGroupBase` instances emit `{ success: true }` on `TransactionNotifications$`
     * immediately after `CommitGroupTransaction()` succeeds (and `{ success: false }` after rollback).
     * Subscribing directly guarantees:
     *  - hooks fire immediately on actual commit without waiting for an unrelated future save,
     *  - failed/rolled-back groups never dispatch hooks,
     *  - concurrent or sequential groups on the same task instance never cross-contaminate.
     */
    private registerTransactionGroupDispatch(group: TransactionGroupBase, dispatch: () => void): void {
        const observable = (
            group as Partial<{
                TransactionNotifications$?: {
                    subscribe: (next: (notification: { success?: boolean }) => void) => { unsubscribe?: () => void };
                };
            }>
        ).TransactionNotifications$;

        if (observable && typeof observable.subscribe === 'function') {
            let settled = false;
            let entryRef: PendingTransactionGroupDispatch | null = null;
            const subscription = observable.subscribe((notification) => {
                if (settled) {
                    return;
                }
                settled = true;
                subscription?.unsubscribe?.();
                if (entryRef) {
                    const idx = this.pendingTxGroupDispatches.indexOf(entryRef);
                    if (idx >= 0) {
                        this.pendingTxGroupDispatches.splice(idx, 1);
                    }
                }
                if (notification?.success === true) {
                    dispatch();
                }
            });
            entryRef = {
                Group: group,
                Dispatch: dispatch,
                UsesNotificationsObservable: true,
                Unsubscribe: () => {
                    if (!settled) {
                        settled = true;
                        subscription?.unsubscribe?.();
                    }
                },
            };
            this.pendingTxGroupDispatches.push(entryRef);
            return;
        }

        this.pendingTxGroupDispatches.push({
            Group: group,
            Dispatch: dispatch,
            UsesNotificationsObservable: false,
        });
    }

    /**
     * Registers a per-instance save handler that rolls up this task's parent
     * progress (server-only, idempotent, fire-and-forget). Fires after the save
     * is finalized so the ID/dirty state is settled.
     */
    private ensureRollupHandler(): void {
        if (this._rollupHandlerRegistered) {
            return;
        }
        this._rollupHandlerRegistered = true;

        this.RegisterEventHandler((event: BaseEntityEvent) => {
            if (event.type !== 'save') {
                return;
            }

            // Flush fallback TransactionGroup-deferred dispatches (for stubs without TransactionNotifications$)
            // ONLY when their group reached 'Complete'. Real TransactionGroupBase instances dispatch directly
            // from their post-COMMIT TransactionNotifications$ observable.
            if (this.pendingTxGroupDispatches.length > 0) {
                const remaining: PendingTransactionGroupDispatch[] = [];
                for (const entry of this.pendingTxGroupDispatches) {
                    if (entry.Group.Status === 'Failed') {
                        entry.Unsubscribe?.();
                    } else if (!entry.UsesNotificationsObservable && entry.Group.Status === 'Complete') {
                        entry.Dispatch();
                    } else {
                        remaining.push(entry);
                    }
                }
                this.pendingTxGroupDispatches = remaining;
            }

            const parentID = this.ParentID;
            if (!parentID) {
                return;
            }

            // Idempotent reconcile: recomputes parent's weighted progress (and
            // auto-completes it when all children are done); no-ops when nothing
            // changed, which prevents the save it raises from looping back here.
            // Runs after commit on this Task's provider, like the action hooks.
            const provider = this.saveProvider;
            this.runAfterCommit('Task parent-progress rollup', this.capturePostCommitToken(), async () => {
                try {
                    await new TaskService().rollupParentProgress(parentID, this.ContextCurrentUser, provider);
                } catch (err) {
                    const msg = err instanceof Error ? err.message : String(err);
                    LogError(`TaskEntityServer: parent-progress rollup failed for parent ${parentID}: ${msg}`);
                }
            });
        });
    }

    /**
     * The provider this Task was created on. Every Save-time read and write goes through it, so a
     * Task saved on an isolated or transactional provider never touches the process-global one,
     * where another caller's open transaction would capture these queries.
     */
    protected get saveProvider(): TaskSaveProvider {
        const provider = this.ProviderToUse;
        if (!isTaskSaveProvider(provider)) {
            throw new Error('TaskEntityServer: the Task\'s provider cannot load entities or run views; this class is server-only.');
        }
        return provider;
    }

    private capturePostCommitToken(): object | undefined {
        const provider = this.ProviderToUse;
        return isPostCommitScheduler(provider) ? provider.CapturePostCommitToken() : undefined;
    }

    /**
     * Runs `task` once the transaction `token` names commits (now, when none was open), and drops
     * it on rollback. Starts it right away on a provider without a post-commit scheduler.
     * `task` must handle its own errors.
     */
    private runAfterCommit(description: string, token: object | undefined, task: () => Promise<void>): void {
        const provider = this.ProviderToUse;
        if (isPostCommitScheduler(provider)) {
            provider.RunAfterCommit(task, description, token);
        } else {
            void task();
        }
    }
}
