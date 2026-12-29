import { Metadata, RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { NormalizeTranscriptText } from '@memberjunction/meeting-providers';
import { EscapeSQLString, IsValidUUID } from '@memberjunction/global';
import {
    CORE_TRANSCRIPT_ENTITY,
    CORE_TRANSCRIPT_SEGMENT_ENTITY,
    TasksLimitsResolver,
} from '@mj-biz-apps/tasks-core';
import { MEETING_TRANSCRIPTS_ENTITY, MEETINGS_ENTITY } from '../custom/action-helpers.js';

export const MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY = 'MJNotetakerTranscriptSource';
const CORE_NOTETAKER_SESSION_ENTITY = 'MJ: Notetaker Sessions';

export type NotetakerTranscriptReadStatus = 'Ready' | 'NotReady' | 'NoSource';

export interface NotetakerTranscriptReadResult {
    Status: NotetakerTranscriptReadStatus;
    SourceKey: string;
    TranscriptID: string | null;
    NotetakerSessionID: string | null;
    PlainText: string | null;
    Speakers: string[];
    SegmentCount: number;
    Message: string;
}

interface RawNotetakerSessionRow {
    ID: string;
    OwnerUserID?: string | null;
    VisibilityScope?: string | null;
    Status: string;
    TranscriptID: string | null;
    __mj_UpdatedAt?: string | Date | null;
}

interface RawCoreTranscriptRow {
    ID: string;
    Status: string;
    ActiveTranscriptionRunID: string | null;
}

interface RawCoreSegmentRow {
    SpeakerLabel: string | null;
    SpeakerKey: string | null;
    Text: string;
}

/**
 * Core-transcript reader for MJ Notetaker sessions linked to a BizApps Tasks `Meeting` (`Master Plan §8`).
 *
 * Reads existing `MJ: Notetaker Sessions`, `MJ: Transcripts`, and `MJ: Transcript Segments` strictly
 * under `contextUser` so MJ Core Native DB RLS remains the single visibility gate. Never makes external
 * network calls and never duplicates `MJ: Transcripts` rows.
 */
export class MJNotetakerTranscriptSource {
    constructor(private readonly provider: IMetadataProvider = Metadata.Provider) {}

    public async ReadForMeeting(meetingId: string, contextUser: UserInfo): Promise<NotetakerTranscriptReadResult> {
        const cleanMeetingId = meetingId?.trim() ?? '';
        if (!IsValidUUID(cleanMeetingId)) {
            return {
                Status: 'NoSource',
                SourceKey: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
                TranscriptID: null,
                NotetakerSessionID: null,
                PlainText: null,
                Speakers: [],
                SegmentCount: 0,
                Message: `Invalid MeetingID '${meetingId}'.`,
            };
        }

        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);

        // 1. Check explicit MeetingTranscript rows stamped with a NotetakerSessionID
        const linkedRes = await rv.RunView<{ TranscriptID: string; NotetakerSessionID: string | null }>(
            {
                EntityName: MEETING_TRANSCRIPTS_ENTITY,
                ExtraFilter: `MeetingID = '${EscapeSQLString(cleanMeetingId)}' AND NotetakerSessionID IS NOT NULL`,
                Fields: ['TranscriptID', 'NotetakerSessionID'],
                OrderBy: 'IsPrimary DESC, LinkedAt DESC',
                MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (linkedRes?.Success && linkedRes.Results) {
            for (const row of linkedRes.Results) {
                if (!row.TranscriptID || !IsValidUUID(row.TranscriptID)) continue;
                const loaded = await this.readReadyCoreTranscript(
                    rv,
                    row.TranscriptID,
                    row.NotetakerSessionID ?? null,
                    contextUser,
                );
                if (loaded) {
                    return loaded;
                }
            }
        }

        // 2. Fall back to MJ: Notetaker Sessions hosted directly on this Meeting (under caller's RLS)
        const meetingEntity = this.provider.Entities.find(
            (e) => e.Name.toLowerCase() === MEETINGS_ENTITY.toLowerCase(),
        );
        if (!meetingEntity) {
            return {
                Status: 'NoSource',
                SourceKey: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
                TranscriptID: null,
                NotetakerSessionID: null,
                PlainText: null,
                Speakers: [],
                SegmentCount: 0,
                Message: 'No Notetaker session found for this meeting.',
            };
        }

        // ADV-5: Defense-in-depth ownership/visibility filter alongside Core Native DB RLS
        const sessionRes = await rv.RunView<RawNotetakerSessionRow>(
            {
                EntityName: CORE_NOTETAKER_SESSION_ENTITY,
                ExtraFilter:
                    `HostEntityID = '${EscapeSQLString(meetingEntity.ID)}' ` +
                    `AND HostRecordID = '${EscapeSQLString(cleanMeetingId)}' ` +
                    `AND (OwnerUserID = '${EscapeSQLString(contextUser.ID)}' OR VisibilityScope <> 'Private')`,
                Fields: ['ID', 'OwnerUserID', 'VisibilityScope', 'Status', 'TranscriptID', '__mj_UpdatedAt'],
                OrderBy: '__mj_CreatedAt DESC',
                MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (!sessionRes?.Success || !sessionRes.Results?.length) {
            return {
                Status: 'NoSource',
                SourceKey: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
                TranscriptID: null,
                NotetakerSessionID: null,
                PlainText: null,
                Speakers: [],
                SegmentCount: 0,
                Message: 'No MJ Notetaker session is linked to this meeting.',
            };
        }

        // ADV-8: Bound active in-progress NotReady window by configured transcript poll window so abandoned sessions never block forever
        const staleCutoffMs = Date.now() - limits.Tuning.TranscriptPollDefaultWindowHours * 60 * 60 * 1000;
        let inProgressSessionId: string | null = null;
        for (const sess of sessionRes.Results) {
            // Defense-in-depth check in memory as well (for mock providers that do not evaluate ExtraFilter)
            if (
                sess.VisibilityScope === 'Private' &&
                sess.OwnerUserID &&
                sess.OwnerUserID.toLowerCase() !== contextUser.ID.toLowerCase()
            ) {
                continue;
            }
            if (sess.TranscriptID && IsValidUUID(sess.TranscriptID)) {
                const loaded = await this.readReadyCoreTranscript(rv, sess.TranscriptID, sess.ID, contextUser);
                if (loaded) {
                    return loaded;
                }
            }
            if (
                !inProgressSessionId &&
                (sess.Status === 'Recording' ||
                    sess.Status === 'Paused' ||
                    sess.Status === 'Transcribing' ||
                    sess.Status === 'Preparing')
            ) {
                const updatedMs = sess.__mj_UpdatedAt ? new Date(sess.__mj_UpdatedAt).getTime() : NaN;
                const isAbandoned = Number.isFinite(updatedMs) && updatedMs < staleCutoffMs;
                if (!isAbandoned) {
                    inProgressSessionId = sess.ID;
                }
            }
        }

        if (inProgressSessionId) {
            return {
                Status: 'NotReady',
                SourceKey: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
                TranscriptID: null,
                NotetakerSessionID: inProgressSessionId,
                PlainText: null,
                Speakers: [],
                SegmentCount: 0,
                Message: `MJ Notetaker session '${inProgressSessionId}' is still capturing or transcribing.`,
            };
        }

        return {
            Status: 'NoSource',
            SourceKey: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
            TranscriptID: null,
            NotetakerSessionID: null,
            PlainText: null,
            Speakers: [],
            SegmentCount: 0,
            Message: 'No completed MJ Notetaker transcript is available for this meeting.',
        };
    }

    private async readReadyCoreTranscript(
        rv: RunView,
        transcriptId: string,
        notetakerSessionId: string | null,
        contextUser: UserInfo,
    ): Promise<NotetakerTranscriptReadResult | null> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const trRes = await rv.RunView<RawCoreTranscriptRow>(
            {
                EntityName: CORE_TRANSCRIPT_ENTITY,
                ExtraFilter: `ID = '${EscapeSQLString(transcriptId)}' AND Status = 'Ready'`,
                Fields: ['ID', 'Status', 'ActiveTranscriptionRunID'],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            contextUser,
        );
        const transcript = trRes?.Success ? trRes.Results?.[0] : undefined;
        if (!transcript?.ID) {
            return null;
        }

        const segFilter = transcript.ActiveTranscriptionRunID
            ? `TranscriptID = '${EscapeSQLString(transcript.ID)}' AND TranscriptionRunID = '${EscapeSQLString(transcript.ActiveTranscriptionRunID)}'`
            : `TranscriptID = '${EscapeSQLString(transcript.ID)}'`;
        const segRes = await rv.RunView<RawCoreSegmentRow>(
            {
                EntityName: CORE_TRANSCRIPT_SEGMENT_ENTITY,
                ExtraFilter: segFilter,
                Fields: ['SpeakerLabel', 'SpeakerKey', 'Text'],
                OrderBy: 'Sequence ASC',
                MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (!segRes?.Success || !segRes.Results?.length) {
            return null;
        }

        const lines = segRes.Results.map((s) => {
            const speaker = (s.SpeakerLabel ?? s.SpeakerKey ?? '').trim();
            return speaker ? `${speaker}: ${s.Text}` : s.Text;
        });
        const plainText = lines.join('\n').trim();
        if (!plainText) {
            return null;
        }
        const normalized = NormalizeTranscriptText(plainText);
        return {
            Status: 'Ready',
            SourceKey: MJ_NOTETAKER_TRANSCRIPT_SOURCE_KEY,
            TranscriptID: transcript.ID,
            NotetakerSessionID: notetakerSessionId,
            PlainText: normalized.PlainText || plainText,
            Speakers: normalized.Speakers,
            SegmentCount: segRes.Results.length,
            Message: `Loaded ${segRes.Results.length} segment(s) from MJ Notetaker transcript '${transcript.ID}'.`,
        };
    }
}
