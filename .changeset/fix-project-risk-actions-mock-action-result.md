---
"@mj-biz-apps/tasks-server": patch
---

Preserve `@memberjunction/actions-base` exports (including `ActionResult`) via `importOriginal` in `project-risk-actions.integration.test.ts` so the test mock stays compatible with `@memberjunction/ai-agents`.
