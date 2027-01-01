import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, it, expect } from 'vitest';

interface EntityAccessPolicyFileRecord {
    primaryKey?: { ID?: string };
    fields?: {
        EntityID?: string;
        Name?: string;
        PolicyKind?: string;
        PrincipalSourceType?: string;
        InheritUpHierarchy?: boolean;
        PropagatesToLinked?: boolean;
        ConditionRulesJSON?: string;
    };
}

describe('Wave 6 Phase T1 / Slice 5B — Native RecordAccessGrant Delegation & Metadata RLS/D5 Contracts', () => {
    it('Slice 5B: retires MeetingArtifactPermissionDelegate cleanly in favor of native __mj.RecordAccessGrant delegation on Meetings', async () => {
        const repoRoot = resolve(process.cwd(), '../..');
        expect(
            existsSync(resolve(repoRoot, 'packages/EntitiesServer/src/MeetingArtifactPermissionDelegate.ts')),
            'MeetingArtifactPermissionDelegate.ts must be deleted in Slice 5B',
        ).toBe(false);

        const indexSrc = readFileSync(resolve(repoRoot, 'packages/EntitiesServer/src/index.ts'), 'utf8');
        expect(indexSrc).not.toContain('MeetingArtifactPermissionDelegate');

        const policies = JSON.parse(
            readFileSync(resolve(repoRoot, 'metadata/entity-access-policies/.tasks-entity-access-policies.json'), 'utf8'),
        ) as EntityAccessPolicyFileRecord[];

        const meetingPolicies = policies.filter(
            (p) => p.fields?.EntityID === '@lookup:MJ: Entities.Name=MJ_BizApps_Tasks: Meetings',
        );
        expect(meetingPolicies.length).toBeGreaterThanOrEqual(6);

        // Private meetings must NOT inherit up supervisor chains, while propagating to directly delegated MJ Docs
        const privateOrganizer = meetingPolicies.find((p) => p.fields?.Name === 'Meetings: Organizer (Private)');
        expect(privateOrganizer?.fields).toMatchObject({
            PolicyKind: 'Owner',
            PrincipalSourceType: 'Person',
            InheritUpHierarchy: false,
            PropagatesToLinked: true,
        });
        expect(privateOrganizer?.fields?.ConditionRulesJSON).toContain('"Private"');

        const standardOrganizer = meetingPolicies.find((p) => p.fields?.Name === 'Meetings: Organizer (Standard)');
        expect(standardOrganizer?.fields).toMatchObject({
            PolicyKind: 'Owner',
            PrincipalSourceType: 'Person',
            InheritUpHierarchy: true,
            PropagatesToLinked: true,
        });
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
