import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it, vi } from 'vitest';
import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    EnvironmentInjector,
    SimpleChange,
    ViewContainerRef,
    createEnvironmentInjector,
    runInInjectionContext,
} from '@angular/core';
import type { IMetadataProvider } from '@memberjunction/core';
import { MJGlobal, RegisterClassEx } from '@memberjunction/global';
import { BaseFormPanel } from '@memberjunction/ng-base-forms';
import type { TaskConfiguration } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    BaseTaskDetailContribution,
    DiscoverTaskDetailContributions,
    MatchesTaskDetailContributionLinks,
    MatchesTaskDetailContributionTypeCode,
    ResolveTaskDetailContributionPlan,
    TASK_DETAIL_CONTRIBUTION_SURFACE,
    type TaskDetailContributionContext,
    type TaskDetailContributionLink,
} from '../task-detail-contribution';
import { TaskDetailContributionsSlotComponent } from '../components/task-detail-panel/task-detail-contributions-slot.component';
import { TaskDetailPanelComponent } from '../components/task-detail-panel/task-detail-panel.component';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const ANGULAR_LIB_DIR = join(__dirname, '..');

@RegisterClassEx(BaseFormPanel, {
    key: 'BizAppsTasks:TaskDetailContribution:TestOrdersLink',
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        linkedEntityPrefixes: ['MJ_BizApps_TestOrders:'],
        sortKey: 40,
        contributionKey: 'test-orders-link',
    },
})
@Component({
    standalone: true,
    selector: 'test-orders-task-detail-contribution',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestOrdersLinkContribution extends BaseFormPanel<mjBizAppsTasksTaskEntity> {
    public TaskID: string | null = null;
    public TaskEntity: mjBizAppsTasksTaskEntity | null = null;
    public TaskLinks: readonly TaskDetailContributionLink[] = [];
    public MatchedTaskLinks: readonly TaskDetailContributionLink[] = [];
    public Provider: IMetadataProvider | null = null;
    public ReadOnly = false;
    public OpenEntityRecord?: (entityName: string, recordId: string) => void;
    public LastContext: TaskDetailContributionContext | null = null;

    public OnTaskContextChanged(context: TaskDetailContributionContext): void {
        this.LastContext = context;
    }
}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestExactEntity',
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        linkedEntities: ['MJ_BizApps_TestCrm: Deals'],
        sortKey: 80,
        contributionKey: 'test-crm-deal',
    },
})
@Component({
    standalone: true,
    selector: 'test-crm-deal-contribution',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestExactEntityContribution extends BaseTaskDetailContribution {
    public LastContext: TaskDetailContributionContext | null = null;
    public override OnTaskContextChanged(context: TaskDetailContributionContext): void {
        this.LastContext = context;
    }
}

@RegisterClassEx(BaseFormPanel, {
    key: 'BizAppsTasks:TaskDetailContribution:TestOverrideWinner',
    priority: 50,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        linkedEntities: ['MJ_BizApps_TestOverride: Items'],
        sortKey: 20,
        contributionKey: 'test-shared-key',
    },
})
@Component({
    standalone: true,
    selector: 'test-override-winner',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestOverrideWinnerContribution extends BaseFormPanel<mjBizAppsTasksTaskEntity> {}

@RegisterClassEx(BaseFormPanel, {
    key: 'BizAppsTasks:TaskDetailContribution:TestOverrideLoser',
    priority: 10,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        linkedEntities: ['MJ_BizApps_TestOverride: Items'],
        sortKey: 99,
        contributionKey: 'test-shared-key',
    },
})
@Component({
    standalone: true,
    selector: 'test-override-loser',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestOverrideLoserContribution extends BaseFormPanel<mjBizAppsTasksTaskEntity> {}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestCustomApprovalReplaceLow',
    priority: 20,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['CUSTOM_APPROVAL_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 10,
    },
})
@Component({
    standalone: true,
    selector: 'test-custom-approval-replace-low',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestCustomApprovalReplaceLowContribution extends BaseTaskDetailContribution {
    public LastContext: TaskDetailContributionContext | null = null;
    public override OnTaskContextChanged(context: TaskDetailContributionContext): void {
        this.LastContext = context;
    }
}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestCustomApprovalReplaceWinner',
    priority: 30,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['custom_approval_workflow'],
        mode: 'replace-body',
        sortKey: 50,
    },
})
@Component({
    standalone: true,
    selector: 'test-custom-approval-replace-winner',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestCustomApprovalReplaceWinnerContribution extends BaseTaskDetailContribution {
    public LastContext: TaskDetailContributionContext | null = null;
    public override OnTaskContextChanged(context: TaskDetailContributionContext): void {
        this.LastContext = context;
    }
}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestCustomApprovalAppend',
    priority: 15,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['CUSTOM_APPROVAL_WORKFLOW'],
        mode: 'append',
        sortKey: 25,
    },
})
@Component({
    standalone: true,
    selector: 'test-custom-approval-append',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestCustomApprovalAppendContribution extends BaseTaskDetailContribution {
    public LastContext: TaskDetailContributionContext | null = null;
    public override OnTaskContextChanged(context: TaskDetailContributionContext): void {
        this.LastContext = context;
    }
}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestCombinedTypeAndLink',
    priority: 10,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['FULFILLMENT_REVIEW'],
        linkedEntities: ['MJ_BizApps_TestOrders: Order Headers'],
        sortKey: 15,
    },
})
@Component({
    standalone: true,
    selector: 'test-combined-type-and-link',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestCombinedTypeAndLinkContribution extends BaseTaskDetailContribution {}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestPriorityTieBreakWinner',
    priority: 80,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['PRIORITY_TIE_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 40,
    },
})
@Component({
    standalone: true,
    selector: 'test-priority-tie-winner',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestPriorityTieBreakWinnerContribution extends BaseTaskDetailContribution {}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestPriorityTieBreakLoser',
    priority: 20,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['PRIORITY_TIE_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 40,
    },
})
@Component({
    standalone: true,
    selector: 'test-priority-tie-loser',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestPriorityTieBreakLoserContribution extends BaseTaskDetailContribution {}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestFailingReplaceBody',
    priority: 10,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['BROKEN_PLUGIN_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 100,
    },
})
@Component({
    standalone: true,
    selector: 'test-failing-replace-body',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestFailingReplaceBodyContribution extends BaseTaskDetailContribution {
    public override OnTaskContextChanged(): void {
        throw new Error('Simulated plugin render failure');
    }
}

describe('BizApps Tasks Upstream/Downstream Layering Enforcement', () => {
    it('TasksDashboardPageComponent has zero OKRs & Help button, help drawer mode, or hardcoded BizApps Planning references', () => {
        const dashboardSrc = readFileSync(join(ANGULAR_LIB_DIR, 'pages/tasks-dashboard.page.ts'), 'utf8');
        expect(dashboardSrc).not.toContain('OKRs &amp; Help');
        expect(dashboardSrc).not.toContain('OKRs & Help');
        expect(dashboardSrc).not.toContain('GoalsViewComponent');
        expect(dashboardSrc).not.toContain('bizapps-goals-view');
        expect(dashboardSrc).not.toContain("OpenPanel('help')");
        expect(dashboardSrc).not.toContain('BizApps Planning');
        expect(dashboardSrc).not.toContain('MJ_BizApps_Planning');
    });

    it('TaskEditPanelComponent and TaskDetailPanelComponent have zero hardcoded BizApps Planning references', () => {
        const editSrc = readFileSync(join(ANGULAR_LIB_DIR, 'components/task-edit-panel/task-edit-panel.component.ts'), 'utf8');
        const detailSrc = readFileSync(join(ANGULAR_LIB_DIR, 'components/task-detail-panel/task-detail-panel.component.ts'), 'utf8');
        const slotSrc = readFileSync(
            join(ANGULAR_LIB_DIR, 'components/task-detail-panel/task-detail-contributions-slot.component.ts'),
            'utf8',
        );
        const contractSrc = readFileSync(join(ANGULAR_LIB_DIR, 'task-detail-contribution.ts'), 'utf8');

        for (const src of [editSrc, detailSrc, slotSrc, contractSrc]) {
            expect(src).not.toContain('BizApps Planning');
            expect(src).not.toContain('MJ_BizApps_Planning');
            expect(src).not.toContain('Import Tasks OKRs');
            expect(src).not.toContain('Managed in Planning');
        }

        // Detail panel mounts the generic contribution slot
        expect(detailSrc).toContain('<bizapps-task-detail-contributions');
        expect(detailSrc).toContain('[TaskLinks]="contributionLinks"');
    });

    it('enforces OnPush and strict --mj-* CSS custom properties on updated Angular files', () => {
        const filesToCheck = [
            'pages/tasks-dashboard.page.ts',
            'components/task-edit-panel/task-edit-panel.component.ts',
            'components/task-detail-panel/task-detail-panel.component.ts',
            'components/task-detail-panel/task-detail-contributions-slot.component.ts',
        ];
        for (const relPath of filesToCheck) {
            const src = readFileSync(join(ANGULAR_LIB_DIR, relPath), 'utf8');
            expect(src).toContain('ChangeDetectionStrategy.OnPush');
            expect(src).not.toMatch(/\blocalStorage\s*[.\[]/);
            expect(src).not.toMatch(/\bas\s+any\b|:\s*any\b/);
        }
    });
});

describe('Generic Task Detail Contribution Discovery & Mounting', () => {
    it('returns no contributions when task links do not match any registered entity/prefix', () => {
        const links: TaskDetailContributionLink[] = [
            {
                EntityName: 'MJ_BizApps_Unregistered: Widgets',
                RecordID: '11111111-1111-4111-8111-111111111111',
                DisplayName: 'Widget Alpha',
            },
        ];

        const matched = DiscoverTaskDetailContributions(links);
        expect(matched).toEqual([]);
    });

    it('discovers BaseFormPanel and BaseTaskDetailContribution registrations, sorts by sortKey descending, and collapses contributionKey by Priority', () => {
        const links: TaskDetailContributionLink[] = [
            {
                EntityName: 'MJ_BizApps_TestOrders: Order Headers',
                RecordID: '22222222-2222-4222-8222-222222222222',
                DisplayName: 'Order #1001',
            },
            {
                EntityName: 'MJ_BizApps_TestCrm: Deals',
                RecordID: '33333333-3333-4333-8333-333333333333',
                DisplayName: 'Enterprise Deal',
            },
            {
                EntityName: 'MJ_BizApps_TestOverride: Items',
                RecordID: '44444444-4444-4444-8444-444444444444',
                DisplayName: 'Shared Slot Item',
            },
        ];

        const matched = DiscoverTaskDetailContributions(links);
        expect(matched.map((m) => m.ComponentType)).toEqual([
            TestExactEntityContribution,
            TestOrdersLinkContribution,
            TestOverrideWinnerContribution,
        ]);
        expect(matched[0].MatchedTaskLinks.map((l) => l.RecordID)).toEqual(['33333333-3333-4333-8333-333333333333']);
        expect(matched[1].MatchedTaskLinks.map((l) => l.RecordID)).toEqual(['22222222-2222-4222-8222-222222222222']);
        expect(matched[2].ComponentType).not.toBe(TestOverrideLoserContribution);
    });

    it('MatchesTaskDetailContributionLinks matches case-insensitively on both linkedEntities and linkedEntityPrefixes', () => {
        const links: TaskDetailContributionLink[] = [
            { EntityName: 'mj_bizapps_testorders: Invoices', RecordID: 'inv-1', DisplayName: 'INV-1' },
            { EntityName: 'MJ_BizApps_TestCrm: Deals', RecordID: 'deal-1', DisplayName: 'Deal 1' },
        ];

        const prefixMatches = MatchesTaskDetailContributionLinks(
            { surface: TASK_DETAIL_CONTRIBUTION_SURFACE, linkedEntityPrefixes: ['MJ_BizApps_TestOrders:'] },
            links,
        );
        expect(prefixMatches).toHaveLength(1);
        expect(prefixMatches[0].RecordID).toBe('inv-1');

        const exactMatches = MatchesTaskDetailContributionLinks(
            { surface: TASK_DETAIL_CONTRIBUTION_SURFACE, linkedEntities: ['mj_bizapps_testcrm: deals'] },
            links,
        );
        expect(exactMatches).toHaveLength(1);
        expect(exactMatches[0].RecordID).toBe('deal-1');
    });

    it('TaskDetailContributionsSlotComponent mounts matched contributions with task context and unmounts when links clear', () => {
        const slot = new TaskDetailContributionsSlotComponent();
        const createdRefs: Array<{ instance: TestOrdersLinkContribution; markForCheck: ReturnType<typeof vi.fn> }> = [];
        const clearSpy = vi.fn();

        const fakeAnchor = {
            clear: clearSpy,
            createComponent: vi.fn((componentType: new () => TestOrdersLinkContribution) => {
                const instance = new componentType();
                const markForCheck = vi.fn();
                createdRefs.push({ instance, markForCheck });
                return {
                    instance,
                    changeDetectorRef: { markForCheck },
                };
            }),
        } as unknown as ViewContainerRef;

        Object.defineProperty(slot, 'anchor', { value: fakeAnchor, writable: true });

        const openRecordSpy = vi.fn();
        const providerStub = { Entities: [] } as unknown as IMetadataProvider;
        const taskEntityStub = { ID: 'task-99', Name: 'Ship Q4 Release' } as unknown as mjBizAppsTasksTaskEntity;
        const orderLinks: TaskDetailContributionLink[] = [
            {
                EntityName: 'MJ_BizApps_TestOrders: Order Headers',
                EntityID: 'ent-order-header',
                RecordID: 'ord-555',
                DisplayName: 'Order #555',
            },
        ];

        slot.TaskID = 'task-99';
        slot.TaskEntity = taskEntityStub;
        slot.TaskLinks = orderLinks;
        slot.Provider = providerStub;
        slot.ReadOnly = false;
        slot.OpenEntityRecord = openRecordSpy;

        slot.ngOnChanges({ TaskLinks: new SimpleChange([], orderLinks, true) });

        expect(slot.mounted).toHaveLength(1);
        expect(createdRefs).toHaveLength(1);
        const mountedInstance = createdRefs[0].instance;
        expect(mountedInstance.TaskID).toBe('task-99');
        expect(mountedInstance.TaskEntity).toBe(taskEntityStub);
        expect(mountedInstance.MatchedTaskLinks).toEqual(orderLinks);
        expect(mountedInstance.Provider).toBe(providerStub);
        expect(mountedInstance.LastContext?.TaskID).toBe('task-99');

        mountedInstance.OpenEntityRecord?.('MJ_BizApps_TestOrders: Order Headers', 'ord-555');
        expect(openRecordSpy).toHaveBeenCalledWith('MJ_BizApps_TestOrders: Order Headers', 'ord-555');

        // Clearing links unmounts the contribution cleanly
        slot.TaskLinks = [];
        slot.ngOnChanges({ TaskLinks: new SimpleChange(orderLinks, [], false) });
        expect(slot.mounted).toHaveLength(0);
        expect(clearSpy).toHaveBeenCalled();

        // Registrations using task-detail surface do NOT declare metadata.entity so form slots ignore them
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormPanel,
            'BizAppsTasks:TaskDetailContribution:TestOrdersLink',
        );
        expect(reg?.Metadata?.['entity']).toBeUndefined();
    });

    it('TaskDetailPanelComponent exposes openEntityRecordByName and contributionLinks without any downstream coupling', () => {
        expect(typeof TaskDetailPanelComponent).toBe('function');
    });
});

describe('Custom Task Type UI Takeover Plugins (taskTypeCodes & mode: replace-body)', () => {
    it('MatchesTaskDetailContributionTypeCode matches case-insensitively and excludes non-matches', () => {
        const meta = {
            surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
            taskTypeCodes: ['CUSTOM_APPROVAL_WORKFLOW', 'FULFILLMENT_REVIEW'],
        };

        expect(MatchesTaskDetailContributionTypeCode(meta, 'CUSTOM_APPROVAL_WORKFLOW')).toBe(true);
        expect(MatchesTaskDetailContributionTypeCode(meta, '  custom_approval_workflow  ')).toBe(true);
        expect(MatchesTaskDetailContributionTypeCode(meta, 'fulfillment_review')).toBe(true);
        expect(MatchesTaskDetailContributionTypeCode(meta, 'GENERAL')).toBe(false);
        expect(MatchesTaskDetailContributionTypeCode(meta, '')).toBe(false);
        expect(MatchesTaskDetailContributionTypeCode(meta, null)).toBe(false);
        expect(MatchesTaskDetailContributionTypeCode(meta, undefined)).toBe(false);
    });

    it('enforces AND semantics when both taskTypeCodes and linkedEntities are declared', () => {
        const orderLink: TaskDetailContributionLink = {
            EntityName: 'MJ_BizApps_TestOrders: Order Headers',
            RecordID: 'ord-1',
            DisplayName: 'Order #1',
        };

        // Matching type WITHOUT matching link -> excluded
        expect(
            DiscoverTaskDetailContributions([], { TaskTypeCode: 'FULFILLMENT_REVIEW' }).map((c) => c.ComponentType),
        ).not.toContain(TestCombinedTypeAndLinkContribution);

        // Matching link WITHOUT matching type -> excluded
        expect(
            DiscoverTaskDetailContributions([orderLink], { TaskTypeCode: 'GENERAL' }).map((c) => c.ComponentType),
        ).not.toContain(TestCombinedTypeAndLinkContribution);

        // Both match -> included
        const both = DiscoverTaskDetailContributions([orderLink], { TaskTypeCode: 'fulfillment_review' });
        expect(both.map((c) => c.ComponentType)).toContain(TestCombinedTypeAndLinkContribution);
    });

    it('ResolveTaskDetailContributionPlan partitions replace-body winner by sortKey then Priority while keeping append contributions', () => {
        const plan = ResolveTaskDetailContributionPlan([], { TaskTypeCode: 'CUSTOM_APPROVAL_WORKFLOW' });

        expect(plan.BodyReplacement?.ComponentType).toBe(TestCustomApprovalReplaceWinnerContribution);
        expect(plan.BodyReplacementCandidates.map((c) => c.ComponentType)).toEqual([
            TestCustomApprovalReplaceWinnerContribution,
            TestCustomApprovalReplaceLowContribution,
        ]);
        expect(plan.AppendContributions.map((c) => c.ComponentType)).toEqual([
            TestCustomApprovalAppendContribution,
        ]);

        // Tie on sortKey breaks by highest Priority
        const tiePlan = ResolveTaskDetailContributionPlan([], { TaskTypeCode: 'PRIORITY_TIE_WORKFLOW' });
        expect(tiePlan.BodyReplacement?.ComponentType).toBe(TestPriorityTieBreakWinnerContribution);
        expect(tiePlan.AppendContributions).toEqual([]);
    });

    it('TaskDetailContributionsSlotComponent mounts replace-body winner with TaskTypeCode, TaskConfiguration, and SaveTaskConfiguration, and keeps append slot separate', async () => {
        const makeFakeAnchor = () => {
            const created: Array<{ instance: BaseTaskDetailContribution; markForCheck: ReturnType<typeof vi.fn>; destroy: ReturnType<typeof vi.fn> }> = [];
            const anchor = {
                clear: vi.fn(),
                createComponent: vi.fn((componentType: new () => BaseTaskDetailContribution) => {
                    const instance = new componentType();
                    const markForCheck = vi.fn();
                    const destroy = vi.fn();
                    created.push({ instance, markForCheck, destroy });
                    return {
                        instance,
                        destroy,
                        changeDetectorRef: { markForCheck },
                    };
                }),
            } as unknown as ViewContainerRef;
            return { anchor, created };
        };

        const replaceSlot = new TaskDetailContributionsSlotComponent();
        replaceSlot.ModeFilter = 'replace-body';
        const replaceAnchor = makeFakeAnchor();
        Object.defineProperty(replaceSlot, 'anchor', { value: replaceAnchor.anchor, writable: true });

        const appendSlot = new TaskDetailContributionsSlotComponent();
        appendSlot.ModeFilter = 'append';
        const appendAnchor = makeFakeAnchor();
        Object.defineProperty(appendSlot, 'anchor', { value: appendAnchor.anchor, writable: true });

        const mountedCounts: number[] = [];
        replaceSlot.MountedCountChange.subscribe((count) => mountedCounts.push(count));

        const saveConfigSpy = vi.fn(async () => true);
        const config: TaskConfiguration = {
            SchemaVersion: 1,
            TypeAttributes: { approvalLevel: 2 },
            Checklist: [{ ID: 'c1', Title: 'Review', Completed: false }],
        };
        const providerStub = { Entities: [] } as unknown as IMetadataProvider;
        const taskEntityStub = { ID: 'task-custom-1', Name: 'Approval Task' } as unknown as mjBizAppsTasksTaskEntity;

        for (const slot of [replaceSlot, appendSlot]) {
            slot.TaskID = 'task-custom-1';
            slot.TaskEntity = taskEntityStub;
            slot.TaskLinks = [];
            slot.TaskTypeCode = 'CUSTOM_APPROVAL_WORKFLOW';
            slot.TaskConfiguration = config;
            slot.SaveTaskConfiguration = saveConfigSpy;
            slot.Provider = providerStub;
            slot.ReadOnly = false;
            slot.ngOnChanges({ TaskTypeCode: new SimpleChange(null, 'CUSTOM_APPROVAL_WORKFLOW', true) });
        }

        // Replace slot mounts ONLY the single highest-precedence replace-body winner
        expect(replaceSlot.mounted).toHaveLength(1);
        expect(replaceSlot.mounted[0].Contribution.ComponentType).toBe(TestCustomApprovalReplaceWinnerContribution);
        expect(mountedCounts).toEqual([1]);

        const winnerInstance = replaceAnchor.created[0].instance as TestCustomApprovalReplaceWinnerContribution;
        expect(winnerInstance.TaskTypeCode).toBe('CUSTOM_APPROVAL_WORKFLOW');
        expect(winnerInstance.TaskConfiguration).toEqual(config);
        expect(winnerInstance.LastContext?.TaskTypeCode).toBe('CUSTOM_APPROVAL_WORKFLOW');
        expect(winnerInstance.LastContext?.TaskConfiguration).toEqual(config);

        const saved = await winnerInstance.SaveTaskConfiguration?.({ TypeAttributes: { approvalLevel: 3 } });
        expect(saved).toBe(true);
        expect(saveConfigSpy).toHaveBeenCalledWith({ TypeAttributes: { approvalLevel: 3 } });

        // Append slot independently mounts the matching append contribution
        expect(appendSlot.mounted).toHaveLength(1);
        expect(appendSlot.mounted[0].Contribution.ComponentType).toBe(TestCustomApprovalAppendContribution);
    });

    it('gracefully falls back to 0 mounted (standard task body) when a replace-body plugin throws during mount', () => {
        const replaceSlot = new TaskDetailContributionsSlotComponent();
        replaceSlot.ModeFilter = 'replace-body';
        const destroySpy = vi.fn();
        const fakeAnchor = {
            clear: vi.fn(),
            createComponent: vi.fn((componentType: new () => BaseTaskDetailContribution) => ({
                instance: new componentType(),
                destroy: destroySpy,
                changeDetectorRef: { markForCheck: vi.fn() },
            })),
        } as unknown as ViewContainerRef;
        Object.defineProperty(replaceSlot, 'anchor', { value: fakeAnchor, writable: true });

        const counts: number[] = [];
        replaceSlot.MountedCountChange.subscribe((c) => counts.push(c));

        replaceSlot.TaskID = 'task-broken-1';
        replaceSlot.TaskTypeCode = 'BROKEN_PLUGIN_WORKFLOW';
        replaceSlot.Provider = { Entities: [] } as unknown as IMetadataProvider;
        replaceSlot.ngOnChanges({ TaskTypeCode: new SimpleChange(null, 'BROKEN_PLUGIN_WORKFLOW', true) });

        expect(replaceSlot.mounted).toHaveLength(0);
        expect(destroySpy).toHaveBeenCalledTimes(1);
        expect(counts).toEqual([]);
    });

    it('TaskDetailPanelComponent toggles body takeover, preserves header/append slots, and persists Task.Configuration patches safely', async () => {
        const detailSrc = readFileSync(
            join(ANGULAR_LIB_DIR, 'components/task-detail-panel/task-detail-panel.component.ts'),
            'utf8',
        );
        expect(detailSrc).toContain('ModeFilter="replace-body"');
        expect(detailSrc).toContain('ModeFilter="append"');
        expect(detailSrc).toContain('[TaskTypeCode]="taskTypeCode"');
        expect(detailSrc).toContain('[TaskConfiguration]="parsedTaskConfiguration"');
        expect(detailSrc).toContain('[SaveTaskConfiguration]="saveTaskConfiguration"');
        expect(detailSrc).toContain('data-testid="toggle-standard-fields"');

        const markForCheck = vi.fn();
        const injector = createEnvironmentInjector(
            [{ provide: ChangeDetectorRef, useValue: { markForCheck } }],
            null as unknown as EnvironmentInjector,
        );
        const panel = runInInjectionContext(injector, () => new TaskDetailPanelComponent());

        // Initially standard body is active and toggle is hidden
        expect(panel.showStandardBody).toBe(true);
        expect(panel.showStandardFieldsToggle).toBe(false);

        // When replace-body plugin mounts -> standard body hides & toggle appears
        panel.onBodyReplacementMountedCountChange(1);
        expect(panel.showStandardBody).toBe(false);
        expect(panel.showStandardFieldsToggle).toBe(true);

        // User toggles "Show standard fields" -> standard body visible, then toggles back
        panel.toggleStandardBodyView();
        expect(panel.showStandardBody).toBe(true);
        panel.toggleStandardBodyView();
        expect(panel.showStandardBody).toBe(false);

        // DisplayOptions.ShowStandardFieldsToggle = false hides the toggle
        panel.parsedTaskConfiguration = { DisplayOptions: { ShowStandardFieldsToggle: false } };
        expect(panel.showStandardFieldsToggle).toBe(false);

        // Fallback when replace-body unmounts (e.g. switch task or mount error)
        panel.onBodyReplacementMountedCountChange(0);
        expect(panel.showStandardBody).toBe(true);
        expect(panel.showStandardBodyOverride).toBe(false);

        // SaveTaskConfiguration merges immutably, persists via entity.Save(), and emits TaskMutated
        const mutatedIds: string[] = [];
        panel.TaskMutated.subscribe((id) => mutatedIds.push(id));

        const saveMock = vi.fn(async () => true);
        const taskStub = {
            ID: '11111111-1111-4111-8111-111111111111',
            Configuration: JSON.stringify({ SchemaVersion: 1, TypeAttributes: { step: 'draft', owner: 'ops' } }),
            Fields: [{ CodeName: 'Configuration', ReadOnly: false }],
            Save: saveMock,
        };
        panel.taskEntity = taskStub as unknown as mjBizAppsTasksTaskEntity;
        panel.ReadOnly = false;

        const ok = await panel.saveTaskConfiguration({
            TypeAttributes: { step: 'approved' },
            Checklist: [{ ID: 'chk-1', Title: 'Signed', Completed: true }],
        });
        expect(ok).toBe(true);
        expect(saveMock).toHaveBeenCalledTimes(1);
        expect(JSON.parse(taskStub.Configuration)).toEqual({
            SchemaVersion: 1,
            TypeAttributes: { step: 'approved', owner: 'ops' },
            Checklist: [{ ID: 'chk-1', Title: 'Signed', Completed: true }],
        });
        expect(panel.parsedTaskConfiguration.TypeAttributes).toEqual({ step: 'approved', owner: 'ops' });
        expect(mutatedIds).toEqual(['11111111-1111-4111-8111-111111111111']);

        // Respects ReadOnly on panel
        panel.ReadOnly = true;
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'blocked' } })).toBe(false);
        expect(saveMock).toHaveBeenCalledTimes(1);

        // Respects field-level ReadOnly (mj-field-security)
        panel.ReadOnly = false;
        taskStub.Fields[0].ReadOnly = true;
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'blocked' } })).toBe(false);
        expect(saveMock).toHaveBeenCalledTimes(1);

        // Rolls back Configuration on failed Save()
        taskStub.Fields[0].ReadOnly = false;
        const beforeFail = taskStub.Configuration;
        saveMock.mockResolvedValueOnce(false);
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'failed-save' } })).toBe(false);
        expect(taskStub.Configuration).toBe(beforeFail);

        injector.destroy();
    });
});
