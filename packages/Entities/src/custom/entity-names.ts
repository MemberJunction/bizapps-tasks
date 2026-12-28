/**
 * Canonical entity-name constants for all BizApps Tasks entities (`__mj_BizAppsTasks` schema).
 *
 * Consumers (both internal packages and downstream Open Apps such as `bizapps-contracts`)
 * should import `TASK_ENTITY_NAMES` instead of hard-coding entity-name string literals.
 */
export const TASK_ENTITY_NAMES = {
    MEETING_AGENDA_ITEM_TYPES: 'MJ_BizApps_Tasks: Meeting Agenda Item Types',
    MEETING_AGENDA_ITEMS: 'MJ_BizApps_Tasks: Meeting Agenda Items',
    MEETING_ATTENDEES: 'MJ_BizApps_Tasks: Meeting Attendees',
    MEETING_DECISIONS: 'MJ_BizApps_Tasks: Meeting Decisions',
    MEETING_LINKS: 'MJ_BizApps_Tasks: Meeting Links',
    MEETING_NOTES: 'MJ_BizApps_Tasks: Meeting Notes',
    MEETING_SERIES: 'MJ_BizApps_Tasks: Meeting Series',
    MEETING_SERIES_ATTENDEES: 'MJ_BizApps_Tasks: Meeting Series Attendees',
    MEETING_TRANSCRIPTS: 'MJ_BizApps_Tasks: Meeting Transcripts',
    MEETING_TYPES: 'MJ_BizApps_Tasks: Meeting Types',
    MEETINGS: 'MJ_BizApps_Tasks: Meetings',
    TASK_ACTIVITIES: 'MJ_BizApps_Tasks: Task Activities',
    TASK_AGENT_RUNS: 'MJ_BizApps_Tasks: Task Agent Runs',
    TASK_ASSIGNMENTS: 'MJ_BizApps_Tasks: Task Assignments',
    TASK_CATEGORIES: 'MJ_BizApps_Tasks: Task Categories',
    TASK_CHECK_INS: 'MJ_BizApps_Tasks: Task Check Ins',
    TASK_COMMENTS: 'MJ_BizApps_Tasks: Task Comments',
    TASK_DECISION_OUTCOMES: 'MJ_BizApps_Tasks: Task Decision Outcomes',
    TASK_DECISIONS: 'MJ_BizApps_Tasks: Task Decisions',
    TASK_DEPENDENCIES: 'MJ_BizApps_Tasks: Task Dependencies',
    TASK_LINKS: 'MJ_BizApps_Tasks: Task Links',
    TASK_NOTIFICATION_CONFIGS: 'MJ_BizApps_Tasks: Task Notification Configs',
    TASK_NOTIFICATION_LOGS: 'MJ_BizApps_Tasks: Task Notification Logs',
    TASK_RISK_ASSESSMENTS: 'MJ_BizApps_Tasks: Task Risk Assessments',
    TASK_ROLES: 'MJ_BizApps_Tasks: Task Roles',
    TASK_TAG_LINKS: 'MJ_BizApps_Tasks: Task Tag Links',
    TASK_TAGS: 'MJ_BizApps_Tasks: Task Tags',
    TASK_TEMPLATE_ITEM_DEPENDENCIES: 'MJ_BizApps_Tasks: Task Template Item Dependencies',
    TASK_TEMPLATE_ITEM_ROLES: 'MJ_BizApps_Tasks: Task Template Item Roles',
    TASK_TEMPLATE_ITEMS: 'MJ_BizApps_Tasks: Task Template Items',
    TASK_TEMPLATES: 'MJ_BizApps_Tasks: Task Templates',
    TASK_TIME_ENTRIES: 'MJ_BizApps_Tasks: Task Time Entries',
    TASK_TIME_ENTRY_LINKS: 'MJ_BizApps_Tasks: Task Time Entry Links',
    TASK_TIMERS: 'MJ_BizApps_Tasks: Task Timers',
    TASK_TYPE_STATUS: 'MJ_BizApps_Tasks: Task Type Status',
    TASK_TYPES: 'MJ_BizApps_Tasks: Task Types',
    TASKS: 'MJ_BizApps_Tasks: Tasks',
    TIME_APPROVERS: 'MJ_BizApps_Tasks: Time Approvers',
    TIMESHEET_APPROVALS: 'MJ_BizApps_Tasks: Timesheet Approvals',
    TIMESHEET_LINKS: 'MJ_BizApps_Tasks: Timesheet Links',
    TIMESHEET_SCHEDULES: 'MJ_BizApps_Tasks: Timesheet Schedules',
    TIMESHEETS: 'MJ_BizApps_Tasks: Timesheets',
    WORK_REPORT_ITEMS: 'MJ_BizApps_Tasks: Work Report Items',
    WORK_REPORTS: 'MJ_BizApps_Tasks: Work Reports',
} as const;

export type TaskEntityName = (typeof TASK_ENTITY_NAMES)[keyof typeof TASK_ENTITY_NAMES];
