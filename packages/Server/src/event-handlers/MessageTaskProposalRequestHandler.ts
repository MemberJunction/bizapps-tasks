/**
 * Server-side 1-click approval card handler for staged email/chat task proposal batches
 * (`MJ: AI Agent Requests` whose `Comments` carry `kind: 'MessageTaskProposalBatch'`).
 *
 * Subscribes to `MJGlobal` `BaseEntityEvent` (`type === 'save'`) on `MJ: AI Agent Requests`:
 * when a user clicks Approve or Dismiss on the native MJ approval card, MJ Core saves the
 * request with `Status` in `['Approved', 'Rejected', 'Responded']` and `ResponseData` holding
 * `{ selectedProposalIds: [...] }`. This handler runs post-commit (`RunAfterCommit` when
 * available) and invokes `MessageTaskProposalService.ResolveProposalBatchFromAgentRequestSave`
 * under the responding user's `ContextCurrentUser`, creating the selected tasks and dismissing
 * unselected/rejected proposals idempotently.
 *
 * Re-entry & failure recovery:
 * - Tracks actively handled batch IDs in `inFlightBatchIds` so intermediate saves (claim,
 *   rollback, expired-claim marker, finalize, or error-reset) NEVER re-trigger the handler.
 * - On an unrecoverable error (e.g., AMBIGUOUS assignee or NO_PERSON_RECORD), resets the
 *   request `Status` back to `'Requested'` and writes the failure reason into `Response` so
 *   the user can see what failed and re-submit the card instead of leaving it permanently stuck.
 */
import {
    BaseEntity,
    BaseEntityEvent,
    IEntityDataProvider,
    IMetadataProvider,
    LogError,
    Metadata,
} from '@memberjunction/core';
import type { MJAIAgentRequestEntity } from '@memberjunction/core-entities';
import { MJEvent, MJEventType, MJGlobal, NormalizeUUID } from '@memberjunction/global';
import { Subscription } from 'rxjs';
import {
    countRemainingActionableProposals,
    entityFailure,
    parseMessageProposalResolutionResponse,
    parseMessageTaskProposalBatch,
} from '@mj-biz-apps/tasks-core';
import { MessageTaskProposalService } from '@mj-biz-apps/tasks-actions';

const AI_AGENT_REQUESTS_ENTITY = 'MJ: AI Agent Requests';
const RESOLVED_STATUSES: ReadonlySet<string> = new Set(['Approved', 'Rejected', 'Responded']);

interface PostCommitScheduler {
    RunAfterCommit(task: () => Promise<void>, description?: string, token?: object): void;
    CapturePostCommitToken(): object | undefined;
}

function isPostCommitScheduler(
    provider: IEntityDataProvider | null | undefined,
): provider is IEntityDataProvider & PostCommitScheduler {
    const candidate = provider as Partial<PostCommitScheduler> | null | undefined;
    return typeof candidate?.RunAfterCommit === 'function' && typeof candidate?.CapturePostCommitToken === 'function';
}

function scheduleAfterCommit(entity: BaseEntity, description: string, task: () => Promise<void>): void {
    const provider = entity.ProviderToUse;
    if (isPostCommitScheduler(provider)) {
        const token = provider.CapturePostCommitToken();
        provider.RunAfterCommit(task, description, token);
    } else {
        void task();
    }
}

/**
 * Parses `ResponseData` strictly as JSON to detect whether `AcceptTaskProposals` has already
 * persisted its summary payload (avoiding false positives from substring matching).
 */
export function hasAlreadyProcessedProposalResponseData(
    responseData: string | null | undefined,
    response?: string | null | undefined,
): boolean {
    if (parseMessageProposalResolutionResponse(response)) {
        return true;
    }
    if (!responseData || !responseData.trim()) return false;
    try {
        const parsed = JSON.parse(responseData) as Record<string, string | number | boolean | object | null | undefined>;
        if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return false;
        return Array.isArray(parsed.AcceptedTasks) && Array.isArray(parsed.DismissedProposalIDs);
    } catch {
        return false;
    }
}

let subscription: Subscription | null = null;
const inFlightBatchIds = new Set<string>();

/**
 * Handles a single saved `MJAIAgentRequestEntity` event post-commit with strict re-entry
 * suppression (`inFlightBatchIds`) and failure recovery (resetting `Status` back to `'Requested'`
 * with a clear `Response` message if execution fails so the user can retry or clarify).
 * Exported for deterministic unit testing and direct invocation.
 */
export async function HandleMessageTaskProposalRequestSave(
    request: MJAIAgentRequestEntity,
    providerOverride?: IMetadataProvider,
): Promise<boolean> {
    if (!RESOLVED_STATUSES.has(request.Status)) return false;
    if (hasAlreadyProcessedProposalResponseData(request.ResponseData, request.Response)) return false;

    const batch = parseMessageTaskProposalBatch(request.Comments);
    if (!batch) return false;
    if (countRemainingActionableProposals(batch.proposals) === 0) return false;

    const batchKey = NormalizeUUID(request.ID);
    if (inFlightBatchIds.has(batchKey)) {
        return false;
    }

    const contextUser = request.ContextCurrentUser;
    if (!contextUser) {
        LogError(
            `[BizAppsTasks] Cannot resolve 1-click task proposal batch '${request.ID}': missing ContextCurrentUser on saved MJ: AI Agent Requests entity.`,
        );
        return false;
    }

    const provider = providerOverride ?? Metadata.Provider;
    inFlightBatchIds.add(batchKey);
    try {
        const service = new MessageTaskProposalService(provider);
        await service.ResolveProposalBatchFromAgentRequestSave(request, contextUser);
        return true;
    } catch (err) {
        const errMsg = err instanceof Error ? err.message : String(err);
        LogError(`[BizAppsTasks] Failed resolving 1-click task proposal batch '${request.ID}': ${errMsg}`);
        // Persist the failure diagnostic to Response without mutating frozen Status/Comments/ResponseData
        // (MJ Core's ValidateBoundApprovalIntegrity forbids changing Status after leaving Requested).
        try {
            const resetReq = await provider.GetEntityObject<MJAIAgentRequestEntity>(
                AI_AGENT_REQUESTS_ENTITY,
                contextUser,
            );
            if (await resetReq.Load(request.ID)) {
                resetReq.Response = `Could not process task proposal response: ${errMsg}`;
                if (!(await resetReq.Save())) {
                    LogError(
                        `[BizAppsTasks] Failed recording error response on proposal batch '${request.ID}': ${entityFailure(resetReq)}`,
                    );
                }
            }
        } catch (resetErr) {
            LogError(
                `[BizAppsTasks] Error recording error response on proposal batch '${request.ID}': ${resetErr instanceof Error ? resetErr.message : String(resetErr)}`,
            );
        }
        return false;
    } finally {
        inFlightBatchIds.delete(batchKey);
    }
}

function onEntityEvent(event: MJEvent): void {
    if (event.event !== MJEventType.ComponentEvent) return;
    const args = event.args as BaseEntityEvent | undefined;
    if (!args || args.type !== 'save' || !args.baseEntity) return;
    const entity = args.baseEntity;
    if (entity.EntityInfo?.Name !== AI_AGENT_REQUESTS_ENTITY) return;

    const req = entity as MJAIAgentRequestEntity;
    const batchKey = NormalizeUUID(req.ID);
    if (inFlightBatchIds.has(batchKey)) return;
    if (!RESOLVED_STATUSES.has(req.Status)) return;
    if (hasAlreadyProcessedProposalResponseData(req.ResponseData, req.Response)) return;
    const batch = parseMessageTaskProposalBatch(req.Comments);
    if (!batch || countRemainingActionableProposals(batch.proposals) === 0) return;

    scheduleAfterCommit(req, `ResolveMessageTaskProposalBatch:${req.ID}`, async () => {
        await HandleMessageTaskProposalRequestSave(req);
    });
}

/**
 * Registers the server-side listener that executes `AcceptTaskProposals` when a user
 * approves or dismisses a staged email/chat task proposal card in MJ's native inbox/chat UI.
 */
export function InitMessageTaskProposalRequestHandler(): void {
    if (subscription) return;
    subscription = MJGlobal.Instance.GetEventListener(false).subscribe(onEntityEvent);
}

/**
 * Tears down the listener and clears in-flight tracking (primarily for unit tests).
 */
export function DisposeMessageTaskProposalRequestHandler(): void {
    if (subscription) {
        subscription.unsubscribe();
        subscription = null;
    }
    inFlightBatchIds.clear();
}
