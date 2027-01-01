/**
 * Server-side subclass of `MJ_BizApps_Tasks: Task Tag Links` (`TaskTagLink`).
 *
 * Enforces parent-task row-level write and delete authorization so non-authorized users
 * cannot attach, reparent, or remove tags on tasks they cannot access.
 */
import {
    BaseEntity,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type EntityDeleteOptions,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsTasksTaskTagLinkEntity } from '@mj-biz-apps/tasks-entities';
import {
    CheckTaskChildAccess,
    RecordEntityDeleteRefusal,
} from './TaskAccessGuard.js';

export const TASK_TAG_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Tag Links';
const SOURCE = 'TaskTagLinkEntityServer';

@RegisterClass(BaseEntity, TASK_TAG_LINK_ENTITY)
export class TaskTagLinkEntityServer extends mjBizAppsTasksTaskTagLinkEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const refusal = await CheckTaskChildAccess({
            Entity: this,
            ChildEntityName: TASK_TAG_LINK_ENTITY,
            Operation: this.IsSaved ? 'update' : 'create',
            Source: `${SOURCE}.ValidateAsync`,
        });
        if (refusal) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('TaskID', refusal, null, ValidationErrorType.Failure));
        }
        return result;
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const refusal = this.IsSaved
            ? await CheckTaskChildAccess({
                  Entity: this,
                  ChildEntityName: TASK_TAG_LINK_ENTITY,
                  Operation: 'delete',
                  Source: `${SOURCE}.Delete`,
              })
            : null;
        if (refusal) {
            return RecordEntityDeleteRefusal(this, `${SOURCE}.Delete`, refusal);
        }
        return super.Delete(options);
    }
}
