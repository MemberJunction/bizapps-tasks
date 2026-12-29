# One-Contract Wave S4: Tasks Home Widgets UI Primitives (`@mj-biz-apps/tasks-ng-widgets`)

- **Epic**: `24E194BC` (`One-Contract Wave S4: Upgrade BizApps to MJ UI Primitives`)
- **Slice 1**: `9CBE48FA-98CB-46FA-B288-2FD50E92526C` (`S4-Tasks-Urgency-And-MyDay-Primitives`, Plan `D11B48FD-30B9-41EB-9B03-3F494D2F49F4`)
- **Slice 2**: `7CE60DE4-5018-4623-A142-404C67909FE0` (`S4-Tasks-QuickAdd-And-Approvals-Primitives`, Plan `F3ECE69F-1121-436F-8CA9-F73CDA430A88`)
- **Package**: `@mj-biz-apps/tasks-ng-widgets` (`packages/AngularWidgets`)

## 1. Overview & Architecture

Slices 1 and 2 integrate `@memberjunction/ui-primitives-core/angular` across all four `@mj-biz-apps/tasks-ng-widgets` dashboard widgets while preserving all existing widget keys, compact surface modes, and upward intents:

- **Package Dependency Model (`packages/AngularWidgets/package.json`)**: Declares `"@memberjunction/ui-primitives-core": "^6.3.0-edge.2"` in `peerDependencies` and `"@memberjunction/ui-primitives-core": "6.3.0-edge.2"` in `devDependencies` without modifying `pnpm-lock.yaml` or re-exporting primitives from `@mj-biz-apps/tasks-ng-widgets`.
- **`TaskUrgencyStripWidgetComponent` (`BizAppsTasks.UrgencyStripWidget`)**: Composes `<mj-surface>` (`[mjSurfaceHeader]` / `[mjSurfaceBody]`), `<mj-stat-tile>`, and `<mj-badge>` imported directly from `@memberjunction/ui-primitives-core/angular`. Preserves `TASK_URGENCY_STRIP_WIDGET_KEY`, compact `xs` / `tray` / `desktop-widget` modes, `'filter'` / `'navigate'` `actionRequested` intents, `filterChanged`, and Ctrl/Cmd modifier navigation.
- **`TaskMyDayWidgetComponent` (`BizAppsTasks.MyDayWidget`)**: Composes `<mj-card>` (`[mjCardHeader]` / `[mjCardBody]`), `<mj-row>` (`[mjRowLeading]` / `[mjRowContent]` / `[mjRowTrailing]`), and `<mj-badge>` imported directly from `@memberjunction/ui-primitives-core/angular`. Keeps `<mj-row>` non-interactive (`[Interactive]="false"`) so nested title/open action buttons satisfy WCAG 4.1.2 without console errors, while preserving `TASK_MY_DAY_WIDGET_KEY`, bucket collapse/counts, compact tray mode, `recordOpenRequested`, and `actionRequested`.
- **`TaskQuickAddWidgetComponent` (`BizAppsTasks.QuickAddWidget`)**: Composes `<mj-card>` (`[mjCardHeader]` / `[mjCardBody]`), `<mj-badge>`, and `<mj-icon>` imported directly from `@memberjunction/ui-primitives-core/angular` with `-webkit-app-region: no-drag` safety, priority badges, validation/error/success vector icons, compact density adaptation, `TASK_QUICK_ADD_WIDGET_KEY`, and `quickAddSubmitted` / `actionRequested` intents.
- **`TaskApprovalsWaitingWidgetComponent` (`BizAppsTasks.ApprovalsWaitingWidget`)**: Composes `<mj-card>` (`[mjCardHeader]` / `[mjCardBody]`), `<mj-row>` (`[mjRowLeading]` / `[mjRowContent]` / `[mjRowTrailing]`, `[Interactive]="false"`), and `<mj-badge>` imported directly from `@memberjunction/ui-primitives-core/angular` while preserving `TASK_APPROVALS_WAITING_WIDGET_KEY`, requester/due metadata, `ReadOnly`, compact mode, and `approve` / `reject` / `open` / `recordOpenRequested` intents.
- **CSS Contract Cleanup (`task-widget-contract.ts`)**: Removes redundant hand-rolled `.mjt-dw-shell` / `.mjt-dw-shell.is-compact` card shell CSS from `TASK_DASHBOARD_WIDGET_BASE_CSS` and exports `GetTaskPriorityBadgeTone` alongside `GetTaskPriorityPillClass` so `@layer primitives` token styling applies cleanly without unlayered overrides.

## 2. Verification

- `pnpm --filter @mj-biz-apps/tasks-ng-widgets build` (`ngc`)
- `pnpm --filter @mj-biz-apps/tasks-ng-widgets test` (13 test suites including `task-urgency-strip-widget.test.ts`, `task-my-day-widget.test.ts`, `task-quick-add-widget.test.ts`, `task-approvals-waiting-widget.test.ts`, and `task-widgets-primitives-contract.test.ts` rendering real Angular DOM trees via `TestBed` + `JSDOM`)
- `npm run check:standards`, `npm run check:trademarks`, `npm run check:doc-anchors`, `npm run test:scripts`
