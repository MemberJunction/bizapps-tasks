/**
 * Server-side subclass of `MJ_BizApps_Tasks: Task Activities` (`TaskActivity`).
 *
 * Enforces parent-task row-level write and delete authorization so non-authorized users
 * cannot inject, alter, reparent, or delete audit activity rows on tasks they cannot access.
 * Audit entries written by `TaskEntityServer.logActivity()` participate via exact-identity
 * composite graph scoping (`EnterTaskGraphChildScope`).
 */
import {
    BaseEntity,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type EntityDeleteOptions,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsTasksTaskActivityEntity } from '@mj-biz-apps/tasks-entities';
import {
    CheckTaskChildAccess,
    RecordEntityDeleteRefusal,
} from './TaskAccessGuard.js';

export const TASK_ACTIVITY_ENTITY = 'MJ_BizApps_Tasks: Task Activities';
const SOURCE = 'TaskActivityEntityServer';

@RegisterClass(BaseEntity, TASK_ACTIVITY_ENTITY)
export class TaskActivityEntityServer extends mjBizAppsTasksTaskActivityEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const refusal = await CheckTaskChildAccess({
            Entity: this,
            ChildEntityName: TASK_ACTIVITY_ENTITY,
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
                  ChildEntityName: TASK_ACTIVITY_ENTITY,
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
