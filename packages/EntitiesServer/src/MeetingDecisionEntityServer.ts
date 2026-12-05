import {
    BaseEntity,
    ValidationErrorInfo,
    ValidationErrorType,
    WellKnownUserSource,
    type EntityDeleteOptions,
    type IMetadataProvider,
    type ValidationResult,
} from '@memberjunction/core';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { mjBizAppsTasksMeetingDecisionEntity } from '@mj-biz-apps/tasks-entities';
import { MEETING_DECISION_ENTITY } from '@mj-biz-apps/tasks-core';
import { callerAndMeeting, movedFromMeetingRefusal, valueBefore } from './meeting-caller.js';

const fail = (result: ValidationResult, field: string, message: string): ValidationResult => {
    result.Success = false;
    result.Errors.push(new ValidationErrorInfo(field, message, null, ValidationErrorType.Failure));
    return result;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * Server-side authorization guard for `MJ_BizApps_Tasks: Meeting Decisions` (Phase T1/T2):
 * - Create requires a readable meeting (`callerAndMeeting`) where the caller is an attendee,
 *   organizer, or administrator; `Scope = 'Shared'` requires organizer or administrator (`access.owns`).
 * - Private decisions (`Scope = 'Private'`) default `OwnerUserID = contextUser.ID`, forbid
 *   creating for another user, forbid reassigning `OwnerUserID`, and allow edits/deletes only
 *   by the owner or meetings administrator.
 * - Flipping `Private -> Shared` requires organizer or administrator (`access.owns`), and moving
 *   a decision across meetings requires organizer/admin ownership on both meetings.
 */
@RegisterClass(BaseEntity, MEETING_DECISION_ENTITY)
export class MeetingDecisionEntityServer extends mjBizAppsTasksMeetingDecisionEntity {
    private get metadataProvider(): IMetadataProvider {
        return this.ProviderToUse as unknown as IMetadataProvider;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        for (const field of ['MeetingID', 'MeetingNoteID', 'AgendaItemID', 'TranscriptSegmentID', 'OwnerPersonID', 'OwnerUserID'] as const) {
            const value = this[field];
            if (value != null && value !== '' && !UUID.test(String(value))) {
                return fail(result, field, `${field} is not an id.`);
            }
        }

        const moved = await movedFromMeetingRefusal(this.metadataProvider, this.ContextCurrentUser, this);
        if (moved) return fail(result, 'MeetingID', moved);

        const access = await callerAndMeeting(this.metadataProvider, this.ContextCurrentUser, this.MeetingID);
        if (!access.found) {
            return fail(result, 'MeetingID', 'The meeting was not found, or you may not see it.');
        }

        const contextUser = this.ContextCurrentUser;
        const isSystem = WellKnownUserSource.Instance.IsSystemUser(contextUser);
        const effectiveScope = this.Scope || 'Private';

        if (!this.IsSaved) {
            if (!access.attends) {
                return fail(result, 'MeetingID', 'Only someone on the meeting may record a decision on it.');
            }
            if (effectiveScope === 'Shared' && !access.owns && !isSystem) {
                return fail(result, 'Scope', 'Only the meeting organizer or a meetings administrator may create a shared decision.');
            }
            if (!this.Scope) {
                this.Scope = 'Private';
            }
            if (!this.OwnerUserID && contextUser?.ID) {
                this.OwnerUserID = contextUser.ID;
            }
            if (effectiveScope === 'Private') {
                if (!this.OwnerUserID) {
                    return fail(result, 'OwnerUserID', 'A private meeting decision requires OwnerUserID.');
                }
                if (!isSystem && !access.owns && (!contextUser?.ID || !UUIDsEqual(this.OwnerUserID, contextUser.ID))) {
                    return fail(result, 'OwnerUserID', 'A private meeting decision may only be created for the calling user.');
                }
            }
            return result;
        }

        const scopeBefore = valueBefore(this, 'Scope') ?? this.Scope ?? 'Private';
        const ownerBefore = valueBefore(this, 'OwnerUserID') ?? this.OwnerUserID;

        if (scopeBefore === 'Private' && !isSystem) {
            if (!access.owns && (!contextUser?.ID || !ownerBefore || !UUIDsEqual(ownerBefore, contextUser.ID))) {
                return fail(result, 'OwnerUserID', 'Only the owner or a meetings administrator may edit a private meeting decision.');
            }
            const ownerField = this.Fields.find((f) => f.CodeName === 'OwnerUserID');
            if (!access.owns && ownerField?.Dirty && (!this.OwnerUserID || !UUIDsEqual(this.OwnerUserID, ownerBefore))) {
                return fail(result, 'OwnerUserID', 'OwnerUserID on a private meeting decision cannot be reassigned.');
            }
            if (effectiveScope === 'Shared' && !access.owns) {
                return fail(result, 'Scope', 'Only the meeting organizer or a meetings administrator may publish a private decision to Shared.');
            }
        } else if (scopeBefore === 'Shared' && !access.owns && !isSystem) {
            return fail(result, 'Scope', 'Only the meeting organizer or a meetings administrator may edit a shared meeting decision.');
        }

        if (effectiveScope === 'Private' && !this.OwnerUserID) {
            return fail(result, 'OwnerUserID', 'A private meeting decision requires OwnerUserID.');
        }

        return result;
    }

    public override async Delete(options?: EntityDeleteOptions): Promise<boolean> {
        const contextUser = this.ContextCurrentUser;
        const isSystem = WellKnownUserSource.Instance.IsSystemUser(contextUser);
        const persistedScope = valueBefore(this, 'Scope') ?? this.Scope ?? 'Private';
        const persistedOwner = valueBefore(this, 'OwnerUserID') ?? this.OwnerUserID;

        const access = await callerAndMeeting(this.metadataProvider, contextUser, this.MeetingID);
        if (!access.found && !isSystem) {
            throw new Error('The meeting was not found, or you may not see it.');
        }

        if (persistedScope === 'Private' && !isSystem) {
            const isOwner = Boolean(contextUser?.ID && persistedOwner && UUIDsEqual(persistedOwner, contextUser.ID));
            if (!isOwner && !(access.found && access.owns)) {
                throw new Error('Only the owner or a meetings administrator may delete a private meeting decision.');
            }
            return super.Delete(options);
        }

        if (!isSystem && !(access.found && access.owns)) {
            throw new Error('Only the meeting organizer or a meetings administrator may delete a shared meeting decision.');
        }
        return super.Delete(options);
    }
}
