import { ChangeDetectorRef, Directive, inject, type DoCheck } from '@angular/core';
import type { IMetadataProvider } from '@memberjunction/core';
import { IsValidUUID } from '@memberjunction/global';
import { BuildWidgetDiscoveryFromCompiledClass, type WidgetDiscoveryMetadata } from '@memberjunction/ng-dashboard-viewer';
import { TaskDashboardWidgetPartBase } from './task-dashboard-widget-part-base';
import { WidgetReader } from './widget-reader';

const settingTitles = {
    rootTaskId: 'Project root task ID',
    entityName: 'Linked entity name',
    recordId: 'Linked record ID',
};
type Setting = keyof typeof settingTitles;

/** Common discovery contract for the standalone, data-backed views. */
export function DescribeWidget(key: string, title: string, description: string, icon: string,
    wide: boolean, settings: Setting[] = []): WidgetDiscoveryMetadata {
    const meetings = key.startsWith('BizAppsMeetings.');
    const category = meetings ? 'Meetings' : 'Tasks';
    const record = meetings && key !== 'BizAppsMeetings.MeetingFollowUpsWidget' ? 'meeting' : 'task';
    return BuildWidgetDiscoveryFromCompiledClass(key, {
        Name: key.split('.')[1].replace(/Widget$/, ''), Title: title, Description: description, Icon: icon,
        Category: category, ApplicationName: category, SelfHeaded: true,
        ApplicationIcon: meetings ? 'fa-solid fa-calendar-check' : 'fa-solid fa-list-check',
        DefaultSizeClass: wide ? 'wide' : 'md', DefaultColSpan: wide ? 12 : 6, DefaultRowSpan: wide ? 4 : 2,
        SupportedSurfaces: wide ? ['home', 'dashboard'] : ['home', 'dashboard', 'tray', 'desktop-widget', 'companion'],
        Properties: settings.map(name => ({ name, type: 'string', required: false, description: settingTitles[name] })),
        SettingsSchema: settings.length ? {
            type: 'object', title, additionalProperties: false,
            properties: Object.fromEntries(settings.map(name => [name, { type: 'string', title: settingTitles[name] }])),
        } : undefined,
        Events: [{
            name: record + 'Selected', description: 'Fired when opening a ' + record + '.',
            parameters: [{ name: record + 'Id', type: 'string', description: 'Selected record ID.' }],
        }],
    });
}

/** Shared shell for data-backed parts. Mount the view only after a successful nonempty read. */
export const WIDGET_START = `
    <header>
        <h3>{{ WidgetTitle }}</h3>
        @if (!ErrorMessage) {
            <button type="button" mjButton variant="flat" size="sm" aria-label="Refresh" [disabled]="IsLoading"
                (click)="Reload()"><i class="fa-solid fa-rotate-right" aria-hidden="true"></i></button>
        }
    </header>
    @if (IsLoading) {
        <mj-loading size="small" text="Loading…"></mj-loading>
    } @else if (ErrorMessage) {
        <div role="alert">{{ ErrorMessage }}</div>
        <button type="button" mjButton (click)="Reload()">Retry</button>
    } @else if (Data; as data) {
`;
export const WIDGET_END = `
    } @else {
        <p role="status">{{ EmptyText }}</p>
    }
`;
export const WIDGET_STYLES = `
    :host { display: block; box-sizing: border-box; height: 100%; overflow: auto; padding: 12px; color: var(--mj-text-primary); }
    header { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 10px; }
    h3 { font-size: var(--mj-text-base, 1rem); margin: 0; }
    [role=alert] { color: var(--mj-status-error); margin-bottom: 8px; }
    .controls { display: flex; gap: 8px; flex-wrap: wrap; align-items: center; margin-bottom: 12px; }
    .controls select { width: auto; max-width: 100%; }
`;

/** Uses the same host adapter as the four My Day widgets without rebinding their shared service. */
@Directive()
export abstract class LiveWidgetPart<T> extends TaskDashboardWidgetPartBase implements DoCheck {
    public Data: T | null = null;
    public abstract readonly EmptyText: string;
    protected readonly defaultSizeClass: 'wide' | 'md' = 'md';
    private initialized = false;
    private generation = 0;
    private provider?: IMetadataProvider;
    private userId?: string;
    private settings = '';

    constructor() {
        super(inject(ChangeDetectorRef));
    }

    protected abstract read(reader: WidgetReader): Promise<T | null>;

    protected override getInnerWidget(): undefined { return undefined; }

    protected override initialize(): void {
        this.initialized = true;
        void this.loadContent();
    }

    protected override onPanelChanged(): void {
        this.syncDerivedInputs();
        this.cdr.markForCheck();
    }

    protected override cleanup(): void {
        this.initialized = false;
        this.generation++;
    }

    /** Also handles a user switch on the same provider and in-place host updates. */
    public ngDoCheck(): void {
        if (this.initialized && this.contextChanged()) void this.loadContent();
    }

    private configuration(): string {
        return JSON.stringify([this.readConfiguredValue('rootTaskId'), this.readConfiguredValue('recordId'),
            this.readConfiguredValue('entityName'), this.HostContext?.timezone]);
    }

    private contextChanged(): boolean {
        return this.provider !== this.ProviderToUse || this.userId !== this.ProviderToUse?.CurrentUser?.ID ||
            this.settings !== this.configuration();
    }

    public override async loadContent(): Promise<void> {
        const generation = ++this.generation;
        this.provider = this.ProviderToUse;
        this.userId = this.provider?.CurrentUser?.ID;
        this.settings = this.configuration();
        this.IsLoading = true;
        this.ErrorMessage = null;
        this.Data = null;
        this.cdr.markForCheck();
        try {
            if (!this.provider || !this.userId) throw new Error('Sign in to load this widget.');
            const data = await this.read(new WidgetReader(this.provider));
            if (generation === this.generation && !this.contextChanged()) this.Data = data;
        } catch (error) {
            if (generation === this.generation) {
                this.ErrorMessage = error instanceof Error && error.message ? error.message : 'Could not load this widget.';
            }
        } finally {
            if (generation === this.generation) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    protected idSetting(name: Setting): string | null {
        const raw = this.readConfiguredValue(name);
        if (raw != null && typeof raw !== 'string') throw new Error(settingTitles[name] + ' must be a UUID.');
        const id = this.readTrimmedStringSetting(name);
        if (id && !IsValidUUID(id)) throw new Error(settingTitles[name] + ' must be a valid UUID.');
        return id;
    }

    public OpenTask(id: string): void {
        this.EmitPartEvent('taskSelected', { taskId: id });
        this.OnOpenTaskById(id);
    }

    /** Manual refresh bypasses stale project data. Initial loads share the project cache. */
    public Reload(): void {
        void this.loadContent();
    }

    public Changed(event: object | string): void {
        this.emitDataChanged(event);
        this.Reload();
    }
}
