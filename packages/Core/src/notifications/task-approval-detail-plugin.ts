/**
 * Framework-agnostic L0 plugin architecture for enriching `TaskApprovalNotificationCard`
 * with domain-specific summary data, badges, metrics, and deep-link navigation without
 * duplicating the approval shell or emitting duplicate notifications.
 *
 * Downstream BizApps (Accounting JE Batches, Orders Concessions/Refunds, FP&A Distributions,
 * Forms Publish Reviews, ATS Stages, Collaboration Approvals, etc.) register a subclass via:
 *
 * ```ts
 * @RegisterClass(BaseTaskApprovalDetailPlugin, 'MJ_BizApps_Accounting: Journal Entry Batches')
 * export class JournalEntryBatchApprovalDetailPlugin extends BaseTaskApprovalDetailPlugin { ... }
 * ```
 *
 * Keys may be either a linked `EntityName` (highest precedence) or a `TaskTypeCode`
 * (e.g. `'TIMESHEET_APPROVAL'`). Downstream packages that do not depend on a matching
 * version of `@mj-biz-apps/tasks-core` may also register against a `StampClassName` anchor
 * stamped with {@link TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS}.
 */
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { MJGlobal, StampClassName } from '@memberjunction/global';

/** Canonical unminified base class name used by `MJGlobal.Instance.ClassFactory`. */
export const TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS = 'BaseTaskApprovalDetailPlugin';

/** Tone values aligned with `@memberjunction/notifications-core` `NotificationCardBadge['Tone']`. */
export type TaskApprovalBadgeTone = 'neutral' | 'info' | 'warning' | 'danger' | 'success';

/** Declarative navigation intent aligned with `@memberjunction/notifications-core`. */
export interface TaskApprovalNavigationIntent {
    Kind: 'record' | 'conversation' | 'dashboard' | 'view' | 'query' | 'app' | 'tour' | 'external' | 'inbox';
    EntityName?: string;
    RecordID?: string;
    ConversationID?: string;
    MessageID?: string;
    ArtifactID?: string;
    DashboardID?: string;
    ViewID?: string;
    QueryID?: string;
    AppName?: string;
    NavItemName?: string;
    TourKey?: string;
    Url?: string;
    QueryParams?: Record<string, string>;
}

/** A polymorphic `TaskLink` reference serialized inside `ResourceConfiguration`. */
export interface TaskApprovalLinkRef {
    EntityID?: string | null;
    EntityName: string;
    RecordID: string;
    Label?: string | null;
}

/** Parsed approval notification configuration stored in `UserNotification.ResourceConfiguration`. */
export interface TaskApprovalNotificationConfig {
    Type: string | null;
    TaskID: string | null;
    TaskName: string | null;
    TaskTypeID: string | null;
    TaskTypeCode: string | null;
    TaskTypeName: string | null;
    LinkedEntityID: string | null;
    LinkedEntityName: string | null;
    LinkedRecordID: string | null;
    LinkedRecordLabel: string | null;
    Links: TaskApprovalLinkRef[];
    Priority: string | null;
    DueAt: string | null;
    RequestedByName: string | null;
    ViaRoleName: string | null;
    SourceAppName: string | null;
    DomainPayload: Record<string, unknown>;
}

/** Context passed to a {@link BaseTaskApprovalDetailPlugin} when building a card summary. */
export interface TaskApprovalDetailContext {
    NotificationID: string;
    TaskID: string | null;
    TaskName: string | null;
    TaskTypeID: string | null;
    TaskTypeCode: string | null;
    TaskTypeName: string | null;
    LinkedEntityID: string | null;
    LinkedEntityName: string | null;
    LinkedRecordID: string | null;
    LinkedRecordLabel: string | null;
    Links: readonly TaskApprovalLinkRef[];
    Priority: string | null;
    DueAt: string | null;
    RequestedByName: string | null;
    ViaRoleName: string | null;
    SourceAppName: string | null;
    NotificationTitle: string | null;
    NotificationMessage: string | null;
    DomainPayload: Readonly<Record<string, unknown>>;
}

/** Compact KPI / key metric pill displayed in the approval card header or summary strip. */
export interface TaskApprovalSummaryMetric {
    Label: string;
    Value: string;
    Tone?: TaskApprovalBadgeTone;
    IconClass?: string;
}

/** Badge rendered alongside status & priority pills in the approval card. */
export interface TaskApprovalSummaryBadge {
    Label: string;
    Tone: TaskApprovalBadgeTone;
    IconClass?: string;
}

/** Key/value detail row rendered inside the approval card body. */
export interface TaskApprovalMetadataRow {
    Label: string;
    Value: string;
}

/** Structured summary returned by a {@link BaseTaskApprovalDetailPlugin}. */
export interface TaskApprovalDetailSummary {
    /** Domain category label (e.g. `'Journal Entry Batch'`, `'Order Concession'`, `'Space Approval'`). */
    CategoryLabel?: string | null;
    /** Optional domain-specific subtitle overriding the generic task type subtitle. */
    Subtitle?: string | null;
    /** Optional concise domain description / rationale shown above decision controls. */
    Description?: string | null;
    /** Optional icon class override (e.g. `'fa-solid fa-book'`). */
    IconClass?: string | null;
    /** Optional badges merged into the card header. */
    Badges?: TaskApprovalSummaryBadge[];
    /** Compact highlight metrics (e.g. Amount, Line Count, Discount %, Period). */
    Metrics?: TaskApprovalSummaryMetric[];
    /** Structured metadata rows displayed in the summary table. */
    MetadataRows?: TaskApprovalMetadataRow[];
    /** Optional override for the primary "Open ..." navigation label. */
    PrimaryActionLabel?: string | null;
    /** Optional override for the primary navigation intent (defaults to linked record or task). */
    PrimaryNavigateIntent?: TaskApprovalNavigationIntent | null;
    /** Optional custom decision button labels (e.g. `'Approve & Post'` / `'Return Batch'`). */
    ApproveActionLabel?: string | null;
    RejectActionLabel?: string | null;
}

/**
 * Abstract L0 base class for pluggable domain detail providers inside `TaskApprovalNotificationCard`.
 *
 * Register subclasses with `@RegisterClass(BaseTaskApprovalDetailPlugin, '<LinkedEntityName or TaskTypeCode>')`
 * or via {@link TaskApprovalDetailPluginRegistry.Register}.
 */
export abstract class BaseTaskApprovalDetailPlugin {
    /**
     * Primary key for this plugin: typically a linked `EntityName`
     * (e.g. `'MJ_BizApps_Accounting: Journal Entry Batches'`) or `TaskTypeCode`
     * (e.g. `'TIMESHEET_APPROVAL'`).
     */
    public abstract readonly PluginKey: string;

    /**
     * Additional optional keys (entity names or task type codes) this plugin handles.
     */
    public readonly AlternateKeys?: readonly string[];

    /**
     * Returns true when this plugin can enrich the given approval context.
     * Defaults to case-insensitive matching against `LinkedEntityName`, any `Links[].EntityName`,
     * or `TaskTypeCode`.
     */
    public CanHandle(context: TaskApprovalDetailContext): boolean {
        const candidates = [this.PluginKey, ...(this.AlternateKeys ?? [])]
            .map((k) => k.trim().toLowerCase())
            .filter(Boolean);
        if (candidates.length === 0) {
            return false;
        }
        const linked = context.LinkedEntityName?.trim().toLowerCase();
        if (linked && candidates.includes(linked)) {
            return true;
        }
        const typeCode = context.TaskTypeCode?.trim().toLowerCase();
        if (typeCode && candidates.includes(typeCode)) {
            return true;
        }
        return context.Links.some((link) => {
            const name = link.EntityName?.trim().toLowerCase();
            return Boolean(name && candidates.includes(name));
        });
    }

    /**
     * Pure synchronous L0 summary builder operating solely on the notification's
     * `ResourceConfiguration` and metadata (works identically in L0/L1, Angular, React, and Mobile).
     */
    public abstract BuildSummary(context: TaskApprovalDetailContext): TaskApprovalDetailSummary;

    /**
     * Optional asynchronous enrichment hook invoked by connected UI hosts (e.g. Angular Explorer)
     * when live entity metadata / `RunView` is available. Implementations must fail gracefully
     * and return `null` (or a partial summary) if the linked record cannot be read due to RLS.
     */
    public LoadEnrichedSummary?(
        context: TaskApprovalDetailContext,
        provider?: IMetadataProvider,
        contextUser?: UserInfo,
    ): Promise<TaskApprovalDetailSummary | null>;
}
StampClassName(BaseTaskApprovalDetailPlugin, TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS);

/**
 * Built-in fallback plugin used when no domain-specific {@link BaseTaskApprovalDetailPlugin}
 * is registered for the approval task's linked entity or task type.
 */
export class DefaultTaskApprovalDetailPlugin extends BaseTaskApprovalDetailPlugin {
    public readonly PluginKey = '__default__';

    public override CanHandle(_context: TaskApprovalDetailContext): boolean {
        return true;
    }

    public BuildSummary(context: TaskApprovalDetailContext): TaskApprovalDetailSummary {
        const metadataRows: TaskApprovalMetadataRow[] = [];
        if (context.TaskTypeName) {
            metadataRows.push({ Label: 'Approval Type', Value: context.TaskTypeName });
        }
        if (context.RequestedByName) {
            metadataRows.push({ Label: 'Requested By', Value: context.RequestedByName });
        }
        if (context.ViaRoleName) {
            metadataRows.push({ Label: 'Assigned Role', Value: context.ViaRoleName });
        }
        if (context.Priority) {
            metadataRows.push({ Label: 'Task Priority', Value: context.Priority });
        }
        if (context.DueAt) {
            metadataRows.push({ Label: 'Due', Value: formatDueDateLabel(context.DueAt) });
        }
        if (context.LinkedEntityName) {
            metadataRows.push({
                Label: 'Linked Record',
                Value: context.LinkedRecordLabel || formatEntityDisplayName(context.LinkedEntityName),
            });
        }

        const primaryNavigateIntent: TaskApprovalNavigationIntent | null =
            context.LinkedEntityName && context.LinkedRecordID
                ? {
                      Kind: 'record',
                      EntityName: context.LinkedEntityName,
                      RecordID: context.LinkedRecordID,
                  }
                : context.TaskID
                  ? {
                        Kind: 'record',
                        EntityName: 'MJ_BizApps_Tasks: Tasks',
                        RecordID: context.TaskID,
                    }
                  : null;

        const primaryActionLabel =
            context.LinkedEntityName && context.LinkedRecordID
                ? `Open ${formatEntityDisplayName(context.LinkedEntityName)}`
                : context.TaskID
                  ? 'Open Approval Task'
                  : null;

        return {
            CategoryLabel: context.TaskTypeName || 'Approval Request',
            Subtitle: context.SourceAppName || context.TaskTypeName || 'Tasks Approval',
            MetadataRows: metadataRows,
            PrimaryActionLabel: primaryActionLabel,
            PrimaryNavigateIntent: primaryNavigateIntent,
        };
    }
}
StampClassName(DefaultTaskApprovalDetailPlugin, 'DefaultTaskApprovalDetailPlugin');

/**
 * Resolves the best {@link BaseTaskApprovalDetailPlugin} for an approval notification context.
 *
 * Resolution precedence:
 * 1. Explicit registration or `MJGlobal.Instance.ClassFactory` match on primary `LinkedEntityName`
 * 2. Match on any secondary `Links[].EntityName`
 * 3. Match on `TaskTypeCode` (then `TaskTypeName`)
 * 4. `CanHandle(context)` scan across explicit and `ClassFactory` plugins (highest priority first)
 * 5. Built-in {@link DefaultTaskApprovalDetailPlugin} fallback
 */
export class TaskApprovalDetailPluginRegistry {
    /**
     * Optional cache of instantiated ClassFactory plugins keyed by constructor so hot inbox renders
     * avoid re-allocating plugin objects on every selection.
     */
    private readonly factoryInstanceCache = new WeakMap<Function, BaseTaskApprovalDetailPlugin>();
    private readonly explicitPlugins = new Map<string, BaseTaskApprovalDetailPlugin>();
    private readonly fallback = new DefaultTaskApprovalDetailPlugin();
    private readonly useClassFactory: boolean;

    constructor(options?: { useClassFactory?: boolean }) {
        this.useClassFactory = options?.useClassFactory !== false;
    }

    /** Registers a plugin instance directly (in addition to `@RegisterClass` discovery). */
    public Register(plugin: BaseTaskApprovalDetailPlugin): void {
        const keys = [plugin.PluginKey, ...(plugin.AlternateKeys ?? [])];
        for (const rawKey of keys) {
            const key = normalizePluginKey(rawKey);
            if (key) {
                this.explicitPlugins.set(key, plugin);
            }
        }
    }

    /** Removes a previously registered explicit plugin by key. */
    public Unregister(key: string): void {
        const normalized = normalizePluginKey(key);
        if (normalized) {
            this.explicitPlugins.delete(normalized);
        }
    }

    /** Resolves the highest-precedence plugin matching `context`, falling back to the generic plugin. */
    public Resolve(context: TaskApprovalDetailContext): BaseTaskApprovalDetailPlugin {
        const lookupKeys: string[] = [];
        if (context.LinkedEntityName) {
            lookupKeys.push(context.LinkedEntityName);
        }
        for (const link of context.Links) {
            if (link.EntityName) {
                lookupKeys.push(link.EntityName);
            }
        }
        if (context.TaskTypeCode) {
            lookupKeys.push(context.TaskTypeCode);
        }
        if (context.TaskTypeName) {
            lookupKeys.push(context.TaskTypeName);
        }

        const tried = new Set<string>();
        for (const rawKey of lookupKeys) {
            const normalized = normalizePluginKey(rawKey);
            if (!normalized || tried.has(normalized)) {
                continue;
            }
            tried.add(normalized);

            const explicit = this.explicitPlugins.get(normalized);
            if (explicit) {
                return explicit;
            }

            const fromFactory = this.resolveFromClassFactoryByKey(rawKey);
            if (fromFactory) {
                return fromFactory;
            }
        }

        // Predicate scan: explicit plugins first, then ClassFactory registrations by descending priority.
        const seenInstances = new Set<BaseTaskApprovalDetailPlugin>();
        for (const plugin of this.explicitPlugins.values()) {
            if (seenInstances.has(plugin)) continue;
            seenInstances.add(plugin);
            if (plugin.CanHandle(context)) {
                return plugin;
            }
        }

        if (this.useClassFactory) {
            const allRegs = MJGlobal.Instance.ClassFactory.GetAllRegistrations(BaseTaskApprovalDetailPlugin);
            const sorted = [...allRegs].sort((a, b) => (b.Priority ?? 0) - (a.Priority ?? 0));
            for (const reg of sorted) {
                if (!reg.SubClass || reg.SubClass === BaseTaskApprovalDetailPlugin) continue;
                const instance = this.instantiatePlugin(reg.SubClass);
                if (instance && instance.CanHandle(context)) {
                    return instance;
                }
            }
        }

        return this.fallback;
    }

    /** Convenience helper: resolves the matching plugin and invokes its synchronous `BuildSummary`. */
    public BuildSummary(context: TaskApprovalDetailContext): TaskApprovalDetailSummary {
        return this.Resolve(context).BuildSummary(context);
    }

    private resolveFromClassFactoryByKey(key: string): BaseTaskApprovalDetailPlugin | null {
        if (!this.useClassFactory) {
            return null;
        }
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseTaskApprovalDetailPlugin, key);
        if (!reg || !reg.SubClass || reg.SubClass === BaseTaskApprovalDetailPlugin) {
            return null;
        }
        return this.instantiatePlugin(reg.SubClass);
    }

    private instantiatePlugin(subClass: unknown): BaseTaskApprovalDetailPlugin | null {
        if (typeof subClass !== 'function') {
            return null;
        }
        const cached = this.factoryInstanceCache.get(subClass);
        if (cached) {
            return cached;
        }
        try {
            const instance = new (subClass as new () => BaseTaskApprovalDetailPlugin)();
            if (typeof instance?.BuildSummary === 'function') {
                this.factoryInstanceCache.set(subClass, instance);
                return instance;
            }
        } catch {
            // Malformed plugin constructor must never break inbox rendering; fall through safely.
        }
        return null;
    }
}

/** Shared default registry consulting explicit registrations and `MJGlobal.Instance.ClassFactory`. */
export const DefaultTaskApprovalDetailPluginRegistry = new TaskApprovalDetailPluginRegistry();

/**
 * Safely parses `UserNotification.ResourceConfiguration` (JSON string or plain object)
 * into a structured {@link TaskApprovalNotificationConfig}. Never throws on malformed input.
 */
export function ParseTaskApprovalNotificationConfig(
    rawConfig: string | Record<string, unknown> | null | undefined,
    fallbackTaskId?: string | null,
): TaskApprovalNotificationConfig {
    let parsed: Record<string, unknown> = {};
    if (typeof rawConfig === 'string' && rawConfig.trim().length > 0) {
        try {
            const candidate = JSON.parse(rawConfig);
            if (candidate && typeof candidate === 'object' && !Array.isArray(candidate)) {
                parsed = candidate as Record<string, unknown>;
            }
        } catch {
            parsed = {};
        }
    } else if (rawConfig && typeof rawConfig === 'object' && !Array.isArray(rawConfig)) {
        parsed = rawConfig;
    }

    const readStr = (...keys: string[]): string | null => {
        for (const key of keys) {
            const val = parsed[key];
            if (typeof val === 'string' && val.trim().length > 0) {
                return val.trim();
            }
        }
        return null;
    };

    const rawLinks = Array.isArray(parsed['links']) ? parsed['links'] : [];
    const links: TaskApprovalLinkRef[] = [];
    for (const entry of rawLinks) {
        if (!entry || typeof entry !== 'object') continue;
        const obj = entry as Record<string, unknown>;
        const entityName =
            typeof obj['entityName'] === 'string'
                ? obj['entityName'].trim()
                : typeof obj['EntityName'] === 'string'
                  ? obj['EntityName'].trim()
                  : '';
        const recordId =
            typeof obj['recordId'] === 'string'
                ? obj['recordId'].trim()
                : typeof obj['RecordID'] === 'string'
                  ? obj['RecordID'].trim()
                  : '';
        if (entityName && recordId) {
            links.push({
                EntityID:
                    typeof obj['entityId'] === 'string'
                        ? obj['entityId'].trim()
                        : typeof obj['EntityID'] === 'string'
                          ? obj['EntityID'].trim()
                          : null,
                EntityName: entityName,
                RecordID: recordId,
                Label:
                    typeof obj['label'] === 'string'
                        ? obj['label'].trim()
                        : typeof obj['Label'] === 'string'
                          ? obj['Label'].trim()
                          : null,
            });
        }
    }

    const linkedEntityName = readStr('linkedEntityName', 'LinkedEntityName', 'linkedEntity') ?? links[0]?.EntityName ?? null;
    const linkedRecordId = readStr('linkedRecordId', 'LinkedRecordID') ?? links[0]?.RecordID ?? null;
    const linkedEntityId = readStr('linkedEntityId', 'LinkedEntityID') ?? links[0]?.EntityID ?? null;
    const linkedRecordLabel = readStr('linkedRecordLabel', 'LinkedRecordLabel') ?? links[0]?.Label ?? null;

    if (linkedEntityName && linkedRecordId && links.length === 0) {
        links.push({
            EntityID: linkedEntityId,
            EntityName: linkedEntityName,
            RecordID: linkedRecordId,
            Label: linkedRecordLabel,
        });
    }

    const domainPayloadRaw = parsed['domainPayload'] ?? parsed['DomainPayload'];
    const domainPayload: Record<string, unknown> =
        domainPayloadRaw && typeof domainPayloadRaw === 'object' && !Array.isArray(domainPayloadRaw)
            ? (domainPayloadRaw as Record<string, unknown>)
            : {};

    return {
        Type: readStr('type', 'Type'),
        TaskID: readStr('taskId', 'TaskID', 'recordId', 'RecordID') ?? (fallbackTaskId?.trim() || null),
        TaskName: readStr('taskName', 'TaskName'),
        TaskTypeID: readStr('taskTypeId', 'TaskTypeID'),
        TaskTypeCode: readStr('taskTypeCode', 'TaskTypeCode'),
        TaskTypeName: readStr('taskTypeName', 'TaskTypeName'),
        LinkedEntityID: linkedEntityId,
        LinkedEntityName: linkedEntityName,
        LinkedRecordID: linkedRecordId,
        LinkedRecordLabel: linkedRecordLabel,
        Links: links,
        Priority: readStr('priority', 'Priority'),
        DueAt: readStr('dueAt', 'DueAt'),
        RequestedByName: readStr('requestedByName', 'RequestedByName'),
        ViaRoleName: readStr('viaRoleName', 'ViaRoleName'),
        SourceAppName: readStr('sourceAppName', 'SourceAppName'),
        DomainPayload: domainPayload,
    };
}

/** Strips BizApps schema prefixes (`MJ_BizApps_Accounting: Journal Entry Batches` -> `Journal Entry Batches`). */
export function formatEntityDisplayName(entityName: string): string {
    const idx = entityName.indexOf(':');
    return idx >= 0 ? entityName.slice(idx + 1).trim() : entityName.trim();
}

function formatDueDateLabel(raw: string): string {
    const date = new Date(raw);
    if (Number.isNaN(date.getTime())) {
        return raw;
    }
    return date.toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
        year: 'numeric',
        timeZone: 'UTC',
    });
}

function normalizePluginKey(key: string | null | undefined): string {
    return typeof key === 'string' ? key.trim().toLowerCase() : '';
}
