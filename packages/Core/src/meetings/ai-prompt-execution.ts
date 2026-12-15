import { RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { EscapeSQLString } from '@memberjunction/global';
import { TasksLimitsResolver } from '../config/TasksLimits.js';
import {
    CORE_TRANSCRIPT_ENTITY,
    CORE_TRANSCRIPT_SEGMENT_ENTITY,
    MEETING_TRANSCRIPT_ENTITY,
} from './entity-names.js';

export const AI_PROMPTS_ENTITY = 'MJ: AI Prompts';

export interface ExecutedMeetingPromptResult<T = unknown> {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    parsed: T;
    promptRunId: string | null;
}

export type MeetingAIPromptExecutor = (
    provider: IMetadataProvider,
    promptId: string,
    data: Record<string, unknown>,
    contextUser: UserInfo,
) => Promise<ExecutedMeetingPromptResult | null>;

let registeredPromptExecutor: MeetingAIPromptExecutor | null = null;

/** Registers a server-side AI prompt executor (used when running directly on the server without GraphQLDataProvider). */
export function registerMeetingAIPromptExecutor(executor: MeetingAIPromptExecutor | null): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    registeredPromptExecutor = executor;
}

/**
 * Resolves a meeting AI prompt ID: uses `explicitPromptId` when set (for example `MeetingType.NotesPromptID`),
 * otherwise looks up the active `MJ: AI Prompts` record by `promptName`.
 */
export async function resolveMeetingPromptId(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    provider: IMetadataProvider,
    explicitPromptId: string | null | undefined,
    promptName: string,
    contextUser: UserInfo,
): Promise<string | null> {
    if (explicitPromptId?.trim()) return explicitPromptId.trim();
    try {
        const res = await RunView.FromMetadataProvider(provider).RunView<{ ID: string }>(
            {
                EntityName: AI_PROMPTS_ENTITY,
                ExtraFilter: `Name = '${promptName.replace(/'/g, "''")}' AND Status = 'Active'`,
                Fields: ['ID'],
                ResultType: 'simple',
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow,
            },
            contextUser,
        );
        return res.Success ? (res.Results[0]?.ID ?? null) : null;
    } catch {
        return null;
    }
}

interface GraphQLExecutableProvider {
    ExecuteGQL?: (query: string, variables?: Record<string, unknown>) => Promise<Record<string, unknown>>;
}

const RUN_AI_PROMPT_MUTATION = `
    mutation RunAIPrompt($promptId: String!, $data: String, $responseFormat: String) {
        RunAIPrompt(promptId: $promptId, data: $data, responseFormat: $responseFormat) {
            success
            output
            parsedResult
            promptRunId
            error
        }
    }
`;

export function parseJsonFenceOrObject<T = unknown>(raw: unknown): T | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    if (!raw) return null;
    if (typeof raw === 'object') return raw as T;
    if (typeof raw !== 'string') return null;
    const trimmed = raw.trim();
    if (!trimmed) return null;
    const unfenced = trimmed
        .replace(/^```(?:json)?\s*/i, '')
        .replace(/\s*```$/i, '')
        .trim();
    try {
        return JSON.parse(unfenced) as T;
    } catch {
        const firstBrace = unfenced.indexOf('{');
        const lastBrace = unfenced.lastIndexOf('}');
        if (firstBrace >= 0 && lastBrace > firstBrace) {
            try {
                return JSON.parse(unfenced.slice(firstBrace, lastBrace + 1)) as T;
            } catch {
                return null;
            }
        }
        return null;
    }
}

/**
 * Executes an `MJ: AI Prompts` record by `promptId`:
 * 1. If a server-side prompt executor is registered (`registerMeetingAIPromptExecutor`), invokes it.
 * 2. Otherwise, if `provider` is a `GraphQLDataProvider` with `ExecuteGQL`, calls the `RunAIPrompt` mutation.
 * 3. Throws when the prompt ID is missing, no AI prompt runtime is reachable, or the model call fails.
 */
export async function executeMeetingAIPrompt<T = unknown>(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    provider: IMetadataProvider,
    promptId: string | null,
    data: Record<string, unknown>,
    contextUser: UserInfo,
): Promise<ExecutedMeetingPromptResult<T>> {
    if (!promptId) {
        throw new Error('The meeting AI prompt is not configured or active on this host.');
    }

    if (registeredPromptExecutor) {
        const res = await registeredPromptExecutor(provider, promptId, data, contextUser);
        if (!res?.parsed) {
            throw new Error(`AI prompt ${promptId} did not return a parsed result.`);
        }
        return res as ExecutedMeetingPromptResult<T>;
    }

    const gqlProvider = provider as unknown as GraphQLExecutableProvider;
    if (typeof gqlProvider.ExecuteGQL === 'function') {
        const result = await gqlProvider.ExecuteGQL(RUN_AI_PROMPT_MUTATION, {
            promptId,
            data: JSON.stringify(data),
            responseFormat: 'JSON',
        });
        const payload = result?.RunAIPrompt as
            | {
                  success?: boolean;
                  output?: string | null;
                  parsedResult?: unknown;
                  promptRunId?: string | null;
                  error?: string | null;
              }
            | undefined;
        if (!payload?.success) {
            throw new Error(payload?.error || `RunAIPrompt failed for prompt ${promptId}.`);
        }
        const parsed = parseJsonFenceOrObject<T>(payload.parsedResult ?? payload.output);
        if (!parsed) {
            throw new Error(`RunAIPrompt for prompt ${promptId} did not return valid JSON output.`);
        }
        return {
            parsed,
            promptRunId: payload.promptRunId ?? null,
        };
    }

    throw new Error('No AI prompt runtime is available on the current provider.');
}

export interface PrimaryMeetingTranscriptLookup {
    TranscriptID: string;
    Title: string | null;
    PlainText: string;
}

/**
 * Loads the primary core `MJ: Transcripts` text linked to a meeting via `MJ_BizApps_Tasks: Meeting Transcripts`.
 * All reads run strictly under `contextUser` so MJ Core Native DB RLS governs transcript visibility.
 */
export async function readPrimaryMeetingTranscriptText(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    provider: IMetadataProvider,
    meetingId: string | null | undefined,
    contextUser: UserInfo,
): Promise<PrimaryMeetingTranscriptLookup | null> {
    const cleanMeetingId = meetingId?.trim();
    if (!cleanMeetingId) return null;

    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
    const rv = RunView.FromMetadataProvider(provider);
    const linkRes = await rv.RunView<{ TranscriptID: string }>(
        {
            EntityName: MEETING_TRANSCRIPT_ENTITY,
            ExtraFilter: `MeetingID = '${EscapeSQLString(cleanMeetingId)}'`,
            Fields: ['TranscriptID'],
            OrderBy: 'IsPrimary DESC, LinkedAt DESC',
            ResultType: 'simple',
            MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
        },
        contextUser,
    );
    if (!linkRes.Success || !linkRes.Results?.length) {
        return null;
    }

    for (const link of linkRes.Results) {
        if (!link.TranscriptID) continue;
        const trRes = await rv.RunView<{
            ID: string;
            Title: string | null;
            Status: string;
            ActiveTranscriptionRunID: string | null;
        }>(
            {
                EntityName: CORE_TRANSCRIPT_ENTITY,
                ExtraFilter: `ID = '${EscapeSQLString(link.TranscriptID)}' AND Status = 'Ready'`,
                Fields: ['ID', 'Title', 'Status', 'ActiveTranscriptionRunID'],
                ResultType: 'simple',
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
            },
            contextUser,
        );
        const transcript = trRes.Success ? trRes.Results?.[0] : undefined;
        if (!transcript?.ID) continue;

        const segFilter = transcript.ActiveTranscriptionRunID
            ? `TranscriptID = '${EscapeSQLString(transcript.ID)}' AND TranscriptionRunID = '${EscapeSQLString(transcript.ActiveTranscriptionRunID)}'`
            : `TranscriptID = '${EscapeSQLString(transcript.ID)}'`;
        const segRes = await rv.RunView<{ SpeakerLabel: string | null; Text: string }>(
            {
                EntityName: CORE_TRANSCRIPT_SEGMENT_ENTITY,
                ExtraFilter: segFilter,
                Fields: ['SpeakerLabel', 'Text'],
                OrderBy: 'Sequence ASC',
                ResultType: 'simple',
                MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
            },
            contextUser,
        );
        if (!segRes.Success || !segRes.Results?.length) continue;

        const plainText = segRes.Results.map((s) =>
            s.SpeakerLabel?.trim() ? `${s.SpeakerLabel.trim()}: ${s.Text}` : s.Text
        )
            .join('\n')
            .trim();
        if (plainText) {
            return {
                TranscriptID: transcript.ID,
                Title: transcript.Title ?? null,
                PlainText: plainText,
            };
        }
    }

    return null;
}
