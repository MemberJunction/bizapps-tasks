---
"@mj-biz-apps/tasks-entities-server": minor
"@mj-biz-apps/tasks-entities": minor
---

Enforce row-level write and delete authorization on `Tasks` and all task-scoped child entities (`TaskComments`, `TaskAssignments`, `TaskActivities`, `TaskTagLinks`, `TaskDependencies`, `TaskCheckIns`, `TaskRiskAssessments`, `TaskLinks`, `TaskDecisions`, `TaskAgentRuns`, `TaskTimers`, `TaskNotificationLogs`, `TaskTimeEntryLinks`, and `WorkReportItem.TaskID` references):

- Add shared `TaskAccessGuard` (`VerifyTasksReadable`, `CheckTaskChildAccess`, `RecordEntityDeleteRefusal`) and exact-identity composite task-graph scoping (`EnterTaskGraphScope`, `EnterTaskGraphChildScope`).
- Harden `TaskEntityServer` to verify task read access on update/delete and parent-task access on subtask creation or reparenting, failing closed when user context is absent or lookups fail.
- Add server entity subclasses for `TaskComment`, `TaskActivity`, `TaskTagLink`, `TaskDependency`, and `TaskNotificationLog`, and close update/delete/reparenting/spoofed-`OldValues` gaps on existing sibling server classes (`TaskAssignment`, `TaskCheckIn`, `TaskRiskAssessment`, `TaskLink`, `TaskDecision`, `TaskAgentRun`, `TaskTimer`, `TaskTimeEntryLink`, `WorkReportItem`).
- Add dual-dialect physical-column `Tasks: Writable Tasks` RLS filter and bind `CreateRLSFilterID`, `UpdateRLSFilterID`, `DeleteRLSFilterID` (and missing `ReadRLSFilterID`) across `Tasks` and task-scoped child entities in `metadata/entities/.ui-role-permissions.json`.
