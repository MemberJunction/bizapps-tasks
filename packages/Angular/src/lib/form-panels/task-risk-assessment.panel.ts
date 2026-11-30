import { ChangeDetectionStrategy, Component } from '@angular/core';
import { CommonModule } from '@angular/common';
import { RegisterClassEx } from '@memberjunction/global';
import { BaseFormPanel, BaseFormsModule } from '@memberjunction/ng-base-forms';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJRowComponent,
    MJRowContentDirective,
    MJRowTrailingDirective,
    MJStatTileComponent,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import {
    ParseTaskRiskItems,
    TASK_RISK_ASSESSMENT_ENTITY,
    type TaskRiskHealthStatus,
    type TaskRiskItem,
    type TaskRiskSeverity,
    type mjBizAppsTasksTaskRiskAssessmentEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    TaskRiskHealthBadgeTone,
    TaskRiskSeverityBadgeTone,
    type FormPanelBadgeTone,
} from './task-form.helpers';

/**
 * Form panel contributing a structured Risk Assessment Summary and typed Risks breakdown
 * into the `MJ_BizApps_Tasks: Task Risk Assessments` form (`slot: 'before-fields'`).
 *
 * Composes `@memberjunction/ui-primitives-core/angular` (`mj-surface`, `mj-card`, `mj-stat-tile`,
 * `mj-row`, `mj-badge`) with strictly semantic `--mj-*` CSS design tokens,
 * `ChangeDetectionStrategy.OnPush`, and strongly typed entity property accessors.
 */
@RegisterClassEx(BaseFormPanel, {
    key: 'form-panel:TaskRiskAssessments:risks',
    metadata: {
        entity: TASK_RISK_ASSESSMENT_ENTITY,
        slot: 'before-fields',
        sortKey: 100,
        contributionKey: 'risks',
    },
})
@Component({
    selector: 'mjt-task-risk-assessment-panel',
    standalone: true,
    imports: [
        CommonModule,
        BaseFormsModule,
        MJSurfaceComponent,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJStatTileComponent,
        MJRowComponent,
        MJRowContentDirective,
        MJRowTrailingDirective,
        MJBadgeComponent,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mj-surface Level="bare" [Frameless]="true" Padding="none">
            <mj-card
                class="mjt-risk-panel"
                Level="elevated"
                Elevation="none"
                Padding="md"
                Gap="sm"
                aria-label="Task Risk Assessment Summary">
                <header mjCardHeader class="mjt-risk-panel__header">
                    <div class="mjt-risk-panel__title-group">
                        <i class="fa-solid fa-shield-halved mjt-risk-panel__icon" aria-hidden="true"></i>
                        <h2 class="mjt-risk-panel__title">Risk &amp; Forecast Summary</h2>
                    </div>
                    <mj-badge
                        [Tone]="HealthTone"
                        Variant="subtle"
                        Size="sm"
                        [Pill]="true"
                        [attr.data-health]="HealthStatus"
                        [AriaLabel]="'Health status: ' + HealthStatusLabel">
                        {{ HealthStatusLabel }}
                    </mj-badge>
                </header>

                <div mjCardBody class="mjt-risk-panel__body">
                    <div class="mjt-risk-panel__metrics">
                        <mj-stat-tile
                            class="mjt-metric-card"
                            Level="sunken"
                            Elevation="none"
                            Size="xs"
                            Label="Forecast Completion"
                            [Value]="ForecastDateLabel">
                        </mj-stat-tile>
                        <mj-stat-tile
                            class="mjt-metric-card"
                            Level="sunken"
                            Elevation="none"
                            Size="xs"
                            Label="Forecast Confidence"
                            [Value]="ConfidenceLabel">
                        </mj-stat-tile>
                        <mj-stat-tile
                            class="mjt-metric-card"
                            Level="sunken"
                            Elevation="none"
                            Size="xs"
                            Label="ML Breach Probability"
                            [Value]="BreachProbabilityLabel">
                        </mj-stat-tile>
                        <mj-stat-tile
                            class="mjt-metric-card"
                            Level="sunken"
                            Elevation="none"
                            Size="xs"
                            Label="AI Run Cost"
                            [Value]="CostLabel">
                        </mj-stat-tile>
                    </div>

                    <div class="mjt-risk-panel__list">
                        <div class="mjt-risk-panel__list-header">
                            <h3 class="mjt-risk-panel__subtitle">Identified Risks ({{ ParsedRisks.length }})</h3>
                            @if (TokensLabel) {
                                <span class="mjt-risk-panel__tokens">{{ TokensLabel }}</span>
                            }
                        </div>

                        @if (ParsedRisks.length === 0) {
                            <p class="mjt-risk-panel__empty">
                                No structured risk items recorded for this assessment.
                            </p>
                        } @else {
                            <ul class="mjt-risk-items">
                                @for (risk of ParsedRisks; track risk.kind + '-' + $index) {
                                    <li class="mjt-risk-item">
                                        <mj-row class="mjt-risk-item__row" Density="xs" [Interactive]="false">
                                            <span mjRowContent class="mjt-risk-item__kind">{{ risk.kind }}</span>
                                            <span mjRowTrailing>
                                                <mj-badge
                                                    [Tone]="SeverityTone(risk.severity)"
                                                    Variant="subtle"
                                                    Size="xs"
                                                    [Pill]="true"
                                                    [attr.data-severity]="risk.severity">
                                                    {{ SeverityLabel(risk.severity) }}
                                                </mj-badge>
                                            </span>
                                        </mj-row>
                                        <p class="mjt-risk-item__mitigation">{{ risk.suggestedMitigation }}</p>
                                        @if (risk.evidenceLinks.length > 0) {
                                            <div class="mjt-risk-item__evidence">
                                                @for (link of risk.evidenceLinks; track link) {
                                                    <mj-badge Tone="info" Variant="outline" Size="xs">{{ link }}</mj-badge>
                                                }
                                            </div>
                                        }
                                    </li>
                                }
                            </ul>
                        }
                    </div>
                </div>
            </mj-card>
        </mj-surface>
    `,
    styles: [`
        :host {
            display: block;
            margin-bottom: var(--mj-space-4);
        }

        .mjt-risk-panel {
            color: var(--mj-text-primary);
            font-family: var(--mj-font-family);
        }

        .mjt-risk-panel__header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-3);
        }

        .mjt-risk-panel__title-group {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2);
        }

        .mjt-risk-panel__icon {
            color: var(--mj-brand-primary);
            font-size: var(--mj-text-base);
        }

        .mjt-risk-panel__title {
            margin: 0;
            font-size: var(--mj-text-base);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
        }

        .mjt-risk-panel__header mj-badge {
            --mj-badge-min-height: 21px;
            --mj-badge-padding-inline: 10px;
        }

        .mjt-risk-panel__body {
            gap: var(--mj-space-3);
        }

        .mjt-risk-panel__metrics {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
            gap: var(--mj-space-2);
        }

        .mjt-metric-card {
            --mj-stat-tile-padding: var(--mj-space-2) var(--mj-space-3);
            --mj-stat-tile-bg: var(--mj-bg-surface-sunken);
            --mj-stat-tile-border: var(--mj-border-subtle);
            --mj-metric-xs-font-size: var(--mj-text-sm);
            --mj-metric-min-height: 0;
        }

        :host ::ng-deep .mjt-metric-card .mj-metric {
            border: 0;
            min-height: 0;
        }

        :host ::ng-deep .mjt-metric-card .mj-metric-label {
            line-height: 15px;
        }

        :host ::ng-deep .mjt-metric-card .mj-metric-value {
            line-height: 17px;
        }

        .mjt-risk-panel__list {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2);
            border-top: 1px solid var(--mj-border-subtle);
            padding-top: var(--mj-space-3);
        }

        .mjt-risk-panel__list-header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: var(--mj-space-2);
        }

        .mjt-risk-panel__subtitle {
            margin: 0;
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-secondary);
        }

        .mjt-risk-panel__tokens {
            font-size: var(--mj-text-xs);
            color: var(--mj-text-muted);
            font-family: var(--mj-font-family-mono);
        }

        .mjt-risk-panel__empty {
            margin: 0;
            font-size: var(--mj-text-sm);
            color: var(--mj-text-muted);
        }

        .mjt-risk-items {
            list-style: none;
            margin: 0;
            padding: 0;
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-2);
        }

        .mjt-risk-item {
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-md);
            padding: var(--mj-space-3);
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-1);
        }

        .mjt-risk-item__row {
            padding: 0;
            min-height: 0;
            border: 0;
        }

        .mjt-risk-item__row mj-badge {
            --mj-badge-xs-min-height: 19px;
            border-width: 0;
        }

        .mjt-risk-item__kind {
            font-size: var(--mj-text-sm);
            font-weight: var(--mj-font-semibold);
            color: var(--mj-text-primary);
        }

        .mjt-risk-item__mitigation {
            margin: 0;
            font-size: var(--mj-text-sm);
            color: var(--mj-text-secondary);
            line-height: 1.45;
        }

        .mjt-risk-item__evidence {
            display: flex;
            flex-wrap: wrap;
            gap: 6px;
            margin-top: 2px;
        }
    `],
})
export class TaskRiskAssessmentRisksPanel extends BaseFormPanel<mjBizAppsTasksTaskRiskAssessmentEntity> {
    public get HealthStatus(): TaskRiskHealthStatus {
        return this.Record?.HealthStatus ?? 'OnTrack';
    }

    public get HealthStatusLabel(): string {
        switch (this.HealthStatus) {
            case 'AtRisk':
                return 'At Risk';
            case 'OffTrack':
                return 'Off Track';
            case 'Completed':
                return 'Completed';
            case 'Paused':
                return 'Paused';
            default:
                return 'On Track';
        }
    }

    public get HealthTone(): FormPanelBadgeTone {
        return TaskRiskHealthBadgeTone(this.Record?.HealthStatus);
    }

    public get ForecastDateLabel(): string {
        const dt = this.Record?.ForecastCompletionDate;
        if (!dt) {
            return 'Not forecasted';
        }
        const parsed = dt instanceof Date ? dt : new Date(dt);
        return Number.isNaN(parsed.getTime()) ? 'Not forecasted' : parsed.toISOString().slice(0, 10);
    }

    public get ConfidenceLabel(): string {
        const score = this.Record?.ForecastConfidence;
        return score == null ? '—' : `${Math.round(score)}%`;
    }

    public get BreachProbabilityLabel(): string {
        const prob = this.Record?.MLBreachProbability;
        return prob == null ? '—' : `${(prob * 100).toFixed(1)}%`;
    }

    public get CostLabel(): string {
        const cost = this.Record?.TotalCostUSD;
        return cost == null ? '—' : `$${cost.toFixed(4)}`;
    }

    public get TokensLabel(): string | null {
        const prompt = this.Record?.PromptTokens;
        const completion = this.Record?.CompletionTokens;
        if (prompt == null && completion == null) {
            return null;
        }
        return `${prompt ?? 0} in / ${completion ?? 0} out tokens`;
    }

    public get ParsedRisks(): TaskRiskItem[] {
        return ParseTaskRiskItems(this.Record?.Risks);
    }

    public SeverityLabel(severity: TaskRiskSeverity): string {
        return severity.toUpperCase();
    }

    public SeverityTone(severity: TaskRiskSeverity | string | null | undefined): FormPanelBadgeTone {
        return TaskRiskSeverityBadgeTone(severity);
    }
}
