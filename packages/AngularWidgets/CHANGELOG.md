# @mj-biz-apps/tasks-ng-widgets

## 7.2.0

### Minor Changes

- c8a526d: Scrub internal organization names, personal names, internal repository/issue references, and local machine paths from package comments, unit tests, settings metadata descriptions, scripts, and planning documentation.

### Patch Changes

- 79a5b55: Add explicit `.js` extensions to all relative imports and exports in `@mj-biz-apps/tasks-ng-widgets` so the package's own relative import graph resolves under Node ESM, and verify emitted `dist/` output during package builds.

  Note: full unstubbed native Node ESM loading of `dist/public-api.js` is still blocked upstream by extensionless relative imports in `@memberjunction/ng-ui-components` and `@memberjunction/ng-markdown` (tracked in https://github.com/MemberJunction/MJ/issues/8392). In addition, `@mj-biz-apps/tasks-ng` (`packages/Angular`) is also `"type": "module"` and still emits extensionless relative imports in its internal `dist/` modules (tracked in https://github.com/MemberJunction/bizapps-tasks/issues/316). Until those packages emit explicit `.js` extensions, Vitest consumers must continue inlining `@mj-biz-apps/tasks-ng-widgets` via `server.deps.inline`, and consumers arriving through `@mj-biz-apps/tasks-ng` (such as via `@mj-biz-apps/orders-ng`) must inline `@mj-biz-apps/tasks-ng` as well.

- 4c24a58: Replace undefined `--mj-*` CSS custom properties (`--mj-text-md` -> `--mj-text-base` in `WIDGET_STYLES`, and `--mj-brand-primary-subtle` -> `color-mix(in srgb, var(--mj-brand-primary, #0076b6) 8%, transparent)` in `MEETING_TOKENS_CSS`) and add `check:mj-tokens` token-gate enforcement against MemberJunction's design token allowlist.
- Updated dependencies [1fffb45]
- Updated dependencies [52c8289]
- Updated dependencies [145c152]
- Updated dependencies [a45e233]
- Updated dependencies [ef09eb7]
- Updated dependencies [c8a526d]
- Updated dependencies [ee0f8cd]
- Updated dependencies [dacd888]
- Updated dependencies [0b58e3e]
- Updated dependencies [0e25896]
- Updated dependencies [7a0a09d]
  - @mj-biz-apps/tasks-entities@7.2.0
  - @mj-biz-apps/tasks-core@7.2.0

## 7.1.0

### Patch Changes

- Updated dependencies [49e5498]
- Updated dependencies [2c5bfad]
- Updated dependencies [fd3e1f0]
- Updated dependencies [afa7ce7]
- Updated dependencies [18ece3a]
  - @mj-biz-apps/tasks-core@7.1.0
  - @mj-biz-apps/tasks-entities@7.1.0

## 7.0.0

### Major Changes

- 320d2c3: Breaking (6.x): Move meeting transcript storage, source drivers, and transcript parsing onto MJ Core (`MJ: Transcripts`, `MJ: Transcription Runs`, `MJ: Transcript Segments`, `@memberjunction/core-actions`), drop `Meeting.TranscriptFileID` and legacy Tasks-local transcript source/parser classes (`TranscriptSourceBase`, `ZoomTranscriptSource`, `AttachedFileTranscriptSource`, `transcript-parsing.ts`), and add the slim `MeetingTranscript` join table, `MeetingDecision` table, `Meeting` retry/notetaker columns, and `MeetingNote` private/shared scope and publish provenance. Existing non-null `Meeting.TranscriptFileID` attachments are preserved as `MeetingLink` rows (`Description = 'Migrated legacy transcript file attachment'`) pointing at `MJ: Files` and can be re-ingested into `MJ: Transcripts` via `Process Meeting Transcript` with `FileID`.
- 79a7cf6: Release v7.0.0 for MemberJunction 6.3 (`>=6.3.0-edge.4 <6.4.0`) and `@mj-biz-apps/common-*` `7.x` (`>=7.0.0 <8.0.0`), publishing directly from `next` through `main` and transitioning the 6.2 line (`lts/6.2`) to formal LTS. Includes `V202612180100__v7.0.x__Metadata_Sync` shipping all `next`-only metadata changes since `v1.16.0`.

### Minor Changes

- 3233fd7: Add additive nullable `ArtifactID` foreign keys (`[__mj].[Artifact]([ID])`) and filtered non-clustered indexes (`WHERE [ArtifactID] IS NOT NULL`) to `[__mj_BizAppsTasks].[WorkReport]` (Category A MJ Doc backing) and `[__mj_BizAppsTasks].[MeetingNote]` (Category B hybrid scratchpad + publishable MJ Doc) with deterministic split-bake PostgreSQL parity, batched `ArtifactDualReadResolver` dual-read resolution, idempotent `Tasks.PublishMeetingNoteAsMJDoc` server action, and Angular `<mj-artifact-viewer-panel>` integration with legacy `Body` fallback and `'Publish as MJ Doc'` / `'Live Scratchpad'` UX.
- 6c62e38: Replace app-local `VideoProvider` table and `VideoProviderBase`/`ZoomVideoProvider` with real upward foreign keys to MJ Core `MJ: Meeting Providers` (`Meeting.MeetingProviderID`, `MeetingSeries.MeetingProviderID`, `MeetingType.DefaultMeetingProviderID`) and delegate platform meeting provisioning/updates/cancellation to `@memberjunction/core-actions`'s `BaseMeetingProvider` (MJ PR #7139 Wave 8).

  Requires MJ Core `>= 6.3.0-edge.4` (shipping MJ PR #7241 `MeetingProvider.MeetingDriverClass` and `BaseMeetingProvider`). Package pins and `mj-app.json` `mjVersionRange` will be bumped to `6.3.0-edge.4` alongside `pnpm-lock.yaml` once MJ publishes `6.3.0-edge.4` to npm.

- 08404e2: Add `@RegisterClass`-registered `TaskUrgencyStripWidgetComponent` (five `UrgencyCounts` pills with typed `'filter'`/`'navigate'` intents), keyboard-first `TaskQuickAddWidgetComponent` (with `-webkit-app-region: no-drag` desktop safety, optional `CreateHandler`, and `TasksMyDayWidgetDataService` cache invalidation), and the unified `TASK_DASHBOARD_WIDGET_REGISTRY` + `LoadTasksDashboardWidgets()` discovery manifest covering all four BizApps Tasks dashboard widgets.
- 3d568d2: Add the L1/L2 dashboard widget contract (`TaskDashboardWidgetBase`, `TaskWidgetHostProps`, typed `recordOpenRequested` / `actionRequested` intents), the shared deduplicating and TTL-caching `TasksMyDayWidgetDataService` for `BizAppsTasks.GetMyDay`, and `@RegisterClass`-registered `TaskApprovalsWaitingWidgetComponent` and `TaskMyDayWidgetComponent`.
- 6397031: Register the compiled `BizAppsTasks.ApprovalsWaitingWidget`, `BizAppsTasks.MyDayWidget`, `BizAppsTasks.UrgencyStripWidget`, and `BizAppsTasks.QuickAddWidget` dashboard parts in `metadata/applications/.tasks-application.json` under `relatedEntities["MJ: Components"]` for central Part Gallery discovery and lazy loading.
- 1a522c3: Upgrade `TaskQuickAddWidgetComponent` (`<mj-card>`, `<mj-badge>`, `<mj-icon>`) and `TaskApprovalsWaitingWidgetComponent` (`<mj-card>`, `<mj-row>`, `<mj-badge>`) to compose `@memberjunction/ui-primitives-core/angular` primitives, remove redundant hand-rolled card shell CSS from `task-widget-contract.ts`, and add full 4-widget DOM and contract verification tests.
- 36a88c8: Add `@memberjunction/ui-primitives-core` dependency declarations (`^6.3.0-edge.2` peerDependency, `6.3.0-edge.2` devDependency) and upgrade `TaskUrgencyStripWidgetComponent` (`<mj-surface>`, `<mj-stat-tile>`, `<mj-badge>`) and `TaskMyDayWidgetComponent` (`<mj-card>`, `<mj-row>`, `<mj-badge>`) to compose standalone `@memberjunction/ui-primitives-core/angular` primitives while preserving all widget keys, compact surface modes, and upward intents.
- dc271fc: Standardize UI components, service copy, entity metadata, READMEs, and architectural guides on domain-neutral MemberJunction terminology (replacing third-party product and methodology branding with Board, Work Reports, and 2x HiDPI labels while preserving public TypeScript APIs and `--mj-*` CSS design tokens), repair broken documentation anchors, align accessibility citations to WCAG 2.1 AA (2.4.7 Focus Visible), and enforce ongoing compliance via automated CI verification guards (`check:trademarks`, `check:doc-anchors`, `test:scripts`).
- d3ed0e5: Wire `<mjt-wbs-tree>` (`TaskWbsTreeComponent`) and `<mjt-wbs-summary-strip>` into the standalone Tasks App (`TasksDashboardPageComponent` as the default `WBS` view mode alongside `List`, `Board`, and `Timeline`, and `MyTasksPageComponent` with a `List | WBS` view toggle), including `TasksEngineBase` + batched `RunViews` loading for tasks/assignees/dependencies, ancestor-preserving filtering across all active page filters, inline quick-add, status ring toggle, subtask creation, slide-over detail drawer wiring, and `<mjt-bulk-action-dock>` multi-select support.
- b133a82: Removes the unreleased, statement-free 1.15 Metadata_Sync placeholder (V202611231320). A database that already ran it keeps a history row for a file that no longer exists; Skyway still migrates it.

### Patch Changes

- c1c4cb0: Align `Tasks.PublishMeetingNoteAsMJDoc` action metadata (`MeetingNoteID` parameter `Type: "Both"`) and handler output echoing, add the dual-DBMS `artifact-convergence` integration suite and multi-domain SQL seed fixtures (`scripts/seed-artifact-convergence.sql`), document the Category A/B/C MJ Docs convergence rubric across packages, and enforce PostgreSQL split-bake provenance checks in CI.
- Updated dependencies [c1c4cb0]
- Updated dependencies [3233fd7]
- Updated dependencies [ddc7357]
- Updated dependencies [4df66bf]
- Updated dependencies [320d2c3]
- Updated dependencies [851a878]
- Updated dependencies [485f834]
- Updated dependencies [6c62e38]
- Updated dependencies [22da2f2]
- Updated dependencies [1675071]
- Updated dependencies [9763345]
- Updated dependencies [6a3c4b5]
- Updated dependencies [2894c07]
- Updated dependencies [570ba06]
- Updated dependencies [662b039]
- Updated dependencies [fb688b7]
- Updated dependencies [4b2679c]
- Updated dependencies [37a73b8]
- Updated dependencies [79a7cf6]
- Updated dependencies [b976cca]
- Updated dependencies [9ab19a3]
- Updated dependencies [09df0ec]
- Updated dependencies [96b578b]
- Updated dependencies [c4ac4c8]
- Updated dependencies [dc271fc]
- Updated dependencies [e5a73ce]
- Updated dependencies [eeb37b7]
- Updated dependencies [0df595b]
- Updated dependencies [b133a82]
  - @mj-biz-apps/tasks-core@7.0.0
  - @mj-biz-apps/tasks-entities@7.0.0
