# BizApps Tasks — Regression Test Metadata (Layer 2)

Native MemberJunction `Computer Use` regression tests for Release Fortress Stage B Layer 2 (`mj-bizapps-tasks`).
Each test reads deterministic record IDs and fields from `world-manifest.tasks.json` using MemberJunction's `ResolveWorldVariables` grammar (`{{world.records.mj-bizapps-tasks.<bucket>.<slug>}}` for `Id`, `{{world.records.mj-bizapps-tasks.<bucket>.<slug>.KeyFields.<field>}}` for key fields, `{{world.identities.<key>}}` for `MJ: Users` `UserId` values, `{{world.layer.<field>}}`, `{{world.schemaVersion}}`, and `{{world.generatedAt}}`). Note that `MJ_BizApps_Common: People` live under `Records` (not `Identities`).

## World Persistence (`noTeardown`) & Variable Substitution

- These tests depend on `IT-TASKS-0001` (`noTeardown: true`) keeping the canonical Layer 2 `task-world` records persisted prior to UI regression execution.
- The Release Fortress runner must substitute `{{world.*}}` placeholders (from `world-manifest.tasks.json`) via `ResolveWorldVariables` and provide `baseUrl` (via suite/test variables or `MJ_TEST_VAR_baseUrl`) before invoking `ComputerUseTestDriver`, which fails fast on unresolved `{{...}}` placeholders in `InputDefinition.goal` and `InputDefinition.startUrl`.
- Routes use real Explorer paths derived from `metadata/applications/.tasks-application.json` (`/app/Tasks/My%20Work`, `/app/Tasks/All%20Work`, `/app/Tasks/Approvals`, `/app/Tasks/Templates`) and `buildTaskDeepLink` (`/resource/record/MJ_BizApps_Tasks%3A%20Tasks/:id`).

## Regression User Provisioning (`cu-reg-tasks-*@regression.test`)

- Each `REG-TASKS-NNNN.json` test authenticates via the `X-MJ-Dev-User` dev-auth header using a dedicated regression user identity:
  - `REG-TASKS-0001`: `cu-reg-tasks-0001@regression.test`
  - `REG-TASKS-0002`: `cu-reg-tasks-0002@regression.test`
  - `REG-TASKS-0003`: `cu-reg-tasks-0003@regression.test`
- These `MJ: Users` accounts are **not** seeded by `IT-TASKS-0001` or `metadata/security-roles/` and are distinct from canonical `MJ_BizApps_Common: People` records (`*@task-world.test`).
- Before running `ComputerUseTestDriver` in Release Fortress CI (or locally with dev-user auth enabled), the runner/harness must provision each `cu-reg-tasks-*@regression.test` account in `MJ: Users` with:
  - `Type = 'User'` and `IsActive = true`
  - Role `UI` (and access to the `Tasks` application) so all Explorer nav tabs load cleanly
  - Appropriate scoped role grants (`Tasks Organization Manager`, `Tasks Organization Viewer`, or `Tasks Assignee` from `metadata/security-roles/.security-roles.json`) when running against RLS-enforced data where canonical tasks/approvals are expected to be visible.
- Never hardcode passwords or API keys in test metadata; `X-MJ-Dev-User` is strictly for local/ephemeral CI dev-auth environments.

## Test Lifecycle & `CK_Test_Status`

- Test IDs follow the append-only format `REG-TASKS-NNNN` and are enforced by `npm run check:test-ids`.
- **Never delete, rename, or reuse** an existing test file or `primaryKey.ID`.
- To retire a regression test, retain the file and set `"Status": "Disabled"` (matching `CK_Test_Status`: `Pending | Active | Disabled`) with a non-empty `"Configuration.deprecatedReason"` (and optional `"Configuration.supersededBy"`).

## `PlaywrightTestDriver` Bridge

- Existing standalone Playwright verification scripts in `packages/Angular/playwright/` (`verify-s2-approval-inbox-and-gantt.mjs`, `verify-task-risk-assessment-form.mjs`) can be invoked as deterministic pre-checks or bridged into MJ's `PlaywrightTestDriver` alongside the `Computer Use` `oracles` defined here.
