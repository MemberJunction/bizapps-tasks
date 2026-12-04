// @vitest-environment jsdom
import '@angular/compiler';
import { CommonModule } from '@angular/common';
import { Component, Input, provideZonelessChangeDetection } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import type { UserInfo } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import { MJGlobal } from '@memberjunction/global';
import { BaseFormComponent, BaseFormPanel } from '@memberjunction/ng-base-forms';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJIconComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowLeadingDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';
import {
    ArtifactDualReadResolver,
    WORK_REPORTS_ENTITY_NAME,
    type ResolvedArtifactContent,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksWorkReportEntity } from '@mj-biz-apps/tasks-entities';
import {
    LoadBizAppsTasksClient,
    mjBizAppsTasksWorkReportFormComponent,
} from '../../public-api';
import { WorkReportArtifactPanel } from './work-report-artifact.panel';

const HERE = dirname(fileURLToPath(import.meta.url));

@Component({
    standalone: true,
    selector: 'mj-artifact-viewer-panel',
    template: `<div class="stub-artifact-viewer">{{ artifactId }}</div>`,
})
class StubArtifactViewerPanelComponent {
    @Input() public artifactId: string | null = null;
    @Input() public VersionNumber?: number;
    @Input() public CurrentUser?: UserInfo;
    @Input() public ShowHeader = true;
    @Input() public ShowTabs = true;
    @Input() public ShowCloseButton = false;
    @Input() public ShowSaveToCollection = true;
    @Input() public CanEdit = false;
}

@Component({
    standalone: true,
    selector: 'mj-markdown',
    template: `<div class="stub-markdown">{{ data }}</div>`,
})
class StubMarkdownComponent {
    @Input() public data = '';
}

let testEnvInitialized = false;
function ensureTestEnv(): void {
    if (testEnvInitialized) return;
    TestBed.initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    testEnvInitialized = true;
}

type WorkReportRecordStub = Pick<mjBizAppsTasksWorkReportEntity, 'ID' | 'Title' | 'Body' | 'ArtifactID'>;

function makeWorkReportRecord(overrides: Partial<WorkReportRecordStub> = {}): mjBizAppsTasksWorkReportEntity {
    const base: WorkReportRecordStub = {
        ID: '11111111-1111-4111-8111-111111111111',
        Title: 'Q4 Executive Work Report',
        Body: 'Delivered Q4 schema migration and cross-app verification suite.',
        ArtifactID: null,
        ...overrides,
    };
    return base as mjBizAppsTasksWorkReportEntity;
}

describe('WorkReportArtifactPanel UI Primitives & Registration', () => {
    beforeAll(() => {
        ensureTestEnv();
    });

    beforeEach(() => {
        vi.restoreAllMocks();
        vi.spyOn(UserInfoEngine.Instance, 'GetSetting').mockReturnValue(undefined);
        vi.spyOn(UserInfoEngine.Instance, 'SetSettingDebounced').mockImplementation(() => {});

        TestBed.resetTestingModule();
        TestBed.overrideComponent(WorkReportArtifactPanel, {
            set: {
                imports: [
                    CommonModule,
                    StubArtifactViewerPanelComponent,
                    StubMarkdownComponent,
                    MJSurfaceComponent,
                    MJCardComponent,
                    MJCardHeaderDirective,
                    MJCardBodyDirective,
                    MJRowComponent,
                    MJRowLeadingDirective,
                    MJRowContentDirective,
                    MJBadgeComponent,
                    MJIconComponent,
                ],
            },
        });
        TestBed.configureTestingModule({
            imports: [WorkReportArtifactPanel],
            providers: [provideZonelessChangeDetection()],
        });
    });

    it('renders bare frameless padding-none mj-surface, mj-card, fa-file-lines icon, and Legacy Body mj-badge when unlinked', async () => {
        const fixture = TestBed.createComponent(WorkReportArtifactPanel);
        fixture.componentInstance.Record = makeWorkReportRecord();
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();

        const root = fixture.nativeElement as HTMLElement;
        const surface = root.querySelector('mj-surface');
        expect(surface).not.toBeNull();
        expect(surface?.classList.contains('mj-surface-bare')).toBe(true);
        expect(surface?.classList.contains('mj-surface-frameless')).toBe(true);
        expect(root.querySelector('mj-card.mjt-doc-panel')).not.toBeNull();
        expect(root.querySelector('.mjt-doc-panel__icon.fa-solid.fa-file-lines')).not.toBeNull();
        expect(root.querySelector('mj-badge')?.textContent?.trim()).toBe('Legacy Body');
        expect(root.querySelector('.mjt-doc-panel__title')?.textContent?.trim()).toBe('Q4 Executive Work Report');
        expect(root.querySelector('.stub-markdown')?.textContent?.trim()).toBe(
            'Delivered Q4 schema migration and cross-app verification suite.',
        );
    });

    it('renders mj-row fallback notice when ArtifactID is inaccessible and MJ Doc badge when resolved', async () => {
        const artifactId = '33333333-3333-4333-8333-333333333333';
        const resolveSpy = vi.spyOn(ArtifactDualReadResolver.Instance, 'ResolveSingle');

        const fallbackResult: ResolvedArtifactContent = {
            RecordID: '11111111-1111-4111-8111-111111111111',
            Source: 'body',
            FallbackReason: 'artifact_not_accessible',
            Content: 'Legacy fallback content',
            LegacyBody: 'Legacy fallback content',
            ArtifactID: artifactId,
            ArtifactName: null,
            ArtifactDescription: null,
            ArtifactTypeID: null,
            ArtifactTypeName: null,
            VersionID: null,
            VersionNumber: null,
            VersionName: null,
            MimeType: null,
            ContentMode: null,
            UpdatedAt: null,
        };
        resolveSpy.mockResolvedValueOnce(fallbackResult);

        const fallbackFixture = TestBed.createComponent(WorkReportArtifactPanel);
        fallbackFixture.componentInstance.Record = makeWorkReportRecord({
            ArtifactID: artifactId,
            Body: 'Legacy fallback content',
        });
        fallbackFixture.detectChanges();
        await vi.waitFor(() => {
            expect(fallbackFixture.componentInstance.IsResolving).toBe(false);
            expect(fallbackFixture.componentInstance.Resolved).not.toBeNull();
        });
        fallbackFixture.changeDetectorRef.markForCheck();
        fallbackFixture.detectChanges();

        const fallbackRoot = fallbackFixture.nativeElement as HTMLElement;
        const noticeRow = fallbackRoot.querySelector('mj-row.mjt-doc-notice');
        expect(noticeRow).not.toBeNull();
        expect(noticeRow?.querySelector('mj-icon svg')).not.toBeNull();
        expect(noticeRow?.textContent).toContain('Linked MJ Doc could not be loaded');

        const resolvedResult: ResolvedArtifactContent = {
            ...fallbackResult,
            Source: 'artifact',
            FallbackReason: null,
            ArtifactName: 'Resolved Work Report',
            VersionID: '44444444-4444-4444-8444-444444444444',
            VersionNumber: 3,
        };
        resolveSpy.mockResolvedValueOnce(resolvedResult);

        const resolvedFixture = TestBed.createComponent(WorkReportArtifactPanel);
        resolvedFixture.componentInstance.Record = makeWorkReportRecord({ ArtifactID: artifactId });
        resolvedFixture.detectChanges();
        await vi.waitFor(() => {
            expect(resolvedFixture.componentInstance.IsResolving).toBe(false);
            expect(resolvedFixture.componentInstance.HasAccessibleArtifact).toBe(true);
        });
        resolvedFixture.changeDetectorRef.markForCheck();
        resolvedFixture.detectChanges();

        const resolvedRoot = resolvedFixture.nativeElement as HTMLElement;
        expect(resolvedRoot.querySelector('mj-badge')?.textContent?.trim()).toBe('MJ Doc v3');
        expect(resolvedRoot.querySelector('.stub-artifact-viewer')?.textContent?.trim()).toBe(artifactId);

        const emptyFixture = TestBed.createComponent(WorkReportArtifactPanel);
        emptyFixture.componentInstance.Record = makeWorkReportRecord({ Body: '   ', Title: '' });
        emptyFixture.detectChanges();
        await emptyFixture.whenStable();
        emptyFixture.detectChanges();
        const emptyRoot = emptyFixture.nativeElement as HTMLElement;
        expect(emptyRoot.querySelector('.mjt-doc-panel__title')?.textContent?.trim()).toBe('Work Report Document');
        expect(emptyRoot.querySelector('.mjt-doc-empty')?.textContent?.trim()).toBe('No report body recorded yet.');
    });

    it('preserves BaseFormPanel and BaseFormComponent ClassFactory parity and --mj-* tokens', () => {
        LoadBizAppsTasksClient();

        const panelReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormPanel,
            'form-panel:WorkReports:artifact',
        );
        expect(panelReg).toBeDefined();
        expect(panelReg?.SubClass).toBe(WorkReportArtifactPanel);
        expect(panelReg?.Metadata?.['entity']).toBe(WORK_REPORTS_ENTITY_NAME);
        expect(panelReg?.Metadata?.['slot']).toBe('before-fields');
        expect(panelReg?.Metadata?.['sortKey']).toBe(95);

        const formReg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseFormComponent,
            WORK_REPORTS_ENTITY_NAME,
        );
        expect(formReg?.SubClass).toBe(mjBizAppsTasksWorkReportFormComponent);

        const source = readFileSync(resolve(HERE, 'work-report-artifact.panel.ts'), 'utf8');
        expect(source).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
        expect(source).not.toMatch(/\bfa-(?:light|duotone|thin|sharp|kit|regular)\b/);
    });
});
