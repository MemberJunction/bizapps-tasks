/**
 * Server-side subclass of TaskAssignment — guards who an approval task is assigned to
 * (bc-aidp-next-golive#389).
 *
 * Every approval workflow (concessions, order review, access overrides, accounting batches and manual
 * entries, close-won) CREATES its assignments as the signed-in requester; none updates or deletes one.
 * So the edit paths can be narrowed without touching routing. Create is never checked: some workflows
 * (order review, among others) legitimately assign the acting user. On a task whose type is an approval
 * type (`TaskType.IsApproval`):
 *   1. nobody may reassign the task to themselves, whatever their role;
 *   2. while the Tasks setting `ApprovalReassignRoles` names roles, changing an assignment's task or
 *      assignee, or deleting it, is refused unless the user holds one of them. Empty (the default)
 *      switches this rule off; rule 1 still applies.
 * Any other change is accepted as before, and a non-approval task is never checked.
 *
 * Moving an assignment onto another task, on any task, needs an organization-wide update: an unfiltered
 * update grant on Task Assignments, or Tasks Organization Manager over both tasks' organizations
 * (OrganizationScope). The row filter of Tasks Assignee checks only the assignee, so without this an
 * assignee could move their own assignment onto any task. The tasks are read as the system user, so
 * row-level security cannot hide the task being moved to, from either rule.
 *
 * CONNECTS TO:
 *   READS:  Tasks · Task Types (as the system user) · MJ_BizApps_Common: People · MJ_BizApps_Common:
 *           Relationships · MJ: User Roles · MJ: Roles
 *   SETTINGS: TasksSettings (@mj-biz-apps/tasks-core: ApprovalReassignRoles)
 */
import {
    BaseEntity,
    BaseEntityResult,
    EntityDeleteOptions,
    LogError,
    RunView,
    ValidationErrorInfo,
    ValidationResult,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { GuidLiteral as guid, TasksSettings } from '@mj-biz-apps/tasks-core';
import { mjBizAppsTasksTaskAssignmentEntity } from '@mj-biz-apps/tasks-entities';
import { IsPeopleEntity as isPeopleEntity, PEOPLE_ENTITY, PeopleFilterForUser } from './UserPeople.js';
import { MayUpdateAcrossOrganizations, MetadataProviderOf, SystemUserFor } from './OrganizationScope.js';

export const TASK_ASSIGNMENT_ENTITY = 'MJ_BizApps_Tasks: Task Assignments';
const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_TYPE_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const USERS_ENTITY = 'MJ: Users';
const ROLES_ENTITY = 'MJ: Roles';
const USER_ROLES_ENTITY = 'MJ: User Roles';
const SOURCE = 'TaskAssignmentEntityServer';

/** The fields that say who an assignment is for; changing one is a reassignment. */
const ASSIGNEE_FIELDS = ['TaskID', 'AssigneeEntityID', 'AssigneeRecordID'] as const;

export const SELF_ASSIGN_REFUSAL = 'You cannot assign an approval to yourself. Someone else must approve it.';
export const REASSIGN_REFUSAL = 'This is an approval task, and your role does not allow changing who it is assigned to.';
export const REMOVE_REFUSAL = 'This is an approval task, and your role does not allow removing its assignee.';
const NO_USER_REFUSAL = 'An approval assignment cannot be changed or removed without a signed-in user.';
export const MOVE_REFUSAL = 'You cannot move this assignment onto another task: that needs permission to manage the tasks of both organizations.';
const NO_USER_MOVE_REFUSAL = 'An assignment cannot be moved onto another task without a signed-in user.';

/** The task columns the assignment rules read. */
interface TaskFacts { ID: string; TypeID: string | null; OrganizationID: string | null }

@RegisterClass(BaseEntity, TASK_ASSIGNMENT_ENTITY)
export class TaskAssignmentEntityServer extends mjBizAppsTasksTaskAssignmentEntity {
    /** Async validation carries the rule, so it must run on every save. */
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const reassigning = this.IsSaved && ASSIGNEE_FIELDS.some((name) => this.GetFieldByName(name)?.Dirty);
        if (!reassigning) return result;
        const refusal = await this.failClosed(async () => (await this.moveRefusal()) ?? (await this.reassignRefusal()));
        if (refusal) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo(SOURCE, refusal, null));
        }
        return result;
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const refusal = this.IsSaved ? await this.failClosed(() => this.deleteRefusal()) : null;
        if (refusal) return this.refuseDelete(refusal);
        return super.Delete(options);
    }

    /** The provider this assignment was loaded through, for metadata and the system user. */
    private get metadataProvider(): IMetadataProvider {
        return MetadataProviderOf(this.ProviderToUse);
    }

    /** The task this assignment was on before this change, when it changed; otherwise null. */
    private get movedFromTaskID(): string | null {
        const oldTaskID = this.GetFieldByName('TaskID')?.OldValue as string | null | undefined;
        return oldTaskID && !UUIDsEqual(oldTaskID, this.TaskID) ? oldTaskID : null;
    }

    /** Why moving this assignment onto another task must not be saved, or null (it is not moving, or may). */
    private async moveRefusal(): Promise<string | null> {
        const fromTaskID = this.movedFromTaskID;
        if (!fromTaskID) return null;
        const user = this.ContextCurrentUser;
        if (!user) return NO_USER_MOVE_REFUSAL;
        const provider = this.metadataProvider;
        const may = await MayUpdateAcrossOrganizations(
            { Entity: this.EntityInfo, User: user, Provider: provider, RunViewProvider: this.RunViewProviderToUse },
            async () => {
                const tasks = await this.readTasks([fromTaskID, this.TaskID], await SystemUserFor(provider));
                return [fromTaskID, this.TaskID].map((id) => tasks.find((t) => UUIDsEqual(t.ID, id))?.OrganizationID ?? null);
            },
        );
        return may ? null : MOVE_REFUSAL;
    }

    /** Why this reassignment must not be saved, or null. */
    private async reassignRefusal(): Promise<string | null> {
        const user = this.ContextCurrentUser;
        if (!(await this.touchesApprovalTask())) return null;
        if (!user) return NO_USER_REFUSAL;
        if (await this.assigneeIsUser(user)) return SELF_ASSIGN_REFUSAL;
        return (await this.mayReassign(user)) ? null : REASSIGN_REFUSAL;
    }

    /** Why this assignment must not be deleted, or null. */
    private async deleteRefusal(): Promise<string | null> {
        const user = this.ContextCurrentUser;
        if (!(await this.touchesApprovalTask())) return null;
        if (!user) return NO_USER_REFUSAL;
        return (await this.mayReassign(user)) ? null : REMOVE_REFUSAL;
    }

    /** Runs a check; a check that cannot be completed refuses rather than lets the write through. */
    private async failClosed(check: () => Promise<string | null>): Promise<string | null> {
        try {
            return await check();
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`TaskAssignmentEntityServer: checking assignment ${this.ID ?? '(new)'} on task ${this.TaskID} failed: ${msg}`);
            return `The assignment was not changed: whether it is an approval could not be checked (${msg}).`;
        }
    }

    /**
     * Whether the task this assignment is on, or was on before this change, is an approval task. Read as
     * the system user: a caller's row filter must not hide the task and so skip the rule.
     */
    private async touchesApprovalTask(): Promise<boolean> {
        const oldTaskID = this.GetFieldByName('TaskID')?.OldValue as string | null | undefined;
        const taskIDs = [this.TaskID, oldTaskID].filter((id): id is string => !!id);
        if (taskIDs.length === 0) return false;
        const system = await SystemUserFor(this.metadataProvider);
        const typeIDs = [...new Set((await this.readTasks(taskIDs, system)).map((t) => t.TypeID).filter((id): id is string => !!id))];
        if (typeIDs.length === 0) return false;
        const types = await new RunView(this.RunViewProviderToUse).RunView<{ IsApproval: boolean }>(
            { EntityName: TASK_TYPE_ENTITY, ExtraFilter: `ID IN (${typeIDs.map((id) => guid(id, 'TypeID')).join(', ')})`, Fields: ['IsApproval'], ResultType: 'simple', BypassCache: true },
            system,
        );
        if (!types?.Success) throw new Error(types?.ErrorMessage ?? 'the task type lookup returned no result');
        return (types.Results ?? []).some((t) => t.IsApproval === true);
    }

    /** The named tasks' type and organization, read as `readAs`. */
    private async readTasks(taskIDs: string[], readAs: UserInfo): Promise<TaskFacts[]> {
        const ids = [...new Set(taskIDs.map((id) => id.trim().toUpperCase()))];
        const tasks = await new RunView(this.RunViewProviderToUse).RunView<TaskFacts>(
            { EntityName: TASK_ENTITY, ExtraFilter: `ID IN (${ids.map((id) => guid(id, 'TaskID')).join(', ')})`, Fields: ['ID', 'TypeID', 'OrganizationID'], ResultType: 'simple', BypassCache: true },
            readAs,
        );
        if (!tasks?.Success) throw new Error(tasks?.ErrorMessage ?? 'the task lookup returned no result');
        return tasks.Results ?? [];
    }

    /** Whether the assignee is the signed-in user, as one of their People or as the user directly. */
    private async assigneeIsUser(user: UserInfo): Promise<boolean> {
        const provider = this.metadataProvider;
        const recordID = (this.AssigneeRecordID ?? '').trim();
        if (!recordID || !this.AssigneeEntityID) return false;
        const usersEntityID = provider.EntityByName(USERS_ENTITY)?.ID;
        if (usersEntityID && UUIDsEqual(usersEntityID, this.AssigneeEntityID)) return UUIDsEqual(recordID, user.ID);
        if (!isPeopleEntity(provider, this.AssigneeEntityID)) return false;
        const people = await new RunView(this.RunViewProviderToUse).RunView<{ ID: string }>(
            { EntityName: PEOPLE_ENTITY, ExtraFilter: PeopleFilterForUser(provider, user), Fields: ['ID'], ResultType: 'simple', BypassCache: true },
            user,
        );
        if (!people?.Success) throw new Error(people?.ErrorMessage ?? 'the People lookup returned no result');
        return (people.Results ?? []).some((p) => UUIDsEqual(p.ID, recordID));
    }

    /**
     * Whether the user may reassign or remove an approval assignment: anyone while `ApprovalReassignRoles`
     * is empty (the rule is off), otherwise a holder of a role it names, matched trimmed and
     * case-insensitively in code so the database collation cannot change the answer.
     */
    private async mayReassign(user: UserInfo): Promise<boolean> {
        const provider = this.metadataProvider;
        await TasksSettings.Load(provider, user);
        const allowed = TasksSettings.ApprovalReassignRoles(provider);
        if (allowed.length === 0) return true;
        const held = await this.roleNames(USER_ROLES_ENTITY, `UserID = ${guid(user.ID, 'UserID')}`, 'Role', user);
        if (allowed.some((role) => held.has(role.toLowerCase()))) return true;
        await this.logUnknownRoles(allowed, user);
        return false;
    }

    /** Logs, once per refused check, the configured role names that are not roles: they match nobody. */
    private async logUnknownRoles(allowed: string[], user: UserInfo): Promise<void> {
        const known = await this.roleNames(ROLES_ENTITY, '', 'Name', user);
        const unknown = allowed.filter((role) => !known.has(role.toLowerCase()));
        if (unknown.length > 0) {
            LogError(`TaskAssignmentEntityServer: the ApprovalReassignRoles setting names ${unknown.map((r) => `'${r}'`).join(', ')}, which ${unknown.length === 1 ? 'is not a role' : 'are not roles'}; nobody holds ${unknown.length === 1 ? 'it' : 'them'}.`);
        }
    }

    /** One name column of a role view, trimmed and lower-cased, read fresh so a role just granted counts. */
    private async roleNames(entityName: string, filter: string, field: 'Role' | 'Name', user: UserInfo): Promise<Set<string>> {
        const res = await new RunView(this.RunViewProviderToUse).RunView<Record<typeof field, string | null>>(
            { EntityName: entityName, ExtraFilter: filter, Fields: [field], ResultType: 'simple', BypassCache: true },
            user,
        );
        if (!res?.Success) throw new Error(res?.ErrorMessage ?? `the ${entityName} lookup returned no result`);
        return new Set((res.Results ?? []).map((r) => String(r[field] ?? '').trim().toLowerCase()));
    }

    /** Records a refused delete where `LatestResult.CompleteMessage` (and so the caller) reads it. */
    private refuseDelete(message: string): false {
        const result = new BaseEntityResult();
        result.Success = false;
        result.Type = 'delete';
        result.Message = message;
        result.EndedAt = new Date();
        this.RegisterResultHistoryEntry(result);
        return false;
    }
}
