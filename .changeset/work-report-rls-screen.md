---
"@mj-biz-apps/tasks-entities-server": minor
---

The three `UI: Work Report…` row filters (`metadata/row-level-security-filters/.work-report-rls-filters.json`) write their administrator test as `(SELECT COUNT(*) …) > 0` instead of `EXISTS (…)`, which MJ's save-time row-filter screen refuses, so a `mj sync push` of them no longer rolls back. Same rows: a read-only comparison over every user in the local database gives identical results. A new test runs the screen on every row filter this app ships.
