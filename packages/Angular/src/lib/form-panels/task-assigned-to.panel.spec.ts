// @vitest-environment jsdom
import '@angular/compiler';
import { CommonModule } from '@angular/common';
import {
    ChangeDetectorRef,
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
import { LoadBizAppsTasksClient } from '../../public-api';
import { TaskAssignedToPanel } from './task-assigned-to.panel';
import { TaskHeaderPanel } from './task-header.panel';
import { NotifyTaskAssignmentsChanged, type TaskFormAssigneeItem } from './task-assignees.helper';
import { TaskDetailPanelComponent } from '../components/task-detail-panel/task-detail-panel.component';
import { TaskEditPanelComponent } from '../components/task-edit-panel/task-edit-panel.component';

const HERE = dirname(fileURLToPath(import.meta.url));

@Directive({
    standalone: true,
    selector: '[mjRecordLink]',
})
class StubRecordLinkDirective {
    @Input() public mjRecordLink: mjBizAppsTasksTaskEntity | null = null;
    @Input() public FieldName = '';
    @Input() public EntityName = '';
    @Input() public RecordID: string | null | undefined = null;
    @Input() public DisplayName: string | null | undefined = null;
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
    @Output() public Toggled = new EventEmitter<string>();
}

@Component({
    standalone: true,
    selector: 'mjt-workflow-stepper',
    template: `<span class="stub-workflow-stepper"></span>`,
})
class StubWorkflowStepperComponent {
    @Input() public Statuses: unknown[] = [];
    @Input() public ActiveStatusID: string | null = null;
    @Input() public ReadOnly = false;
    @Output() public StageSelected = new EventEmitter<unknown>();
}

let testEnvInitialized = false;
function ensureTestEnv(): void {
    if (testEnvInitialized) return;
    TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    testEnvInitialized = true;
}

function makeTaskRecord(overrides: Partial<mjBizAppsTasksTaskEntity> = {}): mjBizAppsTasksTaskEntity {
    const base: Partial<mjBizAppsTasksTaskEntity> = {
        ID: '11111111-1111-4111-8111-111111111111',
        Name: 'Prepare Board Update',
        Status: 'InProgress',
        Priority: 'High',
        PercentComplete: 40,
        StartedAt: new Date('2026-11-10T12:00:00.000Z'),
        DueAt: new Date('2026-12-15T12:00:00.000Z'),
        TypeID: '22222222-2222-4222-8222-222222222222',
        Type: 'General',
        CategoryID: '33333333-3333-4333-8333-333333333333',
        Category: 'Operations',
        OrganizationID: '44444444-4444-4444-8444-444444444444',
        Organization: 'Blue Cypress',
        ParentID: null,
        Parent: null,
        TaskTypeStatusID: null,
        HoursEstimated: 4,
        HoursActual: 1,
        IsSaved: false,
        ...overrides,
    };
    return base as mjBizAppsTasksTaskEntity;
}

function createFormStub(editMode = false): BaseFormComponent {
    const stub: { EditMode: boolean; OnFormNavigate: (event: FormNavigationEvent) => void } = {
        EditMode: editMode,
        OnFormNavigate: vi.fn(),
    };
    return stub as BaseFormComponent;
}

const SAMPLE_ASSIGNEES: TaskFormAssigneeItem[] = [
    {
        AssignmentID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        AssigneeEntityID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1',
        AssigneeEntityName: 'MJ_BizApps_Common: People',
        AssigneeRecordID: 'pppppppp-pppp-4ppp-8ppp-ppppppppppp1',
        DisplayName: 'Amith Nagarajan',
        RoleID: 'rrrrrrrr-rrrr-4rrr-8rrr-rrrrrrrrrrr1',
        RoleName: 'Primary',
        Status: 'InProgress',
        IsRole: false,
    },
    {
        AssignmentID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
        AssigneeEntityID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee2',
        AssigneeEntityName: 'MJ: Roles',
        AssigneeRecordID: 'rrrrrrrr-rrrr-4rrr-8rrr-rrrrrrrrrrr2',
        DisplayName: 'Finance',
        RoleID: null,
        RoleName: '',
        Status: 'Pending',
        IsRole: true,
    },
];

describe('TaskAssignedToPanel & Task Form Assigned To Promotion', () => {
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
                TaskAssignedToPanel,
            ],
            providers: [provideZonelessChangeDetection()],
        });
    });

    it('registers TaskAssignedToPanel at the start of the primary taskDetails section', () => {
        LoadBizAppsTasksClient();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseFormPanel, 'form-panel:Tasks:assigned-to');
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(TaskAssignedToPanel);
        expect(reg?.Metadata?.['entity']).toBe('MJ_BizApps_Tasks: Tasks');
        expect(reg?.Metadata?.['inSectionKey']).toBe('taskDetails');
        expect(reg?.Metadata?.['sectionPosition']).toBe('start');
        expect(reg?.Metadata?.['contributionKey']).toBe('assigned-to');
    });

    it('renders Assigned To prominently with assignee chips in view mode and add/remove controls in edit mode', () => {
        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub(false);
        fixture.detectChanges();

        fixture.componentInstance.Assignees = SAMPLE_ASSIGNEES;
        fixture.componentRef.injector.get(ChangeDetectorRef).markForCheck();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        expect(root.querySelector('.mjt-assigned-field__label')?.textContent?.trim()).toBe('Assigned To');
        const names = Array.from(root.querySelectorAll('.mjt-assigned-chip__name')).map((el) =>
            el.textContent?.trim(),
        );
        expect(names).toEqual(['Amith Nagarajan', 'Finance']);
        expect(root.querySelector('.mjt-assigned-chip__role')?.textContent?.trim()).toBe('Primary');
        expect(root.querySelector('.mjt-assigned-chip__remove')).toBeNull();

        // Switch to edit mode -> add & remove controls appear
        fixture.componentInstance.FormComponent = createFormStub(true);
        fixture.componentRef.injector.get(ChangeDetectorRef).markForCheck();
        fixture.detectChanges();
        expect(root.querySelectorAll('.mjt-assigned-chip__remove')).toHaveLength(2);
        expect(root.querySelector('.mjt-assigned-field__add-btns')).not.toBeNull();
    });

    it('renders Unassigned placeholder when a task has no assignees', () => {
        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub(false);
        fixture.componentInstance.Assignees = [];
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        expect(root.querySelector('.mjt-assigned-field__muted')?.textContent?.trim()).toBe('Unassigned');
    });

    it('surfaces Assigned To first in TaskHeaderPanel meta bar before Organization, Category, and Schedule', () => {
        const fixture = TestBed.createComponent(TaskHeaderPanel);
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub(false);
        fixture.detectChanges();

        fixture.componentInstance.Assignees = SAMPLE_ASSIGNEES;
        fixture.changeDetectorRef.markForCheck();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const metaText = root.querySelector('.mjt-hero__meta')?.textContent ?? '';
        const assignedIdx = metaText.indexOf('Assigned To:');
        const orgIdx = metaText.indexOf('Organization:');
        const catIdx = metaText.indexOf('Category:');
        const scheduleIdx = metaText.indexOf('Schedule:');

        expect(assignedIdx).toBeGreaterThanOrEqual(0);
        expect(assignedIdx).toBeLessThan(orgIdx);
        expect(orgIdx).toBeLessThan(catIdx);
        expect(catIdx).toBeLessThan(scheduleIdx);
        expect(metaText).toContain('Amith Nagarajan');
        expect(metaText).toContain('Finance');
    });

    it('notifies TaskHeaderPanel to reload assignees when NotifyTaskAssignmentsChanged fires', () => {
        const taskId = '11111111-1111-4111-8111-111111111111';
        const fixture = TestBed.createComponent(TaskHeaderPanel);
        fixture.componentInstance.Record = makeTaskRecord({ ID: taskId, IsSaved: true });
        fixture.componentInstance.FormComponent = createFormStub(false);
        fixture.detectChanges();

        const refreshSpy = vi.spyOn(
            fixture.componentInstance as unknown as { refreshAssignees: () => Promise<void> },
            'refreshAssignees',
        ).mockResolvedValue();

        NotifyTaskAssignmentsChanged(taskId.toUpperCase());
        expect(refreshSpy).toHaveBeenCalledTimes(1);
    });

    it('promotes Assigned To above Description and Connected Business Records in TaskDetailPanelComponent and TaskEditPanelComponent', () => {
        const detailSource = readFileSync(
            resolve(HERE, '../components/task-detail-panel/task-detail-panel.component.ts'),
            'utf8',
        );
        const detailTemplate = detailSource.slice(detailSource.indexOf('template: `'));
        const detailMetaIdx = detailTemplate.indexOf('class="mjt-meta-bar"');
        const detailAssignedIdx = detailTemplate.indexOf('data-section="assigned-to"');
        const detailDescIdx = detailTemplate.indexOf('id="mjtInspDesc"');
        const detailLinksIdx = detailTemplate.indexOf('<span class="mjt-block-label">Connected Business Records</span>');

        expect(detailMetaIdx).toBeGreaterThan(-1);
        expect(detailAssignedIdx).toBeGreaterThan(detailMetaIdx);
        expect(detailAssignedIdx).toBeLessThan(detailDescIdx);
        expect(detailAssignedIdx).toBeLessThan(detailLinksIdx);

        const editSource = readFileSync(
            resolve(HERE, '../components/task-edit-panel/task-edit-panel.component.ts'),
            'utf8',
        );
        const editTemplate = editSource.slice(editSource.indexOf('template: `'));
        const editTitleIdx = editTemplate.indexOf('id="mjtEpTitle"');
        const editQuickIdx = editTemplate.indexOf('class="mjt-ep-quick-grid"');
        const editAssignedIdx = editTemplate.indexOf('data-section="assigned-to"');
        const editDescIdx = editTemplate.indexOf('id="mjtEpDesc"');
        const editLinksIdx = editTemplate.indexOf('<span class="mjt-ep-label">Connected Business Records</span>');

        expect(editTitleIdx).toBeGreaterThan(-1);
        expect(editQuickIdx).toBeGreaterThan(editTitleIdx);
        expect(editAssignedIdx).toBeGreaterThan(editQuickIdx);
        expect(editAssignedIdx).toBeLessThan(editDescIdx);
        expect(editAssignedIdx).toBeLessThan(editLinksIdx);

        // Keep classes referenced so imports stay exercised
        expect(TaskDetailPanelComponent).toBeDefined();
        expect(TaskEditPanelComponent).toBeDefined();
    });

    it('uses fa-solid icons, semantic --mj-* tokens, and zero localStorage in TaskAssignedToPanel', () => {
        const panelSource = readFileSync(resolve(HERE, 'task-assigned-to.panel.ts'), 'utf8');
        expect(panelSource).not.toMatch(/\bfa-(?:light|duotone|thin|sharp|kit|regular)\b/);
        expect(panelSource).not.toMatch(/\blocalStorage\b/);
        expect(panelSource).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
    });
});
