-- @mj-pg-provenance: split-bake v1 source=V202612051000__v1.18.x__Replace_VideoProvider_With_Core_MeetingProvider.sql source-sha256=a9df2848c3d44e5a4863da1491ddf69c8412e51517eea6e6304967ba184535b2 mode=baked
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_attribute WHERE attrelid = to_regclass('__mj_BizAppsTasks."Meeting"') AND attname = 'MeetingProviderID' AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."Meeting"
        ADD "MeetingProviderID" UUID NULL;
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'FK_Meeting_MeetingProvider'
        AND conrelid = to_regclass('__mj_BizAppsTasks."Meeting"')
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."Meeting"
        ADD CONSTRAINT "FK_Meeting_MeetingProvider"
        FOREIGN KEY ("MeetingProviderID") REFERENCES ${mjSchema}."MeetingProvider"("ID");
    END IF;
END $$;

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."MeetingProviderID" IS
    'Optional MJ Core MeetingProvider (Zoom, Teams, Google Meet) that provisions and maintains this meeting''s platform join link.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_attribute WHERE attrelid = to_regclass('__mj_BizAppsTasks."MeetingSeries"') AND attname = 'MeetingProviderID' AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."MeetingSeries"
        ADD "MeetingProviderID" UUID NULL;
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'FK_MeetingSeries_MeetingProvider'
        AND conrelid = to_regclass('__mj_BizAppsTasks."MeetingSeries"')
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."MeetingSeries"
        ADD CONSTRAINT "FK_MeetingSeries_MeetingProvider"
        FOREIGN KEY ("MeetingProviderID") REFERENCES ${mjSchema}."MeetingProvider"("ID");
    END IF;
END $$;

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingSeries"."MeetingProviderID" IS
    'Optional MJ Core MeetingProvider used by occurrences generated from this series.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_attribute WHERE attrelid = to_regclass('__mj_BizAppsTasks."MeetingType"') AND attname = 'DefaultMeetingProviderID' AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."MeetingType"
        ADD "DefaultMeetingProviderID" UUID NULL;
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'FK_MeetingType_DefaultMeetingProvider'
        AND conrelid = to_regclass('__mj_BizAppsTasks."MeetingType"')
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."MeetingType"
        ADD CONSTRAINT "FK_MeetingType_DefaultMeetingProvider"
        FOREIGN KEY ("DefaultMeetingProviderID") REFERENCES ${mjSchema}."MeetingProvider"("ID");
    END IF;
END $$;

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingType"."DefaultMeetingProviderID" IS
    'Default MJ Core MeetingProvider pre-selected when creating meetings of this type.';

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetings" CASCADE;
DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingSeries" CASCADE;
DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingTypes" CASCADE;

ALTER TABLE __mj_BizAppsTasks."Meeting" DROP CONSTRAINT IF EXISTS "FK_Meeting_VideoProvider";

DROP INDEX IF EXISTS __mj_BizAppsTasks."IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID";

ALTER TABLE __mj_BizAppsTasks."Meeting" DROP COLUMN IF EXISTS "VideoProviderID";

ALTER TABLE __mj_BizAppsTasks."MeetingSeries" DROP CONSTRAINT IF EXISTS "FK_MeetingSeries_VideoProvider";

DROP INDEX IF EXISTS __mj_BizAppsTasks."IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID";

ALTER TABLE __mj_BizAppsTasks."MeetingSeries" DROP COLUMN IF EXISTS "VideoProviderID";

ALTER TABLE __mj_BizAppsTasks."MeetingType" DROP CONSTRAINT IF EXISTS "FK_MeetingType_DefaultVideoProvider";

DROP INDEX IF EXISTS __mj_BizAppsTasks."IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID";

ALTER TABLE __mj_BizAppsTasks."MeetingType" DROP COLUMN IF EXISTS "DefaultVideoProviderID";

DO $$
DECLARE r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = lower('__mj_BizAppsTasks')
          AND p.proname IN (
              'spDeleteVideoProvider',
              'spUpdateVideoProvider',
              'spCreateVideoProvider',
              'trgUpdateVideoProvider_fn'
          )
    LOOP
        EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
    END LOOP;
END $$;

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwVideoProviders" CASCADE;
DROP TABLE IF EXISTS __mj_BizAppsTasks."VideoProvider" CASCADE;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID" ON __mj_BizAppsTasks."MeetingAgendaItem" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID" ON __mj_BizAppsTasks."MeetingAgendaItem" ("ParentID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID" ON __mj_BizAppsTasks."MeetingAgendaItem" ("TypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID" ON __mj_BizAppsTasks."MeetingAgendaItem" ("PresenterPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID" ON __mj_BizAppsTasks."MeetingAgendaItem" ("DeferredToMeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID" ON __mj_BizAppsTasks."MeetingAttendee" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID" ON __mj_BizAppsTasks."MeetingAttendee" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID" ON __mj_BizAppsTasks."MeetingAttendee" ("UserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID" ON __mj_BizAppsTasks."MeetingNote" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID" ON __mj_BizAppsTasks."MeetingNote" ("AgendaItemID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID" ON __mj_BizAppsTasks."MeetingNote" ("AuthorPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID" ON __mj_BizAppsTasks."MeetingNote" ("AIPromptRunID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID" ON __mj_BizAppsTasks."MeetingNote" ("ArtifactID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID" ON __mj_BizAppsTasks."MeetingNote" ("OwnerUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID" ON __mj_BizAppsTasks."MeetingNote" ("TranscriptID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID" ON __mj_BizAppsTasks."MeetingNote" ("PublishedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID" ON __mj_BizAppsTasks."MeetingSeries" ("TypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID" ON __mj_BizAppsTasks."MeetingSeries" ("OrganizerPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID" ON __mj_BizAppsTasks."MeetingSeries" ("CreatedByPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID" ON __mj_BizAppsTasks."MeetingSeries" ("MeetingProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID" ON __mj_BizAppsTasks."MeetingSeriesAttendee" ("SeriesID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID" ON __mj_BizAppsTasks."MeetingSeriesAttendee" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID" ON __mj_BizAppsTasks."MeetingSeriesAttendee" ("UserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID" ON __mj_BizAppsTasks."MeetingType" ("NotesPromptID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID" ON __mj_BizAppsTasks."MeetingType" ("DefaultMeetingProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_TypeID" ON __mj_BizAppsTasks."Meeting" ("TypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_SeriesID" ON __mj_BizAppsTasks."Meeting" ("SeriesID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID" ON __mj_BizAppsTasks."Meeting" ("OrganizerPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID" ON __mj_BizAppsTasks."Meeting" ("CreatedByPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID" ON __mj_BizAppsTasks."Meeting" ("NotetakerSessionID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID" ON __mj_BizAppsTasks."Meeting" ("MeetingProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID" ON __mj_BizAppsTasks."TaskAgentRun" ("TaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID" ON __mj_BizAppsTasks."TaskAgentRun" ("AIAgentRunID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID" ON __mj_BizAppsTasks."TaskTimeEntry" ("TaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID" ON __mj_BizAppsTasks."TaskTimeEntry" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID" ON __mj_BizAppsTasks."TaskTimeEntry" ("TimesheetID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID" ON __mj_BizAppsTasks."TaskTimeEntryLink" ("TaskTimeEntryID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID" ON __mj_BizAppsTasks."TaskTimeEntryLink" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID" ON __mj_BizAppsTasks."TimesheetApproval" ("TimesheetID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID" ON __mj_BizAppsTasks."TimesheetApproval" ("ScopeTaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID" ON __mj_BizAppsTasks."TimesheetApproval" ("ApprovalTaskID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID" ON __mj_BizAppsTasks."TimesheetApproval" ("DecidedByPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID" ON __mj_BizAppsTasks."TimesheetLink" ("TimesheetID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID" ON __mj_BizAppsTasks."TimesheetLink" ("EntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID" ON __mj_BizAppsTasks."TimesheetSchedule" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID" ON __mj_BizAppsTasks."TimesheetSchedule" ("ScopeEntityID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Timesheet_PersonID" ON __mj_BizAppsTasks."Timesheet" ("PersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID" ON __mj_BizAppsTasks."Timesheet" ("SubmittedByUserID");


-- ===================== Helper Functions (fn*) =====================

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'fnMeetingAgendaItemParentID_GetHierarchyMeta'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnMeetingAgendaItemParentID_GetHierarchyMeta"(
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
            __mj_BizAppsTasks."MeetingAgendaItem"
        WHERE
            "ID" = p_RecordID

        UNION ALL

        SELECT
            p."ID",
            p."ParentID",
            c."Depth" + 1 AS "Depth",
            CAST('/' || CAST(p."ID" AS VARCHAR(36)) || c."Path" AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."MeetingAgendaItem" p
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
        FROM __mj_BizAppsTasks."MeetingAgendaItem"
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
           WHERE proname = 'fnMeetingAgendaItemParentID_GetDescendants'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnMeetingAgendaItemParentID_GetDescendants"(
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
            __mj_BizAppsTasks."MeetingAgendaItem"
        WHERE
            "ID" = p_RootID

        UNION ALL

        SELECT
            c."ID",
            c."ParentID",
            p."RelativeDepth" + 1 AS "RelativeDepth",
            CAST(p."Path" || CAST(c."ID" AS VARCHAR(36)) || '/' AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."MeetingAgendaItem" c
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
        CAST(CASE WHEN EXISTS (SELECT 1 FROM __mj_BizAppsTasks."MeetingAgendaItem" WHERE "ParentID" = d."ID") THEN 0 ELSE 1 END AS BOOLEAN) AS "IsLeaf",
        (SELECT COUNT(1) FROM __mj_BizAppsTasks."MeetingAgendaItem" WHERE "ParentID" = d."ID") AS "ChildCount"
    FROM
        CTE_Descendants d
$$ LANGUAGE sql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'fnMeetingAgendaItemParentID_GetAncestors'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnMeetingAgendaItemParentID_GetAncestors"(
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
            __mj_BizAppsTasks."MeetingAgendaItem"
        WHERE
            "ID" = p_RecordID

        UNION ALL

        SELECT
            p."ID",
            p."ParentID",
            c."LevelUp" + 1 AS "LevelUp",
            CAST('/' || CAST(p."ID" AS VARCHAR(36)) || c."Path" AS TEXT) AS "Path"
        FROM
            __mj_BizAppsTasks."MeetingAgendaItem" p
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
           WHERE proname = 'fnMeetingAgendaItemParentID_GetRootID'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."fnMeetingAgendaItemParentID_GetRootID"(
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
            __mj_BizAppsTasks."MeetingAgendaItem"
        WHERE
            "ID" = COALESCE(p_ParentID, p_RecordID)

        UNION ALL

        SELECT
            c."ID",
            c."ParentID",
            c."ID" AS "RootParentID",
            p."Depth" + 1 AS "Depth"
        FROM
            __mj_BizAppsTasks."MeetingAgendaItem" c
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetings" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetings';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetings"
AS SELECT m.*
FROM __mj_BizAppsTasks."Meeting" AS m$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingSeries" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingSeries';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingSeries"
AS SELECT ms.*
FROM __mj_BizAppsTasks."MeetingSeries" AS "ms"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingTypes" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingTypes';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingTypes"
AS SELECT mt.*
FROM __mj_BizAppsTasks."MeetingType" AS "mt"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingAgendaItems" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingAgendaItems';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingAgendaItems"
AS SELECT
    m.*,
    "mjBizAppsTasksMeeting_MeetingID"."Name" AS "Meeting",
    "mjBizAppsTasksMeetingAgendaItem_ParentID"."Name" AS "Parent",
    "mjBizAppsTasksMeetingAgendaItemType_TypeID"."Name" AS "Type",
    "mjBizAppsCommonPerson_PresenterPersonID"."DisplayName" AS "PresenterPerson",
    "mjBizAppsTasksMeeting_DeferredToMeetingID"."Name" AS "DeferredToMeeting",
    "hier_ParentID"."RootID" AS "RootParentID",
    "hier_ParentID"."Depth" AS "ParentIDDepth",
    "hier_ParentID"."Path" AS "ParentIDPath",
    "hier_ParentID"."IsLeaf" AS "ParentIDIsLeaf",
    "hier_ParentID"."ChildCount" AS "ParentIDChildCount"
FROM
    __mj_BizAppsTasks."MeetingAgendaItem" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_MeetingID"
  ON
    m."MeetingID" = "mjBizAppsTasksMeeting_MeetingID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingAgendaItem" AS "mjBizAppsTasksMeetingAgendaItem_ParentID"
  ON
    m."ParentID" = "mjBizAppsTasksMeetingAgendaItem_ParentID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingAgendaItemType" AS "mjBizAppsTasksMeetingAgendaItemType_TypeID"
  ON
    m."TypeID" = "mjBizAppsTasksMeetingAgendaItemType_TypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PresenterPersonID"
  ON
    m."PresenterPersonID" = "mjBizAppsCommonPerson_PresenterPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_DeferredToMeetingID"
  ON
    m."DeferredToMeetingID" = "mjBizAppsTasksMeeting_DeferredToMeetingID"."ID"
LEFT JOIN LATERAL (SELECT * FROM __mj_BizAppsTasks."fnMeetingAgendaItemParentID_GetHierarchyMeta"(m."ID", m."ParentID")) AS "hier_ParentID"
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingAttendees" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingAttendees';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingAttendees"
AS SELECT
    m.*,
    "mjBizAppsTasksMeeting_MeetingID"."Name" AS "Meeting",
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person",
    "MJUser_UserID"."Name" AS "User"
FROM
    __mj_BizAppsTasks."MeetingAttendee" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_MeetingID"
  ON
    m."MeetingID" = "mjBizAppsTasksMeeting_MeetingID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    m."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_UserID"
  ON
    m."UserID" = "MJUser_UserID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingNotes" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingNotes';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingNotes"
AS SELECT
    m.*,
    "mjBizAppsTasksMeeting_MeetingID"."Name" AS "Meeting",
    "mjBizAppsTasksMeetingAgendaItem_AgendaItemID"."Name" AS "AgendaItem",
    "mjBizAppsCommonPerson_AuthorPersonID"."DisplayName" AS "AuthorPerson",
    "MJAIPromptRun_AIPromptRunID"."RunName" AS "AIPromptRun",
    "MJArtifact_ArtifactID"."Name" AS "Artifact",
    "MJUser_OwnerUserID"."Name" AS "OwnerUser",
    "MJTranscript_TranscriptID"."Title" AS "Transcript",
    "MJUser_PublishedByUserID"."Name" AS "PublishedByUser"
FROM
    __mj_BizAppsTasks."MeetingNote" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_MeetingID"
  ON
    m."MeetingID" = "mjBizAppsTasksMeeting_MeetingID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingAgendaItem" AS "mjBizAppsTasksMeetingAgendaItem_AgendaItemID"
  ON
    m."AgendaItemID" = "mjBizAppsTasksMeetingAgendaItem_AgendaItemID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_AuthorPersonID"
  ON
    m."AuthorPersonID" = "mjBizAppsCommonPerson_AuthorPersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."AIPromptRun" AS "MJAIPromptRun_AIPromptRunID"
  ON
    m."AIPromptRunID" = "MJAIPromptRun_AIPromptRunID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Artifact" AS "MJArtifact_ArtifactID"
  ON
    m."ArtifactID" = "MJArtifact_ArtifactID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_OwnerUserID"
  ON
    m."OwnerUserID" = "MJUser_OwnerUserID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Transcript" AS "MJTranscript_TranscriptID"
  ON
    m."TranscriptID" = "MJTranscript_TranscriptID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_PublishedByUserID"
  ON
    m."PublishedByUserID" = "MJUser_PublishedByUserID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingSeries" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingSeries';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingSeries"
AS SELECT
    m.*,
    "mjBizAppsTasksMeetingType_TypeID"."Name" AS "Type",
    "mjBizAppsCommonPerson_OrganizerPersonID"."DisplayName" AS "OrganizerPerson",
    "mjBizAppsCommonPerson_CreatedByPersonID"."DisplayName" AS "CreatedByPerson",
    "MJMeetingProvider_MeetingProviderID"."Name" AS "MeetingProvider"
FROM
    __mj_BizAppsTasks."MeetingSeries" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingType" AS "mjBizAppsTasksMeetingType_TypeID"
  ON
    m."TypeID" = "mjBizAppsTasksMeetingType_TypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_OrganizerPersonID"
  ON
    m."OrganizerPersonID" = "mjBizAppsCommonPerson_OrganizerPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_CreatedByPersonID"
  ON
    m."CreatedByPersonID" = "mjBizAppsCommonPerson_CreatedByPersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."MeetingProvider" AS "MJMeetingProvider_MeetingProviderID"
  ON
    m."MeetingProviderID" = "MJMeetingProvider_MeetingProviderID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingSeriesAttendees" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingSeriesAttendees';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingSeriesAttendees"
AS SELECT
    m.*,
    "mjBizAppsTasksMeetingSeries_SeriesID"."Name" AS "Series",
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person",
    "MJUser_UserID"."Name" AS "User"
FROM
    __mj_BizAppsTasks."MeetingSeriesAttendee" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingSeries" AS "mjBizAppsTasksMeetingSeries_SeriesID"
  ON
    m."SeriesID" = "mjBizAppsTasksMeetingSeries_SeriesID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    m."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_UserID"
  ON
    m."UserID" = "MJUser_UserID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingTypes" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingTypes';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingTypes"
AS SELECT
    m.*,
    "MJAIPrompt_NotesPromptID"."Name" AS "NotesPrompt",
    "MJMeetingProvider_DefaultMeetingProviderID"."Name" AS "DefaultMeetingProvider"
FROM
    __mj_BizAppsTasks."MeetingType" AS m
LEFT OUTER JOIN
    ${mjSchema}."AIPrompt" AS "MJAIPrompt_NotesPromptID"
  ON
    m."NotesPromptID" = "MJAIPrompt_NotesPromptID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."MeetingProvider" AS "MJMeetingProvider_DefaultMeetingProviderID"
  ON
    m."DefaultMeetingProviderID" = "MJMeetingProvider_DefaultMeetingProviderID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetings" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetings';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetings"
AS SELECT
    m.*,
    "mjBizAppsTasksMeetingType_TypeID"."Name" AS "Type",
    "mjBizAppsTasksMeetingSeries_SeriesID"."Name" AS "Series",
    "mjBizAppsCommonPerson_OrganizerPersonID"."DisplayName" AS "OrganizerPerson",
    "mjBizAppsCommonPerson_CreatedByPersonID"."DisplayName" AS "CreatedByPerson",
    "MJNotetakerSession_NotetakerSessionID"."Title" AS "NotetakerSession",
    "MJMeetingProvider_MeetingProviderID"."Name" AS "MeetingProvider"
FROM
    __mj_BizAppsTasks."Meeting" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingType" AS "mjBizAppsTasksMeetingType_TypeID"
  ON
    m."TypeID" = "mjBizAppsTasksMeetingType_TypeID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingSeries" AS "mjBizAppsTasksMeetingSeries_SeriesID"
  ON
    m."SeriesID" = "mjBizAppsTasksMeetingSeries_SeriesID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_OrganizerPersonID"
  ON
    m."OrganizerPersonID" = "mjBizAppsCommonPerson_OrganizerPersonID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_CreatedByPersonID"
  ON
    m."CreatedByPersonID" = "mjBizAppsCommonPerson_CreatedByPersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."NotetakerSession" AS "MJNotetakerSession_NotetakerSessionID"
  ON
    m."NotetakerSessionID" = "MJNotetakerSession_NotetakerSessionID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."MeetingProvider" AS "MJMeetingProvider_MeetingProviderID"
  ON
    m."MeetingProviderID" = "MJMeetingProvider_MeetingProviderID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskAgentRuns" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTaskAgentRuns';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskAgentRuns"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "MJAIAgentRun_AIAgentRunID"."RunName" AS "AIAgentRun"
FROM
    __mj_BizAppsTasks."TaskAgentRun" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."AIAgentRun" AS "MJAIAgentRun_AIAgentRunID"
  ON
    t."AIAgentRunID" = "MJAIAgentRun_AIAgentRunID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskRiskAssessments" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTaskRiskAssessments';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskRiskAssessments"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "MJAIAgentRun_AgentRunID"."RunName" AS "AgentRun"
FROM
    __mj_BizAppsTasks."TaskRiskAssessment" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."AIAgentRun" AS "MJAIAgentRun_AgentRunID"
  ON
    t."AgentRunID" = "MJAIAgentRun_AgentRunID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskTimeEntries" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTaskTimeEntries';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskTimeEntries"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person"
FROM
    __mj_BizAppsTasks."TaskTimeEntry" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    t."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTaskTimers" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTaskTimers';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTaskTimers"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task",
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person"
FROM
    __mj_BizAppsTasks."TaskTimer" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    t."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    t."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"$vsql$;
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
    "mjBizAppsTasksTaskTemplate_RecurrenceTemplateID"."Name" AS "RecurrenceTemplate"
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
    t."RecurrenceTemplateID" = "mjBizAppsTasksTaskTemplate_RecurrenceTemplateID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTimesheetApprovals" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTimesheetApprovals';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTimesheetApprovals"
AS SELECT
    t.*,
    "mjBizAppsTasksTask_ScopeTaskID"."Name" AS "ScopeTask",
    "mjBizAppsTasksTask_ApprovalTaskID"."Name" AS "ApprovalTask",
    "mjBizAppsCommonPerson_DecidedByPersonID"."DisplayName" AS "DecidedByPerson"
FROM
    __mj_BizAppsTasks."TimesheetApproval" AS t
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_ScopeTaskID"
  ON
    t."ScopeTaskID" = "mjBizAppsTasksTask_ScopeTaskID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_ApprovalTaskID"
  ON
    t."ApprovalTaskID" = "mjBizAppsTasksTask_ApprovalTaskID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_DecidedByPersonID"
  ON
    t."DecidedByPersonID" = "mjBizAppsCommonPerson_DecidedByPersonID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwTimesheets" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwTimesheets';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwTimesheets"
AS SELECT
    t.*,
    "mjBizAppsCommonPerson_PersonID"."DisplayName" AS "Person",
    "MJUser_SubmittedByUserID"."Name" AS "SubmittedByUser"
FROM
    __mj_BizAppsTasks."Timesheet" AS t
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_PersonID"
  ON
    t."PersonID" = "mjBizAppsCommonPerson_PersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_SubmittedByUserID"
  ON
    t."SubmittedByUserID" = "MJUser_SubmittedByUserID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwWorkReportItems" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwWorkReportItems';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwWorkReportItems"
AS SELECT
    w.*,
    "mjBizAppsTasksWorkReport_WorkReportID"."Title" AS "WorkReport",
    "mjBizAppsTasksTask_TaskID"."Name" AS "Task"
FROM
    __mj_BizAppsTasks."WorkReportItem" AS w
LEFT OUTER JOIN
    __mj_BizAppsTasks."WorkReport" AS "mjBizAppsTasksWorkReport_WorkReportID"
  ON
    w."WorkReportID" = "mjBizAppsTasksWorkReport_WorkReportID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."Task" AS "mjBizAppsTasksTask_TaskID"
  ON
    w."TaskID" = "mjBizAppsTasksTask_TaskID"."ID"$vsql$;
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
           WHERE proname = 'spUpdateMeetingAgendaItemType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingAgendaItemType"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Code" = COALESCE(p_Code, "Code"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "IconClass" = CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, "IconClass") END,
        "DefaultDurationMinutes" = CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, "DefaultDurationMinutes") END,
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItemTypes" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItemTypes" WHERE "ID" = p_ID;
    END IF;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItems" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingAgendaItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingAgendaItem"
    SET
        "MeetingID" = COALESCE(p_MeetingID, "MeetingID"),
        "ParentID" = CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, "ParentID") END,
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "TypeID" = CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, "TypeID") END,
        "PresenterPersonID" = CASE WHEN p_PresenterPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PresenterPersonID, "PresenterPersonID") END,
        "DurationMinutes" = CASE WHEN p_DurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DurationMinutes, "DurationMinutes") END,
        "Status" = COALESCE(p_Status, "Status"),
        "StartedAt" = CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, "StartedAt") END,
        "EndedAt" = CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, "EndedAt") END,
        "Outcome" = CASE WHEN p_Outcome_Clear = TRUE THEN NULL ELSE COALESCE(p_Outcome, "Outcome") END,
        "DeferredToMeetingID" = CASE WHEN p_DeferredToMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_DeferredToMeetingID, "DeferredToMeetingID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItems" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAgendaItems" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingAgendaItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingAgendaItem"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAttendees" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingAttendee'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingAttendee"
    SET
        "MeetingID" = COALESCE(p_MeetingID, "MeetingID"),
        "PersonID" = CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, "PersonID") END,
        "UserID" = CASE WHEN p_UserID_Clear = TRUE THEN NULL ELSE COALESCE(p_UserID, "UserID") END,
        "Email" = CASE WHEN p_Email_Clear = TRUE THEN NULL ELSE COALESCE(p_Email, "Email") END,
        "DisplayName" = CASE WHEN p_DisplayName_Clear = TRUE THEN NULL ELSE COALESCE(p_DisplayName, "DisplayName") END,
        "Role" = COALESCE(p_Role, "Role"),
        "ResponseStatus" = COALESCE(p_ResponseStatus, "ResponseStatus"),
        "RespondedAt" = CASE WHEN p_RespondedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_RespondedAt, "RespondedAt") END,
        "AttendanceStatus" = COALESCE(p_AttendanceStatus, "AttendanceStatus"),
        "JoinedAt" = CASE WHEN p_JoinedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_JoinedAt, "JoinedAt") END,
        "LeftAt" = CASE WHEN p_LeftAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LeftAt, "LeftAt") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAttendees" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingAttendees" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingAttendee'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingAttendee"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingNotes" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingNote'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingNote"
    SET
        "MeetingID" = COALESCE(p_MeetingID, "MeetingID"),
        "AgendaItemID" = CASE WHEN p_AgendaItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaItemID, "AgendaItemID") END,
        "Kind" = COALESCE(p_Kind, "Kind"),
        "Title" = CASE WHEN p_Title_Clear = TRUE THEN NULL ELSE COALESCE(p_Title, "Title") END,
        "Body" = COALESCE(p_Body, "Body"),
        "Source" = COALESCE(p_Source, "Source"),
        "Status" = COALESCE(p_Status, "Status"),
        "AuthorPersonID" = CASE WHEN p_AuthorPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorPersonID, "AuthorPersonID") END,
        "AIPromptRunID" = CASE WHEN p_AIPromptRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AIPromptRunID, "AIPromptRunID") END,
        "ProposedTasks" = CASE WHEN p_ProposedTasks_Clear = TRUE THEN NULL ELSE COALESCE(p_ProposedTasks, "ProposedTasks") END,
        "ArtifactID" = CASE WHEN p_ArtifactID_Clear = TRUE THEN NULL ELSE COALESCE(p_ArtifactID, "ArtifactID") END,
        "Scope" = COALESCE(p_Scope, "Scope"),
        "OwnerUserID" = CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, "OwnerUserID") END,
        "TranscriptID" = CASE WHEN p_TranscriptID_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptID, "TranscriptID") END,
        "PublishedAt" = CASE WHEN p_PublishedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PublishedAt, "PublishedAt") END,
        "PublishedByUserID" = CASE WHEN p_PublishedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PublishedByUserID, "PublishedByUserID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingNotes" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingNotes" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingNote'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingNote"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeries" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingSeries'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingSeries"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "TypeID" = CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, "TypeID") END,
        "OrganizerPersonID" = COALESCE(p_OrganizerPersonID, "OrganizerPersonID"),
        "RecurrenceRule" = COALESCE(p_RecurrenceRule, "RecurrenceRule"),
        "TimeZone" = COALESCE(p_TimeZone, "TimeZone"),
        "FirstStartsAt" = COALESCE(p_FirstStartsAt, "FirstStartsAt"),
        "DurationMinutes" = COALESCE(p_DurationMinutes, "DurationMinutes"),
        "LocationType" = COALESCE(p_LocationType, "LocationType"),
        "Location" = CASE WHEN p_Location_Clear = TRUE THEN NULL ELSE COALESCE(p_Location, "Location") END,
        "Visibility" = COALESCE(p_Visibility, "Visibility"),
        "Status" = COALESCE(p_Status, "Status"),
        "MaterializedThrough" = CASE WHEN p_MaterializedThrough_Clear = TRUE THEN NULL ELSE COALESCE(p_MaterializedThrough, "MaterializedThrough") END,
        "CreatedByPersonID" = CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, "CreatedByPersonID") END,
        "MeetingProviderID" = CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, "MeetingProviderID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeries" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeries" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingSeries'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingSeries"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeriesAttendees" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingSeriesAttendee'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingSeriesAttendee"
    SET
        "SeriesID" = COALESCE(p_SeriesID, "SeriesID"),
        "PersonID" = CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, "PersonID") END,
        "UserID" = CASE WHEN p_UserID_Clear = TRUE THEN NULL ELSE COALESCE(p_UserID, "UserID") END,
        "Email" = CASE WHEN p_Email_Clear = TRUE THEN NULL ELSE COALESCE(p_Email, "Email") END,
        "DisplayName" = CASE WHEN p_DisplayName_Clear = TRUE THEN NULL ELSE COALESCE(p_DisplayName, "DisplayName") END,
        "Role" = COALESCE(p_Role, "Role"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeriesAttendees" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingSeriesAttendees" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingSeriesAttendee'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingSeriesAttendee"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTypes" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingType"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingType"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Code" = COALESCE(p_Code, "Code"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "IconClass" = CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, "IconClass") END,
        "DefaultDurationMinutes" = CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, "DefaultDurationMinutes") END,
        "DefaultLocationType" = CASE WHEN p_DefaultLocationType_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultLocationType, "DefaultLocationType") END,
        "DefaultVisibility" = CASE WHEN p_DefaultVisibility_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultVisibility, "DefaultVisibility") END,
        "AgendaTemplate" = CASE WHEN p_AgendaTemplate_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaTemplate, "AgendaTemplate") END,
        "NotesPromptID" = CASE WHEN p_NotesPromptID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotesPromptID, "NotesPromptID") END,
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "DefaultMeetingProviderID" = CASE WHEN p_DefaultMeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultMeetingProviderID, "DefaultMeetingProviderID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTypes" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTypes" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingType"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingType"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetings" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeeting'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeeting"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."Meeting"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "TypeID" = CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, "TypeID") END,
        "SeriesID" = CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, "SeriesID") END,
        "OccurrenceStartsAt" = CASE WHEN p_OccurrenceStartsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurrenceStartsAt, "OccurrenceStartsAt") END,
        "Status" = COALESCE(p_Status, "Status"),
        "StartsAt" = COALESCE(p_StartsAt, "StartsAt"),
        "EndsAt" = COALESCE(p_EndsAt, "EndsAt"),
        "TimeZone" = COALESCE(p_TimeZone, "TimeZone"),
        "LocationType" = COALESCE(p_LocationType, "LocationType"),
        "Location" = CASE WHEN p_Location_Clear = TRUE THEN NULL ELSE COALESCE(p_Location, "Location") END,
        "VideoMeetingID" = CASE WHEN p_VideoMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoMeetingID, "VideoMeetingID") END,
        "VideoJoinURL" = CASE WHEN p_VideoJoinURL_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoJoinURL, "VideoJoinURL") END,
        "DialInDetails" = CASE WHEN p_DialInDetails_Clear = TRUE THEN NULL ELSE COALESCE(p_DialInDetails, "DialInDetails") END,
        "OrganizerPersonID" = COALESCE(p_OrganizerPersonID, "OrganizerPersonID"),
        "Visibility" = COALESCE(p_Visibility, "Visibility"),
        "ActualStartedAt" = CASE WHEN p_ActualStartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ActualStartedAt, "ActualStartedAt") END,
        "ActualEndedAt" = CASE WHEN p_ActualEndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ActualEndedAt, "ActualEndedAt") END,
        "CancelledAt" = CASE WHEN p_CancelledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelledAt, "CancelledAt") END,
        "CancellationReason" = CASE WHEN p_CancellationReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancellationReason, "CancellationReason") END,
        "VideoRecordingURL" = CASE WHEN p_VideoRecordingURL_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoRecordingURL, "VideoRecordingURL") END,
        "CreatedByPersonID" = CASE WHEN p_CreatedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_CreatedByPersonID, "CreatedByPersonID") END,
        "TranscriptFetchStatus" = COALESCE(p_TranscriptFetchStatus, "TranscriptFetchStatus"),
        "TranscriptFetchAttempts" = COALESCE(p_TranscriptFetchAttempts, "TranscriptFetchAttempts"),
        "TranscriptNextRetryAt" = CASE WHEN p_TranscriptNextRetryAt_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptNextRetryAt, "TranscriptNextRetryAt") END,
        "TranscriptLastAttemptAt" = CASE WHEN p_TranscriptLastAttemptAt_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptLastAttemptAt, "TranscriptLastAttemptAt") END,
        "TranscriptLastError" = CASE WHEN p_TranscriptLastError_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptLastError, "TranscriptLastError") END,
        "NotetakerSessionID" = CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, "NotetakerSessionID") END,
        "MeetingProviderID" = CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, "MeetingProviderID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetings" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetings" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeeting'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeeting"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."Meeting"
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
           WHERE proname = 'spUpdateTaskActivity'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity"(
    IN p_ID UUID,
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
RETURNS TABLE("ID" UUID, "__mj_CreatedAt" TIMESTAMPTZ, "__mj_UpdatedAt" TIMESTAMPTZ) AS
$$
#variable_conflict use_column
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskActivity"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "PersonID" = CASE WHEN p_PersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_PersonID, "PersonID") END,
        "ActivityType" = COALESCE(p_ActivityType, "ActivityType"),
        "PreviousValue" = CASE WHEN p_PreviousValue_Clear = TRUE THEN NULL ELSE COALESCE(p_PreviousValue, "PreviousValue") END,
        "NewValue" = CASE WHEN p_NewValue_Clear = TRUE THEN NULL ELSE COALESCE(p_NewValue, "NewValue") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY SELECT "ID", "__mj_CreatedAt", "__mj_UpdatedAt" FROM __mj_BizAppsTasks."TaskActivity" WHERE "ID" = p_ID;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAgentRuns" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskAgentRun'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_AIAgentRunID UUID DEFAULT NULL,
    IN p_Role VARCHAR(30) DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskAgentRuns" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskAgentRun"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "AIAgentRunID" = COALESCE(p_AIAgentRunID, "AIAgentRunID"),
        "Role" = COALESCE(p_Role, "Role"),
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAgentRuns" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskAgentRuns" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskAgentRun'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskAgentRun"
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
    IN p_AssignedAt TIMESTAMPTZ DEFAULT NULL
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
           WHERE proname = 'spUpdateTaskCheckIn'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskCheckIn"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "AuthorPersonID" = CASE WHEN p_AuthorPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorPersonID, "AuthorPersonID") END,
        "AuthorUserID" = CASE WHEN p_AuthorUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_AuthorUserID, "AuthorUserID") END,
        "ReportedByAIAgentID" = CASE WHEN p_ReportedByAIAgentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ReportedByAIAgentID, "ReportedByAIAgentID") END,
        "CheckInAt" = COALESCE(p_CheckInAt, "CheckInAt"),
        "HealthStatus" = COALESCE(p_HealthStatus, "HealthStatus"),
        "ConfidenceScore" = CASE WHEN p_ConfidenceScore_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfidenceScore, "ConfidenceScore") END,
        "PreviousValue" = CASE WHEN p_PreviousValue_Clear = TRUE THEN NULL ELSE COALESCE(p_PreviousValue, "PreviousValue") END,
        "NewValue" = CASE WHEN p_NewValue_Clear = TRUE THEN NULL ELSE COALESCE(p_NewValue, "NewValue") END,
        "PercentComplete" = CASE WHEN p_PercentComplete_Clear = TRUE THEN NULL ELSE COALESCE(p_PercentComplete, "PercentComplete") END,
        "Summary" = COALESCE(p_Summary, "Summary"),
        "Blockers" = CASE WHEN p_Blockers_Clear = TRUE THEN NULL ELSE COALESCE(p_Blockers, "Blockers") END,
        "NextSteps" = CASE WHEN p_NextSteps_Clear = TRUE THEN NULL ELSE COALESCE(p_NextSteps, "NextSteps") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskCheckIns" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskCheckIns" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskComment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskComment"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskComment"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "ParentID" = CASE WHEN p_ParentID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentID, "ParentID") END,
        "PersonID" = COALESCE(p_PersonID, "PersonID"),
        "Content" = COALESCE(p_Content, "Content"),
        "IsEdited" = COALESCE(p_IsEdited, "IsEdited"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskComments" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskComments" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskDecisionOutcome'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskDecisionOutcome"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Code" = COALESCE(p_Code, "Code"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "IsTerminal" = COALESCE(p_IsTerminal, "IsTerminal"),
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisionOutcomes" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDecisionOutcomes" WHERE "ID" = p_ID;
    END IF;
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
           WHERE proname = 'spUpdateTaskDependency'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_DependsOnTaskID UUID DEFAULT NULL,
    IN p_DependencyType VARCHAR(50) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskDependencies" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskDependency"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "DependsOnTaskID" = COALESCE(p_DependsOnTaskID, "DependsOnTaskID"),
        "DependencyType" = COALESCE(p_DependencyType, "DependencyType"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDependencies" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskDependencies" WHERE "ID" = p_ID;
    END IF;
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
           WHERE proname = 'spUpdateTaskNotificationConfig'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskNotificationConfig"
    SET
        "TaskTypeID" = CASE WHEN p_TaskTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskTypeID, "TaskTypeID") END,
        "OverdueNotificationsEnabled" = COALESCE(p_OverdueNotificationsEnabled, "OverdueNotificationsEnabled"),
        "OverdueGracePeriodHours" = COALESCE(p_OverdueGracePeriodHours, "OverdueGracePeriodHours"),
        "OverdueRepeatIntervalHours" = CASE WHEN p_OverdueRepeatIntervalHours_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueRepeatIntervalHours, "OverdueRepeatIntervalHours") END,
        "NotifyAssignees" = COALESCE(p_NotifyAssignees, "NotifyAssignees"),
        "NotifyCreator" = COALESCE(p_NotifyCreator, "NotifyCreator"),
        "OverdueActionID" = CASE WHEN p_OverdueActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OverdueActionID, "OverdueActionID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskNotificationConfigs" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskNotificationConfigs" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskNotificationLog'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_NotificationType VARCHAR(50) DEFAULT NULL,
    IN p_NotifiedUserID UUID DEFAULT NULL,
    IN p_NotifiedAt TIMESTAMPTZ DEFAULT NULL
)
RETURNS TABLE("ID" UUID, "__mj_CreatedAt" TIMESTAMPTZ, "__mj_UpdatedAt" TIMESTAMPTZ) AS
$$
#variable_conflict use_column
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskNotificationLog"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "NotificationType" = COALESCE(p_NotificationType, "NotificationType"),
        "NotifiedUserID" = COALESCE(p_NotifiedUserID, "NotifiedUserID"),
        "NotifiedAt" = COALESCE(p_NotifiedAt, "NotifiedAt"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN;
    END IF;

    RETURN QUERY SELECT "ID", "__mj_CreatedAt", "__mj_UpdatedAt" FROM __mj_BizAppsTasks."TaskNotificationLog" WHERE "ID" = p_ID;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRiskAssessments" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskRiskAssessment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskRiskAssessment"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "AssessedAt" = COALESCE(p_AssessedAt, "AssessedAt"),
        "ForecastCompletionDate" = CASE WHEN p_ForecastCompletionDate_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastCompletionDate, "ForecastCompletionDate") END,
        "ForecastConfidence" = CASE WHEN p_ForecastConfidence_Clear = TRUE THEN NULL ELSE COALESCE(p_ForecastConfidence, "ForecastConfidence") END,
        "HealthStatus" = COALESCE(p_HealthStatus, "HealthStatus"),
        "MLBreachProbability" = CASE WHEN p_MLBreachProbability_Clear = TRUE THEN NULL ELSE COALESCE(p_MLBreachProbability, "MLBreachProbability") END,
        "Risks" = COALESCE(p_Risks, "Risks"),
        "AgentRunID" = CASE WHEN p_AgentRunID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgentRunID, "AgentRunID") END,
        "PromptTokens" = CASE WHEN p_PromptTokens_Clear = TRUE THEN NULL ELSE COALESCE(p_PromptTokens, "PromptTokens") END,
        "CompletionTokens" = CASE WHEN p_CompletionTokens_Clear = TRUE THEN NULL ELSE COALESCE(p_CompletionTokens, "CompletionTokens") END,
        "TotalCostUSD" = CASE WHEN p_TotalCostUSD_Clear = TRUE THEN NULL ELSE COALESCE(p_TotalCostUSD, "TotalCostUSD") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRiskAssessments" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRiskAssessments" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskRiskAssessment'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskRiskAssessment"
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
           WHERE proname = 'spUpdateTaskRole'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskRole"(
    IN p_ID UUID,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskRoles" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskRole"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRoles" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskRoles" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTagLink'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink"(
    IN p_ID UUID,
    IN p_TaskID UUID DEFAULT NULL,
    IN p_TagID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTagLinks" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTagLink"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "TagID" = COALESCE(p_TagID, "TagID"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTagLinks" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTagLinks" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTag'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTag"(
    IN p_ID UUID,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_ColorCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_ColorCode VARCHAR(20) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTags" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTag"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "ColorCode" = CASE WHEN p_ColorCode_Clear = TRUE THEN NULL ELSE COALESCE(p_ColorCode, "ColorCode") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTags" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTags" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTemplateItemDependency'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency"(
    IN p_ID UUID,
    IN p_ItemID UUID DEFAULT NULL,
    IN p_DependsOnItemID UUID DEFAULT NULL,
    IN p_DependencyType VARCHAR(50) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTemplateItemDependencies" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTemplateItemDependency"
    SET
        "ItemID" = COALESCE(p_ItemID, "ItemID"),
        "DependsOnItemID" = COALESCE(p_DependsOnItemID, "DependsOnItemID"),
        "DependencyType" = COALESCE(p_DependencyType, "DependencyType"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItemDependencies" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItemDependencies" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTemplateItemRole'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole"(
    IN p_ID UUID,
    IN p_ItemID UUID DEFAULT NULL,
    IN p_RoleID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsTasks."vwTaskTemplateItemRoles" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTemplateItemRole"
    SET
        "ItemID" = COALESCE(p_ItemID, "ItemID"),
        "RoleID" = COALESCE(p_RoleID, "RoleID"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItemRoles" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItemRoles" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTemplateItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTemplateItem"
    SET
        "TemplateID" = COALESCE(p_TemplateID, "TemplateID"),
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "ParentItemID" = CASE WHEN p_ParentItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_ParentItemID, "ParentItemID") END,
        "Priority" = COALESCE(p_Priority, "Priority"),
        "DaysFromStart" = CASE WHEN p_DaysFromStart_Clear = TRUE THEN NULL ELSE COALESCE(p_DaysFromStart, "DaysFromStart") END,
        "HoursEstimated" = CASE WHEN p_HoursEstimated_Clear = TRUE THEN NULL ELSE COALESCE(p_HoursEstimated, "HoursEstimated") END,
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItems" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTemplateItems" WHERE "ID" = p_ID;
    END IF;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntries" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTimeEntry'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTimeEntry"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "PersonID" = COALESCE(p_PersonID, "PersonID"),
        "WorkDate" = COALESCE(p_WorkDate, "WorkDate"),
        "Minutes" = COALESCE(p_Minutes, "Minutes"),
        "StartedAt" = CASE WHEN p_StartedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartedAt, "StartedAt") END,
        "EndedAt" = CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, "EndedAt") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "Source" = COALESCE(p_Source, "Source"),
        "IsBillable" = COALESCE(p_IsBillable, "IsBillable"),
        "TimesheetID" = CASE WHEN p_TimesheetID_Clear = TRUE THEN NULL ELSE COALESCE(p_TimesheetID, "TimesheetID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntries" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimeEntries" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskTimeEntry'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskTimeEntry"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimers" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskTimer'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTimer"
    SET
        "TaskID" = COALESCE(p_TaskID, "TaskID"),
        "PersonID" = COALESCE(p_PersonID, "PersonID"),
        "StartedAt" = COALESCE(p_StartedAt, "StartedAt"),
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "IsBillable" = COALESCE(p_IsBillable, "IsBillable"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimers" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTimers" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTaskTimer'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TaskTimer"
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
           WHERE proname = 'spUpdateTaskTypeStatus'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskTypeStatus"
    SET
        "TaskTypeID" = COALESCE(p_TaskTypeID, "TaskTypeID"),
        "Name" = COALESCE(p_Name, "Name"),
        "Code" = COALESCE(p_Code, "Code"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "MacroStatus" = COALESCE(p_MacroStatus, "MacroStatus"),
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "IsDefault" = COALESCE(p_IsDefault, "IsDefault"),
        "IsTerminal" = COALESCE(p_IsTerminal, "IsTerminal"),
        "Color" = CASE WHEN p_Color_Clear = TRUE THEN NULL ELSE COALESCE(p_Color, "Color") END,
        "IconClass" = CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, "IconClass") END,
        "OnEnterActionID" = CASE WHEN p_OnEnterActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnEnterActionID, "OnEnterActionID") END,
        "OnExitActionID" = CASE WHEN p_OnExitActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnExitActionID, "OnExitActionID") END,
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTypeStatus" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTypeStatus" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTaskType'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTaskType"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TaskType"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "IconClass" = CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, "IconClass") END,
        "DefaultPriority" = COALESCE(p_DefaultPriority, "DefaultPriority"),
        "OnAssignActionID" = CASE WHEN p_OnAssignActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnAssignActionID, "OnAssignActionID") END,
        "OnCompleteActionID" = CASE WHEN p_OnCompleteActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCompleteActionID, "OnCompleteActionID") END,
        "OnOverdueActionID" = CASE WHEN p_OnOverdueActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnOverdueActionID, "OnOverdueActionID") END,
        "OnPercentChangeActionID" = CASE WHEN p_OnPercentChangeActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnPercentChangeActionID, "OnPercentChangeActionID") END,
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "OnRejectActionID" = CASE WHEN p_OnRejectActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnRejectActionID, "OnRejectActionID") END,
        "OnCancelActionID" = CASE WHEN p_OnCancelActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCancelActionID, "OnCancelActionID") END,
        "Code" = COALESCE(p_Code, "Code"),
        "OnCreateActionID" = CASE WHEN p_OnCreateActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnCreateActionID, "OnCreateActionID") END,
        "OnStatusChangeActionID" = CASE WHEN p_OnStatusChangeActionID_Clear = TRUE THEN NULL ELSE COALESCE(p_OnStatusChangeActionID, "OnStatusChangeActionID") END,
        "IsApproval" = COALESCE(p_IsApproval, "IsApproval"),
        "ExtensionEntity" = CASE WHEN p_ExtensionEntity_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtensionEntity, "ExtensionEntity") END,
        "RequiresAssigneeDecision" = COALESCE(p_RequiresAssigneeDecision, "RequiresAssigneeDecision"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTypes" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTaskTypes" WHERE "ID" = p_ID;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetApprovals" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTimesheetApproval'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."TimesheetApproval"
    SET
        "TimesheetID" = COALESCE(p_TimesheetID, "TimesheetID"),
        "SubmissionRound" = COALESCE(p_SubmissionRound, "SubmissionRound"),
        "ScopeTaskID" = CASE WHEN p_ScopeTaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_ScopeTaskID, "ScopeTaskID") END,
        "ApprovalTaskID" = COALESCE(p_ApprovalTaskID, "ApprovalTaskID"),
        "Minutes" = COALESCE(p_Minutes, "Minutes"),
        "BillableMinutes" = COALESCE(p_BillableMinutes, "BillableMinutes"),
        "EntryCount" = COALESCE(p_EntryCount, "EntryCount"),
        "SnapshotHash" = COALESCE(p_SnapshotHash, "SnapshotHash"),
        "Status" = COALESCE(p_Status, "Status"),
        "DecidedByPersonID" = CASE WHEN p_DecidedByPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedByPersonID, "DecidedByPersonID") END,
        "DecidedAt" = CASE WHEN p_DecidedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedAt, "DecidedAt") END,
        "DecisionNotes" = CASE WHEN p_DecisionNotes_Clear = TRUE THEN NULL ELSE COALESCE(p_DecisionNotes, "DecisionNotes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetApprovals" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheetApprovals" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTimesheetApproval'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."TimesheetApproval"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheets" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateTimesheet'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateTimesheet"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."Timesheet"
    SET
        "PersonID" = COALESCE(p_PersonID, "PersonID"),
        "PeriodStart" = COALESCE(p_PeriodStart, "PeriodStart"),
        "PeriodEnd" = COALESCE(p_PeriodEnd, "PeriodEnd"),
        "Status" = COALESCE(p_Status, "Status"),
        "SubmittedAt" = CASE WHEN p_SubmittedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_SubmittedAt, "SubmittedAt") END,
        "SubmittedByUserID" = CASE WHEN p_SubmittedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubmittedByUserID, "SubmittedByUserID") END,
        "TotalMinutes" = COALESCE(p_TotalMinutes, "TotalMinutes"),
        "BillableMinutes" = COALESCE(p_BillableMinutes, "BillableMinutes"),
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheets" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwTimesheets" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteTimesheet'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteTimesheet"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."Timesheet"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwWorkReportItems" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateWorkReportItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."WorkReportItem"
    SET
        "WorkReportID" = COALESCE(p_WorkReportID, "WorkReportID"),
        "TaskID" = CASE WHEN p_TaskID_Clear = TRUE THEN NULL ELSE COALESCE(p_TaskID, "TaskID") END,
        "Section" = COALESCE(p_Section, "Section"),
        "Summary" = COALESCE(p_Summary, "Summary"),
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwWorkReportItems" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwWorkReportItems" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteWorkReportItem'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."WorkReportItem"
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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingAgendaItemType_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingAgendaItemType" ON __mj_BizAppsTasks."MeetingAgendaItemType";
CREATE TRIGGER "trgUpdateMeetingAgendaItemType"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingAgendaItemType"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingAgendaItemType_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingAgendaItem_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingAgendaItem" ON __mj_BizAppsTasks."MeetingAgendaItem";
CREATE TRIGGER "trgUpdateMeetingAgendaItem"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingAgendaItem"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingAgendaItem_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingAttendee_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingAttendee" ON __mj_BizAppsTasks."MeetingAttendee";
CREATE TRIGGER "trgUpdateMeetingAttendee"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingAttendee"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingAttendee_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingNote_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingNote" ON __mj_BizAppsTasks."MeetingNote";
CREATE TRIGGER "trgUpdateMeetingNote"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingNote"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingNote_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingSeries_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingSeries" ON __mj_BizAppsTasks."MeetingSeries";
CREATE TRIGGER "trgUpdateMeetingSeries"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingSeries"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingSeries_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingSeriesAttendee_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingSeriesAttendee" ON __mj_BizAppsTasks."MeetingSeriesAttendee";
CREATE TRIGGER "trgUpdateMeetingSeriesAttendee"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingSeriesAttendee"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingSeriesAttendee_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingType_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingType" ON __mj_BizAppsTasks."MeetingType";
CREATE TRIGGER "trgUpdateMeetingType"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingType"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingType_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeeting_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeeting" ON __mj_BizAppsTasks."Meeting";
CREATE TRIGGER "trgUpdateMeeting"
    BEFORE UPDATE ON __mj_BizAppsTasks."Meeting"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeeting_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskActivity_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskActivity" ON __mj_BizAppsTasks."TaskActivity";
CREATE TRIGGER "trgUpdateTaskActivity"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskActivity"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskActivity_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskAgentRun_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskAgentRun" ON __mj_BizAppsTasks."TaskAgentRun";
CREATE TRIGGER "trgUpdateTaskAgentRun"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskAgentRun"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskAgentRun_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskCheckIn_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskCheckIn" ON __mj_BizAppsTasks."TaskCheckIn";
CREATE TRIGGER "trgUpdateTaskCheckIn"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskCheckIn"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskCheckIn_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskComment_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskComment" ON __mj_BizAppsTasks."TaskComment";
CREATE TRIGGER "trgUpdateTaskComment"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskComment"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskComment_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskDecisionOutcome_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskDecisionOutcome" ON __mj_BizAppsTasks."TaskDecisionOutcome";
CREATE TRIGGER "trgUpdateTaskDecisionOutcome"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskDecisionOutcome"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskDecisionOutcome_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskDependency_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskDependency" ON __mj_BizAppsTasks."TaskDependency";
CREATE TRIGGER "trgUpdateTaskDependency"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskDependency"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskDependency_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskNotificationConfig_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskNotificationConfig" ON __mj_BizAppsTasks."TaskNotificationConfig";
CREATE TRIGGER "trgUpdateTaskNotificationConfig"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskNotificationConfig"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskNotificationConfig_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskNotificationLog_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskNotificationLog" ON __mj_BizAppsTasks."TaskNotificationLog";
CREATE TRIGGER "trgUpdateTaskNotificationLog"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskNotificationLog"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskNotificationLog_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskRiskAssessment_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskRiskAssessment" ON __mj_BizAppsTasks."TaskRiskAssessment";
CREATE TRIGGER "trgUpdateTaskRiskAssessment"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskRiskAssessment"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskRiskAssessment_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskRole_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskRole" ON __mj_BizAppsTasks."TaskRole";
CREATE TRIGGER "trgUpdateTaskRole"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskRole"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskRole_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTagLink_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTagLink" ON __mj_BizAppsTasks."TaskTagLink";
CREATE TRIGGER "trgUpdateTaskTagLink"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTagLink"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTagLink_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTag_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTag" ON __mj_BizAppsTasks."TaskTag";
CREATE TRIGGER "trgUpdateTaskTag"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTag"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTag_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTemplateItemDependency_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTemplateItemDependency" ON __mj_BizAppsTasks."TaskTemplateItemDependency";
CREATE TRIGGER "trgUpdateTaskTemplateItemDependency"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTemplateItemDependency"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTemplateItemDependency_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTemplateItemRole_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTemplateItemRole" ON __mj_BizAppsTasks."TaskTemplateItemRole";
CREATE TRIGGER "trgUpdateTaskTemplateItemRole"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTemplateItemRole"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTemplateItemRole_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTemplateItem_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTemplateItem" ON __mj_BizAppsTasks."TaskTemplateItem";
CREATE TRIGGER "trgUpdateTaskTemplateItem"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTemplateItem"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTemplateItem_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTimeEntry_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTimeEntry" ON __mj_BizAppsTasks."TaskTimeEntry";
CREATE TRIGGER "trgUpdateTaskTimeEntry"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTimeEntry"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTimeEntry_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTimer_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTimer" ON __mj_BizAppsTasks."TaskTimer";
CREATE TRIGGER "trgUpdateTaskTimer"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTimer"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTimer_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTypeStatus_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskTypeStatus" ON __mj_BizAppsTasks."TaskTypeStatus";
CREATE TRIGGER "trgUpdateTaskTypeStatus"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskTypeStatus"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskTypeStatus_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTaskType_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTaskType" ON __mj_BizAppsTasks."TaskType";
CREATE TRIGGER "trgUpdateTaskType"
    BEFORE UPDATE ON __mj_BizAppsTasks."TaskType"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTaskType_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheetApproval_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTimesheetApproval" ON __mj_BizAppsTasks."TimesheetApproval";
CREATE TRIGGER "trgUpdateTimesheetApproval"
    BEFORE UPDATE ON __mj_BizAppsTasks."TimesheetApproval"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheetApproval_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheet_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateTimesheet" ON __mj_BizAppsTasks."Timesheet";
CREATE TRIGGER "trgUpdateTimesheet"
    BEFORE UPDATE ON __mj_BizAppsTasks."Timesheet"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateTimesheet_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateWorkReportItem_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateWorkReportItem" ON __mj_BizAppsTasks."WorkReportItem";
CREATE TRIGGER "trgUpdateWorkReportItem"
    BEFORE UPDATE ON __mj_BizAppsTasks."WorkReportItem"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateWorkReportItem_func"();


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

---------------------------------------------------------------------------
-- 5. Remove dropped VideoProvider and legacy column MJ metadata explicitly
---------------------------------------------------------------------------
DELETE FROM ${mjSchema}."EntityRelationship"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
   OR "RelatedEntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."EntityIndexField"
WHERE "EntityFieldID" IN (
    SELECT "ID"
    FROM ${mjSchema}."EntityField"
    WHERE ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" IN ('VideoProviderID', 'VideoProvider'))
       OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" IN ('VideoProviderID', 'VideoProvider'))
       OR ("EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "Name" IN ('DefaultVideoProviderID', 'DefaultVideoProvider'))
       OR "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
)
   OR "EntityIndexID" IN (
    SELECT "ID"
    FROM ${mjSchema}."EntityIndex"
    WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
);

DELETE FROM ${mjSchema}."EntityIndex"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."EntityUniqueKey"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."EntityFieldValue"
WHERE "EntityFieldID" IN (
    SELECT "ID"
    FROM ${mjSchema}."EntityField"
    WHERE ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" IN ('VideoProviderID', 'VideoProvider'))
       OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" IN ('VideoProviderID', 'VideoProvider'))
       OR ("EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "Name" IN ('DefaultVideoProviderID', 'DefaultVideoProvider'))
       OR "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
);

DELETE FROM ${mjSchema}."EntityField"
WHERE ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" IN ('VideoProviderID', 'VideoProvider'))
   OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" IN ('VideoProviderID', 'VideoProvider'))
   OR ("EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "Name" IN ('DefaultVideoProviderID', 'DefaultVideoProvider'))
   OR "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

UPDATE ${mjSchema}."EntityField"
SET "RelatedEntityID" = NULL
WHERE "RelatedEntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."EntityPermission"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."ApplicationEntity"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."UserApplicationEntity"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."UserFavorite"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."UserRecordLog"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

UPDATE ${mjSchema}."AuditLog"
SET "EntityID" = NULL
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."VersionLabelItem"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
   OR "RecordChangeID" IN (
       SELECT "ID"
       FROM ${mjSchema}."RecordChange"
       WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
   );

UPDATE ${mjSchema}."RecordChange"
SET "RestoredFromID" = NULL
WHERE "RestoredFromID" IN (
    SELECT "ID"
    FROM ${mjSchema}."RecordChange"
    WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
);

DELETE FROM ${mjSchema}."RecordChange"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."UserViewRunDetail"
WHERE "UserViewRunID" IN (
    SELECT "ID"
    FROM ${mjSchema}."UserViewRun"
    WHERE "UserViewID" IN (
        SELECT "ID"
        FROM ${mjSchema}."UserView"
        WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
    )
);

DELETE FROM ${mjSchema}."UserViewRun"
WHERE "UserViewID" IN (
    SELECT "ID"
    FROM ${mjSchema}."UserView"
    WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824'
);

DELETE FROM ${mjSchema}."UserView"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

UPDATE ${mjSchema}."UserViewCategory"
SET "ParentID" = NULL
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."UserViewCategory"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."EntitySetting"
WHERE "EntityID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DELETE FROM ${mjSchema}."Entity"
WHERE "ID" = '79634853-B251-4DD5-B1D3-35001E4A0824';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'ea2b4df2-4ee6-4604-b8de-05a7a96a0653' OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" = 'MeetingProviderID')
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
        'ea2b4df2-4ee6-4604-b8de-05a7a96a0653',
        '02B53C81-832E-428A-8CE8-493189EE4B28', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Series"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'),
        'MeetingProviderID',
        'Meeting Provider ID',
        'Optional MJ Core MeetingProvider used by occurrences generated from this series.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9',
        'ID',
        FALSE,
        FALSE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '1e8984ce-e559-43cb-a1c0-c451e9e1e6a7' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'MeetingProviderID')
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
        '1e8984ce-e559-43cb-a1c0-c451e9e1e6a7',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'MeetingProviderID',
        'Meeting Provider ID',
        'Optional MJ Core MeetingProvider (Zoom, Teams, Google Meet) that provisions and maintains this meeting''s platform join link.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9',
        'ID',
        FALSE,
        FALSE,
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '33209986-9b0d-498c-97fa-66c103d1a5e8' OR ("EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "Name" = 'DefaultMeetingProviderID')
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
        '33209986-9b0d-498c-97fa-66c103d1a5e8',
        '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Types"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4'),
        'DefaultMeetingProviderID',
        'Default Meeting Provider ID',
        'Default MJ Core MeetingProvider pre-selected when creating meetings of this type.',
        'UUID',
        16,
        0,
        0,
        TRUE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9',
        'ID',
        FALSE,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        FALSE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('405584fc-7686-4073-8347-b8b89e7ce353', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_ApprovalTask', 'ApprovalTaskID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('bd8b4083-5d55-46dd-bbd6-c88e45bee7f6', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_Part_Round', 'TimesheetID,SubmissionRound,ScopeTaskID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('4afa69db-6b8a-449d-8b44-711b7187884e', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'UQ_TaskAgentRun_Task_Run', 'TaskID,AIAgentRunID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('91f8802b-b2c6-40f5-8d4e-8c9dc8982152', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'UQ_TaskDependency_Unique', 'TaskID,DependsOnTaskID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('3b7fac45-cf82-4da7-88f8-8f261c5f2fba', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Code', 'Code', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('6891cf3b-f131-4c8e-90f3-bb8f606834c2', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Name', 'Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('07d9c994-a9f7-4cdd-b35e-12fd226c5efd', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Meeting', 'MeetingID,EntityID,RecordID', '([MeetingID] IS NOT NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('9e18deee-475f-4267-8002-108cc9289635', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Series', 'SeriesID,EntityID,RecordID', '([SeriesID] IS NOT NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('3d63e40d-008f-49b4-9ece-62260cd569cc', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'UQ_TaskRole_Name', 'Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('aafc5fca-6cad-4511-9c18-aed3e7c147ca', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'UQ_TaskTimeEntryLink_Target', 'TaskTimeEntryID,EntityID,RecordID,Relationship', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('bbb5af5d-1b31-4da3-986a-264b6786d219', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'UQ_TaskTag_Name', 'Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('a7aa3c37-ff35-4287-bf45-8246ef85ff2a', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Code', 'Code', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('46078b64-203e-47a2-b796-3f4290e08ea6', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Name', 'Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('66a67747-9f84-478c-8125-c779b7b30cb2', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Code', 'TaskTypeID,Code', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('b9a1111a-9ccc-49aa-9011-4b8e45f3974d', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Name', 'TaskTypeID,Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('9aad77e0-62cf-471b-9cd3-8b7e1bdf643e', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Primary', 'MeetingID', '([IsPrimary]=TRUE)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('030e78d1-edf5-442d-b37d-cb02132cf208', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'UQ_TaskTimer_Person', 'PersonID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('5d18ee45-89dc-4064-98de-205a976d0bfc', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Email', 'MeetingID,Email', '([PersonID] IS NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('fece26a2-5f6e-4c07-a592-e1f7b1c8a6de', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Organizer', 'MeetingID', '([Role]=''Organizer'')');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('cae19ba4-cbdf-4faa-9197-e0dbaa2f292c', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Person', 'MeetingID,PersonID', '([PersonID] IS NOT NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('45a007f7-e593-4874-9ea0-adecdada13d9', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'UQ_TaskTemplateItemDep_Unique', 'ItemID,DependsOnItemID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('ef924dd7-9740-4458-a199-5d3d9dbb40be', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'UQ_TaskNotificationConfig_TaskType', 'TaskTypeID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('bef86b25-6b85-4f8d-b10d-27885cff597d', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'UQ_WorkReport_Person_Period', 'PersonID,PeriodStart,PeriodEnd', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('0c51b204-c20d-4dc3-98b4-727d416f8705', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'UQ_TaskTemplateItemRole_Unique', 'ItemID,RoleID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('f47ee68a-13c3-4970-96ec-1a6689d221dd', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'UX_Task_RecurringPlaybook_Org_Period', 'RecurrenceTemplateID,OrganizationID,RecurrencePeriodKey', '([RecurrenceTemplateID] IS NOT NULL AND [OrganizationID] IS NOT NULL AND [RecurrencePeriodKey] IS NOT NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('ee295984-8859-4208-919d-5bc84233d76e', 'B92E802C-5C1B-486D-B021-03E47069502C', 'UQ_TaskLink_Unique', 'TaskID,EntityID,RecordID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('86a60683-7e2d-4458-833d-23c5e489264c', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Code', 'Code', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('98ff682f-3280-4f4f-8f1d-c3ef12df4098', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Name', 'Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('1b9fb4f4-f6af-4450-8313-95644b949e6f', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Code', 'Code', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('0421c9a4-44aa-4011-bcc9-6111a136458a', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Name', 'Name', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('8dc543e3-1be2-4a1f-97a1-fd881c415ffe', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'UQ_TimesheetLink_Target', 'TimesheetID,EntityID,RecordID,Relationship', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('7cb48ffb-5e7b-4990-85e9-0016f3686ad8', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'UX_Meeting_Series_Occurrence', 'SeriesID,OccurrenceStartsAt', '([SeriesID] IS NOT NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('a9fcab97-2f73-4e18-91ec-e0fc6ae03087', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'UQ_TaskAssignment_Unique', 'TaskID,AssigneeEntityID,AssigneeRecordID,RoleID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('70f2971b-a3b4-4ac5-b65c-0d706691e88e', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Email', 'SeriesID,Email', '([PersonID] IS NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('430e1089-5fff-4569-9a0a-a14d655021eb', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Person', 'SeriesID,PersonID', '([PersonID] IS NOT NULL)');

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('701f7989-4300-4d74-91e4-db6d4328e8a2', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'UQ_TaskTagLink_Unique', 'TaskID,TagID', NULL);

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('dba93d60-8123-4498-b8d5-bc4f6dfd966b', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'UQ_Timesheet_Person_Period', 'PersonID,PeriodStart,PeriodEnd', NULL);

/* SQL text to sync entity indexes (213 added, 0 updated, 0 removed) */

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6877ce57-ff53-4755-848d-c49c90f895d0', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'f6dd83f4-7df6-4c2f-86b1-5542bf3c75cb', ei."ID", '0DD12734-CA7B-42E5-B658-B2BF2B210658', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '598698fb-79a0-49bc-8f84-40e8f1561dc1', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3d3273e5-383f-447f-a719-2f424af6ccae', ei."ID", 'DE0E4D3F-A983-4D85-9C30-7D4A033B72AF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '005b2f72-ff75-4abc-90c5-4917aff377a4', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ArtifactID] IS NOT NULL)', FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7e8e2c2f-efa8-4e8d-b4d8-30fc5170b57c', ei."ID", '13C9A065-8889-43C8-83BE-209259A0BBDC', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '95688ef7-384f-4386-be7b-ef918d4a91f2', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '35c49d97-01c4-4b26-a853-87905502af17', ei."ID", '0278FEAE-9F92-43C6-AFBD-E19EF9712866', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a420e198-8525-4eae-a285-2ca7d61dd516', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '15647567-2f3a-4d4a-a4ac-5f27e44691cf', ei."ID", '8DB670A7-1316-4EEA-99B4-91D32AA896FF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '678871fd-44aa-4861-9ee3-c58670fea3e0', '02892041-B070-475D-9486-5570486DDBEC', 'PK_MeetingNote', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'PK_MeetingNote');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '45ebad14-425c-446a-8d61-e0b8d337ab98', ei."ID", '097E582B-9CD6-40BB-A382-152FF2EAB44D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'PK_MeetingNote' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c0c062de-8269-49de-8eb5-0708e4b71c2c', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9ed75b91-ff0c-41a0-a883-8b1a673bff8d', ei."ID", '099563E0-AEB7-4EEF-871E-9F2EB3B0CB38', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'be51239f-178b-479b-aa87-8cdd03c5b5f8', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'f42c18fe-0d34-4259-8240-e364af418e62', ei."ID", 'C3CE03E6-250D-4CB3-A6C1-9BA1F1FA3A68', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd9c7e993-b52e-4af3-8700-41b98b020fb5', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1dc0232d-e123-43bc-b7f9-a3f7be0cf7d6', ei."ID", '5899CC1B-C4AC-44B6-97F4-7F7816FB6276', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '35b86cc7-06eb-4142-9c3f-cb35a29043f5', '02B53C81-832E-428A-8CE8-493189EE4B28', 'PK_MeetingSeries', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing."Name" = 'PK_MeetingSeries');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bf36ef49-60b6-4930-a290-11ea262ca6f3', ei."ID", '867DF080-F43E-4003-91C1-1DD75F11D8BF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei."Name" = 'PK_MeetingSeries' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd4fdf19b-f2a9-4a81-8801-6d8c246d7752', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3b619727-01e1-4aa2-8f76-b3f7b6020596', ei."ID", 'DA4B81FD-828E-4B52-B51E-A56A2216A124', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '92bda277-b3c4-44dd-a152-cb2e226f960d', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1459b0b9-8012-494b-8e54-c18552bb32f5', ei."ID", '8BEE7526-7AFF-4767-8BA2-6A752B8B7000', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'acf08738-a412-4a3b-8eb4-d0d09380763d', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5ba009d7-9d7b-4f8f-999a-f42b47c6bcfe', ei."ID", '313378B3-A046-4A6E-A58D-7D1CE9486988', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '161f0258-789f-4b87-a17f-aa1c6e251194', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'f89a7d37-c686-4a2a-a8c7-ee71c06cb7bb', ei."ID", '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fb934b1a-b29c-4863-9c1d-5944bdb55ce1', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_TimesheetApproval_Timesheet', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'IDX_TimesheetApproval_Timesheet');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '18f776ad-0312-4aa3-8ac4-d073dc5380bd', ei."ID", '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'IDX_TimesheetApproval_Timesheet' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'fd9fa707-8f58-4e86-b817-1ebe1b4ee445', ei."ID", 'BDBEC7EF-0A27-480E-8DD3-B1697358CF3A', NULL, 2, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'IDX_TimesheetApproval_Timesheet' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6891c391-f7fb-4797-8601-1b18198b1000', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'PK_TimesheetApproval', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'PK_TimesheetApproval');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5324d3d4-92d2-49bb-bd5f-d74bf667cdbd', ei."ID", '4F2AE59E-B44E-457D-8F74-FB49960B042C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'PK_TimesheetApproval' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a56d27d1-3be2-45b1-b042-d7d01efad569', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_ApprovalTask', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'UQ_TimesheetApproval_ApprovalTask');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '71947bdb-fb7b-4353-847a-520c0c291c62', ei."ID", 'DA4B81FD-828E-4B52-B51E-A56A2216A124', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'UQ_TimesheetApproval_ApprovalTask' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '4c2adb81-e6d8-42d0-a5aa-aebdc8e7ae6c', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_Part_Round', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing."Name" = 'UQ_TimesheetApproval_Part_Round');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b84fe76e-6cf1-43f7-8722-75616345691e', ei."ID", '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'UQ_TimesheetApproval_Part_Round' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9db5ba7c-311a-4e7c-b2cb-38c85462cbad', ei."ID", 'BDBEC7EF-0A27-480E-8DD3-B1697358CF3A', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'UQ_TimesheetApproval_Part_Round' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8550828a-a283-4fd1-84d3-a0ac01bb5eee', ei."ID", '313378B3-A046-4A6E-A58D-7D1CE9486988', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei."Name" = 'UQ_TimesheetApproval_Part_Round' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fac0a6a8-1eca-4fdd-9ae7-e82622aed4b3', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '27dd16b3-4b53-4238-b5e1-06c8521bb677', ei."ID", 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '294d9421-2178-4757-85c9-270448c44ff9', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9b038757-a7bb-474a-9940-cdc8263ae1c9', ei."ID", '16554986-6995-435A-A9F6-62C837D5FD72', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6e009c50-70eb-4258-b75e-02359484e185', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_TaskAgentRun_AIAgentRun', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing."Name" = 'IDX_TaskAgentRun_AIAgentRun');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5f2fcea2-9f45-49d1-81d3-1e2412e0f608', ei."ID", 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei."Name" = 'IDX_TaskAgentRun_AIAgentRun' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f1dc8f8c-84ba-4838-ba7c-04c677703f57', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'PK_TaskAgentRun', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing."Name" = 'PK_TaskAgentRun');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'adb1278c-78ae-4d06-b1f9-e347f9c66df7', ei."ID", '10A4264B-9519-4C9D-8F43-855A97D402A7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei."Name" = 'PK_TaskAgentRun' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9c6d1cd2-757f-4c8d-9d6a-d4691a05c167', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'UQ_TaskAgentRun_Task_Run', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing."Name" = 'UQ_TaskAgentRun_Task_Run');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '26486c61-1301-43a8-9e28-60a6201a4305', ei."ID", '16554986-6995-435A-A9F6-62C837D5FD72', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei."Name" = 'UQ_TaskAgentRun_Task_Run' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c73a58de-0f89-482f-9309-f1c8c695ee29', ei."ID", 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei."Name" = 'UQ_TaskAgentRun_Task_Run' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '0e5f17f2-0575-4129-9ebc-13a166abc827', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '834dad47-e201-46dc-b234-26a2c00fca85', ei."ID", 'C1AB9B69-EDB0-4326-9DAD-420D0436C3F1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e48e45b5-000e-4669-87dc-50c13f963027', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3757725c-925e-4cff-968c-5479ad3f1b92', ei."ID", '4DA0EEC6-3DC7-404C-9694-A65E1B58093C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5896426f-b087-4425-a6c7-ef8ac61eb5ae', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IX_TaskCategory_OrganizationID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([OrganizationID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing."Name" = 'IX_TaskCategory_OrganizationID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd82754c5-d6b5-4363-a51f-80a4b4da0f9b', ei."ID", 'C1AB9B69-EDB0-4326-9DAD-420D0436C3F1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei."Name" = 'IX_TaskCategory_OrganizationID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'bccc1a8d-818a-4aa8-bf79-b89a0e133b1e', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'PK_TaskCategory', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing."Name" = 'PK_TaskCategory');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bf823ffa-fb3c-4f18-a211-9040b831eaa4', ei."ID", 'C2856D8E-31D8-4F13-A94A-2254C7427C69', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei."Name" = 'PK_TaskCategory' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '27379038-4c0e-499e-9fff-43e04dfdcf2b', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '62fa5fec-6f35-41fb-ace1-d49a2c1c41eb', ei."ID", '0704AD59-838F-49D6-9891-C5930C890258', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b56ec80f-f52a-4b00-8994-a9f206489698', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '89d97830-7ce4-42fb-b81b-9c87b989e195', ei."ID", '9CCC0485-5B84-4120-9E9B-4D1A89999973', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '462d41f5-9c7d-49e4-a7ad-323d06a38e47', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'PK_TaskDependency', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing."Name" = 'PK_TaskDependency');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'acc83b7b-37ec-4563-a79c-0be33ff22224', ei."ID", '6C4A40DA-0866-4CA0-9F7D-12EC6064AEF1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei."Name" = 'PK_TaskDependency' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f1cd475a-fd52-4e94-99c9-5f82bd284cfc', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'UQ_TaskDependency_Unique', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing."Name" = 'UQ_TaskDependency_Unique');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3332bfdd-6153-420d-bde0-55a4b1d9c43e', ei."ID", '9CCC0485-5B84-4120-9E9B-4D1A89999973', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei."Name" = 'UQ_TaskDependency_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e3864966-506d-4ec4-b7cc-62a03dd7e6ea', ei."ID", '0704AD59-838F-49D6-9891-C5930C890258', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei."Name" = 'UQ_TaskDependency_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ec6bd095-30d8-44a6-9cf7-d9049f446988', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'af8daa81-a610-4eb2-a83c-f2ab6d8790d4', ei."ID", '2352E1F5-18CA-4495-85DA-516FEFC20463', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '3a5994d2-e9e8-4447-93b2-5f6019c699bc', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2987a510-3405-4ea5-aec1-e87ba44ef865', ei."ID", 'A86F3057-5E26-450F-A958-2C1F63DD2A88', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '31233425-ef71-4624-b2ea-7c811a70f436', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a1c922a8-88ae-423e-baf0-747f5ecc23a9', ei."ID", '31F3F7CC-C0D0-4DD9-84F1-255BDB54DFAE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '79f96f47-22e2-4c79-ba72-d07d74ae6ad8', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '77a20127-ada0-4c04-8aeb-c6170cec0d3c', ei."ID", '555144F5-34AE-40A7-8C06-DE892DE859B7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '952e22a3-531f-4797-95d2-336edb0bdc70', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '944f1673-814b-4429-871e-83a6225924b9', ei."ID", '86E954FA-9304-49F6-AD53-7EA09875FD87', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '35cca6b2-6416-4d0f-b2a4-9209aeed5ab3', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7a0f7fa7-3313-4195-b3f5-76214f6e2a4b', ei."ID", 'D6D015D3-C9D9-4EAC-B17C-4EAD902B6322', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a7082bb2-e72d-4093-825d-2a7c0f61bb96', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2b119670-7adf-4357-86b0-5589cff82d88', ei."ID", '04B4F98D-F79D-4A84-9F63-FB5FFAC014D5', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fe96f76e-7373-4da0-8eee-1c87203b223b', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c6869ec6-e537-40b3-b27a-fc721ea7be1d', ei."ID", '31C5FB7D-2FD4-4D32-85ED-2E3771A083E0', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '00dd7f85-bbe4-4245-9696-f1ee5cf8af82', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'PK_TaskType', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'PK_TaskType');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '85939732-9c55-4e61-a10c-ded0d1374b8e', ei."ID", 'B5D4A231-3F9F-45F8-B1E5-3B0FCCABFE8B', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'PK_TaskType' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ed2c6175-198d-4ced-8681-a1c57041c956', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Code', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'UQ_TaskType_Code');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '33377ab4-46b6-42cf-ad2e-0d1c36549bbf', ei."ID", 'D010DCC4-5E0C-4FE2-BFF4-C35328BF48B0', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'UQ_TaskType_Code' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fd5bf1eb-e092-4616-ae9a-cd1738fb8780', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing."Name" = 'UQ_TaskType_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5bb079d1-23c9-40f0-a71a-a9321a429943', ei."ID", '00619351-6557-42B0-B412-1FC4283CB682', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei."Name" = 'UQ_TaskType_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e5a55e6b-6f6b-4856-98ab-218f80f8fdc3', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '684ea3fe-6173-4088-a2d7-d57f488078fd', ei."ID", '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1e9d6d45-2084-475c-83d8-85912bac5c34', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7511aded-b6b9-41da-ab82-e2b0ee637274', ei."ID", 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '3f537a0d-b274-4e56-a182-dbb315e1a855', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6c475309-b0df-433c-a06a-6129349e2f5b', ei."ID", '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1c8049da-efda-4f17-8cc3-91d90dae9aae', '3418E742-27E0-4DF9-9030-84EE319851F2', 'PK_MeetingLink', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'PK_MeetingLink');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e792f738-1699-4b3a-a5b9-d0c3625ed26c', ei."ID", 'A8F459DE-0ED1-4C98-9545-2070AD4C5028', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'PK_MeetingLink' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '42bad82e-b228-47e8-b43b-d4ac2e491917', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Meeting', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([MeetingID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'UX_MeetingLink_Meeting');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b53ac17f-a2e9-48de-9a2b-4e78c9da2aa7', ei."ID", 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'UX_MeetingLink_Meeting' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3ffbe24b-b5aa-4f80-b1e3-d494af1bf40d', ei."ID", '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'UX_MeetingLink_Meeting' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd9b57fd2-5a73-4931-aa96-9aa6de485987', ei."ID", '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'UX_MeetingLink_Meeting' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8876535a-a2c3-472d-80a1-4b44416c4380', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Series', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([SeriesID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing."Name" = 'UX_MeetingLink_Series');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2f66b816-6053-40c1-9116-121cf51ada27', ei."ID", '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'UX_MeetingLink_Series' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ffd26112-d96f-4162-9100-4f7def201792', ei."ID", '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'UX_MeetingLink_Series' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '75200a84-0b82-4f45-b4dd-382f5acd8ec0', ei."ID", '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei."Name" = 'UX_MeetingLink_Series' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fe7bcfa5-ccf7-4c46-81e5-e36feea24214', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ac3f78c8-c7a5-46f4-896a-3564458afc2d', ei."ID", 'C7DB972B-3CB3-48AB-81EF-AC4F4D9801A1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd71a8ce2-d487-4b25-8a08-cc657e029159', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0c54941f-c0ec-4d48-96ef-2511bc632933', ei."ID", '8B69C4D1-C536-4063-B775-FBEE891CCA7A', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7f4e0a41-feaa-418e-85a7-1b0ac241699b', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0837c470-e958-4386-bc12-6aa9c52157b8', ei."ID", '8D0D30AE-8449-4921-B155-3EB275E824D1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '3908275c-53d3-4be3-b260-f1207591228b', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b7314678-6f8d-43e6-bf84-4a959c01382e', ei."ID", '228C3AD3-A70A-44AB-8D35-49ACD8450741', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ad028067-08c9-4541-8422-261b867a46d3', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'PK_TaskCheckIn', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing."Name" = 'PK_TaskCheckIn');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0bb13904-ead3-4346-ba31-c46207fe2c76', ei."ID", 'B4B892AF-BAA4-4ECD-A99B-1A34BBB21723', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei."Name" = 'PK_TaskCheckIn' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '78e1d044-fd12-4f49-b860-4a429caf594b', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '53f0cd71-57b9-48b7-b714-ff232498c6b3', ei."ID", '18D0D5BF-D2BF-4647-B0F1-4FB477D4753F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9bc0051b-b4c8-48f4-a8b5-7510d7e8b77d', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '19a31d1b-fce3-4cfe-aa59-8b1f300461d7', ei."ID", 'D5514B62-2D3E-4552-A46B-1FDF38E80353', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '59ce0aac-f138-441d-a0f5-c33a8f3cf46e', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IX_TaskRiskAssessment_Task_AssessedAt', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing."Name" = 'IX_TaskRiskAssessment_Task_AssessedAt');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '62232159-fcb6-44ef-8314-80130b9046bf', ei."ID", 'D5514B62-2D3E-4552-A46B-1FDF38E80353', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei."Name" = 'IX_TaskRiskAssessment_Task_AssessedAt' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a8241552-5063-4f82-b000-efab015fb893', ei."ID", 'FF6995C4-122E-4146-BB29-05EA29FE0D54', NULL, 2, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei."Name" = 'IX_TaskRiskAssessment_Task_AssessedAt' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd84c1730-4c9a-4752-ada8-c9f9fdc44a97', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'PK_TaskRiskAssessment', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing."Name" = 'PK_TaskRiskAssessment');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '626d31b3-9b1d-4035-8234-f4164b378c82', ei."ID", '1BC39B54-2A9C-41FF-B4AC-C213AE224465', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei."Name" = 'PK_TaskRiskAssessment' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b7d7f111-8515-4fa3-b20a-09a3940a8417', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'PK_TaskRole', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND existing."Name" = 'PK_TaskRole');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '76fa919d-5a8f-4120-9098-376b7d5e56c1', ei."ID", '39289AF3-6BB0-4697-981B-8F39C47FEED1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND ei."Name" = 'PK_TaskRole' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7bce7024-bec7-4b74-8792-df0ff6943971', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'UQ_TaskRole_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND existing."Name" = 'UQ_TaskRole_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5775087a-4edc-4dab-b786-4b8d2f94d431', ei."ID", '23A93766-7D80-4B7C-BC0B-EF716E8E97AA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND ei."Name" = 'UQ_TaskRole_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e9181c95-cac9-4d41-8484-52dae9d289aa', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bbe4dc7c-cee7-4a98-b9a6-cf1be3d5377c', ei."ID", '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '4e88fc48-863a-4690-9c08-7bd5fcd2260c', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '113b4b30-2ab2-423c-8320-329283052204', ei."ID", 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'aa7725c2-a5ac-44a6-8732-2eb247d83378', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_TaskTimeEntryLink_Entity_Record', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'IDX_TaskTimeEntryLink_Entity_Record');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'da0938d3-5d0f-41ac-b629-7c045edb3a59', ei."ID", '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IDX_TaskTimeEntryLink_Entity_Record' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '22c84e26-c449-4731-9f53-d0e4b305ee8f', ei."ID", '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'IDX_TaskTimeEntryLink_Entity_Record' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8a30e8fa-1d9d-4e0d-acab-5b6cb1de8275', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'PK_TaskTimeEntryLink', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'PK_TaskTimeEntryLink');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e2ce0db1-ff08-4771-be7e-986fb788c50c', ei."ID", '32C6E1E7-7717-47E7-99B7-5DD4EFD42895', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'PK_TaskTimeEntryLink' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'df9b54d5-e24d-4798-bfa5-d533d641333d', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'UQ_TaskTimeEntryLink_Target', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing."Name" = 'UQ_TaskTimeEntryLink_Target');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '42cbe094-b430-4441-9605-33331d2c7de4', ei."ID", 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'UQ_TaskTimeEntryLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2a9107fd-5bd0-4bf2-9137-b1a21e94ccbc', ei."ID", '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'UQ_TaskTimeEntryLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a2f2a501-8305-454e-a1ac-32d65710743e', ei."ID", '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'UQ_TaskTimeEntryLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bbc7fb0b-97cc-4870-b032-0ea78cdb35d1', ei."ID", '3D44D5B8-B4FE-4929-8980-7967F79E8E7D', NULL, 4, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei."Name" = 'UQ_TaskTimeEntryLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd787bb37-05dd-4838-9c6f-89d51410a558', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'PK_TaskTag', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND existing."Name" = 'PK_TaskTag');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3ca9f7ae-f55a-47e8-9fd5-7fca138c4370', ei."ID", '133050EE-20CF-45B3-A567-2AA95C0019F2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND ei."Name" = 'PK_TaskTag' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd28deeff-2766-46cd-8c24-83df0d3435cf', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'UQ_TaskTag_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND existing."Name" = 'UQ_TaskTag_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'dd2c5770-1eb8-46f1-8620-52718459e4bb', ei."ID", 'C7699D28-7075-435B-8A6F-1912B09A3469', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND ei."Name" = 'UQ_TaskTag_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '009c280a-58e3-4299-b30d-6801a2e38894', '6615EF77-83F1-49F1-B717-80EC31F77486', 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '040b7822-6c5a-4143-946f-92a871b77552', ei."ID", 'C885176B-BCCD-4D0A-BDFC-B624394404B4', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '18f9f84d-e570-413d-8654-69139e36b7b7', '6615EF77-83F1-49F1-B717-80EC31F77486', 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4aa2333e-a962-4de9-b7f3-ac7b9b55a998', ei."ID", '4E49C2FD-9527-484D-97ED-2AFE4EE0E3E6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '564cc9f7-f665-4e77-bfc0-e124b8267549', '6615EF77-83F1-49F1-B717-80EC31F77486', 'PK_TaskActivity', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing."Name" = 'PK_TaskActivity');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '89eecc0a-67f8-4ab0-9155-13dcb5081f31', ei."ID", 'E5F115D0-A541-463B-87D1-224FB396E4CF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei."Name" = 'PK_TaskActivity' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ada13c38-dfaf-43c5-9bc3-f99dfb3f31db', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '04fa7300-9c84-4e56-894e-9093f948443e', ei."ID", '73405DD0-FAD3-4C48-948D-58D729E26521', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c02039f9-325c-4ec8-8e24-d312c7472455', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'dbffeb43-98d8-411a-8e38-7e7a12806392', ei."ID", '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '57d05514-1782-409d-bdbe-e2abb88b6c06', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_TimesheetSchedule_Lookup', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'IDX_TimesheetSchedule_Lookup');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '206c3b9d-8dcf-4017-83ee-54e9033eeb4a', ei."ID", '73405DD0-FAD3-4C48-948D-58D729E26521', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_TimesheetSchedule_Lookup' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '97a2812c-3380-49c4-9cd4-cb0c238baa9e', ei."ID", '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_TimesheetSchedule_Lookup' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5ffc93d7-d3ee-4f68-b752-c887e300a38c', ei."ID", 'D5C5FBF0-F90A-48CD-A06E-34CEA9B924FE', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_TimesheetSchedule_Lookup' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1301b889-c801-4762-9b0f-9701f949e964', ei."ID", 'F01AC808-CEF3-40E0-8693-CF9CBEB878A7', NULL, 4, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'IDX_TimesheetSchedule_Lookup' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '89f808af-34ce-40a2-8af9-d364a560d72a', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'PK_TimesheetSchedule', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing."Name" = 'PK_TimesheetSchedule');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3fe04f9d-0a5d-4ea1-82ac-4229ff2d1573', ei."ID", 'DCB405A1-7F31-4016-B177-EB813DF88895', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei."Name" = 'PK_TimesheetSchedule' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '10539bde-ac1a-4274-aa7d-e13090956250', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '077a016b-eae3-4586-a1e9-412bdc822d10', ei."ID", 'D5CB2596-C53E-411D-A198-8C71DBBF8745', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '787cefb9-f08f-406d-a38c-62642288d266', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'PK_MeetingType', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing."Name" = 'PK_MeetingType');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '825cf743-0452-45f0-a760-35858d6d428a', ei."ID", '7D4D4B41-8187-46D6-87B0-A34CAAA744A7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei."Name" = 'PK_MeetingType' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '350e8d9c-5e34-44a2-af75-6479b70d365e', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Code', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing."Name" = 'UQ_MeetingType_Code');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '63e94637-b4c3-407f-b089-fed455be665e', ei."ID", 'A1F409B1-5577-4B03-981E-7CC316C09853', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei."Name" = 'UQ_MeetingType_Code' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'de1a6e30-e122-42f3-80c5-4bf630927139', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing."Name" = 'UQ_MeetingType_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0cf34c23-625b-4869-ae3f-33671916e811', ei."ID", '8D1BD6AA-FAC2-424D-A25C-24F0D2F965D4', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei."Name" = 'UQ_MeetingType_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '42ffad7e-e48c-415d-9492-99df39f30827', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0bcb18d0-44e5-4692-b949-9ad7795aa11d', ei."ID", '910020AC-5D20-486C-97FF-846504F38E63', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f8a3a936-2a4a-4664-a641-7e9a607ba4ef', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '40eab528-a895-4fe9-8c36-9591391f0e3a', ei."ID", '182BF4C0-6850-4641-83A9-C97B8ABD16E8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5375e8ad-2068-47c4-b9fe-f3486eb29226', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4e4e5acd-b630-4bcd-b935-4c1d3739dd08', ei."ID", '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e32d30f8-2222-4111-8b04-68c6ca8cfe24', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'PK_TaskTypeStatus', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing."Name" = 'PK_TaskTypeStatus');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '40895c4d-2f7f-429b-856d-d764f2518974', ei."ID", '164ADEB0-E6AA-4CA4-BDD2-09532549A425', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'PK_TaskTypeStatus' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '175ba76e-348c-45ea-9bfe-c9e1db866467', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Code', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing."Name" = 'UQ_TaskTypeStatus_TaskType_Code');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6a4a8d20-15f6-4b90-9ff6-4cf8a9d3a2f6', ei."ID", '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'UQ_TaskTypeStatus_TaskType_Code' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c46d01f3-8691-4346-baf8-764853754468', ei."ID", '6F02DDCA-2018-4F9A-B39E-3F5068D9401D', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'UQ_TaskTypeStatus_TaskType_Code' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '48717522-a09c-45fd-9a43-589087a3f229', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing."Name" = 'UQ_TaskTypeStatus_TaskType_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1dae964f-fb1e-4312-83a4-ab5ed42e4ff7', ei."ID", '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'UQ_TaskTypeStatus_TaskType_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '48d61c5d-328a-467e-a769-fdf69a7ae011', ei."ID", '824E1D6B-5A3A-4211-8A05-0DA2E15499C2', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei."Name" = 'UQ_TaskTypeStatus_TaskType_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c7a32627-01d6-4c72-8451-05943500a609', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2c45a217-52a8-4367-abab-4fd30adb89bd', ei."ID", 'DE230AB6-50C3-47EE-9BD8-761CAAC10A01', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e40ddcc9-acf3-498a-afd2-a5b5ffd47144', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e93e332c-074d-40a7-b1b7-af0db0c88abe', ei."ID", '1F74F328-548C-418D-AC2B-ADE7CD40907C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8fda38dc-4df0-4ff0-8bf2-7dc6d8c4fa2d', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd383efcb-f237-4aec-b467-28b6fde48987', ei."ID", 'B075C87D-5E21-4B94-B77A-CC5D2E59D909', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5a41a323-b2e1-4353-86ff-b86baa92f928', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '56ae0ae3-aa90-47f7-9c75-7ccb8e0674b2', ei."ID", '16B9251A-BCB9-454B-99BC-29CB6C39D590', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '073d797b-2c03-4e34-a8f8-a5bd1858c229', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'PK_TaskDecision', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing."Name" = 'PK_TaskDecision');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e7b1137e-6b1a-419c-965e-b3def6095bd0', ei."ID", '9E1A5E43-07A2-4F96-BCA6-0C47444ECFF9', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei."Name" = 'PK_TaskDecision' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd496c269-f4a6-4925-a22b-25d4d40b5cf6', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e0ae0cd2-57a3-4724-b3bd-c5440c0f436b', ei."ID", '9B39D77B-ACEC-40F7-B933-456760238D14', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '79466842-4d42-46ca-95bc-cc0f65f52259', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0e4bc266-7d9f-4a35-ba19-7c6dbfa01125', ei."ID", 'B2B8967C-A603-4B3B-B56A-2BAE915208FF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f7266aa8-d459-4dfe-85f3-0e257580eead', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '337bae14-36ba-4546-a1b8-bfe2ead415cb', ei."ID", 'F3908C0C-6C75-4A8D-8C7F-38C9535BFFC2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7562c4ab-4d4b-4be7-bea5-8832a2ef5c24', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IX_TaskTemplate_OrganizationID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([OrganizationID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing."Name" = 'IX_TaskTemplate_OrganizationID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0dd17401-1c75-47a6-8047-2b41a8bc3e18', ei."ID", 'B2B8967C-A603-4B3B-B56A-2BAE915208FF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei."Name" = 'IX_TaskTemplate_OrganizationID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c976b855-0c7d-41a0-96c0-17e421b8f0a3', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'PK_TaskTemplate', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing."Name" = 'PK_TaskTemplate');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '16e7b789-1141-4019-8c5f-55460cd0cf29', ei."ID", '94FCEABF-A622-4502-820A-9E1F1533567D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei."Name" = 'PK_TaskTemplate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'de77a4e0-be34-474f-989c-f81d612c5a8d', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Primary', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([IsPrimary]=TRUE)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing."Name" = 'UQ_MeetingTranscript_Meeting_Primary');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4272c413-be2b-4024-b2ce-ad81143dd624', ei."ID", 'B65949E3-963E-467A-BE5F-29BA2AB28B59', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'UQ_MeetingTranscript_Meeting_Primary' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1d455024-eb94-4d7d-a7a4-90699d71c09e', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'fb87e40d-a24f-4422-8f88-a78558b8fe3d', ei."ID", '033E45DF-D452-4846-BF76-537937EEF114', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '798bee99-c314-4607-9bab-02520cbec208', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e33d5dd1-386b-4b89-aaa8-993cfc02f918', ei."ID", 'C331DDD2-06CC-4DEA-833F-BDAEAFC80DB8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2acf803e-39c8-4808-b6e3-272bc2fc7ced', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_TaskTimer_Task', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing."Name" = 'IDX_TaskTimer_Task');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b58083aa-4593-4582-a9cb-89276d21ee3d', ei."ID", 'C331DDD2-06CC-4DEA-833F-BDAEAFC80DB8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei."Name" = 'IDX_TaskTimer_Task' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '20c69be9-4a4f-4e7f-9f0d-1dbb9886870f', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'PK_TaskTimer', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing."Name" = 'PK_TaskTimer');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd23581c8-2ce7-4400-a0ee-b421670d8ce7', ei."ID", 'DEC85961-3349-4F5E-A436-D24FC71EF6FF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei."Name" = 'PK_TaskTimer' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '869c6bdc-5957-424b-9ee1-f4e38a24e0b6', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'UQ_TaskTimer_Person', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing."Name" = 'UQ_TaskTimer_Person');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e5399667-9ff5-4d40-b397-0480b2241fd9', ei."ID", '033E45DF-D452-4846-BF76-537937EEF114', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei."Name" = 'UQ_TaskTimer_Person' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f5522872-798b-41a0-b8cb-8975046795df', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b8dbaa11-c7af-4566-bf95-cce9f5bd9f4a', ei."ID", '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ef8717a9-695c-4eb1-ad12-35cf018042cd', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '07aac457-dfef-4730-9f96-bf2b213b817a', ei."ID", '73883756-7863-4284-8CBF-D406D435D7D1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c881121c-bf1f-4c75-b7a3-092343d139e7', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e64fcc1d-0f2c-4429-b19c-81564a5a56b6', ei."ID", '251F26F7-3D9F-4B1A-AA82-66C121D54F1E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '49ea4498-1791-4b90-82be-b5f7d869df49', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'PK_MeetingAttendee', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'PK_MeetingAttendee');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9e53076d-cc76-447c-84c9-78b7252d1c0f', ei."ID", '10EA6D37-2EE3-4233-B36B-0F57DA1CB6A4', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'PK_MeetingAttendee' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '778091d2-8268-4191-9a63-20f4f79ca291', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Email', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([PersonID] IS NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'UX_MeetingAttendee_Email');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '60144ae8-462c-4168-a4f4-b9331bd2629d', ei."ID", '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'UX_MeetingAttendee_Email' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ba1e0b5c-1069-4bf8-bdec-4e00bf303f13', ei."ID", 'C29FA445-E38E-490A-B9BB-7F2F5325499A', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'UX_MeetingAttendee_Email' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd419980a-7062-4f86-b368-ef2d76b74bb2', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Organizer', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([Role]=''Organizer'')', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'UX_MeetingAttendee_Organizer');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ba19a81d-7a6a-4d85-ada6-d54762dd1741', ei."ID", '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'UX_MeetingAttendee_Organizer' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ca4614c7-518e-498a-8d02-d46b9415a826', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Person', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([PersonID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing."Name" = 'UX_MeetingAttendee_Person');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e7346ffa-8382-4a38-96b2-47f078ed46b4', ei."ID", '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'UX_MeetingAttendee_Person' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd6bcf15f-cc63-4cd4-af22-0f0aa80e9089', ei."ID", '73883756-7863-4284-8CBF-D406D435D7D1', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei."Name" = 'UX_MeetingAttendee_Person' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7751fefa-909b-4497-b149-d5f7e14b0a56', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '892726b6-182c-472f-93aa-fd159a4d8663', ei."ID", 'F3EC22F4-D9CD-4C05-A31D-84EFDC3D30DE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '16a652ee-a145-429b-9f93-d293e8949210', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3fecb136-b005-4dfe-8b2a-185be739ef11', ei."ID", '910121C9-19BF-4A58-B76A-491CCE751333', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '604c6542-3214-4dc5-9068-cb4b1a027ec4', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'PK_TaskTemplateItemDependency', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing."Name" = 'PK_TaskTemplateItemDependency');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '02f455fe-3ea6-409d-bf27-d60c0238f710', ei."ID", '6FAC4BFE-77AE-4F46-902B-467ACFFDC4F5', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei."Name" = 'PK_TaskTemplateItemDependency' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '66ce5b8e-0e21-4ed6-be25-5116b1257494', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'UQ_TaskTemplateItemDep_Unique', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing."Name" = 'UQ_TaskTemplateItemDep_Unique');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '2588ae90-d1d2-4bd7-bb43-08588e4b4fc7', ei."ID", '910121C9-19BF-4A58-B76A-491CCE751333', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei."Name" = 'UQ_TaskTemplateItemDep_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '43cd3ed4-5c2b-425a-8bb5-2114939ff372', ei."ID", 'F3EC22F4-D9CD-4C05-A31D-84EFDC3D30DE', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei."Name" = 'UQ_TaskTemplateItemDep_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2f5d16bc-757d-4f6d-a5c1-e4f20dc98970', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b9e786d0-db7d-49a2-b373-b9ca7ac60811', ei."ID", '467E00ED-F642-4F09-B316-FA6159F7392C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9026f34b-8f52-4059-89ff-6b8b728b3b6d', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '454c981a-dc5f-4630-b066-82872b35e8a9', ei."ID", '1F36C7FB-F776-4D69-9E39-021E3AA51D91', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd206f4f9-0628-4fd0-8148-b9fd74546fed', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1e8fb897-7fe0-4b60-a057-3c58b61de6b5', ei."ID", '3B19AD0B-10CF-4248-8036-C185CEF7D16A', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '27109ec8-0b40-4527-b168-834270bbc01c', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b1dfc6d8-29ae-4a3c-a346-174f20a75923', ei."ID", 'A62402CB-1548-41C0-BCEE-2602A6A23F44', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '64fb68c1-0c5e-4bcf-8e2e-166fdf4018e8', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '881f14f4-82b1-47cd-a34b-3f3643d49fdc', ei."ID", '65C28E8B-D16C-4F3F-A48E-02A18C5F18F7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '3915bc74-52ac-4c22-9861-23ec07f2ea70', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'PK_MeetingAgendaItem', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing."Name" = 'PK_MeetingAgendaItem');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0423da88-9bef-41d5-8e27-31a128dfbd86', ei."ID", '85F2793A-4930-4265-BD01-FB35E75FCDB5', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei."Name" = 'PK_MeetingAgendaItem' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a307a8ce-5234-4fdc-a859-efa4b65dcb6b', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8f602adf-aff0-457b-b8de-7067592067be', ei."ID", '62E69520-B969-41DA-88E0-58EC3AFA0783', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'edea446b-9900-4aa1-9389-21a53172b311', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bb4279cb-b5a2-4887-8af7-fbd2c2291643', ei."ID", '3A3DC1EE-3B5D-4ECB-9E63-FB061C37951F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '39b7c5b0-58a3-4c02-8646-c6f1443c3b5b', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'PK_TaskNotificationConfig', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing."Name" = 'PK_TaskNotificationConfig');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'fc91aa09-3bb4-4eee-b02f-b9ec2a00b1e1', ei."ID", '9A5D15D2-BF9C-4566-9CB3-127C036A2297', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei."Name" = 'PK_TaskNotificationConfig' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6085ad50-eeab-45d3-b95b-70025e1310cd', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'UQ_TaskNotificationConfig_TaskType', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing."Name" = 'UQ_TaskNotificationConfig_TaskType');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '34f02228-01be-4db0-abc4-21f340f8fe81', ei."ID", '3A3DC1EE-3B5D-4ECB-9E63-FB061C37951F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei."Name" = 'UQ_TaskNotificationConfig_TaskType' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'de5754e7-2d77-4d76-8450-add689558c82', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '94cf054d-8e3c-4ce6-8dda-e36ac3dceb2d', ei."ID", '97D8E900-6AF3-4A75-92DA-1EAA66984AAE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2d4ecc8a-9347-448c-a6be-3bb7d12d9f15', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6b65033d-b80a-4454-b391-bf68f597f36a', ei."ID", '2E782CEC-CBDF-4FF0-AD79-254E2E2A6C62', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'bb3c22d9-c65d-4433-8aa2-037643df8db2', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'PK_TaskTemplateItem', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing."Name" = 'PK_TaskTemplateItem');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9bab6c16-9fc0-4da3-a0fc-b0a87895ebfc', ei."ID", '45CA153F-265A-4AC1-82F3-2EE0F76A0C91', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei."Name" = 'PK_TaskTemplateItem' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '175fdd67-1486-4124-b08d-e3d0c6baa823', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ArtifactID] IS NOT NULL)', FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'eac8198d-5a70-4706-982f-5ada9470ade8', ei."ID", '8BDD9F20-70ED-45E6-A38F-F83799AE8F3F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f748408b-e8df-4e01-ba78-9fab9d7c4d31', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'da094087-5a59-4f62-a4dd-efe58626faeb', ei."ID", '0E7A4D77-5AD4-408A-8331-EE2D6CF84149', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f148bf92-2c20-4a9f-9d7c-b02f0b8ee041', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '06f0b76a-cdf7-442d-be09-bd3e401973e1', ei."ID", 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e26e3243-39f7-4022-a634-553779026ee0', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4ae4a1d1-72e2-4c63-9d00-07e1f18c459a', ei."ID", '884AFCEB-89E4-4DEB-91CF-7334AB075CB2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2a4abbee-a75c-438c-9482-78e18213bdbc', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IX_WorkReport_Person_PeriodEnd', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'IX_WorkReport_Person_PeriodEnd');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '13265db1-d470-4245-9576-fcd424d0c0d9', ei."ID", 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IX_WorkReport_Person_PeriodEnd' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1f35e7be-b023-488a-abea-828b92e48eb6', ei."ID", 'F8887BD2-78F6-429A-B7BD-F814D4F7A37C', NULL, 2, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IX_WorkReport_Person_PeriodEnd' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7d874c1a-4ee1-4f00-8f41-7cd616b80758', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IX_WorkReport_ReviewedByPerson_Status', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'IX_WorkReport_ReviewedByPerson_Status');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '16fd58b7-30bb-4439-a8af-30594b3de403', ei."ID", '884AFCEB-89E4-4DEB-91CF-7334AB075CB2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IX_WorkReport_ReviewedByPerson_Status' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c9f0d7b7-4488-4bad-8860-4290b13c4dd5', ei."ID", '5C7FC965-777E-4B95-8C42-D7372122849B', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'IX_WorkReport_ReviewedByPerson_Status' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a3ad3267-4b59-4d49-9756-a4777fcb72dd', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'PK_WorkReport', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'PK_WorkReport');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e2c9c558-ad56-4cf5-ac09-09578ec82037', ei."ID", 'D6B740E7-DFA0-4FD7-9C9C-96BDF9182B0A', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'PK_WorkReport' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e99f666e-19de-413d-90fc-18b4b7fcab2a', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'UQ_WorkReport_Person_Period', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing."Name" = 'UQ_WorkReport_Person_Period');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '697978d3-00af-4b48-adcb-f19ab805822f', ei."ID", 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'UQ_WorkReport_Person_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '74186497-7eaa-4e10-a99f-e3f4aba7bf8e', ei."ID", 'BBB95BB8-04AD-4F28-9408-3C8E9773305D', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'UQ_WorkReport_Person_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1ca709d5-2606-4ae9-b24f-c28a5627b833', ei."ID", 'F8887BD2-78F6-429A-B7BD-F814D4F7A37C', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei."Name" = 'UQ_WorkReport_Person_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '87300686-e79c-4e47-9c94-ecf3a361fe62', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '10cd2d7c-e7f1-4438-9fb7-91274a7f55d3', ei."ID", '64A2358A-484A-4C2A-989B-2687DAA39FAD', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b0ff1876-0cb0-40ac-b262-6d7c8a112a07', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ef6bcb2c-a6e7-4c28-a966-dde3581ae2a9', ei."ID", 'FC504621-F102-43FA-B6AF-820E0FD0C366', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9b06bca9-cdb5-443f-bb13-088650c506a6', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'PK_TaskTemplateItemRole', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing."Name" = 'PK_TaskTemplateItemRole');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4d342df6-7037-42ba-8d81-aed9da4ab1f1', ei."ID", '36AA7F8F-44BF-4D37-A1C7-E446D7E95094', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei."Name" = 'PK_TaskTemplateItemRole' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5611423a-f037-44ed-828f-6cc9d12674e8', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'UQ_TaskTemplateItemRole_Unique', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing."Name" = 'UQ_TaskTemplateItemRole_Unique');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7325e940-a2f7-4f2c-973f-24e31391e973', ei."ID", '64A2358A-484A-4C2A-989B-2687DAA39FAD', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei."Name" = 'UQ_TaskTemplateItemRole_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c7d2558b-4e63-4db3-96f3-ac9f64bdc21c', ei."ID", 'FC504621-F102-43FA-B6AF-820E0FD0C366', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei."Name" = 'UQ_TaskTemplateItemRole_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9533abff-6cdf-410c-9ace-fa1e24f5f478', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_CategoryID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_CategoryID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '06bd413b-2244-4a4b-ba62-6d527e2d9bc8', ei."ID", '4E328156-A0FF-4D3F-8C01-C75B89F235A6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_CategoryID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '92f65545-714d-41da-9d9e-acc6cf738ac0', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a2d5396c-7c8b-4681-bbf6-651c983ed90f', ei."ID", '0259C564-2DFE-480B-9075-3FD4C71FA46C', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f99d1d0f-3e38-46a5-b840-5c6bb91965a0', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_OrganizationID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_OrganizationID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3231004b-5d87-4137-bc7b-922fb9288099', ei."ID", 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_OrganizationID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd34153b9-7b86-44fe-a2cf-a76a63e7861b', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_ParentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_ParentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '842382c8-9280-499e-9451-f88be8462e0a', ei."ID", 'D419FC58-9802-454E-8D34-1DFAEBEE7DF4', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_ParentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e39be8bf-5b3e-4417-a8cd-b1dcf207f6ba', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0391e052-4edc-40ee-9068-4e7f7dddba79', ei."ID", '020F4305-A70A-44EA-B5DA-7242434E2297', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '68c86c63-767a-48c7-ab53-29760905b795', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1cd75248-014d-4f4f-9168-9210adfcb75f', ei."ID", '70558CBD-0D69-41FB-A453-526878CD83D0', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '82e7e447-b89c-48a7-b6bd-fefee776c60c', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_TypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Task_TypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '18854bf5-1159-42da-8e99-fc64c2305579', ei."ID", '7EA597ED-DA32-4CBC-A774-AD5E1986586A', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Task_TypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '77d5f0f6-5d92-4930-9eb2-bb446117a29c', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IX_Task_OrganizationID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([OrganizationID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'IX_Task_OrganizationID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'f983c1b1-b726-451b-b445-9e7402ef16b6', ei."ID", 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'IX_Task_OrganizationID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '123d7023-ae30-4472-9d23-9b42d9b2a5ab', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'PK_Task', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'PK_Task');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b48fd5b1-8620-434f-a0ba-500cbbc9459b', ei."ID", 'B8AD1F96-886C-4903-8D8D-FBEBB27BB506', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'PK_Task' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '401f8b0f-b46c-431e-81f1-605be9dbd511', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'UX_Task_RecurringPlaybook_Org_Period', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([RecurrenceTemplateID] IS NOT NULL AND [OrganizationID] IS NOT NULL AND [RecurrencePeriodKey] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing."Name" = 'UX_Task_RecurringPlaybook_Org_Period');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ec59432c-4444-4653-b697-4d9d2f2f77fc', ei."ID", '020F4305-A70A-44EA-B5DA-7242434E2297', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'UX_Task_RecurringPlaybook_Org_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3aff1470-fb82-42fe-a2f9-e41bea60e821', ei."ID", 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'UX_Task_RecurringPlaybook_Org_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '19e9ccc0-0089-431c-8ae2-c9b743475659', ei."ID", '7D7DBFB9-615B-4E6F-AB3B-9F9CEF8FBD0E', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei."Name" = 'UX_Task_RecurringPlaybook_Org_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '17ebd979-01a4-4ad0-9909-d00b9c06ec88', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9171baa6-8c8a-45af-a372-1445646c1ec5', ei."ID", '926DE279-27FF-43D5-9F02-CB5C8CB25ED5', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f3a0692f-3470-4458-bfe8-faa625f145c4', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c0a710c9-ed92-4149-9241-8c38572ece6e', ei."ID", 'BFF49CE0-1E51-4F11-9D1D-CB1C1D014AD5', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5320f7ac-c578-4602-ae7c-42ab981a0008', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '185f3456-5067-4699-91d6-d6e45368ce90', ei."ID", '1B0590EB-D333-46E2-BA4C-2328430FD472', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2ad2af3e-50be-4475-b9b4-3a911e86828c', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'PK_TaskComment', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing."Name" = 'PK_TaskComment');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b5668a61-ab3e-4952-8f3c-b998bbcaad14', ei."ID", '1D9BA99A-0CB9-4A1B-A1A9-3D4DE2324CDE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei."Name" = 'PK_TaskComment' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6ca70a3a-d6eb-4665-bea6-4be50dc4226c', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'aee2445e-40f4-4420-ac0f-d95d244c3e60', ei."ID", '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '87dc5990-6a40-4b86-a817-57f27a9e486b', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8873ca02-906c-453f-aa17-b5d3e2dc7c7e', ei."ID", 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '4e0f183a-e7a1-4b62-ae8b-b24526f38143', 'B92E802C-5C1B-486D-B021-03E47069502C', 'PK_TaskLink', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'PK_TaskLink');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '53ea0a26-7ab8-4ecb-ab15-8221e121df54', ei."ID", '99B41590-910A-448B-AD24-1E0F5585DA26', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'PK_TaskLink' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fa6558d4-ac10-46bb-8c82-3c8818682670', 'B92E802C-5C1B-486D-B021-03E47069502C', 'UQ_TaskLink_Unique', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing."Name" = 'UQ_TaskLink_Unique');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6ae78c9d-8541-4c20-8510-7374ae5504ad', ei."ID", 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'UQ_TaskLink_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '09c8b27f-7112-4140-bd87-808cf5a2da99', ei."ID", '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'UQ_TaskLink_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '899749cc-ea00-45a8-a231-c11b76aed29b', ei."ID", '820857F0-CB09-4EBE-AC47-145B55F61814', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei."Name" = 'UQ_TaskLink_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'd9b6c5e9-1cd3-4b78-8d29-90a5a57f1fec', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'PK_MeetingAgendaItemType', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing."Name" = 'PK_MeetingAgendaItemType');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '498452e4-91f0-4d7d-834f-784d4f5085c3', ei."ID", 'FA6CBF53-2A76-4A3F-9B1A-AE765E74CDFF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei."Name" = 'PK_MeetingAgendaItemType' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a0612150-bd0b-46d1-9682-9d1dd31caf56', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Code', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing."Name" = 'UQ_MeetingAgendaItemType_Code');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '42db784c-c522-4c19-93da-3a01ae8b9df3', ei."ID", '331177A0-9B29-4AA3-8940-6EDF14AA1048', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei."Name" = 'UQ_MeetingAgendaItemType_Code' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2be683c0-b3ef-442d-a7d2-cb9ab6c04c00', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing."Name" = 'UQ_MeetingAgendaItemType_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8ff35ab6-75c6-4e9a-9913-27ce0c45e3f9', ei."ID", '678F782D-06C0-45F6-88A8-D2E762610CB1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei."Name" = 'UQ_MeetingAgendaItemType_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'cab7205f-700c-488b-8a2f-a5ff47645265', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b2854ada-fe21-40ee-9feb-43bb00cb025d', ei."ID", '384549E1-5DDD-481C-A809-862C39893966', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ff79ddd7-0f67-4098-9a73-0350f879477e', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3c3ca6e4-9636-4846-ba3a-0c2bdadc129d', ei."ID", 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'cbac98fe-45e3-444a-8456-da6ba51458a9', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6698ca31-41e1-4cfa-826d-54690ca6dd54', ei."ID", '690C2A28-5F12-47DE-8580-12E6F0990EC7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f26cf7e4-00fd-43d7-bcc7-258f4492cc17', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8bf2d47e-0fda-4d94-b073-e1e51c822269', ei."ID", '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e232defa-43c4-48b6-ac7c-7144992ad9ef', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_ScopeRecord', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ScopeEntityID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_TimeApprover_ScopeRecord');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c1b2b76e-0d01-4737-a6b4-1d9c2c570972', ei."ID", 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_ScopeRecord' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9679379c-c1f7-44ed-b044-fb57f414bab1', ei."ID", '96BC903C-08E1-45AD-8A02-4078F80383D4', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_ScopeRecord' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'efdf5482-2d0a-4dc4-9728-855f712539a9', ei."ID", '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_ScopeRecord' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '894a9521-caff-42b4-afe7-a1f7eecf6c9a', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_ScopeTask', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([ScopeTaskID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_TimeApprover_ScopeTask');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1f7175ee-5eb6-4fa6-a115-b6492609869f', ei."ID", '690C2A28-5F12-47DE-8580-12E6F0990EC7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_ScopeTask' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7533a446-8474-4f89-acc8-167356b62839', ei."ID", '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_ScopeTask' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f1ce6da4-edac-4dad-94e3-56d79fd23a56', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_Worker', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'IDX_TimeApprover_Worker');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '673ab8e8-31f3-4385-9ca7-417c3f60745b', ei."ID", '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_Worker' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'eb317b34-324d-4a1d-aeb4-0cf6f6eb1dad', ei."ID", '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'IDX_TimeApprover_Worker' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '745489f9-37ac-45fc-97a1-49187a08afa5', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'PK_TimeApprover', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing."Name" = 'PK_TimeApprover');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7269ff6f-75b6-45b6-ac35-ab4d5b94da39', ei."ID", 'EFB188D4-046B-4904-B1CC-7CE66B6AADC2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei."Name" = 'PK_TimeApprover' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6cebf4b0-ce9b-4dba-92e8-3fc14aa4019c', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'PK_TaskDecisionOutcome', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing."Name" = 'PK_TaskDecisionOutcome');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e45ea495-a52f-4953-b781-f2d3a3b8727c', ei."ID", '062009D5-6662-48CE-8DB6-EE9B68EF38C2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei."Name" = 'PK_TaskDecisionOutcome' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6ca704c7-916a-4277-88b7-b50337980bdb', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Code', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing."Name" = 'UQ_TaskDecisionOutcome_Code');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9bdea618-79a4-4de5-80ca-8f3c9a2573ca', ei."ID", '1CCF7E45-4E05-4621-ADE8-DEC702A85F30', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei."Name" = 'UQ_TaskDecisionOutcome_Code' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '56291bf9-e14f-405f-99a7-153cebba2d0f', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Name', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing."Name" = 'UQ_TaskDecisionOutcome_Name');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b8a6abb8-c8bb-40e8-bd67-ef21bd1e9b3b', ei."ID", '13307CB7-4C4C-49B1-9DDD-BC6BF31D5AA2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei."Name" = 'UQ_TaskDecisionOutcome_Name' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a4fd816d-0ed5-4804-800e-4678cd1a375e', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1f13de79-e6b7-4d75-95ba-59b4b876542f', ei."ID", 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b0bea186-b19f-42ee-95ad-126a4dda898a', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9e7c9fca-29c0-4a33-9d94-da7103079fd3', ei."ID", '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c5ae7fe1-3d8e-4428-8042-def00362897e', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_TimesheetLink_Entity_Record', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'IDX_TimesheetLink_Entity_Record');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6992fe38-8a07-4ec9-a3c4-37bd3a04b7b8', ei."ID", 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IDX_TimesheetLink_Entity_Record' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1d787189-24b9-41e1-ab74-508e1339005c', ei."ID", 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'IDX_TimesheetLink_Entity_Record' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fdfc7545-0cc4-4f4f-af70-6cb22be0d28c', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'PK_TimesheetLink', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'PK_TimesheetLink');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8805f101-321f-4fb9-bf99-99ea77ac21dc', ei."ID", '008647C6-3662-4DF7-8897-C6A98C0C5330', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'PK_TimesheetLink' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '6e1ef7b3-a7d5-432b-8214-0c4d30965382', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'UQ_TimesheetLink_Target', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing."Name" = 'UQ_TimesheetLink_Target');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9311fec3-cca5-4e18-9bd2-c4c91c64a450', ei."ID", '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'UQ_TimesheetLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b57412bc-6725-4e20-bc32-023c00981210', ei."ID", 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'UQ_TimesheetLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '585c41d7-c5b7-43c7-9428-68710cd607e8', ei."ID", 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'UQ_TimesheetLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0b24cc95-12f4-43a8-8302-c8f6059fa0e2', ei."ID", '2EA93151-5257-4972-BE84-6CB41D3541D8', NULL, 4, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei."Name" = 'UQ_TimesheetLink_Target' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '95666206-8bcc-48ac-b8a5-20b71ebebbd0', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '57add372-2543-4a85-8952-337562c527dc', ei."ID", '974D8B4D-A629-442F-B2ED-F257BED9A76D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9c46a898-d4d2-4412-bc65-11985745e83a', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '55cb8659-6975-4d5a-94d6-882f3c9e201e', ei."ID", '764C5E86-EC9E-4A51-BE4A-C9FB68BFF4AB', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '89f8ad1b-ce69-4d2b-bc64-aa771191d6b3', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9c3ad71b-58c7-4a45-bbac-342fdcbbc92b', ei."ID", '15E79801-5CB1-463A-B7F3-DC95C99D58E8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '29be44bc-8e13-416a-883b-9b32c1726507', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_TypeID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c88b80e9-c775-4686-b203-52cef9362547', ei."ID", 'E74A1A70-6545-48B6-939D-DCFF634C18E3', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'a8cabbc6-9678-45ee-8a82-37dc358686d4', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'PK_Meeting', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'PK_Meeting');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c4c10a05-8d85-4096-a217-1b48ea2dfb77', ei."ID", 'C83AFDD2-03D6-4B09-9AE7-6A3E806B254E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'PK_Meeting' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '23ab86ad-49e2-4ee3-b4e3-e5a9edcacd7a', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'UX_Meeting_Series_Occurrence', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([SeriesID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'UX_Meeting_Series_Occurrence');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '13d5e80b-f559-4c10-842b-b2b2f77d00b3', ei."ID", '15E79801-5CB1-463A-B7F3-DC95C99D58E8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'UX_Meeting_Series_Occurrence' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c775e20e-9f49-46a1-a987-e5915bb3c69d', ei."ID", 'A5DFB76C-7839-474A-B9DA-A7E5EC9080E6', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'UX_Meeting_Series_Occurrence' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9b152193-a283-4db5-9336-0dba4a7dbadf', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ebb72b4c-4ef1-46b4-becb-621f1be169ce', ei."ID", 'D7C0EEA5-0AB9-429C-A21E-B3B9D8E7161E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b1d69c17-d553-4588-a3d6-a42b40e47daa', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '188824e3-7585-4973-b002-a2bad739063c', ei."ID", '74C73051-9DC1-42D9-ADD4-95469FE48087', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ecd4afb1-e2b3-4767-af48-450effc18ca3', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IX_WorkReportItem_WorkReport_Sequence', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing."Name" = 'IX_WorkReportItem_WorkReport_Sequence');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'cb2ee6ac-fd6a-4966-b790-2549ed95b3ec', ei."ID", '74C73051-9DC1-42D9-ADD4-95469FE48087', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei."Name" = 'IX_WorkReportItem_WorkReport_Sequence' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '716117bd-0a97-48b3-8ba1-c05550fcfe00', ei."ID", '60CE469E-CC17-49B0-9C68-4C53887F0B86', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei."Name" = 'IX_WorkReportItem_WorkReport_Sequence' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e2a50072-6241-4f53-afbc-3aa5ddf6618b', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'PK_WorkReportItem', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing."Name" = 'PK_WorkReportItem');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c2172fb7-aa81-4131-a4e5-300de367485f', ei."ID", '273826B0-2B87-4A25-A69C-4FB46312B01F', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei."Name" = 'PK_WorkReportItem' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'de2c99d2-162a-4878-9feb-f9b064ecfa17', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '03c60a18-b824-407a-8583-59df61da71e8', ei."ID", '66BD853F-28CA-4592-8409-C114EFB477A2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e56e82c5-e2f1-42b7-afcf-a5782f617b8e', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '16d2d497-ed3d-42f9-b1dd-bf53132503df', ei."ID", 'E1E634A8-E437-4CF7-9C01-9272A0FD5C35', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1a34a2e7-1b0c-45a6-bce0-6b789f68b544', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'PK_TaskNotificationLog', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing."Name" = 'PK_TaskNotificationLog');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'f4601266-2155-44ac-bcf5-b4021ef80b7a', ei."ID", 'E59D0690-163E-433C-B408-DF6AE4EC4747', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei."Name" = 'PK_TaskNotificationLog' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fbcd602f-5407-4c96-b5a9-537f17a528ed', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0bb7e2a0-3f6f-46ab-8897-f6f64fbcff55', ei."ID", 'D472964E-4AAF-44E6-A01A-E2A92AAA44DA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'bf9fb019-7ca4-4e19-8697-cddc4792bc70', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5fc549f9-7e2c-40d8-9333-57253ffbafc4', ei."ID", '01494276-140C-474D-A810-56C05F06B47E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'cb58058a-6c16-4b1f-868b-b944dd6d15e8', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '61b6e177-7a05-44b3-902a-64e5fb4b8a04', ei."ID", '0B8E91BF-8429-46C3-ACAE-D930B6C032E8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5d4ee5c5-51d7-460a-ab6a-d38048978767', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '732fb089-b195-4269-b0a9-f7549238805b', ei."ID", '8D982A22-F541-479B-AD71-E30667F21E32', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '9c790cc5-ac18-4f7b-a5da-f39c21c4a31e', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'PK_TaskAssignment', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'PK_TaskAssignment');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '716769f0-e635-4f5b-823d-cbf22071b47a', ei."ID", '7FFA1073-B7A2-46DF-A943-D10DA3673C9B', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'PK_TaskAssignment' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ba523c2a-06a7-475e-92a2-138375dca7c9', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'UQ_TaskAssignment_Unique', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing."Name" = 'UQ_TaskAssignment_Unique');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '73238ab9-9f28-4c9b-b960-e469e627bac5', ei."ID", '8D982A22-F541-479B-AD71-E30667F21E32', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'UQ_TaskAssignment_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e65afcbd-c6e1-400d-a9ba-90c103b281b6', ei."ID", '01494276-140C-474D-A810-56C05F06B47E', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'UQ_TaskAssignment_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd3b70def-3a1e-4e37-ac71-c20f890bbcf3', ei."ID", 'A88CB22D-56CF-4506-9AC0-22DD89C7481C', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'UQ_TaskAssignment_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ed99e50c-2bdb-40af-b9ce-690d237e72e9', ei."ID", '0B8E91BF-8429-46C3-ACAE-D930B6C032E8', NULL, 4, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei."Name" = 'UQ_TaskAssignment_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8f00f6ca-4f54-41d6-bdb3-4f713796a274', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3b95c4a2-01aa-4d28-8859-32f8ce173c49', ei."ID", 'C729C24F-EDCB-4A72-AE37-C5B3399D1126', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c54357e2-6ca8-4b48-809d-bbf83c333399', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5c30c774-d6e6-4787-a55f-8cf8df9d6461', ei."ID", '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '4b33f852-7416-47c6-b731-5b971f67cccf', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4dda3e16-948d-43b6-928c-57319ae90016', ei."ID", '27389469-CC0E-4958-AF50-E3C7181545FE', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1f72140a-c31d-42e6-941a-5b745dc3cd67', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'PK_MeetingSeriesAttendee', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing."Name" = 'PK_MeetingSeriesAttendee');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd88d8919-cfc6-434c-b384-25de3e3e30f6', ei."ID", '267EF6C9-58B0-4271-B942-E68B732E0BBD', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'PK_MeetingSeriesAttendee' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2be2e929-4aa8-42b3-a70c-f65fae0f9e3d', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Email', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([PersonID] IS NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing."Name" = 'UX_MeetingSeriesAttendee_Email');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '1bce4b8d-33f4-4476-a6ba-742cfd08ae61', ei."ID", '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'UX_MeetingSeriesAttendee_Email' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '455c5b64-c637-47f8-802f-52fbf854e9b8', ei."ID", '45DB4CE2-68BF-41E7-AD0C-65B44BC5CE97', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'UX_MeetingSeriesAttendee_Email' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2f547732-d756-4a21-a56e-78bfa91366a8', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Person', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '([PersonID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing."Name" = 'UX_MeetingSeriesAttendee_Person');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '81c3c95f-aea9-49b3-9f3a-d58e80780df4', ei."ID", '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'UX_MeetingSeriesAttendee_Person' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '454985e1-4d03-46c5-8a5f-0f041e37c869', ei."ID", 'C729C24F-EDCB-4A72-AE37-C5B3399D1126', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei."Name" = 'UX_MeetingSeriesAttendee_Person' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '604ec864-4a3f-46bd-b743-8143af69c613', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bc8e043a-16ed-43d2-8cd9-42bc1c15c096', ei."ID", '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '3651ec06-5c5f-495d-a7b4-3ca608c6bfb0', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '43aef30c-76bf-4c44-afe9-61dc7da8c907', ei."ID", '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '25b68e8e-b58b-48c1-9677-83eb4bc82399', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'fe836c8a-0f36-4824-af15-3f3c22c737b7', ei."ID", '27604C00-3920-4C53-A0A7-182421DB2D65', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'e0c02926-328c-42bb-89f6-e0014d228aad', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Person_WorkDate', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'IDX_TaskTimeEntry_Person_WorkDate');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9f91122f-a15c-46e5-ba5f-c9cccbcce09d', ei."ID", '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ad9b8db3-fb80-4288-9407-d31434194215', ei."ID", '74D80D59-9934-4656-BD13-3D919F088ACA', NULL, 2, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'fdead6ee-bc0a-41f7-bb0e-e802dd61c6de', ei."ID", 'A4B7B796-99D1-4283-BC8A-94F6DCD24F4F', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'daa35782-e51f-4070-ba83-c7583a74ae72', ei."ID", '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 4, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'cb54a871-1769-4c59-917c-b83fe5c554da', ei."ID", '6E75E4AB-B38B-42CC-8958-AF5D1BC5313C', NULL, 5, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 5);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2350c135-fd3e-4ba8-8423-098345d15930', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Task_WorkDate', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'IDX_TaskTimeEntry_Task_WorkDate');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9ac1cb62-708f-4774-bbc3-b006dc995abe', ei."ID", '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b1e296ff-38a7-4748-aaa4-e9d4b4d1073b', ei."ID", '74D80D59-9934-4656-BD13-3D919F088ACA', NULL, 2, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ae415a4f-1638-4911-a4bd-868b73e9d9d8', ei."ID", 'A4B7B796-99D1-4283-BC8A-94F6DCD24F4F', NULL, 3, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '4189b40d-9a4b-4d94-a925-34e96e009bc9', ei."ID", '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 4, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 4);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a3075d6b-7cd1-4c7d-80d5-6d92ed97251a', ei."ID", '6E75E4AB-B38B-42CC-8958-AF5D1BC5313C', NULL, 5, 'Include', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 5);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8593d662-93e7-4af6-9295-d4e55ca18191', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Timesheet', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([TimesheetID] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'IDX_TaskTimeEntry_Timesheet');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7e8a04d6-e288-477b-82fe-6f5ad941fade', ei."ID", '27604C00-3920-4C53-A0A7-182421DB2D65', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'IDX_TaskTimeEntry_Timesheet' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '3f5b1a85-d6b2-46b6-8cc0-cc280ce03cdb', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'PK_TaskTimeEntry', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing."Name" = 'PK_TaskTimeEntry');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6c4c9e82-5d77-415d-be33-7540b9b27f6e', ei."ID", '11176EE4-DE36-49C9-97AE-854962530DC8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei."Name" = 'PK_TaskTimeEntry' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '1c11c28f-b5b5-436d-a19e-802a6a63febe', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '59d8dc92-f6e6-41df-8413-02259eca044a', ei."ID", 'E2740C12-01C0-4F86-ADA4-F0CEA1180DAC', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '646ec7b3-0d03-410c-aa86-efdf78c19438', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'fbf9ad33-86bb-477a-9ae5-c0d7bf173757', ei."ID", '34A075FF-EA19-4045-89BB-8FE767ECDBF6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '831e4d1f-c278-4656-bf31-45e53a896a8d', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'PK_TaskTagLink', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing."Name" = 'PK_TaskTagLink');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '6797de24-2512-417e-8f0b-4feaf894830d', ei."ID", 'B0210863-91B0-4B0B-A277-F5B2F85FAC80', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei."Name" = 'PK_TaskTagLink' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '2e971d1b-b2cf-4805-8485-e5f2e81f8867', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'UQ_TaskTagLink_Unique', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing."Name" = 'UQ_TaskTagLink_Unique');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5a87c8af-f144-40ee-bedc-0c14e2d6bd47', ei."ID", '34A075FF-EA19-4045-89BB-8FE767ECDBF6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei."Name" = 'UQ_TaskTagLink_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8afe9b11-dcc7-493e-859a-7b6e1b283399', ei."ID", 'E2740C12-01C0-4F86-ADA4-F0CEA1180DAC', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei."Name" = 'UQ_TaskTagLink_Unique' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c20514b7-bb8c-47a6-81ca-e330b8bea3e7', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'd8e8b3a0-3941-4f7a-8a5d-e9d605b85ac6', ei."ID", 'C5D5C45E-61C7-45F9-AFCE-2A9798F84AA2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fff57a19-1b11-4ce7-91b9-4491f25bb3f1', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '00c9240e-5cb7-4fc4-b75b-75d71ff5802e', ei."ID", 'BC31C246-345F-4A54-8C9F-A09F01295492', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '572677c3-2c25-4493-befa-5e5a356ba34f', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_Timesheet_Status_Period', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing."Name" = 'IDX_Timesheet_Status_Period');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e50956ef-44e8-491a-b982-e66b4320d40d', ei."ID", 'DCAFD61E-A2F4-4D42-819C-F37B9638CF35', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'IDX_Timesheet_Status_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'a9156979-6d16-4282-98d2-1c6a7a1f94a8', ei."ID", '4EB77AEA-41C5-4FAB-BDBA-0D15C5AE3101', NULL, 2, 'Key', 'DESC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'IDX_Timesheet_Status_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f67d8a01-459b-4fe2-9d8e-373c75b641d6', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'PK_Timesheet', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing."Name" = 'PK_Timesheet');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '14f1a063-7d54-40fd-921e-e8b9705b43c4', ei."ID", '5BB85555-0B3C-4A59-88D5-C9308CD72A46', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'PK_Timesheet' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'ebd591c5-b262-4d1c-b6a5-36e6a1521e0d', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'UQ_Timesheet_Person_Period', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing."Name" = 'UQ_Timesheet_Person_Period');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '30d12d3b-ba05-4fba-b9cd-88972808b869', ei."ID", 'C5D5C45E-61C7-45F9-AFCE-2A9798F84AA2', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'UQ_Timesheet_Person_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '515e76e7-50e8-4805-917c-0b26ae26d1ef', ei."ID", '4EB77AEA-41C5-4FAB-BDBA-0D15C5AE3101', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'UQ_Timesheet_Person_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'bc0b1804-a37c-452c-818b-c74e8ced083c', ei."ID", 'F6C58764-9078-4AC5-9F88-B7F3685E2AAE', NULL, 3, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei."Name" = 'UQ_Timesheet_Person_Period' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 3);

/* SQL text to set default column width where needed */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='1013D846-3BA0-4500-B372-0638E49EF333';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='DF535442-3010-427B-B71A-F934E066EF84';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='1ED12BF3-A046-49FD-8139-C5C6D0753464';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='7C330526-0A41-448C-BCFE-4859A63C81EB';

/* SQL text to sync 2 entity field value row(s) for entity field ID 0241843F-271F-4EC4-88BF-0DD8D7AACA46 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='2DF122C5-5621-497A-B62C-1E010C2EF5BA';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='12C1C28D-B126-4AC7-B948-F19D345ABDBD';

/* SQL text to sync 3 entity field value row(s) for entity field ID A0F5F602-1388-4C16-9B16-2B597449C880 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='9C0A4C95-6D8B-4D1F-8240-4429DD75E3CB';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='E4C86FB0-C3A7-4FBE-9268-291708734252';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='F0590C92-348C-40DC-8AB9-7B3991A433CA';

/* SQL text to sync 4 entity field value row(s) for entity field ID 73B9B79B-BDB8-479F-8DB1-4677DA98F85F */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='0F7ADB8A-27F4-45B5-9CE4-9B8441FF54ED';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='83D181DB-A0AF-412A-9A74-922E5086C460';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='AE1EEB3A-87AB-4F74-9F8D-C56F1098D625';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='9AEF775A-FEFF-421F-AAA8-9E8DE6FC3088';

/* SQL text to sync 6 entity field value row(s) for entity field ID 1AFF37CD-ACE0-4E81-858F-E099A19914F6 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='50B0D32F-7DDE-427A-A8A9-A33B7956A8DB';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='BEE1F983-AA89-459F-9387-7B379E40907F';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='FBD039AF-FC15-4FEB-B4C3-087FBFC7B346';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='16AEB99A-F2B2-408B-9A3C-3D24D1E7B18E';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='13B75FEB-9C24-4866-A6C2-080B682AE086';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='8EFBC57C-D2BA-448F-A614-155303F719C9';

/* SQL text to sync 4 entity field value row(s) for entity field ID 31D45B39-D108-48F8-B956-C938D098D85F */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='1397CA30-2DED-4B59-9735-FE6E9B726447';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='31FE8BA0-B102-4C9F-866B-A2D7C7FFD16B';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='55AF678C-5FBE-4947-B659-D446B4AF7938';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='4AB9AB95-3864-4F02-82BB-A58192FE0309';

/* SQL text to sync 2 entity field value row(s) for entity field ID D2E8257E-A25B-4DB2-AD31-11580E9C4F95 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='A49CB6B4-A540-4871-A898-48BF5DEF1F53';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='01CAB17D-6ABA-4B75-AFB4-CB616449451D';

/* SQL text to sync 5 entity field value row(s) for entity field ID 8AD0134D-2F51-4FDD-BAF2-4FE7CB8F8F82 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='1173DF07-4C7E-4F5F-B2EC-A19B473DAB36';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='FF4FB037-6572-48C2-B88F-8676A49C874A';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='EE2AE9D4-43FD-49CD-A68E-BE20DBF0C6AC';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='F7767307-FD6C-4F40-B083-C8F1EC1B56FF';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='D15DA97E-9AFB-428C-83CE-D8F954B7175C';

/* SQL text to sync 2 entity field value row(s) for entity field ID C1D21AA8-11E7-4A36-879E-5055DA726FE0 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='75B27ACB-B3D0-4C96-A4E1-A043A2CA4F4A';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='C2C19A9C-99B5-4658-810B-827D54514B5B';

/* SQL text to sync 4 entity field value row(s) for entity field ID DCAFD61E-A2F4-4D42-819C-F37B9638CF35 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='7C83F162-21A1-441F-B322-3A474C9491BD';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='82AE3360-A5B5-4485-9410-CA14F79AFA44';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='A75AA577-37BC-4B42-90E7-ED43FF91BC78';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='6476977A-F0DD-450C-9E82-91CF26D60DB4';

/* SQL text to sync 3 entity field value row(s) for entity field ID C0ACE054-8F8B-4E8A-9130-279BA291A5D6 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='13887626-90F9-4655-B663-7AD1873618C0';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='A7D7DC55-AB4B-4589-A46D-14EBBB4B48ED';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='0BE05059-2F86-43B8-B6E4-D0A0222B4492';

/* SQL text to sync 4 entity field value row(s) for entity field ID BEEAD1D3-223D-44E7-B3C6-F4EC0B41EF1B */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='0DC579F4-9344-4965-B699-B7AA3DFE79FD';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='FF694A0B-2075-4723-BDD4-686445F3AB62';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='B885B238-08ED-4D80-B4A5-F2C5DA8228B3';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='5953629F-82AA-46FF-9F8C-A8083ABDE96D';

/* SQL text to sync 6 entity field value row(s) for entity field ID 54779B4A-7EE4-4D06-AC1F-1AF4EDA94EE4 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='1A7F4605-2041-4832-B910-6F4D406792D0';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='36FD3591-FC42-4BD8-BDDF-68780CBB7AF8';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='5AB7E030-03AF-4877-80D9-976822FA269F';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='9910FC24-763A-4060-B78C-DB7EF2A35797';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='7D1DEBBB-29A2-49B5-94C8-41A7BEB1309A';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='F15309CD-2E73-477B-BCF5-6C8EA5B6C74F';

/* SQL text to sync 4 entity field value row(s) for entity field ID 062734FE-AC90-42BB-B3BA-09FDA28A517E */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='5F1CCD70-1333-4753-B13F-70821662790B';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='942CDDF9-F28E-4AD6-9A33-540E15A53F47';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='2771390D-69D9-4120-93BD-7CBDB2C5ED29';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='3DBFF4A8-79D5-49A8-BCE4-AE0E191D4096';

/* SQL text to sync 5 entity field value row(s) for entity field ID D54A48C4-278A-471D-B4C8-9A5B4C2CCD14 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='FCD49D08-E972-435A-9EA4-EF726CD1D422';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='8883FC1E-19FE-43D1-8E43-A9FAE0318729';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='A24C53F8-A0AF-407A-AEE7-50424364E1F6';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='7DEBE633-32CA-46E0-B65A-CB7E8BE63BF7';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='A8E1256F-C5E8-46C8-8B2E-55616F2F031F';

/* SQL text to sync 3 entity field value row(s) for entity field ID 621DACE8-6B57-4A39-9A9F-25BE8EA57A5C */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='2D7A9B0C-E48A-4A35-9B5F-FE92F168171B';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='F0A5281C-6269-42F2-BE2D-E763567893C9';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='C5C8B4A6-2214-4FA7-B641-2550FEC393E7';

/* SQL text to sync 2 entity field value row(s) for entity field ID CB39F3E7-BE6E-453C-A089-409076E50D53 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='55AB7578-485E-4125-A0A4-E4B05FD4B007';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='2EEF9420-3DAD-43D2-B122-D8AC6D1549C3';

/* SQL text to sync 2 entity field value row(s) for entity field ID 1290ADBA-E74C-4C38-9BD1-3FC468FC343E */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='47E4D1BD-7BD4-4EEA-B491-EE480370C889';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='23F19B93-BB7C-4637-AD81-1A47609AE446';

/* SQL text to sync 4 entity field value row(s) for entity field ID 2EA93151-5257-4972-BE84-6CB41D3541D8 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='EA3D3016-EBD1-4E4C-94ED-EF996514230D';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='C731A73B-C7E7-4A38-A979-01550B305872';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='308CE7C0-5108-4FFE-9AB2-25A7CEAF2E51';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='422D0A4B-6E93-42C3-AC01-73AED562C6B0';

/* SQL text to sync 5 entity field value row(s) for entity field ID 3D44D5B8-B4FE-4929-8980-7967F79E8E7D */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='32792CA1-BB61-4BC1-B627-FDE08BCDE748';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='B08CCC00-43D2-4582-BCBD-5AB274D045BA';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='6E6946EA-EC62-4A62-92BE-9EB7F6744C6C';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='9AC28AD0-0824-4326-A764-25E4448B75FB';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='1FBAC371-F9D5-4389-9015-23E68E667F9F';

/* SQL text to sync 4 entity field value row(s) for entity field ID 8A2BE0BF-64C1-4429-A821-8C8213FDC3C5 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='13852A60-9A05-43C8-912C-D6807380368D';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='ADB4881E-62B3-4577-9B7B-F95D822B7D61';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='15F9974A-0B7A-4615-AA45-708E271149B7';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='6EDF9D40-3007-43C4-A3B5-A82B056AD0F8';

/* SQL text to sync 3 entity field value row(s) for entity field ID E423A509-1F64-48D0-A6C9-E40FCAABBC39 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='73EB2C1E-7E5D-4133-935E-6ED0A1CDE9D8';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='F3147050-847B-4245-ABB8-977E64BF72BF';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='110A599E-D733-403D-9095-A99030EEB2BF';

/* SQL text to sync 4 entity field value row(s) for entity field ID 3030C13C-E3DF-45F7-BF41-5237C6D30717 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='BD23D982-0C79-4E11-8552-BA0509571200';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='C98FDD7A-6662-4473-8C89-C9D9874D5A06';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='5BC312AB-4363-4ADA-B72B-AD2ECF152B0E';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='29903903-4000-4571-AE77-320EDA42AADA';

/* SQL text to sync 2 entity field value row(s) for entity field ID 17E6CE8C-7E00-4637-ACA6-32D507C97096 */

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='A4808995-38FB-4AB3-96CF-1DC4FCC5649A';

UPDATE ${mjSchema}."EntityFieldValue" SET "Source"='Check' WHERE "ID"='67B20B88-C4B2-40A9-8738-A86AF50A7620';


/* Create Entity Relationship: MJ: Meeting Providers -> MJ_BizApps_Tasks: Meeting Series (One To Many via MeetingProviderID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '328a7581-398c-432b-adb2-ae27abdb49a5' OR ("EntityID" = '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9' AND "RelatedEntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "RelatedEntityJoinField" = 'MeetingProviderID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('328a7581-398c-432b-adb2-ae27abdb49a5', '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9', '02B53C81-832E-428A-8CE8-493189EE4B28', 'MeetingProviderID', 'One To Many', TRUE, TRUE, 2, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '952c97f5-a630-45bf-8e80-5aa670e7c38b' OR ("EntityID" = '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9' AND "RelatedEntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "RelatedEntityJoinField" = 'MeetingProviderID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('952c97f5-a630-45bf-8e80-5aa670e7c38b', '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'MeetingProviderID', 'One To Many', TRUE, TRUE, 3, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '5d98d292-48c3-4f35-b131-eaadbf49a366' OR ("EntityID" = '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9' AND "RelatedEntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "RelatedEntityJoinField" = 'DefaultMeetingProviderID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('5d98d292-48c3-4f35-b131-eaadbf49a366', '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'DefaultMeetingProviderID', 'One To Many', TRUE, TRUE, 4, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '410b111c-bfaa-42bb-9b01-e934cfc87f5a' OR ("EntityID" = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND "RelatedEntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND "RelatedEntityJoinField" = 'RecurrenceTemplateID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('410b111c-bfaa-42bb-9b01-e934cfc87f5a', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'RecurrenceTemplateID', 'One To Many', TRUE, TRUE, 2, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '145e2a17-776a-4bb4-badb-0233f885a012' OR ("EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND "Name" = 'RootParentID')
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
        '145e2a17-776a-4bb4-badb-0233f885a012',
        '9C171F1D-86F9-4630-8548-1DC6163272CA', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Agenda" "Items"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '3a591ab4-1149-4fbf-a720-58a41d951b74' OR ("EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND "Name" = 'ParentIDDepth')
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
        '3a591ab4-1149-4fbf-a720-58a41d951b74',
        '9C171F1D-86F9-4630-8548-1DC6163272CA', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Agenda" "Items"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '6ccd68ff-5c18-4b4b-9d5d-2565da6897a7' OR ("EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND "Name" = 'ParentIDPath')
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
        '6ccd68ff-5c18-4b4b-9d5d-2565da6897a7',
        '9C171F1D-86F9-4630-8548-1DC6163272CA', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Agenda" "Items"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '32ea22db-adc3-471b-91a1-f0a275e04e61' OR ("EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND "Name" = 'ParentIDIsLeaf')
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
        '32ea22db-adc3-471b-91a1-f0a275e04e61',
        '9C171F1D-86F9-4630-8548-1DC6163272CA', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Agenda" "Items"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '3031fd7d-cbca-43db-a3ab-896e3343b907' OR ("EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND "Name" = 'ParentIDChildCount')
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
        '3031fd7d-cbca-43db-a3ab-896e3343b907',
        '9C171F1D-86F9-4630-8548-1DC6163272CA', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Agenda" "Items"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'baeeb479-5dc8-4ed2-8e0c-d57707857978' OR ("EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND "Name" = 'WorkReport')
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
        'baeeb479-5dc8-4ed2-8e0c-d57707857978',
        'D9E9EE62-78CE-4E89-8ED0-35378358E321', -- "Entity": "MJ_BizApps_Tasks": "Work" "Report" "Items"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D9E9EE62-78CE-4E89-8ED0-35378358E321'),
        'WorkReport',
        'Work Report',
        NULL,
        'nvarchar',
        510,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a75871e0-6152-4d1b-93bc-1d9da21b5edf' OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" = 'Type')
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
        'a75871e0-6152-4d1b-93bc-1d9da21b5edf',
        '02B53C81-832E-428A-8CE8-493189EE4B28', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Series"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'),
        'Type',
        'Type',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'fe71115f-bfef-49ac-b576-3fa9faf53852' OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" = 'OrganizerPerson')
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
        'fe71115f-bfef-49ac-b576-3fa9faf53852',
        '02B53C81-832E-428A-8CE8-493189EE4B28', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Series"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'),
        'OrganizerPerson',
        'Organizer Person',
        NULL,
        'nvarchar',
        500,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '166b43bf-1f29-4650-be1b-1e4a0d76a949' OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" = 'CreatedByPerson')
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
        '166b43bf-1f29-4650-be1b-1e4a0d76a949',
        '02B53C81-832E-428A-8CE8-493189EE4B28', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Series"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'),
        'CreatedByPerson',
        'Created By Person',
        NULL,
        'nvarchar',
        500,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '02db7c9a-34f5-43e6-ad8b-ac749b94ce7c' OR ("EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND "Name" = 'MeetingProvider')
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
        '02db7c9a-34f5-43e6-ad8b-ac749b94ce7c',
        '02B53C81-832E-428A-8CE8-493189EE4B28', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Series"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'),
        'MeetingProvider',
        'Meeting Provider',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f016521a-9125-47d9-8e7a-9c77f20253a6' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'Type')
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
        'f016521a-9125-47d9-8e7a-9c77f20253a6',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'Type',
        'Type',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'ec5fbd91-98cc-43e3-a501-5431e6dfe1a4' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'Series')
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
        'ec5fbd91-98cc-43e3-a501-5431e6dfe1a4',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'Series',
        'Series',
        NULL,
        'nvarchar',
        510,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b82a318c-547e-473e-8bec-a0f081100569' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'OrganizerPerson')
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
        'b82a318c-547e-473e-8bec-a0f081100569',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'OrganizerPerson',
        'Organizer Person',
        NULL,
        'nvarchar',
        500,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '68b25d5b-d1c9-436f-b712-0c339b80278f' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'CreatedByPerson')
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
        '68b25d5b-d1c9-436f-b712-0c339b80278f',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'CreatedByPerson',
        'Created By Person',
        NULL,
        'nvarchar',
        500,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '8d961813-529f-41e9-9ed3-f856a3ec12e1' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'NotetakerSession')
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
        '8d961813-529f-41e9-9ed3-f856a3ec12e1',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'NotetakerSession',
        'Notetaker Session',
        NULL,
        'nvarchar',
        510,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '40019e41-4d8b-4efb-9937-dbd64e39ad8a' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'MeetingProvider')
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
        '40019e41-4d8b-4efb-9937-dbd64e39ad8a',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'MeetingProvider',
        'Meeting Provider',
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

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '18258631-c146-49d9-aaa5-4df1094eb822' OR ("EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "Name" = 'NotesPrompt')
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
        '18258631-c146-49d9-aaa5-4df1094eb822',
        '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Types"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4'),
        'NotesPrompt',
        'Notes Prompt',
        NULL,
        'nvarchar',
        510,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '995701da-fd62-4427-a3b1-8f457af7df99' OR ("EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND "Name" = 'DefaultMeetingProvider')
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
        '995701da-fd62-4427-a3b1-8f457af7df99',
        '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Types"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4'),
        'DefaultMeetingProvider',
        'Default Meeting Provider',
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

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '22871bb3-4e13-4743-9ad7-6052e2600810', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0794ac39-869e-4037-839d-4da5e941b0b3', ei."ID", 'EA2B4DF2-4EE6-4604-B8DE-05A7A96A0653', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'f839f680-005f-497f-a6e7-a951621a1a12', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c96b58db-cedd-4133-9e10-6159d4fd8d1a', ei."ID", '33209986-9B0D-498C-97FA-66C103D1A5E8', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '69732473-fe2b-462d-9b0b-74da540675c6', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8ca7273b-9c9a-4cac-bba0-7eb6f6fcc41f', ei."ID", '1E8984CE-E559-43CB-A1C0-C451E9E1E6A7', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

/* SQL text to set default column width where needed */


-- ===================== Grants =====================

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItemType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for MeetingAgendaItem */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key MeetingID in table MeetingAgendaItem
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Agenda Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: Permissions for vwMeetingAgendaItems
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingAgendaItems" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAgendaItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Agenda Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: spUpdateMeetingAgendaItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingAgendaItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAgendaItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Agenda Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: spDeleteMeetingAgendaItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingAgendaItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAgendaItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for MeetingAttendee */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key MeetingID in table MeetingAttendee
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: Permissions for vwMeetingAttendees
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingAttendees" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Attendees */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: spUpdateMeetingAttendee
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingAttendee
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: spDeleteMeetingAttendee
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingAttendee
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Attendees */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Tasks: Meeting Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: vwMeetingLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Links
-----               SCHEMA:      __mj_BizAppsTasks
-----               BASE TABLE:  MeetingLink
-----               PRIMARY KEY: ID
------------------------------------------------------------;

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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingLink" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for MeetingNote */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key MeetingID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingNotes" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingNotes" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingNotes" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingNotes" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Notes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: Permissions for vwMeetingNotes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingNotes" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingNotes" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingNotes" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingNotes" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Notes */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingNote" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Notes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: spUpdateMeetingNote
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingNote
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingNote" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Notes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: spDeleteMeetingNote
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingNote
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Notes */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingNote" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for MeetingSeries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TypeID in table MeetingSeries
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeries" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingSeries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Series */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: Permissions for vwMeetingSeries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeries" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingSeries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Series */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Series */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: spUpdateMeetingSeries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingSeries
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Series */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: spDeleteMeetingSeries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingSeries
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Series */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeries" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for MeetingSeriesAttendee */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key SeriesID in table MeetingSeriesAttendee
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Series Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: Permissions for vwMeetingSeriesAttendees
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingSeriesAttendees" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingSeriesAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Series Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: spUpdateMeetingSeriesAttendee
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingSeriesAttendee
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingSeriesAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Series Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: spDeleteMeetingSeriesAttendee
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingSeriesAttendee
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingSeriesAttendee" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to update entity field related entity name field map for entity field ID 33209986-9B0D-498C-97FA-66C103D1A5E8 */

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingTypes" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingTypes" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingTypes" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingTypes" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: Permissions for vwMeetingTypes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingTypes" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingTypes" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetingTypes" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingTypes" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: spUpdateMeetingType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingType
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: spDeleteMeetingType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingType
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Types */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for Meeting */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TypeID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetings" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetings" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetings" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetings" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meetings */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: Permissions for vwMeetings
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetings" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetings" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwMeetings" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetings" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meetings */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeeting" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meetings */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: spUpdateMeeting
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR Meeting
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeeting" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meetings */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: spDeleteMeeting
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR Meeting
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeeting" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meetings */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeeting" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeeting" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeeting" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Activities */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Activities
-- Item: spUpdateTaskActivity
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskActivity
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskActivity" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TaskAgentRun */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TaskID in table TaskAgentRun
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Agent Runs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: Permissions for vwTaskAgentRuns
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskAgentRuns" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Agent Runs */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskAgentRun" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Agent Runs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: spUpdateTaskAgentRun
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskAgentRun
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskAgentRun" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Agent Runs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: spDeleteTaskAgentRun
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskAgentRun
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Agent Runs */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskAgentRun" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
/* spUpdate SQL for MJ_BizApps_Tasks: Task Check Ins */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Check Ins
-- Item: spUpdateTaskCheckIn
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskCheckIn
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskCheckIn" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to update entity field related entity name field map for entity field ID D5514B62-2D3E-4552-A46B-1FDF38E80353 */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskComment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Decision Outcomes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Decision Outcomes
-- Item: spUpdateTaskDecisionOutcome
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskDecisionOutcome
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDecisionOutcome" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
/* spUpdate SQL for MJ_BizApps_Tasks: Task Dependencies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Dependencies
-- Item: spUpdateTaskDependency
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskDependency
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Notification Configs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Notification Configs
-- Item: spUpdateTaskNotificationConfig
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskNotificationConfig
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationConfig" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Notification Logs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Notification Logs
-- Item: spUpdateTaskNotificationLog
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskNotificationLog
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskNotificationLog" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Tasks: Task Risk Assessments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Risk Assessments
-- Item: vwTaskRiskAssessments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Task Risk Assessments
-----               SCHEMA:      __mj_BizAppsTasks
-----               BASE TABLE:  TaskRiskAssessment
-----               PRIMARY KEY: ID
------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Risk Assessments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Risk Assessments
-- Item: Permissions for vwTaskRiskAssessments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskRiskAssessments" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
/* spUpdate SQL for MJ_BizApps_Tasks: Task Risk Assessments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Risk Assessments
-- Item: spUpdateTaskRiskAssessment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskRiskAssessment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRiskAssessment" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Risk Assessments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Risk Assessments
-- Item: spDeleteTaskRiskAssessment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskRiskAssessment
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Risk Assessments */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskRiskAssessment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Roles */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Roles
-- Item: spUpdateTaskRole
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskRole
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRole" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskRole" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Tag Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Tag Links
-- Item: spUpdateTaskTagLink
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTagLink
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTagLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Tags */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Tags
-- Item: spUpdateTaskTag
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTag
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTag" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTag" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTag" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTag" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTag" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTag" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Template Item Dependencies */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Template Item Dependencies
-- Item: spUpdateTaskTemplateItemDependency
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTemplateItemDependency
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemDependency" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Template Item Roles */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Template Item Roles
-- Item: spUpdateTaskTemplateItemRole
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTemplateItemRole
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItemRole" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Template Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Template Items
-- Item: spUpdateTaskTemplateItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTemplateItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTemplateItem" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TaskTimeEntry */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TaskID in table TaskTimeEntry
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Time Entries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: Permissions for vwTaskTimeEntries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskTimeEntries" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entries */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntry" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Time Entries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: spUpdateTaskTimeEntry
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTimeEntry
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntry" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Time Entries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: spDeleteTaskTimeEntry
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskTimeEntry
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Time Entries */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntry" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to update entity field related entity name field map for entity field ID 020F4305-A70A-44EA-B5DA-7242434E2297 */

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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimeEntryLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimeEntryLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimeEntryLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Tasks: Task Timers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Timers
-- Item: vwTaskTimers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Task Timers
-----               SCHEMA:      __mj_BizAppsTasks
-----               BASE TABLE:  TaskTimer
-----               PRIMARY KEY: ID
------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimers" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimers" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimers" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskTimers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Timers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Timers
-- Item: Permissions for vwTaskTimers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimers" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimers" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTaskTimers" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTaskTimers" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Task Timers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTaskTimer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Timers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Timers
-- Item: spUpdateTaskTimer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTimer
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTimer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Task Timers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Timers
-- Item: spDeleteTaskTimer
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskTimer
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Task Timers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTaskTimer" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Type Status */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Type Status
-- Item: spUpdateTaskTypeStatus
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskTypeStatus
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskTypeStatus" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Task Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Types
-- Item: spUpdateTaskType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskType
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskType" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskType" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTaskType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Tasks: Tasks */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: vwTasksGenerated
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Tasks
-----               SCHEMA:      __mj_BizAppsTasks
-----               BASE TABLE:  Task
-----               PRIMARY KEY: ID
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
/* Base View SQL for MJ_BizApps_Tasks: Time Approvers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: vwTimeApprovers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Time Approvers
-----               SCHEMA:      __mj_BizAppsTasks
-----               BASE TABLE:  TimeApprover
-----               PRIMARY KEY: ID
------------------------------------------------------------;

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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Time Approvers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimeApprover" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimeApprover" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Time Approvers */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimeApprover" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for TimesheetApproval */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TimesheetID in table TimesheetApproval
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheet Approvals */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: Permissions for vwTimesheetApprovals
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheetApprovals" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetApproval" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Timesheet Approvals */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: spUpdateTimesheetApproval
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TimesheetApproval
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetApproval" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Timesheet Approvals */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: spDeleteTimesheetApproval
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TimesheetApproval
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetApproval" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Links */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetLink" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to update entity field related entity name field map for entity field ID 74C73051-9DC1-42D9-ADD4-95469FE48087 */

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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheetSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheetSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheetSchedule" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Index for Foreign Keys for Timesheet */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key PersonID in table Timesheet
-- Skipped when the index exists or another unfiltered index already leads with the column.;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheets" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheets" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheets" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheets" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheets */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: Permissions for vwTimesheets
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheets" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheets" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwTimesheets" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwTimesheets" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Timesheets */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateTimesheet" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Timesheets */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: spUpdateTimesheet
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR Timesheet
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheet" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateTimesheet" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Timesheets */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: spDeleteTimesheet
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR Timesheet
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheet" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Timesheets */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheet" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheet" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteTimesheet" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View SQL for MJ_BizApps_Tasks: Work Report Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Report Items
-- Item: vwWorkReportItems
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Work Report Items
-----               SCHEMA:      __mj_BizAppsTasks
-----               BASE TABLE:  WorkReportItem
-----               PRIMARY KEY: ID
------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwWorkReportItems" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwWorkReportItems" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwWorkReportItems" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwWorkReportItems" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Work Report Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Report Items
-- Item: Permissions for vwWorkReportItems
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwWorkReportItems" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwWorkReportItems" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE SELECT ON __mj_BizAppsTasks."vwWorkReportItems" FROM "cdp_UI"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwWorkReportItems" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Work Report Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Work Report Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Report Items
-- Item: spUpdateWorkReportItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR WorkReportItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Work Report Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Report Items
-- Item: spDeleteWorkReportItem
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR WorkReportItem
------------------------------------------------------------;

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Work Report Items */

DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem" FROM "cdp_Developer"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN REVOKE EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem" FROM "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteWorkReportItem" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* SQL text to delete unneeded entity fields */


-- ===================== Other =====================

-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

/* SQL text to update existing entities from schema */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Agenda Item Types */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Attendees */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Notes */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Series */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Types */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meetings */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Activities */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Agent Runs */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Assignments */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Check Ins */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Comments */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Decision Outcomes */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Decisions */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Dependencies */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Notification Configs */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Notification Logs */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Risk Assessments */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Roles */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Tag Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Tags */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Template Item Dependencies */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Template Item Roles */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Template Items */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Time Entries */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Timers */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Type Status */

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Types */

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

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Links */

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheets */

/* spUpdate Permissions for MJ_BizApps_Tasks: Work Report Items */
