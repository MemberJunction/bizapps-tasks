import { Metadata } from '@memberjunction/core';
import type { ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import { BaseAction } from '@memberjunction/actions';
import { IsValidUUID, RegisterClass } from '@memberjunction/global';
import { MeetingNotesService } from '@mj-biz-apps/tasks-core';
import {
    checkTypedPolicyGuard,
    failResult,
    getStringParam,
    MEETING_NOTES_ENTITY,
    setOutputParam,
    successResult,
} from './action-helpers.js';

/**
 * Explicitly publishes an owner's Private meeting note into a new Shared meeting note visible
 * to all attendees of the meeting, leaving the original Private note untouched (D8).
 *
 * Requires the caller to own the Private note (or administer meetings) AND be the meeting
 * organizer (or administer meetings).
 */
@RegisterClass(BaseAction, 'PublishMeetingNoteToSharedAction')
export class PublishMeetingNoteToSharedAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const noteID = getStringParam(params, 'MeetingNoteID', 'NoteID');
        if (!noteID || !IsValidUUID(noteID)) {
            return failResult('VALIDATION_ERROR', 'A valid MeetingNoteID UUID is required.', params);
        }

        const createGuard = await checkTypedPolicyGuard({
            params,
            entityName: MEETING_NOTES_ENTITY,
            operation: 'Create',
            writeFields: ['MeetingID', 'Title', 'Body', 'Kind', 'Scope', 'Status', 'PublishedAt', 'PublishedByUserID'],
        });
        if (!createGuard.Allowed) return createGuard.Failure;

        try {
            const titleOverride = getStringParam(params, 'Title');
            const bodyOverride = getStringParam(params, 'Body');
            const notesService = new MeetingNotesService(Metadata.Provider);
            const sharedNote = await notesService.publishPrivateNoteToShared(noteID, user, {
                title: titleOverride,
                body: bodyOverride,
            });

            const summary = `Published private note '${noteID}' as shared meeting note '${sharedNote.ID}'.`;
            setOutputParam(params, 'SharedNoteID', sharedNote.ID);
            setOutputParam(params, 'MeetingID', sharedNote.MeetingID);
            setOutputParam(params, 'Scope', sharedNote.Scope);
            setOutputParam(params, 'Summary', summary);
            return successResult(summary, params);
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            if (/not found/i.test(msg)) return failResult('NOT_FOUND', msg, params);
            if (/Only the owner|Only the meeting organizer/i.test(msg)) {
                return failResult('PERMISSION_DENIED', msg, params);
            }
            if (/Only a Private meeting note/i.test(msg)) {
                return failResult('VALIDATION_ERROR', msg, params);
            }
            return failResult('ERROR', msg, params);
        }
    }
}
