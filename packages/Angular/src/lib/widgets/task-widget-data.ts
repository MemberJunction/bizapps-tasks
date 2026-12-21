import { Directive } from '@angular/core';
import { UUIDsEqual } from '@memberjunction/global';
import {
    BuildWbsTree, ComputeWbsSummary, TASKS_ENGINE_ENTITIES,
    type ProjectSubtreeAssignmentRow, type ProjectSubtreeDependencyRow, type ProjectSubtreeTaskRow,
    type TaskWbsSummaryMetrics,
} from '@mj-biz-apps/tasks-core';
import type { TaskWidgetAssignee, TaskWidgetItem, TaskWidgetTypeStatus } from '@mj-biz-apps/tasks-ng-widgets';
import { MapTaskTypeStatusesToWidget } from '../tasks-engine.helper';
import { RoleAssigneeName } from '../role-assignees';
import { IdFilters, WidgetReader } from './widget-reader';
import { LiveWidgetPart } from './live-widget-part';

const { Tasks, TaskAssignments, TaskDependencies, People } = TASKS_ENGINE_ENTITIES;
const fields = [
    'ID', 'Name', 'Description', 'Status', 'Priority', 'StartedAt', 'DueAt', 'PercentComplete',
    'HoursEstimated', 'LoggedMinutes', 'ParentID', 'TypeID', 'Type', 'TaskTypeStatusID', 'TaskTypeStatus',
    'CategoryID', 'Category', 'OrganizationID', 'Organization', 'Sequence', 'BlockedReason',
];

export interface TaskViewData {
    Items: TaskWidgetItem[];
    Dependencies: readonly ProjectSubtreeDependencyRow[];
    Summary: TaskWbsSummaryMetrics | null;
    Statuses: TaskWidgetTypeStatus[];
}

type Scope = 'personal' | 'visible' | 'projects';
type Details = 'summary' | 'assignments' | 'timeline' | 'board' | 'milestones';

async function taskFilters(reader: WidgetReader, scope: Scope): Promise<string[]> {
    if (scope === 'visible') return ["Status <> 'Cancelled'"];
    const mine = IdFilters('ID', await reader.PersonalIds());
    if (scope === 'personal') return mine.map(filter => filter + " AND Status <> 'Cancelled'");
    const active = await reader.Rows<{ ID: string; RootParentID: string | null }>(
        Tasks, ['ID', 'RootParentID'], mine.map(filter => filter + " AND Status NOT IN ('Completed','Cancelled')"));
    const roots = active.map(task => task.RootParentID || task.ID);
    const descendants = IdFilters('RootParentID', roots);
    return IdFilters('ID', roots).map((root, index) =>
        '(' + root + ' OR ' + descendants[index] + ") AND Status <> 'Cancelled'");
}

export async function RelatedRows(reader: WidgetReader, ids: string[], details: Details) {
    const filters = IdFilters('TaskID', ids);
    const assignments = reader.CanRead(TaskAssignments)
        ? filters.map(ExtraFilter => ({ EntityName: TaskAssignments, ExtraFilter,
            Fields: ['ID', 'TaskID', 'AssigneeEntityID', 'AssigneeRecordID', 'RoleID', 'Status'] })) : [];
    const dependencies = details === 'timeline' && reader.CanRead(TaskDependencies)
        ? filters.map(ExtraFilter => ({ EntityName: TaskDependencies, ExtraFilter,
            Fields: ['ID', 'TaskID', 'DependsOnTaskID', 'DependencyType'] })) : [];
    const rows = await reader.Batch([...assignments, ...dependencies]);
    return {
        Assignments: rows.slice(0, assignments.length).flat() as ProjectSubtreeAssignmentRow[],
        Dependencies: rows.slice(assignments.length).flat() as ProjectSubtreeDependencyRow[],
    };
}

export async function AssigneesByTask(reader: WidgetReader, rows: readonly ProjectSubtreeAssignmentRow[]) {
    const result = new Map<string, TaskWidgetAssignee[]>();
    if (!rows.length) return result;
    const peopleId = reader.Provider.EntityByName(People)?.ID;
    const personIds = rows.filter(row => UUIDsEqual(row.AssigneeEntityID, peopleId)).map(row => row.AssigneeRecordID);
    const names = await reader.Engine.GetOrLoadPeopleByIds(personIds, reader.Provider, reader.User);
    for (const row of rows) {
        const role = RoleAssigneeName(row.AssigneeEntityID, row.AssigneeRecordID, reader.Provider);
        const name = role || names.get(row.AssigneeRecordID.toLowerCase())?.FullName;
        if (!name) continue;
        const key = row.TaskID.toLowerCase();
        const list = result.get(key) ?? [];
        list.push({ DisplayName: name, RecordID: row.AssigneeRecordID, IsRole: !!role, Status: row.Status,
            EntityName: role ? 'MJ: Roles' : People });
        result.set(key, list);
    }
    return result;
}

/** Project placements reuse the engine bundle. Free-standing queries remain uncached. */
@Directive()
export abstract class TaskViewPart extends LiveWidgetPart<TaskViewData> {
    public readonly EmptyText = 'No tasks to show.';
    protected readonly scope: Scope = 'visible';
    protected readonly details: Details = 'assignments';
    private forceRefresh = false;

    public override Reload(): void {
        this.forceRefresh = true;
        super.Reload();
    }

    private get needsAssignments(): boolean {
        return this.details !== 'summary' && this.details !== 'milestones';
    }

    protected async read(reader: WidgetReader): Promise<TaskViewData | null> {
        reader.Require(Tasks);
        const root = this.scope === 'personal' ? null : this.idSetting('rootTaskId');
        const forceRefresh = this.forceRefresh;
        this.forceRefresh = false;
        const bundle = root
            ? await reader.Engine.LoadProjectSubtree(root, { provider: reader.Provider, forceRefresh })
            : await this.loadRows(reader);
        const rows = bundle.Tasks.filter(row => row.Status !== 'Cancelled');
        if (!rows.length) return null;
        const names = await AssigneesByTask(reader, this.needsAssignments ? bundle.Assignments : []);
        const items = rows.map(row => ({
            ...row, TaskTypeName: row.Type, TaskTypeStatusName: row.TaskTypeStatus,
            CategoryName: row.Category, OrganizationName: row.Organization, Assignees: names.get(row.ID.toLowerCase()),
        }));
        if (this.details === 'board') await reader.Engine.Config(false, reader.User, reader.Provider);
        return {
            Items: items,
            Dependencies: bundle.Dependencies,
            Summary: this.details === 'summary' ? ComputeWbsSummary(BuildWbsTree(items)) : null,
            Statuses: this.details === 'board' ? MapTaskTypeStatusesToWidget(reader.Engine.ActiveTypeStatuses) : [],
        };
    }

    private async loadRows(reader: WidgetReader) {
        const filters = await taskFilters(reader, this.scope);
        const tasks = await reader.Rows<ProjectSubtreeTaskRow>(Tasks, fields, filters);
        if (!this.needsAssignments) return { Tasks: tasks, Assignments: [], Dependencies: [] };
        const related = await RelatedRows(reader, tasks.map(task => task.ID), this.details);
        return { Tasks: tasks, ...related };
    }
}
