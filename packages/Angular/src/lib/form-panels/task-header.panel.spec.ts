// @vitest-environment jsdom
import '@angular/compiler';
import { CommonModule } from '@angular/common';
import {
    Component,
    Directive,
    EventEmitter,
    Input,
    Output,
    provideZonelessChangeDetection,
} from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import { UserInfoEngine } from '@memberjunction/core-entities';
import { BaseFormComponent, BaseFormPanel, type FormNavigationEvent } from '@memberjunction/ng-base-forms';
import {
    MJBadgeComponent,
    MJCardComponent,
    MJMetricComponent,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import type { TaskStatusValue, TaskWidgetTypeStatus } from '@mj-biz-apps/tasks-ng-widgets';
import { LoadBizAppsTasksClient } from '../../public-api';
import { TaskHeaderPanel } from './task-header.panel';

const HERE = dirname(fileURLToPath(import.meta.url));

@Directive({
    standalone: true,
    selector: '[mjRecordLink]',
})
class StubRecordLinkDirective {
    @Input() public mjRecordLink: mjBizAppsTasksTaskEntity | '' | null = null;
    @Input() public FieldName = '';
    @Input() public EntityName = '';
    @Input() public RecordID: string | null | undefined = null;
    @Input() public DisplayName: string | null | undefined = null;
    @Input() public Provider: IMetadataProvider | null = null;
    @Output() public Navigate = new EventEmitter<FormNavigationEvent>();
}

@Component({
    standalone: true,
    selector: 'mjt-completion-ring',
    template: `<span class="stub-completion-ring">{{ Status }}</span>`,
})
class StubCompletionRingComponent {
    @Input() public Status: string = 'Open';
    @Input() public TaskName = '';
    @Input() public Size = 'lg';
    @Input() public Disabled = false;
    @Output() public Toggled = new EventEmitter<TaskStatusValue>();
}

@Component({
    standalone: true,
    selector: 'mjt-workflow-stepper',
    template: `<span class="stub-workflow-stepper"></span>`,
})
class StubWorkflowStepperComponent {
    @Input() public Statuses: TaskWidgetTypeStatus[] = [];
    @Input() public ActiveStatusID: string | null = null;
    @Input() public ReadOnly = false;
    @Output() public StageSelected = new EventEmitter<TaskWidgetTypeStatus>();
}

let testEnvInitialized = false;
function ensureTestEnv(): void {
    if (testEnvInitialized) return;
    TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    testEnvInitialized = true;
}

type TaskRecordStub = Pick<
    mjBizAppsTasksTaskEntity,
    | 'ID'
    | 'Name'
    | 'Status'
    | 'Priority'
    | 'PercentComplete'
    | 'StartedAt'
    | 'DueAt'
    | 'TypeID'
    | 'Type'
    | 'CategoryID'
    | 'Category'
    | 'OrganizationID'
    | 'Organization'
    | 'ParentID'
    | 'Parent'
    | 'TaskTypeStatusID'
    | 'HoursEstimated'
    | 'HoursActual'
    | 'IsSaved'
>;

function makeTaskRecord(overrides: Partial<TaskRecordStub> = {}): mjBizAppsTasksTaskEntity {
    const base: TaskRecordStub = {
        ID: '11111111-1111-4111-8111-111111111111',
        Name: 'Ship MJ 6.3 RelatedRecordCollection',
        Status: 'InProgress',
        Priority: 'High',
        PercentComplete: 65,
        StartedAt: new Date('2026-11-10T12:00:00.000Z'),
        DueAt: new Date('2026-12-15T12:00:00.000Z'),
        TypeID: '22222222-2222-4222-8222-222222222222',
        Type: 'Deliverable',
        CategoryID: '33333333-3333-4333-8333-333333333333',
        Category: 'Engineering',
        OrganizationID: '44444444-4444-4444-8444-444444444444',
        Organization: 'International Cheese Federation',
        ParentID: '55555555-5555-4555-8555-555555555555',
        Parent: 'Q4 Release Epic',
        TaskTypeStatusID: null,
        HoursEstimated: 12.5,
        HoursActual: 9.25,
        IsSaved: false,
        ...overrides,
    };
    return base as mjBizAppsTasksTaskEntity;
}

function createFormStub(): BaseFormComponent {
    const stub: { OnFormNavigate: (event: FormNavigationEvent) => void } = {
        OnFormNavigate: vi.fn(),
    };
    return stub as BaseFormComponent;
}

describe('TaskHeaderPanel UI Primitives & Registration', () => {
    beforeAll(() => {
        ensureTestEnv();
    });

    beforeEach(() => {
        vi.restoreAllMocks();
        vi.spyOn(UserInfoEngine.Instance, 'GetSetting').mockReturnValue(undefined);
        vi.spyOn(UserInfoEngine.Instance, 'SetSettingDebounced').mockImplementation(() => {});

        TestBed.resetTestingModule();
        TestBed.configureTestingModule({
            declarations: [TaskHeaderPanel],
            imports: [
                CommonModule,
                MJSurfaceComponent,
                MJCardComponent,
                MJBadgeComponent,
                MJMetricComponent,
                StubRecordLinkDirective,
                StubCompletionRingComponent,
                StubWorkflowStepperComponent,
            ],
            providers: [provideZonelessChangeDetection()],
        });
    });

    it('renders bare frameless padding-none mj-surface, mj-card, mj-badge chips, and mj-metric KPIs in exact baseline order', () => {
        const fixture = TestBed.createComponent(TaskHeaderPanel);
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const surface = root.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);

        const card = root.querySelector('mj-card.mjt-hero');
        expect(card).not.toBeNull();

        const statusBadge = root.querySelector('mj-badge[data-field="status"]');
        const priorityBadge = root.querySelector('mj-badge[data-field="priority"]');
        const typeBadge = root.querySelector('mj-badge[data-field="type"]');
        expect(statusBadge?.textContent?.trim()).toBe('In Progress');
        expect(priorityBadge?.textContent?.trim()).toBe('High');
        expect(typeBadge?.textContent?.trim()).toBe('Deliverable');

        const metricLabels = Array.from(root.querySelectorAll('mj-metric .mj-metric-label')).map((el) =>
            el.textContent?.trim(),
        );
        expect(metricLabels).toEqual(['Progress', 'Due Date', 'Estimated Effort', 'Actual Logged']);

        const metricValues = Array.from(root.querySelectorAll('mj-metric .mj-metric-value')).map((el) =>
            el.textContent?.trim(),
        );
        expect(metricValues[0]).toBe('65%');
        expect(metricValues[2]).toBe('12.5h');
        expect(metricValues[3]).toBe('9.25h');
    });

    it('maps all Task Status and Priority values onto mj-badge semantic tones and preserves empty placeholders', () => {
        const statuses: Array<{ status: mjBizAppsTasksTaskEntity['Status']; label: string }> = [
            { status: 'Open', label: 'Open' },
            { status: 'InProgress', label: 'In Progress' },
            { status: 'Blocked', label: 'Blocked' },
            { status: 'Completed', label: 'Completed' },
            { status: 'Cancelled', label: 'Cancelled' },
        ];
        for (const item of statuses) {
            const fixture = TestBed.createComponent(TaskHeaderPanel);
            fixture.componentInstance.Record = makeTaskRecord({ Status: item.status });
            fixture.componentInstance.FormComponent = createFormStub();
            fixture.detectChanges();
            const badge = (fixture.nativeElement as HTMLElement).querySelector('mj-badge[data-field="status"]');
            expect(badge?.textContent?.trim()).toBe(item.label);
            fixture.destroy();
        }

        const emptyFixture = TestBed.createComponent(TaskHeaderPanel);
        const emptyRecord = makeTaskRecord({
            Name: '',
            DueAt: null,
            StartedAt: null,
            HoursEstimated: null,
            HoursActual: null,
            Priority: 'Low',
        });
        Object.defineProperty(emptyRecord, 'PercentComplete', { value: null, configurable: true });
        Object.defineProperty(emptyRecord, 'Type', { value: null, configurable: true });
        emptyFixture.componentInstance.Record = emptyRecord;
        emptyFixture.componentInstance.FormComponent = createFormStub();
        emptyFixture.detectChanges();

        const emptyRoot = emptyFixture.nativeElement as HTMLElement;
        expect(emptyFixture.componentInstance.Title).toBe('New Task');
        expect(emptyFixture.componentInstance.Schedule).toBe('—');
        const metricLabels = Array.from(emptyRoot.querySelectorAll('mj-metric .mj-metric-label')).map((el) =>
            el.textContent?.trim(),
        );
        expect(metricLabels).toEqual(['Progress', 'Due Date']);
        const metricValues = Array.from(emptyRoot.querySelectorAll('mj-metric .mj-metric-value')).map((el) =>
            el.textContent?.trim(),
        );
        expect(metricValues).toEqual(['0%', '—']);
        expect(emptyRoot.querySelector('mj-badge[data-field="type"]')).toBeNull();
    });

    it('preserves BaseFormPanel registration (slot=header, sortKey=100) and coding standards', () => {
        LoadBizAppsTasksClient();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseFormPanel, 'form-panel:Tasks:header');
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(TaskHeaderPanel);
        expect(reg?.Metadata?.['entity']).toBe('MJ_BizApps_Tasks: Tasks');
        expect(reg?.Metadata?.['slot']).toBe('header');
        expect(reg?.Metadata?.['sortKey']).toBe(100);

        const taskFormReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormComponent,
            'MJ_BizApps_Tasks: Tasks',
        );
        expect(taskFormReg).toBeDefined();

        const html = readFileSync(resolve(HERE, 'task-header.panel.html'), 'utf8');
        const ts = readFileSync(resolve(HERE, 'task-header.panel.ts'), 'utf8');
        expect(html).not.toMatch(/\bfa-(?:light|duotone|thin|sharp|kit|regular)\b/);
        expect(ts).not.toMatch(/\blocalStorage\b/);
    });
});
