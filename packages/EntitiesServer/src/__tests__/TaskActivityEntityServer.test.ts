/**
 * TaskActivityEntityServer: a row-filtered caller (Tasks Assignee) records an activity only as themselves.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';

const USER_ID = 'B0000000-0000-0000-0000-000000000001';
const SYSTEM_USER_ID = 'B0000000-0000-0000-0000-0000000000FF';
const MY_PERSON = 'C0000000-0000-0000-0000-000000000001';
const HIDDEN_PERSON = 'C0000000-0000-0000-0000-000000000002';
const TASK_ID = 'D0000000-0000-0000-0000-000000000001';

const db = {
    exempt: false,
    people: [{ ID: MY_PERSON }] as Array<{ ID: string }>,
    failPeople: false,
    readsAs: [] as string[],
};
const superSave = vi.fn(async () => true);

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return { ...actual, RegisterClass: () => () => {} };
});

vi.mock('@mj-biz-apps/common-entities', () => ({ BusinessTimeZoneEngine: { Instance: {} } }));
vi.mock('@memberjunction/core-entities', () => ({ ApplicationSettingEngine: { Instance: { Config: vi.fn(async () => undefined), GetSetting: () => undefined } } }));

vi.mock('@memberjunction/core', async (importOriginal) => {
    class BaseEntityResult { Success = true; Type = ''; Message = ''; EndedAt: Date | null = null; }
    const provider = { EntityByID: () => null };
    return {
        // The real module for everything this file does not fake (decorators such as RegisterForStartup).
        ...(await importOriginal<typeof import('@memberjunction/core')>()),
        BaseEntity: class {},
        BaseEngine: class { public static getInstance() { return {}; } },
        BaseRemotableOperation: class {},
        CompositeKey: class { constructor(public KeyValuePairs: unknown[]) {} },
        BaseEntityResult,
        EntityPermissionType: { Read: 'Read', Create: 'Create', Update: 'Update', Delete: 'Delete' },
        LogError: vi.fn(),
        Metadata: { Provider: provider },
        RunView: class {
            public async RunView(p: { EntityName: string }, user?: { ID: string }) {
                db.readsAs.push(`${p.EntityName}: ${user?.ID ?? '(none)'}`);
                return db.failPeople ? { Success: false, Results: [], ErrorMessage: 'database unavailable' } : { Success: true, Results: db.people };
            }
        },
        WellKnownUserSource: { Instance: { GetSystemUser: async () => ({ ID: SYSTEM_USER_ID, UserRoles: [] }) } },
    };
});

vi.mock('@mj-biz-apps/tasks-entities', () => ({
    mjBizAppsTasksTaskActivityEntity: class {
        TaskID = TASK_ID;
        PersonID: string | null = null;
        IsSaved = false;
        ProviderToUse = undefined;
        RunViewProviderToUse = {};
        ContextCurrentUser: { ID: string } | null = { ID: USER_ID };
        EntityInfo = { UserExemptFromRowLevelSecurity: () => db.exempt };
        oldPersonID: string | null = null;
        history: Array<{ Success: boolean; Message: string }> = [];
        GetFieldByName(name: string) {
            return name === 'PersonID' ? { Dirty: this.oldPersonID !== this.PersonID, OldValue: this.oldPersonID } : null;
        }
        async Save() { return superSave(); }
        RegisterResultHistoryEntry(r: { Success: boolean; Message: string }) { this.history.push(r); }
    },
}));

const { TaskActivityEntityServer, ACTIVITY_AUTHOR_REFUSAL } = await import('../TaskActivityEntityServer.js');
type Activity = InstanceType<typeof TaskActivityEntityServer> & { history: Array<{ Message: string }>; oldPersonID: string | null };

function activity(personID: string | null = null): Activity {
    const a = new TaskActivityEntityServer() as Activity;
    a.PersonID = personID;
    return a;
}

describe('TaskActivityEntityServer', () => {
    beforeEach(() => {
        db.exempt = false;
        db.people = [{ ID: MY_PERSON }];
        db.failPeople = false;
        db.readsAs = [];
        superSave.mockClear();
    });

    it("stamps a row-filtered caller's Person on a new activity, reading People as the system user", async () => {
        const a = activity();
        expect(await a.Save()).toBe(true);
        expect(a.PersonID).toBe(MY_PERSON);
        expect(db.readsAs).toEqual([`MJ_BizApps_Common: People: ${SYSTEM_USER_ID}`]);
    });

    it('refuses a row-filtered caller recording an activity as someone else', async () => {
        const a = activity(HIDDEN_PERSON);
        expect(await a.Save()).toBe(false);
        expect(superSave).not.toHaveBeenCalled();
        expect(a.history[0].Message).toBe(ACTIVITY_AUTHOR_REFUSAL);
    });

    it("accepts the caller's own Person, whatever its case", async () => {
        expect(await activity(MY_PERSON.toLowerCase()).Save()).toBe(true);
    });

    it('refuses a row-filtered caller changing a saved activity to someone else', async () => {
        const a = activity(HIDDEN_PERSON);
        a.IsSaved = true;
        a.oldPersonID = MY_PERSON;
        expect(await a.Save()).toBe(false);
    });

    it('leaves a caller with an unfiltered grant alone (server code writing on behalf of someone)', async () => {
        db.exempt = true;
        const a = activity(HIDDEN_PERSON);
        expect(await a.Save()).toBe(true);
        expect(a.PersonID).toBe(HIDDEN_PERSON);
        const unattributed = activity();
        expect(await unattributed.Save()).toBe(true);
        expect(unattributed.PersonID).toBeNull();
        expect(db.readsAs).toEqual([]);
    });

    it('leaves a caller with no Person writing no author', async () => {
        db.people = [];
        const a = activity();
        expect(await a.Save()).toBe(true);
        expect(a.PersonID).toBeNull();
    });

    it('fails closed when the People lookup fails', async () => {
        db.failPeople = true;
        const a = activity();
        expect(await a.Save()).toBe(false);
        expect(a.history[0].Message).toMatch(/author could not be recorded \(database unavailable\)/);
    });
});
