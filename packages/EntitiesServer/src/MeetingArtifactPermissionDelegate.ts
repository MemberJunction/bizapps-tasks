/**
 * @fileoverview Artifact permission delegate for `MJ_BizApps_Tasks: Meetings` (Phase T1).
 *
 * When a Shared meeting note is published as an MJ Doc (`MJ: Artifacts` with
 * `DelegateEntityID = Meetings` and `DelegateRecordID = MeetingID`), MJ Core's
 * `MJArtifactEntityServer` delegates read/edit checks to this class so the published
 * MJ Doc strictly tracks the meeting's audience (including Private meeting RLS).
 *
 * Security invariant: strictly fail-closed. Any missing meeting, unreadable Private
 * meeting, or lookup failure returns `'Deny'`.
 *
 * @module @mj-biz-apps/tasks-entities-server
 */

import { type IMetadataProvider, Metadata, type UserInfo } from '@memberjunction/core';
import {
    BaseArtifactPermissionDelegate,
    type ArtifactDelegateContext,
    type DelegatePermissionDecision,
} from '@memberjunction/core-entities';
import { IsValidUUID, RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { MEETING_ENTITY } from '@mj-biz-apps/tasks-core';
import { callerAndMeeting } from './meeting-caller.js';

@RegisterClass(BaseArtifactPermissionDelegate, MEETING_ENTITY)
export class MeetingArtifactPermissionDelegate extends BaseArtifactPermissionDelegate {
    private resolveProvider(context: ArtifactDelegateContext): IMetadataProvider {
        const ctxWithProvider = context as ArtifactDelegateContext & { Provider?: IMetadataProvider | null };
        return ctxWithProvider.Provider ?? Metadata.Provider;
    }

    public override async CanRead(
        context: ArtifactDelegateContext,
        user: UserInfo,
    ): Promise<DelegatePermissionDecision> {
        const meetingId = (context.DelegateRecordID ?? '').trim();
        if (!user?.ID || !IsValidUUID(meetingId)) {
            return 'Deny';
        }
        try {
            const md = this.resolveProvider(context);
            const access = await callerAndMeeting(md, user, meetingId);
            return access.found ? 'Allow' : 'Deny';
        } catch {
            return 'Deny';
        }
    }

    public override async CanEdit(
        context: ArtifactDelegateContext,
        user: UserInfo,
    ): Promise<DelegatePermissionDecision> {
        const meetingId = (context.DelegateRecordID ?? '').trim();
        if (!user?.ID || !IsValidUUID(meetingId)) {
            return 'Deny';
        }
        try {
            const md = this.resolveProvider(context);
            const access = await callerAndMeeting(md, user, meetingId);
            if (!access.found) {
                return 'Deny';
            }
            if (access.owns) {
                return 'Allow';
            }
            // The original publisher who still has read access to the meeting may also edit.
            if (context.ArtifactOwnerUserID && UUIDsEqual(context.ArtifactOwnerUserID, user.ID)) {
                return 'Allow';
            }
            return 'Deny';
        } catch {
            return 'Deny';
        }
    }
}
