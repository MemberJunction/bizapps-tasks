# BizApps Tasks — Regression Test Metadata (Layer 2)

Native MemberJunction `Computer Use` regression tests for Release Fortress Stage B Layer 2 (`bizapps-tasks`).
Each test reads deterministic record and identity IDs from `world-manifest.tasks.json` via `{{world.bizapps-tasks.records.*}}` and `{{world.bizapps-tasks.identities.*}}` templates.

## World Persistence (`noTeardown`)

- These tests depend on `IT-TASKS-0001` (`noTeardown: true`) keeping the canonical Layer 2 `task-world` records persisted prior to UI regression execution.

## Test Lifecycle & `CK_Test_Status`

- Test IDs follow the append-only format `REG-TASKS-NNNN` and are enforced by `npm run check:test-ids`.
- **Never delete, rename, or reuse** an existing test file or `primaryKey.ID`.
- To retire a regression test, retain the file and set `"Status": "Disabled"` (matching `CK_Test_Status`: `Pending | Active | Disabled`) with a non-empty `"Configuration.deprecatedReason"` (and optional `"Configuration.supersededBy"`).

## `PlaywrightTestDriver` Bridge

- Existing standalone Playwright verification scripts in `packages/Angular/playwright/` (`verify-s2-approval-inbox-and-gantt.mjs`, `verify-task-risk-assessment-form.mjs`) can be invoked as deterministic pre-checks or bridged into MJ's `PlaywrightTestDriver` alongside the `Computer Use` `oracles` defined here.
