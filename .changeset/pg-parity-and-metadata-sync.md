---
"@mj-biz-apps/tasks-entities": minor
---

Add missing PostgreSQL 17 migration counterparts for `V202611201500__v1.15.x__Time_Tracking_And_Timesheets` and `V202611201600__v1.15.x__Organization_Scoping`, fix PostgreSQL 17 compatibility issues in unreleased `V202611201400__v1.15.x__TaskType_ExtensionEntity_And_WorkReports.pg.sql` (inline TVFs, boolean literals, `__mj_UpdatedAt` triggers, and MJ 6.2-safe `EntityFieldValue.Source` guards), and add `V202612101500__v1.16.x__Metadata_Sync` (SQL Server + PostgreSQL) shipping all unshipped `lts/6.2` metadata changes since `v1.15.0`.
