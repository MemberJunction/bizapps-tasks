# One-Contract Wave S6.1: Read-Only Task & Meeting Form Panels UI Primitives (`@mj-biz-apps/tasks-ng`)

- **Epic**: `4DE36D0A` (`One-Contract Wave S6.1: Migrate bizapps-tasks form panels to ui-primitives-core`)
- **Slice 1**: `2F1C1268-2AF8-41F8-B860-B5DA59DB8C02` (`Slice 1: Migrate read-only Task & Meeting overview/header panels to ui-primitives-core`, Plan `8A110391-8BA3-4037-8BA8-1E503E1DBF28`)
- **Package**: `@mj-biz-apps/tasks-ng` (`packages/Angular`)

## 1. Triage & Primitive Composition

Every candidate panel under `packages/Angular/src/lib/form-panels/` was triaged for interactive controls, grids, trees, timers, and mutation handlers:

- **Migrated (4 panels)**:
  - `TaskHeaderPanel` (`task-header.panel.ts` / `task-header.panel.html`): `<mj-surface Level="bare" [Frameless]="true" Padding="none">` + `<mj-card>` + `<mj-badge>` (status, priority, type; `TaskPriorityBadgeTone` preserves `Critical`/`High` -> `'warning'` parity) + `<mj-metric>` (Progress, Due Date, Estimated Effort, Actual Logged).
  - `TaskRiskAssessmentRisksPanel` (`task-risk-assessment.panel.ts`): `<mj-surface Level="bare" [Frameless]="true" Padding="none">` + `<mj-card>` + `<mj-badge>` (health/severity/evidence) + `<mj-stat-tile>` (4 KPI cards) + `<mj-row>` items; preserves `fa-solid fa-shield-halved` header icon and `--mj-brand-primary` color (no Wave-1 `mj-icon` shield glyph exists).
  - `WorkReportArtifactPanel` (`work-report-artifact.panel.ts`): `<mj-surface Level="bare" [Frameless]="true" Padding="none">` + `<mj-card>` + `<mj-badge>` (MJ Doc version / Legacy Body) + `<mj-row>` + `<mj-icon Name="info">` (fallback notice); preserves `fa-solid fa-file-lines` header icon (no Wave-1 `mj-icon` document glyph exists).
  - `SeriesOccurrencesPanel` (`meeting-sections.panels.ts`): `<mj-surface Level="bare" [Frameless]="true" Padding="none">` + `<mj-row>` (recurrence rule summary) above `<bizapps-meeting-list>`.
- **Skipped (interactive / out of scope)**:
  - `TaskSubtasksPanel`, `TaskCategoryHierarchyPanel`, `TaskTemplateItemHierarchyPanel` (out of scope, interactive lists/trees/boards/Gantt).
  - `TaskOverviewPanel` (pure container delegating to interactive `TaskOverviewComponent` with approval/check-in mutations).
  - `TaskTimePanel` (pure container delegating to interactive `TaskTimeEffortComponent` with timers and time entry editors).
  - `MeetingHeroPanel` (contains cancel dialog `<input>` and meeting lifecycle mutation handlers).
  - `MeetingAgendaPanel`, `MeetingPeoplePanel`, `MeetingNotesPanel`, `MeetingFollowUpsPanel`, `MeetingLinksPanel` (contain save/delete/reorder/invite/attendance/publish mutation handlers).
  - `MeetingNoteArtifactPanel` (contains `PublishAsMJDoc` mutation handler).

## 2. Verification

- `pnpm --filter @mj-biz-apps/tasks-ng build` (`ngc`)
- `pnpm --filter @mj-biz-apps/tasks-ng test` (`vitest run` including 5 co-located `*.spec.ts` files)
- Visual verification is performed in the live MJ Explorer app (UI review pending live-Explorer verification).
- `npm run check:standards`, `npm run check:trademarks`, `npm run check:doc-anchors`, `npm run test:scripts`
