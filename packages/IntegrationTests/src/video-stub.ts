/**
 * A meeting provider driver stub for the integration harness, loaded into MJAPI with
 * `--import <this package>/dist/video-stub.js`: it extends MJ Core's `BaseMeetingProvider`
 * and exercises the full base-class normalization, host-ownership, and retry pipeline via
 * an in-memory stub credential resolver, recording each update/delete call as a note on the
 * meeting so checks can verify over the wire that `MeetingEntityServer` invoked the core
 * meeting provider after the commit.
 */
import { Metadata, RunView, type UserInfo } from '@memberjunction/core';
import type { MJMeetingProviderEntity } from '@memberjunction/core-entities';
import {
    BaseMeetingProvider,
    type IMeetingCredentialResolver,
    type NormalizedPlatformMeetingInput,
    type PlatformMeetingInput,
    type PlatformMeetingOperationOptions,
    type PlatformMeetingResult,
    type ProviderCreateMeetingOutput,
    type ResolvedMeetingCredential,
} from '@memberjunction/meeting-providers';
import { RegisterClass } from '@memberjunction/global';
import type { mjBizAppsTasksMeetingNoteEntity } from '@mj-biz-apps/tasks-entities';
import { MEETING_ENTITY, MEETING_NOTE_ENTITY } from '@mj-biz-apps/tasks-core';

export const FAKE_VIDEO_DRIVER_CLASS = 'FakeVideoProvider';

const FAKE_CREDENTIAL_RESOLVER: IMeetingCredentialResolver = {
    ResolveForProvider: async (provider: MJMeetingProviderEntity): Promise<ResolvedMeetingCredential> => ({
        Mode: 'OrgCredential',
        Provider: provider,
        OrgCredentialValues: { stub: 'true' },
    }),
};

@RegisterClass(BaseMeetingProvider, FAKE_VIDEO_DRIVER_CLASS)
export class FakeVideoProvider extends BaseMeetingProvider {
    private readonly _meetingOwners = new Map<string, string | null>();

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

    public override CreateMeeting(
        provider: MJMeetingProviderEntity,
        input: PlatformMeetingInput,
        contextUser: UserInfo,
        options?: PlatformMeetingOperationOptions
    ): Promise<PlatformMeetingResult> {
        return super.CreateMeeting(provider, input, contextUser, {
            ...options,
            CredentialResolver: options?.CredentialResolver ?? FAKE_CREDENTIAL_RESOLVER,
        });
    }

    public override UpdateMeeting(
        provider: MJMeetingProviderEntity,
        providerMeetingId: string,
        input: PlatformMeetingInput,
        contextUser: UserInfo,
        options?: PlatformMeetingOperationOptions
    ): Promise<void> {
        return super.UpdateMeeting(provider, providerMeetingId, input, contextUser, {
            ...options,
            CredentialResolver: options?.CredentialResolver ?? FAKE_CREDENTIAL_RESOLVER,
        });
    }

    public override DeleteMeeting(
        provider: MJMeetingProviderEntity,
        providerMeetingId: string,
        contextUser: UserInfo,
        options?: PlatformMeetingOperationOptions
    ): Promise<void> {
        return super.DeleteMeeting(provider, providerMeetingId, contextUser, {
            ...options,
            CredentialResolver: options?.CredentialResolver ?? FAKE_CREDENTIAL_RESOLVER,
        });
    }

    protected async DoCreateMeeting(
        _provider: MJMeetingProviderEntity,
        input: NormalizedPlatformMeetingInput,
        _credential: ResolvedMeetingCredential,
        hostEmail: string | null,
        _contextUser: UserInfo
    ): Promise<ProviderCreateMeetingOutput> {
        const providerMeetingId = `fake-${Date.now()}`;
        this._meetingOwners.set(providerMeetingId, hostEmail);
        return {
            JoinURL: `https://fake.video/${encodeURIComponent(input.Title)}`,
            ProviderMeetingID: providerMeetingId,
            DialInDetails: null,
            HostEmail: hostEmail,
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
        providerMeetingId: string,
        _credential: ResolvedMeetingCredential,
        contextUser: UserInfo
    ): Promise<{ Found: boolean; HostEmail: string | null }> {
        const recorded = this._meetingOwners.get(providerMeetingId);
        return { Found: true, HostEmail: recorded ?? contextUser.Email ?? null };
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
