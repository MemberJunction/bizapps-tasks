import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, it, expect, vi, beforeEach } from 'vitest';
import { type EntityFieldInfo, type EntityInfo, type IMetadataProvider, UserInfo, WellKnownUserSource } from '@memberjunction/core';
import { EncodeRecordingShard } from '@memberjunction/ai-core-plus';
import { ChiefOfStaffWakeRegistry, COS_MEETINGS_TRANSCRIPT_WORKSTREAM_KEY } from '@mj-biz-apps/tasks-core';
import {
    BuildNotetakerMirrorMarker,
    MeetingTranscriptService,
    MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
    MJNotetakerTranscriptSource,
    TaskMeetingNotetaker,
} from '../meetings/index.js';
import { MEETINGS_ENTITY } from '../custom/action-helpers.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '../../../..');

const OWNER_ID = '11111111-1111-4111-8111-111111111111';
const OUTSIDER_ID = '11111111-1111-4111-8111-222222222222';
const PERSON_ID = '22222222-2222-4222-8222-222222222222';
const OUTSIDER_PERSON_ID = '22222222-2222-4222-8222-999999999999';
const MEETING_ID = '33333333-3333-4333-8333-333333333333';
const MEETING_ENTITY_ID = '44444444-4444-4444-8444-444444444444';
const SESSION_ENTITY_ID = '55555555-5555-4555-8555-555555555555';
const TYPE_ID = '66666666-6666-4666-8666-666666666666';
const SESSION_ID = '77777777-7777-4777-8777-777777777777';
const TRANSCRIPT_ID = '88888888-8888-4888-8888-888888888888';
const RUN_ID = '99999999-9999-4999-8999-999999999999';
const NOTE_ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const TASK_LINKED_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-000000000003';
const TASK_UNRELATED_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-000000000099';

function makeUser(id: string, name: string): UserInfo {
    return new UserInfo(null, { ID: id, Name: name, Email: `${name.toLowerCase()}@example.com`, Type: 'User', UserRoles: [] });
}

interface FakeRow {
    ID: string;
    [key: string]: string | number | boolean | Date | null | undefined | object | ((...args: never[]) => unknown);
}

function buildInMemoryProvider(tables: Map<string, FakeRow[]>): IMetadataProvider {
    const getTable = (name: string): FakeRow[] => {
        const list = tables.get(name) ?? [];
        tables.set(name, list);
        return list;
    };

    let seq = 10;
    const nextId = (entityName: string): string => {
        if (entityName === 'MJ: Notetaker Sessions') return SESSION_ID;
        if (entityName === 'MJ: Transcripts') return TRANSCRIPT_ID;
        if (entityName === 'MJ: Transcription Runs') return RUN_ID;
        if (entityName === 'MJ: Notetaker Notes') return NOTE_ID;
        seq += 1;
        return `cccccccc-cccc-4ccc-8ccc-${String(seq).padStart(12, '0')}`;
    };

    const createHandle = (entityName: string, initial?: FakeRow): FakeRow => {
        const h: FakeRow = {
            ...(initial ?? { ID: '' }),
            NewRecord: vi.fn(),
            Load: vi.fn(async (id: string) => {
                const found = getTable(entityName).find((r) => r.ID.toLowerCase() === id.toLowerCase());
                if (!found) return false;
                Object.assign(h, found);
                return true;
            }),
            Save: vi.fn(async () => {
                const table = getTable(entityName);
                if (!h.ID) h.ID = nextId(entityName);
                const snap: FakeRow = { ID: h.ID };
                for (const [k, v] of Object.entries(h)) {
                    if (typeof v !== 'function') snap[k] = v;
                }
                const idx = table.findIndex((r) => r.ID.toLowerCase() === snap.ID.toLowerCase());
                if (idx >= 0) table[idx] = snap;
                else table.push(snap);
                return true;
            }),
            Delete: vi.fn(async () => {
                const table = getTable(entityName);
                const idx = table.findIndex((r) => r.ID.toLowerCase() === h.ID.toLowerCase());
                if (idx >= 0) table.splice(idx, 1);
                return true;
            }),
        };
        return h;
    };

    const makeMockEntityInfo = (id: string, name: string): EntityInfo =>
        ({
            ID: id,
            Name: name,
            PrimaryKeys: [{ Name: 'ID', Type: 'uniqueidentifier', NeedsQuotes: true } as Partial<EntityFieldInfo> as EntityFieldInfo],
            GetUserPermisions: () => ({ CanCreate: false, CanRead: true, CanUpdate: false, CanDelete: false }),
        }) as Partial<EntityInfo> as EntityInfo;

    return {
        Entities: [
            makeMockEntityInfo(MEETING_ENTITY_ID, MEETINGS_ENTITY),
            makeMockEntityInfo(SESSION_ENTITY_ID, 'MJ: Notetaker Sessions'),
        ],
        GetEntityObject: vi.fn(async (entityName: string) => createHandle(entityName)),
        RunView: vi.fn(async (params: { EntityName: string; ExtraFilter?: string; ResultType?: string }) => {
            let rows = [...getTable(params.EntityName)];
            const filter = params.ExtraFilter ?? '';
            if (params.EntityName === MEETINGS_ENTITY) {
                const idMatch = /\bID\s*=\s*'([^']+)'/i.exec(filter);
                if (idMatch) rows = rows.filter((r) => r.ID.toLowerCase() === idMatch[1].toLowerCase());
            }
            if (params.EntityName === 'MJ: Notetaker Recording Shards') {
                const ch = /AudioChannel = '([^']+)'/.exec(filter);
                const idx = /ShardIndex = (\d+)/.exec(filter);
                rows = rows.filter(
                    (r) =>
                        (!ch || r['AudioChannel'] === ch[1]) &&
                        (!idx || Number(r['ShardIndex']) === Number(idx[1])),
                );
            }
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                const uid = /UserID = '([^']+)'/.exec(filter);
                if (uid) rows = rows.filter((r) => String(r['UserID'] ?? '').toLowerCase() === uid[1].toLowerCase());
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                const eid = /EntityID = '([^']+)'/.exec(filter);
                const rid = /RecordID = '([^']+)'/.exec(filter);
                if (!eid || !rid) {
                    return { Success: false, Results: [], ErrorMessage: `Invalid Task Links filter: ${filter}` };
                }
                rows = rows.filter(
                    (r) =>
                        String(r['EntityID'] ?? '').toLowerCase() === eid[1].toLowerCase() &&
                        String(r['RecordID'] ?? '').toLowerCase() === rid[1].toLowerCase(),
                );
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Tasks' && filter.includes('ID IN (')) {
                const inMatch = /ID IN \(([^)]+)\)/.exec(filter);
                if (inMatch) {
                    const ids = inMatch[1].split(',').map((s) => s.trim().replace(/^'|'$/g, '').toLowerCase());
                    rows = rows.filter((r) => ids.includes(r.ID.toLowerCase()));
                }
            }
            const results =
                params.ResultType === 'entity_object'
                    ? rows.map((r) => createHandle(params.EntityName, r))
                    : rows;
            return { Success: true, Results: results };
        }),
    } as Partial<IMetadataProvider> as IMetadataProvider;
}

describe('Wave 7B: TaskMeetingNotetaker & MJNotetakerTranscriptSource', () => {
    beforeEach(() => {
        vi.restoreAllMocks();
        ChiefOfStaffWakeRegistry.Instance.ClearHandler();
        vi.spyOn(WellKnownUserSource.Instance, 'GetSystemUser').mockResolvedValue(makeUser(OWNER_ID, 'System'));
        vi.spyOn(WellKnownUserSource.Instance, 'IsSystemUser').mockReturnValue(false);
    });

    it('ADV-1: seeds a dedicated Markdown Notetaker enhancement prompt matching CreateDefaultNotetakerEnhancementAdapter variables', () => {
        const typesJson = JSON.parse(
            fs.readFileSync(path.join(REPO_ROOT, 'metadata/notetaker-types/.tasks-notetaker-types.json'), 'utf8'),
        ) as Array<{ fields: Record<string, unknown> }>;
        const taskType = typesJson.find((t) => t.fields['Code'] === 'TaskMeeting');
        expect(taskType?.fields['EnhancementPromptID']).toBe(
            '@lookup:MJ: AI Prompts.Name=Tasks: Enhance Notetaker Meeting Notes',
        );
        expect(taskType?.fields['DefaultConfiguration']).toBe('{}');

        const promptsJson = JSON.parse(
            fs.readFileSync(path.join(REPO_ROOT, 'metadata/prompts/.meeting-prompts.json'), 'utf8'),
        ) as Array<{ fields: Record<string, unknown> }>;
        const enhancePrompt = promptsJson.find((p) => p.fields['Name'] === 'Tasks: Enhance Notetaker Meeting Notes');
        expect(enhancePrompt?.fields['ResponseFormat']).toBe('Markdown');
        expect(enhancePrompt?.fields['TemplateText']).toBe('@file:templates/tasks-enhance-notetaker-notes.template.md');

        const templateText = fs.readFileSync(
            path.join(REPO_ROOT, 'metadata/prompts/templates/tasks-enhance-notetaker-notes.template.md'),
            'utf8',
        );
        for (const expectedVar of [
            'SessionTitle',
            'TemplateSectionsMarkdown',
            'ScratchpadMarkdown',
            'TranscriptChunks',
            'DomainContext.AdditionalPromptContext',
            'DomainContext.ParticipantHints',
        ]) {
            expect(templateText).toContain(expectedVar);
        }
    });

    it('TaskMeetingNotetaker links MeetingTranscript, scopes domain context without raw emails, preserves unrelated AI drafts (ADV-2), and dispatches canonical wake', async () => {
        const tables = new Map<string, FakeRow[]>();
        const getTable = (name: string): FakeRow[] => {
            const list = tables.get(name) ?? [];
            tables.set(name, list);
            return list;
        };

        getTable('MJ: Notetaker Types').push({
            ID: TYPE_ID,
            Code: 'TaskMeeting',
            Name: 'Task Meeting Notetaker',
            DriverClass: 'TaskMeetingNotetaker',
            EnhancementPromptID: null,
        });
        getTable(MEETINGS_ENTITY).push({
            ID: MEETING_ID,
            Name: 'Weekly Product Sync',
            Visibility: 'Private',
            OrganizerPersonID: PERSON_ID,
        });
        getTable('MJ_BizApps_Common: People').push({
            ID: PERSON_ID,
            UserID: OWNER_ID,
            Email: 'alice@example.com',
        });
        getTable('MJ_BizApps_Tasks: Meeting Attendees').push({
            ID: 'bbbbbbbb-bbbb-4bbb-8bbb-000000000001',
            MeetingID: MEETING_ID,
            PersonID: PERSON_ID,
            DisplayName: 'Alice Owner',
            Email: 'alice@example.com',
            Role: 'Organizer',
        });
        getTable('MJ_BizApps_Tasks: Meeting Agenda Items').push({
            ID: 'bbbbbbbb-bbbb-4bbb-8bbb-000000000002',
            MeetingID: MEETING_ID,
            Name: 'Review Wave 7 launch criteria',
            Sequence: 1,
        });
        getTable('MJ_BizApps_Tasks: Task Links').push({
            ID: 'bbbbbbbb-bbbb-4bbb-8bbb-000000000010',
            TaskID: TASK_LINKED_ID,
            EntityID: MEETING_ENTITY_ID,
            RecordID: MEETING_ID,
        });
        getTable('MJ_BizApps_Tasks: Tasks').push(
            { ID: TASK_LINKED_ID, Name: 'Ship Notetaker runtime', Status: 'InProgress', Priority: 'High' },
            { ID: TASK_UNRELATED_ID, Name: 'Unrelated Org Task', Status: 'Open', Priority: 'Low' },
        );

        // ADV-2: Pre-existing AI Summary draft created by ProcessMeetingTranscript — MUST NOT be overwritten!
        getTable('MJ_BizApps_Tasks: Meeting Notes').push({
            ID: 'dddddddd-dddd-4ddd-8ddd-000000000001',
            MeetingID: MEETING_ID,
            Scope: 'Private',
            Source: 'AI',
            Kind: 'Summary',
            Status: 'Draft',
            AgendaItemID: null,
            OwnerUserID: OWNER_ID,
            TranscriptID: TRANSCRIPT_ID,
            Title: 'Existing ProcessMeetingTranscript Draft',
            Body: 'User hand-edited summary from ProcessMeetingTranscript.',
            ProposedTasks: '[{"title":"Keep me"}]',
        });

        const provider = buildInMemoryProvider(tables);
        const wakes: Array<{ targetUserID: string; workstreamKey: string; resumeState: Record<string, unknown> }> = [];
        ChiefOfStaffWakeRegistry.Instance.RegisterHandler(async (req) => {
            wakes.push(req);
            return true;
        });

        let capturedDomainContext: Record<string, unknown> = {};
        const notetaker = new TaskMeetingNotetaker({
            Provider: provider,
            DecodeChannelShards: async () => ({ Wav: Buffer.from('RIFF....WAVE'), DurationMs: 4_000 }),
            SpeechToText: {
                TranscribeAudio: async () => ({
                    Success: true,
                    Transcript: 'DECISION: Ship Wave 7B today.',
                    DurationSeconds: 4,
                    Segments: [{ StartMs: 0, EndMs: 4_000, Text: 'DECISION: Ship Wave 7B today.', IsFinal: true }],
                }),
            },
            Enhancer: {
                EnhanceNotes: async (params) => {
                    capturedDomainContext = params.DomainContext as Record<string, unknown>;
                    return {
                        Success: true,
                        MarkdownBody: '## Weekly Product Sync\n- DECISION: Ship Wave 7B today.',
                        AIPromptRunID: null,
                    };
                },
            },
            Now: () => new Date('2026-12-05T14:00:00Z'),
        });

        const owner = makeUser(OWNER_ID, 'Alice');
        const session = await notetaker.StartSession(
            {
                NotetakerTypeCode: 'TaskMeeting',
                Title: 'Weekly Product Sync',
                HostEntityID: MEETING_ENTITY_ID,
                HostRecordID: MEETING_ID,
                DisclosureMethod: 'Posted To Meeting',
                DisclosureNoticeText: 'Recording notes for Weekly Product Sync.',
                DisclosurePostedAt: new Date('2026-12-05T13:55:00Z'),
            },
            owner,
        );

        const shard = EncodeRecordingShard({
            ShardIndex: 0,
            StartSample: 0,
            SampleCount: 960,
            PacketCount: 1,
            Packets: [new Uint8Array([1, 2, 3])],
        });
        await notetaker.IngestShard(
            { SessionID: session.ID, AudioChannel: 'Mic', ShardBytes: shard, RecordedAt: new Date('2026-12-05T13:56:00Z') },
            owner,
        );

        await notetaker.FinalizeAndTranscribe(session.ID, owner);
        await notetaker.GenerateEnhancedNotes({ SessionID: session.ID }, owner);

        // ADV-3: Domain context contains meeting-scoped task, excludes unrelated task, and sends ZERO raw emails
        expect(capturedDomainContext['DomainLabel']).toBe('BizApps Tasks Meeting');
        expect(String(capturedDomainContext['AdditionalPromptContext'])).toContain('Ship Notetaker runtime');
        expect(String(capturedDomainContext['AdditionalPromptContext'])).not.toContain('Unrelated Org Task');
        const hints = capturedDomainContext['ParticipantHints'] as Array<{ DisplayName: string; Email: string | null }>;
        expect(hints).toEqual([{ DisplayName: 'Alice Owner', Email: null, Role: 'Organizer' }]);

        // ADV-2: Pre-existing ProcessMeetingTranscript draft untouched; new session-scoped mirror inserted with marker
        const allNotes = getTable('MJ_BizApps_Tasks: Meeting Notes');
        expect(allNotes).toHaveLength(2);
        expect(allNotes[0]['Body']).toBe('User hand-edited summary from ProcessMeetingTranscript.');
        expect(allNotes[1]['Body']).toContain('Ship Wave 7B today.');
        expect(allNotes[1]['Body']).toContain(BuildNotetakerMirrorMarker(SESSION_ID));

        // Re-enhancing updates ONLY the notetaker's own mirrored draft (still 2 rows, row 0 untouched)
        await notetaker.GenerateEnhancedNotes({ SessionID: session.ID }, owner);
        expect(getTable('MJ_BizApps_Tasks: Meeting Notes')).toHaveLength(2);
        expect(getTable('MJ_BizApps_Tasks: Meeting Notes')[0]['Body']).toBe(
            'User hand-edited summary from ProcessMeetingTranscript.',
        );

        // ADV-6: Canonical wake payload keys
        expect(wakes[0].workstreamKey).toBe(COS_MEETINGS_TRANSCRIPT_WORKSTREAM_KEY);
        expect(wakes[0].resumeState['eventType']).toBe('NotetakerNotesCompleted');
        expect(wakes[0].resumeState['meetingID']).toBe(MEETING_ID);
        expect(wakes[0].resumeState['noteID']).toBe(NOTE_ID);
    });

    it('ADV-3 & ADV-4: non-attendee owner receives empty domain context, skips mirroring, and completes GenerateEnhancedNotes without throwing', async () => {
        const tables = new Map<string, FakeRow[]>();
        const getTable = (name: string): FakeRow[] => {
            const list = tables.get(name) ?? [];
            tables.set(name, list);
            return list;
        };
        getTable('MJ: Notetaker Types').push({
            ID: TYPE_ID,
            Code: 'TaskMeeting',
            Name: 'Task Meeting Notetaker',
            DriverClass: 'TaskMeetingNotetaker',
            EnhancementPromptID: null,
        });
        getTable(MEETINGS_ENTITY).push({
            ID: MEETING_ID,
            Name: 'Confidential Exec Sync',
            Visibility: 'Standard',
            OrganizerPersonID: PERSON_ID,
        });
        getTable('MJ_BizApps_Common: People').push({ ID: OUTSIDER_PERSON_ID, UserID: OUTSIDER_ID });
        getTable('MJ_BizApps_Tasks: Meeting Attendees').push({
            ID: 'bbbbbbbb-bbbb-4bbb-8bbb-000000000001',
            MeetingID: MEETING_ID,
            PersonID: PERSON_ID,
            DisplayName: 'Alice Organizer',
            Role: 'Organizer',
        });
        getTable('MJ_BizApps_Tasks: Meeting Agenda Items').push({
            ID: 'bbbbbbbb-bbbb-4bbb-8bbb-000000000002',
            MeetingID: MEETING_ID,
            Name: 'Secret Agenda Topic',
            Sequence: 1,
        });

        const provider = buildInMemoryProvider(tables);
        let capturedDomainContext: Record<string, unknown> = { untouched: true };
        const notetaker = new TaskMeetingNotetaker({
            Provider: provider,
            DecodeChannelShards: async () => ({ Wav: Buffer.from('RIFF....WAVE'), DurationMs: 2_000 }),
            SpeechToText: {
                TranscribeAudio: async () => ({
                    Success: true,
                    Transcript: 'Private note.',
                    DurationSeconds: 2,
                    Segments: [{ StartMs: 0, EndMs: 2_000, Text: 'Private note.', IsFinal: true }],
                }),
            },
            Enhancer: {
                EnhanceNotes: async (params) => {
                    capturedDomainContext = params.DomainContext as Record<string, unknown>;
                    return { Success: true, MarkdownBody: '## Notes\nPrivate note.', AIPromptRunID: null };
                },
            },
            Now: () => new Date('2026-12-05T14:00:00Z'),
        });

        const outsider = makeUser(OUTSIDER_ID, 'Outsider');
        const sess = await notetaker.StartSession(
            {
                NotetakerTypeCode: 'TaskMeeting',
                Title: 'Personal Notes',
                HostEntityID: MEETING_ENTITY_ID,
                HostRecordID: MEETING_ID,
                DisclosureMethod: 'Posted To Meeting',
                DisclosureNoticeText: 'Personal capture disclosed.',
                DisclosurePostedAt: new Date('2026-12-05T13:55:00Z'),
            },
            outsider,
        );
        const shard = EncodeRecordingShard({
            ShardIndex: 0,
            StartSample: 0,
            SampleCount: 960,
            PacketCount: 1,
            Packets: [new Uint8Array([1, 2])],
        });
        await notetaker.IngestShard(
            { SessionID: sess.ID, AudioChannel: 'Mic', ShardBytes: shard, RecordedAt: new Date('2026-12-05T13:56:00Z') },
            outsider,
        );
        await notetaker.FinalizeAndTranscribe(sess.ID, outsider);

        // GenerateEnhancedNotes MUST succeed without throwing even though D8 refuses mirroring/context
        const enh = await notetaker.GenerateEnhancedNotes({ SessionID: sess.ID }, outsider);
        expect(enh.MarkdownBody).toContain('Private note.');
        expect(capturedDomainContext).toEqual({});
        expect(getTable('MJ_BizApps_Tasks: Meeting Transcripts')).toHaveLength(0);
        expect(getTable('MJ_BizApps_Tasks: Meeting Notes')).toHaveLength(0);
    });

    it('ADV-5 & ADV-8: MJNotetakerTranscriptSource ignores another user Private session and stale abandoned Recording sessions', async () => {
        const caller = makeUser(OUTSIDER_ID, 'Outsider');
        const provider = {
            Entities: [{ ID: MEETING_ENTITY_ID, Name: MEETINGS_ENTITY }],
            GetEntityObject: vi.fn(),
            RunView: vi.fn(async (params: { EntityName: string }) => {
                if (params.EntityName === 'MJ: Notetaker Sessions') {
                    return {
                        Success: true,
                        Results: [
                            // Another user's Private session -> must be ignored!
                            { ID: 'sess-other-private', OwnerUserID: OWNER_ID, VisibilityScope: 'Private', Status: 'Completed', TranscriptID: TRANSCRIPT_ID },
                            // Stale >48h Recording session -> must NOT keep reporting NotReady forever!
                            { ID: 'sess-abandoned', OwnerUserID: OUTSIDER_ID, VisibilityScope: 'Private', Status: 'Recording', TranscriptID: null, __mj_UpdatedAt: new Date('2020-01-01T00:00:00Z') },
                        ],
                    };
                }
                return { Success: true, Results: [] };
            }),
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const source = new MJNotetakerTranscriptSource(provider);
        const res = await source.ReadForMeeting(MEETING_ID, caller);
        expect(res.Status).toBe('NoSource');
        expect(res.TranscriptID).toBeNull();
    });

    it('MJNotetakerTranscriptSource returns NotReady while active session is transcribing and integrates with MeetingTranscriptService', async () => {
        const owner = makeUser(OWNER_ID, 'Alice');
        const svcProvider = {
            Entities: [{ ID: MEETING_ENTITY_ID, Name: MEETINGS_ENTITY }],
            GetEntityObject: vi.fn(async (entityName: string) => {
                if (entityName === MEETINGS_ENTITY) {
                    return {
                        ID: MEETING_ID,
                        Name: 'Live Sync',
                        Visibility: 'Private',
                        OrganizerPersonID: PERSON_ID,
                        Load: vi.fn().mockResolvedValue(true),
                    };
                }
                return { ID: '', NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true) };
            }),
            RunView: vi.fn(async (params: { EntityName: string }) => {
                if (params.EntityName === 'MJ_BizApps_Common: People') {
                    return { Success: true, Results: [{ ID: PERSON_ID, UserID: OWNER_ID }] };
                }
                if (params.EntityName === 'MJ_BizApps_Tasks: Meeting Attendees') {
                    return { Success: true, Results: [{ PersonID: PERSON_ID, Role: 'Organizer', Email: 'alice@example.com' }] };
                }
                if (params.EntityName === 'MJ: Notetaker Sessions') {
                    return {
                        Success: true,
                        Results: [
                            {
                                ID: SESSION_ID,
                                OwnerUserID: OWNER_ID,
                                VisibilityScope: 'Private',
                                Status: 'Transcribing',
                                TranscriptID: null,
                                __mj_UpdatedAt: new Date(),
                            },
                        ],
                    };
                }
                return { Success: true, Results: [] };
            }),
        } as Partial<IMetadataProvider> as IMetadataProvider;

        const externalRetriever = vi.fn();
        const svc = new MeetingTranscriptService(svcProvider, externalRetriever);
        const proc = await svc.ProcessMeetingTranscript(
            { MeetingID: MEETING_ID, SourceDriver: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY },
            owner,
        );
        expect(proc.Status).toBe('TRANSCRIPT_NOT_READY');
        expect(externalRetriever).not.toHaveBeenCalled();
    });
});
