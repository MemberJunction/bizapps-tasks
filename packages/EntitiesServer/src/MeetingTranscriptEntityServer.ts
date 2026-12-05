import { BaseEntity, type EntitySaveOptions, type IMetadataProvider } from '@memberjunction/core';
import { IsValidUUID, RegisterClass } from '@memberjunction/global';
import { mjBizAppsTasksMeetingTranscriptEntity } from '@mj-biz-apps/tasks-entities';
import { MEETING_TRANSCRIPT_ENTITY } from '@mj-biz-apps/tasks-core';
import { capturePostCommitToken, runAfterCommit } from './after-commit.js';
import { wakeMeetingParticipantsForTranscript } from './cos-wake-helpers.js';

/**
 * Fires a coalesced `meetings-transcript` Chief of Staff wake for meeting participants
 * whenever a new `MJ_BizApps_Tasks: Meeting Transcripts` link is persisted on a meeting.
 */
@RegisterClass(BaseEntity, MEETING_TRANSCRIPT_ENTITY)
export class MeetingTranscriptEntityServer extends mjBizAppsTasksMeetingTranscriptEntity {
    private get metadataProvider(): IMetadataProvider {
        return this.ProviderToUse as unknown as IMetadataProvider;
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
}
