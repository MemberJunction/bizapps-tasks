import { UUIDMap } from '@memberjunction/global';

/** An assignment as the privacy rules read it. */
export interface AssigneePrivacyRow {
    ID: string;
    RoleID: string | null;
    RoleName: string | null;
    HideAssigneeIdentity: boolean;
    AssigneeLabel: string | null;
    /** When the assignment was made; earlier assignments of a role get the lower numbers. */
    AssignedAt: Date | string | null;
}

/** What the caller is to the assignment. */
export interface AssigneePrivacyCaller {
    /** The assignment is the caller's own (their person, or their user). */
    IsCaller: boolean;
    /** The caller's own row filters let them read this assignment row. */
    CanReadRow: boolean;
}

/**
 * Who may see who an assignee is, and what everyone else sees instead (`BizAppsTasks.GetTaskAssignees`).
 *
 * An assignment whose `HideAssigneeIdentity` is set is revealed only to the assignee themselves and to a
 * caller whose own permissions let them read the assignment row (the staff of the task's organization,
 * through `Tasks Organization Manager`, or a role with unfiltered read on Task Assignments). Anyone else
 * sees its label: `AssigneeLabel`, else the role and the assignment's position among the task's
 * assignments of that role (`Reviewer 2`), else `Assignee` and its position among all of them.
 */
export class TaskAssigneePrivacy {
    /** True when the caller may see who the assignee is. */
    public static Reveals(row: Pick<AssigneePrivacyRow, 'HideAssigneeIdentity'>, caller: AssigneePrivacyCaller): boolean {
        return !row.HideAssigneeIdentity || caller.IsCaller || caller.CanReadRow;
    }

    /**
     * The label of every assignment of one task, by assignment ID: its own `AssigneeLabel`, else
     * `<Role> <n>` numbering the assignments of each role in the order they were made.
     */
    public static Labels(rows: readonly AssigneePrivacyRow[]): UUIDMap<string> {
        const labels = new UUIDMap<string>();
        const counters = new Map<string, number>();
        for (const row of [...rows].sort(TaskAssigneePrivacy.byAssignedAt)) {
            const group = (row.RoleID ?? '').toLowerCase(); // a role ID or '' (no role): a plain key, normalized

            const position = (counters.get(group) ?? 0) + 1;
            counters.set(group, position);
            const own = (row.AssigneeLabel ?? '').trim();
            labels.Set(row.ID, own.length > 0 ? own : `${(row.RoleName ?? '').trim() || 'Assignee'} ${position}`);
        }
        return labels;
    }

    private static byAssignedAt(a: AssigneePrivacyRow, b: AssigneePrivacyRow): number {
        const at = (v: Date | string | null): number => (v == null ? Number.MAX_SAFE_INTEGER : new Date(v).getTime());
        return at(a.AssignedAt) - at(b.AssignedAt) || a.ID.localeCompare(b.ID);
    }
}
