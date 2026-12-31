import { LogError, Metadata, RunView, type IMetadataProvider, type RunViewParams, type UserInfo } from '@memberjunction/core';
import type { MJAIAgentRequestEntity, MJAIAgentUserPolicyEntity } from '@memberjunction/core-entities';
import {
    AgentUserPolicyEngine,
    SanitizeUntrustedResponseForm,
    StampResponseFormAgentRequestId,
    type AgentResponseForm,
    type FormOption,
} from '@memberjunction/ai-core-plus';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import {
    BuildLikeClause,
    buildMessageProposalClientRequestKey,
    buildProposalTaskClientRequestKey,
    computeProposalBatchRequestStatus,
    countRemainingActionableProposals,
    deduplicateCommitmentsAgainstTasks,
    entityFailure,
    extractClaimedProposedTaskId,
    extractProposedTasksFromMessageText,
    formatMessageProposalRequestSummary,
    formatMessageProposalResolutionResponse,
    isActiveProposedTaskClaim,
    isExpiredInFlightProposal,
    isFinalizedProposedTaskId,
    markMessageProposalAccepted,
    markMessageProposalDismissed,
    MESSAGE_TASK_PROPOSAL_BATCH_KIND,
    normalizeMessageProposalPriority,
    normalizeMessageSourceChannel,
    parseDueDate,
    parseMessageProposalResolutionResponse,
    parseMessageTaskProposalBatch,
    parseMessageTaskProposalInputs,
    parseProposalFormResponseData,
    PEOPLE_ENTITY_NAME,
    sanitizeMessageSourceUrl,
    sanitizeProposalDisplayText,
    serializeMessageTaskProposalBatch,
    TasksEngineBase,
    TasksLimitsResolver,
    type CommitmentCandidate,
    type DeduplicatedMatchedCommitment,
    type DeduplicatedNewCommitment,
    type MessageProposalSourceChannel,
    type MessageTaskProposal,
    type MessageTaskProposalBatch,
    type MessageTaskProposalInput,
    type MessageTaskProposalOverride,
    type TaskSimilarityCandidate,
} from '@mj-biz-apps/tasks-core';
import {
    FilterGenericCreatableTaskTypes,
    IsGenericCreatableTaskType,
    type mjBizAppsTasksTaskActivityEntity,
    type mjBizAppsTasksTaskAssignmentEntity,
    type mjBizAppsTasksTaskEntity,
    type mjBizAppsTasksTaskLinkEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    AI_AGENT_REQUEST_TYPES_ENTITY,
    AI_AGENT_REQUESTS_ENTITY,
    AI_AGENTS_ENTITY,
    buildTaskDeepLink,
    CLIENT_REQUEST_KEY_PREFIX,
    findEntityIDByName,
    normalizeTaskPriority,
    resolveCallerPerson,
    resolveOrganizationByIdentifier,
    resolvePersonByIdentifier,
    TASK_ACTIVITIES_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASK_LINKS_ENTITY,
    TASK_TYPES_ENTITY,
    TASKS_ENTITY,
    toIsoOrNull,
    type OrganizationLookupResult,
    type PersonLookupResult,
    type ResolvedOrganizationCandidate,
    type ResolvedPersonCandidate,
    type TaskPriorityValue,
} from '../custom/action-helpers.js';

export type MessageProposalStagingStatus = 'STAGED' | 'AUTO_CREATED' | 'NO_PROPOSALS';

export type ProposalBatchDecision = 'Approve' | 'Dismiss';

export interface ProposeTasksFromMessageInput {
    SourceChannel?: string | null;
    MessageText?: string | null;
    ProposedTasks?: string | readonly MessageTaskProposalInput[] | null;
    SourceMessageID?: string | null;
    SourceThreadID?: string | null;
    SourceSender?: string | null;
    SourceSubject?: string | null;
    SourceURL?: string | null;
    EvidenceEntityName?: string | null;
    EvidenceRecordID?: string | null;
    ClientRequestKey?: string | null;
    WindowDays?: number | null;
    DuplicateThreshold?: number | null;
    AutoCreateTasks?: boolean;
    AgentID?: string | null;
    /** Optional pre-resolved Agent User Policy used to enforce D9 opt-in (`AutoApplyOwnTaskSuggestions`). */
    AgentUserPolicy?: MJAIAgentUserPolicyEntity | null;
}

export interface ProposeTasksFromMessageResult {
    Status: MessageProposalStagingStatus;
    ProposalBatchID: string | null;
    IdempotentHit: boolean;
    SourceChannel: MessageProposalSourceChannel;
    SourceMessageID: string | null;
    SourceThreadID: string | null;
    SourceSender: string | null;
    SourceSubject: string | null;
    SourceURL: string | null;
    ClientRequestKey: string | null;
    ProposedNewTasks: DeduplicatedNewCommitment[];
    MatchedExistingTasks: DeduplicatedMatchedCommitment[];
    Proposals: MessageTaskProposal[];
    AutoCreateTasks: boolean;
    AutoCreatedTaskIDs: string[];
    AutoLinkedTaskIDs: string[];
    SkippedTeammateProposalIDs: string[];
    ResponseForm: AgentResponseForm | null;
    Message: string;
}

export interface LinkExistingProposalMatchInput {
    ProposalID: string;
    ExistingTaskID: string;
}

export interface AcceptTaskProposalsInput {
    ProposalBatchID: string;
    Decision?: ProposalBatchDecision;
    ProposalIDs?: readonly string[];
    DismissProposalIDs?: readonly string[];
    DismissRemaining?: boolean;
    LinkExistingMatches?: readonly LinkExistingProposalMatchInput[];
    Overrides?: ReadonlyMap<string, MessageTaskProposalOverride>;
    /** Optional JSON payload from a submitted 1-click `AgentResponseForm` (`{ selectedProposalIds, decision }`). */
    ResponseData?: string | null;
    ResponseSource?: 'API' | 'Conversation' | 'Dashboard';
}

export interface AcceptedProposalTaskSummary {
    ProposalID: string;
    TaskID: string;
    Title: string;
    IdempotentHit: boolean;
    DeepLink: string;
}

export interface LinkedProposalTaskSummary {
    ProposalID: string;
    ExistingTaskID: string;
    DeepLink: string;
}

export interface AcceptTaskProposalsResult {
    ProposalBatchID: string;
    BatchStatus: 'Requested' | 'Approved' | 'Rejected';
    AcceptedTasks: AcceptedProposalTaskSummary[];
    LinkedTasks: LinkedProposalTaskSummary[];
    DismissedProposalIDs: string[];
    RemainingPendingCount: number;
    Summary: string;
}

export class ProposalActionError extends Error {
    public readonly Code: string;
    public readonly Candidates?: ReadonlyArray<ResolvedPersonCandidate | ResolvedOrganizationCandidate>;
    public readonly ProposalBatchID?: string | null;
    public readonly PartialResult?: AcceptTaskProposalsResult;

    constructor(
        code: string,
        message: string,
        options?: {
            candidates?: ReadonlyArray<ResolvedPersonCandidate | ResolvedOrganizationCandidate>;
            proposalBatchID?: string | null;
            partialResult?: AcceptTaskProposalsResult;
        },
    ) {
        super(message);
        this.name = 'ProposalActionError';
        this.Code = code;
        this.Candidates = options?.candidates;
        this.ProposalBatchID = options?.proposalBatchID;
        this.PartialResult = options?.partialResult;
    }
}

interface RawCandidateTaskRow {
    ID: string;
    Name: string;
    Description?: string | null;
    Status: string;
    Priority?: string | null;
    DueAt?: string | Date | null;
    CreatedByPersonID?: string | null;
    __mj_UpdatedAt?: string | Date | null;
}

interface CandidateTaskWithOwner extends TaskSimilarityCandidate {
    CreatedByPersonID: string | null;
}

interface RawCandidateAssignmentRow {
    TaskID: string;
    AssigneeRecordID: string;
}

interface RawAgentRequestRow {
    ID: string;
    Status: MJAIAgentRequestEntity['Status'];
    Comments: string | null;
    ResponseSchema: string | null;
    ExpiresAt?: Date | string | null;
}

interface TaskTypeLookupRow {
    ID: string;
    Name: string;
    Code: string;
    IsApproval?: boolean;
    IsActive?: boolean | null;
    ExtensionEntity?: string | null;
}

interface ResolvedAcceptPlanItem {
    Proposal: MessageTaskProposal;
    Title: string;
    Description: string | null;
    Priority: TaskPriorityValue;
    DueAt: Date | null;
    TaskType: TaskTypeLookupRow;
    OrganizationID: string | null;
    AssigneePersonID: string | null;
    UnresolvedAssigneeMention: string | null;
    CategoryID: string | null;
    ParentTaskID: string | null;
}

interface SearchCapableProvider extends IMetadataProvider {
    SearchEntity?: Metadata['SearchEntity'];
}

const MS_PER_DAY = 24 * 60 * 60 * 1000;
const PROPOSAL_REQUEST_PRIORITY = 50;
const REQUEST_TYPE_PRECEDENCE: readonly string[] = ['approval', 'confirmation', 'information'];

function isRetryableProposal(proposal: MessageTaskProposal, nowMs: number): boolean {
    return proposal.status === 'Pending' || isExpiredInFlightProposal(proposal, nowMs);
}

function formatProposalOptionLabel(proposal: MessageTaskProposal): string {
    const details: string[] = [];
    const safeOwner = sanitizeProposalDisplayText(proposal.assigneeName ?? proposal.assigneeEmail);
    if (safeOwner) {
        details.push(`Owner: ${safeOwner}`);
    }
    if (proposal.dueAt) {
        const parsedDue = parseDueDate(proposal.dueAt);
        details.push(`Due: ${parsedDue ? parsedDue.toISOString().slice(0, 10) : sanitizeProposalDisplayText(proposal.dueAt)}`);
    }
    if (proposal.priority) {
        details.push(proposal.priority);
    }
    if (proposal.matchedExistingTaskId && proposal.matchedExistingTaskName) {
        const pct =
            proposal.matchedExistingScore != null
                ? `${Math.round(proposal.matchedExistingScore * 100)}%`
                : 'match';
        details.push(`Possible duplicate of "${sanitizeProposalDisplayText(proposal.matchedExistingTaskName)}" (${pct})`);
    }
    const safeTitle = sanitizeProposalDisplayText(proposal.title);
    return details.length > 0 ? `${safeTitle} (${details.join(' · ')})` : safeTitle;
}

/**
 * Builds the native MJ 1-click approval {@link AgentResponseForm} for a staged
 * {@link MessageTaskProposalBatch}. Pre-selects only non-duplicate pending proposals
 * so 1-click Approve never accidentally duplicates an existing task.
 */
export function buildMessageTaskProposalResponseForm(
    batch: MessageTaskProposalBatch,
    requestId?: string | null,
    nowMs: number = Date.now(),
): AgentResponseForm {
    const actionable = batch.proposals.filter((p) => isRetryableProposal(p, nowMs));
    const newPending = actionable.filter((p) => !p.matchedExistingTaskId);
    const dupPending = actionable.filter((p) => Boolean(p.matchedExistingTaskId));

    const sourceParts: string[] = [batch.sourceChannel];
    const safeSender = sanitizeProposalDisplayText(batch.sourceSender);
    const safeSubject = sanitizeProposalDisplayText(batch.sourceSubject);
    if (safeSender) sourceParts.push(`from ${safeSender}`);
    if (safeSubject) sourceParts.push(`"${safeSubject}"`);
    const sourceLabel = sourceParts.join(' — ');

    const options: FormOption[] = actionable.map((p) => ({
        value: p.id,
        label: formatProposalOptionLabel(p),
        icon: p.matchedExistingTaskId ? 'fa-solid fa-triangle-exclamation' : 'fa-solid fa-list-check',
    }));

    const baseForm: AgentResponseForm = {
        variant: 'approval',
        title:
            actionable.length === 1
                ? `Review Proposed Task from ${batch.sourceChannel}`
                : `Review ${actionable.length} Proposed Tasks from ${batch.sourceChannel}`,
        description:
            dupPending.length > 0
                ? `Discovered in ${sourceLabel}. Possible duplicates are unchecked by default — select the tasks to create or dismiss.`
                : `Discovered in ${sourceLabel}. Approve to create selected tasks or dismiss.`,
        submitLabel: actionable.length === 1 ? 'Approve Task' : 'Approve Selected',
        approval: {
            actionLabel: 'Create Proposed Tasks',
            targetSummary: `${sourceLabel} (${newPending.length} new, ${dupPending.length} possible duplicate(s))`,
            approveLabel: actionable.length === 1 ? 'Approve Task' : 'Approve Selected',
            rejectLabel: actionable.length === 1 ? 'Dismiss' : 'Dismiss All',
        },
        questions:
            options.length > 0
                ? [
                      {
                          id: 'selectedProposalIds',
                          label: 'Tasks to create',
                          type: {
                              type: 'checkbox',
                              multiple: true,
                              options,
                          },
                          required: false,
                          defaultValue: newPending.map((p) => p.id),
                          helpText: 'Unchecked items will not be created unless separately selected.',
                          widthHint: 'full',
                      },
                  ]
                : [],
    };

    if (requestId && IsValidUUID(requestId)) {
        return StampResponseFormAgentRequestId(baseForm, requestId) ?? baseForm;
    }
    return SanitizeUntrustedResponseForm(baseForm) ?? baseForm;
}

function buildSourceAttributionFooter(batch: MessageTaskProposalBatch): string {
    const parts: string[] = [`Source: ${batch.sourceChannel}`];
    const safeSender = sanitizeProposalDisplayText(batch.sourceSender);
    const safeSubject = sanitizeProposalDisplayText(batch.sourceSubject);
    if (safeSender) parts.push(`From: ${safeSender}`);
    if (safeSubject) parts.push(`Subject: ${safeSubject}`);
    if (batch.sourceMessageId) parts.push(`Message ID: ${sanitizeProposalDisplayText(batch.sourceMessageId)}`);
    if (batch.sourceUrl) parts.push(`Link: ${batch.sourceUrl}`);
    return parts.join(' | ');
}

function appendSourceAttribution(
    description: string | null,
    batch: MessageTaskProposalBatch,
    unresolvedAssigneeMention: string | null,
): string {
    const footerParts: string[] = [buildSourceAttributionFooter(batch)];
    if (unresolvedAssigneeMention) {
        footerParts.push(`Unresolved assignee mention: ${sanitizeProposalDisplayText(unresolvedAssigneeMention)}`);
    }
    const footer = footerParts.join('\n');
    const trimmed = description?.trim() ?? '';
    if (!trimmed) return footer;
    if (trimmed.includes(footer)) return trimmed;
    return `${trimmed}\n\n---\n${footer}`;
}

function updatedAtTimestamp(entity: Pick<MJAIAgentRequestEntity, '__mj_UpdatedAt'>): number {
    const val = entity.__mj_UpdatedAt;
    if (val instanceof Date) return val.getTime();
    if (typeof val === 'string') {
        const ms = new Date(val).getTime();
        return Number.isNaN(ms) ? 0 : ms;
    }
    return 0;
}

interface CachedDirectoryPersonRow {
    ID: string;
    FirstName?: string | null;
    LastName?: string | null;
    PreferredName?: string | null;
    Email?: string | null;
    LinkedUserID?: string | null;
    Status?: string | null;
}

function personDisplayName(p: CachedDirectoryPersonRow): string {
    const full = `${p.FirstName ?? ''} ${p.LastName ?? ''}`.trim();
    return full || p.PreferredName?.trim() || p.Email?.trim() || p.ID;
}

function resolvePersonFromCachedList(
    input: { personID?: string | null; email?: string | null; name?: string | null },
    people: readonly CachedDirectoryPersonRow[],
): PersonLookupResult {
    const toCandidate = (p: CachedDirectoryPersonRow): ResolvedPersonCandidate => ({
        ID: p.ID,
        Name: personDisplayName(p),
        Email: p.Email ?? null,
        LinkedUserID: p.LinkedUserID ?? null,
    });

    if (input.personID) {
        if (!IsValidUUID(input.personID)) {
            return { Status: 'NOT_FOUND', Message: `PersonID '${input.personID}' is not a valid UUID.` };
        }
        const match = people.find((p) => UUIDsEqual(p.ID, input.personID!));
        return match
            ? { Status: 'FOUND', Person: toCandidate(match) }
            : { Status: 'NOT_FOUND', Message: `No Person found with ID '${input.personID}'.` };
    }

    const active = people.filter((p) => !p.Status || p.Status === 'Active');
    if (input.email) {
        const needle = input.email.trim().toLowerCase();
        const matches = active.filter((p) => (p.Email ?? '').trim().toLowerCase() === needle);
        if (matches.length === 0) {
            return { Status: 'NOT_FOUND', Message: `No active Person found with email '${input.email.trim()}'.` };
        }
        if (matches.length === 1) {
            return { Status: 'FOUND', Person: toCandidate(matches[0]) };
        }
        return {
            Status: 'AMBIGUOUS',
            Candidates: matches.map(toCandidate),
            Message: `Multiple active People matched email '${input.email.trim()}'. Please clarify by PersonID.`,
        };
    }

    if (input.name) {
        const cleanName = input.name.trim();
        const needle = cleanName.toLowerCase();
        const tokens = needle.split(/\s+/).filter(Boolean);
        const matches = active.filter((p) => {
            const first = (p.FirstName ?? '').trim().toLowerCase();
            const last = (p.LastName ?? '').trim().toLowerCase();
            const pref = (p.PreferredName ?? '').trim().toLowerCase();
            const email = (p.Email ?? '').trim().toLowerCase();
            if (tokens.length >= 2) {
                const f = tokens[0];
                const l = tokens[tokens.length - 1];
                return (first.startsWith(f) && last.startsWith(l)) || (pref.startsWith(f) && last.startsWith(l));
            }
            return first.includes(needle) || last.includes(needle) || pref.includes(needle) || email.includes(needle);
        });
        if (matches.length === 0) {
            return { Status: 'NOT_FOUND', Message: `No active Person matched '${cleanName}'.` };
        }
        if (matches.length === 1) {
            return { Status: 'FOUND', Person: toCandidate(matches[0]) };
        }
        const candidates = matches.map(toCandidate);
        const exact = candidates.filter((c) => c.Name.toLowerCase() === needle);
        if (exact.length === 1) {
            return { Status: 'FOUND', Person: exact[0] };
        }
        return {
            Status: 'AMBIGUOUS',
            Candidates: candidates,
            Message: `Multiple active People matched '${cleanName}'. Please clarify which person to use.`,
        };
    }

    return { Status: 'NOT_FOUND', Message: 'No person identifier supplied.' };
}

/**
 * Orchestrates email/chat task proposals mirroring {@link MeetingTranscriptService} and
 * {@link MeetingNotesService}:
 * 1. Stages discovered task proposals into a user-scoped `MJ: AI Agent Requests` record with a
 *    native 1-click Approve / Dismiss `AgentResponseForm` (stamped with `agentRequestId`), 30-day
 *    duplicate check (`Find Similar Tasks` lexical + semantic similarity), and `ClientRequestKey`
 *    idempotency.
 * 2. Enforces D9 server-side opt-in (`AutoApplyOwnTaskSuggestions`) whenever `AutoCreateTasks` is
 *    requested and never silently creates or links tasks belonging to teammates.
 * 3. Idempotently accepts, links to existing tasks, or dismisses proposals in a staged batch using
 *    reload-and-merge concurrency control, per-item finalization, expired-claim recovery, and
 *    `TaskActivity` `client_request_key` deduplication.
 */
export class MessageTaskProposalService {
    constructor(
        private readonly provider: IMetadataProvider = Metadata.Provider,
        private readonly nowProvider: () => Date = () => new Date(),
    ) {}

    /**
     * Stages task proposals discovered in an email or chat message for user review (1-click Approve / Dismiss).
     * Never creates tasks directly unless `input.AutoCreateTasks === true` AND the caller's Agent User Policy
     * explicitly authorizes `AutoApplyOwnTaskSuggestions === true` (D9 opt-in).
     */
    public async ProposeTasksFromMessage(
        input: ProposeTasksFromMessageInput,
        contextUser: UserInfo,
    ): Promise<ProposeTasksFromMessageResult> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rawChannel = input.SourceChannel?.trim() || 'Message';
        const sourceChannel = normalizeMessageSourceChannel(rawChannel);
        if (!sourceChannel) {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                `Invalid SourceChannel '${rawChannel}'. Expected Email, Chat, SMS, Teams, Slack, or Message.`,
            );
        }

        const sanitizedUrl = sanitizeMessageSourceUrl(input.SourceURL);
        if (sanitizedUrl === 'INVALID') {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                'SourceURL must be an http://, https://, or relative / URL.',
            );
        }

        const evidenceEntityName = input.EvidenceEntityName?.trim() || null;
        const evidenceRecordId = input.EvidenceRecordID?.trim() || null;
        if (evidenceRecordId && !IsValidUUID(evidenceRecordId)) {
            throw new ProposalActionError('VALIDATION_ERROR', 'EvidenceRecordID must be a valid UUID.');
        }

        const windowDaysRaw = input.WindowDays ?? limits.Tuning.FindSimilarDefaultWindowDays;
        const windowDays = Math.max(
            1,
            Math.min(limits.RunawayGuards.FindSimilarTasksMaxWindowDays, Math.round(windowDaysRaw)),
        );
        const rawThreshold = input.DuplicateThreshold ?? 0.55;
        const duplicateThreshold = Math.max(0.1, Math.min(1, rawThreshold));
        const autoCreateTasks = Boolean(input.AutoCreateTasks);

        // Parse caller-supplied proposals or deterministically extract from MessageText
        let candidateInputs: MessageTaskProposalInput[];
        if (input.ProposedTasks != null && (typeof input.ProposedTasks !== 'string' || input.ProposedTasks.trim().length > 0)) {
            try {
                candidateInputs = parseMessageTaskProposalInputs(input.ProposedTasks);
            } catch (err) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    err instanceof Error ? err.message : String(err),
                );
            }
        } else if (input.MessageText?.trim()) {
            candidateInputs = extractProposedTasksFromMessageText(input.MessageText);
        } else {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                'Either ProposedTasks or MessageText is required.',
            );
        }

        if (candidateInputs.length === 0) {
            return {
                Status: 'NO_PROPOSALS',
                ProposalBatchID: null,
                IdempotentHit: false,
                SourceChannel: sourceChannel,
                SourceMessageID: input.SourceMessageID?.trim() || null,
                SourceThreadID: input.SourceThreadID?.trim() || null,
                SourceSender: input.SourceSender?.trim() || null,
                SourceSubject: input.SourceSubject?.trim() || null,
                SourceURL: sanitizedUrl,
                ClientRequestKey: buildMessageProposalClientRequestKey({
                    clientRequestKey: input.ClientRequestKey,
                    sourceChannel,
                    sourceMessageId: input.SourceMessageID,
                }),
                ProposedNewTasks: [],
                MatchedExistingTasks: [],
                Proposals: [],
                AutoCreateTasks: autoCreateTasks,
                AutoCreatedTaskIDs: [],
                AutoLinkedTaskIDs: [],
                SkippedTeammateProposalIDs: [],
                ResponseForm: null,
                Message: 'No actionable tasks were identified in the message.',
            };
        }

        const maxProposals = limits.ResourceGuards.StandardListMaxRows;
        if (candidateInputs.length > maxProposals) {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                `A single message proposal batch may contain at most ${maxProposals} proposed tasks.`,
            );
        }

        // Front-load per-proposal input validation before any DB lookup or write
        const seenIds = new Set<string>();
        const normalizedInputs: Array<
            MessageTaskProposalInput & {
                id: string;
                normalizedPriority: MessageTaskProposal['priority'];
                normalizedDueAt: string | null;
            }
        > = [];

        for (let idx = 0; idx < candidateInputs.length; idx += 1) {
            const item = candidateInputs[idx];
            const id = item.id?.trim() || `proposal-${idx + 1}`;
            const normId = id.toLowerCase();
            if (seenIds.has(normId)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Duplicate proposal id '${id}' in ProposedTasks.`,
                );
            }
            seenIds.add(normId);

            if (item.assigneePersonId && !IsValidUUID(item.assigneePersonId)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${id}' has invalid assigneePersonId '${item.assigneePersonId}'.`,
                );
            }
            if (item.organizationId && !IsValidUUID(item.organizationId)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${id}' has invalid organizationId '${item.organizationId}'.`,
                );
            }
            if (item.categoryId && !IsValidUUID(item.categoryId)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${id}' has invalid categoryId '${item.categoryId}'.`,
                );
            }
            if (item.parentTaskId && !IsValidUUID(item.parentTaskId)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${id}' has invalid parentTaskId '${item.parentTaskId}'.`,
                );
            }

            let normalizedPriority: MessageTaskProposal['priority'] = null;
            if (item.priority) {
                normalizedPriority = normalizeMessageProposalPriority(item.priority);
                if (!normalizedPriority) {
                    throw new ProposalActionError(
                        'VALIDATION_ERROR',
                        `Proposal '${id}' has invalid priority '${item.priority}'. Expected Low, Medium, High, or Critical.`,
                    );
                }
            }

            let normalizedDueAt: string | null = null;
            if (item.dueAt) {
                const parsedDue = parseDueDate(item.dueAt);
                if (!parsedDue) {
                    throw new ProposalActionError(
                        'VALIDATION_ERROR',
                        `Proposal '${id}' has invalid dueAt '${item.dueAt}'. Expected ISO-8601 date or YYYY-MM-DD.`,
                    );
                }
                normalizedDueAt = parsedDue.toISOString();
            }

            normalizedInputs.push({
                ...item,
                id,
                normalizedPriority,
                normalizedDueAt,
            });
        }

        // Front-load deterministic agent resolution + D9 AutoCreateTasks opt-in gate + caller Person check
        const agentId = await this.resolveProposalAgentId(input.AgentID ?? null, contextUser);
        let callerPersonIDForAutoCreate: string | null = null;

        if (autoCreateTasks) {
            const policy = await this.resolveAutoCreatePolicy(agentId, input.AgentUserPolicy, contextUser);
            if (!policy || !policy.AutoApplyOwnTaskSuggestions) {
                throw new ProposalActionError(
                    'APPROVAL_REQUIRED',
                    'AutoCreateTasks requires explicit user opt-in via Agent User Policy (AutoApplyOwnTaskSuggestions = true). Stage proposals with AutoCreateTasks = false for review instead.',
                );
            }
            const callerPerson = await resolveCallerPerson(contextUser, this.provider);
            if (!callerPerson) {
                throw new ProposalActionError(
                    'NO_PERSON_RECORD',
                    'No active MJ_BizApps_Common: People record is linked to your user account.',
                );
            }
            callerPersonIDForAutoCreate = callerPerson.ID;
        }

        const effectiveClientRequestKey = buildMessageProposalClientRequestKey({
            clientRequestKey: input.ClientRequestKey,
            sourceChannel,
            sourceMessageId: input.SourceMessageID,
        });

        // Staging idempotency: return existing active staged batch for the same caller + ClientRequestKey
        if (effectiveClientRequestKey) {
            const existing = await this.findExistingProposalBatch(effectiveClientRequestKey, contextUser);
            if (existing) {
                const autoCreatedIds: string[] = [];
                const autoLinkedIds: string[] = [];
                const skippedTeammateIds: string[] = [];
                let replayBatch = existing.Batch;
                const nowMs = this.nowProvider().getTime();

                // Resume auto-creation on replay when AutoCreateTasks=true and eligible own-task proposals remain actionable
                if (autoCreateTasks && callerPersonIDForAutoCreate && existing.RequestStatus === 'Requested') {
                    try {
                        const existingTasksForOwnership = await this.loadRecentTaskCandidates(windowDays, contextUser);
                        const resumeOutcome = await this.runAutoCreateForOwnProposals(
                            existing.RequestID,
                            replayBatch,
                            callerPersonIDForAutoCreate,
                            existingTasksForOwnership,
                            contextUser,
                        );
                        autoCreatedIds.push(...resumeOutcome.AutoCreatedTaskIDs);
                        autoLinkedIds.push(...resumeOutcome.AutoLinkedTaskIDs);
                        skippedTeammateIds.push(...resumeOutcome.SkippedTeammateProposalIDs);
                        replayBatch = resumeOutcome.UpdatedBatch;
                    } catch (err) {
                        if (err instanceof ProposalActionError) {
                            throw new ProposalActionError(err.Code, err.message, {
                                candidates: err.Candidates,
                                proposalBatchID: existing.RequestID,
                                partialResult: err.PartialResult,
                            });
                        }
                        throw new ProposalActionError(
                            'ERROR',
                            err instanceof Error ? err.message : String(err),
                            { proposalBatchID: existing.RequestID },
                        );
                    }
                }

                const existingDedup = this.splitBatchProposalsForResponse(replayBatch);
                const remainingActionable = countRemainingActionableProposals(replayBatch.proposals, nowMs);
                const form =
                    remainingActionable > 0
                        ? buildMessageTaskProposalResponseForm(replayBatch, existing.RequestID, nowMs)
                        : null;
                const replayStatus: MessageProposalStagingStatus =
                    replayBatch.autoCreated || autoCreatedIds.length > 0 || autoLinkedIds.length > 0
                        ? 'AUTO_CREATED'
                        : 'STAGED';
                const statusDetail =
                    remainingActionable > 0
                        ? `${remainingActionable} pending proposal(s)`
                        : `already ${existing.RequestStatus.toLowerCase()}`;
                return {
                    Status: replayStatus,
                    ProposalBatchID: existing.RequestID,
                    IdempotentHit: true,
                    SourceChannel: replayBatch.sourceChannel,
                    SourceMessageID: replayBatch.sourceMessageId,
                    SourceThreadID: replayBatch.sourceThreadId,
                    SourceSender: replayBatch.sourceSender,
                    SourceSubject: replayBatch.sourceSubject,
                    SourceURL: replayBatch.sourceUrl,
                    ClientRequestKey: replayBatch.clientRequestKey,
                    ProposedNewTasks: existingDedup.ProposedNewTasks,
                    MatchedExistingTasks: existingDedup.MatchedExistingTasks,
                    Proposals: replayBatch.proposals,
                    AutoCreateTasks: autoCreateTasks,
                    AutoCreatedTaskIDs: autoCreatedIds,
                    AutoLinkedTaskIDs: autoLinkedIds,
                    SkippedTeammateProposalIDs: skippedTeammateIds,
                    ResponseForm: form,
                    Message: `Reused existing task proposal batch '${existing.RequestID}' for ClientRequestKey '${effectiveClientRequestKey}' (${replayBatch.proposals.length} proposal(s), ${statusDetail}).`,
                };
            }
        }

        // M-3 / Rule 3: Batch targeted lookups for ONLY the distinct assignees referenced by this batch in ONE rv.RunViews call
        const personLookupCache = await this.batchResolvePeopleForProposals(
            normalizedInputs.map((item) => ({
                personID: item.assigneePersonId ?? null,
                email: item.assigneeEmail ?? null,
                name: item.assigneeName ?? null,
            })),
            contextUser,
        );
        const enrichedCandidates: Array<{
            input: (typeof normalizedInputs)[number];
            resolvedPerson: ResolvedPersonCandidate | null;
        }> = [];

        for (const item of normalizedInputs) {
            let resolvedPerson: ResolvedPersonCandidate | null = null;
            if (item.assigneePersonId || item.assigneeEmail || item.assigneeName) {
                const lookup = await this.resolvePersonCached(
                    {
                        personID: item.assigneePersonId ?? null,
                        email: item.assigneeEmail ?? null,
                        name: item.assigneeName ?? null,
                    },
                    personLookupCache,
                    contextUser,
                );
                if (lookup.Status === 'FOUND') {
                    resolvedPerson = lookup.Person;
                }
            }
            enrichedCandidates.push({ input: item, resolvedPerson });
        }

        // Duplicate check (30-day open & recently updated tasks + bounded-concurrency semantic search)
        const existingTasks = await this.loadRecentTaskCandidates(windowDays, contextUser);
        const semanticScoresByProposalID = new Map<string, Map<string, number>>();
        const semanticTopK = Math.max(
            limits.ResourceGuards.FindTasksSemanticSearchFloor,
            limits.Tuning.TranscriptDedupMatchLimit,
        );
        const searchConcurrency = Math.max(1, limits.Tuning.TranscriptDedupMatchLimit);
        for (let i = 0; i < enrichedCandidates.length; i += searchConcurrency) {
            const slice = enrichedCandidates.slice(i, i + searchConcurrency);
            const sliceResults = await Promise.all(
                slice.map(async (entry) => {
                    const query = entry.input.description
                        ? `${entry.input.title} ${entry.input.description}`
                        : entry.input.title;
                    const scores = await this.trySemanticTaskSearch(query, semanticTopK, contextUser);
                    return { id: entry.input.id, scores };
                }),
            );
            for (const item of sliceResults) {
                if (item.scores.size > 0) {
                    semanticScoresByProposalID.set(item.id, item.scores);
                }
            }
        }

        const commitmentCandidates: CommitmentCandidate[] = enrichedCandidates.map((entry) => ({
            ProposalID: entry.input.id,
            Title: entry.input.title,
            Description: entry.input.description ?? null,
            AssigneePersonID: entry.resolvedPerson?.ID ?? entry.input.assigneePersonId ?? null,
            AssigneeName: entry.resolvedPerson?.Name ?? entry.input.assigneeName ?? null,
            DueAt: entry.input.normalizedDueAt,
            AgendaItemID: null,
        }));

        const dedup = deduplicateCommitmentsAgainstTasks(commitmentCandidates, existingTasks, {
            duplicateThreshold,
            semanticScoresByProposalID,
        });

        const matchedByProposal = new Map<string, DeduplicatedMatchedCommitment>(
            dedup.MatchedExistingTasks.map((m) => [m.ProposalID.toLowerCase(), m]),
        );
        const newByProposal = new Map<string, DeduplicatedNewCommitment>(
            dedup.ProposedNewCommitments.map((n) => [n.ProposalID.toLowerCase(), n]),
        );

        const proposals: MessageTaskProposal[] = enrichedCandidates.map((entry) => {
            const key = entry.input.id.toLowerCase();
            const matched = matchedByProposal.get(key);
            const proposedNew = newByProposal.get(key);
            return {
                id: entry.input.id,
                title: entry.input.title,
                description: entry.input.description ?? null,
                assigneePersonId: entry.resolvedPerson?.ID ?? entry.input.assigneePersonId ?? null,
                assigneeName: entry.resolvedPerson?.Name ?? entry.input.assigneeName ?? null,
                assigneeEmail: entry.resolvedPerson?.Email ?? entry.input.assigneeEmail ?? null,
                dueAt: entry.input.normalizedDueAt,
                priority: entry.input.normalizedPriority,
                organizationId: entry.input.organizationId ?? null,
                organizationName: entry.input.organizationName ?? null,
                taskTypeName: entry.input.taskTypeName ?? null,
                categoryId: entry.input.categoryId ?? null,
                parentTaskId: entry.input.parentTaskId ?? null,
                status: 'Pending',
                taskId: null,
                matchedExistingTaskId: matched?.MatchedTask.TaskID ?? null,
                matchedExistingTaskName: matched?.MatchedTask.Name ?? null,
                matchedExistingScore: matched?.MatchedTask.Score ?? null,
                nearMatches: proposedNew?.NearMatches ?? (matched ? [matched.MatchedTask] : []),
            };
        });

        const batch: MessageTaskProposalBatch = {
            schemaVersion: 1,
            kind: MESSAGE_TASK_PROPOSAL_BATCH_KIND,
            clientRequestKey: effectiveClientRequestKey,
            autoCreated: false,
            sourceChannel,
            sourceMessageId: input.SourceMessageID?.trim() || null,
            sourceThreadId: input.SourceThreadID?.trim() || null,
            sourceSender: input.SourceSender?.trim() || null,
            sourceSubject: input.SourceSubject?.trim() || null,
            sourceUrl: sanitizedUrl,
            evidenceEntityName,
            evidenceRecordId,
            windowDays,
            duplicateThreshold,
            proposals,
        };

        const requestTypeId = await this.resolveApprovalRequestTypeId(contextUser);
        const now = this.nowProvider();
        const expirationDays = limits.Tuning.DefaultSeriesHorizonDays;

        const reqEntity = await this.provider.GetEntityObject<MJAIAgentRequestEntity>(
            AI_AGENT_REQUESTS_ENTITY,
            contextUser,
        );
        reqEntity.NewRecord();
        reqEntity.AgentID = agentId;
        reqEntity.RequestedAt = now;
        reqEntity.RequestForUserID = contextUser.ID;
        reqEntity.Status = 'Requested';
        reqEntity.Request = formatMessageProposalRequestSummary(batch);
        reqEntity.RequestTypeID = requestTypeId;
        reqEntity.Priority = PROPOSAL_REQUEST_PRIORITY;
        reqEntity.ExpiresAt = new Date(now.getTime() + expirationDays * MS_PER_DAY);
        reqEntity.Comments = serializeMessageTaskProposalBatch(batch);
        const initialForm = buildMessageTaskProposalResponseForm(batch, reqEntity.ID, now.getTime());
        reqEntity.ResponseSchema = JSON.stringify(initialForm);

        if (!(await reqEntity.Save())) {
            throw new ProposalActionError(
                'ERROR',
                `Failed to stage task proposals: ${entityFailure(reqEntity)}`,
            );
        }

        const batchId = reqEntity.ID;
        // M-4: Ensure stored ResponseSchema carries the server-stamped agentRequestId when DB generated the ID on Save()
        let finalForm = buildMessageTaskProposalResponseForm(batch, batchId, now.getTime());
        const stampedFormJson = JSON.stringify(finalForm);
        if (reqEntity.ResponseSchema !== stampedFormJson) {
            reqEntity.ResponseSchema = stampedFormJson;
            if (!(await reqEntity.Save())) {
                LogError(
                    `MessageTaskProposalService: failed to stamp agentRequestId onto ResponseSchema for batch '${batchId}': ${entityFailure(reqEntity)}`,
                );
            }
        }

        let finalProposals = batch.proposals;
        let autoCreatedTaskIDs: string[] = [];
        let autoLinkedTaskIDs: string[] = [];
        let skippedTeammateProposalIDs: string[] = [];
        let status: MessageProposalStagingStatus = 'STAGED';

        if (autoCreateTasks && callerPersonIDForAutoCreate) {
            try {
                const outcome = await this.runAutoCreateForOwnProposals(
                    batchId,
                    batch,
                    callerPersonIDForAutoCreate,
                    existingTasks,
                    contextUser,
                );
                autoCreatedTaskIDs = outcome.AutoCreatedTaskIDs;
                autoLinkedTaskIDs = outcome.AutoLinkedTaskIDs;
                skippedTeammateProposalIDs = outcome.SkippedTeammateProposalIDs;
                finalProposals = outcome.UpdatedBatch.proposals;
                const remaining = countRemainingActionableProposals(finalProposals, now.getTime());
                finalForm =
                    remaining > 0
                        ? buildMessageTaskProposalResponseForm(outcome.UpdatedBatch, batchId, now.getTime())
                        : finalForm;
                if (autoCreatedTaskIDs.length > 0 || autoLinkedTaskIDs.length > 0) {
                    status = 'AUTO_CREATED';
                }
            } catch (err) {
                if (err instanceof ProposalActionError) {
                    throw new ProposalActionError(err.Code, err.message, {
                        candidates: err.Candidates,
                        proposalBatchID: batchId,
                        partialResult: err.PartialResult,
                    });
                }
                throw new ProposalActionError(
                    'ERROR',
                    err instanceof Error ? err.message : String(err),
                    { proposalBatchID: batchId },
                );
            }
        }

        const skippedSuffix =
            skippedTeammateProposalIDs.length > 0
                ? ` (${skippedTeammateProposalIDs.length} teammate/unassigned-mention proposal(s) left staged for review)`
                : '';
        const message =
            status === 'AUTO_CREATED'
                ? `Auto-created ${autoCreatedTaskIDs.length} task(s) and linked ${autoLinkedTaskIDs.length} existing task(s) from ${sourceChannel}${skippedSuffix}.`
                : `Staged ${proposals.length} task proposal(s) from ${sourceChannel} for review ` +
                  `(${dedup.ProposedNewCommitments.length} new, ${dedup.MatchedExistingTasks.length} possible duplicate(s))${skippedSuffix}.`;

        return {
            Status: status,
            ProposalBatchID: batchId,
            IdempotentHit: false,
            SourceChannel: sourceChannel,
            SourceMessageID: batch.sourceMessageId,
            SourceThreadID: batch.sourceThreadId,
            SourceSender: batch.sourceSender,
            SourceSubject: batch.sourceSubject,
            SourceURL: batch.sourceUrl,
            ClientRequestKey: batch.clientRequestKey,
            ProposedNewTasks: dedup.ProposedNewCommitments,
            MatchedExistingTasks: dedup.MatchedExistingTasks,
            Proposals: finalProposals,
            AutoCreateTasks: autoCreateTasks,
            AutoCreatedTaskIDs: autoCreatedTaskIDs,
            AutoLinkedTaskIDs: autoLinkedTaskIDs,
            SkippedTeammateProposalIDs: skippedTeammateProposalIDs,
            ResponseForm: countRemainingActionableProposals(finalProposals, now.getTime()) > 0 ? finalForm : null,
            Message: message,
        };
    }

    /**
     * Convenience bridge for resolving a staged proposal batch directly from a submitted
     * 1-click `AgentResponseForm` `ResponseData` JSON string (`{ selectedProposalIds, decision }`).
     */
    public async ResolveProposalBatchFromFormResponse(
        proposalBatchID: string,
        formResponseData: string,
        contextUser: UserInfo,
        responseSource: 'API' | 'Conversation' | 'Dashboard' = 'Dashboard',
    ): Promise<AcceptTaskProposalsResult> {
        return this.AcceptTaskProposals(
            {
                ProposalBatchID: proposalBatchID,
                ResponseData: formResponseData,
                ResponseSource: responseSource,
            },
            contextUser,
        );
    }

    /**
     * Handles a native MJ 1-click approval card save on `MJ: AI Agent Requests` (`Status` transitioned
     * to `'Approved'`, `'Rejected'`, or `'Responded'`). Called post-commit by `MessageTaskProposalRequestHandler`.
     */
    public async ResolveProposalBatchFromAgentRequestSave(
        request: Pick<MJAIAgentRequestEntity, 'ID' | 'Status' | 'Comments' | 'ResponseData' | 'ResponseSource'> & {
            Response?: string | null;
        },
        contextUser: UserInfo,
    ): Promise<AcceptTaskProposalsResult | null> {
        const batch = parseMessageTaskProposalBatch(request.Comments);
        if (!batch) return null;
        if (request.Status !== 'Approved' && request.Status !== 'Rejected' && request.Status !== 'Responded') {
            return null;
        }
        // Skip re-entry when AcceptTaskProposals already wrote its structured summary payload into Response or ResponseData
        if (parseMessageProposalResolutionResponse(request.Response)) {
            return null;
        }
        if (request.ResponseData) {
            try {
                const parsed = JSON.parse(request.ResponseData) as Record<
                    string,
                    string | number | boolean | object | null | undefined
                >;
                if (
                    parsed &&
                    typeof parsed === 'object' &&
                    !Array.isArray(parsed) &&
                    Array.isArray(parsed.AcceptedTasks) &&
                    Array.isArray(parsed.DismissedProposalIDs)
                ) {
                    return null;
                }
            } catch {
                // Non-JSON ResponseData falls through cleanly
            }
        }
        const remaining = countRemainingActionableProposals(batch.proposals, this.nowProvider().getTime());
        if (remaining === 0) {
            return null;
        }

        const source: 'API' | 'Conversation' | 'Dashboard' = request.ResponseSource ?? 'Dashboard';
        if (request.Status === 'Rejected') {
            return this.AcceptTaskProposals(
                {
                    ProposalBatchID: request.ID,
                    Decision: 'Dismiss',
                    ResponseSource: source,
                },
                contextUser,
            );
        }

        return this.AcceptTaskProposals(
            {
                ProposalBatchID: request.ID,
                Decision: 'Approve',
                ResponseData: request.ResponseData ?? undefined,
                ResponseSource: source,
            },
            contextUser,
        );
    }

    /**
     * Accepts, links to existing tasks, or dismisses staged task proposals on a
     * `ProposalBatchID` (`MJ: AI Agent Requests` record) with strict ownership checks,
     * reload-and-merge optimistic concurrency control, per-item finalization, and
     * idempotent task creation.
     */
    public async AcceptTaskProposals(
        input: AcceptTaskProposalsInput,
        contextUser: UserInfo,
    ): Promise<AcceptTaskProposalsResult> {
        if (!input.ProposalBatchID || !IsValidUUID(input.ProposalBatchID)) {
            throw new ProposalActionError('VALIDATION_ERROR', 'A valid ProposalBatchID UUID is required.');
        }

        const reqEntity = await this.provider.GetEntityObject<MJAIAgentRequestEntity>(
            AI_AGENT_REQUESTS_ENTITY,
            contextUser,
        );
        if (!(await reqEntity.Load(input.ProposalBatchID))) {
            throw new ProposalActionError(
                'NOT_FOUND',
                `Task proposal batch '${input.ProposalBatchID}' was not found or is not accessible.`,
            );
        }

        // Front-load strict ownership check before reading tasks or mutating any proposal
        if (!reqEntity.RequestForUserID || !UUIDsEqual(reqEntity.RequestForUserID, contextUser.ID)) {
            throw new ProposalActionError(
                'PERMISSION_DENIED',
                'Only the user for whom this task proposal batch was staged can accept or dismiss its proposals.',
            );
        }

        const batch = parseMessageTaskProposalBatch(reqEntity.Comments);
        if (!batch) {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                `Agent request '${input.ProposalBatchID}' does not contain a valid message task proposal batch.`,
            );
        }

        // Idempotent replay when a 1-click card resolution already completed after leaving Requested status
        const priorResolution =
            reqEntity.Status !== 'Requested'
                ? parseMessageProposalResolutionResponse(reqEntity.Response)
                : null;
        if (priorResolution) {
            const replayStatus: 'Requested' | 'Approved' | 'Rejected' =
                reqEntity.Status === 'Rejected' ? 'Rejected' : 'Approved';
            const replayAccepted: AcceptedProposalTaskSummary[] = priorResolution.AcceptedTasks.map((t) => ({
                ...t,
                IdempotentHit: true,
            }));
            const replaySummary =
                `Accepted ${replayAccepted.length} task(s), linked ${priorResolution.LinkedTasks.length} existing task(s), ` +
                `dismissed ${priorResolution.DismissedProposalIDs.length} proposal(s) (${priorResolution.RemainingPendingCount} remaining pending).`;
            return {
                ProposalBatchID: input.ProposalBatchID,
                BatchStatus: replayStatus,
                AcceptedTasks: replayAccepted,
                LinkedTasks: priorResolution.LinkedTasks,
                DismissedProposalIDs: priorResolution.DismissedProposalIDs,
                RemainingPendingCount: priorResolution.RemainingPendingCount,
                Summary: replaySummary,
            };
        }

        // Apply 1-click ResponseData form selections when supplied (H4)
        let parsedFormResponse: ReturnType<typeof parseProposalFormResponseData> = null;
        if (input.ResponseData && input.ResponseData.trim()) {
            try {
                parsedFormResponse = parseProposalFormResponseData(input.ResponseData);
            } catch (err) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    err instanceof Error ? err.message : String(err),
                );
            }
        }

        const decision: ProposalBatchDecision =
            input.Decision ?? parsedFormResponse?.decision ?? 'Approve';
        const nowMs = this.nowProvider().getTime();

        // Refuse Canceled/Expired/past-ExpiresAt batches; refuse Rejected batches EXCEPT when finalizing Dismiss on remaining pending items (from 1-click Reject card)
        if (reqEntity.Status === 'Canceled' || reqEntity.Status === 'Expired') {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                `Task proposal batch '${input.ProposalBatchID}' is ${reqEntity.Status} and can no longer be modified.`,
            );
        }
        if (reqEntity.Status === 'Rejected') {
            const hasUnfinalizedToDismiss =
                decision === 'Dismiss' && countRemainingActionableProposals(batch.proposals, nowMs) > 0;
            if (!hasUnfinalizedToDismiss) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Task proposal batch '${input.ProposalBatchID}' is Rejected and can no longer be modified.`,
                );
            }
        }
        if (reqEntity.ExpiresAt) {
            const expiresMs = new Date(reqEntity.ExpiresAt).getTime();
            if (Number.isFinite(expiresMs) && expiresMs < nowMs) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Task proposal batch '${input.ProposalBatchID}' has expired.`,
                );
            }
        }

        let expectedComments = reqEntity.Comments ?? '';
        let expectedUpdatedAtMs = updatedAtTimestamp(reqEntity);

        const effectiveRawAcceptIds =
            (input.ProposalIDs && input.ProposalIDs.length > 0)
                ? input.ProposalIDs
                : parsedFormResponse && parsedFormResponse.decision === 'Approve' && parsedFormResponse.hasExplicitSelection
                  ? parsedFormResponse.selectedProposalIds
                  : [];
        const dismissRemaining =
            input.DismissRemaining ??
            Boolean(parsedFormResponse && parsedFormResponse.decision === 'Approve' && parsedFormResponse.hasExplicitSelection);

        const requestedAcceptIds = this.dedupeStrings(effectiveRawAcceptIds);
        const requestedDismissIds = this.dedupeStrings(input.DismissProposalIDs ?? []);
        const linkMatches = input.LinkExistingMatches ?? [];
        const overrides = input.Overrides ?? new Map<string, MessageTaskProposalOverride>();

        const proposalByNormId = new Map<string, MessageTaskProposal>(
            batch.proposals.map((p) => [p.id.toLowerCase(), p]),
        );

        // Validate all explicit IDs upfront
        const linkByNormId = new Map<string, string>();
        for (const link of linkMatches) {
            const norm = link.ProposalID.trim().toLowerCase();
            if (!proposalByNormId.has(norm)) {
                throw new ProposalActionError(
                    'NOT_FOUND',
                    `Proposal '${link.ProposalID}' was not found in proposal batch '${input.ProposalBatchID}'.`,
                );
            }
            if (!IsValidUUID(link.ExistingTaskID)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `ExistingTaskID '${link.ExistingTaskID}' for proposal '${link.ProposalID}' must be a valid UUID.`,
                );
            }
            linkByNormId.set(norm, link.ExistingTaskID);
        }

        for (const id of requestedAcceptIds) {
            if (!proposalByNormId.has(id.toLowerCase())) {
                throw new ProposalActionError(
                    'NOT_FOUND',
                    `Proposal '${id}' was not found in proposal batch '${input.ProposalBatchID}'.`,
                );
            }
        }
        for (const id of requestedDismissIds) {
            if (!proposalByNormId.has(id.toLowerCase())) {
                throw new ProposalActionError(
                    'NOT_FOUND',
                    `Proposal '${id}' was not found in proposal batch '${input.ProposalBatchID}'.`,
                );
            }
        }
        for (const overrideKey of overrides.keys()) {
            if (!proposalByNormId.has(overrideKey)) {
                throw new ProposalActionError(
                    'NOT_FOUND',
                    `Override target proposal '${overrideKey}' was not found in proposal batch '${input.ProposalBatchID}'.`,
                );
            }
        }

        // Check conflicting directives on the same proposal ID
        const dismissNormSet = new Set(requestedDismissIds.map((id) => id.toLowerCase()));
        for (const id of requestedAcceptIds) {
            const norm = id.toLowerCase();
            if (dismissNormSet.has(norm)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${id}' cannot appear in both ProposalIDs and DismissProposalIDs.`,
                );
            }
        }
        for (const norm of linkByNormId.keys()) {
            if (dismissNormSet.has(norm)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${norm}' cannot appear in both LinkExistingMatches and DismissProposalIDs.`,
                );
            }
        }

        let acceptIds: string[] = [];
        let dismissIds: string[] = [...requestedDismissIds];
        let skippedDuplicatesOnBareApprove = 0;

        if (decision === 'Dismiss') {
            if (requestedAcceptIds.length > 0 || linkByNormId.size > 0) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    "Decision 'Dismiss' cannot be combined with ProposalIDs or LinkExistingMatches.",
                );
            }
            if (dismissIds.length === 0) {
                // M-2: Include both Pending and expired in-flight claims so stuck batches can always close cleanly
                dismissIds = batch.proposals
                    .filter((p) => isRetryableProposal(p, nowMs))
                    .map((p) => p.id);
            }
        } else {
            const hasExplicitActions =
                requestedAcceptIds.length > 0 ||
                requestedDismissIds.length > 0 ||
                linkByNormId.size > 0 ||
                Boolean(parsedFormResponse?.hasExplicitSelection);

            if (!hasExplicitActions) {
                // M1: Bare "Approve" accepts ONLY non-duplicate actionable proposals (matching 1-click form defaults)
                for (const p of batch.proposals) {
                    if (!isRetryableProposal(p, nowMs)) continue;
                    if (p.matchedExistingTaskId) {
                        skippedDuplicatesOnBareApprove += 1;
                        continue;
                    }
                    acceptIds.push(p.id);
                }
            } else {
                acceptIds = requestedAcceptIds.filter((id) => !linkByNormId.has(id.toLowerCase()));
                if (dismissRemaining) {
                    const handled = new Set<string>([
                        ...acceptIds.map((id) => id.toLowerCase()),
                        ...dismissIds.map((id) => id.toLowerCase()),
                        ...linkByNormId.keys(),
                    ]);
                    for (const p of batch.proposals) {
                        if (isRetryableProposal(p, nowMs) && !handled.has(p.id.toLowerCase())) {
                            dismissIds.push(p.id);
                        }
                    }
                }
            }
        }

        // Reject overrides targeting proposals that are only being linked or dismissed (L6)
        const acceptNormSet = new Set(acceptIds.map((id) => id.toLowerCase()));
        for (const overrideKey of overrides.keys()) {
            if (!acceptNormSet.has(overrideKey)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Override for proposal '${overrideKey}' is only valid when that proposal is being accepted as a new task.`,
                );
            }
        }

        if (acceptIds.length === 0 && dismissIds.length === 0 && linkByNormId.size === 0) {
            const remaining = countRemainingActionableProposals(batch.proposals, nowMs);
            const summary =
                skippedDuplicatesOnBareApprove > 0
                    ? `No non-duplicate pending proposals to auto-accept (${skippedDuplicatesOnBareApprove} duplicate-flagged proposal(s) require explicit ProposalIDs or LinkExistingMatches).`
                    : 'No pending task proposals to process in this batch.';
            return {
                ProposalBatchID: input.ProposalBatchID,
                BatchStatus: computeProposalBatchRequestStatus(batch.proposals),
                AcceptedTasks: [],
                LinkedTasks: [],
                DismissedProposalIDs: [],
                RemainingPendingCount: remaining,
                Summary: summary,
            };
        }

        // Front-load state transition checks for ALL requested actions before writing anything
        for (const id of dismissIds) {
            const p = proposalByNormId.get(id.toLowerCase());
            if (!p) continue;
            if (p.status === 'Accepted') {
                if (isFinalizedProposedTaskId(p.taskId)) {
                    throw new ProposalActionError(
                        'VALIDATION_ERROR',
                        `Proposal '${p.title}' was already accepted as task ${p.taskId} and cannot be dismissed.`,
                    );
                }
                if (isActiveProposedTaskClaim(p.taskId, nowMs)) {
                    throw new ProposalActionError(
                        'IN_PROGRESS',
                        `Proposal '${p.title}' is currently being accepted and cannot be dismissed.`,
                    );
                }
            }
        }
        for (const [normId, existingTaskId] of linkByNormId.entries()) {
            const p = proposalByNormId.get(normId);
            if (!p) continue;
            if (p.status === 'Dismissed') {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${p.title}' was already dismissed and cannot be linked.`,
                );
            }
            if (p.status === 'Accepted') {
                if (isFinalizedProposedTaskId(p.taskId) && !UUIDsEqual(p.taskId!, existingTaskId)) {
                    throw new ProposalActionError(
                        'VALIDATION_ERROR',
                        `Proposal '${p.title}' was already accepted as task ${p.taskId}.`,
                    );
                }
                // H-1: Refuse linking while another call holds an active in-flight claim on this proposal
                if (!isFinalizedProposedTaskId(p.taskId) && isActiveProposedTaskClaim(p.taskId, nowMs)) {
                    throw new ProposalActionError(
                        'IN_PROGRESS',
                        `Proposal '${p.title}' is currently being accepted by another request.`,
                    );
                }
            }
        }
        for (const id of acceptIds) {
            const p = proposalByNormId.get(id.toLowerCase());
            if (!p) continue;
            if (p.status === 'Dismissed') {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `Proposal '${p.title}' was already dismissed and cannot be accepted.`,
                );
            }
            if (p.status === 'Accepted' && !isFinalizedProposedTaskId(p.taskId) && isActiveProposedTaskClaim(p.taskId, nowMs)) {
                throw new ProposalActionError(
                    'IN_PROGRESS',
                    `Proposal '${p.title}' is already being accepted by another request.`,
                );
            }
        }

        // Front-load caller READ verification on EVERY ExistingTaskID in LinkExistingMatches
        if (linkByNormId.size > 0) {
            await this.verifyCallerCanReadTasks(Array.from(new Set(linkByNormId.values())), 'Existing task', contextUser);
        }

        // Pre-resolve caller Person, TaskTypes (via TasksEngineBase), Categories, ParentTaskIDs, Organizations, and Assignees
        const acceptedTasks: AcceptedProposalTaskSummary[] = [];
        const createPlan: ResolvedAcceptPlanItem[] = [];
        let callerPersonID: string | null = null;

        const proposalsNeedingCreation: MessageTaskProposal[] = [];
        for (const id of acceptIds) {
            const p = proposalByNormId.get(id.toLowerCase());
            if (!p) continue;
            if (p.status === 'Accepted' && isFinalizedProposedTaskId(p.taskId)) {
                acceptedTasks.push({
                    ProposalID: p.id,
                    TaskID: p.taskId!,
                    Title: p.title,
                    IdempotentHit: true,
                    DeepLink: buildTaskDeepLink(p.taskId!),
                });
            } else {
                proposalsNeedingCreation.push(p);
            }
        }

        if (proposalsNeedingCreation.length > 0) {
            const callerPerson = await resolveCallerPerson(contextUser, this.provider);
            if (!callerPerson) {
                throw new ProposalActionError(
                    'NO_PERSON_RECORD',
                    'No active MJ_BizApps_Common: People record is linked to your user account.',
                );
            }
            callerPersonID = callerPerson.ID;

            const allTypes = await this.loadAllTaskTypes(contextUser);
            const creatableTypes = FilterGenericCreatableTaskTypes(allTypes);
            const personCache = await this.batchResolvePeopleForProposals(
                proposalsNeedingCreation.map((p) => {
                    const ov = overrides.get(p.id.toLowerCase());
                    return {
                        personID: ov?.assigneePersonId !== undefined ? ov.assigneePersonId : p.assigneePersonId,
                        email: ov?.assigneeEmail !== undefined ? ov.assigneeEmail : p.assigneeEmail,
                        name: ov?.assigneeName !== undefined ? ov.assigneeName : p.assigneeName,
                    };
                }),
                contextUser,
            );
            const orgCache = new Map<string, OrganizationLookupResult>();
            const parentTaskIdsToVerify = new Set<string>();
            const categoryIdsToVerify = new Set<string>();

            for (const p of proposalsNeedingCreation) {
                const ov = overrides.get(p.id.toLowerCase());
                const title = (ov?.title ?? p.title).trim();
                if (!title) {
                    throw new ProposalActionError('VALIDATION_ERROR', `Proposal '${p.id}' cannot have an empty title.`);
                }

                const description = ov?.description !== undefined ? ov.description : p.description;
                const rawPriority = ov?.priority ?? p.priority ?? 'Medium';
                const priority = normalizeTaskPriority(rawPriority);
                if (!priority) {
                    throw new ProposalActionError(
                        'VALIDATION_ERROR',
                        `Proposal '${p.id}' has invalid Priority '${rawPriority}'. Expected Low, Medium, High, or Critical.`,
                    );
                }

                const rawDueAt = ov?.dueAt !== undefined ? ov.dueAt : p.dueAt;
                let dueAt: Date | null = null;
                if (rawDueAt) {
                    dueAt = parseDueDate(rawDueAt);
                    if (!dueAt) {
                        throw new ProposalActionError(
                            'VALIDATION_ERROR',
                            `Proposal '${p.id}' has invalid DueAt '${rawDueAt}'.`,
                        );
                    }
                }

                const categoryId = ov?.categoryId !== undefined ? ov.categoryId : p.categoryId;
                if (categoryId) {
                    if (!IsValidUUID(categoryId)) {
                        throw new ProposalActionError('VALIDATION_ERROR', `Proposal '${p.id}' has invalid CategoryID.`);
                    }
                    categoryIdsToVerify.add(categoryId);
                }

                const parentTaskId = ov?.parentTaskId !== undefined ? ov.parentTaskId : p.parentTaskId;
                if (parentTaskId) {
                    if (!IsValidUUID(parentTaskId)) {
                        throw new ProposalActionError('VALIDATION_ERROR', `Proposal '${p.id}' has invalid ParentTaskID.`);
                    }
                    parentTaskIdsToVerify.add(parentTaskId);
                }

                const requestedTypeName = ov?.taskTypeName ?? p.taskTypeName;
                const selectedType = this.resolveTaskType(requestedTypeName, allTypes, creatableTypes);

                const orgId = ov?.organizationId !== undefined ? ov.organizationId : p.organizationId;
                const orgName = ov?.organizationName !== undefined ? ov.organizationName : p.organizationName;
                let resolvedOrgId: string | null = null;
                if (orgId || orgName) {
                    const orgLookup = await this.resolveOrganizationCached(
                        { organizationID: orgId, organizationName: orgName },
                        orgCache,
                        contextUser,
                    );
                    if (orgLookup.Status === 'INVALID') {
                        throw new ProposalActionError('VALIDATION_ERROR', orgLookup.Message);
                    }
                    if (orgLookup.Status === 'NOT_FOUND') {
                        throw new ProposalActionError('NOT_FOUND', orgLookup.Message);
                    }
                    if (orgLookup.Status === 'AMBIGUOUS') {
                        throw new ProposalActionError('AMBIGUOUS', orgLookup.Message, {
                            candidates: orgLookup.Candidates,
                        });
                    }
                    if (orgLookup.Status === 'FOUND') {
                        resolvedOrgId = orgLookup.Organization.ID;
                    }
                }

                const assigneePersonId = ov?.assigneePersonId !== undefined ? ov.assigneePersonId : p.assigneePersonId;
                const assigneeEmail = ov?.assigneeEmail !== undefined ? ov.assigneeEmail : p.assigneeEmail;
                const assigneeName = ov?.assigneeName !== undefined ? ov.assigneeName : p.assigneeName;
                const hasExplicitPersonId = Boolean(assigneePersonId);
                let resolvedAssigneePersonId: string | null = null;
                let unresolvedAssigneeMention: string | null = null;

                if (assigneePersonId || assigneeEmail || assigneeName) {
                    const personLookup = await this.resolvePersonCached(
                        {
                            personID: assigneePersonId,
                            email: assigneeEmail,
                            name: assigneeName,
                        },
                        personCache,
                        contextUser,
                    );
                    if (personLookup.Status === 'AMBIGUOUS') {
                        throw new ProposalActionError('AMBIGUOUS', personLookup.Message, {
                            candidates: personLookup.Candidates,
                        });
                    }
                    if (personLookup.Status === 'NOT_FOUND') {
                        if (hasExplicitPersonId) {
                            throw new ProposalActionError('NOT_FOUND', personLookup.Message);
                        }
                        unresolvedAssigneeMention = assigneeName ?? assigneeEmail ?? null;
                    } else {
                        resolvedAssigneePersonId = personLookup.Person.ID;
                    }
                }

                createPlan.push({
                    Proposal: p,
                    Title: title,
                    Description: description,
                    Priority: priority,
                    DueAt: dueAt,
                    TaskType: selectedType,
                    OrganizationID: resolvedOrgId,
                    AssigneePersonID: resolvedAssigneePersonId,
                    UnresolvedAssigneeMention: unresolvedAssigneeMention,
                    CategoryID: categoryId ?? null,
                    ParentTaskID: parentTaskId ?? null,
                });
            }

            if (parentTaskIdsToVerify.size > 0) {
                await this.verifyCallerCanReadTasks(Array.from(parentTaskIdsToVerify), 'Parent task', contextUser);
            }
            if (categoryIdsToVerify.size > 0) {
                await this.verifyCategoriesExist(Array.from(categoryIdsToVerify), contextUser);
            }
        }

        // Batch upfront idempotency lookup for all proposals in createPlan (Rule 3)
        const existingActivityTaskIdByKey =
            createPlan.length > 0 && callerPersonID
                ? await this.findExistingTaskIdsByClientRequestKeys(
                      createPlan.map((p) => buildProposalTaskClientRequestKey(input.ProposalBatchID, p.Proposal.id)),
                      callerPersonID,
                      contextUser,
                  )
                : new Map<string, string>();

        let currentProposals: MessageTaskProposal[] = [...batch.proposals];
        const linkedTasks: LinkedProposalTaskSummary[] = [];
        const dismissedIdsOut: string[] = [];

        const buildPartialResult = (): AcceptTaskProposalsResult => {
            const remaining = countRemainingActionableProposals(currentProposals, this.nowProvider().getTime());
            const status = computeProposalBatchRequestStatus(currentProposals);
            const summary =
                `Partially processed: accepted ${acceptedTasks.length} task(s), linked ${linkedTasks.length} existing task(s), ` +
                `dismissed ${dismissedIdsOut.length} proposal(s) (${remaining} remaining pending).`;
            return {
                ProposalBatchID: input.ProposalBatchID,
                BatchStatus: status,
                AcceptedTasks: acceptedTasks,
                LinkedTasks: linkedTasks,
                DismissedProposalIDs: dismissedIdsOut,
                RemainingPendingCount: remaining,
                Summary: summary,
            };
        };

        // 1. Apply LinkExistingMatches and Dismissals via reload-and-merge (H-1)
        if (linkByNormId.size > 0 || dismissIds.length > 0) {
            await this.assertNoConcurrentModification(
                reqEntity,
                input.ProposalBatchID,
                expectedComments,
                expectedUpdatedAtMs,
                contextUser,
            );

            for (const [normId, existingTaskId] of linkByNormId.entries()) {
                const target = currentProposals.find((p) => p.id.toLowerCase() === normId);
                if (!target) continue;
                if (batch.evidenceEntityName && batch.evidenceRecordId) {
                    await this.ensureSourceTaskLink(
                        existingTaskId,
                        batch.evidenceEntityName,
                        batch.evidenceRecordId,
                        `Linked existing task to ${batch.sourceChannel} proposal: ${target.title}`,
                        contextUser,
                    );
                }
                linkedTasks.push({
                    ProposalID: target.id,
                    ExistingTaskID: existingTaskId,
                    DeepLink: buildTaskDeepLink(existingTaskId),
                });
            }

            // For dismissals of expired claims whose pre-assigned task already exists in DB, link instead of orphaning (M-2)
            const recoveredOnDismiss: Array<{ ProposalID: string; TaskID: string; Title: string }> = [];
            const actualDismissIds: string[] = [];
            for (const dismissId of dismissIds) {
                const target = currentProposals.find((p) => p.id.toLowerCase() === dismissId.toLowerCase());
                if (!target) continue;
                if (isExpiredInFlightProposal(target, this.nowProvider().getTime())) {
                    const claimedTaskId = extractClaimedProposedTaskId(target.taskId);
                    if (claimedTaskId) {
                        const probeTask = await this.provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                            TASKS_ENTITY,
                            contextUser,
                        );
                        if (typeof probeTask.Load === 'function' && (await probeTask.Load(claimedTaskId))) {
                            recoveredOnDismiss.push({
                                ProposalID: target.id,
                                TaskID: claimedTaskId,
                                Title: probeTask.Name || target.title,
                            });
                            continue;
                        }
                    }
                }
                if (target.status !== 'Dismissed') {
                    actualDismissIds.push(target.id);
                }
            }

            for (const rec of recoveredOnDismiss) {
                acceptedTasks.push({
                    ProposalID: rec.ProposalID,
                    TaskID: rec.TaskID,
                    Title: rec.Title,
                    IdempotentHit: true,
                    DeepLink: buildTaskDeepLink(rec.TaskID),
                });
            }
            dismissedIdsOut.push(...actualDismissIds);

            const merged = await this.reloadMergeAndSaveBatch(
                reqEntity,
                input.ProposalBatchID,
                (freshProposals) => {
                    let next: MessageTaskProposal[] = [...freshProposals];
                    const mergeNowMs = this.nowProvider().getTime();
                    for (const [normId, existingTaskId] of linkByNormId.entries()) {
                        const target = next.find((p) => p.id.toLowerCase() === normId);
                        if (!target) continue;
                        if (target.status === 'Accepted' && !isFinalizedProposedTaskId(target.taskId) && isActiveProposedTaskClaim(target.taskId, mergeNowMs)) {
                            throw new ProposalActionError('IN_PROGRESS', `Proposal '${target.title}' is currently being accepted by another request.`);
                        }
                        next = markMessageProposalAccepted(next, target.id, existingTaskId);
                    }
                    for (const rec of recoveredOnDismiss) {
                        next = markMessageProposalAccepted(next, rec.ProposalID, rec.TaskID);
                    }
                    for (const dismissId of actualDismissIds) {
                        next = markMessageProposalDismissed(next, dismissId, mergeNowMs);
                    }
                    return next;
                },
                input.ResponseSource ?? 'Conversation',
                acceptedTasks,
                linkedTasks,
                dismissedIdsOut,
                contextUser,
                currentProposals,
            );
            currentProposals = merged.Batch.proposals;
            expectedComments = merged.Comments;
            expectedUpdatedAtMs = merged.UpdatedAtMs;
        }

        // 2. Process each new task creation with concurrency check, claim, task creation, side effects, and reload-and-merge finalization (H-1, H-2, H-3, M-1, M-3)
        for (const plan of createPlan) {
            const hasPriorWork = acceptedTasks.length > 0 || linkedTasks.length > 0 || dismissedIdsOut.length > 0;
            const proposalKey = buildProposalTaskClientRequestKey(input.ProposalBatchID, plan.Proposal.id);

            const freshState = await this.checkProposalBeforeClaim(
                reqEntity,
                input.ProposalBatchID,
                plan.Proposal.id,
                expectedComments,
                expectedUpdatedAtMs,
                contextUser,
            );
            if (freshState.Status === 'ALREADY_FINALIZED') {
                // M-3: Rebase local snapshot onto fresh state so subsequent plans in this loop do not hit false CONFLICT
                currentProposals = freshState.FreshBatch.proposals;
                expectedComments = freshState.FreshComments;
                expectedUpdatedAtMs = freshState.FreshUpdatedAtMs;
                reqEntity.Comments = freshState.FreshComments;
                acceptedTasks.push({
                    ProposalID: plan.Proposal.id,
                    TaskID: freshState.TaskID,
                    Title: plan.Title,
                    IdempotentHit: true,
                    DeepLink: buildTaskDeepLink(freshState.TaskID),
                });
                continue;
            }
            if (freshState.Status === 'IN_PROGRESS') {
                throw new ProposalActionError(
                    'IN_PROGRESS',
                    `Proposal '${plan.Proposal.title}' is already being accepted by another request.`,
                    hasPriorWork ? { partialResult: buildPartialResult() } : undefined,
                );
            }
            if (freshState.Status === 'CONFLICT') {
                throw new ProposalActionError(
                    'CONFLICT',
                    `Proposal batch '${input.ProposalBatchID}' was modified concurrently; reload and retry.`,
                    hasPriorWork ? { partialResult: buildPartialResult() } : undefined,
                );
            }

            // M-1: On TaskActivity idempotency hit, still ensure idempotent assignment & source link before finalizing!
            const existingActivityTaskId = existingActivityTaskIdByKey.get(proposalKey.toLowerCase()) ?? null;
            if (existingActivityTaskId) {
                if (plan.AssigneePersonID) {
                    await this.ensurePersonAssignment(
                        existingActivityTaskId,
                        plan.AssigneePersonID,
                        callerPersonID,
                        contextUser,
                    );
                }
                if (batch.evidenceEntityName && batch.evidenceRecordId) {
                    await this.ensureSourceTaskLink(
                        existingActivityTaskId,
                        batch.evidenceEntityName,
                        batch.evidenceRecordId,
                        `Created from ${batch.sourceChannel} task proposal: ${plan.Title}`,
                        contextUser,
                    );
                }
                acceptedTasks.push({
                    ProposalID: plan.Proposal.id,
                    TaskID: existingActivityTaskId,
                    Title: plan.Title,
                    IdempotentHit: true,
                    DeepLink: buildTaskDeepLink(existingActivityTaskId),
                });
                const merged = await this.reloadMergeAndSaveBatch(
                    reqEntity,
                    input.ProposalBatchID,
                    (freshProposals) => markMessageProposalAccepted(freshProposals, plan.Proposal.id, existingActivityTaskId),
                    input.ResponseSource ?? 'Conversation',
                    acceptedTasks,
                    linkedTasks,
                    dismissedIdsOut,
                    contextUser,
                    currentProposals,
                );
                currentProposals = merged.Batch.proposals;
                expectedComments = merged.Comments;
                expectedUpdatedAtMs = merged.UpdatedAtMs;
                continue;
            }

            const priorClaimedTaskId = extractClaimedProposedTaskId(plan.Proposal.taskId);
            const task = await this.provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                TASKS_ENTITY,
                contextUser,
            );
            let taskAlreadySaved = false;
            if (priorClaimedTaskId && typeof task.Load === 'function') {
                taskAlreadySaved = await task.Load(priorClaimedTaskId);
            }
            if (!taskAlreadySaved) {
                task.NewRecord();
                if (priorClaimedTaskId) {
                    task.ID = priorClaimedTaskId;
                }
            }

            // Claim this proposal via reload-and-merge so concurrent edits to OTHER proposals are never clobbered (H-1)
            const claimToken = `in-flight:${this.nowProvider().getTime()}:${task.ID}`;
            const previousCommentsForRollback = reqEntity.Comments;
            const claimedMerge = await this.reloadMergeAndSaveClaim(
                reqEntity,
                input.ProposalBatchID,
                plan.Proposal.id,
                claimToken,
                contextUser,
            );
            if (claimedMerge.Saved === false) {
                throw new ProposalActionError(
                    claimedMerge.ErrorCode,
                    claimedMerge.ErrorMessage,
                    hasPriorWork ? { partialResult: buildPartialResult() } : undefined,
                );
            }
            currentProposals = claimedMerge.Proposals;
            expectedComments = claimedMerge.Comments;
            expectedUpdatedAtMs = claimedMerge.UpdatedAtMs;

            // Medium-1: Re-check TaskActivity idempotency key right after claiming and before creating a Task
            if (!taskAlreadySaved && callerPersonID) {
                const postClaimExisting = await this.findExistingTaskIdsByClientRequestKeys(
                    [proposalKey],
                    callerPersonID,
                    contextUser,
                );
                const racedTaskId = postClaimExisting.get(proposalKey.toLowerCase());
                if (racedTaskId) {
                    if (plan.AssigneePersonID) {
                        await this.ensurePersonAssignment(
                            racedTaskId,
                            plan.AssigneePersonID,
                            callerPersonID,
                            contextUser,
                        );
                    }
                    if (batch.evidenceEntityName && batch.evidenceRecordId) {
                        await this.ensureSourceTaskLink(
                            racedTaskId,
                            batch.evidenceEntityName,
                            batch.evidenceRecordId,
                            `Created from ${batch.sourceChannel} task proposal: ${plan.Title}`,
                            contextUser,
                        );
                    }
                    acceptedTasks.push({
                        ProposalID: plan.Proposal.id,
                        TaskID: racedTaskId,
                        Title: plan.Title,
                        IdempotentHit: true,
                        DeepLink: buildTaskDeepLink(racedTaskId),
                    });
                    const mergedRace = await this.reloadMergeAndSaveBatch(
                        reqEntity,
                        input.ProposalBatchID,
                        (freshProposals) => markMessageProposalAccepted(freshProposals, plan.Proposal.id, racedTaskId),
                        input.ResponseSource ?? 'Conversation',
                        acceptedTasks,
                        linkedTasks,
                        dismissedIdsOut,
                        contextUser,
                        currentProposals,
                    );
                    currentProposals = mergedRace.Batch.proposals;
                    expectedComments = mergedRace.Comments;
                    expectedUpdatedAtMs = mergedRace.UpdatedAtMs;
                    continue;
                }
            }

            if (!taskAlreadySaved) {
                task.Name = plan.Title;
                task.Description = appendSourceAttribution(
                    plan.Description,
                    batch,
                    plan.UnresolvedAssigneeMention,
                );
                task.TypeID = plan.TaskType.ID;
                task.Status = 'Open';
                task.Priority = plan.Priority;
                task.Visibility = 'Team';
                task.PercentComplete = 0;
                task.DueAt = plan.DueAt;
                task.CategoryID = plan.CategoryID;
                task.OrganizationID = plan.OrganizationID;
                task.ParentID = plan.ParentTaskID;
                task.CreatedByPersonID = callerPersonID;

                let savedTask = false;
                try {
                    savedTask = await task.Save();
                } catch (saveErr) {
                    await this.rollbackProposalClaimViaMerge(
                        reqEntity,
                        input.ProposalBatchID,
                        plan.Proposal.id,
                        previousCommentsForRollback,
                        contextUser,
                    );
                    throw new ProposalActionError(
                        'ERROR',
                        saveErr instanceof Error ? saveErr.message : String(saveErr),
                        hasPriorWork ? { partialResult: buildPartialResult() } : undefined,
                    );
                }
                if (!savedTask) {
                    await this.rollbackProposalClaimViaMerge(
                        reqEntity,
                        input.ProposalBatchID,
                        plan.Proposal.id,
                        previousCommentsForRollback,
                        contextUser,
                    );
                    throw new ProposalActionError(
                        'ERROR',
                        `Failed to create task for proposal '${plan.Proposal.id}': ${entityFailure(task)}`,
                        hasPriorWork ? { partialResult: buildPartialResult() } : undefined,
                    );
                }
            }

            // M-1: Run idempotent assignment & source link FIRST, then record idempotency TaskActivity LAST
            try {
                if (plan.AssigneePersonID) {
                    await this.ensurePersonAssignment(
                        task.ID,
                        plan.AssigneePersonID,
                        callerPersonID,
                        contextUser,
                    );
                }

                if (batch.evidenceEntityName && batch.evidenceRecordId) {
                    await this.ensureSourceTaskLink(
                        task.ID,
                        batch.evidenceEntityName,
                        batch.evidenceRecordId,
                        `Created from ${batch.sourceChannel} task proposal: ${plan.Title}`,
                        contextUser,
                    );
                }

                if (callerPersonID) {
                    await this.ensureClientRequestKeyActivity(
                        task.ID,
                        callerPersonID,
                        proposalKey,
                        `Created from ${batch.sourceChannel} proposal batch ${input.ProposalBatchID} (${plan.Proposal.id})`,
                        contextUser,
                    );
                }
            } catch (postErr) {
                await this.markExpiredClaimViaMerge(
                    reqEntity,
                    input.ProposalBatchID,
                    plan.Proposal.id,
                    task.ID,
                    contextUser,
                );
                throw new ProposalActionError(
                    'ERROR',
                    postErr instanceof Error ? postErr.message : String(postErr),
                    hasPriorWork ? { partialResult: buildPartialResult() } : undefined,
                );
            }

            // H-1 + H-3: Finalize THIS proposal via reload-and-merge IMMEDIATELY before moving to the next plan!
            acceptedTasks.push({
                ProposalID: plan.Proposal.id,
                TaskID: task.ID,
                Title: task.Name || plan.Title,
                IdempotentHit: taskAlreadySaved,
                DeepLink: buildTaskDeepLink(task.ID),
            });

            const finalized = await this.reloadMergeAndSaveBatch(
                reqEntity,
                input.ProposalBatchID,
                (freshProposals) => markMessageProposalAccepted(freshProposals, plan.Proposal.id, task.ID),
                input.ResponseSource ?? 'Conversation',
                acceptedTasks,
                linkedTasks,
                dismissedIdsOut,
                contextUser,
                currentProposals,
            );
            currentProposals = finalized.Batch.proposals;
            expectedComments = finalized.Comments;
            expectedUpdatedAtMs = finalized.UpdatedAtMs;
        }

        const batchStatus = computeProposalBatchRequestStatus(currentProposals);
        const remainingPendingCount = countRemainingActionableProposals(currentProposals, this.nowProvider().getTime());
        const summary =
            `Accepted ${acceptedTasks.length} task(s), linked ${linkedTasks.length} existing task(s), ` +
            `dismissed ${dismissedIdsOut.length} proposal(s) (${remainingPendingCount} remaining pending).`;

        return {
            ProposalBatchID: input.ProposalBatchID,
            BatchStatus: batchStatus,
            AcceptedTasks: acceptedTasks,
            LinkedTasks: linkedTasks,
            DismissedProposalIDs: dismissedIdsOut,
            RemainingPendingCount: remainingPendingCount,
            Summary: summary,
        };
    }

    /**
     * H1 + M-5: Auto-creates ONLY unambiguous own/unassigned non-duplicate proposals and links
     * duplicate-matched proposals ONLY when the existing matched task is owned by or assigned to the caller.
     * Any proposal with an assignee mention that does not unambiguously resolve to `callerPersonId`
     * (teammate, ambiguous, or unknown external mention) remains `Pending` for human review!
     */
    private async runAutoCreateForOwnProposals(
        batchId: string,
        batch: MessageTaskProposalBatch,
        callerPersonId: string,
        candidateTasks: readonly CandidateTaskWithOwner[],
        contextUser: UserInfo,
    ): Promise<{
        AutoCreatedTaskIDs: string[];
        AutoLinkedTaskIDs: string[];
        SkippedTeammateProposalIDs: string[];
        UpdatedBatch: MessageTaskProposalBatch;
    }> {
        const ownNewIds: string[] = [];
        const linkMatches: LinkExistingProposalMatchInput[] = [];
        const skippedTeammateIds: string[] = [];
        const personCache = await this.batchResolvePeopleForProposals(
            batch.proposals
                .filter((p) => isRetryableProposal(p, this.nowProvider().getTime()) && !p.assigneePersonId)
                .map((p) => ({ email: p.assigneeEmail, name: p.assigneeName })),
            contextUser,
        );
        const candidateByNormId = new Map<string, CandidateTaskWithOwner>(
            candidateTasks.map((t) => [NormalizeUUID(t.ID), t]),
        );

        for (const p of batch.proposals) {
            if (!isRetryableProposal(p, this.nowProvider().getTime())) continue;

            // M-5: Any assignee mention must unambiguously resolve to callerPersonId
            let isOwnOrUnassigned = true;
            if (p.assigneePersonId) {
                isOwnOrUnassigned = UUIDsEqual(p.assigneePersonId, callerPersonId);
            } else if (p.assigneeEmail || p.assigneeName) {
                const lookup = await this.resolvePersonCached(
                    { email: p.assigneeEmail, name: p.assigneeName },
                    personCache,
                    contextUser,
                );
                isOwnOrUnassigned =
                    lookup.Status === 'FOUND' && UUIDsEqual(lookup.Person.ID, callerPersonId);
            }

            if (!isOwnOrUnassigned) {
                skippedTeammateIds.push(p.id);
                continue;
            }

            if (p.matchedExistingTaskId) {
                // M-5: Only auto-link when the matched task belongs to or is assigned to the caller
                const matchedCandidate = candidateByNormId.get(NormalizeUUID(p.matchedExistingTaskId));
                const isCallerTask = Boolean(
                    matchedCandidate &&
                        ((matchedCandidate.AssigneePersonIDs ?? []).some((id) => UUIDsEqual(id, callerPersonId)) ||
                            (matchedCandidate.CreatedByPersonID && UUIDsEqual(matchedCandidate.CreatedByPersonID, callerPersonId))),
                );
                if (!isCallerTask) {
                    skippedTeammateIds.push(p.id);
                    continue;
                }
                linkMatches.push({
                    ProposalID: p.id,
                    ExistingTaskID: p.matchedExistingTaskId,
                });
            } else {
                ownNewIds.push(p.id);
            }
        }

        const autoCreatedTaskIDs: string[] = [];
        const autoLinkedTaskIDs: string[] = [];

        if (ownNewIds.length > 0 || linkMatches.length > 0) {
            const acceptRes = await this.AcceptTaskProposals(
                {
                    ProposalBatchID: batchId,
                    Decision: 'Approve',
                    ProposalIDs: ownNewIds,
                    LinkExistingMatches: linkMatches,
                    ResponseSource: 'API',
                },
                contextUser,
            );
            for (const t of acceptRes.AcceptedTasks) {
                autoCreatedTaskIDs.push(t.TaskID);
            }
            for (const l of acceptRes.LinkedTasks) {
                autoLinkedTaskIDs.push(l.ExistingTaskID);
            }
        }

        let updatedBatch = batch;
        const refreshed = await this.provider.GetEntityObject<MJAIAgentRequestEntity>(
            AI_AGENT_REQUESTS_ENTITY,
            contextUser,
        );
        if (await refreshed.Load(batchId)) {
            const parsedRefreshed = parseMessageTaskProposalBatch(refreshed.Comments);
            if (parsedRefreshed) {
                updatedBatch =
                    autoCreatedTaskIDs.length > 0 || autoLinkedTaskIDs.length > 0
                        ? { ...parsedRefreshed, autoCreated: true }
                        : parsedRefreshed;
                if (updatedBatch.autoCreated && !parsedRefreshed.autoCreated) {
                    refreshed.Comments = serializeMessageTaskProposalBatch(updatedBatch);
                    if (!(await refreshed.Save())) {
                        LogError(
                            `MessageTaskProposalService: failed to persist autoCreated marker on batch '${batchId}': ${entityFailure(refreshed)}`,
                        );
                    }
                }
            }
        }

        return {
            AutoCreatedTaskIDs: autoCreatedTaskIDs,
            AutoLinkedTaskIDs: autoLinkedTaskIDs,
            SkippedTeammateProposalIDs: skippedTeammateIds,
            UpdatedBatch: updatedBatch,
        };
    }

    private async resolveAutoCreatePolicy(
        agentId: string,
        explicitPolicy: MJAIAgentUserPolicyEntity | null | undefined,
        contextUser: UserInfo,
    ): Promise<MJAIAgentUserPolicyEntity | null> {
        if (explicitPolicy !== undefined) {
            return explicitPolicy;
        }
        const engine = AgentUserPolicyEngine.Instance;
        if (!engine || typeof engine.ResolvePolicyForAgentAndUser !== 'function') {
            return null;
        }
        const cached =
            typeof engine.GetCachedPolicy === 'function'
                ? engine.GetCachedPolicy(agentId, contextUser.ID, this.provider)
                : null;
        if (cached) return cached;
        const lookup = await engine.ResolvePolicyForAgentAndUser(
            agentId,
            contextUser.ID,
            contextUser,
            { provider: this.provider },
        );
        if (lookup.status === 'error') {
            throw new ProposalActionError(
                'POLICY_DENIED',
                `Could not verify AutoApplyOwnTaskSuggestions policy: ${lookup.errorMessage}`,
            );
        }
        return lookup.policy ?? null;
    }

    /**
     * H-1: Reloads the latest request record, merges ONLY the claim for `proposalId` onto the fresh
     * proposal list (preserving concurrent updates to other proposals), and saves.
     */
    private async reloadMergeAndSaveClaim(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        proposalId: string,
        claimToken: string,
        contextUser: UserInfo,
    ): Promise<
        | { Saved: true; Proposals: MessageTaskProposal[]; Comments: string; UpdatedAtMs: number }
        | { Saved: false; ErrorCode: string; ErrorMessage: string }
    > {
        const target = await this.loadFreshRequestEntity(fallbackEntity, batchId, contextUser);
        const freshBatch = parseMessageTaskProposalBatch(target.Comments);
        if (!freshBatch) {
            return {
                Saved: false,
                ErrorCode: 'CONFLICT',
                ErrorMessage: `Proposal batch '${batchId}' could not be reloaded for claim.`,
            };
        }
        const freshItem = freshBatch.proposals.find((p) => p.id.toLowerCase() === proposalId.toLowerCase());
        if (!freshItem) {
            return {
                Saved: false,
                ErrorCode: 'NOT_FOUND',
                ErrorMessage: `Proposal '${proposalId}' was not found in batch '${batchId}'.`,
            };
        }
        if (freshItem.status === 'Dismissed') {
            return {
                Saved: false,
                ErrorCode: 'CONFLICT',
                ErrorMessage: `Proposal '${freshItem.title}' was concurrently dismissed.`,
            };
        }
        if (freshItem.status === 'Accepted') {
            if (isFinalizedProposedTaskId(freshItem.taskId)) {
                return {
                    Saved: false,
                    ErrorCode: 'CONFLICT',
                    ErrorMessage: `Proposal '${freshItem.title}' was concurrently finalized as task ${freshItem.taskId}.`,
                };
            }
            if (isActiveProposedTaskClaim(freshItem.taskId, this.nowProvider().getTime())) {
                return {
                    Saved: false,
                    ErrorCode: 'IN_PROGRESS',
                    ErrorMessage: `Proposal '${freshItem.title}' is currently being accepted by another request.`,
                };
            }
        }

        const claimedProposals = markMessageProposalAccepted(freshBatch.proposals, proposalId, claimToken);
        // Once MJ: AI Agent Requests has left Requested status (e.g., 1-click Approve card save),
        // MJ Core's ValidateBoundApprovalIntegrity freezes Comments/Status/ResponseData. Skip mutating
        // Comments here; DB-backed TaskActivity ClientRequestKey enforces task creation idempotency.
        if (target.Status !== 'Requested') {
            return {
                Saved: true,
                Proposals: claimedProposals,
                Comments: target.Comments ?? '',
                UpdatedAtMs: updatedAtTimestamp(target),
            };
        }
        const serialized = serializeMessageTaskProposalBatch({
            ...freshBatch,
            proposals: claimedProposals,
        });
        target.Comments = serialized;
        if (!(await target.Save())) {
            return {
                Saved: false,
                ErrorCode: 'ERROR',
                ErrorMessage: `Failed to claim task proposal '${proposalId}': ${entityFailure(target)}`,
            };
        }
        fallbackEntity.Comments = serialized;
        return {
            Saved: true,
            Proposals: claimedProposals,
            Comments: serialized,
            UpdatedAtMs: updatedAtTimestamp(target),
        };
    }

    /**
     * H-1: Reloads the latest request record, applies `mutateProposals` to the fresh proposal list
     * (preserving concurrent edits to unrelated proposals), recomputes request lifecycle status &
     * form, and persists.
     *
     * When `target.Status !== 'Requested'` (post-commit resolution of a native 1-click approval card),
     * MJ Core's `ValidateBoundApprovalIntegrity` freezes `Comments`, `Status`, and `ResponseData`.
     * In that state, we persist the structured outcome solely to `target.Response` without mutating
     * frozen fields.
     */
    private async reloadMergeAndSaveBatch(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        mutateProposals: (freshProposals: readonly MessageTaskProposal[]) => MessageTaskProposal[],
        responseSource: 'API' | 'Conversation' | 'Dashboard',
        acceptedTasks: readonly AcceptedProposalTaskSummary[],
        linkedTasks: readonly LinkedProposalTaskSummary[],
        dismissedIdsOut: readonly string[],
        contextUser: UserInfo,
        inMemoryProposals?: readonly MessageTaskProposal[],
    ): Promise<{ Batch: MessageTaskProposalBatch; Comments: string; UpdatedAtMs: number }> {
        const target = await this.loadFreshRequestEntity(fallbackEntity, batchId, contextUser);
        const freshBatch = parseMessageTaskProposalBatch(target.Comments);
        if (!freshBatch) {
            throw new ProposalActionError(
                'CONFLICT',
                `Proposal batch '${batchId}' could not be reloaded for finalization.`,
            );
        }

        const frozenAfterDecision = target.Status !== 'Requested';
        const baseProposals = frozenAfterDecision && inMemoryProposals ? inMemoryProposals : freshBatch.proposals;
        const mergedProposals = mutateProposals(baseProposals);
        const updatedBatch: MessageTaskProposalBatch = {
            ...freshBatch,
            proposals: mergedProposals,
        };
        const now = this.nowProvider();
        const batchStatus = computeProposalBatchRequestStatus(mergedProposals);
        const remainingPendingCount = countRemainingActionableProposals(mergedProposals, now.getTime());
        const summary =
            `Accepted ${acceptedTasks.length} task(s), linked ${linkedTasks.length} existing task(s), ` +
            `dismissed ${dismissedIdsOut.length} proposal(s) (${remainingPendingCount} remaining pending).`;
        const outcomePayload = {
            AcceptedTasks: [...acceptedTasks],
            LinkedTasks: [...linkedTasks],
            DismissedProposalIDs: [...dismissedIdsOut],
            RemainingPendingCount: remainingPendingCount,
        };

        if (frozenAfterDecision) {
            // Only embed the final machine-readable outcome marker once no actionable proposals
            // remain so intermediate saves during multi-step dismiss+accept never prematurely mark
            // the batch complete or trigger early polling/re-entry suppression.
            const responseText =
                remainingPendingCount === 0
                    ? formatMessageProposalResolutionResponse(summary, outcomePayload)
                    : summary;
            target.Response = responseText;
            if (!(await target.Save())) {
                throw new ProposalActionError(
                    'ERROR',
                    `Failed to save updated task proposal batch '${target.ID}': ${entityFailure(target)}`,
                );
            }
            fallbackEntity.Response = responseText;
            return {
                Batch: updatedBatch,
                Comments: target.Comments ?? '',
                UpdatedAtMs: updatedAtTimestamp(target),
            };
        }

        const serialized = serializeMessageTaskProposalBatch(updatedBatch);
        target.Comments = serialized;
        target.Status = batchStatus;
        target.Response = summary;
        target.ResponseData = JSON.stringify(outcomePayload);
        target.RespondedAt = now;
        target.ResponseSource = responseSource;
        if (remainingPendingCount > 0) {
            target.ResponseSchema = JSON.stringify(
                buildMessageTaskProposalResponseForm(updatedBatch, target.ID, now.getTime()),
            );
        }

        if (!(await target.Save())) {
            throw new ProposalActionError(
                'ERROR',
                `Failed to save updated task proposal batch '${target.ID}': ${entityFailure(target)}`,
            );
        }

        // Sync fallbackEntity view for callers sharing an instance
        fallbackEntity.Comments = serialized;
        fallbackEntity.Status = batchStatus;
        fallbackEntity.Response = summary;
        fallbackEntity.ResponseData = target.ResponseData;
        fallbackEntity.RespondedAt = now;
        fallbackEntity.ResponseSource = responseSource;

        return {
            Batch: updatedBatch,
            Comments: serialized,
            UpdatedAtMs: updatedAtTimestamp(target),
        };
    }

    private async rollbackProposalClaimViaMerge(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        proposalId: string,
        fallbackComments: string | null,
        contextUser: UserInfo,
    ): Promise<void> {
        try {
            const target = await this.loadFreshRequestEntity(fallbackEntity, batchId, contextUser);
            if (target.Status !== 'Requested') return;
            const freshBatch = parseMessageTaskProposalBatch(target.Comments);
            if (freshBatch) {
                const reverted = freshBatch.proposals.map((p) =>
                    p.id.toLowerCase() === proposalId.toLowerCase() && !isFinalizedProposedTaskId(p.taskId)
                        ? { ...p, status: 'Pending' as const, taskId: null }
                        : p,
                );
                const serialized = serializeMessageTaskProposalBatch({ ...freshBatch, proposals: reverted });
                target.Comments = serialized;
                fallbackEntity.Comments = serialized;
            } else {
                target.Comments = fallbackComments;
                fallbackEntity.Comments = fallbackComments;
            }
            if (!(await target.Save())) {
                LogError(
                    `MessageTaskProposalService: failed to roll back claim for proposal '${proposalId}' on batch '${batchId}': ${entityFailure(target)}`,
                );
            }
        } catch (err) {
            LogError(
                `MessageTaskProposalService: error rolling back claim for proposal '${proposalId}' on batch '${batchId}': ${err instanceof Error ? err.message : String(err)}`,
            );
        }
    }

    private async markExpiredClaimViaMerge(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        proposalId: string,
        taskId: string,
        contextUser: UserInfo,
    ): Promise<void> {
        try {
            const target = await this.loadFreshRequestEntity(fallbackEntity, batchId, contextUser);
            if (target.Status !== 'Requested') return;
            const freshBatch = parseMessageTaskProposalBatch(target.Comments);
            if (!freshBatch) return;
            const marked = markMessageProposalAccepted(
                freshBatch.proposals,
                proposalId,
                `in-flight:0:${taskId}`,
            );
            const serialized = serializeMessageTaskProposalBatch({ ...freshBatch, proposals: marked });
            target.Comments = serialized;
            fallbackEntity.Comments = serialized;
            if (!(await target.Save())) {
                LogError(
                    `MessageTaskProposalService: failed to persist expired claim marker for proposal '${proposalId}' on batch '${batchId}': ${entityFailure(target)}`,
                );
            }
        } catch (err) {
            LogError(
                `MessageTaskProposalService: error persisting expired claim marker for proposal '${proposalId}' on batch '${batchId}': ${err instanceof Error ? err.message : String(err)}`,
            );
        }
    }

    private async loadFreshRequestEntity(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        contextUser: UserInfo,
    ): Promise<MJAIAgentRequestEntity> {
        const fresh = await this.provider.GetEntityObject<MJAIAgentRequestEntity>(
            AI_AGENT_REQUESTS_ENTITY,
            contextUser,
        );
        if (await fresh.Load(batchId)) {
            return fresh;
        }
        return fallbackEntity;
    }

    private async assertNoConcurrentModification(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        expectedComments: string,
        expectedUpdatedAtMs: number,
        contextUser: UserInfo,
    ): Promise<void> {
        const fresh = await this.provider.GetEntityObject<MJAIAgentRequestEntity>(
            AI_AGENT_REQUESTS_ENTITY,
            contextUser,
        );
        if (fresh === fallbackEntity) return;
        if (!(await fresh.Load(batchId))) {
            throw new ProposalActionError('NOT_FOUND', `Task proposal batch '${batchId}' was not found.`);
        }
        const freshComments = fresh.Comments ?? '';
        const freshUpdatedMs = updatedAtTimestamp(fresh);
        if (
            freshComments !== expectedComments ||
            (expectedUpdatedAtMs > 0 && freshUpdatedMs > 0 && freshUpdatedMs !== expectedUpdatedAtMs)
        ) {
            throw new ProposalActionError(
                'CONFLICT',
                `Proposal batch '${batchId}' was modified concurrently; reload and retry.`,
            );
        }
    }

    private async checkProposalBeforeClaim(
        fallbackEntity: MJAIAgentRequestEntity,
        batchId: string,
        proposalId: string,
        expectedComments: string,
        expectedUpdatedAtMs: number,
        contextUser: UserInfo,
    ): Promise<
        | { Status: 'OK' }
        | {
              Status: 'ALREADY_FINALIZED';
              TaskID: string;
              FreshBatch: MessageTaskProposalBatch;
              FreshComments: string;
              FreshUpdatedAtMs: number;
          }
        | { Status: 'IN_PROGRESS' }
        | { Status: 'CONFLICT' }
    > {
        const fresh = await this.provider.GetEntityObject<MJAIAgentRequestEntity>(
            AI_AGENT_REQUESTS_ENTITY,
            contextUser,
        );
        if (fresh === fallbackEntity) {
            return { Status: 'OK' };
        }
        if (!(await fresh.Load(batchId))) {
            return { Status: 'CONFLICT' };
        }
        const freshComments = fresh.Comments ?? '';
        const freshUpdatedMs = updatedAtTimestamp(fresh);
        const commentsChanged = freshComments !== expectedComments;
        const timestampChanged =
            expectedUpdatedAtMs > 0 && freshUpdatedMs > 0 && freshUpdatedMs !== expectedUpdatedAtMs;

        if (!commentsChanged && !timestampChanged) {
            return { Status: 'OK' };
        }

        const freshBatch = parseMessageTaskProposalBatch(freshComments);
        const freshProposal = freshBatch?.proposals.find(
            (p) => p.id.toLowerCase() === proposalId.toLowerCase(),
        );
        if (freshBatch && freshProposal?.status === 'Accepted') {
            if (isFinalizedProposedTaskId(freshProposal.taskId)) {
                return {
                    Status: 'ALREADY_FINALIZED',
                    TaskID: freshProposal.taskId!,
                    FreshBatch: freshBatch,
                    FreshComments: freshComments,
                    FreshUpdatedAtMs: freshUpdatedMs,
                };
            }
            if (isActiveProposedTaskClaim(freshProposal.taskId, this.nowProvider().getTime())) {
                return { Status: 'IN_PROGRESS' };
            }
        }
        return { Status: 'CONFLICT' };
    }

    private async verifyCallerCanReadTasks(
        taskIds: readonly string[],
        label: string,
        contextUser: UserInfo,
    ): Promise<void> {
        if (taskIds.length === 0) return;
        const rv = RunView.FromMetadataProvider(this.provider);
        const readableRes = await rv.RunView<{ ID: string }>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `ID IN (${taskIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`,
                Fields: ['ID'],
                MaxRows: taskIds.length,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (!readableRes.Success) {
            throw new ProposalActionError(
                'PERMISSION_DENIED',
                readableRes.ErrorMessage || `Could not verify read access on ${label.toLowerCase()}(s).`,
            );
        }
        const readableIds = new Set((readableRes.Results ?? []).map((r) => NormalizeUUID(r.ID)));
        for (const targetTaskId of taskIds) {
            if (!readableIds.has(NormalizeUUID(targetTaskId))) {
                throw new ProposalActionError(
                    'PERMISSION_DENIED',
                    `${label} '${targetTaskId}' was not found or is not accessible to the calling user.`,
                );
            }
        }
    }

    private async verifyCategoriesExist(
        categoryIds: readonly string[],
        contextUser: UserInfo,
    ): Promise<void> {
        if (categoryIds.length === 0) return;
        try {
            await TasksEngineBase.Instance.Config(false, contextUser, this.provider);
        } catch {
            // Fall through to RunView check if engine is unavailable
        }
        const cachedCategories = TasksEngineBase.Instance.TaskCategories;
        if (cachedCategories.length > 0) {
            for (const catId of categoryIds) {
                if (!TasksEngineBase.Instance.CategoryById(catId)) {
                    throw new ProposalActionError('NOT_FOUND', `Task category '${catId}' was not found.`);
                }
            }
            return;
        }
        const rv = RunView.FromMetadataProvider(this.provider);
        const res = await rv.RunView<{ ID: string }>(
            {
                EntityName: 'MJ_BizApps_Tasks: Task Categories',
                ExtraFilter: `ID IN (${categoryIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`,
                Fields: ['ID'],
                MaxRows: categoryIds.length,
                ResultType: 'simple',
            },
            contextUser,
        );
        const foundIds = new Set((res.Success ? (res.Results ?? []) : []).map((r) => NormalizeUUID(r.ID)));
        for (const catId of categoryIds) {
            if (!foundIds.has(NormalizeUUID(catId))) {
                throw new ProposalActionError('NOT_FOUND', `Task category '${catId}' was not found.`);
            }
        }
    }

    /**
     * Medium-3 (Rule 3): Resolves ONLY the distinct person identifiers referenced by a batch in a
     * single batched `rv.RunViews([...])` call (no full-directory scan or silent row-cap truncation,
     * and preserves lookup of explicit inactive `assigneePersonId` UUIDs).
     */
    private async batchResolvePeopleForProposals(
        inputs: ReadonlyArray<{ personID?: string | null; email?: string | null; name?: string | null }>,
        contextUser: UserInfo,
    ): Promise<Map<string, PersonLookupResult>> {
        const cache = new Map<string, PersonLookupResult>();
        const distinctIds = new Set<string>();
        const distinctEmails = new Set<string>();
        const distinctNames = new Map<string, string>();

        for (const item of inputs) {
            if (item.personID && IsValidUUID(item.personID)) {
                distinctIds.add(item.personID.trim());
            } else if (item.email && item.email.trim()) {
                distinctEmails.add(item.email.trim().toLowerCase());
            } else if (item.name && item.name.trim()) {
                const trimmed = item.name.trim();
                distinctNames.set(trimmed.toLowerCase(), trimmed);
            }
        }

        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const queries: RunViewParams[] = [];
        const queryKinds: Array<{ kind: 'ids' | 'emails' | 'name'; nameValue?: string }> = [];

        if (distinctIds.size > 0) {
            const inIds = Array.from(distinctIds)
                .map((id) => `'${EscapeSQLString(id)}'`)
                .join(', ');
            queries.push({
                EntityName: PEOPLE_ENTITY_NAME,
                ExtraFilter: `ID IN (${inIds})`,
                Fields: ['ID', 'FirstName', 'LastName', 'PreferredName', 'Email', 'LinkedUserID', 'Status'],
                MaxRows: distinctIds.size,
                ResultType: 'simple',
            });
            queryKinds.push({ kind: 'ids' });
        }

        if (distinctEmails.size > 0) {
            const inEmails = Array.from(distinctEmails)
                .map((email) => `'${EscapeSQLString(email)}'`)
                .join(', ');
            queries.push({
                EntityName: PEOPLE_ENTITY_NAME,
                ExtraFilter: `LOWER(Email) IN (${inEmails}) AND Status = 'Active'`,
                Fields: ['ID', 'FirstName', 'LastName', 'PreferredName', 'Email', 'LinkedUserID', 'Status'],
                MaxRows: Math.max(distinctEmails.size * 2, limits.ResourceGuards.CandidateLookupMaxRows),
                ResultType: 'simple',
            });
            queryKinds.push({ kind: 'emails' });
        }

        for (const nameVal of distinctNames.values()) {
            const tokens = nameVal.split(/\s+/).filter(Boolean);
            let filter: string;
            if (tokens.length >= 2) {
                const firstClause = BuildLikeClause('FirstName', tokens[0], {
                    matchMode: 'startsWith',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                const lastClause = BuildLikeClause('LastName', tokens[tokens.length - 1], {
                    matchMode: 'startsWith',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                const preferredClause = BuildLikeClause('PreferredName', tokens[0], {
                    matchMode: 'startsWith',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                filter = `Status = 'Active' AND ((${firstClause} AND ${lastClause}) OR (${preferredClause} AND ${lastClause}))`;
            } else {
                const firstClause = BuildLikeClause('FirstName', nameVal, {
                    matchMode: 'contains',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                const lastClause = BuildLikeClause('LastName', nameVal, {
                    matchMode: 'contains',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                const preferredClause = BuildLikeClause('PreferredName', nameVal, {
                    matchMode: 'contains',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                const emailClause = BuildLikeClause('Email', nameVal, {
                    matchMode: 'contains',
                    caseInsensitive: true,
                    provider: this.provider,
                });
                filter = `Status = 'Active' AND (${firstClause} OR ${lastClause} OR ${preferredClause} OR ${emailClause})`;
            }
            queries.push({
                EntityName: PEOPLE_ENTITY_NAME,
                ExtraFilter: filter,
                Fields: ['ID', 'FirstName', 'LastName', 'PreferredName', 'Email', 'LinkedUserID', 'Status'],
                MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                ResultType: 'simple',
            });
            queryKinds.push({ kind: 'name', nameValue: nameVal });
        }

        if (queries.length === 0) return cache;

        const rv = RunView.FromMetadataProvider(this.provider);
        const batchResults = await rv.RunViews<CachedDirectoryPersonRow>(queries, contextUser);

        const idRows: CachedDirectoryPersonRow[] = [];
        const emailRows: CachedDirectoryPersonRow[] = [];
        const nameRowsByLower = new Map<string, CachedDirectoryPersonRow[]>();

        for (let i = 0; i < queryKinds.length; i += 1) {
            const meta = queryKinds[i];
            const res = batchResults[i];
            const rows = res?.Success ? (res.Results ?? []) : [];
            if (meta.kind === 'ids') {
                idRows.push(...rows);
            } else if (meta.kind === 'emails') {
                emailRows.push(...rows);
            } else if (meta.kind === 'name' && meta.nameValue) {
                nameRowsByLower.set(meta.nameValue.toLowerCase(), rows);
            }
        }

        for (const item of inputs) {
            const key = `${item.personID?.trim().toLowerCase() ?? ''}|${item.email?.trim().toLowerCase() ?? ''}|${item.name?.trim().toLowerCase() ?? ''}`;
            if (cache.has(key)) continue;
            if (item.personID) {
                cache.set(key, resolvePersonFromCachedList({ personID: item.personID }, idRows));
            } else if (item.email) {
                cache.set(key, resolvePersonFromCachedList({ email: item.email }, emailRows));
            } else if (item.name) {
                const candidateRows = nameRowsByLower.get(item.name.trim().toLowerCase()) ?? [];
                cache.set(key, resolvePersonFromCachedList({ name: item.name }, candidateRows));
            }
        }

        return cache;
    }

    private async resolvePersonCached(
        input: { personID?: string | null; email?: string | null; name?: string | null },
        cache: Map<string, PersonLookupResult>,
        contextUser: UserInfo,
    ): Promise<PersonLookupResult> {
        const key = `${input.personID?.trim().toLowerCase() ?? ''}|${input.email?.trim().toLowerCase() ?? ''}|${input.name?.trim().toLowerCase() ?? ''}`;
        const hit = cache.get(key);
        if (hit) return hit;
        const result = await resolvePersonByIdentifier(input, contextUser, this.provider);
        cache.set(key, result);
        return result;
    }

    private async resolveOrganizationCached(
        input: { organizationID?: string | null; organizationName?: string | null },
        cache: Map<string, OrganizationLookupResult>,
        contextUser: UserInfo,
    ): Promise<OrganizationLookupResult> {
        const key = `${input.organizationID?.trim().toLowerCase() ?? ''}|${input.organizationName?.trim().toLowerCase() ?? ''}`;
        const hit = cache.get(key);
        if (hit) return hit;
        const result = await resolveOrganizationByIdentifier(input, contextUser, this.provider);
        cache.set(key, result);
        return result;
    }

    private splitBatchProposalsForResponse(batch: MessageTaskProposalBatch): {
        ProposedNewTasks: DeduplicatedNewCommitment[];
        MatchedExistingTasks: DeduplicatedMatchedCommitment[];
    } {
        const proposedNew: DeduplicatedNewCommitment[] = [];
        const matchedExisting: DeduplicatedMatchedCommitment[] = [];
        for (const p of batch.proposals) {
            if (p.matchedExistingTaskId && p.matchedExistingTaskName) {
                const existingMatch = p.nearMatches.find((m) => UUIDsEqual(m.TaskID, p.matchedExistingTaskId!));
                matchedExisting.push({
                    ProposalID: p.id,
                    ProposalTitle: p.title,
                    AssigneePersonID: p.assigneePersonId,
                    AssigneeName: p.assigneeName,
                    DueAt: p.dueAt,
                    MatchedTask: existingMatch ?? {
                        TaskID: p.matchedExistingTaskId,
                        Name: p.matchedExistingTaskName,
                        Status: 'Open',
                        Priority: null,
                        DueAt: null,
                        Score: p.matchedExistingScore ?? batch.duplicateThreshold,
                        LexicalScore: p.matchedExistingScore ?? batch.duplicateThreshold,
                        SemanticScore: 0,
                        MatchReason: 'stored duplicate match',
                    },
                });
            } else {
                proposedNew.push({
                    ProposalID: p.id,
                    Title: p.title,
                    Description: p.description,
                    AssigneePersonID: p.assigneePersonId,
                    AssigneeName: p.assigneeName,
                    DueAt: p.dueAt,
                    AgendaItemID: null,
                    NearMatches: p.nearMatches,
                });
            }
        }
        return { ProposedNewTasks: proposedNew, MatchedExistingTasks: matchedExisting };
    }

    /**
     * M-6: SQL-filtered staging idempotency lookup using JSON-escaped `clientRequestKey` inside
     * `BuildLikeClause` scoped strictly to `RequestForUserID = contextUser.ID`.
     */
    private async findExistingProposalBatch(
        clientRequestKey: string,
        contextUser: UserInfo,
    ): Promise<{ RequestID: string; RequestStatus: MJAIAgentRequestEntity['Status']; Batch: MessageTaskProposalBatch } | null> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const keyFragment = `"clientRequestKey":${JSON.stringify(clientRequestKey.trim())}`;
        const likeClause = BuildLikeClause('Comments', keyFragment, {
            matchMode: 'contains',
            caseInsensitive: true,
            provider: this.provider,
        });
        const res = await rv.RunView<RawAgentRequestRow>(
            {
                EntityName: AI_AGENT_REQUESTS_ENTITY,
                ExtraFilter:
                    `RequestForUserID = '${EscapeSQLString(contextUser.ID)}' ` +
                    `AND Status NOT IN ('Canceled', 'Expired') ` +
                    `AND ${likeClause}`,
                Fields: ['ID', 'Status', 'Comments', 'ResponseSchema', 'ExpiresAt'],
                OrderBy: '__mj_CreatedAt DESC',
                MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (!res.Success) return null;
        const needle = clientRequestKey.trim().toLowerCase();
        const nowMs = this.nowProvider().getTime();
        for (const row of res.Results ?? []) {
            if (row.ExpiresAt) {
                const expMs = new Date(row.ExpiresAt).getTime();
                if (Number.isFinite(expMs) && expMs < nowMs) continue;
            }
            const parsed = parseMessageTaskProposalBatch(row.Comments);
            if (!parsed?.clientRequestKey) continue;
            if (parsed.clientRequestKey.trim().toLowerCase() === needle) {
                return { RequestID: row.ID, RequestStatus: row.Status, Batch: parsed };
            }
        }
        return null;
    }

    /**
     * M9: Deterministic agent resolution — verifies explicit Context AgentID exists,
     * otherwise looks up exact `Name = 'Chief of Staff'`. Never selects an arbitrary active agent.
     */
    private async resolveProposalAgentId(
        explicitAgentId: string | null,
        contextUser: UserInfo,
    ): Promise<string> {
        const singleRowMax = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;
        const rv = RunView.FromMetadataProvider(this.provider);

        if (explicitAgentId && IsValidUUID(explicitAgentId)) {
            const verifyRes = await rv.RunView<{ ID: string }>(
                {
                    EntityName: AI_AGENTS_ENTITY,
                    ExtraFilter: `ID = '${EscapeSQLString(explicitAgentId)}'`,
                    Fields: ['ID'],
                    MaxRows: singleRowMax,
                    ResultType: 'simple',
                },
                contextUser,
            );
            const verifiedId = verifyRes.Success ? verifyRes.Results?.[0]?.ID : undefined;
            if (verifiedId && IsValidUUID(verifiedId)) return verifiedId;
        }

        const cosRes = await rv.RunView<{ ID: string }>(
            {
                EntityName: AI_AGENTS_ENTITY,
                ExtraFilter: `Name = 'Chief of Staff'`,
                Fields: ['ID'],
                OrderBy: 'Name ASC',
                MaxRows: singleRowMax,
                ResultType: 'simple',
            },
            contextUser,
        );
        const cosId = cosRes.Success ? cosRes.Results?.[0]?.ID : undefined;
        if (cosId && IsValidUUID(cosId)) return cosId;

        throw new ProposalActionError(
            'NOT_FOUND',
            "No matching AI Agent record (explicit AgentID or 'Chief of Staff') was found to stage task proposals.",
        );
    }

    /**
     * M9: Deterministic RequestType resolution with strict priority `Approval > Confirmation > Information`.
     */
    private async resolveApprovalRequestTypeId(contextUser: UserInfo): Promise<string | null> {
        const entityId = findEntityIDByName(AI_AGENT_REQUEST_TYPES_ENTITY, this.provider);
        if (!entityId) return null;
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const res = await rv.RunView<{ ID: string; Name: string }>(
            {
                EntityName: AI_AGENT_REQUEST_TYPES_ENTITY,
                ExtraFilter: `Name IN ('Approval', 'Confirmation', 'Information')`,
                Fields: ['ID', 'Name'],
                OrderBy: 'Name ASC',
                MaxRows: limits.ResourceGuards.CandidateLookupMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const rows = res.Success ? (res.Results ?? []) : [];
        for (const preferred of REQUEST_TYPE_PRECEDENCE) {
            const match = rows.find((r) => r.Name.trim().toLowerCase() === preferred);
            if (match?.ID) return match.ID;
        }
        return null;
    }

    /**
     * M7 (Rule 3) + L-4: Loads recent open/updated tasks (with parenthesized OR filter) and batches
     * all `Task Assignments` chunk queries into a single `rv.RunViews([...])` request.
     */
    private async loadRecentTaskCandidates(
        windowDays: number,
        contextUser: UserInfo,
    ): Promise<CandidateTaskWithOwner[]> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const cutoff = new Date(this.nowProvider().getTime() - windowDays * MS_PER_DAY).toISOString();
        const tasksRes = await rv.RunView<RawCandidateTaskRow>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `(Status IN ('Open', 'InProgress', 'Blocked') OR __mj_UpdatedAt >= '${EscapeSQLString(cutoff)}')`,
                Fields: ['ID', 'Name', 'Description', 'Status', 'Priority', 'DueAt', 'CreatedByPersonID', '__mj_UpdatedAt'],
                OrderBy: '__mj_UpdatedAt DESC',
                MaxRows: limits.ResourceGuards.BriefingTasksMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const rows = tasksRes.Success ? (tasksRes.Results ?? []) : [];
        if (rows.length === 0) return [];

        const validIds = rows.map((r) => r.ID).filter((id) => IsValidUUID(id));
        const assigneesByTask = new Map<string, string[]>();
        const chunkSize = limits.ResourceGuards.SqlInClauseChunkSize;
        const assignmentQueries: RunViewParams[] = [];

        for (let i = 0; i < validIds.length; i += chunkSize) {
            const chunk = validIds.slice(i, i + chunkSize);
            const inList = chunk.map((id) => `'${EscapeSQLString(id)}'`).join(', ');
            assignmentQueries.push({
                EntityName: TASK_ASSIGNMENTS_ENTITY,
                ExtraFilter: `TaskID IN (${inList})`,
                Fields: ['TaskID', 'AssigneeRecordID'],
                ResultType: 'simple',
                MaxRows: limits.ResourceGuards.LargeTreeQueryMaxRows,
            });
        }

        if (assignmentQueries.length > 0) {
            const batchResults = await rv.RunViews<RawCandidateAssignmentRow>(assignmentQueries, contextUser);
            for (const assignRes of batchResults) {
                for (const row of assignRes.Success ? (assignRes.Results ?? []) : []) {
                    const key = row.TaskID.toLowerCase();
                    const list = assigneesByTask.get(key) ?? [];
                    list.push(row.AssigneeRecordID);
                    assigneesByTask.set(key, list);
                }
            }
        }

        return rows.map((r) => ({
            ID: r.ID,
            Name: r.Name,
            Description: r.Description ?? null,
            Status: r.Status,
            Priority: r.Priority ?? null,
            DueAt: toIsoOrNull(r.DueAt),
            UpdatedAt: toIsoOrNull(r.__mj_UpdatedAt),
            CreatedByPersonID: r.CreatedByPersonID ?? null,
            AssigneePersonIDs: assigneesByTask.get(r.ID.toLowerCase()) ?? [],
        }));
    }

    /**
     * M8: Uses `this.provider.SearchEntity` when available rather than global `new Metadata()`.
     */
    private async trySemanticTaskSearch(
        searchText: string,
        topK: number,
        contextUser: UserInfo,
    ): Promise<Map<string, number>> {
        const scores = new Map<string, number>();
        const searchProvider = this.provider as SearchCapableProvider;
        if (typeof searchProvider.SearchEntity !== 'function') {
            return scores;
        }
        try {
            const results = await searchProvider.SearchEntity({
                entityName: TASKS_ENTITY,
                searchText,
                options: {
                    mode: 'hybrid',
                    topK,
                    contextUser,
                },
            });
            for (const item of results ?? []) {
                if (item.recordId) {
                    scores.set(item.recordId.toLowerCase(), item.score);
                }
            }
        } catch {
            // Vector index may not be provisioned — lexical similarity still applies cleanly.
        }
        return scores;
    }

    /**
     * M7 (Rule 1): Reads Task Types from `TasksEngineBase.Instance` cache first, falling back
     * to a scoped `RunView` only when the engine has not been populated.
     */
    private async loadAllTaskTypes(contextUser: UserInfo): Promise<TaskTypeLookupRow[]> {
        try {
            await TasksEngineBase.Instance.Config(false, contextUser, this.provider);
            const cached = TasksEngineBase.Instance.TaskTypes;
            if (cached.length > 0) {
                return cached.map((t) => ({
                    ID: t.ID,
                    Name: t.Name,
                    Code: t.Code,
                    IsApproval: t.IsApproval,
                    IsActive: t.IsActive,
                    ExtensionEntity: t.ExtensionEntity,
                }));
            }
        } catch {
            // Fallback when running under minimal provider configurations
        }
        const rv = RunView.FromMetadataProvider(this.provider);
        const res = await rv.RunView<TaskTypeLookupRow>(
            {
                EntityName: TASK_TYPES_ENTITY,
                Fields: ['ID', 'Name', 'Code', 'IsApproval', 'IsActive', 'ExtensionEntity'],
                ResultType: 'simple',
                MaxRows: TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.WorkflowBatchMaxRows,
            },
            contextUser,
        );
        return res.Success ? (res.Results ?? []) : [];
    }

    private resolveTaskType(
        requestedTypeName: string | null | undefined,
        allTypes: readonly TaskTypeLookupRow[],
        creatableTypes: readonly TaskTypeLookupRow[],
    ): TaskTypeLookupRow {
        if (requestedTypeName && requestedTypeName.trim()) {
            const needle = requestedTypeName.trim().toLowerCase();
            const matched = allTypes.find(
                (t) =>
                    t.Code.toLowerCase() === needle ||
                    t.Name.toLowerCase() === needle ||
                    (IsValidUUID(requestedTypeName) && UUIDsEqual(t.ID, requestedTypeName)),
            );
            if (!matched) {
                throw new ProposalActionError('NOT_FOUND', `TaskType '${requestedTypeName}' was not found.`);
            }
            if (!IsGenericCreatableTaskType(matched)) {
                throw new ProposalActionError(
                    'VALIDATION_ERROR',
                    `TaskType '${matched.Name}' (${matched.Code}) is inactive or managed outside generic task creation and cannot be used.`,
                );
            }
            return matched;
        }

        const defaultType =
            creatableTypes.find((t) => t.Code.toUpperCase() === 'ACTION_ITEM') ??
            creatableTypes.find((t) => t.Code.toUpperCase() === 'GENERAL') ??
            creatableTypes.find((t) => t.Name.toLowerCase() === 'general') ??
            creatableTypes[0];
        if (!defaultType) {
            throw new ProposalActionError(
                'VALIDATION_ERROR',
                'No active creatable Task Types are installed to create a task.',
            );
        }
        return defaultType;
    }

    private async findExistingTaskIdsByClientRequestKeys(
        clientRequestKeys: readonly string[],
        callerPersonID: string,
        contextUser: UserInfo,
    ): Promise<Map<string, string>> {
        const out = new Map<string, string>();
        if (clientRequestKeys.length === 0) return out;
        const rv = RunView.FromMetadataProvider(this.provider);
        const markers = clientRequestKeys.map((k) => `${CLIENT_REQUEST_KEY_PREFIX}${k}`);
        const inList = markers.map((m) => `'${EscapeSQLString(m)}'`).join(', ');
        const actRes = await rv.RunView<{ TaskID: string; NewValue: string }>(
            {
                EntityName: TASK_ACTIVITIES_ENTITY,
                ExtraFilter:
                    `ActivityType = 'Created' ` +
                    `AND PersonID = '${EscapeSQLString(callerPersonID)}' ` +
                    `AND NewValue IN (${inList})`,
                Fields: ['TaskID', 'NewValue'],
                OrderBy: '__mj_CreatedAt DESC',
                MaxRows: markers.length,
                ResultType: 'simple',
            },
            contextUser,
        );
        for (const row of actRes.Success ? (actRes.Results ?? []) : []) {
            if (!row.TaskID || !IsValidUUID(row.TaskID) || !row.NewValue) continue;
            const rawKey = row.NewValue.startsWith(CLIENT_REQUEST_KEY_PREFIX)
                ? row.NewValue.slice(CLIENT_REQUEST_KEY_PREFIX.length)
                : row.NewValue;
            const normKey = rawKey.trim().toLowerCase();
            if (!out.has(normKey)) {
                out.set(normKey, row.TaskID);
            }
        }
        return out;
    }

    private async ensureClientRequestKeyActivity(
        taskId: string,
        callerPersonID: string,
        clientRequestKey: string,
        description: string,
        contextUser: UserInfo,
    ): Promise<void> {
        const existing = await this.findExistingTaskIdsByClientRequestKeys(
            [clientRequestKey],
            callerPersonID,
            contextUser,
        );
        if (existing.has(clientRequestKey.trim().toLowerCase())) return;

        const act = await this.provider.GetEntityObject<mjBizAppsTasksTaskActivityEntity>(
            TASK_ACTIVITIES_ENTITY,
            contextUser,
        );
        act.NewRecord();
        act.TaskID = taskId;
        act.PersonID = callerPersonID;
        act.ActivityType = 'Created';
        act.NewValue = `${CLIENT_REQUEST_KEY_PREFIX}${clientRequestKey}`;
        act.Description = description;
        if (!(await act.Save())) {
            throw new ProposalActionError(
                'ERROR',
                `Failed to record idempotency activity for task '${taskId}': ${entityFailure(act)}`,
            );
        }
    }

    private async ensurePersonAssignment(
        taskId: string,
        assigneePersonId: string,
        assignedByPersonId: string | null,
        contextUser: UserInfo,
    ): Promise<void> {
        const peopleEntityID = findEntityIDByName(PEOPLE_ENTITY_NAME, this.provider);
        if (!peopleEntityID) return;

        const singleRowMax = TasksLimitsResolver.Instance.GetCurrentLimits().ResourceGuards.DefaultLookupSingleRow;
        const rv = RunView.FromMetadataProvider(this.provider);
        const existingRes = await rv.RunView<{ ID: string }>(
            {
                EntityName: TASK_ASSIGNMENTS_ENTITY,
                ExtraFilter:
                    `TaskID = '${EscapeSQLString(taskId)}' ` +
                    `AND AssigneeEntityID = '${EscapeSQLString(peopleEntityID)}' ` +
                    `AND AssigneeRecordID = '${EscapeSQLString(assigneePersonId)}'`,
                Fields: ['ID'],
                MaxRows: singleRowMax,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (existingRes.Success && (existingRes.Results?.length ?? 0) > 0) {
            return;
        }

        const assignment = await this.provider.GetEntityObject<mjBizAppsTasksTaskAssignmentEntity>(
            TASK_ASSIGNMENTS_ENTITY,
            contextUser,
        );
        assignment.NewRecord();
        assignment.TaskID = taskId;
        assignment.AssigneeEntityID = peopleEntityID;
        assignment.AssigneeRecordID = assigneePersonId;
        assignment.AssignedByPersonID = assignedByPersonId;
        if (!(await assignment.Save())) {
            throw new ProposalActionError(
                'ERROR',
                `Failed to assign task '${taskId}': ${entityFailure(assignment)}`,
            );
        }
    }

    private async ensureSourceTaskLink(
        taskId: string,
        entityName: string,
        recordId: string,
        description: string,
        contextUser: UserInfo,
    ): Promise<void> {
        const entityId = findEntityIDByName(entityName, this.provider);
        if (!entityId) return;

        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const existingRes = await rv.RunView<{ ID: string }>(
            {
                EntityName: TASK_LINKS_ENTITY,
                ExtraFilter:
                    `TaskID = '${EscapeSQLString(taskId)}' ` +
                    `AND EntityID = '${EscapeSQLString(entityId)}' ` +
                    `AND RecordID = '${EscapeSQLString(recordId)}'`,
                Fields: ['ID'],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (existingRes.Success && (existingRes.Results?.length ?? 0) > 0) {
            return;
        }

        const maxDescChars = limits.Tuning.TaskLinkDescriptionMaxChars;
        const trimmedDesc =
            description.length > maxDescChars ? `${description.slice(0, maxDescChars - 3)}...` : description;

        const link = await this.provider.GetEntityObject<mjBizAppsTasksTaskLinkEntity>(
            TASK_LINKS_ENTITY,
            contextUser,
        );
        link.NewRecord();
        link.TaskID = taskId;
        link.EntityID = entityId;
        link.RecordID = recordId;
        link.Description = trimmedDesc;
        if (!(await link.Save())) {
            throw new ProposalActionError(
                'ERROR',
                `Failed to link task '${taskId}' to ${entityName} (${recordId}): ${entityFailure(link)}`,
            );
        }
    }

    private dedupeStrings(values: readonly string[]): string[] {
        const seen = new Set<string>();
        const out: string[] = [];
        for (const v of values) {
            const trimmed = v.trim();
            if (!trimmed) continue;
            const key = trimmed.toLowerCase();
            if (seen.has(key)) continue;
            seen.add(key);
            out.push(trimmed);
        }
        return out;
    }
}
