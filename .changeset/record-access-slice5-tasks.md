---
"@mj-biz-apps/tasks-entities-server": minor
"@mj-biz-apps/tasks-entities": minor
"@mj-biz-apps/tasks-actions": minor
"@mj-biz-apps/tasks-server": minor
---

Adopt the MJ Core Record Access & Hierarchy RLS Framework (Slice 5B):

- Replace monolithic `vwPersonReportingChain` RLS SQL walls in `.row-level-security-filters.json` and `.work-report-rls-filters.json` with compact, dual-dialect `Native / Native` `RecordAccessGrant` + `vwUserEffectivePrincipals` + `RecordHierarchyClosure` predicates (including template-generated polymorphic `MeetingLink` filters supporting `Deals`, `Tasks`, and all `RecordGrant`/`Catalog` entities uniformly).
- Add declarative `MJ: Entity Access Policies` metadata (`metadata/entity-access-policies/.tasks-entity-access-policies.json`) and enable `MaintainClosure` (`Containment`) with `ClosureInheritanceCondition` (`Visibility <> 'Private'`) on `Task.ParentID` so `Private` subtasks suppress `Depth > 0` ancestor edges and stay hidden from parent team peers.
- Ship dual-DB migration (`V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill`) adding persisted/generated `RecordUUID` / `ScopeRecordUUID` columns and covering indexes on `TaskLink`, `MeetingLink`, `TimesheetLink`, `TaskTimeEntryLink`, `TimeApprover`, and `TimesheetSchedule`, dual-DB closure/projection triggers, and atomic single-transaction backfill-before-flip (`RecordAccessModel = 'RecordGrant'`, `HasContainmentClosure = 1` on `Tasks`).
- Retire `MeetingArtifactPermissionDelegate` cleanly now that `MJ: Artifacts` resolves `DelegateEntityID = Meetings` natively via `__mj.RecordAccessGrant`.
