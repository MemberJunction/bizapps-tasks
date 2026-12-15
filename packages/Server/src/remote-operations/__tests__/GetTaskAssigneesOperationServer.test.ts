import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, RemoteOpServerContext, UserInfo } from '@memberjunction/core';
import type { GetTaskAssigneesInput, GetTaskAssigneesOutput } from '@mj-biz-apps/tasks-entities';

const TASK_ID = 'D0000000-0000-0000-0000-000000000001';
const PEOPLE_ENTITY_ID = 'A0000000-0000-0000-0000-000000000001';
const USERS_ENTITY_ID = 'A0000000-0000-0000-0000-000000000002';
const SYSTEM_USER_ID = 'B0000000-0000-0000-0000-0000000000FF';
const HIDDEN_USER_ID = 'B0000000-0000-0000-0000-000000000001';
const STAFF_USER_ID = 'B0000000-0000-0000-0000-000000000002';
const OUTSIDER_USER_ID = 'B0000000-0000-0000-0000-000000000003';
const HIDDEN_PERSON = 'C0000000-0000-0000-0000-000000000001';
const OPEN_PERSON = 'C0000000-0000-0000-0000-000000000002';
const HIDDEN_ASSIGNMENT = 'F0000000-0000-0000-0000-000000000001';
const OPEN_ASSIGNMENT = 'F0000000-0000-0000-0000-000000000002';

interface ViewParams {
    EntityName: string;
}

const db = vi.hoisted(() => ({
    /** The users whose row filters admit the task. */
    taskReaders: [] as string[],
    /** The users whose row filters admit every assignment row of the task. */
    assignmentReaders: [] as string[],
    /** The BizApps Common person each user is linked to. */
    personOfUser: {} as Record<string, string>,
    /** Each view read, as `entity: user ID`. */
    readsAs: [] as string[],
    /** False when the host has no system user to read as. */
    hasSystemUser: true,
}));

vi.mock('@memberjunction/global', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/global')>()),
    RegisterClass: () => () => {},
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    const assignments = [
        { ID: HIDDEN_ASSIGNMENT, RoleID: null, Role: 'Reviewer', Status: 'Active', AssigneeEntityID: PEOPLE_ENTITY_ID, AssigneeRecordID: HIDDEN_PERSON, HideAssigneeIdentity: true, AssigneeLabel: null, AssignedAt: new Date('2026-01-01T00:00:00Z') },
        { ID: OPEN_ASSIGNMENT, RoleID: null, Role: 'Owner', Status: 'Active', AssigneeEntityID: PEOPLE_ENTITY_ID, AssigneeRecordID: OPEN_PERSON, HideAssigneeIdentity: false, AssigneeLabel: null, AssignedAt: new Date('2026-01-02T00:00:00Z') },
    ];
    const runView = async (params: ViewParams, user?: { ID: string }) => {
        const userID = user?.ID ?? '(none)';
        db.readsAs.push(`${params.EntityName}: ${userID}`);
        if (params.EntityName === 'MJ_BizApps_Tasks: Tasks') {
            return { Success: true, Results: db.taskReaders.includes(userID) ? [{ ID: TASK_ID }] : [] };
        }
        if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
            if (userID === SYSTEM_USER_ID) return { Success: true, Results: assignments };
            return { Success: true, Results: db.assignmentReaders.includes(userID) ? assignments.map((a) => ({ ID: a.ID })) : [] };
        }
        return { Success: true, Results: [] };
    };
    return {
        ...actual,
        BaseRemotableOperation: class {},
        RunView: class {
            public static FromMetadataProvider() {
                return { RunView: runView };
            }
        },
        WellKnownUserSource: { Instance: { GetSystemUser: async () => (db.hasSystemUser ? { ID: SYSTEM_USER_ID } : null) } },
        CompositeKey: { FromURLSegment: (_entity: unknown, recordID: string) => ({ RecordID: recordID }) },
    };
});

vi.mock('@mj-biz-apps/common-entities', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@mj-biz-apps/common-entities')>()),
    IsPeopleEntity: (entity: { ID: string } | null | undefined) => entity?.ID === PEOPLE_ENTITY_ID,
    ResolvePersonIDForUser: async (user: { ID: string }) => db.personOfUser[user.ID] ?? null,
}));

const { GetTaskAssigneesOperationServer } = await import('../GetTaskAssigneesOperationServer.js');

const provider = {
    EntityByName: (name: string) => (name === 'MJ: Users' ? { ID: USERS_ENTITY_ID, Name: name } : null),
    EntityByID: (id: string) => (id === PEOPLE_ENTITY_ID ? { ID: PEOPLE_ENTITY_ID, Name: 'MJ_BizApps_Common: People' } : null),
    GetEntityRecordNames: async (inputs: Array<{ CompositeKey: { RecordID: string } }>) =>
        inputs.map((i) => ({ Success: true, RecordName: `Name of ${i.CompositeKey.RecordID}` })),
} as unknown as IMetadataProvider;

type Runnable = {
    InternalExecute(input: GetTaskAssigneesInput, provider: IMetadataProvider, user: UserInfo, context: RemoteOpServerContext): Promise<GetTaskAssigneesOutput>;
};

function run(userID: string, taskID: string = TASK_ID): Promise<GetTaskAssigneesOutput> {
    const op = new GetTaskAssigneesOperationServer() as unknown as Runnable;
    return op.InternalExecute({ TaskID: taskID }, provider, { ID: userID } as UserInfo, {} as RemoteOpServerContext);
}

describe('GetTaskAssigneesOperationServer', () => {
    beforeEach(() => {
        db.taskReaders = [HIDDEN_USER_ID, STAFF_USER_ID, OUTSIDER_USER_ID];
        db.assignmentReaders = [STAFF_USER_ID];
        db.personOfUser = { [HIDDEN_USER_ID]: HIDDEN_PERSON };
        db.readsAs = [];
        db.hasSystemUser = true;
    });

    it('refuses, and reads no assignment, when there is no system user to read every row as', async () => {
        db.hasSystemUser = false;
        await expect(run(STAFF_USER_ID)).rejects.toMatchObject({ ResultCode: 'SYSTEM_USER_UNAVAILABLE' });
        expect(db.readsAs.filter((r) => r.startsWith('MJ_BizApps_Tasks: Task Assignments'))).toEqual([]);
    });

    it('answers NOT_FOUND for a task the caller cannot read, before reading any assignment', async () => {
        db.taskReaders = [];
        await expect(run(OUTSIDER_USER_ID)).rejects.toMatchObject({ ResultCode: 'NOT_FOUND' });
        expect(db.readsAs).toEqual([`MJ_BizApps_Tasks: Tasks: ${OUTSIDER_USER_ID}`]);
    });

    it('refuses a TaskID that is not a UUID', async () => {
        await expect(run(OUTSIDER_USER_ID, 'not-a-uuid')).rejects.toMatchObject({ ResultCode: 'INVALID_INPUT' });
        expect(db.readsAs).toEqual([]);
    });

    it('gives a caller who cannot read the assignment rows a hidden assignee\'s label and no IDs', async () => {
        const out = await run(OUTSIDER_USER_ID);
        const hidden = out.Assignees.find((a) => a.AssignmentID === HIDDEN_ASSIGNMENT);
        expect(hidden).toMatchObject({ IsIdentityHidden: true, IsCaller: false, AssigneeEntityID: null, AssigneeRecordID: null, DisplayName: 'Reviewer 1' });
        // An assignee who is not hidden is named to every reader of the task.
        const open = out.Assignees.find((a) => a.AssignmentID === OPEN_ASSIGNMENT);
        expect(open).toMatchObject({ IsIdentityHidden: false, AssigneeRecordID: OPEN_PERSON, DisplayName: `Name of ${OPEN_PERSON}` });
    });

    it('reveals a hidden assignee to a caller whose own permissions admit the assignment row', async () => {
        const out = await run(STAFF_USER_ID);
        const hidden = out.Assignees.find((a) => a.AssignmentID === HIDDEN_ASSIGNMENT);
        expect(hidden).toMatchObject({ IsIdentityHidden: false, IsCaller: false, AssigneeEntityID: PEOPLE_ENTITY_ID, AssigneeRecordID: HIDDEN_PERSON, DisplayName: `Name of ${HIDDEN_PERSON}` });
    });

    it('reveals a hidden assignee to themselves', async () => {
        const out = await run(HIDDEN_USER_ID);
        const hidden = out.Assignees.find((a) => a.AssignmentID === HIDDEN_ASSIGNMENT);
        expect(hidden).toMatchObject({ IsIdentityHidden: false, IsCaller: true, AssigneeRecordID: HIDDEN_PERSON });
    });

    it('reads the task and the readable rows as the caller, and every assignment as the system user', async () => {
        await run(OUTSIDER_USER_ID);
        expect(db.readsAs).toContain(`MJ_BizApps_Tasks: Tasks: ${OUTSIDER_USER_ID}`);
        expect(db.readsAs).toContain(`MJ_BizApps_Tasks: Task Assignments: ${OUTSIDER_USER_ID}`);
        expect(db.readsAs).toContain(`MJ_BizApps_Tasks: Task Assignments: ${SYSTEM_USER_ID}`);
    });
});
