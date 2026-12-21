-- @mj-pg-provenance: split-bake v1 source=V202612180201__v7.1.x__Task_View_RootParentID_From_Generated_View.sql source-sha256=2f65e96eb34dcb2fb4fd3d6697672941c1fa23b4782db0770ff6ade1b96a8bef mode=needs-hand-rebaked
-- ============================================================================
-- MemberJunction PostgreSQL Migration
-- Converted from SQL Server using TypeScript conversion pipeline
-- ============================================================================

-- Extensions
-- None required: UUID defaults use the built-in gen_random_uuid() (PostgreSQL 13+).

-- Schema
--
-- The schema name is emitted UNQUOTED, so PostgreSQL folds it to lowercase. That is deliberate and
-- self-consistent: everything downstream in a converted migration refers to it unquoted too, so
-- both definition and lookup land on the same folded name.
--
-- DOWNSTREAM NOTE for the build engineer: a PostgreSQL database that was populated by an EARLIER
-- converter — one that emitted a quoted, case-preserved name — already holds that mixed-case
-- schema: for a target named MySchema_Name, the quoted "MySchema_Name". Re-converting against
-- that database creates a SECOND, empty schema myschema_name rather than reusing the existing
-- one, because IF NOT EXISTS compares the folded name and finds no match. The repo's own committed
-- migrations-pg files are unaffected (the only quoted CREATE SCHEMAs there are the four pg_dump
-- baselines, which this path does not produce), so this is an open-app / downstream concern, not
-- one for this repo's Flyway history.
CREATE SCHEMA IF NOT EXISTS __mj_BizAppsTasks;
SET search_path TO __mj_BizAppsTasks, public;

-- Ensure backslashes in string literals are treated literally (not as escape sequences)
SET standard_conforming_strings = on;

-- NOTE: Earlier converter versions made INTEGER to BOOLEAN cast implicit by
-- modifying the system catalog so SS-style INSERT INTO bool_col VALUES (1)
-- would work. That modification required pg_catalog write privileges, which
-- managed PG (RDS, Aurora, Cloud SQL, Azure) does not grant. As of v5.30 all
-- bulk INSERTs are emitted with native TRUE/FALSE values directly, so the
-- cast modification is no longer needed. Removed to support managed-PG
-- installs out of the box.


-- ===================== DDL: Tables, PKs, Indexes =====================

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID" ON __mj_BizAppsTasks."MeetingLink" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID" ON __mj_BizAppsTasks."MeetingLink" ("SeriesID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingLink_EntityID" ON __mj_BizAppsTasks."MeetingLink" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingLink_RecordID" ON __mj_BizAppsTasks."MeetingLink" ("RecordID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID" ON __mj_BizAppsTasks."TaskAssignment" ("TaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID" ON __mj_BizAppsTasks."TaskAssignment" ("AssigneeEntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID" ON __mj_BizAppsTasks."TaskAssignment" ("AssigneeRecordID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID" ON __mj_BizAppsTasks."TaskAssignment" ("RoleID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID" ON __mj_BizAppsTasks."TaskAssignment" ("AssignedByPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskLink_TaskID" ON __mj_BizAppsTasks."TaskLink" ("TaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskLink_EntityID" ON __mj_BizAppsTasks."TaskLink" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskLink_RecordID" ON __mj_BizAppsTasks."TaskLink" ("RecordID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID" ON __mj_BizAppsTasks."TaskTimeEntryLink" ("TaskTimeEntryID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID" ON __mj_BizAppsTasks."TaskTimeEntryLink" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID" ON __mj_BizAppsTasks."TaskTimeEntryLink" ("RecordID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID" ON __mj_BizAppsTasks."TimeApprover" ("ApproverPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID" ON __mj_BizAppsTasks."TimeApprover" ("WorkerPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID" ON __mj_BizAppsTasks."TimeApprover" ("ScopeTaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID" ON __mj_BizAppsTasks."TimeApprover" ("ScopeEntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID" ON __mj_BizAppsTasks."TimeApprover" ("ScopeRecordID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID" ON __mj_BizAppsTasks."TimesheetLink" ("TimesheetID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID" ON __mj_BizAppsTasks."TimesheetLink" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID" ON __mj_BizAppsTasks."TimesheetLink" ("RecordID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID" ON __mj_BizAppsTasks."TimesheetSchedule" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID" ON __mj_BizAppsTasks."TimesheetSchedule" ("ScopeEntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID" ON __mj_BizAppsTasks."TimesheetSchedule" ("ScopeRecordID");


-- ===================== Helper Functions (fn*) =====================

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'fnTaskParentID_GetHierarchyMeta'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnTaskParentID_GetHierarchyMeta"(
    p_RecordID UUID,
    p_ParentID UUID
)
RETURNS TABLE("RootID" UUID, "Depth" INTEGER, "Path" TEXT, "IsLeaf" BOOLEAN, "ChildCount" INTEGER) AS $$
WITH RECURSIVE CTE_Ancestors AS (
        SELECT
            "ID",
            "ParentID",
            0 AS "Depth",
            CAST('/' || CAST("ID" AS VARCHAR(36)) || '/' AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."Task"
        WHERE
            "ID" = p_RecordID

        UNION ALL

        SELECT
            p."ID",
            p."ParentID",
            c."Depth" + 1 AS "Depth",
            CAST('/' || CAST(p."ID" AS VARCHAR(36)) || c."Path" AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."Task" p
        INNER JOIN
            CTE_Ancestors c ON p."ID" = c."ParentID"
        WHERE
            c."Depth" < 100
    )
    SELECT         a."ID" AS "RootID",
        a."Depth" AS "Depth",
        a."Path" AS "Path",
        CAST(CASE WHEN ch."ChildCount" > 0 THEN 0 ELSE 1 END AS BOOLEAN) AS "IsLeaf",
        ch."ChildCount" AS "ChildCount"
    FROM
        CTE_Ancestors a
    LEFT JOIN LATERAL (
        SELECT COUNT(1) AS "ChildCount"
        FROM __mj_BizAppsTasks."Task"
        WHERE "ParentID" = p_RecordID
    ) ch
    ON TRUE
    WHERE
        a."ParentID" IS NULL OR p_ParentID IS NULL
    ORDER BY
        a."Depth" DESC

LIMIT 1
$$ LANGUAGE sql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'fnTaskParentID_GetDescendants'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnTaskParentID_GetDescendants"(
    p_RootID UUID,
    p_MaxDepth INTEGER = NULL
)
RETURNS TABLE("ID" UUID, "Depth" INTEGER, "Path" TEXT, "IsLeaf" BOOLEAN, "ChildCount" INTEGER) AS $$
WITH RECURSIVE CTE_Descendants AS (
        SELECT
            "ID",
            "ParentID",
            0 AS "RelativeDepth",
            CAST('/' || CAST("ID" AS VARCHAR(36)) || '/' AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."Task"
        WHERE
            "ID" = p_RootID

        UNION ALL

        SELECT
            c."ID",
            c."ParentID",
            p."RelativeDepth" + 1 AS "RelativeDepth",
            CAST(p."Path" || CAST(c."ID" AS VARCHAR(36)) || '/' AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."Task" c
        INNER JOIN
            CTE_Descendants p ON c."ParentID" = p."ID"
        WHERE
            (p_MaxDepth IS NULL OR p."RelativeDepth" < p_MaxDepth)
            AND p."RelativeDepth" < 100
    )
    SELECT
        d."ID" AS "ID",
        d."RelativeDepth" AS "Depth",
        d."Path",
        CAST(CASE WHEN EXISTS (SELECT 1 FROM __mj_BizAppsTasks."Task" WHERE "ParentID" = d."ID") THEN 0 ELSE 1 END AS BOOLEAN) AS "IsLeaf",
        (SELECT COUNT(1) FROM __mj_BizAppsTasks."Task" WHERE "ParentID" = d."ID") AS "ChildCount"
    FROM
        CTE_Descendants d
$$ LANGUAGE sql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'fnTaskParentID_GetAncestors'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnTaskParentID_GetAncestors"(
    p_RecordID UUID
)
RETURNS TABLE("ID" UUID, "LevelUp" INTEGER, "Path" TEXT) AS $$
WITH RECURSIVE CTE_Ancestors AS (
        SELECT
            "ID",
            "ParentID",
            0 AS "LevelUp",
            CAST('/' || CAST("ID" AS VARCHAR(36)) || '/' AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."Task"
        WHERE
            "ID" = p_RecordID

        UNION ALL

        SELECT
            p."ID",
            p."ParentID",
            c."LevelUp" + 1 AS "LevelUp",
            CAST('/' || CAST(p."ID" AS VARCHAR(36)) || c."Path" AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."Task" p
        INNER JOIN
            CTE_Ancestors c ON p."ID" = c."ParentID"
        WHERE
            c."LevelUp" < 100
    )
    SELECT
        a."ID" AS "ID",
        a."LevelUp",
        a."Path"
    FROM
        CTE_Ancestors a
$$ LANGUAGE sql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'fnTaskParentID_GetRootID'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnTaskParentID_GetRootID"(
    p_RecordID UUID,
    p_ParentID UUID
)
RETURNS TABLE("RootID" UUID) AS $$
WITH RECURSIVE CTE_RootParent AS (
        SELECT
            "ID",
            "ParentID",
            "ID" AS "RootParentID",
            0 AS "Depth"
        FROM
            __mj_BizAppsTasks."Task"
        WHERE
            "ID" = COALESCE(p_ParentID, p_RecordID)

        UNION ALL

        SELECT
            c."ID",
            c."ParentID",
            c."ID" AS "RootParentID",
            p."Depth" + 1 AS "Depth"
        FROM
            __mj_BizAppsTasks."Task" c
        INNER JOIN
            CTE_RootParent p ON c."ID" = p."ParentID"
        WHERE
            p."Depth" < 100
    )
    SELECT         "RootParentID" AS RootID
    FROM
        CTE_RootParent
    WHERE
        "ParentID" IS NULL
    ORDER BY
        "RootParentID"

LIMIT 1
$$ LANGUAGE sql;


-- ===================== Views =====================

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappstasks';
  v_target_name CONSTANT TEXT := 'vwTaskAssignments';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskAssignments"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "MJEntity_AssigneeEntityID"."Name" AS "AssigneeEntity",
    "mjBizAppsTasksTaskRole_RoleID"."Name" AS "Role",
    "mjBizAppsCommonPerson_AssignedByPersonID"."DisplayName" AS "AssignedByPerson"
FROM
    __mj_BizAppsTasks."TaskAssignment" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_AssigneeEntityID"
  ON
    t."AssigneeEntityID" = "MJEntity_AssigneeEntityID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskRole" AS "mjBizAppsTasksTaskRole_RoleID"
  ON
    t."RoleID" = "mjBizAppsTasksTaskRole_RoleID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_AssignedByPersonID"
  ON
    t."AssignedByPersonID" = "mjBizAppsCommonPerson_AssignedByPersonID"."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappstasks';
  v_target_name CONSTANT TEXT := 'vwTasksGenerated';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTasksGenerated"
AS SELECT
    t.*,
    "mjBizAppsTasksTaskType_TypeID"."Name" AS "Type",
    "mjBizAppsTasksTaskCategory_CategoryID"."Name" AS "Category",
    "mjBizAppsTasksTask_ParentID"."Name" AS "Parent",
    "mjBizAppsCommonPerson_CreatedByPersonID"."DisplayName" AS "CreatedByPerson",
    "mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID"."Name" AS "TaskTypeStatus",
    "mjBizAppsCommonOrganization_OrganizationID"."Name" AS "Organization",
    "mjBizAppsTasksTaskTemplate_RecurrenceTemplateID"."Name" AS "RecurrenceTemplate",
    "hier_ParentID"."RootID" AS "RootParentID",
    "hier_ParentID"."Depth" AS "ParentIDDepth",
    "hier_ParentID"."Path" AS "ParentIDPath",
    "hier_ParentID"."IsLeaf" AS "ParentIDIsLeaf",
    "hier_ParentID"."ChildCount" AS "ParentIDChildCount"
FROM
    __mj_BizAppsTasks."Task" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskType" AS "mjBizAppsTasksTaskType_TypeID"
  ON
    t."TypeID" = "mjBizAppsTasksTaskType_TypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskCategory" AS "mjBizAppsTasksTaskCategory_CategoryID"
  ON
    t."CategoryID" = "mjBizAppsTasksTaskCategory_CategoryID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_ParentID"
  ON
    t."ParentID" = "mjBizAppsTasksTask_ParentID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_CreatedByPersonID"
  ON
    t."CreatedByPersonID" = "mjBizAppsCommonPerson_CreatedByPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskTypeStatus" AS "mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID"
  ON
    t."TaskTypeStatusID" = "mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Organization" AS "mjBizAppsCommonOrganization_OrganizationID"
  ON
    t."OrganizationID" = "mjBizAppsCommonOrganization_OrganizationID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskTemplate" AS "mjBizAppsTasksTaskTemplate_RecurrenceTemplateID"
  ON
    t."RecurrenceTemplateID" = "mjBizAppsTasksTaskTemplate_RecurrenceTemplateID"."ID"
LEFT JOIN LATERAL (SELECT * FROM __mj_BizAppsTasks."fnTaskParentID_GetHierarchyMeta"(t."ID", t."ParentID")) AS "hier_ParentID"
    ON TRUE$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappstasks';
  v_target_name CONSTANT TEXT := 'vwTaskDecisions';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskDecisions"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "mjBizAppsTasksTaskDecisionOutcome_OutcomeID"."Name" AS "Outcome",
    "mjBizAppsCommonPerson_DecidedByPersonID"."DisplayName" AS "DecidedByPerson",
    "mjBizAppsTasksTaskAssignment_TaskAssignmentID"."AssigneeLabel" AS "TaskAssignment"
FROM
    __mj_BizAppsTasks."TaskDecision" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskDecisionOutcome" AS "mjBizAppsTasksTaskDecisionOutcome_OutcomeID"
  ON
    t."OutcomeID" = "mjBizAppsTasksTaskDecisionOutcome_OutcomeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_DecidedByPersonID"
  ON
    t."DecidedByPersonID" = "mjBizAppsCommonPerson_DecidedByPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."TaskAssignment" AS "mjBizAppsTasksTaskAssignment_TaskAssignmentID"
  ON
    t."TaskAssignmentID" = "mjBizAppsTasksTaskAssignment_TaskAssignmentID"."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;

DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappstasks';
  v_target_name CONSTANT TEXT := 'vwTasks';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTasks"
AS SELECT
    g.*,
    CASE
        WHEN g."CompletedAt" IS NOT NULL AND g."DueAt" IS NOT NULL THEN
            CASE WHEN g."CompletedAt" > g."DueAt" THEN 'Breached' ELSE 'Met' END
        ELSE NULL
    END AS "IsSLABreached",
    CASE
        WHEN g."StartedAt" IS NOT NULL AND g."DueAt" IS NOT NULL THEN
            ((g."DueAt")::date - (g."StartedAt")::date)
        WHEN g."__mj_CreatedAt" IS NOT NULL AND g."DueAt" IS NOT NULL THEN
            ((g."DueAt")::date - (g."__mj_CreatedAt")::date)
        ELSE NULL
    END AS "LeadDays",
    COALESCE(a."AssignmentsCount", 0)                   AS "AssignmentsCount",
    COALESCE(c."CommentsCount", 0)                      AS "CommentsCount",
    COALESCE(te."LoggedMinutes", 0)                     AS "LoggedMinutes",
    COALESCE(ae."AgentRunCount", 0)                     AS "AgentRunCount",
    COALESCE(ae."AgentCost", CAST(0 AS DECIMAL(19, 8))) AS "AgentCost",
    COALESCE(ae."AgentTokens", 0)                       AS "AgentTokens"
FROM
    __mj_BizAppsTasks."vwTasksGenerated" AS g
LEFT OUTER JOIN (
    SELECT "TaskID", COUNT(*) AS "AssignmentsCount"
    FROM __mj_BizAppsTasks."TaskAssignment"
    GROUP BY "TaskID"
) AS a ON a."TaskID" = g."ID"
LEFT OUTER JOIN (
    SELECT "TaskID", COUNT(*) AS "CommentsCount"
    FROM __mj_BizAppsTasks."TaskComment"
    GROUP BY "TaskID"
) AS c ON c."TaskID" = g."ID"
LEFT OUTER JOIN (
    SELECT "TaskID", SUM("Minutes") AS "LoggedMinutes"
    FROM __mj_BizAppsTasks."TaskTimeEntry"
    GROUP BY "TaskID"
) AS "te" ON te."TaskID" = g."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."vwTaskRootAgentEffort" AS "ae"
    ON ae."TaskID" = g."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  -- Column list changed; need CASCADE. Preserve dependent views first.
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;


-- ===================== Stored Procedures (sp*) =====================

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingAgendaItemType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Code VARCHAR(50) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_IconClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_IconClass VARCHAR(100) DEFAULT NULL,
    IN p_DefaultDurationMinutes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultDurationMinutes INTEGER DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingAgendaItemTypes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingAgendaItemType"
            (
                "ID",
                "Name",
                "Code",
                "Description",
                "IconClass",
                "DefaultDurationMinutes",
                "IsActive",
                "Sequence"
            )
        VALUES
            (
                p_ID,
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, NULL) END,
                COALESCE(p_IsActive, TRUE),
                COALESCE(p_Sequence, 100)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingAgendaItemType"
            (
                "Name",
                "Code",
                "Description",
                "IconClass",
                "DefaultDurationMinutes",
                "IsActive",
                "Sequence"
            )
        VALUES
            (
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, NULL) END,
                COALESCE(p_IsActive, TRUE),
                COALESCE(p_Sequence, 100)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItemTypes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingAgendaItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem"(
    IN p_ID UUID DEFAULT NULL,
    IN p_MeetingID UUID DEFAULT NULL,
    IN p_ParentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentID UUID DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_Name VARCHAR(500) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TypeID UUID DEFAULT NULL,
    IN p_PresenterPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PresenterPersonID UUID DEFAULT NULL,
    IN p_DurationMinutes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DurationMinutes INTEGER DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_StartedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Outcome_Clear BOOLEAN DEFAULT FALSE,
    IN p_Outcome TEXT DEFAULT NULL,
    IN p_DeferredToMeetingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DeferredToMeetingID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingAgendaItems" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingAgendaItem"
            (
                "ID",
                "MeetingID",
                "ParentID",
                "Sequence",
                "Name",
                "Description",
                "TypeID",
                "PresenterPersonID",
                "DurationMinutes",
                "Status",
                "StartedAt",
                "EndedAt",
                "Outcome",
                "DeferredToMeetingID"
            )
        VALUES
            (
                p_ID,
                p_MeetingID,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                COALESCE(p_Sequence, 100),
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                CASE WHEN p_PresenterPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PresenterPersonID, NULL) END,
                CASE WHEN p_DurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DurationMinutes, NULL) END,
                COALESCE(p_Status, 'Planned'),
                CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, NULL) END,
                CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, NULL) END,
                CASE WHEN p_Outcome_Clear = TRUE THEN NULL ELSE COALESCE(p_Outcome, NULL) END,
                CASE WHEN p_DeferredToMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_DeferredToMeetingID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingAgendaItem"
            (
                "MeetingID",
                "ParentID",
                "Sequence",
                "Name",
                "Description",
                "TypeID",
                "PresenterPersonID",
                "DurationMinutes",
                "Status",
                "StartedAt",
                "EndedAt",
                "Outcome",
                "DeferredToMeetingID"
            )
        VALUES
            (
                p_MeetingID,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                COALESCE(p_Sequence, 100),
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                CASE WHEN p_PresenterPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PresenterPersonID, NULL) END,
                CASE WHEN p_DurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DurationMinutes, NULL) END,
                COALESCE(p_Status, 'Planned'),
                CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, NULL) END,
                CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, NULL) END,
                CASE WHEN p_Outcome_Clear = TRUE THEN NULL ELSE COALESCE(p_Outcome, NULL) END,
                CASE WHEN p_DeferredToMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_DeferredToMeetingID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItems" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingAttendee'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee"(
    IN p_ID UUID DEFAULT NULL,
    IN p_MeetingID UUID DEFAULT NULL,
    IN p_PersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_UserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_UserID UUID DEFAULT NULL,
    IN p_Email_Clear BOOLEAN DEFAULT FALSE,
    IN p_Email VARCHAR(255) DEFAULT NULL,
    IN p_DisplayName_Clear BOOLEAN DEFAULT FALSE,
    IN p_DisplayName VARCHAR(255) DEFAULT NULL,
    IN p_Role VARCHAR(20) DEFAULT NULL,
    IN p_ResponseStatus VARCHAR(20) DEFAULT NULL,
    IN p_RespondedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_RespondedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_AttendanceStatus VARCHAR(20) DEFAULT NULL,
    IN p_JoinedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_JoinedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_LeftAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LeftAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingAttendees" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingAttendee"
            (
                "ID",
                "MeetingID",
                "PersonID",
                "UserID",
                "Email",
                "DisplayName",
                "Role",
                "ResponseStatus",
                "RespondedAt",
                "AttendanceStatus",
                "JoinedAt",
                "LeftAt",
                "Notes"
            )
        VALUES
            (
                p_ID,
                p_MeetingID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                CASE WHEN p_UserID_Clear = TRUE THEN NULL ELSE COALESCE(p_UserID, NULL) END,
                CASE WHEN p_Email_Clear = TRUE THEN NULL ELSE COALESCE(p_Email, NULL) END,
                CASE WHEN p_DisplayName_Clear = TRUE THEN NULL ELSE COALESCE(p_DisplayName, NULL) END,
                COALESCE(p_Role, 'Required'),
                COALESCE(p_ResponseStatus, 'None'),
                CASE WHEN p_RespondedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_RespondedAt, NULL) END,
                COALESCE(p_AttendanceStatus, 'Unknown'),
                CASE WHEN p_JoinedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_JoinedAt, NULL) END,
                CASE WHEN p_LeftAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LeftAt, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingAttendee"
            (
                "MeetingID",
                "PersonID",
                "UserID",
                "Email",
                "DisplayName",
                "Role",
                "ResponseStatus",
                "RespondedAt",
                "AttendanceStatus",
                "JoinedAt",
                "LeftAt",
                "Notes"
            )
        VALUES
            (
                p_MeetingID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                CASE WHEN p_UserID_Clear = TRUE THEN NULL ELSE COALESCE(p_UserID, NULL) END,
                CASE WHEN p_Email_Clear = TRUE THEN NULL ELSE COALESCE(p_Email, NULL) END,
                CASE WHEN p_DisplayName_Clear = TRUE THEN NULL ELSE COALESCE(p_DisplayName, NULL) END,
                COALESCE(p_Role, 'Required'),
                COALESCE(p_ResponseStatus, 'None'),
                CASE WHEN p_RespondedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_RespondedAt, NULL) END,
                COALESCE(p_AttendanceStatus, 'Unknown'),
                CASE WHEN p_JoinedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_JoinedAt, NULL) END,
                CASE WHEN p_LeftAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LeftAt, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAttendees" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision"(
    IN p_ID UUID DEFAULT NULL,
    IN p_MeetingID UUID DEFAULT NULL,
    IN p_MeetingNoteID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MeetingNoteID UUID DEFAULT NULL,
    IN p_AgendaItemID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AgendaItemID UUID DEFAULT NULL,
    IN p_TranscriptSegmentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TranscriptSegmentID UUID DEFAULT NULL,
    IN p_Title VARCHAR(255) DEFAULT NULL,
    IN p_DecisionText TEXT DEFAULT NULL,
    IN p_Rationale_Clear BOOLEAN DEFAULT FALSE,
    IN p_Rationale TEXT DEFAULT NULL,
    IN p_OwnerPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OwnerPersonID UUID DEFAULT NULL,
    IN p_OwnerUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OwnerUserID UUID DEFAULT NULL,
    IN p_Scope VARCHAR(20) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_DecidedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecidedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PassageRef_Clear BOOLEAN DEFAULT FALSE,
    IN p_PassageRef VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingDecisions" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingDecision"
            (
                "ID",
                "MeetingID",
                "MeetingNoteID",
                "AgendaItemID",
                "TranscriptSegmentID",
                "Title",
                "DecisionText",
                "Rationale",
                "OwnerPersonID",
                "OwnerUserID",
                "Scope",
                "Status",
                "DecidedAt",
                "PassageRef"
            )
        VALUES
            (
                p_ID,
                p_MeetingID,
                CASE WHEN p_MeetingNoteID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingNoteID, NULL) END,
                CASE WHEN p_AgendaItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaItemID, NULL) END,
                CASE WHEN p_TranscriptSegmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptSegmentID, NULL) END,
                p_Title,
                p_DecisionText,
                CASE WHEN p_Rationale_Clear = TRUE THEN NULL ELSE COALESCE(p_Rationale, NULL) END,
                CASE WHEN p_OwnerPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerPersonID, NULL) END,
                CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, NULL) END,
                COALESCE(p_Scope, 'Private'),
                COALESCE(p_Status, 'Confirmed'),
                CASE WHEN p_DecidedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedAt, NULL) END,
                CASE WHEN p_PassageRef_Clear = TRUE THEN NULL ELSE COALESCE(p_PassageRef, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingDecision"
            (
                "MeetingID",
                "MeetingNoteID",
                "AgendaItemID",
                "TranscriptSegmentID",
                "Title",
                "DecisionText",
                "Rationale",
                "OwnerPersonID",
                "OwnerUserID",
                "Scope",
                "Status",
                "DecidedAt",
                "PassageRef"
            )
        VALUES
            (
                p_MeetingID,
                CASE WHEN p_MeetingNoteID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingNoteID, NULL) END,
                CASE WHEN p_AgendaItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaItemID, NULL) END,
                CASE WHEN p_TranscriptSegmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptSegmentID, NULL) END,
                p_Title,
                p_DecisionText,
                CASE WHEN p_Rationale_Clear = TRUE THEN NULL ELSE COALESCE(p_Rationale, NULL) END,
                CASE WHEN p_OwnerPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerPersonID, NULL) END,
                CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, NULL) END,
                COALESCE(p_Scope, 'Private'),
                COALESCE(p_Status, 'Confirmed'),
                CASE WHEN p_DecidedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedAt, NULL) END,
                CASE WHEN p_PassageRef_Clear = TRUE THEN NULL ELSE COALESCE(p_PassageRef, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingDecisions" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingLink"(
    IN p_ID UUID DEFAULT NULL,
    IN p_MeetingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MeetingID UUID DEFAULT NULL,
    IN p_SeriesID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SeriesID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingLinks" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingLink"
            (
                "ID",
                "MeetingID",
                "SeriesID",
                "EntityID",
                "RecordID",
                "Description"
            )
        VALUES
            (
                p_ID,
                CASE WHEN p_MeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingID, NULL) END,
                CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, NULL) END,
                p_EntityID,
                p_RecordID,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingLink"
            (
                "MeetingID",
                "SeriesID",
                "EntityID",
                "RecordID",
                "Description"
            )
        VALUES
            (
                CASE WHEN p_MeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingID, NULL) END,
                CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, NULL) END,
                p_EntityID,
                p_RecordID,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingLinks" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingNote'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingNote"(
    IN p_ID UUID DEFAULT NULL,
    IN p_MeetingID UUID DEFAULT NULL,
    IN p_AgendaItemID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AgendaItemID UUID DEFAULT NULL,
    IN p_Kind VARCHAR(20) DEFAULT NULL,
    IN p_Title_Clear BOOLEAN DEFAULT FALSE,
    IN p_Title VARCHAR(255) DEFAULT NULL,
    IN p_Body TEXT DEFAULT NULL,
    IN p_Source VARCHAR(20) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_AuthorPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AuthorPersonID UUID DEFAULT NULL,
    IN p_AIPromptRunID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AIPromptRunID UUID DEFAULT NULL,
    IN p_ProposedTasks_Clear BOOLEAN DEFAULT FALSE,
    IN p_ProposedTasks TEXT DEFAULT NULL,
    IN p_ArtifactID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ArtifactID UUID DEFAULT NULL,
    IN p_Scope VARCHAR(20) DEFAULT NULL,
    IN p_OwnerUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OwnerUserID UUID DEFAULT NULL,
    IN p_TranscriptID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TranscriptID UUID DEFAULT NULL,
    IN p_PublishedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PublishedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PublishedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PublishedByUserID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingNotes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingNote"
            (
                "ID",
                "MeetingID",
                "AgendaItemID",
                "Kind",
                "Title",
                "Body",
                "Source",
                "Status",
                "AuthorPersonID",
                "AIPromptRunID",
                "ProposedTasks",
                "ArtifactID",
                "Scope",
                "OwnerUserID",
                "TranscriptID",
                "PublishedAt",
                "PublishedByUserID"
            )
        VALUES
            (
                p_ID,
                p_MeetingID,
                CASE WHEN p_AgendaItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaItemID, NULL) END,
                COALESCE(p_Kind, 'Notes'),
                CASE WHEN p_Title_Clear = TRUE THEN NULL ELSE COALESCE(p_Title, NULL) END,
                p_Body,
                COALESCE(p_Source, 'Manual'),
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_AuthorPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorPersonID, NULL) END,
                CASE WHEN p_AIPromptRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AIPromptRunID, NULL) END,
                CASE WHEN p_ProposedTasks_Clear = TRUE THEN NULL ELSE COALESCE(p_ProposedTasks, NULL) END,
                CASE WHEN p_ArtifactID_Clear = TRUE THEN NULL ELSE COALESCE(p_ArtifactID, NULL) END,
                COALESCE(p_Scope, 'Private'),
                CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, NULL) END,
                CASE WHEN p_TranscriptID_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptID, NULL) END,
                CASE WHEN p_PublishedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PublishedAt, NULL) END,
                CASE WHEN p_PublishedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PublishedByUserID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingNote"
            (
                "MeetingID",
                "AgendaItemID",
                "Kind",
                "Title",
                "Body",
                "Source",
                "Status",
                "AuthorPersonID",
                "AIPromptRunID",
                "ProposedTasks",
                "ArtifactID",
                "Scope",
                "OwnerUserID",
                "TranscriptID",
                "PublishedAt",
                "PublishedByUserID"
            )
        VALUES
            (
                p_MeetingID,
                CASE WHEN p_AgendaItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaItemID, NULL) END,
                COALESCE(p_Kind, 'Notes'),
                CASE WHEN p_Title_Clear = TRUE THEN NULL ELSE COALESCE(p_Title, NULL) END,
                p_Body,
                COALESCE(p_Source, 'Manual'),
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_AuthorPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorPersonID, NULL) END,
                CASE WHEN p_AIPromptRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AIPromptRunID, NULL) END,
                CASE WHEN p_ProposedTasks_Clear = TRUE THEN NULL ELSE COALESCE(p_ProposedTasks, NULL) END,
                CASE WHEN p_ArtifactID_Clear = TRUE THEN NULL ELSE COALESCE(p_ArtifactID, NULL) END,
                COALESCE(p_Scope, 'Private'),
                CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, NULL) END,
                CASE WHEN p_TranscriptID_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptID, NULL) END,
                CASE WHEN p_PublishedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PublishedAt, NULL) END,
                CASE WHEN p_PublishedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PublishedByUserID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingNotes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingSeries'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TypeID UUID DEFAULT NULL,
    IN p_OrganizerPersonID UUID DEFAULT NULL,
    IN p_RecurrenceRule VARCHAR(500) DEFAULT NULL,
    IN p_TimeZone VARCHAR(64) DEFAULT NULL,
    IN p_FirstStartsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DurationMinutes INTEGER DEFAULT NULL,
    IN p_LocationType VARCHAR(20) DEFAULT NULL,
    IN p_Location_Clear BOOLEAN DEFAULT FALSE,
    IN p_Location VARCHAR(500) DEFAULT NULL,
    IN p_Visibility VARCHAR(20) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_MaterializedThrough_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaterializedThrough TIMESTAMPTZ DEFAULT NULL,
    IN p_CreatedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CreatedByPersonID UUID DEFAULT NULL,
    IN p_MeetingProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MeetingProviderID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingSeries" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingSeries"
            (
                "ID",
                "Name",
                "Description",
                "TypeID",
                "OrganizerPersonID",
                "RecurrenceRule",
                "TimeZone",
                "FirstStartsAt",
                "DurationMinutes",
                "LocationType",
                "Location",
                "Visibility",
                "Status",
                "MaterializedThrough",
                "CreatedByPersonID",
                "MeetingProviderID"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                p_OrganizerPersonID,
                p_RecurrenceRule,
                p_TimeZone,
                p_FirstStartsAt,
                p_DurationMinutes,
                COALESCE(p_LocationType, 'Virtual'),
                CASE WHEN p_Location_Clear = TRUE THEN NULL ELSE COALESCE(p_Location, NULL) END,
                COALESCE(p_Visibility, 'Standard'),
                COALESCE(p_Status, 'Active'),
                CASE WHEN p_MaterializedThrough_Clear = TRUE THEN NULL ELSE COALESCE(p_MaterializedThrough, NULL) END,
                CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, NULL) END,
                CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingSeries"
            (
                "Name",
                "Description",
                "TypeID",
                "OrganizerPersonID",
                "RecurrenceRule",
                "TimeZone",
                "FirstStartsAt",
                "DurationMinutes",
                "LocationType",
                "Location",
                "Visibility",
                "Status",
                "MaterializedThrough",
                "CreatedByPersonID",
                "MeetingProviderID"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                p_OrganizerPersonID,
                p_RecurrenceRule,
                p_TimeZone,
                p_FirstStartsAt,
                p_DurationMinutes,
                COALESCE(p_LocationType, 'Virtual'),
                CASE WHEN p_Location_Clear = TRUE THEN NULL ELSE COALESCE(p_Location, NULL) END,
                COALESCE(p_Visibility, 'Standard'),
                COALESCE(p_Status, 'Active'),
                CASE WHEN p_MaterializedThrough_Clear = TRUE THEN NULL ELSE COALESCE(p_MaterializedThrough, NULL) END,
                CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, NULL) END,
                CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeries" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingSeriesAttendee'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee"(
    IN p_ID UUID DEFAULT NULL,
    IN p_SeriesID UUID DEFAULT NULL,
    IN p_PersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_UserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_UserID UUID DEFAULT NULL,
    IN p_Email_Clear BOOLEAN DEFAULT FALSE,
    IN p_Email VARCHAR(255) DEFAULT NULL,
    IN p_DisplayName_Clear BOOLEAN DEFAULT FALSE,
    IN p_DisplayName VARCHAR(255) DEFAULT NULL,
    IN p_Role VARCHAR(20) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingSeriesAttendees" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingSeriesAttendee"
            (
                "ID",
                "SeriesID",
                "PersonID",
                "UserID",
                "Email",
                "DisplayName",
                "Role"
            )
        VALUES
            (
                p_ID,
                p_SeriesID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                CASE WHEN p_UserID_Clear = TRUE THEN NULL ELSE COALESCE(p_UserID, NULL) END,
                CASE WHEN p_Email_Clear = TRUE THEN NULL ELSE COALESCE(p_Email, NULL) END,
                CASE WHEN p_DisplayName_Clear = TRUE THEN NULL ELSE COALESCE(p_DisplayName, NULL) END,
                COALESCE(p_Role, 'Required')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingSeriesAttendee"
            (
                "SeriesID",
                "PersonID",
                "UserID",
                "Email",
                "DisplayName",
                "Role"
            )
        VALUES
            (
                p_SeriesID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                CASE WHEN p_UserID_Clear = TRUE THEN NULL ELSE COALESCE(p_UserID, NULL) END,
                CASE WHEN p_Email_Clear = TRUE THEN NULL ELSE COALESCE(p_Email, NULL) END,
                CASE WHEN p_DisplayName_Clear = TRUE THEN NULL ELSE COALESCE(p_DisplayName, NULL) END,
                COALESCE(p_Role, 'Required')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeriesAttendees" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingTranscript'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript"(
    IN p_ID UUID DEFAULT NULL,
    IN p_MeetingID UUID DEFAULT NULL,
    IN p_TranscriptID UUID DEFAULT NULL,
    IN p_NotetakerSessionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_NotetakerSessionID UUID DEFAULT NULL,
    IN p_IsPrimary BOOLEAN DEFAULT NULL,
    IN p_LinkedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_LinkedByUserID UUID DEFAULT NULL,
    IN p_LinkedAt TIMESTAMPTZ DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingTranscripts" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingTranscript"
            (
                "ID",
                "MeetingID",
                "TranscriptID",
                "NotetakerSessionID",
                "IsPrimary",
                "LinkedByUserID",
                "LinkedAt"
            )
        VALUES
            (
                p_ID,
                p_MeetingID,
                p_TranscriptID,
                CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, NULL) END,
                COALESCE(p_IsPrimary, FALSE),
                CASE WHEN p_LinkedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_LinkedByUserID, NULL) END,
                COALESCE(p_LinkedAt, NOW())
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingTranscript"
            (
                "MeetingID",
                "TranscriptID",
                "NotetakerSessionID",
                "IsPrimary",
                "LinkedByUserID",
                "LinkedAt"
            )
        VALUES
            (
                p_MeetingID,
                p_TranscriptID,
                CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, NULL) END,
                COALESCE(p_IsPrimary, FALSE),
                CASE WHEN p_LinkedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_LinkedByUserID, NULL) END,
                COALESCE(p_LinkedAt, NOW())
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTranscripts" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeetingType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeetingType"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Code VARCHAR(50) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_IconClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_IconClass VARCHAR(100) DEFAULT NULL,
    IN p_DefaultDurationMinutes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultDurationMinutes INTEGER DEFAULT NULL,
    IN p_DefaultLocationType_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultLocationType VARCHAR(20) DEFAULT NULL,
    IN p_DefaultVisibility_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultVisibility VARCHAR(20) DEFAULT NULL,
    IN p_AgendaTemplate_Clear BOOLEAN DEFAULT FALSE,
    IN p_AgendaTemplate TEXT DEFAULT NULL,
    IN p_NotesPromptID_Clear BOOLEAN DEFAULT FALSE,
    IN p_NotesPromptID UUID DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_DefaultMeetingProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultMeetingProviderID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetingTypes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."MeetingType"
            (
                "ID",
                "Name",
                "Code",
                "Description",
                "IconClass",
                "DefaultDurationMinutes",
                "DefaultLocationType",
                "DefaultVisibility",
                "AgendaTemplate",
                "NotesPromptID",
                "IsActive",
                "Sequence",
                "DefaultMeetingProviderID"
            )
        VALUES
            (
                p_ID,
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, NULL) END,
                CASE WHEN p_DefaultLocationType_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultLocationType, NULL) END,
                CASE WHEN p_DefaultVisibility_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultVisibility, NULL) END,
                CASE WHEN p_AgendaTemplate_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaTemplate, NULL) END,
                CASE WHEN p_NotesPromptID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotesPromptID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                COALESCE(p_Sequence, 100),
                CASE WHEN p_DefaultMeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultMeetingProviderID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."MeetingType"
            (
                "Name",
                "Code",
                "Description",
                "IconClass",
                "DefaultDurationMinutes",
                "DefaultLocationType",
                "DefaultVisibility",
                "AgendaTemplate",
                "NotesPromptID",
                "IsActive",
                "Sequence",
                "DefaultMeetingProviderID"
            )
        VALUES
            (
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, NULL) END,
                CASE WHEN p_DefaultLocationType_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultLocationType, NULL) END,
                CASE WHEN p_DefaultVisibility_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultVisibility, NULL) END,
                CASE WHEN p_AgendaTemplate_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaTemplate, NULL) END,
                CASE WHEN p_NotesPromptID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotesPromptID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                COALESCE(p_Sequence, 100),
                CASE WHEN p_DefaultMeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultMeetingProviderID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTypes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateMeeting'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateMeeting"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TypeID UUID DEFAULT NULL,
    IN p_SeriesID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SeriesID UUID DEFAULT NULL,
    IN p_OccurrenceStartsAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_OccurrenceStartsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_StartsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_TimeZone VARCHAR(64) DEFAULT NULL,
    IN p_LocationType VARCHAR(20) DEFAULT NULL,
    IN p_Location_Clear BOOLEAN DEFAULT FALSE,
    IN p_Location VARCHAR(500) DEFAULT NULL,
    IN p_VideoMeetingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_VideoMeetingID VARCHAR(255) DEFAULT NULL,
    IN p_VideoJoinURL_Clear BOOLEAN DEFAULT FALSE,
    IN p_VideoJoinURL VARCHAR(1000) DEFAULT NULL,
    IN p_DialInDetails_Clear BOOLEAN DEFAULT FALSE,
    IN p_DialInDetails VARCHAR(1000) DEFAULT NULL,
    IN p_OrganizerPersonID UUID DEFAULT NULL,
    IN p_Visibility VARCHAR(20) DEFAULT NULL,
    IN p_ActualStartedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ActualStartedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ActualEndedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ActualEndedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CancelledAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelledAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CancellationReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancellationReason VARCHAR(500) DEFAULT NULL,
    IN p_VideoRecordingURL_Clear BOOLEAN DEFAULT FALSE,
    IN p_VideoRecordingURL VARCHAR(1000) DEFAULT NULL,
    IN p_CreatedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CreatedByPersonID UUID DEFAULT NULL,
    IN p_TranscriptFetchStatus VARCHAR(20) DEFAULT NULL,
    IN p_TranscriptFetchAttempts INTEGER DEFAULT NULL,
    IN p_TranscriptNextRetryAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_TranscriptNextRetryAt TIMESTAMPTZ DEFAULT NULL,
    IN p_TranscriptLastAttemptAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_TranscriptLastAttemptAt TIMESTAMPTZ DEFAULT NULL,
    IN p_TranscriptLastError_Clear BOOLEAN DEFAULT FALSE,
    IN p_TranscriptLastError TEXT DEFAULT NULL,
    IN p_NotetakerSessionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_NotetakerSessionID UUID DEFAULT NULL,
    IN p_MeetingProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_MeetingProviderID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwMeetings" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."Meeting"
            (
                "ID",
                "Name",
                "Description",
                "TypeID",
                "SeriesID",
                "OccurrenceStartsAt",
                "Status",
                "StartsAt",
                "EndsAt",
                "TimeZone",
                "LocationType",
                "Location",
                "VideoMeetingID",
                "VideoJoinURL",
                "DialInDetails",
                "OrganizerPersonID",
                "Visibility",
                "ActualStartedAt",
                "ActualEndedAt",
                "CancelledAt",
                "CancellationReason",
                "VideoRecordingURL",
                "CreatedByPersonID",
                "TranscriptFetchStatus",
                "TranscriptFetchAttempts",
                "TranscriptNextRetryAt",
                "TranscriptLastAttemptAt",
                "TranscriptLastError",
                "NotetakerSessionID",
                "MeetingProviderID"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, NULL) END,
                CASE WHEN p_OccurrenceStartsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurrenceStartsAt, NULL) END,
                COALESCE(p_Status, 'Scheduled'),
                p_StartsAt,
                p_EndsAt,
                p_TimeZone,
                COALESCE(p_LocationType, 'Virtual'),
                CASE WHEN p_Location_Clear = TRUE THEN NULL ELSE COALESCE(p_Location, NULL) END,
                CASE WHEN p_VideoMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoMeetingID, NULL) END,
                CASE WHEN p_VideoJoinURL_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoJoinURL, NULL) END,
                CASE WHEN p_DialInDetails_Clear = TRUE THEN NULL ELSE COALESCE(p_DialInDetails, NULL) END,
                p_OrganizerPersonID,
                COALESCE(p_Visibility, 'Standard'),
                CASE WHEN p_ActualStartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ActualStartedAt, NULL) END,
                CASE WHEN p_ActualEndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ActualEndedAt, NULL) END,
                CASE WHEN p_CancelledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelledAt, NULL) END,
                CASE WHEN p_CancellationReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancellationReason, NULL) END,
                CASE WHEN p_VideoRecordingURL_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoRecordingURL, NULL) END,
                CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, NULL) END,
                COALESCE(p_TranscriptFetchStatus, 'Not Started'),
                COALESCE(p_TranscriptFetchAttempts, 0),
                CASE WHEN p_TranscriptNextRetryAt_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptNextRetryAt, NULL) END,
                CASE WHEN p_TranscriptLastAttemptAt_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptLastAttemptAt, NULL) END,
                CASE WHEN p_TranscriptLastError_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptLastError, NULL) END,
                CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, NULL) END,
                CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."Meeting"
            (
                "Name",
                "Description",
                "TypeID",
                "SeriesID",
                "OccurrenceStartsAt",
                "Status",
                "StartsAt",
                "EndsAt",
                "TimeZone",
                "LocationType",
                "Location",
                "VideoMeetingID",
                "VideoJoinURL",
                "DialInDetails",
                "OrganizerPersonID",
                "Visibility",
                "ActualStartedAt",
                "ActualEndedAt",
                "CancelledAt",
                "CancellationReason",
                "VideoRecordingURL",
                "CreatedByPersonID",
                "TranscriptFetchStatus",
                "TranscriptFetchAttempts",
                "TranscriptNextRetryAt",
                "TranscriptLastAttemptAt",
                "TranscriptLastError",
                "NotetakerSessionID",
                "MeetingProviderID"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, NULL) END,
                CASE WHEN p_OccurrenceStartsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurrenceStartsAt, NULL) END,
                COALESCE(p_Status, 'Scheduled'),
                p_StartsAt,
                p_EndsAt,
                p_TimeZone,
                COALESCE(p_LocationType, 'Virtual'),
                CASE WHEN p_Location_Clear = TRUE THEN NULL ELSE COALESCE(p_Location, NULL) END,
                CASE WHEN p_VideoMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoMeetingID, NULL) END,
                CASE WHEN p_VideoJoinURL_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoJoinURL, NULL) END,
                CASE WHEN p_DialInDetails_Clear = TRUE THEN NULL ELSE COALESCE(p_DialInDetails, NULL) END,
                p_OrganizerPersonID,
                COALESCE(p_Visibility, 'Standard'),
                CASE WHEN p_ActualStartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ActualStartedAt, NULL) END,
                CASE WHEN p_ActualEndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ActualEndedAt, NULL) END,
                CASE WHEN p_CancelledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelledAt, NULL) END,
                CASE WHEN p_CancellationReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancellationReason, NULL) END,
                CASE WHEN p_VideoRecordingURL_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoRecordingURL, NULL) END,
                CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, NULL) END,
                COALESCE(p_TranscriptFetchStatus, 'Not Started'),
                COALESCE(p_TranscriptFetchAttempts, 0),
                CASE WHEN p_TranscriptNextRetryAt_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptNextRetryAt, NULL) END,
                CASE WHEN p_TranscriptLastAttemptAt_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptLastAttemptAt, NULL) END,
                CASE WHEN p_TranscriptLastError_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptLastError, NULL) END,
                CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, NULL) END,
                CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetings" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskActivity'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskActivity"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_PersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_ActivityType VARCHAR(50) DEFAULT NULL,
    IN p_PreviousValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_PreviousValue VARCHAR(500) DEFAULT NULL,
    IN p_NewValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_NewValue VARCHAR(500) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL
)
RETURNS SETOF RECORD AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskActivity"
            (
                "ID",
                "TaskID",
                "PersonID",
                "ActivityType",
                "PreviousValue",
                "NewValue",
                "Description"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                p_ActivityType,
                CASE WHEN p_PreviousValue_Clear = TRUE THEN NULL ELSE COALESCE(p_PreviousValue, NULL) END,
                CASE WHEN p_NewValue_Clear = TRUE THEN NULL ELSE COALESCE(p_NewValue, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskActivity"
            (
                "TaskID",
                "PersonID",
                "ActivityType",
                "PreviousValue",
                "NewValue",
                "Description"
            )
        VALUES
            (
                p_TaskID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                p_ActivityType,
                CASE WHEN p_PreviousValue_Clear = TRUE THEN NULL ELSE COALESCE(p_PreviousValue, NULL) END,
                CASE WHEN p_NewValue_Clear = TRUE THEN NULL ELSE COALESCE(p_NewValue, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    SELECT "ID", "__mj_CreatedAt", "__mj_UpdatedAt" FROM __mj_BizAppsTasks."TaskActivity" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskAgentRun'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_AIAgentRunID UUID DEFAULT NULL,
    IN p_Role VARCHAR(30) DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskAgentRuns" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskAgentRun"
            (
                "ID",
                "TaskID",
                "AIAgentRunID",
                "Role",
                "Notes"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_AIAgentRunID,
                COALESCE(p_Role, 'Executed'),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskAgentRun"
            (
                "TaskID",
                "AIAgentRunID",
                "Role",
                "Notes"
            )
        VALUES
            (
                p_TaskID,
                p_AIAgentRunID,
                COALESCE(p_Role, 'Executed'),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAgentRuns" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskAssignment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_AssigneeEntityID UUID DEFAULT NULL,
    IN p_AssigneeRecordID VARCHAR(450) DEFAULT NULL,
    IN p_RoleID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RoleID UUID DEFAULT NULL,
    IN p_RoleNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_RoleNotes VARCHAR(255) DEFAULT NULL,
    IN p_Status VARCHAR(50) DEFAULT NULL,
    IN p_AssignedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AssignedByPersonID UUID DEFAULT NULL,
    IN p_AssignedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HideAssigneeIdentity BOOLEAN DEFAULT NULL,
    IN p_AssigneeLabel_Clear BOOLEAN DEFAULT FALSE,
    IN p_AssigneeLabel VARCHAR(100) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskAssignments" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskAssignment"
            (
                "ID",
                "TaskID",
                "AssigneeEntityID",
                "AssigneeRecordID",
                "RoleID",
                "RoleNotes",
                "Status",
                "AssignedByPersonID",
                "AssignedAt",
                "HideAssigneeIdentity",
                "AssigneeLabel"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_AssigneeEntityID,
                p_AssigneeRecordID,
                CASE WHEN p_RoleID_Clear = TRUE THEN NULL ELSE COALESCE(p_RoleID, NULL) END,
                CASE WHEN p_RoleNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_RoleNotes, NULL) END,
                COALESCE(p_Status, 'Pending'),
                CASE WHEN p_AssignedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AssignedByPersonID, NULL) END,
                COALESCE(p_AssignedAt, NOW()),
                COALESCE(p_HideAssigneeIdentity, FALSE),
                CASE WHEN p_AssigneeLabel_Clear = TRUE THEN NULL ELSE COALESCE(p_AssigneeLabel, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskAssignment"
            (
                "TaskID",
                "AssigneeEntityID",
                "AssigneeRecordID",
                "RoleID",
                "RoleNotes",
                "Status",
                "AssignedByPersonID",
                "AssignedAt",
                "HideAssigneeIdentity",
                "AssigneeLabel"
            )
        VALUES
            (
                p_TaskID,
                p_AssigneeEntityID,
                p_AssigneeRecordID,
                CASE WHEN p_RoleID_Clear = TRUE THEN NULL ELSE COALESCE(p_RoleID, NULL) END,
                CASE WHEN p_RoleNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_RoleNotes, NULL) END,
                COALESCE(p_Status, 'Pending'),
                CASE WHEN p_AssignedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AssignedByPersonID, NULL) END,
                COALESCE(p_AssignedAt, NOW()),
                COALESCE(p_HideAssigneeIdentity, FALSE),
                CASE WHEN p_AssigneeLabel_Clear = TRUE THEN NULL ELSE COALESCE(p_AssigneeLabel, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAssignments" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskAssignment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_AssigneeEntityID UUID DEFAULT NULL,
    IN p_AssigneeRecordID VARCHAR(450) DEFAULT NULL,
    IN p_RoleID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RoleID UUID DEFAULT NULL,
    IN p_RoleNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_RoleNotes VARCHAR(255) DEFAULT NULL,
    IN p_Status VARCHAR(50) DEFAULT NULL,
    IN p_AssignedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AssignedByPersonID UUID DEFAULT NULL,
    IN p_AssignedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HideAssigneeIdentity BOOLEAN DEFAULT NULL,
    IN p_AssigneeLabel_Clear BOOLEAN DEFAULT FALSE,
    IN p_AssigneeLabel VARCHAR(100) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskAssignments" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskAssignment"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "AssigneeEntityID" = COALESCE(p_AssigneeEntityID, "AssigneeEntityID"),
        "AssigneeRecordID" = COALESCE(p_AssigneeRecordID, "AssigneeRecordID"),
        "RoleID" = CASE WHEN p_RoleID_Clear = TRUE THEN NULL ELSE COALESCE(p_RoleID, "RoleID") END,
        "RoleNotes" = CASE WHEN p_RoleNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_RoleNotes, "RoleNotes") END,
        "Status" = COALESCE(p_Status, "Status"),
        "AssignedByPersonID" = CASE WHEN p_AssignedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AssignedByPersonID, "AssignedByPersonID") END,
        "AssignedAt" = COALESCE(p_AssignedAt, "AssignedAt"),
        "HideAssigneeIdentity" = COALESCE(p_HideAssigneeIdentity, "HideAssigneeIdentity"),
        "AssigneeLabel" = CASE WHEN p_AssigneeLabel_Clear = TRUE THEN NULL ELSE COALESCE(p_AssigneeLabel, "AssigneeLabel") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAssignments" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAssignments" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskAssignment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskAssignment"
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskCategory'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskCategory"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_ParentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentID UUID DEFAULT NULL,
    IN p_ColorCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_ColorCode VARCHAR(20) DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL,
    IN p_OrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrganizationID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskCategories" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskCategory"
            (
                "ID",
                "Name",
                "Description",
                "ParentID",
                "ColorCode",
                "Sequence",
                "IsActive",
                "OrganizationID"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                CASE WHEN p_ColorCode_Clear = TRUE THEN NULL ELSE COALESCE(p_ColorCode, NULL) END,
                COALESCE(p_Sequence, 100),
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskCategory"
            (
                "Name",
                "Description",
                "ParentID",
                "ColorCode",
                "Sequence",
                "IsActive",
                "OrganizationID"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                CASE WHEN p_ColorCode_Clear = TRUE THEN NULL ELSE COALESCE(p_ColorCode, NULL) END,
                COALESCE(p_Sequence, 100),
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskCategories" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskCheckIn'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_AuthorPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AuthorPersonID UUID DEFAULT NULL,
    IN p_AuthorUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AuthorUserID UUID DEFAULT NULL,
    IN p_ReportedByAIAgentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReportedByAIAgentID UUID DEFAULT NULL,
    IN p_CheckInAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HealthStatus VARCHAR(20) DEFAULT NULL,
    IN p_ConfidenceScore_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfidenceScore INTEGER DEFAULT NULL,
    IN p_PreviousValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_PreviousValue NUMERIC(18,4) DEFAULT NULL,
    IN p_NewValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_NewValue NUMERIC(18,4) DEFAULT NULL,
    IN p_PercentComplete_Clear BOOLEAN DEFAULT FALSE,
    IN p_PercentComplete INTEGER DEFAULT NULL,
    IN p_Summary TEXT DEFAULT NULL,
    IN p_Blockers_Clear BOOLEAN DEFAULT FALSE,
    IN p_Blockers TEXT DEFAULT NULL,
    IN p_NextSteps_Clear BOOLEAN DEFAULT FALSE,
    IN p_NextSteps TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskCheckIns" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskCheckIn"
            (
                "ID",
                "TaskID",
                "AuthorPersonID",
                "AuthorUserID",
                "ReportedByAIAgentID",
                "CheckInAt",
                "HealthStatus",
                "ConfidenceScore",
                "PreviousValue",
                "NewValue",
                "PercentComplete",
                "Summary",
                "Blockers",
                "NextSteps"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                CASE WHEN p_AuthorPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorPersonID, NULL) END,
                CASE WHEN p_AuthorUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorUserID, NULL) END,
                CASE WHEN p_ReportedByAIAgentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReportedByAIAgentID, NULL) END,
                COALESCE(p_CheckInAt, NOW()),
                COALESCE(p_HealthStatus, 'OnTrack'),
                CASE WHEN p_ConfidenceScore_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfidenceScore, NULL) END,
                CASE WHEN p_PreviousValue_Clear = TRUE THEN NULL ELSE COALESCE(p_PreviousValue, NULL) END,
                CASE WHEN p_NewValue_Clear = TRUE THEN NULL ELSE COALESCE(p_NewValue, NULL) END,
                CASE WHEN p_PercentComplete_Clear = TRUE THEN NULL ELSE COALESCE(p_PercentComplete, NULL) END,
                p_Summary,
                CASE WHEN p_Blockers_Clear = TRUE THEN NULL ELSE COALESCE(p_Blockers, NULL) END,
                CASE WHEN p_NextSteps_Clear = TRUE THEN NULL ELSE COALESCE(p_NextSteps, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskCheckIn"
            (
                "TaskID",
                "AuthorPersonID",
                "AuthorUserID",
                "ReportedByAIAgentID",
                "CheckInAt",
                "HealthStatus",
                "ConfidenceScore",
                "PreviousValue",
                "NewValue",
                "PercentComplete",
                "Summary",
                "Blockers",
                "NextSteps"
            )
        VALUES
            (
                p_TaskID,
                CASE WHEN p_AuthorPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorPersonID, NULL) END,
                CASE WHEN p_AuthorUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorUserID, NULL) END,
                CASE WHEN p_ReportedByAIAgentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReportedByAIAgentID, NULL) END,
                COALESCE(p_CheckInAt, NOW()),
                COALESCE(p_HealthStatus, 'OnTrack'),
                CASE WHEN p_ConfidenceScore_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfidenceScore, NULL) END,
                CASE WHEN p_PreviousValue_Clear = TRUE THEN NULL ELSE COALESCE(p_PreviousValue, NULL) END,
                CASE WHEN p_NewValue_Clear = TRUE THEN NULL ELSE COALESCE(p_NewValue, NULL) END,
                CASE WHEN p_PercentComplete_Clear = TRUE THEN NULL ELSE COALESCE(p_PercentComplete, NULL) END,
                p_Summary,
                CASE WHEN p_Blockers_Clear = TRUE THEN NULL ELSE COALESCE(p_Blockers, NULL) END,
                CASE WHEN p_NextSteps_Clear = TRUE THEN NULL ELSE COALESCE(p_NextSteps, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskCheckIns" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskComment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskComment"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_ParentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentID UUID DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_Content TEXT DEFAULT NULL,
    IN p_IsEdited BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskComments" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskComment"
            (
                "ID",
                "TaskID",
                "ParentID",
                "PersonID",
                "Content",
                "IsEdited"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                p_PersonID,
                p_Content,
                COALESCE(p_IsEdited, FALSE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskComment"
            (
                "TaskID",
                "ParentID",
                "PersonID",
                "Content",
                "IsEdited"
            )
        VALUES
            (
                p_TaskID,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                p_PersonID,
                p_Content,
                COALESCE(p_IsEdited, FALSE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskComments" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskDecisionOutcome'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Code VARCHAR(50) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_IsTerminal BOOLEAN DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskDecisionOutcomes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskDecisionOutcome"
            (
                "ID",
                "Name",
                "Code",
                "Description",
                "Sequence",
                "IsTerminal",
                "IsActive"
            )
        VALUES
            (
                p_ID,
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                COALESCE(p_Sequence, 100),
                COALESCE(p_IsTerminal, TRUE),
                COALESCE(p_IsActive, TRUE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskDecisionOutcome"
            (
                "Name",
                "Code",
                "Description",
                "Sequence",
                "IsTerminal",
                "IsActive"
            )
        VALUES
            (
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                COALESCE(p_Sequence, 100),
                COALESCE(p_IsTerminal, TRUE),
                COALESCE(p_IsActive, TRUE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisionOutcomes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskDecision"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_OutcomeID UUID DEFAULT NULL,
    IN p_DecidedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecidedByPersonID UUID DEFAULT NULL,
    IN p_DecidedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DecisionNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecisionNotes TEXT DEFAULT NULL,
    IN p_TaskAssignmentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskAssignmentID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskDecisions" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskDecision"
            (
                "ID",
                "TaskID",
                "OutcomeID",
                "DecidedByPersonID",
                "DecidedAt",
                "DecisionNotes",
                "TaskAssignmentID"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_OutcomeID,
                CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, NULL) END,
                COALESCE(p_DecidedAt, NOW()),
                CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, NULL) END,
                CASE WHEN p_TaskAssignmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskAssignmentID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskDecision"
            (
                "TaskID",
                "OutcomeID",
                "DecidedByPersonID",
                "DecidedAt",
                "DecisionNotes",
                "TaskAssignmentID"
            )
        VALUES
            (
                p_TaskID,
                p_OutcomeID,
                CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, NULL) END,
                COALESCE(p_DecidedAt, NOW()),
                CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, NULL) END,
                CASE WHEN p_TaskAssignmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskAssignmentID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisions" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskDependency'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskDependency"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_DependsOnTaskID UUID DEFAULT NULL,
    IN p_DependencyType VARCHAR(50) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskDependencies" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskDependency"
            (
                "ID",
                "TaskID",
                "DependsOnTaskID",
                "DependencyType"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_DependsOnTaskID,
                COALESCE(p_DependencyType, 'FinishToStart')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskDependency"
            (
                "TaskID",
                "DependsOnTaskID",
                "DependencyType"
            )
        VALUES
            (
                p_TaskID,
                p_DependsOnTaskID,
                COALESCE(p_DependencyType, 'FinishToStart')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDependencies" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskLink"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskLinks" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskLink"
            (
                "ID",
                "TaskID",
                "EntityID",
                "RecordID",
                "Description"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_EntityID,
                p_RecordID,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskLink"
            (
                "TaskID",
                "EntityID",
                "RecordID",
                "Description"
            )
        VALUES
            (
                p_TaskID,
                p_EntityID,
                p_RecordID,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskLinks" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskNotificationConfig'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskTypeID UUID DEFAULT NULL,
    IN p_OverdueNotificationsEnabled BOOLEAN DEFAULT NULL,
    IN p_OverdueGracePeriodHours INTEGER DEFAULT NULL,
    IN p_OverdueRepeatIntervalHours_Clear BOOLEAN DEFAULT FALSE,
    IN p_OverdueRepeatIntervalHours INTEGER DEFAULT NULL,
    IN p_NotifyAssignees BOOLEAN DEFAULT NULL,
    IN p_NotifyCreator BOOLEAN DEFAULT NULL,
    IN p_OverdueActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OverdueActionID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskNotificationConfigs" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskNotificationConfig"
            (
                "ID",
                "TaskTypeID",
                "OverdueNotificationsEnabled",
                "OverdueGracePeriodHours",
                "OverdueRepeatIntervalHours",
                "NotifyAssignees",
                "NotifyCreator",
                "OverdueActionID"
            )
        VALUES
            (
                p_ID,
                CASE WHEN p_TaskTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskTypeID, NULL) END,
                COALESCE(p_OverdueNotificationsEnabled, TRUE),
                COALESCE(p_OverdueGracePeriodHours, 0),
                CASE WHEN p_OverdueRepeatIntervalHours_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueRepeatIntervalHours, NULL) END,
                COALESCE(p_NotifyAssignees, TRUE),
                COALESCE(p_NotifyCreator, TRUE),
                CASE WHEN p_OverdueActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueActionID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskNotificationConfig"
            (
                "TaskTypeID",
                "OverdueNotificationsEnabled",
                "OverdueGracePeriodHours",
                "OverdueRepeatIntervalHours",
                "NotifyAssignees",
                "NotifyCreator",
                "OverdueActionID"
            )
        VALUES
            (
                CASE WHEN p_TaskTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskTypeID, NULL) END,
                COALESCE(p_OverdueNotificationsEnabled, TRUE),
                COALESCE(p_OverdueGracePeriodHours, 0),
                CASE WHEN p_OverdueRepeatIntervalHours_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueRepeatIntervalHours, NULL) END,
                COALESCE(p_NotifyAssignees, TRUE),
                COALESCE(p_NotifyCreator, TRUE),
                CASE WHEN p_OverdueActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueActionID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskNotificationConfigs" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskNotificationLog'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_NotificationType VARCHAR(50) DEFAULT NULL,
    IN p_NotifiedUserID UUID DEFAULT NULL,
    IN p_NotifiedAt TIMESTAMPTZ DEFAULT NULL
)
RETURNS SETOF RECORD AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskNotificationLog"
            (
                "ID",
                "TaskID",
                "NotificationType",
                "NotifiedUserID",
                "NotifiedAt"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_NotificationType,
                p_NotifiedUserID,
                COALESCE(p_NotifiedAt, NOW())
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskNotificationLog"
            (
                "TaskID",
                "NotificationType",
                "NotifiedUserID",
                "NotifiedAt"
            )
        VALUES
            (
                p_TaskID,
                p_NotificationType,
                p_NotifiedUserID,
                COALESCE(p_NotifiedAt, NOW())
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    SELECT "ID", "__mj_CreatedAt", "__mj_UpdatedAt" FROM __mj_BizAppsTasks."TaskNotificationLog" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskRiskAssessment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_AssessedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ForecastCompletionDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ForecastCompletionDate TIMESTAMPTZ DEFAULT NULL,
    IN p_ForecastConfidence_Clear BOOLEAN DEFAULT FALSE,
    IN p_ForecastConfidence INTEGER DEFAULT NULL,
    IN p_HealthStatus VARCHAR(20) DEFAULT NULL,
    IN p_MLBreachProbability_Clear BOOLEAN DEFAULT FALSE,
    IN p_MLBreachProbability NUMERIC(5,4) DEFAULT NULL,
    IN p_Risks TEXT DEFAULT NULL,
    IN p_AgentRunID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AgentRunID UUID DEFAULT NULL,
    IN p_PromptTokens_Clear BOOLEAN DEFAULT FALSE,
    IN p_PromptTokens INTEGER DEFAULT NULL,
    IN p_CompletionTokens_Clear BOOLEAN DEFAULT FALSE,
    IN p_CompletionTokens INTEGER DEFAULT NULL,
    IN p_TotalCostUSD_Clear BOOLEAN DEFAULT FALSE,
    IN p_TotalCostUSD NUMERIC(19,8) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskRiskAssessments" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskRiskAssessment"
            (
                "ID",
                "TaskID",
                "AssessedAt",
                "ForecastCompletionDate",
                "ForecastConfidence",
                "HealthStatus",
                "MLBreachProbability",
                "Risks",
                "AgentRunID",
                "PromptTokens",
                "CompletionTokens",
                "TotalCostUSD"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                COALESCE(p_AssessedAt, NOW()),
                CASE WHEN p_ForecastCompletionDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastCompletionDate, NULL) END,
                CASE WHEN p_ForecastConfidence_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastConfidence, NULL) END,
                COALESCE(p_HealthStatus, 'OnTrack'),
                CASE WHEN p_MLBreachProbability_Clear = TRUE THEN NULL ELSE COALESCE(p_MLBreachProbability, NULL) END,
                COALESCE(p_Risks, '[]'),
                CASE WHEN p_AgentRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgentRunID, NULL) END,
                CASE WHEN p_PromptTokens_Clear = TRUE THEN NULL ELSE COALESCE(p_PromptTokens, NULL) END,
                CASE WHEN p_CompletionTokens_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletionTokens, NULL) END,
                CASE WHEN p_TotalCostUSD_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalCostUSD, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskRiskAssessment"
            (
                "TaskID",
                "AssessedAt",
                "ForecastCompletionDate",
                "ForecastConfidence",
                "HealthStatus",
                "MLBreachProbability",
                "Risks",
                "AgentRunID",
                "PromptTokens",
                "CompletionTokens",
                "TotalCostUSD"
            )
        VALUES
            (
                p_TaskID,
                COALESCE(p_AssessedAt, NOW()),
                CASE WHEN p_ForecastCompletionDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastCompletionDate, NULL) END,
                CASE WHEN p_ForecastConfidence_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastConfidence, NULL) END,
                COALESCE(p_HealthStatus, 'OnTrack'),
                CASE WHEN p_MLBreachProbability_Clear = TRUE THEN NULL ELSE COALESCE(p_MLBreachProbability, NULL) END,
                COALESCE(p_Risks, '[]'),
                CASE WHEN p_AgentRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgentRunID, NULL) END,
                CASE WHEN p_PromptTokens_Clear = TRUE THEN NULL ELSE COALESCE(p_PromptTokens, NULL) END,
                CASE WHEN p_CompletionTokens_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletionTokens, NULL) END,
                CASE WHEN p_TotalCostUSD_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalCostUSD, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRiskAssessments" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskRole'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskRole"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskRoles" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskRole"
            (
                "ID",
                "Name",
                "Description",
                "Sequence"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                COALESCE(p_Sequence, 100)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskRole"
            (
                "Name",
                "Description",
                "Sequence"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                COALESCE(p_Sequence, 100)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRoles" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTagLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_TagID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTagLinks" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTagLink"
            (
                "ID",
                "TaskID",
                "TagID"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_TagID
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTagLink"
            (
                "TaskID",
                "TagID"
            )
        VALUES
            (
                p_TaskID,
                p_TagID
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTagLinks" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTag'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTag"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_ColorCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_ColorCode VARCHAR(20) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTags" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTag"
            (
                "ID",
                "Name",
                "ColorCode",
                "Description"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_ColorCode_Clear = TRUE THEN NULL ELSE COALESCE(p_ColorCode, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTag"
            (
                "Name",
                "ColorCode",
                "Description"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_ColorCode_Clear = TRUE THEN NULL ELSE COALESCE(p_ColorCode, NULL) END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTags" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTemplateItemDependency'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency"(
    IN p_ID UUID DEFAULT NULL,
    IN p_ItemID UUID DEFAULT NULL,
    IN p_DependsOnItemID UUID DEFAULT NULL,
    IN p_DependencyType VARCHAR(50) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTemplateItemDependencies" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTemplateItemDependency"
            (
                "ID",
                "ItemID",
                "DependsOnItemID",
                "DependencyType"
            )
        VALUES
            (
                p_ID,
                p_ItemID,
                p_DependsOnItemID,
                COALESCE(p_DependencyType, 'FinishToStart')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTemplateItemDependency"
            (
                "ItemID",
                "DependsOnItemID",
                "DependencyType"
            )
        VALUES
            (
                p_ItemID,
                p_DependsOnItemID,
                COALESCE(p_DependencyType, 'FinishToStart')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItemDependencies" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTemplateItemRole'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole"(
    IN p_ID UUID DEFAULT NULL,
    IN p_ItemID UUID DEFAULT NULL,
    IN p_RoleID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTemplateItemRoles" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTemplateItemRole"
            (
                "ID",
                "ItemID",
                "RoleID"
            )
        VALUES
            (
                p_ID,
                p_ItemID,
                p_RoleID
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTemplateItemRole"
            (
                "ItemID",
                "RoleID"
            )
        VALUES
            (
                p_ItemID,
                p_RoleID
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItemRoles" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTemplateItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TemplateID UUID DEFAULT NULL,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_ParentItemID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentItemID UUID DEFAULT NULL,
    IN p_Priority VARCHAR(20) DEFAULT NULL,
    IN p_DaysFromStart_Clear BOOLEAN DEFAULT FALSE,
    IN p_DaysFromStart INTEGER DEFAULT NULL,
    IN p_HoursEstimated_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoursEstimated NUMERIC(8,2) DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTemplateItems" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTemplateItem"
            (
                "ID",
                "TemplateID",
                "Name",
                "Description",
                "ParentItemID",
                "Priority",
                "DaysFromStart",
                "HoursEstimated",
                "Sequence"
            )
        VALUES
            (
                p_ID,
                p_TemplateID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_ParentItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentItemID, NULL) END,
                COALESCE(p_Priority, 'Medium'),
                CASE WHEN p_DaysFromStart_Clear = TRUE THEN NULL ELSE COALESCE(p_DaysFromStart, NULL) END,
                CASE WHEN p_HoursEstimated_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursEstimated, NULL) END,
                COALESCE(p_Sequence, 100)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTemplateItem"
            (
                "TemplateID",
                "Name",
                "Description",
                "ParentItemID",
                "Priority",
                "DaysFromStart",
                "HoursEstimated",
                "Sequence"
            )
        VALUES
            (
                p_TemplateID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_ParentItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentItemID, NULL) END,
                COALESCE(p_Priority, 'Medium'),
                CASE WHEN p_DaysFromStart_Clear = TRUE THEN NULL ELSE COALESCE(p_DaysFromStart, NULL) END,
                CASE WHEN p_HoursEstimated_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursEstimated, NULL) END,
                COALESCE(p_Sequence, 100)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItems" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTemplate'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_CategoryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CategoryID UUID DEFAULT NULL,
    IN p_TypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TypeID UUID DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL,
    IN p_OrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrganizationID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTemplates" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTemplate"
            (
                "ID",
                "Name",
                "Description",
                "CategoryID",
                "TypeID",
                "IsActive",
                "OrganizationID"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_CategoryID_Clear = TRUE THEN NULL ELSE COALESCE(p_CategoryID, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTemplate"
            (
                "Name",
                "Description",
                "CategoryID",
                "TypeID",
                "IsActive",
                "OrganizationID"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_CategoryID_Clear = TRUE THEN NULL ELSE COALESCE(p_CategoryID, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplates" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTimeEntry'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_WorkDate DATE DEFAULT NULL,
    IN p_Minutes INTEGER DEFAULT NULL,
    IN p_StartedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_Source VARCHAR(20) DEFAULT NULL,
    IN p_IsBillable BOOLEAN DEFAULT NULL,
    IN p_TimesheetID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TimesheetID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTimeEntries" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTimeEntry"
            (
                "ID",
                "TaskID",
                "PersonID",
                "WorkDate",
                "Minutes",
                "StartedAt",
                "EndedAt",
                "Notes",
                "Source",
                "IsBillable",
                "TimesheetID"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_PersonID,
                p_WorkDate,
                p_Minutes,
                CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, NULL) END,
                CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                COALESCE(p_Source, 'Manual'),
                COALESCE(p_IsBillable, FALSE),
                CASE WHEN p_TimesheetID_Clear = TRUE THEN NULL ELSE COALESCE(p_TimesheetID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTimeEntry"
            (
                "TaskID",
                "PersonID",
                "WorkDate",
                "Minutes",
                "StartedAt",
                "EndedAt",
                "Notes",
                "Source",
                "IsBillable",
                "TimesheetID"
            )
        VALUES
            (
                p_TaskID,
                p_PersonID,
                p_WorkDate,
                p_Minutes,
                CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, NULL) END,
                CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                COALESCE(p_Source, 'Manual'),
                COALESCE(p_IsBillable, FALSE),
                CASE WHEN p_TimesheetID_Clear = TRUE THEN NULL ELSE COALESCE(p_TimesheetID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntries" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTimeEntryLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskTimeEntryID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Relationship VARCHAR(30) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTimeEntryLinks" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTimeEntryLink"
            (
                "ID",
                "TaskTimeEntryID",
                "EntityID",
                "RecordID",
                "Relationship"
            )
        VALUES
            (
                p_ID,
                p_TaskTimeEntryID,
                p_EntityID,
                p_RecordID,
                COALESCE(p_Relationship, 'Related')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTimeEntryLink"
            (
                "TaskTimeEntryID",
                "EntityID",
                "RecordID",
                "Relationship"
            )
        VALUES
            (
                p_TaskTimeEntryID,
                p_EntityID,
                p_RecordID,
                COALESCE(p_Relationship, 'Related')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntryLinks" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTimer'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTimer"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_StartedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL,
    IN p_IsBillable BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTimers" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTimer"
            (
                "ID",
                "TaskID",
                "PersonID",
                "StartedAt",
                "Notes",
                "IsBillable"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_PersonID,
                COALESCE(p_StartedAt, NOW()),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                COALESCE(p_IsBillable, FALSE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTimer"
            (
                "TaskID",
                "PersonID",
                "StartedAt",
                "Notes",
                "IsBillable"
            )
        VALUES
            (
                p_TaskID,
                p_PersonID,
                COALESCE(p_StartedAt, NOW()),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END,
                COALESCE(p_IsBillable, FALSE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimers" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskTypeStatus'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskTypeID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Code VARCHAR(50) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_MacroStatus VARCHAR(20) DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_IsDefault BOOLEAN DEFAULT NULL,
    IN p_IsTerminal BOOLEAN DEFAULT NULL,
    IN p_Color_Clear BOOLEAN DEFAULT FALSE,
    IN p_Color VARCHAR(50) DEFAULT NULL,
    IN p_IconClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_IconClass VARCHAR(100) DEFAULT NULL,
    IN p_OnEnterActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnEnterActionID UUID DEFAULT NULL,
    IN p_OnExitActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnExitActionID UUID DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTypeStatus" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskTypeStatus"
            (
                "ID",
                "TaskTypeID",
                "Name",
                "Code",
                "Description",
                "MacroStatus",
                "Sequence",
                "IsDefault",
                "IsTerminal",
                "Color",
                "IconClass",
                "OnEnterActionID",
                "OnExitActionID",
                "IsActive"
            )
        VALUES
            (
                p_ID,
                p_TaskTypeID,
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                COALESCE(p_MacroStatus, 'Open'),
                COALESCE(p_Sequence, 100),
                COALESCE(p_IsDefault, FALSE),
                COALESCE(p_IsTerminal, FALSE),
                CASE WHEN p_Color_Clear = TRUE THEN NULL ELSE COALESCE(p_Color, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_OnEnterActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnEnterActionID, NULL) END,
                CASE WHEN p_OnExitActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnExitActionID, NULL) END,
                COALESCE(p_IsActive, TRUE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskTypeStatus"
            (
                "TaskTypeID",
                "Name",
                "Code",
                "Description",
                "MacroStatus",
                "Sequence",
                "IsDefault",
                "IsTerminal",
                "Color",
                "IconClass",
                "OnEnterActionID",
                "OnExitActionID",
                "IsActive"
            )
        VALUES
            (
                p_TaskTypeID,
                p_Name,
                p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                COALESCE(p_MacroStatus, 'Open'),
                COALESCE(p_Sequence, 100),
                COALESCE(p_IsDefault, FALSE),
                COALESCE(p_IsTerminal, FALSE),
                CASE WHEN p_Color_Clear = TRUE THEN NULL ELSE COALESCE(p_Color, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_OnEnterActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnEnterActionID, NULL) END,
                CASE WHEN p_OnExitActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnExitActionID, NULL) END,
                COALESCE(p_IsActive, TRUE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTypeStatus" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskType"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_IconClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_IconClass VARCHAR(100) DEFAULT NULL,
    IN p_DefaultPriority VARCHAR(20) DEFAULT NULL,
    IN p_OnAssignActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnAssignActionID UUID DEFAULT NULL,
    IN p_OnCompleteActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnCompleteActionID UUID DEFAULT NULL,
    IN p_OnOverdueActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnOverdueActionID UUID DEFAULT NULL,
    IN p_OnPercentChangeActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnPercentChangeActionID UUID DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL,
    IN p_OnRejectActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnRejectActionID UUID DEFAULT NULL,
    IN p_OnCancelActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnCancelActionID UUID DEFAULT NULL,
    IN p_Code VARCHAR(50) DEFAULT NULL,
    IN p_OnCreateActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnCreateActionID UUID DEFAULT NULL,
    IN p_OnStatusChangeActionID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OnStatusChangeActionID UUID DEFAULT NULL,
    IN p_IsApproval BOOLEAN DEFAULT NULL,
    IN p_ExtensionEntity_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExtensionEntity VARCHAR(255) DEFAULT NULL,
    IN p_RequiresAssigneeDecision BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTypes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskType"
            (
                "ID",
                "Name",
                "Description",
                "IconClass",
                "DefaultPriority",
                "OnAssignActionID",
                "OnCompleteActionID",
                "OnOverdueActionID",
                "OnPercentChangeActionID",
                "IsActive",
                "OnRejectActionID",
                "OnCancelActionID",
                "Code",
                "OnCreateActionID",
                "OnStatusChangeActionID",
                "IsApproval",
                "ExtensionEntity",
                "RequiresAssigneeDecision"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                COALESCE(p_DefaultPriority, 'Medium'),
                CASE WHEN p_OnAssignActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnAssignActionID, NULL) END,
                CASE WHEN p_OnCompleteActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCompleteActionID, NULL) END,
                CASE WHEN p_OnOverdueActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnOverdueActionID, NULL) END,
                CASE WHEN p_OnPercentChangeActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnPercentChangeActionID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_OnRejectActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnRejectActionID, NULL) END,
                CASE WHEN p_OnCancelActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCancelActionID, NULL) END,
                p_Code,
                CASE WHEN p_OnCreateActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCreateActionID, NULL) END,
                CASE WHEN p_OnStatusChangeActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnStatusChangeActionID, NULL) END,
                COALESCE(p_IsApproval, FALSE),
                CASE WHEN p_ExtensionEntity_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtensionEntity, NULL) END,
                COALESCE(p_RequiresAssigneeDecision, FALSE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskType"
            (
                "Name",
                "Description",
                "IconClass",
                "DefaultPriority",
                "OnAssignActionID",
                "OnCompleteActionID",
                "OnOverdueActionID",
                "OnPercentChangeActionID",
                "IsActive",
                "OnRejectActionID",
                "OnCancelActionID",
                "Code",
                "OnCreateActionID",
                "OnStatusChangeActionID",
                "IsApproval",
                "ExtensionEntity",
                "RequiresAssigneeDecision"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                COALESCE(p_DefaultPriority, 'Medium'),
                CASE WHEN p_OnAssignActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnAssignActionID, NULL) END,
                CASE WHEN p_OnCompleteActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCompleteActionID, NULL) END,
                CASE WHEN p_OnOverdueActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnOverdueActionID, NULL) END,
                CASE WHEN p_OnPercentChangeActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnPercentChangeActionID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_OnRejectActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnRejectActionID, NULL) END,
                CASE WHEN p_OnCancelActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCancelActionID, NULL) END,
                p_Code,
                CASE WHEN p_OnCreateActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCreateActionID, NULL) END,
                CASE WHEN p_OnStatusChangeActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnStatusChangeActionID, NULL) END,
                COALESCE(p_IsApproval, FALSE),
                CASE WHEN p_ExtensionEntity_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtensionEntity, NULL) END,
                COALESCE(p_RequiresAssigneeDecision, FALSE)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTypes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTask'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTask"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TypeID UUID DEFAULT NULL,
    IN p_CategoryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CategoryID UUID DEFAULT NULL,
    IN p_ParentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentID UUID DEFAULT NULL,
    IN p_Status VARCHAR(50) DEFAULT NULL,
    IN p_Priority VARCHAR(20) DEFAULT NULL,
    IN p_StartedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DueAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_DueAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CompletedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CompletedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HoursEstimated_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoursEstimated NUMERIC(8,2) DEFAULT NULL,
    IN p_HoursActual_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoursActual NUMERIC(8,2) DEFAULT NULL,
    IN p_PercentComplete INTEGER DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_BlockedReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_BlockedReason TEXT DEFAULT NULL,
    IN p_CompletionNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_CompletionNotes TEXT DEFAULT NULL,
    IN p_CreatedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CreatedByPersonID UUID DEFAULT NULL,
    IN p_OverdueNotifiedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_OverdueNotifiedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_TaskTypeStatusID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskTypeStatusID UUID DEFAULT NULL,
    IN p_PredictedSLABreachProbability_Clear BOOLEAN DEFAULT FALSE,
    IN p_PredictedSLABreachProbability NUMERIC(5,4) DEFAULT NULL,
    IN p_PredictedSLARiskBand_Clear BOOLEAN DEFAULT FALSE,
    IN p_PredictedSLARiskBand VARCHAR(20) DEFAULT NULL,
    IN p_PredictedSLAScoredAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PredictedSLAScoredAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HealthStatus_Clear BOOLEAN DEFAULT FALSE,
    IN p_HealthStatus VARCHAR(20) DEFAULT NULL,
    IN p_ConfidenceScore_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfidenceScore INTEGER DEFAULT NULL,
    IN p_BaselineValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_BaselineValue NUMERIC(18,4) DEFAULT NULL,
    IN p_TargetValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_TargetValue NUMERIC(18,4) DEFAULT NULL,
    IN p_CurrentValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_CurrentValue NUMERIC(18,4) DEFAULT NULL,
    IN p_UnitOfMeasure_Clear BOOLEAN DEFAULT FALSE,
    IN p_UnitOfMeasure VARCHAR(50) DEFAULT NULL,
    IN p_MetricDirection_Clear BOOLEAN DEFAULT FALSE,
    IN p_MetricDirection VARCHAR(20) DEFAULT NULL,
    IN p_RollupWeight NUMERIC(8,2) DEFAULT NULL,
    IN p_PlanningPeriod_Clear BOOLEAN DEFAULT FALSE,
    IN p_PlanningPeriod VARCHAR(50) DEFAULT NULL,
    IN p_CheckInCadence_Clear BOOLEAN DEFAULT FALSE,
    IN p_CheckInCadence VARCHAR(20) DEFAULT NULL,
    IN p_LastCheckInAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastCheckInAt TIMESTAMPTZ DEFAULT NULL,
    IN p_NextCheckInDueAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_NextCheckInDueAt TIMESTAMPTZ DEFAULT NULL,
    IN p_OrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrganizationID UUID DEFAULT NULL,
    IN p_Visibility VARCHAR(20) DEFAULT NULL,
    IN p_ForecastCompletionDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ForecastCompletionDate TIMESTAMPTZ DEFAULT NULL,
    IN p_RecurrenceTemplateID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RecurrenceTemplateID UUID DEFAULT NULL,
    IN p_RecurrencePeriodKey_Clear BOOLEAN DEFAULT FALSE,
    IN p_RecurrencePeriodKey VARCHAR(40) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTasks" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."Task"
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
                "RecurrencePeriodKey"
            )
        VALUES
            (
                p_ID,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                p_TypeID,
                CASE WHEN p_CategoryID_Clear = TRUE THEN NULL ELSE COALESCE(p_CategoryID, NULL) END,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                COALESCE(p_Status, 'Open'),
                COALESCE(p_Priority, 'Medium'),
                CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, NULL) END,
                CASE WHEN p_DueAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DueAt, NULL) END,
                CASE WHEN p_CompletedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletedAt, NULL) END,
                CASE WHEN p_HoursEstimated_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursEstimated, NULL) END,
                CASE WHEN p_HoursActual_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursActual, NULL) END,
                COALESCE(p_PercentComplete, 0),
                COALESCE(p_Sequence, 100),
                CASE WHEN p_BlockedReason_Clear = TRUE THEN NULL ELSE COALESCE(p_BlockedReason, NULL) END,
                CASE WHEN p_CompletionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletionNotes, NULL) END,
                CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, NULL) END,
                CASE WHEN p_OverdueNotifiedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueNotifiedAt, NULL) END,
                CASE WHEN p_TaskTypeStatusID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskTypeStatusID, NULL) END,
                CASE WHEN p_PredictedSLABreachProbability_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLABreachProbability, NULL) END,
                CASE WHEN p_PredictedSLARiskBand_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLARiskBand, NULL) END,
                CASE WHEN p_PredictedSLAScoredAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLAScoredAt, NULL) END,
                CASE WHEN p_HealthStatus_Clear = TRUE THEN NULL ELSE COALESCE(p_HealthStatus, NULL) END,
                CASE WHEN p_ConfidenceScore_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfidenceScore, NULL) END,
                CASE WHEN p_BaselineValue_Clear = TRUE THEN NULL ELSE COALESCE(p_BaselineValue, NULL) END,
                CASE WHEN p_TargetValue_Clear = TRUE THEN NULL ELSE COALESCE(p_TargetValue, NULL) END,
                CASE WHEN p_CurrentValue_Clear = TRUE THEN NULL ELSE COALESCE(p_CurrentValue, NULL) END,
                CASE WHEN p_UnitOfMeasure_Clear = TRUE THEN NULL ELSE COALESCE(p_UnitOfMeasure, NULL) END,
                CASE WHEN p_MetricDirection_Clear = TRUE THEN NULL ELSE COALESCE(p_MetricDirection, NULL) END,
                COALESCE(p_RollupWeight, 1.00),
                CASE WHEN p_PlanningPeriod_Clear = TRUE THEN NULL ELSE COALESCE(p_PlanningPeriod, NULL) END,
                CASE WHEN p_CheckInCadence_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInCadence, NULL) END,
                CASE WHEN p_LastCheckInAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LastCheckInAt, NULL) END,
                CASE WHEN p_NextCheckInDueAt_Clear = TRUE THEN NULL ELSE COALESCE(p_NextCheckInDueAt, NULL) END,
                CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, NULL) END,
                COALESCE(p_Visibility, 'Team'),
                CASE WHEN p_ForecastCompletionDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastCompletionDate, NULL) END,
                CASE WHEN p_RecurrenceTemplateID_Clear = TRUE THEN NULL ELSE COALESCE(p_RecurrenceTemplateID, NULL) END,
                CASE WHEN p_RecurrencePeriodKey_Clear = TRUE THEN NULL ELSE COALESCE(p_RecurrencePeriodKey, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."Task"
            (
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
                "RecurrencePeriodKey"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                p_TypeID,
                CASE WHEN p_CategoryID_Clear = TRUE THEN NULL ELSE COALESCE(p_CategoryID, NULL) END,
                CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, NULL) END,
                COALESCE(p_Status, 'Open'),
                COALESCE(p_Priority, 'Medium'),
                CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, NULL) END,
                CASE WHEN p_DueAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DueAt, NULL) END,
                CASE WHEN p_CompletedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletedAt, NULL) END,
                CASE WHEN p_HoursEstimated_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursEstimated, NULL) END,
                CASE WHEN p_HoursActual_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursActual, NULL) END,
                COALESCE(p_PercentComplete, 0),
                COALESCE(p_Sequence, 100),
                CASE WHEN p_BlockedReason_Clear = TRUE THEN NULL ELSE COALESCE(p_BlockedReason, NULL) END,
                CASE WHEN p_CompletionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletionNotes, NULL) END,
                CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, NULL) END,
                CASE WHEN p_OverdueNotifiedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueNotifiedAt, NULL) END,
                CASE WHEN p_TaskTypeStatusID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskTypeStatusID, NULL) END,
                CASE WHEN p_PredictedSLABreachProbability_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLABreachProbability, NULL) END,
                CASE WHEN p_PredictedSLARiskBand_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLARiskBand, NULL) END,
                CASE WHEN p_PredictedSLAScoredAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLAScoredAt, NULL) END,
                CASE WHEN p_HealthStatus_Clear = TRUE THEN NULL ELSE COALESCE(p_HealthStatus, NULL) END,
                CASE WHEN p_ConfidenceScore_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfidenceScore, NULL) END,
                CASE WHEN p_BaselineValue_Clear = TRUE THEN NULL ELSE COALESCE(p_BaselineValue, NULL) END,
                CASE WHEN p_TargetValue_Clear = TRUE THEN NULL ELSE COALESCE(p_TargetValue, NULL) END,
                CASE WHEN p_CurrentValue_Clear = TRUE THEN NULL ELSE COALESCE(p_CurrentValue, NULL) END,
                CASE WHEN p_UnitOfMeasure_Clear = TRUE THEN NULL ELSE COALESCE(p_UnitOfMeasure, NULL) END,
                CASE WHEN p_MetricDirection_Clear = TRUE THEN NULL ELSE COALESCE(p_MetricDirection, NULL) END,
                COALESCE(p_RollupWeight, 1.00),
                CASE WHEN p_PlanningPeriod_Clear = TRUE THEN NULL ELSE COALESCE(p_PlanningPeriod, NULL) END,
                CASE WHEN p_CheckInCadence_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInCadence, NULL) END,
                CASE WHEN p_LastCheckInAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LastCheckInAt, NULL) END,
                CASE WHEN p_NextCheckInDueAt_Clear = TRUE THEN NULL ELSE COALESCE(p_NextCheckInDueAt, NULL) END,
                CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, NULL) END,
                COALESCE(p_Visibility, 'Team'),
                CASE WHEN p_ForecastCompletionDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastCompletionDate, NULL) END,
                CASE WHEN p_RecurrenceTemplateID_Clear = TRUE THEN NULL ELSE COALESCE(p_RecurrenceTemplateID, NULL) END,
                CASE WHEN p_RecurrencePeriodKey_Clear = TRUE THEN NULL ELSE COALESCE(p_RecurrencePeriodKey, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTasks" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTask'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTask"(
    IN p_ID UUID,
    IN p_Name VARCHAR(255) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TypeID UUID DEFAULT NULL,
    IN p_CategoryID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CategoryID UUID DEFAULT NULL,
    IN p_ParentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ParentID UUID DEFAULT NULL,
    IN p_Status VARCHAR(50) DEFAULT NULL,
    IN p_Priority VARCHAR(20) DEFAULT NULL,
    IN p_StartedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DueAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_DueAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CompletedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CompletedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HoursEstimated_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoursEstimated NUMERIC(8,2) DEFAULT NULL,
    IN p_HoursActual_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoursActual NUMERIC(8,2) DEFAULT NULL,
    IN p_PercentComplete INTEGER DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_BlockedReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_BlockedReason TEXT DEFAULT NULL,
    IN p_CompletionNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_CompletionNotes TEXT DEFAULT NULL,
    IN p_CreatedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CreatedByPersonID UUID DEFAULT NULL,
    IN p_OverdueNotifiedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_OverdueNotifiedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_TaskTypeStatusID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskTypeStatusID UUID DEFAULT NULL,
    IN p_PredictedSLABreachProbability_Clear BOOLEAN DEFAULT FALSE,
    IN p_PredictedSLABreachProbability NUMERIC(5,4) DEFAULT NULL,
    IN p_PredictedSLARiskBand_Clear BOOLEAN DEFAULT FALSE,
    IN p_PredictedSLARiskBand VARCHAR(20) DEFAULT NULL,
    IN p_PredictedSLAScoredAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PredictedSLAScoredAt TIMESTAMPTZ DEFAULT NULL,
    IN p_HealthStatus_Clear BOOLEAN DEFAULT FALSE,
    IN p_HealthStatus VARCHAR(20) DEFAULT NULL,
    IN p_ConfidenceScore_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfidenceScore INTEGER DEFAULT NULL,
    IN p_BaselineValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_BaselineValue NUMERIC(18,4) DEFAULT NULL,
    IN p_TargetValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_TargetValue NUMERIC(18,4) DEFAULT NULL,
    IN p_CurrentValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_CurrentValue NUMERIC(18,4) DEFAULT NULL,
    IN p_UnitOfMeasure_Clear BOOLEAN DEFAULT FALSE,
    IN p_UnitOfMeasure VARCHAR(50) DEFAULT NULL,
    IN p_MetricDirection_Clear BOOLEAN DEFAULT FALSE,
    IN p_MetricDirection VARCHAR(20) DEFAULT NULL,
    IN p_RollupWeight NUMERIC(8,2) DEFAULT NULL,
    IN p_PlanningPeriod_Clear BOOLEAN DEFAULT FALSE,
    IN p_PlanningPeriod VARCHAR(50) DEFAULT NULL,
    IN p_CheckInCadence_Clear BOOLEAN DEFAULT FALSE,
    IN p_CheckInCadence VARCHAR(20) DEFAULT NULL,
    IN p_LastCheckInAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastCheckInAt TIMESTAMPTZ DEFAULT NULL,
    IN p_NextCheckInDueAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_NextCheckInDueAt TIMESTAMPTZ DEFAULT NULL,
    IN p_OrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrganizationID UUID DEFAULT NULL,
    IN p_Visibility VARCHAR(20) DEFAULT NULL,
    IN p_ForecastCompletionDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_ForecastCompletionDate TIMESTAMPTZ DEFAULT NULL,
    IN p_RecurrenceTemplateID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RecurrenceTemplateID UUID DEFAULT NULL,
    IN p_RecurrencePeriodKey_Clear BOOLEAN DEFAULT FALSE,
    IN p_RecurrencePeriodKey VARCHAR(40) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTasks" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."Task"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "TypeID" = COALESCE(p_TypeID, "TypeID"),
        "CategoryID" = CASE WHEN p_CategoryID_Clear = TRUE THEN NULL ELSE COALESCE(p_CategoryID, "CategoryID") END,
        "ParentID" = CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, "ParentID") END,
        "Status" = COALESCE(p_Status, "Status"),
        "Priority" = COALESCE(p_Priority, "Priority"),
        "StartedAt" = CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, "StartedAt") END,
        "DueAt" = CASE WHEN p_DueAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DueAt, "DueAt") END,
        "CompletedAt" = CASE WHEN p_CompletedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletedAt, "CompletedAt") END,
        "HoursEstimated" = CASE WHEN p_HoursEstimated_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursEstimated, "HoursEstimated") END,
        "HoursActual" = CASE WHEN p_HoursActual_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursActual, "HoursActual") END,
        "PercentComplete" = COALESCE(p_PercentComplete, "PercentComplete"),
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "BlockedReason" = CASE WHEN p_BlockedReason_Clear = TRUE THEN NULL ELSE COALESCE(p_BlockedReason, "BlockedReason") END,
        "CompletionNotes" = CASE WHEN p_CompletionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletionNotes, "CompletionNotes") END,
        "CreatedByPersonID" = CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, "CreatedByPersonID") END,
        "OverdueNotifiedAt" = CASE WHEN p_OverdueNotifiedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueNotifiedAt, "OverdueNotifiedAt") END,
        "TaskTypeStatusID" = CASE WHEN p_TaskTypeStatusID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskTypeStatusID, "TaskTypeStatusID") END,
        "PredictedSLABreachProbability" = CASE WHEN p_PredictedSLABreachProbability_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLABreachProbability, "PredictedSLABreachProbability") END,
        "PredictedSLARiskBand" = CASE WHEN p_PredictedSLARiskBand_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLARiskBand, "PredictedSLARiskBand") END,
        "PredictedSLAScoredAt" = CASE WHEN p_PredictedSLAScoredAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PredictedSLAScoredAt, "PredictedSLAScoredAt") END,
        "HealthStatus" = CASE WHEN p_HealthStatus_Clear = TRUE THEN NULL ELSE COALESCE(p_HealthStatus, "HealthStatus") END,
        "ConfidenceScore" = CASE WHEN p_ConfidenceScore_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfidenceScore, "ConfidenceScore") END,
        "BaselineValue" = CASE WHEN p_BaselineValue_Clear = TRUE THEN NULL ELSE COALESCE(p_BaselineValue, "BaselineValue") END,
        "TargetValue" = CASE WHEN p_TargetValue_Clear = TRUE THEN NULL ELSE COALESCE(p_TargetValue, "TargetValue") END,
        "CurrentValue" = CASE WHEN p_CurrentValue_Clear = TRUE THEN NULL ELSE COALESCE(p_CurrentValue, "CurrentValue") END,
        "UnitOfMeasure" = CASE WHEN p_UnitOfMeasure_Clear = TRUE THEN NULL ELSE COALESCE(p_UnitOfMeasure, "UnitOfMeasure") END,
        "MetricDirection" = CASE WHEN p_MetricDirection_Clear = TRUE THEN NULL ELSE COALESCE(p_MetricDirection, "MetricDirection") END,
        "RollupWeight" = COALESCE(p_RollupWeight, "RollupWeight"),
        "PlanningPeriod" = CASE WHEN p_PlanningPeriod_Clear = TRUE THEN NULL ELSE COALESCE(p_PlanningPeriod, "PlanningPeriod") END,
        "CheckInCadence" = CASE WHEN p_CheckInCadence_Clear = TRUE THEN NULL ELSE COALESCE(p_CheckInCadence, "CheckInCadence") END,
        "LastCheckInAt" = CASE WHEN p_LastCheckInAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LastCheckInAt, "LastCheckInAt") END,
        "NextCheckInDueAt" = CASE WHEN p_NextCheckInDueAt_Clear = TRUE THEN NULL ELSE COALESCE(p_NextCheckInDueAt, "NextCheckInDueAt") END,
        "OrganizationID" = CASE WHEN p_OrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrganizationID, "OrganizationID") END,
        "Visibility" = COALESCE(p_Visibility, "Visibility"),
        "ForecastCompletionDate" = CASE WHEN p_ForecastCompletionDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastCompletionDate, "ForecastCompletionDate") END,
        "RecurrenceTemplateID" = CASE WHEN p_RecurrenceTemplateID_Clear = TRUE THEN NULL ELSE COALESCE(p_RecurrenceTemplateID, "RecurrenceTemplateID") END,
        "RecurrencePeriodKey" = CASE WHEN p_RecurrencePeriodKey_Clear = TRUE THEN NULL ELSE COALESCE(p_RecurrencePeriodKey, "RecurrencePeriodKey") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTasks" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTasks" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTask'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTask"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."Task"
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTimeApprover'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTimeApprover"(
    IN p_ID UUID DEFAULT NULL,
    IN p_ApproverPersonID UUID DEFAULT NULL,
    IN p_WorkerPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_WorkerPersonID UUID DEFAULT NULL,
    IN p_ScopeTaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScopeTaskID UUID DEFAULT NULL,
    IN p_IncludeDescendants BOOLEAN DEFAULT NULL,
    IN p_ScopeEntityID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScopeEntityID UUID DEFAULT NULL,
    IN p_ScopeRecordID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScopeRecordID VARCHAR(450) DEFAULT NULL,
    IN p_EffectiveFrom_Clear BOOLEAN DEFAULT FALSE,
    IN p_EffectiveFrom DATE DEFAULT NULL,
    IN p_EffectiveTo_Clear BOOLEAN DEFAULT FALSE,
    IN p_EffectiveTo DATE DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTimeApprovers" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TimeApprover"
            (
                "ID",
                "ApproverPersonID",
                "WorkerPersonID",
                "ScopeTaskID",
                "IncludeDescendants",
                "ScopeEntityID",
                "ScopeRecordID",
                "EffectiveFrom",
                "EffectiveTo",
                "IsActive",
                "Notes"
            )
        VALUES
            (
                p_ID,
                p_ApproverPersonID,
                CASE WHEN p_WorkerPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_WorkerPersonID, NULL) END,
                CASE WHEN p_ScopeTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeTaskID, NULL) END,
                COALESCE(p_IncludeDescendants, TRUE),
                CASE WHEN p_ScopeEntityID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeEntityID, NULL) END,
                CASE WHEN p_ScopeRecordID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeRecordID, NULL) END,
                CASE WHEN p_EffectiveFrom_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveFrom, NULL) END,
                CASE WHEN p_EffectiveTo_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveTo, NULL) END,
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TimeApprover"
            (
                "ApproverPersonID",
                "WorkerPersonID",
                "ScopeTaskID",
                "IncludeDescendants",
                "ScopeEntityID",
                "ScopeRecordID",
                "EffectiveFrom",
                "EffectiveTo",
                "IsActive",
                "Notes"
            )
        VALUES
            (
                p_ApproverPersonID,
                CASE WHEN p_WorkerPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_WorkerPersonID, NULL) END,
                CASE WHEN p_ScopeTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeTaskID, NULL) END,
                COALESCE(p_IncludeDescendants, TRUE),
                CASE WHEN p_ScopeEntityID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeEntityID, NULL) END,
                CASE WHEN p_ScopeRecordID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeRecordID, NULL) END,
                CASE WHEN p_EffectiveFrom_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveFrom, NULL) END,
                CASE WHEN p_EffectiveTo_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveTo, NULL) END,
                COALESCE(p_IsActive, TRUE),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimeApprovers" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTimesheetApproval'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TimesheetID UUID DEFAULT NULL,
    IN p_SubmissionRound INTEGER DEFAULT NULL,
    IN p_ScopeTaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScopeTaskID UUID DEFAULT NULL,
    IN p_ApprovalTaskID UUID DEFAULT NULL,
    IN p_Minutes INTEGER DEFAULT NULL,
    IN p_BillableMinutes INTEGER DEFAULT NULL,
    IN p_EntryCount INTEGER DEFAULT NULL,
    IN p_SnapshotHash VARCHAR(64) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_DecidedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecidedByPersonID UUID DEFAULT NULL,
    IN p_DecidedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecidedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DecisionNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecisionNotes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTimesheetApprovals" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TimesheetApproval"
            (
                "ID",
                "TimesheetID",
                "SubmissionRound",
                "ScopeTaskID",
                "ApprovalTaskID",
                "Minutes",
                "BillableMinutes",
                "EntryCount",
                "SnapshotHash",
                "Status",
                "DecidedByPersonID",
                "DecidedAt",
                "DecisionNotes"
            )
        VALUES
            (
                p_ID,
                p_TimesheetID,
                COALESCE(p_SubmissionRound, 1),
                CASE WHEN p_ScopeTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeTaskID, NULL) END,
                p_ApprovalTaskID,
                COALESCE(p_Minutes, 0),
                COALESCE(p_BillableMinutes, 0),
                COALESCE(p_EntryCount, 0),
                p_SnapshotHash,
                COALESCE(p_Status, 'Pending'),
                CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, NULL) END,
                CASE WHEN p_DecidedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedAt, NULL) END,
                CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TimesheetApproval"
            (
                "TimesheetID",
                "SubmissionRound",
                "ScopeTaskID",
                "ApprovalTaskID",
                "Minutes",
                "BillableMinutes",
                "EntryCount",
                "SnapshotHash",
                "Status",
                "DecidedByPersonID",
                "DecidedAt",
                "DecisionNotes"
            )
        VALUES
            (
                p_TimesheetID,
                COALESCE(p_SubmissionRound, 1),
                CASE WHEN p_ScopeTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeTaskID, NULL) END,
                p_ApprovalTaskID,
                COALESCE(p_Minutes, 0),
                COALESCE(p_BillableMinutes, 0),
                COALESCE(p_EntryCount, 0),
                p_SnapshotHash,
                COALESCE(p_Status, 'Pending'),
                CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, NULL) END,
                CASE WHEN p_DecidedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedAt, NULL) END,
                CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetApprovals" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTimesheetLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TimesheetID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Relationship VARCHAR(30) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTimesheetLinks" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TimesheetLink"
            (
                "ID",
                "TimesheetID",
                "EntityID",
                "RecordID",
                "Relationship"
            )
        VALUES
            (
                p_ID,
                p_TimesheetID,
                p_EntityID,
                p_RecordID,
                COALESCE(p_Relationship, 'Related')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TimesheetLink"
            (
                "TimesheetID",
                "EntityID",
                "RecordID",
                "Relationship"
            )
        VALUES
            (
                p_TimesheetID,
                p_EntityID,
                p_RecordID,
                COALESCE(p_Relationship, 'Related')
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetLinks" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTimesheetSchedule'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule"(
    IN p_ID UUID DEFAULT NULL,
    IN p_PersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_ScopeEntityID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScopeEntityID UUID DEFAULT NULL,
    IN p_ScopeRecordID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ScopeRecordID VARCHAR(450) DEFAULT NULL,
    IN p_Cadence VARCHAR(20) DEFAULT NULL,
    IN p_WeekStartDay VARCHAR(10) DEFAULT NULL,
    IN p_BiWeeklyAnchorDate DATE DEFAULT NULL,
    IN p_EffectiveFrom DATE DEFAULT NULL,
    IN p_EffectiveTo_Clear BOOLEAN DEFAULT FALSE,
    IN p_EffectiveTo DATE DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTimesheetSchedules" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TimesheetSchedule"
            (
                "ID",
                "PersonID",
                "ScopeEntityID",
                "ScopeRecordID",
                "Cadence",
                "WeekStartDay",
                "BiWeeklyAnchorDate",
                "EffectiveFrom",
                "EffectiveTo",
                "Notes"
            )
        VALUES
            (
                p_ID,
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                CASE WHEN p_ScopeEntityID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeEntityID, NULL) END,
                CASE WHEN p_ScopeRecordID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeRecordID, NULL) END,
                p_Cadence,
                COALESCE(p_WeekStartDay, 'Monday'),
                COALESCE(p_BiWeeklyAnchorDate, '2026-01-05'),
                p_EffectiveFrom,
                CASE WHEN p_EffectiveTo_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveTo, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TimesheetSchedule"
            (
                "PersonID",
                "ScopeEntityID",
                "ScopeRecordID",
                "Cadence",
                "WeekStartDay",
                "BiWeeklyAnchorDate",
                "EffectiveFrom",
                "EffectiveTo",
                "Notes"
            )
        VALUES
            (
                CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, NULL) END,
                CASE WHEN p_ScopeEntityID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeEntityID, NULL) END,
                CASE WHEN p_ScopeRecordID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeRecordID, NULL) END,
                p_Cadence,
                COALESCE(p_WeekStartDay, 'Monday'),
                COALESCE(p_BiWeeklyAnchorDate, '2026-01-05'),
                p_EffectiveFrom,
                CASE WHEN p_EffectiveTo_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveTo, NULL) END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetSchedules" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTimesheet'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTimesheet"(
    IN p_ID UUID DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_PeriodStart DATE DEFAULT NULL,
    IN p_PeriodEnd DATE DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_SubmittedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubmittedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_SubmittedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubmittedByUserID UUID DEFAULT NULL,
    IN p_TotalMinutes INTEGER DEFAULT NULL,
    IN p_BillableMinutes INTEGER DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTimesheets" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."Timesheet"
            (
                "ID",
                "PersonID",
                "PeriodStart",
                "PeriodEnd",
                "Status",
                "SubmittedAt",
                "SubmittedByUserID",
                "TotalMinutes",
                "BillableMinutes",
                "Notes"
            )
        VALUES
            (
                p_ID,
                p_PersonID,
                p_PeriodStart,
                p_PeriodEnd,
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_SubmittedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_SubmittedAt, NULL) END,
                CASE WHEN p_SubmittedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubmittedByUserID, NULL) END,
                COALESCE(p_TotalMinutes, 0),
                COALESCE(p_BillableMinutes, 0),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."Timesheet"
            (
                "PersonID",
                "PeriodStart",
                "PeriodEnd",
                "Status",
                "SubmittedAt",
                "SubmittedByUserID",
                "TotalMinutes",
                "BillableMinutes",
                "Notes"
            )
        VALUES
            (
                p_PersonID,
                p_PeriodStart,
                p_PeriodEnd,
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_SubmittedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_SubmittedAt, NULL) END,
                CASE WHEN p_SubmittedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubmittedByUserID, NULL) END,
                COALESCE(p_TotalMinutes, 0),
                COALESCE(p_BillableMinutes, 0),
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheets" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateWorkReportItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem"(
    IN p_ID UUID DEFAULT NULL,
    IN p_WorkReportID UUID DEFAULT NULL,
    IN p_TaskID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_Section VARCHAR(50) DEFAULT NULL,
    IN p_Summary TEXT DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwWorkReportItems" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."WorkReportItem"
            (
                "ID",
                "WorkReportID",
                "TaskID",
                "Section",
                "Summary",
                "Sequence"
            )
        VALUES
            (
                p_ID,
                p_WorkReportID,
                CASE WHEN p_TaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskID, NULL) END,
                COALESCE(p_Section, 'Completed'),
                p_Summary,
                COALESCE(p_Sequence, 0)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."WorkReportItem"
            (
                "WorkReportID",
                "TaskID",
                "Section",
                "Summary",
                "Sequence"
            )
        VALUES
            (
                p_WorkReportID,
                CASE WHEN p_TaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskID, NULL) END,
                COALESCE(p_Section, 'Completed'),
                p_Summary,
                COALESCE(p_Sequence, 0)
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwWorkReportItems" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateWorkReport'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateWorkReport"(
    IN p_ID UUID DEFAULT NULL,
    IN p_PersonID UUID DEFAULT NULL,
    IN p_PeriodStart DATE DEFAULT NULL,
    IN p_PeriodEnd DATE DEFAULT NULL,
    IN p_Title_Clear BOOLEAN DEFAULT FALSE,
    IN p_Title VARCHAR(255) DEFAULT NULL,
    IN p_Body TEXT DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_AuthoredByAgentRunID_Clear BOOLEAN DEFAULT FALSE,
    IN p_AuthoredByAgentRunID UUID DEFAULT NULL,
    IN p_SupervisorFeedback_Clear BOOLEAN DEFAULT FALSE,
    IN p_SupervisorFeedback TEXT DEFAULT NULL,
    IN p_ReviewedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReviewedByPersonID UUID DEFAULT NULL,
    IN p_ReviewedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReviewedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ArtifactID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ArtifactID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwWorkReports" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."WorkReport"
            (
                "ID",
                "PersonID",
                "PeriodStart",
                "PeriodEnd",
                "Title",
                "Body",
                "Status",
                "AuthoredByAgentRunID",
                "SupervisorFeedback",
                "ReviewedByPersonID",
                "ReviewedAt",
                "ArtifactID"
            )
        VALUES
            (
                p_ID,
                p_PersonID,
                p_PeriodStart,
                p_PeriodEnd,
                CASE WHEN p_Title_Clear = TRUE THEN NULL ELSE COALESCE(p_Title, NULL) END,
                p_Body,
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_AuthoredByAgentRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthoredByAgentRunID, NULL) END,
                CASE WHEN p_SupervisorFeedback_Clear = TRUE THEN NULL ELSE COALESCE(p_SupervisorFeedback, NULL) END,
                CASE WHEN p_ReviewedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReviewedByPersonID, NULL) END,
                CASE WHEN p_ReviewedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ReviewedAt, NULL) END,
                CASE WHEN p_ArtifactID_Clear = TRUE THEN NULL ELSE COALESCE(p_ArtifactID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."WorkReport"
            (
                "PersonID",
                "PeriodStart",
                "PeriodEnd",
                "Title",
                "Body",
                "Status",
                "AuthoredByAgentRunID",
                "SupervisorFeedback",
                "ReviewedByPersonID",
                "ReviewedAt",
                "ArtifactID"
            )
        VALUES
            (
                p_PersonID,
                p_PeriodStart,
                p_PeriodEnd,
                CASE WHEN p_Title_Clear = TRUE THEN NULL ELSE COALESCE(p_Title, NULL) END,
                p_Body,
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_AuthoredByAgentRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthoredByAgentRunID, NULL) END,
                CASE WHEN p_SupervisorFeedback_Clear = TRUE THEN NULL ELSE COALESCE(p_SupervisorFeedback, NULL) END,
                CASE WHEN p_ReviewedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReviewedByPersonID, NULL) END,
                CASE WHEN p_ReviewedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ReviewedAt, NULL) END,
                CASE WHEN p_ArtifactID_Clear = TRUE THEN NULL ELSE COALESCE(p_ArtifactID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwWorkReports" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateTaskDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spCreateTaskDecision"(
    IN p_ID UUID DEFAULT NULL,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_OutcomeID UUID DEFAULT NULL,
    IN p_DecidedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecidedByPersonID UUID DEFAULT NULL,
    IN p_DecidedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DecisionNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecisionNotes TEXT DEFAULT NULL,
    IN p_TaskAssignmentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskAssignmentID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskDecisions" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
IF p_ID IS NOT NULL THEN
        -- User provided a value, use it
        INSERT INTO __mj_BizAppsTasks."TaskDecision"
            (
                "ID",
                "TaskID",
                "OutcomeID",
                "DecidedByPersonID",
                "DecidedAt",
                "DecisionNotes",
                "TaskAssignmentID"
            )
        VALUES
            (
                p_ID,
                p_TaskID,
                p_OutcomeID,
                CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, NULL) END,
                COALESCE(p_DecidedAt, NOW()),
                CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, NULL) END,
                CASE WHEN p_TaskAssignmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskAssignmentID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        -- No value provided, let database use its default (e.g., gen_random_uuid())
        INSERT INTO __mj_BizAppsTasks."TaskDecision"
            (
                "TaskID",
                "OutcomeID",
                "DecidedByPersonID",
                "DecidedAt",
                "DecisionNotes",
                "TaskAssignmentID"
            )
        VALUES
            (
                p_TaskID,
                p_OutcomeID,
                CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, NULL) END,
                COALESCE(p_DecidedAt, NOW()),
                CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, NULL) END,
                CASE WHEN p_TaskAssignmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskAssignmentID, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisions" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_OutcomeID UUID DEFAULT NULL,
    IN p_DecidedByPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecidedByPersonID UUID DEFAULT NULL,
    IN p_DecidedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DecisionNotes_Clear BOOLEAN DEFAULT FALSE,
    IN p_DecisionNotes TEXT DEFAULT NULL,
    IN p_TaskAssignmentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaskAssignmentID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskDecisions" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskDecision"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "OutcomeID" = COALESCE(p_OutcomeID, "OutcomeID"),
        "DecidedByPersonID" = CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, "DecidedByPersonID") END,
        "DecidedAt" = COALESCE(p_DecidedAt, "DecidedAt"),
        "DecisionNotes" = CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, "DecisionNotes") END,
        "TaskAssignmentID" = CASE WHEN p_TaskAssignmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskAssignmentID, "TaskAssignmentID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisions" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisions" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskDecision"
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;


-- ===================== Triggers =====================

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskAssignment_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskAssignment" ON __mj_BizAppsTasks."TaskAssignment";
CREATE TRIGGER "trgUpdateTaskAssignment"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskAssignment"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskAssignment_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTask_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTask" ON __mj_BizAppsTasks."Task";
CREATE TRIGGER "trgUpdateTask"
    BEFORE UPDATE ON __mj_BizAppsTasks."Task"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTask_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskDecision_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskDecision" ON __mj_BizAppsTasks."TaskDecision";
CREATE TRIGGER "trgUpdateTaskDecision"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskDecision"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskDecision_func"();


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '64b44735-eb5a-46f8-88de-7888e0f2b8dc' OR ("EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND "Name" = 'HideAssigneeIdentity')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '64b44735-eb5a-46f8-88de-7888e0f2b8dc',
        'DF98E700-1992-442B-B93E-E47379F2CA52', -- "Entity": "MJ_BizApps_Tasks": "Task" "Assignments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'),
        'HideAssigneeIdentity',
        'Hide Assignee Identity',
        'When 1, readers who may not know who the assignee is (anyone but the assignee and the staff of the task''s organization) never read this assignment row; they see AssigneeLabel through BizAppsTasks.GetTaskAssignees instead.',
        'BOOLEAN',
        1,
        1,
        0,
        FALSE,
        '(0)',
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b1473b06-1e0e-4075-87d4-2ac1d81d4d10' OR ("EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND "Name" = 'AssigneeLabel')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'b1473b06-1e0e-4075-87d4-2ac1d81d4d10',
        'DF98E700-1992-442B-B93E-E47379F2CA52', -- "Entity": "MJ_BizApps_Tasks": "Task" "Assignments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'),
        'AssigneeLabel',
        'Assignee Label',
        'What a reader who may not know the assignee sees in place of the person, for example Reviewer 2. When empty, Tasks shows the role and the assignment''s position (Reviewer 2, Assignee 1).',
        'nvarchar',
        200,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7757b146-49aa-4df4-8d44-0eed4ca33340', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IX_MeetingLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IX_MeetingLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '62f05bc6-9542-415b-bf55-ef111bd31973', ei."ID", '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '57a23fe3-ee8c-4fee-9658-06481763f90b', ei."ID", '50B58133-A162-4A4F-A785-E33F0D2F3A5A', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b63b9ed7-d551-4744-a585-cdb275958e08', ei."ID", 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'df229ed4-b14a-4732-b072-81e2cda750a4', ei."ID", '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 4, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c6663d4e-10bc-4e88-b1a7-14fbec5c704c', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IX_TaskTimeEntryLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '79f42c48-c1ce-4a1b-b330-09b909cad187', ei."ID", '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ac9bfdb9-6720-4da9-b7da-0332622e49ff', ei."ID", '7A71AC66-D13E-498E-A3C9-1971A5C1ACEE', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5c403f59-d13d-4dbb-8c13-1bf479198152', ei."ID", 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5400dfa0-1a6a-426d-8f98-daef1e27301a', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ScopeEntityID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'aef295e0-8669-427c-b05a-c5f41b098955', ei."ID", '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '80fd4ac8-2e4a-47ae-a502-8d88d808c1d0', ei."ID", '6D86DC36-2336-4563-9FE3-08DB474046F5', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1bd0848e-5179-4593-b81b-a9ad70fb8596', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IX_TaskLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'IX_TaskLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a806adf1-7310-4ed3-8dcb-045fa1d5d0c7', ei."ID", '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IX_TaskLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '290d1857-2681-4a29-9019-4699eaf5fe70', ei."ID", '792C81A0-D6C2-49D7-8EED-120AEA7F632D', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IX_TaskLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'add122b7-d8fc-45a8-ae8b-7c7a4b955f71', ei."ID", 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IX_TaskLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '394f7ab4-8dd4-46e9-a575-5121c9940af9', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ScopeEntityID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4b375338-5c30-47e0-918d-d5ea48c20f16', ei."ID", 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7726c0f6-4af6-47b2-9214-95c26f40c2ba', ei."ID", 'B574F649-3392-45D3-AEFA-E5C9E2EAFD9E', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'bd642651-f455-4924-887f-8bc1757320f6', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IX_TimesheetLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IX_TimesheetLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '081f2170-f2ab-4aec-9588-c0636fb85bcb', ei."ID", 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IX_TimesheetLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a794030b-71c5-4a63-a15c-563e710f1fab', ei."ID", '5A089B9A-2EFC-4451-B6C7-0725DB4658CB', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IX_TimesheetLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd5d372a2-b3f9-4654-9945-ad1b70bd930a', ei."ID", '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IX_TimesheetLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

/* SQL text to set default column width where needed */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd4aba494-494c-488b-87f5-c00b748b5464' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'RootParentID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'd4aba494-494c-488b-87f5-c00b748b5464',
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', -- "Entity": "MJ_BizApps_Tasks": "Tasks"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'),
        'RootParentID',
        'Root Parent ID',
        NULL,
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b4c4b570-0bd0-4736-8805-be71ee75ecad' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDDepth')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'b4c4b570-0bd0-4736-8805-be71ee75ecad',
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', -- "Entity": "MJ_BizApps_Tasks": "Tasks"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'),
        'ParentIDDepth',
        'Parent ID Depth',
        NULL,
        'int',
        4,
        10,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'c0f8b48e-5186-467d-8139-5d332cadd9aa' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDPath')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'c0f8b48e-5186-467d-8139-5d332cadd9aa',
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', -- "Entity": "MJ_BizApps_Tasks": "Tasks"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'),
        'ParentIDPath',
        'Parent ID Path',
        NULL,
        'nvarchar',
        -1,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '15db5b14-3981-4b28-9507-124ebc53b1c1' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDIsLeaf')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '15db5b14-3981-4b28-9507-124ebc53b1c1',
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', -- "Entity": "MJ_BizApps_Tasks": "Tasks"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'),
        'ParentIDIsLeaf',
        'Parent ID Is Leaf',
        NULL,
        'BOOLEAN',
        1,
        1,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '0fe96ccf-70f4-44da-8866-ba8954c73585' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDChildCount')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        '0fe96ccf-70f4-44da-8866-ba8954c73585',
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', -- "Entity": "MJ_BizApps_Tasks": "Tasks"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'),
        'ParentIDChildCount',
        'Parent ID Child Count',
        NULL,
        'int',
        4,
        10,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '89639cb1-1a32-4405-b6a2-b9e9ddb8be31', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0e266fd6-9a6b-4348-87e8-d9624f603c56', ei."ID", '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f44bf857-9a8a-41f0-ad08-18d3f157247d', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '61397b6f-ab80-4728-97bd-3719475116e4', ei."ID", '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1b284eaf-653e-4f2c-9027-1e926a8a68af', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '70fd6806-0136-4297-91a2-785dd4ef02af', ei."ID", 'D5C5FBF0-F90A-48CD-A06E-34CEA9B924FE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b6e64418-6256-4cf5-8c74-d33529753113', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3a3ff57c-37c8-4329-a171-cf2b6a0be6a1', ei."ID", '820857F0-CB09-4EBE-AC47-145B55F61814', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a193fcbf-0a91-4285-9488-15b34b7f1f1d', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ccfef55e-a842-462b-aa02-9d6e43a41f00', ei."ID", '96BC903C-08E1-45AD-8A02-4078F80383D4', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '91d26d2d-d9f5-40be-88c4-27fc7c752d03', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'db76f41a-75f0-4073-bea2-3afee6003df7', ei."ID", 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '288bf497-0a13-4500-9ced-fe6e42ebe05f', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c4a519b9-4557-4488-bd0c-dda0d44ddaf4', ei."ID", 'A88CB22D-56CF-4506-9AC0-22DD89C7481C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

/* SQL text to set default column width where needed */

UPDATE ${mjSchema}."EntityField"
               SET "IsNameField" = TRUE
               WHERE "ID" = 'B1473B06-1E0E-4075-87D4-2AC1D81D4D10'
               AND "AutoUpdateIsNameField" = TRUE;

UPDATE ${mjSchema}."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = 'B1473B06-1E0E-4075-87D4-2AC1D81D4D10'
               AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 17 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.ID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '7FFA1073-B7A2-46DF-A943-D10DA3673C9B';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.TaskID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '8D982A22-F541-479B-AD71-E30667F21E32';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeEntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignee Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '01494276-140C-474D-A810-56C05F06B47E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeRecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignee Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A88CB22D-56CF-4506-9AC0-22DD89C7481C';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.RoleID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Role and Context',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0B8E91BF-8429-46C3-ACAE-D930B6C032E8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.RoleNotes

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Role and Context',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '79F7AE2E-7760-467F-9147-02EDFCD730CA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Status

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '4E823E84-05B4-43B4-A651-693798D589A8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedByPersonID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Role and Context',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D472964E-4AAF-44E6-A01A-E2A92AAA44DA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '5B7C8ACC-6FD6-4F9B-84B6-F76FDC4D90FC';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '27F4D591-4ACD-4BFE-9AB4-C372CB0533EA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2F422608-152F-4983-83A5-3FD9FE5CE6FB';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.HideAssigneeIdentity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignee Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '64B44735-EB5A-46F8-88DE-7888E0F2B8DC';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeLabel

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignee Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B1473B06-1E0E-4075-87D4-2AC1D81D4D10';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Task

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'FD3035A9-13AB-40D2-941A-8E1178B4A797';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeEntity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignee Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '3EDFBAFC-EADA-4557-BB45-81127EA36254';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Role

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Role and Context',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '64C83F45-894F-43A0-AAB1-5AA13F615813';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedByPerson

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Role and Context',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '1FD8BFAB-20DE-4EF1-8743-FCA5EB95E28E';

/* Set categories for 14 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.Visibility

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '3823D7F6-C43C-496D-B351-F1E3731D7719';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ForecastCompletionDate

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Timeline and Progress',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'C7578DA9-3615-4787-A509-B9D2D5AE8EB1';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.RecurrenceTemplateID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '020F4305-A70A-44EA-B5DA-7242434E2297';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.RecurrencePeriodKey

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '7D7DBFB9-615B-4E6F-AB3B-9F9CEF8FBD0E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.RecurrenceTemplate

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '4F4D0FB5-405D-45E1-BFEC-1E1456A93469';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.RootParentID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D4ABA494-494C-488B-87F5-C00B748B5464';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDDepth

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B4C4B570-0BD0-4736-8805-BE71EE75ECAD';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDPath

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'C0F8B48E-5186-467D-8139-5D332CADD9AA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDIsLeaf

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '15DB5B14-3981-4B28-9507-124EBC53B1C1';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDChildCount

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0FE96CCF-70F4-44DA-8866-BA8954C73585';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.LoggedMinutes

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Timeline and Progress',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '975E4D65-8B74-4BDA-9E6F-6D4413FA1D2B';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.AgentRunCount

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'AI and Automation',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '189E951C-1BDE-450C-86B7-17DB5A94C50A';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.AgentCost

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'AI and Automation',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'E897F9EA-75E9-4FF4-8CBA-99031292AE72';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.AgentTokens

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'AI and Automation',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '633313C6-A992-4FE6-9DA1-205FD09F2C30';

/* Set entity icon to fa fa-tasks */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-tasks', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = 'DF98E700-1992-442B-B93E-E47379F2CA52';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('235b88a4-bd6e-5149-81da-b6eebc565c06', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'FieldCategoryInfo', '{
        "Assignee Information": {
        "description": "Details about who is assigned to the task and visibility settings",
        "icon": "fa fa-user"
        },
        "Assignment Details": {
        "description": "Core assignment information including task references, status, and timestamps",
        "icon": "fa fa-tasks"
        },
        "Role and Context": {
        "description": "Role associations, notes, and information on who assigned the task",
        "icon": "fa fa-id-badge"
        },
        "System Metadata": {
        "description": "System-managed audit and tracking fields",
        "icon": "fa fa-cog"
        }
        }', NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('0fb1552b-10d2-501e-a49c-ee5dbcfc7cb2', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'FieldCategoryIcons', '{
        "Assignee Information": "fa fa-user",
        "Assignment Details": "fa fa-tasks",
        "Role and Context": "fa fa-id-badge",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntitySetting"
                  SET "Value" = '{
  "AI and Automation": {
    "description": "Metrics and tracking information for AI agent runs, costs, and token consumption",
    "icon": "fa fa-robot"
  },
  "Performance and Metrics": {
    "description": "Metrics, OKR tracking values, check-in schedules, and performance indicators",
    "icon": "fa fa-chart-line"
  }
}', "__mj_UpdatedAt" = NOW()
                  WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'FieldCategoryInfo';

/* Update FieldCategoryIcons setting (legacy) */

UPDATE ${mjSchema}."EntitySetting"
                  SET "Value" = '{
  "AI and Automation": "fa fa-robot",
  "Performance and Metrics": "fa fa-chart-line"
}', "__mj_UpdatedAt" = NOW()
                  WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'FieldCategoryIcons';

/* Refresh custom base views for modified entities so schema changes are picked up */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '1A9C19A7-0EC7-4661-B2B0-B8EEEB2F2ADE'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('01fc0231-b04c-406c-8aa6-21c03e76ea79', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DefaultDurationMinutes] IS NULL OR [DefaultDurationMinutes]>(0))', 'public ValidateDefaultDurationMinutesGreaterThanZero(result: ValidationResult) {
        if (this.DefaultDurationMinutes != null && this.DefaultDurationMinutes <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DefaultDurationMinutes",
        "Default duration in minutes must be greater than 0.",
        this.DefaultDurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Default duration in minutes, when provided, must be greater than 0 to ensure valid positive durations.', 'ValidateDefaultDurationMinutesGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '1A9C19A7-0EC7-4661-B2B0-B8EEEB2F2ADE');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '9869FD8C-4E3D-447E-AA13-3A9901E8E620'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('b4893d13-68bc-4aea-aa05-e0486146a9e5', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DurationMinutes] IS NULL OR [DurationMinutes]>=(0))', 'public ValidateDurationMinutesNonNegative(result: ValidationResult) {
        if (this.DurationMinutes != null && this.DurationMinutes < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DurationMinutes",
        "Duration minutes must be zero or greater.",
        this.DurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Duration in minutes must be zero or greater when specified', 'ValidateDurationMinutesNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '9869FD8C-4E3D-447E-AA13-3A9901E8E620');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND "Name" = 'ValidatePersonIDOrEmailRequired'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('5db68212-8344-4421-9cbd-da80b8a0d3e3', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([PersonID] IS NOT NULL OR [Email] IS NOT NULL)', 'public ValidatePersonIDOrEmailRequired(result: ValidationResult) {
        if (this.PersonID == null && this.Email == null) {
        result.Errors.push(new ValidationErrorInfo(
        "PersonID",
        "Either a Person or an Email address must be provided.",
        this.PersonID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Either a person or an email address must be provided for each participant', 'ValidatePersonIDOrEmailRequired', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '87EF481F-8E24-4863-B5DE-1E31B17E89F3');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND "Name" = 'ValidateMeetingOrSeriesExclusive'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('9265babc-16a8-42d6-bd5b-3db08c020665', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MeetingID] IS NOT NULL AND [SeriesID] IS NULL OR [MeetingID] IS NULL AND [SeriesID] IS NOT NULL)', 'public ValidateMeetingOrSeriesExclusive(result: ValidationResult) {
        const hasMeeting = this.MeetingID != null;
        const hasSeries = this.SeriesID != null;
        if (hasMeeting === hasSeries) {
        result.Errors.push(new ValidationErrorInfo(
        "MeetingID",
        "Either MeetingID or SeriesID must be provided, but not both.",
        this.MeetingID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Each record must be associated with either a meeting or a series, but not both.', 'ValidateMeetingOrSeriesExclusive', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '3418E742-27E0-4DF9-9030-84EE319851F2');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '02FFE107-954E-4CA4-B4E9-E2A03649BBCC'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('6a655e75-f75d-4df3-9a18-8e26b87747bc', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DurationMinutes]>(0))', 'public ValidateDurationMinutesGreaterThanZero(result: ValidationResult) {
        if (this.DurationMinutes <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DurationMinutes",
        "Duration in minutes must be greater than zero.",
        this.DurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Duration in minutes must be greater than zero.', 'ValidateDurationMinutesGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '02FFE107-954E-4CA4-B4E9-E2A03649BBCC');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND "Name" = 'ValidatePersonIDOrEmailRequired'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('a8e505bd-6408-469b-9b90-68175e6f2e3e', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([PersonID] IS NOT NULL OR [Email] IS NOT NULL)', 'public ValidatePersonIDOrEmailRequired(result: ValidationResult) {
        if (this.PersonID == null && this.Email == null) {
        result.Errors.push(new ValidationErrorInfo(
        "PersonID",
        "Either a person or an email address must be provided.",
        this.PersonID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Either a person or an email address must be provided', 'ValidatePersonIDOrEmailRequired', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'E4283E35-10E3-41AC-AA30-D28890A55D62');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'EBF2516A-17E9-4B60-A3D9-EB0D8E009074'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('354102e3-59fb-4886-ad00-70db2315c07f', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DefaultDurationMinutes] IS NULL OR [DefaultDurationMinutes]>(0))', 'public ValidateDefaultDurationMinutesPositive(result: ValidationResult) {
        if (this.DefaultDurationMinutes != null && this.DefaultDurationMinutes <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DefaultDurationMinutes",
        "Default duration in minutes must be greater than zero.",
        this.DefaultDurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Default duration in minutes must be greater than zero when specified', 'ValidateDefaultDurationMinutesPositive', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'EBF2516A-17E9-4B60-A3D9-EB0D8E009074');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '7D432E00-70E5-4331-85FA-204E18E0B316'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('14b0e0b3-7db4-4960-95e1-5bb4239bbfb8', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([TranscriptFetchAttempts]>=(0))', 'public ValidateTranscriptFetchAttemptsNonNegative(result: ValidationResult) {
        if (this.TranscriptFetchAttempts < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "TranscriptFetchAttempts",
        "Transcript fetch attempts cannot be negative.",
        this.TranscriptFetchAttempts,
        ValidationErrorType.Failure
        ));
        }
        }', 'The number of transcript fetch attempts must be zero or greater.', 'ValidateTranscriptFetchAttemptsNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '7D432E00-70E5-4331-85FA-204E18E0B316');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'ValidateEndsAtAfterStartsAt'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('d77273fb-f636-4cc3-aa51-8278545697ef', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EndsAt]>[StartsAt])', 'public ValidateEndsAtAfterStartsAt(result: ValidationResult) {
        if (this.EndsAt != null && this.StartsAt != null && this.EndsAt <= this.StartsAt) {
        result.Errors.push(new ValidationErrorInfo(
        "EndsAt",
        "End time must be after start time.",
        this.EndsAt,
        ValidationErrorType.Failure
        ));
        }
        }', 'End time must be after start time to ensure the event has a valid positive duration', 'ValidateEndsAtAfterStartsAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'D8B37817-4EB1-414C-9273-5977AB80DB63');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'ValidateSeriesIDAndOccurrenceStartsAtConsistency'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('2fb23e5d-a6c6-42bb-987e-fd59bd642a65', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([SeriesID] IS NULL AND [OccurrenceStartsAt] IS NULL OR [SeriesID] IS NOT NULL AND [OccurrenceStartsAt] IS NOT NULL)', 'public ValidateSeriesIDAndOccurrenceStartsAtConsistency(result: ValidationResult) {
        const hasSeriesID = this.SeriesID != null;
        const hasOccurrenceStartsAt = this.OccurrenceStartsAt != null;
        if (hasSeriesID !== hasOccurrenceStartsAt) {
        result.Errors.push(new ValidationErrorInfo(
        "SeriesID",
        "Series and Occurrence Start time must either both be provided or both be empty.",
        this.SeriesID,
        ValidationErrorType.Failure
        ));
        }
        }', 'A meeting must either have both a Series and an Occurrence Start time, or neither. If a meeting belongs to a series, it must specify when that occurrence starts, and standalone meetings cannot have an occurrence start time.', 'ValidateSeriesIDAndOccurrenceStartsAtConsistency', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'D8B37817-4EB1-414C-9273-5977AB80DB63');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '18A15160-8342-4646-88C7-27F79BF053F9'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('fd55cf27-51ed-4fbc-a7c9-205110de9ebe', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([CompletionTokens] IS NULL OR [CompletionTokens]>=(0))', 'public ValidateCompletionTokensNonNegative(result: ValidationResult) {
        if (this.CompletionTokens != null && this.CompletionTokens < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "CompletionTokens",
        "Completion tokens must be zero or greater.",
        this.CompletionTokens,
        ValidationErrorType.Failure
        ));
        }
        }', 'Completion tokens cannot be negative when specified.', 'ValidateCompletionTokensNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '18A15160-8342-4646-88C7-27F79BF053F9');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '0AC7D448-708B-41FD-85F2-FD769F894889'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('f094f7f6-791c-4318-bfa4-a7bd876e686f', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([ForecastConfidence] IS NULL OR [ForecastConfidence]>=(0) AND [ForecastConfidence]<=(100))', 'public ValidateForecastConfidenceRange(result: ValidationResult) {
        if (this.ForecastConfidence != null && (this.ForecastConfidence < 0 || this.ForecastConfidence > 100)) {
        result.Errors.push(new ValidationErrorInfo(
        "ForecastConfidence",
        "Forecast confidence must be between 0 and 100.",
        this.ForecastConfidence,
        ValidationErrorType.Failure
        ));
        }
        }', 'Forecast confidence must be between 0 and 100 when provided', 'ValidateForecastConfidenceRange', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '0AC7D448-708B-41FD-85F2-FD769F894889');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'B8D32F3D-9329-4B50-87F8-20C9ED6ECB24'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('1e6e0add-bc34-4fa1-9693-6ceaafd84637', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MLBreachProbability] IS NULL OR [MLBreachProbability]>=(0) AND [MLBreachProbability]<=(1))', 'public ValidateMLBreachProbabilityRange(result: ValidationResult) {
        if (this.MLBreachProbability != null && (this.MLBreachProbability < 0 || this.MLBreachProbability > 1)) {
        result.Errors.push(new ValidationErrorInfo(
        "MLBreachProbability",
        "ML breach probability must be between 0 and 1.",
        this.MLBreachProbability,
        ValidationErrorType.Failure
        ));
        }
        }', 'ML breach probability must be between 0 and 1 when provided, representing a valid probability value.', 'ValidateMLBreachProbabilityRange', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'B8D32F3D-9329-4B50-87F8-20C9ED6ECB24');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'AB3AFA26-5936-4C81-9E63-A8C15955BD08'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('bf54003e-c0bb-4839-ada2-c9d26ca76411', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([PromptTokens] IS NULL OR [PromptTokens]>=(0))', '	public ValidatePromptTokensNonNegative(result: ValidationResult) {
        if (this.PromptTokens != null && this.PromptTokens < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "PromptTokens",
        "Prompt tokens must be 0 or greater.",
        this.PromptTokens,
        ValidationErrorType.Failure
        ));
        }
        }', 'Prompt tokens must be zero or greater when specified, ensuring token counts cannot be negative.', 'ValidatePromptTokensNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'AB3AFA26-5936-4C81-9E63-A8C15955BD08');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'C20D9C0F-46F8-412A-84F3-FFCDFE66454C'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('1c898afb-33a4-4c2c-b802-8f7963a56e07', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '(isjson([Risks])=TRUE)', 'public ValidateRisksIsJson(result: ValidationResult) {
        if (this.Risks != null) {
        try {
        JSON.parse(this.Risks);
        } catch {
        result.Errors.push(new ValidationErrorInfo(
        "Risks",
        "Risks must be valid JSON.",
        this.Risks,
        ValidationErrorType.Failure
        ));
        }
        }
        }', 'Risks must contain valid JSON data', 'ValidateRisksIsJson', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'C20D9C0F-46F8-412A-84F3-FFCDFE66454C');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'DD012AE3-3117-47D8-8ACF-675BF4FCA4FF'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('e52ad5b1-8eeb-4d81-98e5-15f9067993e9', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([TotalCostUSD] IS NULL OR [TotalCostUSD]>=(0))', 'public ValidateTotalCostUSDNonNegative(result: ValidationResult) {
        if (this.TotalCostUSD != null && this.TotalCostUSD < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "TotalCostUSD",
        "Total cost in USD must be zero or greater.",
        this.TotalCostUSD,
        ValidationErrorType.Failure
        ));
        }
        }', 'Total cost in USD must be zero or greater when specified.', 'ValidateTotalCostUSDNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'DD012AE3-3117-47D8-8ACF-675BF4FCA4FF');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a22739f2-13f6-4147-ba4c-8ad8078e5c99' OR ("EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND "Name" = 'TaskAssignment')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
        "ID",
        "EntityID",
        "Sequence",
        "Name",
        "DisplayName",
        "Description",
        "Type",
        "Length",
        "Precision",
        "Scale",
        "AllowsNull",
        "DefaultValue",
        "AutoIncrement",
        "AllowUpdateAPI",
        "IsVirtual",
        "IsComputed",
        "RelatedEntityID",
        "RelatedEntityFieldName",
        "IsNameField",
        "IncludeInUserSearchAPI",
        "IncludeRelatedEntityNameFieldInBaseView",
        "DefaultInView",
        "IsPrimaryKey",
        "IsUnique",
        "RelatedEntityDisplayType",
        "__mj_CreatedAt",
        "__mj_UpdatedAt"
        )
        VALUES
        (
        'a22739f2-13f6-4147-ba4c-8ad8078e5c99',
        '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', -- "Entity": "MJ_BizApps_Tasks": "Task" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF'),
        'TaskAssignment',
        'Task Assignment',
        NULL,
        'nvarchar',
        200,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '9E1A5E43-07A2-4F96-BCA6-0C47444ECFF9';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.TaskID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '16B9251A-BCB9-454B-99BC-29CB6C39D590';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.OutcomeID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '1F74F328-548C-418D-AC2B-ADE7CD40907C';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.DecidedByPersonID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'DE230AB6-50C3-47EE-9BD8-761CAAC10A01';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.DecidedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D00F04D1-2AF0-439A-806A-EAE9E4321FB8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.DecisionNotes

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '97659D3F-72D7-4E58-9AF4-E6DEEEA7FA50';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.TaskAssignmentID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B075C87D-5E21-4B94-B77A-CC5D2E59D909';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'DA3ABE83-4369-46E2-AC33-811E32A57FF2';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'E16EC915-FDE1-452E-BF76-77FFB6F2F6C9';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.Task

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '29DAC57C-41B1-4159-AD13-3DCC45A48D87';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.Outcome

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2EDE228D-162D-4A86-858E-6AB3606A4096';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.DecidedByPerson

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '51C078ED-A99E-4472-8F05-F38FD92262FE';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.TaskAssignment

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Decision Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A22739F2-13F6-4147-BA4C-8AD8078E5C99';

/* Set entity icon to fa fa-check-circle */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-check-circle', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('a2469099-5f88-5dea-a563-b44ac516c990', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'FieldCategoryInfo', '{
        "Decision Details": {
        "description": "Information regarding the task decision, outcome, assignees, and rationale",
        "icon": "fa fa-check-circle"
        },
        "System Metadata": {
        "description": "System-managed audit and tracking fields",
        "icon": "fa fa-cog"
        }
        }', NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ab1f97c9-cab0-5d18-b8ad-8d3b6c997f98', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'FieldCategoryIcons', '{
        "Decision Details": "fa fa-check-circle",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Agenda Item Types */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItemType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Agenda Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: spCreateMeetingAgendaItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingAgendaItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: spCreateMeetingAttendee
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingAttendee
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Attendees */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: spCreateMeetingDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingDecision
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Decisions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for MeetingLink */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key MeetingID in table MeetingLink
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Notes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: spCreateMeetingNote
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingNote
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Notes */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Series */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: spCreateMeetingSeries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingSeries
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Series */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Series Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: spCreateMeetingSeriesAttendee
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingSeriesAttendee
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: spCreateMeetingTranscript
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingTranscript
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: spCreateMeetingType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingType
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Types */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meetings */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: spCreateMeeting
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR Meeting
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meetings */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Activities */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Activities
-- Item: spCreateTaskActivity
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskActivity
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Activities */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskActivity" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Agent Runs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: spCreateTaskAgentRun
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskAgentRun
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Agent Runs */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TaskAssignment */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TaskID in table TaskAssignment
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAssignments" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAssignments" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAssignments" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskAssignments" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: Permissions for vwTaskAssignments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAssignments" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAssignments" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAssignments" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskAssignments" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: spCreateTaskAssignment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskAssignment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Assignments */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAssignment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: spUpdateTaskAssignment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskAssignment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAssignment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: spDeleteTaskAssignment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskAssignment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Assignments */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAssignment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Categories */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Categories
-- Item: spCreateTaskCategory
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskCategory
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCategory" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCategory" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Categories */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCategory" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCategory" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCategory" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Check Ins */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Check Ins
-- Item: spCreateTaskCheckIn
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskCheckIn
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Check Ins */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskCheckIn" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Comments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Comments
-- Item: spCreateTaskComment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskComment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Comments */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskComment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Decision Outcomes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decision Outcomes
-- Item: spCreateTaskDecisionOutcome
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskDecisionOutcome
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Decision Outcomes */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecisionOutcome" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decisions
-- Item: spCreateTaskDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskDecision
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Decisions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Dependencies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Dependencies
-- Item: spCreateTaskDependency
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskDependency
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Dependencies */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TaskLink */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Links
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TaskID in table TaskLink
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Notification Configs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Notification Configs
-- Item: spCreateTaskNotificationConfig
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskNotificationConfig
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Notification Configs */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationConfig" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Notification Logs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Notification Logs
-- Item: spCreateTaskNotificationLog
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskNotificationLog
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Notification Logs */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskNotificationLog" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Risk Assessments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Risk Assessments
-- Item: spCreateTaskRiskAssessment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskRiskAssessment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Risk Assessments */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRiskAssessment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Roles */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Roles
-- Item: spCreateTaskRole
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskRole
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRole" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Roles */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskRole" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Tag Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Tag Links
-- Item: spCreateTaskTagLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTagLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Tag Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTagLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Tags */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Tags
-- Item: spCreateTaskTag
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTag
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTag" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTag" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTag" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Tags */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTag" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTag" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTag" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Template Item Dependencies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Template Item Dependencies
-- Item: spCreateTaskTemplateItemDependency
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTemplateItemDependency
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Template Item Dependencies */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Template Item Roles */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Template Item Roles
-- Item: spCreateTaskTemplateItemRole
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTemplateItemRole
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Template Item Roles */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItemRole" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Template Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Template Items
-- Item: spCreateTaskTemplateItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTemplateItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Template Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplateItem" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Templates */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Templates
-- Item: spCreateTaskTemplate
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTemplate
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Templates */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTemplate" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Time Entries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: spCreateTaskTimeEntry
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTimeEntry
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entries */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TaskTimeEntryLink */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TaskTimeEntryID in table TaskTimeEntryLink
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Timers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Timers
-- Item: spCreateTaskTimer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTimer
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Timers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Type Status */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Type Status
-- Item: spCreateTaskTypeStatus
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTypeStatus
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Type Status */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTypeStatus" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Types
-- Item: spCreateTaskType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskType
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Types */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Hierarchy Metadata Function SQL for MJ_BizApps_Tasks: Tasks.ParentID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: fnTaskParentID_GetHierarchyMeta
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- HIERARCHY METADATA FUNCTION FOR: [Task].[ParentID]
------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTasks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTasks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Tasks */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTask" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Tasks */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: spUpdateTask
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR Task
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTask" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Tasks */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: spDeleteTask
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR Task
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTask" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTask" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTask" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Tasks */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTask" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTask" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTask" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TimeApprover */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key ApproverPersonID in table TimeApprover
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Time Approvers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Timesheet Approvals */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: spCreateTimesheetApproval
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TimesheetApproval
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TimesheetLink */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TimesheetID in table TimesheetLink
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TimesheetSchedule */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key PersonID in table TimesheetSchedule
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Timesheets */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: spCreateTimesheet
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR Timesheet
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheets */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Work Report Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Report Items
-- Item: spCreateWorkReportItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR WorkReportItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Work Report Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Work Reports */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Reports
-- Item: spCreateWorkReport
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR WorkReport
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Work Reports */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReport" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 5 new entity field(s) */

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskDecisions" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskDecisions" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskDecisions" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskDecisions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decisions
-- Item: Permissions for vwTaskDecisions
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskDecisions" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskDecisions" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskDecisions" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskDecisions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decisions
-- Item: spCreateTaskDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskDecision
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Decisions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskDecision" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decisions
-- Item: spUpdateTaskDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskDecision
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decisions
-- Item: spDeleteTaskDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskDecision
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Decisions */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to insert 1 new entity field(s) */


-- ===================== Other =====================

-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

/* SQL text to update existing entities from schema */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Assignments */

-- WARNING: sp_refreshview '__mj_BizAppsTasks.vwTasksGenerated' has no PostgreSQL equivalent; rebuild the view with CREATE OR REPLACE VIEW so it carries the new columns

/* Base View Permissions SQL for MJ_BizApps_Tasks: Tasks */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: Permissions for vwTasks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

/* spUpdate Permissions for MJ_BizApps_Tasks: Tasks */

-- WARNING: sp_refreshview '__mj_BizAppsTasks.vwTasksGenerated' has no PostgreSQL equivalent; rebuild the view with CREATE OR REPLACE VIEW so it carries the new columns

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Decisions */
