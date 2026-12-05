import {
    BaseEntity,
    RunView,
    ValidationErrorInfo,
    ValidationErrorType,
    WellKnownUserSource,
    type EntityDeleteOptions,
    type EntitySaveOptions,
    type IMetadataProvider,
    type ValidationResult,
} from '@memberjunction/core';
import { EscapeSQLString, IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { mjBizAppsTasksMeetingTranscriptEntity } from '@mj-biz-apps/tasks-entities';
import {
    CORE_TRANSCRIPT_ENTITY,
    MEETING_TRANSCRIPT_ENTITY,
    TasksLimitsResolver,
} from '@mj-biz-apps/tasks-core';
import { capturePostCommitToken, runAfterCommit } from './after-commit.js';
import { wakeMeetingParticipantsForTranscript } from './cos-wake-helpers.js';
import { callerAndMeeting, movedFromMeetingRefusal, valueBefore } from './meeting-caller.js';

const fail = (result: ValidationResult, field: string, message: string): ValidationResult => {
    result.Success = false;
    result.Errors.push(new ValidationErrorInfo(field, message, null, ValidationErrorType.Failure));
    return result;
};

/**
 * Server-side authorization and post-commit wake handler for `MJ_BizApps_Tasks: Meeting Transcripts`:
 * - Enforces `callerAndMeeting`: only an attendee, organizer, or administrator may link a transcript
 *   to a readable meeting, and the caller must also have read access to the referenced `MJ: Transcripts` row.
 * - Prevents non-owner/non-organizer updates or deletes and blocks reassigning `MeetingID` or `TranscriptID`.
 * - Fires a coalesced `meetings-transcript` Chief of Staff wake after commit when a new link is saved.
 */
@RegisterClass(BaseEntity, MEETING_TRANSCRIPT_ENTITY)
export class MeetingTranscriptEntityServer extends mjBizAppsTasksMeetingTranscriptEntity {
    private get metadataProvider(): IMetadataProvider {
        return this.ProviderToUse as unknown as IMetadataProvider;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        if (!IsValidUUID(this.MeetingID)) {
            return fail(result, 'MeetingID', 'MeetingID must be a valid UUID.');
        }
        if (!IsValidUUID(this.TranscriptID)) {
            return fail(result, 'TranscriptID', 'TranscriptID must be a valid UUID.');
        }

        const contextUser = this.ContextCurrentUser;
        const isSystem = WellKnownUserSource.Instance.IsSystemUser(contextUser);

        const moved = await movedFromMeetingRefusal(this.metadataProvider, contextUser, this);
        if (moved) return fail(result, 'MeetingID', moved);

        const access = await callerAndMeeting(this.metadataProvider, contextUser, this.MeetingID);
        if (!access.found) {
            return fail(result, 'MeetingID', 'The meeting was not found, or you may not see it.');
        }

        if (!this.IsSaved) {
            if (!access.attends && !isSystem) {
                return fail(result, 'MeetingID', 'Only someone on the meeting may link a transcript to it.');
            }
            if (!isSystem && contextUser) {
                const canReadTranscript = await this.callerCanReadTranscript(this.TranscriptID, contextUser);
                if (!canReadTranscript) {
                    return fail(result, 'TranscriptID', 'The referenced transcript was not found or is not accessible.');
                }
            }
            if (!this.LinkedByUserID && contextUser?.ID) {
                this.LinkedByUserID = contextUser.ID;
            }
            return result;
        }

        const transcriptBefore = valueBefore(this, 'TranscriptID');
        const transcriptField = this.Fields.find((f) => f.CodeName === 'TranscriptID');
        if (transcriptField?.Dirty && transcriptBefore && !UUIDsEqual(this.TranscriptID, transcriptBefore) && !isSystem) {
            return fail(result, 'TranscriptID', 'TranscriptID on a meeting transcript link cannot be reassigned.');
        }

        const linkedByBefore = valueBefore(this, 'LinkedByUserID') ?? this.LinkedByUserID;
        const isLinker = Boolean(contextUser?.ID && linkedByBefore && UUIDsEqual(linkedByBefore, contextUser.ID));
        if (!isSystem && !access.owns && !isLinker) {
            return fail(result, 'LinkedByUserID', 'Only the user who linked this transcript, the organizer, or a meetings administrator may update it.');
        }

        return result;
    }

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const postCommitToken = capturePostCommitToken(this.ProviderToUse);
        const isNew = !this.IsSaved;
        const saved = await super.Save(options);
        if (!saved) return false;

        const actingUser = this.ContextCurrentUser;
        if (isNew && actingUser && IsValidUUID(this.MeetingID)) {
            const meetingID = this.MeetingID;
            const linkID = this.ID;
            const provider = this.metadataProvider;
            const runViewProvider = this.RunViewProviderToUse;

            runAfterCommit(
                this.ProviderToUse,
                `CoS meetings-transcript wake for linked transcript ${linkID}`,
                async () => {
                    await wakeMeetingParticipantsForTranscript({
                        meetingID,
                        eventType: 'MeetingTranscriptAttached',
                        hasTranscriptFile: true,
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
        const contextUser = this.ContextCurrentUser;
        const isSystem = WellKnownUserSource.Instance.IsSystemUser(contextUser);
        if (!isSystem) {
            const access = await callerAndMeeting(this.metadataProvider, contextUser, this.MeetingID);
            if (!access.found) {
                throw new Error('The meeting was not found, or you may not see it.');
            }
            const linkedByBefore = valueBefore(this, 'LinkedByUserID') ?? this.LinkedByUserID;
            const isLinker = Boolean(contextUser?.ID && linkedByBefore && UUIDsEqual(linkedByBefore, contextUser.ID));
            if (!access.owns && !isLinker) {
                throw new Error('Only the user who linked this transcript, the organizer, or a meetings administrator may delete it.');
            }
        }
        return super.Delete(options);
    }

    private async callerCanReadTranscript(transcriptId: string, user: NonNullable<typeof this.ContextCurrentUser>): Promise<boolean> {
        try {
            const rv = RunView.FromMetadataProvider(this.metadataProvider);
            const res = await rv.RunView<{ ID: string }>(
                {
                    EntityName: CORE_TRANSCRIPT_ENTITY,
                    ExtraFilter: `ID = '${EscapeSQLString(transcriptId)}'`,
                    Fields: ['ID'],
                    MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
                    ResultType: 'simple',
                },
                user,
            );
            return Boolean(res?.Success && Array.isArray(res.Results) && res.Results.length > 0);
        } catch {
            return false;
        }
    }
}
