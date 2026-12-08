---
"@mj-biz-apps/tasks-ng": patch
---

Persist filters, view modes, sort/grouping, and UI preferences via `UserInfoEngine` (`MJ: User Settings`) across My Work and all sibling Tasks, Meetings, and Work Reports tabs.

- Add `TasksUserPreferencesService` (with cold-load `EnsureReady` hydration guard, write protection before `UserInfoEngine` is loaded, multi-provider `[Provider]` propagation across all section resources/pages/sub-views, and `.catch(LogError)` on `FlushPendingSettings`) and strictly validated JSON schemas (`mj.tasks.*.prefs.v1`) for My Work, All Work, My Time, Approvals (`mj.tasks.approvalsPage.prefs.v1`, isolated from `ApprovalInboxComponent`'s `mj.tasks.approvalInbox.prefs.v1`), My Meetings, Meetings, Meeting Series, Chief of Staff Work Reports, Kanban, and Gantt (`highlightCriticalPath`).
- Enforce URL query parameter precedence on initial load and `OnQueryParamsChanged` without leaking temporary URL overrides into saved `UserInfoEngine` state, and cleanly revert to saved preferences when URL params clear on Back/Home navigation.
- Keep free-text search queries ephemeral and URL-scoped (`?search=`) rather than persisting across sessions, prune stale lookup IDs before initial KPI/view queries, and handle My Work horizon collapse clicks synchronously on `<summary>`.
