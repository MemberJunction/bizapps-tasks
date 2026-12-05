import { BaseEntity, ValidationErrorInfo, ValidationErrorType, WellKnownUserSource, type EntityDeleteOptions, type EntitySaveOptions, type IMetadataProvider, type ValidationResult } from '@memberjunction/core';
import { IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { mjBizAppsTasksMeetingNoteEntity } from '@mj-biz-apps/tasks-entities';
import { MEETING_NOTE_ENTITY } from '@mj-biz-apps/tasks-core';
import { capturePostCommitToken, runAfterCommit } from './after-commit.js';
import { wakeMeetingParticipantsForTranscript } from './cos-wake-helpers.js';
import { callerAndMeeting, movedFromMeetingRefusal, valueBefore } from './meeting-caller.js';

const fail = (result: ValidationResult, field: string, message: string): ValidationResult => {
    result.Success = false;
    result.Errors.push(new ValidationErrorInfo(field, message, null, ValidationErrorType.Failure));
    return result;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/**
 * A note on a meeting (the meetings plan, § 2.6, § 5, and Phase T1/T2 D8):
 * - Private notes (`Scope = 'Private'`) are owned strictly by `OwnerUserID` (defaulting to the
 *   calling user on create) and may only be created, edited, or deleted by their owner (or system).
 * - Shared notes (`Scope = 'Shared'`) may be created by any attendee (or published from a private
 *   note) and changed or removed by their author, the meeting organizer, or an administrator.
 * - A meeting the caller may not read is, to them, not there.
 */
@RegisterClass(BaseEntity, MEETING_NOTE_ENTITY)
export class MeetingNoteEntityServer extends mjBizAppsTasksMeetingNoteEntity {
    private get metadataProvider(): IMetadataProvider {
        return this.ProviderToUse as unknown as IMetadataProvider;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        for (const field of ['MeetingID', 'AgendaItemID', 'AuthorPersonID', 'OwnerUserID', 'PublishedByUserID'] as const) {
            const value = this[field];
            if (value != null && value !== '' && !UUID.test(String(value))) return fail(result, field, `${field} is not an id.`);
        }
        const moved = await movedFromMeetingRefusal(this.metadataProvider, this.ContextCurrentUser, this);
        if (moved) return fail(result, 'MeetingID', moved);
        const access = await callerAndMeeting(this.metadataProvider, this.ContextCurrentUser, this.MeetingID);
        if (!access.found) return fail(result, 'MeetingID', 'The meeting was not found, or you may not see it.');

        const contextUser = this.ContextCurrentUser;
        const isSystem = WellKnownUserSource.Instance.IsSystemUser(contextUser);
        const effectiveScope = this.Scope || 'Shared';

        if (!this.IsSaved) {
            if (!access.attends) return fail(result, 'MeetingID', 'Only someone on the meeting writes a note on it.');
            if (effectiveScope === 'Private') {
                if (!this.OwnerUserID && contextUser?.ID) {
                    this.OwnerUserID = contextUser.ID;
                }
                if (!this.OwnerUserID) {
                    return fail(result, 'OwnerUserID', 'A private meeting note requires OwnerUserID.');
                }
                if (!isSystem && (!contextUser?.ID || !UUIDsEqual(this.OwnerUserID, contextUser.ID))) {
                    return fail(result, 'OwnerUserID', 'A private meeting note may only be created for the calling user.');
                }
            }
            // The note is the caller's own unless the organizer or an administrator writes it for someone
            if (!access.owns || !this.AuthorPersonID) this.AuthorPersonID = access.caller.personId;
            return result;
        }

        // Enforce Private note owner exclusivity using the persisted Scope and OwnerUserID.
        const scopeBefore = valueBefore(this, 'Scope') ?? this.Scope ?? 'Shared';
        const ownerBefore = valueBefore(this, 'OwnerUserID') ?? this.OwnerUserID;
        if (scopeBefore === 'Private' && !isSystem) {
            if (!contextUser?.ID || !ownerBefore || !UUIDsEqual(ownerBefore, contextUser.ID)) {
                return fail(result, 'OwnerUserID', 'Only the owner may edit a private meeting note.');
            }
            const ownerField = this.Fields.find((f) => f.CodeName === 'OwnerUserID');
            if (ownerField?.Dirty && (!this.OwnerUserID || !UUIDsEqual(this.OwnerUserID, ownerBefore))) {
                return fail(result, 'OwnerUserID', 'OwnerUserID on a private meeting note cannot be reassigned.');
            }
            if (effectiveScope === 'Shared' && !access.owns) {
                return fail(result, 'Scope', 'Only the meeting organizer or a meetings administrator may publish a private note to Shared.');
            }
        }
        if (effectiveScope === 'Private' && !this.OwnerUserID) {
            return fail(result, 'OwnerUserID', 'A private meeting note requires OwnerUserID.');
        }

        // The author the database holds decides, not the one this save proposes
        const authorBefore = valueBefore(this, 'AuthorPersonID');
        const isAuthor = !!access.caller.personId && !!authorBefore && access.caller.personId.toLowerCase() === authorBefore.toLowerCase();
        if (scopeBefore !== 'Private' && !access.owns && !isAuthor) return fail(result, 'AuthorPersonID', 'Only its author or the organizer changes a note.');
        const authorField = this.Fields.find((f) => f.CodeName === 'AuthorPersonID');
        if (!access.owns && authorField?.Dirty) return fail(result, 'AuthorPersonID', 'A note keeps its author; the organizer may change it.');
        return result;
    }

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const postCommitToken = capturePostCommitToken(this.ProviderToUse);
        const isNew = !this.IsSaved;
        const contentChanged =
            isNew ||
            Boolean(this.Fields.find((f) => (f.CodeName === 'Body' || f.CodeName === 'ProposedTasks') && f.Dirty));

        const saved = await super.Save(options);
        if (!saved) return false;

        // Private meeting notes only belong to their owner; never wake other attendees about private notes.
        const actingUser = this.ContextCurrentUser;
        if (this.Scope !== 'Private' && contentChanged && actingUser && IsValidUUID(this.MeetingID)) {
            const meetingID = this.MeetingID;
            const noteID = this.ID;
            const excludeActingUser = this.Source === 'AI';
            const provider = this.metadataProvider;
            const runViewProvider = this.RunViewProviderToUse;

            runAfterCommit(
                this.ProviderToUse,
                `CoS meetings-transcript wake for meeting note ${noteID}`,
                async () => {
                    await wakeMeetingParticipantsForTranscript({
                        meetingID,
                        noteID,
                        eventType: 'MeetingNoteSaved',
                        hasTranscriptFile: false,
                        excludeActingUser,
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
        const isSystem = WellKnownUserSource.Instance.IsSystemUser(this.ContextCurrentUser);
        const persistedScope = valueBefore(this, 'Scope') ?? this.Scope ?? 'Shared';
        const persistedOwner = valueBefore(this, 'OwnerUserID') ?? this.OwnerUserID;
        if (persistedScope === 'Private' && !isSystem) {
            if (!this.ContextCurrentUser?.ID || !persistedOwner || !UUIDsEqual(persistedOwner, this.ContextCurrentUser.ID)) {
                throw new Error('Only the owner removes a private meeting note.');
            }
            return super.Delete(options);
        }
        const access = await callerAndMeeting(this.metadataProvider, this.ContextCurrentUser, this.MeetingID);
        if (!access.found || (!access.owns && !this.isAuthor(access.caller.personId))) throw new Error('Only its author or the organizer removes a note.');
        return super.Delete(options);
    }

    private isAuthor(callerPersonId: string | null): boolean {
        return !!callerPersonId && !!this.AuthorPersonID && callerPersonId.toLowerCase() === this.AuthorPersonID.toLowerCase();
    }
}
