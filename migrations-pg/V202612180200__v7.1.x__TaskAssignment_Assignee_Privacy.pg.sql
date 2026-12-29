-- @mj-pg-provenance: split-bake v1 source=V202612180200__v7.1.x__TaskAssignment_Assignee_Privacy.sql source-sha256=f0c8e08599dc279ec5def4bddc4665f17a534f70abfb6be61cd47554b39fbf3b mode=needs-hand-rebaked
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

-- =============================================================================
-- BizAppsTasks: privacy-safe assignees
-- An assignment can hide who the assignee is from readers who must not know
-- (a peer reviewer, from the applicant whose application the task is about).
-- HideAssigneeIdentity marks such an assignment; AssigneeLabel is what those
-- readers see instead of the person ("Reviewer 2"). Who may see the identity is
-- decided by the Tasks Organization roles' row filters and by the
-- BizAppsTasks.GetTaskAssignees operation; the columns only record the intent.
-- The PostgreSQL counterpart is under migrations-pg/.
-- =============================================================================

ALTER TABLE __mj_BizAppsTasks."TaskAssignment"
 ADD COLUMN IF NOT EXISTS "HideAssigneeIdentity" BOOLEAN NOT NULL CONSTRAINT "DF_TaskAssignment_HideAssigneeIdentity" DEFAULT FALSE,
 ADD COLUMN IF NOT EXISTS "AssigneeLabel" VARCHAR(100) NULL;


-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsTasks."TaskAssignment"."HideAssigneeIdentity" IS 'When 1, readers who may not know who the assignee is (anyone but the assignee and the staff of the task''s organization) never read this assignment row; they see AssigneeLabel through BizAppsTasks.GetTaskAssignees instead.';

COMMENT ON COLUMN __mj_BizAppsTasks."TaskAssignment"."AssigneeLabel" IS 'What a reader who may not know the assignee sees in place of the person, for example Reviewer 2. When empty, Tasks shows the role and the assignment''s position (Reviewer 2, Assignee 1).';
