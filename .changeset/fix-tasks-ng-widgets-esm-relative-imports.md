---
"@mj-biz-apps/tasks-ng-widgets": patch
---

Add explicit `.js` extensions to all relative imports and exports in `@mj-biz-apps/tasks-ng-widgets` so the package's own relative import graph resolves under Node ESM, and verify emitted `dist/` output during package builds.

Note: full unstubbed native Node ESM loading of `dist/public-api.js` is still blocked upstream by extensionless relative imports in `@memberjunction/ng-ui-components` and `@memberjunction/ng-markdown` (tracked in https://github.com/MemberJunction/MJ/issues/8392). Until those upstream MemberJunction packages emit explicit `.js` extensions, Vitest consumers must continue inlining `@mj-biz-apps/tasks-ng-widgets` via `server.deps.inline`.
