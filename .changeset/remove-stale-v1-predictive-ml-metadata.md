---
"@mj-biz-apps/tasks-core": minor
---

Remove obsolete Predictive Studio v1 ML bench metadata (`metadata/ml-models`, `metadata/ml-model-scoring-bindings`, `metadata/ml-training-pipelines`, and `metadata/record-processes`) and their `directoryOrder` entries so `mj sync push --dir=metadata --ci` succeeds cleanly against MemberJunction v6.3 (`MJ@next`).
