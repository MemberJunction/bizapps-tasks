import {
    BaseRemotableOperation,
    RemoteOperationError,
    type IMetadataProvider,
    type RemoteOpServerContext,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    BizAppsTasksWriteMeetingFollowUpTaskOperation,
    WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY,
    type WriteMeetingFollowUpTaskInput,
    type WriteMeetingFollowUpTaskOutput,
} from '@mj-biz-apps/tasks-core';
import {
    BizAppsTasksMeetingFollowUpWriter,
    WriteSingleMeetFollowUpTaskOnServer,
} from '../meetings/BizAppsTasksMeetingFollowUpWriter.js';

/**
 * Server implementation of `BizAppsTasks.WriteMeetingFollowUpTask`:
 * Routes browser-side MJ Meet AI Memory follow-up approvals through the transactional
 * server-side {@link BizAppsTasksMeetingFollowUpWriter} (preserving database advisory locks,
 * atomic `Task + TaskLink` creation, Private meeting visibility clamping, and idempotency).
 */
@RegisterClass(BaseRemotableOperation, WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY)
export class WriteMeetingFollowUpTaskOperationServer extends BizAppsTasksWriteMeetingFollowUpTaskOperation {
    private readonly writer = new BizAppsTasksMeetingFollowUpWriter();

    protected override async InternalExecute(
        input: WriteMeetingFollowUpTaskInput,
        provider: IMetadataProvider,
        user: UserInfo,
        _context: RemoteOpServerContext,
    ): Promise<WriteMeetingFollowUpTaskOutput> {
        const title = input?.Title?.trim();
        if (!title) {
            throw new RemoteOperationError('INVALID_INPUT', 'Title is required.');
        }
        return WriteSingleMeetFollowUpTaskOnServer(
            this.writer,
            provider,
            {
                Action: {
                    ID: input.ActionID ?? '',
                    Title: title,
                    Detail: input.Detail ?? undefined,
                    ProposedBy: input.ProposedBy ?? undefined,
                },
                Meeting: input.MeetingID
                    ? { ID: input.MeetingID, Title: input.MeetingTitle ?? undefined }
                    : null,
            },
            user,
        );
    }
}
