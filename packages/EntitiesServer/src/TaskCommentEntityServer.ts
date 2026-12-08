/**
 * Server-side subclass of `MJ_BizApps_Tasks: Task Comments` (`TaskComment`).
 *
 * Enforces parent-task row-level write and delete authorization:
 * - Creating, updating, or deleting a comment requires read access to its parent `Task`
 *   under `MJ_BizApps_Tasks: Tasks` RLS (administrators/owners and system actors proceed normally).
 * - Updating or deleting an existing comment checks the authoritative database `TaskID` as well as
 *   any changed `TaskID`, preventing blind cross-user writes, reparenting onto/off inaccessible
 *   tasks, and spoofed `OldValues___` payloads.
 * - Reply threads (`ParentID`) must reference a readable parent comment belonging to the same `TaskID`,
 *   preventing cross-task comment thread hijacking.
 */
import {
    BaseEntity,
    LogError,
    RunView,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type EntityDeleteOptions,
} from '@memberjunction/core';
import { IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { GuidLiteral, TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import { mjBizAppsTasksTaskCommentEntity } from '@mj-biz-apps/tasks-entities';
import { IsSystemActor } from './ApprovalActor.js';
import {
    CheckTaskChildAccess,
    RecordEntityDeleteRefusal,
} from './TaskAccessGuard.js';

export const TASK_COMMENT_ENTITY = 'MJ_BizApps_Tasks: Task Comments';
const SOURCE = 'TaskCommentEntityServer';

@RegisterClass(BaseEntity, TASK_COMMENT_ENTITY)
export class TaskCommentEntityServer extends mjBizAppsTasksTaskCommentEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const op = this.IsSaved ? 'update' : 'create';
        const taskRefusal = await CheckTaskChildAccess({
            Entity: this,
            ChildEntityName: TASK_COMMENT_ENTITY,
            Operation: op,
            Source: `${SOURCE}.ValidateAsync`,
        });
        if (taskRefusal) {
            this.addValidationError(result, 'TaskID', taskRefusal);
            return result;
        }

        const parentCommentRefusal = await this.checkParentCommentIntegrity();
        if (parentCommentRefusal) {
            this.addValidationError(result, 'ParentID', parentCommentRefusal);
        }
        return result;
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const refusal = this.IsSaved
            ? await CheckTaskChildAccess({
                  Entity: this,
                  ChildEntityName: TASK_COMMENT_ENTITY,
                  Operation: 'delete',
                  Source: `${SOURCE}.Delete`,
              })
            : null;
        if (refusal) {
            return RecordEntityDeleteRefusal(this, `${SOURCE}.Delete`, refusal);
        }
        return super.Delete(options);
    }

    /**
     * When `ParentID` is set (reply to another comment), verifies the parent comment exists,
     * is readable by the caller, and belongs to the exact same `TaskID`.
     */
    private async checkParentCommentIntegrity(): Promise<string | null> {
        const parentId = this.ParentID?.trim();
        if (!parentId) {
            return null;
        }
        const user = this.ContextCurrentUser;
        if (IsSystemActor(user)) {
            return null;
        }
        if (!user) {
            return 'Cannot reply to a comment without a signed-in user context.';
        }
        if (!IsValidUUID(parentId)) {
            return `Parent comment ID '${parentId}' is not a valid ID.`;
        }
        if (this.ID && UUIDsEqual(parentId, this.ID)) {
            return 'A comment cannot reply to itself.';
        }

        try {
            const res = await new RunView(this.RunViewProviderToUse).RunView<{ ID: string; TaskID: string }>(
                {
                    EntityName: TASK_COMMENT_ENTITY,
                    ExtraFilter: `ID = ${GuidLiteral(parentId, 'ParentID')}`,
                    Fields: ['ID', 'TaskID'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            );
            if (!res?.Success) {
                throw new Error(res?.ErrorMessage ?? 'parent comment lookup returned no result');
            }
            const parent = res.Results?.[0];
            if (!parent) {
                return 'The parent comment was not found, or you do not have access to it.';
            }
            if (!this.TaskID || !UUIDsEqual(parent.TaskID, this.TaskID)) {
                return 'A reply comment must belong to the same task as its parent comment.';
            }
            return null;
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`${SOURCE}: parent comment check failed for ${parentId}: ${msg}`);
            return `Cannot save comment reply: parent comment could not be verified (${msg}).`;
        }
    }

    private addValidationError(result: ValidationResult, field: string, message: string): void {
        result.Success = false;
        result.Errors.push(new ValidationErrorInfo(field, message, null, ValidationErrorType.Failure));
    }
}
