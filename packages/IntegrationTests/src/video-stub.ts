/**
 * A meeting provider driver stub for the integration harness, loaded into MJAPI with
 * `--import <this package>/dist/video-stub.js`: it extends MJ Core's `BaseMeetingProvider`
 * and records each update/delete call as a note on the meeting so checks can verify over the
 * wire that `MeetingEntityServer` invoked the core meeting provider after the commit.
 */
import { Metadata, RunView, type UserInfo } from '@memberjunction/core';
import type { MJMeetingProviderEntity } from '@memberjunction/core-entities';
import {
    BaseMeetingProvider,
    type NormalizedPlatformMeetingInput,
    type PlatformMeetingInput,
    type PlatformMeetingOperationOptions,
    type PlatformMeetingResult,
    type ResolvedMeetingCredential,
} from '@memberjunction/core-actions';
import { RegisterClass } from '@memberjunction/global';
import type { mjBizAppsTasksMeetingNoteEntity } from '@mj-biz-apps/tasks-entities';
import { MEETING_ENTITY, MEETING_NOTE_ENTITY } from '@mj-biz-apps/tasks-core';

export const FAKE_VIDEO_DRIVER_CLASS = 'FakeVideoProvider';

@RegisterClass(BaseMeetingProvider, FAKE_VIDEO_DRIVER_CLASS)
export class FakeVideoProvider extends BaseMeetingProvider {
    public get DriverKey(): string {
        return FAKE_VIDEO_DRIVER_CLASS;
    }

    public get ProviderDisplayName(): string {
        return 'Fake Meeting Provider';
    }

    protected ValidateCredential(
        _provider: MJMeetingProviderEntity,
        _credential: ResolvedMeetingCredential
    ): boolean {
        return true;
    }

    public override async CreateMeeting(
        provider: MJMeetingProviderEntity,
        input: PlatformMeetingInput,
        _contextUser: UserInfo,
        _options?: PlatformMeetingOperationOptions
    ): Promise<PlatformMeetingResult> {
        return {
            JoinURL: `https://fake.video/${encodeURIComponent(input.Title)}`,
            ProviderMeetingID: `fake-${Date.now()}`,
            DialInDetails: null,
            MeetingProviderID: provider.ID,
            CredentialMode: 'OrgCredential',
        };
    }

    public override async UpdateMeeting(
        _provider: MJMeetingProviderEntity,
        providerMeetingId: string,
        _input: PlatformMeetingInput,
        contextUser: UserInfo,
        _options?: PlatformMeetingOperationOptions
    ): Promise<void> {
        await this.note(providerMeetingId, `FakeVideoProvider updated video meeting ${providerMeetingId}`, contextUser);
    }

    public override async DeleteMeeting(
        _provider: MJMeetingProviderEntity,
        providerMeetingId: string,
        contextUser: UserInfo,
        _options?: PlatformMeetingOperationOptions
    ): Promise<void> {
        await this.note(providerMeetingId, `FakeVideoProvider deleted video meeting ${providerMeetingId}`, contextUser);
    }

    protected async DoCreateMeeting(
        provider: MJMeetingProviderEntity,
        input: NormalizedPlatformMeetingInput,
        credential: ResolvedMeetingCredential,
        _hostEmail: string | null,
        _contextUser: UserInfo
    ): Promise<PlatformMeetingResult> {
        return {
            JoinURL: `https://fake.video/${encodeURIComponent(input.Title)}`,
            ProviderMeetingID: `fake-${Date.now()}`,
            DialInDetails: null,
            MeetingProviderID: provider.ID,
            CredentialMode: credential.Mode,
        };
    }

    protected async DoUpdateMeeting(
        _provider: MJMeetingProviderEntity,
        providerMeetingId: string,
        _input: NormalizedPlatformMeetingInput,
        _credential: ResolvedMeetingCredential,
        contextUser: UserInfo
    ): Promise<void> {
        await this.note(providerMeetingId, `FakeVideoProvider updated video meeting ${providerMeetingId}`, contextUser);
    }

    protected async DoDeleteMeeting(
        _provider: MJMeetingProviderEntity,
        providerMeetingId: string,
        _credential: ResolvedMeetingCredential,
        contextUser: UserInfo
    ): Promise<void> {
        await this.note(providerMeetingId, `FakeVideoProvider deleted video meeting ${providerMeetingId}`, contextUser);
    }

    protected async DoGetMeetingOwner(
        _provider: MJMeetingProviderEntity,
        _providerMeetingId: string,
        _credential: ResolvedMeetingCredential,
        contextUser: UserInfo
    ): Promise<{ Found: boolean; HostEmail: string | null }> {
        return { Found: true, HostEmail: contextUser.Email ?? null };
    }

    /** The call, written as a note on the meeting that carries the provider's meeting id. */
    private async note(providerMeetingId: string, body: string, contextUser: UserInfo): Promise<void> {
        const meetings = await new RunView().RunView<{ ID: string }>(
            { EntityName: MEETING_ENTITY, ExtraFilter: `VideoMeetingID = '${providerMeetingId.replace(/'/g, "''")}'`, Fields: ['ID'], ResultType: 'simple', MaxRows: 1 },
            contextUser,
        );
        const meetingId = meetings.Success ? meetings.Results[0]?.ID : undefined;
        if (!meetingId) return;
        const note = await new Metadata().GetEntityObject<mjBizAppsTasksMeetingNoteEntity>(MEETING_NOTE_ENTITY, contextUser);
        note.NewRecord();
        note.MeetingID = meetingId;
        note.Kind = 'Notes';
        note.Title = 'Meeting provider';
        note.Body = body;
        note.Source = 'Manual';
        note.Status = 'Final';
        await note.Save();
    }
}

export function LoadFakeVideoProvider(): void {}
