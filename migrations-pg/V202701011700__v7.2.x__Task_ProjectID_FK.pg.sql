-- @mj-pg-provenance: split-bake v1 source=V202701011700__v7.2.x__Task_ProjectID_FK.sql source-sha256=08025fb1e6b8db754c2634f453c0d6b0af9ebe0522bee5ec69b9dd2a5adfa373 mode=baked
-- ============================================================================
-- MemberJunction PostgreSQL Migration — V202701011700__v7.2.x__Task_ProjectID_FK.sql
-- Split-and-regenerate with INLINE NATIVE CodeGen baking: hand-written DDL transpiled
-- (AST dialect), metadata DML inline, and CodeGen objects (views/sprocs/triggers/grants)
-- baked natively from `mj codegen`. Applies standalone via `mj migrate` — no deploy codegen.
-- ============================================================================

-- None required: UUID defaults use the built-in gen_random_uuid() (PostgreSQL 13+).
CREATE SCHEMA IF NOT EXISTS __mj_BizAppsTasks;
SET search_path TO __mj_BizAppsTasks, public;
SET standard_conforming_strings = on;

ALTER TABLE __mj_BizAppsTasks."Task"
ADD COLUMN "ProjectID" UUID NULL /* ============================================================================= */ /* BizAppsTasks: Task.ProjectID Foreign Key -> MJ Core Project (Cross-App Projects) */ /* Strictly additive migration (PUBLISH_NO_BREAK_POLICY.md): */ /*   - Adds nullable [ProjectID] UNIQUEIDENTIFIER NULL on [__mj_BizAppsTasks].[Task] */ /*   - Adds CONSTRAINT [FK_Task_Project] FOREIGN KEY ([ProjectID]) */ /*     REFERENCES [__mj].[Project]([ID]) */ /*   - Adds MS_Description extended property for CodeGen metadata discovery */ /*   - ZERO hand-written __mj_CreatedAt / __mj_UpdatedAt columns (CodeGen owns them) */ /*   - ZERO hand-written single-column FK index (CodeGen owns IDX_AUTO_MJ_FKEY_*) */ /* The deterministic PostgreSQL counterpart lives under migrations-pg/. */ /* ============================================================================= */;

ALTER TABLE __mj_BizAppsTasks."Task"
  ADD CONSTRAINT "FK_Task_Project" FOREIGN KEY ("ProjectID") REFERENCES ${mjSchema}."Project" (
    "ID"
  );

COMMENT ON COLUMN __mj_BizAppsTasks."Task"."ProjectID" IS 'Optional foreign key linking this task or root workstream directly to a MemberJunction Workspace Project ([${mjSchema}].[Project]). Complements polymorphic MJ: Project Record Links for first-class cross-app project organization.';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '0f7bb370-0834-4b35-a740-2de7a2ae563b' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ProjectID')) THEN
    INSERT INTO ${mjSchema}."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "RelatedEntityNameFieldMap", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('0f7bb370-0834-4b35-a740-2de7a2ae563b', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' /* Entity: MJ_BizApps_Tasks: Tasks */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'), 'ProjectID', 'Project ID', 'Optional foreign key linking this task or root workstream directly to a MemberJunction Workspace Project ([${mjSchema}].[Project]). Complements polymorphic MJ: Project Record Links for first-class cross-app project organization.', 'uniqueidentifier', 16, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, 'B7E7DBA2-C9C1-4536-B71C-D50CDFE7673A', 'ID', 'Project', FALSE, FALSE, TRUE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  ELSE
    UPDATE ${mjSchema}."EntityField"
    SET "RelatedEntityNameFieldMap" = 'Project', "__mj_UpdatedAt" = NOW()
    WHERE ("ID" = '0f7bb370-0834-4b35-a740-2de7a2ae563b' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ProjectID'))
      AND ("RelatedEntityNameFieldMap" IS NULL OR "RelatedEntityNameFieldMap" <> 'Project');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '7dd8f122-0a70-4a65-8fdc-23b2dcbe2e73' OR ("EntityID" = 'B7E7DBA2-C9C1-4536-B71C-D50CDFE7673A' AND "RelatedEntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "RelatedEntityJoinField" = 'ProjectID')) THEN
    INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('7dd8f122-0a70-4a65-8fdc-23b2dcbe2e73', 'B7E7DBA2-C9C1-4536-B71C-D50CDFE7673A', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'ProjectID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'fea65223-9e2b-44c9-9908-f758b01d6ed3' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'Project')) THEN
    INSERT INTO ${mjSchema}."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('fea65223-9e2b-44c9-9908-f758b01d6ed3', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' /* Entity: MJ_BizApps_Tasks: Tasks */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'), 'Project', 'Project', NULL, 'nvarchar', 510, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM ${mjSchema}."EntityIndex"
    WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'IDX_AUTO_MJ_FKEY_Task_ProjectID'
  ) THEN
    INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description", "__mj_CreatedAt", "__mj_UpdatedAt")
    VALUES ('39f5cb74-177b-4df7-a949-512d648ad0e4', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_ProjectID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL, NOW(), NOW());
  END IF;

  INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection", "__mj_CreatedAt", "__mj_UpdatedAt")
  SELECT '9c01a1c3-d35e-4647-9ef3-9af06e4bff5f', ei."ID", ef."ID", NULL, 1, 'Key', 'ASC', NOW(), NOW()
  FROM ${mjSchema}."EntityIndex" ei
  INNER JOIN ${mjSchema}."EntityField" ef
    ON ef."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
   AND ef."Name" = 'ProjectID'
  WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
    AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_ProjectID'
    AND ei."Status" = 'Active'
    AND NOT EXISTS (
      SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField
      WHERE existingField."EntityIndexID" = ei."ID"
        AND existingField."Sequence" = 1
    );
END $$;

-- ===================== CodeGen (native PG, baked) =====================

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'TypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_type_id"
            ON "__mj_bizappstasks"."Task" ("TypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CategoryID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_category_id"
            ON "__mj_bizappstasks"."Task" ("CategoryID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ParentID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_parent_id"
            ON "__mj_bizappstasks"."Task" ("ParentID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CreatedByPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_created_by_person_id"
            ON "__mj_bizappstasks"."Task" ("CreatedByPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'TaskTypeStatusID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_task_type_status_id"
            ON "__mj_bizappstasks"."Task" ("TaskTypeStatusID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_organization_id"
            ON "__mj_bizappstasks"."Task" ("OrganizationID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'RecurrenceTemplateID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_recurrence_template_id"
            ON "__mj_bizappstasks"."Task" ("RecurrenceTemplateID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND t.relname = 'Task'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ProjectID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_task_project_id"
            ON "__mj_bizappstasks"."Task" ("ProjectID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: fn_task_parent_id_get_hierarchy_meta
-- ============================================================

------------------------------------------------------------
----- HIERARCHY METADATA FUNCTION FOR: Task.ParentID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."fn_task_parent_id_get_hierarchy_meta"(
    p_record_id UUID,
    p_parent_id UUID
) RETURNS TABLE (
    "RootID" UUID,
    "Depth" INTEGER,
    "Path" TEXT,
    "IsLeaf" BOOLEAN,
    "ChildCount" INTEGER
) AS $$
    WITH RECURSIVE cte_ancestors AS (
        SELECT
            "ID",
            "ParentID",
            0 AS depth,
            '/' || "ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappstasks"."Task"
        WHERE
            "ID" = p_record_id

        UNION ALL

        SELECT
            p."ID",
            p."ParentID",
            c.depth + 1 AS depth,
            '/' || p."ID"::TEXT || c.path AS path
        FROM
            "__mj_bizappstasks"."Task" p
        INNER JOIN
            cte_ancestors c ON p."ID" = c."ParentID"
        WHERE
            c.depth < 100
    )
    SELECT
        a."ID" AS "RootID",
        a.depth::INTEGER AS "Depth",
        a.path::TEXT AS "Path",
        (ch.child_count = 0)::BOOLEAN AS "IsLeaf",
        ch.child_count AS "ChildCount"
    FROM
        cte_ancestors a
    CROSS JOIN LATERAL (
        SELECT COUNT(1)::INTEGER AS child_count
        FROM "__mj_bizappstasks"."Task"
        WHERE "ParentID" = p_record_id
    ) ch
    WHERE
        a."ParentID" IS NULL OR p_parent_id IS NULL
    ORDER BY
        a.depth DESC
    LIMIT 1;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: fn_task_parent_id_get_descendants
-- ============================================================

------------------------------------------------------------
----- DESCENDANTS FUNCTION FOR: Task.ParentID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."fn_task_parent_id_get_descendants"(
    p_root_id UUID,
    p_max_depth INTEGER DEFAULT NULL
) RETURNS TABLE (
    "ID" UUID,
    "Depth" INTEGER,
    "Path" TEXT,
    "IsLeaf" BOOLEAN,
    "ChildCount" INTEGER
) AS $$
    WITH RECURSIVE cte_descendants AS (
        SELECT
            "ID",
            "ParentID",
            0 AS relative_depth,
            '/' || "ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappstasks"."Task"
        WHERE
            "ID" = p_root_id

        UNION ALL

        SELECT
            c."ID",
            c."ParentID",
            p.relative_depth + 1 AS relative_depth,
            p.path || c."ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappstasks"."Task" c
        INNER JOIN
            cte_descendants p ON c."ParentID" = p."ID"
        WHERE
            (p_max_depth IS NULL OR p.relative_depth < p_max_depth)
            AND p.relative_depth < 100
    )
    SELECT
        d."ID" AS "ID",
        d.relative_depth AS "Depth",
        d.path AS "Path",
        (NOT EXISTS (SELECT 1 FROM "__mj_bizappstasks"."Task" WHERE "ParentID" = d."ID"))::BOOLEAN AS "IsLeaf",
        (SELECT COUNT(1)::INTEGER FROM "__mj_bizappstasks"."Task" WHERE "ParentID" = d."ID") AS "ChildCount"
    FROM
        cte_descendants d;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: fn_task_parent_id_get_ancestors
-- ============================================================

------------------------------------------------------------
----- ANCESTORS FUNCTION FOR: Task.ParentID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."fn_task_parent_id_get_ancestors"(
    p_record_id UUID
) RETURNS TABLE (
    "ID" UUID,
    "LevelUp" INTEGER,
    "Path" TEXT
) AS $$
    WITH RECURSIVE cte_ancestors AS (
        SELECT
            "ID",
            "ParentID",
            0 AS level_up,
            '/' || "ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappstasks"."Task"
        WHERE
            "ID" = p_record_id

        UNION ALL

        SELECT
            p."ID",
            p."ParentID",
            c.level_up + 1 AS level_up,
            '/' || p."ID"::TEXT || c.path AS path
        FROM
            "__mj_bizappstasks"."Task" p
        INNER JOIN
            cte_ancestors c ON p."ID" = c."ParentID"
        WHERE
            c.level_up < 100
    )
    SELECT
        a."ID" AS "ID",
        a.level_up AS "LevelUp",
        a.path AS "Path"
    FROM
        cte_ancestors a;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: fn_task_parent_id_get_root_id
-- ============================================================

------------------------------------------------------------
----- ROOT ID FUNCTION FOR: Task.ParentID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."fn_task_parent_id_get_root_id"(
    p_record_id UUID,
    p_parent_id UUID
) RETURNS UUID AS $$
    WITH RECURSIVE cte_root_parent AS (
        -- Anchor: Start from p_parent_id if not null, otherwise start from p_record_id
        SELECT
            "ID",
            "ParentID",
            "ID" AS root_parent_id,
            0 AS depth
        FROM
            "__mj_bizappstasks"."Task"
        WHERE
            "ID" = COALESCE(p_parent_id, p_record_id)

        UNION ALL

        -- Recursive: Keep going up the hierarchy
        SELECT
            c."ID",
            c."ParentID",
            c."ID" AS root_parent_id,
            p.depth + 1 AS depth
        FROM
            "__mj_bizappstasks"."Task" c
        INNER JOIN
            cte_root_parent p ON c."ID" = p."ParentID"
        WHERE
            p.depth < 100  -- Prevent infinite loops
    )
    SELECT root_parent_id
    FROM cte_root_parent
    WHERE "ParentID" IS NULL
    ORDER BY root_parent_id
    LIMIT 1;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: vwTasksGenerated
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Tasks
-----               SCHEMA:      __mj_bizappstasks
-----               BASE TABLE:  Task
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappstasks"."vwTasksGenerated"
AS
SELECT
    t.*,
    mjBizAppsTasksTaskType_TypeID."Name" AS "Type",
    mjBizAppsTasksTaskCategory_CategoryID."Name" AS "Category",
    mjBizAppsTasksTask_ParentID."Name" AS "Parent",
    mjBizAppsCommonPerson_CreatedByPersonID."DisplayName" AS "CreatedByPerson",
    mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID."Name" AS "TaskTypeStatus",
    mjBizAppsCommonOrganization_OrganizationID."Name" AS "Organization",
    mjBizAppsTasksTaskTemplate_RecurrenceTemplateID."Name" AS "RecurrenceTemplate",
    MJProject_ProjectID."Name" AS "Project",
    hier_ParentID."RootID" AS "RootParentID",
    hier_ParentID."Depth" AS "ParentIDDepth",
    hier_ParentID."Path" AS "ParentIDPath",
    hier_ParentID."IsLeaf" AS "ParentIDIsLeaf",
    hier_ParentID."ChildCount" AS "ParentIDChildCount"
FROM
    "__mj_bizappstasks"."Task" AS t
LEFT OUTER JOIN
    "__mj_bizappstasks"."TaskType" AS mjBizAppsTasksTaskType_TypeID
  ON
    "t"."TypeID" = mjBizAppsTasksTaskType_TypeID."ID"
LEFT OUTER JOIN
    "__mj_bizappstasks"."TaskCategory" AS mjBizAppsTasksTaskCategory_CategoryID
  ON
    "t"."CategoryID" = mjBizAppsTasksTaskCategory_CategoryID."ID"
LEFT OUTER JOIN
    "__mj_bizappstasks"."Task" AS mjBizAppsTasksTask_ParentID
  ON
    "t"."ParentID" = mjBizAppsTasksTask_ParentID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_CreatedByPersonID
  ON
    "t"."CreatedByPersonID" = mjBizAppsCommonPerson_CreatedByPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappstasks"."TaskTypeStatus" AS mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID
  ON
    "t"."TaskTypeStatusID" = mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_OrganizationID
  ON
    "t"."OrganizationID" = mjBizAppsCommonOrganization_OrganizationID."ID"
LEFT OUTER JOIN
    "__mj_bizappstasks"."TaskTemplate" AS mjBizAppsTasksTaskTemplate_RecurrenceTemplateID
  ON
    "t"."RecurrenceTemplateID" = mjBizAppsTasksTaskTemplate_RecurrenceTemplateID."ID"
LEFT OUTER JOIN
    "${mjSchema}"."Project" AS MJProject_ProjectID
  ON
    "t"."ProjectID" = MJProject_ProjectID."ID"

LEFT JOIN LATERAL "__mj_bizappstasks"."fn_task_parent_id_get_hierarchy_meta"(t."ID", t."ParentID") AS hier_ParentID ON true
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappstasks'
    AND c.relname = 'vwTasksGenerated'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappstasks', 'vwTasksGenerated', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappstasks'
        AND vc.relname = 'vwTasksGenerated'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappstasks', 'vwTasksGenerated');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappstasks'
        AND tc.relname = 'vwTasksGenerated'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappstasks'
                           AND tc.relname = 'vwTasksGenerated'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappstasks"."vwTasksGenerated" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappstasks', 'vwTasksGenerated', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappstasks'
        AND vc.relname = 'vwTasksGenerated'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappstasks', 'vwTasksGenerated');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;

DO $if_view_exists$
BEGIN
  IF to_regclass('"__mj_bizappstasks"."vwTasks"') IS NOT NULL THEN
    EXECUTE 'REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM "cdp_UI"'';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappstasks"."vwTasks" TO "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappstasks"."vwTasks" TO "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappstasks"."vwTasks" TO "cdp_UI"'';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappstasks"."Task" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = ''__mj_bizappstasks''
          AND vc.relname = ''vwTasks''
          AND vc.relkind = ''v''
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN (''security_invoker=true'', ''security_invoker=on'', ''security_invoker=1'')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_UI"'';
        END IF;
    END IF;
END $$;';
  END IF;
END
$if_view_exists$;


DO $if_view_exists$
BEGIN
  -- Rebind layered outer view vwTasks so its SELECT g.* re-expands to include ProjectID and Project
  IF to_regclass('"__mj_bizappstasks"."vwTasks"') IS NOT NULL THEN
    EXECUTE 'SELECT "${mjSchema}"."spRebindLayeredOuterView"(''__mj_bizappstasks'', ''vwTasks'', ''vwTasksGenerated'');';
  END IF;
END
$if_view_exists$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: Permissions for vwTasks
-- ============================================================
DO $if_view_exists$
BEGIN
  IF to_regclass('"__mj_bizappstasks"."vwTasks"') IS NOT NULL THEN
    EXECUTE 'REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappstasks"."vwTasks" FROM "cdp_UI"'';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappstasks"."vwTasks" TO "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappstasks"."vwTasks" TO "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappstasks"."vwTasks" TO "cdp_UI"'';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappstasks"."Task" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = ''__mj_bizappstasks''
          AND vc.relname = ''vwTasks''
          AND vc.relkind = ''v''
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN (''security_invoker=true'', ''security_invoker=on'', ''security_invoker=1'')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_UI"'';
        END IF;
    END IF;
END $$;';
  END IF;
END
$if_view_exists$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: spCreateTask
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR Task
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateTask'
               AND pronamespace = '__mj_bizappstasks'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."spCreateTask"(
    p_id UUID DEFAULT NULL,
    p_name varchar(255) DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_typeid UUID DEFAULT NULL,
    p_categoryid_clear boolean DEFAULT false,
    p_categoryid UUID DEFAULT NULL,
    p_parentid_clear boolean DEFAULT false,
    p_parentid UUID DEFAULT NULL,
    p_status varchar(50) DEFAULT NULL,
    p_priority varchar(20) DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat TIMESTAMPTZ DEFAULT NULL,
    p_dueat_clear boolean DEFAULT false,
    p_dueat TIMESTAMPTZ DEFAULT NULL,
    p_completedat_clear boolean DEFAULT false,
    p_completedat TIMESTAMPTZ DEFAULT NULL,
    p_hoursestimated_clear boolean DEFAULT false,
    p_hoursestimated decimal(8, 2) DEFAULT NULL,
    p_hoursactual_clear boolean DEFAULT false,
    p_hoursactual decimal(8, 2) DEFAULT NULL,
    p_percentcomplete int DEFAULT NULL,
    p_sequence int DEFAULT NULL,
    p_blockedreason_clear boolean DEFAULT false,
    p_blockedreason TEXT DEFAULT NULL,
    p_completionnotes_clear boolean DEFAULT false,
    p_completionnotes TEXT DEFAULT NULL,
    p_createdbypersonid_clear boolean DEFAULT false,
    p_createdbypersonid UUID DEFAULT NULL,
    p_overduenotifiedat_clear boolean DEFAULT false,
    p_overduenotifiedat TIMESTAMPTZ DEFAULT NULL,
    p_tasktypestatusid_clear boolean DEFAULT false,
    p_tasktypestatusid UUID DEFAULT NULL,
    p_predictedslabreachprobability_clear boolean DEFAULT false,
    p_predictedslabreachprobability decimal(5, 4) DEFAULT NULL,
    p_predictedslariskband_clear boolean DEFAULT false,
    p_predictedslariskband varchar(20) DEFAULT NULL,
    p_predictedslascoredat_clear boolean DEFAULT false,
    p_predictedslascoredat TIMESTAMPTZ DEFAULT NULL,
    p_healthstatus_clear boolean DEFAULT false,
    p_healthstatus varchar(20) DEFAULT NULL,
    p_confidencescore_clear boolean DEFAULT false,
    p_confidencescore int DEFAULT NULL,
    p_baselinevalue_clear boolean DEFAULT false,
    p_baselinevalue decimal(18, 4) DEFAULT NULL,
    p_targetvalue_clear boolean DEFAULT false,
    p_targetvalue decimal(18, 4) DEFAULT NULL,
    p_currentvalue_clear boolean DEFAULT false,
    p_currentvalue decimal(18, 4) DEFAULT NULL,
    p_unitofmeasure_clear boolean DEFAULT false,
    p_unitofmeasure varchar(50) DEFAULT NULL,
    p_metricdirection_clear boolean DEFAULT false,
    p_metricdirection varchar(20) DEFAULT NULL,
    p_rollupweight decimal(8, 2) DEFAULT NULL,
    p_planningperiod_clear boolean DEFAULT false,
    p_planningperiod varchar(50) DEFAULT NULL,
    p_checkincadence_clear boolean DEFAULT false,
    p_checkincadence varchar(20) DEFAULT NULL,
    p_lastcheckinat_clear boolean DEFAULT false,
    p_lastcheckinat TIMESTAMPTZ DEFAULT NULL,
    p_nextcheckindueat_clear boolean DEFAULT false,
    p_nextcheckindueat TIMESTAMPTZ DEFAULT NULL,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid UUID DEFAULT NULL,
    p_visibility varchar(20) DEFAULT NULL,
    p_forecastcompletiondate_clear boolean DEFAULT false,
    p_forecastcompletiondate TIMESTAMPTZ DEFAULT NULL,
    p_recurrencetemplateid_clear boolean DEFAULT false,
    p_recurrencetemplateid UUID DEFAULT NULL,
    p_recurrenceperiodkey_clear boolean DEFAULT false,
    p_recurrenceperiodkey varchar(40) DEFAULT NULL,
    p_configuration_clear boolean DEFAULT false,
    p_configuration TEXT DEFAULT NULL,
    p_projectid_clear boolean DEFAULT false,
    p_projectid UUID DEFAULT NULL
) RETURNS SETOF "__mj_bizappstasks"."vwTasks" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappstasks"."Task"
        (
            "ID",
            "Name",
                "Description",
                "TypeID",
                "CategoryID",
                "ParentID",
                "Status",
                "Priority",
                "StartedAt",
                "DueAt",
                "CompletedAt",
                "HoursEstimated",
                "HoursActual",
                "PercentComplete",
                "Sequence",
                "BlockedReason",
                "CompletionNotes",
                "CreatedByPersonID",
                "OverdueNotifiedAt",
                "TaskTypeStatusID",
                "PredictedSLABreachProbability",
                "PredictedSLARiskBand",
                "PredictedSLAScoredAt",
                "HealthStatus",
                "ConfidenceScore",
                "BaselineValue",
                "TargetValue",
                "CurrentValue",
                "UnitOfMeasure",
                "MetricDirection",
                "RollupWeight",
                "PlanningPeriod",
                "CheckInCadence",
                "LastCheckInAt",
                "NextCheckInDueAt",
                "OrganizationID",
                "Visibility",
                "ForecastCompletionDate",
                "RecurrenceTemplateID",
                "RecurrencePeriodKey",
                "Configuration",
                "ProjectID"
        )
    VALUES
        (
            v_new_id,
            p_name,
                CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, NULL) END,
                p_typeid,
                CASE WHEN p_categoryid_clear = true THEN NULL ELSE COALESCE(p_categoryid, NULL) END,
                CASE WHEN p_parentid_clear = true THEN NULL ELSE COALESCE(p_parentid, NULL) END,
                COALESCE(p_status, 'Open'),
                COALESCE(p_priority, 'Medium'),
                CASE WHEN p_startedat_clear = true THEN NULL ELSE COALESCE(p_startedat, NULL) END,
                CASE WHEN p_dueat_clear = true THEN NULL ELSE COALESCE(p_dueat, NULL) END,
                CASE WHEN p_completedat_clear = true THEN NULL ELSE COALESCE(p_completedat, NULL) END,
                CASE WHEN p_hoursestimated_clear = true THEN NULL ELSE COALESCE(p_hoursestimated, NULL) END,
                CASE WHEN p_hoursactual_clear = true THEN NULL ELSE COALESCE(p_hoursactual, NULL) END,
                COALESCE(p_percentcomplete, 0),
                COALESCE(p_sequence, 100),
                CASE WHEN p_blockedreason_clear = true THEN NULL ELSE COALESCE(p_blockedreason, NULL) END,
                CASE WHEN p_completionnotes_clear = true THEN NULL ELSE COALESCE(p_completionnotes, NULL) END,
                CASE WHEN p_createdbypersonid_clear = true THEN NULL ELSE COALESCE(p_createdbypersonid, NULL) END,
                CASE WHEN p_overduenotifiedat_clear = true THEN NULL ELSE COALESCE(p_overduenotifiedat, NULL) END,
                CASE WHEN p_tasktypestatusid_clear = true THEN NULL ELSE COALESCE(p_tasktypestatusid, NULL) END,
                CASE WHEN p_predictedslabreachprobability_clear = true THEN NULL ELSE COALESCE(p_predictedslabreachprobability, NULL) END,
                CASE WHEN p_predictedslariskband_clear = true THEN NULL ELSE COALESCE(p_predictedslariskband, NULL) END,
                CASE WHEN p_predictedslascoredat_clear = true THEN NULL ELSE COALESCE(p_predictedslascoredat, NULL) END,
                CASE WHEN p_healthstatus_clear = true THEN NULL ELSE COALESCE(p_healthstatus, NULL) END,
                CASE WHEN p_confidencescore_clear = true THEN NULL ELSE COALESCE(p_confidencescore, NULL) END,
                CASE WHEN p_baselinevalue_clear = true THEN NULL ELSE COALESCE(p_baselinevalue, NULL) END,
                CASE WHEN p_targetvalue_clear = true THEN NULL ELSE COALESCE(p_targetvalue, NULL) END,
                CASE WHEN p_currentvalue_clear = true THEN NULL ELSE COALESCE(p_currentvalue, NULL) END,
                CASE WHEN p_unitofmeasure_clear = true THEN NULL ELSE COALESCE(p_unitofmeasure, NULL) END,
                CASE WHEN p_metricdirection_clear = true THEN NULL ELSE COALESCE(p_metricdirection, NULL) END,
                COALESCE(p_rollupweight, 1.00),
                CASE WHEN p_planningperiod_clear = true THEN NULL ELSE COALESCE(p_planningperiod, NULL) END,
                CASE WHEN p_checkincadence_clear = true THEN NULL ELSE COALESCE(p_checkincadence, NULL) END,
                CASE WHEN p_lastcheckinat_clear = true THEN NULL ELSE COALESCE(p_lastcheckinat, NULL) END,
                CASE WHEN p_nextcheckindueat_clear = true THEN NULL ELSE COALESCE(p_nextcheckindueat, NULL) END,
                CASE WHEN p_organizationid_clear = true THEN NULL ELSE COALESCE(p_organizationid, NULL) END,
                COALESCE(p_visibility, 'Team'),
                CASE WHEN p_forecastcompletiondate_clear = true THEN NULL ELSE COALESCE(p_forecastcompletiondate, NULL) END,
                CASE WHEN p_recurrencetemplateid_clear = true THEN NULL ELSE COALESCE(p_recurrencetemplateid, NULL) END,
                CASE WHEN p_recurrenceperiodkey_clear = true THEN NULL ELSE COALESCE(p_recurrenceperiodkey, NULL) END,
                CASE WHEN p_configuration_clear = true THEN NULL ELSE COALESCE(p_configuration, NULL) END,
                CASE WHEN p_projectid_clear = true THEN NULL ELSE COALESCE(p_projectid, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappstasks"."vwTasks"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND p.proname = 'spCreateTask'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappstasks"."Task" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spCreateTask" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spCreateTask" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spCreateTask" TO "cdp_UI"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappstasks"."Task" TO "cdp_UI"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_UI"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: spUpdateTask
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR Task
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateTask'
               AND pronamespace = '__mj_bizappstasks'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."spUpdateTask"(
    p_id UUID,
    p_name varchar(255) DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_typeid UUID DEFAULT NULL,
    p_categoryid_clear boolean DEFAULT false,
    p_categoryid UUID DEFAULT NULL,
    p_parentid_clear boolean DEFAULT false,
    p_parentid UUID DEFAULT NULL,
    p_status varchar(50) DEFAULT NULL,
    p_priority varchar(20) DEFAULT NULL,
    p_startedat_clear boolean DEFAULT false,
    p_startedat TIMESTAMPTZ DEFAULT NULL,
    p_dueat_clear boolean DEFAULT false,
    p_dueat TIMESTAMPTZ DEFAULT NULL,
    p_completedat_clear boolean DEFAULT false,
    p_completedat TIMESTAMPTZ DEFAULT NULL,
    p_hoursestimated_clear boolean DEFAULT false,
    p_hoursestimated decimal(8, 2) DEFAULT NULL,
    p_hoursactual_clear boolean DEFAULT false,
    p_hoursactual decimal(8, 2) DEFAULT NULL,
    p_percentcomplete int DEFAULT NULL,
    p_sequence int DEFAULT NULL,
    p_blockedreason_clear boolean DEFAULT false,
    p_blockedreason TEXT DEFAULT NULL,
    p_completionnotes_clear boolean DEFAULT false,
    p_completionnotes TEXT DEFAULT NULL,
    p_createdbypersonid_clear boolean DEFAULT false,
    p_createdbypersonid UUID DEFAULT NULL,
    p_overduenotifiedat_clear boolean DEFAULT false,
    p_overduenotifiedat TIMESTAMPTZ DEFAULT NULL,
    p_tasktypestatusid_clear boolean DEFAULT false,
    p_tasktypestatusid UUID DEFAULT NULL,
    p_predictedslabreachprobability_clear boolean DEFAULT false,
    p_predictedslabreachprobability decimal(5, 4) DEFAULT NULL,
    p_predictedslariskband_clear boolean DEFAULT false,
    p_predictedslariskband varchar(20) DEFAULT NULL,
    p_predictedslascoredat_clear boolean DEFAULT false,
    p_predictedslascoredat TIMESTAMPTZ DEFAULT NULL,
    p_healthstatus_clear boolean DEFAULT false,
    p_healthstatus varchar(20) DEFAULT NULL,
    p_confidencescore_clear boolean DEFAULT false,
    p_confidencescore int DEFAULT NULL,
    p_baselinevalue_clear boolean DEFAULT false,
    p_baselinevalue decimal(18, 4) DEFAULT NULL,
    p_targetvalue_clear boolean DEFAULT false,
    p_targetvalue decimal(18, 4) DEFAULT NULL,
    p_currentvalue_clear boolean DEFAULT false,
    p_currentvalue decimal(18, 4) DEFAULT NULL,
    p_unitofmeasure_clear boolean DEFAULT false,
    p_unitofmeasure varchar(50) DEFAULT NULL,
    p_metricdirection_clear boolean DEFAULT false,
    p_metricdirection varchar(20) DEFAULT NULL,
    p_rollupweight decimal(8, 2) DEFAULT NULL,
    p_planningperiod_clear boolean DEFAULT false,
    p_planningperiod varchar(50) DEFAULT NULL,
    p_checkincadence_clear boolean DEFAULT false,
    p_checkincadence varchar(20) DEFAULT NULL,
    p_lastcheckinat_clear boolean DEFAULT false,
    p_lastcheckinat TIMESTAMPTZ DEFAULT NULL,
    p_nextcheckindueat_clear boolean DEFAULT false,
    p_nextcheckindueat TIMESTAMPTZ DEFAULT NULL,
    p_organizationid_clear boolean DEFAULT false,
    p_organizationid UUID DEFAULT NULL,
    p_visibility varchar(20) DEFAULT NULL,
    p_forecastcompletiondate_clear boolean DEFAULT false,
    p_forecastcompletiondate TIMESTAMPTZ DEFAULT NULL,
    p_recurrencetemplateid_clear boolean DEFAULT false,
    p_recurrencetemplateid UUID DEFAULT NULL,
    p_recurrenceperiodkey_clear boolean DEFAULT false,
    p_recurrenceperiodkey varchar(40) DEFAULT NULL,
    p_configuration_clear boolean DEFAULT false,
    p_configuration TEXT DEFAULT NULL,
    p_projectid_clear boolean DEFAULT false,
    p_projectid UUID DEFAULT NULL
) RETURNS SETOF "__mj_bizappstasks"."vwTasks" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappstasks"."Task"
    SET
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "TypeID" = COALESCE(p_typeid, "TypeID"),
        "CategoryID" = CASE WHEN p_categoryid_clear = true THEN NULL ELSE COALESCE(p_categoryid, "CategoryID") END,
        "ParentID" = CASE WHEN p_parentid_clear = true THEN NULL ELSE COALESCE(p_parentid, "ParentID") END,
        "Status" = COALESCE(p_status, "Status"),
        "Priority" = COALESCE(p_priority, "Priority"),
        "StartedAt" = CASE WHEN p_startedat_clear = true THEN NULL ELSE COALESCE(p_startedat, "StartedAt") END,
        "DueAt" = CASE WHEN p_dueat_clear = true THEN NULL ELSE COALESCE(p_dueat, "DueAt") END,
        "CompletedAt" = CASE WHEN p_completedat_clear = true THEN NULL ELSE COALESCE(p_completedat, "CompletedAt") END,
        "HoursEstimated" = CASE WHEN p_hoursestimated_clear = true THEN NULL ELSE COALESCE(p_hoursestimated, "HoursEstimated") END,
        "HoursActual" = CASE WHEN p_hoursactual_clear = true THEN NULL ELSE COALESCE(p_hoursactual, "HoursActual") END,
        "PercentComplete" = COALESCE(p_percentcomplete, "PercentComplete"),
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "BlockedReason" = CASE WHEN p_blockedreason_clear = true THEN NULL ELSE COALESCE(p_blockedreason, "BlockedReason") END,
        "CompletionNotes" = CASE WHEN p_completionnotes_clear = true THEN NULL ELSE COALESCE(p_completionnotes, "CompletionNotes") END,
        "CreatedByPersonID" = CASE WHEN p_createdbypersonid_clear = true THEN NULL ELSE COALESCE(p_createdbypersonid, "CreatedByPersonID") END,
        "OverdueNotifiedAt" = CASE WHEN p_overduenotifiedat_clear = true THEN NULL ELSE COALESCE(p_overduenotifiedat, "OverdueNotifiedAt") END,
        "TaskTypeStatusID" = CASE WHEN p_tasktypestatusid_clear = true THEN NULL ELSE COALESCE(p_tasktypestatusid, "TaskTypeStatusID") END,
        "PredictedSLABreachProbability" = CASE WHEN p_predictedslabreachprobability_clear = true THEN NULL ELSE COALESCE(p_predictedslabreachprobability, "PredictedSLABreachProbability") END,
        "PredictedSLARiskBand" = CASE WHEN p_predictedslariskband_clear = true THEN NULL ELSE COALESCE(p_predictedslariskband, "PredictedSLARiskBand") END,
        "PredictedSLAScoredAt" = CASE WHEN p_predictedslascoredat_clear = true THEN NULL ELSE COALESCE(p_predictedslascoredat, "PredictedSLAScoredAt") END,
        "HealthStatus" = CASE WHEN p_healthstatus_clear = true THEN NULL ELSE COALESCE(p_healthstatus, "HealthStatus") END,
        "ConfidenceScore" = CASE WHEN p_confidencescore_clear = true THEN NULL ELSE COALESCE(p_confidencescore, "ConfidenceScore") END,
        "BaselineValue" = CASE WHEN p_baselinevalue_clear = true THEN NULL ELSE COALESCE(p_baselinevalue, "BaselineValue") END,
        "TargetValue" = CASE WHEN p_targetvalue_clear = true THEN NULL ELSE COALESCE(p_targetvalue, "TargetValue") END,
        "CurrentValue" = CASE WHEN p_currentvalue_clear = true THEN NULL ELSE COALESCE(p_currentvalue, "CurrentValue") END,
        "UnitOfMeasure" = CASE WHEN p_unitofmeasure_clear = true THEN NULL ELSE COALESCE(p_unitofmeasure, "UnitOfMeasure") END,
        "MetricDirection" = CASE WHEN p_metricdirection_clear = true THEN NULL ELSE COALESCE(p_metricdirection, "MetricDirection") END,
        "RollupWeight" = COALESCE(p_rollupweight, "RollupWeight"),
        "PlanningPeriod" = CASE WHEN p_planningperiod_clear = true THEN NULL ELSE COALESCE(p_planningperiod, "PlanningPeriod") END,
        "CheckInCadence" = CASE WHEN p_checkincadence_clear = true THEN NULL ELSE COALESCE(p_checkincadence, "CheckInCadence") END,
        "LastCheckInAt" = CASE WHEN p_lastcheckinat_clear = true THEN NULL ELSE COALESCE(p_lastcheckinat, "LastCheckInAt") END,
        "NextCheckInDueAt" = CASE WHEN p_nextcheckindueat_clear = true THEN NULL ELSE COALESCE(p_nextcheckindueat, "NextCheckInDueAt") END,
        "OrganizationID" = CASE WHEN p_organizationid_clear = true THEN NULL ELSE COALESCE(p_organizationid, "OrganizationID") END,
        "Visibility" = COALESCE(p_visibility, "Visibility"),
        "ForecastCompletionDate" = CASE WHEN p_forecastcompletiondate_clear = true THEN NULL ELSE COALESCE(p_forecastcompletiondate, "ForecastCompletionDate") END,
        "RecurrenceTemplateID" = CASE WHEN p_recurrencetemplateid_clear = true THEN NULL ELSE COALESCE(p_recurrencetemplateid, "RecurrenceTemplateID") END,
        "RecurrencePeriodKey" = CASE WHEN p_recurrenceperiodkey_clear = true THEN NULL ELSE COALESCE(p_recurrenceperiodkey, "RecurrencePeriodKey") END,
        "Configuration" = CASE WHEN p_configuration_clear = true THEN NULL ELSE COALESCE(p_configuration, "Configuration") END,
        "ProjectID" = CASE WHEN p_projectid_clear = true THEN NULL ELSE COALESCE(p_projectid, "ProjectID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappstasks"."vwTasks"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND p.proname = 'spUpdateTask'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappstasks"."Task" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spUpdateTask" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "Name", "Description", "TypeID", "CategoryID", "ParentID", "Status", "Priority", "StartedAt", "DueAt", "CompletedAt", "HoursEstimated", "HoursActual", "PercentComplete", "Sequence", "BlockedReason", "CompletionNotes", "CreatedByPersonID", "OverdueNotifiedAt", "TaskTypeStatusID", "PredictedSLABreachProbability", "PredictedSLARiskBand", "PredictedSLAScoredAt", "HealthStatus", "ConfidenceScore", "BaselineValue", "TargetValue", "CurrentValue", "UnitOfMeasure", "MetricDirection", "RollupWeight", "PlanningPeriod", "CheckInCadence", "LastCheckInAt", "NextCheckInDueAt", "OrganizationID", "Visibility", "ForecastCompletionDate", "RecurrenceTemplateID", "RecurrencePeriodKey", "Configuration", "ProjectID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spUpdateTask" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "Name", "Description", "TypeID", "CategoryID", "ParentID", "Status", "Priority", "StartedAt", "DueAt", "CompletedAt", "HoursEstimated", "HoursActual", "PercentComplete", "Sequence", "BlockedReason", "CompletionNotes", "CreatedByPersonID", "OverdueNotifiedAt", "TaskTypeStatusID", "PredictedSLABreachProbability", "PredictedSLARiskBand", "PredictedSLAScoredAt", "HealthStatus", "ConfidenceScore", "BaselineValue", "TargetValue", "CurrentValue", "UnitOfMeasure", "MetricDirection", "RollupWeight", "PlanningPeriod", "CheckInCadence", "LastCheckInAt", "NextCheckInDueAt", "OrganizationID", "Visibility", "ForecastCompletionDate", "RecurrenceTemplateID", "RecurrencePeriodKey", "Configuration", "ProjectID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spUpdateTask" TO "cdp_UI"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappstasks"."Task" TO "cdp_UI"';
        EXECUTE 'GRANT SELECT ("ID", "Name", "Description", "TypeID", "CategoryID", "ParentID", "Status", "Priority", "StartedAt", "DueAt", "CompletedAt", "HoursEstimated", "HoursActual", "PercentComplete", "Sequence", "BlockedReason", "CompletionNotes", "CreatedByPersonID", "OverdueNotifiedAt", "TaskTypeStatusID", "PredictedSLABreachProbability", "PredictedSLARiskBand", "PredictedSLAScoredAt", "HealthStatus", "ConfidenceScore", "BaselineValue", "TargetValue", "CurrentValue", "UnitOfMeasure", "MetricDirection", "RollupWeight", "PlanningPeriod", "CheckInCadence", "LastCheckInAt", "NextCheckInDueAt", "OrganizationID", "Visibility", "ForecastCompletionDate", "RecurrenceTemplateID", "RecurrencePeriodKey", "Configuration", "ProjectID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_UI"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the Task table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."fn_trg_update_task"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_task" ON "__mj_bizappstasks"."Task";

CREATE TRIGGER "trg_update_task"
BEFORE UPDATE ON "__mj_bizappstasks"."Task"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappstasks"."fn_trg_update_task"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Tasks: Tasks
-- Item: spDeleteTask
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR Task
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteTask'
               AND pronamespace = '__mj_bizappstasks'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappstasks"."spDeleteTask"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappstasks"."Task"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND p.proname = 'spDeleteTask'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappstasks"."Task" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappstasks"."Task" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spDeleteTask" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappstasks"."spDeleteTask" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappstasks"."Task" TO "cdp_Integration"';
    END IF;
END $$;
