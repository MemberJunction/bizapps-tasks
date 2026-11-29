# One-Contract Wave S4: Tasks Urgency Strip & My Day UI Primitives (`@mj-biz-apps/tasks-ng-widgets`)

- **Epic**: `24E194BC` (`One-Contract Wave S4: Upgrade BizApps to MJ UI Primitives`)
- **Slice 1**: `9CBE48FA-98CB-46FA-B288-2FD50E92526C` (`S4-Tasks-Urgency-And-MyDay-Primitives`, Plan `D11B48FD-30B9-41EB-9B03-3F494D2F49F4`)
- **Package**: `@mj-biz-apps/tasks-ng-widgets` (`packages/AngularWidgets`)

## 1. Overview & Architecture

Slice 1 integrates `@memberjunction/ui-primitives-core/angular` into `@mj-biz-apps/tasks-ng-widgets` and upgrades the first two dashboard widgets to compose shared MemberJunction UI primitives while preserving all existing widget keys, compact surface modes, and upward intents:

- **Package Dependency Model (`packages/AngularWidgets/package.json`)**: Adds `"@memberjunction/ui-primitives-core": "^6.3.0-edge.2"` to `peerDependencies` and `"@memberjunction/ui-primitives-core": "6.3.0-edge.2"` to `devDependencies` without modifying `pnpm-lock.yaml` or re-exporting primitives from `@mj-biz-apps/tasks-ng-widgets`.
- **`TaskUrgencyStripWidgetComponent` (`BizAppsTasks.UrgencyStripWidget`)**: Composes `<mj-surface>` (`[mjSurfaceHeader]` / `[mjSurfaceBody]`), `<mj-stat-tile>`, and `<mj-badge>` imported directly from `@memberjunction/ui-primitives-core/angular`. Preserves `TASK_URGENCY_STRIP_WIDGET_KEY`, compact `xs` / `tray` / `desktop-widget` modes, `'filter'` / `'navigate'` `actionRequested` intents, `filterChanged`, and Ctrl/Cmd modifier navigation.
- **`TaskMyDayWidgetComponent` (`BizAppsTasks.MyDayWidget`)**: Composes `<mj-card>` (`[mjCardHeader]` / `[mjCardBody]`), `<mj-row>` (`[mjRowLeading]` / `[mjRowContent]` / `[mjRowTrailing]`), and `<mj-badge>` imported directly from `@memberjunction/ui-primitives-core/angular`. Keeps `<mj-row>` non-interactive (`[Interactive]="false"`) so nested title/open action buttons satisfy WCAG 4.1.2 without console errors, while preserving `TASK_MY_DAY_WIDGET_KEY`, bucket collapse/counts, compact tray mode, `recordOpenRequested`, and `actionRequested`.

## 2. Verification

- `pnpm --filter @mj-biz-apps/tasks-ng-widgets build` (`ngc`)
- `pnpm --filter @mj-biz-apps/tasks-ng-widgets test` (10 test suites including `task-urgency-strip-widget.test.ts` and `task-my-day-widget.test.ts` rendering real Angular DOM trees via `TestBed` + `JSDOM`)
- `npm run check:standards`, `npm run check:trademarks`, `npm run check:doc-anchors`, `npm run test:scripts`
