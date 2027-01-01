import { RunView, type IMetadataProvider, type RunViewParams, type UserInfo } from '@memberjunction/core';
import { GuidLiteral, TasksEngineBase, TasksLimitsResolver } from '@mj-biz-apps/tasks-core';
import { NO_PERSON_MESSAGE, PEOPLE_ENTITY, ResolveCurrentPersonID } from '../current-person';
import { CurrentUserRoleIDs, LoadAssignedTaskIDs, LoadMyWorkTaskIDs, TASK_ASSIGNMENTS_ENTITY, TASKS_ENTITY_NAME } from '../role-assignees';
import { RunViewsBatch } from '../tasks-engine.helper';

/** Build independent queries for a deduplicated ID set. Empty input never widens the query. */
export function IdFilters(field: 'ID' | 'RootParentID' | 'TaskID' | 'MeetingID' | 'RecordUUID', ids: readonly string[]): string[] {
    const size = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.SqlInClauseChunkSize;
    const unique = [...new Set(ids.map(id => id.toLowerCase()))];
    const filters: string[] = [];
    for (let i = 0; i < unique.length; i += size) {
        const literals = unique.slice(i, i + size).map(id => GuidLiteral(id, field));
        filters.push(field + ' IN (' + literals.join(',') + ')');
    }
    return filters;
}

/** Short-lived reader bound to one provider/user for one widget refresh. */
export class WidgetReader {
    public readonly Engine = TasksEngineBase.Instance;
    public readonly User: UserInfo;
    private readonly rv: RunView;

    constructor(public readonly Provider: IMetadataProvider) {
        this.User = Provider.CurrentUser;
        this.rv = RunView.FromMetadataProvider(Provider);
    }

    public CanRead(entity: string): boolean {
        return this.Engine.CanReadEntity(entity, this.Provider, this.User);
    }

    public Require(entity: string): void {
        if (!this.CanRead(entity)) throw new Error('Read access is required for ' + entity + '.');
    }

    public async Person(): Promise<string> {
        this.Require(PEOPLE_ENTITY);
        const id = await ResolveCurrentPersonID(this.User, this.Provider);
        if (!id) throw new Error(NO_PERSON_MESSAGE);
        return id;
    }

    public async PersonalIds(assignmentsOnly = false): Promise<string[]> {
        this.Require(TASK_ASSIGNMENTS_ENTITY);
        this.Require(TASKS_ENTITY_NAME);
        const load = assignmentsOnly ? LoadAssignedTaskIDs : LoadMyWorkTaskIDs;
        const result = await load(await this.Person(), CurrentUserRoleIDs(this.User), this.Provider, true);
        if (!result.Success) throw new Error(result.ErrorMessage || 'Could not read task assignments.');
        return result.TaskIDs;
    }

    public async Batch(views: (RunViewParams & { EntityName: string; Fields: string[] })[]): Promise<object[][]> {
        if (this.User.ID !== this.Provider.CurrentUser.ID) throw new Error('The current user changed. Retry the request.');
        const queries = views.map(view => {
            this.Require(view.EntityName);
            return { ...view, ResultType: 'simple' as const, BypassCache: true };
        });
        const results = await RunViewsBatch(this.rv, queries);
        return queries.map((query, index) => {
            const result = results[index];
            if (!result?.Success) throw new Error(result?.ErrorMessage || 'Could not load ' + query.EntityName + '.');
            return result.Results ?? [];
        });
    }

    public async Rows<T extends object>(entity: string, fields: string[], filters: string[]): Promise<T[]> {
        const rows = await this.Batch(filters.map(ExtraFilter => ({ EntityName: entity, Fields: fields, ExtraFilter })));
        return rows.flat() as T[];
    }
}
