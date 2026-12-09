import { describe, it, expect } from 'vitest';
import { TaskAssigneePrivacy, type AssigneePrivacyRow } from '../task-assignee-privacy.js';

const REVIEWER = 'R0000000-0000-4000-8000-000000000001';
const OWNER = 'R0000000-0000-4000-8000-000000000002';

function row(id: string, roleID: string | null, roleName: string | null, at: string, label: string | null = null, hidden = true): AssigneePrivacyRow {
    return { ID: id, RoleID: roleID, RoleName: roleName, HideAssigneeIdentity: hidden, AssigneeLabel: label, AssignedAt: at };
}

describe('TaskAssigneePrivacy', () => {
    it('reveals a visible assignee to anyone', () => {
        expect(TaskAssigneePrivacy.Reveals({ HideAssigneeIdentity: false }, { IsCaller: false, CanReadRow: false })).toBe(true);
    });

    it('reveals a hidden assignee only to themselves or a caller who may read the row', () => {
        expect(TaskAssigneePrivacy.Reveals({ HideAssigneeIdentity: true }, { IsCaller: false, CanReadRow: false })).toBe(false);
        expect(TaskAssigneePrivacy.Reveals({ HideAssigneeIdentity: true }, { IsCaller: true, CanReadRow: false })).toBe(true);
        expect(TaskAssigneePrivacy.Reveals({ HideAssigneeIdentity: true }, { IsCaller: false, CanReadRow: true })).toBe(true);
    });

    it('numbers the assignments of each role in the order they were made', () => {
        const labels = TaskAssigneePrivacy.Labels([
            row('A0000000-0000-4000-8000-000000000003', REVIEWER, 'Reviewer', '2026-11-03T00:00:00Z'),
            row('A0000000-0000-4000-8000-000000000001', REVIEWER, 'Reviewer', '2026-11-01T00:00:00Z'),
            row('A0000000-0000-4000-8000-000000000002', OWNER, 'Owner', '2026-11-02T00:00:00Z'),
        ]);
        expect(labels.Get('a0000000-0000-4000-8000-000000000001')).toBe('Reviewer 1');
        expect(labels.Get('A0000000-0000-4000-8000-000000000003')).toBe('Reviewer 2');
        expect(labels.Get('A0000000-0000-4000-8000-000000000002')).toBe('Owner 1');
    });

    it('prefers the assignment\'s own label, and says Assignee when there is no role', () => {
        const labels = TaskAssigneePrivacy.Labels([
            row('A0000000-0000-4000-8000-000000000001', REVIEWER, 'Reviewer', '2026-11-01T00:00:00Z', '  Peer reviewer B '),
            row('A0000000-0000-4000-8000-000000000002', null, null, '2026-11-02T00:00:00Z'),
        ]);
        expect(labels.Get('A0000000-0000-4000-8000-000000000001')).toBe('Peer reviewer B');
        expect(labels.Get('A0000000-0000-4000-8000-000000000002')).toBe('Assignee 1');
    });
});
