---
"@mj-biz-apps/tasks-core": patch
---

Reject recurrence rules with non-positive, non-integer, or malformed `INTERVAL` values (as well as multi-line `RRuleSet` inputs and sub-daily duplicate `FREQ` overrides) in `recurrenceRuleProblem`, and validate rules in `seriesHasEnded`, preventing `expandOccurrences` and meeting-series materialization from hanging on negative or invalid intervals.
