-- @mj-pg-provenance: split-bake v1 source=V202612031600__v1.17.x__ChiefOfStaff_Meetings_Transcripts_Decisions.sql source-sha256=b141ed5558185fa1326d065ac7a4ac55b2efe15fa7c0a983beae74571e282bbe mode=needs-hand-rebaked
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
DECLARE
    v_files_entity_id UUID;
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_attribute
        WHERE attrelid = to_regclass('__mj_BizAppsTasks."Meeting"')
          AND attname = 'TranscriptFileID'
          AND NOT attisdropped
    ) THEN
        SELECT "ID" INTO v_files_entity_id
        FROM ${mjSchema}."Entity"
        WHERE "Name" = 'MJ: Files'
        LIMIT 1;

        IF v_files_entity_id IS NOT NULL THEN
            INSERT INTO __mj_BizAppsTasks."MeetingLink" ("MeetingID", "EntityID", "RecordID", "Description")
            SELECT
                m."ID",
                v_files_entity_id,
                m."TranscriptFileID"::TEXT,
                'Migrated legacy transcript file attachment'
            FROM __mj_BizAppsTasks."Meeting" AS m
            WHERE m."TranscriptFileID" IS NOT NULL
              AND NOT EXISTS (
                  SELECT 1
                  FROM __mj_BizAppsTasks."MeetingLink" AS ml
                  WHERE ml."MeetingID" = m."ID"
                    AND ml."EntityID" = v_files_entity_id
                    AND ml."RecordID" = m."TranscriptFileID"::TEXT
              );
        END IF;
    END IF;
END $$;

ALTER TABLE __mj_BizAppsTasks."Meeting" DROP CONSTRAINT IF EXISTS "FK_Meeting_TranscriptFile";

DROP INDEX IF EXISTS __mj_BizAppsTasks."IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID";

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetings";

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 WHERE NOT EXISTS (SELECT 1 FROM pg_attribute WHERE attrelid = to_regclass('__mj_BizAppsTasks."Meeting"') AND attname = 'TranscriptFileID' AND NOT attisdropped)
    ) THEN
        ALTER TABLE __mj_BizAppsTasks."Meeting"
        DROP COLUMN "TranscriptFileID";
    END IF;
END $$;

ALTER TABLE __mj_BizAppsTasks."Meeting"
 ADD COLUMN IF NOT EXISTS "TranscriptFetchStatus" VARCHAR(20) NOT NULL
            CONSTRAINT "DF_Meeting_TranscriptFetchStatus" DEFAULT 'Not Started',
 ADD COLUMN IF NOT EXISTS "TranscriptFetchAttempts" INTEGER NOT NULL
            CONSTRAINT "DF_Meeting_TranscriptFetchAttempts" DEFAULT 0,
 ADD COLUMN IF NOT EXISTS "TranscriptNextRetryAt" TIMESTAMPTZ NULL,
 ADD COLUMN IF NOT EXISTS "TranscriptLastAttemptAt" TIMESTAMPTZ NULL,
 ADD COLUMN IF NOT EXISTS "TranscriptLastError" TEXT NULL,
 ADD COLUMN IF NOT EXISTS "NotetakerSessionID" UUID NULL;

CREATE INDEX IF NOT EXISTS "IDX_Meeting_TranscriptRetry"
    ON __mj_BizAppsTasks."Meeting" ("TranscriptFetchStatus", "TranscriptNextRetryAt")
    WHERE "TranscriptNextRetryAt" IS NOT NULL;

---------------------------------------------------------------------------
-- 2. MeetingNote: Per-attendee Private/Shared scope, TranscriptID FK, publish provenance
---------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsTasks."MeetingNote"
 ADD COLUMN IF NOT EXISTS "Scope" VARCHAR(20) NOT NULL
            CONSTRAINT "DF_MeetingNote_Scope" DEFAULT 'Private',
 ADD COLUMN IF NOT EXISTS "OwnerUserID" UUID NULL,
 ADD COLUMN IF NOT EXISTS "TranscriptID" UUID NULL,
 ADD COLUMN IF NOT EXISTS "PublishedAt" TIMESTAMPTZ NULL,
 ADD COLUMN IF NOT EXISTS "PublishedByUserID" UUID NULL;

UPDATE __mj_BizAppsTasks."MeetingNote"
SET "Scope" = 'Shared'
WHERE "OwnerUserID" IS NULL;

---------------------------------------------------------------------------
-- 3. MeetingDecision: First-class structured decision records with core TranscriptSegmentID FK
---------------------------------------------------------------------------
CREATE TABLE __mj_BizAppsTasks."MeetingDecision" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "MeetingID" UUID NOT NULL,
 "MeetingNoteID" UUID NULL,
 "AgendaItemID" UUID NULL,
 "TranscriptSegmentID" UUID NULL,
 "Title" VARCHAR(255) NOT NULL,
 "DecisionText" TEXT NOT NULL,
 "Rationale" TEXT NULL,
 "OwnerPersonID" UUID NULL,
 "OwnerUserID" UUID NULL,
 "Scope" VARCHAR(20) NOT NULL DEFAULT 'Private',
 "Status" VARCHAR(20) NOT NULL DEFAULT 'Confirmed',
 "DecidedAt" TIMESTAMPTZ NULL,
 "PassageRef" VARCHAR(500) NULL,
 CONSTRAINT "PK_MeetingDecision" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_MeetingDecision_Meeting" FOREIGN KEY ("MeetingID") REFERENCES __mj_BizAppsTasks."Meeting"("ID"),
 CONSTRAINT "FK_MeetingDecision_MeetingNote" FOREIGN KEY ("MeetingNoteID") REFERENCES __mj_BizAppsTasks."MeetingNote"("ID"),
 CONSTRAINT "FK_MeetingDecision_AgendaItem" FOREIGN KEY ("AgendaItemID") REFERENCES __mj_BizAppsTasks."MeetingAgendaItem"("ID"),
 CONSTRAINT "FK_MeetingDecision_TranscriptSegment" FOREIGN KEY ("TranscriptSegmentID") REFERENCES ${mjSchema}."TranscriptSegment"("ID"),
 CONSTRAINT "FK_MeetingDecision_OwnerPerson" FOREIGN KEY ("OwnerPersonID") REFERENCES __mj_BizAppsCommon."Person"("ID"),
 CONSTRAINT "FK_MeetingDecision_OwnerUser" FOREIGN KEY ("OwnerUserID") REFERENCES ${mjSchema}."User"("ID"),
 CONSTRAINT "CK_MeetingDecision_Scope" CHECK ("Scope" IN ('Private', 'Shared')),
 CONSTRAINT "CK_MeetingDecision_Status" CHECK ("Status" IN ('Proposed', 'Confirmed', 'Superseded', 'Revoked'))
);

CREATE INDEX IF NOT EXISTS "IDX_MeetingDecision_MeetingID_Scope"
    ON __mj_BizAppsTasks."MeetingDecision" ("MeetingID", "Scope");

---------------------------------------------------------------------------
-- 4. MeetingTranscript: Slim join table pointing upward to MJ Core Transcript & NotetakerSession
---------------------------------------------------------------------------
CREATE TABLE __mj_BizAppsTasks."MeetingTranscript" (
 "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
 "MeetingID" UUID NOT NULL,
 "TranscriptID" UUID NOT NULL,
 "NotetakerSessionID" UUID NULL,
 "IsPrimary" BOOLEAN NOT NULL DEFAULT FALSE,
 "LinkedByUserID" UUID NULL,
 "LinkedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CONSTRAINT "PK_MeetingTranscript" PRIMARY KEY ("ID"),
 CONSTRAINT "FK_MeetingTranscript_Meeting" FOREIGN KEY ("MeetingID") REFERENCES __mj_BizAppsTasks."Meeting"("ID"),
 CONSTRAINT "FK_MeetingTranscript_Transcript" FOREIGN KEY ("TranscriptID") REFERENCES ${mjSchema}."Transcript"("ID"),
 CONSTRAINT "FK_MeetingTranscript_NotetakerSession" FOREIGN KEY ("NotetakerSessionID") REFERENCES ${mjSchema}."NotetakerSession"("ID"),
 CONSTRAINT "FK_MeetingTranscript_LinkedByUser" FOREIGN KEY ("LinkedByUserID") REFERENCES ${mjSchema}."User"("ID"),
 CONSTRAINT "UQ_MeetingTranscript_Meeting_Transcript" UNIQUE ("MeetingID", "TranscriptID")
);

CREATE UNIQUE INDEX IF NOT EXISTS "UQ_MeetingTranscript_Meeting_Primary"
    ON __mj_BizAppsTasks."MeetingTranscript" ("MeetingID")
    WHERE "IsPrimary" = TRUE;

ALTER TABLE __mj_BizAppsTasks."MeetingDecision"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsTasks.MeetingDecision */
ALTER TABLE __mj_BizAppsTasks."MeetingDecision"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsTasks.MeetingTranscript */
ALTER TABLE __mj_BizAppsTasks."MeetingTranscript"
 ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsTasks.MeetingTranscript */
ALTER TABLE __mj_BizAppsTasks."MeetingTranscript"
 ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NULL;

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingID" ON __mj_BizAppsTasks."MeetingDecision" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID" ON __mj_BizAppsTasks."MeetingDecision" ("MeetingNoteID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID" ON __mj_BizAppsTasks."MeetingDecision" ("AgendaItemID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID" ON __mj_BizAppsTasks."MeetingDecision" ("TranscriptSegmentID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID" ON __mj_BizAppsTasks."MeetingDecision" ("OwnerPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID" ON __mj_BizAppsTasks."MeetingDecision" ("OwnerUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID" ON __mj_BizAppsTasks."MeetingNote" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID" ON __mj_BizAppsTasks."MeetingNote" ("AgendaItemID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID" ON __mj_BizAppsTasks."MeetingNote" ("AuthorPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID" ON __mj_BizAppsTasks."MeetingNote" ("AIPromptRunID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID" ON __mj_BizAppsTasks."MeetingNote" ("ArtifactID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID" ON __mj_BizAppsTasks."MeetingNote" ("OwnerUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID" ON __mj_BizAppsTasks."MeetingNote" ("TranscriptID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID" ON __mj_BizAppsTasks."MeetingNote" ("PublishedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingTranscript_MeetingID" ON __mj_BizAppsTasks."MeetingTranscript" ("MeetingID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID" ON __mj_BizAppsTasks."MeetingTranscript" ("TranscriptID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID" ON __mj_BizAppsTasks."MeetingTranscript" ("NotetakerSessionID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID" ON __mj_BizAppsTasks."MeetingTranscript" ("LinkedByUserID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_TypeID" ON __mj_BizAppsTasks."Meeting" ("TypeID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_SeriesID" ON __mj_BizAppsTasks."Meeting" ("SeriesID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID" ON __mj_BizAppsTasks."Meeting" ("VideoProviderID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID" ON __mj_BizAppsTasks."Meeting" ("OrganizerPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID" ON __mj_BizAppsTasks."Meeting" ("CreatedByPersonID");

CREATE INDEX IF NOT EXISTS "IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID" ON __mj_BizAppsTasks."Meeting" ("NotetakerSessionID");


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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingDecisions" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingDecisions';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingDecisions"
AS SELECT
    m.*,
    "mjBizAppsTasksMeeting_MeetingID"."Name" AS "Meeting",
    "mjBizAppsTasksMeetingAgendaItem_AgendaItemID"."Name" AS "AgendaItem",
    "MJTranscriptSegment_TranscriptSegmentID"."SpeakerLabel" AS "TranscriptSegment",
    "mjBizAppsCommonPerson_OwnerPersonID"."DisplayName" AS "OwnerPerson",
    "MJUser_OwnerUserID"."Name" AS "OwnerUser"
FROM
    __mj_BizAppsTasks."MeetingDecision" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_MeetingID"
  ON
    m."MeetingID" = "mjBizAppsTasksMeeting_MeetingID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsTasks."MeetingAgendaItem" AS "mjBizAppsTasksMeetingAgendaItem_AgendaItemID"
  ON
    m."AgendaItemID" = "mjBizAppsTasksMeetingAgendaItem_AgendaItemID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."TranscriptSegment" AS "MJTranscriptSegment_TranscriptSegmentID"
  ON
    m."TranscriptSegmentID" = "MJTranscriptSegment_TranscriptSegmentID"."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Person" AS "mjBizAppsCommonPerson_OwnerPersonID"
  ON
    m."OwnerPersonID" = "mjBizAppsCommonPerson_OwnerPersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_OwnerUserID"
  ON
    m."OwnerUserID" = "MJUser_OwnerUserID"."ID"$vsql$;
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

DROP VIEW IF EXISTS __mj_BizAppsTasks."vwMeetingTranscripts" CASCADE;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_BizAppsTasks';
  v_target_name CONSTANT TEXT := 'vwMeetingTranscripts';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsTasks."vwMeetingTranscripts"
AS SELECT
    m.*,
    "mjBizAppsTasksMeeting_MeetingID"."Name" AS "Meeting",
    "MJTranscript_TranscriptID"."Title" AS "Transcript",
    "MJNotetakerSession_NotetakerSessionID"."Title" AS "NotetakerSession",
    "MJUser_LinkedByUserID"."Name" AS "LinkedByUser"
FROM
    __mj_BizAppsTasks."MeetingTranscript" AS m
LEFT OUTER JOIN
    __mj_BizAppsTasks."Meeting" AS "mjBizAppsTasksMeeting_MeetingID"
  ON
    m."MeetingID" = "mjBizAppsTasksMeeting_MeetingID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."Transcript" AS "MJTranscript_TranscriptID"
  ON
    m."TranscriptID" = "MJTranscript_TranscriptID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."NotetakerSession" AS "MJNotetakerSession_NotetakerSessionID"
  ON
    m."NotetakerSessionID" = "MJNotetakerSession_NotetakerSessionID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."User" AS "MJUser_LinkedByUserID"
  ON
    m."LinkedByUserID" = "MJUser_LinkedByUserID"."ID"$vsql$;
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
    "mjBizAppsTasksVideoProvider_VideoProviderID"."Name" AS "VideoProvider",
    "mjBizAppsCommonPerson_OrganizerPersonID"."DisplayName" AS "OrganizerPerson",
    "mjBizAppsCommonPerson_CreatedByPersonID"."DisplayName" AS "CreatedByPerson",
    "MJNotetakerSession_NotetakerSessionID"."Title" AS "NotetakerSession"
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
    __mj_BizAppsTasks."VideoProvider" AS "mjBizAppsTasksVideoProvider_VideoProviderID"
  ON
    m."VideoProviderID" = "mjBizAppsTasksVideoProvider_VideoProviderID"."ID"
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
    m."NotetakerSessionID" = "MJNotetakerSession_NotetakerSessionID"."ID"$vsql$;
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingDecisions" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingDecision"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingDecision"
    SET
        "MeetingID" = COALESCE(p_MeetingID, "MeetingID"),
        "MeetingNoteID" = CASE WHEN p_MeetingNoteID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingNoteID, "MeetingNoteID") END,
        "AgendaItemID" = CASE WHEN p_AgendaItemID_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaItemID, "AgendaItemID") END,
        "TranscriptSegmentID" = CASE WHEN p_TranscriptSegmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_TranscriptSegmentID, "TranscriptSegmentID") END,
        "Title" = COALESCE(p_Title, "Title"),
        "DecisionText" = COALESCE(p_DecisionText, "DecisionText"),
        "Rationale" = CASE WHEN p_Rationale_Clear = TRUE THEN NULL ELSE COALESCE(p_Rationale, "Rationale") END,
        "OwnerPersonID" = CASE WHEN p_OwnerPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerPersonID, "OwnerPersonID") END,
        "OwnerUserID" = CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, "OwnerUserID") END,
        "Scope" = COALESCE(p_Scope, "Scope"),
        "Status" = COALESCE(p_Status, "Status"),
        "DecidedAt" = CASE WHEN p_DecidedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DecidedAt, "DecidedAt") END,
        "PassageRef" = CASE WHEN p_PassageRef_Clear = TRUE THEN NULL ELSE COALESCE(p_PassageRef, "PassageRef") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingDecisions" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingDecisions" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingDecision'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingDecision"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingDecision"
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
            );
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
            );
    END IF;
    -- return the new record from the base view, which might have some calculated fields
    RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTranscripts" WHERE "ID" = p_ID;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateMeetingTranscript'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spUpdateMeetingTranscript"(
    IN p_ID UUID,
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
    _v_row_count INTEGER;
BEGIN
UPDATE
        __mj_BizAppsTasks."MeetingTranscript"
    SET
        "MeetingID" = COALESCE(p_MeetingID, "MeetingID"),
        "TranscriptID" = COALESCE(p_TranscriptID, "TranscriptID"),
        "NotetakerSessionID" = CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, "NotetakerSessionID") END,
        "IsPrimary" = COALESCE(p_IsPrimary, "IsPrimary"),
        "LinkedByUserID" = CASE WHEN p_LinkedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_LinkedByUserID, "LinkedByUserID") END,
        "LinkedAt" = COALESCE(p_LinkedAt, "LinkedAt"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;

    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTranscripts" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsTasks."vwMeetingTranscripts" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteMeetingTranscript'
             AND pronamespace = '__mj_BizAppsTasks'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."spDeleteMeetingTranscript"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
DELETE FROM
        __mj_BizAppsTasks."MeetingTranscript"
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
    IN p_VideoProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_VideoProviderID UUID DEFAULT NULL,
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
    IN p_NotetakerSessionID UUID DEFAULT NULL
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
                "VideoProviderID",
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
                "NotetakerSessionID"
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
                CASE WHEN p_VideoProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoProviderID, NULL) END,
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
                CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, NULL) END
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
                "VideoProviderID",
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
                "NotetakerSessionID"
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
                CASE WHEN p_VideoProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoProviderID, NULL) END,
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
                CASE WHEN p_NotetakerSessionID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotetakerSessionID, NULL) END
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
    IN p_VideoProviderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_VideoProviderID UUID DEFAULT NULL,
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
    IN p_NotetakerSessionID UUID DEFAULT NULL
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
        "VideoProviderID" = CASE WHEN p_VideoProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_VideoProviderID, "VideoProviderID") END,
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


-- ===================== Triggers =====================

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingDecision_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingDecision" ON __mj_BizAppsTasks."MeetingDecision";
CREATE TRIGGER "trgUpdateMeetingDecision"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingDecision"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingDecision_func"();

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

CREATE OR REPLACE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingTranscript_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateMeetingTranscript" ON __mj_BizAppsTasks."MeetingTranscript";
CREATE TRIGGER "trgUpdateMeetingTranscript"
    BEFORE UPDATE ON __mj_BizAppsTasks."MeetingTranscript"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsTasks."trgUpdateMeetingTranscript_func"();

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


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

-- Remove dropped-column MJ metadata rows explicitly (replay-safe; never uses spDeleteUnneededEntityFields)
DELETE FROM ${mjSchema}."EntityRelationship"
WHERE "EntityID" = '29248F34-2837-EF11-86D4-6045BDEE16E6'
  AND "RelatedEntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
  AND "RelatedEntityJoinField" = 'TranscriptFileID';

DELETE FROM ${mjSchema}."EntityFieldValue"
WHERE "EntityFieldID" IN (
    SELECT "ID"
    FROM ${mjSchema}."EntityField"
    WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
      AND "Name" IN ('TranscriptFileID', 'TranscriptFile')
);

DELETE FROM ${mjSchema}."EntityField"
WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
  AND "Name" IN ('TranscriptFileID', 'TranscriptFile');

INSERT INTO ${mjSchema}."Entity" (
         "ID",
         "Name",
         "DisplayName",
         "Description",
         "NameSuffix",
         "BaseTable",
         "BaseView",
         "SchemaName",
         "IncludeInAPI",
         "AllowUserSearchAPI",
         "AllowCaching",
         "TrackRecordChanges",
         "AuditRecordAccess",
         "AuditViewRuns",
         "AllowAllRowsAPI",
         "AllowCreateAPI",
         "AllowUpdateAPI",
         "AllowDeleteAPI",
         "UserViewMaxRows"
         , "__mj_CreatedAt"
         , "__mj_UpdatedAt"
      )
      VALUES (
         'b49c49c7-b461-4a3a-9a61-bc3fa4c27e97',
         'MJ_BizApps_Tasks: Meeting Decisions',
         'Meeting Decisions',
         'A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and reference-only citation to MJ: Transcript Segments.',
         NULL,
         'MeetingDecision',
         'vwMeetingDecisions',
         '__mj_BizAppsTasks',
         TRUE,
         TRUE,
         FALSE,
         TRUE,
         FALSE,
         FALSE,
         FALSE,
         TRUE,
         TRUE,
         TRUE,
         1000
         , NOW()
         , NOW()
      );

/* SQL generated to add entity MJ_BizApps_Tasks: Meeting Decisions to application ID: '22541055-8ED4-4850-8ACD-E5EE1887B15B' */

INSERT INTO ${mjSchema}."ApplicationEntity"
                                    ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                    ('22541055-8ED4-4850-8ACD-E5EE1887B15B', 'b49c49c7-b461-4a3a-9a61-bc3fa4c27e97', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM ${mjSchema}."ApplicationEntity" WHERE "ApplicationID" = '22541055-8ED4-4850-8ACD-E5EE1887B15B'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role UI */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS UUID), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, FALSE, FALSE, FALSE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS UUID) AND "RoleID" = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role Developer */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS UUID), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS UUID) AND "RoleID" = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role Integration */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS UUID), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS UUID) AND "RoleID" = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to create new entity MJ_BizApps_Tasks: Meeting Transcripts */

INSERT INTO ${mjSchema}."Entity" (
         "ID",
         "Name",
         "DisplayName",
         "Description",
         "NameSuffix",
         "BaseTable",
         "BaseView",
         "SchemaName",
         "IncludeInAPI",
         "AllowUserSearchAPI",
         "AllowCaching",
         "TrackRecordChanges",
         "AuditRecordAccess",
         "AuditViewRuns",
         "AllowAllRowsAPI",
         "AllowCreateAPI",
         "AllowUpdateAPI",
         "AllowDeleteAPI",
         "UserViewMaxRows"
         , "__mj_CreatedAt"
         , "__mj_UpdatedAt"
      )
      VALUES (
         '817a9533-1ef9-4120-8d07-cb18c792934f',
         'MJ_BizApps_Tasks: Meeting Transcripts',
         'Meeting Transcripts',
         'Slim join table linking a BizApps Tasks Meeting to a normalized MJ: Transcripts record (and optional MJ: Notetaker Sessions capture). Transcript text, segments, language, and Native DB RLS live strictly in MJ Core.',
         NULL,
         'MeetingTranscript',
         'vwMeetingTranscripts',
         '__mj_BizAppsTasks',
         TRUE,
         TRUE,
         FALSE,
         TRUE,
         FALSE,
         FALSE,
         FALSE,
         TRUE,
         TRUE,
         TRUE,
         1000
         , NOW()
         , NOW()
      );

/* SQL generated to add entity MJ_BizApps_Tasks: Meeting Transcripts to application ID: '22541055-8ED4-4850-8ACD-E5EE1887B15B' */

INSERT INTO ${mjSchema}."ApplicationEntity"
                                    ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES
                                    ('22541055-8ED4-4850-8ACD-E5EE1887B15B', '817a9533-1ef9-4120-8d07-cb18c792934f', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM ${mjSchema}."ApplicationEntity" WHERE "ApplicationID" = '22541055-8ED4-4850-8ACD-E5EE1887B15B'), NOW(), NOW());

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role UI */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS UUID), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, FALSE, FALSE, FALSE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS UUID) AND "RoleID" = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role Developer */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS UUID), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS UUID) AND "RoleID" = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role Integration */

INSERT INTO ${mjSchema}."EntityPermission"
                ("EntityID", "RoleID", "Type", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt")
              SELECT CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS UUID), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID), 'Allow', TRUE, TRUE, TRUE, TRUE, NOW(), NOW()
              WHERE NOT EXISTS (
                SELECT 1 FROM ${mjSchema}."EntityPermission"
                WHERE "EntityID" = CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS UUID) AND "RoleID" = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS UUID) AND "Type" = 'Allow'
              );

/* SQL text to update existing entities from schema */

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsTasks.MeetingDecision */
UPDATE __mj_BizAppsTasks."MeetingDecision" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsTasks.MeetingDecision */
ALTER TABLE __mj_BizAppsTasks."MeetingDecision" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsTasks."MeetingDecision"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsTasks.MeetingDecision */
UPDATE __mj_BizAppsTasks."MeetingDecision" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsTasks.MeetingDecision */
ALTER TABLE __mj_BizAppsTasks."MeetingDecision" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsTasks."MeetingDecision"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsTasks.MeetingTranscript */
UPDATE __mj_BizAppsTasks."MeetingTranscript" SET "__mj_CreatedAt" = NOW() WHERE "__mj_CreatedAt" IS NULL;

/* SQL text to add special date field __mj_CreatedAt to entity __mj_BizAppsTasks.MeetingTranscript */
ALTER TABLE __mj_BizAppsTasks."MeetingTranscript" ALTER COLUMN "__mj_CreatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsTasks."MeetingTranscript"
  ALTER COLUMN "__mj_CreatedAt" SET DEFAULT NOW();

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsTasks.MeetingTranscript */
UPDATE __mj_BizAppsTasks."MeetingTranscript" SET "__mj_UpdatedAt" = NOW() WHERE "__mj_UpdatedAt" IS NULL;

/* SQL text to add special date field __mj_UpdatedAt to entity __mj_BizAppsTasks.MeetingTranscript */
ALTER TABLE __mj_BizAppsTasks."MeetingTranscript" ALTER COLUMN "__mj_UpdatedAt" SET NOT NULL;

ALTER TABLE __mj_BizAppsTasks."MeetingTranscript"
  ALTER COLUMN "__mj_UpdatedAt" SET DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '377a866a-5358-4e8b-834f-a4c2249c03e2' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'Scope')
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
        '377a866a-5358-4e8b-834f-a4c2249c03e2',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'Scope',
        'Scope',
        'Visibility scope of this meeting note: Private (default, owned by an individual attendee) or Shared (published for all meeting attendees).',
        'nvarchar',
        40,
        0,
        0,
        FALSE,
        'Private',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '4109a887-f0ef-4bae-8e48-5911c38dd8df' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'OwnerUserID')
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
        '4109a887-f0ef-4bae-8e48-5911c38dd8df',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'OwnerUserID',
        'Owner User ID',
        'MJ: Users ID of the attendee who owns this private meeting note (or drafted it prior to publication).',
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
        'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '823cec06-6ad1-4b32-a008-a7978d77c559' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'TranscriptID')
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
        '823cec06-6ad1-4b32-a008-a7978d77c559',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'TranscriptID',
        'Transcript ID',
        'Optional foreign key to the MJ: Transcripts record from which this meeting note was drafted.',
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
        '639299CB-831A-4673-8F6E-7366F6986ACD',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '78fa399a-7216-48f4-b553-d6b684831af9' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'PublishedAt')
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
        '78fa399a-7216-48f4-b553-d6b684831af9',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'PublishedAt',
        'Published At',
        'UTC timestamp when this meeting note was published to shared scope for meeting attendees.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'be8e6a50-a9f1-4e30-8612-bc4b132e2ebf' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'PublishedByUserID')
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
        'be8e6a50-a9f1-4e30-8612-bc4b132e2ebf',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'PublishedByUserID',
        'Published By User ID',
        'MJ: Users ID of the organizer or administrator who published this meeting note to shared scope.',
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
        'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '62db74df-844b-4d45-91cb-88aa14cfa2f6' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'TranscriptFetchStatus')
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
        '62db74df-844b-4d45-91cb-88aa14cfa2f6',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'TranscriptFetchStatus',
        'Transcript Fetch Status',
        'Code-level transcript acquisition status for this meeting: Not Started, Pending, Fetching, Completed, Exhausted, or Failed.',
        'nvarchar',
        40,
        0,
        0,
        FALSE,
        'Not Started',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '7d432e00-70e5-4331-85fa-204e18e0b316' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'TranscriptFetchAttempts')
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
        '7d432e00-70e5-4331-85fa-204e18e0b316',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'TranscriptFetchAttempts',
        'Transcript Fetch Attempts',
        'Number of automated transcript fetch attempts completed for this meeting. Must be non-negative.',
        'int',
        4,
        10,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd2db4f50-c61b-48e6-8494-e4e07d4ef7c9' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'TranscriptNextRetryAt')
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
        'd2db4f50-c61b-48e6-8494-e4e07d4ef7c9',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'TranscriptNextRetryAt',
        'Transcript Next Retry At',
        'Scheduled UTC timestamp for the next bounded transcript fetch retry when TranscriptFetchStatus is Pending.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a49814bc-b587-479c-9aa9-69433b1ca883' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'TranscriptLastAttemptAt')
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
        'a49814bc-b587-479c-9aa9-69433b1ca883',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'TranscriptLastAttemptAt',
        'Transcript Last Attempt At',
        'UTC timestamp of the most recent transcript fetch attempt.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '6b66c553-80f4-4606-aa4f-ed4ebf260eb1' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'TranscriptLastError')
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
        '6b66c553-80f4-4606-aa4f-ed4ebf260eb1',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'TranscriptLastError',
        'Transcript Last Error',
        'Diagnostic error message recorded when the most recent transcript fetch attempt failed.',
        'nvarchar',
        -1,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f14d4761-18dc-4ada-a44f-8528a865bc9b' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'NotetakerSessionID')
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
        'f14d4761-18dc-4ada-a44f-8528a865bc9b',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'NotetakerSessionID',
        'Notetaker Session ID',
        'Optional foreign key to the MJ: Notetaker Sessions record capturing audio and transcript for this meeting.',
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
        'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '3dd5bbe4-57c0-4e08-95f7-5997d2b386b3' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'ID')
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
        '3dd5bbe4-57c0-4e08-95f7-5997d2b386b3',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'ID',
        'ID',
        'Primary key.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        'gen_random_uuid()',
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '55d4ae1c-13b2-44d9-b495-d8a1997ba84e' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'MeetingID')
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
        '55d4ae1c-13b2-44d9-b495-d8a1997ba84e',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'MeetingID',
        'Meeting ID',
        'The meeting in which this decision was reached.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        'D8B37817-4EB1-414C-9273-5977AB80DB63',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'c4db054c-2498-494d-a373-680d5a45140e' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'MeetingNoteID')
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
        'c4db054c-2498-494d-a373-680d5a45140e',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'MeetingNoteID',
        'Meeting Note ID',
        'Optional link to the meeting note from which this decision was extracted or published.',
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
        '02892041-B070-475D-9486-5570486DDBEC',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b0e025a9-e39b-4840-96d4-83581d9b7dba' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'AgendaItemID')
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
        'b0e025a9-e39b-4840-96d4-83581d9b7dba',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'AgendaItemID',
        'Agenda Item ID',
        'Optional link to the specific agenda item this decision resolved.',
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
        '9C171F1D-86F9-4630-8548-1DC6163272CA',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'e36e49d8-1ef4-4bf4-ba61-5f10ecb587b1' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'TranscriptSegmentID')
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
        'e36e49d8-1ef4-4bf4-ba61-5f10ecb587b1',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'TranscriptSegmentID',
        'Transcript Segment ID',
        'Optional foreign key to the supporting MJ: Transcript Segments utterance (reference-only evidence citation governed by core transcript RLS).',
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
        '669F9AC2-2A15-4EE0-8012-3709CD861B7C',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '7e2ac147-215a-4d10-a430-0db0e83723b2' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'Title')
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
        '7e2ac147-215a-4d10-a430-0db0e83723b2',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'Title',
        'Title',
        'Short scannable headline summarizing the decision.',
        'nvarchar',
        510,
        0,
        0,
        FALSE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b60541cd-8139-4a34-9044-da0ee588e9c6' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'DecisionText')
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
        'b60541cd-8139-4a34-9044-da0ee588e9c6',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'DecisionText',
        'Decision Text',
        'Full statement of what was decided.',
        'nvarchar',
        -1,
        0,
        0,
        FALSE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '8e825d18-ec5e-4a6a-a451-dd91d454864d' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'Rationale')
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
        '8e825d18-ec5e-4a6a-a451-dd91d454864d',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'Rationale',
        'Rationale',
        'Optional context, trade-offs, or reasoning behind the decision.',
        'nvarchar',
        -1,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '9160938a-ebb5-4891-8ff3-785444dd3121' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'OwnerPersonID')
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
        '9160938a-ebb5-4891-8ff3-785444dd3121',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'OwnerPersonID',
        'Owner Person ID',
        'Optional BizApps Common Person accountable for executing or upholding this decision.',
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
        '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '4757d18d-f12e-47e3-93b4-85904e499336' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'OwnerUserID')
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
        '4757d18d-f12e-47e3-93b4-85904e499336',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'OwnerUserID',
        'Owner User ID',
        'MJ: Users ID of the user who owns this private decision record or is accountable for it.',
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
        'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f3bcf929-7f85-47c3-b2d5-ac455b25df52' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'Scope')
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
        'f3bcf929-7f85-47c3-b2d5-ac455b25df52',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'Scope',
        'Scope',
        'Visibility scope of this decision: Private (default, visible only to OwnerUserID) or Shared (visible to meeting attendees).',
        'nvarchar',
        40,
        0,
        0,
        FALSE,
        'Private',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a57a1906-1a75-42ff-bc20-48c10a32ad94' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'Status')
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
        'a57a1906-1a75-42ff-bc20-48c10a32ad94',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'Status',
        'Status',
        'Lifecycle status of the decision: Proposed, Confirmed, Superseded, or Revoked.',
        'nvarchar',
        40,
        0,
        0,
        FALSE,
        'Confirmed',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '28fb8b21-2c02-4d4d-917a-8cd00eca0ac0' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'DecidedAt')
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
        '28fb8b21-2c02-4d4d-917a-8cd00eca0ac0',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'DecidedAt',
        'Decided At',
        'UTC timestamp when the decision was made or confirmed.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '9231cdaa-7190-4bd9-82c0-e05fa991132c' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'PassageRef')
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
        '9231cdaa-7190-4bd9-82c0-e05fa991132c',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'PassageRef',
        'Passage Ref',
        'Optional human-readable timestamp locator referencing the supporting transcript range (for example t=00:14:22-00:15:08).',
        'nvarchar',
        1000,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd766436e-6d2e-4568-a3d3-a09eb620f057' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = '__mj_CreatedAt')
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
        'd766436e-6d2e-4568-a3d3-a09eb620f057',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        '__mj_CreatedAt',
        'Created At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
        FALSE,
        FALSE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '69745038-f530-4160-8795-071d446d2b63' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = '__mj_UpdatedAt')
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
        '69745038-f530-4160-8795-071d446d2b63',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        '__mj_UpdatedAt',
        'Updated At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
        FALSE,
        FALSE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'c55380df-492d-41cd-8536-2b124586a496' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'ID')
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
        'c55380df-492d-41cd-8536-2b124586a496',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'ID',
        'ID',
        'Primary key.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        'gen_random_uuid()',
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        NULL,
        NULL,
        FALSE,
        FALSE,
        FALSE,
        FALSE,
        TRUE,
        TRUE,
        'Search',
        NOW(),
        NOW()
        );
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'b65949e3-963e-467a-be5f-29ba2ab28b59' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'MeetingID')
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
        'b65949e3-963e-467a-be5f-29ba2ab28b59',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'MeetingID',
        'Meeting ID',
        'The BizApps Tasks Meeting linked to the core transcript.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        'D8B37817-4EB1-414C-9273-5977AB80DB63',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '929a805f-6775-4b10-a7f7-f3060e11365d' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'TranscriptID')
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
        '929a805f-6775-4b10-a7f7-f3060e11365d',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'TranscriptID',
        'Transcript ID',
        'Foreign key to the normalized MJ: Transcripts header holding runs, segments, ownership, and visibility.',
        'UUID',
        16,
        0,
        0,
        FALSE,
        NULL,
        FALSE,
        TRUE,
        FALSE,
        FALSE,
        '639299CB-831A-4673-8F6E-7366F6986ACD',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'f43645d9-d516-4e34-bf5c-8a2ccc13de07' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'NotetakerSessionID')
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
        'f43645d9-d516-4e34-bf5c-8a2ccc13de07',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'NotetakerSessionID',
        'Notetaker Session ID',
        'Optional foreign key to the MJ: Notetaker Sessions record that produced this transcript.',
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
        'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '86c9c6f1-ea81-4294-b638-97065a7be514' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'IsPrimary')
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
        '86c9c6f1-ea81-4294-b638-97065a7be514',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'IsPrimary',
        'Is Primary',
        'When 1, designates this linked transcript as the primary transcript for the meeting.',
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
        TRUE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'caa2cd89-8d34-470c-83bc-8ea699b7dc3d' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'LinkedByUserID')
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
        'caa2cd89-8d34-470c-83bc-8ea699b7dc3d',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'LinkedByUserID',
        'Linked By User ID',
        'Optional MJ: Users ID of the user who linked this core transcript to the meeting.',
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
        'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a486f695-dc5f-494e-9744-28f1adfeb5fb' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'LinkedAt')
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
        'a486f695-dc5f-494e-9744-28f1adfeb5fb',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'LinkedAt',
        'Linked At',
        'UTC timestamp when this core transcript was linked to the meeting.',
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'e80506a3-0574-42bc-90a2-4776ec15900f' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = '__mj_CreatedAt')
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
        'e80506a3-0574-42bc-90a2-4776ec15900f',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        '__mj_CreatedAt',
        'Created At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
        FALSE,
        FALSE,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'd7377a32-07c9-44a8-8024-ae46a63e4c3d' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = '__mj_UpdatedAt')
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
        'd7377a32-07c9-44a8-8024-ae46a63e4c3d',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        '__mj_UpdatedAt',
        'Updated At',
        NULL,
        'TIMESTAMPTZ',
        10,
        34,
        7,
        FALSE,
        'NOW()',
        FALSE,
        FALSE,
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

INSERT INTO ${mjSchema}."EntityUniqueKey" ("ID", "EntityID", "Name", "FieldNames", "FilterDefinition") VALUES ('d24018ab-ac8c-4656-9c94-e1b8602763ed', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Transcript', 'MeetingID,TranscriptID', NULL);

/* SQL text to sync entity indexes (5 added, 0 updated, 1 removed) */

DELETE FROM ${mjSchema}."EntityIndex" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID' AND "Status" = 'Active';

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8ecea3e5-b4e1-449d-9cc9-f647d0fa75e0', '817A9533-1EF9-4120-8D07-CB18C792934F', 'PK_MeetingTranscript', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing."Name" = 'PK_MeetingTranscript');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'cd99d824-61d9-48e8-ac02-0e22ac5c4836', ei."ID", 'C55380DF-492D-41CD-8536-2B124586A496', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'PK_MeetingTranscript' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '217abd5f-eb30-4b54-831d-64b4bddc9939', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Transcript', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing."Name" = 'UQ_MeetingTranscript_Meeting_Transcript');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3ed8d5d6-0968-4d08-b689-14c13b790b91', ei."ID", 'B65949E3-963E-467A-BE5F-29BA2AB28B59', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'UQ_MeetingTranscript_Meeting_Transcript' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '0bcbc977-6c79-4fc4-be7b-70d9b6db7807', ei."ID", '929A805F-6775-4B10-A7F7-F3060E11365D', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'UQ_MeetingTranscript_Meeting_Transcript' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8c424fec-8f2f-4802-83bb-f1d3b994202f', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_MeetingDecision_MeetingID_Scope', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'IDX_MeetingDecision_MeetingID_Scope');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5954384e-cd7c-481b-b1b9-5d28b3c3e63d', ei."ID", '55D4AE1C-13B2-44D9-B495-D8A1997BA84E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_MeetingDecision_MeetingID_Scope' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'c5568c72-b03c-4977-bd97-68cb0f9b36c2', ei."ID", 'F3BCF929-7F85-47C3-B2D5-AC455B25DF52', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_MeetingDecision_MeetingID_Scope' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '8ee09008-44f5-43e8-920a-07f65bb1ad92', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'PK_MeetingDecision', 'BTree', 'CLUSTERED', TRUE, TRUE, TRUE, NULL, FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'PK_MeetingDecision');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '3bac3a54-da44-4d1f-a5e1-f9bbd0593bdc', ei."ID", '3DD5BBE4-57C0-4E08-95F7-5997D2B386B3', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'PK_MeetingDecision' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '59fb163b-46b7-42fe-9d9d-80043cc8159c', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_Meeting_TranscriptRetry', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '([TranscriptNextRetryAt] IS NOT NULL)', FALSE, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_Meeting_TranscriptRetry');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'cb3d1d7f-60bb-4d16-b4b8-7e8fa72e8b4e', ei."ID", '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_Meeting_TranscriptRetry' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '5497c8ee-686c-4cf3-90e2-95a470ef9052', ei."ID", 'D2DB4F50-C61B-48E6-8494-E4E07D4EF7C9', NULL, 2, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_Meeting_TranscriptRetry' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 2);

/* SQL text to set default column width where needed */

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('c8f3fce8-d2e2-43f0-9131-f3fe20e02c44', '377A866A-5358-4E8B-834F-A4C2249C03E2', 1, 'Private', 'Private', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('2eac2ce9-24b5-4fd0-bba7-dc6e3466c318', '377A866A-5358-4E8B-834F-A4C2249C03E2', 2, 'Shared', 'Shared', 'Check', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 377A866A-5358-4E8B-834F-A4C2249C03E2 */

UPDATE ${mjSchema}."EntityField" SET "ValueListType"='List' WHERE "ID"='377A866A-5358-4E8B-834F-A4C2249C03E2';

/* SQL text to sync 2 entity field value row(s) for entity field ID F3BCF929-7F85-47C3-B2D5-AC455B25DF52 */

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('d919a9bb-e4eb-4539-ab62-a50909f12209', 'F3BCF929-7F85-47C3-B2D5-AC455B25DF52', 1, 'Private', 'Private', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('00a1afba-efa7-4251-91d2-f1d790555155', 'F3BCF929-7F85-47C3-B2D5-AC455B25DF52', 2, 'Shared', 'Shared', 'Check', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID F3BCF929-7F85-47C3-B2D5-AC455B25DF52 */

UPDATE ${mjSchema}."EntityField" SET "ValueListType"='List' WHERE "ID"='F3BCF929-7F85-47C3-B2D5-AC455B25DF52';

/* SQL text to sync 4 entity field value row(s) for entity field ID A57A1906-1A75-42FF-BC20-48C10A32AD94 */

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('3ac350f0-d8d1-475c-840f-83854b3d6c5a', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 1, 'Confirmed', 'Confirmed', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('7003c312-5008-428a-aa47-38ce6e4fd19f', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 2, 'Proposed', 'Proposed', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('a3a032a0-df7b-4fee-821f-58ddf829203e', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 3, 'Revoked', 'Revoked', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('19c00ea0-b51d-4834-bada-f2c8a00b617e', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 4, 'Superseded', 'Superseded', 'Check', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID A57A1906-1A75-42FF-BC20-48C10A32AD94 */

UPDATE ${mjSchema}."EntityField" SET "ValueListType"='List' WHERE "ID"='A57A1906-1A75-42FF-BC20-48C10A32AD94';

/* SQL text to sync 6 entity field value row(s) for entity field ID 62DB74DF-844B-4D45-91CB-88AA14CFA2F6 */

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('7756d682-9c96-4241-8191-9692f2979780', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 1, 'Completed', 'Completed', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('f69169a6-e483-47f6-bcae-42a6d50a904e', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 2, 'Exhausted', 'Exhausted', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('8f655fa4-3964-4799-a140-489921a2b20a', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 3, 'Failed', 'Failed', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('765a4861-b47c-4433-8ead-a94deb168552', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 4, 'Fetching', 'Fetching', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('a87bcbc5-e652-4a27-8c83-6e366b2a834a', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 5, 'Not Started', 'Not Started', 'Check', NOW(), NOW());

INSERT INTO ${mjSchema}."EntityFieldValue"
                                       ("ID", "EntityFieldID", "Sequence", "Value", "Code", "Source", "__mj_CreatedAt", "__mj_UpdatedAt")
                                    VALUES
                                       ('b6bb105b-aebc-4e21-be73-8a7e42076e0b', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 6, 'Pending', 'Pending', 'Check', NOW(), NOW());

/* SQL text to update ValueListType for entity field ID 62DB74DF-844B-4D45-91CB-88AA14CFA2F6 */

UPDATE ${mjSchema}."EntityField" SET "ValueListType"='List' WHERE "ID"='62DB74DF-844B-4D45-91CB-88AA14CFA2F6';

/* Deterministic search-flag hygiene — seed name fields */

UPDATE ${mjSchema}."EntityField"
         SET "IncludeInUserSearchAPI" = TRUE,
             "UserSearchPredicateAPI" = 'BeginsWith'
         WHERE "ID" IN (
            SELECT ranked."ID" FROM (
               SELECT f."ID",
                      ROW_NUMBER() OVER (
                         PARTITION BY f."EntityID"
                         ORDER BY f."Sequence", f."Name"
                      ) AS rn
               FROM ${mjSchema}."EntityField" f
               INNER JOIN ${mjSchema}."Entity" e ON e."ID" = f."EntityID"
               WHERE LOWER(f."Name") IN ('name','title','firstname','lastname','middlename','displayname','fullname','label')
                 AND f."AutoUpdateIncludeInUserSearchAPI" = TRUE
                 AND f."IncludeInUserSearchAPI" = FALSE
                 AND COALESCE(f."IsPrimaryKey", 0) = 0
                 AND COALESCE(f."IsVirtual", 0) = 0
                 AND LOWER(f."Type") IN ('nvarchar','varchar','char','nchar')
                 AND COALESCE(f."Length", 0) <> -1
                 AND e."VirtualEntity" = FALSE
                 AND e."AllowUserSearchAPI" = TRUE
                 AND COALESCE(e."FullTextSearchEnabled", 0) = 0
                 AND NOT ((e."Name" = 'Logs' OR e."Name" LIKE '% Logs') OR (e."Name" = 'Log' OR e."Name" LIKE '% Log') OR (e."Name" = 'Runs' OR e."Name" LIKE '% Runs') OR (e."Name" = 'Run' OR e."Name" LIKE '% Run') OR (e."Name" = 'Run History' OR e."Name" LIKE '% Run History') OR (e."Name" = 'Run Steps' OR e."Name" LIKE '% Run Steps') OR (e."Name" = 'Run Messages' OR e."Name" LIKE '% Run Messages') OR (e."Name" = 'Execution Logs' OR e."Name" LIKE '% Execution Logs') OR (e."Name" = 'Details' OR e."Name" LIKE '% Details') OR (e."Name" = 'Detail' OR e."Name" LIKE '% Detail') OR (e."Name" = 'Lines' OR e."Name" LIKE '% Lines') OR (e."Name" = 'Line' OR e."Name" LIKE '% Line') OR (e."Name" = 'Items' OR e."Name" LIKE '% Items') OR (e."Name" = 'Item' OR e."Name" LIKE '% Item') OR (e."Name" = 'Steps' OR e."Name" LIKE '% Steps') OR (e."Name" = 'Step' OR e."Name" LIKE '% Step') OR (e."Name" = 'Params' OR e."Name" LIKE '% Params') OR (e."Name" = 'Param' OR e."Name" LIKE '% Param') OR (e."Name" = 'Mappings' OR e."Name" LIKE '% Mappings') OR (e."Name" = 'Mapping' OR e."Name" LIKE '% Mapping') OR (e."Name" = 'Audit' OR e."Name" LIKE 'Audit %' OR e."Name" LIKE '% Audit' OR e."Name" LIKE '% Audit %') OR (e."Name" = 'Record Change' OR e."Name" LIKE 'Record Change %' OR e."Name" LIKE '% Record Change' OR e."Name" LIKE '% Record Change %'))
                 AND e."SchemaName" IN ('__mj_BizAppsTasks')
                 AND NOT EXISTS (
               SELECT 1 FROM ${mjSchema}."EntityField" f2
               WHERE f2."EntityID" = e."ID"
                 AND f2."IncludeInUserSearchAPI" = TRUE
            )
            ) ranked
            WHERE ranked.rn <= 3
         );

/* Deterministic search-flag hygiene — clear AllowUserSearchAPI */

UPDATE ${mjSchema}."Entity"
         SET "AllowUserSearchAPI" = FALSE
         WHERE "ID" IN (
            SELECT e."ID"
            FROM ${mjSchema}."Entity" e
            WHERE e."AllowUserSearchAPI" = TRUE
              AND e."AutoUpdateAllowUserSearchAPI" = TRUE
              AND e."VirtualEntity" = FALSE
              AND COALESCE(e."FullTextSearchEnabled", 0) = 0
              AND e."SchemaName" IN ('__mj_BizAppsTasks')
              AND NOT EXISTS (
               SELECT 1 FROM ${mjSchema}."EntityField" f2
               WHERE f2."EntityID" = e."ID"
                 AND f2."IncludeInUserSearchAPI" = TRUE
            )
         );


/* Create Entity Relationship: MJ_BizApps_Tasks: Meeting Agenda Items -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via AgendaItemID) */

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = 'aff8d514-c560-4353-8569-8589ef049f48' OR ("EntityID" = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND "RelatedEntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "RelatedEntityJoinField" = 'AgendaItemID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('aff8d514-c560-4353-8569-8589ef049f48', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'AgendaItemID', 'One To Many', TRUE, TRUE, 3, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '589724ae-89d9-44c3-971c-a39ba026781f' OR ("EntityID" = '669F9AC2-2A15-4EE0-8012-3709CD861B7C' AND "RelatedEntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "RelatedEntityJoinField" = 'TranscriptSegmentID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('589724ae-89d9-44c3-971c-a39ba026781f', '669F9AC2-2A15-4EE0-8012-3709CD861B7C', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'TranscriptSegmentID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '84367158-cbb5-4035-b98f-654611d09ac4' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "RelatedEntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "RelatedEntityJoinField" = 'MeetingNoteID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('84367158-cbb5-4035-b98f-654611d09ac4', '02892041-B070-475D-9486-5570486DDBEC', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'MeetingNoteID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '96272e18-6185-4c06-bd93-bf7bcb224e8b' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "RelatedEntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "RelatedEntityJoinField" = 'MeetingID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('96272e18-6185-4c06-bd93-bf7bcb224e8b', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'MeetingID', 'One To Many', TRUE, TRUE, 6, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '147e0032-4cb5-4e37-977e-7e62709c101a' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "RelatedEntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "RelatedEntityJoinField" = 'MeetingID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('147e0032-4cb5-4e37-977e-7e62709c101a', 'D8B37817-4EB1-414C-9273-5977AB80DB63', '817A9533-1EF9-4120-8D07-CB18C792934F', 'MeetingID', 'One To Many', TRUE, TRUE, 7, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '29c8657a-230d-43c0-8e27-5f7a4bea3999' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "RelatedEntityJoinField" = 'OwnerUserID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('29c8657a-230d-43c0-8e27-5f7a4bea3999', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02892041-B070-475D-9486-5570486DDBEC', 'OwnerUserID', 'One To Many', TRUE, TRUE, 169, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '9a8d3a59-e5d6-468c-8e93-4ebf6dbc7f65' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "RelatedEntityJoinField" = 'PublishedByUserID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('9a8d3a59-e5d6-468c-8e93-4ebf6dbc7f65', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02892041-B070-475D-9486-5570486DDBEC', 'PublishedByUserID', 'One To Many', TRUE, TRUE, 170, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = 'ade7eda8-576c-4ecc-a527-f63a4d6f151c' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "RelatedEntityJoinField" = 'OwnerUserID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('ade7eda8-576c-4ecc-a527-f63a4d6f151c', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'OwnerUserID', 'One To Many', TRUE, TRUE, 171, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '21667565-3e42-46c3-baf7-3edef5702dae' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "RelatedEntityJoinField" = 'LinkedByUserID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('21667565-3e42-46c3-baf7-3edef5702dae', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '817A9533-1EF9-4120-8D07-CB18C792934F', 'LinkedByUserID', 'One To Many', TRUE, TRUE, 172, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '922d7eae-52df-4f4f-adce-2fa20b279464' OR ("EntityID" = '639299CB-831A-4673-8F6E-7366F6986ACD' AND "RelatedEntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "RelatedEntityJoinField" = 'TranscriptID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('922d7eae-52df-4f4f-adce-2fa20b279464', '639299CB-831A-4673-8F6E-7366F6986ACD', '02892041-B070-475D-9486-5570486DDBEC', 'TranscriptID', 'One To Many', TRUE, TRUE, 4, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = 'f43992d5-d193-4799-88b9-99bbe6364489' OR ("EntityID" = '639299CB-831A-4673-8F6E-7366F6986ACD' AND "RelatedEntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "RelatedEntityJoinField" = 'TranscriptID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('f43992d5-d193-4799-88b9-99bbe6364489', '639299CB-831A-4673-8F6E-7366F6986ACD', '817A9533-1EF9-4120-8D07-CB18C792934F', 'TranscriptID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '304ffbe1-8be3-48a9-8b98-ed3296a41e30' OR ("EntityID" = 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC' AND "RelatedEntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "RelatedEntityJoinField" = 'NotetakerSessionID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('304ffbe1-8be3-48a9-8b98-ed3296a41e30', 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'NotetakerSessionID', 'One To Many', TRUE, TRUE, 4, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '52fce533-f06e-4bcd-8695-e4c65d4d0087' OR ("EntityID" = 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC' AND "RelatedEntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "RelatedEntityJoinField" = 'NotetakerSessionID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('52fce533-f06e-4bcd-8695-e4c65d4d0087', 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC', '817A9533-1EF9-4120-8D07-CB18C792934F', 'NotetakerSessionID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityRelationship" WHERE "ID" = '2ce28b4d-73f8-4144-9085-273113496c88' OR ("EntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND "RelatedEntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "RelatedEntityJoinField" = 'OwnerPersonID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt")
        VALUES ('2ce28b4d-73f8-4144-9085-273113496c88', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'OwnerPersonID', 'One To Many', TRUE, TRUE, 35, NOW(), NOW());
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'a2501179-6e69-45d5-8155-101a99585361' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'OwnerUser')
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
        'a2501179-6e69-45d5-8155-101a99585361',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'OwnerUser',
        'Owner User',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '2e17023b-d34a-4125-a76a-531efaf7f3b5' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'Transcript')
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
        '2e17023b-d34a-4125-a76a-531efaf7f3b5',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'Transcript',
        'Transcript',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '7ac571a7-c877-44f7-9819-2840195f62de' OR ("EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND "Name" = 'PublishedByUser')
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
        '7ac571a7-c877-44f7-9819-2840195f62de',
        '02892041-B070-475D-9486-5570486DDBEC', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Notes"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '02892041-B070-475D-9486-5570486DDBEC'),
        'PublishedByUser',
        'Published By User',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '072e3f8a-e02c-490f-a4b5-61647b7878ce' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'Type')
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
        '072e3f8a-e02c-490f-a4b5-61647b7878ce',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '1adc5104-1e64-4702-8190-d31646580860' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'Series')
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
        '1adc5104-1e64-4702-8190-d31646580860',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '30c88be6-fb1a-41cc-9dbc-700dc6eb7ab8' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'VideoProvider')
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
        '30c88be6-fb1a-41cc-9dbc-700dc6eb7ab8',
        'D8B37817-4EB1-414C-9273-5977AB80DB63', -- "Entity": "MJ_BizApps_Tasks": "Meetings"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
        'VideoProvider',
        'Video Provider',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '89564ab2-5c50-43e6-92b8-7bd08080764e' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'OrganizerPerson')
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
        '89564ab2-5c50-43e6-92b8-7bd08080764e',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'ba1aa4c1-ea2c-476e-a531-a4a2fcb7ed4b' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'CreatedByPerson')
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
        'ba1aa4c1-ea2c-476e-a531-a4a2fcb7ed4b',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '19b8c30e-4157-49e2-b24e-9a22f2ea6971' OR ("EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND "Name" = 'NotetakerSession')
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
        '19b8c30e-4157-49e2-b24e-9a22f2ea6971',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '17d7347e-ee79-4095-bbef-2d8a3951bcf6' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'Meeting')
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
        '17d7347e-ee79-4095-bbef-2d8a3951bcf6',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'Meeting',
        'Meeting',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '35637ac4-3036-4265-979b-724128affa76' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'AgendaItem')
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
        '35637ac4-3036-4265-979b-724128affa76',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'AgendaItem',
        'Agenda Item',
        NULL,
        'nvarchar',
        1000,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '6e50cae6-7218-4472-be33-d71e446f87c1' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'TranscriptSegment')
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
        '6e50cae6-7218-4472-be33-d71e446f87c1',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'TranscriptSegment',
        'Transcript Segment',
        NULL,
        'nvarchar',
        400,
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'c034861e-9543-4131-8b87-e9e87a24f012' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'OwnerPerson')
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
        'c034861e-9543-4131-8b87-e9e87a24f012',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'OwnerPerson',
        'Owner Person',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = 'c04e8ebb-8bd7-404c-9713-5559ead0498b' OR ("EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND "Name" = 'OwnerUser')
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
        'c04e8ebb-8bd7-404c-9713-5559ead0498b',
        'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Decisions"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
        'OwnerUser',
        'Owner User',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '9f753c60-4ff1-499d-bdb9-7d106c13d759' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'Meeting')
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
        '9f753c60-4ff1-499d-bdb9-7d106c13d759',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'Meeting',
        'Meeting',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '3b3d8b4d-d48d-405d-901c-5acdc95e744f' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'Transcript')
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
        '3b3d8b4d-d48d-405d-901c-5acdc95e744f',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'Transcript',
        'Transcript',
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '8aa565db-0b17-456a-86e7-9caf5f3e2cd8' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'NotetakerSession')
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
        '8aa565db-0b17-456a-86e7-9caf5f3e2cd8',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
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
        SELECT 1 FROM ${mjSchema}."EntityField" WHERE "ID" = '168090a3-57f7-47e8-8c4e-9cf89a414219' OR ("EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND "Name" = 'LinkedByUser')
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
        '168090a3-57f7-47e8-8c4e-9cf89a414219',
        '817A9533-1EF9-4120-8D07-CB18C792934F', -- "Entity": "MJ_BizApps_Tasks": "Meeting" "Transcripts"
        (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F'),
        'LinkedByUser',
        'Linked By User',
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

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '265b41d5-f9b4-4358-a588-27949ef142ae', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'e9f693c9-f1a6-4858-bab1-3bf0a4e781ca', ei."ID", '4109A887-F0EF-4BAE-8E48-5911C38DD8DF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '05f60ce0-dce4-4134-9cfa-17dde3de63b0', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '8368671f-1933-4c03-9591-27a1bfe7bec0', ei."ID", 'BE8E6A50-A9F1-4E30-8612-BC4B132E2EBF', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '5520243a-49bc-480b-aa38-f8b0e9bf1b7a', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'abe74f15-432d-42bb-957c-7295966c9d0d', ei."ID", '823CEC06-6AD1-4B32-A008-A7978D77C559', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '02892041-B070-475D-9486-5570486DDBEC' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'cfc684ee-5871-4aca-9d3a-f96e612f03f2', '817A9533-1EF9-4120-8D07-CB18C792934F', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '153940db-719d-48cf-88bb-ff137e0788e7', ei."ID", 'CAA2CD89-8D34-470C-83BC-8EA699B7DC3D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b0f30758-4cab-4bdd-ab0d-0e03a457d36e', '817A9533-1EF9-4120-8D07-CB18C792934F', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '561d860a-9f61-4119-9ed1-b1ae4c3d6865', ei."ID", 'F43645D9-D516-4E34-BF5C-8A2CCC13DE07', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'fe40b502-8ef4-43d7-9a63-68a7905cff49', '817A9533-1EF9-4120-8D07-CB18C792934F', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '333fab8c-21bc-4e6a-ac68-91f80218ed8d', ei."ID", '929A805F-6775-4B10-A7F7-F3060E11365D', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'b5ad7d2f-f265-47b2-9507-ecdb929aae2b', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '649e04f0-eb01-4fa0-95c4-6373ae305f91', ei."ID", 'B0E025A9-E39B-4840-96D4-83581D9B7DBA', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT 'c99e5e2b-24f2-4cf2-9d6b-62e718c5946f', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '9a043842-bfaa-437a-a346-1df1aba55bd8', ei."ID", 'C4DB054C-2498-494D-A373-680D5A45140E', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '7c120d42-9b0c-4c94-8f26-47feacb7b7e0', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'ddae65d0-b97a-4591-8bce-4edf41bc2d5f', ei."ID", '9160938A-EBB5-4891-8FF3-785444DD3121', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '787bb761-ec63-4203-bab0-85ad0425e06a', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '35d3235b-d528-446c-8c1f-16cff4e677a1', ei."ID", '4757D18D-F12E-47E3-93B4-85904E499336', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '580907b4-fae4-422b-8cb2-e55b9e5dc0fc', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT 'b44ffcf0-2407-4a67-a547-3e3f62a4e7d5', ei."ID", 'E36E49D8-1EF4-4BF4-BA61-5F10ECB587B1', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

INSERT INTO ${mjSchema}."EntityIndex" ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description") SELECT '419447e5-e7a4-417c-b3ce-2d5a1ea14a40', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, NULL, FALSE, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" existing WHERE existing."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID');

INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection") SELECT '7ef2d4e5-d09f-4c98-a529-13ae1ad8ecb9', ei."ID", 'F14D4761-18DC-4ADA-A44F-8528A865BC9B', NULL, 1, 'Key', 'ASC' FROM ${mjSchema}."EntityIndex" ei WHERE ei."EntityID" = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei."Name" = 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID' AND ei."Status" = 'Active' AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" existingField WHERE existingField."EntityIndexID" = ei."ID" AND existingField."Sequence" = 1);

/* SQL text to set default column width where needed */


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE __mj_BizAppsTasks."Meeting"
 ADD CONSTRAINT "FK_Meeting_NotetakerSession"
            FOREIGN KEY ("NotetakerSessionID") REFERENCES ${mjSchema}."NotetakerSession"("ID") DEFERRABLE INITIALLY DEFERRED,
 ADD CONSTRAINT "CK_Meeting_TranscriptFetchStatus"
            CHECK ("TranscriptFetchStatus" IN ('Not Started', 'Pending', 'Fetching', 'Completed', 'Exhausted', 'Failed')),
 ADD CONSTRAINT "CK_Meeting_TranscriptFetchAttempts"
            CHECK ("TranscriptFetchAttempts" >= 0);

ALTER TABLE __mj_BizAppsTasks."MeetingNote"
 ADD CONSTRAINT "FK_MeetingNote_OwnerUser"
            FOREIGN KEY ("OwnerUserID") REFERENCES ${mjSchema}."User"("ID") DEFERRABLE INITIALLY DEFERRED,
 ADD CONSTRAINT "FK_MeetingNote_Transcript"
            FOREIGN KEY ("TranscriptID") REFERENCES ${mjSchema}."Transcript"("ID") DEFERRABLE INITIALLY DEFERRED,
 ADD CONSTRAINT "FK_MeetingNote_PublishedByUser"
            FOREIGN KEY ("PublishedByUserID") REFERENCES ${mjSchema}."User"("ID") DEFERRABLE INITIALLY DEFERRED,
 ADD CONSTRAINT "CK_MeetingNote_Scope"
            CHECK ("Scope" IN ('Private', 'Shared'));


-- ===================== Grants =====================

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingDecisions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: Permissions for vwMeetingDecisions
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingDecisions" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Decisions */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: spUpdateMeetingDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingDecision
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: spDeleteMeetingDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingDecision
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Decisions */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingDecision" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
/* SQL text to update entity field related entity name field map for entity field ID B65949E3-963E-467A-BE5F-29BA2AB28B59 */

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingTranscripts" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: Permissions for vwMeetingTranscripts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

DO $$ BEGIN GRANT SELECT ON __mj_BizAppsTasks."vwMeetingTranscripts" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spCreateMeetingTranscript" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: spUpdateMeetingTranscript
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingTranscript
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingTranscript" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spUpdateMeetingTranscript" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: spDeleteMeetingTranscript
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingTranscript
------------------------------------------------------------;

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingTranscript" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsTasks."spDeleteMeetingTranscript" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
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
/* SQL text to delete unneeded entity fields */

/* SQL text to insert 18 new entity field(s) */


-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."TranscriptFetchStatus" IS 'Code-level transcript acquisition status for this meeting: Not Started, Pending, Fetching, Completed, Exhausted, or Failed.';

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."TranscriptFetchAttempts" IS 'Number of automated transcript fetch attempts completed for this meeting. Must be non-negative.';

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."TranscriptNextRetryAt" IS 'Scheduled UTC timestamp for the next bounded transcript fetch retry when TranscriptFetchStatus is Pending.';

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."TranscriptLastAttemptAt" IS 'UTC timestamp of the most recent transcript fetch attempt.';

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."TranscriptLastError" IS 'Diagnostic error message recorded when the most recent transcript fetch attempt failed.';

COMMENT ON COLUMN __mj_BizAppsTasks."Meeting"."NotetakerSessionID" IS 'Optional foreign key to the MJ: Notetaker Sessions record capturing audio and transcript for this meeting.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingNote"."Scope" IS 'Visibility scope of this meeting note: Private (default, owned by an individual attendee) or Shared (published for all meeting attendees).';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingNote"."OwnerUserID" IS 'MJ: Users ID of the attendee who owns this private meeting note (or drafted it prior to publication).';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingNote"."TranscriptID" IS 'Optional foreign key to the MJ: Transcripts record from which this meeting note was drafted.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingNote"."PublishedAt" IS 'UTC timestamp when this meeting note was published to shared scope for meeting attendees.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingNote"."PublishedByUserID" IS 'MJ: Users ID of the organizer or administrator who published this meeting note to shared scope.';

COMMENT ON TABLE __mj_BizAppsTasks."MeetingDecision" IS 'A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and reference-only citation to MJ: Transcript Segments.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."ID" IS 'Primary key.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."MeetingID" IS 'The meeting in which this decision was reached.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."MeetingNoteID" IS 'Optional link to the meeting note from which this decision was extracted or published.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."AgendaItemID" IS 'Optional link to the specific agenda item this decision resolved.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."TranscriptSegmentID" IS 'Optional foreign key to the supporting MJ: Transcript Segments utterance (reference-only evidence citation governed by core transcript RLS).';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."Title" IS 'Short scannable headline summarizing the decision.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."DecisionText" IS 'Full statement of what was decided.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."Rationale" IS 'Optional context, trade-offs, or reasoning behind the decision.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."OwnerPersonID" IS 'Optional BizApps Common Person accountable for executing or upholding this decision.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."OwnerUserID" IS 'MJ: Users ID of the user who owns this private decision record or is accountable for it.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."Scope" IS 'Visibility scope of this decision: Private (default, visible only to OwnerUserID) or Shared (visible to meeting attendees).';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."Status" IS 'Lifecycle status of the decision: Proposed, Confirmed, Superseded, or Revoked.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."DecidedAt" IS 'UTC timestamp when the decision was made or confirmed.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingDecision"."PassageRef" IS 'Optional human-readable timestamp locator referencing the supporting transcript range (for example t=00:14:22-00:15:08).';

COMMENT ON TABLE __mj_BizAppsTasks."MeetingTranscript" IS 'Slim join table linking a BizApps Tasks Meeting to a normalized MJ: Transcripts record (and optional MJ: Notetaker Sessions capture). Transcript text, segments, language, and Native DB RLS live strictly in MJ Core.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."ID" IS 'Primary key.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."MeetingID" IS 'The BizApps Tasks Meeting linked to the core transcript.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."TranscriptID" IS 'Foreign key to the normalized MJ: Transcripts header holding runs, segments, ownership, and visibility.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."NotetakerSessionID" IS 'Optional foreign key to the MJ: Notetaker Sessions record that produced this transcript.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."IsPrimary" IS 'When 1, designates this linked transcript as the primary transcript for the meeting.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."LinkedByUserID" IS 'Optional MJ: Users ID of the user who linked this core transcript to the meeting.';

COMMENT ON COLUMN __mj_BizAppsTasks."MeetingTranscript"."LinkedAt" IS 'UTC timestamp when this core transcript was linked to the meeting.';


-- ===================== Other =====================

-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Tasks: Meeting Decisions */

/* SQL text to insert 36 new entity field(s) */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Decisions */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Notes */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

/* spUpdate Permissions for MJ_BizApps_Tasks: Meetings */
