import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ViewChild,
} from '@angular/core';
import { RegisterClass } from '@memberjunction/global';
import {
    BaseDashboardPart,
    BuildWidgetDiscoveryFromCompiledClass,
    type WidgetDiscoveryMetadata,
} from '@memberjunction/ng-dashboard-viewer';
import { TaskOrchestrationService } from '@mj-biz-apps/tasks-core';
import {
    TASK_APPROVALS_WAITING_WIDGET_KEY,
    TASK_APPROVALS_WAITING_WIDGET_METADATA,
    TaskApprovalsWaitingWidgetComponent,
    type TaskDashboardWidgetBase,
    type TaskWidgetActionEvent,
    type TaskWidgetApproveActionEvent,
    type TaskWidgetRejectActionEvent,
    type TaskWidgetSizeClass,
} from '@mj-biz-apps/tasks-ng-widgets';
import { ResolveCurrentPersonID } from '../current-person';
import { TaskDashboardWidgetPartBase } from './task-dashboard-widget-part-base';

/**
 * Compiled `BaseDashboardPart` host wrapper for the "Approvals waiting on me" dashboard widget.
 *
 * Registered under `BaseDashboardPart` with key `'BizAppsTasks.ApprovalsWaitingWidget'` so
 * MJ Explorer's `ComponentPartComponent` resolves, mounts, and renders `<mjt-approvals-waiting-widget>`
 * with full `WidgetHostProps`, navigation, and approval decision orchestration.
 */
@RegisterClass(BaseDashboardPart, TASK_APPROVALS_WAITING_WIDGET_KEY)
@Component({
    selector: 'bizapps-approvals-waiting-widget-part',
    standalone: true,
    imports: [TaskApprovalsWaitingWidgetComponent],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <mjt-approvals-waiting-widget
            #widget
            [SurfaceKind]="SurfaceKind"
            [SizeClass]="SizeClass"
            [PlacementId]="PlacementId"
            [HostContext]="HostContext"
            [ReadOnly]="IsReadOnly"
            [Title]="WidgetTitle"
            [QueryInput]="QueryInput"
            [MaxVisibleItems]="MaxVisibleItems"
            [DataService]="DataService"
            (recordOpenRequested)="OnRecordOpenRequested($event)"
            (actionRequested)="OnActionRequested($event)">
        </mjt-approvals-waiting-widget>
    `,
    styles: [`
        :host {
            display: block;
            width: 100%;
            height: 100%;
        }
    `],
})
export class TaskApprovalsWaitingWidgetPartComponent extends TaskDashboardWidgetPartBase {
    public static readonly WidgetDiscoveryMetadata: WidgetDiscoveryMetadata =
        BuildWidgetDiscoveryFromCompiledClass(TASK_APPROVALS_WAITING_WIDGET_KEY, {
            Name: TASK_APPROVALS_WAITING_WIDGET_METADATA.name,
            Title: TASK_APPROVALS_WAITING_WIDGET_METADATA.title,
            Description: TASK_APPROVALS_WAITING_WIDGET_METADATA.description,
            Icon: TASK_APPROVALS_WAITING_WIDGET_METADATA.icon,
            SupportedSurfaces: [...TASK_APPROVALS_WAITING_WIDGET_METADATA.supportedSurfaces],
            DefaultSizeClass: 'md',
            DefaultColSpan: TASK_APPROVALS_WAITING_WIDGET_METADATA.defaultColSpan,
            DefaultRowSpan: TASK_APPROVALS_WAITING_WIDGET_METADATA.defaultRowSpan,
            SelfHeaded: true,
            ApplicationName: 'Tasks',
            ApplicationIcon: 'fa-solid fa-list-check',
            Category: 'Tasks',
            Properties: [
                {
                    name: 'maxVisibleItems',
                    type: 'number',
                    required: false,
                    description: 'Optional maximum number of pending approvals displayed.',
                },
                {
                    name: 'horizonDays',
                    type: 'number',
                    required: false,
                    description: 'Optional lookahead horizon in days.',
                },
                {
                    name: 'organizationId',
                    type: 'string',
                    required: false,
                    description: 'Optional organization ID filter.',
                },
            ],
            Events: [
                {
                    name: 'taskSelected',
                    description: 'Fired when the user opens an approval task.',
                    parameters: [{ name: 'taskId', type: 'string', description: 'Selected task ID.' }],
                },
                {
                    name: 'approvalDecided',
                    description: 'Fired after an approve or reject decision is recorded.',
                    parameters: [
                        { name: 'taskId', type: 'string', description: 'Decided task ID.' },
                        { name: 'outcomeCode', type: 'string', description: 'Recorded outcome code.' },
                    ],
                },
            ],
            SettingsSchema: {
                type: 'object',
                title: 'Approvals Waiting on Me Settings',
                properties: {
                    maxVisibleItems: {
                        type: 'number',
                        title: 'Maximum approvals shown',
                    },
                    horizonDays: {
                        type: 'number',
                        title: 'Horizon (days)',
                    },
                },
                additionalProperties: false,
            },
        });

    @ViewChild('widget') public WidgetComponent?: TaskApprovalsWaitingWidgetComponent;

    protected readonly defaultTitle = TASK_APPROVALS_WAITING_WIDGET_METADATA.title;
    protected readonly defaultSizeClass: TaskWidgetSizeClass = 'md';

    private readonly orchestration = new TaskOrchestrationService();
    private readonly pendingDecisionTaskIds = new Set<string>();

    constructor(cdr: ChangeDetectorRef) {
        super(cdr);
    }

    /** Optional cap on visible approval rows configured via user settings or panel props. */
    public get MaxVisibleItems(): number | null {
        return this.readPositiveIntSetting('maxVisibleItems');
    }

    protected override getInnerWidget(): TaskDashboardWidgetBase | undefined {
        return this.WidgetComponent;
    }

    /** Routes upward `open`, `approve`, and `reject` intents from `<mjt-approvals-waiting-widget>`. */
    public OnActionRequested(event: TaskWidgetActionEvent): void {
        if (event.action === 'open') {
            this.EmitPartEvent('taskSelected', { taskId: event.taskId });
            this.OnOpenTaskById(event.taskId, event.entityName);
            return;
        }
        void this.recordApprovalDecision(event);
    }

    private async recordApprovalDecision(
        event: TaskWidgetApproveActionEvent | TaskWidgetRejectActionEvent,
    ): Promise<void> {
        if (this.pendingDecisionTaskIds.has(event.taskId)) {
            return;
        }
        this.pendingDecisionTaskIds.add(event.taskId);
        try {
            let decidedByPersonId: string | undefined;
            try {
                const resolved = await ResolveCurrentPersonID(this.ProviderToUse?.CurrentUser);
                if (resolved) {
                    decidedByPersonId = resolved;
                }
            } catch {
                // Server derives acting person from contextUser when not explicitly supplied
            }

            await this.orchestration.RecordDecision(
                {
                    TaskID: event.taskId,
                    OutcomeCode: event.outcomeCode,
                    DecidedByPersonID: decidedByPersonId,
                    Notes: event.notes ?? undefined,
                },
                this.ProviderToUse?.CurrentUser,
                this.getRunViewCapableProvider(),
            );

            this.EffectiveDataService.invalidate();
            await this.EffectiveDataService.refresh(true, this.QueryInput);
            this.EmitPartEvent('approvalDecided', {
                taskId: event.taskId,
                outcomeCode: event.outcomeCode,
            });
            this.emitDataChanged(event);
            const verb = event.action === 'approve' ? 'Approved' : 'Rejected';
            this.NotifyHost(`${verb} "${event.item.Name}"`, 'success');
        } catch (err) {
            const message = err instanceof Error ? err.message : 'Unable to record approval decision.';
            this.NotifyHost(message, 'error', 5000);
        } finally {
            this.pendingDecisionTaskIds.delete(event.taskId);
            this.cdr?.markForCheck();
        }
    }
}
