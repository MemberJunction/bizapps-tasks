import { Metadata } from '@memberjunction/core';
import type { ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import { BaseAction } from '@memberjunction/actions';
import { IsValidUUID, RegisterClass } from '@memberjunction/global';
import {
    parseMessageProposalOverrides,
    parseProposalFormResponseData,
} from '@mj-biz-apps/tasks-core';
import {
    MessageTaskProposalService,
    ProposalActionError,
    type LinkExistingProposalMatchInput,
    type ProposalBatchDecision,
} from '../tasks/MessageTaskProposalService.js';
import {
    AI_AGENT_REQUESTS_ENTITY,
    checkTypedPolicyGuard,
    failResult,
    getBooleanParam,
    getNumberParam,
    getStringListParam,
    getStringParam,
    setOutputParam,
    successResult,
    TASK_ACTIVITIES_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASK_LINKS_ENTITY,
    TASKS_ENTITY,
} from './action-helpers.js';

const REQUEST_CREATE_WRITE_FIELDS: readonly string[] = [
    'AgentID',
    'RequestedAt',
    'RequestForUserID',
    'Status',
    'Request',
    'RequestTypeID',
    'ExpiresAt',
    'ResponseSchema',
    'Comments',
    'Priority',
];

const REQUEST_UPDATE_WRITE_FIELDS: readonly string[] = [
    'Status',
    'Response',
    'ResponseData',
    'ResponseByUserID',
    'RespondedAt',
    'ResponseSource',
    'ResponseSchema',
    'Comments',
];

const TASK_CREATE_WRITE_FIELDS: readonly string[] = [
    'Name',
    'Description',
    'TypeID',
    'Status',
    'Priority',
    'Visibility',
    'PercentComplete',
    'DueAt',
    'CategoryID',
    'OrganizationID',
    'ParentID',
    'CreatedByPersonID',
];

function extractContextAgentId(actionContext: RunActionParams['Context']): string | null {
    if (!actionContext || typeof actionContext !== 'object') return null;
    const candidate = (actionContext as { AgentID?: string }).AgentID;
    if (typeof candidate !== 'string') return null;
    const trimmed = candidate.trim();
    return IsValidUUID(trimmed) ? trimmed : null;
}

function parseLinkExistingMatchesParam(raw: string | null): LinkExistingProposalMatchInput[] | 'INVALID' {
    if (!raw) return [];
    try {
        const parsed = JSON.parse(raw) as Array<{ ProposalID?: string; ExistingTaskID?: string }>;
        if (!Array.isArray(parsed)) return 'INVALID';
        const out: LinkExistingProposalMatchInput[] = [];
        for (const item of parsed) {
            if (
                typeof item !== 'object' ||
                item === null ||
                typeof item.ProposalID !== 'string' ||
                !item.ProposalID.trim() ||
                typeof item.ExistingTaskID !== 'string' ||
                !IsValidUUID(item.ExistingTaskID)
            ) {
                return 'INVALID';
            }
            out.push({
                ProposalID: item.ProposalID.trim(),
                ExistingTaskID: item.ExistingTaskID.trim(),
            });
        }
        return out;
    } catch {
        return 'INVALID';
    }
}

function normalizeDecision(raw: string | null): ProposalBatchDecision | null | 'UNSET' {
    if (!raw) return 'UNSET';
    const norm = raw.trim().toLowerCase();
    if (norm === 'approve' || norm === 'accept') return 'Approve';
    if (norm === 'dismiss' || norm === 'reject') return 'Dismiss';
    return null;
}

function normalizeResponseSource(raw: string | null): 'API' | 'Conversation' | 'Dashboard' | null {
    if (!raw) return 'Conversation';
    const norm = raw.trim().toLowerCase();
    if (norm === 'api') return 'API';
    if (norm === 'conversation') return 'Conversation';
    if (norm === 'dashboard') return 'Dashboard';
    return null;
}

async function checkTaskCreationSideEffectGuards(
    params: RunActionParams,
    includeLinks: boolean,
): Promise<ActionResultSimple | null> {
    const taskCreateGuard = await checkTypedPolicyGuard({
        params,
        entityName: TASKS_ENTITY,
        operation: 'Create',
        writeFields: TASK_CREATE_WRITE_FIELDS,
    });
    if (!taskCreateGuard.Allowed) return taskCreateGuard.Failure!;

    const activityGuard = await checkTypedPolicyGuard({
        params,
        entityName: TASK_ACTIVITIES_ENTITY,
        operation: 'Create',
        writeFields: ['TaskID', 'PersonID', 'ActivityType', 'NewValue', 'Description'],
    });
    if (!activityGuard.Allowed) return activityGuard.Failure!;

    const assignmentGuard = await checkTypedPolicyGuard({
        params,
        entityName: TASK_ASSIGNMENTS_ENTITY,
        operation: 'Create',
        writeFields: ['TaskID', 'AssigneeEntityID', 'AssigneeRecordID', 'AssignedByPersonID'],
    });
    if (!assignmentGuard.Allowed) return assignmentGuard.Failure!;

    if (includeLinks) {
        const linkGuard = await checkTypedPolicyGuard({
            params,
            entityName: TASK_LINKS_ENTITY,
            operation: 'Create',
            writeFields: ['TaskID', 'EntityID', 'RecordID', 'Description'],
        });
        if (!linkGuard.Allowed) return linkGuard.Failure!;
    }
    return null;
}

// =============================================================================
// 1. Propose Tasks From Message
// =============================================================================

/**
 * Stages email/chat-sourced task proposals into a user-scoped `MJ: AI Agent Requests` record
 * with a native 1-click Approve / Dismiss `AgentResponseForm`, 30-day duplicate checking
 * (`Find Similar Tasks` similarity engine), and `ClientRequestKey` idempotency.
 *
 * Mirrors `ProcessMeetingTranscriptAction`: defaults `AutoCreateTasks = false` so Chief of Staff
 * proposes tasks for confirmation rather than silently creating them unless explicitly opted in
 * via Agent User Policy (`AutoApplyOwnTaskSuggestions = true`).
 */
@RegisterClass(BaseAction, 'ProposeTasksFromMessageAction')
export class ProposeTasksFromMessageAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const autoCreateTasks = getBooleanParam(params, 'AutoCreateTasks', false);
        const evidenceEntityName = getStringParam(params, 'EvidenceEntityName');
        const evidenceRecordID = getStringParam(params, 'EvidenceRecordID');

        const tasksReadGuard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Read',
        });
        if (!tasksReadGuard.Allowed) return tasksReadGuard.Failure!;

        const requestCreateGuard = await checkTypedPolicyGuard({
            params,
            entityName: AI_AGENT_REQUESTS_ENTITY,
            operation: 'Create',
            writeFields: REQUEST_CREATE_WRITE_FIELDS,
        });
        if (!requestCreateGuard.Allowed) return requestCreateGuard.Failure!;

        if (autoCreateTasks) {
            const requestUpdateGuard = await checkTypedPolicyGuard({
                params,
                entityName: AI_AGENT_REQUESTS_ENTITY,
                operation: 'Update',
                writeFields: REQUEST_UPDATE_WRITE_FIELDS,
            });
            if (!requestUpdateGuard.Allowed) return requestUpdateGuard.Failure!;

            const taskSideEffectFailure = await checkTaskCreationSideEffectGuards(
                params,
                Boolean(evidenceEntityName && evidenceRecordID),
            );
            if (taskSideEffectFailure) return taskSideEffectFailure;
        }

        try {
            const service = new MessageTaskProposalService(Metadata.Provider);
            const result = await service.ProposeTasksFromMessage(
                {
                    SourceChannel: getStringParam(params, 'SourceChannel', 'Channel'),
                    MessageText: getStringParam(params, 'MessageText', 'Text'),
                    ProposedTasks: getStringParam(params, 'ProposedTasks', 'Proposals'),
                    SourceMessageID: getStringParam(params, 'SourceMessageID', 'MessageID'),
                    SourceThreadID: getStringParam(params, 'SourceThreadID', 'ThreadID'),
                    SourceSender: getStringParam(params, 'SourceSender', 'Sender'),
                    SourceSubject: getStringParam(params, 'SourceSubject', 'Subject'),
                    SourceURL: getStringParam(params, 'SourceURL'),
                    EvidenceEntityName: evidenceEntityName,
                    EvidenceRecordID: evidenceRecordID,
                    ClientRequestKey: getStringParam(params, 'ClientRequestKey'),
                    WindowDays: getNumberParam(params, 'WindowDays'),
                    DuplicateThreshold: getNumberParam(params, 'DuplicateThreshold'),
                    AutoCreateTasks: autoCreateTasks,
                    AgentID: extractContextAgentId(params.Context),
                },
                user,
            );

            setOutputParam(params, 'Status', result.Status);
            setOutputParam(params, 'ProposalBatchID', result.ProposalBatchID ?? '');
            setOutputParam(params, 'IdempotentHit', result.IdempotentHit);
            setOutputParam(
                params,
                'ResponseForm',
                result.ResponseForm ? JSON.stringify(result.ResponseForm) : '',
            );
            setOutputParam(params, 'Result', JSON.stringify(result));
            setOutputParam(params, 'Summary', result.Message);
            return successResult(result.Message, params);
        } catch (err) {
            if (err instanceof ProposalActionError) {
                if (err.ProposalBatchID) {
                    setOutputParam(params, 'ProposalBatchID', err.ProposalBatchID);
                }
                if (err.Candidates && err.Candidates.length > 0) {
                    setOutputParam(params, 'Candidates', JSON.stringify(err.Candidates));
                }
                return failResult(err.Code, err.message, params);
            }
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}

// =============================================================================
// 2. Accept Task Proposals
// =============================================================================

/**
 * Idempotently accepts, links to existing tasks, or dismisses staged task proposals created by
 * `ProposeTasksFromMessageAction`. Mirrors `AcceptMeetingCommitmentsAction`.
 */
@RegisterClass(BaseAction, 'AcceptTaskProposalsAction')
export class AcceptTaskProposalsAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const proposalBatchID = getStringParam(params, 'ProposalBatchID', 'RequestID');
        if (!proposalBatchID || !IsValidUUID(proposalBatchID)) {
            return failResult('VALIDATION_ERROR', 'A valid ProposalBatchID UUID is required.', params);
        }

        const rawDecision = normalizeDecision(getStringParam(params, 'Decision'));
        if (rawDecision === null) {
            return failResult(
                'VALIDATION_ERROR',
                "Invalid Decision. Expected 'Approve' or 'Dismiss'.",
                params,
            );
        }

        const responseData = getStringParam(params, 'ResponseData');
        let parsedFormDecision: ProposalBatchDecision | null = null;
        let formSelectedCount: number | null = null;
        if (responseData) {
            try {
                const parsed = parseProposalFormResponseData(responseData);
                parsedFormDecision = parsed?.decision ?? null;
                if (parsed?.hasExplicitSelection) {
                    formSelectedCount = parsed.selectedProposalIds.length;
                }
            } catch (err) {
                return failResult(
                    'VALIDATION_ERROR',
                    err instanceof Error ? err.message : String(err),
                    params,
                );
            }
        }

        const effectiveDecision: ProposalBatchDecision =
            rawDecision === 'UNSET' ? (parsedFormDecision ?? 'Approve') : rawDecision;

        const responseSource = normalizeResponseSource(getStringParam(params, 'ResponseSource'));
        if (!responseSource) {
            return failResult(
                'VALIDATION_ERROR',
                "Invalid ResponseSource. Expected 'API', 'Conversation', or 'Dashboard'.",
                params,
            );
        }

        const proposalIDs = getStringListParam(params, 'ProposalIDs');
        const dismissProposalIDs = getStringListParam(params, 'DismissProposalIDs');
        const hasExplicitDismissRemaining = params.Params.some(
            (p) => p.Name.toLowerCase() === 'dismissremaining' && p.Value != null,
        );
        const dismissRemaining = hasExplicitDismissRemaining
            ? getBooleanParam(params, 'DismissRemaining', false)
            : undefined;
        const linkMatches = parseLinkExistingMatchesParam(getStringParam(params, 'LinkExistingMatches'));
        if (linkMatches === 'INVALID') {
            return failResult(
                'VALIDATION_ERROR',
                'LinkExistingMatches must be a JSON array of { ProposalID, ExistingTaskID } objects with valid UUIDs.',
                params,
            );
        }

        let overrides: ReturnType<typeof parseMessageProposalOverrides>;
        try {
            overrides = parseMessageProposalOverrides(getStringParam(params, 'Overrides'));
        } catch (err) {
            return failResult(
                'VALIDATION_ERROR',
                err instanceof Error ? err.message : String(err),
                params,
            );
        }

        const requestUpdateGuard = await checkTypedPolicyGuard({
            params,
            entityName: AI_AGENT_REQUESTS_ENTITY,
            operation: 'Update',
            writeFields: REQUEST_UPDATE_WRITE_FIELDS,
        });
        if (!requestUpdateGuard.Allowed) return requestUpdateGuard.Failure!;

        const willLinkOnly =
            effectiveDecision === 'Approve' &&
            proposalIDs.length === 0 &&
            (formSelectedCount === null || formSelectedCount === 0) &&
            linkMatches.length > 0;
        const isDismissOnly =
            effectiveDecision === 'Dismiss' ||
            (proposalIDs.length === 0 &&
                linkMatches.length === 0 &&
                (dismissProposalIDs.length > 0 || formSelectedCount === 0));

        if (linkMatches.length > 0) {
            const taskReadGuard = await checkTypedPolicyGuard({
                params,
                entityName: TASKS_ENTITY,
                operation: 'Read',
            });
            if (!taskReadGuard.Allowed) return taskReadGuard.Failure!;

            const linkGuard = await checkTypedPolicyGuard({
                params,
                entityName: TASK_LINKS_ENTITY,
                operation: 'Create',
                writeFields: ['TaskID', 'EntityID', 'RecordID', 'Description'],
            });
            if (!linkGuard.Allowed) return linkGuard.Failure!;
        }

        if (!isDismissOnly && !willLinkOnly) {
            const taskSideEffectFailure = await checkTaskCreationSideEffectGuards(params, true);
            if (taskSideEffectFailure) return taskSideEffectFailure;
        }

        try {
            const service = new MessageTaskProposalService(Metadata.Provider);
            const result = await service.AcceptTaskProposals(
                {
                    ProposalBatchID: proposalBatchID,
                    Decision: rawDecision === 'UNSET' ? undefined : rawDecision,
                    ProposalIDs: proposalIDs,
                    DismissProposalIDs: dismissProposalIDs,
                    DismissRemaining: dismissRemaining,
                    LinkExistingMatches: linkMatches,
                    Overrides: overrides,
                    ResponseData: responseData,
                    ResponseSource: responseSource,
                },
                user,
            );

            setOutputParam(params, 'ProposalBatchID', result.ProposalBatchID);
            setOutputParam(params, 'BatchStatus', result.BatchStatus);
            setOutputParam(params, 'AcceptedTasks', JSON.stringify(result.AcceptedTasks));
            setOutputParam(params, 'LinkedTasks', JSON.stringify(result.LinkedTasks));
            setOutputParam(params, 'DismissedProposalIDs', JSON.stringify(result.DismissedProposalIDs));
            setOutputParam(params, 'RemainingPendingCount', result.RemainingPendingCount);
            setOutputParam(params, 'Summary', result.Summary);
            return successResult(result.Summary, params);
        } catch (err) {
            if (err instanceof ProposalActionError) {
                if (err.PartialResult) {
                    setOutputParam(params, 'ProposalBatchID', err.PartialResult.ProposalBatchID);
                    setOutputParam(params, 'BatchStatus', err.PartialResult.BatchStatus);
                    setOutputParam(params, 'AcceptedTasks', JSON.stringify(err.PartialResult.AcceptedTasks));
                    setOutputParam(params, 'LinkedTasks', JSON.stringify(err.PartialResult.LinkedTasks));
                    setOutputParam(params, 'DismissedProposalIDs', JSON.stringify(err.PartialResult.DismissedProposalIDs));
                    setOutputParam(params, 'RemainingPendingCount', err.PartialResult.RemainingPendingCount);
                }
                if (err.Candidates && err.Candidates.length > 0) {
                    setOutputParam(params, 'Candidates', JSON.stringify(err.Candidates));
                }
                return failResult(err.Code, err.message, params);
            }
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}
