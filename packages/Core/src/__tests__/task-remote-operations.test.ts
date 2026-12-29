import { existsSync, readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { BaseRemotableOperation } from '@memberjunction/core';
import {
    TASKS_BULK_UPDATE_OP_KEY,
    TASKS_GET_MY_DAY_OP_KEY,
    TASKS_INSTANTIATE_TEMPLATE_OP_KEY,
    TASKS_RUN_RECURRING_PLAYBOOKS_OP_KEY,
    TasksGetMyDayOperation,
    type TaskUrgencyCounts,
    type TasksGetMyDayInput,
    type TasksGetMyDayOutput,
    type TasksGetMyDayTaskItem,
} from '../index.js';

interface RemoteOperationMetadataEntry {
    fields: {
        Name: string;
        OperationKey: string;
        CategoryID: string;
        Description: string;
        InputTypeName: string;
        InputTypeDefinition: string;
        InputTypeIsArray: boolean;
        OutputTypeName: string;
        OutputTypeDefinition: string;
        OutputTypeIsArray: boolean;
        ExecutionMode: string;
        RequiresSystemUser: boolean;
        GenerationType: string;
        CodeApprovalStatus: string;
        Status: string;
    };
    primaryKey: {
        ID: string;
    };
}

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(here, '../../../..');
const remoteOpsDir = resolve(repoRoot, 'metadata/remote-operations');
const remoteOpsJsonPath = resolve(remoteOpsDir, '.tasks-remote-operations.json');

describe('BizAppsTasks.GetMyDay Remote Operation Contract', () => {
    it('defines stable operation keys and exports TasksGetMyDayOperation from package root', () => {
        expect(TASKS_GET_MY_DAY_OP_KEY).toBe('BizAppsTasks.GetMyDay');
        expect(TASKS_BULK_UPDATE_OP_KEY).toBe('BizAppsTasks.BulkUpdateTasks');
        expect(TASKS_INSTANTIATE_TEMPLATE_OP_KEY).toBe('BizAppsTasks.InstantiateTemplate');
        expect(TASKS_RUN_RECURRING_PLAYBOOKS_OP_KEY).toBe('BizAppsTasks.RunRecurringPlaybooks');
    });

    it('TasksGetMyDayOperation extends BaseRemotableOperation with read-only metadata wiring', () => {
        const op = new TasksGetMyDayOperation();

        expect(op).toBeInstanceOf(BaseRemotableOperation);
        expect(op.OperationKey).toBe('BizAppsTasks.GetMyDay');
        expect(op.ExecutionMode).toBe('Sync');
        expect(op.RequiresSystemUser).toBe(false);
        expect(op.GrantsServerWriteAuthority).toBe(false);
        expect(op.DisallowMagicLinkScope).toBe(false);
        expect(op.AuthorizedWriteEntities).toBeUndefined();
        expect(op.ExposeAsAgentTool).toBe(true);
        expect(op.ExposeAsMCPTool).toBe(true);
        expect(op.ToolDescription).toContain('My Day');
        expect(op.GetScopeResourceIds({})).toEqual(['BizAppsTasks.GetMyDay']);
    });

    it('supports strongly-typed input/output payloads aligned with TaskUrgencyCounts', () => {
        const emptyInput: TasksGetMyDayInput = {};
        const scopedInput: TasksGetMyDayInput = {
            HorizonDays: 14,
            MaxItems: 25,
            OrganizationID: '11111111-1111-4111-8111-111111111111',
            OrganizationName: null,
        };
        expect(emptyInput).toEqual({});
        expect(scopedInput.HorizonDays).toBe(14);
        expect(scopedInput.MaxItems).toBe(25);

        const sampleItem: TasksGetMyDayTaskItem = {
            ID: '22222222-2222-4222-8222-222222222222',
            Name: 'Approve Q4 Vendor Contract',
            Status: 'Open',
            Priority: 'High',
            Visibility: 'Team',
            DueAt: '2026-11-28T17:00:00.000Z',
            PercentComplete: 0,
            TypeID: '33333333-3333-4333-8333-333333333333',
            Type: 'Approval Request',
            Category: 'Legal',
            OrganizationID: '11111111-1111-4111-8111-111111111111',
            Organization: 'Acme Enterprise Corp',
            ParentID: null,
            BlockedReason: null,
            HealthStatus: 'OnTrack',
            PredictedSLARiskBand: 'Medium',
            IsApproval: true,
            DeepLink: '/app/tasks/22222222-2222-4222-8222-222222222222',
        };

        const output: TasksGetMyDayOutput = {
            ApprovalsWaitingOnMe: [sampleItem],
            DueToday: [],
            Overdue: [],
            Upcoming: [],
            WaitingOnOthers: [],
            UrgencyCounts: {
                Overdue: 0,
                DueToday: 0,
                Upcoming: 0,
                Blocked: 0,
                WaitingOnOthers: 0,
                PendingApprovals: 1,
                SlaAtRisk: 0,
            },
            CallerPersonID: '44444444-4444-4444-8444-444444444444',
            ResolvedOrganization: {
                ID: '11111111-1111-4111-8111-111111111111',
                Name: 'Acme Enterprise Corp',
            },
            AsOfIso: '2026-11-28T12:00:00.000Z',
        };

        // UrgencyCounts must remain structurally compatible with TaskUrgencyCounts widgets
        const widgetCounts: TaskUrgencyCounts = output.UrgencyCounts;
        expect(widgetCounts.PendingApprovals).toBe(1);
        expect(output.ApprovalsWaitingOnMe).toHaveLength(1);
        expect(output.ResolvedOrganization?.Name).toBe('Acme Enterprise Corp');
        expect(output.CallerPersonID).toBe('44444444-4444-4444-8444-444444444444');
        expect(output.AsOfIso).toBe('2026-11-28T12:00:00.000Z');
    });

    it('registers BizAppsTasks.GetMyDay in .tasks-remote-operations.json matching BulkUpdateTasks conventions', () => {
        expect(existsSync(remoteOpsJsonPath)).toBe(true);
        const entries = JSON.parse(readFileSync(remoteOpsJsonPath, 'utf8')) as RemoteOperationMetadataEntry[];
        expect(Array.isArray(entries)).toBe(true);

        const bulkEntry = entries.find((e) => e.fields.OperationKey === 'BizAppsTasks.BulkUpdateTasks');
        const getMyDayEntry = entries.find((e) => e.fields.OperationKey === 'BizAppsTasks.GetMyDay');

        expect(bulkEntry).toBeDefined();
        expect(getMyDayEntry).toBeDefined();
        if (!bulkEntry || !getMyDayEntry) return;

        // Unique primary key UUID across metadata entries
        const uniqueIds = new Set(entries.map((e) => e.primaryKey.ID));
        expect(uniqueIds.size).toBe(entries.length);

        // Convention parity with BizAppsTasks.BulkUpdateTasks
        expect(getMyDayEntry.fields.CategoryID).toBe(bulkEntry.fields.CategoryID);
        expect(getMyDayEntry.fields.ExecutionMode).toBe(bulkEntry.fields.ExecutionMode);
        expect(getMyDayEntry.fields.RequiresSystemUser).toBe(false);
        expect(getMyDayEntry.fields.GenerationType).toBe(bulkEntry.fields.GenerationType);
        expect(getMyDayEntry.fields.CodeApprovalStatus).toBe(bulkEntry.fields.CodeApprovalStatus);
        expect(getMyDayEntry.fields.Status).toBe(bulkEntry.fields.Status);
        expect(getMyDayEntry.fields.InputTypeIsArray).toBe(false);
        expect(getMyDayEntry.fields.OutputTypeIsArray).toBe(false);
        expect(getMyDayEntry.fields.InputTypeName).toBe('TasksGetMyDayInput');
        expect(getMyDayEntry.fields.OutputTypeName).toBe('TasksGetMyDayOutput');
        expect(getMyDayEntry.fields.InputTypeDefinition).toBe('@file:./types/bizapps-tasks-get-my-day.input.ts');
        expect(getMyDayEntry.fields.OutputTypeDefinition).toBe('@file:./types/bizapps-tasks-get-my-day.output.ts');

        // Both referenced @file targets must exist on disk and align with core interfaces
        const inputRel = getMyDayEntry.fields.InputTypeDefinition.replace(/^@file:/, '');
        const outputRel = getMyDayEntry.fields.OutputTypeDefinition.replace(/^@file:/, '');
        const inputPath = resolve(remoteOpsDir, inputRel);
        const outputPath = resolve(remoteOpsDir, outputRel);

        expect(existsSync(inputPath)).toBe(true);
        expect(existsSync(outputPath)).toBe(true);

        const inputSource = readFileSync(inputPath, 'utf8');
        const outputSource = readFileSync(outputPath, 'utf8');

        // Verbatim emission rule: no import statements, no any/unknown casts
        expect(inputSource).not.toMatch(/^\s*import\s/m);
        expect(outputSource).not.toMatch(/^\s*import\s/m);
        expect(inputSource).not.toMatch(/\bany\b|\bunknown\b/);
        expect(outputSource).not.toMatch(/\bany\b|\bunknown\b/);

        for (const prop of ['HorizonDays', 'MaxItems', 'OrganizationID', 'OrganizationName']) {
            expect(inputSource).toContain(prop);
        }
        expect(inputSource).toContain('export interface TasksGetMyDayInput');

        for (const prop of [
            'ApprovalsWaitingOnMe',
            'DueToday',
            'Overdue',
            'Upcoming',
            'WaitingOnOthers',
            'UrgencyCounts',
            'CallerPersonID',
            'ResolvedOrganization',
            'AsOfIso',
        ]) {
            expect(outputSource).toContain(prop);
        }
        expect(outputSource).toContain('export interface TasksGetMyDayOutput');
        expect(outputSource).toContain('export interface TasksGetMyDayTaskItem');
        expect(outputSource).toContain('export interface TasksGetMyDayUrgencyCounts');
        expect(outputSource).toContain('export interface TasksGetMyDayOrganization');
    });
});
