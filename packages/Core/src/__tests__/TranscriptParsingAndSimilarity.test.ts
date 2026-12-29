import { describe, it, expect } from 'vitest';
import {
    computeTaskTextSimilarity,
    deduplicateCommitmentsAgainstTasks,
    rankSimilarTasks,
    tokenizeTaskText,
} from '../meetings/index.js';

describe('Task Text Similarity & Commitment Deduplication', () => {
    it('tokenizes text cleanly and computes exact, substring, and Jaccard similarity', () => {
        expect(tokenizeTaskText('Send the Q4 board deck to Amith!')).toEqual(
            new Set(['send', 'q4', 'board', 'deck', 'amith']),
        );
        expect(computeTaskTextSimilarity('Send Q4 board deck', 'send q4 board deck!')).toBe(1);
        expect(
            computeTaskTextSimilarity('Send Q4 board deck', 'Send Q4 board deck to Amith before Friday'),
        ).toBeGreaterThan(0.6);
        expect(computeTaskTextSimilarity('Renew office lease', 'Fix database migration index')).toBeLessThan(0.2);
    });

    it('blends lexical, semantic, and assignee signals when ranking similar tasks', () => {
        const candidates = [
            {
                ID: '11111111-1111-4111-8111-111111111111',
                Name: 'Prepare quarterly executive slides',
                Description: 'Compile Q4 financial highlights for the board',
                Status: 'Open',
                AssigneePersonIDs: ['aaaa1111-1111-4111-8111-111111111111'],
            },
            {
                ID: '22222222-2222-4222-8222-222222222222',
                Name: 'Order new monitor cables',
                Description: 'USB-C cables for conference room',
                Status: 'Open',
                AssigneePersonIDs: ['bbbb2222-2222-4222-8222-222222222222'],
            },
        ];

        const semanticScores = new Map<string, number>([
            ['11111111-1111-4111-8111-111111111111', 0.88],
        ]);

        const matches = rankSimilarTasks('Send Q4 board deck slides', candidates, {
            semanticScoresByTaskID: semanticScores,
            preferredAssigneePersonID: 'aaaa1111-1111-4111-8111-111111111111',
            minScore: 0.35,
            limit: 5,
        });

        expect(matches).toHaveLength(1);
        expect(matches[0].TaskID).toBe('11111111-1111-4111-8111-111111111111');
        expect(matches[0].Score).toBeGreaterThan(0.5);
        expect(matches[0].MatchReason).toContain('semantic vector similarity');
        expect(matches[0].MatchReason).toContain('same assignee');
    });

    it('deduplicates commitments against existing tasks in the 30-day window', () => {
        const existingTasks = [
            {
                ID: '11111111-1111-4111-8111-111111111111',
                Name: 'Send Q4 board deck to Amith',
                Description: 'Include revised ARR forecast',
                Status: 'InProgress',
                DueAt: '2026-11-25T17:00:00.000Z',
            },
        ];

        const commitments = [
            {
                ProposalID: 'proposal-1',
                Title: 'Send Q4 board deck to Amith',
                AssigneePersonID: null,
                AssigneeName: 'Alice Chen',
            },
            {
                ProposalID: 'proposal-2',
                Title: 'Schedule security penetration test with external vendor',
                AssigneePersonID: null,
                AssigneeName: 'Bob Rivera',
            },
        ];

        const result = deduplicateCommitmentsAgainstTasks(commitments, existingTasks);
        expect(result.MatchedExistingTasks).toHaveLength(1);
        expect(result.MatchedExistingTasks[0].ProposalID).toBe('proposal-1');
        expect(result.MatchedExistingTasks[0].MatchedTask.TaskID).toBe(
            '11111111-1111-4111-8111-111111111111',
        );
        expect(result.ProposedNewCommitments).toHaveLength(1);
        expect(result.ProposedNewCommitments[0].ProposalID).toBe('proposal-2');
    });
});
