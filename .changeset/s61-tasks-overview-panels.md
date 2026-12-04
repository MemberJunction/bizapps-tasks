---
"@mj-biz-apps/tasks-ng": patch
---

Migrate read-only and header form panels (`TaskHeaderPanel`, `TaskRiskAssessmentRisksPanel`, `WorkReportArtifactPanel`, and `SeriesOccurrencesPanel`) in `@mj-biz-apps/tasks-ng` to compose `@memberjunction/ui-primitives-core/angular` primitives (`mj-surface`, `mj-card`, `mj-stat-tile`, `mj-metric`, `mj-badge`, `mj-row`, `mj-icon`) with semantic `--mj-*` tokens, add pure typed tone helpers in `task-form.helpers.ts`, add co-located Vitest DOM/registration specs, and capture Playwright before/after screenshots.
