# BizApps Tasks — Integration Test Metadata (Layer 2)

Native MemberJunction Testing Framework metadata for Release Fortress Stage B Layer 2 (`mj-bizapps-tasks`).
Push optionally via `mj sync push` when running integration suites against a live database.

## World Persistence (`noTeardown`)

- `IT-TASKS-0001` sets `Configuration.noTeardown: true` so the canonical `task-world` records seeded with deterministic hardcoded RFC-4122 UUIDs remain persisted for downstream checks (`IT-TASKS-0002`, `IT-TASKS-0003`), UI regression tests (`REG-TASKS-*`), and Layer 3 apps.
- `IT-TASKS-0001` passes manifest paths through `Configuration.checks[0].config` (`worldManifestOut`, `worldManifestCommonPath`, `worldManifestCorePath`), which `IntegrationTestDriver` exposes as `ctx.Config`. Environment variables (`WORLD_MANIFEST_OUT` / `TASK_WORLD_MANIFEST_PATH`, `WORLD_MANIFEST_CORE_PATH`, `WORLD_MANIFEST_COMMON_PATH`) override the selector config when set. `task-world.TW1` validates all live IDs against `canonical-ids.ts`, emits `world-manifest.tasks.json`, and fails if emission is requested without writing a non-empty file.

## Test Lifecycle & `CK_Test_Status`

- Test IDs follow the append-only format `IT-TASKS-NNNN` and are enforced by `npm run check:test-ids`.
- **Never delete, rename, or reuse** an existing test file or `primaryKey.ID`.
- To retire a test, keep the record and set `"Status": "Disabled"` (matching `CK_Test_Status`: `Pending | Active | Disabled`) with a non-empty `"Configuration.deprecatedReason"` (and optional `"Configuration.supersededBy"`).

## Transport & `PlaywrightTestDriver` Bridge

- All integration tests declare `"transport": "server"` to match the default direct-DB dispatcher in `test-harnesses/integration.mjs`. Over GraphQL (`IT_TRANSPORT=graphql` or `--graphql`), the same registered bundles execute against MJAPI.
- Visual/UI verification scripts under `packages/Angular/playwright/` (`verify-s2-approval-inbox-and-gantt.mjs`, `verify-task-risk-assessment-form.mjs`) bridge to the `PlaywrightTestDriver` / `Computer Use` regression suite in `../regression-test/`.

## Security Coverage Note (`IT-TASKS-0003`)

- `IT-TASKS-0003`'s `Configuration.securityChecks` array is a **declarative descriptor not yet executed by `IntegrationTestDriver`**.
- Actual executed RLS verification runs in `IT-TASKS-0002` via the `task-scoped-roles` check bundle (covering `Tasks Assignee`, `Tasks Organization Viewer`, `Tasks Organization Manager`, hidden co-assignee masking via `BizAppsTasks.GetTaskAssignees`, and cross-org isolation).
