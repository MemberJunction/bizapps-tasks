/**
 * BizApps Tasks Server Bootstrap
 * Import this package and call LoadBizAppsTasksServer() to register
 * all Tasks entity classes, actions, remote operations, and scheduled jobs with MJ.
 */
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

// Import generated packages to trigger @RegisterClass decorators
import '@mj-biz-apps/tasks-entities';
import {
    GetProjectRiskAction,
    RequestProjectRiskReviewAction,
    registerChiefOfStaffWakeDispatcher,
} from '@mj-biz-apps/tasks-actions';

// Import core services to trigger any class registrations
import { ProjectRiskAnalystRegistry } from '@mj-biz-apps/tasks-core';
import { ProjectRiskAnalystService } from './risk/ProjectRiskAnalystService.js';

// Import server-side entity subclasses (priority-2 overrides with server-only
// side-effects such as sub-task progress rollup, time entry validation, and timesheet outcomes).
import { LoadBizAppsTasksEntitiesServer } from '@mj-biz-apps/tasks-entities-server';

// Import notification handler & 1-click task proposal approval handler
import {
    InitTaskNotificationHandler,
    RegisterTaskNotificationSuppressor,
    UnregisterTaskNotificationSuppressor,
    type TaskNotificationSuppressionContext,
    type TaskNotificationSuppressor,
} from './event-handlers/TaskNotificationHandler.js';
import {
    StampTaskActionNotificationsCompleted,
    TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE,
    TASK_ASSIGNMENT_NOTIFICATION_TYPE,
    TASK_BLOCKED_NOTIFICATION_TYPE,
    TASK_COMMENT_NOTIFICATION_TYPE,
    TASK_COMPLETED_NOTIFICATION_TYPE,
    TASK_OVERDUE_NOTIFICATION_TYPE,
    TASKS_APPLICATION_ID,
} from './notifications/sendTaskNotifications.js';
import {
    DisposeMessageTaskProposalRequestHandler,
    HandleMessageTaskProposalRequestSave,
    InitMessageTaskProposalRequestHandler,
} from './event-handlers/MessageTaskProposalRequestHandler.js';
import { LoadBizAppsTasksHumanTaskProvider } from './workflow/BizAppsTasksHumanTaskProvider.js';
import { LoadTasksRecordDigestProviders } from './custom/record-digest-providers.js';
import { RegisterBizAppsTasksBookingCreatedBridge } from './meetings/BizAppsTasksBookingCreatedBridge.js';
import { RegisterBizAppsTasksMeetingFollowUpWriter } from './meetings/BizAppsTasksMeetingFollowUpWriter.js';

// Import scheduled job drivers (registers via @RegisterClass for scheduling engine discovery)
import { OverdueTaskNotificationJob } from './scheduled-jobs/OverdueTaskNotificationJob.js';
import { MeetingSeriesMaterializationJob } from './scheduled-jobs/MeetingSeriesMaterializationJob.js';
import {
    MeetingEndedTranscriptPollJob,
    type MeetingEndedPollDetails,
} from './scheduled-jobs/MeetingEndedTranscriptPollJob.js';
import {
    ReconcileStaleTimesheetApprovals,
    TimesheetApprovalReconcileJob,
    type TimesheetApprovalReconcileSummary,
} from './scheduled-jobs/TimesheetApprovalReconcileJob.js';

// Import server-side Remote Operation implementations (registers via @RegisterClass(BaseRemotableOperation, ...))
import {
    ConvertTimerToEntriesInTransaction,
    ResolveBusinessTimeZone,
    StartTimerOperationServer,
    StopTimerOperationServer,
} from './remote-operations/TimerOperationsServer.js';
import { GetTaskEffortOperationServer } from './remote-operations/GetTaskEffortOperationServer.js';
import { GetTaskAssigneesOperationServer } from './remote-operations/GetTaskAssigneesOperationServer.js';
import { WriteMeetingFollowUpTaskOperationServer } from './remote-operations/WriteMeetingFollowUpTaskOperationServer.js';
import {
    ReopenTimesheetOperationServer,
    SubmitTimesheetOperationServer,
    WithdrawTimesheetOperationServer,
} from './remote-operations/TimesheetOperationsServer.js';

export {
    OverdueTaskNotificationJob,
    MeetingSeriesMaterializationJob,
    MeetingEndedTranscriptPollJob,
    type MeetingEndedPollDetails,
    TimesheetApprovalReconcileJob,
    ReconcileStaleTimesheetApprovals,
    type TimesheetApprovalReconcileSummary,
    StartTimerOperationServer,
    StopTimerOperationServer,
    ConvertTimerToEntriesInTransaction,
    ResolveBusinessTimeZone,
    GetTaskEffortOperationServer,
    GetTaskAssigneesOperationServer,
    WriteMeetingFollowUpTaskOperationServer,
    SubmitTimesheetOperationServer,
    WithdrawTimesheetOperationServer,
    ReopenTimesheetOperationServer,
    GetProjectRiskAction,
    RequestProjectRiskReviewAction,
    InitMessageTaskProposalRequestHandler,
    DisposeMessageTaskProposalRequestHandler,
    HandleMessageTaskProposalRequestSave,
    RegisterTaskNotificationSuppressor,
    UnregisterTaskNotificationSuppressor,
    type TaskNotificationSuppressionContext,
    type TaskNotificationSuppressor,
    StampTaskActionNotificationsCompleted,
    TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE,
    TASK_ASSIGNMENT_NOTIFICATION_TYPE,
    TASK_BLOCKED_NOTIFICATION_TYPE,
    TASK_COMMENT_NOTIFICATION_TYPE,
    TASK_COMPLETED_NOTIFICATION_TYPE,
    TASK_OVERDUE_NOTIFICATION_TYPE,
    TASKS_APPLICATION_ID,
};

const __dirname = fileURLToPath(new URL('.', import.meta.url));

/**
 * Resolver paths for TypeGraphQL schema building.
 * Points to generated GraphQL resolvers (created by CodeGen).
 */
export const RESOLVER_PATHS: string[] = [
    resolve(__dirname, 'resolvers/*.js'),
    resolve(__dirname, 'generated/*.js'),
];

const SERVER_REGISTERED_CLASSES = [
    OverdueTaskNotificationJob,
    MeetingSeriesMaterializationJob,
    MeetingEndedTranscriptPollJob,
    TimesheetApprovalReconcileJob,
    StartTimerOperationServer,
    StopTimerOperationServer,
    GetTaskEffortOperationServer,
    GetTaskAssigneesOperationServer,
    WriteMeetingFollowUpTaskOperationServer,
    SubmitTimesheetOperationServer,
    WithdrawTimesheetOperationServer,
    ReopenTimesheetOperationServer,
    GetProjectRiskAction,
    RequestProjectRiskReviewAction,
];

/**
 * Bootstrap function — call this from MJAPI's index.ts to register
 * all Tasks classes and services.
 *
 * Static imports above ensure all @RegisterClass decorators fire.
 * This function exists as the entry point for DynamicPackageLoader.
 */
export function LoadBizAppsTasksServer(): void {
    registerChiefOfStaffWakeDispatcher();
    const riskAnalystService = new ProjectRiskAnalystService();
    ProjectRiskAnalystRegistry.Instance.RegisterHandler((input) =>
        riskAnalystService.AssessProjectRisk({
            TaskID: input.TaskID,
            CallerContextUser: input.CallerContextUser,
            Force: input.Force,
            Provider: input.Provider,
            RunViewProvider: input.RunViewProvider,
            ExplicitOwnerUserID: input.ExplicitOwnerUserID,
            MLBreachSignalOverride: input.MLBreachSignalOverride,
            FreeBusyOverrides: input.FreeBusyOverrides,
            FreeBusyProvider: input.FreeBusyProvider,
            MLBreachScoreProvider: input.MLBreachScoreProvider
                ? ({ RootTask, OwnerUser }) =>
                      input.MLBreachScoreProvider!({ RootTaskID: RootTask.ID, OwnerUser })
                : undefined,
            Now: input.Now,
        }),
    );
    LoadBizAppsTasksEntitiesServer();
    InitTaskNotificationHandler();
    InitMessageTaskProposalRequestHandler();
    LoadBizAppsTasksHumanTaskProvider();
    LoadTasksRecordDigestProviders();
    RegisterBizAppsTasksBookingCreatedBridge();
    RegisterBizAppsTasksMeetingFollowUpWriter();
    if (SERVER_REGISTERED_CLASSES.length === 0) {
        throw new Error('Unreachable: server classes missing');
    }
    console.log('[BizAppsTasks] Server loaded');
}
export * from './risk/index.js';
export * from './workflow/workflow-task-request.js';
export * from './workflow/workflow-step-completion.js';
export { BizAppsTasksHumanTaskProvider, RaisedTaskIDsFor, LoadBizAppsTasksHumanTaskProvider } from './workflow/BizAppsTasksHumanTaskProvider.js';
export {
    TASKS_DIGEST_OWNER_APP,
    TASKS_DIGEST_PROVIDER_KEYS,
    TASKS_DIGEST_TARGET_TYPE_IDS,
    TASK_DIGEST_SELECT_FIELDS,
    MEETING_DIGEST_SELECT_FIELDS,
    MEETING_NOTE_DIGEST_SELECT_FIELDS,
    MEETING_DECISION_DIGEST_SELECT_FIELDS,
    SanitizeDigestEvidenceText,
    TasksPartyOpenDigestProvider,
    TasksPartyMeetingsDigestProvider,
    CreateTasksRecordDigestProviders,
    RegisterTasksRecordDigestProviders,
    LoadTasksRecordDigestProviders,
    type RecordDigestSourceKindLike,
    type RecordDigestTrustTierLike,
    type RecordDigestIdentityStatusLike,
    type RecordDigestLimitReasonLike,
    type RecordDigestEpochScopeKindLike,
    type RecordDigestBuildLimitsLike,
    type RecordDigestProfileInputLike,
    type RecordDigestTypeSourceLike,
    type RecordDigestTypeLike,
    type RecordDigestEvidenceItemLike,
    type RecordDigestDisambiguationCandidateLike,
    type RecordDigestRevocationDependencyLike,
    type RecordDigestSourceEstimateLike,
    type RecordDigestSourceValidationResultLike,
    type RecordDigestCollectionContextLike,
    type RecordDigestCollectionResultLike,
    type RecordDigestSourceProviderContract,
    type RecordDigestSourceProviderRegistryLike,
} from './custom/record-digest-providers.js';
export {
    BOOKING_HOOK_REGISTRY_GLOBAL_KEY,
    PENDING_BOOKING_HOOKS_GLOBAL_KEY,
    CORE_BOOKING_HANDLER_BASE_CLASS_NAME,
    BIZAPPS_TASKS_BOOKING_HANDLER_KEY,
    BIZAPPS_TASKS_BOOKING_HANDLER_PRIORITY,
    BaseSchedulingBookingCreatedHandlerAnchor,
    BizAppsTasksSchedulingBookingHandler,
    BizAppsTasksBookingCreatedBridge,
    CreateBizAppsTasksBookingCreatedBridge,
    DrainPendingBookingHooks,
    RegisterBizAppsTasksBookingCreatedBridge,
    type MeetingLocationTypeValue,
    type MeetingVisibilityValue,
    type MeetingAttendeeRoleValue,
    type SchedulingBookingInviteeLike,
    type SchedulingBookingLinkLike,
    type SchedulingBookingEventPayload,
    type SchedulingBookingReschedulePayload,
    type SchedulingBookingCancellationPayload,
    type CoreSchedulingBookingAttendeeLike,
    type CoreSchedulingBookingCreatedEventLike,
    type CoreSchedulingBookingRescheduledEventLike,
    type CoreSchedulingBookingCancelledEventLike,
    type BookingBridgeOutcome,
    type SchedulingBookingHookContract,
    type BookingHookRegistryLike,
} from './meetings/BizAppsTasksBookingCreatedBridge.js';
export {
    FOLLOW_UP_WRITER_REGISTRY_GLOBAL_KEY,
    PENDING_FOLLOW_UP_WRITERS_GLOBAL_KEY,
    BizAppsTasksMeetingFollowUpWriter,
    CreateBizAppsTasksMeetingFollowUpWriter,
    WriteSingleMeetFollowUpTaskOnServer,
    DrainPendingFollowUpWriters,
    RegisterBizAppsTasksMeetingFollowUpWriter,
    type TaskPriorityValue,
    type TaskVisibilityValue,
    type MeetingFollowUpItemInput,
    type MeetingFollowUpWriteRequest,
    type MeetingFollowUpItemOutcome,
    type MeetingFollowUpWriteResult,
    type MeetingFollowUpWriterContract,
    type FollowUpWriterRegistryLike,
} from './meetings/BizAppsTasksMeetingFollowUpWriter.js';
export {
    BIZAPPS_TASKS_ACTIVITY_SOURCE_SYSTEM,
    BuildMeetingTimelineProjectionPayload,
    ProjectTasksMeetingToActivityTimeline,
    type MeetingTimelineParticipantPayload,
    type MeetingTimelineAdditionalLinkPayload,
    type TasksMeetingTimelineProjectionPayload,
    type MeetingActivityProjectionOutcome,
    type ExternalMeetingTimelineProjector,
    type ProjectTasksMeetingToActivityOptions,
} from './meetings/meeting-activity-projection.js';
