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
    SimpleChange,
    provideZonelessChangeDetection,
} from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, IRunViewProvider, RunViewParams, UserInfo } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import { UserInfoEngine } from '@memberjunction/core-entities';
import {
    BaseFormComponent,
    BaseFormPanel,
    type FormNavigationEvent,
    type RecordSavedEvent,
} from '@memberjunction/ng-base-forms';
import {
    MJBadgeComponent,
    MJCardComponent,
    MJMetricComponent,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import { TasksEngineBase } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import { LoadBizAppsTasksClient } from '../../public-api';
import { TaskAssignedToPanel } from './task-assigned-to.panel';
import { TaskHeaderPanel } from './task-header.panel';
import {
    LoadTaskAssigneesForForm,
    NotifyTaskAssignmentsChanged,
    ResolveTaskFormProvider,
    type TaskFormAssigneeItem,
} from './task-assignees.helper';
import { TaskDetailPanelComponent } from '../components/task-detail-panel/task-detail-panel.component';
import { TaskEditPanelComponent } from '../components/task-edit-panel/task-edit-panel.component';

const HERE = dirname(fileURLToPath(import.meta.url));
const PEOPLE_ENTITY_ID = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1';
const ROLES_ENTITY_ID = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee2';
const PERSON_ID = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1';
const MJ_ROLE_ID = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc2';
const TASK_ROLE_ID = 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1';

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

interface FormStubOptions {
    editMode?: boolean;
    provider?: IMetadataProvider | null;
    recordSaved?: EventEmitter<RecordSavedEvent>;
}

function createFormStub(options: FormStubOptions = {}): BaseFormComponent {
    const stub: {
        EditMode: boolean;
        ProviderToUse: IMetadataProvider | null | undefined;
        RecordSaved: EventEmitter<RecordSavedEvent>;
        OnFormNavigate: (event: FormNavigationEvent) => void;
    } = {
        EditMode: options.editMode ?? false,
        ProviderToUse: options.provider,
        RecordSaved: options.recordSaved ?? new EventEmitter<RecordSavedEvent>(),
        OnFormNavigate: vi.fn(),
    };
    return stub as unknown as BaseFormComponent;
}

interface MockPermissionFlags {
    CanRead?: boolean;
    CanCreate?: boolean;
    CanUpdate?: boolean;
    CanDelete?: boolean;
}

function createMockProvider(options: {
    runView?: ReturnType<typeof vi.fn>;
    userId?: string;
    permissions?: Record<string, MockPermissionFlags>;
    roles?: Array<{ ID: string; Name: string }>;
} = {}): IMetadataProvider & IRunViewProvider {
    const runView = options.runView ?? vi.fn().mockResolvedValue({ Success: true, Results: [] });
    const permissions = options.permissions ?? {};
    const entitiesByName: Record<string, { ID: string; Name: string; Icon?: string }> = {
        'MJ_BizApps_Common: People': { ID: PEOPLE_ENTITY_ID, Name: 'MJ_BizApps_Common: People' },
        'MJ: Roles': { ID: ROLES_ENTITY_ID, Name: 'MJ: Roles' },
        'MJ_BizApps_Tasks: Task Assignments': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee3', Name: 'MJ_BizApps_Tasks: Task Assignments' },
        'MJ_BizApps_Tasks: Tasks': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee4', Name: 'MJ_BizApps_Tasks: Tasks' },
        'MJ_BizApps_Tasks: Task Types': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee5', Name: 'MJ_BizApps_Tasks: Task Types' },
        'MJ_BizApps_Tasks: Task Type Status': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee6', Name: 'MJ_BizApps_Tasks: Task Type Status' },
        'MJ_BizApps_Tasks: Task Categories': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee7', Name: 'MJ_BizApps_Tasks: Task Categories' },
        'MJ_BizApps_Tasks: Task Roles': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee8', Name: 'MJ_BizApps_Tasks: Task Roles' },
        'MJ_BizApps_Tasks: Task Tags': { ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee9', Name: 'MJ_BizApps_Tasks: Task Tags' },
    };

    const wrapEntity = (e: { ID: string; Name: string; Icon?: string }) => ({
        ...e,
        GetUserPermisions: () => ({
            CanRead: permissions[e.Name]?.CanRead ?? true,
            CanCreate: permissions[e.Name]?.CanCreate ?? true,
            CanUpdate: permissions[e.Name]?.CanUpdate ?? true,
            CanDelete: permissions[e.Name]?.CanDelete ?? true,
        }),
    });

    return {
        CurrentUser: options.userId ? ({ ID: options.userId } as UserInfo) : undefined,
        Roles: options.roles ?? [{ ID: MJ_ROLE_ID, Name: 'Finance' }],
        EntityByName: (name: string) => (entitiesByName[name] ? wrapEntity(entitiesByName[name]) : undefined),
        EntityByID: (id: string) => {
            const found = Object.values(entitiesByName).find((e) => e.ID.toLowerCase() === id.toLowerCase());
            return found ? wrapEntity(found) : undefined;
        },
        RunView: runView,
        RunViews: vi.fn((batch: RunViewParams[]) => Promise.all(batch.map((p) => runView(p)))),
    } as unknown as IMetadataProvider & IRunViewProvider;
}

const SAMPLE_ASSIGNEES: TaskFormAssigneeItem[] = [
    {
        AssignmentID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        AssigneeEntityID: PEOPLE_ENTITY_ID,
        AssigneeEntityName: 'MJ_BizApps_Common: People',
        AssigneeRecordID: PERSON_ID,
        DisplayName: 'Amith Nagarajan',
        RoleID: TASK_ROLE_ID,
        RoleName: 'Primary',
        Status: 'InProgress',
        IsRole: false,
    },
    {
        AssignmentID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
        AssigneeEntityID: ROLES_ENTITY_ID,
        AssigneeEntityName: 'MJ: Roles',
        AssigneeRecordID: MJ_ROLE_ID,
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
        TasksEngineBase.Instance.ClearUserScopedCaches();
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
        const provider = createMockProvider();
        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Provider = provider;
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub({ editMode: false, provider });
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
        fixture.componentInstance.FormComponent = createFormStub({ editMode: true, provider });
        fixture.componentRef.injector.get(ChangeDetectorRef).markForCheck();
        fixture.detectChanges();
        expect(root.querySelectorAll('.mjt-assigned-chip__remove')).toHaveLength(2);
        expect(root.querySelector('.mjt-assigned-field__add-btns')).not.toBeNull();
    });

    it('renders Unassigned placeholder when a task has no assignees', () => {
        const provider = createMockProvider();
        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Provider = provider;
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub({ editMode: false, provider });
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        expect(root.querySelector('.mjt-assigned-field__muted')?.textContent?.trim()).toBe('Unassigned');
    });

    it('uses direct-mode mjRecordLink (never field-driven FieldName="ID") with Provider and guarded Navigate across all Task surfaces', () => {
        const panelSource = readFileSync(resolve(HERE, 'task-assigned-to.panel.ts'), 'utf8');
        expect(panelSource).not.toContain('[mjRecordLink]="Record"');
        expect(panelSource).not.toContain('FieldName="ID"');
        expect(panelSource).toContain('mjRecordLink');
        expect(panelSource).toContain('[Provider]="ProviderToUse"');
        expect(panelSource).toContain('(Navigate)="OnNavigate($event)"');
        expect(panelSource).toContain('this.FormComponent?.OnFormNavigate(event)');

        const headerHtml = readFileSync(resolve(HERE, 'task-header.panel.html'), 'utf8');
        const assignedBlockStart = headerHtml.indexOf('data-field="assigned-to"');
        const assignedBlockEnd = headerHtml.indexOf('@if (Record.OrganizationID');
        const assignedBlock = headerHtml.slice(assignedBlockStart, assignedBlockEnd);
        expect(assignedBlock).not.toContain('[mjRecordLink]="Record"');
        expect(assignedBlock).not.toContain('FieldName="ID"');
        expect(assignedBlock).toContain('mjRecordLink');
        expect(assignedBlock).toContain('[Provider]="ProviderToUse"');
        expect(assignedBlock).toContain('(Navigate)="OnNavigate($event)"');

        const detailSource = readFileSync(
            resolve(HERE, '../components/task-detail-panel/task-detail-panel.component.ts'),
            'utf8',
        );
        expect(detailSource).toContain('[Provider]="ProviderToUse"');
        expect(detailSource).toContain('RoleAssigneeName(a.AssigneeEntityID, a.AssigneeRecordID, p)');

        const myTasksPageSource = readFileSync(resolve(HERE, '../pages/my-tasks.page.ts'), 'utf8');
        const editPanelTagIdx = myTasksPageSource.indexOf('<bizapps-task-edit-panel');
        const editPanelSnippet = myTasksPageSource.slice(editPanelTagIdx, editPanelTagIdx + 200);
        expect(editPanelSnippet).toContain('[Provider]="Provider"');
    });

    it('resolves multi-provider precedence cleanly and passes ProviderToUse into LoadTaskAssigneesForForm', async () => {
        const explicitProvider = createMockProvider({ userId: 'u-explicit' });
        const formProvider = createMockProvider({ userId: 'u-form' });
        const recordProvider = createMockProvider({ userId: 'u-record' });

        expect(ResolveTaskFormProvider(explicitProvider, formProvider, recordProvider)).toBe(explicitProvider);
        expect(ResolveTaskFormProvider(null, formProvider, recordProvider)).toBe(formProvider);
        expect(ResolveTaskFormProvider(null, null, recordProvider)).toBe(recordProvider);

        const runView = vi.fn().mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: 'a-1',
                            AssigneeEntityID: PEOPLE_ENTITY_ID,
                            AssigneeRecordID: PERSON_ID,
                            RoleID: null,
                            Status: 'InProgress',
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return {
                    Success: true,
                    Results: [{ ID: PERSON_ID, FirstName: 'Amith', LastName: 'Nagarajan' }],
                };
            }
            return { Success: true, Results: [] };
        });
        const scopedProvider = createMockProvider({ runView, userId: 'u-scoped' });
        const res = await LoadTaskAssigneesForForm('11111111-1111-4111-8111-111111111111', scopedProvider);
        expect(res.Success).toBe(true);
        expect(res.Assignees).toHaveLength(1);
        expect(res.Assignees[0].DisplayName).toBe('Amith Nagarajan');
        expect(runView).toHaveBeenCalled();
    });

    it('reloads both TaskAssignedToPanel and TaskHeaderPanel on RecordSaved (unsaved -> saved transition) and resets on unsaved switch', async () => {
        const taskId = '11111111-1111-4111-8111-111111111111';
        const runView = vi.fn().mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return {
                    Success: true,
                    Results: [
                        {
                            ID: 'a-saved',
                            AssigneeEntityID: PEOPLE_ENTITY_ID,
                            AssigneeRecordID: PERSON_ID,
                            RoleID: null,
                            Status: 'Pending',
                        },
                    ],
                };
            }
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return {
                    Success: true,
                    Results: [{ ID: PERSON_ID, FirstName: 'Amith', LastName: 'Nagarajan' }],
                };
            }
            return { Success: true, Results: [] };
        });
        const provider = createMockProvider({ runView, userId: 'u-save-transition' });
        const recordSaved = new EventEmitter<RecordSavedEvent>();
        const formStub = createFormStub({ editMode: false, provider, recordSaved });
        const record = makeTaskRecord({ ID: taskId, IsSaved: false, TypeID: '' });

        const panelFixture = TestBed.createComponent(TaskAssignedToPanel);
        panelFixture.componentInstance.Provider = provider;
        panelFixture.componentInstance.Record = record;
        panelFixture.componentInstance.FormComponent = formStub;
        // Simulate Angular calling ngOnChanges before ngOnInit -> must NOT trigger a premature load
        panelFixture.componentInstance.ngOnChanges({
            Record: new SimpleChange(undefined, record, true),
        });
        panelFixture.detectChanges();

        const headerFixture = TestBed.createComponent(TaskHeaderPanel);
        headerFixture.componentInstance.Provider = provider;
        headerFixture.componentInstance.Record = record;
        headerFixture.componentInstance.FormComponent = formStub;
        headerFixture.detectChanges();

        expect(panelFixture.componentInstance.Assignees).toEqual([]);
        expect(headerFixture.componentInstance.Assignees).toEqual([]);

        // Flip same record reference from unsaved -> saved and emit RecordSaved
        (record as { IsSaved: boolean }).IsSaved = true;
        recordSaved.emit({} as RecordSavedEvent);
        await new Promise((r) => setTimeout(r, 20));
        panelFixture.detectChanges();
        headerFixture.detectChanges();

        expect(panelFixture.componentInstance.Assignees.map((a) => a.DisplayName)).toEqual(['Amith Nagarajan']);
        expect(headerFixture.componentInstance.Assignees.map((a) => a.DisplayName)).toEqual(['Amith Nagarajan']);

        // Switching TaskHeaderPanel to an unsaved record clears Assignees cleanly
        const unsavedRecord = makeTaskRecord({ ID: '99999999-9999-4999-8999-999999999999', IsSaved: false });
        headerFixture.componentInstance.Record = unsavedRecord;
        headerFixture.componentInstance.ngOnChanges({
            Record: new SimpleChange(record, unsavedRecord, false),
        });
        headerFixture.detectChanges();
        expect(headerFixture.componentInstance.Assignees).toEqual([]);
    });

    it('loads directory lookups before projecting pre-populated unsaved staged assignments so human names render instead of raw UUIDs', async () => {
        const runView = vi.fn().mockImplementation(async (params: RunViewParams) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return {
                    Success: true,
                    Results: [{ ID: PERSON_ID, FirstName: 'Elena', LastName: 'Vance' }],
                };
            }
            return { Success: true, Results: [] };
        });
        const provider = createMockProvider({ runView, userId: 'u-unsaved-staged' });
        const stagedRecord = makeTaskRecord({
            IsSaved: false,
            Assignments: {
                Items: [
                    {
                        ID: '',
                        AssigneeEntityID: PEOPLE_ENTITY_ID,
                        AssigneeRecordID: PERSON_ID,
                        RoleID: null,
                        Status: 'Pending',
                    },
                ],
            } as unknown as mjBizAppsTasksTaskEntity['Assignments'],
        });

        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Provider = provider;
        fixture.componentInstance.Record = stagedRecord;
        fixture.componentInstance.FormComponent = createFormStub({ editMode: true, provider });
        fixture.detectChanges();

        await new Promise((r) => setTimeout(r, 20));
        fixture.detectChanges();

        expect(fixture.componentInstance.Assignees).toHaveLength(1);
        expect(fixture.componentInstance.Assignees[0].DisplayName).toBe('Elena Vance');
    });

    it('surfaces load errors via ErrorMessage instead of masking failures as Unassigned, and guards against rapid-switch races', async () => {
        const failRunView = vi.fn().mockResolvedValue({
            Success: false,
            ErrorMessage: 'RLS permission error on Task Assignments',
            Results: [],
        });
        const failProvider = createMockProvider({ runView: failRunView, userId: 'u-fail' });

        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Provider = failProvider;
        fixture.componentInstance.Record = makeTaskRecord({ IsSaved: true });
        fixture.componentInstance.FormComponent = createFormStub({ editMode: false, provider: failProvider });
        fixture.detectChanges();
        await new Promise((r) => setTimeout(r, 20));
        fixture.detectChanges();

        expect(fixture.componentInstance.ErrorMessage).toContain('RLS permission error on Task Assignments');
        const root = fixture.nativeElement as HTMLElement;
        expect(root.querySelector('.mjt-assigned-error')?.textContent).toContain(
            'RLS permission error on Task Assignments',
        );

        // Race guard: slow first request resolves AFTER fast second request -> stale result must be ignored
        let resolveFirst!: (value: unknown) => void;
        const firstPromise = new Promise((r) => {
            resolveFirst = r;
        });
        const taskA = '11111111-1111-4111-8111-11111111111A';
        const taskB = '11111111-1111-4111-8111-11111111111B';
        const raceRunView = vi.fn().mockImplementation((params: RunViewParams) => {
            const filter = typeof params.ExtraFilter === 'string' ? params.ExtraFilter : '';
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments' && filter.includes(taskA)) {
                return firstPromise;
            }
            if (params.EntityName === 'MJ_BizApps_Tasks: Task Assignments' && filter.includes(taskB)) {
                return Promise.resolve({
                    Success: true,
                    Results: [
                        {
                            ID: 'a-b',
                            AssigneeEntityID: ROLES_ENTITY_ID,
                            AssigneeRecordID: MJ_ROLE_ID,
                            RoleID: null,
                            Status: 'Pending',
                        },
                    ],
                });
            }
            return Promise.resolve({ Success: true, Results: [] });
        });
        const raceProvider = createMockProvider({ runView: raceRunView, userId: 'u-race' });

        const raceFixture = TestBed.createComponent(TaskAssignedToPanel);
        raceFixture.componentInstance.Provider = raceProvider;
        raceFixture.componentInstance.FormComponent = createFormStub({ editMode: false, provider: raceProvider });
        raceFixture.componentInstance.Record = makeTaskRecord({ ID: taskA, IsSaved: true });
        raceFixture.detectChanges();

        // Rapidly switch to taskB before taskA finishes
        raceFixture.componentInstance.Record = makeTaskRecord({ ID: taskB, IsSaved: true });
        await raceFixture.componentInstance.ReloadAssignees();
        expect(raceFixture.componentInstance.Assignees.map((a) => a.DisplayName)).toEqual(['Finance']);

        // Now resolve stale taskA request -> must NOT overwrite taskB's assignees
        resolveFirst({
            Success: true,
            Results: [
                {
                    ID: 'a-stale',
                    AssigneeEntityID: PEOPLE_ENTITY_ID,
                    AssigneeRecordID: PERSON_ID,
                    RoleID: null,
                    Status: 'Pending',
                },
            ],
        });
        await new Promise((r) => setTimeout(r, 20));
        expect(raceFixture.componentInstance.Assignees.map((a) => a.DisplayName)).toEqual(['Finance']);
    });

    it('gates + Person, + MJ Role, and remove controls on Task Assignments and People entity permissions', () => {
        const restrictedProvider = createMockProvider({
            userId: 'u-restricted',
            permissions: {
                'MJ_BizApps_Tasks: Task Assignments': { CanRead: true, CanCreate: false, CanDelete: false },
                'MJ_BizApps_Common: People': { CanRead: false },
            },
        });
        const fixture = TestBed.createComponent(TaskAssignedToPanel);
        fixture.componentInstance.Provider = restrictedProvider;
        fixture.componentInstance.Record = makeTaskRecord({ IsSaved: false });
        fixture.componentInstance.FormComponent = createFormStub({ editMode: true, provider: restrictedProvider });
        fixture.detectChanges();

        fixture.componentInstance.Assignees = SAMPLE_ASSIGNEES;
        fixture.componentRef.injector.get(ChangeDetectorRef).markForCheck();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        expect(fixture.componentInstance.CanCreateAssignments).toBe(false);
        expect(fixture.componentInstance.CanDeleteAssignments).toBe(false);
        expect(fixture.componentInstance.CanReadPeople).toBe(false);
        expect(root.querySelector('.mjt-assigned-field__add-btns')).toBeNull();
        expect(root.querySelector('.mjt-assigned-chip__remove')).toBeNull();

        // Now allow Create on Task Assignments, deny People read -> only + MJ Role renders
        const roleOnlyProvider = createMockProvider({
            userId: 'u-role-only',
            permissions: {
                'MJ_BizApps_Tasks: Task Assignments': { CanRead: true, CanCreate: true, CanDelete: false },
                'MJ_BizApps_Common: People': { CanRead: false },
            },
        });
        fixture.componentInstance.Provider = roleOnlyProvider;
        fixture.componentInstance.FormComponent = createFormStub({ editMode: true, provider: roleOnlyProvider });
        fixture.componentRef.injector.get(ChangeDetectorRef).markForCheck();
        fixture.detectChanges();

        const addBtnsText = root.querySelector('.mjt-assigned-field__add-btns')?.textContent ?? '';
        expect(addBtnsText).not.toContain('Person');
        expect(addBtnsText).toContain('MJ Role');
        expect(root.querySelector('.mjt-assigned-chip__remove')).toBeNull();
    });

    it('surfaces Assigned To first in TaskHeaderPanel meta bar before Organization, Category, and Schedule', () => {
        const provider = createMockProvider();
        const fixture = TestBed.createComponent(TaskHeaderPanel);
        fixture.componentInstance.Provider = provider;
        fixture.componentInstance.Record = makeTaskRecord();
        fixture.componentInstance.FormComponent = createFormStub({ editMode: false, provider });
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
        const provider = createMockProvider();
        const fixture = TestBed.createComponent(TaskHeaderPanel);
        fixture.componentInstance.Provider = provider;
        fixture.componentInstance.Record = makeTaskRecord({ ID: taskId, IsSaved: true });
        fixture.componentInstance.FormComponent = createFormStub({ editMode: false, provider });
        fixture.detectChanges();

        const refreshSpy = vi
            .spyOn(
                fixture.componentInstance as unknown as { refreshAssignees: () => Promise<void> },
                'refreshAssignees',
            )
            .mockResolvedValue();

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
