import { describe, expect, it } from 'vitest';
import {
    FormatTaskDate,
    TaskPriorityBadgeTone,
    TaskPriorityChipClass,
    TaskProgressLabel,
    TaskRiskHealthBadgeTone,
    TaskRiskSeverityBadgeTone,
    TaskStatusBadgeTone,
    TaskStatusChipClass,
} from './task-form.helpers';

describe('task-form.helpers primitive badge-tone & formatting helpers', () => {
    it('maps all Task Status values and unmapped/null boundary inputs via TaskStatusBadgeTone', () => {
        expect(TaskStatusBadgeTone('Completed')).toBe('success');
        expect(TaskStatusBadgeTone('InProgress')).toBe('info');
        expect(TaskStatusBadgeTone('Blocked')).toBe('error');
        expect(TaskStatusBadgeTone('Cancelled')).toBe('neutral');
        expect(TaskStatusBadgeTone('Open')).toBe('neutral');
        expect(TaskStatusBadgeTone(null)).toBe('neutral');
        expect(TaskStatusBadgeTone(undefined)).toBe('neutral');
        expect(TaskStatusBadgeTone('CustomUnmapped')).toBe('neutral');
    });

    it('maps all Task Priority values and unmapped/null boundary inputs via TaskPriorityBadgeTone', () => {
        expect(TaskPriorityBadgeTone('Critical')).toBe('warning');
        expect(TaskPriorityBadgeTone('High')).toBe('warning');
        expect(TaskPriorityBadgeTone('Medium')).toBe('neutral');
        expect(TaskPriorityBadgeTone('Low')).toBe('neutral');
        expect(TaskPriorityBadgeTone(null)).toBe('neutral');
        expect(TaskPriorityBadgeTone(undefined)).toBe('neutral');
        expect(TaskPriorityBadgeTone('UrgentUnmapped')).toBe('neutral');
    });

    it('maps all TaskRiskHealthStatus values and unmapped/null boundary inputs via TaskRiskHealthBadgeTone', () => {
        expect(TaskRiskHealthBadgeTone('OnTrack')).toBe('success');
        expect(TaskRiskHealthBadgeTone('Completed')).toBe('success');
        expect(TaskRiskHealthBadgeTone('AtRisk')).toBe('warning');
        expect(TaskRiskHealthBadgeTone('OffTrack')).toBe('error');
        expect(TaskRiskHealthBadgeTone('Paused')).toBe('neutral');
        expect(TaskRiskHealthBadgeTone(null)).toBe('info');
        expect(TaskRiskHealthBadgeTone(undefined)).toBe('info');
        expect(TaskRiskHealthBadgeTone('UnmappedHealth')).toBe('info');
    });

    it('maps all TaskRiskSeverity values and unmapped/null boundary inputs via TaskRiskSeverityBadgeTone', () => {
        expect(TaskRiskSeverityBadgeTone('critical')).toBe('error');
        expect(TaskRiskSeverityBadgeTone('high')).toBe('error');
        expect(TaskRiskSeverityBadgeTone('medium')).toBe('warning');
        expect(TaskRiskSeverityBadgeTone('low')).toBe('info');
        expect(TaskRiskSeverityBadgeTone(null)).toBe('neutral');
        expect(TaskRiskSeverityBadgeTone(undefined)).toBe('neutral');
        expect(TaskRiskSeverityBadgeTone('extreme')).toBe('neutral');
    });

    it('preserves legacy chip class, date placeholder, and progress rounding helpers', () => {
        expect(TaskStatusChipClass('Completed')).toContain('--ok');
        expect(TaskStatusChipClass('Blocked')).toContain('--error');
        expect(TaskPriorityChipClass('Critical')).toContain('--warn');
        expect(TaskPriorityChipClass('Low')).toContain('--muted');
        expect(FormatTaskDate(null)).toBe('—');
        expect(FormatTaskDate(undefined)).toBe('—');
        expect(TaskProgressLabel(64.6)).toBe('65%');
        expect(TaskProgressLabel(null)).toBe('0%');
    });
});
