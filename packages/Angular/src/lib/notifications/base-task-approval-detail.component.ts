/**
 * Pluggable Angular detail component base class rendered inside
 * {@link TaskApprovalNotificationCardComponent}.
 *
 * Downstream BizApps register a custom Angular detail view keyed by either the
 * linked `EntityName` (highest precedence, e.g. `'MJ_BizApps_Accounting: Journal Entry Batches'`)
 * or `TaskTypeCode` (e.g. `'TIMESHEET_APPROVAL'`):
 *
 * ```ts
 * @RegisterClass(BaseTaskApprovalDetailComponent, 'MJ_BizApps_Accounting: Journal Entry Batches')
 * @Component({ standalone: true, ... })
 * export class JournalEntryBatchApprovalDetailComponent extends BaseTaskApprovalDetailComponent {}
 * ```
 *
 * When no `BaseTaskApprovalDetailComponent` is registered for the linked entity or task type,
 * {@link ResolveTaskApprovalDetailComponent} also checks {@link BaseApprovalSubjectPanel}
 * registrations (such as `TimesheetPartApprovalPanelComponent`) so existing approval panels
 * work inside Unified Inbox automatically.
 */
import { Directive, EventEmitter, Input, Output, type Type } from '@angular/core';
import { MJGlobal, StampClassName } from '@memberjunction/global';
import type {
    TaskApprovalDetailContext,
    TaskApprovalDetailSummary,
    TaskApprovalNavigationIntent,
} from '@mj-biz-apps/tasks-core';
import { BaseApprovalSubjectPanel } from '../components/approval-decision-panel/base-approval-subject-panel';

/** Canonical unminified base class name used by `MJGlobal.Instance.ClassFactory`. */
export const TASK_APPROVAL_DETAIL_COMPONENT_BASE_CLASS = 'BaseTaskApprovalDetailComponent';

/**
 * Abstract Angular base class for pluggable custom UX inside `TaskApprovalNotificationCardComponent`.
 */
@Directive()
export abstract class BaseTaskApprovalDetailComponent {
    private _taskID: string | null = null;
    private _linkedEntityName: string | null = null;
    private _linkedRecordID: string | null = null;
    private _taskTypeCode: string | null = null;
    private _context: TaskApprovalDetailContext | null = null;
    private _summary: TaskApprovalDetailSummary | null = null;

    @Input()
    public get TaskID(): string | null {
        return this._taskID;
    }
    public set TaskID(value: string | null) {
        if (value !== this._taskID) {
            this._taskID = value;
            this.onDetailInputsChanged();
        }
    }

    @Input()
    public get LinkedEntityName(): string | null {
        return this._linkedEntityName;
    }
    public set LinkedEntityName(value: string | null) {
        if (value !== this._linkedEntityName) {
            this._linkedEntityName = value;
            this.onDetailInputsChanged();
        }
    }

    @Input()
    public get LinkedRecordID(): string | null {
        return this._linkedRecordID;
    }
    public set LinkedRecordID(value: string | null) {
        if (value !== this._linkedRecordID) {
            this._linkedRecordID = value;
            this.onDetailInputsChanged();
        }
    }

    @Input()
    public get TaskTypeCode(): string | null {
        return this._taskTypeCode;
    }
    public set TaskTypeCode(value: string | null) {
        if (value !== this._taskTypeCode) {
            this._taskTypeCode = value;
            this.onDetailInputsChanged();
        }
    }

    @Input()
    public get Context(): TaskApprovalDetailContext | null {
        return this._context;
    }
    public set Context(value: TaskApprovalDetailContext | null) {
        if (value !== this._context) {
            this._context = value;
            this.onDetailInputsChanged();
        }
    }

    @Input()
    public get Summary(): TaskApprovalDetailSummary | null {
        return this._summary;
    }
    public set Summary(value: TaskApprovalDetailSummary | null) {
        if (value !== this._summary) {
            this._summary = value;
            this.onDetailInputsChanged();
        }
    }

    /** Declarative navigation intent bubbled up to Unified Inbox (never calls Router directly). */
    @Output()
    public Navigate = new EventEmitter<TaskApprovalNavigationIntent>();

    /** Subclasses may override to reload live data when approval inputs change. */
    protected onDetailInputsChanged(): void {
        // Optional subclass hook.
    }
}
StampClassName(BaseTaskApprovalDetailComponent, TASK_APPROVAL_DETAIL_COMPONENT_BASE_CLASS);

/** Resolution result distinguishing native detail components from legacy subject panels. */
export type ResolvedTaskApprovalDetailComponent =
    | { Kind: 'detail'; ComponentType: Type<BaseTaskApprovalDetailComponent>; MatchedKey: string }
    | { Kind: 'subjectPanel'; ComponentType: Type<BaseApprovalSubjectPanel>; MatchedKey: string };

/**
 * Resolves a registered Angular detail component from `MJGlobal.Instance.ClassFactory`.
 *
 * Precedence:
 * 1. `BaseTaskApprovalDetailComponent` keyed by `linkedEntityName`
 * 2. `BaseTaskApprovalDetailComponent` keyed by any secondary `alternateEntityNames`
 * 3. `BaseTaskApprovalDetailComponent` keyed by `taskTypeCode`
 * 4. `BaseApprovalSubjectPanel` keyed by `linkedEntityName` (or `alternateEntityNames`)
 */
export function ResolveTaskApprovalDetailComponent(
    linkedEntityName: string | null | undefined,
    taskTypeCode?: string | null | undefined,
    alternateEntityNames?: readonly string[],
): ResolvedTaskApprovalDetailComponent | null {
    const entityKeys = [linkedEntityName, ...(alternateEntityNames ?? [])]
        .map((k) => (typeof k === 'string' ? k.trim() : ''))
        .filter(Boolean);

    for (const key of entityKeys) {
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseTaskApprovalDetailComponent, key);
        if (reg?.SubClass && reg.SubClass !== BaseTaskApprovalDetailComponent) {
            return {
                Kind: 'detail',
                ComponentType: reg.SubClass as Type<BaseTaskApprovalDetailComponent>,
                MatchedKey: key,
            };
        }
    }

    const cleanTypeCode = typeof taskTypeCode === 'string' ? taskTypeCode.trim() : '';
    if (cleanTypeCode) {
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseTaskApprovalDetailComponent,
            cleanTypeCode,
        );
        if (reg?.SubClass && reg.SubClass !== BaseTaskApprovalDetailComponent) {
            return {
                Kind: 'detail',
                ComponentType: reg.SubClass as Type<BaseTaskApprovalDetailComponent>,
                MatchedKey: cleanTypeCode,
            };
        }
    }

    for (const key of entityKeys) {
        const subjectReg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseApprovalSubjectPanel, key);
        if (subjectReg?.SubClass && subjectReg.SubClass !== BaseApprovalSubjectPanel) {
            return {
                Kind: 'subjectPanel',
                ComponentType: subjectReg.SubClass as Type<BaseApprovalSubjectPanel>,
                MatchedKey: key,
            };
        }
    }

    return null;
}
