import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, it, expect, vi, beforeEach } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';

const { runViewMock, getEntityObjectMock } = vi.hoisted(() => ({
    runViewMock: vi.fn(),
    getEntityObjectMock: vi.fn(),
}));

vi.mock('@memberjunction/global', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/global')>();
    return {
        ...actual,
        RegisterClass: () => () => {},
    };
});

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        LogError: vi.fn(),
        LogStatus: vi.fn(),
        Metadata: class {
            public static Provider = {
                Entities: [],
                GetEntityObject: getEntityObjectMock,
                RunView: runViewMock,
            };
        },
        RunView: class {
            public static FromMetadataProvider = () => ({ RunView: runViewMock });
            public RunView = runViewMock;
        },
    };
});

vi.mock('@memberjunction/core-entities', () => ({
    BaseArtifactPermissionDelegate: class {},
}));

import { MeetingArtifactPermissionDelegate } from '../MeetingArtifactPermissionDelegate.js';

const USER_ATTENDEE = { ID: 'aaaa1111-1111-4111-8111-111111111111', Name: 'Attendee' } as UserInfo;
const USER_OUTSIDER_DEV = { ID: 'bbbb2222-2222-4222-8222-222222222222', Name: 'Outsider Dev' } as UserInfo;
const MEETING_ID = '22222222-2222-4222-8222-222222222201';
const ARTIFACT_ID = '33333333-3333-4333-8333-333333333301';

describe('Wave 6 Phase T1 — MeetingArtifactPermissionDelegate & Metadata RLS/D5 Contracts', () => {
    beforeEach(() => {
        vi.clearAllMocks();
    });

    it('Frozen Test #1: MeetingArtifactPermissionDelegate fails closed (Deny) when a non-attendee cannot read a Private meeting, and grants Allow to attendees / organizer', async () => {
        const delegate = new MeetingArtifactPermissionDelegate();
        const provider = {
            Entities: [],
            GetEntityObject: getEntityObjectMock,
            RunView: runViewMock,
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const baseCtx = {
            ArtifactID: ARTIFACT_ID,
            DelegateEntityID: 'e-meeting',
            DelegateRecordID: MEETING_ID,
            ArtifactOwnerUserID: USER_ATTENDEE.ID,
            Provider: provider,
        } as Parameters<MeetingArtifactPermissionDelegate['CanRead']>[0];

        // Non-attendee: meeting.Load() returns false under RLS -> Deny for BOTH CanRead and CanEdit
        getEntityObjectMock.mockResolvedValueOnce({ Load: vi.fn().mockResolvedValue(false) });
        runViewMock.mockResolvedValueOnce({ Success: true, Results: [] }); // personIdForUser
        expect(await delegate.CanRead(baseCtx, USER_OUTSIDER_DEV)).toBe('Deny');

        getEntityObjectMock.mockResolvedValueOnce({ Load: vi.fn().mockResolvedValue(false) });
        runViewMock.mockResolvedValueOnce({ Success: true, Results: [] }); // personIdForUser
        expect(await delegate.CanEdit(baseCtx, USER_OUTSIDER_DEV)).toBe('Deny');

        // Attendee who can read the meeting: CanRead -> Allow; CanEdit -> Allow when ArtifactOwnerUserID matches
        getEntityObjectMock.mockResolvedValueOnce({
            ID: MEETING_ID,
            OrganizerPersonID: 'other-person',
            Load: vi.fn().mockResolvedValue(true),
        });
        runViewMock.mockResolvedValueOnce({ Success: true, Results: [{ ID: 'attendee-person' }] });
        expect(await delegate.CanRead(baseCtx, USER_ATTENDEE)).toBe('Allow');

        // Non-owner, non-organizer attendee: CanEdit -> Deny
        getEntityObjectMock.mockResolvedValueOnce({
            ID: MEETING_ID,
            OrganizerPersonID: 'other-person',
            Load: vi.fn().mockResolvedValue(true),
        });
        runViewMock.mockResolvedValueOnce({ Success: true, Results: [{ ID: 'attendee-person' }] });
        expect(
            await delegate.CanEdit(
                { ...baseCtx, ArtifactOwnerUserID: 'someone-else' } as Parameters<MeetingArtifactPermissionDelegate['CanEdit']>[0],
                USER_ATTENDEE,
            ),
        ).toBe('Deny');

        // Provider throws -> fails closed to Deny
        getEntityObjectMock.mockRejectedValueOnce(new Error('DB transient error'));
        expect(await delegate.CanRead(baseCtx, USER_OUTSIDER_DEV)).toBe('Deny');
    });

    it('Frozen Test #1 (Metadata D5): removes unfiltered Developer & Integration grants on all 9 meeting entities and binds RLS filters to UI role', () => {
        const repoRoot = resolve(process.cwd(), '../..');
        const permsJson = JSON.parse(
            readFileSync(resolve(repoRoot, 'metadata/entities/.ui-role-permissions.json'), 'utf8'),
        ) as Array<{
            fields?: { Name?: string };
            relatedEntities?: {
                'MJ: Entity Permissions'?: Array<{
                    primaryKey?: { ID?: string };
                    fields?: {
                        CanRead?: number;
                        CanCreate?: number;
                        CanUpdate?: number;
                        CanDelete?: number;
                        ReadRLSFilterID?: string;
                    };
                }>;
            };
        }>;

        const meetingEntities = [
            'MJ_BizApps_Tasks: Meetings',
            'MJ_BizApps_Tasks: Meeting Series',
            'MJ_BizApps_Tasks: Meeting Series Attendees',
            'MJ_BizApps_Tasks: Meeting Attendees',
            'MJ_BizApps_Tasks: Meeting Agenda Items',
            'MJ_BizApps_Tasks: Meeting Notes',
            'MJ_BizApps_Tasks: Meeting Links',
            'MJ_BizApps_Tasks: Meeting Transcripts',
            'MJ_BizApps_Tasks: Meeting Decisions',
        ];

        for (const entityName of meetingEntities) {
            const entry = permsJson.find((e) => e.fields?.Name === entityName);
            expect(entry, `Missing .ui-role-permissions.json entry for ${entityName}`).toBeDefined();
            const perms = entry?.relatedEntities?.['MJ: Entity Permissions'] ?? [];
            const devPerm = perms.find((p) => p.primaryKey?.ID?.includes('RoleID=@lookup:MJ: Roles.Name=Developer'));
            const intPerm = perms.find((p) => p.primaryKey?.ID?.includes('RoleID=@lookup:MJ: Roles.Name=Integration'));
            const uiPerm = perms.find((p) => p.primaryKey?.ID?.includes('RoleID=@lookup:MJ: Roles.Name=UI'));

            expect(devPerm?.fields, `Developer grant on ${entityName}`).toMatchObject({
                CanRead: 0,
                CanCreate: 0,
                CanUpdate: 0,
                CanDelete: 0,
            });
            expect(intPerm?.fields, `Integration grant on ${entityName}`).toMatchObject({
                CanRead: 0,
                CanCreate: 0,
                CanUpdate: 0,
                CanDelete: 0,
            });
            expect(uiPerm?.fields?.CanRead, `UI CanRead on ${entityName}`).toBe(1);
            expect(uiPerm?.fields?.ReadRLSFilterID, `UI ReadRLSFilterID on ${entityName}`).toBeTruthy();

            if (entityName === 'MJ_BizApps_Tasks: Meeting Notes' || entityName === 'MJ_BizApps_Tasks: Meeting Decisions') {
                expect(uiPerm?.fields?.ReadRLSFilterID).toContain('Tasks: Visible Meeting Notes');
            }
            if (entityName === 'MJ_BizApps_Tasks: Meeting Transcripts') {
                expect(uiPerm?.fields?.ReadRLSFilterID).toContain('Tasks: Visible Meeting Transcripts');
            }
        }
    });

    it('RLS metadata provides dual-dialect SQL Server & PostgreSQL variants for Meeting Notes/Decisions and Meeting Transcripts, and Tasks opts into FIELD_SUGGESTION', () => {
        const repoRoot = resolve(process.cwd(), '../..');
        const rlsJson = JSON.parse(
            readFileSync(resolve(repoRoot, 'metadata/row-level-security-filters/.row-level-security-filters.json'), 'utf8'),
        ) as Array<{ fields?: { Name?: string; FilterText?: string; PlatformVariants?: string } }>;

        const notesFilter = rlsJson.find((f) => f.fields?.Name === 'Tasks: Visible Meeting Notes');
        expect(notesFilter?.fields?.FilterText).toContain("[Scope] = N'Shared'");
        expect(notesFilter?.fields?.FilterText).toContain('[OwnerUserID]');
        expect(notesFilter?.fields?.PlatformVariants).toContain('"postgresql"');
        expect(notesFilter?.fields?.PlatformVariants).toContain('OwnerUserID');

        const transcriptFilter = rlsJson.find((f) => f.fields?.Name === 'Tasks: Visible Meeting Transcripts');
        expect(transcriptFilter?.fields?.FilterText).toContain('[__mj].[Transcript]');
        expect(transcriptFilter?.fields?.FilterText).toContain('[VisibilityScope]');
        expect(transcriptFilter?.fields?.PlatformVariants).toContain('"postgresql"');
        expect(transcriptFilter?.fields?.PlatformVariants).toContain('VisibilityScope');

        const entitiesJson = JSON.parse(
            readFileSync(resolve(repoRoot, 'metadata/entities/.entities.json'), 'utf8'),
        ) as Array<{
            primaryKey?: { ID?: string };
            fields?: {
                AllowUserSearchAPI?: boolean;
                Configuration?: { Comments?: { AllowedCommentTypes?: string[] } };
            };
        }>;
        const tasksEntry = entitiesJson.find((e) => e.primaryKey?.ID?.includes('MJ_BizApps_Tasks: Tasks'));
        expect(tasksEntry?.fields?.Configuration?.Comments?.AllowedCommentTypes).toContain('FIELD_SUGGESTION');

        const notesEntry = entitiesJson.find((e) => e.primaryKey?.ID?.includes('MJ_BizApps_Tasks: Meeting Notes'));
        expect(notesEntry?.fields?.AllowUserSearchAPI).toBe(true);
    });
});
