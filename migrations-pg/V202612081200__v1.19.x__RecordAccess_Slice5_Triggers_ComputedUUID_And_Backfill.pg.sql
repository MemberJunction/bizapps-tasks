-- =============================================================================
-- Slice 5B: BizApps Tasks — Record Access Framework Adoption (PostgreSQL)
-- =============================================================================
-- Dual-DB parity counterpart for:
--   migrations/V202612081200__v1.19.x__RecordAccess_Slice5_Triggers_ComputedUUID_And_Backfill.sql
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS __mj_BizAppsTasks;
SET search_path TO __mj_BizAppsTasks, public;
SET standard_conforming_strings = on;

-- -----------------------------------------------------------------------------
-- 1. Stored Generated UUID Columns & Covering Indexes for Polymorphic Links
-- -----------------------------------------------------------------------------

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."TaskLink"')
          AND attname = 'RecordUUID'
          AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."TaskLink"
            ADD COLUMN "RecordUUID" UUID GENERATED ALWAYS AS ((
                CASE
                    WHEN BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN CAST(BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) AS UUID)
                    ELSE NULL
                END
            )) STORED;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "IX_TaskLink_EntityID_RecordUUID"
    ON __mj_BizAppsTasks."TaskLink" ("EntityID", "RecordUUID") INCLUDE ("TaskID");

COMMENT ON COLUMN __mj_BizAppsTasks."TaskLink"."RecordUUID" IS 'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."MeetingLink"')
          AND attname = 'RecordUUID'
          AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."MeetingLink"
            ADD COLUMN "RecordUUID" UUID GENERATED ALWAYS AS ((
                CASE
                    WHEN BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN CAST(BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) AS UUID)
                    ELSE NULL
                END
            )) STORED;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "IX_MeetingLink_EntityID_RecordUUID"
    ON __mj_BizAppsTasks."MeetingLink" ("EntityID", "RecordUUID") INCLUDE ("MeetingID", "SeriesID");

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingLink"."RecordUUID" IS 'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."TimesheetLink"')
          AND attname = 'RecordUUID'
          AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."TimesheetLink"
            ADD COLUMN "RecordUUID" UUID GENERATED ALWAYS AS ((
                CASE
                    WHEN BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN CAST(BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) AS UUID)
                    ELSE NULL
                END
            )) STORED;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "IX_TimesheetLink_EntityID_RecordUUID"
    ON __mj_BizAppsTasks."TimesheetLink" ("EntityID", "RecordUUID") INCLUDE ("TimesheetID");

COMMENT ON COLUMN __mj_BizAppsTasks."TimesheetLink"."RecordUUID" IS 'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."TaskTimeEntryLink"')
          AND attname = 'RecordUUID'
          AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."TaskTimeEntryLink"
            ADD COLUMN "RecordUUID" UUID GENERATED ALWAYS AS ((
                CASE
                    WHEN BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN CAST(BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("RecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("RecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("RecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("RecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) AS UUID)
                    ELSE NULL
                END
            )) STORED;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "IX_TaskTimeEntryLink_EntityID_RecordUUID"
    ON __mj_BizAppsTasks."TaskTimeEntryLink" ("EntityID", "RecordUUID") INCLUDE ("TaskTimeEntryID");

COMMENT ON COLUMN __mj_BizAppsTasks."TaskTimeEntryLink"."RecordUUID" IS 'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."TimeApprover"')
          AND attname = 'ScopeRecordUUID'
          AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."TimeApprover"
            ADD COLUMN "ScopeRecordUUID" UUID GENERATED ALWAYS AS ((
                CASE
                    WHEN BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("ScopeRecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("ScopeRecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN CAST(BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("ScopeRecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("ScopeRecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) AS UUID)
                    ELSE NULL
                END
            )) STORED;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "IX_TimeApprover_ScopeEntityID_ScopeRecordUUID"
    ON __mj_BizAppsTasks."TimeApprover" ("ScopeEntityID", "ScopeRecordUUID") WHERE "ScopeEntityID" IS NOT NULL;

COMMENT ON COLUMN __mj_BizAppsTasks."TimeApprover"."ScopeRecordUUID" IS 'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."TimesheetSchedule"')
          AND attname = 'ScopeRecordUUID'
          AND NOT attisdropped
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."TimesheetSchedule"
            ADD COLUMN "ScopeRecordUUID" UUID GENERATED ALWAYS AS ((
                CASE
                    WHEN BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("ScopeRecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("ScopeRecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                    THEN CAST(BTRIM(
                        CAST(CASE
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 39
                                 AND LOWER(LEFT(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT), 3)) = 'id|'
                                THEN SUBSTRING(LTRIM(RTRIM("ScopeRecordID")) FROM 4 FOR 36)
                            WHEN LENGTH(CAST(LTRIM(RTRIM("ScopeRecordID")) AS TEXT)) = 36
                                THEN LTRIM(RTRIM("ScopeRecordID"))
                            ELSE NULL
                        END AS TEXT)
                    ) AS UUID)
                    ELSE NULL
                END
            )) STORED;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID"
    ON __mj_BizAppsTasks."TimesheetSchedule" ("ScopeEntityID", "ScopeRecordUUID") WHERE "ScopeEntityID" IS NOT NULL;

COMMENT ON COLUMN __mj_BizAppsTasks."TimesheetSchedule"."ScopeRecordUUID" IS 'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.';

-- -----------------------------------------------------------------------------
-- 2. MaintainClosure Trigger: Task.ParentID (Containment, Visibility <> 'Private')
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-closure-hash: 2270e487b6647a01bbc974ee8397f2cb559fe597b21c49401f7bbb8442da1813
DECLARE
    v_deleted_ids UUID[] := ARRAY[]::uuid[];
    v_inserted_ids UUID[] := ARRAY[]::uuid[];
    v_inserted_parents UUID[] := ARRAY[]::uuid[];
    v_moved_ids UUID[] := ARRAY[]::uuid[];
    v_moved_parents UUID[] := ARRAY[]::uuid[];
BEGIN
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        IF EXISTS (SELECT 1 FROM new_tbl AS n WHERE n."ID" = n."ParentID") THEN
            RAISE EXCEPTION 'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): a record cannot be its own ancestor.'
                USING ERRCODE = 'check_violation';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        SELECT COALESCE(array_agg(o."ID"), ARRAY[]::uuid[])
        INTO v_deleted_ids
        FROM old_tbl AS o;
    ELSIF TG_OP = 'INSERT' THEN
        PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('MJ_RHC'), pg_catalog.hashtext(('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid)::text || ':' || 'Containment'));
        IF EXISTS (
            WITH RECURSIVE phys_anc AS (
                SELECT n."ID" AS start_id, n."ParentID" AS anc_id, ARRAY[n."ID"] AS path
                FROM new_tbl AS n
                WHERE n."ParentID" IS NOT NULL
                UNION ALL
                SELECT p.start_id, t."ParentID", p.path || p.anc_id
                FROM phys_anc AS p
                INNER JOIN __mj_BizAppsTasks."Task" AS t ON t."ID" = p.anc_id
                WHERE t."ParentID" IS NOT NULL
                  AND p.anc_id <> p.start_id
                  AND NOT (p.anc_id = ANY(p.path))
            )
            SELECT 1 FROM phys_anc WHERE anc_id = start_id
        ) THEN
            RAISE EXCEPTION 'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): target parent is within subtree.'
                USING ERRCODE = 'check_violation';
        END IF;
        SELECT
            COALESCE(array_agg(n."ID"), ARRAY[]::uuid[]),
            COALESCE(array_agg(CASE WHEN n."ParentID" IS NOT NULL AND (n."Visibility" <> 'Private') THEN n."ParentID" ELSE NULL::uuid END), ARRAY[]::uuid[])
        INTO v_inserted_ids, v_inserted_parents
        FROM new_tbl AS n;
    ELSIF TG_OP = 'UPDATE' THEN
        IF EXISTS (SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON o."ID" = n."ID" WHERE o."ParentID" IS DISTINCT FROM n."ParentID") THEN
            PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('MJ_RHC'), pg_catalog.hashtext(('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid)::text || ':' || 'Containment'));
        END IF;
        IF EXISTS (
            WITH RECURSIVE phys_anc AS (
                SELECT n."ID" AS start_id, n."ParentID" AS anc_id, ARRAY[n."ID"] AS path
                FROM new_tbl AS n
                WHERE n."ParentID" IS NOT NULL
                  AND EXISTS (SELECT 1 FROM old_tbl AS o WHERE o."ID" = n."ID" AND o."ParentID" IS DISTINCT FROM n."ParentID")
                UNION ALL
                SELECT p.start_id, t."ParentID", p.path || p.anc_id
                FROM phys_anc AS p
                INNER JOIN __mj_BizAppsTasks."Task" AS t ON t."ID" = p.anc_id
                WHERE t."ParentID" IS NOT NULL
                  AND p.anc_id <> p.start_id
                  AND NOT (p.anc_id = ANY(p.path))
            )
            SELECT 1 FROM phys_anc WHERE anc_id = start_id
        ) THEN
            RAISE EXCEPTION 'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): target parent is within subtree.'
                USING ERRCODE = 'check_violation';
        END IF;
        IF NOT EXISTS (
            SELECT 1
            FROM new_tbl AS n
            INNER JOIN old_tbl AS o ON o."ID" = n."ID"
            WHERE (CASE WHEN n."ParentID" IS NOT NULL AND (n."Visibility" <> 'Private') THEN n."ParentID" ELSE NULL::uuid END) IS DISTINCT FROM (CASE WHEN o."ParentID" IS NOT NULL AND (o."Visibility" <> 'Private') THEN o."ParentID" ELSE NULL::uuid END)
        ) THEN
            RETURN NULL;
        END IF;

        SELECT COALESCE(array_agg(o."ID"), ARRAY[]::uuid[])
        INTO v_deleted_ids
        FROM old_tbl AS o
        WHERE NOT EXISTS (SELECT 1 FROM new_tbl AS n WHERE n."ID" = o."ID");

        SELECT
            COALESCE(array_agg(n."ID"), ARRAY[]::uuid[]),
            COALESCE(array_agg(CASE WHEN n."ParentID" IS NOT NULL AND (n."Visibility" <> 'Private') THEN n."ParentID" ELSE NULL::uuid END), ARRAY[]::uuid[])
        INTO v_inserted_ids, v_inserted_parents
        FROM new_tbl AS n
        WHERE NOT EXISTS (SELECT 1 FROM old_tbl AS o WHERE o."ID" = n."ID");

        SELECT
            COALESCE(array_agg(n."ID"), ARRAY[]::uuid[]),
            COALESCE(array_agg(CASE WHEN n."ParentID" IS NOT NULL AND (n."Visibility" <> 'Private') THEN n."ParentID" ELSE NULL::uuid END), ARRAY[]::uuid[])
        INTO v_moved_ids, v_moved_parents
        FROM new_tbl AS n
        INNER JOIN old_tbl AS o ON o."ID" = n."ID"
        WHERE (CASE WHEN n."ParentID" IS NOT NULL AND (n."Visibility" <> 'Private') THEN n."ParentID" ELSE NULL::uuid END) IS DISTINCT FROM (CASE WHEN o."ParentID" IS NOT NULL AND (o."Visibility" <> 'Private') THEN o."ParentID" ELSE NULL::uuid END);
    END IF;

    IF COALESCE(array_length(v_deleted_ids, 1), 0) = 0
       AND COALESCE(array_length(v_inserted_ids, 1), 0) = 0
       AND COALESCE(array_length(v_moved_ids, 1), 0) = 0 THEN
        RETURN NULL;
    END IF;

    PERFORM __mj."fn_mj_rls_apply_hierarchy_closure_delta"(
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid,
        'Containment',
        32,
        'MJ_BizApps_Tasks: Tasks (ParentID)',
        v_deleted_ids,
        v_inserted_ids,
        v_inserted_parents,
        v_moved_ids,
        v_moved_parents
    );

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"() IS '@mj-rls-closure-hash: 2270e487b6647a01bbc974ee8397f2cb559fe597b21c49401f7bbb8442da1813';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgTask_MaintainHierarchyClosure" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_MaintainHierarchyClosure_ins" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_MaintainHierarchyClosure_upd" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_MaintainHierarchyClosure_del" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_ParentID_HierarchyClosure_ins" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_ParentID_HierarchyClosure_upd" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_ParentID_HierarchyClosure_del" ON __mj_BizAppsTasks."Task";

CREATE TRIGGER "trgTask_ParentID_HierarchyClosure_ins"
AFTER INSERT ON __mj_BizAppsTasks."Task"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"();

CREATE TRIGGER "trgTask_ParentID_HierarchyClosure_upd"
AFTER UPDATE ON __mj_BizAppsTasks."Task"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"();

CREATE TRIGGER "trgTask_ParentID_HierarchyClosure_del"
AFTER DELETE ON __mj_BizAppsTasks."Task"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."Task" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgTask_ParentID_HierarchyClosure_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

-- -----------------------------------------------------------------------------
-- 3. Tier-1 EntityAccessPolicy Projection Triggers
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: f627d516ba35efba75dd46799dbafdf648c2925fa7714f650cde6349f076af95
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CreatedByPersonID" IS DISTINCT FROM o."CreatedByPersonID" OR n."ID" IS DISTINCT FROM o."ID" OR n."OrganizerPersonID" IS DISTINCT FROM o."OrganizerPersonID" OR n."Visibility" IS DISTINCT FROM o."Visibility"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."OrganizerPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizerPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Private')
        UNION ALL
        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."OrganizerPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CAST(2 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizerPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Standard')
        UNION ALL
        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."CreatedByPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CreatedByPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Private')
        UNION ALL
        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."CreatedByPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(2 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CreatedByPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Standard')
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: f627d516ba35efba75dd46799dbafdf648c2925fa7714f650cde6349f076af95';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgMeeting_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."Meeting";

DROP TRIGGER IF EXISTS "trgMeeting_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."Meeting";

DROP TRIGGER IF EXISTS "trgMeeting_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."Meeting";

CREATE TRIGGER "trgMeeting_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."Meeting"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeeting_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."Meeting"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeeting_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."Meeting"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."Meeting" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgMeeting_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: a2a0687a2ea5fcc8260042577975e7f67d5620006bfb57790beaf8704af93d18
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."MeetingID" IS DISTINCT FROM o."MeetingID" OR n."PersonID" IS DISTINCT FROM o."PersonID" OR n."UserID" IS DISTINCT FROM o."UserID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "EntityID",
            i."MeetingID" AS "RecordUUID",
            (i."MeetingID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."PersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."MeetingID" IS NOT NULL
  AND char_length((i."MeetingID")::text) > 0
  AND (i."PersonID")::uuid IS NOT NULL
  AND (i."PersonID" IS NOT NULL)
        UNION ALL
        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid AS "EntityID",
            i."MeetingID" AS "RecordUUID",
            (i."MeetingID")::text::varchar(350) AS "RecordKey",
            'User'::varchar(50) AS "PrincipalType",
            (i."UserID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."MeetingID" IS NOT NULL
  AND char_length((i."MeetingID")::text) > 0
  AND (i."UserID")::uuid IS NOT NULL
  AND (i."UserID" IS NOT NULL)
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: a2a0687a2ea5fcc8260042577975e7f67d5620006bfb57790beaf8704af93d18';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgMeetingAttendee_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."MeetingAttendee";

DROP TRIGGER IF EXISTS "trgMeetingAttendee_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."MeetingAttendee";

DROP TRIGGER IF EXISTS "trgMeetingAttendee_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."MeetingAttendee";

CREATE TRIGGER "trgMeetingAttendee_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."MeetingAttendee"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeetingAttendee_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."MeetingAttendee"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeetingAttendee_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."MeetingAttendee"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."MeetingAttendee" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: 9e7841b00dcd9f490d9163f5fcc4ae392f2888dcd41cfd59947cbf5b09e1239e
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CreatedByPersonID" IS DISTINCT FROM o."CreatedByPersonID" OR n."ID" IS DISTINCT FROM o."ID" OR n."OrganizerPersonID" IS DISTINCT FROM o."OrganizerPersonID" OR n."Visibility" IS DISTINCT FROM o."Visibility"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."OrganizerPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizerPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Private')
        UNION ALL
        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."OrganizerPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CAST(2 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizerPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Standard')
        UNION ALL
        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."CreatedByPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CreatedByPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Private')
        UNION ALL
        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."CreatedByPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(2 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CreatedByPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Standard')
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 9e7841b00dcd9f490d9163f5fcc4ae392f2888dcd41cfd59947cbf5b09e1239e';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgMeetingSeries_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."MeetingSeries";

DROP TRIGGER IF EXISTS "trgMeetingSeries_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."MeetingSeries";

DROP TRIGGER IF EXISTS "trgMeetingSeries_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."MeetingSeries";

CREATE TRIGGER "trgMeetingSeries_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."MeetingSeries"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeetingSeries_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."MeetingSeries"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeetingSeries_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."MeetingSeries"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."MeetingSeries" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgMeetingSeries_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: f2f935240e0da0862e864cb67a7e19ba21d1f7836b44901296ac7cba8d6df522
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."PersonID" IS DISTINCT FROM o."PersonID" OR n."SeriesID" IS DISTINCT FROM o."SeriesID" OR n."UserID" IS DISTINCT FROM o."UserID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "EntityID",
            i."SeriesID" AS "RecordUUID",
            (i."SeriesID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."PersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."SeriesID" IS NOT NULL
  AND char_length((i."SeriesID")::text) > 0
  AND (i."PersonID")::uuid IS NOT NULL
  AND (i."PersonID" IS NOT NULL)
        UNION ALL
        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid AS "EntityID",
            i."SeriesID" AS "RecordUUID",
            (i."SeriesID")::text::varchar(350) AS "RecordKey",
            'User'::varchar(50) AS "PrincipalType",
            (i."UserID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            FALSE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."SeriesID" IS NOT NULL
  AND char_length((i."SeriesID")::text) > 0
  AND (i."UserID")::uuid IS NOT NULL
  AND (i."UserID" IS NOT NULL)
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: f2f935240e0da0862e864cb67a7e19ba21d1f7836b44901296ac7cba8d6df522';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."MeetingSeriesAttendee";

DROP TRIGGER IF EXISTS "trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."MeetingSeriesAttendee";

DROP TRIGGER IF EXISTS "trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."MeetingSeriesAttendee";

CREATE TRIGGER "trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."MeetingSeriesAttendee"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."MeetingSeriesAttendee"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."MeetingSeriesAttendee"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."MeetingSeriesAttendee" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: 9fd29f106b9fb923004c8ed1596ce6ed7e4118cb0e512b89dffa09472b1f994f
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."CreatedByPersonID" IS DISTINCT FROM o."CreatedByPersonID" OR n."ID" IS DISTINCT FROM o."ID" OR n."OrganizationID" IS DISTINCT FROM o."OrganizationID" OR n."Visibility" IS DISTINCT FROM o."Visibility"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid
          AND rag."SourceKind" IN ('Organization', 'Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."CreatedByPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CreatedByPersonID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Private')
        UNION ALL
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."CreatedByPersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."CreatedByPersonID")::uuid IS NOT NULL
  AND (i."Visibility" IN ('Team', 'Organization'))
        UNION ALL
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Organization'::varchar(50) AS "PrincipalType",
            (i."OrganizationID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Organization'::varchar(30) AS "SourceKind",
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."OrganizationID")::uuid IS NOT NULL
  AND (i."Visibility" = 'Organization')
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 9fd29f106b9fb923004c8ed1596ce6ed7e4118cb0e512b89dffa09472b1f994f';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgTask_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."Task";

DROP TRIGGER IF EXISTS "trgTask_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."Task";

CREATE TRIGGER "trgTask_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."Task"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgTask_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."Task"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgTask_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."Task"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."Task" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgTask_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: 21d3cd6c85c9cba44f2fccf38e6ccf71361b23892a52b509e4efa952b7d102bf
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."AssigneeEntityID" IS DISTINCT FROM o."AssigneeEntityID" OR n."AssigneeRecordID" IS DISTINCT FROM o."AssigneeRecordID" OR n."ID" IS DISTINCT FROM o."ID" OR n."TaskID" IS DISTINCT FROM o."TaskID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid
          AND rag."SourceKind" IN ('Team')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            i."TaskID" AS "RecordUUID",
            (i."TaskID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (CASE WHEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0')::uuid ELSE NULL::uuid END) AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."TaskID" IS NOT NULL
  AND char_length((i."TaskID")::text) > 0
  AND (CASE WHEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0')::uuid ELSE NULL::uuid END) IS NOT NULL
  AND (i."AssigneeEntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F')
        UNION ALL
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            i."TaskID" AS "RecordUUID",
            (i."TaskID")::text::varchar(350) AS "RecordKey",
            'User'::varchar(50) AS "PrincipalType",
            (CASE WHEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0')::uuid ELSE NULL::uuid END) AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."TaskID" IS NOT NULL
  AND char_length((i."TaskID")::text) > 0
  AND (CASE WHEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0')::uuid ELSE NULL::uuid END) IS NOT NULL
  AND (i."AssigneeEntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6')
        UNION ALL
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            i."TaskID" AS "RecordUUID",
            (i."TaskID")::text::varchar(350) AS "RecordKey",
            'Role'::varchar(50) AS "PrincipalType",
            (CASE WHEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0')::uuid ELSE NULL::uuid END) AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(1 AS SMALLINT) AS "MaxVisibilityTier",
            FALSE AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Team'::varchar(30) AS "SourceKind",
            'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."TaskID" IS NOT NULL
  AND char_length((i."TaskID")::text) > 0
  AND (CASE WHEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim((i."AssigneeRecordID")::text, E' \t\r\n\f\v\u00a0')::uuid ELSE NULL::uuid END) IS NOT NULL
  AND (i."AssigneeEntityID" = 'DA238F34-2837-EF11-86D4-6045BDEE16E6')
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: 21d3cd6c85c9cba44f2fccf38e6ccf71361b23892a52b509e4efa952b7d102bf';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgTaskAssignment_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."TaskAssignment";

DROP TRIGGER IF EXISTS "trgTaskAssignment_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."TaskAssignment";

DROP TRIGGER IF EXISTS "trgTaskAssignment_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."TaskAssignment";

CREATE TRIGGER "trgTaskAssignment_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."TaskAssignment"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgTaskAssignment_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."TaskAssignment"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgTaskAssignment_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."TaskAssignment"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."TaskAssignment" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgTaskAssignment_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
-- @mj-rls-policy-hash: e9537a4e76b5400f7f2aa8a5cb275a059a6659052b8f12a0234285c4c0fde8be
BEGIN
    IF TG_OP = 'DELETE' THEN
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (o."ID")::text FROM old_tbl AS o);
        RETURN NULL;
    END IF;

    IF TG_OP = 'UPDATE' THEN
        IF NOT EXISTS (
            SELECT 1 FROM new_tbl AS n INNER JOIN old_tbl AS o ON n."ID" = o."ID" WHERE n."ID" IS DISTINCT FROM o."ID" OR n."PersonID" IS DISTINCT FROM o."PersonID"
        ) THEN
            RETURN NULL;
        END IF;
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (
              SELECT (o."ID")::text FROM old_tbl AS o
              UNION
              SELECT (n."ID")::text FROM new_tbl AS n
          );
    ELSE
        DELETE FROM __mj."RecordAccessGrant" AS rag
        WHERE rag."SourceEntityID" = 'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid
          AND rag."SourceKind" IN ('Owner')
          AND rag."SourceRecordKey" IN (SELECT DISTINCT (n."ID")::text FROM new_tbl AS n);
    END IF;

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        MAX(u."ExpiresAt")
    FROM (
        SELECT
            'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid AS "EntityID",
            i."ID" AS "RecordUUID",
            (i."ID")::text::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            (i."PersonID")::uuid AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            FALSE AS "CanDelete",
            FALSE AS "CanShare",
            CAST(0 AS SMALLINT) AS "MaxVisibilityTier",
            TRUE AS "InheritUpHierarchy",
            FALSE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid AS "SourceEntityID",
            (i."ID")::text::varchar(250) AS "SourceRecordKey",
            NULL::timestamptz AS "ExpiresAt"
        FROM new_tbl AS i
        WHERE i."ID" IS NOT NULL
  AND char_length((i."ID")::text) > 0
  AND (i."PersonID")::uuid IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    RETURN NULL;
END;
$fn$;

COMMENT ON FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"() IS '@mj-rls-policy-hash: e9537a4e76b5400f7f2aa8a5cb275a059a6659052b8f12a0234285c4c0fde8be';

REVOKE ALL ON FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"() FROM PUBLIC;

DROP TRIGGER IF EXISTS "trgWorkReport_ProjectEntityAccessPolicy_ins" ON __mj_BizAppsTasks."WorkReport";

DROP TRIGGER IF EXISTS "trgWorkReport_ProjectEntityAccessPolicy_upd" ON __mj_BizAppsTasks."WorkReport";

DROP TRIGGER IF EXISTS "trgWorkReport_ProjectEntityAccessPolicy_del" ON __mj_BizAppsTasks."WorkReport";

CREATE TRIGGER "trgWorkReport_ProjectEntityAccessPolicy_ins"
AFTER INSERT ON __mj_BizAppsTasks."WorkReport"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgWorkReport_ProjectEntityAccessPolicy_upd"
AFTER UPDATE ON __mj_BizAppsTasks."WorkReport"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"();

CREATE TRIGGER "trgWorkReport_ProjectEntityAccessPolicy_del"
AFTER DELETE ON __mj_BizAppsTasks."WorkReport"
REFERENCING OLD TABLE AS old_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"();

DO $mj_rls_priv$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        GRANT USAGE ON SCHEMA __mj_BizAppsTasks TO "mj_rls_bypass";
        GRANT SELECT ON __mj_BizAppsTasks."WorkReport" TO "mj_rls_bypass";
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgWorkReport_ProjectEntityAccessPolicy_func"() OWNER TO "mj_rls_bypass";
        END IF;
    END IF;
END $mj_rls_priv$;

-- -----------------------------------------------------------------------------
-- 3b. Private-Visibility Cascade Synchronization Triggers (Defense-in-Depth)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgTask_SyncPrivateAssignmentGrants_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
BEGIN
    UPDATE __mj."RecordAccessGrant" AS rag
       SET "InheritUpHierarchy" = CASE
               WHEN n."Visibility" = 'Private' THEN FALSE
               WHEN rag."PrincipalType" = 'Role' THEN FALSE
               ELSE TRUE
           END,
           "MaxVisibilityTier" = CASE
               WHEN n."Visibility" = 'Private' THEN 0::smallint
               ELSE 1::smallint
           END
      FROM new_tbl AS n
     INNER JOIN old_tbl AS o ON o."ID" = n."ID"
     WHERE rag."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid
       AND rag."SourceEntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid
       AND rag."RecordUUID" = n."ID"
       AND n."Visibility" IS DISTINCT FROM o."Visibility";
    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trgTask_SyncPrivateAssignmentGrants_upd" ON __mj_BizAppsTasks."Task";
CREATE TRIGGER "trgTask_SyncPrivateAssignmentGrants_upd"
AFTER UPDATE ON __mj_BizAppsTasks."Task"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTask_SyncPrivateAssignmentGrants_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_SyncPrivateVisibility_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
BEGIN
    UPDATE __mj."RecordAccessGrant" AS rag
       SET "InheritUpHierarchy" = FALSE,
           "MaxVisibilityTier" = 0::smallint
      FROM new_tbl AS n
     INNER JOIN __mj_BizAppsTasks."Task" AS t ON t."ID" = n."TaskID"
     WHERE rag."EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid
       AND rag."SourceEntityID" = 'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid
       AND rag."SourceRecordKey" = lower(n."ID"::text)
       AND t."Visibility" = 'Private'
       AND (rag."InheritUpHierarchy" IS DISTINCT FROM FALSE OR rag."MaxVisibilityTier" IS DISTINCT FROM 0::smallint);
    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trgTaskAssignment_SyncPrivateVisibility_ins" ON __mj_BizAppsTasks."TaskAssignment";
DROP TRIGGER IF EXISTS "trgTaskAssignment_SyncPrivateVisibility_upd" ON __mj_BizAppsTasks."TaskAssignment";
CREATE TRIGGER "trgTaskAssignment_SyncPrivateVisibility_ins"
AFTER INSERT ON __mj_BizAppsTasks."TaskAssignment"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_SyncPrivateVisibility_func"();
CREATE TRIGGER "trgTaskAssignment_SyncPrivateVisibility_upd"
AFTER UPDATE ON __mj_BizAppsTasks."TaskAssignment"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgTaskAssignment_SyncPrivateVisibility_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeeting_SyncPrivateAttendeeGrants_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
BEGIN
    UPDATE __mj."RecordAccessGrant" AS rag
       SET "InheritUpHierarchy" = CASE WHEN n."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
           "MaxVisibilityTier" = CASE WHEN n."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END
      FROM new_tbl AS n
     INNER JOIN old_tbl AS o ON o."ID" = n."ID"
     WHERE rag."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid
       AND rag."SourceEntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid
       AND rag."RecordUUID" = n."ID"
       AND n."Visibility" IS DISTINCT FROM o."Visibility";
    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trgMeeting_SyncPrivateAttendeeGrants_upd" ON __mj_BizAppsTasks."Meeting";
CREATE TRIGGER "trgMeeting_SyncPrivateAttendeeGrants_upd"
AFTER UPDATE ON __mj_BizAppsTasks."Meeting"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeeting_SyncPrivateAttendeeGrants_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_SyncPrivateVisibility_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
BEGIN
    UPDATE __mj."RecordAccessGrant" AS rag
       SET "InheritUpHierarchy" = FALSE,
           "MaxVisibilityTier" = 0::smallint
      FROM new_tbl AS n
     INNER JOIN __mj_BizAppsTasks."Meeting" AS m ON m."ID" = n."MeetingID"
     WHERE rag."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid
       AND rag."SourceEntityID" = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid
       AND rag."SourceRecordKey" = lower(n."ID"::text)
       AND m."Visibility" = 'Private'
       AND (rag."InheritUpHierarchy" IS DISTINCT FROM FALSE OR rag."MaxVisibilityTier" IS DISTINCT FROM 0::smallint);
    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trgMeetingAttendee_SyncPrivateVisibility_ins" ON __mj_BizAppsTasks."MeetingAttendee";
DROP TRIGGER IF EXISTS "trgMeetingAttendee_SyncPrivateVisibility_upd" ON __mj_BizAppsTasks."MeetingAttendee";
CREATE TRIGGER "trgMeetingAttendee_SyncPrivateVisibility_ins"
AFTER INSERT ON __mj_BizAppsTasks."MeetingAttendee"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_SyncPrivateVisibility_func"();
CREATE TRIGGER "trgMeetingAttendee_SyncPrivateVisibility_upd"
AFTER UPDATE ON __mj_BizAppsTasks."MeetingAttendee"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_SyncPrivateVisibility_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeetingSeries_SyncPrivateAttendeeGrants_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
BEGIN
    UPDATE __mj."RecordAccessGrant" AS rag
       SET "InheritUpHierarchy" = CASE WHEN n."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
           "MaxVisibilityTier" = CASE WHEN n."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END
      FROM new_tbl AS n
     INNER JOIN old_tbl AS o ON o."ID" = n."ID"
     WHERE rag."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid
       AND rag."SourceEntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid
       AND rag."RecordUUID" = n."ID"
       AND n."Visibility" IS DISTINCT FROM o."Visibility";
    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trgMeetingSeries_SyncPrivateAttendeeGrants_upd" ON __mj_BizAppsTasks."MeetingSeries";
CREATE TRIGGER "trgMeetingSeries_SyncPrivateAttendeeGrants_upd"
AFTER UPDATE ON __mj_BizAppsTasks."MeetingSeries"
REFERENCING OLD TABLE AS old_tbl NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeries_SyncPrivateAttendeeGrants_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_SyncPrivateVisibility_func"()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, __mj, __mj_BizAppsTasks, pg_temp
AS $fn$
BEGIN
    UPDATE __mj."RecordAccessGrant" AS rag
       SET "InheritUpHierarchy" = FALSE,
           "MaxVisibilityTier" = 0::smallint
      FROM new_tbl AS n
     INNER JOIN __mj_BizAppsTasks."MeetingSeries" AS ms ON ms."ID" = n."SeriesID"
     WHERE rag."EntityID" = '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid
       AND rag."SourceEntityID" = 'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid
       AND rag."SourceRecordKey" = lower(n."ID"::text)
       AND ms."Visibility" = 'Private'
       AND (rag."InheritUpHierarchy" IS DISTINCT FROM FALSE OR rag."MaxVisibilityTier" IS DISTINCT FROM 0::smallint);
    RETURN NULL;
END;
$fn$;

DROP TRIGGER IF EXISTS "trgMeetingSeriesAttendee_SyncPrivateVisibility_ins" ON __mj_BizAppsTasks."MeetingSeriesAttendee";
DROP TRIGGER IF EXISTS "trgMeetingSeriesAttendee_SyncPrivateVisibility_upd" ON __mj_BizAppsTasks."MeetingSeriesAttendee";
CREATE TRIGGER "trgMeetingSeriesAttendee_SyncPrivateVisibility_ins"
AFTER INSERT ON __mj_BizAppsTasks."MeetingSeriesAttendee"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_SyncPrivateVisibility_func"();
CREATE TRIGGER "trgMeetingSeriesAttendee_SyncPrivateVisibility_upd"
AFTER UPDATE ON __mj_BizAppsTasks."MeetingSeriesAttendee"
REFERENCING NEW TABLE AS new_tbl
FOR EACH STATEMENT
EXECUTE FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_SyncPrivateVisibility_func"();

DO $mj_priv_cascade$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'mj_rls_bypass') THEN
        IF pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
            ALTER FUNCTION __mj_BizAppsTasks."trgTask_SyncPrivateAssignmentGrants_func"() OWNER TO mj_rls_bypass;
            ALTER FUNCTION __mj_BizAppsTasks."trgTaskAssignment_SyncPrivateVisibility_func"() OWNER TO mj_rls_bypass;
            ALTER FUNCTION __mj_BizAppsTasks."trgMeeting_SyncPrivateAttendeeGrants_func"() OWNER TO mj_rls_bypass;
            ALTER FUNCTION __mj_BizAppsTasks."trgMeetingAttendee_SyncPrivateVisibility_func"() OWNER TO mj_rls_bypass;
            ALTER FUNCTION __mj_BizAppsTasks."trgMeetingSeries_SyncPrivateAttendeeGrants_func"() OWNER TO mj_rls_bypass;
            ALTER FUNCTION __mj_BizAppsTasks."trgMeetingSeriesAttendee_SyncPrivateVisibility_func"() OWNER TO mj_rls_bypass;
        END IF;
    END IF;
END $mj_priv_cascade$;

-- -----------------------------------------------------------------------------
-- 4. Atomic Backfill-Before-Flip (Single Transaction Block)
-- -----------------------------------------------------------------------------
DO $backfill$
BEGIN
    -- 4a. Backfill Task Containment closure (honoring Visibility <> 'Private' cutoff)
    DELETE FROM __mj."RecordHierarchyClosure"
    WHERE "EntityID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid
      AND "InheritanceScope" = 'Containment';

    WITH RECURSIVE task_closure AS (
        SELECT
            t."ID" AS ancestor_uuid,
            t."ID" AS descendant_uuid,
            0 AS depth,
            ARRAY[t."ID"] AS visited
        FROM __mj_BizAppsTasks."Task" AS t
        UNION ALL
        SELECT
            c.ancestor_uuid,
            ch."ID" AS descendant_uuid,
            c.depth + 1 AS depth,
            c.visited || ch."ID"
        FROM task_closure AS c
        INNER JOIN __mj_BizAppsTasks."Task" AS ch
            ON ch."ParentID" = c.descendant_uuid
        WHERE ch."Visibility" <> 'Private'
          AND NOT (ch."ID" = ANY(c.visited))
          AND c.depth < 32
    )
    INSERT INTO __mj."RecordHierarchyClosure"
        ("EntityID", "AncestorUUID", "DescendantUUID", "AncestorKey", "DescendantKey", "Depth", "InheritanceScope")
    SELECT
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid,
        ancestor_uuid,
        descendant_uuid,
        lower(ancestor_uuid::text),
        lower(descendant_uuid::text),
        MIN(depth),
        'Containment'
    FROM task_closure
    GROUP BY ancestor_uuid, descendant_uuid;

    -- 4b. Backfill RecordAccessGrant across Tasks, Meetings, Meeting Series, and Work Reports
    DELETE FROM __mj."RecordAccessGrant"
    WHERE "SourceEntityID" IN (
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid,
        'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid,
        'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
        '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid,
        '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
        'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid,
        'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid
    );

    INSERT INTO __mj."RecordAccessGrant"
        ("EntityID", "RecordUUID", "RecordKey", "PrincipalType", "PrincipalID",
         "CanRead", "CanUpdate", "CanDelete", "CanShare",
         "MaxVisibilityTier", "InheritUpHierarchy", "PropagatesToLinked",
         "SourceKind", "SourceEntityID", "SourceRecordKey", "ExpiresAt")
    SELECT
        u."EntityID",
        u."RecordUUID",
        u."RecordKey",
        u."PrincipalType",
        u."PrincipalID",
        BOOL_OR(u."CanRead"),
        BOOL_OR(u."CanUpdate"),
        BOOL_OR(u."CanDelete"),
        BOOL_OR(u."CanShare"),
        CAST(MAX(u."MaxVisibilityTier") AS SMALLINT),
        BOOL_OR(u."InheritUpHierarchy"),
        BOOL_OR(u."PropagatesToLinked"),
        u."SourceKind",
        u."SourceEntityID",
        u."SourceRecordKey",
        NULL::timestamptz
    FROM (
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "EntityID",
            t."ID" AS "RecordUUID",
            lower(t."ID"::text)::varchar(350) AS "RecordKey",
            'Person'::varchar(50) AS "PrincipalType",
            t."CreatedByPersonID" AS "PrincipalID",
            TRUE AS "CanRead",
            TRUE AS "CanUpdate",
            TRUE AS "CanDelete",
            TRUE AS "CanShare",
            CASE WHEN t."Visibility" = 'Private' THEN 0::smallint ELSE 1::smallint END AS "MaxVisibilityTier",
            CASE WHEN t."Visibility" = 'Private' THEN FALSE ELSE TRUE END AS "InheritUpHierarchy",
            TRUE AS "PropagatesToLinked",
            'Owner'::varchar(30) AS "SourceKind",
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid AS "SourceEntityID",
            lower(t."ID"::text)::varchar(250) AS "SourceRecordKey"
        FROM __mj_BizAppsTasks."Task" AS t
        WHERE t."CreatedByPersonID" IS NOT NULL

        UNION ALL

        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid,
            t."ID",
            lower(t."ID"::text)::varchar(350),
            'Organization'::varchar(50),
            t."OrganizationID",
            TRUE,
            TRUE,
            FALSE,
            FALSE,
            1::smallint,
            TRUE,
            TRUE,
            'Organization'::varchar(30),
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid,
            lower(t."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."Task" AS t
        WHERE t."Visibility" = 'Organization'
          AND t."OrganizationID" IS NOT NULL

        UNION ALL

        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid,
            ta."TaskID",
            lower(ta."TaskID"::text)::varchar(350),
            CASE
                WHEN ta."AssigneeEntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F'::uuid THEN 'Person'
                WHEN ta."AssigneeEntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6'::uuid THEN 'User'
                ELSE 'Role'
            END::varchar(50),
            (CASE WHEN btrim(ta."AssigneeRecordID") ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN btrim(ta."AssigneeRecordID")::uuid ELSE NULL END),
            TRUE,
            TRUE,
            FALSE,
            FALSE,
            CASE WHEN t."Visibility" = 'Private' THEN 0::smallint ELSE 1::smallint END,
            CASE WHEN t."Visibility" = 'Private' OR ta."AssigneeEntityID" = 'DA238F34-2837-EF11-86D4-6045BDEE16E6'::uuid THEN FALSE ELSE TRUE END,
            TRUE,
            'Team'::varchar(30),
            'DF98E700-1992-442B-B93E-E47379F2CA52'::uuid,
            lower(ta."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."TaskAssignment" AS ta
        INNER JOIN __mj_BizAppsTasks."Task" AS t ON t."ID" = ta."TaskID"
        WHERE ta."AssigneeEntityID" IN ('7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F'::uuid, 'E1238F34-2837-EF11-86D4-6045BDEE16E6'::uuid, 'DA238F34-2837-EF11-86D4-6045BDEE16E6'::uuid)
          AND btrim(ta."AssigneeRecordID") ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'

        UNION ALL

        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
            m."ID",
            lower(m."ID"::text)::varchar(350),
            'Person'::varchar(50),
            m."OrganizerPersonID",
            TRUE,
            TRUE,
            TRUE,
            TRUE,
            CASE WHEN m."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN m."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Owner'::varchar(30),
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
            lower(m."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."Meeting" AS m
        WHERE m."OrganizerPersonID" IS NOT NULL

        UNION ALL

        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
            m."ID",
            lower(m."ID"::text)::varchar(350),
            'Person'::varchar(50),
            m."CreatedByPersonID",
            TRUE,
            TRUE,
            FALSE,
            FALSE,
            CASE WHEN m."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN m."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Owner'::varchar(30),
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
            lower(m."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."Meeting" AS m
        WHERE m."CreatedByPersonID" IS NOT NULL

        UNION ALL

        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
            ma."MeetingID",
            lower(ma."MeetingID"::text)::varchar(350),
            'Person'::varchar(50),
            ma."PersonID",
            TRUE,
            FALSE,
            FALSE,
            FALSE,
            CASE WHEN m."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN m."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Team'::varchar(30),
            '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid,
            lower(ma."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."MeetingAttendee" AS ma
        INNER JOIN __mj_BizAppsTasks."Meeting" AS m ON m."ID" = ma."MeetingID"
        WHERE ma."PersonID" IS NOT NULL

        UNION ALL

        SELECT
            'D8B37817-4EB1-414C-9273-5977AB80DB63'::uuid,
            ma."MeetingID",
            lower(ma."MeetingID"::text)::varchar(350),
            'User'::varchar(50),
            ma."UserID",
            TRUE,
            FALSE,
            FALSE,
            FALSE,
            CASE WHEN m."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN m."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Team'::varchar(30),
            '87EF481F-8E24-4863-B5DE-1E31B17E89F3'::uuid,
            lower(ma."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."MeetingAttendee" AS ma
        INNER JOIN __mj_BizAppsTasks."Meeting" AS m ON m."ID" = ma."MeetingID"
        WHERE ma."UserID" IS NOT NULL

        UNION ALL

        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
            ms."ID",
            lower(ms."ID"::text)::varchar(350),
            'Person'::varchar(50),
            ms."OrganizerPersonID",
            TRUE,
            TRUE,
            TRUE,
            TRUE,
            CASE WHEN ms."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN ms."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Owner'::varchar(30),
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
            lower(ms."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."MeetingSeries" AS ms
        WHERE ms."OrganizerPersonID" IS NOT NULL

        UNION ALL

        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
            ms."ID",
            lower(ms."ID"::text)::varchar(350),
            'Person'::varchar(50),
            ms."CreatedByPersonID",
            TRUE,
            TRUE,
            FALSE,
            FALSE,
            CASE WHEN ms."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN ms."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Owner'::varchar(30),
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
            lower(ms."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."MeetingSeries" AS ms
        WHERE ms."CreatedByPersonID" IS NOT NULL

        UNION ALL

        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
            msa."SeriesID",
            lower(msa."SeriesID"::text)::varchar(350),
            'Person'::varchar(50),
            msa."PersonID",
            TRUE,
            FALSE,
            FALSE,
            FALSE,
            CASE WHEN ms."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN ms."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Team'::varchar(30),
            'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid,
            lower(msa."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."MeetingSeriesAttendee" AS msa
        INNER JOIN __mj_BizAppsTasks."MeetingSeries" AS ms ON ms."ID" = msa."SeriesID"
        WHERE msa."PersonID" IS NOT NULL

        UNION ALL

        SELECT
            '02B53C81-832E-428A-8CE8-493189EE4B28'::uuid,
            msa."SeriesID",
            lower(msa."SeriesID"::text)::varchar(350),
            'User'::varchar(50),
            msa."UserID",
            TRUE,
            FALSE,
            FALSE,
            FALSE,
            CASE WHEN ms."Visibility" = 'Private' THEN 0::smallint ELSE 2::smallint END,
            CASE WHEN ms."Visibility" = 'Private' THEN FALSE ELSE TRUE END,
            TRUE,
            'Team'::varchar(30),
            'E4283E35-10E3-41AC-AA30-D28890A55D62'::uuid,
            lower(msa."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."MeetingSeriesAttendee" AS msa
        INNER JOIN __mj_BizAppsTasks."MeetingSeries" AS ms ON ms."ID" = msa."SeriesID"
        WHERE msa."UserID" IS NOT NULL

        UNION ALL

        SELECT
            'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid,
            wr."ID",
            lower(wr."ID"::text)::varchar(350),
            'Person'::varchar(50),
            wr."PersonID",
            TRUE,
            TRUE,
            FALSE,
            FALSE,
            0::smallint,
            TRUE,
            FALSE,
            'Owner'::varchar(30),
            'A9038030-2DBD-48E1-9075-03ED5373B85A'::uuid,
            lower(wr."ID"::text)::varchar(250)
        FROM __mj_BizAppsTasks."WorkReport" AS wr
        WHERE wr."PersonID" IS NOT NULL
    ) AS u
    GROUP BY u."EntityID", u."RecordUUID", u."RecordKey", u."PrincipalType", u."PrincipalID", u."SourceKind", u."SourceEntityID", u."SourceRecordKey";

    -- 4c. Atomic Model Flip (strictly AFTER backfill completes in the same transaction)
    UPDATE __mj."Entity"
       SET "HasContainmentClosure" = TRUE
     WHERE "ID" = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'::uuid;

    UPDATE __mj."Entity"
       SET "RecordAccessModel" = 'RecordGrant'
     WHERE "Name" IN (
        'MJ_BizApps_Tasks: Tasks',
        'MJ_BizApps_Tasks: Task Assignments',
        'MJ_BizApps_Tasks: Task Comments',
        'MJ_BizApps_Tasks: Task Check Ins',
        'MJ_BizApps_Tasks: Task Links',
        'MJ_BizApps_Tasks: Task Activities',
        'MJ_BizApps_Tasks: Task Decisions',
        'MJ_BizApps_Tasks: Task Dependencies',
        'MJ_BizApps_Tasks: Task Tag Links',
        'MJ_BizApps_Tasks: Task Risk Assessments',
        'MJ_BizApps_Tasks: Task Agent Runs',
        'MJ_BizApps_Tasks: Task Notification Logs',
        'MJ_BizApps_Tasks: Task Time Entries',
        'MJ_BizApps_Tasks: Task Timers',
        'MJ_BizApps_Tasks: Meetings',
        'MJ_BizApps_Tasks: Meeting Series',
        'MJ_BizApps_Tasks: Meeting Attendees',
        'MJ_BizApps_Tasks: Meeting Series Attendees',
        'MJ_BizApps_Tasks: Meeting Agenda Items',
        'MJ_BizApps_Tasks: Meeting Notes',
        'MJ_BizApps_Tasks: Meeting Decisions',
        'MJ_BizApps_Tasks: Meeting Links',
        'MJ_BizApps_Tasks: Meeting Transcripts',
        'MJ_BizApps_Tasks: Work Reports',
        'MJ_BizApps_Tasks: Work Report Items'
     );
END $backfill$;

