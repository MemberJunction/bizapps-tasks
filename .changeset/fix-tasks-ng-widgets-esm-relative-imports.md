---
"@mj-biz-apps/tasks-ng-widgets": patch
---

Add explicit `.js` extensions to all relative imports and exports in `@mj-biz-apps/tasks-ng-widgets` so the published `"type": "module"` package loads cleanly under Node ESM and Vitest, and verify emitted `dist/` output during package builds.
