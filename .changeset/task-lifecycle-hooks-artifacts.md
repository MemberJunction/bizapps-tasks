---
"@mj-biz-apps/tasks-core": patch
"@mj-biz-apps/tasks-entities-server": patch
---

Harden Task Type lifecycle automation hooks (`OnCreate`, `OnComplete`, and status transitions) with `TaskLifecycleHookEngine` and native `MJ: Artifacts` linking:

- Enforce strict transition guards so `OnComplete` (and `OnCancel`/`OnReject`) never re-fire on subsequent edits to already-completed tasks.
- Add `AsyncLocalStorage`-backed cycle/recursion protection bounded by `TasksLimits.RunawayGuards.MaxLifecycleHookDepth`, plus deterministic in-flight idempotency deduplication.
- Enforce explicit `ContextUser`, case-insensitive UUID action lookup (`UUIDsEqual`), and FLS field projection (`ProjectEntityValuesForUser`) before constructing hook payloads.
- Record non-blocking diagnostic `TaskActivity` audit entries on hook failure (with opt-in `Strict` fail mode via `TaskLifecycleHookError`).
- Automatically capture and idempotently link generated `MJ: Artifacts` returned in hook action output parameters (`ArtifactID`, `ArtifactIDs`, `LinkedArtifacts`) via `MJ_BizApps_Tasks: Task Links`, and export reusable `LinkArtifactsToTask` / `GetTaskLinkedArtifacts` helpers.
