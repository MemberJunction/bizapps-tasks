/**
 * task-scoped-roles — the `Tasks Assignee`, `Tasks Organization Manager` and `Tasks Organization Viewer` roles,
 * their row filters, `HideAssigneeIdentity` / `AssigneeLabel`, and `BizAppsTasks.GetTaskAssignees`, run as real users
 * who hold ONLY the role under test (no UI), the way a dependent app's users reach MJAPI.
 *
 * Needs no task world. Setup reads from the database: a person with an Active Member/Employee/Board Member/Volunteer
 * relationship to an organization (STAFF, with their user), two more people with users (VISIBLE and HIDDEN), and a
 * second organization. It creates, as the harness's user:
 *   T-IN   in the organization: VISIBLE assigned openly, HIDDEN assigned with HideAssigneeIdentity and the label
 *          "Reviewer B", a comment by each;
 *   T-OUT  in the other organization: VISIBLE assigned;
 *   T-FREE in the organization, nobody assigned.
 * Teardown removes every row it created. The role-holders are UserInfo objects built from the real users with only
 * the role under test, so nothing is written to anyone's roles.
 */
import { Assert, IntegrationCheckRegistry, type IntegrationCheckContext, type NamedCheck } from '@memberjunction/testing-integration/registry';
import { BaseEntity, CompositeKey, UserInfo, UserRoleInfo, type IMetadataProvider } from '@memberjunction/core';
import {
    BizAppsTasksGetTaskAssigneesOperation,
    type TaskAssigneeView,
    type mjBizAppsTasksTaskAssignmentEntity,
    type mjBizAppsTasksTaskCommentEntity,
    type mjBizAppsTasksTaskEntity,
} from '@mj-biz-apps/tasks-entities';
import { PERSON_ENTITY, TASK_ACTIVITY_ENTITY, TASK_ASSIGNMENT_ENTITY, TASK_COMMENT_ENTITY, TASK_ENTITY } from '../entity-names.js';
import { FindRows, Quote, RequireSave, View } from '../wire.js';

const ASSIGNEE = 'Tasks Assignee';
const MANAGER = 'Tasks Organization Manager';
const VIEWER = 'Tasks Organization Viewer';
const UI = 'UI';
const MEMBERSHIP_TYPES = `'Member', 'Employee', 'Board Member', 'Volunteer'`;

interface IDRow { ID: string; }
interface UserRow { ID: string; Name: string; FirstName: string | null; LastName: string | null; Email: string; Type: string; IsActive: boolean; LinkedEntityID: string | null; LinkedEntityRecordID: string | null; }
interface PersonUser { PersonID: string; User: UserRow; }

interface ScopeFixture {
    Staff: PersonUser;
    Visible: PersonUser;
    Hidden: PersonUser;
    InOrganizationID: string;
    OutOrganizationID: string;
    TaskIn: string;
    TaskOut: string;
    TaskFree: string;
    VisibleAssignmentIn: string;
    HiddenAssignmentIn: string;
    VisibleCommentIn: string;
    HiddenCommentIn: string;
    Extra: string[];
}

let fixture: ScopeFixture | null = null;
/** A plain task type (no approval, no create hook) the fixture's tasks use. */
let taskTypeID = '';

function F(): ScopeFixture {
    Assert(fixture != null, 'task-scoped-roles setup ran');
    return fixture!;
}

function provider(ctx: IntegrationCheckContext): IMetadataProvider {
    return ctx.Provider as IMetadataProvider;
}

/** The real user with only the named roles: those roles' row filters and nothing else. */
function holderOf(ctx: IntegrationCheckContext, who: PersonUser, ...roleNames: string[]): UserInfo {
    const roles = roleNames.map((roleName) => {
        const role = provider(ctx).Roles.find((r) => r.Name === roleName);
        Assert(!!role, `MJ role ${roleName} exists (push the metadata first)`);
        return role!;
    });
    const u = who.User;
    const info = new UserInfo(provider(ctx), { ID: u.ID, Name: u.Name, FirstName: u.FirstName, LastName: u.LastName, Email: u.Email, Type: u.Type, IsActive: u.IsActive, LinkedEntityID: u.LinkedEntityID, LinkedEntityRecordID: u.LinkedEntityRecordID });
    Object.defineProperty(info, 'UserRoles', { value: roles.map((role) => new UserRoleInfo({ UserID: u.ID, RoleID: role.ID, Role: role.Name })), writable: true, configurable: true, enumerable: true });
    return info;
}

/** People that have an active MJ user bound to them (the user's own People link, or LinkedUserID). */
async function peopleWithUsers(ctx: IntegrationCheckContext, extraPersonFilter: string): Promise<PersonUser[]> {
    const users = await FindRows<UserRow>(ctx, 'MJ: Users',
        `IsActive = 1 AND LinkedEntityRecordID IS NOT NULL`, ['ID', 'Name', 'FirstName', 'LastName', 'Email', 'Type', 'IsActive', 'LinkedEntityID', 'LinkedEntityRecordID']);
    const people = provider(ctx).EntityByName(PERSON_ENTITY);
    const found: PersonUser[] = [];
    for (const u of users) {
        if (people == null || (u.LinkedEntityID ?? '').toLowerCase() !== people.ID.toLowerCase()) continue;
        const [p] = await FindRows<IDRow>(ctx, PERSON_ENTITY, `ID = '${Quote(u.LinkedEntityRecordID!)}'${extraPersonFilter ? ` AND ${extraPersonFilter}` : ''}`, ['ID']);
        if (p) found.push({ PersonID: p.ID, User: u });
        if (found.length >= 3) break;
    }
    return found;
}

/**
 * A person whose `LinkedUserID` names an active MJ user. Record Access gives a user their Person
 * principal from that column, and a UI user reads and writes tasks only through grants to it.
 */
async function personWithLinkedUser(ctx: IntegrationCheckContext): Promise<PersonUser> {
    const people = await FindRows<{ ID: string; LinkedUserID: string }>(ctx, PERSON_ENTITY, 'LinkedUserID IS NOT NULL', ['ID', 'LinkedUserID']);
    for (const person of people) {
        const [user] = await FindRows<UserRow>(ctx, 'MJ: Users', `IsActive = 1 AND ID = '${Quote(person.LinkedUserID)}'`,
            ['ID', 'Name', 'FirstName', 'LastName', 'Email', 'Type', 'IsActive', 'LinkedEntityID', 'LinkedEntityRecordID']);
        if (user) return { PersonID: person.ID, User: user };
    }
    Assert(false, 'a person whose LinkedUserID names an active MJ user exists');
    throw new Error('unreachable');
}

async function findStaff(ctx: IntegrationCheckContext): Promise<{ Staff: PersonUser; Organization: string }> {
    const today = new Date().toISOString().slice(0, 10);
    const rels = await FindRows<{ FromPersonID: string; ToOrganizationID: string }>(ctx, 'MJ_BizApps_Common: Relationships',
        `Status = 'Active' AND FromPersonID IS NOT NULL AND ToOrganizationID IS NOT NULL AND (EndDate IS NULL OR EndDate >= '${today}') AND RelationshipType IN (${MEMBERSHIP_TYPES})`,
        ['FromPersonID', 'ToOrganizationID']);
    for (const rel of rels) {
        const people = await FindRows<{ ID: string; LinkedUserID: string | null }>(
            ctx,
            PERSON_ENTITY,
            `ID = '${Quote(rel.FromPersonID)}'`,
            ['ID', 'LinkedUserID'],
        );
        const linkedUserId = people[0]?.LinkedUserID;
        const userFilter = linkedUserId
            ? `IsActive = 1 AND (LinkedEntityRecordID IN ('${rel.FromPersonID.toLowerCase()}', '${rel.FromPersonID.toUpperCase()}') OR ID = '${Quote(linkedUserId)}')`
            : `IsActive = 1 AND LinkedEntityRecordID IN ('${rel.FromPersonID.toLowerCase()}', '${rel.FromPersonID.toUpperCase()}')`;
        const users = await FindRows<UserRow>(ctx, 'MJ: Users',
            userFilter,
            ['ID', 'Name', 'FirstName', 'LastName', 'Email', 'Type', 'IsActive', 'LinkedEntityID', 'LinkedEntityRecordID']);
        if (users.length > 0) return { Staff: { PersonID: rel.FromPersonID, User: users[0] }, Organization: rel.ToOrganizationID };
    }
    Assert(false, 'a person with a qualifying organization relationship and an MJ user exists');
    throw new Error('unreachable');
}

async function newRow<T extends BaseEntity>(ctx: IntegrationCheckContext, entityName: string, user?: UserInfo): Promise<T> {
    const row = await provider(ctx).GetEntityObject<T>(entityName, user ?? ctx.User);
    row.NewRecord();
    return row;
}

async function createTask(ctx: IntegrationCheckContext, name: string, organizationID: string, user?: UserInfo): Promise<mjBizAppsTasksTaskEntity> {
    const task = await newRow<mjBizAppsTasksTaskEntity>(ctx, TASK_ENTITY, user);
    task.Name = name;
    task.TypeID = taskTypeID;
    task.OrganizationID = organizationID;
    task.Status = 'Open';
    task.Priority = 'Medium';
    return task;
}

async function assign(ctx: IntegrationCheckContext, taskID: string, personID: string, hidden: boolean, label: string | null): Promise<string> {
    const people = provider(ctx).EntityByName(PERSON_ENTITY)!;
    const a = await newRow<mjBizAppsTasksTaskAssignmentEntity>(ctx, TASK_ASSIGNMENT_ENTITY);
    a.TaskID = taskID; a.AssigneeEntityID = people.ID; a.AssigneeRecordID = personID; a.Status = 'Pending';
    a.HideAssigneeIdentity = hidden; a.AssigneeLabel = label;
    await RequireSave(a, 'assignment');
    return a.ID;
}

async function comment(ctx: IntegrationCheckContext, taskID: string, personID: string, text: string): Promise<string> {
    const c = await newRow<mjBizAppsTasksTaskCommentEntity>(ctx, TASK_COMMENT_ENTITY);
    c.TaskID = taskID; c.PersonID = personID; c.Content = text;
    await RequireSave(c, 'comment');
    return c.ID;
}

async function setup(ctx: IntegrationCheckContext): Promise<void> {
    const { Staff, Organization } = await findStaff(ctx);
    const others = (await peopleWithUsers(ctx, `ID <> '${Staff.PersonID}'`)).filter((p) => p.User.ID.toLowerCase() !== Staff.User.ID.toLowerCase());
    Assert(others.length >= 2, 'two more people with MJ users exist');
    const staffRels = await FindRows<{ ToOrganizationID: string }>(
        ctx,
        'MJ_BizApps_Common: Relationships',
        `FromPersonID = '${Quote(Staff.PersonID)}' AND ToOrganizationID IS NOT NULL`,
        ['ToOrganizationID'],
    );
    const staffOrgIds = new Set(staffRels.map((r) => r.ToOrganizationID.toLowerCase()));
    const allOrgs = await FindRows<IDRow>(ctx, 'MJ_BizApps_Common: Organizations', '', ['ID']);
    const out = allOrgs.find((o) => !staffOrgIds.has(o.ID.toLowerCase()));
    Assert(!!out, 'an organization the staff person has no relationship to exists');
    const [type] = await FindRows<IDRow>(ctx, 'MJ_BizApps_Tasks: Task Types', 'IsActive = 1 AND IsApproval = 0 AND OnCreateActionID IS NULL AND OnAssignActionID IS NULL', ['ID']);
    Assert(!!type, 'a plain active task type exists');
    taskTypeID = type.ID;
    const stamp = Date.now();
    const tIn = await createTask(ctx, `Scoped roles IN ${stamp}`, Organization); await RequireSave(tIn, 'task IN');
    const tOut = await createTask(ctx, `Scoped roles OUT ${stamp}`, out.ID); await RequireSave(tOut, 'task OUT');
    const tFree = await createTask(ctx, `Scoped roles FREE ${stamp}`, Organization); await RequireSave(tFree, 'task FREE');
    fixture = {
        Staff, Visible: others[0], Hidden: others[1], InOrganizationID: Organization, OutOrganizationID: out.ID,
        TaskIn: tIn.ID, TaskOut: tOut.ID, TaskFree: tFree.ID, Extra: [],
        VisibleAssignmentIn: await assign(ctx, tIn.ID, others[0].PersonID, false, null),
        HiddenAssignmentIn: await assign(ctx, tIn.ID, others[1].PersonID, true, 'Reviewer B'),
        VisibleCommentIn: await comment(ctx, tIn.ID, others[0].PersonID, 'Visible reviewer note'),
        HiddenCommentIn: await comment(ctx, tIn.ID, others[1].PersonID, 'Hidden reviewer note'),
    };
    await assign(ctx, tOut.ID, others[0].PersonID, false, null);
}

async function deleteWhere(ctx: IntegrationCheckContext, entityName: string, filter: string): Promise<void> {
    for (const row of await FindRows<IDRow>(ctx, entityName, filter, ['ID'], { BypassCache: true })) {
        const e = await provider(ctx).GetEntityObject<BaseEntity>(entityName, ctx.User);
        if (await e.InnerLoad(CompositeKey.FromID(row.ID))) await e.Delete();
    }
}

async function teardown(ctx: IntegrationCheckContext): Promise<void> {
    if (fixture == null) return;
    const f = fixture;
    for (const id of [f.TaskIn, f.TaskOut, f.TaskFree, ...f.Extra]) {
        await deleteWhere(ctx, TASK_COMMENT_ENTITY, `TaskID = '${id}'`);
        await deleteWhere(ctx, TASK_ASSIGNMENT_ENTITY, `TaskID = '${id}'`);
        await deleteWhere(ctx, TASK_ACTIVITY_ENTITY, `TaskID = '${id}'`);
        await deleteWhere(ctx, TASK_ENTITY, `ID = '${id}'`);
    }
    fixture = null;
}

async function idsAs(ctx: IntegrationCheckContext, user: UserInfo, entityName: string, ids: string[]): Promise<Set<string>> {
    const r = await View(ctx).RunView<IDRow>({ EntityName: entityName, ExtraFilter: `ID IN (${ids.map((i) => `'${i}'`).join(', ')})`, Fields: ['ID'], ResultType: 'simple', BypassCache: true }, user);
    Assert(r.Success, `RunView ${entityName} as ${user.Email}: ${r.ErrorMessage ?? ''}`);
    return new Set((r.Results ?? []).map((x) => x.ID.toLowerCase()));
}

async function assigneesAs(ctx: IntegrationCheckContext, user: UserInfo, taskID: string): Promise<{ Success: boolean; ResultCode: string; Assignees: TaskAssigneeView[] }> {
    const r = await new BizAppsTasksGetTaskAssigneesOperation().Execute({ TaskID: taskID }, { provider: provider(ctx), user });
    return { Success: r.Success, ResultCode: r.ResultCode, Assignees: r.Output?.Assignees ?? [] };
}

const has = (set: Set<string>, id: string): boolean => set.has(id.toLowerCase());

export const TaskScopedRolesChecks: NamedCheck[] = [
    {
        Id: 'task-scoped-roles.SR1',
        Name: 'SR1 — Tasks Assignee reads the tasks assigned to them and only their own assignment rows',
        RequiresMutation: false,
        Fn: async (ctx) => {
            const f = F();
            const me = holderOf(ctx, f.Visible, ASSIGNEE);
            const tasks = await idsAs(ctx, me, TASK_ENTITY, [f.TaskIn, f.TaskOut, f.TaskFree]);
            Assert(has(tasks, f.TaskIn) && has(tasks, f.TaskOut), 'reads both tasks assigned to them');
            Assert(!has(tasks, f.TaskFree), 'does not read a task nobody assigned to them');
            const rows = await idsAs(ctx, me, TASK_ASSIGNMENT_ENTITY, [f.VisibleAssignmentIn, f.HiddenAssignmentIn]);
            Assert(has(rows, f.VisibleAssignmentIn) && !has(rows, f.HiddenAssignmentIn), 'reads their own assignment, never the co-assignee\'s');
            const comments = await idsAs(ctx, me, TASK_COMMENT_ENTITY, [f.VisibleCommentIn, f.HiddenCommentIn]);
            Assert(has(comments, f.VisibleCommentIn) && !has(comments, f.HiddenCommentIn), 'reads comments on their task except the hidden assignee\'s');
        },
    },
    {
        Id: 'task-scoped-roles.SR2',
        Name: 'SR2 — Tasks Organization Viewer reads its organization\'s tasks, not the hidden assignee\'s rows',
        RequiresMutation: false,
        Fn: async (ctx) => {
            const f = F();
            const viewer = holderOf(ctx, f.Staff, VIEWER);
            const tasks = await idsAs(ctx, viewer, TASK_ENTITY, [f.TaskIn, f.TaskOut, f.TaskFree]);
            Assert(has(tasks, f.TaskIn) && has(tasks, f.TaskFree) && !has(tasks, f.TaskOut), 'reads its organization\'s tasks only');
            const rows = await idsAs(ctx, viewer, TASK_ASSIGNMENT_ENTITY, [f.VisibleAssignmentIn, f.HiddenAssignmentIn]);
            Assert(has(rows, f.VisibleAssignmentIn) && !has(rows, f.HiddenAssignmentIn), 'reads the visible assignment, not the hidden one');
            const comments = await idsAs(ctx, viewer, TASK_COMMENT_ENTITY, [f.VisibleCommentIn, f.HiddenCommentIn]);
            Assert(has(comments, f.VisibleCommentIn) && !has(comments, f.HiddenCommentIn), 'does not read the hidden assignee\'s comment');
        },
    },
    {
        Id: 'task-scoped-roles.SR3',
        Name: 'SR3 — Tasks Organization Manager reads hidden assignees and writes only in its organization',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const f = F();
            const manager = holderOf(ctx, f.Staff, MANAGER);
            const rows = await idsAs(ctx, manager, TASK_ASSIGNMENT_ENTITY, [f.VisibleAssignmentIn, f.HiddenAssignmentIn]);
            Assert(has(rows, f.VisibleAssignmentIn) && has(rows, f.HiddenAssignmentIn), 'reads every assignment of its organization\'s task');
            const own = await createTask(ctx, `Scoped roles MANAGER ${Date.now()}`, f.InOrganizationID, manager);
            await RequireSave(own, 'Manager creates a task in its organization');
            f.Extra.push(own.ID);
            const other = await createTask(ctx, `Scoped roles MANAGER OTHER ${Date.now()}`, f.OutOrganizationID, manager);
            const saved = await other.Save();
            if (saved) f.Extra.push(other.ID);
            Assert(!saved, 'Manager cannot create a task in another organization');
            Assert(/access denied|permission/i.test(other.LatestResult?.CompleteMessage ?? ''), `refused by security: ${other.LatestResult?.CompleteMessage ?? ''}`);
        },
    },
    {
        Id: 'task-scoped-roles.SR4',
        Name: 'SR4 — BizAppsTasks.GetTaskAssignees shows a hidden assignee\'s label, never the person, to those who may not know',
        RequiresMutation: false,
        Fn: async (ctx) => {
            const f = F();
            const asViewer = await assigneesAs(ctx, holderOf(ctx, f.Staff, VIEWER), f.TaskIn);
            Assert(asViewer.Success && asViewer.Assignees.length === 2, `Viewer: ${asViewer.ResultCode} (${asViewer.Assignees.length})`);
            const hidden = asViewer.Assignees.find((a) => a.AssignmentID.toLowerCase() === f.HiddenAssignmentIn.toLowerCase())!;
            Assert(hidden.IsIdentityHidden && hidden.DisplayName === 'Reviewer B' && hidden.AssigneeRecordID == null && hidden.AssigneeEntityID == null, `Viewer sees the label only: ${JSON.stringify(hidden)}`);
            const visible = asViewer.Assignees.find((a) => a.AssignmentID.toLowerCase() === f.VisibleAssignmentIn.toLowerCase())!;
            Assert(!visible.IsIdentityHidden && visible.AssigneeRecordID?.toLowerCase() === f.Visible.PersonID.toLowerCase(), 'Viewer sees the visible assignee');

            const asPeer = await assigneesAs(ctx, holderOf(ctx, f.Visible, ASSIGNEE), f.TaskIn);
            const peerHidden = asPeer.Assignees.find((a) => a.AssignmentID.toLowerCase() === f.HiddenAssignmentIn.toLowerCase())!;
            const peerSelf = asPeer.Assignees.find((a) => a.AssignmentID.toLowerCase() === f.VisibleAssignmentIn.toLowerCase())!;
            Assert(peerHidden.IsIdentityHidden && peerHidden.AssigneeRecordID == null, 'a co-assignee does not learn who the hidden assignee is');
            Assert(peerSelf.IsCaller && !peerSelf.IsIdentityHidden, 'the caller\'s own assignment is marked');

            const asSelf = await assigneesAs(ctx, holderOf(ctx, f.Hidden, ASSIGNEE), f.TaskIn);
            const self = asSelf.Assignees.find((a) => a.AssignmentID.toLowerCase() === f.HiddenAssignmentIn.toLowerCase())!;
            Assert(self.IsCaller && !self.IsIdentityHidden, 'the hidden assignee sees themselves');

            const asManager = await assigneesAs(ctx, holderOf(ctx, f.Staff, MANAGER), f.TaskIn);
            const managerHidden = asManager.Assignees.find((a) => a.AssignmentID.toLowerCase() === f.HiddenAssignmentIn.toLowerCase())!;
            Assert(!managerHidden.IsIdentityHidden && managerHidden.AssigneeRecordID?.toLowerCase() === f.Hidden.PersonID.toLowerCase(), 'the organization\'s Manager sees who it is');
        },
    },
    {
        Id: 'task-scoped-roles.SR5',
        Name: 'SR5 — BizAppsTasks.GetTaskAssignees on a task the caller cannot read answers NOT_FOUND',
        RequiresMutation: false,
        Fn: async (ctx) => {
            const f = F();
            const r = await assigneesAs(ctx, holderOf(ctx, f.Visible, ASSIGNEE), f.TaskFree);
            Assert(!r.Success && r.ResultCode === 'NOT_FOUND', `got ${r.ResultCode}`);
        },
    },
    {
        Id: 'task-scoped-roles.SR6',
        Name: 'SR6 — a UI user with no scoped role changes their task\'s organization as before; with a scoped role as well, the organization rule refuses',
        RequiresMutation: true,
        Fn: async (ctx) => {
            const f = F();
            const who = await personWithLinkedUser(ctx);
            const uiOnly = holderOf(ctx, who, UI);
            const task = await createTask(ctx, `Scoped roles UI ${Date.now()}`, f.InOrganizationID, uiOnly);
            await RequireSave(task, 'a UI user creates a task');
            f.Extra.push(task.ID);
            task.OrganizationID = f.OutOrganizationID;
            const moved = await task.Save();
            Assert(moved, `a UI user with no scoped role changes the organization of their own task: ${task.LatestResult?.CompleteMessage ?? ''}`);

            const both = await provider(ctx).GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, holderOf(ctx, who, UI, ASSIGNEE));
            Assert(await both.InnerLoad(CompositeKey.FromID(task.ID)), 'the same user, holding Tasks Assignee as well, loads the task');
            both.OrganizationID = f.InOrganizationID;
            const savedAsBoth = await both.Save();
            const refusal = both.LatestResult?.CompleteMessage ?? '';
            Assert(!savedAsBoth, 'a holder of UI and Tasks Assignee cannot change the organization');
            Assert(/cannot change this task's organization/i.test(refusal), `refused by the organization rule: ${refusal}`);
        },
    },
];

for (const check of TaskScopedRolesChecks) IntegrationCheckRegistry.Instance.Register(check);
IntegrationCheckRegistry.Instance.RegisterLifecycle('task-scoped-roles', { Setup: setup, Teardown: teardown });
