/**
 * @fileoverview Cross-platform MJ Meet AI Memory follow-up task writer adapter
 * (`BizAppsTasksMeetingFollowUpTaskWriter`) registered with `MJGlobal.Instance.ClassFactory`
 * under `BaseMeetingFollowUpTaskWriter` (key `'BizAppsTasksFollowUpWriter'`, priority `100`).
 *
 * Execution flow:
 * 1. In-process server delegate (automatically wired by `LoadBizAppsTasksServer()`) -> invokes
 *    the transactional server-side `BizAppsTasksMeetingFollowUpWriter` directly.
 * 2. Browser / GraphQL Explorer with `RouteOperation` -> dispatches remote operation
 *    `BizAppsTasks.WriteMeetingFollowUpTask`, unwraps Core's `RemoteOpResult<Output>` envelope,
 *    and falls through to direct writes ONLY on unregistered-operation codes (`UNKNOWN_OPERATION`,
 *    `NOT_SUPPORTED`, `OPERATION_NOT_FOUND`, `NOT_IMPLEMENTED`).
 * 3. Direct `IMetadataProvider` fallback -> creates `MJ_BizApps_Tasks: Tasks` + `Task Links`
 *    with shared SHA-256 idempotency markers, ambiguous-meeting refusal, fail-closed `Private`
 *    visibility when a supplied meeting cannot be positively resolved as `'Standard'`, and
 *    `CurrentUser.ID` principal revalidation around every read/save/return boundary.
 *
 * @module @mj-biz-apps/tasks-core
 */
import {
    BaseRemotableOperation,
    RunView,
    type IMetadataProvider,
    type IRemoteOperationProvider,
    type RemoteOpResult,
    type RemoteOpServerContext,
    type UserInfo,
} from '@memberjunction/core';
import {
    EscapeSQLString,
    GetGlobalObjectStore,
    IsValidUUID,
    MJGlobal,
    NormalizeUUID,
    StampClassName,
    UUIDsEqual,
} from '@memberjunction/global';
import type {
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksTaskLinkEntity,
} from '@mj-biz-apps/tasks-entities';
import { TasksLimitsResolver } from '../config/TasksLimits.js';
import { MEETING_ENTITY } from './entity-names.js';

const TASK_ENTITY = 'MJ_BizApps_Tasks: Tasks';
const TASK_TYPE_ENTITY = 'MJ_BizApps_Tasks: Task Types';
const TASK_LINK_ENTITY = 'MJ_BizApps_Tasks: Task Links';

export const CORE_FOLLOW_UP_WRITER_BASE_CLASS_NAME = 'BaseMeetingFollowUpTaskWriter';
export const DEFAULT_MEETING_FOLLOW_UP_TASK_WRITER_LAZY_KEY = 'BizAppsTasksFollowUpWriter';
export const BIZAPPS_TASKS_FOLLOW_UP_WRITER_PRIORITY = 100;
export const WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY = 'BizAppsTasks.WriteMeetingFollowUpTask';

const SERVER_DELEGATE_GLOBAL_KEY = '___MJ_BIZAPPS_TASKS_FOLLOW_UP_SERVER_DELEGATE__';

const UNREGISTERED_REMOTE_OP_CODES = new Set([
    'UNKNOWN_OPERATION',
    'NOT_SUPPORTED',
    'OPERATION_NOT_FOUND',
    'NOT_IMPLEMENTED',
]);
// ProtocolLimit: Minimum 2 rows required to detect ambiguous single-record matches even if config overrides to 1.
const MIN_AMBIGUOUS_LOOKUP_ROWS = 2;
// ProtocolLimit: Bounded TaskLink pagination ceiling matching server writer before failing closed.
const MAX_DIRECT_TASK_LINK_PAGES = 20;

// Standard FIPS 180-4 SHA-256 round constants (shared browser + Node, zero node:crypto import).
const SHA256_K = new Uint32Array([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

function sha256HexUtf8(input: string): string {
    const data = new TextEncoder().encode(input);
    const bitLen = data.length * 8;
    const paddedLen = Math.ceil((data.length + 9) / 64) * 64;
    const buf = new Uint8Array(paddedLen);
    buf.set(data);
    buf[data.length] = 0x80;
    const view = new DataView(buf.buffer);
    view.setUint32(paddedLen - 8, Math.floor(bitLen / 0x100000000), false);
    view.setUint32(paddedLen - 4, bitLen >>> 0, false);

    let h0 = 0x6a09e667;
    let h1 = 0xbb67ae85;
    let h2 = 0x3c6ef372;
    let h3 = 0xa54ff53a;
    let h4 = 0x510e527f;
    let h5 = 0x9b05688c;
    let h6 = 0x1f83d9ab;
    let h7 = 0x5be0cd19;
    const w = new Uint32Array(SHA256_K.length);
    const initialWordCount = SHA256_K.length / 4; // FIPS 180-4: 16 32-bit words per 512-bit block

    for (let offset = 0; offset < paddedLen; offset += SHA256_K.length) {
        for (let i = 0; i < initialWordCount; i++) {
            w[i] = view.getUint32(offset + i * 4, false);
        }
        for (let i = initialWordCount; i < w.length; i++) {
            const s0 = ((w[i - 15] >>> 7) | (w[i - 15] << 25)) ^ ((w[i - 15] >>> 18) | (w[i - 15] << 14)) ^ (w[i - 15] >>> 3);
            const s1 = ((w[i - 2] >>> 17) | (w[i - 2] << 15)) ^ ((w[i - 2] >>> 19) | (w[i - 2] << 13)) ^ (w[i - 2] >>> 10);
            w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
        }
        let a = h0;
        let b = h1;
        let c = h2;
        let d = h3;
        let e = h4;
        let f = h5;
        let g = h6;
        let h = h7;
        for (let i = 0; i < SHA256_K.length; i++) {
            const S1 = ((e >>> 6) | (e << 26)) ^ ((e >>> 11) | (e << 21)) ^ ((e >>> 25) | (e << 7));
            const ch = (e & f) ^ (~e & g);
            const temp1 = (h + S1 + ch + SHA256_K[i] + w[i]) >>> 0;
            const S0 = ((a >>> 2) | (a << 30)) ^ ((a >>> 13) | (a << 19)) ^ ((a >>> 22) | (a << 10));
            const maj = (a & b) ^ (a & c) ^ (b & c);
            const temp2 = (S0 + maj) >>> 0;
            h = g;
            g = f;
            f = e;
            e = (d + temp1) >>> 0;
            d = c;
            c = b;
            b = a;
            a = (temp1 + temp2) >>> 0;
        }
        h0 = (h0 + a) >>> 0;
        h1 = (h1 + b) >>> 0;
        h2 = (h2 + c) >>> 0;
        h3 = (h3 + d) >>> 0;
        h4 = (h4 + e) >>> 0;
        h5 = (h5 + f) >>> 0;
        h6 = (h6 + g) >>> 0;
        h7 = (h7 + h) >>> 0;
    }

    return [h0, h1, h2, h3, h4, h5, h6, h7].map((v) => v.toString(16).padStart(8, '0')).join('');
}

/**
 * Shared browser + server canonical 64-char SHA-256 follow-up idempotency fingerprint (M-02).
 * Matches `BizAppsTasksMeetingFollowUpWriter` bit-for-bit so replays across direct client and
 * transactional server paths always share the exact same `[mj:followup-key=<64-hex>]` marker.
 */
export function ComputeMeetingFollowUpFingerprint(
    sourceItemKey: string | null | undefined,
    trimmedTitle: string,
): string {
    const basis = sourceItemKey?.trim()
        ? `source:${sourceItemKey.trim()}`
        : `title:${trimmedTitle.toLowerCase()}`;
    return sha256HexUtf8(basis);
}

/** Proposed action shape matching MJ Core `MeetProposedAction`. */
export interface MeetProposedActionLike {
    ID: string;
    Title: string;
    Detail?: string;
    ProposedBy?: string;
}

/** Input shape matching MJ Core `MeetingFollowUpTaskInput`. */
export interface MeetingFollowUpTaskInputLike {
    Action: MeetProposedActionLike;
    Meeting: { ID: string; Title?: string } | null;
}

/** Result shape matching MJ Core `MeetActionExecutionResult`. */
export interface MeetActionExecutionResultLike {
    Success: boolean;
    ErrorMessage?: string;
    TaskID?: string;
    TargetEntityName?: string;
    Duplicate?: boolean;
}

/** Wire input for remote operation `BizAppsTasks.WriteMeetingFollowUpTask`. */
export interface WriteMeetingFollowUpTaskInput {
    ActionID: string;
    Title: string;
    Detail?: string | null;
    ProposedBy?: string | null;
    MeetingID?: string | null;
    MeetingTitle?: string | null;
}

/** Wire output for remote operation `BizAppsTasks.WriteMeetingFollowUpTask`. */
export interface WriteMeetingFollowUpTaskOutput {
    Success: boolean;
    ErrorMessage?: string;
    TaskID?: string;
    TargetEntityName?: string;
    Duplicate?: boolean;
}

export type MeetingFollowUpTaskWriterServerDelegate = (
    provider: IMetadataProvider,
    input: MeetingFollowUpTaskInputLike,
    contextUser: UserInfo,
) => Promise<MeetActionExecutionResultLike>;

let localServerDelegate: MeetingFollowUpTaskWriterServerDelegate | null = null;

/**
 * Wires the server-side transactional `BizAppsTasksMeetingFollowUpWriter` delegate into the
 * shared ClassFactory adapter (invoked automatically by `LoadBizAppsTasksServer()`).
 */
export function SetBizAppsTasksFollowUpWriterServerDelegate(
    delegate: MeetingFollowUpTaskWriterServerDelegate | null,
): void {
    localServerDelegate = delegate;
    const store = GetGlobalObjectStore();
    if (store) {
        store[SERVER_DELEGATE_GLOBAL_KEY] = delegate;
    }
}

export function GetBizAppsTasksFollowUpWriterServerDelegate(): MeetingFollowUpTaskWriterServerDelegate | null {
    const store = GetGlobalObjectStore();
    const globalDelegate = store?.[SERVER_DELEGATE_GLOBAL_KEY];
    if (typeof globalDelegate === 'function') {
        return globalDelegate as MeetingFollowUpTaskWriterServerDelegate;
    }
    return localServerDelegate;
}

/**
 * Remotable operation client stub for `BizAppsTasks.WriteMeetingFollowUpTask`.
 * Browser Explorer calls route through `GraphQLDataProvider.RouteOperation` straight to
 * `WriteMeetingFollowUpTaskOperationServer` on MJAPI.
 */
export class BizAppsTasksWriteMeetingFollowUpTaskOperation extends BaseRemotableOperation<
    WriteMeetingFollowUpTaskInput,
    WriteMeetingFollowUpTaskOutput
> {
    public override get OperationKey(): string {
        return WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY;
    }

    protected override async InternalExecute(
        _input: WriteMeetingFollowUpTaskInput,
        _provider: IMetadataProvider,
        _user: UserInfo,
        _context: RemoteOpServerContext,
    ): Promise<WriteMeetingFollowUpTaskOutput> {
        throw new Error(
            `${WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY} server handler is not registered in this runtime.`,
        );
    }
}

function isRemoteOperationProvider(
    provider: IMetadataProvider,
): provider is IMetadataProvider & IRemoteOperationProvider {
    return (
        'RouteOperation' in provider &&
        typeof (provider as Partial<IRemoteOperationProvider>).RouteOperation === 'function'
    );
}

function isUnregisteredRemoteOperationCode(resultCode: string | null | undefined): boolean {
    return Boolean(resultCode && UNREGISTERED_REMOTE_OP_CODES.has(resultCode.trim().toUpperCase()));
}

function isUnregisteredRemoteOperationError(err: unknown): boolean {
    // M-01: Give structured ResultCode/Code strict precedence — never fall back to substring matching
    // when the transport returned a structured error code like EXECUTION_ERROR or FORBIDDEN!
    if (typeof err === 'object' && err !== null) {
        const resultCode =
            'ResultCode' in err && typeof (err as { ResultCode?: unknown }).ResultCode === 'string'
                ? (err as { ResultCode: string }).ResultCode.trim().toUpperCase()
                : '';
        if (resultCode) {
            return UNREGISTERED_REMOTE_OP_CODES.has(resultCode);
        }
        const code =
            'Code' in err && typeof (err as { Code?: unknown }).Code === 'string'
                ? (err as { Code: string }).Code.trim().toUpperCase()
                : '';
        if (code) {
            return UNREGISTERED_REMOTE_OP_CODES.has(code);
        }
    }
    const msg = (err instanceof Error ? err.message : String(err)).toLowerCase();
    const opKeyLower = WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY.toLowerCase();
    return (
        msg.includes('remote operations are not supported') ||
        (msg.includes(opKeyLower) &&
            (msg.includes('not found') || msg.includes('unknown') || msg.includes('not registered')))
    );
}

function isSameActivePrincipal(provider: IMetadataProvider, expectedUserId: string): boolean {
    return Boolean(provider.CurrentUser && UUIDsEqual(provider.CurrentUser.ID, expectedUserId));
}

function buildDirectTaskDescription(input: MeetingFollowUpTaskInputLike): string {
    const parts: string[] = [];
    if (input.Action.Detail?.trim()) {
        parts.push(input.Action.Detail.trim());
    }
    if (input.Meeting?.Title?.trim()) {
        parts.push(`From meeting: ${input.Meeting.Title.trim()}`);
    }
    if (input.Action.ProposedBy?.trim()) {
        parts.push(`Proposed by: ${input.Action.ProposedBy.trim()}`);
    }
    return parts.join('\n\n');
}

function unwrapRemoteOpResult(
    envelope: RemoteOpResult<WriteMeetingFollowUpTaskOutput> | null | undefined,
): { FallbackToDirect: boolean; Result?: MeetActionExecutionResultLike } {
    if (!envelope || typeof envelope !== 'object' || typeof envelope.Success !== 'boolean') {
        return {
            FallbackToDirect: false,
            Result: {
                Success: false,
                ErrorMessage: 'Remote follow-up task operation returned a malformed transport envelope.',
            },
        };
    }
    if (!envelope.Success) {
        if (isUnregisteredRemoteOperationCode(envelope.ResultCode)) {
            return { FallbackToDirect: true };
        }
        return {
            FallbackToDirect: false,
            Result: {
                Success: false,
                ErrorMessage:
                    envelope.ErrorMessage?.trim() ||
                    `Remote operation ${WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY} failed (${envelope.ResultCode ?? 'ERROR'}).`,
            },
        };
    }
    const output = envelope.Output;
    if (
        !output ||
        typeof output !== 'object' ||
        typeof output.Success !== 'boolean' ||
        (output.TaskID !== undefined && typeof output.TaskID !== 'string') ||
        (output.TargetEntityName !== undefined && typeof output.TargetEntityName !== 'string') ||
        (output.ErrorMessage !== undefined && typeof output.ErrorMessage !== 'string') ||
        (output.Duplicate !== undefined && typeof output.Duplicate !== 'boolean')
    ) {
        return {
            FallbackToDirect: false,
            Result: {
                Success: false,
                ErrorMessage: 'Remote follow-up task operation succeeded at transport level but returned an invalid Output payload.',
            },
        };
    }
    return { FallbackToDirect: false, Result: output };
}

/**
 * Runtime ClassFactory anchor matching MJ Core's `BaseMeetingFollowUpTaskWriter` by unminified
 * class name so `ResolveMeetingFollowUpTaskWriter` / `ResolveMeetingFollowUpTaskWriterAsync`
 * discover `BizAppsTasksMeetingFollowUpTaskWriter` in both browser Explorer and server runtimes.
 */
export class BaseMeetingFollowUpTaskWriterAnchor {}
StampClassName(BaseMeetingFollowUpTaskWriterAnchor, CORE_FOLLOW_UP_WRITER_BASE_CLASS_NAME);

/**
 * MJ Core `BaseMeetingFollowUpTaskWriter` implementation targeting `MJ_BizApps_Tasks: Tasks`
 * at priority `100` (superseding Core's priority-0 `CoreMeetingFollowUpTaskWriter` whenever
 * BizApps Tasks entities are installed on the active provider).
 */
export class BizAppsTasksMeetingFollowUpTaskWriter {
    public CanWrite(provider: IMetadataProvider): boolean {
        return Boolean(provider?.EntityByName?.(TASK_ENTITY));
    }

    public async WriteFollowUpTask(
        provider: IMetadataProvider,
        input: MeetingFollowUpTaskInputLike,
    ): Promise<MeetActionExecutionResultLike> {
        const user = provider?.CurrentUser;
        if (!user) {
            return { Success: false, ErrorMessage: 'You must be signed in to save this action.' };
        }
        const title = input?.Action?.Title?.trim();
        if (!title) {
            return { Success: false, ErrorMessage: 'Action title is required.' };
        }

        // 1. In-process server transactional writer (Node / MJAPI / SSR)
        const serverDelegate = GetBizAppsTasksFollowUpWriterServerDelegate();
        if (serverDelegate) {
            const res = await serverDelegate(provider, input, user);
            if (!isSameActivePrincipal(provider, user.ID)) {
                return {
                    Success: false,
                    ErrorMessage: 'Active user changed while saving follow-up task.',
                };
            }
            return res;
        }

        // 2. Browser / GraphQL Explorer -> Remote Operation `BizAppsTasks.WriteMeetingFollowUpTask`
        //    Unwraps Core's RemoteOpResult<WriteMeetingFollowUpTaskOutput> envelope (H-01) and
        //    falls through to direct writes ONLY on unregistered-operation codes (M-01).
        if (isRemoteOperationProvider(provider)) {
            let shouldFallbackToDirect = false;
            try {
                const wireInput: WriteMeetingFollowUpTaskInput = {
                    ActionID: input.Action.ID,
                    Title: title,
                    Detail: input.Action.Detail ?? null,
                    ProposedBy: input.Action.ProposedBy ?? null,
                    MeetingID: input.Meeting?.ID ?? null,
                    MeetingTitle: input.Meeting?.Title ?? null,
                };
                const remoteEnvelope = await provider.RouteOperation<
                    WriteMeetingFollowUpTaskInput,
                    WriteMeetingFollowUpTaskOutput
                >(WRITE_MEETING_FOLLOW_UP_TASK_OPERATION_KEY, wireInput);
                if (!isSameActivePrincipal(provider, user.ID)) {
                    return {
                        Success: false,
                        ErrorMessage: 'Active user changed while saving follow-up task.',
                    };
                }
                const unwrapped = unwrapRemoteOpResult(remoteEnvelope);
                if (!unwrapped.FallbackToDirect) {
                    return unwrapped.Result!;
                }
                shouldFallbackToDirect = true;
            } catch (err) {
                if (!isUnregisteredRemoteOperationError(err)) {
                    return {
                        Success: false,
                        ErrorMessage: err instanceof Error ? err.message : String(err),
                    };
                }
                shouldFallbackToDirect = true;
            }
            if (!shouldFallbackToDirect) {
                return { Success: false, ErrorMessage: 'Remote follow-up task operation did not return a result.' };
            }
        }

        // 3. Direct IMetadataProvider fallback (when remote operation is unavailable/unregistered on host)
        return this.writeDirectViaProvider(provider, input, user, title);
    }

    private async writeDirectViaProvider(
        provider: IMetadataProvider,
        input: MeetingFollowUpTaskInputLike,
        user: UserInfo,
        title: string,
    ): Promise<MeetActionExecutionResultLike> {
        const rv = RunView.FromMetadataProvider(provider);
        const ambiguousLimit = Math.max(
            MIN_AMBIGUOUS_LOOKUP_ROWS,
            TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.AmbiguousLookupMaxRows,
        );
        const listCap = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardBatchMaxRows;

        const suppliedMeetingId = input.Meeting?.ID?.trim() || null;
        let correlatedMeetingId: string | null = null;
        let meetingVisibility: string | null = null;
        if (suppliedMeetingId) {
            if (!IsValidUUID(suppliedMeetingId)) {
                return {
                    Success: false,
                    ErrorMessage: 'Meeting.ID must be a valid UUID when provided.',
                };
            }
            const safeId = EscapeSQLString(NormalizeUUID(suppliedMeetingId));
            const meetingRes = await rv.RunView<{ ID: string; Visibility?: string | null }>(
                {
                    EntityName: MEETING_ENTITY,
                    ExtraFilter: `CoreMeetingID = '${safeId}' OR ID = '${safeId}'`,
                    Fields: ['ID', 'Visibility'],
                    MaxRows: ambiguousLimit,
                    ResultType: 'simple',
                },
                user,
            );
            if (!meetingRes.Success) {
                return {
                    Success: false,
                    ErrorMessage: meetingRes.ErrorMessage || 'Failed to look up correlated BizApps Tasks Meeting.',
                };
            }
            const matches = meetingRes.Results ?? [];
            const totalMatched =
                typeof meetingRes.TotalRowCount === 'number' && meetingRes.TotalRowCount >= 0
                    ? meetingRes.TotalRowCount
                    : matches.length;
            // H-02: Refuse ambiguous CoreMeetingID correlation (including truncated TotalRowCount > 1)
            // so a Private meeting can never be widened via a Standard sibling!
            if (matches.length > 1 || totalMatched > 1) {
                return {
                    Success: false,
                    ErrorMessage: `Multiple BizApps Tasks Meetings matched meeting identifier ${suppliedMeetingId}; refusing ambiguous follow-up write.`,
                };
            }
            const foundMeeting = matches[0];
            if (foundMeeting?.ID) {
                correlatedMeetingId = foundMeeting.ID;
                meetingVisibility = foundMeeting.Visibility ?? null;
            }
        }

        const fingerprint = ComputeMeetingFollowUpFingerprint(input.Action.ID, title);
        const marker = `[mj:followup-key=${fingerprint}]`;
        const meetingEntity = provider.EntityByName(MEETING_ENTITY);

        if (correlatedMeetingId && meetingEntity) {
            const safeMeetingId = EscapeSQLString(NormalizeUUID(correlatedMeetingId));
            const safeEntityId = EscapeSQLString(NormalizeUUID(meetingEntity.ID));
            const pageSize = Math.max(1, listCap);
            let startRow = 0;
            let expectedTotal: number | null = null;
            let scannedComplete = false;
            for (let page = 0; page < MAX_DIRECT_TASK_LINK_PAGES; page++) {
                const existingLinks = await rv.RunView<{ TaskID: string; Description?: string | null }>(
                    {
                        EntityName: TASK_LINK_ENTITY,
                        ExtraFilter: `EntityID = '${safeEntityId}' AND RecordUUID = '${safeMeetingId}'`,
                        OrderBy: 'ID ASC',
                        Fields: ['TaskID', 'Description'],
                        StartRow: startRow,
                        MaxRows: pageSize,
                        ResultType: 'simple',
                    },
                    user,
                );
                if (!existingLinks.Success) {
                    return {
                        Success: false,
                        ErrorMessage: existingLinks.ErrorMessage || 'Failed checking existing meeting task links.',
                    };
                }
                // H-03: Revalidate active principal BEFORE returning a previously linked TaskID!
                if (!isSameActivePrincipal(provider, user.ID)) {
                    return {
                        Success: false,
                        ErrorMessage: 'Active user changed while checking existing follow-up tasks; operation aborted.',
                    };
                }
                const pageRows = existingLinks.Results ?? [];
                const dup = pageRows.find(
                    (l) => typeof l.Description === 'string' && l.Description.toLowerCase().includes(marker),
                );
                if (dup?.TaskID) {
                    return {
                        Success: true,
                        TaskID: dup.TaskID,
                        TargetEntityName: TASK_ENTITY,
                        Duplicate: true,
                    };
                }
                startRow += pageRows.length;
                if (typeof existingLinks.TotalRowCount === 'number' && existingLinks.TotalRowCount >= 0) {
                    expectedTotal =
                        expectedTotal === null
                            ? existingLinks.TotalRowCount
                            : Math.max(expectedTotal, existingLinks.TotalRowCount);
                }
                if (expectedTotal !== null && startRow >= expectedTotal) {
                    scannedComplete = true;
                    break;
                }
                if (pageRows.length === 0 || pageRows.length < pageSize) {
                    // M-03: Short or empty page completes scan ONLY when expectedTotal is unknown or fully covered.
                    scannedComplete = expectedTotal === null || startRow >= expectedTotal;
                    break;
                }
            }
            if (!scannedComplete) {
                return {
                    Success: false,
                    ErrorMessage: 'Could not completely scan existing meeting task links for duplicate detection; refusing write.',
                };
            }
        }

        const typesRes = await rv.RunView<{ ID: string; Code?: string | null }>(
            {
                EntityName: TASK_TYPE_ENTITY,
                ExtraFilter: `Code IN ('ACTION_ITEM', 'FOLLOW_UP', 'TASK')`,
                Fields: ['ID', 'Code'],
                MaxRows: listCap,
                ResultType: 'simple',
            },
            user,
        );
        if (!typesRes.Success) {
            return {
                Success: false,
                ErrorMessage: typesRes.ErrorMessage || 'Failed resolving BizApps Tasks Task Type.',
            };
        }
        const types = typesRes.Results ?? [];
        const chosenType =
            types.find((t) => (t.Code ?? '').toUpperCase() === 'ACTION_ITEM') ??
            types.find((t) => (t.Code ?? '').toUpperCase() === 'FOLLOW_UP') ??
            types[0];
        if (!chosenType?.ID) {
            return {
                Success: false,
                ErrorMessage: 'No ACTION_ITEM or FOLLOW_UP Task Type is configured in BizApps Tasks.',
            };
        }

        if (!isSameActivePrincipal(provider, user.ID)) {
            return {
                Success: false,
                ErrorMessage: 'Active user changed before creating follow-up task; operation aborted.',
            };
        }

        const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, user);
        task.NewRecord();
        task.Name = title;
        task.Description = buildDirectTaskDescription(input) || null;
        task.TypeID = chosenType.ID;
        task.Status = 'Open';
        task.Priority = 'Medium';
        // H-02: Fail closed to Private whenever ANY MeetingID was supplied unless positively resolved as Standard!
        task.Visibility =
            suppliedMeetingId && (!correlatedMeetingId || meetingVisibility?.trim().toLowerCase() !== 'standard')
                ? 'Private'
                : 'Organization';

        if (!isSameActivePrincipal(provider, user.ID)) {
            return {
                Success: false,
                ErrorMessage: 'Active user changed before saving follow-up task; operation aborted.',
            };
        }
        if (!(await task.Save())) {
            return {
                Success: false,
                ErrorMessage: task.LatestResult?.CompleteMessage || 'Failed saving BizApps Tasks follow-up task.',
            };
        }
        if (!isSameActivePrincipal(provider, user.ID)) {
            return {
                Success: false,
                ErrorMessage: 'Active user changed while saving follow-up task.',
            };
        }

        if (correlatedMeetingId && meetingEntity && task.ID) {
            // H-01 (Round 12): Revalidate active principal BEFORE GetEntityObject, immediately BEFORE link.Save(),
            // and immediately AFTER awaiting link.Save() BEFORE handling either success or failure!
            if (!isSameActivePrincipal(provider, user.ID)) {
                return {
                    Success: false,
                    ErrorMessage: 'Active user changed before linking follow-up task; operation aborted.',
                };
            }
            const link = await provider.GetEntityObject<mjBizAppsTasksTaskLinkEntity>(TASK_LINK_ENTITY, user);
            link.NewRecord();
            link.TaskID = task.ID;
            link.EntityID = meetingEntity.ID;
            link.RecordID = correlatedMeetingId;
            link.Description = `Follow-up action from meeting ${marker}`;
            if (!isSameActivePrincipal(provider, user.ID)) {
                return {
                    Success: false,
                    ErrorMessage: 'Active user changed before saving follow-up task link; operation aborted.',
                };
            }
            const linkSaved = await link.Save();
            if (!isSameActivePrincipal(provider, user.ID)) {
                return {
                    Success: false,
                    ErrorMessage: 'Active user changed while linking follow-up task.',
                };
            }
            if (!linkSaved) {
                return {
                    Success: false,
                    TaskID: task.ID,
                    TargetEntityName: TASK_ENTITY,
                    ErrorMessage:
                        link.LatestResult?.CompleteMessage ||
                        'Task was saved, but linking it to the meeting failed.',
                };
            }
        }

        return {
            Success: true,
            TaskID: task.ID,
            TargetEntityName: TASK_ENTITY,
        };
    }
}
StampClassName(BizAppsTasksMeetingFollowUpTaskWriter, 'BizAppsTasksMeetingFollowUpTaskWriter');

/**
 * Idempotently registers `BizAppsTasksMeetingFollowUpTaskWriter` in `MJGlobal.Instance.ClassFactory`
 * under `BaseMeetingFollowUpTaskWriter` (key `'BizAppsTasksFollowUpWriter'`, priority `100`).
 * Safe to call from both `LoadBizAppsTasksClient()` and `LoadBizAppsTasksServer()`.
 */
export function RegisterBizAppsTasksFollowUpTaskWriter(): void {
    const existing = MJGlobal.Instance.ClassFactory.GetAllRegistrations(
        BaseMeetingFollowUpTaskWriterAnchor,
        DEFAULT_MEETING_FOLLOW_UP_TASK_WRITER_LAZY_KEY,
    );
    if (existing.some((r) => r.SubClass === BizAppsTasksMeetingFollowUpTaskWriter)) {
        return;
    }
    MJGlobal.Instance.ClassFactory.Register(
        BaseMeetingFollowUpTaskWriterAnchor,
        BizAppsTasksMeetingFollowUpTaskWriter,
        DEFAULT_MEETING_FOLLOW_UP_TASK_WRITER_LAZY_KEY,
        BIZAPPS_TASKS_FOLLOW_UP_WRITER_PRIORITY,
        false,
        false,
        { TargetEntity: TASK_ENTITY },
    );
}
