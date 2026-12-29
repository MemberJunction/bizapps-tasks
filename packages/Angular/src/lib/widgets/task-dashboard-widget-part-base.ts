import {
    ChangeDetectorRef,
    Directive,
    EventEmitter,
    Input,
    Output,
} from '@angular/core';
import { CompositeKey, type IMetadataProvider, type IRunViewProvider } from '@memberjunction/core';
import {
    IsJsonObject,
    type JsonObject,
    type JsonValue,
    type WidgetHostProps,
    type WidgetNotificationSeverity,
} from '@memberjunction/interactive-component-types';
import {
    BaseDashboardPart,
    type CompiledWidgetComponentInstance,
    type DashboardPanel,
} from '@memberjunction/ng-dashboard-viewer';
import { NavigationService, SharedService } from '@memberjunction/ng-shared';
import type { TasksGetMyDayInput } from '@mj-biz-apps/tasks-core';
import {
    TASKS_ENTITY_NAME,
    TasksMyDayWidgetDataService,
    TryInjectOptional,
    type TaskDashboardWidgetBase,
    type TaskWidgetHostContext,
    type TaskWidgetRecordOpenEvent,
    type TaskWidgetSizeClass,
    type TaskWidgetSurfaceKind,
} from '@mj-biz-apps/tasks-ng-widgets';
import { OpenTaskRecord } from '../open-task-record';

/**
 * Shared `BaseDashboardPart` host adapter for compiled BizApps Tasks dashboard widgets.
 *
 * Bridges MJ Explorer's `ComponentPartComponent` contract (`BaseDashboardPart`,
 * `WidgetHostProps`, `UserStateScope`, `NavigationRequested`, `PartEvent`) to the
 * Explorer-free L1/L2 widget components in `@mj-biz-apps/tasks-ng-widgets`.
 */
@Directive()
export abstract class TaskDashboardWidgetPartBase
    extends BaseDashboardPart
    implements CompiledWidgetComponentInstance
{
    private _widgetHostProps: WidgetHostProps | null = null;
    private _userStateScope: string | null = null;
    private _cachedHostContext: TaskWidgetHostContext | null = null;
    private _cachedQueryInput: TasksGetMyDayInput = {};
    private _cachedQuerySignature = '';

    protected readonly navigationService = TryInjectOptional(NavigationService);

    /** Strongly-typed widget host props supplied by `ComponentPartComponent`. */
    @Input()
    public set WidgetHostProps(value: WidgetHostProps | null) {
        if (this._widgetHostProps === value) {
            return;
        }
        this._widgetHostProps = value;
        this.syncDerivedInputs();
        this.cdr?.markForCheck();
    }
    public get WidgetHostProps(): WidgetHostProps | null {
        return this._widgetHostProps;
    }

    /** Governed per-placement user-state scope supplied by `ComponentPartComponent`. */
    @Input()
    public set UserStateScope(value: string | null) {
        this._userStateScope = value;
    }
    public get UserStateScope(): string | null {
        return this._userStateScope;
    }

    /** Optional data service override (defaults to shared `TasksMyDayWidgetDataService.Instance`). */
    @Input() DataService: TasksMyDayWidgetDataService | null = null;

    /** Emitted when a compiled widget persists per-placement settings via `ComponentPartComponent`. */
    @Output() UserSettingsChanged = new EventEmitter<JsonObject>();

    protected abstract readonly defaultTitle: string;
    protected abstract readonly defaultSizeClass: TaskWidgetSizeClass;

    constructor(cdr: ChangeDetectorRef) {
        super(cdr);
    }

    /** Reference to the inner L1/L2 widget component once mounted by Angular. */
    protected abstract getInnerWidget(): TaskDashboardWidgetBase | undefined;

    /** Resolved host surface forwarded to the inner L1/L2 widget. */
    public get SurfaceKind(): TaskWidgetSurfaceKind {
        return this._widgetHostProps?.surface ?? 'dashboard';
    }

    /** Resolved layout size class forwarded to the inner L1/L2 widget. */
    public get SizeClass(): TaskWidgetSizeClass {
        return normalizeTaskWidgetSizeClass(this._widgetHostProps?.sizeClass, this.defaultSizeClass);
    }

    /** Resolved placement identifier forwarded to the inner L1/L2 widget. */
    public get PlacementId(): string {
        return this._widgetHostProps?.placementId || this.Panel?.id || '';
    }

    /** Resolved host context forwarded to the inner L1/L2 widget (referentially stable). */
    public get HostContext(): TaskWidgetHostContext | null {
        return this._cachedHostContext;
    }

    /** Whether the host shell has placed this widget in read-only mode. */
    public get IsReadOnly(): boolean {
        return Boolean(this._widgetHostProps?.hostContext?.isReadOnly);
    }

    /** Header title preferring any user-configured panel title over the widget default. */
    public get WidgetTitle(): string {
        const panelTitle = this.Panel?.title?.trim();
        return panelTitle || this.defaultTitle;
    }

    /** Normalized `BizAppsTasks.GetMyDay` query input derived from settings, props, and host context. */
    public get QueryInput(): TasksGetMyDayInput {
        return this._cachedQueryInput;
    }

    /** Effective `TasksMyDayWidgetDataService` shared across mounted Tasks widgets. */
    protected get EffectiveDataService(): TasksMyDayWidgetDataService {
        return this.DataService ?? TasksMyDayWidgetDataService.Instance;
    }

    protected override initialize(): void {
        this.syncDataServiceProvider();
        this.syncDerivedInputs();
    }

    protected override onPanelChanged(
        newPanel: DashboardPanel | null,
        oldPanel: DashboardPanel | null,
    ): void {
        this.syncDataServiceProvider();
        this.syncDerivedInputs();
        super.onPanelChanged(newPanel, oldPanel);
        this.cdr?.markForCheck();
    }

    /** Reloads the underlying widget content (respecting shared single-read coalescing). */
    public override async loadContent(): Promise<void> {
        this.syncDataServiceProvider();
        this.syncDerivedInputs();
        const inner = this.getInnerWidget();
        if (inner) {
            await inner.refresh(false);
        }
        this.cdr?.markForCheck();
    }

    /** Handles upward `recordOpenRequested` intents from the inner L1/L2 widget. */
    public OnRecordOpenRequested(event: TaskWidgetRecordOpenEvent): void {
        this.openTaskRecordWithHost(
            event.entityName || TASKS_ENTITY_NAME,
            event.recordId,
            event.openMode === 'tab',
            event.primaryKey,
            event.openMode,
        );
    }

    /** Opens a task record by ID using dashboard navigation, widget host callback, or Explorer shell. */
    protected OnOpenTaskById(taskId: string, entityName: string = TASKS_ENTITY_NAME): void {
        if (!taskId) {
            return;
        }
        this.openTaskRecordWithHost(
            entityName || TASKS_ENTITY_NAME,
            taskId,
            false,
            [{ fieldName: 'ID', value: taskId }],
            'default',
        );
    }

    /** Navigates to a Tasks application nav item (e.g., `'My Work'` or `'Approvals'`). */
    protected OnOpenTasksNavItem(
        navItemName: string,
        queryParams?: Record<string, string>,
        openInNewTab = false,
    ): void {
        if (this.Panel && this.NavigationRequested.observers.length > 0) {
            this.RequestOpenNavItem(navItemName, 'Tasks', queryParams, openInNewTab);
            return;
        }
        if (this.navigationService) {
            void this.navigationService.SwitchToApp('Tasks', navItemName, queryParams);
        }
    }

    /** Sends a toast/notification to the widget host or falls back to `SharedService`. */
    protected NotifyHost(
        message: string,
        severity: WidgetNotificationSeverity = 'info',
        hideAfterMs = 3500,
    ): void {
        if (this._widgetHostProps?.onNotify) {
            this._widgetHostProps.onNotify({ message, severity, hideAfterMs });
            return;
        }
        const sharedSeverity = severity === 'none' ? 'info' : severity;
        try {
            SharedService.Instance.CreateSimpleNotification(message, sharedSeverity, hideAfterMs);
        } catch {
            // Safe no-op in headless/non-Explorer test hosts
        }
    }

    /** Reads a typed setting/prop preferring `WidgetHostProps.userSettings` over `Panel.config.props`. */
    protected readConfiguredValue(key: string): JsonValue | undefined {
        const userSettings = this._widgetHostProps?.userSettings;
        if (userSettings && Object.prototype.hasOwnProperty.call(userSettings, key)) {
            return userSettings[key];
        }
        const rawProps = this.Panel?.config?.['props'];
        if (rawProps !== undefined && IsJsonObject(rawProps) && Object.prototype.hasOwnProperty.call(rawProps, key)) {
            return rawProps[key];
        }
        return undefined;
    }

    /** Reads an optional positive integer prop/setting. */
    protected readPositiveIntSetting(key: string): number | null {
        const val = this.readConfiguredValue(key);
        if (typeof val === 'number' && Number.isFinite(val) && Math.trunc(val) >= 1) {
            return Math.trunc(val);
        }
        return null;
    }

    /** Reads an optional non-empty trimmed string prop/setting. */
    protected readTrimmedStringSetting(key: string): string | null {
        const val = this.readConfiguredValue(key);
        if (typeof val === 'string') {
            const trimmed = val.trim();
            return trimmed.length > 0 ? trimmed : null;
        }
        return null;
    }

    /** Returns `ProviderToUse` narrowed to `IMetadataProvider & IRunViewProvider` when supported. */
    protected getRunViewCapableProvider(): (IMetadataProvider & IRunViewProvider) | undefined {
        const provider = this.ProviderToUse;
        if (provider && isRunViewProvider(provider)) {
            return provider;
        }
        return undefined;
    }

    protected syncDataServiceProvider(): void {
        if (this.Provider) {
            this.EffectiveDataService.setProvider(this.Provider);
        }
    }

    protected syncDerivedInputs(): void {
        const hc = this._widgetHostProps?.hostContext;
        this._cachedHostContext = hc
            ? {
                  applicationId: hc.applicationId,
                  applicationName: hc.applicationName,
                  dashboardId: hc.dashboardId,
                  organizationId: hc.organizationId,
                  userId: hc.userId,
                  themeMode: hc.themeMode,
                  locale: hc.locale,
                  timezone: hc.timezone,
                  isReadOnly: hc.isReadOnly,
                  isCompact: hc.isCompact,
              }
            : null;

        const nextQuery: TasksGetMyDayInput = {};
        const horizonDays = this.readPositiveIntSetting('horizonDays');
        if (horizonDays !== null) {
            nextQuery.HorizonDays = horizonDays;
        }
        const maxItems = this.readPositiveIntSetting('maxItems');
        if (maxItems !== null) {
            nextQuery.MaxItems = maxItems;
        }
        const orgId = this.readTrimmedStringSetting('organizationId') ?? hc?.organizationId?.trim() ?? null;
        if (orgId) {
            nextQuery.OrganizationID = orgId;
        }
        const orgName = this.readTrimmedStringSetting('organizationName');
        if (orgName) {
            nextQuery.OrganizationName = orgName;
        }

        const nextSig = JSON.stringify(nextQuery);
        if (nextSig !== this._cachedQuerySignature) {
            this._cachedQuerySignature = nextSig;
            this._cachedQueryInput = nextQuery;
        }
    }

    private openTaskRecordWithHost(
        entityName: string,
        recordId: string,
        openInNewTab: boolean,
        primaryKey: readonly { readonly fieldName: string; readonly value: string | number }[],
        openMode: 'default' | 'tab' | 'drawer' | 'modal',
    ): void {
        if (this.Panel && this.NavigationRequested.observers.length > 0) {
            this.RequestOpenEntityRecord(entityName, recordId, 'view', openInNewTab);
            return;
        }
        if (this._widgetHostProps?.onOpenRecord) {
            void this._widgetHostProps.onOpenRecord({
                entityName,
                primaryKey: primaryKey.map((pair) => ({
                    fieldName: pair.fieldName,
                    value: pair.value,
                })),
                openMode,
            });
            return;
        }
        if (this.navigationService) {
            this.navigationService.OpenEntityRecord(entityName, CompositeKey.FromID(recordId));
            return;
        }
        if (entityName === TASKS_ENTITY_NAME) {
            OpenTaskRecord(recordId);
        } else {
            SharedService.Instance.OpenEntityRecord(entityName, CompositeKey.FromID(recordId));
        }
    }
}

function normalizeTaskWidgetSizeClass(
    value: string | null | undefined,
    fallback: TaskWidgetSizeClass,
): TaskWidgetSizeClass {
    switch (value) {
        case 'compact':
        case 'sm':
        case 'md':
        case 'lg':
        case 'wide':
        case 'tall':
            return value;
        default:
            return fallback;
    }
}

function isRunViewProvider(
    provider: IMetadataProvider,
): provider is IMetadataProvider & IRunViewProvider {
    return typeof (provider as Partial<IRunViewProvider>).RunView === 'function';
}
