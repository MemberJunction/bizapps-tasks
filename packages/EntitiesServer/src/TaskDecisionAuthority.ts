/**
 * Who may record a decision on an approval task — the pure rule (bc-aidp-next-golive#320 §3 & D13).
 *
 * The tasks app records a decision from anywhere that can save a Task Decision: the in-app approval
 * panel (which runs in the browser), the Tasks inbox, or another app's server code. Before this rule
 * nothing checked the decider, so anyone allowed to create a Task Decision could approve any task,
 * including one they asked for themselves.
 *
 * When the Tasks setting `PreventSelfApproval` is on, OR when the task's `TaskType` sets
 * `RequiresAssigneeDecision` (D13, e.g. `TIMESHEET_APPROVAL`), a decision on an approval-type task
 * (`TaskType.IsApproval`) is refused unless:
 *   1. the decision is attributed to the deciding user's own Person, or to nobody;
 *   2. the deciding user holds an ACTIVE (Pending or InProgress) assignment on the task — assigned
 *      through a Person bound to the user, or assigned as the user directly (accounting assigns its
 *      batch approver as an `MJ: Users` row), or assigned to an MJ role the user holds (a shared queue,
 *      bc-aidp-next-golive#442). A Completed assignment no longer authorises a decision;
 *   3. a named `TaskAssignmentID` is one of the decider's own active assignments; and
 *   4. the decider is not the task's creator (`Task.CreatedByPersonID`), unless they hold one of the
 *      roles the `SelfApprovalExemptRole` setting lists (comma-separated; one name still works). TaskEntityServer records the creator from the
 *      signed-in user when the caller leaves it unset, and refuses changing it once recorded, so this
 *      holds for callers that never pass a creator. A task whose creating user has no Person (a
 *      service account) still has no creator, and is nobody's own request.
 *
 * When neither `PreventSelfApproval` nor `RequiresAssigneeDecision` is set, every decision is accepted
 * as before. A non-approval task is never checked.
 *
 * Kept free of MJ so the rule is unit-tested on its own; TaskDecisionEntityServer gathers the facts.
 */

/** One assignment on the task being decided. */
export interface DecisionAssignmentFact {
    ID: string;
    AssigneeEntityID: string;
    AssigneeRecordID: string;
    /** The assignment's status; only Pending and InProgress authorise a decision. */
    Status: 'Pending' | 'InProgress' | 'Completed';
}

/** Assignment statuses that may still decide. */
export const ACTIVE_ASSIGNMENT_STATUSES: readonly DecisionAssignmentFact['Status'][] = ['Pending', 'InProgress'];

export const CROSS_ORG_DECISION_REFUSAL =
    'This approval belongs to another organization, so you cannot record a decision on it.';
export const CLOSED_TASK_DECISION_REFUSAL =
    'This approval task is already closed and cannot accept new decisions.';

/** Everything the rule needs to decide. IDs are compared case-insensitively. */
export interface TaskDecisionFacts {
    /** The Tasks `PreventSelfApproval` setting. */
    PreventSelfApproval: boolean;
    /** Whether the task's `TaskType` has `RequiresAssigneeDecision` enabled (D13). */
    RequiresAssigneeDecision?: boolean;
    /** Whether the task's type is an approval type. */
    IsApprovalTask: boolean;
    /** Current persisted status of the task being decided, if known. */
    TaskStatus?: string | null;
    /** Organization owning the task being decided, when org-scoped. */
    TaskOrganizationID?: string | null;
    /** Organizations the deciding user belongs to (checked whenever `TaskOrganizationID` is set). */
    ActorOrganizationIDs?: readonly string[];
    /** The user saving the decision. */
    DeciderUserID: string;
    /** Every Person bound to that user (the user's own People link and any People.LinkedUserID match). */
    DeciderPersonIDs: readonly string[];
    /** The decision's DecidedByPersonID, when set. */
    DecidedByPersonID: string | null;
    /** The decision's TaskAssignmentID, when set. */
    TaskAssignmentID: string | null;
    /** The task's CreatedByPersonID, when set. */
    TaskCreatedByPersonID: string | null;
    /** The task's assignments, in every status. */
    Assignments: readonly DecisionAssignmentFact[];
    /** Whether an assignment's AssigneeEntityID is People (or an IS-A subtype of it). */
    IsPeopleEntityID: (entityID: string) => boolean;
    /** The `MJ: Users` entity ID, for assignments made to a user directly. */
    UsersEntityID: string | null;
    /** The `MJ: Roles` entity ID, for assignments made to a role. */
    RolesEntityID: string | null;
    /** The MJ roles the deciding user holds. */
    DeciderRoleIDs: readonly string[];
    /** Whether the decider holds a role the `SelfApprovalExemptRole` setting lists. */
    DeciderIsExempt: boolean;
}

const same = (a: string | null | undefined, b: string | null | undefined): boolean =>
    !!a && !!b && a.trim().toLowerCase() === b.trim().toLowerCase();

/** The decider's own assignments on the task. */
export function DeciderAssignments(facts: TaskDecisionFacts): DecisionAssignmentFact[] {
    return facts.Assignments.filter((a) =>
        (facts.IsPeopleEntityID(a.AssigneeEntityID) && facts.DeciderPersonIDs.some((p) => same(p, a.AssigneeRecordID))) ||
        (same(a.AssigneeEntityID, facts.UsersEntityID) && same(a.AssigneeRecordID, facts.DeciderUserID)) ||
        (same(a.AssigneeEntityID, facts.RolesEntityID) && facts.DeciderRoleIDs.some((r) => same(r, a.AssigneeRecordID))),
    );
}

/**
 * Why the decision must not be recorded, or null when it may.
 *
 * @returns a sentence for the person deciding, or null.
 */
export function TaskDecisionRefusal(facts: TaskDecisionFacts): string | null {
    if (!facts.IsApprovalTask) return null;

    if (facts.TaskOrganizationID && !facts.ActorOrganizationIDs?.some((id) => same(id, facts.TaskOrganizationID))) {
        return CROSS_ORG_DECISION_REFUSAL;
    }

    if (facts.TaskStatus === 'Completed' || facts.TaskStatus === 'Cancelled') {
        return CLOSED_TASK_DECISION_REFUSAL;
    }

    const guardActive = facts.PreventSelfApproval || facts.RequiresAssigneeDecision === true;
    if (!guardActive) return null;

    if (facts.DecidedByPersonID && !facts.DeciderPersonIDs.some((p) => same(p, facts.DecidedByPersonID))) {
        return 'This decision names someone other than you as the person deciding. A decision can only be recorded as your own.';
    }

    const mine = DeciderAssignments(facts);
    if (mine.length === 0) {
        return 'Only a person this approval is assigned to can decide it, and it is not assigned to you.';
    }
    const completed = 'Your assignment on this approval is already completed, so it cannot take another decision.';
    const active = mine.filter((a) => ACTIVE_ASSIGNMENT_STATUSES.includes(a.Status));
    if (active.length === 0) return completed;
    if (facts.TaskAssignmentID && !active.some((a) => same(a.ID, facts.TaskAssignmentID))) {
        return mine.some((a) => same(a.ID, facts.TaskAssignmentID))
            ? completed
            : 'This decision is recorded against an assignment that is not yours. Decide on your own assignment.';
    }

    if (!facts.DeciderIsExempt && facts.DeciderPersonIDs.some((p) => same(p, facts.TaskCreatedByPersonID))) {
        return 'You asked for this approval, so someone else must decide it. Nobody may approve their own request.';
    }
    return null;
}
