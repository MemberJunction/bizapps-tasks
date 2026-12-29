/**
 * Canonical MemberJunction entity names for every entity owned by `@mj-biz-apps/tasks-entities`
 * (`__mj_BizAppsTasks` schema).
 *
 * Keys use the singular PascalCase entity stem matching each generated subclass
 * (`mjBizAppsTasks<Key>Entity`). Use these constants instead of hard-coding
 * `'MJ_BizApps_Tasks: ...'` string literals so downstream consumers and internal
 * packages share a single, compile-time-checked source of truth.
 */
export const TASK_ENTITY_NAMES = {
    Meeting: 'MJ_BizApps_Tasks: Meetings',
    MeetingAgendaItem: 'MJ_BizApps_Tasks: Meeting Agenda Items',
    MeetingAgendaItemType: 'MJ_BizApps_Tasks: Meeting Agenda Item Types',
    MeetingAttendee: 'MJ_BizApps_Tasks: Meeting Attendees',
    MeetingDecision: 'MJ_BizApps_Tasks: Meeting Decisions',
    MeetingLink: 'MJ_BizApps_Tasks: Meeting Links',
    MeetingNote: 'MJ_BizApps_Tasks: Meeting Notes',
    MeetingSeries: 'MJ_BizApps_Tasks: Meeting Series',
    MeetingSeriesAttendee: 'MJ_BizApps_Tasks: Meeting Series Attendees',
    MeetingTranscript: 'MJ_BizApps_Tasks: Meeting Transcripts',
    MeetingType: 'MJ_BizApps_Tasks: Meeting Types',
    Task: 'MJ_BizApps_Tasks: Tasks',
    TaskActivity: 'MJ_BizApps_Tasks: Task Activities',
    TaskAgentRun: 'MJ_BizApps_Tasks: Task Agent Runs',
    TaskAssignment: 'MJ_BizApps_Tasks: Task Assignments',
    TaskCategory: 'MJ_BizApps_Tasks: Task Categories',
    TaskCheckIn: 'MJ_BizApps_Tasks: Task Check Ins',
    TaskComment: 'MJ_BizApps_Tasks: Task Comments',
    TaskDecision: 'MJ_BizApps_Tasks: Task Decisions',
    TaskDecisionOutcome: 'MJ_BizApps_Tasks: Task Decision Outcomes',
    TaskDependency: 'MJ_BizApps_Tasks: Task Dependencies',
    TaskLink: 'MJ_BizApps_Tasks: Task Links',
    TaskNotificationConfig: 'MJ_BizApps_Tasks: Task Notification Configs',
    TaskNotificationLog: 'MJ_BizApps_Tasks: Task Notification Logs',
    TaskRiskAssessment: 'MJ_BizApps_Tasks: Task Risk Assessments',
    TaskRole: 'MJ_BizApps_Tasks: Task Roles',
    TaskTag: 'MJ_BizApps_Tasks: Task Tags',
    TaskTagLink: 'MJ_BizApps_Tasks: Task Tag Links',
    TaskTemplate: 'MJ_BizApps_Tasks: Task Templates',
    TaskTemplateItem: 'MJ_BizApps_Tasks: Task Template Items',
    TaskTemplateItemDependency: 'MJ_BizApps_Tasks: Task Template Item Dependencies',
    TaskTemplateItemRole: 'MJ_BizApps_Tasks: Task Template Item Roles',
    TaskTimeEntry: 'MJ_BizApps_Tasks: Task Time Entries',
    TaskTimeEntryLink: 'MJ_BizApps_Tasks: Task Time Entry Links',
    TaskTimer: 'MJ_BizApps_Tasks: Task Timers',
    TaskType: 'MJ_BizApps_Tasks: Task Types',
    TaskTypeStatus: 'MJ_BizApps_Tasks: Task Type Status',
    TimeApprover: 'MJ_BizApps_Tasks: Time Approvers',
    Timesheet: 'MJ_BizApps_Tasks: Timesheets',
    TimesheetApproval: 'MJ_BizApps_Tasks: Timesheet Approvals',
    TimesheetLink: 'MJ_BizApps_Tasks: Timesheet Links',
    TimesheetSchedule: 'MJ_BizApps_Tasks: Timesheet Schedules',
    WorkReport: 'MJ_BizApps_Tasks: Work Reports',
    WorkReportItem: 'MJ_BizApps_Tasks: Work Report Items',
} as const;

/** Union of all keys on {@link TASK_ENTITY_NAMES}. */
export type TaskEntityKey = keyof typeof TASK_ENTITY_NAMES;

/** Union of all canonical `MJ_BizApps_Tasks: *` entity name string literals. */
export type TaskEntityName = (typeof TASK_ENTITY_NAMES)[TaskEntityKey];
