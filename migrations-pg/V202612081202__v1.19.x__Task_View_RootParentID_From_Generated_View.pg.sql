-- @mj-pg-provenance: split-bake v1 source=V202612081202__v1.19.x__Task_View_RootParentID_From_Generated_View.sql source-sha256=390060574276bae0e0ff67e68082896a628c951d6e87289f6f38ffb3d45fdcc1 mode=needs-hand-rebaked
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingLinks" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingLinks';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingLinks"
AS SELECT
    m.*,
    "mjBizAppsTasksMeeting_MeetingID"."Name" AS "Meeting",
    "mjBizAppsTasksMeetingSeries_SeriesID"."Name" AS "Series",
    "MJEntity_EntityID"."Name" AS "Entity"
FROM
    __mj_BizAppsTasks."MeetingLink" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_MeetingID"
  ON
    m."MeetingID" = "mjBizAppsTasksMeeting_MeetingID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingSeries" AS "mjBizAppsTasksMeetingSeries_SeriesID"
  ON
    m."SeriesID" = "mjBizAppsTasksMeetingSeries_SeriesID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_EntityID"
  ON
    m."EntityID" = "MJEntity_EntityID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskAssignments" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskLinks" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTaskLinks';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskLinks"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "MJEntity_EntityID"."Name" AS "Entity"
FROM
    __mj_BizAppsTasks."TaskLink" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_EntityID"
  ON
    t."EntityID" = "MJEntity_EntityID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskTimeEntryLinks" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTaskTimeEntryLinks';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskTimeEntryLinks"
AS SELECT
    t.*,
    "MJEntity_EntityID"."Name" AS "Entity"
FROM
    __mj_BizAppsTasks."TaskTimeEntryLink" AS t
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_EntityID"
  ON
    t."EntityID" = "MJEntity_EntityID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTasksGenerated" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTimeApprovers" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTimeApprovers';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTimeApprovers"
AS SELECT
    t.*,
    "mjBizAppsCommonPerson_ApproverPersonID"."DisplayName" AS "ApproverPerson",
    "mjBizAppsCommonPerson_WorkerPersonID"."DisplayName" AS "WorkerPerson",
    "mjBizAppsTasksTask_ScopeTaskID"."Name" AS "ScopeTask",
    "MJEntity_ScopeEntityID"."Name" AS "ScopeEntity"
FROM
    __mj_BizAppsTasks."TimeApprover" AS t
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_ApproverPersonID"
  ON
    t."ApproverPersonID" = "mjBizAppsCommonPerson_ApproverPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_WorkerPersonID"
  ON
    t."WorkerPersonID" = "mjBizAppsCommonPerson_WorkerPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_ScopeTaskID"
  ON
    t."ScopeTaskID" = "mjBizAppsTasksTask_ScopeTaskID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_ScopeEntityID"
  ON
    t."ScopeEntityID" = "MJEntity_ScopeEntityID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTimesheetLinks" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTimesheetLinks';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTimesheetLinks"
AS SELECT
    t.*,
    "MJEntity_EntityID"."Name" AS "Entity"
FROM
    __mj_BizAppsTasks."TimesheetLink" AS t
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_EntityID"
  ON
    t."EntityID" = "MJEntity_EntityID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTimesheetSchedules" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTimesheetSchedules';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTimesheetSchedules"
AS SELECT
    t.*,
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person",
    "MJEntity_ScopeEntityID"."Name" AS "ScopeEntity"
FROM
    __mj_BizAppsTasks."TimesheetSchedule" AS t
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    t."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Entity" AS "MJEntity_ScopeEntityID"
  ON
    t."ScopeEntityID" = "MJEntity_ScopeEntityID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskDecisions" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTasks" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingLinks" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingLink"
    SET
        "MeetingID" = CASE WHEN p_MeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingID, "MeetingID") END,
        "SeriesID" = CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, "SeriesID") END,
        "EntityID" = COALESCE(p_EntityID, "EntityID"),
        "RecordID" = COALESCE(p_RecordID, "RecordID"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingLinks" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingLinks" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingLink"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAssignments" WHERE "ID" = p_ID;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskLinks" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskLink"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description VARCHAR(500) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskLinks" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskLink"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "EntityID" = COALESCE(p_EntityID, "EntityID"),
        "RecordID" = COALESCE(p_RecordID, "RecordID"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskLinks" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskLinks" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskLink"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskLink"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntryLinks" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTimeEntryLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink"(
    IN p_ID UUID,
    IN p_TaskTimeEntryID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Relationship VARCHAR(30) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTimeEntryLinks" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTimeEntryLink"
    SET
        "TaskTimeEntryID" = COALESCE(p_TaskTimeEntryID, "TaskTimeEntryID"),
        "EntityID" = COALESCE(p_EntityID, "EntityID"),
        "RecordID" = COALESCE(p_RecordID, "RecordID"),
        "Relationship" = COALESCE(p_Relationship, "Relationship"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntryLinks" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntryLinks" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskTimeEntryLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskTimeEntryLink"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTasks" WHERE "ID" = p_ID;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimeApprovers" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTimeApprover'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TimeApprover"
    SET
        "ApproverPersonID" = COALESCE(p_ApproverPersonID, "ApproverPersonID"),
        "WorkerPersonID" = CASE WHEN p_WorkerPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_WorkerPersonID, "WorkerPersonID") END,
        "ScopeTaskID" = CASE WHEN p_ScopeTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeTaskID, "ScopeTaskID") END,
        "IncludeDescendants" = COALESCE(p_IncludeDescendants, "IncludeDescendants"),
        "ScopeEntityID" = CASE WHEN p_ScopeEntityID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeEntityID, "ScopeEntityID") END,
        "ScopeRecordID" = CASE WHEN p_ScopeRecordID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeRecordID, "ScopeRecordID") END,
        "EffectiveFrom" = CASE WHEN p_EffectiveFrom_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveFrom, "EffectiveFrom") END,
        "EffectiveTo" = CASE WHEN p_EffectiveTo_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveTo, "EffectiveTo") END,
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimeApprovers" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimeApprovers" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTimeApprover'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TimeApprover"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetLinks" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTimesheetLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink"(
    IN p_ID UUID,
    IN p_TimesheetID UUID DEFAULT NULL,
    IN p_EntityID UUID DEFAULT NULL,
    IN p_RecordID VARCHAR(450) DEFAULT NULL,
    IN p_Relationship VARCHAR(30) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTimesheetLinks" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TimesheetLink"
    SET
        "TimesheetID" = COALESCE(p_TimesheetID, "TimesheetID"),
        "EntityID" = COALESCE(p_EntityID, "EntityID"),
        "RecordID" = COALESCE(p_RecordID, "RecordID"),
        "Relationship" = COALESCE(p_Relationship, "Relationship"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetLinks" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetLinks" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTimesheetLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TimesheetLink"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetSchedules" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTimesheetSchedule'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TimesheetSchedule"
    SET
        "PersonID" = CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, "PersonID") END,
        "ScopeEntityID" = CASE WHEN p_ScopeEntityID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeEntityID, "ScopeEntityID") END,
        "ScopeRecordID" = CASE WHEN p_ScopeRecordID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeRecordID, "ScopeRecordID") END,
        "Cadence" = COALESCE(p_Cadence, "Cadence"),
        "WeekStartDay" = COALESCE(p_WeekStartDay, "WeekStartDay"),
        "BiWeeklyAnchorDate" = COALESCE(p_BiWeeklyAnchorDate, "BiWeeklyAnchorDate"),
        "EffectiveFrom" = COALESCE(p_EffectiveFrom, "EffectiveFrom"),
        "EffectiveTo" = CASE WHEN p_EffectiveTo_Clear = TRUE THEN NULL ELSE COALESCE(p_EffectiveTo, "EffectiveTo") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetSchedules" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetSchedules" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTimesheetSchedule'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TimesheetSchedule"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisions" WHERE "ID" = p_ID;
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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingLink_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingLink" ON __mj_BizAppsTasks."MeetingLink";
CREATE TRIGGER "trgUpdateMeetingLink"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingLink"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingLink_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskLink_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskLink" ON __mj_BizAppsTasks."TaskLink";
CREATE TRIGGER "trgUpdateTaskLink"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskLink"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskLink_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTimeEntryLink_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTimeEntryLink" ON __mj_BizAppsTasks."TaskTimeEntryLink";
CREATE TRIGGER "trgUpdateTaskTimeEntryLink"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTimeEntryLink"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTimeEntryLink_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTimeApprover_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTimeApprover" ON __mj_BizAppsTasks."TimeApprover";
CREATE TRIGGER "trgUpdateTimeApprover"
    BEFORE UPDATE ON __mj_BizAppsTasks."TimeApprover"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTimeApprover_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheetLink_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTimesheetLink" ON __mj_BizAppsTasks."TimesheetLink";
CREATE TRIGGER "trgUpdateTimesheetLink"
    BEFORE UPDATE ON __mj_BizAppsTasks."TimesheetLink"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheetLink_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheetSchedule_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTimesheetSchedule" ON __mj_BizAppsTasks."TimesheetSchedule";
CREATE TRIGGER "trgUpdateTimesheetSchedule"
    BEFORE UPDATE ON __mj_BizAppsTasks."TimesheetSchedule"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheetSchedule_func"();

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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'e7e5c299-7ce0-480c-8cdc-9475ed72f4cd' OR ("EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND "Name" = 'RecordUUID')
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
        'e7e5c299-7ce0-480c-8cdc-9475ed72f4cd',
        'B92E802C-5C1B-486D-B021-03E47069502C', -- "Entity": "MJ_BizApps_Tasks": "Task" "Links"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C'),
        'RecordUUID',
        'Record UUID',
        'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '971fe2a5-64eb-48b7-8395-9d6b124f583b' OR ("EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND "Name" = 'RecordUUID')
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
        '971fe2a5-64eb-48b7-8395-9d6b124f583b',
        'D594B91D-4DE0-4D20-8D71-21F041FA505D', -- "Entity": "MJ_BizApps_Tasks": "Timesheet" "Links"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D'),
        'RecordUUID',
        'Record UUID',
        'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '3e2609e1-3905-45f6-9af3-84061fab0681' OR ("EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND "Name" = 'RecordUUID')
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
        '3e2609e1-3905-45f6-9af3-84061fab0681',
        '3418E742-27E0-4DF9-9030-84EE319851F2', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Links"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2'),
        'RecordUUID',
        'Record UUID',
        'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '6eb733e2-2eed-4beb-88d6-d9ebf5312e9f' OR ("EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND "Name" = 'RecordUUID')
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
        '6eb733e2-2eed-4beb-88d6-d9ebf5312e9f',
        '5A25B67B-D67D-453F-8340-94BF69CF8CEE', -- "Entity": "MJ_BizApps_Tasks": "Task" "Time" "Entry" "Links"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE'),
        'RecordUUID',
        'Record UUID',
        'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a13d4b4d-9b39-48c0-b2d2-31a65f5d4ef0' OR ("EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND "Name" = 'ScopeRecordUUID')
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
        'a13d4b4d-9b39-48c0-b2d2-31a65f5d4ef0',
        '6A27830F-A203-4D3E-8ADF-B1085E1F908C', -- "Entity": "MJ_BizApps_Tasks": "Timesheet" "Schedules"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C'),
        'ScopeRecordUUID',
        'Scope Record UUID',
        'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '6f96c9a2-a099-4340-a5dd-f201a0838e71' OR ("EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND "Name" = 'HideAssigneeIdentity')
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
        '6f96c9a2-a099-4340-a5dd-f201a0838e71',
        'DF98E700-1992-442B-B93E-E47379F2CA52', -- "Entity": "MJ_BizApps_Tasks": "Task" "Assignments"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'),
        'HideAssigneeIdentity',
        'Hide Assignee Identity',
        'When 1, readers who may not know who the assignee is (anyone but the assignee and the staff of the task''s organization) never read this assignment row; they see AssigneeLabel through Tasks.GetTaskAssignees instead.',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b0fc66c4-8db1-4ba3-9a16-69d453dbe6e9' OR ("EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND "Name" = 'AssigneeLabel')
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
        'b0fc66c4-8db1-4ba3-9a16-69d453dbe6e9',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '939a7b4b-02fb-4c33-90bf-3e461817b058' OR ("EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND "Name" = 'ScopeRecordUUID')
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
        '939a7b4b-02fb-4c33-90bf-3e461817b058',
        'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', -- "Entity": "MJ_BizApps_Tasks": "Time" "Approvers"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133'),
        'ScopeRecordUUID',
        'Scope Record UUID',
        'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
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

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '00fe068a-b727-43cd-95ef-e7650fb67e4e', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IX_MeetingLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IX_MeetingLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7559449d-f2b2-4f65-9f30-5eceadf1a7cf', ei."ID", '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e0809ad8-3aff-4c5f-96b4-c8a49a56ae9e', ei."ID", '3E2609E1-3905-45F6-9AF3-84061FAB0681', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '92c273cd-e63d-4da6-bcca-1507faaa8e1b', ei."ID", 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '248f8d67-f1fc-4f60-bc5e-61abec851904', ei."ID", '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 4, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IX_MeetingLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '87211875-f7cf-4693-a710-f538bf619ee0', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IX_TaskTimeEntryLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'db47c7fa-f4d5-48e0-aeb0-83194508d087', ei."ID", '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4af1aa92-8068-4baa-bc6e-9ddebe13dff3', ei."ID", '6EB733E2-2EED-4BEB-88D6-D9EBF5312E9F', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a43f02ed-c72f-471b-99c9-05453ab0b5f5', ei."ID", 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IX_TaskTimeEntryLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e01cb43c-a831-45bd-a2a0-c80be152545b', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ScopeEntityID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c1f7b2e9-2695-4f5f-8cef-4809cf951466', ei."ID", '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '42dc1776-3965-4637-99f6-44d12bd2d1ec', ei."ID", 'A13D4B4D-9B39-48C0-B2D2-31A65F5D4EF0', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ca6bd014-b46d-4c82-bd6c-6a8c3b98fccc', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IX_TaskLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'IX_TaskLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b82c149a-1097-4893-92df-3f2de846a7a5', ei."ID", '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IX_TaskLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '65a70bd8-1046-4d64-8f5c-63a1dc874535', ei."ID", 'E7E5C299-7CE0-480C-8CDC-9475ED72F4CD', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IX_TaskLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0aa47451-fa32-413a-bc37-ab64afd59bd6', ei."ID", 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IX_TaskLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c6539bcd-5b72-4073-ad18-15557fd2241a', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ScopeEntityID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a92192d5-150c-482f-b06a-a7b8df401ab2', ei."ID", 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e2951aa5-78ba-4270-89ee-c19a9e04a0a4', ei."ID", '939A7B4B-02FB-4C33-90BF-3E461817B058', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '86f1edbe-914f-4658-bbbb-e3d06ad42bae', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IX_TimesheetLink_EntityID_RecordUUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IX_TimesheetLink_EntityID_RecordUUID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5368ff20-14ce-4d6b-a326-e665e31facc1', ei."ID", 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IX_TimesheetLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1429d5c6-c3b2-4bde-9910-925931583802', ei."ID", '971FE2A5-64EB-48B7-8395-9D6B124F583B', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IX_TimesheetLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3313c7ad-3dd2-4003-9d75-92b432b54c1e', ei."ID", '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IX_TimesheetLink_EntityID_RecordUUID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

/* SQL text to set default column width where needed */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'e93b9e4a-7359-479e-8daf-d5741a3a3d8b' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'RootParentID')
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
        'e93b9e4a-7359-479e-8daf-d5741a3a3d8b',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f7dbc3b0-7bd0-4d65-aad3-1a1bd1cd08f1' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDDepth')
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
        'f7dbc3b0-7bd0-4d65-aad3-1a1bd1cd08f1',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f1755c49-3bd0-49ff-9ef7-898e17b4391d' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDPath')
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
        'f1755c49-3bd0-49ff-9ef7-898e17b4391d',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '7da19a06-8994-4658-828c-0918e9d09ce4' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDIsLeaf')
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
        '7da19a06-8994-4658-828c-0918e9d09ce4',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd42a7823-3761-45c2-a2b6-d437adb3d867' OR ("EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "Name" = 'ParentIDChildCount')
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
        'd42a7823-3761-45c2-a2b6-d437adb3d867',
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

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8a91e714-0de8-4de1-bcb1-1b3887627468', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2f9f7cdd-4685-4f32-8645-a53af3e75c2a', ei."ID", '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'bab7623a-2486-4439-8a0a-dac3570e64e2', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '31494371-adb2-4e6b-90ef-78d456171827', ei."ID", '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'db829412-784c-4545-a949-f34f036c2813', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8f1c5835-c275-40f2-9df7-01b79aa78304', ei."ID", 'D5C5FBF0-F90A-48CD-A06E-34CEA9B924FE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeRecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '20d15cfe-3c8a-467b-835a-441253e7e1c9', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5a602fc0-b848-4393-af51-f4aac02417b1', ei."ID", '820857F0-CB09-4EBE-AC47-145B55F61814', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '560cf8dd-3a67-4caa-9832-96a066e36c0c', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ba919a0a-6e77-47bd-9024-956c92bb96a2', ei."ID", '96BC903C-08E1-45AD-8A02-4078F80383D4', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeRecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a82d279d-819a-4291-8428-4e0048696ea5', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8e0c778a-2d76-4b73-8116-2398d5b9c3fd', ei."ID", 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_RecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f1740d8c-74ee-4968-89fd-73d3f8997b38', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a9ca7467-d67b-4db9-8c85-3df74b7310cc', ei."ID", 'A88CB22D-56CF-4506-9AC0-22DD89C7481C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

/* SQL text to set default column width where needed */

UPDATE ${mjSchema}."EntityField"
               SET "IsNameField" = TRUE
               WHERE "ID" = '3D44D5B8-B4FE-4929-8980-7967F79E8E7D'
               AND "AutoUpdateIsNameField" = TRUE;

/* Set field properties for entity */

UPDATE ${mjSchema}."EntityField"
               SET "IsNameField" = TRUE
               WHERE "ID" = 'B0FC66C4-8DB1-4BA3-9A16-69D453DBE6E9'
               AND "AutoUpdateIsNameField" = TRUE;

UPDATE ${mjSchema}."EntityField"
               SET "DefaultInView" = TRUE
               WHERE "ID" = 'B0FC66C4-8DB1-4BA3-9A16-69D453DBE6E9'
               AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 9 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.ID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '32C6E1E7-7717-47E7-99B7-5DD4EFD42895';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.TaskTimeEntryID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'ECFD46FE-63D5-445D-8282-3BC018676CBA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.EntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '023BF220-43DA-42B1-B24D-331243BDB452';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.RecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '6721C788-1070-4DC1-876D-F67307AAFEB7';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.Relationship

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '3D44D5B8-B4FE-4929-8980-7967F79E8E7D';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.RecordUUID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '6EB733E2-2EED-4BEB-88D6-D9EBF5312E9F';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.Entity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A3A97216-E31F-4599-B84C-9EE673E76515';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '3150F98D-8C90-4DA3-A33B-B2DDAA8F7763';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Time Entry Links.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '798CD59A-52C7-4479-8BBF-D7FCDEE5C871';

/* Set entity icon to fa fa-link */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-link', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('16f002de-60d6-587f-b413-7d1d6d84b8d2', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'FieldCategoryInfo', '{
        "Link Details": {
        "description": "Polymorphic associations, target records, and relationship definitions",
        "icon": "fa fa-link"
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
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('5cdb37e4-af40-5cb6-8ee6-b0732f83dda5', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'FieldCategoryIcons', '{
        "Link Details": "fa fa-link",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '99B41590-910A-448B-AD24-1E0F5585DA26';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.TaskID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.EntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.RecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '820857F0-CB09-4EBE-AC47-145B55F61814';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.Description

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '4A24D901-943F-44F6-9476-D86BC1D65C01';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '07C7DA46-0821-4BF1-A3AF-007DC980C481';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '98AEAE08-C9EC-4136-819A-7919625F4BBA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.RecordUUID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'E7E5C299-7CE0-480C-8CDC-9475ED72F4CD';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.Task

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B705B24C-14E9-44DF-AD99-5ADED1B3D054';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Links.Entity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0F4C45B2-8D5E-40CA-8EE1-7915DB3F885E';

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
   "ID" = 'E93B9E4A-7359-479E-8DAF-D5741A3A3D8B';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDDepth

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F7DBC3B0-7BD0-4D65-AAD3-1A1BD1CD08F1';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDPath

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F1755C49-3BD0-49FF-9EF7-898E17B4391D';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDIsLeaf

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '7DA19A06-8994-4658-828C-0918E9D09CE4';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Tasks.ParentIDChildCount

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Task Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D42A7823-3761-45C2-A2B6-D437ADB3D867';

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

/* Set entity icon to fa fa-link */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-link', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = 'B92E802C-5C1B-486D-B021-03E47069502C';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('8d68b23a-0d53-5159-b9ea-eca33a676baa', 'B92E802C-5C1B-486D-B021-03E47069502C', 'FieldCategoryInfo', '{
        "Link Details": {
        "description": "Information connecting tasks to related entities and records",
        "icon": "fa fa-link"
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
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('027a9816-6372-5ebf-8d65-dc0c3cd72501', 'B92E802C-5C1B-486D-B021-03E47069502C', 'FieldCategoryIcons', '{
        "Link Details": "fa fa-link",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntitySetting"
                  SET "Value" = '{
  "AI and Automation": {
    "description": "Metrics and counters related to AI agent runs, token usage, and execution costs",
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

/* Set categories for 12 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.ID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A8F459DE-0ED1-4C98-9545-2070AD4C5028';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.MeetingID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Meeting Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D5566483-0FF3-4062-B3E9-1B49B4F31487';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.SeriesID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Meeting Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '18E983F3-AEA7-455F-9553-ECF122CD946D';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.EntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Linked Record',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2444DBA8-3236-4F5C-92C3-9FF53E182466';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.RecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Linked Record',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '4EC6EB44-E01F-4858-A80F-0533C9CFF85A';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.Description

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Meeting Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '23551B79-F7F5-4DAB-B325-8F94BE73E655';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0CEA2DC5-F008-4847-BC4B-96698537B8BC';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'E0DB3351-A2D2-4DCB-A0E4-F892E5467C71';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.RecordUUID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Linked Record',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '3E2609E1-3905-45F6-9AF3-84061FAB0681';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.Meeting

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Meeting Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F5F88A06-E59A-401C-8DF3-C9D973455534';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.Series

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Meeting Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B24F350C-0B14-4FCF-9904-CE70C1C0732D';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Meeting Links.Entity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Linked Record',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'E82CC849-432E-47B9-91DD-C270F90BCFC5';

/* Set entity icon to fa fa-link */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-link', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = '3418E742-27E0-4DF9-9030-84EE319851F2';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('e8af4a78-d0a4-5162-bf3b-191609c318a9', '3418E742-27E0-4DF9-9030-84EE319851F2', 'FieldCategoryInfo', '{
        "Linked Record": {
        "description": "Polymorphic references connecting meetings to business records",
        "icon": "fa fa-link"
        },
        "Meeting Information": {
        "description": "Meeting, series, and contextual description details",
        "icon": "fa fa-calendar"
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
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('784f55d9-4247-5e60-8054-a100d59d7664', '3418E742-27E0-4DF9-9030-84EE319851F2', 'FieldCategoryIcons', '{
        "Linked Record": "fa fa-link",
        "Meeting Information": "fa fa-calendar",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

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
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '01494276-140C-474D-A810-56C05F06B47E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeRecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A88CB22D-56CF-4506-9AC0-22DD89C7481C';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.RoleID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0B8E91BF-8429-46C3-ACAE-D930B6C032E8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.RoleNotes

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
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
   "Category" = 'Timeline and Assignment',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D472964E-4AAF-44E6-A01A-E2A92AAA44DA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Timeline and Assignment',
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
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '6F96C9A2-A099-4340-A5DD-F201A0838E71';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeLabel

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B0FC66C4-8DB1-4BA3-9A16-69D453DBE6E9';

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
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '3EDFBAFC-EADA-4557-BB45-81127EA36254';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Role

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Assignment Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '64C83F45-894F-43A0-AAB1-5AA13F615813';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedByPerson

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Timeline and Assignment',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '1FD8BFAB-20DE-4EF1-8743-FCA5EB95E28E';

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
        "Assignment Details": {
        "description": "Core task assignment information, roles, status, and visibility settings",
        "icon": "fa fa-tasks"
        },
        "System Metadata": {
        "description": "System-managed audit and tracking fields",
        "icon": "fa fa-cog"
        },
        "Timeline and Assignment": {
        "description": "Information regarding who assigned the task and when",
        "icon": "fa fa-clock"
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
        "Assignment Details": "fa fa-tasks",
        "System Metadata": "fa fa-cog",
        "Timeline and Assignment": "fa fa-clock"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField"
               SET "IsNameField" = TRUE
               WHERE "ID" = '2EA93151-5257-4972-BE84-6CB41D3541D8'
               AND "AutoUpdateIsNameField" = TRUE;

/* Set field properties for entity */

UPDATE ${mjSchema}."EntityField"
               SET "IsNameField" = TRUE
               WHERE "ID" = '8A2BE0BF-64C1-4429-A821-8C8213FDC3C5'
               AND "AutoUpdateIsNameField" = TRUE;

/* Set categories for 18 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'EFB188D4-046B-4904-B1CC-7CE66B6AADC2';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ApproverPersonID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Approver and Worker',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '384549E1-5DDD-481C-A809-862C39893966';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.WorkerPersonID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Approver and Worker',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ScopeTaskID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '690C2A28-5F12-47DE-8580-12E6F0990EC7';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.IncludeDescendants

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '9E17E4C3-CA9C-4B4A-841C-D5EFB5D6259C';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ScopeEntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ScopeRecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '96BC903C-08E1-45AD-8A02-4078F80383D4';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.EffectiveFrom

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Rule Status and Timeline',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '49619251-166F-444D-9595-BA0E019604C6';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.EffectiveTo

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Rule Status and Timeline',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '18B4DFB6-D189-468C-9AD4-EC4A973093F9';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.IsActive

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Rule Status and Timeline',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '4B175A4F-EC87-44C5-8A07-7DDE597D6130';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.Notes

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Rule Status and Timeline',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F6953759-6DF8-45A6-902B-CA152E95439A';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '51D6A9A2-CF3F-4375-B6AB-F66D72C05424';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '9AFD097D-BDB5-4663-A8E9-3481A153BE6D';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ScopeRecordUUID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '939A7B4B-02FB-4C33-90BF-3E461817B058';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ApproverPerson

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Approver and Worker',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '9F773DA1-6235-49D5-BA9D-1FBD466BE64C';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.WorkerPerson

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Approver and Worker',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '05A327A0-E5DA-422A-A9D4-0C0DA669F5B6';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ScopeTask

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '08912325-9DE8-41C5-A838-16DBE5E5395B';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Time Approvers.ScopeEntity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Scope and Entity',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '1A236B60-BE82-457D-9A37-724D713F2D51';

/* Set entity icon to fa fa-user-clock */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-user-clock', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('47dc4dd0-111a-510d-9d2c-d13779647718', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'FieldCategoryInfo', '{
        "Approver and Worker": {
        "description": "Persons associated with time approval authority and optional workers",
        "icon": "fa fa-user-check"
        },
        "Rule Status and Timeline": {
        "description": "Effective dates, active status, and administrative notes",
        "icon": "fa fa-calendar-alt"
        },
        "Scope and Entity": {
        "description": "Scoping parameters including tasks, entities, and record references",
        "icon": "fa fa-project-diagram"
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
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('d024e118-51ef-586a-8223-e92612231b0c', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'FieldCategoryIcons', '{
        "Approver and Worker": "fa fa-user-check",
        "Rule Status and Timeline": "fa fa-calendar-alt",
        "Scope and Entity": "fa fa-project-diagram",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'DCB405A1-7F31-4016-B177-EB813DF88895';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.PersonID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Schedule Scope',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '73405DD0-FAD3-4C48-948D-58D729E26521';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.ScopeEntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Schedule Scope',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2CE5F2B1-19BC-444F-8EBB-96263103B081';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.ScopeRecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Schedule Scope',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D5C5FBF0-F90A-48CD-A06E-34CEA9B924FE';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.ScopeRecordUUID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Schedule Scope',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'A13D4B4D-9B39-48C0-B2D2-31A65F5D4EF0';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.Person

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Schedule Scope',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '73B0B7C5-FC7F-4254-B4A4-BFADBD47C74F';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.ScopeEntity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Schedule Scope',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '0C906264-EC3D-4E70-9BFE-E0B6D90A2CD7';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.Cadence

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Cadence Rules',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '8A2BE0BF-64C1-4429-A821-8C8213FDC3C5';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.WeekStartDay

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Cadence Rules',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'E423A509-1F64-48D0-A6C9-E40FCAABBC39';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.BiWeeklyAnchorDate

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Cadence Rules',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '89EA42E1-0E09-419D-8FE9-E2C67ECA4BAB';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.EffectiveFrom

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Effective Period',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F01AC808-CEF3-40E0-8693-CF9CBEB878A7';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.EffectiveTo

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Effective Period',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '63C8DC44-F85B-40C9-9B6B-A725F26A42F3';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.Notes

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Effective Period',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B94E0A7B-F022-4805-B0E9-3DD73FA0372E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B9014BD1-90EE-4315-840F-A9A47168EB8A';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Schedules.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D10E9B23-BE52-4A0A-AF35-619E08DA1550';

/* Set entity icon to fa fa-calendar-alt */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-calendar-alt', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ac327b53-fe70-5aac-8d7f-b5705dcdf544', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'FieldCategoryInfo', '{
        "Cadence Rules": {
        "description": "Configuration rules for timesheet periods, cadences, and week start days",
        "icon": "fa fa-sliders-h"
        },
        "Effective Period": {
        "description": "Start and end dates governing the validity of the schedule along with accompanying notes",
        "icon": "fa fa-calendar-alt"
        },
        "Schedule Scope": {
        "description": "Defines whether the schedule applies globally or is scoped to a specific person or entity record",
        "icon": "fa fa-users"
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
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('0c23cab8-2aef-515d-b42f-bc7284c25731', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'FieldCategoryIcons', '{
        "Cadence Rules": "fa fa-sliders-h",
        "Effective Period": "fa fa-calendar-alt",
        "Schedule Scope": "fa fa-users",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '008647C6-3662-4DF7-8897-C6A98C0C5330';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.TimesheetID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '19DCC9EA-6024-4C8C-A595-651B4D7915A7';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.EntityID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.RecordID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'FA2E8A87-CB72-4491-AB69-706BD03F32DA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.Relationship

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2EA93151-5257-4972-BE84-6CB41D3541D8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.RecordUUID

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '971FE2A5-64EB-48B7-8395-9D6B124F583B';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.Entity

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Link Details',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'F2CA7C2B-347D-44AA-B01E-A7ED26E7ACA0';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.__mj_CreatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'B2DBCB2D-38BA-49C7-9872-C6ADD8479FD8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Timesheet Links.__mj_UpdatedAt

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'System Metadata',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '6D6C70C4-0895-4F55-BB81-E070940B5464';

/* Set entity icon to fa fa-link */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-link', "__mj_UpdatedAt" = NOW()
               WHERE "ID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D';

/* Insert FieldCategoryInfo setting for entity */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND "Name" = 'FieldCategoryInfo'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ee33312a-4ef2-5b65-99c8-2eeb5e9d587e', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'FieldCategoryInfo', '{
        "Link Details": {
        "description": "Polymorphic linking fields connecting timesheets to external records",
        "icon": "fa fa-link"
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
        SELECT 1 FROM ${mjSchema}."EntitySetting" WHERE "EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND "Name" = 'FieldCategoryIcons'
    ) THEN
        INSERT INTO ${mjSchema}."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('b40d71b0-c11d-5793-91b8-508e88de62f5', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'FieldCategoryIcons', '{
        "Link Details": "fa fa-link",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '1A9C19A7-0EC7-4661-B2B0-B8EEEB2F2ADE'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('e27e23b6-619a-4ccd-bb11-1dddd7b5cc60', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DefaultDurationMinutes] IS NULL OR [DefaultDurationMinutes]>(0))', 'public ValidateDefaultDurationMinutesGreaterThanZero(result: ValidationResult) {
        if (this.DefaultDurationMinutes != null && this.DefaultDurationMinutes <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DefaultDurationMinutes",
        "Default duration in minutes must be greater than zero.",
        this.DefaultDurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Default duration in minutes must be greater than zero when provided', 'ValidateDefaultDurationMinutesGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '1A9C19A7-0EC7-4661-B2B0-B8EEEB2F2ADE');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '9869FD8C-4E3D-447E-AA13-3A9901E8E620'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('26bce51e-631e-4c55-8519-58cff9174641', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DurationMinutes] IS NULL OR [DurationMinutes]>=(0))', 'public ValidateDurationMinutesNonNegative(result: ValidationResult) {
        if (this.DurationMinutes != null && this.DurationMinutes < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DurationMinutes",
        "Duration in minutes must be 0 or greater.",
        this.DurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Duration in minutes must be zero or greater when specified.', 'ValidateDurationMinutesNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '9869FD8C-4E3D-447E-AA13-3A9901E8E620');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND "Name" = 'ValidatePersonIDOrEmailRequired'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('bf2ec7d4-7ce7-4220-adb3-28220aeef9ea', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([PersonID] IS NOT NULL OR [Email] IS NOT NULL)', 'public ValidatePersonIDOrEmailRequired(result: ValidationResult) {
        if (this.PersonID == null && this.Email == null) {
        result.Errors.push(new ValidationErrorInfo(
        "PersonID",
        "Either Person ID or Email must be provided.",
        this.PersonID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Each record must have either a Person ID or an Email address specified so the participant can be identified', 'ValidatePersonIDOrEmailRequired', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '87EF481F-8E24-4863-B5DE-1E31B17E89F3');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND "Name" = 'ValidateMeetingIDOrSeriesID'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('ab91dc2b-d885-480b-8e9e-c4c39da81ec6', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MeetingID] IS NOT NULL AND [SeriesID] IS NULL OR [MeetingID] IS NULL AND [SeriesID] IS NOT NULL)', 'public ValidateMeetingIDOrSeriesID(result: ValidationResult) {
        const hasMeeting = this.MeetingID != null;
        const hasSeries = this.SeriesID != null;
        if (hasMeeting === hasSeries) {
        result.Errors.push(new ValidationErrorInfo(
        "MeetingID",
        "Either Meeting or Series must be specified, but not both.",
        this.MeetingID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Each record must be associated with either a meeting or a series, but not both and not neither.', 'ValidateMeetingIDOrSeriesID', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '3418E742-27E0-4DF9-9030-84EE319851F2');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '02FFE107-954E-4CA4-B4E9-E2A03649BBCC'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('963718d6-9b19-46f4-bd86-00a488a9df1c', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DurationMinutes]>(0))', 'public ValidateDurationMinutesGreaterThanZero(result: ValidationResult) {
        if (this.DurationMinutes <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DurationMinutes",
        "Duration minutes must be greater than 0.",
        this.DurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Duration in minutes must be greater than zero', 'ValidateDurationMinutesGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '02FFE107-954E-4CA4-B4E9-E2A03649BBCC');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND "Name" = 'ValidatePersonIDOrEmailRequired'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('6fb1266f-8d25-400e-aaa7-d1f84e7f1914', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([PersonID] IS NOT NULL OR [Email] IS NOT NULL)', 'public ValidatePersonIDOrEmailRequired(result: ValidationResult) {
        if (this.PersonID == null && this.Email == null) {
        result.Errors.push(new ValidationErrorInfo(
        "PersonID",
        "Either Person or Email must be provided.",
        this.PersonID,
        ValidationErrorType.Failure
        ));
        }
        }', 'Either a person or an email address must be specified.', 'ValidatePersonIDOrEmailRequired', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'E4283E35-10E3-41AC-AA30-D28890A55D62');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'EBF2516A-17E9-4B60-A3D9-EB0D8E009074'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('f131a294-e819-41d9-8417-4c0b5d753a3e', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DefaultDurationMinutes] IS NULL OR [DefaultDurationMinutes]>(0))', 'public ValidateDefaultDurationMinutesPositive(result: ValidationResult) {
        if (this.DefaultDurationMinutes != null && this.DefaultDurationMinutes <= 0) {
        result.Errors.push(new ValidationErrorInfo(
        "DefaultDurationMinutes",
        "Default duration minutes must be greater than 0.",
        this.DefaultDurationMinutes,
        ValidationErrorType.Failure
        ));
        }
        }', 'Default duration in minutes must be greater than zero when specified, ensuring a valid positive duration.', 'ValidateDefaultDurationMinutesPositive', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'EBF2516A-17E9-4B60-A3D9-EB0D8E009074');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '7D432E00-70E5-4331-85FA-204E18E0B316'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('db1a8981-c1c2-4a98-a05c-6bb57289f602', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([TranscriptFetchAttempts]>=(0))', 'public ValidateTranscriptFetchAttemptsNonNegative(result: ValidationResult) {
        if (this.TranscriptFetchAttempts < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "TranscriptFetchAttempts",
        "Transcript fetch attempts must be 0 or greater.",
        this.TranscriptFetchAttempts,
        ValidationErrorType.Failure
        ));
        }
        }', 'Transcript fetch attempts must be zero or greater to ensure a valid attempt count', 'ValidateTranscriptFetchAttemptsNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '7D432E00-70E5-4331-85FA-204E18E0B316');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'ValidateEndsAtAfterStartsAt'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('35298bef-b91e-48c3-8001-d8cb152dfca0', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EndsAt]>[StartsAt])', 'public ValidateEndsAtAfterStartsAt(result: ValidationResult) {
        if (this.EndsAt != null && this.StartsAt != null && this.EndsAt <= this.StartsAt) {
        result.Errors.push(new ValidationErrorInfo(
        "EndsAt",
        "End time must be after start time.",
        this.EndsAt,
        ValidationErrorType.Failure
        ));
        }
        }', 'End time must be after start time', 'ValidateEndsAtAfterStartsAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'D8B37817-4EB1-414C-9273-5977AB80DB63');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'ValidateSeriesIDAndOccurrenceStartsAt'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('538953a8-fe46-4fbc-9fad-bd8ef43c100e', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([SeriesID] IS NULL AND [OccurrenceStartsAt] IS NULL OR [SeriesID] IS NOT NULL AND [OccurrenceStartsAt] IS NOT NULL)', 'public ValidateSeriesIDAndOccurrenceStartsAt(result: ValidationResult) {
        const hasSeriesID = this.SeriesID != null;
        const hasOccurrenceStartsAt = this.OccurrenceStartsAt != null;
        if (hasSeriesID !== hasOccurrenceStartsAt) {
        result.Errors.push(new ValidationErrorInfo(
        "SeriesID",
        "Series and Occurrence Start Time must either both be provided or both be empty.",
        this.SeriesID,
        ValidationErrorType.Failure
        ));
        }
        }', 'A meeting must either have both a Series and an Occurrence Start Time (if it is part of a recurring series), or neither (if it is a standalone meeting).', 'ValidateSeriesIDAndOccurrenceStartsAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'D8B37817-4EB1-414C-9273-5977AB80DB63');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '18A15160-8342-4646-88C7-27F79BF053F9'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('2dd4adfb-1bf3-419c-bd21-6a5e58022b82', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([CompletionTokens] IS NULL OR [CompletionTokens]>=(0))', 'public ValidateCompletionTokensNonNegative(result: ValidationResult) {
        if (this.CompletionTokens != null && this.CompletionTokens < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "CompletionTokens",
        "Completion tokens must be zero or greater.",
        this.CompletionTokens,
        ValidationErrorType.Failure
        ));
        }
        }', 'Completion tokens, when provided, must be zero or greater to ensure valid token counts', 'ValidateCompletionTokensNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '18A15160-8342-4646-88C7-27F79BF053F9');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '0AC7D448-708B-41FD-85F2-FD769F894889'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('46bdfa7b-6e88-4d03-b7c9-fe0d80c39a43', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([ForecastConfidence] IS NULL OR [ForecastConfidence]>=(0) AND [ForecastConfidence]<=(100))', 'public ValidateForecastConfidenceRange(result: ValidationResult) {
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
        VALUES ('d391e199-7554-4d23-ab1c-294ef97a51ea', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MLBreachProbability] IS NULL OR [MLBreachProbability]>=(0) AND [MLBreachProbability]<=(1))', 'public ValidateMLBreachProbabilityRange(result: ValidationResult) {
        if (this.MLBreachProbability != null && (this.MLBreachProbability < 0 || this.MLBreachProbability > 1)) {
        result.Errors.push(new ValidationErrorInfo(
        "MLBreachProbability",
        "ML breach probability must be between 0 and 1.",
        this.MLBreachProbability,
        ValidationErrorType.Failure
        ));
        }
        }', 'ML breach probability, when provided, must be between 0 and 1', 'ValidateMLBreachProbabilityRange', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'B8D32F3D-9329-4B50-87F8-20C9ED6ECB24');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'AB3AFA26-5936-4C81-9E63-A8C15955BD08'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('7fef5f25-1e42-44d6-808a-26eb76b3b6bd', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([PromptTokens] IS NULL OR [PromptTokens]>=(0))', 'public ValidatePromptTokensNonNegative(result: ValidationResult) {
        if (this.PromptTokens != null && this.PromptTokens < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "PromptTokens",
        "Prompt tokens must be zero or greater.",
        this.PromptTokens,
        ValidationErrorType.Failure
        ));
        }
        }', 'Prompt tokens must be zero or a positive number when provided', 'ValidatePromptTokensNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'AB3AFA26-5936-4C81-9E63-A8C15955BD08');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'C20D9C0F-46F8-412A-84F3-FFCDFE66454C'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('22c6ff4d-5edf-4a02-bcda-d4aa0940851a', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '(isjson([Risks])=TRUE)', 'public ValidateRisksIsJson(result: ValidationResult) {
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
        }', 'Risks must be a valid JSON string so that risk information can be properly stored and processed.', 'ValidateRisksIsJson', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'C20D9C0F-46F8-412A-84F3-FFCDFE66454C');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'DD012AE3-3117-47D8-8ACF-675BF4FCA4FF'
    ) THEN
        INSERT INTO ${mjSchema}."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey")
        VALUES ('f6e97174-3d07-4e0b-85ab-27be91293ccd', (SELECT "ID" FROM ${mjSchema}."vwGeneratedCodeCategories" WHERE "Name"='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([TotalCostUSD] IS NULL OR [TotalCostUSD]>=(0))', 'public ValidateTotalCostUSDNonNegative(result: ValidationResult) {
        if (this.TotalCostUSD != null && this.TotalCostUSD < 0) {
        result.Errors.push(new ValidationErrorInfo(
        "TotalCostUSD",
        "Total cost in USD cannot be negative.",
        this.TotalCostUSD,
        ValidationErrorType.Failure
        ));
        }
        }', 'Total cost in USD must be zero or greater when specified', 'ValidateTotalCostUSDNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'DD012AE3-3117-47D8-8ACF-675BF4FCA4FF');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'dafb023c-f557-4f60-ac58-264943670dc7' OR ("EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND "Name" = 'TaskAssignment')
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
        'dafb023c-f557-4f60-ac58-264943670dc7',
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

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.Task

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Related Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '29DAC57C-41B1-4159-AD13-3DCC45A48D87';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.Outcome

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Related Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '2EDE228D-162D-4A86-858E-6AB3606A4096';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.DecidedByPerson

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Related Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = '51C078ED-A99E-4472-8F05-F38FD92262FE';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Decisions.TaskAssignment

UPDATE ${mjSchema}."EntityField"
SET 
   "Category" = 'Related Information',
   "GeneratedFormSection" = 'Category'
WHERE 
   "ID" = 'DAFB023C-F557-4F60-AC58-264943670DC7';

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

/* Set entity icon to fa fa-tasks */

UPDATE ${mjSchema}."Entity"
               SET "Icon" = 'fa fa-tasks', "__mj_UpdatedAt" = NOW()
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
        "description": "Core decision outcomes, notes, and tracking information",
        "icon": "fa fa-check-circle"
        },
        "Related Information": {
        "description": "Display values and related names for reference",
        "icon": "fa fa-info-circle"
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
        "Related Information": "fa fa-info-circle",
        "System Metadata": "fa fa-cog"
        }', NOW(), NOW());
    END IF;
END $$;


-- ===================== Grants =====================

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: Permissions for vwMeetingLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Meeting Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: spCreateMeetingLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: spUpdateMeetingLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: spDeleteMeetingLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" TO "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Links
-- Item: Permissions for vwTaskLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Links
-- Item: spCreateTaskLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Links
-- Item: spUpdateTaskLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Links
-- Item: spDeleteTaskLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Time Entry Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: Permissions for vwTaskTimeEntryLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskTimeEntryLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Task Time Entry Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: spCreateTaskTimeEntryLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskTimeEntryLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Time Entry Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: spUpdateTaskTimeEntryLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTimeEntryLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Time Entry Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: spDeleteTaskTimeEntryLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskTimeEntryLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$
BEGIN
    IF to_regclass('__mj_BizAppsTasks."vwTasks"') IS NOT NULL THEN
        REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Developer"
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTasks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
    END IF;
END $$;

DO $$
BEGIN
    IF to_regclass('__mj_BizAppsTasks."vwTasks"') IS NOT NULL THEN
        REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Developer"
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTasks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTasks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
    END IF;
END $$;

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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimeApprovers" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimeApprovers" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimeApprovers" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimeApprovers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Time Approvers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: Permissions for vwTimeApprovers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimeApprovers" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimeApprovers" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimeApprovers" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimeApprovers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Time Approvers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: spCreateTimeApprover
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TimeApprover
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Time Approvers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Time Approvers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: spUpdateTimeApprover
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TimeApprover
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Time Approvers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: spDeleteTimeApprover
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TimeApprover
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Time Approvers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheet Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: Permissions for vwTimesheetLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheetLinks" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Timesheet Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: spCreateTimesheetLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TimesheetLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Timesheet Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: spUpdateTimesheetLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TimesheetLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Timesheet Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: spDeleteTimesheetLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TimesheetLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheet Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: Permissions for vwTimesheetSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheetSchedules" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate SQL for MJ_BizApps_Tasks: Timesheet Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: spCreateTimesheetSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TimesheetSchedule
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Timesheet Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: spUpdateTimesheetSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TimesheetSchedule
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Timesheet Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: spDeleteTimesheetSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TimesheetSchedule
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Assignments */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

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

/* spUpdate Permissions for MJ_BizApps_Tasks: Time Approvers */

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

-- WARNING: sp_refreshview '__mj_BizAppsTasks.vwTasksGenerated' has no PostgreSQL equivalent; rebuild the view with CREATE OR REPLACE VIEW so it carries the new columns

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Decisions */
