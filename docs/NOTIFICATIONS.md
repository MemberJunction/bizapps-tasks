# BizApps Tasks — Notifications & Unified Inbox Guide

This document describes how **MemberJunction BizApps Tasks** integrates with MemberJunction's Unified Inbox (`@memberjunction/notifications` / `NotificationEngine`), every notification type emitted by the app, the pluggable `TaskApprovalNotificationCard` and detail-plugin extension contract for downstream BizApps, deduplication rules, and local verification workflows.

---

## 1. Overview & Architecture

BizApps Tasks emits all user-facing notifications exclusively through MemberJunction's **`NotificationEngine`** (`@memberjunction/notifications`) via `sendTaskNotifications` — there are **zero direct writes** to `MJ: User Notifications`. Every emitted notification carries a typed `MJ: User Notification Types` name, `sourceApplicationId` (`TASKS_APPLICATION_ID = '22541055-8ED4-4850-8ACD-E5EE1887B15B'`), semantic `priority` (`Low` | `Normal` | `High`), `needsAction`, deep-link resource metadata (`resourceEntityName`, `resourceRecordId`, `resourceConfiguration`), and template variables for preference-gated email delivery.

```mermaid
flowchart LR
  subgraph Triggers["Server Triggers (@mj-biz-apps/tasks-server)"]
    EV["TaskNotificationHandler\n(MJGlobal BaseEntityEvent, post-commit)"]
    JOB["OverdueTaskNotificationJob\n(BaseScheduledJob)"]
  end

  subgraph Pipeline["Typed Notification Pipeline"]
    SUP["Cross-App Suppressors\n(Collaboration Spaces + Custom Predicates)"]
    SEND["sendTaskNotifications()\n+ FallbackTypeName"]
    STAMP["StampTaskActionNotificationsCompleted()\n(Auto-clears ActionCompletedAt)"]
  end

  subgraph MJ["MemberJunction Platform"]
    ENG["NotificationEngine\n(Preferences, In-App, Branded Email)"]
    INBOX["Unified Inbox\n(/app/inbox?view=notifications&app=Tasks)"]
  end

  subgraph Card["Pluggable Approval Card (@mj-biz-apps/tasks-core & tasks-ng)"]
    DRV["TaskApprovalNotificationCardDriver (L0)"]
    CMP["TaskApprovalNotificationCardComponent (Angular)"]
    PLG["BaseTaskApprovalDetailPlugin / BaseTaskApprovalDetailComponent\n(+ BaseApprovalSubjectPanel fallback)"]
  end

  EV --> SUP --> SEND --> ENG
  JOB --> SEND
  EV --> STAMP --> ENG
  ENG --> INBOX --> DRV
  INBOX --> CMP --> PLG
```

### Runtime Lifecycle & Post-Commit Safety

- **Server bootstrap**: `LoadBizAppsTasksServer()` (`packages/Server/src/index.ts`) calls `InitTaskNotificationHandler()`, which subscribes once (guarded via `MJGlobal.Instance.GetGlobalObjectStore()`) to `BaseEntity.BaseEventCode` save events for `Tasks`, `Task Assignments`, `Task Comments`, and `Task Decisions`.
- **Transaction safety (`RunAfterCommit`)**: All handler callbacks are scheduled via `scheduleAfterCommit()` when the active data provider exposes `RunAfterCommit` / `CapturePostCommitToken`. Rolled-back saves never emit phantom notifications or invoke `OnAssignActionID` hooks.
- **Best-effort delivery**: `sendTaskNotifications()` catches and logs engine/delivery failures without throwing so a notification failure never breaks or rolls back the saved task mutation.
- **Auto-settlement (`ActionCompletedAt`)**: When a terminal `TaskDecision` (`TaskDecisionOutcome.IsTerminal === true`) is saved, or when a `Task` transitions to `Completed` or `Cancelled`, `StampTaskActionNotificationsCompleted()` stamps `ActionCompletedAt = now` on open action-needed `MJ: User Notifications` rows for that `TaskID` under the MJ system user (when available via `UserCache.Instance.GetSystemUser()`) so resolved items leave Unified Inbox's **Needs you** group immediately for every assignee/approver without touching FYI notifications (`Task Completed`, `Task Comment`). It checks entity metadata for the `ActionCompletedAt` field first, making it a safe no-op on pre-Edge-10 schemas.

---

## 2. Notification Types

BizApps Tasks ships **5 custom notification types** in `metadata/notification-types/.task-notification-types.json` and reuses **1 MJ Core notification type** (`Task Assignment`).

| Type Name | Trigger | Recipients | Priority | NeedsAction | Default Channels | Card Driver | Code Location |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Task Approval Requested** | New `TaskAssignment` created on an approval task (`TaskType.IsApproval === true`). Automatic fallback to `Task Assignment` if not yet seeded on a pre-Edge-10 host. | Assigned person's linked MJ user, or all active holders of an assigned MJ role (excluding task creator when `TasksSettings.PreventSelfApproval` is active on role assignments). Skipped for AI Agent assignees. | `High` (`DefaultPriority: "High"`, sort `10`) | `true` (`DefaultNeedsAction: true`) | In-App, Email (`DefaultInApp: true`, `DefaultEmail: true`, `DefaultSMS: false`) | `TaskApprovalNotificationCard` | `metadata/notification-types/.task-notification-types.json`, `packages/Server/src/event-handlers/TaskNotificationHandler.ts`, `packages/Server/src/notifications/sendTaskNotifications.ts` |
| **Task Assignment** *(MJ Core type, reused)* | New `TaskAssignment` created on a non-approval task (`TaskType.IsApproval !== true`). | Assigned person's linked MJ user, or all active holders of an assigned MJ role. Skipped for AI Agent assignees (which dispatch `OnAssignActionID` with `Async=true` instead). | Mapped from `Task.Priority`: `Urgent`/`High` → `High`, `Low` → `Low`, else `Normal` | `true` | Governed by MJ Core's `Task Assignment` metadata & user preferences | Standard (none) | `packages/Server/src/event-handlers/TaskNotificationHandler.ts`, `packages/Server/src/notifications/sendTaskNotifications.ts` |
| **Task Blocked** | Existing `Task` saved with `Status === 'Blocked'` (updates only; ignored on create). | All task assignees (deduplicated linked MJ users for assigned people and active holders of assigned MJ roles; AI Agents excluded). | `High` (`DefaultPriority: "High"`, sort `15`) | `true` (`DefaultNeedsAction: true`) | In-App, Email (`DefaultInApp: true`, `DefaultEmail: true`, `DefaultSMS: false`) | Standard (none) | `metadata/notification-types/.task-notification-types.json`, `packages/Server/src/event-handlers/TaskNotificationHandler.ts`, `packages/Server/src/notifications/sendTaskNotifications.ts` |
| **Task Overdue** | `OverdueTaskNotificationJob` detects an open task (`Status NOT IN ('Completed', 'Cancelled')`) past `DueAt + OverdueGracePeriodHours`, and again every `OverdueRepeatIntervalHours` when configured. | Deduplicated linked MJ users of task assignees (`NotifyAssignees`, including role holders) and/or task creator (`NotifyCreator`) per `TaskNotificationConfig`. | `High` (`DefaultPriority: "High"`, sort `20`) | `true` (`DefaultNeedsAction: true`) | In-App, Email (`DefaultInApp: true`, `DefaultEmail: true`, `DefaultSMS: false`) | Standard (none) | `metadata/notification-types/.task-notification-types.json`, `packages/Server/src/scheduled-jobs/OverdueTaskNotificationJob.ts`, `packages/Server/src/notifications/sendTaskNotifications.ts` |
| **Task Comment** | New `TaskComment` created on a task (`saveSubType === 'create'`). | All task assignees (linked MJ users + role holders) **excluding** the comment author's linked MJ user. | `Normal` (`DefaultPriority: "Normal"`, sort `25`) | `false` (`DefaultNeedsAction: false`) | In-App only (`DefaultInApp: true`, `DefaultEmail: false`, `DefaultSMS: false`) | Standard (none) | `metadata/notification-types/.task-notification-types.json`, `packages/Server/src/event-handlers/TaskNotificationHandler.ts`, `packages/Server/src/notifications/sendTaskNotifications.ts` |
| **Task Completed** | Existing `Task` saved with `Status === 'Completed'` (updates only; ignored on create). | All task assignees (linked MJ users + role holders; AI Agents excluded). | `Low` (`DefaultPriority: "Low"`, sort `30`) | `false` (`DefaultNeedsAction: false`) | In-App only (`DefaultInApp: true`, `DefaultEmail: false`, `DefaultSMS: false`; email is opt-in) | Standard (none) | `metadata/notification-types/.task-notification-types.json`, `packages/Server/src/event-handlers/TaskNotificationHandler.ts`, `packages/Server/src/notifications/sendTaskNotifications.ts` |

### Notification Type Metadata Summary

All 5 metadata-defined types in `metadata/notification-types/.task-notification-types.json` share:

- `AllowUserPreference: true` — Users can override in-app/email delivery per type in MJ Notification Preferences.
- `WrapInBrandKit: true` — Email bodies are wrapped in the tenant's MJ Brand Kit shell.
- `SMSTemplateID: null` / `DefaultSMS: false`.
- `AutoExpireDays`: `30` days for `Task Approval Requested`, `Task Blocked`, `Task Overdue`, and `Task Completed`; `14` days for `Task Comment`.
- Icons & Colors:
  - `Task Approval Requested`: `fa-stamp`, `#7B1FA2`
  - `Task Blocked`: `fa-ban`, `#C62828`
  - `Task Overdue`: `fa-clock`, `#C62828`
  - `Task Comment`: `fa-comment`, `#264FAF`
  - `Task Completed`: `fa-circle-check`, `#2E7D32`

---

## 3. App-Specific Deep Dives

### 3.1 Pluggable `TaskApprovalNotificationCard` Architecture

Every BizApp that delegates approvals to `bizapps-tasks` (such as Collaboration Space draft promotions, Timesheet Approvals, Accounting Journal Entry Batches, or Orders Concessions) shares a **single interactive approval card** in Unified Inbox (`CardDriverClass = 'TaskApprovalNotificationCard'`) instead of duplicating approval UI or emitting duplicate notifications.

The architecture splits cleanly into two layers:

1. **Framework-agnostic L0 Card Driver (`@mj-biz-apps/tasks-core`)**
   - File: `packages/Core/src/notifications/task-approval-notification-card-driver.ts`
   - Class: `TaskApprovalNotificationCardDriver` (`DriverKey = 'TaskApprovalNotificationCard'`)
   - Registered in `MJGlobal.Instance.ClassFactory` under `BaseNotificationCardDriverAnchor` (stamped with `CORE_NOTIFICATION_CARD_DRIVER_BASE_CLASS = 'BaseNotificationCardDriver'`) via `RegisterTaskApprovalNotificationCardDriver(registry?)` (priority `10`, idempotent).
   - Implements the `@memberjunction/notifications-core` contract:
     - `CanRender(notification)`: matches `CardDriverClass === 'TaskApprovalNotificationCard'` (case-insensitive), `NotificationTypeName === 'Task Approval Requested'`, or parsed `ResourceConfiguration.type === 'task-approval'`.
     - `BuildCardModel(notification, context?)`: parses `ResourceConfiguration` via `BuildTaskApprovalDetailContext()`, resolves the domain summary via `TaskApprovalDetailPluginRegistry.BuildSummary()`, merges badges/metrics/metadata rows, and omits inline `approve`/`reject` buttons unless `context?.SupportsInlineDecision === true`.
     - `ResolveAction(actionKey, notification, payload?)`: pure L0 handler supporting `'mark-done'`, `'mark-read'`, `'mark-unread'`, `'open-task'`, `'open-target'`, and returning `{ Success: false, NavigateIntent: ... }` for `'approve'`/`'reject'` on non-connected hosts so non-connected hosts never falsely report a persisted decision.
2. **Connected Angular Interactive Card (`@mj-biz-apps/tasks-ng`)**
   - File: `packages/Angular/src/lib/notifications/task-approval-notification-card.component.ts`
   - Component: `TaskApprovalNotificationCardComponent` (selector `bizapps-task-approval-notification-card`, standalone, `OnPush`).
   - Registered in `MJGlobal.Instance.ClassFactory` under `BaseNotificationCardComponentAnchor` (stamped with `CORE_NOTIFICATION_CARD_COMPONENT_BASE_CLASS = 'BaseNotificationCardComponent'`, key `'TaskApprovalNotificationCard'`, priority `10`) via `RegisterTaskApprovalNotificationCardComponent()` (auto-called on module load and inside `LoadBizAppsTasksClient()`).
   - Implements the `@memberjunction/ng-notifications` `BaseNotificationCardComponent` I/O surface:
     - `@Input() Notification: TaskApprovalNotificationFeedRecord`
     - `@Input() ResolvedBanner: TaskApprovalResolvedBanner | null`
     - `@Input() Busy: boolean`
     - `@Input() PluginRegistry: TaskApprovalDetailPluginRegistry | null` (optional override for tests/hosts)
     - `@Output() Navigate: EventEmitter<TaskApprovalNavigationIntent>`
     - `@Output() MarkReadChange: EventEmitter<{ NotificationID: string; Unread: boolean }>`
     - `@Output() MarkDone: EventEmitter<{ NotificationID: string }>`
     - `@Output() ActionCompleted: EventEmitter<{ NotificationID: string }>`
   - Renders header badges, KPI metrics (`Summary.Metrics`), metadata rows (`Summary.MetadataRows`), a dynamic plugin slot (`<ng-container #pluginDetailHost>`), optional decision notes, and one-click **Approve** / **Approve w/ Conditions** / **Reject** buttons backed by `TaskOrchestrationService.RecordDecision(...)` (using `ResolveCurrentPersonID()`).
   - Runs async hydration (`hydrateAsync`) to invoke optional `plugin.LoadEnrichedSummary(...)` and verify live `MJ_BizApps_Tasks: Tasks` status (`Completed` / `Cancelled`) so already-settled tasks immediately show a resolved banner even if opened from a stale feed snapshot.

### 3.2 `BaseTaskApprovalDetailPlugin` & `BaseTaskApprovalDetailComponent` Registration Contract

Downstream BizApps customize the approval card at **L0 (data/summary across Angular, React, Desktop, and Mobile)** and/or **Angular (custom interactive/rich detail slot)** using `MJGlobal.Instance.ClassFactory`.

#### A. L0 Detail Plugin Contract (`packages/Core/src/notifications/task-approval-detail-plugin.ts`)

```ts
export abstract class BaseTaskApprovalDetailPlugin {
    /** Primary key: LinkedEntityName (e.g. 'MJ_BizApps_Accounting: Journal Entry Batches') or TaskTypeCode. */
    public abstract readonly PluginKey: string;

    /** Optional additional entity names or task type codes handled by this plugin. */
    public readonly AlternateKeys?: readonly string[];

    /** Case-insensitive match against LinkedEntityName, Links[].EntityName, or TaskTypeCode. */
    public CanHandle(context: TaskApprovalDetailContext): boolean;

    /** Required pure synchronous summary builder (works across L0/L1, Angular, React, Mobile). */
    public abstract BuildSummary(context: TaskApprovalDetailContext): TaskApprovalDetailSummary;

    /** Optional async enrichment hook for connected hosts (must fail gracefully under RLS). */
    public LoadEnrichedSummary?(
        context: TaskApprovalDetailContext,
        provider?: IMetadataProvider,
        contextUser?: UserInfo,
    ): Promise<TaskApprovalDetailSummary | null>;
}
```

Key exported interfaces from `@mj-biz-apps/tasks-core`:

- `TaskApprovalDetailContext`: `{ NotificationID, TaskID, TaskName, TaskTypeID, TaskTypeCode, TaskTypeName, LinkedEntityID, LinkedEntityName, LinkedRecordID, LinkedRecordLabel, Links, Priority, DueAt, RequestedByName, ViaRoleName, SourceAppName, NotificationTitle, NotificationMessage, DomainPayload }`
- `TaskApprovalDetailSummary`: `{ CategoryLabel?, Subtitle?, Description?, IconClass?, Badges?, Metrics?, MetadataRows?, PrimaryActionLabel?, PrimaryNavigateIntent?, ApproveActionLabel?, RejectActionLabel? }`
- `TaskApprovalNavigationIntent`: `{ Kind: 'record' | 'conversation' | 'dashboard' | 'view' | 'query' | 'app' | 'tour' | 'external' | 'inbox', EntityName?, RecordID?, ... }`
- `TASK_APPROVAL_DETAIL_PLUGIN_BASE_CLASS = 'BaseTaskApprovalDetailPlugin'`

#### B. Angular Detail Component Contract (`packages/Angular/src/lib/notifications/base-task-approval-detail.component.ts`)

```ts
@Directive()
export abstract class BaseTaskApprovalDetailComponent {
    @Input() public TaskID: string | null;
    @Input() public LinkedEntityName: string | null;
    @Input() public LinkedRecordID: string | null;
    @Input() public TaskTypeCode: string | null;
    @Input() public Context: TaskApprovalDetailContext | null;
    @Input() public Summary: TaskApprovalDetailSummary | null;

    /** Declarative navigation intent bubbled up to Unified Inbox (never call Router directly). */
    @Output() public Navigate = new EventEmitter<TaskApprovalNavigationIntent>();

    /** Optional hook invoked whenever any of the inputs above change. */
    protected onDetailInputsChanged(): void {}
}
```

#### C. Priority & Fallback Resolution Rules

**L0 Plugin resolution (`TaskApprovalDetailPluginRegistry.Resolve(context)`):**

1. Primary `context.LinkedEntityName` (checks explicit `Register()` map first, then `MJGlobal.Instance.ClassFactory.GetRegistration(BaseTaskApprovalDetailPlugin, key)`).
2. Each secondary `context.Links[].EntityName` in order.
3. `context.TaskTypeCode`, then `context.TaskTypeName`.
4. `CanHandle(context)` predicate scan: explicit registered plugins first, then all `ClassFactory.GetAllRegistrations(BaseTaskApprovalDetailPlugin)` sorted by descending `Priority`.
5. Built-in fallback: `DefaultTaskApprovalDetailPlugin` (`PluginKey = '__default__'`), which renders Approval Type, Requested By, Assigned Role, Task Priority, Due, and Linked Record rows with an `Open <Entity>` / `Open Approval Task` action.

**Angular Detail Component resolution (`ResolveTaskApprovalDetailComponent(linkedEntityName, taskTypeCode?, alternateEntityNames?)`):**

1. `BaseTaskApprovalDetailComponent` registered for `linkedEntityName`.
2. `BaseTaskApprovalDetailComponent` registered for any secondary `alternateEntityNames` (populated from `DetailContext.Links.map(l => l.EntityName)`).
3. `BaseTaskApprovalDetailComponent` registered for `taskTypeCode`.
4. **Automatic legacy fallback**: `BaseApprovalSubjectPanel` (`packages/Angular/src/lib/components/approval-decision-panel/base-approval-subject-panel.ts`) registered for `linkedEntityName` or `alternateEntityNames` (receives `SubjectRecordID = DetailContext.LinkedRecordID` and `ApprovalTaskID = DetailContext.TaskID`). Because `TimesheetPartApprovalPanelComponent` is registered via `@RegisterClass(BaseApprovalSubjectPanel, 'MJ_BizApps_Tasks: Timesheet Approvals')`, timesheet approval tasks automatically render their Task × Day breakdown grid inside Unified Inbox with zero extra code.

#### D. Decoupled Cross-Package Registration (Zero Hard Dependency Option)

If a downstream package does not want a compile-time dependency on `@mj-biz-apps/tasks-core`, it can stamp a local anchor class with `StampClassName(AnchorClass, 'BaseTaskApprovalDetailPlugin')` from `@memberjunction/global` and register against that anchor (see `bizapps-collaboration`'s `CollaborationSpaceApprovalDetailPlugin` for a production example). Because `ClassFactory` resolves base classes by unminified `StampClassName`, `TaskApprovalDetailPluginRegistry` discovers it seamlessly.

#### E. Tree-Shaking Prevention (`Load*`)

Production bundlers will tree-shake classes whose only reference is a `@RegisterClass(...)` decorator. Downstream apps MUST reference every plugin and detail component from their `Load*Client()` / `Load*Server()` bootstrap function (just as `LoadBizAppsTasksClient()` in `packages/Angular/src/lib/tasks.module.ts` calls `RegisterTaskApprovalNotificationCardComponent()` and references generated/form classes, and `packages/Angular/src/public-api.ts` invokes `RegisterTaskApprovalNotificationCardComponent()` on bundle load).

#### F. Copy-Pasteable Minimal Registration Example

**1. L0 Detail Plugin (works across Angular, React, Desktop, Mobile):**

```ts
import { RegisterClass } from '@memberjunction/global';
import {
    BaseTaskApprovalDetailPlugin,
    type TaskApprovalDetailContext,
    type TaskApprovalDetailSummary,
} from '@mj-biz-apps/tasks-core';

const ENTITY_KEY = 'MJ_BizApps_Orders: Order Concessions';

@RegisterClass(BaseTaskApprovalDetailPlugin, ENTITY_KEY)
export class OrderConcessionApprovalDetailPlugin extends BaseTaskApprovalDetailPlugin {
    public readonly PluginKey = ENTITY_KEY;
    public override readonly AlternateKeys = ['ORDER_CONCESSION_APPROVAL'] as const;

    public BuildSummary(context: TaskApprovalDetailContext): TaskApprovalDetailSummary {
        const amount = String(context.DomainPayload['amountFormatted'] ?? 'N/A');
        const orderNum = String(context.DomainPayload['orderNumber'] ?? context.LinkedRecordLabel ?? '');

        return {
            CategoryLabel: 'Order Concession',
            Subtitle: orderNum ? `Order ${orderNum}` : 'Orders Approval',
            IconClass: 'fa-solid fa-receipt',
            Badges: [{ Label: 'Margin Check', Tone: 'warning' }],
            Metrics: [{ Label: 'Concession Amount', Value: amount, Tone: 'warning' }],
            MetadataRows: [
                { Label: 'Order', Value: orderNum || 'Unlinked' },
                ...(context.RequestedByName ? [{ Label: 'Requested By', Value: context.RequestedByName }] : []),
            ],
            PrimaryActionLabel: 'Open Order Concession',
            ApproveActionLabel: 'Approve Concession',
            RejectActionLabel: 'Decline',
        };
    }
}

// Call from your app's Load*Client() / Load*Core() bootstrap to prevent tree-shaking:
export function LoadOrderApprovalNotificationPlugins(): void {
    void OrderConcessionApprovalDetailPlugin;
}
```

**2. Optional Angular Custom Detail Component (mounted in `#pluginDetailHost`):**

```ts
import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RegisterClass } from '@memberjunction/global';
import { BaseTaskApprovalDetailComponent } from '@mj-biz-apps/tasks-ng';

@RegisterClass(BaseTaskApprovalDetailComponent, 'MJ_BizApps_Orders: Order Concessions')
@Component({
    selector: 'bizapps-order-concession-approval-detail',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <div class="concession-detail">
            <strong>Record:</strong> {{ LinkedRecordID }}
            <button type="button" (click)="openOrder()">Inspect Order</button>
        </div>
    `,
})
export class OrderConcessionApprovalDetailComponent extends BaseTaskApprovalDetailComponent {
    protected override onDetailInputsChanged(): void {
        // Reload domain details when TaskID / LinkedRecordID changes.
    }

    public openOrder(): void {
        if (!this.LinkedEntityName || !this.LinkedRecordID) return;
        this.Navigate.emit({
            Kind: 'record',
            EntityName: this.LinkedEntityName,
            RecordID: this.LinkedRecordID,
        });
    }
}

// Reference inside your app's Load*Client() to prevent tree-shaking:
export function LoadOrderApprovalDetailComponents(): void {
    void OrderConcessionApprovalDetailComponent;
}
```

### 3.3 Email Templates (`metadata/templates/`)

All 4 HTML email templates are defined in `metadata/templates/.task-notification-email-templates.json` and rendered by `NotificationEngine` with `WrapInBrandKit: true`:

| Template Name | HTML File | Notification Type | Template Variables |
| --- | --- | --- | --- |
| `MJ_BizApps_Tasks: Task Approval Requested - Email` | `metadata/templates/templates/task-approval-requested-email.html` | `Task Approval Requested` | `taskName`, `title`, `message`, `priority`, `dueDate`, `taskTypeName` |
| `MJ_BizApps_Tasks: Task Blocked - Email` | `metadata/templates/templates/task-blocked-email.html` | `Task Blocked` | `taskName`, `title`, `message`, `blockedReason` |
| `MJ_BizApps_Tasks: Task Overdue - Email` | `metadata/templates/templates/task-overdue-email.html` | `Task Overdue` | `taskName`, `title`, `message`, `dueDate`, `status`, `priority`, `isReminder` |
| `MJ_BizApps_Tasks: Task Completed - Email` | `metadata/templates/templates/task-completed-email.html` | `Task Completed` | `taskName`, `title`, `message` |

`Task Comment` has `EmailTemplateID: null` (`DefaultEmail: false`, in-app only).

### 3.4 `OverdueTaskNotificationJob`, `TaskNotificationHandler`, and `sendTaskNotifications`

- **`sendTaskNotifications` (`packages/Server/src/notifications/sendTaskNotifications.ts`)**:
  - Configures `NotificationEngine.Instance.Config(false, contextUser)` once per batch and dispatches `NotificationEngine.Instance.SendNotification(...)` concurrently across all target `userIDs`.
  - Sets `sourceApplicationId` to `TASKS_APPLICATION_ID` by default and forwards `priority`, `needsAction`, `resourceEntityName`, `resourceRecordId`, `resourceConfiguration`, and `templateData`.
  - If `NotificationEngine` returns a `"notification type ... not found"` error and `FallbackTypeName` is supplied (used by `Task Approval Requested` → `Task Assignment`), retries transparently under the fallback type so approvers never silently miss alerts on pre-Edge-10 hosts.
- **`TaskNotificationHandler` (`packages/Server/src/event-handlers/TaskNotificationHandler.ts`)**:
  - Handles **People** assignees (resolved via `ResolveUserIDForPerson` / `ResolveUserIDsForPeople` from `@mj-biz-apps/common-entities`), **MJ Role** assignees (resolved via `ResolveUserIDsForRoles`, setting `viaRoleName` and filtering out `CreatedByPersonID` on approval tasks when `TasksSettings.PreventSelfApproval` is enabled), and **AI Agent** assignees (skips human in-app notifications and dispatches `TaskType.OnAssignActionID` with `Async: 'true'`).
  - Fetches `TaskType` (preferring cached `TasksEngineBase.Instance.TaskTypeById`) and `TaskLinks` (batching via `RunViews` when uncached) to populate `ResourceConfiguration` (`type: 'task-approval'`, `linkedEntityName`, `linkedRecordId`, `links[]`, `requestedByName`, `viaRoleName`).
  - Never invokes task-level status lifecycle hooks (`OnComplete`, `OnCancel`, `OnReject`) — those belong exclusively to `TaskEntityServer` post-commit to prevent double-firing.
- **`OverdueTaskNotificationJob` (`packages/Server/src/scheduled-jobs/OverdueTaskNotificationJob.ts`)**:
  - Registered via `@RegisterClass(BaseScheduledJob, 'ScheduledJobOverdueTaskNotification')` and exported from `@mj-biz-apps/tasks-server`.
  - Reads `MJ_BizApps_Tasks: Task Notification Configs` (global default row `TaskTypeID = NULL` seeded in `metadata/task-notification-configs/.task-notification-configs.json` with `OverdueNotificationsEnabled: true`, `OverdueGracePeriodHours: 0`, `OverdueRepeatIntervalHours: 24`, `NotifyAssignees: true`, `NotifyCreator: true`, plus optional per-`TaskTypeID` overrides).
  - Queries open tasks using portable ISO-8601 UTC SQL (`DueAt < '<iso>' AND Status NOT IN ('Completed', 'Cancelled')`), filters by grace period and repeat interval against `Task.OverdueNotifiedAt`, sends `Task Overdue` notifications (`isReminder: Boolean(task.OverdueNotifiedAt)`), optionally runs an overdue MJ Action (`config.OverdueActionID ?? taskType.OnOverdueActionID`), writes audit rows to `MJ_BizApps_Tasks: Task Notification Logs` (`Overdue` / `OverdueReminder`, protected by `TaskNotificationLogEntityServer`), and stamps `Task.OverdueNotifiedAt`.
  - Note: `metadata/scheduled-jobs/.tasks-scheduled-jobs.json` currently seeds Meeting jobs (`ScheduledJobMeetingSeriesMaterialization` and `ScheduledJobMeetingEndedTranscriptPoll`); hosts enable overdue scheduling by creating a `MJ: Scheduled Job Types` record with `DriverClass = 'ScheduledJobOverdueTaskNotification'` and a corresponding `MJ: Scheduled Jobs` schedule.

---

## 4. Deduplication Rules & Internal vs. External Boundary

### Deduplication & Suppression Rules

| Mechanism | Scope | Behavior | Code Location |
| --- | --- | --- | --- |
| **Collaboration Space-task suppression** | Assignment & approval notifications | Built-in `COLLABORATION_OWNED_LINK_ENTITIES` suppresses `Task Assignment` and `Task Approval Requested` whenever a task has a `TaskLink` targeting `MJ_BizApps_Collaboration: Spaces` or `MJ_BizApps_Collaboration: Space Items` so Collaboration owns Team-band privacy-aware emission (`Collaboration: Task` / `Collaboration: Approval`). | `packages/Server/src/event-handlers/TaskNotificationHandler.ts` |
| **Extensible suppressor predicates** | Assignment & approval notifications | Downstream apps can register custom predicates via `RegisterTaskNotificationSuppressor(key, predicate)` / `UnregisterTaskNotificationSuppressor(key)` stored in `MJGlobal.Instance.GetGlobalObjectStore()['___BizAppsTasks___NotificationSuppressors']`. | `packages/Server/src/event-handlers/TaskNotificationHandler.ts` |
| **Recipient deduplication** | Multi-assignment / role + person overlap | `uniqueUserIDs()` (case-insensitive) in `TaskNotificationHandler` and `Set` deduplication in `OverdueTaskNotificationJob` guarantee each MJ user receives at most one notification per event even when assigned both directly and via an MJ role (or as creator + assignee). | `TaskNotificationHandler.ts`, `OverdueTaskNotificationJob.ts` |
| **Self-exclusion guards** | Comments & role approvals | Comment notifications exclude the comment author's linked MJ user. Role-assigned approval notifications exclude `CreatedByPersonID` when `TasksSettings.PreventSelfApproval` is active. | `packages/Server/src/event-handlers/TaskNotificationHandler.ts` |
| **Overdue grace & repeat window** | Overdue task reminders | Controlled per `TaskType` (or global default) via `OverdueGracePeriodHours` (default `0`) and `OverdueRepeatIntervalHours` (default `24`) checked against `Task.OverdueNotifiedAt`. Setting `OverdueRepeatIntervalHours = NULL` sends at most once per task. | `packages/Server/src/scheduled-jobs/OverdueTaskNotificationJob.ts` |
| **Terminal settlement idempotency** | `ActionCompletedAt` stamping | Queries `ActionCompletedAt IS NULL` scoped to action-needed task notification types (`Task Approval Requested`, `Task Assignment`, `Task Overdue`, `Task Blocked`), making repeated saves of terminal tasks a clean no-op and leaving FYI notifications untouched. | `packages/Server/src/notifications/sendTaskNotifications.ts` |

### Internal (`NotificationEngine`) vs. External (`CommunicationEngine`) Boundary

- **Internal MJ Users (`NotificationEngine`)**: All 6 notification types (`Task Approval Requested`, `Task Assignment`, `Task Blocked`, `Task Overdue`, `Task Comment`, `Task Completed`) flow strictly through `@memberjunction/notifications` (`NotificationEngine`), delivering to MJ Unified Inbox (`MJ: User Notifications`) and preference-gated MJ email templates. Assignees without a linked MJ user are skipped cleanly by `NotificationEngine`.
- **External Channels / Non-MJ Recipients**: BizApps Tasks does **not** invoke `@memberjunction/communication-engine` directly. External delivery (e.g., Microsoft Teams, Slack, SMS, or notifying assignees without a linked MJ user) is decoupled via configurable MJ Action hooks:
  - `TaskType.OnAssignActionID` (always runs post-commit even if the assignee has no linked MJ user or in-app notification fails)
  - `TaskNotificationConfig.OverdueActionID` / `TaskType.OnOverdueActionID` (runs in `OverdueTaskNotificationJob`)

---

## 5. Testing & Verification in MJ Explorer

### 5.1 Sync & Verify Notification Metadata

```bash
# Push Tasks notification types, email templates, and default notification config
mj sync push --dir=metadata --include=templates,notification-types,task-notification-configs
```

> **Metadata sync note**: `metadata/notification-types/.mj-sync.json` currently has a pull filter restricted to `Name IN ('Task Completed', 'Task Overdue')`; `mj sync push` pushes all 5 records from `metadata/notification-types/.task-notification-types.json`, while `mj sync pull` will only pull those 2 unless the pull filter is expanded.

In MJ Explorer, open **Admin → User Notification Types** (or query `MJ: User Notification Types`) and confirm:
- All 5 Tasks types (`Task Approval Requested`, `Task Blocked`, `Task Overdue`, `Task Comment`, `Task Completed`) exist with expected `DefaultPriority`, `DefaultNeedsAction`, `WrapInBrandKit = true`, and `EmailTemplateID` links.
- `Task Approval Requested` has `CardDriverClass = 'TaskApprovalNotificationCard'`.

### 5.2 Verify in Unified Inbox UI

1. **Approval Card & Inline Decision**:
   - Create an approval task (`TaskType.IsApproval = true`), optionally link a record via `TaskLink` (e.g., a `MJ_BizApps_Tasks: Timesheet Approvals` record), and assign it to a test user (different from the creator).
   - Sign in as the assignee and open `/app/inbox?view=notifications&app=Tasks`.
   - Confirm the item appears under **Needs you** with `TaskApprovalNotificationCardComponent` mounted (`data-testid="task-approval-notification-card"`), domain metrics/metadata (plus `TimesheetPartApprovalPanelComponent` for timesheet links), and **Approve** / **Approve w/ Conditions** / **Reject** controls.
   - Click **Approve**; confirm `TaskDecision` is saved, the resolved banner appears immediately, and `ActionCompletedAt` is stamped so the notification leaves **Needs you** for all approvers.
2. **Status & Comment Notifications**:
   - Transition a task to **Blocked** (verify high-priority `Task Blocked` in **Needs you**), post a comment from a different user (verify `Task Comment` FYI), and transition to **Completed** (verify `Task Completed` FYI and that open `Task Blocked` / `Task Assignment` rows get `ActionCompletedAt` stamped).
3. **Overdue Job**:
   - Trigger the `ScheduledJobOverdueTaskNotification` job against an open task with `DueAt` in the past; verify `Task Overdue` appears in Unified Inbox, `Task.OverdueNotifiedAt` updates, and a row is written to `MJ_BizApps_Tasks: Task Notification Logs`.

### 5.3 Local Unit Test Commands

Run the notification-specific test suites directly from the repository root:

```bash
# L0 TaskApprovalNotificationCardDriver & BaseTaskApprovalDetailPlugin registry tests
pnpm --filter @mj-biz-apps/tasks-core exec vitest run src/notifications/__tests__/task-approval-notification-card.test.ts

# Angular TaskApprovalNotificationCardComponent & BaseTaskApprovalDetailComponent tests
pnpm --filter @mj-biz-apps/tasks-ng exec vitest run src/lib/__tests__/task-approval-notification-card.component.test.ts

# Server NotificationEngine helper, TaskNotificationHandler, and OverdueTaskNotificationJob tests
pnpm --filter @mj-biz-apps/tasks-server exec vitest run \
  src/notifications/__tests__/sendTaskNotifications.test.ts \
  src/__tests__/task-notification-handler.test.ts \
  src/event-handlers/__tests__/TaskNotificationHandler.test.ts \
  src/event-handlers/__tests__/handleAssignmentSave.test.ts \
  src/event-handlers/__tests__/handleTaskSave.test.ts \
  src/scheduled-jobs/__tests__/OverdueTaskNotificationJob.test.ts

# Full workspace test suite & documentation/standards checks
pnpm test
pnpm run check:doc-anchors
```
