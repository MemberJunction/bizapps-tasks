import { BaseEntity, ValidationResult, ValidationErrorInfo, ValidationErrorType } from "@memberjunction/core";
import { RegisterClass } from "@memberjunction/global";
import { mjBizAppsTasksTaskEntity } from "../generated/entity_subclasses.js";
import {
    ParseTaskConfigurationJson,
    SerializeTaskConfigurationJson,
    type TaskConfiguration,
} from "./TaskConfiguration.js";
import { TASK_ENTITY_NAMES } from "./TaskEntityNames.js";

/**
 * Custom entity subclass for MJ_BizApps_Tasks: Tasks.
 *
 * Supports generic measurable task tracking via inherited strongly-typed properties
 * (`BaselineValue`, `TargetValue`, `CurrentValue`, `UnitOfMeasure`, `MetricDirection`,
 * `PlanningPeriod`, `HealthStatus`, `ConfidenceScore`, `RollupWeight`, `CheckInCadence`,
 * `LastCheckInAt`, `NextCheckInDueAt`) and the `CheckIns` related-record collection
 * (`MJ_BizApps_Tasks: Task Check Ins`), as well as declarative IS-A subtype extensions
 * resolved via `TypeID.ExtensionEntity`.
 *
 * Client-safe logic ONLY: field validation and in-record status-transition
 * side-effects (StartedAt/CompletedAt/PercentComplete). Server-only side-effects
 * (activity logging, sub-task rollup) live in TaskEntityServer.
 *
 * Extends the CodeGen-generated entity (per MJ convention) so the strongly-typed
 * field accessors are inherited; registered without an explicit priority so
 * `ClassFactory` auto-increments above the generated base class's priority 1.
 */
@RegisterClass(BaseEntity, TASK_ENTITY_NAMES.Task)
export class TaskEntity extends mjBizAppsTasksTaskEntity {

    // ---------------------------------------------------------------
    // Validation
    // ---------------------------------------------------------------

    public override Validate(): ValidationResult {
        const result = super.Validate();

        this.validatePercentComplete(result);
        this.validateDueAfterStart(result);
        this.applyStatusTransitionSideEffects();

        result.Success = result.Success && result.Errors.length === 0;
        return result;
    }

    private validatePercentComplete(result: ValidationResult): void {
        const pct = this.PercentComplete as number | null;
        if (pct != null && (pct < 0 || pct > 100)) {
            result.Errors.push(new ValidationErrorInfo(
                'PercentComplete',
                'Percent complete must be between 0 and 100.',
                pct,
                ValidationErrorType.Failure,
            ));
        }
    }

    private validateDueAfterStart(result: ValidationResult): void {
        const startedAt = this.StartedAt;
        const dueAt = this.DueAt;
        if (startedAt && dueAt && dueAt <= startedAt) {
            result.Errors.push(new ValidationErrorInfo(
                'DueAt',
                'Due date must be after the start date.',
                dueAt,
                ValidationErrorType.Failure,
            ));
        }
    }

    // ---------------------------------------------------------------
    // Status transition side-effects
    // ---------------------------------------------------------------

    private applyStatusTransitionSideEffects(): void {
        const statusField = this.Fields.find(f => f.CodeName === 'Status');
        if (!statusField || !statusField.Dirty) return;

        const oldStatus = statusField.OldValue as string | null;
        const newStatus = statusField.Value as string;

        if (newStatus === 'InProgress' && !this.StartedAt) {
            this.StartedAt = new Date();
        }

        if (newStatus === 'Completed') {
            if (!this.CompletedAt) {
                this.CompletedAt = new Date();
            }
            this.PercentComplete = 100;
        }

        if (oldStatus === 'Completed' && newStatus !== 'Completed' && newStatus !== 'Cancelled') {
            this.CompletedAt = null;
        }
    }

    // ---------------------------------------------------------------
    // Structured Task.Configuration convenience accessors
    // ---------------------------------------------------------------

    /**
     * Defensively parses `this.Configuration` into a strongly-typed {@link TaskConfiguration}.
     * Never throws on null, empty, or malformed JSON; returns `{}` instead.
     */
    public GetParsedConfiguration(): TaskConfiguration {
        return ParseTaskConfigurationJson(this.Configuration);
    }

    /**
     * Serializes a strongly-typed {@link TaskConfiguration} into `this.Configuration`,
     * or clears `this.Configuration` to `null` when passed `null`.
     */
    public SetParsedConfiguration(config: TaskConfiguration | null): void {
        if (config === null) {
            this.Configuration = null;
            return;
        }
        this.Configuration = SerializeTaskConfigurationJson(config);
    }

    // NOTE: Server-only side-effects (activity logging, sub-task progress rollup)
    // are NOT here. They live in TaskEntityServer (tasks-entities-server) so they
    // run once, authoritatively, on the server — never duplicated in the browser.
    // This shared subclass keeps only client-safe logic: validation and in-record
    // field side-effects (StartedAt/CompletedAt/PercentComplete).
}
