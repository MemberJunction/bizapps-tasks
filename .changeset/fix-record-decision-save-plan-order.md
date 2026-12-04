---
"@mj-biz-apps/tasks-entities-server": patch
---

Order pending `TaskDecision` saves before the root `Task` update inside `TaskEntityServer.BuildSavePlan()` when saving an existing approval task. This prevents `TaskOrchestrationService.RecordDecision` terminal decisions (`Approved` / `Rejected`) from hitting `CLOSED_TASK_DECISION_REFUSAL` inside the same transaction while preserving single-transaction atomicity and continuing to refuse decisions on already-closed tasks.
