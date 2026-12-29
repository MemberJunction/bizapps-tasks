import {
    BaseRemotableOperation,
    CompositeKey,
    RemoteOperationError,
    RunView,
    WellKnownUserSource,
    type IMetadataProvider,
    type RemoteOpServerContext,
    type UserInfo,
} from '@memberjunction/core';
import { IsValidUUID, RegisterClass, UUIDSet, UUIDsEqual } from '@memberjunction/global';
import { IsPeopleEntity, ResolvePersonIDForUser } from '@mj-biz-apps/common-entities';
import { TaskAssigneePrivacy, TasksLimitsResolver, type AssigneePrivacyRow } from '@mj-biz-apps/tasks-core';
import {
    BizAppsTasksGetTaskAssigneesOperation,
    type GetTaskAssigneesInput,
    type GetTaskAssigneesOutput,
    type TaskAssigneeView,
} from '@mj-biz-apps/tasks-entities';

const TASKS_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const ASSIGNMENTS_ENTITY = 'MJ_BizApps_Tasks: Task Assignments';
const USERS_ENTITY = 'MJ: Users';

/** An assignment as the system user reads it. */
interface AssignmentRow extends AssigneePrivacyRow {
    Status: string;
    AssigneeEntityID: string;
    AssigneeRecordID: string;
}

interface IDRow {
    ID: string;
}

/**
 * Server implementation of `BizAppsTasks.GetTaskAssignees`: a task's assignees as the caller may see them.
 *
 * 1. The task is read AS THE CALLER, so a task their row filters do not admit answers NOT_FOUND exactly
 *    as a random ID.
 * 2. The task's assignments are read as the system user (every row, to number the labels), and again as
 *    the caller (IDs only): the rows the caller's own permissions admit.
 * 3. An assignment with HideAssigneeIdentity is revealed only to its assignee and to a caller who could
 *    read the row ({@link TaskAssigneePrivacy.Reveals}); everyone else gets its label and no IDs.
 */
@RegisterClass(BaseRemotableOperation, 'BizAppsTasks.GetTaskAssignees')
export class GetTaskAssigneesOperationServer extends BizAppsTasksGetTaskAssigneesOperation {
    protected override async InternalExecute(
        input: GetTaskAssigneesInput,
        provider: IMetadataProvider,
        user: UserInfo,
        _context: RemoteOpServerContext,
    ): Promise<GetTaskAssigneesOutput> {
        if (!IsValidUUID(input?.TaskID)) {
            throw new RemoteOperationError('INVALID_INPUT', 'A valid TaskID UUID is required.');
        }
        const view = RunView.FromMetadataProvider(provider);
        await this.requireReadableTask(view, input.TaskID, user);
        const system = await this.requireSystemUser(provider);
        const [rows, readable] = await Promise.all([
            this.readAssignments(view, input.TaskID, system),
            this.readableAssignmentIDs(view, input.TaskID, user),
        ]);
        const callerPersonID = await ResolvePersonIDForUser(user, provider, system);
        const assignees = await this.project(rows, readable, callerPersonID, user, provider, system);
        return { TaskID: input.TaskID, Assignees: assignees };
    }

    /**
     * The system user, whose read returns every assignment of the task. Refuses when there is none: read
     * as anyone else, the "every row" read would be the caller's own filtered rows, and a hidden assignee
     * would be missing from the answer instead of labelled.
     */
    private async requireSystemUser(provider: IMetadataProvider): Promise<UserInfo> {
        const system = await WellKnownUserSource.Instance.GetSystemUser(provider);
        if (!system) {
            throw new RemoteOperationError('SYSTEM_USER_UNAVAILABLE', 'The assignees of this task cannot be read right now.');
        }
        return system;
    }

    private async requireReadableTask(view: RunView, taskID: string, user: UserInfo): Promise<void> {
        const result = await view.RunView<IDRow>(
            { EntityName: TASKS_ENTITY, ExtraFilter: `ID = '${taskID}'`, Fields: ['ID'], MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow, ResultType: 'simple' },
            user,
        );
        if (!result.Success || (result.Results ?? []).length === 0) {
            throw new RemoteOperationError('NOT_FOUND', 'Record not found.');
        }
    }

    private async readAssignments(view: RunView, taskID: string, system: UserInfo): Promise<AssignmentRow[]> {
        const result = await view.RunView<AssignmentRow>({
            EntityName: ASSIGNMENTS_ENTITY,
            ExtraFilter: `TaskID = '${taskID}'`,
            Fields: ['ID', 'RoleID', 'Role', 'Status', 'AssigneeEntityID', 'AssigneeRecordID', 'HideAssigneeIdentity', 'AssigneeLabel', 'AssignedAt'],
            ResultType: 'simple',
        }, system);
        if (!result.Success) throw new Error(`Reading the task's assignments failed: ${result.ErrorMessage ?? 'no result'}.`);
        return (result.Results ?? []).map((r) => ({ ...r, RoleName: (r as AssignmentRow & { Role: string | null }).Role ?? null }));
    }

    /** The assignment rows the caller's own permissions admit; none when they hold no read on assignments. */
    private async readableAssignmentIDs(view: RunView, taskID: string, user: UserInfo): Promise<UUIDSet> {
        const result = await view.RunView<IDRow>({ EntityName: ASSIGNMENTS_ENTITY, ExtraFilter: `TaskID = '${taskID}'`, Fields: ['ID'], ResultType: 'simple' }, user);
        return new UUIDSet(result.Success ? (result.Results ?? []).map((r) => r.ID) : []);
    }

    /** Each assignment as the caller may see it, names read as the system user only for revealed assignees. */
    private async project(
        rows: AssignmentRow[],
        readable: UUIDSet,
        callerPersonID: string | null,
        user: UserInfo,
        provider: IMetadataProvider,
        system: UserInfo,
    ): Promise<TaskAssigneeView[]> {
        const labels = TaskAssigneePrivacy.Labels(rows);
        const usersEntityID = provider.EntityByName(USERS_ENTITY)?.ID ?? null;
        const views = rows.map((row): TaskAssigneeView => {
            const isCaller = this.isCaller(row, callerPersonID, user, usersEntityID, provider);
            const revealed = TaskAssigneePrivacy.Reveals(row, { IsCaller: isCaller, CanReadRow: readable.Has(row.ID) });
            return {
                AssignmentID: row.ID,
                RoleName: row.RoleName,
                Status: row.Status,
                DisplayName: labels.Get(row.ID) ?? 'Assignee',
                IsIdentityHidden: !revealed,
                IsCaller: isCaller,
                AssigneeEntityID: revealed ? row.AssigneeEntityID : null,
                AssigneeRecordID: revealed ? row.AssigneeRecordID : null,
            };
        });
        await this.fillNames(views, provider, system);
        return views;
    }

    private isCaller(row: AssignmentRow, callerPersonID: string | null, user: UserInfo, usersEntityID: string | null, provider: IMetadataProvider): boolean {
        if (usersEntityID != null && UUIDsEqual(row.AssigneeEntityID, usersEntityID)) return UUIDsEqual(row.AssigneeRecordID, user.ID);
        return callerPersonID != null && IsPeopleEntity(provider.EntityByID(row.AssigneeEntityID)) && UUIDsEqual(row.AssigneeRecordID, callerPersonID);
    }

    /** Replaces the label of each revealed assignee with the record's name, in one batched read. */
    private async fillNames(views: TaskAssigneeView[], provider: IMetadataProvider, system: UserInfo): Promise<void> {
        const revealed = views.filter((v) => v.AssigneeEntityID != null && v.AssigneeRecordID != null);
        const inputs = revealed
            .map((v) => ({ View: v, Entity: provider.EntityByID(v.AssigneeEntityID!) }))
            .filter((x) => x.Entity != null);
        if (inputs.length === 0) return;
        const names = await provider.GetEntityRecordNames(
            inputs.map((x) => ({ EntityName: x.Entity!.Name, CompositeKey: CompositeKey.FromURLSegment(x.Entity, x.View.AssigneeRecordID!) })),
            system,
        );
        inputs.forEach((x, i) => {
            const name = names[i]?.Success ? names[i].RecordName : null;
            if (name) x.View.DisplayName = name;
        });
    }
}
