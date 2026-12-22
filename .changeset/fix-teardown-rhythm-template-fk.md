---
"@mj-biz-apps/tasks-server": patch
---

Fix `teardown/` and `teardown-pg/` `V1`/`V2` scripts so `mj app remove mj-bizapps-tasks` removes `AIAgentRhythmTemplate` (and clears `AIAgentContextItem` and `AIAgentLearningCycleProposal` FK references) before deleting `AISkill`, and covers the `daily-work-report` rhythm template key.
