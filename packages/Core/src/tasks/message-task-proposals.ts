import { TasksLimitsResolver } from '../config/TasksLimits.js';
import {
    isActiveProposedTaskClaim,
    isFinalizedProposedTaskId,
    parseDueDate,
    type ProposedTaskStatus,
} from '../meetings/proposed-tasks.js';
import type { TaskSimilarityMatch } from '../meetings/task-similarity.js';

/**
 * Canonical source channels for email, chat, and messaging task proposals.
 */
export type MessageProposalSourceChannel = 'Email' | 'Chat' | 'SMS' | 'Teams' | 'Slack' | 'Message';

export type MessageTaskProposalPriority = 'Low' | 'Medium' | 'High' | 'Critical';

/**
 * Canonical envelope kind stored in `MJ: AI Agent Requests.Comments` for staged email/chat
 * task proposal batches so acceptance and dismissal can locate and update proposals idempotently.
 */
export const MESSAGE_TASK_PROPOSAL_BATCH_KIND = 'MessageTaskProposalBatch' as const;

/**
 * Caller-supplied or heuristically extracted candidate task discovered in an email or chat message.
 */
export interface MessageTaskProposalInput {
    id?: string | null;
    title: string;
    description?: string | null;
    assigneePersonId?: string | null;
    assigneeName?: string | null;
    assigneeEmail?: string | null;
    dueAt?: string | null;
    priority?: string | null;
    organizationId?: string | null;
    organizationName?: string | null;
    taskTypeName?: string | null;
    categoryId?: string | null;
    parentTaskId?: string | null;
}

/**
 * A single staged task proposal inside a {@link MessageTaskProposalBatch}.
 * Mirrors {@link ProposedTask} (`Pending` -> `in-flight:<epochMs>:<taskId>` -> `Accepted` | `Dismissed`)
 * with additional email/chat metadata and 30-day duplicate check annotations.
 */
export interface MessageTaskProposal {
    id: string;
    title: string;
    description: string | null;
    assigneePersonId: string | null;
    assigneeName: string | null;
    assigneeEmail: string | null;
    dueAt: string | null;
    priority: MessageTaskProposalPriority | null;
    organizationId: string | null;
    organizationName: string | null;
    taskTypeName: string | null;
    categoryId: string | null;
    parentTaskId: string | null;
    status: ProposedTaskStatus;
    taskId: string | null;
    matchedExistingTaskId: string | null;
    matchedExistingTaskName: string | null;
    matchedExistingScore: number | null;
    nearMatches: TaskSimilarityMatch[];
}

/**
 * Persistent JSON payload serialized onto `MJ: AI Agent Requests.Comments` for a staged batch
 * of email/chat task proposals.
 */
export interface MessageTaskProposalBatch {
    schemaVersion: 1;
    kind: typeof MESSAGE_TASK_PROPOSAL_BATCH_KIND;
    clientRequestKey: string | null;
    autoCreated?: boolean;
    sourceChannel: MessageProposalSourceChannel;
    sourceMessageId: string | null;
    sourceThreadId: string | null;
    sourceSender: string | null;
    sourceSubject: string | null;
    sourceUrl: string | null;
    evidenceEntityName: string | null;
    evidenceRecordId: string | null;
    windowDays: number;
    duplicateThreshold: number;
    proposals: MessageTaskProposal[];
}

/**
 * Per-proposal edit overrides supplied at approval time (`Accept Task Proposals`).
 */
export interface MessageTaskProposalOverride {
    title?: string | null;
    description?: string | null;
    assigneePersonId?: string | null;
    assigneeEmail?: string | null;
    assigneeName?: string | null;
    dueAt?: string | null;
    priority?: string | null;
    organizationId?: string | null;
    organizationName?: string | null;
    taskTypeName?: string | null;
    categoryId?: string | null;
    parentTaskId?: string | null;
}

/**
 * Parsed payload submitted by the native MJ 1-click approval `AgentResponseForm`.
 */
export interface ParsedProposalFormResponse {
    decision: 'Approve' | 'Dismiss';
    selectedProposalIds: string[];
    hasExplicitSelection: boolean;
}

type JsonPrimitive = string | number | boolean | null;
interface JsonObject {
    [key: string]: JsonValue | undefined;
}
type JsonValue = JsonPrimitive | JsonObject | JsonValue[];

const VALID_STATUSES: ReadonlySet<string> = new Set<ProposedTaskStatus>(['Pending', 'Accepted', 'Dismissed']);

const COURTESY_NON_TASK_PATTERNS: ReadonlyArray<RegExp> = [
    /^let\s+me\s+know\b/i,
    /^let\s+us\s+know\b/i,
    /^find\s+attached\b/i,
    /^see\s+attached\b/i,
    /^note\s+that\b/i,
    /^feel\s+free\b/i,
    /^don['’]?t\s+hesitate\b/i,
    /^do\s+not\s+hesitate\b/i,
    /^believe\b/i,
    /^disregard\b/i,
    /^ignore\b/i,
    /^excuse\b/i,
];

function isJsonObject(value: JsonValue | undefined): value is JsonObject {
    return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function cleanString(value: JsonValue | undefined): string | null {
    if (value == null) return null;
    const trimmed = String(value).trim();
    return trimmed.length > 0 ? trimmed : null;
}

function cleanOptionalInputString(value: string | null | undefined): string | null {
    if (typeof value !== 'string') return null;
    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : null;
}

function cleanNumber(value: JsonValue | undefined): number | null {
    if (typeof value === 'number' && Number.isFinite(value)) return value;
    if (typeof value === 'string' && value.trim().length > 0) {
        const parsed = Number(value.trim());
        return Number.isFinite(parsed) ? parsed : null;
    }
    return null;
}

function hasAnyKey(obj: JsonObject, keys: readonly string[]): boolean {
    return keys.some((k) => Object.prototype.hasOwnProperty.call(obj, k));
}

/**
 * Strips control characters, collapses line breaks, and neutralizes Markdown links/emphasis
 * for untrusted message text interpolated into approval card labels and summaries.
 */
export function sanitizeProposalDisplayText(text: string | null | undefined): string {
    if (!text) return '';
    return text
        .replace(/[\u0000-\u001F\u007F]+/g, ' ')
        .replace(/[`*_~\[\]<>]/g, '')
        .replace(/\s+/g, ' ')
        .trim();
}

/**
 * Normalizes a source channel string to a canonical {@link MessageProposalSourceChannel}.
 */
export function normalizeMessageSourceChannel(raw: string | null | undefined): MessageProposalSourceChannel | null {
    if (!raw || !raw.trim()) return null;
    const norm = raw.trim().toLowerCase().replace(/[\s_-]+/g, '');
    switch (norm) {
        case 'email':
        case 'mail':
        case 'outlook':
        case 'gmail':
            return 'Email';
        case 'chat':
        case 'dm':
        case 'im':
        case 'directmessage':
        case 'conversation':
            return 'Chat';
        case 'sms':
        case 'text':
        case 'textmessage':
            return 'SMS';
        case 'teams':
        case 'msteams':
        case 'microsoftteams':
            return 'Teams';
        case 'slack':
            return 'Slack';
        case 'message':
            return 'Message';
        default:
            return null;
    }
}

/**
 * Normalizes an optional task priority string for message proposals.
 */
export function normalizeMessageProposalPriority(raw: string | null | undefined): MessageTaskProposalPriority | null {
    if (!raw || !raw.trim()) return null;
    switch (raw.trim().toLowerCase()) {
        case 'low':
            return 'Low';
        case 'medium':
        case 'normal':
            return 'Medium';
        case 'high':
            return 'High';
        case 'critical':
        case 'urgent':
            return 'Critical';
        default:
            return null;
    }
}

/**
 * Validates and normalizes an optional source URL, allowing only `http://`, `https://`,
 * or app-relative `/` paths (blocking `javascript:`, `data:`, and malformed URLs).
 */
export function sanitizeMessageSourceUrl(raw: string | null | undefined): string | null | 'INVALID' {
    if (raw == null) return null;
    const trimmed = raw.trim();
    if (!trimmed) return null;
    if (trimmed.startsWith('/')) {
        if (trimmed.startsWith('//')) return 'INVALID';
        return trimmed;
    }
    try {
        const parsed = new URL(trimmed);
        if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
            return parsed.toString();
        }
        return 'INVALID';
    } catch {
        return 'INVALID';
    }
}

/**
 * Builds the deterministic idempotency key for staging a message task proposal batch.
 * Uses explicit `clientRequestKey` when supplied; otherwise derives one from `(sourceChannel, sourceMessageId)`.
 */
export function buildMessageProposalClientRequestKey(input: {
    clientRequestKey?: string | null;
    sourceChannel: MessageProposalSourceChannel;
    sourceMessageId?: string | null;
}): string | null {
    const explicit = input.clientRequestKey?.trim();
    if (explicit) return explicit;
    const msgId = input.sourceMessageId?.trim();
    if (!msgId) return null;
    return `msg-proposal:${input.sourceChannel.toLowerCase()}:${msgId}`;
}

/**
 * Builds the deterministic `TaskActivity` `ClientRequestKey` for a single accepted proposal
 * inside a staged batch so task creation remains idempotent across retries.
 */
export function buildProposalTaskClientRequestKey(batchId: string, proposalId: string): string {
    return `msg-proposal-${batchId.trim().toLowerCase()}-${proposalId.trim().toLowerCase()}`;
}

function readProposalInputObject(entry: JsonValue | undefined, index: number): MessageTaskProposalInput {
    if (!isJsonObject(entry)) {
        throw new Error(`Proposed task [${index}] must be a JSON object.`);
    }
    const title = cleanString(entry.title ?? entry.Title ?? entry.name ?? entry.Name);
    if (!title) {
        throw new Error(`Proposed task [${index}] requires a non-empty title.`);
    }
    return {
        id: cleanString(entry.id ?? entry.ID ?? entry.proposalId ?? entry.ProposalID),
        title,
        description: cleanString(entry.description ?? entry.Description),
        assigneePersonId: cleanString(entry.assigneePersonId ?? entry.AssigneePersonID),
        assigneeName: cleanString(entry.assigneeName ?? entry.AssigneeName ?? entry.owner ?? entry.Owner),
        assigneeEmail: cleanString(entry.assigneeEmail ?? entry.AssigneeEmail),
        dueAt: cleanString(entry.dueAt ?? entry.DueAt ?? entry.dueDate ?? entry.DueDate),
        priority: cleanString(entry.priority ?? entry.Priority),
        organizationId: cleanString(entry.organizationId ?? entry.OrganizationID),
        organizationName: cleanString(entry.organizationName ?? entry.OrganizationName),
        taskTypeName: cleanString(entry.taskTypeName ?? entry.TaskTypeName ?? entry.taskType ?? entry.TaskType),
        categoryId: cleanString(entry.categoryId ?? entry.CategoryID),
        parentTaskId: cleanString(entry.parentTaskId ?? entry.ParentTaskID ?? entry.parentId ?? entry.ParentID),
    };
}

/**
 * Parses caller-supplied proposed task inputs from a JSON string (array or wrapper object
 * `{ proposals | items | tasks: [...] }`) or an already-parsed array.
 */
export function parseMessageTaskProposalInputs(
    raw: string | readonly MessageTaskProposalInput[] | null | undefined,
): MessageTaskProposalInput[] {
    if (!raw) return [];
    if (typeof raw !== 'string') {
        return raw.map((item, idx) => {
            const title = cleanOptionalInputString(item?.title);
            if (!title) {
                throw new Error(`Proposed task [${idx}] requires a non-empty title.`);
            }
            return {
                id: cleanOptionalInputString(item.id),
                title,
                description: cleanOptionalInputString(item.description),
                assigneePersonId: cleanOptionalInputString(item.assigneePersonId),
                assigneeName: cleanOptionalInputString(item.assigneeName),
                assigneeEmail: cleanOptionalInputString(item.assigneeEmail),
                dueAt: cleanOptionalInputString(item.dueAt),
                priority: cleanOptionalInputString(item.priority),
                organizationId: cleanOptionalInputString(item.organizationId),
                organizationName: cleanOptionalInputString(item.organizationName),
                taskTypeName: cleanOptionalInputString(item.taskTypeName),
                categoryId: cleanOptionalInputString(item.categoryId),
                parentTaskId: cleanOptionalInputString(item.parentTaskId),
            };
        });
    }

    const trimmed = raw.trim();
    if (!trimmed) return [];
    let parsed: JsonValue;
    try {
        parsed = JSON.parse(trimmed) as JsonValue;
    } catch {
        throw new Error('ProposedTasks must be valid JSON.');
    }

    const list = Array.isArray(parsed)
        ? parsed
        : isJsonObject(parsed)
          ? (parsed.proposals ?? parsed.Proposals ?? parsed.items ?? parsed.tasks ?? parsed.proposedTasks)
          : undefined;
    if (!Array.isArray(list)) {
        throw new Error('ProposedTasks must be a JSON array or an object containing a "proposals", "items", or "tasks" array.');
    }
    return list.map((entry, idx) => readProposalInputObject(entry, idx));
}

/**
 * Deterministic fallback extractor that scans raw email or chat text for explicit action-item
 * lines (`ACTION:`, `TODO:`, `FOLLOW-UP:`, `- [ ]`, or imperative request sentences such as
 * `"Please send ..."`, `"Can you review ..."`). Truncates at quoted reply headers and signature
 * blocks, filters common courtesy phrases, and deduplicates by normalized title.
 */
export function extractProposedTasksFromMessageText(
    messageText: string,
    options: { defaultAssigneeName?: string | null } = {},
): MessageTaskProposalInput[] {
    if (!messageText || !messageText.trim()) return [];
    const maxItems = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.StandardListMaxRows;
    const rawLines = messageText.split(/\r?\n/);

    const results: MessageTaskProposalInput[] = [];
    const seenTitles = new Set<string>();

    const explicitPrefixRe = /^(?:[-*•]\s*)?(?:ACTION(?:\s+ITEM)?|TODO|TO-DO|TASK|FOLLOW[- ]UP)\s*:\s*(.+)$/i;
    const checkboxRe = /^-\s*\[\s*\]\s*(.+)$/;
    const requestRe = /^(?:(?:@([A-Za-z][A-Za-z0-9._-]{1,40})[,:\s]+)?(?:can\s+you|could\s+you|would\s+you|please|need\s+to|we\s+need\s+to|let['’]s\s+make\s+sure\s+to)\s+)(.+)$/i;
    const dueIsoRe = /\b(?:by|due(?:\s+on|\s+by)?)\s+(\d{4}-\d{2}-\d{2})\b/i;
    const replyBoundaryRe = /^(?:On\s+.+\s+wrote:|-{2,}\s*Original Message\s*-{2,}|-{2,}\s*Forwarded message\s*-{2,}|_{5,})$/i;

    for (const rawLine of rawLines) {
        if (results.length >= maxItems) break;
        // Stop at standard email signature delimiter (`-- ` or `--`) or quoted reply header
        if (rawLine === '-- ' || rawLine.trim() === '--') break;
        const line = rawLine.trim();
        if (!line) continue;
        if (replyBoundaryRe.test(line)) break;

        // Skip email headers & quoted reply lines
        if (/^(?:>|from:|to:|cc:|bcc:|subject:|date:|sent:)/i.test(line)) continue;

        let rawTitle: string | null = null;
        let mentionedAssignee: string | null = null;
        let fromImperativeRequest = false;

        const cbMatch = checkboxRe.exec(line);
        if (cbMatch) {
            rawTitle = cbMatch[1].trim();
        } else {
            const explicitMatch = explicitPrefixRe.exec(line);
            if (explicitMatch) {
                rawTitle = explicitMatch[1].trim();
            } else {
                const reqMatch = requestRe.exec(line);
                if (reqMatch) {
                    mentionedAssignee = reqMatch[1]?.trim() || null;
                    rawTitle = reqMatch[2].trim().replace(/[?.!]+$/, '').trim();
                    fromImperativeRequest = true;
                }
            }
        }

        if (!rawTitle || rawTitle.length < 3) continue;
        if (fromImperativeRequest && COURTESY_NON_TASK_PATTERNS.some((re) => re.test(rawTitle!))) {
            continue;
        }

        let dueAt: string | null = null;
        const dueMatch = dueIsoRe.exec(rawTitle);
        if (dueMatch) {
            dueAt = dueMatch[1];
        }

        // Extract optional leading `@Owner` prefix inside explicit action lines
        if (!mentionedAssignee) {
            const atMention = /^@([A-Za-z][A-Za-z0-9._-]{1,40})[,:\s]+(.+)$/.exec(rawTitle);
            if (atMention) {
                mentionedAssignee = atMention[1].trim();
                rawTitle = atMention[2].trim();
            }
        }

        const normKey = rawTitle.toLowerCase().replace(/\s+/g, ' ');
        if (seenTitles.has(normKey)) continue;
        seenTitles.add(normKey);

        results.push({
            id: `proposal-${results.length + 1}`,
            title: rawTitle,
            description: null,
            assigneeName: mentionedAssignee ?? options.defaultAssigneeName?.trim() ?? null,
            dueAt,
        });
    }

    return results;
}

function readNearMatch(entry: JsonValue | undefined): TaskSimilarityMatch | null {
    if (!isJsonObject(entry)) return null;
    const taskId = cleanString(entry.TaskID);
    const name = cleanString(entry.Name);
    const status = cleanString(entry.Status);
    const score = cleanNumber(entry.Score);
    if (!taskId || !name || !status || score == null) return null;
    return {
        TaskID: taskId,
        Name: name,
        Status: status,
        Priority: cleanString(entry.Priority),
        DueAt: cleanString(entry.DueAt),
        Score: score,
        LexicalScore: cleanNumber(entry.LexicalScore) ?? score,
        SemanticScore: cleanNumber(entry.SemanticScore) ?? 0,
        MatchReason: cleanString(entry.MatchReason) ?? 'text similarity',
    };
}

function readStoredProposal(entry: JsonValue | undefined, index: number): MessageTaskProposal {
    if (!isJsonObject(entry)) {
        throw new Error(`Stored message proposal [${index}] is not an object.`);
    }
    const title = cleanString(entry.title);
    if (!title) {
        throw new Error(`Stored message proposal [${index}] has no title.`);
    }
    const id = cleanString(entry.id) ?? `proposal-${index + 1}`;
    const rawStatus = cleanString(entry.status) ?? 'Pending';
    if (!VALID_STATUSES.has(rawStatus)) {
        throw new Error(`Stored message proposal "${title}" has an invalid status "${rawStatus}".`);
    }
    const status = rawStatus as ProposedTaskStatus;
    const taskId = cleanString(entry.taskId);
    if (status === 'Accepted' && !taskId) {
        throw new Error(`Stored message proposal "${title}" is marked Accepted without a taskId.`);
    }
    const rawNear = Array.isArray(entry.nearMatches) ? entry.nearMatches : [];
    const nearMatches = rawNear
        .map((m) => readNearMatch(m))
        .filter((m): m is TaskSimilarityMatch => m !== null);

    return {
        id,
        title,
        description: cleanString(entry.description),
        assigneePersonId: cleanString(entry.assigneePersonId),
        assigneeName: cleanString(entry.assigneeName),
        assigneeEmail: cleanString(entry.assigneeEmail),
        dueAt: cleanString(entry.dueAt),
        priority: normalizeMessageProposalPriority(cleanString(entry.priority)),
        organizationId: cleanString(entry.organizationId),
        organizationName: cleanString(entry.organizationName),
        taskTypeName: cleanString(entry.taskTypeName),
        categoryId: cleanString(entry.categoryId),
        parentTaskId: cleanString(entry.parentTaskId),
        status,
        taskId: status === 'Accepted' ? taskId : null,
        matchedExistingTaskId: cleanString(entry.matchedExistingTaskId),
        matchedExistingTaskName: cleanString(entry.matchedExistingTaskName),
        matchedExistingScore: cleanNumber(entry.matchedExistingScore),
        nearMatches,
    };
}

/**
 * Parses a serialized {@link MessageTaskProposalBatch} from `MJ: AI Agent Requests.Comments`.
 * Returns `null` when the JSON is absent or belongs to a different request kind.
 */
export function parseMessageTaskProposalBatch(json: string | null | undefined): MessageTaskProposalBatch | null {
    if (!json || !json.trim()) return null;
    let parsed: JsonValue;
    try {
        parsed = JSON.parse(json) as JsonValue;
    } catch {
        return null;
    }
    if (!isJsonObject(parsed)) return null;
    if (parsed.kind !== MESSAGE_TASK_PROPOSAL_BATCH_KIND) return null;

    const sourceChannel = normalizeMessageSourceChannel(cleanString(parsed.sourceChannel)) ?? 'Message';
    const rawProposals = Array.isArray(parsed.proposals) ? parsed.proposals : [];
    const proposals = rawProposals.map((item, idx) => readStoredProposal(item, idx));
    const limits = TasksLimitsResolver.Instance.GetCurrentLimits();

    return {
        schemaVersion: 1,
        kind: MESSAGE_TASK_PROPOSAL_BATCH_KIND,
        clientRequestKey: cleanString(parsed.clientRequestKey),
        autoCreated: parsed.autoCreated === true,
        sourceChannel,
        sourceMessageId: cleanString(parsed.sourceMessageId),
        sourceThreadId: cleanString(parsed.sourceThreadId),
        sourceSender: cleanString(parsed.sourceSender),
        sourceSubject: cleanString(parsed.sourceSubject),
        sourceUrl: cleanString(parsed.sourceUrl),
        evidenceEntityName: cleanString(parsed.evidenceEntityName),
        evidenceRecordId: cleanString(parsed.evidenceRecordId),
        windowDays: cleanNumber(parsed.windowDays) ?? limits.Tuning.FindSimilarDefaultWindowDays,
        duplicateThreshold: cleanNumber(parsed.duplicateThreshold) ?? 0.55,
        proposals,
    };
}

/**
 * Serializes a {@link MessageTaskProposalBatch} for storage on `MJ: AI Agent Requests.Comments`.
 */
export function serializeMessageTaskProposalBatch(batch: MessageTaskProposalBatch): string {
    return JSON.stringify(batch);
}

/**
 * Parses optional per-proposal approval-time overrides keyed by proposal ID.
 * Only keys explicitly present in each override object are populated so omitted fields
 * preserve the staged proposal's values instead of accidentally clearing them.
 */
export function parseMessageProposalOverrides(
    raw: string | null | undefined,
): Map<string, MessageTaskProposalOverride> {
    const out = new Map<string, MessageTaskProposalOverride>();
    if (!raw || !raw.trim()) return out;
    let parsed: JsonValue;
    try {
        parsed = JSON.parse(raw) as JsonValue;
    } catch {
        throw new Error('Overrides must be a valid JSON object keyed by ProposalID.');
    }
    if (!isJsonObject(parsed)) {
        throw new Error('Overrides must be a valid JSON object keyed by ProposalID.');
    }
    for (const [key, val] of Object.entries(parsed)) {
        const cleanKey = key.trim().toLowerCase();
        if (!cleanKey || !isJsonObject(val)) continue;
        const override: MessageTaskProposalOverride = {};
        if (hasAnyKey(val, ['title', 'Title'])) override.title = cleanString(val.title ?? val.Title);
        if (hasAnyKey(val, ['description', 'Description'])) override.description = cleanString(val.description ?? val.Description);
        if (hasAnyKey(val, ['assigneePersonId', 'AssigneePersonID'])) override.assigneePersonId = cleanString(val.assigneePersonId ?? val.AssigneePersonID);
        if (hasAnyKey(val, ['assigneeEmail', 'AssigneeEmail'])) override.assigneeEmail = cleanString(val.assigneeEmail ?? val.AssigneeEmail);
        if (hasAnyKey(val, ['assigneeName', 'AssigneeName'])) override.assigneeName = cleanString(val.assigneeName ?? val.AssigneeName);
        if (hasAnyKey(val, ['dueAt', 'DueAt'])) override.dueAt = cleanString(val.dueAt ?? val.DueAt);
        if (hasAnyKey(val, ['priority', 'Priority'])) override.priority = cleanString(val.priority ?? val.Priority);
        if (hasAnyKey(val, ['organizationId', 'OrganizationID'])) override.organizationId = cleanString(val.organizationId ?? val.OrganizationID);
        if (hasAnyKey(val, ['organizationName', 'OrganizationName'])) override.organizationName = cleanString(val.organizationName ?? val.OrganizationName);
        if (hasAnyKey(val, ['taskTypeName', 'TaskTypeName'])) override.taskTypeName = cleanString(val.taskTypeName ?? val.TaskTypeName);
        if (hasAnyKey(val, ['categoryId', 'CategoryID'])) override.categoryId = cleanString(val.categoryId ?? val.CategoryID);
        if (hasAnyKey(val, ['parentTaskId', 'ParentTaskID'])) override.parentTaskId = cleanString(val.parentTaskId ?? val.ParentTaskID);
        out.set(cleanKey, override);
    }
    return out;
}

/**
 * Parses a submitted 1-click `AgentResponseForm` JSON payload (from `ResponseData` or UI card)
 * containing `selectedProposalIds` and/or an approval `decision` (`approve` / `dismiss` / `reject`).
 */
export function parseProposalFormResponseData(
    raw: string | null | undefined,
): ParsedProposalFormResponse | null {
    if (!raw || !raw.trim()) return null;
    let parsed: JsonValue;
    try {
        parsed = JSON.parse(raw) as JsonValue;
    } catch {
        throw new Error('ResponseData must be a valid JSON object.');
    }
    if (!isJsonObject(parsed)) {
        throw new Error('ResponseData must be a valid JSON object.');
    }

    const rawDecision = cleanString(parsed.decision ?? parsed.Decision ?? parsed.action ?? parsed.Action);
    const approvedBool = parsed.approved ?? parsed.Approved;
    let decision: 'Approve' | 'Dismiss' = 'Approve';
    if (approvedBool === false) {
        decision = 'Dismiss';
    } else if (rawDecision) {
        const norm = rawDecision.toLowerCase();
        if (norm === 'dismiss' || norm === 'reject' || norm === 'rejected' || norm === 'cancel') {
            decision = 'Dismiss';
        } else if (norm === 'approve' || norm === 'approved' || norm === 'accept' || norm === 'accepted') {
            decision = 'Approve';
        } else {
            throw new Error(`Invalid decision '${rawDecision}' in ResponseData.`);
        }
    }

    const payloadSource: JsonObject = isJsonObject(parsed.responses)
        ? parsed.responses
        : isJsonObject(parsed.values)
          ? parsed.values
          : parsed;

    const hasExplicitSelection = hasAnyKey(payloadSource, [
        'selectedProposalIds',
        'SelectedProposalIds',
        'proposalIds',
        'ProposalIDs',
    ]);
    const rawSelection =
        payloadSource.selectedProposalIds ??
        payloadSource.SelectedProposalIds ??
        payloadSource.proposalIds ??
        payloadSource.ProposalIDs;

    const selectedProposalIds: string[] = [];
    if (Array.isArray(rawSelection)) {
        for (const item of rawSelection) {
            const s = cleanString(item);
            if (s) selectedProposalIds.push(s);
        }
    } else if (typeof rawSelection === 'string' && rawSelection.trim()) {
        for (const part of rawSelection.split(',')) {
            const s = part.trim();
            if (s) selectedProposalIds.push(s);
        }
    }

    return {
        decision,
        selectedProposalIds,
        hasExplicitSelection,
    };
}

/**
 * Marks one message proposal `Accepted` with the created/linked task ID (or an expiring `in-flight:<epochMs>:<taskId>` claim).
 * Mirrors {@link markProposedTaskAccepted}.
 */
export function markMessageProposalAccepted(
    proposals: readonly MessageTaskProposal[],
    proposalId: string,
    taskId: string,
): MessageTaskProposal[] {
    const cleanTaskId = taskId.trim();
    if (!cleanTaskId) throw new Error('An accepted task proposal requires the created or linked task ID.');
    const targetId = proposalId.trim().toLowerCase();
    const target = proposals.find((p) => p.id.toLowerCase() === targetId);
    if (!target) throw new Error(`Proposed task "${proposalId}" was not found in this proposal batch.`);
    if (target.status === 'Dismissed') {
        throw new Error(`Proposed task "${target.title}" was already dismissed.`);
    }
    if (target.status === 'Accepted') {
        if (target.taskId?.toLowerCase() === cleanTaskId.toLowerCase()) {
            return [...proposals];
        }
        if (!isFinalizedProposedTaskId(target.taskId)) {
            return proposals.map((item) =>
                item.id.toLowerCase() === targetId
                    ? { ...item, status: 'Accepted', taskId: cleanTaskId }
                    : item,
            );
        }
        throw new Error(`Proposed task "${target.title}" was already accepted as task ${target.taskId}.`);
    }
    return proposals.map((item) =>
        item.id.toLowerCase() === targetId
            ? { ...item, status: 'Accepted', taskId: cleanTaskId }
            : item,
    );
}

/**
 * Returns true when a proposal holds an expired `in-flight` claim (neither finalized nor actively claimed).
 */
export function isExpiredInFlightProposal(
    proposal: Pick<MessageTaskProposal, 'status' | 'taskId'>,
    nowMs: number = Date.now(),
): boolean {
    return (
        proposal.status === 'Accepted' &&
        !isFinalizedProposedTaskId(proposal.taskId) &&
        !isActiveProposedTaskClaim(proposal.taskId, nowMs)
    );
}

/**
 * Returns the count of proposals that are still actionable (`Pending` or holding an expired `in-flight` claim).
 */
export function countRemainingActionableProposals(
    proposals: readonly MessageTaskProposal[],
    nowMs: number = Date.now(),
): number {
    return proposals.filter(
        (p) => p.status === 'Pending' || isExpiredInFlightProposal(p, nowMs),
    ).length;
}

/**
 * Marks one message proposal `Dismissed` so it will never be created as a task.
 * Allows dismissing `Pending` proposals and expired `in-flight` claims; refuses finalized
 * `Accepted` tasks and active `in-flight` claims.
 */
export function markMessageProposalDismissed(
    proposals: readonly MessageTaskProposal[],
    proposalId: string,
    nowMs: number = Date.now(),
): MessageTaskProposal[] {
    const targetId = proposalId.trim().toLowerCase();
    const target = proposals.find((p) => p.id.toLowerCase() === targetId);
    if (!target) throw new Error(`Proposed task "${proposalId}" was not found in this proposal batch.`);
    if (target.status === 'Accepted') {
        if (isFinalizedProposedTaskId(target.taskId)) {
            throw new Error(`Proposed task "${target.title}" was already accepted as task ${target.taskId} and cannot be dismissed.`);
        }
        if (isActiveProposedTaskClaim(target.taskId, nowMs)) {
            throw new Error(`Proposed task "${target.title}" is currently being accepted and cannot be dismissed.`);
        }
    }
    if (target.status === 'Dismissed') return [...proposals];
    return proposals.map((item) =>
        item.id.toLowerCase() === targetId
            ? { ...item, status: 'Dismissed', taskId: null }
            : item,
    );
}

/**
 * Computes the overall `MJ: AI Agent Requests.Status` from the per-proposal states.
 */
export function computeProposalBatchRequestStatus(
    proposals: readonly MessageTaskProposal[],
): 'Requested' | 'Approved' | 'Rejected' {
    const hasPendingOrInFlight = proposals.some(
        (p) => p.status === 'Pending' || (p.status === 'Accepted' && !isFinalizedProposedTaskId(p.taskId)),
    );
    if (hasPendingOrInFlight) return 'Requested';
    const hasAccepted = proposals.some(
        (p) => p.status === 'Accepted' && isFinalizedProposedTaskId(p.taskId),
    );
    return hasAccepted ? 'Approved' : 'Rejected';
}

/**
 * Formats a clean, sanitized Markdown summary of a staged {@link MessageTaskProposalBatch} for display
 * in `MJ: AI Agent Requests.Request` and Chief of Staff conversation cards.
 */
export function formatMessageProposalRequestSummary(batch: MessageTaskProposalBatch): string {
    const sourceParts: string[] = [batch.sourceChannel];
    const safeSender = sanitizeProposalDisplayText(batch.sourceSender);
    const safeSubject = sanitizeProposalDisplayText(batch.sourceSubject);
    if (safeSender) sourceParts.push(`from ${safeSender}`);
    if (safeSubject) sourceParts.push(`"${safeSubject}"`);

    const lines: string[] = [
        `Proposed ${batch.proposals.length} task(s) from ${sourceParts.join(' — ')}:`,
        '',
    ];

    for (const p of batch.proposals) {
        const meta: string[] = [];
        const safeOwner = sanitizeProposalDisplayText(p.assigneeName ?? p.assigneeEmail);
        if (safeOwner) {
            meta.push(`Owner: ${safeOwner}`);
        }
        if (p.dueAt) {
            const parsedDue = parseDueDate(p.dueAt);
            meta.push(`Due: ${parsedDue ? parsedDue.toISOString().slice(0, 10) : sanitizeProposalDisplayText(p.dueAt)}`);
        }
        if (p.priority) {
            meta.push(`Priority: ${p.priority}`);
        }
        if (p.matchedExistingTaskId && p.matchedExistingTaskName) {
            const pct = p.matchedExistingScore != null ? `${Math.round(p.matchedExistingScore * 100)}%` : 'match';
            meta.push(`Possible duplicate of "${sanitizeProposalDisplayText(p.matchedExistingTaskName)}" (${pct})`);
        }
        const metaSuffix = meta.length > 0 ? ` — ${meta.join(' | ')}` : '';
        lines.push(`- [${sanitizeProposalDisplayText(p.id)}] ${sanitizeProposalDisplayText(p.title)}${metaSuffix}`);
    }

    return lines.join('\n');
}

export const MESSAGE_TASK_PROPOSAL_OUTCOME_PREFIX = '<!-- MJ_TASK_PROPOSAL_OUTCOME:';
export const MESSAGE_TASK_PROPOSAL_OUTCOME_SUFFIX = ' -->';

/**
 * Structured resolution summary embedded in `MJ: AI Agent Requests.Response` when finalizing
 * a 1-click card approval/dismissal after the request has already left `'Requested'` status
 * (where MJ Core's `ValidateBoundApprovalIntegrity` freezes `Comments`, `Status`, and `ResponseData`).
 */
export interface MessageTaskProposalResolutionOutcome {
    AcceptedTasks: Array<{
        ProposalID: string;
        TaskID: string;
        Title: string;
        IdempotentHit: boolean;
        DeepLink: string;
    }>;
    LinkedTasks: Array<{
        ProposalID: string;
        ExistingTaskID: string;
        DeepLink: string;
    }>;
    DismissedProposalIDs: string[];
    RemainingPendingCount: number;
}

/**
 * Formats a human-readable resolution summary plus machine-readable outcome marker for
 * `MJ: AI Agent Requests.Response` (which remains writable after the request leaves `Requested`).
 */
export function formatMessageProposalResolutionResponse(
    summary: string,
    outcome: MessageTaskProposalResolutionOutcome,
): string {
    return `${summary}\n${MESSAGE_TASK_PROPOSAL_OUTCOME_PREFIX}${JSON.stringify(outcome)}${MESSAGE_TASK_PROPOSAL_OUTCOME_SUFFIX}`;
}

/**
 * Parses a previously persisted {@link MessageTaskProposalResolutionOutcome} from
 * `MJ: AI Agent Requests.Response`, or returns `null` when not yet resolved.
 */
export function parseMessageProposalResolutionResponse(
    response: string | null | undefined,
): MessageTaskProposalResolutionOutcome | null {
    if (!response) return null;
    const startIdx = response.indexOf(MESSAGE_TASK_PROPOSAL_OUTCOME_PREFIX);
    if (startIdx < 0) return null;
    const jsonStart = startIdx + MESSAGE_TASK_PROPOSAL_OUTCOME_PREFIX.length;
    const endIdx = response.indexOf(MESSAGE_TASK_PROPOSAL_OUTCOME_SUFFIX, jsonStart);
    if (endIdx < 0) return null;
    try {
        const parsed = JSON.parse(
            response.slice(jsonStart, endIdx),
        ) as Partial<MessageTaskProposalResolutionOutcome>;
        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return null;
        if (!Array.isArray(parsed.AcceptedTasks) || !Array.isArray(parsed.DismissedProposalIDs)) {
            return null;
        }
        return {
            AcceptedTasks: parsed.AcceptedTasks,
            LinkedTasks: Array.isArray(parsed.LinkedTasks) ? parsed.LinkedTasks : [],
            DismissedProposalIDs: parsed.DismissedProposalIDs,
            RemainingPendingCount:
                typeof parsed.RemainingPendingCount === 'number' ? parsed.RemainingPendingCount : 0,
        };
    } catch {
        return null;
    }
}
