import { describe, expect, it } from 'vitest';
import {
    GetTaskTypeAttributes,
    MergeTaskConfiguration,
    MergeTaskTypeAttributes,
    ParseTaskConfiguration,
    SerializeTaskConfiguration,
    type TaskConfiguration,
    type TaskJsonValue,
} from '../task-configuration.js';

describe('TaskConfiguration helpers (@mj-biz-apps/tasks-core)', () => {
    it('returns empty configuration on null, undefined, blank, or malformed JSON without throwing', () => {
        expect(ParseTaskConfiguration(null)).toEqual({});
        expect(ParseTaskConfiguration(undefined)).toEqual({});
        expect(ParseTaskConfiguration('')).toEqual({});
        expect(ParseTaskConfiguration('   \n\t  ')).toEqual({});
        expect(ParseTaskConfiguration('{broken json')).toEqual({});
        expect(ParseTaskConfiguration('null')).toEqual({});
        expect(ParseTaskConfiguration('42')).toEqual({});
        expect(ParseTaskConfiguration('"hello"')).toEqual({});
        expect(ParseTaskConfiguration('[1, 2, 3]')).toEqual({});
    });

    it('round-trips a full TaskConfiguration cleanly', () => {
        const input: TaskConfiguration = {
            SchemaVersion: 1,
            TypeAttributes: {
                workflowStep: 'review',
                threshold: 2500,
                expedited: true,
                approvers: ['person-1', 'person-2'],
                nested: { level: 2, notes: null },
            },
            Checklist: [
                {
                    ID: 'chk-1',
                    Title: 'Verify documentation',
                    Completed: true,
                    CompletedAt: '2026-12-30T10:00:00.000Z',
                    CompletedByPersonID: 'person-1',
                    Sequence: 10,
                    Notes: 'Reviewed and signed off',
                },
                {
                    ID: 'chk-2',
                    Title: 'Notify stakeholders',
                    Completed: false,
                    Sequence: 20,
                },
            ],
            DisplayOptions: {
                ShowStandardFieldsToggle: true,
                HideDescription: false,
                HideSubtasks: true,
                HideTimeEffort: false,
                AccentIcon: 'fa-solid fa-clipboard-check',
                SummaryLabel: 'Fulfillment Checklist',
            },
        };

        const serialized = SerializeTaskConfiguration(input);
        const parsed = ParseTaskConfiguration(serialized);
        expect(parsed).toEqual(input);
    });

    it('strips invalid checklist entries, invalid SchemaVersion, and prototype-pollution keys', () => {
        const raw = JSON.stringify({
            SchemaVersion: -3,
            TypeAttributes: {
                safeKey: 'ok',
                constructor: 'polluted',
                prototype: 'polluted',
            },
            Checklist: [
                { ID: 'valid-1', Title: 'Valid item', Completed: false },
                { ID: '', Title: 'Empty id', Completed: false },
                { ID: 'missing-completed', Title: 'Bad item' },
                'not-an-object',
            ],
            DisplayOptions: {
                ShowStandardFieldsToggle: false,
                HideSubtasks: 'yes',
                AccentIcon: 123,
            },
        });
        // Also test literal __proto__ key in JSON text
        const withProto = raw.replace('"safeKey":"ok"', '"safeKey":"ok","__proto__":{"polluted":true}');
        const parsed = ParseTaskConfiguration(withProto);

        expect(parsed.SchemaVersion).toBeUndefined();
        expect(parsed.TypeAttributes).toEqual({ safeKey: 'ok' });
        expect(Object.prototype.hasOwnProperty.call(parsed.TypeAttributes ?? {}, '__proto__')).toBe(false);
        expect(Object.prototype.hasOwnProperty.call(parsed.TypeAttributes ?? {}, 'constructor')).toBe(false);
        expect(Object.prototype.hasOwnProperty.call(parsed.TypeAttributes ?? {}, 'prototype')).toBe(false);
        expect(parsed.Checklist).toEqual([{ ID: 'valid-1', Title: 'Valid item', Completed: false }]);
        expect(parsed.DisplayOptions).toEqual({ ShowStandardFieldsToggle: false });
    });

    it('GetTaskTypeAttributes returns a strongly-typed defensive clone', () => {
        interface ApprovalAttrs extends Record<string, TaskJsonValue> {
            tier: string;
            amount: number;
            tags: string[];
        }
        const config: TaskConfiguration = {
            TypeAttributes: {
                tier: 'executive',
                amount: 12000,
                tags: ['finance', 'urgent'],
            },
        };

        const attrs = GetTaskTypeAttributes<ApprovalAttrs>(config);
        expect(attrs.tier).toBe('executive');
        expect(attrs.amount).toBe(12000);
        expect(attrs.tags).toEqual(['finance', 'urgent']);

        // Mutating the returned object or nested array must not mutate config
        attrs.tier = 'mutated';
        attrs.tags?.push('mutated');
        expect(config.TypeAttributes?.['tier']).toBe('executive');
        expect(config.TypeAttributes?.['tags']).toEqual(['finance', 'urgent']);

        expect(GetTaskTypeAttributes<ApprovalAttrs>({})).toEqual({});
        expect(GetTaskTypeAttributes<ApprovalAttrs>(null)).toEqual({});
    });

    it('MergeTaskTypeAttributes merges immutably without mutating input config or patch', () => {
        const original: TaskConfiguration = {
            SchemaVersion: 1,
            TypeAttributes: {
                stage: 'intake',
                count: 1,
                nested: { keep: true },
            },
            Checklist: [{ ID: 'c1', Title: 'Step 1', Completed: false }],
            DisplayOptions: { SummaryLabel: 'Intake' },
        };
        const patch: Record<string, TaskJsonValue> = {
            stage: 'approved',
            reviewer: 'person-42',
            flags: ['fast-track'],
        };

        const merged = MergeTaskTypeAttributes(original, patch);

        expect(merged).not.toBe(original);
        expect(merged.TypeAttributes).toEqual({
            stage: 'approved',
            count: 1,
            nested: { keep: true },
            reviewer: 'person-42',
            flags: ['fast-track'],
        });
        expect(merged.SchemaVersion).toBe(1);
        expect(merged.Checklist).toEqual(original.Checklist);
        expect(merged.DisplayOptions).toEqual(original.DisplayOptions);

        // Original and patch remain untouched
        expect(original.TypeAttributes?.['stage']).toBe('intake');
        expect(original.TypeAttributes?.['reviewer']).toBeUndefined();

        // Mutating merged does not mutate original or patch
        (merged.TypeAttributes!['flags'] as string[]).push('extra');
        expect(patch['flags']).toEqual(['fast-track']);
    });

    it('MergeTaskConfiguration merges partial patches across TypeAttributes, Checklist, DisplayOptions, and SchemaVersion', () => {
        const base: TaskConfiguration = {
            SchemaVersion: 1,
            TypeAttributes: { region: 'NA', priorityTier: 2 },
            Checklist: [{ ID: '1', Title: 'A', Completed: false }],
            DisplayOptions: { ShowStandardFieldsToggle: true, HideDescription: false },
        };

        const next = MergeTaskConfiguration(base, {
            TypeAttributes: { priorityTier: 1, escalated: true },
            Checklist: [
                { ID: '1', Title: 'A', Completed: true },
                { ID: '2', Title: 'B', Completed: false },
            ],
            DisplayOptions: { HideDescription: true },
        });

        expect(next.SchemaVersion).toBe(1);
        expect(next.TypeAttributes).toEqual({ region: 'NA', priorityTier: 1, escalated: true });
        expect(next.Checklist).toHaveLength(2);
        expect(next.Checklist?.[0].Completed).toBe(true);
        expect(next.DisplayOptions).toEqual({ ShowStandardFieldsToggle: true, HideDescription: true });

        // Base remains completely unchanged
        expect(base.TypeAttributes).toEqual({ region: 'NA', priorityTier: 2 });
        expect(base.Checklist).toHaveLength(1);
        expect(base.DisplayOptions).toEqual({ ShowStandardFieldsToggle: true, HideDescription: false });
    });

    it('handles deeply nested valid JSON in TypeAttributes iteratively for both parse and serialize without stack overflow (M5/L6)', () => {
        const depth = 5000;
        const deepRaw = `{"TypeAttributes":{"deep":${'{"a":'.repeat(depth)}1${'}'.repeat(depth)}}}`;
        const parsed = ParseTaskConfiguration(deepRaw);
        expect(parsed.TypeAttributes).toBeDefined();
        expect(typeof parsed.TypeAttributes?.['deep']).toBe('object');

        // Iterative serialization must also succeed without stack overflow and round-trip cleanly
        const serialized = SerializeTaskConfiguration(parsed);
        expect(serialized).toBe(deepRaw);
    });

    it('rejects circular object references while preserving repeated non-cyclic DAG references (M8)', () => {
        const shared: Record<string, TaskJsonValue> = { label: 'shared-leaf' };
        const cyclic: Record<string, TaskJsonValue> = {
            firstRef: shared,
            secondRef: shared,
        };
        cyclic['self'] = cyclic;

        const merged = MergeTaskTypeAttributes({}, { root: cyclic });
        const root = merged.TypeAttributes?.['root'] as Record<string, TaskJsonValue>;
        expect(root['firstRef']).toEqual({ label: 'shared-leaf' });
        expect(root['secondRef']).toEqual({ label: 'shared-leaf' });
        expect(root['self']).toBeUndefined();

        const json = SerializeTaskConfiguration(merged);
        expect(ParseTaskConfiguration(json)).toEqual(merged);
    });
});
