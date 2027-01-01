import type { IMetadataProvider } from '@memberjunction/core';
import { IsValidUUID } from '@memberjunction/global';
import { GuidLiteral, ResolveTaskUiArchetype, ShouldShowAdaptiveSpotlight } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import type {
    TaskAdaptiveSpotlightInput, TaskOkrCheckInSubmitEvent, TaskOkrMetricSnapshot, TaskWidgetItem,
} from '@mj-biz-apps/tasks-ng-widgets';
import type { ApprovalRow } from '../components/approval-inbox/approval-inbox.component';
import { TASKS_ENTITY_NAME } from '../role-assignees';
import { CHECK_INS, SaveTaskCheckIn } from '../save-task-check-in';
import { ResolveTaskRecordLinksFromRows, type TaskLinkRow } from '../task-record-links';
import { IdFilters, WidgetReader } from './widget-reader';

const active = " AND Status NOT IN ('Completed','Cancelled')";
const due = (date: string | Date | null | undefined) => date ? new Date(date).getTime() : Infinity;

export async function ConnectedTasks(reader: WidgetReader, entityName: string | null, recordId: string | null) {
    if (!!entityName !== !!recordId) throw new Error('Set both the linked entity name and record ID.');
    const entity = entityName ? reader.Provider.EntityByName(entityName) : null;
    if (entityName && !entity) throw new Error('Linked entity not found.');
    if (entity) reader.Require(entity.Name);
    const filters = entity && recordId
        ? ['EntityID = ' + GuidLiteral(entity.ID, 'Entity') + ' AND RecordUUID = ' + GuidLiteral(recordId, 'Record')]
        : IdFilters('TaskID', await reader.PersonalIds());
    const rows = await reader.Rows<TaskLinkRow>('MJ_BizApps_Tasks: Task Links',
        ['TaskID', 'EntityID', 'RecordID', 'Description'], filters);
    const readable = rows.filter(row => {
        const target = reader.Provider.EntityByID(row.EntityID);
        return target && reader.CanRead(target.Name) && IsValidUUID(row.RecordID);
    });
    const tasks = await reader.Rows<TaskWidgetItem>(TASKS_ENTITY_NAME,
        ['ID', 'Name', 'Priority', 'Status', 'DueAt', 'PercentComplete'],
        IdFilters('ID', readable.map(link => link.TaskID)).map(filter => filter + " AND Status <> 'Cancelled'"));
    if (!tasks.length) return null;
    const links = await ResolveTaskRecordLinksFromRows(readable, reader.Provider);
    return tasks.map(task => ({
        ...task, LinkedRecords: links.get(task.ID.toLowerCase())?.map(link => ({
            EntityName: link.EntityName, RecordID: link.RecordID, DisplayName: link.Name,
        })),
    }));
}

/** Resolve pending decisions through first-class views, including terminal outcomes on still-open tasks. */
export async function ApprovalQueue(reader: WidgetReader): Promise<ApprovalRow[] | null> {
    await reader.Engine.Config(false, reader.User, reader.Provider);
    const types = new Set(reader.Engine.TaskTypes.filter(type => type.IsApproval).map(type => type.ID.toLowerCase()));
    const ids = await reader.PersonalIds(true);
    if (!ids.length || !types.size) return null;
    const tasks = IdFilters('ID', ids).map(filter => ({
        EntityName: TASKS_ENTITY_NAME, ExtraFilter: filter + active,
        Fields: ['ID', 'TypeID', 'Name', 'Description', 'Priority', 'DueAt', 'Status', 'OrganizationID', 'Organization', '__mj_CreatedAt'],
    }));
    const decisions = IdFilters('TaskID', ids).map(ExtraFilter => ({
        EntityName: 'MJ_BizApps_Tasks: Task Decisions', ExtraFilter, Fields: ['TaskID', 'OutcomeID'],
    }));
    const [outcomes, ...results] = await reader.Batch([
        { EntityName: 'MJ_BizApps_Tasks: Task Decision Outcomes', ExtraFilter: 'IsTerminal = 1', Fields: ['ID'] },
        ...tasks, ...decisions,
    ]);
    const terminal = new Set((outcomes as { ID: string }[]).map(row => row.ID.toLowerCase()));
    const history = results.slice(tasks.length).flat() as { TaskID: string; OutcomeID: string }[];
    const decided = new Set(history.filter(row => terminal.has(row.OutcomeID.toLowerCase())).map(row => row.TaskID.toLowerCase()));
    const queue = (results.slice(0, tasks.length).flat() as (ApprovalRow & { TypeID: string })[])
        .filter(row => types.has(row.TypeID.toLowerCase()) && !decided.has(row.ID.toLowerCase()));
    return queue.length ? queue : null;
}

type FocusTask = Pick<mjBizAppsTasksTaskEntity, 'ID' | 'Name' | 'TypeID' | 'Status' | 'DueAt' | 'PercentComplete' |
    'HoursEstimated' | 'HoursActual' | 'BlockedReason' | 'PredictedSLARiskBand' | 'PredictedSLABreachProbability'>;

export async function Spotlight(reader: WidgetReader): Promise<TaskAdaptiveSpotlightInput | null> {
    const filters = IdFilters('ID', await reader.PersonalIds()).map(filter => filter + active);
    const rows = await reader.Rows<FocusTask>(TASKS_ENTITY_NAME, ['ID', 'Name', 'TypeID', 'Status', 'DueAt',
        'PercentComplete', 'HoursEstimated', 'HoursActual', 'BlockedReason', 'PredictedSLARiskBand',
        'PredictedSLABreachProbability'], filters);
    await reader.Engine.Config(false, reader.User, reader.Provider);
    for (const row of rows.sort((a, b) => due(a.DueAt) - due(b.DueAt))) {
        const archetype = ResolveTaskUiArchetype(reader.Engine.TaskTypeById(row.TypeID));
        if (archetype === 'approval' || archetype === 'key-result') continue;
        if (!ShouldShowAdaptiveSpotlight(archetype, row)) continue;
        if (row.Status !== 'Blocked' && !row.BlockedReason?.trim() && due(row.DueAt) >= Date.now() &&
            row.PredictedSLARiskBand !== 'High' && row.PredictedSLARiskBand !== 'Critical') continue;
        return { ...row, TaskID: row.ID, TaskName: row.Name, Archetype: archetype, BlockingDependencyNames: [] };
    }
    return null;
}

type Metric = TaskOkrMetricSnapshot & { Name: string };
export interface MetricQueue {
    Items: Metric[];
    Selected: Metric;
    CanCreate: boolean;
}

export async function Metrics(reader: WidgetReader): Promise<MetricQueue | null> {
    const filters = IdFilters('ID', await reader.PersonalIds()).map(filter => filter + active);
    const rows = await reader.Rows<Omit<Metric, 'TaskID'> & { ID: string; TypeID: string }>(TASKS_ENTITY_NAME,
        ['ID', 'Name', 'TypeID', 'BaselineValue', 'TargetValue', 'CurrentValue', 'UnitOfMeasure', 'MetricDirection',
            'PercentComplete', 'HealthStatus', 'ConfidenceScore', 'PlanningPeriod', 'CheckInCadence',
            'LastCheckInAt', 'NextCheckInDueAt'], filters);
    await reader.Engine.Config(false, reader.User, reader.Provider);
    const items = rows.filter(row => ResolveTaskUiArchetype(reader.Engine.TaskTypeById(row.TypeID),
        { TargetValue: row.TargetValue }) === 'key-result')
        .map(row => ({ ...row, TaskID: row.ID }))
        .sort((a, b) => due(a.NextCheckInDueAt) - due(b.NextCheckInDueAt));
    const canCreate = reader.Provider.EntityByName(CHECK_INS)?.GetUserPermisions(reader.User)?.CanCreate;
    return items.length ? { Items: items, Selected: items[0], CanCreate: !!canCreate } : null;
}

export async function SaveMetric(provider: IMetadataProvider, metric: Metric, event: TaskOkrCheckInSubmitEvent) {
    const person = await new WidgetReader(provider).Person();
    if (!await SaveTaskCheckIn(provider, person, metric, event)) throw new Error('Could not save the check-in.');
}
