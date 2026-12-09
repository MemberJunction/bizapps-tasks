/**
 * Output for `BizAppsTasks.GetTaskAssignees`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TaskAssigneeView {
    /** The assignment. */
    AssignmentID: string;
    /** The assignment's task role name (for example Reviewer), or null. */
    RoleName: string | null;
    Status: string;
    /** What to show for the assignee: the person's name, or the label when the caller may not know who it is. */
    DisplayName: string;
    /** True when DisplayName is a label standing in for a hidden assignee. */
    IsIdentityHidden: boolean;
    /** True when this is the caller's own assignment. */
    IsCaller: boolean;
    /** The assignee's entity and record; null when the identity is hidden from the caller. */
    AssigneeEntityID: string | null;
    AssigneeRecordID: string | null;
}

export interface GetTaskAssigneesOutput {
    TaskID: string;
    Assignees: TaskAssigneeView[];
}
