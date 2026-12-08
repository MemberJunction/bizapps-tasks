import {
    BaseEntity,
    EntityDeleteOptions,
    EntitySaveOptions,
    LogError,
    Metadata,
    RunView,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
} from '@memberjunction/core';
import { IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { GuidLiteral, TasksLimitsResolver, UserCanManageTimeEntries } from '@mj-biz-apps/tasks-core';
import { mjBizAppsTasksTaskTimeEntryLinkEntity } from '@mj-biz-apps/tasks-entities';
import { IsSystemActor } from './ApprovalActor.js';
import { VerifyPolymorphicRecordExists } from './PolymorphicRecordValidation.js';
import { ReadPriorFieldValue, RecordEntityDeleteRefusal } from './TaskAccessGuard.js';
import { PEOPLE_ENTITY, PeopleFilterForUser } from './UserPeople.js';

export const TASK_TIME_ENTRY_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Time Entry Links';
const TASK_TIME_ENTRY_ENTITY = 'MJ_BizApps_Tasks: Task Time Entries';
const SOURCE = 'TaskTimeEntryLinkEntityServer';

/**
 * Server-side subclass of {@link mjBizAppsTasksTaskTimeEntryLinkEntity}.
 *
 * Verifies that the target polymorphic `(EntityID, RecordID)` record exists when
 * a link is created or updated (§5.10). Once saved, the linked `TaskTimeEntry` is
 * protected from edit or deletion by Rule R8 until this link is removed.
 */
@RegisterClass(BaseEntity, TASK_TIME_ENTRY_LINK_ENTITY)
export class TaskTimeEntryLinkEntityServer extends mjBizAppsTasksTaskTimeEntryLinkEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const parentRefusal = await this.checkParentTimeEntryAccess(this.IsSaved ? 'update' : 'create');
        if (parentRefusal) {
            this.LatestResult.Success = false;
            this.LatestResult.Errors.push(new ValidationErrorInfo(
                'TaskTimeEntryID',
                parentRefusal,
                this.TaskTimeEntryID,
                ValidationErrorType.Failure,
            ));
            return false;
        }
        const refusal = await this.checkTargetRecord();
        if (refusal) {
            this.LatestResult.Success = false;
            this.LatestResult.Errors.push(new ValidationErrorInfo(
                'RecordID',
                refusal,
                this.RecordID,
                ValidationErrorType.Failure,
            ));
            return false;
        }
        return super.Save(options);
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const refusal = this.IsSaved ? await this.checkParentTimeEntryAccess('delete') : null;
        if (refusal) {
            return RecordEntityDeleteRefusal(this, `${SOURCE}.Delete`, refusal);
        }
        return super.Delete(options);
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const parentRefusal = await this.checkParentTimeEntryAccess(this.IsSaved ? 'update' : 'create');
        if (parentRefusal) {
            result.Errors.push(new ValidationErrorInfo(
                'TaskTimeEntryID',
                parentRefusal,
                this.TaskTimeEntryID,
                ValidationErrorType.Failure,
            ));
            result.Success = false;
            return result;
        }
        const refusal = await this.checkTargetRecord();
        if (refusal) {
            result.Errors.push(new ValidationErrorInfo(
                'RecordID',
                refusal,
                this.RecordID,
                ValidationErrorType.Failure,
            ));
            result.Success = false;
        }
        return result;
    }

    /**
     * Verifies that the caller can access and owns the parent `TaskTimeEntry` (or holds
     * `Manage Time Entries` / is System) across both the current and authoritative DB
     * `TaskTimeEntryID` values so an unauthorized caller cannot lock or tamper with another
     * user's time entry under Rule R8.
     */
    private async checkParentTimeEntryAccess(operation: 'create' | 'update' | 'delete'): Promise<string | null> {
        const user = this.ContextCurrentUser;
        if (IsSystemActor(user)) {
            return null;
        }
        if (!user) {
            return `Cannot ${operation} a time entry link without a signed-in user context.`;
        }
        try {
            const entryIds: string[] = [];
            if (operation === 'update' || operation === 'delete') {
                const dbEntryId = await this.loadAuthoritativeTimeEntryId(user);
                if (!dbEntryId) {
                    return 'The time entry link was not found, or you do not have access to it.';
                }
                entryIds.push(dbEntryId);
            }
            if (!this.TaskTimeEntryID || !IsValidUUID(this.TaskTimeEntryID)) {
                return `Cannot ${operation} a time entry link: a valid TaskTimeEntryID is required.`;
            }
            entryIds.push(this.TaskTimeEntryID);
            const priorId = operation === 'update' ? ReadPriorFieldValue(this, 'TaskTimeEntryID') : null;
            if (priorId && !UUIDsEqual(priorId, this.TaskTimeEntryID)) {
                entryIds.push(priorId);
            }

            const uniqueIds = [...new Set(entryIds.map((id) => id.trim()))];
            const rv = new RunView(this.RunViewProviderToUse);
            const entryRes = await rv.RunView<{ ID: string; PersonID: string | null }>(
                {
                    EntityName: TASK_TIME_ENTRY_ENTITY,
                    ExtraFilter: `ID IN (${uniqueIds.map((id) => GuidLiteral(id, 'TaskTimeEntryID')).join(', ')})`,
                    Fields: ['ID', 'PersonID'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            );
            if (!entryRes?.Success) {
                throw new Error(entryRes?.ErrorMessage ?? 'parent time entry lookup failed');
            }
            const rows = entryRes.Results ?? [];
            for (const id of uniqueIds) {
                if (!rows.some((r) => UUIDsEqual(r.ID, id))) {
                    return 'The parent time entry was not found, or you do not have access to it.';
                }
            }

            const provider = Metadata.Provider;
            if (UserCanManageTimeEntries(user, provider)) {
                return null;
            }

            const peopleRes = await rv.RunView<{ ID: string }>(
                {
                    EntityName: PEOPLE_ENTITY,
                    ExtraFilter: PeopleFilterForUser(provider, user),
                    Fields: ['ID'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            );
            if (!peopleRes?.Success) {
                throw new Error(peopleRes?.ErrorMessage ?? 'people lookup failed');
            }
            const callerPersonIds = (peopleRes.Results ?? []).map((p) => p.ID);
            for (const row of rows) {
                if (!row.PersonID || !callerPersonIds.some((pid) => UUIDsEqual(pid, row.PersonID))) {
                    return 'Only the time entry owner or a time-entry manager can modify links on this time entry.';
                }
            }
            return null;
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`${SOURCE}: parent time entry access check failed: ${msg}`);
            return `Cannot ${operation} time entry link: parent time entry access could not be verified (${msg}).`;
        }
    }

    private async loadAuthoritativeTimeEntryId(user: NonNullable<TaskTimeEntryLinkEntityServer['ContextCurrentUser']>): Promise<string | null> {
        const id = this.ID?.trim();
        if (!id || !IsValidUUID(id)) {
            return null;
        }
        const res = await new RunView(this.RunViewProviderToUse).RunView<{ ID: string; TaskTimeEntryID: string | null }>(
            {
                EntityName: TASK_TIME_ENTRY_LINK_ENTITY,
                ExtraFilter: `ID = ${GuidLiteral(id, 'ID')}`,
                Fields: ['ID', 'TaskTimeEntryID'],
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        );
        if (!res?.Success) {
            throw new Error(res?.ErrorMessage ?? 'time entry link lookup failed');
        }
        return res.Results?.[0]?.TaskTimeEntryID ?? null;
    }

    private async checkTargetRecord(): Promise<string | null> {
        const user = this.ContextCurrentUser;
        if (!user) {
            return 'Cannot save a time entry link without a signed-in user context.';
        }

        try {
            const targetCheck = await VerifyPolymorphicRecordExists(
                Metadata.Provider,
                this.RunViewProviderToUse,
                this.EntityID,
                this.RecordID,
                user,
            );
            if (!targetCheck.Exists) {
                return targetCheck.ErrorMessage ?? 'The linked record was not found.';
            }
            return null;
        } catch (err: unknown) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`TaskTimeEntryLinkEntityServer: target check failed: ${msg}`);
            return `Time entry link check failed: ${msg}`;
        }
    }
}
