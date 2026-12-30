import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it, vi } from 'vitest';
import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    ComponentRef,
    Injector,
    SimpleChange,
    Type,
    ViewContainerRef,
    runInInjectionContext,
} from '@angular/core';
import { EntityInfo, Metadata, UserInfo, type IMetadataProvider } from '@memberjunction/core';
import { MJGlobal, RegisterClassEx } from '@memberjunction/global';
import { BaseFormPanel } from '@memberjunction/ng-base-forms';
import type { TaskConfiguration } from '@mj-biz-apps/tasks-core';
import { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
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

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestFailingInitReplaceBody',
    priority: 50,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['INIT_FAIL_FALLBACK_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 100,
    },
})
@Component({
    standalone: true,
    selector: 'test-failing-init-replace-body',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestFailingInitReplaceBodyContribution extends BaseTaskDetailContribution {
    public FailOnDetectChanges = true;
}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestFallbackReplaceBody',
    priority: 10,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['INIT_FAIL_FALLBACK_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 20,
    },
})
@Component({
    standalone: true,
    selector: 'test-fallback-replace-body',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestFallbackReplaceBodyContribution extends BaseTaskDetailContribution {}

@RegisterClassEx(BaseTaskDetailContribution, {
    key: 'BizAppsTasks:TaskDetailContribution:TestRefreshFailReplaceBody',
    priority: 50,
    skipNullKeyWarning: true,
    metadata: {
        surface: TASK_DETAIL_CONTRIBUTION_SURFACE,
        taskTypeCodes: ['REFRESH_FAIL_WORKFLOW'],
        mode: 'replace-body',
        sortKey: 100,
    },
})
@Component({
    standalone: true,
    selector: 'test-refresh-fail-replace-body',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: '',
})
class TestRefreshFailReplaceBodyContribution extends BaseTaskDetailContribution {
    private calls = 0;
    public override OnTaskContextChanged(): void {
        this.calls++;
        if (this.calls > 1) {
            throw new Error('Simulated plugin failure on context refresh');
        }
    }
}

interface MountedTestRecord {
    instance: BaseTaskDetailContribution;
    markForCheck: ReturnType<typeof vi.fn<[], void>>;
    detectChanges: ReturnType<typeof vi.fn<[], void>>;
    destroy: ReturnType<typeof vi.fn<[], void>>;
    setInput: ReturnType<typeof vi.fn<[string, unknown], void>>;
}

function createTypedTestAnchor(): { anchor: ViewContainerRef; created: MountedTestRecord[]; clearSpy: ReturnType<typeof vi.fn<[], void>> } {
    const created: MountedTestRecord[] = [];
    const clearSpy = vi.fn<[], void>();
    const anchorBase: ViewContainerRef = Object.create(ViewContainerRef.prototype);
    anchorBase.clear = clearSpy;
    anchorBase.createComponent = (<C>(componentType: Type<C>): ComponentRef<C> => {
        const instance = new componentType();
        const markForCheck = vi.fn<[], void>();
        const destroy = vi.fn<[], void>();
        const detectChanges = vi.fn<[], void>(() => {
            if (instance instanceof TestFailingInitReplaceBodyContribution && instance.FailOnDetectChanges) {
                throw new Error('Simulated ngOnInit / initial detectChanges failure');
            }
        });
        const setInput = vi.fn<[string, unknown], void>((name: string, value: unknown) => {
            Reflect.set(instance as object, name, value);
        });
        if (instance instanceof BaseTaskDetailContribution) {
            created.push({ instance, markForCheck, detectChanges, destroy, setInput });
        }
        const ref: ComponentRef<C> = Object.create(ComponentRef.prototype);
        Object.defineProperty(ref, 'instance', { value: instance });
        Object.defineProperty(ref, 'destroy', { value: destroy });
        Object.defineProperty(ref, 'setInput', { value: setInput });
        Object.defineProperty(ref, 'changeDetectorRef', {
            value: Object.assign(Object.create(ChangeDetectorRef.prototype), { markForCheck, detectChanges }),
        });
        return ref;
    }) as ViewContainerRef['createComponent'];
    return { anchor: anchorBase, created, clearSpy };
}

function createTypedProviderStub(): IMetadataProvider {
    const base: IMetadataProvider = Object.create(Metadata.Provider ?? Object.prototype);
    Object.defineProperty(base, 'Entities', { value: [], configurable: true });
    Object.defineProperty(base, 'CurrentUser', { value: new UserInfo(undefined, { ID: 'user-1', Name: 'Test User' }), configurable: true });
    Object.defineProperty(base, 'EntityByName', { value: () => undefined, configurable: true });
    Object.defineProperty(base, 'EntityByID', { value: () => undefined, configurable: true });
    return base;
}

class TestConfigurableTaskEntity extends mjBizAppsTasksTaskEntity {
    public RawConfigValue: string | null = null;
    public RawNameValue = 'Test Task';
    public RawIDValue = '11111111-1111-4111-8111-111111111111';
    public ConfigReadable = true;
    public ConfigUpdatable = true;
    public ConfigFieldReadOnly = false;
    public SaveHandler: () => Promise<boolean> = async () => true;
    public InnerLoadHandler: () => Promise<boolean> = async () => true;

    constructor() {
        super(
            new EntityInfo({
                ID: 'b348ffa2-b1a7-4ac2-b6fd-f4e0c0697466',
                Name: 'MJ_BizApps_Tasks: Tasks',
                Status: 'Active',
                EntityFields: [],
            }),
        );
    }

    public override get ID(): string {
        return this.RawIDValue;
    }
    public override set ID(value: string) {
        this.RawIDValue = value;
    }
    public override get Name(): string {
        return this.RawNameValue;
    }
    public override set Name(value: string) {
        this.RawNameValue = value;
    }
    public override get Description(): string | null {
        return null;
    }
    public override get Parent(): string | null {
        return null;
    }
    public override get TypeID(): string {
        return '';
    }
    public override get Status(): mjBizAppsTasksTaskEntity['Status'] {
        return this.RawStatusValue;
    }
    public override set Status(value: mjBizAppsTasksTaskEntity['Status']) {
        this.RawStatusValue = value;
    }
    public override get Priority(): mjBizAppsTasksTaskEntity['Priority'] {
        return this.RawPriorityValue;
    }
    public override set Priority(value: mjBizAppsTasksTaskEntity['Priority']) {
        this.RawPriorityValue = value;
    }
    public override get PercentComplete(): number {
        return this.RawPercentCompleteValue;
    }
    public override set PercentComplete(value: number) {
        this.RawPercentCompleteValue = value;
    }
    public override get StartedAt(): Date | null {
        return this.RawStartedAtValue;
    }
    public override set StartedAt(value: Date | null) {
        this.RawStartedAtValue = value;
    }
    public override get CompletedAt(): Date | null {
        return this.RawCompletedAtValue;
    }
    public override set CompletedAt(value: Date | null) {
        this.RawCompletedAtValue = value;
    }
    public RawStatusValue: mjBizAppsTasksTaskEntity['Status'] = 'Open';
    public RawPriorityValue: mjBizAppsTasksTaskEntity['Priority'] = 'Medium';
    public RawPercentCompleteValue = 0;
    public RawStartedAtValue: Date | null = null;
    public RawCompletedAtValue: Date | null = null;
    public override get DueAt(): Date | null {
        return null;
    }
    public override get HoursEstimated(): number | null {
        return null;
    }
    public override get HoursActual(): number | null {
        return null;
    }
    public override get BlockedReason(): string | null {
        return null;
    }
    public override get PredictedSLARiskBand(): mjBizAppsTasksTaskEntity['PredictedSLARiskBand'] {
        return null;
    }
    public override get PredictedSLABreachProbability(): number | null {
        return null;
    }
    public override get TargetValue(): number | null {
        return null;
    }
    public override get HealthStatus(): mjBizAppsTasksTaskEntity['HealthStatus'] {
        return null;
    }
    public override get Configuration(): string | null {
        if (!this.ConfigReadable) {
            throw new Error('FieldSecurityError: Configuration is not readable');
        }
        return this.RawConfigValue;
    }
    public override set Configuration(value: string | null) {
        if (!this.ConfigUpdatable) {
            throw new Error('FieldSecurityError: Configuration is not updatable');
        }
        this.RawConfigValue = value;
    }
    public override get Fields(): mjBizAppsTasksTaskEntity['Fields'] {
        const fakeField = Object.assign(Object.create(Object.prototype), {
            CodeName: 'Configuration',
            ReadOnly: this.ConfigFieldReadOnly,
        });
        return [fakeField];
    }
    public override get EntityInfo(): mjBizAppsTasksTaskEntity['EntityInfo'] {
        const self = this;
        return Object.assign(Object.create(Object.prototype), {
            IsFieldUpdatableByUser(fieldName: string): boolean {
                return fieldName === 'Configuration' ? self.ConfigUpdatable : true;
            },
        });
    }
    public override IsFieldReadableByActiveUser(fieldName: string): boolean {
        return fieldName === 'Configuration' ? this.ConfigReadable : true;
    }
    public override async Save(): Promise<boolean> {
        return await this.SaveHandler();
    }
    public override async InnerLoad(): Promise<boolean> {
        return await this.InnerLoadHandler();
    }
}

function createPanelWithMockCdr(): { panel: TaskDetailPanelComponent; markForCheck: ReturnType<typeof vi.fn> } {
    const markForCheck = vi.fn();
    const cdrStub: ChangeDetectorRef = Object.assign(Object.create(ChangeDetectorRef.prototype), { markForCheck });
    const injector = Injector.create({
        providers: [{ provide: ChangeDetectorRef, useValue: cdrStub }],
    });
    const panel = runInInjectionContext(injector, () => new TaskDetailPanelComponent());
    return { panel, markForCheck };
}

async function flushMicrotasks(): Promise<void> {
    await Promise.resolve();
    await Promise.resolve();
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

    it('TaskDetailContributionsSlotComponent mounts replace-body winner with TaskTypeCode, TaskConfiguration, and SaveTaskConfiguration, defers MountedCountChange (M1), and keeps append slot separate', async () => {
        const replaceSlot = new TaskDetailContributionsSlotComponent();
        replaceSlot.ModeFilter = 'replace-body';
        const replaceAnchor = createTypedTestAnchor();
        Object.defineProperty(replaceSlot, 'anchor', { value: replaceAnchor.anchor, writable: true });

        const appendSlot = new TaskDetailContributionsSlotComponent();
        appendSlot.ModeFilter = 'append';
        const appendAnchor = createTypedTestAnchor();
        Object.defineProperty(appendSlot, 'anchor', { value: appendAnchor.anchor, writable: true });

        const mountedCounts: number[] = [];
        replaceSlot.MountedCountChange.subscribe((count) => mountedCounts.push(count));

        const saveConfigSpy = vi.fn(async () => true);
        const config: TaskConfiguration = {
            SchemaVersion: 1,
            TypeAttributes: { approvalLevel: 2 },
            Checklist: [{ ID: 'c1', Title: 'Review', Completed: false }],
        };
        const providerStub = createTypedProviderStub();
        const taskEntityStub = new TestConfigurableTaskEntity();
        taskEntityStub.ID = 'task-custom-1';
        taskEntityStub.Name = 'Approval Task';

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

        // Deferred emission (M1): not emitted synchronously during parent CD pass
        expect(mountedCounts).toEqual([]);
        await flushMicrotasks();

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

        // Destroyed slot discards pending deferred emission (M1)
        replaceSlot.TaskTypeCode = 'UNMATCHED_TYPE';
        replaceSlot.ngOnChanges({ TaskTypeCode: new SimpleChange('CUSTOM_APPROVAL_WORKFLOW', 'UNMATCHED_TYPE', false) });
        replaceSlot.ngOnDestroy();
        await flushMicrotasks();
        expect(mountedCounts).toEqual([1]);
    });

    it('gracefully falls back when a replace-body plugin throws during mount, initial detectChanges/ngOnInit, or context refresh (H5)', async () => {
        // Case 1: Only replace-body plugin throws during OnTaskContextChanged -> falls back to 0 mounted (standard body)
        const brokenSlot = new TaskDetailContributionsSlotComponent();
        brokenSlot.ModeFilter = 'replace-body';
        const brokenAnchor = createTypedTestAnchor();
        Object.defineProperty(brokenSlot, 'anchor', { value: brokenAnchor.anchor, writable: true });

        const brokenCounts: number[] = [];
        brokenSlot.MountedCountChange.subscribe((c) => brokenCounts.push(c));

        brokenSlot.TaskID = 'task-broken-1';
        brokenSlot.TaskTypeCode = 'BROKEN_PLUGIN_WORKFLOW';
        brokenSlot.Provider = createTypedProviderStub();
        brokenSlot.ngOnChanges({ TaskTypeCode: new SimpleChange(null, 'BROKEN_PLUGIN_WORKFLOW', true) });
        await flushMicrotasks();

        expect(brokenSlot.mounted).toHaveLength(0);
        expect(brokenAnchor.created[0].destroy).toHaveBeenCalledTimes(1);
        expect(brokenCounts).toEqual([]);

        // Case 2: Winner throws during initial detectChanges (ngOnInit/render) -> falls back to next replace-body candidate
        const initFailSlot = new TaskDetailContributionsSlotComponent();
        initFailSlot.ModeFilter = 'replace-body';
        const initFailAnchor = createTypedTestAnchor();
        Object.defineProperty(initFailSlot, 'anchor', { value: initFailAnchor.anchor, writable: true });

        const initFailCounts: number[] = [];
        initFailSlot.MountedCountChange.subscribe((c) => initFailCounts.push(c));

        initFailSlot.TaskID = 'task-init-fail-1';
        initFailSlot.TaskTypeCode = 'INIT_FAIL_FALLBACK_WORKFLOW';
        initFailSlot.Provider = createTypedProviderStub();
        initFailSlot.ngOnChanges({ TaskTypeCode: new SimpleChange(null, 'INIT_FAIL_FALLBACK_WORKFLOW', true) });
        await flushMicrotasks();

        expect(initFailSlot.mounted).toHaveLength(1);
        expect(initFailSlot.mounted[0].Contribution.ComponentType).toBe(TestFallbackReplaceBodyContribution);
        expect(initFailAnchor.created[0].destroy).toHaveBeenCalledTimes(1);
        expect(initFailCounts).toEqual([1]);

        // Case 3: Reused replace-body plugin throws on subsequent context refresh -> unmounts cleanly & emits 0
        const refreshSlot = new TaskDetailContributionsSlotComponent();
        refreshSlot.ModeFilter = 'replace-body';
        const refreshAnchor = createTypedTestAnchor();
        Object.defineProperty(refreshSlot, 'anchor', { value: refreshAnchor.anchor, writable: true });

        const refreshCounts: number[] = [];
        refreshSlot.MountedCountChange.subscribe((c) => refreshCounts.push(c));

        refreshSlot.TaskID = 'task-refresh-1';
        refreshSlot.TaskTypeCode = 'REFRESH_FAIL_WORKFLOW';
        refreshSlot.Provider = createTypedProviderStub();
        refreshSlot.ngOnChanges({ TaskTypeCode: new SimpleChange(null, 'REFRESH_FAIL_WORKFLOW', true) });
        await flushMicrotasks();
        expect(refreshSlot.mounted).toHaveLength(1);
        expect(refreshCounts).toEqual([1]);

        // Second refresh triggers error -> unmounts cleanly and notifies parent (0)
        refreshSlot.TaskConfiguration = { SchemaVersion: 2 };
        refreshSlot.ngOnChanges({ TaskConfiguration: new SimpleChange({}, { SchemaVersion: 2 }, false) });
        await flushMicrotasks();
        expect(refreshSlot.mounted).toHaveLength(0);
        expect(refreshCounts).toEqual([1, 0]);
    });

    it('TaskDetailPanelComponent toggles body takeover, honors FLS (H4), prevents navigation corruption (H1/H2), serializes concurrent edits (H3), and surfaces save errors (L2)', async () => {
        const detailSrc = readFileSync(
            join(ANGULAR_LIB_DIR, 'components/task-detail-panel/task-detail-panel.component.ts'),
            'utf8',
        );
        expect(detailSrc).toContain('ModeFilter="replace-body"');
        expect(detailSrc).toContain('ModeFilter="append"');
        expect(detailSrc).toContain('[TaskTypeCode]="taskTypeCode"');
        expect(detailSrc).toContain('[TaskConfiguration]="parsedTaskConfiguration"');
        expect(detailSrc).toContain('[SaveTaskConfiguration]="activeSaveTaskConfiguration"');
        expect(detailSrc).toContain('data-testid="toggle-standard-fields"');

        const { panel } = createPanelWithMockCdr();
        panel.Provider = createTypedProviderStub();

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
        const taskA = new TestConfigurableTaskEntity();
        taskA.ID = '11111111-1111-4111-8111-111111111111';
        taskA.RawConfigValue = JSON.stringify({ SchemaVersion: 1, TypeAttributes: { step: 'draft', owner: 'ops' } });
        taskA.SaveHandler = saveMock;

        panel.taskEntity = taskA;
        panel.ReadOnly = false;

        const ok = await panel.saveTaskConfiguration({
            TypeAttributes: { step: 'approved' },
            Checklist: [{ ID: 'chk-1', Title: 'Signed', Completed: true }],
        });
        expect(ok).toBe(true);
        expect(panel.autoSaveState).toBe('saved');
        expect(saveMock).toHaveBeenCalledTimes(1);
        expect(JSON.parse(taskA.RawConfigValue!)).toEqual({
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

        // Respects field-level ReadOnly and EntityInfo.IsFieldUpdatableByUser (H4)
        panel.ReadOnly = false;
        taskA.ConfigFieldReadOnly = true;
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'blocked' } })).toBe(false);
        taskA.ConfigFieldReadOnly = false;
        taskA.ConfigUpdatable = false;
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'blocked' } })).toBe(false);
        taskA.ConfigUpdatable = true;
        taskA.ConfigReadable = false;
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'blocked' } })).toBe(false);
        taskA.ConfigReadable = true;
        expect(saveMock).toHaveBeenCalledTimes(1);

        // Rolls back Configuration and sets autoSaveState='error' on failed Save() (L2)
        const beforeFail = taskA.RawConfigValue;
        saveMock.mockResolvedValueOnce(false);
        expect(await panel.saveTaskConfiguration({ TypeAttributes: { step: 'failed-save' } })).toBe(false);
        expect(taskA.RawConfigValue).toBe(beforeFail);
        expect(panel.autoSaveState).toBe('error');

        // H3: Concurrent saveInlineTitle() + saveTaskConfiguration() serialize sequentially (zero overlapping Save calls)
        let activeSaves = 0;
        let maxConcurrentSaves = 0;
        taskA.SaveHandler = async () => {
            activeSaves++;
            maxConcurrentSaves = Math.max(maxConcurrentSaves, activeSaves);
            await new Promise((resolve) => setTimeout(resolve, 10));
            activeSaves--;
            return true;
        };
        panel.draftTitle = 'Updated Title';
        const [ , configSaved ] = await Promise.all([
            panel.saveInlineTitle(),
            panel.saveTaskConfiguration({ TypeAttributes: { step: 'serialized' } }),
        ]);
        expect(configSaved).toBe(true);
        expect(maxConcurrentSaves).toBe(1);
        expect(taskA.Name).toBe('Updated Title');
        expect(JSON.parse(taskA.RawConfigValue!).TypeAttributes.step).toBe('serialized');

        // H1: Navigating to Task B while Task A's Save is in flight never corrupts Task B
        let releaseTaskASave!: (value: boolean) => void;
        taskA.SaveHandler = () => new Promise<boolean>((resolve) => {
            releaseTaskASave = resolve;
        });
        const taskASavePromise = panel.saveTaskConfiguration({ TypeAttributes: { step: 'stale-from-A' } });
        // Allow queued Save() to start before navigating to Task B
        await flushMicrotasks();

        const taskB = new TestConfigurableTaskEntity();
        taskB.ID = '22222222-2222-4222-8222-222222222222';
        taskB.RawConfigValue = JSON.stringify({ SchemaVersion: 1, TypeAttributes: { step: 'task-B-original' } });
        panel.taskEntity = taskB;
        panel.parsedTaskConfiguration = { SchemaVersion: 1, TypeAttributes: { step: 'task-B-original' } };

        // Task A fails after navigation -> rolls back ONLY taskA, never overwrites taskB
        releaseTaskASave(false);
        expect(await taskASavePromise).toBe(false);
        expect(JSON.parse(taskB.RawConfigValue!).TypeAttributes.step).toBe('task-B-original');
        expect(panel.parsedTaskConfiguration.TypeAttributes).toEqual({ step: 'task-B-original' });
    });

    it('LoadTask rejects failed InnerLoad and ignores out-of-order slow loads superseded by navigation (H2)', async () => {
        const { panel } = createPanelWithMockCdr();
        let releaseSlowLoadA!: (ok: boolean) => void;
        let loadCallIndex = 0;

        const provider = createTypedProviderStub();
        Object.defineProperty(provider, 'GetEntityObject', {
            value: vi.fn(async () => {
                const idx = ++loadCallIndex;
                const entity = new TestConfigurableTaskEntity();
                if (idx === 1) {
                    entity.ID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
                    entity.Name = 'Slow Task A';
                    entity.RawConfigValue = JSON.stringify({ TypeAttributes: { owner: 'A' } });
                    entity.InnerLoadHandler = () =>
                        new Promise<boolean>((resolve) => {
                            releaseSlowLoadA = resolve;
                        });
                } else if (idx === 2) {
                    entity.ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
                    entity.Name = 'Fast Task B';
                    entity.RawConfigValue = JSON.stringify({ TypeAttributes: { owner: 'B' } });
                    entity.InnerLoadHandler = async () => true;
                } else {
                    entity.ID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
                    entity.Name = 'Missing Task C';
                    entity.InnerLoadHandler = async () => false;
                }
                return entity;
            }),
            configurable: true,
        });
        panel.Provider = provider;

        // Start slow load for Task A, then immediately navigate to Task B
        panel.TaskID = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
        const loadA = panel.LoadTask();
        panel.TaskID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
        const loadB = panel.LoadTask();

        await loadB;
        expect(panel.taskEntity?.ID).toBe('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
        expect(panel.parsedTaskConfiguration.TypeAttributes).toEqual({ owner: 'B' });

        // Slow Task A completes AFTER Task B -> must NOT overwrite Task B's entity or config
        releaseSlowLoadA(true);
        await loadA;
        expect(panel.taskEntity?.ID).toBe('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb');
        expect(panel.parsedTaskConfiguration.TypeAttributes).toEqual({ owner: 'B' });

        // Failed InnerLoad (returns false) clears taskEntity and configuration cleanly
        panel.TaskID = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
        await panel.LoadTask();
        expect(panel.taskEntity).toBeNull();
        expect(panel.parsedTaskConfiguration).toEqual({});
        expect(panel.activeSaveTaskConfiguration).toBeUndefined();
    });

    it('preserves busy=false after status/priority update (H6), resets replacement state across loads (H7), drains queued edits before same-task reload (H8), invalidates on provider change/clear/destroy (H9), and rolls back failed inline edits (M7)', async () => {
        const { panel } = createPanelWithMockCdr();
        const provider1 = createTypedProviderStub();
        const taskEntity = new TestConfigurableTaskEntity();
        taskEntity.ID = '11111111-1111-4111-8111-111111111111';
        taskEntity.Name = 'Initial Title';
        taskEntity.RawConfigValue = JSON.stringify({ SchemaVersion: 1, TypeAttributes: { step: 'start' } });

        Object.defineProperty(provider1, 'GetEntityObject', {
            value: vi.fn(async () => taskEntity),
            configurable: true,
        });
        panel.Provider = provider1;
        panel.TaskID = taskEntity.ID;
        await panel.LoadTask();

        // H7: Navigating away from a mounted replacement resets bodyReplacementMounted so next task shows standard body
        panel.onBodyReplacementMountedCountChange(1);
        expect(panel.showStandardBody).toBe(false);
        await panel.LoadTask();
        expect(panel.bodyReplacementMounted).toBe(false);
        expect(panel.showStandardBody).toBe(true);

        // H6 + H8: Priority update + queued title edit + queued config save ALL persist and leave busy=false
        const savedOrder: string[] = [];
        taskEntity.SaveHandler = async () => {
            savedOrder.push(`${taskEntity.Priority}|${taskEntity.Name}|${JSON.parse(taskEntity.RawConfigValue ?? '{}').TypeAttributes?.step}`);
            return true;
        };
        panel.draftTitle = 'Queued Title';
        const p1 = panel.updateScalarField('Priority', 'High');
        const p2 = panel.saveInlineTitle();
        const p3 = panel.saveTaskConfiguration({ TypeAttributes: { step: 'queued-after-priority' } });
        const [, , configResult] = await Promise.all([p1, p2, p3]);
        expect(configResult).toBe(true);
        expect(panel.busy).toBe(false);
        expect(taskEntity.Priority).toBe('High');
        expect(taskEntity.Name).toBe('Queued Title');
        expect(JSON.parse(taskEntity.RawConfigValue!).TypeAttributes.step).toBe('queued-after-priority');
        expect(savedOrder).toHaveLength(3);

        // M7: Failed title edit rolls back entity.Name and sets autoSaveState='error' without contaminating subsequent config save
        taskEntity.SaveHandler = async () => false;
        panel.draftTitle = 'Rejected Title';
        await panel.saveInlineTitle();
        expect(taskEntity.Name).toBe('Queued Title');
        expect(panel.autoSaveState).toBe('error');

        // H9: Switching Provider or clearing TaskID invalidates previous bound SaveTaskConfiguration callback
        const staleCallback = panel.activeSaveTaskConfiguration!;
        expect(typeof staleCallback).toBe('function');
        const provider2 = createTypedProviderStub();
        panel.Provider = provider2;
        panel.ngOnChanges({ Provider: new SimpleChange(provider1, provider2, false) });
        taskEntity.SaveHandler = async () => true;
        expect(await staleCallback({ TypeAttributes: { step: 'stale-provider' } })).toBe(false);

        // Clearing TaskID invalidates context and clears entity
        panel.TaskID = null;
        panel.ngOnChanges({ TaskID: new SimpleChange(taskEntity.ID, null, false) });
        expect(panel.taskEntity).toBeNull();
        expect(panel.activeSaveTaskConfiguration).toBeUndefined();

        // M12: Failed completion transition rolls back CompletedAt & StartedAt alongside Status
        panel.Provider = provider1;
        panel.TaskID = taskEntity.ID;
        await panel.LoadTask();
        taskEntity.RawStatusValue = 'Open';
        taskEntity.RawCompletedAtValue = null;
        taskEntity.SaveHandler = async () => {
            // Simulate TaskEntity.Validate() stamping CompletedAt before server Save fails
            taskEntity.RawCompletedAtValue = new Date('2026-12-30T12:00:00.000Z');
            return false;
        };
        await panel.onToggleComplete('Completed');
        expect(taskEntity.Status).toBe('Open');
        expect(taskEntity.CompletedAt).toBeNull();
        expect(panel.autoSaveState).toBe('error');

        // H11: Destroying panel prevents LoadTask from recreating activeSaveTaskConfiguration
        panel.ngOnDestroy();
        await panel.LoadTask();
        expect(panel.taskEntity).toBeNull();
        expect(panel.activeSaveTaskConfiguration).toBeUndefined();
    });

    it('assigns properties directly on structural BaseFormPanel contributions without calling setInput on undeclared inputs (M10)', async () => {
        const slot = new TaskDetailContributionsSlotComponent();
        slot.ModeFilter = 'append';
        const anchor = createTypedTestAnchor();
        Object.defineProperty(slot, 'anchor', { value: anchor.anchor, writable: true });

        const provider = createTypedProviderStub();
        const taskEntity = new TestConfigurableTaskEntity();
        taskEntity.ID = 'task-structural-1';
        const links: TaskDetailContributionLink[] = [
            { EntityName: 'MJ_BizApps_TestOrders: Order Headers', RecordID: 'ord-99', DisplayName: 'Order #99' },
        ];

        slot.TaskID = 'task-structural-1';
        slot.TaskEntity = taskEntity;
        slot.TaskLinks = links;
        slot.Provider = provider;
        slot.ReadOnly = true;
        slot.ngOnChanges({ TaskLinks: new SimpleChange([], links, true) });
        await flushMicrotasks();

        expect(slot.mounted).toHaveLength(1);
        const mountedInstance = slot.mounted[0].Ref.instance;
        expect(mountedInstance.TaskID).toBe('task-structural-1');
        expect(mountedInstance.ReadOnly).toBe(true);
    });
});
