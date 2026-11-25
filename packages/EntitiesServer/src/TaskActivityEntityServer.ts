/**
 * Server-side subclass of Task Activity — records who wrote an activity, for row-filtered callers.
 *
 * Tasks Assignee may create activities on the tasks assigned to them; its create filter checks only the
 * task. Comments and check-ins pin their author to the caller in their filters, but an activity's
 * PersonID was whatever the caller sent, so an assignee could write an activity as anyone, including a
 * hidden assignee (whose activities the scoped read filters then hide from everyone else). So, for a
 * caller whose create (or update) grant on Task Activities is row-filtered:
 *   - a new activity with no PersonID is stamped with the caller's Person (none when they have none);
 *   - a PersonID that is not one of the caller's People is refused, on create and on update.
 * A caller with an unfiltered grant (an administrator, the system user, server code writing on someone's
 * behalf) is not checked, as before. The caller's People are read as the system user, because these roles
 * hold no read on People. A check that cannot be completed refuses the save.
 *
 * CONNECTS TO:
 *   READS: MJ_BizApps_Common: People (as the system user)
 */
import {
    BaseEntity,
    BaseEntityResult,
    EntityPermissionType,
    LogError,
    type EntitySaveOptions,
} from '@memberjunction/core';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { mjBizAppsTasksTaskActivityEntity } from '@mj-biz-apps/tasks-entities';
import { MetadataProviderOf, SystemUserFor } from './OrganizationScope.js';
import { PeopleForUser } from './UserPeople.js';

export const TASK_ACTIVITY_ENTITY = 'MJ_BizApps_Tasks: Task Activities';
export const ACTIVITY_AUTHOR_REFUSAL = 'You can record a task activity only as yourself.';

@RegisterClass(BaseEntity, TASK_ACTIVITY_ENTITY)
export class TaskActivityEntityServer extends mjBizAppsTasksTaskActivityEntity {
    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const refusal = await this.authorPreSave();
        if (refusal) return this.refuseSave(refusal);
        return super.Save(options);
    }

    /** Stamps or checks the activity's author for a row-filtered caller; returns why the save must stop, or null. */
    private async authorPreSave(): Promise<string | null> {
        const user = this.ContextCurrentUser;
        if (!user) return null;
        const isNew = !this.IsSaved;
        if (!isNew && !this.GetFieldByName('PersonID')?.Dirty) return null;
        const type = isNew ? EntityPermissionType.Create : EntityPermissionType.Update;
        if (this.EntityInfo.UserExemptFromRowLevelSecurity(user, type)) return null;
        try {
            const provider = MetadataProviderOf(this.ProviderToUse);
            const people = await PeopleForUser(provider, this.RunViewProviderToUse, user, await SystemUserFor(provider));
            if (this.PersonID) return people.some((id) => UUIDsEqual(id, this.PersonID)) ? null : ACTIVITY_AUTHOR_REFUSAL;
            if (isNew) {
                this.PersonID = people[0] ?? null;
                return null;
            }
            return people.length > 0 ? ACTIVITY_AUTHOR_REFUSAL : null;
        } catch (e: unknown) {
            const msg = e instanceof Error ? e.message : String(e);
            LogError(`TaskActivityEntityServer: recording the author of an activity on task ${this.TaskID} failed: ${msg}`);
            return `The activity was not saved: its author could not be recorded (${msg}).`;
        }
    }

    /** Records a refused save where `LatestResult.CompleteMessage` (and so the caller) reads it. */
    private refuseSave(message: string): false {
        const result = new BaseEntityResult();
        result.Success = false;
        result.Type = this.IsSaved ? 'update' : 'create';
        result.Message = message;
        result.EndedAt = new Date();
        this.RegisterResultHistoryEntry(result);
        return false;
    }
}

