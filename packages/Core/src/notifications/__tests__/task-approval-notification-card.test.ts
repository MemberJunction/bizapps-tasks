import { describe, expect, it } from 'vitest';
import { MJGlobal, RegisterClass, StampClassName } from '@memberjunction/global';
import {
    BaseNotificationCardDriverAnchor,
    BaseTaskApprovalDetailPlugin,
    BuildTaskApprovalDetailContext,
    DefaultTaskApprovalDetailPlugin,
    ParseTaskApprovalNotificationConfig,
    RegisterTaskApprovalNotificationCardDriver,
    TASK_APPROVAL_CARD_DRIVER_KEY,
    TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS,
    TaskApprovalDetailPluginRegistry,
    TaskApprovalNotificationCardDriver,
    type TaskApprovalDetailContext,
    type TaskApprovalDetailSummary,
    type TaskApprovalNotificationFeedRecord,
} from '../index.js';

function makeNotification(
    overrides: Partial<TaskApprovalNotificationFeedRecord> = {},
): TaskApprovalNotificationFeedRecord {
    return {
        ID: 'N0000000-0000-0000-0000-000000000001',
        UserID: 'U0000000-0000-0000-0000-000000000001',
        Title: 'Approval Requested: Post Q4 JE Batch #104',
        Message: 'Your approval is requested for "Post Q4 JE Batch #104". Priority: High.',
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
        ResourceRecordID: 'T0000000-0000-0000-0000-000000000001',
        ResourceConfiguration: JSON.stringify({
            type: 'task-approval',
            taskId: 'T0000000-0000-0000-0000-000000000001',
            taskName: 'Post Q4 JE Batch #104',
            taskTypeCode: 'APPROVAL_REQUEST',
            taskTypeName: 'Approval Request',
            linkedEntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
            linkedRecordId: 'J0000000-0000-0000-0000-000000000104',
            linkedRecordLabel: 'JE-2026-104',
            priority: 'High',
            dueAt: '2027-01-05T00:00:00.000Z',
            requestedByName: 'Alice Controller',
            sourceAppName: 'Accounting',
            domainPayload: {
                batchNumber: 'JE-2026-104',
                totalDebits: '$48,250.00',
                lineCount: 14,
            },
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

class MockJEBatchPlugin extends BaseTaskApprovalDetailPlugin {
    public readonly PluginKey = 'MJ_BizApps_Accounting: Journal Entry Batches';

    public BuildSummary(context: TaskApprovalDetailContext): TaskApprovalDetailSummary {
        const batchNumber = String(context.DomainPayload['batchNumber'] ?? context.LinkedRecordLabel ?? '');
        const total = String(context.DomainPayload['totalDebits'] ?? '$0.00');
        return {
            CategoryLabel: 'Journal Entry Batch',
            Subtitle: `Accounting · ${batchNumber}`,
            IconClass: 'fa-solid fa-book',
            Badges: [{ Label: 'GL Posting', Tone: 'info' }],
            Metrics: [
                { Label: 'Batch', Value: batchNumber },
                { Label: 'Total Debits', Value: total, Tone: 'warning' },
            ],
            MetadataRows: [{ Label: 'Period', Value: 'FY2026-Q4' }],
            PrimaryActionLabel: 'Open JE Batch',
            ApproveActionLabel: 'Approve Batch',
            RejectActionLabel: 'Return Batch',
        };
    }
}

class MockTaskTypePlugin extends BaseTaskApprovalDetailPlugin {
    public readonly PluginKey = 'APPROVAL_REQUEST';

    public BuildSummary(_context: TaskApprovalDetailContext): TaskApprovalDetailSummary {
        return {
            CategoryLabel: 'Generic Approval Type Plugin',
            Subtitle: 'Matched by TaskTypeCode',
        };
    }
}

@RegisterClass(BaseTaskApprovalDetailPlugin, 'MJ_BizApps_Orders: Order Concessions')
class FactoryRegisteredConcessionPlugin extends BaseTaskApprovalDetailPlugin {
    public readonly PluginKey = 'MJ_BizApps_Orders: Order Concessions';

    public BuildSummary(_context: TaskApprovalDetailContext): TaskApprovalDetailSummary {
        return {
            CategoryLabel: 'Order Concession',
            Subtitle: 'Orders · Discount / Credit Override',
            IconClass: 'fa-solid fa-receipt',
            Metrics: [{ Label: 'Type', Value: 'Concession' }],
        };
    }
}

describe('ParseTaskApprovalNotificationConfig', () => {
    it('parses valid JSON config including links and domainPayload', () => {
        const cfg = ParseTaskApprovalNotificationConfig(makeNotification().ResourceConfiguration);
        expect(cfg.Type).toBe('task-approval');
        expect(cfg.TaskID).toBe('T0000000-0000-0000-0000-000000000001');
        expect(cfg.LinkedEntityName).toBe('MJ_BizApps_Accounting: Journal Entry Batches');
        expect(cfg.LinkedRecordID).toBe('J0000000-0000-0000-0000-000000000104');
        expect(cfg.Links).toHaveLength(1);
        expect(cfg.DomainPayload['batchNumber']).toBe('JE-2026-104');
    });

    it('gracefully handles malformed JSON and falls back to resourceRecordId', () => {
        const cfg = ParseTaskApprovalNotificationConfig('{not-valid-json', 'T-FALLBACK');
        expect(cfg.TaskID).toBe('T-FALLBACK');
        expect(cfg.LinkedEntityName).toBeNull();
        expect(cfg.Links).toEqual([]);
        expect(cfg.DomainPayload).toEqual({});
    });
});

describe('TaskApprovalDetailPluginRegistry', () => {
    it('prefers LinkedEntityName over TaskTypeCode', () => {
        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: false });
        registry.Register(new MockTaskTypePlugin());
        registry.Register(new MockJEBatchPlugin());

        const ctx = BuildTaskApprovalDetailContext(makeNotification());
        const resolved = registry.Resolve(ctx);
        expect(resolved).toBeInstanceOf(MockJEBatchPlugin);
        expect(resolved.BuildSummary(ctx).CategoryLabel).toBe('Journal Entry Batch');
    });

    it('falls back to TaskTypeCode when no LinkedEntityName plugin matches', () => {
        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: false });
        registry.Register(new MockTaskTypePlugin());

        const ctx = BuildTaskApprovalDetailContext(makeNotification());
        const resolved = registry.Resolve(ctx);
        expect(resolved).toBeInstanceOf(MockTaskTypePlugin);
    });

    it('falls back to DefaultTaskApprovalDetailPlugin when nothing matches', () => {
        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: false });
        const ctx = BuildTaskApprovalDetailContext(makeNotification());
        const resolved = registry.Resolve(ctx);
        expect(resolved).toBeInstanceOf(DefaultTaskApprovalDetailPlugin);
        const summary = resolved.BuildSummary(ctx);
        expect(summary.PrimaryNavigateIntent).toEqual({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
            RecordID: 'J0000000-0000-0000-0000-000000000104',
        });
    });

    it('discovers @RegisterClass(BaseTaskApprovalDetailPlugin, entityName) plugins via MJGlobal.ClassFactory', () => {
        void FactoryRegisteredConcessionPlugin;
        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: true });
        const notif = makeNotification({
            ResourceConfiguration: JSON.stringify({
                type: 'task-approval',
                taskId: 'T-2',
                linkedEntityName: 'MJ_BizApps_Orders: Order Concessions',
                linkedRecordId: 'C-42',
            }),
        });
        const ctx = BuildTaskApprovalDetailContext(notif);
        const resolved = registry.Resolve(ctx);
        expect(resolved.PluginKey).toBe('MJ_BizApps_Orders: Order Concessions');
        expect(resolved.BuildSummary(ctx).CategoryLabel).toBe('Order Concession');
    });

    it('discovers cross-package StampClassName anchor plugins registered under BaseTaskApprovalDetailPlugin', () => {
        class ExternalAnchor {}
        StampClassName(ExternalAnchor, TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS);

        class ExternalDistributionPlugin {
            public readonly PluginKey = 'MJ_BizApps_FPNA: Distribution Batches';
            public CanHandle(ctx: TaskApprovalDetailContext): boolean {
                return ctx.LinkedEntityName === this.PluginKey;
            }
            public BuildSummary(): TaskApprovalDetailSummary {
                return { CategoryLabel: 'FP&A Distribution Batch' };
            }
        }
        StampClassName(ExternalDistributionPlugin, 'ExternalDistributionPlugin');
        MJGlobal.Instance.ClassFactory.Register(
            ExternalAnchor,
            ExternalDistributionPlugin,
            'MJ_BizApps_FPNA: Distribution Batches',
            10,
        );

        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: true });
        const notif = makeNotification({
            ResourceConfiguration: JSON.stringify({
                type: 'task-approval',
                taskId: 'T-3',
                linkedEntityName: 'MJ_BizApps_FPNA: Distribution Batches',
                linkedRecordId: 'D-9',
            }),
        });
        const summary = registry.BuildSummary(BuildTaskApprovalDetailContext(notif));
        expect(summary.CategoryLabel).toBe('FP&A Distribution Batch');
    });
});

describe('TaskApprovalNotificationCardDriver', () => {
    it('builds an enriched open approval card model with plugin metrics and actions', () => {
        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: false });
        registry.Register(new MockJEBatchPlugin());
        const driver = new TaskApprovalNotificationCardDriver(registry);

        const notif = makeNotification();
        expect(driver.CanRender(notif)).toBe(true);

        const model = driver.BuildCardModel(notif, {
            NowMs: Date.parse('2026-12-31T20:15:00.000Z'),
            SupportsInlineDecision: true,
        });
        expect(model.DriverKey).toBe(TASK_APPROVAL_CARD_DRIVER_KEY);
        expect(model.Bucket).toBe('needsYou');
        expect(model.RelativeTime).toBe('15m ago');
        expect(model.IconClass).toBe('fa-solid fa-book');
        expect(model.PrimaryAction?.Label).toBe('Open JE Batch');
        expect(model.PrimaryAction?.NavigateIntent).toEqual({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
            RecordID: 'J0000000-0000-0000-0000-000000000104',
        });
        expect(model.MetadataRows.some((r) => r.Label === 'Total Debits' && r.Value === '$48,250.00')).toBe(true);
        expect(model.SecondaryActions.map((a) => a.Key)).toEqual(['approve', 'reject', 'open-task', 'mark-read']);
        expect(model.SecondaryActions[0]?.Label).toBe('Approve Batch');
        expect(model.SecondaryActions[1]?.Label).toBe('Return Batch');

        // Default non-connected L0/L1 hosts omit approve/reject buttons to avoid advertising unpersisted actions
        const defaultHostModel = driver.BuildCardModel(notif, { NowMs: Date.parse('2026-12-31T20:15:00.000Z') });
        expect(defaultHostModel.SecondaryActions.map((a) => a.Key)).toEqual(['open-task', 'mark-read']);
    });

    it('moves resolved notifications to fyi bucket and hides approve/reject actions', () => {
        const registry = new TaskApprovalDetailPluginRegistry({ useClassFactory: false });
        const driver = new TaskApprovalNotificationCardDriver(registry);

        const notif = makeNotification({ ActionCompletedAt: '2026-12-31T21:00:00.000Z', Unread: false });
        const model = driver.BuildCardModel(notif, {
            ResolvedBanner: {
                Status: 'approved',
                Label: 'Approved',
                ResolvedByName: 'CFO',
                ResolvedAt: '2026-12-31T21:00:00.000Z',
                FallbackRoute: null,
                FallbackLabel: null,
            },
        });
        expect(model.Bucket).toBe('fyi');
        expect(model.SecondaryActions.some((a) => a.Key === 'approve' || a.Key === 'reject')).toBe(false);
        expect(model.Badges[0]?.Label).toBe('Approved');
    });

    it('resolves open-target, open-task, mark-done, and unknown actions', () => {
        const driver = new TaskApprovalNotificationCardDriver(
            new TaskApprovalDetailPluginRegistry({ useClassFactory: false }),
        );
        const notif = makeNotification();

        const targetRes = driver.ResolveAction('open-target', notif);
        expect(targetRes.Success).toBe(true);
        expect(targetRes.NavigateIntent?.EntityName).toBe('MJ_BizApps_Accounting: Journal Entry Batches');

        const taskRes = driver.ResolveAction('open-task', notif);
        expect(taskRes.Success).toBe(true);
        expect(taskRes.NavigateIntent?.EntityName).toBe('MJ_BizApps_Tasks: Tasks');
        expect(taskRes.NavigateIntent?.RecordID).toBe('T0000000-0000-0000-0000-000000000001');

        expect(driver.ResolveAction('mark-done', notif)).toEqual({
            Success: true,
            MarkActionCompleted: true,
            MarkRead: true,
        });
        // L0 driver must never falsely report approve/reject as persisted; guides host to navigate to task
        const approveRes = driver.ResolveAction('approve', notif);
        expect(approveRes.Success).toBe(false);
        expect(approveRes.NavigateIntent?.EntityName).toBe('MJ_BizApps_Tasks: Tasks');
        expect(approveRes.ErrorMessage).toContain('connected host');
        expect(driver.ResolveAction('bogus', notif).Success).toBe(false);
    });

    it('registers driver idempotently under BaseNotificationCardDriver in ClassFactory', () => {
        const customRegistry = { Register: (d: TaskApprovalNotificationCardDriver) => registered.push(d) };
        const registered: TaskApprovalNotificationCardDriver[] = [];

        RegisterTaskApprovalNotificationCardDriver(customRegistry);
        RegisterTaskApprovalNotificationCardDriver();

        const regs = MJGlobal.Instance.ClassFactory.GetAllRegistrations(
            BaseNotificationCardDriverAnchor,
            TASK_APPROVAL_CARD_DRIVER_KEY,
        );
        expect(regs.some((r) => r.SubClass === TaskApprovalNotificationCardDriver)).toBe(true);
        expect(registered).toHaveLength(1);
    });
});
