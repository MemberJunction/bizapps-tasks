---
"@mj-biz-apps/tasks-entities": minor
---

Fix two upgrade and metadata sync bugs in BizApps Tasks:

1. **Migration FK cleanup (`V202612051000__v1.18.x__Replace_VideoProvider_With_Core_MeetingProvider`):** Clean up `UserApplicationEntity` (preventing `FK_UserApplicationEntity_Entity` on upgraded databases) and other dependent `Entity` metadata/user child tables (`EntityIndexField`, `EntityIndex`, `EntityUniqueKey`, `EntityField.RelatedEntityID`, `UserFavorite`, `UserRecordLog`, `AuditLog`, `VersionLabelItem`, `RecordChange.RestoredFromID`, `UserViewRunDetail`, `UserViewRun`, `UserViewCategory`) in both SQL Server and PostgreSQL migrations before deleting the dropped `VideoProvider` entity row.
2. **Entity metadata reconciliation (`MJ_BizApps_Tasks: Tasks`):** Consolidate the conflicting `Configuration` JSON definitions from `metadata/entities/.entities.json` and `metadata/entities/.display-names.json` into a single canonical definition in `.entities.json` (preserving both `UI.Form` and `Comments` settings) so `mj sync push` validates cleanly with zero lost settings.
