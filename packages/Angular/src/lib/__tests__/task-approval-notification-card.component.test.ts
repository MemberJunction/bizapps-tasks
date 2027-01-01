import '@angular/compiler';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { MJGlobal, RegisterClass } from '@memberjunction/global';
import {
    BaseTaskApprovalDetailPlugin,
    TASK_APPROVAL_CARD_DRIVER_KEY,
    TaskApprovalDetailPluginRegistry,
    type TaskApprovalDetailContext,
    type TaskApprovalDetailSummary,
    type TaskApprovalNotificationFeedRecord,
    type TaskOrchestrationService,
} from '@mj-biz-apps/tasks-core';

const { runView } = vi.hoisted(() => ({ runView: vi.fn() }));
vi.mock('@memberjunction/core', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/core')>()),
    Metadata: { Provider: { CurrentUser: { ID: 'U-1', Name: 'Dana Approver' } } },
    RunView: class {
        RunView = runView;
    },
}));

vi.mock('../current-person', () => ({
    ResolveCurrentPersonID: vi.fn().mockResolvedValue('P0000000-0000-0000-0000-000000000001'),
}));

import { BaseApprovalSubjectPanel } from '../components/approval-decision-panel/base-approval-subject-panel';
import {
    BaseNotificationCardComponentAnchor,
    BaseTaskApprovalDetailComponent,
    RegisterTaskApprovalNotificationCardComponent,
    ResolveTaskApprovalDetailComponent,
    TaskApprovalNotificationCardComponent,
} from '../notifications/index';

@RegisterClass(BaseTaskApprovalDetailComponent, 'MJ_BizApps_Accounting: Journal Entry Batches')
class MockAccountingDetailComponent extends BaseTaskApprovalDetailComponent {}

@RegisterClass(BaseApprovalSubjectPanel, 'MJ_BizApps_Tasks: Timesheet Approvals')
class MockTimesheetSubjectPanel extends BaseApprovalSubjectPanel {}

function makeNotification(
    overrides: Partial<TaskApprovalNotificationFeedRecord> = {},
): TaskApprovalNotificationFeedRecord {
    return {
        ID: 'N0000000-0000-0000-0000-000000000010',
        UserID: 'U-1',
        Title: 'Approval Requested: JE Batch #202',
        Message: 'Your approval is requested for JE Batch #202.',
        Unread: true,
        ReadAt: null,
        CreatedAt: '2026-12-31T20:00:00.000Z',
        UpdatedAt: null,
        Priority: 'High',
        EffectivePriority: 'High',
        NeedsAction: true,
        ActionCompletedAt: null,
        NotificationTypeID: '8C4F5A21-7D9E-4B83-A1C6-3E9F2D4B7A01',
        NotificationTypeName: 'Task Approval Requested',
        NotificationTypeIcon: 'fa-stamp',
        NotificationTypeColor: '#7B1FA2',
        CardDriverClass: TASK_APPROVAL_CARD_DRIVER_KEY,
        ResourceTypeID: null,
        ResourceTypeName: 'MJ_BizApps_Tasks: Tasks',
        ResourceRecordID: 'A0000000-0000-0000-0000-000000000202',
        ResourceConfiguration: JSON.stringify({
            type: 'task-approval',
            taskId: 'A0000000-0000-0000-0000-000000000202',
            taskName: 'JE Batch #202',
            taskTypeCode: 'APPROVAL_REQUEST',
            taskTypeName: 'Approval Request',
            linkedEntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
            linkedRecordId: 'B0000000-0000-0000-0000-000000000202',
            linkedRecordLabel: 'JE-202',
        }),
        SourceApplicationID: '22541055-8ED4-4850-8ACD-E5EE1887B15B',
        SourceApplicationName: 'Tasks',
        SourceAgentID: null,
        SourceAgentName: null,
        SourceConversationDetailID: null,
        SourceInboxMessageID: null,
        ...overrides,
    };
}

function createCard(): TaskApprovalNotificationCardComponent {
    const cdr = {
        markForCheck: vi.fn(),
        detach: vi.fn(),
        detectChanges: vi.fn(),
        checkNoChanges: vi.fn(),
        reattach: vi.fn(),
    };
    const injector = Injector.create({
        providers: [{ provide: ChangeDetectorRef, useValue: cdr }],
    });
    return runInInjectionContext(injector, () => new TaskApprovalNotificationCardComponent());
}

describe('TaskApprovalNotificationCardComponent', () => {
    beforeEach(() => {
        runView.mockReset();
        runView.mockResolvedValue({
            Success: true,
            Results: [{ Status: 'Open', CompletedAt: null }],
        });
    });

    it('registers itself in ClassFactory under BaseNotificationCardComponent', () => {
        RegisterTaskApprovalNotificationCardComponent();
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseNotificationCardComponentAnchor,
            TASK_APPROVAL_CARD_DRIVER_KEY,
        );
        expect(reg?.SubClass).toBe(TaskApprovalNotificationCardComponent);
    });

    it('resolves BaseTaskApprovalDetailComponent first and falls back to BaseApprovalSubjectPanel', () => {
        void MockAccountingDetailComponent;
        void MockTimesheetSubjectPanel;

        const accounting = ResolveTaskApprovalDetailComponent(
            'MJ_BizApps_Accounting: Journal Entry Batches',
            'APPROVAL_REQUEST',
        );
        expect(accounting?.Kind).toBe('detail');
        expect(accounting?.ComponentType).toBe(MockAccountingDetailComponent);

        const timesheet = ResolveTaskApprovalDetailComponent(
            'MJ_BizApps_Tasks: Timesheet Approvals',
            'TIMESHEET_APPROVAL',
        );
        expect(timesheet?.Kind).toBe('subjectPanel');
        expect(timesheet?.ComponentType).toBe(MockTimesheetSubjectPanel);

        expect(ResolveTaskApprovalDetailComponent('Unknown: Entity', 'UNKNOWN_TYPE')).toBeNull();
    });

    it('records an approval decision, updates LocalResolvedBanner, and emits ActionCompleted', async () => {
        const card = createCard();
        const recordDecision = vi.fn().mockResolvedValue({
            Decision: { ID: 'D-1' },
            Task: { ID: 'A0000000-0000-0000-0000-000000000202', Status: 'Completed' },
            NewStatus: 'Completed',
        });
        card.SetOrchestrationServiceForTest({
            RecordDecision: recordDecision,
        } as unknown as TaskOrchestrationService);

        const completedEvents: Array<{ NotificationID: string }> = [];
        const readEvents: Array<{ NotificationID: string; Unread: boolean }> = [];
        card.ActionCompleted.subscribe((e) => completedEvents.push(e));
        card.MarkReadChange.subscribe((e) => readEvents.push(e));

        card.Notification = makeNotification();
        card.DecisionNotes = 'Reviewed GL totals';
        await card.RecordDecision('Approved');

        expect(recordDecision).toHaveBeenCalledWith({
            TaskID: 'A0000000-0000-0000-0000-000000000202',
            OutcomeCode: 'Approved',
            DecidedByPersonID: 'P0000000-0000-0000-0000-000000000001',
            Notes: 'Reviewed GL totals',
        });
        expect(card.IsResolved).toBe(true);
        expect(card.EffectiveBanner?.Status).toBe('approved');
        expect(card.EffectiveBanner?.Label).toBe('Approved');
        expect(completedEvents).toEqual([{ NotificationID: 'N0000000-0000-0000-0000-000000000010' }]);
        expect(readEvents).toEqual([{ NotificationID: 'N0000000-0000-0000-0000-000000000010', Unread: false }]);
    });

    it('surfaces server refusal errors inline without marking resolved', async () => {
        const card = createCard();
        card.SetOrchestrationServiceForTest({
            RecordDecision: vi.fn().mockRejectedValue(new Error('Self-approval is not permitted.')),
        } as unknown as TaskOrchestrationService);

        card.Notification = makeNotification();
        await card.RecordDecision('Approved');

        expect(card.ActionError).toBe('Self-approval is not permitted.');
        expect(card.IsResolved).toBe(false);
    });

    it('hydrates async LoadEnrichedSummary with race-safe loadSeq guard', async () => {
        let resolveFirst!: (val: TaskApprovalDetailSummary) => void;
        let resolveSecond!: (val: TaskApprovalDetailSummary) => void;
        const firstPromise = new Promise<TaskApprovalDetailSummary>((r) => {
            resolveFirst = r;
        });
        const secondPromise = new Promise<TaskApprovalDetailSummary>((r) => {
            resolveSecond = r;
        });

        let callCount = 0;
        class AsyncPlugin extends BaseTaskApprovalDetailPlugin {
            public readonly PluginKey = 'MJ_BizApps_Accounting: Journal Entry Batches';
            public BuildSummary(): TaskApprovalDetailSummary {
                return { CategoryLabel: 'Sync Initial' };
            }
            public override LoadEnrichedSummary(_ctx: TaskApprovalDetailContext): Promise<TaskApprovalDetailSummary> {
                callCount++;
                return callCount === 1 ? firstPromise : secondPromise;
            }
        }

        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: false });
        registry.Register(new AsyncPlugin());

        const card = createCard();
        card.PluginRegistry = registry;
        card.Notification = makeNotification({ ID: 'N-1' });
        card.Notification = makeNotification({ ID: 'N-2' });

        // Resolve stale first call after second call is in flight
        resolveFirst({ CategoryLabel: 'Stale Result' });
        await Promise.resolve();
        await Promise.resolve();
        expect(card.Summary?.CategoryLabel).toBe('Sync Initial');

        resolveSecond({ CategoryLabel: 'Fresh Enriched Result', Subtitle: undefined });
        await Promise.resolve();
        await Promise.resolve();
        expect(card.Summary?.CategoryLabel).toBe('Fresh Enriched Result');
    });

    it('guards RecordDecision against mid-save Notification switches (emits for captured ID, does not mutate new card)', async () => {
        let resolveSave!: (val: unknown) => void;
        const savePromise = new Promise((r) => {
            resolveSave = r;
        });
        const card = createCard();
        card.SetOrchestrationServiceForTest({
            RecordDecision: vi.fn().mockReturnValue(savePromise),
        } as unknown as TaskOrchestrationService);

        const completedEvents: Array<{ NotificationID: string }> = [];
        card.ActionCompleted.subscribe((e) => completedEvents.push(e));

        card.Notification = makeNotification({ ID: 'N-FIRST' });
        const pendingDecision = card.RecordDecision('Approved');

        // User switches selection to a different notification mid-save
        card.Notification = makeNotification({ ID: 'N-SECOND' });
        expect(card.SavingOutcome).toBeNull();
        expect(card.IsActionDisabled).toBe(false);

        resolveSave({ Decision: { ID: 'D-1' }, Task: { ID: 'T-1', Status: 'Completed' }, NewStatus: 'Completed' });
        await pendingDecision;

        expect(completedEvents).toEqual([{ NotificationID: 'N-FIRST' }]);
        expect(card.LocalResolvedBanner).toBeNull();
        expect(card.SavingOutcome).toBeNull();
        expect(card.IsActionDisabled).toBe(false);
    });

    it('emits declarative Navigate intents for linked record and approval task', () => {
        const card = createCard();
        const navEvents: unknown[] = [];
        card.Navigate.subscribe((e) => navEvents.push(e));

        card.Notification = makeNotification();
        expect(card.PrimaryNavigationIntent).toEqual({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
            RecordID: 'B0000000-0000-0000-0000-000000000202',
        });

        card.EmitNavigate(card.PrimaryNavigationIntent!);
        card.OpenApprovalTask();
        expect(navEvents).toEqual([
            {
                Kind: 'record',
                EntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
                RecordID: 'B0000000-0000-0000-0000-000000000202',
            },
            {
                Kind: 'record',
                EntityName: 'MJ_BizApps_Tasks: Tasks',
                RecordID: 'A0000000-0000-0000-0000-000000000202',
            },
        ]);
    });
});
