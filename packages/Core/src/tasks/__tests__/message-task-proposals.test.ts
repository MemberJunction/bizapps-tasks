import { describe, expect, it } from 'vitest';
import {
    buildMessageProposalClientRequestKey,
    buildProposalTaskClientRequestKey,
    computeProposalBatchRequestStatus,
    extractProposedTasksFromMessageText,
    formatMessageProposalRequestSummary,
    formatMessageProposalResolutionResponse,
    markMessageProposalAccepted,
    markMessageProposalDismissed,
    MESSAGE_TASK_PROPOSAL_BATCH_KIND,
    normalizeMessageProposalPriority,
    normalizeMessageSourceChannel,
    parseMessageProposalOverrides,
    parseMessageProposalResolutionResponse,
    parseMessageTaskProposalBatch,
    parseMessageTaskProposalInputs,
    parseProposalFormResponseData,
    sanitizeMessageSourceUrl,
    sanitizeProposalDisplayText,
    serializeMessageTaskProposalBatch,
    type MessageTaskProposal,
    type MessageTaskProposalBatch,
} from '../message-task-proposals.js';

function makeProposal(overrides: Partial<MessageTaskProposal> = {}): MessageTaskProposal {
    return {
        id: 'proposal-1',
        title: 'Send Q4 renewal quote',
        description: null,
        assigneePersonId: null,
        assigneeName: 'Alex Morgan',
        assigneeEmail: 'alex@example.com',
        dueAt: '2026-12-15T17:00:00.000Z',
        priority: 'High',
        organizationId: null,
        organizationName: null,
        taskTypeName: null,
        categoryId: null,
        parentTaskId: null,
        status: 'Pending',
        taskId: null,
        matchedExistingTaskId: null,
        matchedExistingTaskName: null,
        matchedExistingScore: null,
        nearMatches: [],
        ...overrides,
    };
}

describe('message-task-proposals', () => {
    it('normalizes source channels and priorities cleanly', () => {
        expect(normalizeMessageSourceChannel('email')).toBe('Email');
        expect(normalizeMessageSourceChannel('Gmail')).toBe('Email');
        expect(normalizeMessageSourceChannel('ms_teams')).toBe('Teams');
        expect(normalizeMessageSourceChannel('Slack')).toBe('Slack');
        expect(normalizeMessageSourceChannel('DM')).toBe('Chat');
        expect(normalizeMessageSourceChannel('SMS')).toBe('SMS');
        expect(normalizeMessageSourceChannel('Message')).toBe('Message');
        expect(normalizeMessageSourceChannel('carrier-pigeon')).toBeNull();

        expect(normalizeMessageProposalPriority('urgent')).toBe('Critical');
        expect(normalizeMessageProposalPriority('Normal')).toBe('Medium');
        expect(normalizeMessageProposalPriority('high')).toBe('High');
        expect(normalizeMessageProposalPriority('low')).toBe('Low');
        expect(normalizeMessageProposalPriority('invalid')).toBeNull();
    });

    it('sanitizes source URLs and rejects unsafe protocols', () => {
        expect(sanitizeMessageSourceUrl('https://mail.example.com/msg/42')).toBe('https://mail.example.com/msg/42');
        expect(sanitizeMessageSourceUrl('http://localhost:4200/inbox/1')).toBe('http://localhost:4200/inbox/1');
        expect(sanitizeMessageSourceUrl('/resource/record/123')).toBe('/resource/record/123');
        expect(sanitizeMessageSourceUrl('   ')).toBeNull();
        expect(sanitizeMessageSourceUrl('javascript:alert(1)')).toBe('INVALID');
        expect(sanitizeMessageSourceUrl('data:text/html,hi')).toBe('INVALID');
        expect(sanitizeMessageSourceUrl('//evil.example.com/phish')).toBe('INVALID');
    });

    it('builds deterministic staging and per-task idempotency keys', () => {
        expect(
            buildMessageProposalClientRequestKey({
                clientRequestKey: '  custom-key-1  ',
                sourceChannel: 'Email',
                sourceMessageId: 'msg-99',
            }),
        ).toBe('custom-key-1');
        expect(
            buildMessageProposalClientRequestKey({
                sourceChannel: 'Teams',
                sourceMessageId: 'teams-msg-77',
            }),
        ).toBe('msg-proposal:teams:teams-msg-77');
        expect(buildMessageProposalClientRequestKey({ sourceChannel: 'Chat' })).toBeNull();

        expect(buildProposalTaskClientRequestKey('AABB-11', 'Proposal-2')).toBe('msg-proposal-aabb-11-proposal-2');
    });

    it('parses caller-supplied ProposedTasks from JSON arrays and wrapper objects', () => {
        const fromArray = parseMessageTaskProposalInputs(
            JSON.stringify([
                {
                    id: 'p1',
                    Title: 'Prepare board deck',
                    Owner: 'Sam Lee',
                    DueDate: '2026-12-20',
                    Priority: 'High',
                },
            ]),
        );
        expect(fromArray).toHaveLength(1);
        expect(fromArray[0]).toMatchObject({
            id: 'p1',
            title: 'Prepare board deck',
            assigneeName: 'Sam Lee',
            dueAt: '2026-12-20',
            priority: 'High',
        });

        const fromObject = parseMessageTaskProposalInputs(
            JSON.stringify({
                proposals: [{ title: 'Confirm vendor invoice' }],
            }),
        );
        expect(fromObject).toHaveLength(1);
        expect(fromObject[0].title).toBe('Confirm vendor invoice');

        expect(() => parseMessageTaskProposalInputs('{bad-json')).toThrow(/valid JSON/);
        expect(() => parseMessageTaskProposalInputs(JSON.stringify([{ title: '   ' }]))).toThrow(/non-empty title/);
    });

    it('extracts explicit action items and imperative requests from email/chat text while skipping headers and quotes', () => {
        const message = [
            'From: jordan@example.com',
            'Subject: Q4 Launch Readiness',
            '> Please ignore quoted action items',
            'Please let me know if you have any questions.',
            'Please find attached the latest slides.',
            'Could you believe how fast Q4 went?',
            'ACTION: @Alex finalize launch checklist by 2026-12-18',
            '- [ ] Review security signoff memo',
            'Can you share the updated pricing sheet by 2026-12-19?',
            'TODO: Review security signoff memo',
            'On Tue, Dec 15, 2026 at 10:00 AM Sam wrote:',
            'ACTION: This is in a quoted reply and must be ignored',
            '-- ',
            'ACTION: Signature line must be ignored',
        ].join('\n');

        const extracted = extractProposedTasksFromMessageText(message);
        expect(extracted).toHaveLength(3);
        expect(extracted[0]).toMatchObject({
            id: 'proposal-1',
            title: 'finalize launch checklist by 2026-12-18',
            assigneeName: 'Alex',
            dueAt: '2026-12-18',
        });
        expect(extracted[1]).toMatchObject({
            id: 'proposal-2',
            title: 'Review security signoff memo',
        });
        expect(extracted[2]).toMatchObject({
            id: 'proposal-3',
            title: 'share the updated pricing sheet by 2026-12-19',
            dueAt: '2026-12-19',
        });
    });

    it('round-trips MessageTaskProposalBatch and ignores unrelated request Comments JSON', () => {
        const batch: MessageTaskProposalBatch = {
            schemaVersion: 1,
            kind: MESSAGE_TASK_PROPOSAL_BATCH_KIND,
            clientRequestKey: 'msg-proposal:email:abc',
            autoCreated: false,
            sourceChannel: 'Email',
            sourceMessageId: 'abc',
            sourceThreadId: 'thread-1',
            sourceSender: 'Jordan <jordan@example.com>',
            sourceSubject: 'Q4 Renewal',
            sourceUrl: 'https://mail.example.com/abc',
            evidenceEntityName: null,
            evidenceRecordId: null,
            windowDays: 30,
            duplicateThreshold: 0.55,
            proposals: [makeProposal()],
        };

        const serialized = serializeMessageTaskProposalBatch(batch);
        const parsed = parseMessageTaskProposalBatch(serialized);
        expect(parsed).toEqual(batch);

        expect(parseMessageTaskProposalBatch(JSON.stringify({ Kind: 'WorkReportSupervisorReview' }))).toBeNull();
        expect(parseMessageTaskProposalBatch('not-json')).toBeNull();
        expect(parseMessageTaskProposalBatch(null)).toBeNull();
    });

    it('enforces state transitions and computes batch request status accurately', () => {
        const p1 = makeProposal({ id: 'p1', title: 'Task One' });
        const p2 = makeProposal({ id: 'p2', title: 'Task Two' });
        const list = [p1, p2];

        expect(computeProposalBatchRequestStatus(list)).toBe('Requested');

        // Claim in-flight -> still Requested
        const claimed = markMessageProposalAccepted(list, 'p1', 'in-flight:12345:11111111-1111-4111-8111-111111111111');
        expect(computeProposalBatchRequestStatus(claimed)).toBe('Requested');

        // Finalize p1
        const finalizedP1 = markMessageProposalAccepted(claimed, 'p1', '11111111-1111-4111-8111-111111111111');
        expect(computeProposalBatchRequestStatus(finalizedP1)).toBe('Requested');

        // Idempotent re-accept with same taskId succeeds; different taskId throws
        expect(markMessageProposalAccepted(finalizedP1, 'P1', '11111111-1111-4111-8111-111111111111')).toEqual(finalizedP1);
        expect(() => markMessageProposalAccepted(finalizedP1, 'p1', '22222222-2222-4222-8222-222222222222')).toThrow(
            /already accepted/,
        );
        expect(() => markMessageProposalDismissed(finalizedP1, 'p1')).toThrow(/already accepted/);

        // Dismiss p2 -> batch becomes Approved (at least one accepted, zero pending)
        const mixed = markMessageProposalDismissed(finalizedP1, 'p2');
        expect(computeProposalBatchRequestStatus(mixed)).toBe('Approved');
        expect(() => markMessageProposalAccepted(mixed, 'p2', '33333333-3333-4333-8333-333333333333')).toThrow(
            /already dismissed/,
        );

        // Dismiss all -> batch becomes Rejected
        const allDismissed = markMessageProposalDismissed(markMessageProposalDismissed(list, 'p1'), 'p2');
        expect(computeProposalBatchRequestStatus(allDismissed)).toBe('Rejected');
    });

    it('parses per-proposal overrides and formats readable request summaries', () => {
        const overrides = parseMessageProposalOverrides(
            JSON.stringify({
                'P-1': { Title: 'Updated title', Priority: 'Critical', DueAt: '2026-12-31', Description: null },
            }),
        );
        expect(overrides.get('p-1')).toEqual({
            title: 'Updated title',
            priority: 'Critical',
            dueAt: '2026-12-31',
            description: null,
        });
        expect(overrides.get('p-1')?.assigneePersonId).toBeUndefined();
        expect(() => parseMessageProposalOverrides('[]')).toThrow(/JSON object/);

        const summary = formatMessageProposalRequestSummary({
            schemaVersion: 1,
            kind: MESSAGE_TASK_PROPOSAL_BATCH_KIND,
            clientRequestKey: null,
            sourceChannel: 'Slack',
            sourceMessageId: null,
            sourceThreadId: null,
            sourceSender: 'Taylor',
            sourceSubject: '#ops',
            sourceUrl: null,
            evidenceEntityName: null,
            evidenceRecordId: null,
            windowDays: 30,
            duplicateThreshold: 0.55,
            proposals: [
                makeProposal({
                    id: 'p1',
                    title: 'Update SLA doc',
                    matchedExistingTaskId: '99999999-9999-4999-8999-999999999999',
                    matchedExistingTaskName: 'Update SLA documentation',
                    matchedExistingScore: 0.86,
                }),
            ],
        });
        expect(summary).toContain('Slack');
        expect(summary).toContain('from Taylor');
        expect(summary).toContain('Update SLA doc');
        expect(summary).toContain('Possible duplicate of "Update SLA documentation" (86%)');
    });

    it('parses 1-click form ResponseData and sanitizes untrusted display text', () => {
        expect(
            parseProposalFormResponseData(JSON.stringify({ selectedProposalIds: ['p1', 'p3'], decision: 'approve' })),
        ).toEqual({
            decision: 'Approve',
            selectedProposalIds: ['p1', 'p3'],
            hasExplicitSelection: true,
        });
        expect(parseProposalFormResponseData(JSON.stringify({ approved: false }))).toEqual({
            decision: 'Dismiss',
            selectedProposalIds: [],
            hasExplicitSelection: false,
        });
        expect(() => parseProposalFormResponseData('not-json')).toThrow(/valid JSON/);
        expect(() => parseProposalFormResponseData(JSON.stringify({ decision: 'maybe' }))).toThrow(/Invalid decision/);

        expect(sanitizeProposalDisplayText('`Evil`\n[link](https://x) <script>')).toBe('Evil link(https://x) script');
    });

    it('round-trips structured post-decision resolution outcomes in MJ: AI Agent Requests.Response', () => {
        const formatted = formatMessageProposalResolutionResponse(
            'Accepted 1 task(s), linked 0 existing task(s), dismissed 1 proposal(s) (0 remaining pending).',
            {
                AcceptedTasks: [
                    {
                        ProposalID: 'card-p1',
                        TaskID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
                        Title: 'Follow up with Acme',
                        IdempotentHit: false,
                        DeepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
                    },
                ],
                LinkedTasks: [],
                DismissedProposalIDs: ['card-p2'],
                RemainingPendingCount: 0,
            },
        );
        expect(formatted).toContain('Accepted 1 task(s)');
        const parsed = parseMessageProposalResolutionResponse(formatted);
        expect(parsed).toEqual({
            AcceptedTasks: [
                {
                    ProposalID: 'card-p1',
                    TaskID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
                    Title: 'Follow up with Acme',
                    IdempotentHit: false,
                    DeepLink: '/resource/record/MJ_BizApps_Tasks%3A%20Tasks/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
                },
            ],
            LinkedTasks: [],
            DismissedProposalIDs: ['card-p2'],
            RemainingPendingCount: 0,
        });
        expect(parseMessageProposalResolutionResponse('Plain human response text')).toBeNull();
        expect(parseMessageProposalResolutionResponse(null)).toBeNull();
    });
});
