// @vitest-environment jsdom
import '@angular/compiler';
import { CommonModule } from '@angular/common';
import {
    Component,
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
import { beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseFormComponent, BaseFormPanel } from '@memberjunction/ng-base-forms';
import {
    MJRowComponent,
    MJRowContentDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import { MEETING_SERIES_ENTITY } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksMeetingSeriesEntity } from '@mj-biz-apps/tasks-entities';
import type { MeetingRow } from '@mj-biz-apps/tasks-ng-widgets';
import { LoadBizAppsTasksClient } from '../../public-api';
import { SeriesOccurrencesPanel } from './meeting-sections.panels';

const HERE = dirname(fileURLToPath(import.meta.url));

@Component({
    standalone: true,
    selector: 'mj-collapsible-panel',
    template: `<div class="stub-collapsible"><ng-content /></div>`,
})
class StubCollapsiblePanelComponent {
    @Input() public SectionKey = '';
    @Input() public SectionName = '';
    @Input() public Icon = '';
}

@Component({
    standalone: true,
    selector: 'bizapps-meeting-list',
    template: `<div class="stub-meeting-list">{{ EmptyTitle }}</div>`,
})
class StubMeetingListComponent {
    @Input() public Meetings: MeetingRow[] = [];
    @Input() public IsLoading = false;
    @Input() public ErrorMessage = '';
    @Input() public ShowResponse = false;
    @Input() public EmptyTitle = '';
    @Input() public EmptyMessage = '';
    @Output() public Selected = new EventEmitter<MeetingRow>();
    @Output() public OpenRequested = new EventEmitter<MeetingRow>();
}

let testEnvInitialized = false;
function ensureTestEnv(): void {
    if (testEnvInitialized) return;
    TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    testEnvInitialized = true;
}

type SeriesRecordStub = Pick<mjBizAppsTasksMeetingSeriesEntity, 'ID' | 'RecurrenceRule'>;

function makeSeriesRecord(overrides: Partial<SeriesRecordStub> = {}): mjBizAppsTasksMeetingSeriesEntity {
    const base: SeriesRecordStub = {
        ID: '',
        RecurrenceRule: 'FREQ=WEEKLY;BYDAY=MO',
        ...overrides,
    };
    return base as mjBizAppsTasksMeetingSeriesEntity;
}

describe('SeriesOccurrencesPanel UI Primitives & Registration', () => {
    beforeAll(() => {
        ensureTestEnv();
    });

    beforeEach(() => {
        TestBed.resetTestingModule();
        TestBed.configureTestingModule({
            declarations: [SeriesOccurrencesPanel],
            imports: [
                CommonModule,
                MJSurfaceComponent,
                MJRowComponent,
                MJRowContentDirective,
                StubCollapsiblePanelComponent,
                StubMeetingListComponent,
            ],
            providers: [provideZonelessChangeDetection()],
        });
    });

    it('renders bare frameless padding-none mj-surface and mj-row recurrence rule summary', () => {
        const fixture = TestBed.createComponent(SeriesOccurrencesPanel);
        fixture.componentInstance.Record = makeSeriesRecord();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const surface = root.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);

        const row = root.querySelector('mj-row.mjt-series-rule-row');
        expect(row).not.toBeNull();
        expect(row?.querySelector('.rule')?.textContent?.trim()).toBe(fixture.componentInstance.RuleText);
        expect(fixture.componentInstance.RuleText.length).toBeGreaterThan(0);

        const emptyFixture = TestBed.createComponent(SeriesOccurrencesPanel);
        emptyFixture.componentInstance.Record = makeSeriesRecord({ RecurrenceRule: '' });
        emptyFixture.detectChanges();
        expect(emptyFixture.componentInstance.RuleText).toBe('');
    });

    it('preserves BaseFormPanel and BaseFormComponent ClassFactory registrations for all migrated panels', () => {
        LoadBizAppsTasksClient();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormPanel,
            'form-panel:MeetingSeries:occurrences',
        );
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(SeriesOccurrencesPanel);
        expect(reg?.Metadata?.['entity']).toBe(MEETING_SERIES_ENTITY);
        expect(reg?.Metadata?.['slot']).toBe('after-fields');
        expect(reg?.Metadata?.['sortKey']).toBe(90);

        const formReg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseFormComponent, MEETING_SERIES_ENTITY);
        expect(formReg).toBeDefined();

        const source = readFileSync(resolve(HERE, 'meeting-sections.panels.ts'), 'utf8');
        expect(source).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
        expect(source).not.toMatch(/\bfa-(?:light|duotone|thin|sharp|kit|regular)\b/);
    });
});
