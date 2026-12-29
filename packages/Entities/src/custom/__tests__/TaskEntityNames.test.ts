import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { BaseEntity } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import {
    TASK_ENTITY_NAMES,
    TASK_RISK_ASSESSMENT_ENTITY,
    type TaskEntityKey,
    type TaskEntityName,
} from '../../index.js';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const GENERATED_ENTITIES_PATH = resolve(__dirname, '../../generated/entities/__mj_BizAppsTasks.ts');

interface GeneratedEntityRegistration {
    key: string;
    className: string;
    entityName: string;
}

function readGeneratedEntityRegistrations(): GeneratedEntityRegistration[] {
    const source = readFileSync(GENERATED_ENTITIES_PATH, 'utf8');
    const pattern = /@RegisterClass\(BaseEntity,\s*'([^']+)'\)\s*export class (\w+)/g;
    const rows: GeneratedEntityRegistration[] = [];
    let match: RegExpExecArray | null;
    while ((match = pattern.exec(source)) !== null) {
        const entityName = match[1];
        const className = match[2];
        const key = className.replace(/^mjBizAppsTasks/, '').replace(/Entity$/, '');
        rows.push({ key, className, entityName });
    }
    return rows;
}

describe('TASK_ENTITY_NAMES (@mj-biz-apps/tasks-entities)', () => {
    it('exports TASK_ENTITY_NAMES from the package barrel with expected core entity names', () => {
        expect(TASK_ENTITY_NAMES).toBeDefined();

        expect(TASK_ENTITY_NAMES.Task).toBe('MJ_BizApps_Tasks: Tasks');
        expect(TASK_ENTITY_NAMES.TaskLink).toBe('MJ_BizApps_Tasks: Task Links');
        expect(TASK_ENTITY_NAMES.TaskType).toBe('MJ_BizApps_Tasks: Task Types');
        expect(TASK_ENTITY_NAMES.TaskTypeStatus).toBe('MJ_BizApps_Tasks: Task Type Status');
        expect(TASK_ENTITY_NAMES.TaskCategory).toBe('MJ_BizApps_Tasks: Task Categories');
        expect(TASK_ENTITY_NAMES.TaskAssignment).toBe('MJ_BizApps_Tasks: Task Assignments');
        expect(TASK_ENTITY_NAMES.TaskDependency).toBe('MJ_BizApps_Tasks: Task Dependencies');
        expect(TASK_ENTITY_NAMES.TaskActivity).toBe('MJ_BizApps_Tasks: Task Activities');
        expect(TASK_ENTITY_NAMES.TaskCheckIn).toBe('MJ_BizApps_Tasks: Task Check Ins');
        expect(TASK_ENTITY_NAMES.TaskDecision).toBe('MJ_BizApps_Tasks: Task Decisions');
        expect(TASK_ENTITY_NAMES.TaskDecisionOutcome).toBe('MJ_BizApps_Tasks: Task Decision Outcomes');
        expect(TASK_ENTITY_NAMES.TaskComment).toBe('MJ_BizApps_Tasks: Task Comments');
        expect(TASK_ENTITY_NAMES.TaskRiskAssessment).toBe('MJ_BizApps_Tasks: Task Risk Assessments');
        expect(TASK_ENTITY_NAMES.Meeting).toBe('MJ_BizApps_Tasks: Meetings');
        expect(TASK_ENTITY_NAMES.MeetingNote).toBe('MJ_BizApps_Tasks: Meeting Notes');
        expect(TASK_ENTITY_NAMES.Timesheet).toBe('MJ_BizApps_Tasks: Timesheets');
        expect(TASK_ENTITY_NAMES.WorkReport).toBe('MJ_BizApps_Tasks: Work Reports');
    });

    it('matches every generated entity in __mj_BizAppsTasks.ts 1-to-1 with zero drift', () => {
        const generated = readGeneratedEntityRegistrations();
        expect(generated.length).toBeGreaterThan(0);

        const expectedEntries: Record<string, string> = {};
        for (const entry of generated) {
            expectedEntries[entry.key] = entry.entityName;
        }

        expect(TASK_ENTITY_NAMES).toEqual(expectedEntries);
        expect(Object.keys(TASK_ENTITY_NAMES).sort()).toEqual(Object.keys(expectedEntries).sort());
    });

    it('contains only unique, non-empty MJ_BizApps_Tasks entity names registered in ClassFactory', () => {
        const values = Object.values(TASK_ENTITY_NAMES);
        const uniqueValues = new Set(values);
        expect(uniqueValues.size).toBe(values.length);

        const factory = MJGlobal.Instance.ClassFactory;
        for (const entityName of values) {
            expect(entityName.startsWith('MJ_BizApps_Tasks: ')).toBe(true);
            const registration = factory.GetRegistration(BaseEntity, entityName);
            expect(registration, `Expected ClassFactory registration for '${entityName}'`).toBeDefined();
        }
    });

    it('keeps legacy TASK_RISK_ASSESSMENT_ENTITY alias identical to TASK_ENTITY_NAMES.TaskRiskAssessment', () => {
        expect(TASK_RISK_ASSESSMENT_ENTITY).toBe(TASK_ENTITY_NAMES.TaskRiskAssessment);
    });

    it('exposes strongly-typed TaskEntityKey and TaskEntityName unions', () => {
        const key: TaskEntityKey = 'Task';
        const name: TaskEntityName = TASK_ENTITY_NAMES[key];
        expect(name).toBe('MJ_BizApps_Tasks: Tasks');
    });
});
