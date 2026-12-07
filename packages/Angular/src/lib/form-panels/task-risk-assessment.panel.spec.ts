// @vitest-environment jsdom
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseFormComponent, BaseFormPanel } from '@memberjunction/ng-base-forms';
import {
    SerializeTaskRiskItems,
    TASK_RISK_ASSESSMENT_ENTITY,
    type TaskRiskHealthStatus,
    type mjBizAppsTasksTaskRiskAssessmentEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    LoadBizAppsTasksClient,
    mjBizAppsTasksTaskRiskAssessmentFormComponent,
} from '../../public-api';
import { TaskRiskAssessmentRisksPanel } from './task-risk-assessment.panel';

const HERE = dirname(fileURLToPath(import.meta.url));

let testEnvInitialized = false;
function ensureTestEnv(): void {
    if (testEnvInitialized) return;
    TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    testEnvInitialized = true;
}

type RiskRecordStub = Pick<
    mjBizAppsTasksTaskRiskAssessmentEntity,
    | 'HealthStatus'
    | 'ForecastConfidence'
    | 'ForecastCompletionDate'
    | 'MLBreachProbability'
    | 'PromptTokens'
    | 'CompletionTokens'
    | 'TotalCostUSD'
    | 'Risks'
>;

function makeRiskRecord(overrides: Partial<RiskRecordStub> = {}): mjBizAppsTasksTaskRiskAssessmentEntity {
    const base: RiskRecordStub = {
        HealthStatus: 'AtRisk',
        ForecastConfidence: 68,
        ForecastCompletionDate: new Date('2026-12-18T00:00:00.000Z'),
        MLBreachProbability: 0.342,
        PromptTokens: 1500,
        CompletionTokens: 420,
        TotalCostUSD: 0.0234,
        Risks: SerializeTaskRiskItems([
            {
                kind: 'blocked_dependency',
                severity: 'high',
                evidenceLinks: ['task://dep-1'],
                suggestedMitigation: 'Resolve upstream schema approval to unblock downstream tasks.',
            },
        ]),
        ...overrides,
    };
    return base as mjBizAppsTasksTaskRiskAssessmentEntity;
}

describe('TaskRiskAssessmentRisksPanel UI Primitives & Registration', () => {
    beforeAll(() => {
        ensureTestEnv();
    });

    beforeEach(() => {
        TestBed.resetTestingModule();
        TestBed.configureTestingModule({
            imports: [TaskRiskAssessmentRisksPanel],
            providers: [provideZonelessChangeDetection()],
        });
    });

    it('renders bare frameless padding-none mj-surface, mj-card, fa-shield-halved icon, mj-badge, 4 mj-stat-tiles, and mj-row risk items in baseline order', () => {
        const fixture = TestBed.createComponent(TaskRiskAssessmentRisksPanel);
        fixture.componentInstance.Record = makeRiskRecord();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const surface = root.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);

        expect(root.querySelector('mj-card.mjt-risk-panel')).not.toBeNull();
        expect(root.querySelector('.mjt-risk-panel__icon.fa-solid.fa-shield-halved')).not.toBeNull();

        const healthBadge = root.querySelector('mj-badge[data-health="AtRisk"]');
        expect(healthBadge?.textContent?.trim()).toBe('At Risk');

        const tileLabels = Array.from(root.querySelectorAll('mj-stat-tile .mj-metric-label')).map((el) =>
            el.textContent?.trim(),
        );
        expect(tileLabels).toEqual([
            'Forecast Completion',
            'Forecast Confidence',
            'ML Breach Probability',
            'AI Run Cost',
        ]);

        const tileValues = Array.from(root.querySelectorAll('mj-stat-tile .mj-metric-value')).map((el) =>
            el.textContent?.trim(),
        );
        expect(tileValues).toEqual(['2026-12-18', '68%', '34.2%', '$0.0234']);

        const riskRow = root.querySelector('mj-row.mjt-risk-item__row');
        expect(riskRow).not.toBeNull();
        expect(riskRow?.querySelector('.mjt-risk-item__kind')?.textContent?.trim()).toBe('blocked_dependency');
        const severityBadge = riskRow?.querySelector('mj-badge[data-severity="high"]');
        expect(severityBadge?.textContent?.trim()).toBe('HIGH');
        expect(root.querySelector('.mjt-risk-item__evidence mj-badge')?.textContent?.trim()).toBe('task://dep-1');
    });

    it('handles all HealthStatus variants including null/unmapped fallback and empty placeholders', () => {
        const healthCases: Array<{ status: TaskRiskHealthStatus | null; label: string; expectedTone: string }> = [
            { status: 'OnTrack', label: 'On Track', expectedTone: 'success' },
            { status: 'AtRisk', label: 'At Risk', expectedTone: 'warning' },
            { status: 'OffTrack', label: 'Off Track', expectedTone: 'error' },
            { status: 'Completed', label: 'Completed', expectedTone: 'success' },
            { status: 'Paused', label: 'Paused', expectedTone: 'neutral' },
            { status: null, label: 'On Track', expectedTone: 'info' },
        ];

        for (const item of healthCases) {
            const fixture = TestBed.createComponent(TaskRiskAssessmentRisksPanel);
            const rec = makeRiskRecord({
                HealthStatus: item.status ?? ('OnTrack' as TaskRiskHealthStatus),
            });
            if (item.status === null) {
                Object.defineProperty(rec, 'HealthStatus', { value: null, configurable: true });
            }
            fixture.componentInstance.Record = rec;
            expect(fixture.componentInstance.HealthStatusLabel).toBe(item.label);
            expect(fixture.componentInstance.HealthTone).toBe(item.expectedTone);
            fixture.destroy();
        }

        const unmappedFixture = TestBed.createComponent(TaskRiskAssessmentRisksPanel);
        const unmappedRecord = makeRiskRecord({
            ForecastConfidence: null,
            ForecastCompletionDate: null,
            MLBreachProbability: null,
            PromptTokens: null,
            CompletionTokens: null,
            TotalCostUSD: null,
            Risks: '',
        });
        Object.defineProperty(unmappedRecord, 'HealthStatus', { value: 'UnmappedState', configurable: true });
        unmappedFixture.componentInstance.Record = unmappedRecord;
        unmappedFixture.detectChanges();

        expect(unmappedFixture.componentInstance.HealthTone).toBe('info');
        expect(unmappedFixture.componentInstance.HealthStatusLabel).toBe('On Track');
        const root = unmappedFixture.nativeElement as HTMLElement;
        const values = Array.from(root.querySelectorAll('mj-stat-tile .mj-metric-value')).map((el) =>
            el.textContent?.trim(),
        );
        expect(values).toEqual(['Not forecasted', '—', '—', '—']);
        expect(root.querySelector('.mjt-risk-panel__empty')?.textContent?.trim()).toBe(
            'No structured risk items recorded for this assessment.',
        );
    });

    it('preserves BaseFormPanel and BaseFormComponent ClassFactory parity and --mj-* tokens', () => {
        LoadBizAppsTasksClient();

        const panelReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormPanel,
            'form-panel:TaskRiskAssessments:risks',
        );
        expect(panelReg).toBeDefined();
        expect(panelReg?.SubClass).toBe(TaskRiskAssessmentRisksPanel);
        expect(panelReg?.Metadata?.['entity']).toBe(TASK_RISK_ASSESSMENT_ENTITY);
        expect(panelReg?.Metadata?.['slot']).toBe('before-fields');
        expect(panelReg?.Metadata?.['sortKey']).toBe(100);

        const formReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormComponent,
            TASK_RISK_ASSESSMENT_ENTITY,
        );
        expect(formReg?.SubClass).toBe(mjBizAppsTasksTaskRiskAssessmentFormComponent);

        const source = readFileSync(resolve(HERE, 'task-risk-assessment.panel.ts'), 'utf8');
        expect(source).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
        expect(source).not.toMatch(/\bfa-(?:light|duotone|thin|sharp|kit|regular)\b/);
    });
});
