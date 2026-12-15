/**
 * Who may move a task row across organizations, shared by the server subclasses that guard it.
 *
 * The scoped Tasks roles (Tasks Assignee, Tasks Organization Manager, Tasks Organization Viewer) are
 * row-filtered, and MJ checks an update's filter against the row as stored and as it will be saved.
 * Those roles' filters are OR'd together, so a user holding two of them passes the post-image check
 * on whichever filter is wider: an assignee's own-assignment filter says nothing about the task an
 * assignment is on, or the organization a task belongs to. A change of either is therefore decided
 * here instead, from data read as the system user, so row-level security cannot hide the row the
 * decision is about:
 *   - a caller whose update grant on the entity is unfiltered (an administrator, the system user, or
 *     any role granting update without a row filter) may make the change;
 *   - a caller who holds none of the scoped roles is not decided here: nothing widens their own
 *     roles' row filters (the `UI` role's `Tasks: Writable Tasks`), so MJ's check of those filters
 *     is the whole decision, as it was before the scoped roles existed;
 *   - a holder of Tasks Organization Manager may, when every organization the change touches is one
 *     of their own (an Active, unended Member, Employee, Board Member or Volunteer relationship of
 *     their BizApps Common person, the same rule as the role's row filters);
 *   - any other holder of a scoped role may not.
 *
 * CONNECTS TO:
 *   READS: MJ_BizApps_Common: People · MJ_BizApps_Common: Relationships (as the system user)
 */
import {
    EntityPermissionType,
    Metadata,
    RunView,
    WellKnownUserSource,
    type EntityInfo,
    type IEntityDataProvider,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import { GuidLiteral } from '@mj-biz-apps/tasks-core';
import { PeopleForUser } from './UserPeople.js';

export const TASKS_ORGANIZATION_MANAGER_ROLE = 'Tasks Organization Manager';
export const TASKS_ORGANIZATION_VIEWER_ROLE = 'Tasks Organization Viewer';
export const TASKS_ASSIGNEE_ROLE = 'Tasks Assignee';
/** The row-filtered Tasks roles whose filters are OR'd together, which is what this guard exists for. */
export const SCOPED_TASKS_ROLES = [TASKS_ASSIGNEE_ROLE, TASKS_ORGANIZATION_MANAGER_ROLE, TASKS_ORGANIZATION_VIEWER_ROLE] as const;
export const RELATIONSHIPS_ENTITY = 'MJ_BizApps_Common: Relationships';
/** The relationship types that make a person part of an organization, as the scoped roles' row filters read them. */
export const ORGANIZATION_RELATIONSHIP_TYPES = ['Member', 'Employee', 'Board Member', 'Volunteer'] as const;

/** What an organization-scope decision needs to know about the record being saved. */
export interface OrganizationScopeContext {
    /** The entity the change is saved to; its permissions decide whether the caller's grant is unfiltered. */
    Entity: EntityInfo;
    User: UserInfo;
    Provider: IMetadataProvider;
    RunViewProvider: IRunViewProvider | undefined;
}

/**
 * The metadata provider an entity object was loaded through, falling back to the default provider
 * only when the entity's data provider is not also a metadata provider.
 */
export function MetadataProviderOf(providerToUse: IEntityDataProvider | undefined): IMetadataProvider {
    const candidate = providerToUse as Partial<IMetadataProvider> | undefined;
    return typeof candidate?.EntityByID === 'function' ? (candidate as IMetadataProvider) : Metadata.Provider;
}

/**
 * Whether the user holds the named role in their session roles (the set MJ's row-level security reads),
 * matched by the role's ID when the provider knows the role, and by name otherwise.
 */
export function HoldsRole(provider: IMetadataProvider, user: UserInfo, roleName: string): boolean {
    const wanted = roleName.trim().toLowerCase();
    const role = (provider.Roles ?? []).find((r) => (r.Name ?? '').trim().toLowerCase() === wanted);
    return (user.UserRoles ?? []).some((ur) =>
        role ? UUIDsEqual(ur.RoleID, role.ID) : (ur.Role ?? '').trim().toLowerCase() === wanted,
    );
}

/** The system user, or an error: a scope decision that cannot read past row-level security must not be made. */
export async function SystemUserFor(provider: IMetadataProvider): Promise<UserInfo> {
    const system = await WellKnownUserSource.Instance.GetSystemUser(provider);
    if (!system) throw new Error('the system user is not available to read past row-level security');
    return system;
}

/** Today's date as `YYYY-MM-DD` in UTC, the day a relationship's EndDate must not be before. */
function todayUTC(): string {
    return new Date().toISOString().slice(0, 10);
}

/**
 * The BizApps Common organizations the user belongs to, read as `readAs` (the system user).
 * @throws when a lookup fails, so the caller can fail closed.
 */
export async function OrganizationsOfUser(
    provider: IMetadataProvider,
    runViewProvider: IRunViewProvider | undefined,
    user: UserInfo,
    readAs: UserInfo,
): Promise<string[]> {
    const people = await PeopleForUser(provider, runViewProvider, user, readAs);
    if (people.length === 0) return [];
    const types = ORGANIZATION_RELATIONSHIP_TYPES.map((t) => `'${t}'`).join(', ');
    const filter = [
        'ToOrganizationID IS NOT NULL',
        `Status = 'Active'`,
        `(EndDate IS NULL OR EndDate >= '${todayUTC()}')`,
        `RelationshipType IN (${types})`,
        `FromPersonID IN (${people.map((id) => GuidLiteral(id, 'PersonID')).join(', ')})`,
    ].join(' AND ');
    const res = await new RunView(runViewProvider).RunView<{ ToOrganizationID: string }>(
        { EntityName: RELATIONSHIPS_ENTITY, ExtraFilter: filter, Fields: ['ToOrganizationID'], ResultType: 'simple', BypassCache: true, IgnoreMaxRows: true },
        readAs,
    );
    if (!res?.Success) throw new Error(res?.ErrorMessage ?? 'the organization membership lookup returned no result');
    return (res.Results ?? []).map((r) => r.ToOrganizationID).filter((id): id is string => !!id);
}

/**
 * Whether the caller may make an update that touches every organization `organizationsTouched` resolves
 * (a task's old and new organization, or the organizations of an assignment's old and new task). It is
 * resolved only when the answer depends on it. A null entry is a row of no organization, which a holder
 * of a scoped role reaches only through an unfiltered grant. A caller who holds no scoped role gets
 * true: their own roles' row filters decide the update.
 * @throws when a lookup fails, so the caller can fail closed.
 */
export async function MayUpdateAcrossOrganizations(
    ctx: OrganizationScopeContext,
    organizationsTouched: () => Promise<Array<string | null>>,
): Promise<boolean> {
    if (ctx.Entity.UserExemptFromRowLevelSecurity(ctx.User, EntityPermissionType.Update)) return true;
    if (!SCOPED_TASKS_ROLES.some((role) => HoldsRole(ctx.Provider, ctx.User, role))) return true;
    if (!HoldsRole(ctx.Provider, ctx.User, TASKS_ORGANIZATION_MANAGER_ROLE)) return false;
    const organizationIDs = await organizationsTouched();
    if (organizationIDs.length === 0 || organizationIDs.some((id) => !id)) return false;
    const system = await SystemUserFor(ctx.Provider);
    const mine = await OrganizationsOfUser(ctx.Provider, ctx.RunViewProvider, ctx.User, system);
    return organizationIDs.every((id) => mine.some((m) => UUIDsEqual(m, id)));
}
