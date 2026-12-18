-- Task Effort vs Estimate Rollup
-- Root tasks and their sub-trees with HoursEstimated, EstimatedMinutes, RolledUpLoggedMinutes,
-- VarianceMinutes, % of estimate, and AgentTotalCost.
WITH RootRollups AS (
    SELECT
        t."RootParentID"                                                        AS "RootTaskID",
        SUM(COALESCE(t."LoggedMinutes", 0))                                     AS "RolledUpLoggedMinutes",
        SUM(COALESCE(t."AgentRunCount", 0))                                     AS "RolledUpAgentRunCount",
        SUM(COALESCE(t."AgentCost", CAST(0 AS NUMERIC(19, 8))))                 AS "AgentTotalCost",
        SUM(COALESCE(t."AgentTokens", 0))                                       AS "AgentTotalTokens",
        COUNT(*)                                                                AS "TaskCountInTree"
    FROM __mj_bizappstasks."vwTasks" t
    GROUP BY t."RootParentID"
)
SELECT
    r."ID"                                                                      AS "RootTaskID",
    r."Name"                                                                    AS "RootTaskName",
    r."CategoryID",
    r."Category"                                                                AS "CategoryName",
    r."Status",
    r."HoursEstimated",
    CASE
        WHEN r."HoursEstimated" IS NOT NULL
        THEN CAST(ROUND(r."HoursEstimated" * 60.0, 0) AS INTEGER)
        ELSE NULL
    END                                                                         AS "EstimatedMinutes",
    COALESCE(rr."RolledUpLoggedMinutes", 0)                                     AS "RolledUpLoggedMinutes",
    CASE
        WHEN r."HoursEstimated" IS NOT NULL
        THEN COALESCE(rr."RolledUpLoggedMinutes", 0) - CAST(ROUND(r."HoursEstimated" * 60.0, 0) AS INTEGER)
        ELSE NULL
    END                                                                         AS "VarianceMinutes",
    CASE
        WHEN r."HoursEstimated" IS NOT NULL AND r."HoursEstimated" > 0
        THEN CAST(ROUND((COALESCE(rr."RolledUpLoggedMinutes", 0) * 100.0) / (r."HoursEstimated" * 60.0), 2) AS NUMERIC(10, 2))
        ELSE NULL
    END                                                                         AS "PercentOfEstimate",
    COALESCE(rr."RolledUpAgentRunCount", 0)                                     AS "RolledUpAgentRunCount",
    COALESCE(rr."AgentTotalCost", CAST(0 AS NUMERIC(19, 8)))                    AS "AgentTotalCost",
    COALESCE(rr."AgentTotalTokens", 0)                                          AS "AgentTotalTokens",
    COALESCE(rr."TaskCountInTree", 1)                                           AS "TaskCountInTree"
FROM __mj_bizappstasks."vwTasks" r
LEFT JOIN RootRollups rr ON rr."RootTaskID" = r."ID"
WHERE r."ParentID" IS NULL
{% if RootTaskID %}
  AND r."ID" = {{ RootTaskID | sqlString }}::uuid
{% endif %}
{% if CategoryID %}
  AND r."CategoryID" = {{ CategoryID | sqlString }}::uuid
{% endif %}
{% if OnlyOverEstimate %}
  AND ({{ OnlyOverEstimate | sqlString }} NOT IN ('1', 'true', 'True', 'TRUE')
       OR (r."HoursEstimated" IS NOT NULL AND COALESCE(rr."RolledUpLoggedMinutes", 0) > CAST(ROUND(r."HoursEstimated" * 60.0, 0) AS INTEGER)))
{% endif %}
ORDER BY
    COALESCE(rr."RolledUpLoggedMinutes", 0) DESC,
    r."Name" ASC;
