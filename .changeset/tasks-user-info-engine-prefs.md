---
"@mj-biz-apps/tasks-ng": patch
---

Persist filters, view modes, sort/grouping, and UI preferences via `UserInfoEngine` (`MJ: User Settings`) across My Work and all sibling Tasks, Meetings, and Work Reports tabs.

- Add `TasksUserPreferencesService` and strictly validated, versioned JSON schemas (`mj.tasks.*.prefs.v1`) for My Work, All Work, My Time, Approvals, Templates, My Meetings, Meetings, Meeting Series, and Chief of Staff Work Reports, plus `highlightCriticalPath` in `mj.tasks.gantt.v1`.
- Enforce URL query parameter precedence on initial load and `OnQueryParamsChanged` across all section resources so deep links and Home pins override saved defaults without clobbering stored preferences.
- Debounce interactive saves with `SetSettingDebounced` and flush pending writes in `ngOnDestroy` (`FlushPendingSettings`) with zero `localStorage` or `sessionStorage` usage.
