import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, IRunViewProvider, RunViewParams, UserInfo } from '@memberjunction/core';
import {
    AssignedToFilter,
    BuildTaskAssignmentPredicate,
    BuildTaskIDsInFilter,
    ChunkTaskIDs,
    CurrentUserRoleIDs,
    LoadAssignedTaskIDs,
    LoadMyWorkTaskIDs,
    RoleAssigneeName,
    TASK_ASSIGNMENTS_ENTITY,
    TASKS_ENTITY_NAME,
} from '../role-assignees';

const ROLES_ENTITY_ID = 'A0000000-0000-0000-0000-000000000003';
const PEOPLE_ENTITY_ID = 'A0000000-0000-0000-0000-000000000001';
const FINANCE = 'D0000000-0000-0000-0000-00000000000A';

const provider = {
    EntityByName: (name: string) => (name === 'MJ: Roles' ? { ID: ROLES_ENTITY_ID } : undefined),
    Roles: [{ ID: FINANCE, Name: 'Finance' }],
} as unknown as IMetadataProvider;

describe('BuildTaskAssignmentPredicate', () => {
    it('builds direct entity-field predicate without raw vwTaskAssignments subqueries', () => {
        const pred = BuildTaskAssignmentPredicate('person-1', [FINANCE], provider);
        expect(pred).toBe(
            `AssigneeRecordID = 'person-1' OR ` +
                `(AssigneeEntityID = '${ROLES_ENTITY_ID}' AND AssigneeRecordID IN ('${FINANCE}','${FINANCE.toLowerCase()}'))`,
        );
        expect(pred).not.toContain('vwTaskAssignments');
        expect(pred).not.toContain('SELECT');
    });
});

describe('LoadAssignedTaskIDs', () => {
    it('queries MJ_BizApps_Tasks: Task Assignments via provider RunView and deduplicates TaskIDs case-insensitively', async () => {
        const runViewSpy = vi.fn().mockResolvedValue({
            Success: true,
            Results: [
                { TaskID: 'T1-UPPER' },
                { TaskID: 't1-upper' },
                { TaskID: 'T2-SECOND' },
                { TaskID: '' },
            ],
        });
        const mockProvider = {
            EntityByName: (name: string) => (name === 'MJ: Roles' ? { ID: ROLES_ENTITY_ID } : undefined),
            RunView: runViewSpy,
            RunViews: vi.fn(),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadAssignedTaskIDs('person-1', [FINANCE], mockProvider, true);

        expect(res).toEqual({ Success: true, TaskIDs: ['T1-UPPER', 'T2-SECOND'] });
        expect(runViewSpy).toHaveBeenCalledTimes(1);
        const calledParams = runViewSpy.mock.calls[0][0] as RunViewParams;
        expect(calledParams.EntityName).toBe(TASK_ASSIGNMENTS_ENTITY);
        expect(calledParams.Fields).toEqual(['TaskID']);
        expect(calledParams.ResultType).toBe('simple');
        expect(calledParams.ExtraFilter).toContain(`AssigneeRecordID = 'person-1'`);
        expect(calledParams.ExtraFilter).toContain(`AssigneeEntityID = '${ROLES_ENTITY_ID}'`);
        expect(calledParams.ExtraFilter).not.toContain('vwTaskAssignments');
    });

    it('returns empty TaskIDs with zero queries when personID is empty', async () => {
        const runViewSpy = vi.fn();
        const mockProvider = {
            EntityByName: () => undefined,
            RunView: runViewSpy,
            RunViews: vi.fn(),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadAssignedTaskIDs('', [FINANCE], mockProvider);
        expect(res).toEqual({ Success: true, TaskIDs: [] });
        expect(runViewSpy).not.toHaveBeenCalled();
    });

    it('surfaces server errors cleanly instead of masking them as empty', async () => {
        const runViewSpy = vi.fn().mockResolvedValue({
            Success: false,
            ErrorMessage: 'Permission denied on Task Assignments',
            Results: [],
        });
        const mockProvider = {
            EntityByName: () => undefined,
            RunView: runViewSpy,
            RunViews: vi.fn(),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadAssignedTaskIDs('person-1', [], mockProvider);
        expect(res).toEqual({
            Success: false,
            TaskIDs: [],
            ErrorMessage: 'Permission denied on Task Assignments',
        });
    });
});

describe('LoadMyWorkTaskIDs', () => {
    it('includes unassigned self-created tasks even when Task Assignments returns 0 rows', async () => {
        const personId = '11111111-1111-4111-8111-111111111111';
        const createdTaskA = 'AAAA0001-0000-4000-8000-000000000001';
        const createdTaskB = 'AAAA0002-0000-4000-8000-000000000002';

        const runViewSpy = vi.fn().mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === TASK_ASSIGNMENTS_ENTITY) {
                return { Success: true, Results: [] };
            }
            if (params.EntityName === TASKS_ENTITY_NAME) {
                expect(params.ExtraFilter).toContain(`CreatedByPersonID = '${personId}'`);
                expect(params.ExtraFilter).toContain(`Status <> 'Cancelled'`);
                return {
                    Success: true,
                    Results: [{ ID: createdTaskA }, { ID: createdTaskB }],
                };
            }
            return { Success: true, Results: [] };
        });

        const mockProvider = {
            EntityByName: (name: string) => (name === 'MJ: Roles' ? { ID: ROLES_ENTITY_ID } : undefined),
            RunView: runViewSpy,
            RunViews: (batch: RunViewParams[]) => Promise.all(batch.map((p) => runViewSpy(p))),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadMyWorkTaskIDs(personId, [], mockProvider, true);

        expect(res).toEqual({
            Success: true,
            TaskIDs: [createdTaskA, createdTaskB],
        });
        for (const [call] of runViewSpy.mock.calls) {
            expect((call as RunViewParams).ExtraFilter).not.toContain('vwTaskAssignments');
        }
    });

    it('excludes self-created tasks that are explicitly delegated to someone else while keeping assigned tasks deduplicated', async () => {
        const personId = '11111111-1111-4111-8111-111111111111';
        const assignedAndCreated = 'AAAA0001-0000-4000-8000-000000000001';
        const assignedOnly = 'AAAA0002-0000-4000-8000-000000000002';
        const createdUnassigned = 'AAAA0003-0000-4000-8000-000000000003';
        const createdDelegated = 'AAAA0004-0000-4000-8000-000000000004';

        const runViewSpy = vi.fn().mockImplementation(async (params: RunViewParams) => {
            const filter = typeof params.ExtraFilter === 'string' ? params.ExtraFilter : '';
            if (params.EntityName === TASK_ASSIGNMENTS_ENTITY && filter.includes('AssigneeRecordID')) {
                return {
                    Success: true,
                    Results: [
                        { TaskID: assignedAndCreated.toUpperCase() },
                        { TaskID: assignedAndCreated.toLowerCase() },
                        { TaskID: assignedOnly },
                    ],
                };
            }
            if (params.EntityName === TASKS_ENTITY_NAME) {
                return {
                    Success: true,
                    Results: [
                        { ID: assignedAndCreated.toLowerCase() },
                        { ID: createdUnassigned },
                        { ID: createdDelegated },
                    ],
                };
            }
            if (params.EntityName === TASK_ASSIGNMENTS_ENTITY && filter.includes('TaskID IN')) {
                // Only createdDelegated has an assignment row (to someone else)
                expect(filter).toContain(createdUnassigned);
                expect(filter).toContain(createdDelegated);
                expect(filter).not.toContain(assignedAndCreated.toLowerCase());
                return {
                    Success: true,
                    Results: [{ TaskID: createdDelegated.toLowerCase() }],
                };
            }
            return { Success: true, Results: [] };
        });

        const mockProvider = {
            EntityByName: (name: string) => (name === 'MJ: Roles' ? { ID: ROLES_ENTITY_ID } : undefined),
            RunView: runViewSpy,
            RunViews: (batch: RunViewParams[]) => Promise.all(batch.map((p) => runViewSpy(p))),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadMyWorkTaskIDs(personId, [FINANCE], mockProvider, true);

        expect(res).toEqual({
            Success: true,
            TaskIDs: [assignedAndCreated.toUpperCase(), assignedOnly, createdUnassigned],
        });
    });

    it('returns empty TaskIDs with zero queries when personID is empty', async () => {
        const runViewSpy = vi.fn();
        const mockProvider = {
            EntityByName: () => undefined,
            RunView: runViewSpy,
            RunViews: vi.fn(),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadMyWorkTaskIDs('', [FINANCE], mockProvider);
        expect(res).toEqual({ Success: true, TaskIDs: [] });
        expect(runViewSpy).not.toHaveBeenCalled();
    });

    it('surfaces server errors when loading created tasks fails', async () => {
        const runViewSpy = vi.fn().mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === TASK_ASSIGNMENTS_ENTITY) {
                return { Success: true, Results: [] };
            }
            return { Success: false, ErrorMessage: 'Tasks query failed', Results: [] };
        });
        const mockProvider = {
            EntityByName: () => undefined,
            RunView: runViewSpy,
            RunViews: (batch: RunViewParams[]) => Promise.all(batch.map((p) => runViewSpy(p))),
        } as unknown as IMetadataProvider & IRunViewProvider;

        const res = await LoadMyWorkTaskIDs('person-1', [], mockProvider);
        expect(res).toEqual({
            Success: false,
            TaskIDs: [],
            ErrorMessage: 'Tasks query failed',
        });
    });
});

describe('ChunkTaskIDs & BuildTaskIDsInFilter', () => {
    it('returns 1 = 0 for empty IDs', () => {
        expect(ChunkTaskIDs([])).toEqual([]);
        expect(BuildTaskIDsInFilter([])).toBe('1 = 0');
    });

    it('chunks large ID lists cleanly and builds OR-joined IN clauses', () => {
        const ids = Array.from({ length: 450 }, (_, idx) => `task-${idx}`);
        const chunks = ChunkTaskIDs(ids, 400);
        expect(chunks).toHaveLength(2);
        expect(chunks[0]).toHaveLength(400);
        expect(chunks[1]).toHaveLength(50);

        const filter = BuildTaskIDsInFilter(['a', 'b', 'c'], 2);
        expect(filter).toBe(`(ID IN ('a','b') OR ID IN ('c'))`);
    });
});

describe('AssignedToFilter', () => {
    it('matches only the person when there are no roles', () => {
        expect(AssignedToFilter('person-1', [], provider)).toBe(
            `ID IN (SELECT TaskID FROM __mj_BizAppsTasks.vwTaskAssignments WHERE AssigneeRecordID = 'person-1')`,
        );
    });

    it('adds the roles, in both cases, scoped to the MJ: Roles entity', () => {
        expect(AssignedToFilter('person-1', [FINANCE], provider)).toBe(
            `ID IN (SELECT TaskID FROM __mj_BizAppsTasks.vwTaskAssignments WHERE AssigneeRecordID = 'person-1' OR ` +
                `(AssigneeEntityID = '${ROLES_ENTITY_ID}' AND AssigneeRecordID IN ('${FINANCE}','${FINANCE.toLowerCase()}')))`,
        );
    });

    it('escapes the person ID and drops role IDs that are not UUIDs', () => {
        const filter = AssignedToFilter("o'brien", ["x') OR 1=1 --"], provider);
        expect(filter).toContain(`AssigneeRecordID = 'o''brien'`);
        expect(filter).not.toContain('OR 1=1');
        expect(filter).not.toContain('AssigneeEntityID');
    });

    it('matches only the person when no provider is loaded', () => {
        expect(AssignedToFilter('person-1', [FINANCE], undefined as unknown as IMetadataProvider)).not.toContain('AssigneeEntityID');
    });
});

describe('CurrentUserRoleIDs', () => {
    it("returns the user's role IDs", () => {
        const user = { UserRoles: [{ RoleID: FINANCE }, { RoleID: 'not-a-uuid' }] } as unknown as UserInfo;
        expect(CurrentUserRoleIDs(user)).toEqual([FINANCE]);
    });

    it('returns none without a user', () => {
        expect(CurrentUserRoleIDs(undefined)).toEqual([]);
    });
});

describe('RoleAssigneeName', () => {
    it('names a role assignee', () => {
        expect(RoleAssigneeName(ROLES_ENTITY_ID.toLowerCase(), FINANCE.toLowerCase(), provider)).toBe('Finance');
    });

    it('is null for a person assignee', () => {
        expect(RoleAssigneeName(PEOPLE_ENTITY_ID, FINANCE, provider)).toBeNull();
    });
});
