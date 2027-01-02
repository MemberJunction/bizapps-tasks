import { describe, it, expect, beforeEach, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { MJAIAgentRequestEntity } from '@memberjunction/core-entities';
import {
    formatMessageProposalResolutionResponse,
    MESSAGE_TASK_PROPOSAL_BATCH_KIND,
    serializeMessageTaskProposalBatch,
    type MessageTaskProposalBatch,
} from '@mj-biz-apps/tasks-core';

const { resolveFromSaveMock } = vi.hoisted(() => ({
    resolveFromSaveMock: vi.fn(),
}));

vi.mock('@mj-biz-apps/tasks-actions', () => ({
    MessageTaskProposalService: class {
        public ResolveProposalBatchFromAgentRequestSave = resolveFromSaveMock;
    },
}));

import { HandleMessageTaskProposalRequestSave } from '../MessageTaskProposalRequestHandler.js';

const USER_ID = '11111111-1111-4111-8111-111111111111';
const BATCH_ID = '99999999-9999-4999-8999-999999999999';

const TEST_USER = {
    ID: USER_ID,
    Name: 'Casey Morgan',
    Email: 'casey@example.com',
} as unknown as UserInfo;

function makeBatch(status: 'Pending' | 'Accepted' | 'Dismissed' = 'Pending'): MessageTaskProposalBatch {
    return {
        schemaVersion: 1,
        kind: MESSAGE_TASK_PROPOSAL_BATCH_KIND,
        clientRequestKey: 'msg-proposal:email:e1',
        autoCreated: false,
        sourceChannel: 'Email',
        sourceMessageId: 'e1',
        sourceThreadId: null,
        sourceSender: 'Jordan',
        sourceSubject: 'Q4 Launch',
        sourceUrl: null,
        evidenceEntityName: null,
        evidenceRecordId: null,
        windowDays: 30,
        duplicateThreshold: 0.55,
        proposals: [
            {
                id: 'p1',
                title: 'Send launch checklist',
                description: null,
                assigneePersonId: null,
                assigneeName: null,
                assigneeEmail: null,
                dueAt: null,
                priority: 'High',
                organizationId: null,
                organizationName: null,
                taskTypeName: null,
                categoryId: null,
                parentTaskId: null,
                status,
                taskId: status === 'Accepted' ? 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' : null,
                matchedExistingTaskId: null,
                matchedExistingTaskName: null,
                matchedExistingScore: null,
                nearMatches: [],
            },
        ],
    };
}

describe('MessageTaskProposalRequestHandler (native 1-click card wiring)', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        resolveFromSaveMock.mockResolvedValue({ ProposalBatchID: BATCH_ID, BatchStatus: 'Approved' });
    });

    it('invokes ResolveProposalBatchFromAgentRequestSave when user clicks Approve on the native 1-click card', async () => {
        const req = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            ResponseData: JSON.stringify({ selectedProposalIds: ['p1'] }),
            ResponseSource: 'Dashboard',
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;

        const handled = await HandleMessageTaskProposalRequestSave(req, {} as IMetadataProvider);
        expect(handled).toBe(true);
        expect(resolveFromSaveMock).toHaveBeenCalledTimes(1);
        expect(resolveFromSaveMock).toHaveBeenCalledWith(req, TEST_USER);
    });

    it('invokes ResolveProposalBatchFromAgentRequestSave when user clicks Reject/Dismiss on the native 1-click card', async () => {
        const req = {
            ID: BATCH_ID,
            Status: 'Rejected',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            ResponseData: null,
            ResponseSource: 'Dashboard',
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;

        const handled = await HandleMessageTaskProposalRequestSave(req, {} as IMetadataProvider);
        expect(handled).toBe(true);
        expect(resolveFromSaveMock).toHaveBeenCalledTimes(1);
    });

    it('suppresses re-entry when AcceptTaskProposals already persisted AcceptedTasks into ResponseData', async () => {
        const req = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            ResponseData: JSON.stringify({ AcceptedTasks: [{ ProposalID: 'p1', TaskID: 'x' }], DismissedProposalIDs: [] }),
            ResponseSource: 'Conversation',
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;

        const handled = await HandleMessageTaskProposalRequestSave(req, {} as IMetadataProvider);
        expect(handled).toBe(false);
        expect(resolveFromSaveMock).not.toHaveBeenCalled();
    });

    it('High-1: suppresses re-entrant save events while a batch is actively being handled (prevents infinite loops)', async () => {
        let reentrantResult: boolean | null = null;
        const req = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            ResponseData: JSON.stringify({ selectedProposalIds: ['p1'] }),
            ResponseSource: 'Dashboard',
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;

        resolveFromSaveMock.mockImplementationOnce(async () => {
            // Simulate an intermediate claim/rollback Save() event firing for the SAME batch while handling
            reentrantResult = await HandleMessageTaskProposalRequestSave(req, {} as IMetadataProvider);
            return { ProposalBatchID: BATCH_ID, BatchStatus: 'Approved' };
        });

        const handled = await HandleMessageTaskProposalRequestSave(req, {} as IMetadataProvider);
        expect(handled).toBe(true);
        expect(reentrantResult).toBe(false);
        expect(resolveFromSaveMock).toHaveBeenCalledTimes(1);
    });

    it('suppresses re-entry when AcceptTaskProposals already persisted outcome marker into Response', async () => {
        const req = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            Response: formatMessageProposalResolutionResponse('Accepted 1 task(s).', {
                AcceptedTasks: [{ ProposalID: 'p1', TaskID: 'x', Title: 'Send launch checklist', IdempotentHit: false, DeepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/x' }],
                LinkedTasks: [],
                DismissedProposalIDs: [],
                RemainingPendingCount: 0,
            }),
            ResponseData: JSON.stringify({ selectedProposalIds: ['p1'] }),
            ResponseSource: 'Dashboard',
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;

        const handled = await HandleMessageTaskProposalRequestSave(req, {} as IMetadataProvider);
        expect(handled).toBe(false);
        expect(resolveFromSaveMock).not.toHaveBeenCalled();
    });

    it('Medium-2: writes error diagnostic into Response without mutating frozen Status when resolution fails', async () => {
        resolveFromSaveMock.mockRejectedValueOnce(new Error('Multiple active People matched Alex.'));
        const resetMock = {
            ID: BATCH_ID,
            Status: 'Approved',
            Response: null as string | null,
            Load: vi.fn(async () => true),
            Save: vi.fn(async () => true),
            LatestResult: { CompleteMessage: '' },
        };
        const provider = {
            GetEntityObject: vi.fn(async () => resetMock),
        } as unknown as IMetadataProvider;

        const req = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            ResponseData: JSON.stringify({ selectedProposalIds: ['p1'] }),
            ResponseSource: 'Dashboard',
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;

        const handled = await HandleMessageTaskProposalRequestSave(req, provider);
        expect(handled).toBe(false);
        expect(resetMock.Status).toBe('Approved');
        expect(resetMock.Response).toContain('Multiple active People matched Alex');
        expect(resetMock.Save).toHaveBeenCalledTimes(1);
    });

    it('ignores Requested (unresolved) batches, already-finalized batches, and unrelated AI Agent Requests', async () => {
        const pendingReq = {
            ID: BATCH_ID,
            Status: 'Requested',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Pending')),
            ResponseData: null,
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;
        expect(await HandleMessageTaskProposalRequestSave(pendingReq, {} as IMetadataProvider)).toBe(false);

        const doneReq = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: serializeMessageTaskProposalBatch(makeBatch('Accepted')),
            ResponseData: null,
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;
        expect(await HandleMessageTaskProposalRequestSave(doneReq, {} as IMetadataProvider)).toBe(false);

        const otherReq = {
            ID: BATCH_ID,
            Status: 'Approved',
            Comments: JSON.stringify({ Kind: 'WorkReportSupervisorReview' }),
            ResponseData: null,
            ContextCurrentUser: TEST_USER,
        } as unknown as MJAIAgentRequestEntity;
        expect(await HandleMessageTaskProposalRequestSave(otherReq, {} as IMetadataProvider)).toBe(false);
        expect(resolveFromSaveMock).not.toHaveBeenCalled();
    });
});
