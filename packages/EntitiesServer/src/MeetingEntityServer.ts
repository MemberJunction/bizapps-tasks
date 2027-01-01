import { BaseEntity, LogError, RunView, ValidationErrorInfo, ValidationErrorType, WellKnownUserSource, type EntityDeleteOptions, type EntitySaveOptions, type IMetadataProvider, type UserInfo, type ValidationResult } from '@memberjunction/core';
import type { MJMeetingProviderEntity } from '@memberjunction/core-entities';
import {
    ResolveMeetingProviderDriver,
    type BaseMeetingProvider,
    type PlatformMeetingInput,
} from '@memberjunction/meeting-providers';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsTasksMeetingAttendeeEntity, mjBizAppsTasksMeetingEntity, mjBizAppsTasksMeetingSeriesEntity, mjBizAppsTasksMeetingTypeEntity } from '@mj-biz-apps/tasks-entities';
import {
    CORE_MEETING_PROVIDER_ENTITY,
    MEETING_ATTENDEE_ENTITY,
    MEETING_ENTITY,
    MEETING_SERIES_ENTITY,
    MEETING_TYPE_ENTITY,
    PEOPLE_ENTITY,
    TasksLimitsResolver,
    TasksSettings,
    callerAdministersMeetings,
    callerIsOrganizer,
    isMeetingStatus,
    isOrganizerOnlyMove,
    isValidTimeZone,
    meetingStatusMoveRefusal,
    meetingTimeProblem,
    personIdForUser,
    type MeetingStatus,
} from '@mj-biz-apps/tasks-core';
import { BusinessTimeZoneEngine } from '@mj-biz-apps/common-entities';
import { capturePostCommitToken, runAfterCommit } from './after-commit.js';
import { MeetingCalendarSyncService } from './calendar/MeetingCalendarSyncService.js';
import { NormalizeMeetingICalUID } from './calendar/ical-uid.js';
import { wakeMeetingParticipantsForTranscript } from './cos-wake-helpers.js';
import { callerOwnsMeeting, meetingCaller, valueBefore } from './meeting-caller.js';

const fail = (result: ValidationResult, field: string, message: string): ValidationResult => {
    result.Success = false;
    result.Errors.push(new ValidationErrorInfo(field, message, null, ValidationErrorType.Failure));
    return result;
};

/**
 * The rules a meeting keeps whoever saves it (the meetings plan, § 3): its times and zone; its status moving forward,
 * with starting, ending and cancelling the organizer's (or an administrator's); the stamps those moves leave;
 * its organizer's attendee row, kept in step with OrganizerPersonID; and, after the commit, the video provider told of
 * a cancellation.
 */
@RegisterClass(BaseEntity, MEETING_ENTITY)
export class MeetingEntityServer extends mjBizAppsTasksMeetingEntity {
    private get metadataProvider(): IMetadataProvider {
        return this.ProviderToUse as unknown as IMetadataProvider;
    }

    private get statusBefore(): MeetingStatus | null {
        if (!this.IsSaved) return null;
        const field = this.Fields.find((f) => f.CodeName === 'Status');
        const old = field?.Dirty ? field.OldValue : this.Status;
        return typeof old === 'string' && isMeetingStatus(old) ? old : null;
    }

    private isServerClearingVideo = false;

    private get isMaintainedBySync(): boolean {
        return Boolean(
            (this as { MaintainedByVideoSync?: boolean; MaintainedByCalendarSync?: boolean }).MaintainedByVideoSync ||
                (this as { MaintainedByVideoSync?: boolean; MaintainedByCalendarSync?: boolean }).MaintainedByCalendarSync,
        );
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const timeProblem = meetingTimeProblem(this.StartsAt, this.EndsAt, this.TimeZone);
        if (timeProblem) return fail(result, timeProblem.includes('zone') ? 'TimeZone' : 'EndsAt', timeProblem);
        if ((this.SeriesID == null) !== (this.OccurrenceStartsAt == null)) {
            return fail(result, 'OccurrenceStartsAt', 'An occurrence of a series names its series and its slot together; a meeting of its own has neither.');
        }
        if (!this.isMaintainedBySync && !this.isServerClearingVideo) {
            const videoMeetingField = this.Fields.find((f) => f.CodeName === 'VideoMeetingID');
            if ((!this.IsSaved && this.VideoMeetingID != null && this.VideoMeetingID !== '') || (this.IsSaved && videoMeetingField?.Dirty)) {
                return fail(result, 'VideoMeetingID', 'VideoMeetingID is maintained by the video provider integration and cannot be changed directly.');
            }
            const dialInField = this.Fields.find((f) => f.CodeName === 'DialInDetails');
            if ((!this.IsSaved && this.DialInDetails != null && this.DialInDetails !== '') || (this.IsSaved && dialInField?.Dirty)) {
                return fail(result, 'DialInDetails', 'DialInDetails is maintained by the video provider integration and cannot be changed directly.');
            }
            const joinUrlField = this.Fields.find((f) => f.CodeName === 'VideoJoinURL');
            if (this.MeetingProviderID != null && this.MeetingProviderID !== '') {
                if ((!this.IsSaved && this.VideoJoinURL != null && this.VideoJoinURL !== '') || (this.IsSaved && joinUrlField?.Dirty)) {
                    return fail(result, 'VideoJoinURL', 'VideoJoinURL is maintained by the selected meeting provider; clear MeetingProviderID to enter a custom join link.');
                }
            }
        }
        // H2/H3: Trusted correlation foreign keys (`SchedulingBookingID`, `CoreMeetingID`) are
        // maintained by scheduling/MJ Meet bridges and cannot be altered by ordinary API writes —
        // even during a video-provider change (`isServerClearingVideo`).
        if (!this.isMaintainedBySync) {
            const bookingField = this.Fields.find((f) => f.CodeName === 'SchedulingBookingID');
            if ((!this.IsSaved && this.SchedulingBookingID != null && this.SchedulingBookingID !== '') || (this.IsSaved && bookingField?.Dirty)) {
                return fail(result, 'SchedulingBookingID', 'SchedulingBookingID is maintained by the scheduling booking integration and cannot be changed directly.');
            }
            const coreMeetingField = this.Fields.find((f) => f.CodeName === 'CoreMeetingID');
            if ((!this.IsSaved && this.CoreMeetingID != null && this.CoreMeetingID !== '') || (this.IsSaved && coreMeetingField?.Dirty)) {
                return fail(result, 'CoreMeetingID', 'CoreMeetingID is maintained by the MJ Meet integration and cannot be changed directly.');
            }
        }
        const before = this.statusBefore;
        if (before && before !== this.Status) {
            const isSystemAutoComplete =
                before === 'Scheduled' &&
                this.Status === 'Completed' &&
                (this.isMaintainedBySync ||
                    (Boolean(this.ContextCurrentUser) &&
                        callerAdministersMeetings(this.metadataProvider, this.ContextCurrentUser)));
            const refusal = isSystemAutoComplete ? null : meetingStatusMoveRefusal(before, this.Status);
            if (refusal) return fail(result, 'Status', refusal);
            if (!this.isMaintainedBySync && isOrganizerOnlyMove(before, this.Status) && !(await this.callerMayRun())) {
                const verb = this.Status === 'InProgress' ? 'starts' : this.Status === 'Completed' ? 'ends' : 'cancels';
                return fail(result, 'Status', `Only the organizer ${verb} a meeting.`);
            }
        }
        // The meeting itself is the organizer's to make and change (§ 3), over the API as in the app;
        // after-commit video provisioning and inbound calendar sync updates are system-maintained.
        if (!this.isMaintainedBySync) {
            const caller = await meetingCaller(this.metadataProvider, this.ContextCurrentUser);
            if (!caller.administers) {
                if (!this.IsSaved) {
                    if (!callerOwnsMeeting(caller, this.OrganizerPersonID)) return fail(result, 'OrganizerPersonID', 'A meeting is organized by the person who schedules it.');
                } else if (!callerOwnsMeeting(caller, this.organizerBefore)) {
                    return fail(result, 'OrganizerPersonID', 'Only the organizer changes a meeting.');
                }
            }
            // An occurrence joins a series only at its organizer's hand: nobody slips a meeting of their own into someone else's series
            const seriesField = this.Fields.find((f) => f.CodeName === 'SeriesID');
            if (this.SeriesID && (!this.IsSaved || seriesField?.Dirty)) {
                const series = await this.metadataProvider.GetEntityObject<mjBizAppsTasksMeetingSeriesEntity>(MEETING_SERIES_ENTITY, this.ContextCurrentUser);
                if (!(await series.Load(this.SeriesID))) return fail(result, 'SeriesID', 'The series was not found, or you may not see it.');
                if (!callerOwnsMeeting(caller, series.OrganizerPersonID)) return fail(result, 'SeriesID', 'Only the organizer of a series adds a meeting to it.');
            }
        }
        return result;
    }

    /** The organizer the database holds, before this save changed it. */
    private get organizerBefore(): string {
        const field = this.Fields.find((f) => f.CodeName === 'OrganizerPersonID');
        return field?.Dirty ? String(field.OldValue ?? '') : this.OrganizerPersonID;
    }

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const postCommitToken = capturePostCommitToken(this.ProviderToUse);
        const isNew = !this.IsSaved;
        const before = this.statusBefore;
        const maintainedBySync = this.isMaintainedBySync;
        await this.stampDefaults(isNew);

        // Normalize ICalUID via canonical surrogate-safe lowercase/SHA-256 keyer on Save (M4).
        if (this.EntityInfo?.Fields?.some((f) => f.CodeName === 'ICalUID')) {
            const rawIcal = this.ICalUID;
            if (typeof rawIcal === 'string') {
                this.ICalUID = NormalizeMeetingICalUID(rawIcal);
            }
        }

        const meetingProviderIdBefore = isNew ? null : valueBefore(this, 'MeetingProviderID');
        const videoMeetingIdBefore = isNew ? null : valueBefore(this, 'VideoMeetingID');
        const providerChanged =
            !isNew &&
            (meetingProviderIdBefore ?? '').toLowerCase() !== (this.MeetingProviderID ?? '').toLowerCase();
        const joinUrlField = this.Fields.find((f) => f.CodeName === 'VideoJoinURL');
        const callerTypedCustomJoinUrl = Boolean(joinUrlField?.Dirty && !this.MeetingProviderID && this.VideoJoinURL);
        const videoDetailsChanged = !isNew && this.hasVideoDetailsDirty();

        if (providerChanged && !maintainedBySync && (videoMeetingIdBefore || meetingProviderIdBefore)) {
            this.isServerClearingVideo = true;
            this.VideoMeetingID = null;
            this.DialInDetails = null;
            if (!callerTypedCustomJoinUrl) {
                this.VideoJoinURL = null;
            }
        }

        let saved = false;
        try {
            // A refused save leaves no stamp behind: the base class validates again inside Save and reports the refusal
            if ((await this.ValidateAsync()).Success) this.stampStatusTimes(before);
            saved = await super.Save(options);
        } finally {
            this.isServerClearingVideo = false;
        }
        if (!saved) return false;

        const cancelling = this.Status === 'Cancelled' && before !== 'Cancelled';
        const videoMeetingId = this.VideoMeetingID;
        const meetingProviderId = this.MeetingProviderID;
        const organizerPersonIdForVideo = this.OrganizerPersonID;

        try {
            await this.ensureOrganizerAttendee();
        } catch (error) {
            LogError(`MeetingEntityServer: the organizer's attendee row of meeting ${this.ID} was not kept in step: ${error instanceof Error ? error.message : String(error)}`);
        }

        const meetingId = this.ID;
        const shouldSyncCalendar = !maintainedBySync && this.Status !== 'Draft' && Boolean(this.metadataProvider.Applications?.length);
        const runCalendarSyncIfConfigured = async (): Promise<void> => {
            if (!shouldSyncCalendar) return;
            await TasksSettings.Load(this.metadataProvider, this.ContextCurrentUser);
            if (!TasksSettings.DefaultCalendarProviderName(this.metadataProvider)) return;
            await new MeetingCalendarSyncService(this.metadataProvider).syncMeeting(meetingId, this.ContextCurrentUser);
        };
        const runVideoStepSafely = async (label: string, step: () => Promise<void>): Promise<void> => {
            try {
                await step();
            } catch (error) {
                LogError(`MeetingEntityServer: ${label} failed: ${error instanceof Error ? error.message : String(error)}`);
            }
        };

        if (cancelling && (meetingProviderIdBefore ?? meetingProviderId) && (videoMeetingIdBefore ?? videoMeetingId)) {
            const targetProviderId = (meetingProviderIdBefore ?? meetingProviderId)!;
            const targetMeetingId = (videoMeetingIdBefore ?? videoMeetingId)!;
            runAfterCommit(this.ProviderToUse, `cancel video meeting ${targetMeetingId}`, async () => {
                await MeetingCalendarSyncService.enqueueSync(meetingId, async () => {
                    await runVideoStepSafely(`cancel video meeting ${targetMeetingId}`, () =>
                        this.deleteVideoMeeting(targetProviderId, targetMeetingId, organizerPersonIdForVideo),
                    );
                    await runCalendarSyncIfConfigured();
                });
            });
        } else if (providerChanged && !cancelling && !maintainedBySync) {
            runAfterCommit(this.ProviderToUse, `replace video meeting for ${meetingId}`, async () => {
                await MeetingCalendarSyncService.enqueueSync(meetingId, async () => {
                    if (meetingProviderIdBefore && videoMeetingIdBefore) {
                        await runVideoStepSafely(`delete prior video meeting ${videoMeetingIdBefore}`, () =>
                            this.deleteVideoMeeting(meetingProviderIdBefore, videoMeetingIdBefore, organizerPersonIdForVideo),
                        );
                    }
                    if (meetingProviderId && this.Status !== 'Draft') {
                        await runVideoStepSafely(`provision video meeting for ${meetingId}`, () =>
                            this.provisionVideoMeeting(meetingId, meetingProviderId),
                        );
                    }
                    await runCalendarSyncIfConfigured();
                });
            });
        } else if (!cancelling && this.Status !== 'Draft' && meetingProviderId && !videoMeetingId && !maintainedBySync) {
            runAfterCommit(this.ProviderToUse, `provision video meeting for ${meetingId}`, async () => {
                await MeetingCalendarSyncService.enqueueSync(meetingId, async () => {
                    await runVideoStepSafely(`provision video meeting for ${meetingId}`, () =>
                        this.provisionVideoMeeting(meetingId, meetingProviderId),
                    );
                    await runCalendarSyncIfConfigured();
                });
            });
        } else if (!cancelling && !isNew && meetingProviderId && videoMeetingId && videoDetailsChanged && !maintainedBySync) {
            const snapshot = this.videoInputSnapshot();
            runAfterCommit(this.ProviderToUse, `update video meeting ${videoMeetingId}`, async () => {
                await MeetingCalendarSyncService.enqueueSync(meetingId, async () => {
                    await runVideoStepSafely(`update video meeting ${videoMeetingId}`, () =>
                        this.updateVideoMeeting(meetingProviderId, videoMeetingId, snapshot, organizerPersonIdForVideo),
                    );
                    await runCalendarSyncIfConfigured();
                });
            });
        } else if (shouldSyncCalendar) {
            runAfterCommit(this.ProviderToUse, `sync calendar event for meeting ${meetingId}`, async () => {
                await MeetingCalendarSyncService.enqueueSync(meetingId, () => runCalendarSyncIfConfigured());
            });
        }

        // Post-meeting transcript/follow-up Chief of Staff wake (coalesced per participant on `meetings-transcript`)
        const completedNow = this.Status === 'Completed' && before !== 'Completed';
        const actingUser = this.ContextCurrentUser;
        if (completedNow && actingUser) {
            const meetingName = this.Name;
            const organizerPersonID = this.OrganizerPersonID;
            const provider = this.metadataProvider;
            const runViewProvider = this.RunViewProviderToUse;
            runAfterCommit(
                this.ProviderToUse,
                `post-meeting CoS meetings-transcript wake for meeting ${meetingId}`,
                async () => {
                    await wakeMeetingParticipantsForTranscript({
                        meetingID: meetingId,
                        meetingName,
                        organizerPersonID,
                        eventType: 'MeetingCompleted',
                        hasTranscriptFile: false,
                        excludeActingUser: false,
                        actingUser,
                        provider,
                        runViewProvider,
                    });
                },
                postCommitToken,
            );
        }
        return true;
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const meetingId = this.ID;
        const meetingProviderId = this.MeetingProviderID;
        const videoMeetingId = this.VideoMeetingID;
        const organizerPersonId = this.OrganizerPersonID;
        const wasCancelled = this.Status === 'Cancelled';
        if (!(await super.Delete(options))) return false;

        if (!wasCancelled && meetingProviderId && videoMeetingId) {
            runAfterCommit(this.ProviderToUse, `delete video meeting ${videoMeetingId}`, () => this.deleteVideoMeeting(meetingProviderId, videoMeetingId, organizerPersonId));
        }
        if (!wasCancelled && this.metadataProvider.Applications?.length) {
            runAfterCommit(this.ProviderToUse, `cancel calendar event for deleted meeting ${meetingId}`, async () => {
                await TasksSettings.Load(this.metadataProvider, this.ContextCurrentUser);
                if (!TasksSettings.DefaultCalendarProviderName(this.metadataProvider)) return;
                await MeetingCalendarSyncService.enqueueSync(meetingId, async () => {
                    await new MeetingCalendarSyncService(this.metadataProvider).cancelMeetingEvent(meetingId, this.ContextCurrentUser);
                });
            });
        }
        return true;
    }

    private hasVideoDetailsDirty(): boolean {
        const watched = new Set(['Name', 'StartsAt', 'EndsAt', 'TimeZone', 'Description']);
        return this.Fields.some((f) => watched.has(f.CodeName) && f.Dirty);
    }

    private videoInputSnapshot(): PlatformMeetingInput {
        return {
            Title: this.Name,
            StartsAt: this.StartsAt,
            EndsAt: this.EndsAt,
            TimeZone: this.TimeZone || 'UTC',
            Description: this.Description,
        };
    }

    /** Whether the caller is the organizer, or someone who may change every meeting. */
    private async callerMayRun(): Promise<boolean> {
        const user = this.ContextCurrentUser;
        if (!user) return false;
        if (callerAdministersMeetings(this.metadataProvider, user)) return true;
        const personId = await personIdForUser(this.metadataProvider, user);
        return callerIsOrganizer(personId, this.OrganizerPersonID);
    }

    /**
     * A new meeting's zone defaults from the business time zone when none was given, and
     * its Visibility inherits `MeetingType.DefaultVisibility` (e.g. `'Private'` for 1:1 types)
     * whenever the caller did not explicitly set Visibility — ensuring GraphQL and direct CRUD
     * creates match `MeetingService.create` (Phase T1).
     */
    private async stampDefaults(isNew: boolean): Promise<void> {
        if (!isNew) return;
        if (!this.TimeZone || !isValidTimeZone(this.TimeZone)) this.TimeZone = await this.defaultTimeZone();
        const visibilityField = this.Fields.find((f) => f.CodeName === 'Visibility');
        const callerExplicitlySetVisibility = Boolean(visibilityField?.Dirty && this.Visibility);
        if (this.TypeID && (!callerExplicitlySetVisibility || !this.Visibility)) {
            try {
                const meetingType = await this.metadataProvider.GetEntityObject<mjBizAppsTasksMeetingTypeEntity>(
                    MEETING_TYPE_ENTITY,
                    this.ContextCurrentUser,
                );
                if (await meetingType.Load(this.TypeID)) {
                    if (meetingType.DefaultVisibility === 'Private') {
                        this.Visibility = 'Private';
                    }
                }
            } catch (error) {
                LogError(
                    `MeetingEntityServer: could not load MeetingType '${this.TypeID}' for default visibility: ${
                        error instanceof Error ? error.message : String(error)
                    }`,
                );
            }
        }
    }

    private async defaultTimeZone(): Promise<string> {
        try {
            const engine = BusinessTimeZoneEngine.Instance;
            await engine.Config(false, this.ContextCurrentUser, this.metadataProvider);
            return isValidTimeZone(engine.Zone) ? engine.Zone : 'UTC';
        } catch (error) {
            LogError(`MeetingEntityServer: the business time zone could not be read, using UTC: ${error instanceof Error ? error.message : String(error)}`);
            return 'UTC';
        }
    }

    /** The moves leave their marks: started, ended, cancelled. */
    private stampStatusTimes(before: MeetingStatus | null): void {
        if (before === this.Status) return;
        const now = new Date();
        if (this.Status === 'InProgress' && !this.ActualStartedAt) this.ActualStartedAt = now;
        if (this.Status === 'Completed') {
            if (before === 'Scheduled' && !this.ActualStartedAt && this.StartsAt) {
                this.ActualStartedAt = this.StartsAt;
            }
            if (!this.ActualEndedAt) this.ActualEndedAt = now;
        }
        if (this.Status === 'Cancelled' && !this.CancelledAt) this.CancelledAt = now;
    }

    /**
     * The organizer's attendee row, kept in step with OrganizerPersonID: made when missing; when the organizer changed,
     * the old organizer's row becomes a Required attendee and the new organizer's row (their existing one, promoted, or
     * a new one) is the Organizer row, so the database's one-row-per-person index is never crossed. These saves are the
     * server's own, marked so.
     */
    private async ensureOrganizerAttendee(): Promise<void> {
        const user = this.ContextCurrentUser;
        const rows = await RunView.FromMetadataProvider(this.metadataProvider).RunView<mjBizAppsTasksMeetingAttendeeEntity>(
            {
                EntityName: MEETING_ATTENDEE_ENTITY,
                ExtraFilter: `MeetingID = '${this.ID}'`,
                ResultType: 'entity_object',
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.LargeTreeQueryMaxRows,
            },
            user,
        );
        if (!rows.Success) throw new Error(rows.ErrorMessage);
        const organizerId = this.OrganizerPersonID.toLowerCase();
        const organizerRow = rows.Results.find((row) => row.Role === 'Organizer') ?? null;
        const newOrganizerRow = rows.Results.find((row) => (row.PersonID ?? '').toLowerCase() === organizerId) ?? null;
        if (organizerRow && (organizerRow.PersonID ?? '').toLowerCase() === organizerId) return;

        if (organizerRow) {
            // The old organizer stays on the meeting as an ordinary attendee; the new organizer gets a row of their own
            this.maintain(organizerRow);
            organizerRow.Role = 'Required';
            if (!(await organizerRow.Save())) throw new Error(organizerRow.LatestResult?.Message ?? 'the former organizer\'s row was not updated');
        }
        if (newOrganizerRow) {
            this.maintain(newOrganizerRow);
            newOrganizerRow.Role = 'Organizer';
            newOrganizerRow.ResponseStatus = 'Accepted';
            if (!newOrganizerRow.RespondedAt) newOrganizerRow.RespondedAt = new Date();
            if (!(await newOrganizerRow.Save())) throw new Error(newOrganizerRow.LatestResult?.Message ?? 'the organizer row was not promoted');
            return;
        }
        const row = await this.metadataProvider.GetEntityObject<mjBizAppsTasksMeetingAttendeeEntity>(MEETING_ATTENDEE_ENTITY, user);
        this.maintain(row);
        row.NewRecord();
        row.MeetingID = this.ID;
        row.PersonID = this.OrganizerPersonID;
        row.Role = 'Organizer';
        row.ResponseStatus = 'Accepted';
        row.RespondedAt = new Date();
        row.AttendanceStatus = 'Unknown';
        if (!(await row.Save())) throw new Error(row.LatestResult?.Message ?? 'the organizer row was not made');
    }

    /** Marks an attendee row as the meeting server's own save, so the attendee server's caller gate lets it through. */
    private maintain(row: mjBizAppsTasksMeetingAttendeeEntity): void {
        (row as mjBizAppsTasksMeetingAttendeeEntity & { MaintainedByMeetingServer?: boolean }).MaintainedByMeetingServer = true;
    }

    /** After the commit: provisions a new platform meeting via MJ Core BaseMeetingProvider and stamps `VideoJoinURL`, `VideoMeetingID`, and `DialInDetails`. */
    private async provisionVideoMeeting(meetingId: string, meetingProviderId: string): Promise<void> {
        const ready = await this.loadConfiguredDriver(meetingProviderId, `provision for meeting ${meetingId}`);
        if (!ready) return;
        const caller = this.ContextCurrentUser;
        if (!caller) return;
        const meeting = await this.metadataProvider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, caller);
        if (!(await meeting.Load(meetingId))) return;
        if (meeting.VideoMeetingID || meeting.Status === 'Cancelled') return;
        const { platformUser, hostEmail } = await this.resolvePlatformCallContext(meeting.OrganizerPersonID, caller);
        const created = await ready.driver.CreateMeeting(
            ready.provider,
            {
                Title: meeting.Name,
                StartsAt: meeting.StartsAt,
                EndsAt: meeting.EndsAt,
                TimeZone: meeting.TimeZone || 'UTC',
                Description: meeting.Description,
                HostEmail: hostEmail,
            },
            platformUser,
        );
        const latest = await this.metadataProvider.GetEntityObject<mjBizAppsTasksMeetingEntity>(MEETING_ENTITY, caller);
        if (!(await latest.Load(meetingId)) || latest.VideoMeetingID || latest.Status === 'Cancelled') return;
        (latest as mjBizAppsTasksMeetingEntity & { MaintainedByVideoSync?: boolean }).MaintainedByVideoSync = true;
        latest.VideoJoinURL = created.JoinURL;
        latest.VideoMeetingID = created.ProviderMeetingID;
        if (created.DialInDetails !== undefined) {
            latest.DialInDetails = created.DialInDetails;
        }
        if (!(await latest.Save())) {
            LogError(`MeetingEntityServer: video meeting ${created.ProviderMeetingID} was created for meeting ${meetingId}, but saving VideoJoinURL failed: ${latest.LatestResult?.Message ?? 'unknown error'}`);
        }
    }

    /** After the commit: updates the provider's copy when a meeting moves or is renamed. */
    private async updateVideoMeeting(
        meetingProviderId: string,
        videoMeetingId: string,
        input: PlatformMeetingInput,
        organizerPersonId: string,
    ): Promise<void> {
        const ready = await this.loadConfiguredDriver(meetingProviderId, `update video meeting ${videoMeetingId}`);
        const caller = this.ContextCurrentUser;
        if (!ready || !caller) return;
        const { platformUser, hostEmail } = await this.resolvePlatformCallContext(organizerPersonId, caller);
        await ready.driver.UpdateMeeting(ready.provider, videoMeetingId, { ...input, HostEmail: hostEmail }, platformUser);
    }

    /** After the commit: the provider's copy of a cancelled meeting goes. Best effort, logged. */
    private async deleteVideoMeeting(
        meetingProviderId: string,
        videoMeetingId: string,
        organizerPersonId: string,
    ): Promise<void> {
        const ready = await this.loadConfiguredDriver(meetingProviderId, `delete video meeting ${videoMeetingId}`);
        const caller = this.ContextCurrentUser;
        if (!ready || !caller) return;
        const { platformUser } = await this.resolvePlatformCallContext(organizerPersonId, caller);
        await ready.driver.DeleteMeeting(ready.provider, videoMeetingId, platformUser);
    }

    private async resolveOrganizerHostEmail(organizerPersonId: string, contextUser: UserInfo): Promise<string | null> {
        if (!organizerPersonId?.trim()) return null;
        try {
            const res = await RunView.FromMetadataProvider(this.metadataProvider).RunView<{ Email?: string | null }>(
                {
                    EntityName: PEOPLE_ENTITY,
                    ExtraFilter: `ID = '${organizerPersonId.replace(/'/g, "''")}'`,
                    Fields: ['Email'],
                    ResultType: 'simple',
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                },
                contextUser,
            );
            const email = res.Success ? res.Results[0]?.Email?.trim() : null;
            return email || null;
        } catch (error) {
            LogError(`MeetingEntityServer: failed to look up organizer email for person '${organizerPersonId}': ${error instanceof Error ? error.message : String(error)}`);
            return null;
        }
    }

    /**
     * Resolves the `(platformUser, hostEmail)` pair passed to MJ Core's `BaseMeetingProvider`.
     *
     * - **Organizer caller:** passes `caller` directly so their own per-user OAuth connection (if
     *   connected) is used first, and prefers `caller.Email` over `Person.Email` so an organizer
     *   whose `User.Email` differs from `Person.Email` is never rejected by `BaseMeetingProvider`'s
     *   anti-impersonation check under organization-wide credentials.
     * - **Vetted meeting administrator acting on another organizer's meeting:** delegates under a
     *   normalized `Owner` clone of the system user (trimming SQL `NCHAR(15)` `'Owner          '`
     *   padding so `BaseMeetingProvider`'s `Type === 'Owner'` check succeeds at runtime) and passes
     *   the organizer's email (falling back to the administrator's email rather than the system
     *   placeholder when the organizer's Person row has no email).
     */
    private async resolvePlatformCallContext(
        organizerPersonId: string,
        caller: UserInfo,
    ): Promise<{ platformUser: UserInfo; hostEmail: string | null }> {
        const callerPersonId = await personIdForUser(this.metadataProvider, caller);
        const callerEmail = caller.Email?.trim() || null;

        if (callerIsOrganizer(callerPersonId, organizerPersonId)) {
            const hostEmail = callerEmail ?? (await this.resolveOrganizerHostEmail(organizerPersonId, caller));
            return { platformUser: caller, hostEmail };
        }

        const organizerEmail = await this.resolveOrganizerHostEmail(organizerPersonId, caller);
        const hostEmail = organizerEmail ?? callerEmail;

        if (callerAdministersMeetings(this.metadataProvider, caller)) {
            const sysUser = await WellKnownUserSource.Instance.GetSystemUser(this.metadataProvider);
            if (sysUser) {
                const normalizedOwner = Object.assign(
                    Object.create(Object.getPrototypeOf(sysUser) as object),
                    sysUser,
                    { Type: sysUser.Type?.trim() || 'Owner' },
                ) as UserInfo;
                return { platformUser: normalizedOwner, hostEmail };
            }
        }

        return { platformUser: caller, hostEmail: callerEmail ?? hostEmail };
    }

    private async loadConfiguredDriver(
        meetingProviderId: string,
        actionLabel: string,
    ): Promise<{ provider: MJMeetingProviderEntity; driver: BaseMeetingProvider } | null> {
        const user = this.ContextCurrentUser;
        const provider = await this.metadataProvider.GetEntityObject<MJMeetingProviderEntity>(CORE_MEETING_PROVIDER_ENTITY, user);
        if (!(await provider.Load(meetingProviderId))) {
            LogError(`MeetingEntityServer: meeting provider '${meetingProviderId}' not found; could not ${actionLabel}.`);
            return null;
        }
        if (!provider.IsActive || !provider.MeetingDriverClass?.trim()) {
            LogError(`MeetingEntityServer: meeting provider '${provider.Name}' is inactive or has no MeetingDriverClass; could not ${actionLabel}.`);
            return null;
        }
        const driver = ResolveMeetingProviderDriver(provider.MeetingDriverClass);
        if (!driver) {
            LogError(`MeetingEntityServer: meeting provider driver '${provider.MeetingDriverClass}' is not registered; could not ${actionLabel}.`);
            return null;
        }
        return { provider, driver };
    }
}
