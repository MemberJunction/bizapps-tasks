import { ChangeDetectionStrategy, Component, Directive } from '@angular/core';
import { RegisterClass } from '@memberjunction/global';
import { BaseDashboardPart } from '@memberjunction/ng-dashboard-viewer';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import { DescribeWidget, LiveWidgetPart, WIDGET_END, WIDGET_START, WIDGET_STYLES } from './live-widget-part';
import { WidgetReader } from './widget-reader';
import { MEETING_ENTITY } from '@mj-biz-apps/tasks-core';
import { MeetingAgendaComponent, MeetingCardComponent, MeetingListComponent, MeetingFollowUpsComponent, type MeetingRow, type FollowUpModel } from '@mj-biz-apps/tasks-ng-widgets';
import { NextMeeting, UpcomingMeetings, MeetingFollowUps, type MeetingPreview } from './meeting-widget-data';

@Directive()
abstract class MeetingPart<T> extends LiveWidgetPart<T> {
    public readonly EmptyText = 'No upcoming meetings.';

    public OpenMeeting(id: string): void {
        this.EmitPartEvent('meetingSelected', { meetingId: id });
        this.OnOpenTaskById(id, MEETING_ENTITY);
    }
}

export const UPCOMING_MEETINGS_WIDGET_KEY = 'BizAppsMeetings.UpcomingMeetingsWidget';

/** See meetings you organize or attend, grouped by day, with join links and record navigation. */
@RegisterClass(BaseDashboardPart, UPCOMING_MEETINGS_WIDGET_KEY)
@Component({
    selector: 'bizapps-upcoming-meetings-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, MeetingListComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <bizapps-meeting-list [Meetings]="data" [ShowResponse]="false" (Selected)="OpenMeeting($event.id)" />
    ` + WIDGET_END,
})
export class UpcomingMeetingsWidgetPartComponent extends MeetingPart<MeetingRow[]> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        UPCOMING_MEETINGS_WIDGET_KEY, 'Upcoming meetings',
        'See meetings you organize or attend, grouped by day, with join links and record navigation.',
        'fa-solid fa-calendar-days', false,
    );
    protected readonly defaultTitle = 'Upcoming meetings';

    protected read(reader: WidgetReader): Promise<MeetingRow[] | null> {
        return UpcomingMeetings(reader);
    }
}

export const MEETING_FOLLOW_UPS_WIDGET_KEY = 'BizAppsMeetings.MeetingFollowUpsWidget';

/** Open tasks linked to your meetings and agenda items from the last 30 days, ordered by due date. */
@RegisterClass(BaseDashboardPart, MEETING_FOLLOW_UPS_WIDGET_KEY)
@Component({
    selector: 'bizapps-meeting-follow-ups-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, MeetingFollowUpsComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <bizapps-meeting-followups [FollowUps]="data" [CanAdd]="false" (OpenRequested)="OpenTask($event.id)" />
    ` + WIDGET_END,
})
export class MeetingFollowUpsWidgetPartComponent extends LiveWidgetPart<FollowUpModel[]> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        MEETING_FOLLOW_UPS_WIDGET_KEY, 'Meeting follow-ups',
        'Open tasks linked to your meetings and agenda items from the last 30 days, ordered by due date.',
        'fa-solid fa-clipboard-check', false,
    );
    protected readonly defaultTitle = 'Meeting follow-ups';
    public readonly EmptyText = 'No open follow-ups from your recent meetings.';

    protected read(reader: WidgetReader): Promise<FollowUpModel[] | null> {
        return MeetingFollowUps(reader);
    }
}

export const NEXT_MEETING_WIDGET_KEY = 'BizAppsMeetings.NextMeetingWidget';

/** One meeting and its agenda, including the time budget. */
@RegisterClass(BaseDashboardPart, NEXT_MEETING_WIDGET_KEY)
@Component({
    selector: 'bizapps-next-meeting-widget-part',
    standalone: true,
    imports: [SharedGenericModule, MJButtonDirective, MeetingCardComponent, MeetingAgendaComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    styles: [WIDGET_STYLES],
    template: WIDGET_START + `
        <bizapps-meeting-card [Meeting]="data.meeting" (OpenRequested)="OpenMeeting($event.id)" />
        @if (data.agenda; as agenda) {
            <bizapps-meeting-agenda [Items]="agenda" [MeetingMinutes]="data.minutes" [CanEdit]="false" />
        }
    ` + WIDGET_END,
})
export class NextMeetingWidgetPartComponent extends MeetingPart<MeetingPreview> {
    public static readonly WidgetDiscoveryMetadata = DescribeWidget(
        NEXT_MEETING_WIDGET_KEY, 'Next meeting',
        'Preview your next meeting, its agenda, presenters and planned duration.',
        'fa-solid fa-calendar-day', false,
    );
    protected readonly defaultTitle = 'Next meeting';

    protected read(reader: WidgetReader): Promise<MeetingPreview | null> {
        return NextMeeting(reader);
    }
}
