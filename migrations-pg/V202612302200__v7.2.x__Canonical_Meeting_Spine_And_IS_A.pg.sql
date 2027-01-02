-- @mj-pg-provenance: split-bake v1 source=V202612302200__v7.2.x__Canonical_Meeting_Spine_And_IS_A.sql source-sha256=ccf0bef87c98bbcf30b70cb15b053d26d6081012423371edd41949f119ff25fa mode=baked
-- ============================================================================
-- MemberJunction PostgreSQL Migration — V202612302200__v7.2.x__Canonical_Meeting_Spine_And_IS_A.sql
-- Strictly additive migration (PUBLISH_NO_BREAK_POLICY.md):
--   - Meeting.CoreMeetingID, Meeting.SchedulingBookingID, Meeting.ICalUID + filtered indexes
--   - MeetingType.ExtensionEntity + declarative SubtypeSelector on MJ_BizApps_Tasks: Meetings
--   - In-place CREATE OR REPLACE VIEW (zero DROP VIEW CASCADE)
--   - Exact legacy overload replacement via to_regprocedure() preserving owners & non-PUBLIC grants
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS __mj_bizappstasks;
SET search_path TO __mj_bizappstasks, public;
SET standard_conforming_strings = on;

ALTER TABLE __mj_bizappstasks."Meeting"
    ADD COLUMN IF NOT EXISTS "CoreMeetingID" UUID NULL;

ALTER TABLE __mj_bizappstasks."Meeting"
    ADD COLUMN IF NOT EXISTS "SchedulingBookingID" UUID NULL;

ALTER TABLE __mj_bizappstasks."Meeting"
    ADD COLUMN IF NOT EXISTS "ICalUID" VARCHAR(255) NULL;

ALTER TABLE __mj_bizappstasks."MeetingType"
    ADD COLUMN IF NOT EXISTS "ExtensionEntity" VARCHAR(255) NULL;

CREATE INDEX IF NOT EXISTS "IX_Meeting_CoreMeetingID"
    ON __mj_bizappstasks."Meeting" ("CoreMeetingID")
    WHERE "CoreMeetingID" IS NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS "UX_Meeting_SchedulingBookingID"
    ON __mj_bizappstasks."Meeting" ("SchedulingBookingID")
    WHERE "SchedulingBookingID" IS NOT NULL;

CREATE INDEX IF NOT EXISTS "IX_Meeting_ICalUID"
    ON __mj_bizappstasks."Meeting" ("ICalUID", "StartsAt")
    WHERE "ICalUID" IS NOT NULL;

COMMENT ON COLUMN __mj_bizappstasks."Meeting"."CoreMeetingID" IS
    'Optional correlation UUID linking this canonical BizApps Tasks meeting to an MJ Core Meeting (MJ Meet) session record.';

COMMENT ON COLUMN __mj_bizappstasks."Meeting"."SchedulingBookingID" IS
    'Optional correlation UUID linking this meeting to the MJ Scheduling (/book) booking record that originated it for idempotent booking-to-meeting sync.';

COMMENT ON COLUMN __mj_bizappstasks."Meeting"."ICalUID" IS
    'Lowercase RFC 5545 iCalendar UID (or deterministic hash-keyed form when longer than 255 characters) for cross-mailbox deduplication and CRM Activity timeline correlation.';

COMMENT ON COLUMN __mj_bizappstasks."MeetingType"."ExtensionEntity" IS
    'Optional MemberJunction entity name (e.g. MJ_BizApps_Committees: Meeting Governance) declaring the disjoint IS-A subtype automatically ensured when a Meeting uses this MeetingType.';

-- ===================== Metadata: EntityField, EntityIndex, SubtypeSelector =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField"
        WHERE "ID" = '3f270158-abfc-4de1-aa11-7d44ee6cdadc'
           OR ("EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND "Name" = 'CoreMeetingID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
            "ID", "EntityID", "Sequence", "Name", "DisplayName", "Description",
            "AutoUpdateDescription", "Type", "Length", "Precision", "Scale",
            "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI",
            "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName",
            "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
            "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
            "__mj_CreatedAt", "__mj_UpdatedAt"
        )
        VALUES
        (
            '3f270158-abfc-4de1-aa11-7d44ee6cdadc',
            'd8b37817-4eb1-414c-9273-5977ab80db63',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63'),
            'CoreMeetingID', 'Core Meeting ID',
            'Optional correlation UUID linking this canonical BizApps Tasks meeting to an MJ Core Meeting (MJ Meet) session record.',
            FALSE, 'uniqueidentifier', 16, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search',
            NOW(), NOW()
        );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField"
        WHERE "ID" = '27164f8c-5199-4e5e-8c21-84e129e83c73'
           OR ("EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND "Name" = 'SchedulingBookingID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
            "ID", "EntityID", "Sequence", "Name", "DisplayName", "Description",
            "AutoUpdateDescription", "Type", "Length", "Precision", "Scale",
            "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI",
            "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName",
            "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
            "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
            "__mj_CreatedAt", "__mj_UpdatedAt"
        )
        VALUES
        (
            '27164f8c-5199-4e5e-8c21-84e129e83c73',
            'd8b37817-4eb1-414c-9273-5977ab80db63',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63'),
            'SchedulingBookingID', 'Scheduling Booking ID',
            'Optional correlation UUID linking this meeting to the MJ Scheduling (/book) booking record that originated it for idempotent booking-to-meeting sync.',
            FALSE, 'uniqueidentifier', 16, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search',
            NOW(), NOW()
        );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField"
        WHERE "ID" = 'e63a9022-9d05-4dd7-b52e-b6d71c61d875'
           OR ("EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND "Name" = 'ICalUID')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
            "ID", "EntityID", "Sequence", "Name", "DisplayName", "Description",
            "AutoUpdateDescription", "Type", "Length", "Precision", "Scale",
            "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI",
            "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName",
            "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
            "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
            "__mj_CreatedAt", "__mj_UpdatedAt"
        )
        VALUES
        (
            'e63a9022-9d05-4dd7-b52e-b6d71c61d875',
            'd8b37817-4eb1-414c-9273-5977ab80db63',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63'),
            'ICalUID', 'ICal UID',
            'Lowercase RFC 5545 iCalendar UID (or deterministic hash-keyed form when longer than 255 characters) for cross-mailbox deduplication and CRM Activity timeline correlation.',
            FALSE, 'nvarchar', 510, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search',
            NOW(), NOW()
        );
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM ${mjSchema}."EntityField"
        WHERE "ID" = 'e68a057a-0bb2-4969-a4e5-06a852ee96c2'
           OR ("EntityID" = '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4' AND "Name" = 'ExtensionEntity')
    ) THEN
        INSERT INTO ${mjSchema}."EntityField"
        (
            "ID", "EntityID", "Sequence", "Name", "DisplayName", "Description",
            "AutoUpdateDescription", "Type", "Length", "Precision", "Scale",
            "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI",
            "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName",
            "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView",
            "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType",
            "__mj_CreatedAt", "__mj_UpdatedAt"
        )
        VALUES
        (
            'e68a057a-0bb2-4969-a4e5-06a852ee96c2',
            '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4',
            (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM ${mjSchema}."EntityField" WHERE "EntityID" = '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4'),
            'ExtensionEntity', 'Extension Entity',
            'Optional MemberJunction entity name (e.g. MJ_BizApps_Committees: Meeting Governance) declaring the disjoint IS-A subtype automatically ensured when a Meeting uses this MeetingType.',
            FALSE, 'nvarchar', 510, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search',
            NOW(), NOW()
        );
    END IF;

    IF to_regclass('${mjSchema}."EntityIndex"') IS NOT NULL THEN
        INSERT INTO ${mjSchema}."EntityIndex"
            ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description")
        SELECT '354d392e-27c4-458e-9e00-62ed63f13bb5', 'd8b37817-4eb1-414c-9273-5977ab80db63', 'IX_Meeting_CoreMeetingID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '("CoreMeetingID" IS NOT NULL)', FALSE, 'Database', 'Active', 'Lookup index correlating canonical BizApps Tasks meetings with MJ Core Meetings.'
        WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" WHERE "EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND "Name" = 'IX_Meeting_CoreMeetingID');

        INSERT INTO ${mjSchema}."EntityIndex"
            ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description")
        SELECT '2e37e832-d004-45b5-8261-de2d36936ba6', 'd8b37817-4eb1-414c-9273-5977ab80db63', 'UX_Meeting_SchedulingBookingID', 'BTree', 'NONCLUSTERED', TRUE, FALSE, FALSE, '("SchedulingBookingID" IS NOT NULL)', FALSE, 'Database', 'Active', 'Unique filtered index correlating canonical BizApps Tasks meetings 1:1 with MJ Scheduling bookings.'
        WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" WHERE "EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND "Name" = 'UX_Meeting_SchedulingBookingID');

        INSERT INTO ${mjSchema}."EntityIndex"
            ("ID", "EntityID", "Name", "IndexType", "NativeType", "IsUnique", "IsPrimaryKey", "IsClustered", "FilterDefinition", "HasExpressions", "Source", "Status", "Description")
        SELECT '27be51f6-7219-4002-b506-3e536d30304e', 'd8b37817-4eb1-414c-9273-5977ab80db63', 'IX_Meeting_ICalUID', 'BTree', 'NONCLUSTERED', FALSE, FALSE, FALSE, '("ICalUID" IS NOT NULL)', FALSE, 'Database', 'Active', 'Lookup index correlating canonical BizApps Tasks meetings by lowercase RFC 5545 ICalUID and start timestamp.'
        WHERE NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndex" WHERE "EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND "Name" = 'IX_Meeting_ICalUID');
    END IF;

    IF to_regclass('${mjSchema}."EntityIndexField"') IS NOT NULL THEN
        INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection")
        SELECT '23b83fae-6772-4942-9238-04e6e2dac528', ei."ID", ef."ID", NULL, 1, 'Key', 'ASC'
        FROM ${mjSchema}."EntityIndex" ei
        INNER JOIN ${mjSchema}."EntityField" ef ON ef."EntityID" = ei."EntityID" AND ef."Name" = 'CoreMeetingID'
        WHERE ei."EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei."Name" = 'IX_Meeting_CoreMeetingID'
          AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" f WHERE f."EntityIndexID" = ei."ID" AND f."Sequence" = 1);

        INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection")
        SELECT '02505367-51ab-40f9-bb08-901503c3ef2e', ei."ID", ef."ID", NULL, 1, 'Key', 'ASC'
        FROM ${mjSchema}."EntityIndex" ei
        INNER JOIN ${mjSchema}."EntityField" ef ON ef."EntityID" = ei."EntityID" AND ef."Name" = 'SchedulingBookingID'
        WHERE ei."EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei."Name" = 'UX_Meeting_SchedulingBookingID'
          AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" f WHERE f."EntityIndexID" = ei."ID" AND f."Sequence" = 1);

        INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection")
        SELECT '0276b8a8-02fa-447f-934b-01b0303ec10f', ei."ID", ef."ID", NULL, 1, 'Key', 'ASC'
        FROM ${mjSchema}."EntityIndex" ei
        INNER JOIN ${mjSchema}."EntityField" ef ON ef."EntityID" = ei."EntityID" AND ef."Name" = 'ICalUID'
        WHERE ei."EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei."Name" = 'IX_Meeting_ICalUID'
          AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" f WHERE f."EntityIndexID" = ei."ID" AND f."Sequence" = 1);

        INSERT INTO ${mjSchema}."EntityIndexField" ("ID", "EntityIndexID", "EntityFieldID", "Expression", "Sequence", "Role", "SortDirection")
        SELECT 'a6f448e9-1896-41e0-8f0d-63c3a4f7822e', ei."ID", ef."ID", NULL, 2, 'Key', 'ASC'
        FROM ${mjSchema}."EntityIndex" ei
        INNER JOIN ${mjSchema}."EntityField" ef ON ef."EntityID" = ei."EntityID" AND ef."Name" = 'StartsAt'
        WHERE ei."EntityID" = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei."Name" = 'IX_Meeting_ICalUID'
          AND NOT EXISTS (SELECT 1 FROM ${mjSchema}."EntityIndexField" f WHERE f."EntityIndexID" = ei."ID" AND f."Sequence" = 2);
    END IF;

    UPDATE ${mjSchema}."Entity"
    SET "SubtypeSelector" = '{"Path": "TypeID.ExtensionEntity", "AutoEnsureOnSave": true, "OnSubtypeChange": "Replace", "FoldIntoForm": true}',
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = 'd8b37817-4eb1-414c-9273-5977ab80db63'
      AND ("SubtypeSelector" IS NULL OR "SubtypeSelector" = '');
END $$;

-- ===================== In-Place View Updates (Zero DROP VIEW CASCADE; Preserve reloptions & Existing ACLs) =====================

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_base_view_meta (
    view_name TEXT PRIMARY KEY,
    reloptions TEXT[] NULL,
    had_explicit_acl BOOLEAN NOT NULL DEFAULT FALSE
);
DO $$ BEGIN EXECUTE format('GRANT ALL ON TABLE _tmp_tasks_base_view_meta TO %I', current_user); END $$;
TRUNCATE TABLE _tmp_tasks_base_view_meta;

DO $$
DECLARE
    v_name TEXT;
    v_opts TEXT[];
    v_has_acl BOOLEAN;
BEGIN
    FOREACH v_name IN ARRAY ARRAY['vwMeetingTypes', 'vwMeetings'] LOOP
        SELECT c.reloptions, (c.relacl IS NOT NULL)
        INTO v_opts, v_has_acl
        FROM pg_class c
        INNER JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = '__mj_bizappstasks'
          AND c.relname = v_name
          AND c.relkind = 'v';
        IF FOUND THEN
            INSERT INTO _tmp_tasks_base_view_meta (view_name, reloptions, had_explicit_acl)
            VALUES (v_name, v_opts, v_has_acl);
        END IF;
    END LOOP;
END $$;

CREATE OR REPLACE VIEW __mj_bizappstasks."vwMeetingTypes"
AS SELECT
    m."ID",
    m."Name",
    m."Code",
    m."Description",
    m."IconClass",
    m."DefaultDurationMinutes",
    m."DefaultLocationType",
    m."DefaultVisibility",
    m."AgendaTemplate",
    m."NotesPromptID",
    m."IsActive",
    m."Sequence",
    m."__mj_CreatedAt",
    m."__mj_UpdatedAt",
    m."DefaultMeetingProviderID",
    "MJAIPrompt_NotesPromptID"."Name" AS "NotesPrompt",
    "MJMeetingProvider_DefaultMeetingProviderID"."Name" AS "DefaultMeetingProvider",
    m."ExtensionEntity"
FROM
    __mj_bizappstasks."MeetingType" AS m
LEFT OUTER JOIN
    ${mjSchema}."AIPrompt" AS "MJAIPrompt_NotesPromptID"
  ON
    m."NotesPromptID" = "MJAIPrompt_NotesPromptID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."MeetingProvider" AS "MJMeetingProvider_DefaultMeetingProviderID"
  ON
    m."DefaultMeetingProviderID" = "MJMeetingProvider_DefaultMeetingProviderID"."ID";

DO $$
DECLARE
    v_meta RECORD;
    v_role TEXT;
BEGIN
    SELECT * INTO v_meta FROM _tmp_tasks_base_view_meta WHERE view_name = 'vwMeetingTypes';
    IF FOUND AND v_meta.reloptions IS NOT NULL AND array_length(v_meta.reloptions, 1) > 0 THEN
        EXECUTE 'ALTER VIEW __mj_bizappstasks."vwMeetingTypes" SET (' || array_to_string(v_meta.reloptions, ', ') || ')';
    END IF;
    -- Only apply default SELECT grants on truly fresh installs (NOT FOUND); existing views
    -- already retain their exact implicit or explicit relacl across CREATE OR REPLACE VIEW!
    IF NOT FOUND THEN
        FOREACH v_role IN ARRAY ARRAY['cdp_UI', 'cdp_Developer', 'cdp_Integration'] LOOP
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_role) THEN
                EXECUTE format('GRANT SELECT ON __mj_bizappstasks."vwMeetingTypes" TO %I', v_role);
            END IF;
        END LOOP;
    END IF;
END $$;

CREATE OR REPLACE VIEW __mj_bizappstasks."vwMeetings"
AS SELECT
    m."ID",
    m."Name",
    m."Description",
    m."TypeID",
    m."SeriesID",
    m."OccurrenceStartsAt",
    m."Status",
    m."StartsAt",
    m."EndsAt",
    m."TimeZone",
    m."LocationType",
    m."Location",
    m."VideoMeetingID",
    m."VideoJoinURL",
    m."DialInDetails",
    m."OrganizerPersonID",
    m."Visibility",
    m."ActualStartedAt",
    m."ActualEndedAt",
    m."CancelledAt",
    m."CancellationReason",
    m."VideoRecordingURL",
    m."CreatedByPersonID",
    m."__mj_CreatedAt",
    m."__mj_UpdatedAt",
    m."TranscriptFetchStatus",
    m."TranscriptFetchAttempts",
    m."TranscriptNextRetryAt",
    m."TranscriptLastAttemptAt",
    m."TranscriptLastError",
    m."NotetakerSessionID",
    m."MeetingProviderID",
    "mjBizAppsTasksMeetingType_TypeID"."Name" AS "Type",
    "mjBizAppsTasksMeetingSeries_SeriesID"."Name" AS "Series",
    "mjBizAppsCommonPerson_OrganizerPersonID"."DisplayName" AS "OrganizerPerson",
    "mjBizAppsCommonPerson_CreatedByPersonID"."DisplayName" AS "CreatedByPerson",
    "MJNotetakerSession_NotetakerSessionID"."Title" AS "NotetakerSession",
    "MJMeetingProvider_MeetingProviderID"."Name" AS "MeetingProvider",
    m."CoreMeetingID",
    m."SchedulingBookingID",
    m."ICalUID"
FROM
    __mj_bizappstasks."Meeting" AS m
LEFT OUTER JOIN
    __mj_bizappstasks."MeetingType" AS "mjBizAppsTasksMeetingType_TypeID"
  ON
    m."TypeID" = "mjBizAppsTasksMeetingType_TypeID"."ID"
LEFT OUTER JOIN
    __mj_bizappstasks."MeetingSeries" AS "mjBizAppsTasksMeetingSeries_SeriesID"
  ON
    m."SeriesID" = "mjBizAppsTasksMeetingSeries_SeriesID"."ID"
LEFT OUTER JOIN
    __mj_bizappscommon."Person" AS "mjBizAppsCommonPerson_OrganizerPersonID"
  ON
    m."OrganizerPersonID" = "mjBizAppsCommonPerson_OrganizerPersonID"."ID"
LEFT OUTER JOIN
    __mj_bizappscommon."Person" AS "mjBizAppsCommonPerson_CreatedByPersonID"
  ON
    m."CreatedByPersonID" = "mjBizAppsCommonPerson_CreatedByPersonID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."NotetakerSession" AS "MJNotetakerSession_NotetakerSessionID"
  ON
    m."NotetakerSessionID" = "MJNotetakerSession_NotetakerSessionID"."ID"
LEFT OUTER JOIN
    ${mjSchema}."MeetingProvider" AS "MJMeetingProvider_MeetingProviderID"
  ON
    m."MeetingProviderID" = "MJMeetingProvider_MeetingProviderID"."ID";

DO $$
DECLARE
    v_meta RECORD;
    v_role TEXT;
BEGIN
    SELECT * INTO v_meta FROM _tmp_tasks_base_view_meta WHERE view_name = 'vwMeetings';
    IF FOUND AND v_meta.reloptions IS NOT NULL AND array_length(v_meta.reloptions, 1) > 0 THEN
        EXECUTE 'ALTER VIEW __mj_bizappstasks."vwMeetings" SET (' || array_to_string(v_meta.reloptions, ', ') || ')';
    END IF;
    -- Only apply default SELECT grants on truly fresh installs (NOT FOUND)
    IF NOT FOUND THEN
        FOREACH v_role IN ARRAY ARRAY['cdp_UI', 'cdp_Developer', 'cdp_Integration'] LOOP
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_role) THEN
                EXECUTE format('GRANT SELECT ON __mj_bizappstasks."vwMeetings" TO %I', v_role);
            END IF;
        END LOOP;
    END IF;
END $$;
DROP TABLE IF EXISTS _tmp_tasks_base_view_meta;

-- ===================== Stored Functions (Two-Pass Safe Capture, Zero CASCADE, Exact ACLs & View Security Options) =====================

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_mt_fn_meta (
    fn_name TEXT PRIMARY KEY,
    legacy_args TEXT NULL,
    legacy_oid OID NULL,
    needs_drop BOOLEAN NOT NULL DEFAULT FALSE,
    owner_name NAME NOT NULL,
    has_explicit_acl BOOLEAN NOT NULL DEFAULT FALSE,
    fn_comment TEXT NULL
);

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_mt_fn_grants (
    fn_name TEXT NOT NULL,
    grantor TEXT NOT NULL,
    grantee TEXT NOT NULL,
    is_grantable BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_dep_views (
    depth INTEGER NOT NULL,
    view_oid OID NOT NULL PRIMARY KEY,
    schema_name TEXT NOT NULL,
    view_name TEXT NOT NULL,
    view_def TEXT NOT NULL,
    reloptions TEXT[] NULL,
    owner_name TEXT NOT NULL,
    has_explicit_acl BOOLEAN NOT NULL DEFAULT FALSE,
    view_comment TEXT NULL
);

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_dep_view_grants (
    view_oid OID NOT NULL,
    grantor TEXT NOT NULL,
    grantee TEXT NOT NULL,
    privilege_type TEXT NOT NULL,
    is_grantable BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_dep_col_grants (
    view_oid OID NOT NULL,
    attname TEXT NOT NULL,
    grantor TEXT NOT NULL,
    grantee TEXT NOT NULL,
    privilege_type TEXT NOT NULL,
    is_grantable BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TEMP TABLE IF NOT EXISTS _tmp_tasks_dep_col_comments (
    view_oid OID NOT NULL,
    attname TEXT NOT NULL,
    col_comment TEXT NOT NULL
);

DO $$
DECLARE
    v_tbl TEXT;
BEGIN
    FOREACH v_tbl IN ARRAY ARRAY[
        '_tmp_tasks_mt_fn_meta',
        '_tmp_tasks_mt_fn_grants',
        '_tmp_tasks_dep_views',
        '_tmp_tasks_dep_view_grants',
        '_tmp_tasks_dep_col_grants',
        '_tmp_tasks_dep_col_comments'
    ] LOOP
        EXECUTE format('GRANT ALL ON TABLE %I TO %I', v_tbl, current_user);
        EXECUTE format('TRUNCATE TABLE %I', v_tbl);
    END LOOP;
END $$;

DO $$
DECLARE
    v_mt_legacy CONSTANT TEXT := 'uuid, character varying, character varying, boolean, text, boolean, character varying, boolean, integer, boolean, character varying, boolean, character varying, boolean, text, boolean, uuid, boolean, integer, boolean, uuid';
    v_mt_new CONSTANT TEXT := 'uuid, character varying, character varying, boolean, text, boolean, character varying, boolean, integer, boolean, character varying, boolean, character varying, boolean, text, boolean, uuid, boolean, integer, boolean, uuid, boolean, character varying';
    v_m_legacy CONSTANT TEXT := 'uuid, character varying, boolean, text, boolean, uuid, boolean, uuid, boolean, timestamp with time zone, character varying, timestamp with time zone, timestamp with time zone, character varying, character varying, boolean, character varying, boolean, character varying, boolean, character varying, boolean, character varying, uuid, character varying, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, character varying, boolean, character varying, boolean, uuid, character varying, integer, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, text, boolean, uuid, boolean, uuid';
    v_m_new CONSTANT TEXT := 'uuid, character varying, boolean, text, boolean, uuid, boolean, uuid, boolean, timestamp with time zone, character varying, timestamp with time zone, timestamp with time zone, character varying, character varying, boolean, character varying, boolean, character varying, boolean, character varying, boolean, character varying, uuid, character varying, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, character varying, boolean, character varying, boolean, uuid, character varying, integer, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, text, boolean, uuid, boolean, uuid, boolean, uuid, boolean, uuid, boolean, character varying';
    v_entry RECORD;
    v_oid OID;
    v_needs_drop BOOLEAN;
    v_owner NAME;
    v_has_acl BOOLEAN;
    v_dep RECORD;
    v_acl RECORD;
    v_unsupported TEXT;
BEGIN
    -- Pass 1: Capture metadata & exact ACLs (incl. grantor provenance; matching legacy OR already-upgraded signature for idempotent reapplication!)
    FOR v_entry IN
        SELECT * FROM (VALUES
            ('spCreateMeetingType', v_mt_legacy, v_mt_new),
            ('spUpdateMeetingType', v_mt_legacy, v_mt_new),
            ('spCreateMeeting', v_m_legacy, v_m_new),
            ('spUpdateMeeting', v_m_legacy, v_m_new)
        ) AS t(fn_name, legacy_args, new_args)
    LOOP
        v_oid := to_regprocedure(format('__mj_bizappstasks.%I(%s)', v_entry.fn_name, v_entry.legacy_args));
        v_needs_drop := TRUE;
        IF v_oid IS NULL THEN
            v_oid := to_regprocedure(format('__mj_bizappstasks.%I(%s)', v_entry.fn_name, v_entry.new_args));
            v_needs_drop := FALSE;
        END IF;
        IF v_oid IS NOT NULL THEN
            SELECT pg_get_userbyid(p.proowner), (p.proacl IS NOT NULL)
            INTO v_owner, v_has_acl
            FROM pg_proc p
            WHERE p.oid = v_oid;

            INSERT INTO _tmp_tasks_mt_fn_meta (fn_name, legacy_args, legacy_oid, needs_drop, owner_name, has_explicit_acl, fn_comment)
            VALUES (v_entry.fn_name, CASE WHEN v_needs_drop THEN v_entry.legacy_args ELSE NULL END, CASE WHEN v_needs_drop THEN v_oid ELSE NULL END, v_needs_drop, v_owner, v_has_acl, obj_description(v_oid, 'pg_proc'));

            IF v_has_acl THEN
                FOR v_acl IN
                    SELECT
                        pg_get_userbyid(a.grantor) AS grantor,
                        CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
                        a.is_grantable
                    FROM pg_proc pp
                    CROSS JOIN LATERAL aclexplode(pp.proacl) AS a
                    WHERE pp.oid = v_oid
                      AND a.privilege_type = 'EXECUTE'
                LOOP
                    INSERT INTO _tmp_tasks_mt_fn_grants (fn_name, grantor, grantee, is_grantable)
                    VALUES (v_entry.fn_name, v_acl.grantor, v_acl.grantee, v_acl.is_grantable);
                END LOOP;
            END IF;
        END IF;
    END LOOP;

    -- Pass 1b: Inspect COMPLETE dependency graph (single recursive branch via LATERAL — H-01/H-02!)
    WITH RECURSIVE all_deps(classid, objid) AS (
        SELECT
            CASE WHEN d.classid = 'pg_rewrite'::regclass AND rw.rulename = '_RETURN' THEN 'pg_class'::regclass ELSE d.classid END,
            CASE WHEN d.classid = 'pg_rewrite'::regclass AND rw.rulename = '_RETURN' THEN rw.ev_class ELSE d.objid END
        FROM _tmp_tasks_mt_fn_meta m
        INNER JOIN pg_depend d ON d.refobjid = m.legacy_oid AND d.deptype IN ('n', 'a')
        LEFT JOIN pg_rewrite rw ON d.classid = 'pg_rewrite'::regclass AND rw.oid = d.objid
        WHERE m.needs_drop AND m.legacy_oid IS NOT NULL
        UNION
        SELECT edge.classid, edge.objid
        FROM all_deps ad
        CROSS JOIN LATERAL (
            SELECT
                CASE WHEN d.classid = 'pg_rewrite'::regclass AND rw.rulename = '_RETURN' THEN 'pg_class'::regclass ELSE d.classid END AS classid,
                CASE WHEN d.classid = 'pg_rewrite'::regclass AND rw.rulename = '_RETURN' THEN rw.ev_class ELSE d.objid END AS objid
            FROM pg_depend d
            LEFT JOIN pg_rewrite rw ON d.classid = 'pg_rewrite'::regclass AND rw.oid = d.objid
            WHERE d.refobjid = ad.objid
              AND d.deptype IN ('n', 'a')
              AND NOT (
                  (CASE WHEN d.classid = 'pg_rewrite'::regclass AND rw.rulename = '_RETURN' THEN 'pg_class'::regclass ELSE d.classid END) = ad.classid
                  AND (CASE WHEN d.classid = 'pg_rewrite'::regclass AND rw.rulename = '_RETURN' THEN rw.ev_class ELSE d.objid END) = ad.objid
              )
            UNION ALL
            -- H-02: Catch custom non-_RETURN rewrite rules on dependent views (DROP VIEW RESTRICT would destroy them!)
            SELECT 'pg_rewrite'::regclass AS classid, rw.oid AS objid
            FROM pg_rewrite rw
            WHERE ad.classid = 'pg_class'::regclass
              AND rw.ev_class = ad.objid
              AND rw.rulename <> '_RETURN'
            UNION ALL
            -- Catch composite row pg_type of dependent views
            SELECT 'pg_type'::regclass AS classid, t.oid AS objid
            FROM pg_type t
            WHERE ad.classid = 'pg_class'::regclass
              AND t.typrelid = ad.objid
            UNION ALL
            -- Catch composite array pg_type (view[]) of dependent views
            SELECT 'pg_type'::regclass AS classid, t.oid AS objid
            FROM pg_type t
            WHERE ad.classid = 'pg_type'::regclass
              AND t.typelem = ad.objid
        ) AS edge
    )
    SELECT string_agg(
        format('%s (%s)', pg_describe_object(ad.classid, ad.objid, 0), COALESCE(c.relkind::text, ad.classid::regclass::text)),
        ', '
    )
    INTO v_unsupported
    FROM all_deps ad
    LEFT JOIN pg_class c ON ad.classid = 'pg_class'::regclass AND c.oid = ad.objid
    LEFT JOIN pg_type t ON ad.classid = 'pg_type'::regclass AND t.oid = ad.objid
    WHERE NOT (ad.classid = 'pg_class'::regclass AND c.relkind = 'v')
      AND NOT (
          ad.classid = 'pg_type'::regclass AND (
              t.typrelid IN (SELECT objid FROM all_deps WHERE classid = 'pg_class'::regclass)
              OR t.typelem IN (
                  SELECT t2.oid FROM pg_type t2
                  WHERE t2.typrelid IN (SELECT objid FROM all_deps WHERE classid = 'pg_class'::regclass)
              )
          )
      );

    IF v_unsupported IS NOT NULL THEN
        RAISE EXCEPTION 'Refusing destructive replacement of legacy Meeting/MeetingType functions: unsupported dependent objects exist (%). Drop or migrate them explicitly before applying this migration.', v_unsupported;
    END IF;

    -- Capture ALL dependent plain views across ALL 4 functions with exact topological depth, reloptions, relacl, and column attacl!
    FOR v_dep IN
        WITH RECURSIVE dep_views(depth, view_oid) AS (
            SELECT 1, rw.ev_class
            FROM _tmp_tasks_mt_fn_meta m
            INNER JOIN pg_depend d ON d.refobjid = m.legacy_oid AND d.deptype IN ('n', 'a')
            INNER JOIN pg_rewrite rw ON d.classid = 'pg_rewrite'::regclass AND rw.oid = d.objid AND rw.rulename = '_RETURN'
            INNER JOIN pg_class c ON c.oid = rw.ev_class
            WHERE m.needs_drop AND m.legacy_oid IS NOT NULL AND c.relkind = 'v'
            UNION
            SELECT dv.depth + 1, rw.ev_class
            FROM dep_views dv
            INNER JOIN pg_depend d ON d.refobjid = dv.view_oid AND d.deptype IN ('n', 'a')
            INNER JOIN pg_rewrite rw ON d.classid = 'pg_rewrite'::regclass AND rw.oid = d.objid AND rw.rulename = '_RETURN'
            INNER JOIN pg_class c ON c.oid = rw.ev_class
            WHERE c.relkind = 'v'
              AND rw.ev_class <> dv.view_oid
        )
        SELECT
            MAX(dv.depth) AS depth,
            dv.view_oid,
            n.nspname AS schema_name,
            c.relname AS view_name,
            pg_get_viewdef(dv.view_oid, true) AS view_def,
            c.reloptions AS reloptions,
            pg_get_userbyid(c.relowner) AS owner_name,
            (c.relacl IS NOT NULL) AS has_explicit_acl,
            obj_description(dv.view_oid, 'pg_class') AS view_comment
        FROM dep_views dv
        INNER JOIN pg_class c ON c.oid = dv.view_oid
        INNER JOIN pg_namespace n ON n.oid = c.relnamespace
        GROUP BY dv.view_oid, n.nspname, c.relname, c.reloptions, c.relowner, c.relacl
    LOOP
        INSERT INTO _tmp_tasks_dep_views (depth, view_oid, schema_name, view_name, view_def, reloptions, owner_name, has_explicit_acl, view_comment)
        VALUES (v_dep.depth, v_dep.view_oid, v_dep.schema_name, v_dep.view_name, v_dep.view_def, v_dep.reloptions, v_dep.owner_name, v_dep.has_explicit_acl, v_dep.view_comment);

        INSERT INTO _tmp_tasks_dep_col_comments (view_oid, attname, col_comment)
        SELECT v_dep.view_oid, att.attname, col_description(v_dep.view_oid, att.attnum)
        FROM pg_attribute att
        WHERE att.attrelid = v_dep.view_oid
          AND att.attnum > 0
          AND NOT att.attisdropped
          AND col_description(v_dep.view_oid, att.attnum) IS NOT NULL;

        IF v_dep.has_explicit_acl THEN
            FOR v_acl IN
                SELECT
                    pg_get_userbyid(a.grantor) AS grantor,
                    CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
                    a.privilege_type,
                    a.is_grantable
                FROM pg_class cc
                CROSS JOIN LATERAL aclexplode(cc.relacl) AS a
                WHERE cc.oid = v_dep.view_oid
            LOOP
                INSERT INTO _tmp_tasks_dep_view_grants (view_oid, grantor, grantee, privilege_type, is_grantable)
                VALUES (v_dep.view_oid, v_acl.grantor, v_acl.grantee, v_acl.privilege_type, v_acl.is_grantable);
            END LOOP;
        END IF;

        FOR v_acl IN
            SELECT
                att.attname,
                pg_get_userbyid(a.grantor) AS grantor,
                CASE WHEN a.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,
                a.privilege_type,
                a.is_grantable
            FROM pg_attribute att
            CROSS JOIN LATERAL aclexplode(att.attacl) AS a
            WHERE att.attrelid = v_dep.view_oid
              AND att.attnum > 0
              AND NOT att.attisdropped
              AND att.attacl IS NOT NULL
        LOOP
            INSERT INTO _tmp_tasks_dep_col_grants (view_oid, attname, grantor, grantee, privilege_type, is_grantable)
            VALUES (v_dep.view_oid, v_acl.attname, v_acl.grantor, v_acl.grantee, v_acl.privilege_type, v_acl.is_grantable);
        END LOOP;
    END LOOP;

    -- Pass 2: Drop captured plain views in DESC depth order, then drop ONLY exact legacy function signatures with RESTRICT (ZERO CASCADE)!
    FOR v_dep IN
        SELECT schema_name, view_name
        FROM _tmp_tasks_dep_views
        ORDER BY depth DESC, schema_name ASC, view_name ASC
    LOOP
        EXECUTE format('DROP VIEW IF EXISTS %I.%I RESTRICT', v_dep.schema_name, v_dep.view_name);
    END LOOP;

    FOR v_entry IN SELECT fn_name, legacy_args FROM _tmp_tasks_mt_fn_meta WHERE needs_drop AND legacy_args IS NOT NULL LOOP
        EXECUTE format('DROP FUNCTION IF EXISTS __mj_bizappstasks.%I(%s) RESTRICT', v_entry.fn_name, v_entry.legacy_args);
    END LOOP;
END $$;

CREATE OR REPLACE FUNCTION __mj_bizappstasks."spCreateMeetingType"(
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
    IN p_DefaultMeetingProviderID UUID DEFAULT NULL,
    IN p_ExtensionEntity_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExtensionEntity VARCHAR(255) DEFAULT NULL
)
RETURNS SETOF __mj_bizappstasks."vwMeetingTypes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_bizappstasks."MeetingType"
            (
                "ID", "Name", "Code", "Description", "IconClass",
                "DefaultDurationMinutes", "DefaultLocationType", "DefaultVisibility",
                "AgendaTemplate", "NotesPromptID", "IsActive", "Sequence",
                "DefaultMeetingProviderID", "ExtensionEntity"
            )
        VALUES
            (
                p_ID, p_Name, p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, NULL) END,
                CASE WHEN p_DefaultLocationType_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultLocationType, NULL) END,
                CASE WHEN p_DefaultVisibility_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultVisibility, NULL) END,
                CASE WHEN p_AgendaTemplate_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaTemplate, NULL) END,
                CASE WHEN p_NotesPromptID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotesPromptID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                COALESCE(p_Sequence, 100),
                CASE WHEN p_DefaultMeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultMeetingProviderID, NULL) END,
                CASE WHEN p_ExtensionEntity_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtensionEntity, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_bizappstasks."MeetingType"
            (
                "Name", "Code", "Description", "IconClass",
                "DefaultDurationMinutes", "DefaultLocationType", "DefaultVisibility",
                "AgendaTemplate", "NotesPromptID", "IsActive", "Sequence",
                "DefaultMeetingProviderID", "ExtensionEntity"
            )
        VALUES
            (
                p_Name, p_Code,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_IconClass_Clear = TRUE THEN NULL ELSE COALESCE(p_IconClass, NULL) END,
                CASE WHEN p_DefaultDurationMinutes_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultDurationMinutes, NULL) END,
                CASE WHEN p_DefaultLocationType_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultLocationType, NULL) END,
                CASE WHEN p_DefaultVisibility_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultVisibility, NULL) END,
                CASE WHEN p_AgendaTemplate_Clear = TRUE THEN NULL ELSE COALESCE(p_AgendaTemplate, NULL) END,
                CASE WHEN p_NotesPromptID_Clear = TRUE THEN NULL ELSE COALESCE(p_NotesPromptID, NULL) END,
                COALESCE(p_IsActive, TRUE),
                COALESCE(p_Sequence, 100),
                CASE WHEN p_DefaultMeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultMeetingProviderID, NULL) END,
                CASE WHEN p_ExtensionEntity_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtensionEntity, NULL) END
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_bizappstasks."vwMeetingTypes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION __mj_bizappstasks."spUpdateMeetingType"(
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
    IN p_DefaultMeetingProviderID UUID DEFAULT NULL,
    IN p_ExtensionEntity_Clear BOOLEAN DEFAULT FALSE,
    IN p_ExtensionEntity VARCHAR(255) DEFAULT NULL
)
RETURNS SETOF __mj_bizappstasks."vwMeetingTypes" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_bizappstasks."MeetingType"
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
        "ExtensionEntity" = CASE WHEN p_ExtensionEntity_Clear = TRUE THEN NULL ELSE COALESCE(p_ExtensionEntity, "ExtensionEntity") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_bizappstasks."vwMeetingTypes" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_bizappstasks."vwMeetingTypes" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION __mj_bizappstasks."spCreateMeeting"(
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
    IN p_MeetingProviderID UUID DEFAULT NULL,
    IN p_CoreMeetingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CoreMeetingID UUID DEFAULT NULL,
    IN p_SchedulingBookingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SchedulingBookingID UUID DEFAULT NULL,
    IN p_ICalUID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ICalUID VARCHAR(255) DEFAULT NULL
)
RETURNS SETOF __mj_bizappstasks."vwMeetings" AS
$$
DECLARE
    p___mj_InsertedID UUID;
    v_norm_ical VARCHAR(255) := CASE WHEN p_ICalUID_Clear = TRUE THEN NULL ELSE NULLIF(translate(btrim(p_ICalUID, E' \t\r\n'), 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', 'abcdefghijklmnopqrstuvwxyz'), '') END;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_bizappstasks."Meeting"
            (
                "ID", "Name", "Description", "TypeID", "SeriesID", "OccurrenceStartsAt",
                "Status", "StartsAt", "EndsAt", "TimeZone", "LocationType", "Location",
                "VideoMeetingID", "VideoJoinURL", "DialInDetails", "OrganizerPersonID",
                "Visibility", "ActualStartedAt", "ActualEndedAt", "CancelledAt",
                "CancellationReason", "VideoRecordingURL", "CreatedByPersonID",
                "TranscriptFetchStatus", "TranscriptFetchAttempts", "TranscriptNextRetryAt",
                "TranscriptLastAttemptAt", "TranscriptLastError", "NotetakerSessionID",
                "MeetingProviderID", "CoreMeetingID", "SchedulingBookingID", "ICalUID"
            )
        VALUES
            (
                p_ID, p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, NULL) END,
                CASE WHEN p_OccurrenceStartsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurrenceStartsAt, NULL) END,
                COALESCE(p_Status, 'Scheduled'),
                p_StartsAt, p_EndsAt, p_TimeZone,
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
                CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, NULL) END,
                CASE WHEN p_CoreMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_CoreMeetingID, NULL) END,
                CASE WHEN p_SchedulingBookingID_Clear = TRUE THEN NULL ELSE COALESCE(p_SchedulingBookingID, NULL) END,
                v_norm_ical
            ) RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_bizappstasks."Meeting"
            (
                "Name", "Description", "TypeID", "SeriesID", "OccurrenceStartsAt",
                "Status", "StartsAt", "EndsAt", "TimeZone", "LocationType", "Location",
                "VideoMeetingID", "VideoJoinURL", "DialInDetails", "OrganizerPersonID",
                "Visibility", "ActualStartedAt", "ActualEndedAt", "CancelledAt",
                "CancellationReason", "VideoRecordingURL", "CreatedByPersonID",
                "TranscriptFetchStatus", "TranscriptFetchAttempts", "TranscriptNextRetryAt",
                "TranscriptLastAttemptAt", "TranscriptLastError", "NotetakerSessionID",
                "MeetingProviderID", "CoreMeetingID", "SchedulingBookingID", "ICalUID"
            )
        VALUES
            (
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, NULL) END,
                CASE WHEN p_TypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_TypeID, NULL) END,
                CASE WHEN p_SeriesID_Clear = TRUE THEN NULL ELSE COALESCE(p_SeriesID, NULL) END,
                CASE WHEN p_OccurrenceStartsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurrenceStartsAt, NULL) END,
                COALESCE(p_Status, 'Scheduled'),
                p_StartsAt, p_EndsAt, p_TimeZone,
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
                CASE WHEN p_MeetingProviderID_Clear = TRUE THEN NULL ELSE COALESCE(p_MeetingProviderID, NULL) END,
                CASE WHEN p_CoreMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_CoreMeetingID, NULL) END,
                CASE WHEN p_SchedulingBookingID_Clear = TRUE THEN NULL ELSE COALESCE(p_SchedulingBookingID, NULL) END,
                v_norm_ical
            ) RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_bizappstasks."vwMeetings" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION __mj_bizappstasks."spUpdateMeeting"(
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
    IN p_MeetingProviderID UUID DEFAULT NULL,
    IN p_CoreMeetingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CoreMeetingID UUID DEFAULT NULL,
    IN p_SchedulingBookingID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SchedulingBookingID UUID DEFAULT NULL,
    IN p_ICalUID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ICalUID VARCHAR(255) DEFAULT NULL
)
RETURNS SETOF __mj_bizappstasks."vwMeetings" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_bizappstasks."Meeting"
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
        "CoreMeetingID" = CASE WHEN p_CoreMeetingID_Clear = TRUE THEN NULL ELSE COALESCE(p_CoreMeetingID, "CoreMeetingID") END,
        "SchedulingBookingID" = CASE WHEN p_SchedulingBookingID_Clear = TRUE THEN NULL ELSE COALESCE(p_SchedulingBookingID, "SchedulingBookingID") END,
        "ICalUID" = CASE WHEN p_ICalUID_Clear = TRUE THEN NULL ELSE COALESCE(NULLIF(translate(btrim(p_ICalUID, E' \t\r\n'), 'ABCDEFGHIJKLMNOPQRSTUVWXYZ', 'abcdefghijklmnopqrstuvwxyz'), ''), "ICalUID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;

    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT * FROM __mj_bizappstasks."vwMeetings" WHERE 1=0;
    ELSE
        RETURN QUERY SELECT * FROM __mj_bizappstasks."vwMeetings" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Restore prior owners, revoke PUBLIC execute, restore exact ACLs (never reinstating withheld grants), and restore dependent views with reloptions & column grants
DO $$
DECLARE
    v_mt_new CONSTANT TEXT := 'uuid, character varying, character varying, boolean, text, boolean, character varying, boolean, integer, boolean, character varying, boolean, character varying, boolean, text, boolean, uuid, boolean, integer, boolean, uuid, boolean, character varying';
    v_m_new CONSTANT TEXT := 'uuid, character varying, boolean, text, boolean, uuid, boolean, uuid, boolean, timestamp with time zone, character varying, timestamp with time zone, timestamp with time zone, character varying, character varying, boolean, character varying, boolean, character varying, boolean, character varying, boolean, character varying, uuid, character varying, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, character varying, boolean, character varying, boolean, uuid, character varying, integer, boolean, timestamp with time zone, boolean, timestamp with time zone, boolean, text, boolean, uuid, boolean, uuid, boolean, uuid, boolean, uuid, boolean, character varying';
    v_entry RECORD;
    v_sig TEXT;
    v_meta RECORD;
    v_grant RECORD;
    v_grantee TEXT;
    v_cur_acl RECORD;
    v_new_oid OID;
    v_found BOOLEAN;
    v_dep RECORD;
    v_vgrant RECORD;
    v_cgrant RECORD;
    v_opts TEXT;
BEGIN
    FOR v_entry IN
        SELECT * FROM (VALUES
            ('spCreateMeetingType', v_mt_new, ARRAY['cdp_Developer', 'cdp_Integration']),
            ('spUpdateMeetingType', v_mt_new, ARRAY['cdp_Developer', 'cdp_Integration']),
            ('spCreateMeeting', v_m_new, ARRAY['cdp_UI']),
            ('spUpdateMeeting', v_m_new, ARRAY['cdp_UI', 'cdp_Developer', 'cdp_Integration'])
        ) AS t(fn_name, new_args, std_roles)
    LOOP
        v_sig := format('__mj_bizappstasks.%I(%s)', v_entry.fn_name, v_entry.new_args);

        SELECT * INTO v_meta FROM _tmp_tasks_mt_fn_meta WHERE fn_name = v_entry.fn_name;
        v_found := FOUND;
        IF v_found AND v_meta.owner_name IS NOT NULL THEN
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_meta.owner_name) THEN
                EXECUTE format('ALTER FUNCTION %s OWNER TO %I', v_sig, v_meta.owner_name);
            END IF;
        END IF;

        -- H-01b/M-01: Strip PUBLIC + ANY creation-time inherited or prior delegated grants cleanly with CASCADE!
        EXECUTE 'REVOKE ALL ON FUNCTION ' || v_sig || ' FROM PUBLIC CASCADE';
        v_new_oid := to_regprocedure(v_sig)::oid;
        FOR v_cur_acl IN
            SELECT DISTINCT pg_get_userbyid(a.grantee) AS grantee
            FROM pg_proc pp
            CROSS JOIN LATERAL aclexplode(COALESCE(pp.proacl, ARRAY[]::aclitem[])) AS a
            WHERE pp.oid = v_new_oid
              AND a.grantee <> 0
              AND a.grantee <> pp.proowner
        LOOP
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_cur_acl.grantee) THEN
                EXECUTE format('REVOKE ALL ON FUNCTION %s FROM %I CASCADE', v_sig, v_cur_acl.grantee);
            END IF;
        END LOOP;

        IF v_found AND v_meta.has_explicit_acl THEN
            EXECUTE format('REVOKE ALL ON FUNCTION %s FROM %I CASCADE', v_sig, v_meta.owner_name);
            FOR v_grant IN
                WITH RECURSIVE distinct_grants AS (
                    SELECT grantor, grantee, BOOL_OR(is_grantable) AS is_grantable
                    FROM _tmp_tasks_mt_fn_grants
                    WHERE fn_name = v_entry.fn_name
                    GROUP BY grantor, grantee
                ),
                grant_tree(grantor, grantee, is_grantable, depth, path) AS (
                    SELECT dg.grantor, dg.grantee, dg.is_grantable, 0, ARRAY[dg.grantor, dg.grantee]
                    FROM distinct_grants dg
                    WHERE dg.grantor = v_meta.owner_name::text
                    UNION ALL
                    SELECT dg.grantor, dg.grantee, dg.is_grantable, gt.depth + 1, gt.path || dg.grantee
                    FROM grant_tree gt
                    INNER JOIN distinct_grants dg ON dg.grantor = gt.grantee AND gt.is_grantable
                    WHERE NOT (dg.grantee = ANY(gt.path))
                )
                SELECT
                    dg.grantor,
                    dg.grantee,
                    dg.is_grantable,
                    COALESCE(MIN(gt.depth), 999999) AS depth
                FROM distinct_grants dg
                LEFT JOIN grant_tree gt ON gt.grantor = dg.grantor AND gt.grantee = dg.grantee
                GROUP BY dg.grantor, dg.grantee, dg.is_grantable
                ORDER BY COALESCE(MIN(gt.depth), 999999) ASC, dg.is_grantable DESC, dg.grantor ASC, dg.grantee ASC
            LOOP
                DECLARE
                    v_prev_role TEXT := current_user;
                    v_switched BOOLEAN := FALSE;
                BEGIN
                    IF v_grant.grantor <> current_user THEN
                        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_grant.grantor) THEN
                            RAISE EXCEPTION 'Cannot restore EXECUTE grant on % from missing grantor role %', v_sig, v_grant.grantor;
                        END IF;
                        BEGIN
                            EXECUTE format('SET LOCAL ROLE %I', v_grant.grantor);
                            v_switched := TRUE;
                        EXCEPTION WHEN insufficient_privilege THEN
                            RAISE EXCEPTION 'Cannot restore grant provenance on % from grantor %: current role % cannot SET LOCAL ROLE', v_sig, v_grant.grantor, current_user;
                        END;
                    END IF;
                    IF v_grant.grantee = 'PUBLIC' THEN
                        EXECUTE format(
                            'GRANT EXECUTE ON FUNCTION %s TO PUBLIC%s',
                            v_sig,
                            CASE WHEN v_grant.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
                        );
                    ELSIF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_grant.grantee) THEN
                        EXECUTE format(
                            'GRANT EXECUTE ON FUNCTION %s TO %I%s',
                            v_sig,
                            v_grant.grantee,
                            CASE WHEN v_grant.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
                        );
                    END IF;
                    IF v_switched THEN
                        EXECUTE format('SET LOCAL ROLE %I', v_prev_role);
                    END IF;
                END;
            END LOOP;
        ELSIF v_found THEN
            -- Legacy function existed with implicit default ACL (proacl IS NULL => owner + PUBLIC EXECUTE)
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_meta.owner_name) THEN
                EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO %I', v_sig, v_meta.owner_name);
            END IF;
            EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO PUBLIC', v_sig);
        ELSE
            FOREACH v_grantee IN ARRAY v_entry.std_roles LOOP
                IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_grantee) THEN
                    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO %I', v_sig, v_grantee);
                END IF;
            END LOOP;
        END IF;
        IF v_found AND v_meta.fn_comment IS NOT NULL THEN
            EXECUTE format('COMMENT ON FUNCTION %s IS %L', v_sig, v_meta.fn_comment);
        END IF;
    END LOOP;

    -- Pass 5: Restore ALL captured plain views in ASC depth order with reloptions, owner, exact relacl, column attacl & comments!
    FOR v_dep IN
        SELECT view_oid, schema_name, view_name, view_def, reloptions, owner_name, has_explicit_acl, view_comment
        FROM _tmp_tasks_dep_views
        ORDER BY depth ASC, schema_name ASC, view_name ASC
    LOOP
        v_opts := CASE
            WHEN v_dep.reloptions IS NOT NULL AND array_length(v_dep.reloptions, 1) > 0
                THEN ' WITH (' || array_to_string(v_dep.reloptions, ', ') || ')'
            ELSE ''
        END;
        EXECUTE format('CREATE OR REPLACE VIEW %I.%I%s AS %s', v_dep.schema_name, v_dep.view_name, v_opts, v_dep.view_def);
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_dep.owner_name) THEN
            EXECUTE format('ALTER VIEW %I.%I OWNER TO %I', v_dep.schema_name, v_dep.view_name, v_dep.owner_name);
        END IF;

        -- H-03: ALWAYS strip PUBLIC + creation-time inherited ALTER DEFAULT PRIVILEGES grants on EVERY recreated view
        -- (even when legacy view had relacl IS NULL or column-only grants!)
        EXECUTE format('REVOKE ALL ON %I.%I FROM PUBLIC CASCADE', v_dep.schema_name, v_dep.view_name);
        FOR v_cur_acl IN
            SELECT DISTINCT pg_get_userbyid(a.grantee) AS grantee
            FROM pg_class cc
            INNER JOIN pg_namespace nn ON nn.oid = cc.relnamespace
            CROSS JOIN LATERAL aclexplode(COALESCE(cc.relacl, ARRAY[]::aclitem[])) AS a
            WHERE nn.nspname = v_dep.schema_name
              AND cc.relname = v_dep.view_name
              AND a.grantee <> 0
              AND a.grantee <> cc.relowner
        LOOP
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_cur_acl.grantee) THEN
                EXECUTE format('REVOKE ALL ON %I.%I FROM %I CASCADE', v_dep.schema_name, v_dep.view_name, v_cur_acl.grantee);
            END IF;
        END LOOP;

        IF v_dep.has_explicit_acl THEN
            -- H-03: Unconditionally revoke ALL privileges from owner first so partial owner revocations (e.g. SELECT only) stay revoked!
            EXECUTE format('REVOKE ALL ON %I.%I FROM %I CASCADE', v_dep.schema_name, v_dep.view_name, v_dep.owner_name);
            FOR v_vgrant IN
                WITH RECURSIVE distinct_vgrants AS (
                    SELECT grantor, grantee, privilege_type, BOOL_OR(is_grantable) AS is_grantable
                    FROM _tmp_tasks_dep_view_grants
                    WHERE view_oid = v_dep.view_oid
                    GROUP BY grantor, grantee, privilege_type
                ),
                vgrant_tree(grantor, grantee, privilege_type, is_grantable, depth, path) AS (
                    SELECT dg.grantor, dg.grantee, dg.privilege_type, dg.is_grantable, 0, ARRAY[dg.grantor, dg.grantee]
                    FROM distinct_vgrants dg
                    WHERE dg.grantor = v_dep.owner_name
                    UNION ALL
                    SELECT dg.grantor, dg.grantee, dg.privilege_type, dg.is_grantable, gt.depth + 1, gt.path || dg.grantee
                    FROM vgrant_tree gt
                    INNER JOIN distinct_vgrants dg
                        ON dg.privilege_type = gt.privilege_type
                       AND dg.grantor = gt.grantee
                       AND gt.is_grantable
                    WHERE NOT (dg.grantee = ANY(gt.path))
                )
                SELECT
                    dg.grantor,
                    dg.grantee,
                    dg.privilege_type,
                    dg.is_grantable,
                    COALESCE(MIN(gt.depth), 999999) AS depth
                FROM distinct_vgrants dg
                LEFT JOIN vgrant_tree gt
                    ON gt.grantor = dg.grantor
                   AND gt.grantee = dg.grantee
                   AND gt.privilege_type = dg.privilege_type
                GROUP BY dg.grantor, dg.grantee, dg.privilege_type, dg.is_grantable
                ORDER BY COALESCE(MIN(gt.depth), 999999) ASC, dg.is_grantable DESC, dg.grantor ASC, dg.grantee ASC, dg.privilege_type ASC
            LOOP
                DECLARE
                    v_prev_role TEXT := current_user;
                    v_switched BOOLEAN := FALSE;
                BEGIN
                    IF v_vgrant.grantor <> current_user THEN
                        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_vgrant.grantor) THEN
                            RAISE EXCEPTION 'Cannot restore % grant on %.% from missing grantor role %', v_vgrant.privilege_type, v_dep.schema_name, v_dep.view_name, v_vgrant.grantor;
                        END IF;
                        BEGIN
                            EXECUTE format('SET LOCAL ROLE %I', v_vgrant.grantor);
                            v_switched := TRUE;
                        EXCEPTION WHEN insufficient_privilege THEN
                            RAISE EXCEPTION 'Cannot restore view grant provenance on %.% from grantor %: current role % cannot SET LOCAL ROLE', v_dep.schema_name, v_dep.view_name, v_vgrant.grantor, current_user;
                        END;
                    END IF;
                    IF v_vgrant.grantee = 'PUBLIC' THEN
                        EXECUTE format(
                            'GRANT %s ON %I.%I TO PUBLIC%s',
                            v_vgrant.privilege_type,
                            v_dep.schema_name,
                            v_dep.view_name,
                            CASE WHEN v_vgrant.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
                        );
                    ELSIF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_vgrant.grantee) THEN
                        EXECUTE format(
                            'GRANT %s ON %I.%I TO %I%s',
                            v_vgrant.privilege_type,
                            v_dep.schema_name,
                            v_dep.view_name,
                            v_vgrant.grantee,
                            CASE WHEN v_vgrant.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
                        );
                    END IF;
                    IF v_switched THEN
                        EXECUTE format('SET LOCAL ROLE %I', v_prev_role);
                    END IF;
                END;
            END LOOP;
        ELSE
            -- M-01: Restore implicit owner privilege baseline independently of restrictive creation-time ALTER DEFAULT PRIVILEGES!
            IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_dep.owner_name) THEN
                EXECUTE format('GRANT ALL ON %I.%I TO %I', v_dep.schema_name, v_dep.view_name, v_dep.owner_name);
            END IF;
        END IF;
        FOR v_cgrant IN
            WITH RECURSIVE distinct_cgrants AS (
                SELECT attname, grantor, grantee, privilege_type, BOOL_OR(is_grantable) AS is_grantable
                FROM _tmp_tasks_dep_col_grants
                WHERE view_oid = v_dep.view_oid
                GROUP BY attname, grantor, grantee, privilege_type
            ),
            cgrant_tree(attname, grantor, grantee, privilege_type, is_grantable, depth, path) AS (
                SELECT dg.attname, dg.grantor, dg.grantee, dg.privilege_type, dg.is_grantable, 0, ARRAY[dg.grantor, dg.grantee]
                FROM distinct_cgrants dg
                WHERE dg.grantor = v_dep.owner_name
                   OR EXISTS (
                       SELECT 1 FROM _tmp_tasks_dep_view_grants vg
                       WHERE vg.view_oid = v_dep.view_oid
                         AND vg.grantee = dg.grantor
                         AND vg.privilege_type = dg.privilege_type
                         AND vg.is_grantable
                   )
                UNION ALL
                SELECT dg.attname, dg.grantor, dg.grantee, dg.privilege_type, dg.is_grantable, gt.depth + 1, gt.path || dg.grantee
                FROM cgrant_tree gt
                INNER JOIN distinct_cgrants dg
                    ON dg.attname = gt.attname
                   AND dg.privilege_type = gt.privilege_type
                   AND dg.grantor = gt.grantee
                   AND gt.is_grantable
                WHERE NOT (dg.grantee = ANY(gt.path))
            )
            SELECT
                dg.attname,
                dg.grantor,
                dg.grantee,
                dg.privilege_type,
                dg.is_grantable,
                COALESCE(MIN(gt.depth), 999999) AS depth
            FROM distinct_cgrants dg
            LEFT JOIN cgrant_tree gt
                ON gt.attname = dg.attname
               AND gt.grantor = dg.grantor
               AND gt.grantee = dg.grantee
               AND gt.privilege_type = dg.privilege_type
            GROUP BY dg.attname, dg.grantor, dg.grantee, dg.privilege_type, dg.is_grantable
            ORDER BY COALESCE(MIN(gt.depth), 999999) ASC, dg.is_grantable DESC, dg.grantor ASC, dg.grantee ASC, dg.attname ASC, dg.privilege_type ASC
        LOOP
            DECLARE
                v_prev_role TEXT := current_user;
                v_switched BOOLEAN := FALSE;
            BEGIN
                IF v_cgrant.grantor <> current_user THEN
                    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_cgrant.grantor) THEN
                        RAISE EXCEPTION 'Cannot restore column grant on %.%.% from missing grantor role %', v_dep.schema_name, v_dep.view_name, v_cgrant.attname, v_cgrant.grantor;
                    END IF;
                    BEGIN
                        EXECUTE format('SET LOCAL ROLE %I', v_cgrant.grantor);
                        v_switched := TRUE;
                    EXCEPTION WHEN insufficient_privilege THEN
                        RAISE EXCEPTION 'Cannot restore column grant provenance on %.%.% from grantor %: current role % cannot SET LOCAL ROLE', v_dep.schema_name, v_dep.view_name, v_cgrant.attname, v_cgrant.grantor, current_user;
                    END;
                END IF;
                IF v_cgrant.grantee = 'PUBLIC' THEN
                    EXECUTE format(
                        'GRANT %s (%I) ON %I.%I TO PUBLIC%s',
                        v_cgrant.privilege_type,
                        v_cgrant.attname,
                        v_dep.schema_name,
                        v_dep.view_name,
                        CASE WHEN v_cgrant.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
                    );
                ELSIF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = v_cgrant.grantee) THEN
                    EXECUTE format(
                        'GRANT %s (%I) ON %I.%I TO %I%s',
                        v_cgrant.privilege_type,
                        v_cgrant.attname,
                        v_dep.schema_name,
                        v_dep.view_name,
                        v_cgrant.grantee,
                        CASE WHEN v_cgrant.is_grantable THEN ' WITH GRANT OPTION' ELSE '' END
                    );
                END IF;
                IF v_switched THEN
                    EXECUTE format('SET LOCAL ROLE %I', v_prev_role);
                END IF;
            END;
        END LOOP;
        -- L-01: Restore captured dependent view & column comments
        IF v_dep.view_comment IS NOT NULL THEN
            EXECUTE format('COMMENT ON VIEW %I.%I IS %L', v_dep.schema_name, v_dep.view_name, v_dep.view_comment);
        END IF;
        FOR v_cur_acl IN
            SELECT attname, col_comment
            FROM _tmp_tasks_dep_col_comments
            WHERE view_oid = v_dep.view_oid
        LOOP
            EXECUTE format('COMMENT ON COLUMN %I.%I.%I IS %L', v_dep.schema_name, v_dep.view_name, v_cur_acl.attname, v_cur_acl.col_comment);
        END LOOP;
    END LOOP;
END $$;

DROP TABLE IF EXISTS _tmp_tasks_mt_fn_meta;
DROP TABLE IF EXISTS _tmp_tasks_mt_fn_grants;
DROP TABLE IF EXISTS _tmp_tasks_dep_views;
DROP TABLE IF EXISTS _tmp_tasks_dep_view_grants;
DROP TABLE IF EXISTS _tmp_tasks_dep_col_grants;
DROP TABLE IF EXISTS _tmp_tasks_dep_col_comments;
