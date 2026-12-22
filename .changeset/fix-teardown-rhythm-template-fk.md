---
"@mj-biz-apps/tasks-server": patch
---

Fix `teardown/` and `teardown-pg/` `V1`/`V2` scripts so `mj app remove mj-bizapps-tasks` cleanly removes `AIAgentRhythmTemplate` rows and clears `AIAgentContextItem`/`AIAgentLearningCycleProposal` references before deleting `AISkill`, covers the `daily-work-report` rhythm template key, and nulls Action FKs on `TaskType`/`TaskTypeStatus`/`TaskNotificationConfig` before deleting `Action` rows.
