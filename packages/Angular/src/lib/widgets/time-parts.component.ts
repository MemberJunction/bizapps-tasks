import { ChangeDetectionStrategy, Component, Directive } from '@angular/core';
import { RegisterClass } from '@memberjunction/global';
import { BaseDashboardPart } from '@memberjunction/ng-dashboard-viewer';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import { DescribeWidget, LiveWidgetPart, WIDGET_END, WIDGET_START, WIDGET_STYLES } from './live-widget-part';
import { WidgetReader } from './widget-reader';
import { AddDays, TodayIn } from '@mj-biz-apps/common-entities';
import { FormatDurationClock, GuidLiteral, TasksSettings } from '@mj-biz-apps/tasks-core';
import { RunningTimerChipComponent, type ActiveTimerSnapshot } from '../components/running-timer-chip/running-timer-chip.component';

interface TimeEntry {
    TaskID: string;
    Task: string | null;
    Minutes: number;
}

interface TimeData {
    Timer?: ActiveTimerSnapshot;
    Entries: TimeEntry[];
    Total: number;
}

const CHIP = `
    @if (data.Timer; as timer) {
        <bizapps-running-timer-chip [Snapshot]="timer" [Provider]="ProviderToUse" [ReadOnly]="IsReadOnly"
            (OpenTaskRequested)="OpenTask($event)" (TimerStopped)="Changed($event)" />
    } @else {
        <p>No timer running.</p>
    }
`;
const TIMER = WIDGET_START + CHIP + WIDGET_END;
const TIME_SUMMARY = WIDGET_START + CHIP + `
    <p>Last seven days · <strong>{{ Clock(data.Total) }}</strong></p>
    @for (entry of data.Entries; track entry.TaskID) {
        <div class="controls">
            <button type="button" mjButton variant="flat" (click)="OpenTask(entry.TaskID)">{{ entry.Task || 'Open task' }}</button>
            <strong>{{ Clock(entry.Minutes) }}</strong>
        </div>
    }
` + WIDGET_END;

@Directive()
abstract class TimePart extends LiveWidgetPart<TimeData> {
    protected readonly includeEntries: boolean = false;
    public readonly Clock = FormatDurationClock;
    public get EmptyText(): string {
        return this.includeEntries ? 'No time logged in the last seven days and no timer running.' : 'No timer running.';
    }

    protected async read(reader: WidgetReader): Promise<TimeData | null> {
        await TasksSettings.Load(reader.Provider);
        if (!TasksSettings.TimeTrackingEnabled(reader.Provider)) throw new Error('Time tracking is disabled.');
        const person = 'PersonID = ' + GuidLiteral(await reader.Person(), 'Person');
        const today = TodayIn(this.HostContext?.timezone || Intl.DateTimeFormat().resolvedOptions().timeZone);
        const views = [{
            EntityName: 'MJ_BizApps_Tasks: Task Timers', ExtraFilter: person,
            Fields: ['ID', 'TaskID', 'Task', 'PersonID', 'StartedAt', 'Notes', 'IsBillable'],
        }];
        if (this.includeEntries) views.push({
            EntityName: 'MJ_BizApps_Tasks: Task Time Entries',
            ExtraFilter: person + " AND WorkDate >= '" + AddDays(today, -6) + "' AND WorkDate <= '" + today + "'",
            Fields: ['TaskID', 'Task', 'Minutes'],
        });
        const [timers, entries = []] = await reader.Batch(views);
        if (!timers.length && !entries.length) return null;
        const totals = new Map<string, TimeEntry>();
        let total = 0;
        for (const entry of entries as TimeEntry[]) {
            const id = entry.TaskID.toLowerCase();
            total += entry.Minutes;
            totals.set(id, { ...entry, Minutes: (totals.get(id)?.Minutes ?? 0) + entry.Minutes });
        }
        return { Timer: timers[0] as ActiveTimerSnapshot, Entries: [...totals.values()].sort((a, b) => b.Minutes - a.Minutes), Total: total };
    }
}

export const MY_TIME_WIDGET_KEY = 'BizAppsTasks.MyTimeWidget';

/** Review the last seven days of logged time by task and manage your active timer. */
@RegisterClass(BaseDashboardPart, MY_TIME_WIDGET_KEY)
@Component({
    selector: 'bizapps-my-time-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, RunningTimerChipComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: TIME_SUMMARY,
})
export class MyTimeWidgetPartComponent extends TimePart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        MY_TIME_WIDGET_KEY, 'My time',
        'Review the last seven days of logged time by task and manage your active timer.',
        'fa-solid fa-clock', true,
    );
    protected readonly defaultTitle = 'My time';
    protected override readonly includeEntries = true;
}

export const RUNNING_TIMER_WIDGET_KEY = 'BizAppsTasks.RunningTimerWidget';

/** See elapsed time, open the timed task, stop and log time or discard the running timer. */
@RegisterClass(BaseDashboardPart, RUNNING_TIMER_WIDGET_KEY)
@Component({
    selector: 'bizapps-running-timer-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, RunningTimerChipComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: TIMER,
})
export class RunningTimerWidgetPartComponent extends TimePart {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        RUNNING_TIMER_WIDGET_KEY, 'Running timer',
        'See elapsed time, open the timed task, stop and log time or discard the running timer.',
        'fa-solid fa-stopwatch', false,
    );
    protected readonly defaultTitle = 'Running timer';
}
