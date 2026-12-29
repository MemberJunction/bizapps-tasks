/**
 * Server-side subclass of `MJ_BizApps_Tasks: Task Dependencies` (`TaskDependency`).
 *
 * Extends the shared {@link TaskDependencyEntity} (preserving self-reference and circular
 * dependency checks) and enforces row-level write and delete authorization across BOTH
 * `TaskID` and `DependsOnTaskID` so non-authorized users cannot create, alter, reparent, or
 * delete dependency edges touching inaccessible tasks.
 */
import {
    BaseEntity,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type EntityDeleteOptions,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { TaskDependencyEntity } from '@mj-biz-apps/tasks-entities';
import {
    CheckTaskChildAccess,
    RecordEntityDeleteRefusal,
} from './TaskAccessGuard.js';

export const TASK_DEPENDENCY_ENTITY = 'MJ_BizApps_Tasks: Task Dependencies';
const DEPENDENCY_TASK_ID_FIELDS = ['TaskID', 'DependsOnTaskID'] as const;
const SOURCE = 'TaskDependencyEntityServer';

@RegisterClass(BaseEntity, TASK_DEPENDENCY_ENTITY)
export class TaskDependencyEntityServer extends TaskDependencyEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        // Check parent-task access BEFORE running the shared cycle walk so callers cannot
        // probe dependency graphs of tasks they are not allowed to see.
        const refusal = await CheckTaskChildAccess({
            Entity: this,
            ChildEntityName: TASK_DEPENDENCY_ENTITY,
            TaskIdFields: DEPENDENCY_TASK_ID_FIELDS,
            Operation: this.IsSaved ? 'update' : 'create',
            Source: `${SOURCE}.ValidateAsync`,
        });
        if (refusal) {
            const result = new ValidationResult();
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('TaskID', refusal, null, ValidationErrorType.Failure));
            return result;
        }
        return super.ValidateAsync();
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const refusal = this.IsSaved
            ? await CheckTaskChildAccess({
                  Entity: this,
                  ChildEntityName: TASK_DEPENDENCY_ENTITY,
                  TaskIdFields: DEPENDENCY_TASK_ID_FIELDS,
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
