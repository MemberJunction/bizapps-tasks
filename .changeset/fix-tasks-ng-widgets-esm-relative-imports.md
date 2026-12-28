---
"@mj-biz-apps/tasks-ng-widgets": patch
---

Add explicit `.js` extensions to all relative imports and exports in `@mj-biz-apps/tasks-ng-widgets` so the package's own relative import graph resolves under Node ESM, and verify emitted `dist/` output during package builds.

Note: full unstubbed native Node ESM loading of `dist/public-api.js` is still blocked upstream by extensionless relative imports in `@memberjunction/ng-ui-components` and `@memberjunction/ng-markdown` (tracked in https://github.com/MemberJunction/MJ/issues/8392). In addition, `@mj-biz-apps/tasks-ng` (`packages/Angular`) is also `"type": "module"` and still emits extensionless relative imports in its internal `dist/` modules (tracked in https://github.com/MemberJunction/bizapps-tasks/issues/316). Until those packages emit explicit `.js` extensions, Vitest consumers must continue inlining `@mj-biz-apps/tasks-ng-widgets` via `server.deps.inline`, and consumers arriving through `@mj-biz-apps/tasks-ng` (such as via `@mj-biz-apps/orders-ng`) must inline `@mj-biz-apps/tasks-ng` as well.
