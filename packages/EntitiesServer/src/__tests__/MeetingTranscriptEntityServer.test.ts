import { describe, it, expect, vi, beforeEach } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

const { wakeMock, runAfterCommitMock } = vi.hoisted(() => ({
    wakeMock: vi.fn(),
    runAfterCommitMock: vi.fn((_provider: unknown, _label: string, fn: () => Promise<void>) => {
        void fn();
    }),
}));

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return {
        ...actual,
        RegisterClass: () => () => {},
    };
});

vi.mock('@mj-biz-apps/tasks-entities', () => ({
    mjBizAppsTasksMeetingTranscriptEntity: class {
        public ID = '77777777-7777-4777-8777-777777777701';
        public MeetingID = '22222222-2222-4222-8222-222222222201';
        public TranscriptID = '66666666-6666-4666-8666-666666666601';
        public IsSaved = false;
        public ContextCurrentUser: UserInfo | null = {
            ID: 'aaaa1111-1111-4111-8111-111111111111',
            Name: 'Alice Ng',
            Email: 'alice@example.com',
        } as Partial<UserInfo> as UserInfo;
        public ProviderToUse: IMetadataProvider = {} as Partial<IMetadataProvider> as IMetadataProvider;
        public RunViewProviderToUse = undefined;

        public async Save(): Promise<boolean> {
            this.IsSaved = true;
            return true;
        }
    },
}));

vi.mock('../after-commit.js', () => ({
    capturePostCommitToken: () => 'token-1',
    runAfterCommit: runAfterCommitMock,
}));

vi.mock('../cos-wake-helpers.js', () => ({
    wakeMeetingParticipantsForTranscript: wakeMock,
}));

import { MeetingTranscriptEntityServer } from '../MeetingTranscriptEntityServer.js';

describe('MeetingTranscriptEntityServer', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        wakeMock.mockResolvedValue(2);
    });

    it('fires coalesced MeetingTranscriptAttached CoS wake after commit when a new link is created', async () => {
        const entity = new MeetingTranscriptEntityServer();
        const saved = await entity.Save();

        expect(saved).toBe(true);
        expect(runAfterCommitMock).toHaveBeenCalledTimes(1);
        expect(wakeMock).toHaveBeenCalledTimes(1);
        expect(wakeMock).toHaveBeenCalledWith(
            expect.objectContaining({
                meetingID: '22222222-2222-4222-8222-222222222201',
                eventType: 'MeetingTranscriptAttached',
                hasTranscriptFile: true,
                excludeActingUser: false,
            }),
        );
    });

    it('does not re-fire MeetingTranscriptAttached when updating an existing link', async () => {
        const entity = new MeetingTranscriptEntityServer();
        (entity as { IsSaved: boolean }).IsSaved = true;

        const saved = await entity.Save();

        expect(saved).toBe(true);
        expect(runAfterCommitMock).not.toHaveBeenCalled();
        expect(wakeMock).not.toHaveBeenCalled();
    });
});
