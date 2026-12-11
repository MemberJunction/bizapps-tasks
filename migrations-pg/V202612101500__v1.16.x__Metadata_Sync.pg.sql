-- @mj-pg-provenance: split-bake v1 source=V202612101500__v1.16.x__Metadata_Sync.sql source-sha256=ca21c4c7f4047946ae236cc09b055c222a4b317541003ef4124ce4da9c8c28cb mode=needs-hand-rebaked
-- =============================================================================
-- PostgreSQL counterpart of V202612101500__v1.16.x__Metadata_Sync.sql
-- =============================================================================
-- Same records as the T-SQL file in idempotent upsert blocks, with PostgreSQL
-- SQL for the 3 Work Report RLS filters and 5 Time Tracking queries, plus
-- lowercase SchemaName normalization for the 10 legacy Meetings entities.
-- =============================================================================

SET standard_conforming_strings = on;

-- -----------------------------------------------------------------------------
-- MJ: Authorizations (metadata/authorizations/.tasks-authorizations.json — 3 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Authorization" WHERE "ID" = 'A1B2C3D4-2222-4A22-8222-222222222201'::uuid OR ("Name" = 'Tasks')) THEN
        INSERT INTO ${mjSchema}."Authorization" ("ID", "Name", "ParentID", "IsActive", "UseAuditLog", "Description")
        VALUES ('A1B2C3D4-2222-4A22-8222-222222222201'::uuid, 'Tasks', NULL, TRUE, TRUE, 'Parent authorization for BizApps Tasks administrative and management permissions.');
    ELSE
        UPDATE ${mjSchema}."Authorization"
        SET "Name" = 'Tasks',
            "ParentID" = NULL,
            "IsActive" = TRUE,
            "UseAuditLog" = TRUE,
            "Description" = 'Parent authorization for BizApps Tasks administrative and management permissions.'
        WHERE "ID" = 'A1B2C3D4-2222-4A22-8222-222222222201'::uuid OR ("Name" = 'Tasks');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Authorization" WHERE "ID" = 'A1B2C3D4-2222-4A22-8222-222222222202'::uuid OR ("Name" = 'Manage Time Entries')) THEN
        INSERT INTO ${mjSchema}."Authorization" ("ID", "Name", "ParentID", "IsActive", "UseAuditLog", "Description")
        VALUES ('A1B2C3D4-2222-4A22-8222-222222222202'::uuid, 'Manage Time Entries', (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), TRUE, TRUE, 'Allows logging, editing, or deleting TaskTimeEntry rows and starting or stopping TaskTimer rows on behalf of any person.');
    ELSE
        UPDATE ${mjSchema}."Authorization"
        SET "Name" = 'Manage Time Entries',
            "ParentID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "IsActive" = TRUE,
            "UseAuditLog" = TRUE,
            "Description" = 'Allows logging, editing, or deleting TaskTimeEntry rows and starting or stopping TaskTimer rows on behalf of any person.'
        WHERE "ID" = 'A1B2C3D4-2222-4A22-8222-222222222202'::uuid OR ("Name" = 'Manage Time Entries');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Authorization" WHERE "ID" = 'A1B2C3D4-2222-4A22-8222-222222222203'::uuid OR ("Name" = 'Manage Timesheets')) THEN
        INSERT INTO ${mjSchema}."Authorization" ("ID", "Name", "ParentID", "IsActive", "UseAuditLog", "Description")
        VALUES ('A1B2C3D4-2222-4A22-8222-222222222203'::uuid, 'Manage Timesheets', (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), TRUE, TRUE, 'Allows submitting or withdrawing timesheets on behalf of any person, reopening Approved timesheets, and managing TimeApprover and TimesheetSchedule rules.');
    ELSE
        UPDATE ${mjSchema}."Authorization"
        SET "Name" = 'Manage Timesheets',
            "ParentID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "IsActive" = TRUE,
            "UseAuditLog" = TRUE,
            "Description" = 'Allows submitting or withdrawing timesheets on behalf of any person, reopening Approved timesheets, and managing TimeApprover and TimesheetSchedule rules.'
        WHERE "ID" = 'A1B2C3D4-2222-4A22-8222-222222222203'::uuid OR ("Name" = 'Manage Timesheets');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Authorization Roles (metadata/authorization-roles/.tasks-authorization-roles.json — 4 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."AuthorizationRole" WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333301'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1) AND "Type" = 'Allow')) THEN
        INSERT INTO ${mjSchema}."AuthorizationRole" ("ID", "AuthorizationID", "RoleID", "Type")
        VALUES ('A1B2C3D4-3333-4A33-8333-333333333301'::uuid, (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1), (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1), 'Allow');
    ELSE
        UPDATE ${mjSchema}."AuthorizationRole"
        SET "AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1),
            "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1),
            "Type" = 'Allow'
        WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333301'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1) AND "Type" = 'Allow');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."AuthorizationRole" WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333302'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1) AND "Type" = 'Allow')) THEN
        INSERT INTO ${mjSchema}."AuthorizationRole" ("ID", "AuthorizationID", "RoleID", "Type")
        VALUES ('A1B2C3D4-3333-4A33-8333-333333333302'::uuid, (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1), (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1), 'Allow');
    ELSE
        UPDATE ${mjSchema}."AuthorizationRole"
        SET "AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1),
            "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1),
            "Type" = 'Allow'
        WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333302'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Time Entries') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1) AND "Type" = 'Allow');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."AuthorizationRole" WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333303'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1) AND "Type" = 'Allow')) THEN
        INSERT INTO ${mjSchema}."AuthorizationRole" ("ID", "AuthorizationID", "RoleID", "Type")
        VALUES ('A1B2C3D4-3333-4A33-8333-333333333303'::uuid, (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1), (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1), 'Allow');
    ELSE
        UPDATE ${mjSchema}."AuthorizationRole"
        SET "AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1),
            "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1),
            "Type" = 'Allow'
        WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333303'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1) AND "Type" = 'Allow');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."AuthorizationRole" WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333304'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1) AND "Type" = 'Allow')) THEN
        INSERT INTO ${mjSchema}."AuthorizationRole" ("ID", "AuthorizationID", "RoleID", "Type")
        VALUES ('A1B2C3D4-3333-4A33-8333-333333333304'::uuid, (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1), (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1), 'Allow');
    ELSE
        UPDATE ${mjSchema}."AuthorizationRole"
        SET "AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1),
            "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1),
            "Type" = 'Allow'
        WHERE "ID" = 'A1B2C3D4-3333-4A33-8333-333333333304'::uuid OR ("AuthorizationID" = (SELECT "ID" FROM ${mjSchema}."Authorization" WHERE LOWER("Name") = LOWER('Manage Timesheets') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1) AND "Type" = 'Allow');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Row Level Security Filters (metadata/row-level-security-filters/.work-report-rls-filters.json — 3 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RowLevelSecurityFilter" WHERE "ID" = 'DC505938-81AC-4EFF-A6FF-99BFB5B11018'::uuid OR ("Name" = 'UI: Work Reports - Author or Supervisor Chain')) THEN
        INSERT INTO ${mjSchema}."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText")
        VALUES ('DC505938-81AC-4EFF-A6FF-99BFB5B11018'::uuid, 'UI: Work Reports - Author or Supervisor Chain', 'Restricts Work Report reads and updates to the report author (via LinkedUserID or unlinked email fallback), their supervisor chain (MJ: Employees.SupervisorID up to 3 levels), or administrative roles (Owner, System Administrator, Administrator, Admin, Administration).', '("PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid WHERE p."LinkedUserID" = u."ID" OR u."LinkedEntityRecordID" = p."ID"::text OR (p."LinkedUserID" IS NULL AND LOWER(p."Email") = LOWER(u."Email"))) OR "PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p LEFT JOIN ${mjSchema}."User" au ON au."ID" = p."LinkedUserID" OR au."LinkedEntityRecordID" = p."ID"::text INNER JOIN ${mjSchema}."Employee" emp ON emp."ID" = au."EmployeeID" OR LOWER(emp."Email") = LOWER(COALESCE(au."Email", CASE WHEN p."LinkedUserID" IS NULL THEN p."Email" ELSE NULL END)) INNER JOIN ${mjSchema}."Employee" sup ON sup."Active" = TRUE INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (u."EmployeeID" = sup."ID" OR LOWER(u."Email") = LOWER(sup."Email")) LEFT JOIN ${mjSchema}."Employee" mgr1 ON mgr1."ID" = emp."SupervisorID" LEFT JOIN ${mjSchema}."Employee" mgr2 ON mgr2."ID" = mgr1."SupervisorID" WHERE emp."SupervisorID" = sup."ID" OR mgr1."SupervisorID" = sup."ID" OR mgr2."SupervisorID" = sup."ID") OR EXISTS (SELECT 1 FROM ${mjSchema}."User" u LEFT JOIN ${mjSchema}."UserRole" ur ON ur."UserID" = u."ID" LEFT JOIN ${mjSchema}."Role" r ON r."ID" = ur."RoleID" WHERE u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (BTRIM(u."Type") = ''Owner'' OR r."Name" IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration''))))');
    ELSE
        UPDATE ${mjSchema}."RowLevelSecurityFilter"
        SET "Name" = 'UI: Work Reports - Author or Supervisor Chain',
            "Description" = 'Restricts Work Report reads and updates to the report author (via LinkedUserID or unlinked email fallback), their supervisor chain (MJ: Employees.SupervisorID up to 3 levels), or administrative roles (Owner, System Administrator, Administrator, Admin, Administration).',
            "FilterText" = '("PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid WHERE p."LinkedUserID" = u."ID" OR u."LinkedEntityRecordID" = p."ID"::text OR (p."LinkedUserID" IS NULL AND LOWER(p."Email") = LOWER(u."Email"))) OR "PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p LEFT JOIN ${mjSchema}."User" au ON au."ID" = p."LinkedUserID" OR au."LinkedEntityRecordID" = p."ID"::text INNER JOIN ${mjSchema}."Employee" emp ON emp."ID" = au."EmployeeID" OR LOWER(emp."Email") = LOWER(COALESCE(au."Email", CASE WHEN p."LinkedUserID" IS NULL THEN p."Email" ELSE NULL END)) INNER JOIN ${mjSchema}."Employee" sup ON sup."Active" = TRUE INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (u."EmployeeID" = sup."ID" OR LOWER(u."Email") = LOWER(sup."Email")) LEFT JOIN ${mjSchema}."Employee" mgr1 ON mgr1."ID" = emp."SupervisorID" LEFT JOIN ${mjSchema}."Employee" mgr2 ON mgr2."ID" = mgr1."SupervisorID" WHERE emp."SupervisorID" = sup."ID" OR mgr1."SupervisorID" = sup."ID" OR mgr2."SupervisorID" = sup."ID") OR EXISTS (SELECT 1 FROM ${mjSchema}."User" u LEFT JOIN ${mjSchema}."UserRole" ur ON ur."UserID" = u."ID" LEFT JOIN ${mjSchema}."Role" r ON r."ID" = ur."RoleID" WHERE u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (BTRIM(u."Type") = ''Owner'' OR r."Name" IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration''))))'
        WHERE ("ID" = 'DC505938-81AC-4EFF-A6FF-99BFB5B11018'::uuid OR "Name" = 'UI: Work Reports - Author or Supervisor Chain')
          AND COALESCE("FilterText", '') NOT LIKE '%RecordAccessGrant%';
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RowLevelSecurityFilter" WHERE "ID" = 'E2D9FE26-3490-48C5-A60B-42F1B2973B19'::uuid OR ("Name" = 'UI: Work Report Items - Author or Supervisor Chain')) THEN
        INSERT INTO ${mjSchema}."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText")
        VALUES ('E2D9FE26-3490-48C5-A60B-42F1B2973B19'::uuid, 'UI: Work Report Items - Author or Supervisor Chain', 'Restricts Work Report Item reads to items whose parent Work Report belongs to the author, their supervisor chain (up to 3 levels), or an administrative role.', '("WorkReportID" IN (SELECT wr."ID" FROM __mj_bizappstasks."WorkReport" wr WHERE wr."PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid WHERE p."LinkedUserID" = u."ID" OR u."LinkedEntityRecordID" = p."ID"::text OR (p."LinkedUserID" IS NULL AND LOWER(p."Email") = LOWER(u."Email"))) OR wr."PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p LEFT JOIN ${mjSchema}."User" au ON au."ID" = p."LinkedUserID" OR au."LinkedEntityRecordID" = p."ID"::text INNER JOIN ${mjSchema}."Employee" emp ON emp."ID" = au."EmployeeID" OR LOWER(emp."Email") = LOWER(COALESCE(au."Email", CASE WHEN p."LinkedUserID" IS NULL THEN p."Email" ELSE NULL END)) INNER JOIN ${mjSchema}."Employee" sup ON sup."Active" = TRUE INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (u."EmployeeID" = sup."ID" OR LOWER(u."Email") = LOWER(sup."Email")) LEFT JOIN ${mjSchema}."Employee" mgr1 ON mgr1."ID" = emp."SupervisorID" LEFT JOIN ${mjSchema}."Employee" mgr2 ON mgr2."ID" = mgr1."SupervisorID" WHERE emp."SupervisorID" = sup."ID" OR mgr1."SupervisorID" = sup."ID" OR mgr2."SupervisorID" = sup."ID") OR EXISTS (SELECT 1 FROM ${mjSchema}."User" u LEFT JOIN ${mjSchema}."UserRole" ur ON ur."UserID" = u."ID" LEFT JOIN ${mjSchema}."Role" r ON r."ID" = ur."RoleID" WHERE u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (BTRIM(u."Type") = ''Owner'' OR r."Name" IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))');
    ELSE
        UPDATE ${mjSchema}."RowLevelSecurityFilter"
        SET "Name" = 'UI: Work Report Items - Author or Supervisor Chain',
            "Description" = 'Restricts Work Report Item reads to items whose parent Work Report belongs to the author, their supervisor chain (up to 3 levels), or an administrative role.',
            "FilterText" = '("WorkReportID" IN (SELECT wr."ID" FROM __mj_bizappstasks."WorkReport" wr WHERE wr."PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid WHERE p."LinkedUserID" = u."ID" OR u."LinkedEntityRecordID" = p."ID"::text OR (p."LinkedUserID" IS NULL AND LOWER(p."Email") = LOWER(u."Email"))) OR wr."PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p LEFT JOIN ${mjSchema}."User" au ON au."ID" = p."LinkedUserID" OR au."LinkedEntityRecordID" = p."ID"::text INNER JOIN ${mjSchema}."Employee" emp ON emp."ID" = au."EmployeeID" OR LOWER(emp."Email") = LOWER(COALESCE(au."Email", CASE WHEN p."LinkedUserID" IS NULL THEN p."Email" ELSE NULL END)) INNER JOIN ${mjSchema}."Employee" sup ON sup."Active" = TRUE INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (u."EmployeeID" = sup."ID" OR LOWER(u."Email") = LOWER(sup."Email")) LEFT JOIN ${mjSchema}."Employee" mgr1 ON mgr1."ID" = emp."SupervisorID" LEFT JOIN ${mjSchema}."Employee" mgr2 ON mgr2."ID" = mgr1."SupervisorID" WHERE emp."SupervisorID" = sup."ID" OR mgr1."SupervisorID" = sup."ID" OR mgr2."SupervisorID" = sup."ID") OR EXISTS (SELECT 1 FROM ${mjSchema}."User" u LEFT JOIN ${mjSchema}."UserRole" ur ON ur."UserID" = u."ID" LEFT JOIN ${mjSchema}."Role" r ON r."ID" = ur."RoleID" WHERE u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (BTRIM(u."Type") = ''Owner'' OR r."Name" IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))'
        WHERE ("ID" = 'E2D9FE26-3490-48C5-A60B-42F1B2973B19'::uuid OR "Name" = 'UI: Work Report Items - Author or Supervisor Chain')
          AND COALESCE("FilterText", '') NOT LIKE '%RecordAccessGrant%';
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RowLevelSecurityFilter" WHERE "ID" = 'E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E'::uuid OR ("Name" = 'UI: Work Report Items - Draft Author Only')) THEN
        INSERT INTO ${mjSchema}."RowLevelSecurityFilter" ("ID", "Name", "Description", "FilterText")
        VALUES ('E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E'::uuid, 'UI: Work Report Items - Draft Author Only', 'Restricts Work Report Item creates and updates to items whose parent Work Report is in Draft status and authored by the signed-in user (or an administrative role).', '("WorkReportID" IN (SELECT wr."ID" FROM __mj_bizappstasks."WorkReport" wr WHERE (wr."Status" = ''Draft'' AND wr."PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid WHERE p."LinkedUserID" = u."ID" OR u."LinkedEntityRecordID" = p."ID"::text OR (p."LinkedUserID" IS NULL AND LOWER(p."Email") = LOWER(u."Email")))) OR EXISTS (SELECT 1 FROM ${mjSchema}."User" u LEFT JOIN ${mjSchema}."UserRole" ur ON ur."UserID" = u."ID" LEFT JOIN ${mjSchema}."Role" r ON r."ID" = ur."RoleID" WHERE u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (BTRIM(u."Type") = ''Owner'' OR r."Name" IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))');
    ELSE
        UPDATE ${mjSchema}."RowLevelSecurityFilter"
        SET "Name" = 'UI: Work Report Items - Draft Author Only',
            "Description" = 'Restricts Work Report Item creates and updates to items whose parent Work Report is in Draft status and authored by the signed-in user (or an administrative role).',
            "FilterText" = '("WorkReportID" IN (SELECT wr."ID" FROM __mj_bizappstasks."WorkReport" wr WHERE (wr."Status" = ''Draft'' AND wr."PersonID" IN (SELECT p."ID" FROM __mj_bizappscommon."Person" p INNER JOIN ${mjSchema}."User" u ON u."ID" = NULLIF(''{{UserID}}'', '''')::uuid WHERE p."LinkedUserID" = u."ID" OR u."LinkedEntityRecordID" = p."ID"::text OR (p."LinkedUserID" IS NULL AND LOWER(p."Email") = LOWER(u."Email")))) OR EXISTS (SELECT 1 FROM ${mjSchema}."User" u LEFT JOIN ${mjSchema}."UserRole" ur ON ur."UserID" = u."ID" LEFT JOIN ${mjSchema}."Role" r ON r."ID" = ur."RoleID" WHERE u."ID" = NULLIF(''{{UserID}}'', '''')::uuid AND (BTRIM(u."Type") = ''Owner'' OR r."Name" IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))'
        WHERE ("ID" = 'E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E'::uuid OR "Name" = 'UI: Work Report Items - Draft Author Only')
          AND COALESCE("FilterText", '') NOT LIKE '%RecordAccessGrant%';
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Query Categories (metadata/query-categories/.tasks-query-categories.json — 1 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryCategory" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777700'::uuid OR ("Name" = 'Tasks')) THEN
        INSERT INTO ${mjSchema}."QueryCategory" ("ID", "Name", "ParentID", "Description", "UserID")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777700'::uuid, 'Tasks', NULL, 'BizApps Tasks stored queries for time tracking, project effort vs. estimate rollups, AI agent cost/token attribution, and timesheet approval status.', (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1));
    ELSE
        UPDATE ${mjSchema}."QueryCategory"
        SET "Name" = 'Tasks',
            "ParentID" = NULL,
            "Description" = 'BizApps Tasks stored queries for time tracking, project effort vs. estimate rollups, AI agent cost/token attribution, and timesheet approval status.',
            "UserID" = (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1)
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777700'::uuid OR ("Name" = 'Tasks');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Queries (metadata/queries/.tasks-time-queries.json — 5 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Query" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Time Logged by Person and Period')) THEN
        INSERT INTO ${mjSchema}."Query" ("ID", "Status", "Name", "CategoryID", "UserQuestion", "Description", "SQL", "TechnicalDescription", "QualityRank", "ExecutionCostRank", "UsesTemplate")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777701'::uuid, 'Approved', 'Time Logged by Person and Period', (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'How much billable and non-billable time has each person logged per day across a date range?', 'Daily and total minutes (billable vs. non-billable) logged per person across an optional date range and person filter.', '-- Time Logged by Person and Period
-- Daily and total minutes (billable vs non-billable) per person across a date range.
SELECT
    te."PersonID",
    te."Person"                                                             AS "PersonName",
    te."WorkDate",
    COUNT(*)                                                                AS "EntryCount",
    SUM(te."Minutes")                                                       AS "TotalMinutes",
    SUM(CASE WHEN te."IsBillable" = TRUE THEN te."Minutes" ELSE 0 END)      AS "BillableMinutes",
    SUM(CASE WHEN te."IsBillable" = FALSE THEN te."Minutes" ELSE 0 END)     AS "NonBillableMinutes"
FROM __mj_bizappstasks."vwTaskTimeEntries" te
WHERE 1 = 1
{% if StartDate %}
  AND te."WorkDate" >= {{ StartDate | sqlDate }}
{% endif %}
{% if EndDate %}
  AND te."WorkDate" <= {{ EndDate | sqlDate }}
{% endif %}
{% if PersonID %}
  AND te."PersonID" = {{ PersonID | sqlString }}::uuid
{% endif %}
GROUP BY
    te."PersonID",
    te."Person",
    te."WorkDate"
ORDER BY
    te."WorkDate" DESC,
    te."Person" ASC;
', 'Aggregates __mj_BizAppsTasks.vwTaskTimeEntries by PersonID, Person, and WorkDate, with optional Nunjucks filters for StartDate, EndDate, and PersonID.', 9, 2, TRUE);
    ELSE
        UPDATE ${mjSchema}."Query"
        SET "Status" = 'Approved',
            "Name" = 'Time Logged by Person and Period',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "UserQuestion" = 'How much billable and non-billable time has each person logged per day across a date range?',
            "Description" = 'Daily and total minutes (billable vs. non-billable) logged per person across an optional date range and person filter.',
            "SQL" = '-- Time Logged by Person and Period
-- Daily and total minutes (billable vs non-billable) per person across a date range.
SELECT
    te."PersonID",
    te."Person"                                                             AS "PersonName",
    te."WorkDate",
    COUNT(*)                                                                AS "EntryCount",
    SUM(te."Minutes")                                                       AS "TotalMinutes",
    SUM(CASE WHEN te."IsBillable" = TRUE THEN te."Minutes" ELSE 0 END)      AS "BillableMinutes",
    SUM(CASE WHEN te."IsBillable" = FALSE THEN te."Minutes" ELSE 0 END)     AS "NonBillableMinutes"
FROM __mj_bizappstasks."vwTaskTimeEntries" te
WHERE 1 = 1
{% if StartDate %}
  AND te."WorkDate" >= {{ StartDate | sqlDate }}
{% endif %}
{% if EndDate %}
  AND te."WorkDate" <= {{ EndDate | sqlDate }}
{% endif %}
{% if PersonID %}
  AND te."PersonID" = {{ PersonID | sqlString }}::uuid
{% endif %}
GROUP BY
    te."PersonID",
    te."Person",
    te."WorkDate"
ORDER BY
    te."WorkDate" DESC,
    te."Person" ASC;
',
            "TechnicalDescription" = 'Aggregates __mj_BizAppsTasks.vwTaskTimeEntries by PersonID, Person, and WorkDate, with optional Nunjucks filters for StartDate, EndDate, and PersonID.',
            "QualityRank" = 9,
            "ExecutionCostRank" = 2,
            "UsesTemplate" = TRUE
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Time Logged by Person and Period');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777711'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid AND "Name" = 'StartDate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777711'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid, 'StartDate', 'date', FALSE, 'Optional inclusive start date (YYYY-MM-DD) for WorkDate.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid,
            "Name" = 'StartDate',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive start date (YYYY-MM-DD) for WorkDate.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777711'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid AND "Name" = 'StartDate');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777712'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid AND "Name" = 'EndDate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777712'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid, 'EndDate', 'date', FALSE, 'Optional inclusive end date (YYYY-MM-DD) for WorkDate.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid,
            "Name" = 'EndDate',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive end date (YYYY-MM-DD) for WorkDate.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777712'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid AND "Name" = 'EndDate');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777713'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid AND "Name" = 'PersonID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777713'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid, 'PersonID', 'string', FALSE, 'Optional Person UUID filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid,
            "Name" = 'PersonID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional Person UUID filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777713'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777701'::uuid AND "Name" = 'PersonID');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Query" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Task Effort vs Estimate Rollup')) THEN
        INSERT INTO ${mjSchema}."Query" ("ID", "Status", "Name", "CategoryID", "UserQuestion", "Description", "SQL", "TechnicalDescription", "QualityRank", "ExecutionCostRank", "UsesTemplate")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777702'::uuid, 'Approved', 'Task Effort vs Estimate Rollup', (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'How does rolled-up logged time and AI agent cost compare against estimated minutes across root project tasks?', 'Root tasks and their sub-trees with EstimatedMinutes, RolledUpLoggedMinutes, VarianceMinutes, PercentOfEstimate, RolledUpAgentRunCount, AgentTotalCost, and AgentTotalTokens.', '-- Task Effort vs Estimate Rollup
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
  AND ({{ OnlyOverEstimate | sqlString }} NOT IN (''1'', ''true'', ''True'', ''TRUE'')
       OR (r."HoursEstimated" IS NOT NULL AND COALESCE(rr."RolledUpLoggedMinutes", 0) > CAST(ROUND(r."HoursEstimated" * 60.0, 0) AS INTEGER)))
{% endif %}
ORDER BY
    COALESCE(rr."RolledUpLoggedMinutes", 0) DESC,
    r."Name" ASC;
', 'Groups __mj_BizAppsTasks.vwTasks by RootParentID and joins back to root tasks (ParentID IS NULL) with optional Nunjucks filters for RootTaskID, CategoryID, and OnlyOverEstimate.', 9, 3, TRUE);
    ELSE
        UPDATE ${mjSchema}."Query"
        SET "Status" = 'Approved',
            "Name" = 'Task Effort vs Estimate Rollup',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "UserQuestion" = 'How does rolled-up logged time and AI agent cost compare against estimated minutes across root project tasks?',
            "Description" = 'Root tasks and their sub-trees with EstimatedMinutes, RolledUpLoggedMinutes, VarianceMinutes, PercentOfEstimate, RolledUpAgentRunCount, AgentTotalCost, and AgentTotalTokens.',
            "SQL" = '-- Task Effort vs Estimate Rollup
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
  AND ({{ OnlyOverEstimate | sqlString }} NOT IN (''1'', ''true'', ''True'', ''TRUE'')
       OR (r."HoursEstimated" IS NOT NULL AND COALESCE(rr."RolledUpLoggedMinutes", 0) > CAST(ROUND(r."HoursEstimated" * 60.0, 0) AS INTEGER)))
{% endif %}
ORDER BY
    COALESCE(rr."RolledUpLoggedMinutes", 0) DESC,
    r."Name" ASC;
',
            "TechnicalDescription" = 'Groups __mj_BizAppsTasks.vwTasks by RootParentID and joins back to root tasks (ParentID IS NULL) with optional Nunjucks filters for RootTaskID, CategoryID, and OnlyOverEstimate.',
            "QualityRank" = 9,
            "ExecutionCostRank" = 3,
            "UsesTemplate" = TRUE
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Task Effort vs Estimate Rollup');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777721'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid AND "Name" = 'RootTaskID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777721'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid, 'RootTaskID', 'string', FALSE, 'Optional Root Task UUID filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid,
            "Name" = 'RootTaskID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional Root Task UUID filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777721'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid AND "Name" = 'RootTaskID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777722'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid AND "Name" = 'CategoryID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777722'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid, 'CategoryID', 'string', FALSE, 'Optional Task Category UUID filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid,
            "Name" = 'CategoryID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional Task Category UUID filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777722'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid AND "Name" = 'CategoryID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777723'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid AND "Name" = 'OnlyOverEstimate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777723'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid, 'OnlyOverEstimate', 'string', FALSE, 'When ''true'' or ''1'', filters to root tasks whose rolled-up logged minutes exceed EstimatedMinutes.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid,
            "Name" = 'OnlyOverEstimate',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'When ''true'' or ''1'', filters to root tasks whose rolled-up logged minutes exceed EstimatedMinutes.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777723'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777702'::uuid AND "Name" = 'OnlyOverEstimate');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Query" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Agent Effort and Cost by Task')) THEN
        INSERT INTO ${mjSchema}."Query" ("ID", "Status", "Name", "CategoryID", "UserQuestion", "Description", "SQL", "TechnicalDescription", "QualityRank", "ExecutionCostRank", "UsesTemplate")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777703'::uuid, 'Approved', 'Agent Effort and Cost by Task', (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'Which tasks incurred AI agent runs, tokens, and model cost, deduplicated across parent and child runs?', 'Tasks with linked AI agent runs (deduplicated against ancestor runs linked to the same task), total tokens, total cost, and wall-clock seconds.', '-- Agent Effort and Cost by Task
-- Tasks with linked AI agent runs (deduplicated against ancestor runs on the same task),
-- total tokens, total cost, and wall-clock seconds.
WITH DedupedRuns AS (
    SELECT
        tar."ID"                                                                AS "TaskAgentRunID",
        tar."TaskID",
        t."Name"                                                                AS "TaskName",
        t."RootParentID",
        tar."AIAgentRunID",
        tar."Role",
        r."AgentID",
        r."Agent"                                                               AS "AgentName",
        r."Status"                                                              AS "RunStatus",
        r."StartedAt",
        r."CompletedAt",
        CASE
            WHEN r."CompletedAt" IS NOT NULL AND r."CompletedAt" >= r."StartedAt"
            THEN EXTRACT(EPOCH FROM (r."CompletedAt" - r."StartedAt"))::INTEGER
            ELSE 0
        END                                                                     AS "DurationSeconds",
        COALESCE(r."TotalTokensUsedRollup", r."TotalTokensUsed", 0)             AS "TotalTokensUsed",
        COALESCE(r."TotalCostRollup", r."TotalCost", CAST(0 AS NUMERIC(19, 8))) AS "TotalCost"
    FROM __mj_bizappstasks."TaskAgentRun" tar
    INNER JOIN __mj_bizappstasks."vwTasks" t ON t."ID" = tar."TaskID"
    INNER JOIN ${mjSchema}."vwAIAgentRuns" r ON r."ID" = tar."AIAgentRunID"
    WHERE NOT EXISTS (
        SELECT 1
        FROM __mj_bizappstasks."TaskAgentRun" tar2
        WHERE tar2."TaskID"       = tar."TaskID"
          AND tar2."AIAgentRunID" <> tar."AIAgentRunID"
          AND r."ParentRunIDPath" LIKE ''%/'' || tar2."AIAgentRunID"::text || ''/%''
    )
    {% if StartDate %}
      AND r."StartedAt"::date >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND r."StartedAt"::date <= {{ EndDate | sqlDate }}
    {% endif %}
    {% if AgentID %}
      AND r."AgentID" = {{ AgentID | sqlString }}::uuid
    {% endif %}
    {% if RootTaskID %}
      AND t."RootParentID" = {{ RootTaskID | sqlString }}::uuid
    {% endif %}
)
SELECT
    d."TaskID",
    d."TaskName",
    d."RootParentID",
    COUNT(*)                                                                    AS "CountedAgentRunCount",
    SUM(d."DurationSeconds")                                                    AS "WallClockSeconds",
    SUM(d."TotalTokensUsed")                                                    AS "TotalTokensUsed",
    SUM(d."TotalCost")                                                          AS "TotalCost"
FROM DedupedRuns d
GROUP BY
    d."TaskID",
    d."TaskName",
    d."RootParentID"
ORDER BY
    SUM(d."TotalCost") DESC,
    d."TaskName" ASC;
', 'Joins __mj_BizAppsTasks.TaskAgentRun to __mj_BizAppsTasks.vwTasks and __mj.vwAIAgentRuns, excluding runs whose ParentRunIDPath contains another run linked to the same task. Optional Nunjucks filters for StartDate, EndDate, AgentID, and RootTaskID.', 9, 3, TRUE);
    ELSE
        UPDATE ${mjSchema}."Query"
        SET "Status" = 'Approved',
            "Name" = 'Agent Effort and Cost by Task',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "UserQuestion" = 'Which tasks incurred AI agent runs, tokens, and model cost, deduplicated across parent and child runs?',
            "Description" = 'Tasks with linked AI agent runs (deduplicated against ancestor runs linked to the same task), total tokens, total cost, and wall-clock seconds.',
            "SQL" = '-- Agent Effort and Cost by Task
-- Tasks with linked AI agent runs (deduplicated against ancestor runs on the same task),
-- total tokens, total cost, and wall-clock seconds.
WITH DedupedRuns AS (
    SELECT
        tar."ID"                                                                AS "TaskAgentRunID",
        tar."TaskID",
        t."Name"                                                                AS "TaskName",
        t."RootParentID",
        tar."AIAgentRunID",
        tar."Role",
        r."AgentID",
        r."Agent"                                                               AS "AgentName",
        r."Status"                                                              AS "RunStatus",
        r."StartedAt",
        r."CompletedAt",
        CASE
            WHEN r."CompletedAt" IS NOT NULL AND r."CompletedAt" >= r."StartedAt"
            THEN EXTRACT(EPOCH FROM (r."CompletedAt" - r."StartedAt"))::INTEGER
            ELSE 0
        END                                                                     AS "DurationSeconds",
        COALESCE(r."TotalTokensUsedRollup", r."TotalTokensUsed", 0)             AS "TotalTokensUsed",
        COALESCE(r."TotalCostRollup", r."TotalCost", CAST(0 AS NUMERIC(19, 8))) AS "TotalCost"
    FROM __mj_bizappstasks."TaskAgentRun" tar
    INNER JOIN __mj_bizappstasks."vwTasks" t ON t."ID" = tar."TaskID"
    INNER JOIN ${mjSchema}."vwAIAgentRuns" r ON r."ID" = tar."AIAgentRunID"
    WHERE NOT EXISTS (
        SELECT 1
        FROM __mj_bizappstasks."TaskAgentRun" tar2
        WHERE tar2."TaskID"       = tar."TaskID"
          AND tar2."AIAgentRunID" <> tar."AIAgentRunID"
          AND r."ParentRunIDPath" LIKE ''%/'' || tar2."AIAgentRunID"::text || ''/%''
    )
    {% if StartDate %}
      AND r."StartedAt"::date >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND r."StartedAt"::date <= {{ EndDate | sqlDate }}
    {% endif %}
    {% if AgentID %}
      AND r."AgentID" = {{ AgentID | sqlString }}::uuid
    {% endif %}
    {% if RootTaskID %}
      AND t."RootParentID" = {{ RootTaskID | sqlString }}::uuid
    {% endif %}
)
SELECT
    d."TaskID",
    d."TaskName",
    d."RootParentID",
    COUNT(*)                                                                    AS "CountedAgentRunCount",
    SUM(d."DurationSeconds")                                                    AS "WallClockSeconds",
    SUM(d."TotalTokensUsed")                                                    AS "TotalTokensUsed",
    SUM(d."TotalCost")                                                          AS "TotalCost"
FROM DedupedRuns d
GROUP BY
    d."TaskID",
    d."TaskName",
    d."RootParentID"
ORDER BY
    SUM(d."TotalCost") DESC,
    d."TaskName" ASC;
',
            "TechnicalDescription" = 'Joins __mj_BizAppsTasks.TaskAgentRun to __mj_BizAppsTasks.vwTasks and __mj.vwAIAgentRuns, excluding runs whose ParentRunIDPath contains another run linked to the same task. Optional Nunjucks filters for StartDate, EndDate, AgentID, and RootTaskID.',
            "QualityRank" = 9,
            "ExecutionCostRank" = 3,
            "UsesTemplate" = TRUE
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Agent Effort and Cost by Task');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777731'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'StartDate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777731'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid, 'StartDate', 'date', FALSE, 'Optional inclusive start date for agent run StartedAt.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid,
            "Name" = 'StartDate',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive start date for agent run StartedAt.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777731'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'StartDate');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777732'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'EndDate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777732'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid, 'EndDate', 'date', FALSE, 'Optional inclusive end date for agent run StartedAt.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid,
            "Name" = 'EndDate',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive end date for agent run StartedAt.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777732'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'EndDate');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777733'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'AgentID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777733'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid, 'AgentID', 'string', FALSE, 'Optional AI Agent UUID filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid,
            "Name" = 'AgentID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional AI Agent UUID filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777733'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'AgentID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777734'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'RootTaskID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777734'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid, 'RootTaskID', 'string', FALSE, 'Optional Root Task UUID filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid,
            "Name" = 'RootTaskID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional Root Task UUID filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777734'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777703'::uuid AND "Name" = 'RootTaskID');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Query" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Timesheet Approval Status Summary')) THEN
        INSERT INTO ${mjSchema}."Query" ("ID", "Status", "Name", "CategoryID", "UserQuestion", "Description", "SQL", "TechnicalDescription", "QualityRank", "ExecutionCostRank", "UsesTemplate")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777704'::uuid, 'Approved', 'Timesheet Approval Status Summary', (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'What is the submission and per-project approval status of timesheets across a period?', 'Timesheets and their latest submission round approval part counts (Approved, Pending, Rejected) with optional period, status, and approver filters.', '-- Timesheet Approval Status Summary
-- Timesheets and their latest-round approval parts with worker, period, status,
-- approved/pending/rejected part counts, and assigned approvers.
WITH LatestRound AS (
    SELECT
        ta."TimesheetID",
        MAX(ta."SubmissionRound") AS "MaxRound"
    FROM __mj_bizappstasks."TimesheetApproval" ta
    GROUP BY ta."TimesheetID"
),
PartAgg AS (
    SELECT
        ta."TimesheetID",
        ta."SubmissionRound",
        COUNT(*)                                                                AS "TotalParts",
        SUM(CASE WHEN ta."Status" = ''Approved'' THEN 1 ELSE 0 END)               AS "ApprovedParts",
        SUM(CASE WHEN ta."Status" = ''Pending''  THEN 1 ELSE 0 END)               AS "PendingParts",
        SUM(CASE WHEN ta."Status" = ''Rejected'' THEN 1 ELSE 0 END)               AS "RejectedParts"
    FROM __mj_bizappstasks."TimesheetApproval" ta
    INNER JOIN LatestRound lr
        ON lr."TimesheetID" = ta."TimesheetID"
       AND lr."MaxRound"    = ta."SubmissionRound"
    GROUP BY
        ta."TimesheetID",
        ta."SubmissionRound"
)
SELECT
    ts."ID"                                                                     AS "TimesheetID",
    ts."PersonID",
    ts."Person"                                                                 AS "WorkerName",
    ts."PeriodStart",
    ts."PeriodEnd",
    ts."Status",
    ts."SubmittedAt",
    ts."TotalMinutes",
    ts."BillableMinutes",
    COALESCE(pa."SubmissionRound", 0)                                           AS "SubmissionRound",
    COALESCE(pa."TotalParts", 0)                                                AS "TotalParts",
    COALESCE(pa."ApprovedParts", 0)                                             AS "ApprovedParts",
    COALESCE(pa."PendingParts", 0)                                              AS "PendingParts",
    COALESCE(pa."RejectedParts", 0)                                             AS "RejectedParts"
FROM __mj_bizappstasks."vwTimesheets" ts
LEFT JOIN PartAgg pa ON pa."TimesheetID" = ts."ID"
WHERE 1 = 1
{% if PeriodStart %}
  AND ts."PeriodEnd" >= {{ PeriodStart | sqlDate }}
{% endif %}
{% if PeriodEnd %}
  AND ts."PeriodStart" <= {{ PeriodEnd | sqlDate }}
{% endif %}
{% if Status %}
  AND ts."Status" = {{ Status | sqlString }}
{% endif %}
{% if ApproverPersonID %}
  AND EXISTS (
      SELECT 1
      FROM __mj_bizappstasks."TimesheetApproval" ta2
      INNER JOIN LatestRound lr2
          ON lr2."TimesheetID" = ta2."TimesheetID"
         AND lr2."MaxRound"    = ta2."SubmissionRound"
      INNER JOIN __mj_bizappstasks."TaskAssignment" asgn
          ON asgn."TaskID" = ta2."ApprovalTaskID"
      WHERE ta2."TimesheetID"         = ts."ID"
        AND asgn."AssigneeRecordID"   = {{ ApproverPersonID | sqlString }}
  )
{% endif %}
ORDER BY
    ts."PeriodStart" DESC,
    ts."Person" ASC;
', 'Reads __mj_BizAppsTasks.vwTimesheets joined to the latest SubmissionRound in __mj_BizAppsTasks.TimesheetApproval. Optional Nunjucks filters for PeriodStart, PeriodEnd, Status, and ApproverPersonID.', 9, 2, TRUE);
    ELSE
        UPDATE ${mjSchema}."Query"
        SET "Status" = 'Approved',
            "Name" = 'Timesheet Approval Status Summary',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "UserQuestion" = 'What is the submission and per-project approval status of timesheets across a period?',
            "Description" = 'Timesheets and their latest submission round approval part counts (Approved, Pending, Rejected) with optional period, status, and approver filters.',
            "SQL" = '-- Timesheet Approval Status Summary
-- Timesheets and their latest-round approval parts with worker, period, status,
-- approved/pending/rejected part counts, and assigned approvers.
WITH LatestRound AS (
    SELECT
        ta."TimesheetID",
        MAX(ta."SubmissionRound") AS "MaxRound"
    FROM __mj_bizappstasks."TimesheetApproval" ta
    GROUP BY ta."TimesheetID"
),
PartAgg AS (
    SELECT
        ta."TimesheetID",
        ta."SubmissionRound",
        COUNT(*)                                                                AS "TotalParts",
        SUM(CASE WHEN ta."Status" = ''Approved'' THEN 1 ELSE 0 END)               AS "ApprovedParts",
        SUM(CASE WHEN ta."Status" = ''Pending''  THEN 1 ELSE 0 END)               AS "PendingParts",
        SUM(CASE WHEN ta."Status" = ''Rejected'' THEN 1 ELSE 0 END)               AS "RejectedParts"
    FROM __mj_bizappstasks."TimesheetApproval" ta
    INNER JOIN LatestRound lr
        ON lr."TimesheetID" = ta."TimesheetID"
       AND lr."MaxRound"    = ta."SubmissionRound"
    GROUP BY
        ta."TimesheetID",
        ta."SubmissionRound"
)
SELECT
    ts."ID"                                                                     AS "TimesheetID",
    ts."PersonID",
    ts."Person"                                                                 AS "WorkerName",
    ts."PeriodStart",
    ts."PeriodEnd",
    ts."Status",
    ts."SubmittedAt",
    ts."TotalMinutes",
    ts."BillableMinutes",
    COALESCE(pa."SubmissionRound", 0)                                           AS "SubmissionRound",
    COALESCE(pa."TotalParts", 0)                                                AS "TotalParts",
    COALESCE(pa."ApprovedParts", 0)                                             AS "ApprovedParts",
    COALESCE(pa."PendingParts", 0)                                              AS "PendingParts",
    COALESCE(pa."RejectedParts", 0)                                             AS "RejectedParts"
FROM __mj_bizappstasks."vwTimesheets" ts
LEFT JOIN PartAgg pa ON pa."TimesheetID" = ts."ID"
WHERE 1 = 1
{% if PeriodStart %}
  AND ts."PeriodEnd" >= {{ PeriodStart | sqlDate }}
{% endif %}
{% if PeriodEnd %}
  AND ts."PeriodStart" <= {{ PeriodEnd | sqlDate }}
{% endif %}
{% if Status %}
  AND ts."Status" = {{ Status | sqlString }}
{% endif %}
{% if ApproverPersonID %}
  AND EXISTS (
      SELECT 1
      FROM __mj_bizappstasks."TimesheetApproval" ta2
      INNER JOIN LatestRound lr2
          ON lr2."TimesheetID" = ta2."TimesheetID"
         AND lr2."MaxRound"    = ta2."SubmissionRound"
      INNER JOIN __mj_bizappstasks."TaskAssignment" asgn
          ON asgn."TaskID" = ta2."ApprovalTaskID"
      WHERE ta2."TimesheetID"         = ts."ID"
        AND asgn."AssigneeRecordID"   = {{ ApproverPersonID | sqlString }}
  )
{% endif %}
ORDER BY
    ts."PeriodStart" DESC,
    ts."Person" ASC;
',
            "TechnicalDescription" = 'Reads __mj_BizAppsTasks.vwTimesheets joined to the latest SubmissionRound in __mj_BizAppsTasks.TimesheetApproval. Optional Nunjucks filters for PeriodStart, PeriodEnd, Status, and ApproverPersonID.',
            "QualityRank" = 9,
            "ExecutionCostRank" = 2,
            "UsesTemplate" = TRUE
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Timesheet Approval Status Summary');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777741'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'PeriodStart')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777741'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid, 'PeriodStart', 'date', FALSE, 'Optional inclusive period start filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid,
            "Name" = 'PeriodStart',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive period start filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777741'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'PeriodStart');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777742'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'PeriodEnd')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777742'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid, 'PeriodEnd', 'date', FALSE, 'Optional inclusive period end filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid,
            "Name" = 'PeriodEnd',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive period end filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777742'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'PeriodEnd');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777743'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'Status')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777743'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid, 'Status', 'string', FALSE, 'Optional Timesheet status filter (Draft, Submitted, Approved, Rejected).', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid,
            "Name" = 'Status',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional Timesheet status filter (Draft, Submitted, Approved, Rejected).',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777743'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'Status');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777744'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'ApproverPersonID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777744'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid, 'ApproverPersonID', 'string', FALSE, 'Optional Approver Person UUID filter.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid,
            "Name" = 'ApproverPersonID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional Approver Person UUID filter.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777744'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777704'::uuid AND "Name" = 'ApproverPersonID');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Query" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Logged Time by Linked Record')) THEN
        INSERT INTO ${mjSchema}."Query" ("ID", "Status", "Name", "CategoryID", "UserQuestion", "Description", "SQL", "TechnicalDescription", "QualityRank", "ExecutionCostRank", "UsesTemplate")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777705'::uuid, 'Approved', 'Logged Time by Linked Record', (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'How much human time, billable time, and AI agent cost has been logged across tasks linked to an external record?', 'Total human minutes, billable minutes, and AI agent cost across all tasks (and their descendant sub-tasks) linked to an external entity/record via TaskLink.', '-- Logged Time by Linked Record
-- Total human minutes, billable minutes, and AI agent cost across all tasks
-- linked to an external entity/record via TaskLink (including descendant sub-tasks).
WITH LinkedTasks AS (
    SELECT DISTINCT
        tl."EntityID",
        tl."Entity"                                                             AS "EntityName",
        tl."RecordID",
        t."ID"                                                                  AS "TaskID",
        t."Name"                                                                AS "TaskName",
        t."AgentRunCount",
        t."AgentCost",
        t."AgentTokens"
    FROM __mj_bizappstasks."vwTaskLinks" tl
    INNER JOIN __mj_bizappstasks."vwTasks" t
        ON t."ID" = tl."TaskID"
        OR t."RootParentID" = tl."TaskID"
    WHERE 1 = 1
    {% if EntityName %}
      AND tl."Entity" = {{ EntityName | sqlString }}
    {% endif %}
    {% if RecordID %}
      AND tl."RecordID" = {{ RecordID | sqlString }}
    {% endif %}
),
FilteredEntries AS (
    SELECT
        te."TaskID",
        SUM(te."Minutes")                                                       AS "TotalMinutes",
        SUM(CASE WHEN te."IsBillable" = TRUE THEN te."Minutes" ELSE 0 END)      AS "BillableMinutes",
        COUNT(*)                                                                AS "EntryCount"
    FROM __mj_bizappstasks."TaskTimeEntry" te
    WHERE 1 = 1
    {% if StartDate %}
      AND te."WorkDate" >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND te."WorkDate" <= {{ EndDate | sqlDate }}
    {% endif %}
    GROUP BY te."TaskID"
)
SELECT
    lt."EntityID",
    lt."EntityName",
    lt."RecordID",
    COUNT(DISTINCT lt."TaskID")                                                 AS "TaskCount",
    SUM(COALESCE(fe."EntryCount", 0))                                           AS "TimeEntryCount",
    SUM(COALESCE(fe."TotalMinutes", 0))                                         AS "TotalMinutes",
    SUM(COALESCE(fe."BillableMinutes", 0))                                      AS "BillableMinutes",
    SUM(COALESCE(lt."AgentRunCount", 0))                                        AS "AgentRunCount",
    SUM(COALESCE(lt."AgentCost", CAST(0 AS NUMERIC(19, 8))))                    AS "AgentTotalCost",
    SUM(COALESCE(lt."AgentTokens", 0))                                          AS "AgentTotalTokens"
FROM LinkedTasks lt
LEFT JOIN FilteredEntries fe ON fe."TaskID" = lt."TaskID"
GROUP BY
    lt."EntityID",
    lt."EntityName",
    lt."RecordID"
ORDER BY
    SUM(COALESCE(fe."TotalMinutes", 0)) DESC,
    lt."EntityName" ASC,
    lt."RecordID" ASC;
', 'Joins __mj_BizAppsTasks.vwTaskLinks to __mj_BizAppsTasks.vwTasks (matching TaskID or RootParentID) and aggregates __mj_BizAppsTasks.TaskTimeEntry. Optional Nunjucks filters for EntityName, RecordID, StartDate, and EndDate.', 9, 3, TRUE);
    ELSE
        UPDATE ${mjSchema}."Query"
        SET "Status" = 'Approved',
            "Name" = 'Logged Time by Linked Record',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "UserQuestion" = 'How much human time, billable time, and AI agent cost has been logged across tasks linked to an external record?',
            "Description" = 'Total human minutes, billable minutes, and AI agent cost across all tasks (and their descendant sub-tasks) linked to an external entity/record via TaskLink.',
            "SQL" = '-- Logged Time by Linked Record
-- Total human minutes, billable minutes, and AI agent cost across all tasks
-- linked to an external entity/record via TaskLink (including descendant sub-tasks).
WITH LinkedTasks AS (
    SELECT DISTINCT
        tl."EntityID",
        tl."Entity"                                                             AS "EntityName",
        tl."RecordID",
        t."ID"                                                                  AS "TaskID",
        t."Name"                                                                AS "TaskName",
        t."AgentRunCount",
        t."AgentCost",
        t."AgentTokens"
    FROM __mj_bizappstasks."vwTaskLinks" tl
    INNER JOIN __mj_bizappstasks."vwTasks" t
        ON t."ID" = tl."TaskID"
        OR t."RootParentID" = tl."TaskID"
    WHERE 1 = 1
    {% if EntityName %}
      AND tl."Entity" = {{ EntityName | sqlString }}
    {% endif %}
    {% if RecordID %}
      AND tl."RecordID" = {{ RecordID | sqlString }}
    {% endif %}
),
FilteredEntries AS (
    SELECT
        te."TaskID",
        SUM(te."Minutes")                                                       AS "TotalMinutes",
        SUM(CASE WHEN te."IsBillable" = TRUE THEN te."Minutes" ELSE 0 END)      AS "BillableMinutes",
        COUNT(*)                                                                AS "EntryCount"
    FROM __mj_bizappstasks."TaskTimeEntry" te
    WHERE 1 = 1
    {% if StartDate %}
      AND te."WorkDate" >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND te."WorkDate" <= {{ EndDate | sqlDate }}
    {% endif %}
    GROUP BY te."TaskID"
)
SELECT
    lt."EntityID",
    lt."EntityName",
    lt."RecordID",
    COUNT(DISTINCT lt."TaskID")                                                 AS "TaskCount",
    SUM(COALESCE(fe."EntryCount", 0))                                           AS "TimeEntryCount",
    SUM(COALESCE(fe."TotalMinutes", 0))                                         AS "TotalMinutes",
    SUM(COALESCE(fe."BillableMinutes", 0))                                      AS "BillableMinutes",
    SUM(COALESCE(lt."AgentRunCount", 0))                                        AS "AgentRunCount",
    SUM(COALESCE(lt."AgentCost", CAST(0 AS NUMERIC(19, 8))))                    AS "AgentTotalCost",
    SUM(COALESCE(lt."AgentTokens", 0))                                          AS "AgentTotalTokens"
FROM LinkedTasks lt
LEFT JOIN FilteredEntries fe ON fe."TaskID" = lt."TaskID"
GROUP BY
    lt."EntityID",
    lt."EntityName",
    lt."RecordID"
ORDER BY
    SUM(COALESCE(fe."TotalMinutes", 0)) DESC,
    lt."EntityName" ASC,
    lt."RecordID" ASC;
',
            "TechnicalDescription" = 'Joins __mj_BizAppsTasks.vwTaskLinks to __mj_BizAppsTasks.vwTasks (matching TaskID or RootParentID) and aggregates __mj_BizAppsTasks.TaskTimeEntry. Optional Nunjucks filters for EntityName, RecordID, StartDate, and EndDate.',
            "QualityRank" = 9,
            "ExecutionCostRank" = 3,
            "UsesTemplate" = TRUE
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid OR ("CategoryID" = (SELECT "ID" FROM ${mjSchema}."QueryCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'Logged Time by Linked Record');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777751'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'EntityName')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777751'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid, 'EntityName', 'string', FALSE, 'Optional target Entity Name filter on TaskLink.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid,
            "Name" = 'EntityName',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional target Entity Name filter on TaskLink.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777751'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'EntityName');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777752'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'RecordID')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777752'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid, 'RecordID', 'string', FALSE, 'Optional target RecordID filter on TaskLink.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid,
            "Name" = 'RecordID',
            "Type" = 'string',
            "IsRequired" = FALSE,
            "Description" = 'Optional target RecordID filter on TaskLink.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777752'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'RecordID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777753'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'StartDate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777753'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid, 'StartDate', 'date', FALSE, 'Optional inclusive start date for TaskTimeEntry.WorkDate.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid,
            "Name" = 'StartDate',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive start date for TaskTimeEntry.WorkDate.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777753'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'StartDate');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."QueryParameter" WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777754'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'EndDate')) THEN
        INSERT INTO ${mjSchema}."QueryParameter" ("ID", "QueryID", "Name", "Type", "IsRequired", "Description", "DetectionMethod")
        VALUES ('A1B2C3D4-7777-4A77-8777-777777777754'::uuid, 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid, 'EndDate', 'date', FALSE, 'Optional inclusive end date for TaskTimeEntry.WorkDate.', 'Manual');
    ELSE
        UPDATE ${mjSchema}."QueryParameter"
        SET "QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid,
            "Name" = 'EndDate',
            "Type" = 'date',
            "IsRequired" = FALSE,
            "Description" = 'Optional inclusive end date for TaskTimeEntry.WorkDate.',
            "DetectionMethod" = 'Manual'
        WHERE "ID" = 'A1B2C3D4-7777-4A77-8777-777777777754'::uuid OR ("QueryID" = 'A1B2C3D4-7777-4A77-8777-777777777705'::uuid AND "Name" = 'EndDate');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Remote Operation Categories (metadata/remote-operation-categories/.tasks-remote-operation-categories.json — 2 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperationCategory" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555500'::uuid OR ("Name" = 'Time Tracking')) THEN
        INSERT INTO ${mjSchema}."RemoteOperationCategory" ("ID", "Name", "Description", "ParentID")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555500'::uuid, 'Time Tracking', 'Remote operations for BizApps Tasks time tracking, stopwatch timers, combined human + agent task effort rollups, and timesheet submission/approval workflows.', NULL);
    ELSE
        UPDATE ${mjSchema}."RemoteOperationCategory"
        SET "Name" = 'Time Tracking',
            "Description" = 'Remote operations for BizApps Tasks time tracking, stopwatch timers, combined human + agent task effort rollups, and timesheet submission/approval workflows.',
            "ParentID" = NULL
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555500'::uuid OR ("Name" = 'Time Tracking');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperationCategory" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B00'::uuid OR ("Name" = 'Tasks and Playbooks')) THEN
        INSERT INTO ${mjSchema}."RemoteOperationCategory" ("ID", "Name", "Description", "ParentID")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B00'::uuid, 'Tasks and Playbooks', 'Remote operations for bulk task mutations, multi-entity template playbooks, and scheduled recurring close/rollover launches.', NULL);
    ELSE
        UPDATE ${mjSchema}."RemoteOperationCategory"
        SET "Name" = 'Tasks and Playbooks',
            "Description" = 'Remote operations for bulk task mutations, multi-entity template playbooks, and scheduled recurring close/rollover launches.',
            "ParentID" = NULL
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B00'::uuid OR ("Name" = 'Tasks and Playbooks');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Remote Operations (metadata/remote-operations/.tasks-remote-operations.json — 9 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555501'::uuid OR ("Name" = 'Start Timer')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555501'::uuid, 'Start Timer', 'Tasks.StartTimer', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1), 'Starts a stopwatch timer on a task for the given person (defaulting to the current user''s linked Person). If a timer is already running for that person on the same task, returns the existing timer idempotently. If a timer is running on a different task, atomically stops it (splitting any cross-midnight interval into business-day TaskTimeEntry rows) and starts the new timer inside one database transaction.', 'StartTimerInput', '/**
 * Input for `Tasks.StartTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StartTimerInput {
    TaskID: string;
    PersonID?: string;
    Notes?: string;
    IsBillable?: boolean;
}
', FALSE, 'StartTimerOutput', '/**
 * Output for `Tasks.StartTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StartTimerOutput {
    Success: boolean;
    Message: string;
    TimerID?: string;
    StartedAt?: string;
    AutoStoppedEntryIDs?: string[];
    AutoStoppedMinutes?: number;
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Start Timer',
            "OperationKey" = 'Tasks.StartTimer',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1),
            "Description" = 'Starts a stopwatch timer on a task for the given person (defaulting to the current user''s linked Person). If a timer is already running for that person on the same task, returns the existing timer idempotently. If a timer is running on a different task, atomically stops it (splitting any cross-midnight interval into business-day TaskTimeEntry rows) and starts the new timer inside one database transaction.',
            "InputTypeName" = 'StartTimerInput',
            "InputTypeDefinition" = '/**
 * Input for `Tasks.StartTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StartTimerInput {
    TaskID: string;
    PersonID?: string;
    Notes?: string;
    IsBillable?: boolean;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'StartTimerOutput',
            "OutputTypeDefinition" = '/**
 * Output for `Tasks.StartTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StartTimerOutput {
    Success: boolean;
    Message: string;
    TimerID?: string;
    StartedAt?: string;
    AutoStoppedEntryIDs?: string[];
    AutoStoppedMinutes?: number;
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555501'::uuid OR ("Name" = 'Start Timer');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555502'::uuid OR ("Name" = 'Stop Timer')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555502'::uuid, 'Stop Timer', 'Tasks.StopTimer', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1), 'Stops the active stopwatch timer for the given person (defaulting to the current user''s linked Person), converts the elapsed interval into one or more business-day TaskTimeEntry rows with Source = ''Timer'' using the person''s resolved business timezone, and deletes the TaskTimer row inside one database transaction.', 'StopTimerInput', '/**
 * Input for `Tasks.StopTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StopTimerInput {
    PersonID?: string;
    Notes?: string;
    IsBillable?: boolean;
    EndedAt?: string;
    DiscardIfUnderSeconds?: number;
}
', FALSE, 'StopTimerOutput', '/**
 * Output for `Tasks.StopTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StopTimerOutput {
    Success: boolean;
    Message: string;
    CreatedTimeEntryIDs: string[];
    TotalMinutes: number;
    Discarded: boolean;
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Stop Timer',
            "OperationKey" = 'Tasks.StopTimer',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1),
            "Description" = 'Stops the active stopwatch timer for the given person (defaulting to the current user''s linked Person), converts the elapsed interval into one or more business-day TaskTimeEntry rows with Source = ''Timer'' using the person''s resolved business timezone, and deletes the TaskTimer row inside one database transaction.',
            "InputTypeName" = 'StopTimerInput',
            "InputTypeDefinition" = '/**
 * Input for `Tasks.StopTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StopTimerInput {
    PersonID?: string;
    Notes?: string;
    IsBillable?: boolean;
    EndedAt?: string;
    DiscardIfUnderSeconds?: number;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'StopTimerOutput',
            "OutputTypeDefinition" = '/**
 * Output for `Tasks.StopTimer`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface StopTimerOutput {
    Success: boolean;
    Message: string;
    CreatedTimeEntryIDs: string[];
    TotalMinutes: number;
    Discarded: boolean;
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555502'::uuid OR ("Name" = 'Stop Timer');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555503'::uuid OR ("Name" = 'Get Task Effort')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555503'::uuid, 'Get Task Effort', 'Tasks.GetTaskEffort', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1), 'Returns the complete human and AI agent effort breakdown for a task, optionally rolled up across all descendant sub-tasks via Task.RootParentID, with ancestor deduplication across linked AI agent runs.', 'GetTaskEffortInput', '/**
 * Input for `Tasks.GetTaskEffort`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface GetTaskEffortInput {
    TaskID: string;
    IncludeDescendants?: boolean;
}
', FALSE, 'GetTaskEffortOutput', '/**
 * Output for `Tasks.GetTaskEffort`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TaskTimeEntrySummary {
    ID: string;
    TaskID: string;
    TaskName: string;
    PersonID: string;
    PersonName: string;
    WorkDate: string;
    Minutes: number;
    StartedAt: string | null;
    EndedAt: string | null;
    Notes: string | null;
    Source: ''Manual'' | ''Timer'' | ''Imported'' | ''Agent'';
    IsBillable: boolean;
    TimesheetID: string | null;
    TimesheetStatus: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'' | null;
}

export interface TaskAgentRunSummary {
    ID: string;
    TaskID: string;
    TaskName: string;
    AIAgentRunID: string;
    AgentID: string;
    AgentName: string;
    ParentRunID: string | null;
    Role: ''Executed'' | ''Assisted'' | ''Reviewed'' | ''Planned'' | ''Triaged'';
    Status: string;
    StartedAt: string;
    CompletedAt: string | null;
    DurationSeconds: number;
    TotalTokensUsed: number;
    TotalCost: number;
    Notes: string | null;
    CountedInTotals: boolean;
}

export interface GetTaskEffortOutput {
    TaskID: string;
    IncludeDescendants: boolean;
    EstimatedMinutes: number | null;
    DirectLoggedMinutes: number;
    RolledUpLoggedMinutes: number;
    BillableMinutes: number;
    NonBillableMinutes: number;
    VarianceMinutes: number | null;
    DirectAgentRunCount: number;
    RolledUpAgentRunCount: number;
    AgentWallClockSeconds: number;
    AgentTotalTokens: number;
    AgentTotalCost: number;
    TimeEntries: TaskTimeEntrySummary[];
    AgentRuns: TaskAgentRunSummary[];
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Get Task Effort',
            "OperationKey" = 'Tasks.GetTaskEffort',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1),
            "Description" = 'Returns the complete human and AI agent effort breakdown for a task, optionally rolled up across all descendant sub-tasks via Task.RootParentID, with ancestor deduplication across linked AI agent runs.',
            "InputTypeName" = 'GetTaskEffortInput',
            "InputTypeDefinition" = '/**
 * Input for `Tasks.GetTaskEffort`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface GetTaskEffortInput {
    TaskID: string;
    IncludeDescendants?: boolean;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'GetTaskEffortOutput',
            "OutputTypeDefinition" = '/**
 * Output for `Tasks.GetTaskEffort`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TaskTimeEntrySummary {
    ID: string;
    TaskID: string;
    TaskName: string;
    PersonID: string;
    PersonName: string;
    WorkDate: string;
    Minutes: number;
    StartedAt: string | null;
    EndedAt: string | null;
    Notes: string | null;
    Source: ''Manual'' | ''Timer'' | ''Imported'' | ''Agent'';
    IsBillable: boolean;
    TimesheetID: string | null;
    TimesheetStatus: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'' | null;
}

export interface TaskAgentRunSummary {
    ID: string;
    TaskID: string;
    TaskName: string;
    AIAgentRunID: string;
    AgentID: string;
    AgentName: string;
    ParentRunID: string | null;
    Role: ''Executed'' | ''Assisted'' | ''Reviewed'' | ''Planned'' | ''Triaged'';
    Status: string;
    StartedAt: string;
    CompletedAt: string | null;
    DurationSeconds: number;
    TotalTokensUsed: number;
    TotalCost: number;
    Notes: string | null;
    CountedInTotals: boolean;
}

export interface GetTaskEffortOutput {
    TaskID: string;
    IncludeDescendants: boolean;
    EstimatedMinutes: number | null;
    DirectLoggedMinutes: number;
    RolledUpLoggedMinutes: number;
    BillableMinutes: number;
    NonBillableMinutes: number;
    VarianceMinutes: number | null;
    DirectAgentRunCount: number;
    RolledUpAgentRunCount: number;
    AgentWallClockSeconds: number;
    AgentTotalTokens: number;
    AgentTotalCost: number;
    TimeEntries: TaskTimeEntrySummary[];
    AgentRuns: TaskAgentRunSummary[];
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555503'::uuid OR ("Name" = 'Get Task Effort');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555504'::uuid OR ("Name" = 'Submit Timesheet')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555504'::uuid, 'Submit Timesheet', 'Tasks.SubmitTimesheet', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1), 'Submits a Draft or Rejected timesheet for a period: stops any running timer whose business date falls in the period, attaches all unlinked TaskTimeEntry rows in [PeriodStart..PeriodEnd], computes TotalMinutes and BillableMinutes, resolves approvers per part (carrying forward unchanged Approved parts on resubmit), and spawns TIMESHEET_APPROVAL tasks in the Tasks inbox inside one database transaction.', 'SubmitTimesheetInput', '/**
 * Input for `Tasks.SubmitTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface SubmitTimesheetInput {
    TimesheetID?: string;
    PersonID?: string;
    PeriodStart?: string;
    PeriodEnd?: string;
    Notes?: string;
}
', FALSE, 'SubmitTimesheetOutput', '/**
 * Output for `Tasks.SubmitTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TimesheetPartSummary {
    TimesheetApprovalID: string;
    ScopeTaskID: string | null;
    ScopeTaskName: string | null;
    ApprovalTaskID: string;
    ApproverPersonIDs: string[];
    Minutes: number;
    BillableMinutes: number;
    EntryCount: number;
    Status: ''Pending'' | ''Approved'' | ''Rejected'' | ''Canceled'';
    CarriedForward: boolean;
}

export interface SubmitTimesheetOutput {
    Success: boolean;
    Message: string;
    TimesheetID?: string;
    Status?: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'';
    SubmissionRound?: number;
    TotalMinutes?: number;
    BillableMinutes?: number;
    Parts?: TimesheetPartSummary[];
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Submit Timesheet',
            "OperationKey" = 'Tasks.SubmitTimesheet',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1),
            "Description" = 'Submits a Draft or Rejected timesheet for a period: stops any running timer whose business date falls in the period, attaches all unlinked TaskTimeEntry rows in [PeriodStart..PeriodEnd], computes TotalMinutes and BillableMinutes, resolves approvers per part (carrying forward unchanged Approved parts on resubmit), and spawns TIMESHEET_APPROVAL tasks in the Tasks inbox inside one database transaction.',
            "InputTypeName" = 'SubmitTimesheetInput',
            "InputTypeDefinition" = '/**
 * Input for `Tasks.SubmitTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface SubmitTimesheetInput {
    TimesheetID?: string;
    PersonID?: string;
    PeriodStart?: string;
    PeriodEnd?: string;
    Notes?: string;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'SubmitTimesheetOutput',
            "OutputTypeDefinition" = '/**
 * Output for `Tasks.SubmitTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TimesheetPartSummary {
    TimesheetApprovalID: string;
    ScopeTaskID: string | null;
    ScopeTaskName: string | null;
    ApprovalTaskID: string;
    ApproverPersonIDs: string[];
    Minutes: number;
    BillableMinutes: number;
    EntryCount: number;
    Status: ''Pending'' | ''Approved'' | ''Rejected'' | ''Canceled'';
    CarriedForward: boolean;
}

export interface SubmitTimesheetOutput {
    Success: boolean;
    Message: string;
    TimesheetID?: string;
    Status?: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'';
    SubmissionRound?: number;
    TotalMinutes?: number;
    BillableMinutes?: number;
    Parts?: TimesheetPartSummary[];
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555504'::uuid OR ("Name" = 'Submit Timesheet');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555505'::uuid OR ("Name" = 'Withdraw Timesheet')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555505'::uuid, 'Withdraw Timesheet', 'Tasks.WithdrawTimesheet', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1), 'Withdraws a Submitted timesheet back to Draft so the worker can edit time entries, canceling all Pending TimesheetApproval rows and their backing approval tasks inside one database transaction.', 'WithdrawTimesheetInput', '/**
 * Input for `Tasks.WithdrawTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawTimesheetInput {
    TimesheetID: string;
    Reason?: string;
}
', FALSE, 'WithdrawTimesheetOutput', '/**
 * Output for `Tasks.WithdrawTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawTimesheetOutput {
    Success: boolean;
    Message: string;
    TimesheetID?: string;
    Status?: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'';
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Withdraw Timesheet',
            "OperationKey" = 'Tasks.WithdrawTimesheet',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1),
            "Description" = 'Withdraws a Submitted timesheet back to Draft so the worker can edit time entries, canceling all Pending TimesheetApproval rows and their backing approval tasks inside one database transaction.',
            "InputTypeName" = 'WithdrawTimesheetInput',
            "InputTypeDefinition" = '/**
 * Input for `Tasks.WithdrawTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawTimesheetInput {
    TimesheetID: string;
    Reason?: string;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'WithdrawTimesheetOutput',
            "OutputTypeDefinition" = '/**
 * Output for `Tasks.WithdrawTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawTimesheetOutput {
    Success: boolean;
    Message: string;
    TimesheetID?: string;
    Status?: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'';
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555505'::uuid OR ("Name" = 'Withdraw Timesheet');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555506'::uuid OR ("Name" = 'Reopen Timesheet')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-5555-4A55-8555-555555555506'::uuid, 'Reopen Timesheet', 'Tasks.ReopenTimesheet', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1), 'Reopens an Approved timesheet back to Draft for correction. Requires the Manage Timesheets authorization and a non-empty Reason, and records a TaskActivity audit entry.', 'ReopenTimesheetInput', '/**
 * Input for `Tasks.ReopenTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReopenTimesheetInput {
    TimesheetID: string;
    Reason: string;
}
', FALSE, 'ReopenTimesheetOutput', '/**
 * Output for `Tasks.ReopenTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReopenTimesheetOutput {
    Success: boolean;
    Message: string;
    TimesheetID?: string;
    Status?: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'';
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Reopen Timesheet',
            "OperationKey" = 'Tasks.ReopenTimesheet',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Time Tracking') LIMIT 1),
            "Description" = 'Reopens an Approved timesheet back to Draft for correction. Requires the Manage Timesheets authorization and a non-empty Reason, and records a TaskActivity audit entry.',
            "InputTypeName" = 'ReopenTimesheetInput',
            "InputTypeDefinition" = '/**
 * Input for `Tasks.ReopenTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReopenTimesheetInput {
    TimesheetID: string;
    Reason: string;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'ReopenTimesheetOutput',
            "OutputTypeDefinition" = '/**
 * Output for `Tasks.ReopenTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReopenTimesheetOutput {
    Success: boolean;
    Message: string;
    TimesheetID?: string;
    Status?: ''Draft'' | ''Submitted'' | ''Approved'' | ''Rejected'';
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-5555-4A55-8555-555555555506'::uuid OR ("Name" = 'Reopen Timesheet');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B01'::uuid OR ("Name" = 'Bulk Update Tasks')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B01'::uuid, 'Bulk Update Tasks', 'BizAppsTasks.BulkUpdateTasks', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Tasks and Playbooks') LIMIT 1), 'Performs server-side Asana-grade bulk mutations on up to 500 tasks (reassign, set or shift due/start dates, update status, priority, organization/company scope, category, task type/stage, or attach a tag) through BaseEntity save pipelines with per-task partial-failure reporting.', 'TasksBulkUpdateInput', '/**
 * Input for `BizAppsTasks.BulkUpdateTasks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksBulkUpdateInput {
    TaskIDs: string[];
    Status?: ''Open'' | ''InProgress'' | ''Completed'' | ''Cancelled'' | ''Paused'' | ''Blocked'' | null;
    Priority?: ''Low'' | ''Normal'' | ''High'' | ''Urgent'' | null;
    DueDateMode?: ''unchanged'' | ''set'' | ''shift'' | ''clear'';
    DueAt?: string | null;
    ShiftDays?: number | null;
    StartDateMode?: ''unchanged'' | ''set'' | ''clear'';
    StartedAt?: string | null;
    AssigneeMode?: ''unchanged'' | ''replace'' | ''add'' | ''clear'';
    AssigneeEntityName?: string | null;
    AssigneeRecordID?: string | null;
    AssigneeRoleID?: string | null;
    OrganizationMode?: ''unchanged'' | ''set'' | ''clear'';
    OrganizationID?: string | null;
    CategoryMode?: ''unchanged'' | ''set'' | ''clear'';
    CategoryID?: string | null;
    TypeID?: string | null;
    TaskTypeStatusID?: string | null;
    AddTagID?: string | null;
}
', FALSE, 'TasksBulkUpdateOutput', '/**
 * Output for `BizAppsTasks.BulkUpdateTasks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksBulkUpdateFailure {
    TaskID: string;
    Error: string;
}

export interface TasksBulkUpdateOutput {
    TotalRequested: number;
    UpdatedCount: number;
    FailedCount: number;
    UpdatedTaskIDs: string[];
    Failures: TasksBulkUpdateFailure[];
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Bulk Update Tasks',
            "OperationKey" = 'BizAppsTasks.BulkUpdateTasks',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Tasks and Playbooks') LIMIT 1),
            "Description" = 'Performs server-side Asana-grade bulk mutations on up to 500 tasks (reassign, set or shift due/start dates, update status, priority, organization/company scope, category, task type/stage, or attach a tag) through BaseEntity save pipelines with per-task partial-failure reporting.',
            "InputTypeName" = 'TasksBulkUpdateInput',
            "InputTypeDefinition" = '/**
 * Input for `BizAppsTasks.BulkUpdateTasks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksBulkUpdateInput {
    TaskIDs: string[];
    Status?: ''Open'' | ''InProgress'' | ''Completed'' | ''Cancelled'' | ''Paused'' | ''Blocked'' | null;
    Priority?: ''Low'' | ''Normal'' | ''High'' | ''Urgent'' | null;
    DueDateMode?: ''unchanged'' | ''set'' | ''shift'' | ''clear'';
    DueAt?: string | null;
    ShiftDays?: number | null;
    StartDateMode?: ''unchanged'' | ''set'' | ''clear'';
    StartedAt?: string | null;
    AssigneeMode?: ''unchanged'' | ''replace'' | ''add'' | ''clear'';
    AssigneeEntityName?: string | null;
    AssigneeRecordID?: string | null;
    AssigneeRoleID?: string | null;
    OrganizationMode?: ''unchanged'' | ''set'' | ''clear'';
    OrganizationID?: string | null;
    CategoryMode?: ''unchanged'' | ''set'' | ''clear'';
    CategoryID?: string | null;
    TypeID?: string | null;
    TaskTypeStatusID?: string | null;
    AddTagID?: string | null;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'TasksBulkUpdateOutput',
            "OutputTypeDefinition" = '/**
 * Output for `BizAppsTasks.BulkUpdateTasks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksBulkUpdateFailure {
    TaskID: string;
    Error: string;
}

export interface TasksBulkUpdateOutput {
    TotalRequested: number;
    UpdatedCount: number;
    FailedCount: number;
    UpdatedTaskIDs: string[];
    Failures: TasksBulkUpdateFailure[];
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B01'::uuid OR ("Name" = 'Bulk Update Tasks');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B02'::uuid OR ("Name" = 'Instantiate Template')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B02'::uuid, 'Instantiate Template', 'BizAppsTasks.InstantiateTemplate', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Tasks and Playbooks') LIMIT 1), 'Instantiates a Task Template playbook on the server with relative due-date offsets from StartDate, parent/child hierarchy, TaskDependency wiring, role placeholder assignments, and optional target Organization/Company scoping.', 'TasksInstantiateTemplateInput', '/**
 * Input for `BizAppsTasks.InstantiateTemplate`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TemplateRoleAssignmentInput {
    RoleID: string;
    EntityName: string;
    RecordID: string;
}

export interface TasksInstantiateTemplateInput {
    TemplateID: string;
    StartDate: string;
    CategoryID?: string | null;
    OrganizationID?: string | null;
    RoleAssignments?: TemplateRoleAssignmentInput[];
}
', FALSE, 'TasksInstantiateTemplateOutput', '/**
 * Output for `BizAppsTasks.InstantiateTemplate`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksInstantiateTemplateOutput {
    TemplateID: string;
    CreatedCount: number;
    CreatedTaskIDs: string[];
    OrganizationID: string | null;
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Instantiate Template',
            "OperationKey" = 'BizAppsTasks.InstantiateTemplate',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Tasks and Playbooks') LIMIT 1),
            "Description" = 'Instantiates a Task Template playbook on the server with relative due-date offsets from StartDate, parent/child hierarchy, TaskDependency wiring, role placeholder assignments, and optional target Organization/Company scoping.',
            "InputTypeName" = 'TasksInstantiateTemplateInput',
            "InputTypeDefinition" = '/**
 * Input for `BizAppsTasks.InstantiateTemplate`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TemplateRoleAssignmentInput {
    RoleID: string;
    EntityName: string;
    RecordID: string;
}

export interface TasksInstantiateTemplateInput {
    TemplateID: string;
    StartDate: string;
    CategoryID?: string | null;
    OrganizationID?: string | null;
    RoleAssignments?: TemplateRoleAssignmentInput[];
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'TasksInstantiateTemplateOutput',
            "OutputTypeDefinition" = '/**
 * Output for `BizAppsTasks.InstantiateTemplate`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksInstantiateTemplateOutput {
    TemplateID: string;
    CreatedCount: number;
    CreatedTaskIDs: string[];
    OrganizationID: string | null;
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B02'::uuid OR ("Name" = 'Instantiate Template');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."RemoteOperation" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B03'::uuid OR ("Name" = 'Run Recurring Playbooks')) THEN
        INSERT INTO ${mjSchema}."RemoteOperation" ("ID", "Name", "OperationKey", "CategoryID", "Description", "InputTypeName", "InputTypeDefinition", "InputTypeIsArray", "OutputTypeName", "OutputTypeDefinition", "OutputTypeIsArray", "ExecutionMode", "RequiresSystemUser", "GenerationType", "CodeApprovalStatus", "Status")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B03'::uuid, 'Run Recurring Playbooks', 'BizAppsTasks.RunRecurringPlaybooks', (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Tasks and Playbooks') LIMIT 1), 'Idempotently instantiates a recurring Task Template playbook (such as Month-End or Quarter-End Financial Close) across explicit Organizations or every active mirrored internal Company (Organization.LinkedCompanyID IS NOT NULL) using a PeriodKey marker to prevent duplicate launches.', 'TasksRunRecurringPlaybooksInput', '/**
 * Input for `BizAppsTasks.RunRecurringPlaybooks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TemplateRoleAssignmentInput {
    RoleID: string;
    EntityName: string;
    RecordID: string;
}

export interface TasksRunRecurringPlaybooksInput {
    TemplateID: string;
    AnchorDate: string;
    PeriodKey: string;
    OrganizationIDs?: string[];
    AllMirroredCompanies?: boolean;
    CategoryID?: string | null;
    RoleAssignments?: TemplateRoleAssignmentInput[];
    DryRun?: boolean;
}
', FALSE, 'TasksRunRecurringPlaybooksOutput', '/**
 * Output for `BizAppsTasks.RunRecurringPlaybooks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RecurringPlaybookOrgResult {
    OrganizationID: string;
    OrganizationName: string;
    Status: ''created'' | ''skipped'' | ''dry-run'' | ''failed'';
    CreatedCount: number;
    CreatedTaskIDs: string[];
    Reason?: string;
}

export interface TasksRunRecurringPlaybooksOutput {
    TemplateID: string;
    PeriodKey: string;
    AnchorDate: string;
    DryRun: boolean;
    TargetOrganizations: number;
    LaunchedCount: number;
    SkippedCount: number;
    FailedCount: number;
    TotalTasksCreated: number;
    Results: RecurringPlaybookOrgResult[];
}
', FALSE, 'Sync', FALSE, 'Manual', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."RemoteOperation"
        SET "Name" = 'Run Recurring Playbooks',
            "OperationKey" = 'BizAppsTasks.RunRecurringPlaybooks',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."RemoteOperationCategory" WHERE LOWER("Name") = LOWER('Tasks and Playbooks') LIMIT 1),
            "Description" = 'Idempotently instantiates a recurring Task Template playbook (such as Month-End or Quarter-End Financial Close) across explicit Organizations or every active mirrored internal Company (Organization.LinkedCompanyID IS NOT NULL) using a PeriodKey marker to prevent duplicate launches.',
            "InputTypeName" = 'TasksRunRecurringPlaybooksInput',
            "InputTypeDefinition" = '/**
 * Input for `BizAppsTasks.RunRecurringPlaybooks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TemplateRoleAssignmentInput {
    RoleID: string;
    EntityName: string;
    RecordID: string;
}

export interface TasksRunRecurringPlaybooksInput {
    TemplateID: string;
    AnchorDate: string;
    PeriodKey: string;
    OrganizationIDs?: string[];
    AllMirroredCompanies?: boolean;
    CategoryID?: string | null;
    RoleAssignments?: TemplateRoleAssignmentInput[];
    DryRun?: boolean;
}
',
            "InputTypeIsArray" = FALSE,
            "OutputTypeName" = 'TasksRunRecurringPlaybooksOutput',
            "OutputTypeDefinition" = '/**
 * Output for `BizAppsTasks.RunRecurringPlaybooks`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RecurringPlaybookOrgResult {
    OrganizationID: string;
    OrganizationName: string;
    Status: ''created'' | ''skipped'' | ''dry-run'' | ''failed'';
    CreatedCount: number;
    CreatedTaskIDs: string[];
    Reason?: string;
}

export interface TasksRunRecurringPlaybooksOutput {
    TemplateID: string;
    PeriodKey: string;
    AnchorDate: string;
    DryRun: boolean;
    TargetOrganizations: number;
    LaunchedCount: number;
    SkippedCount: number;
    FailedCount: number;
    TotalTasksCreated: number;
    Results: RecurringPlaybookOrgResult[];
}
',
            "OutputTypeIsArray" = FALSE,
            "ExecutionMode" = 'Sync',
            "RequiresSystemUser" = FALSE,
            "GenerationType" = 'Manual',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B03'::uuid OR ("Name" = 'Run Recurring Playbooks');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Templates (metadata/templates/.task-notification-email-templates.json — 2 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Template" WHERE "ID" = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid OR ("Name" = 'MJ_BizApps_Tasks: Task Completed - Email')) THEN
        INSERT INTO ${mjSchema}."Template" ("ID", "IsActive", "Name", "Description", "UserID")
        VALUES ('CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid, TRUE, 'MJ_BizApps_Tasks: Task Completed - Email', 'Email sent to a task''s assignees when the task is marked completed. Rendered by MJ''s NotificationEngine with { taskName, title, message }.', (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1));
    ELSE
        UPDATE ${mjSchema}."Template"
        SET "IsActive" = TRUE,
            "Name" = 'MJ_BizApps_Tasks: Task Completed - Email',
            "Description" = 'Email sent to a task''s assignees when the task is marked completed. Rendered by MJ''s NotificationEngine with { taskName, title, message }.',
            "UserID" = (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1)
        WHERE "ID" = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid OR ("Name" = 'MJ_BizApps_Tasks: Task Completed - Email');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."TemplateContent" WHERE "ID" = 'DB800A95-FC85-4E23-B84A-6B1FBB9A1207'::uuid OR ("TemplateID" = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid AND "TypeID" = (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1))) THEN
        INSERT INTO ${mjSchema}."TemplateContent" ("ID", "TemplateID", "TypeID", "TemplateText", "Priority", "IsActive")
        VALUES ('DB800A95-FC85-4E23-B84A-6B1FBB9A1207'::uuid, 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid, (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1), '<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, ''Segoe UI'', Roboto, ''Helvetica Neue'', Arial, sans-serif;
            line-height: 1.6;
            color: #333;
            margin: 0;
            padding: 0;
            background-color: #f5f5f5;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background: white;
            border-radius: 8px;
            overflow: hidden;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        .header {
            background: #2E7D32;
            color: white;
            padding: 24px 20px;
            text-align: center;
        }
        .header h2 {
            margin: 0;
            font-size: 22px;
            font-weight: 600;
        }
        .content {
            padding: 24px 20px;
        }
        .content p {
            margin: 0 0 15px 0;
            font-size: 16px;
        }
        .task-info {
            background: #f9f9f9;
            border-left: 4px solid #2E7D32;
            padding: 15px;
            margin: 20px 0;
        }
        .task-info .title {
            font-weight: 600;
            font-size: 18px;
            margin-bottom: 5px;
        }
        .task-info .meta {
            color: #666;
            font-size: 14px;
        }
        .footer {
            text-align: center;
            color: #666;
            font-size: 12px;
            padding: 20px;
            background: #f9f9f9;
            border-top: 1px solid #eee;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h2>{{ title }}</h2>
        </div>
        <div class="content">
            <p>{{ message }}</p>
            <div class="task-info">
                <div class="title">{{ taskName }}</div>
                <div class="meta">Status: Completed</div>
            </div>
        </div>
        <div class="footer">
            <p>This is an automated notification from MemberJunction Tasks.</p>
            <p>You can turn Task Completed emails off in your notification preferences.</p>
        </div>
    </div>
</body>
</html>
', 100, TRUE);
    ELSE
        UPDATE ${mjSchema}."TemplateContent"
        SET "TemplateID" = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid,
            "TypeID" = (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1),
            "TemplateText" = '<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, ''Segoe UI'', Roboto, ''Helvetica Neue'', Arial, sans-serif;
            line-height: 1.6;
            color: #333;
            margin: 0;
            padding: 0;
            background-color: #f5f5f5;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background: white;
            border-radius: 8px;
            overflow: hidden;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        .header {
            background: #2E7D32;
            color: white;
            padding: 24px 20px;
            text-align: center;
        }
        .header h2 {
            margin: 0;
            font-size: 22px;
            font-weight: 600;
        }
        .content {
            padding: 24px 20px;
        }
        .content p {
            margin: 0 0 15px 0;
            font-size: 16px;
        }
        .task-info {
            background: #f9f9f9;
            border-left: 4px solid #2E7D32;
            padding: 15px;
            margin: 20px 0;
        }
        .task-info .title {
            font-weight: 600;
            font-size: 18px;
            margin-bottom: 5px;
        }
        .task-info .meta {
            color: #666;
            font-size: 14px;
        }
        .footer {
            text-align: center;
            color: #666;
            font-size: 12px;
            padding: 20px;
            background: #f9f9f9;
            border-top: 1px solid #eee;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h2>{{ title }}</h2>
        </div>
        <div class="content">
            <p>{{ message }}</p>
            <div class="task-info">
                <div class="title">{{ taskName }}</div>
                <div class="meta">Status: Completed</div>
            </div>
        </div>
        <div class="footer">
            <p>This is an automated notification from MemberJunction Tasks.</p>
            <p>You can turn Task Completed emails off in your notification preferences.</p>
        </div>
    </div>
</body>
</html>
',
            "Priority" = 100,
            "IsActive" = TRUE
        WHERE "ID" = 'DB800A95-FC85-4E23-B84A-6B1FBB9A1207'::uuid OR ("TemplateID" = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C'::uuid AND "TypeID" = (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1));
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Template" WHERE "ID" = '19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid OR ("Name" = 'MJ_BizApps_Tasks: Task Overdue - Email')) THEN
        INSERT INTO ${mjSchema}."Template" ("ID", "IsActive", "Name", "Description", "UserID")
        VALUES ('19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid, TRUE, 'MJ_BizApps_Tasks: Task Overdue - Email', 'Email sent to a task''s assignees and creator when the task is past its due date, and again as a reminder when the task''s notification config repeats. Rendered by MJ''s NotificationEngine with { taskName, title, message, dueDate, status, priority, isReminder }.', (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1));
    ELSE
        UPDATE ${mjSchema}."Template"
        SET "IsActive" = TRUE,
            "Name" = 'MJ_BizApps_Tasks: Task Overdue - Email',
            "Description" = 'Email sent to a task''s assignees and creator when the task is past its due date, and again as a reminder when the task''s notification config repeats. Rendered by MJ''s NotificationEngine with { taskName, title, message, dueDate, status, priority, isReminder }.',
            "UserID" = (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1)
        WHERE "ID" = '19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid OR ("Name" = 'MJ_BizApps_Tasks: Task Overdue - Email');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."TemplateContent" WHERE "ID" = '7D604418-AB5A-4B04-B4BC-6ECA6398C987'::uuid OR ("TemplateID" = '19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid AND "TypeID" = (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1))) THEN
        INSERT INTO ${mjSchema}."TemplateContent" ("ID", "TemplateID", "TypeID", "TemplateText", "Priority", "IsActive")
        VALUES ('7D604418-AB5A-4B04-B4BC-6ECA6398C987'::uuid, '19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid, (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1), '<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, ''Segoe UI'', Roboto, ''Helvetica Neue'', Arial, sans-serif;
            line-height: 1.6;
            color: #333;
            margin: 0;
            padding: 0;
            background-color: #f5f5f5;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background: white;
            border-radius: 8px;
            overflow: hidden;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        .header {
            background: #C62828;
            color: white;
            padding: 24px 20px;
            text-align: center;
        }
        .header h2 {
            margin: 0;
            font-size: 22px;
            font-weight: 600;
        }
        .content {
            padding: 24px 20px;
        }
        .content p {
            margin: 0 0 15px 0;
            font-size: 16px;
        }
        .task-info {
            background: #f9f9f9;
            border-left: 4px solid #C62828;
            padding: 15px;
            margin: 20px 0;
        }
        .task-info .title {
            font-weight: 600;
            font-size: 18px;
            margin-bottom: 5px;
        }
        .task-info .meta {
            color: #666;
            font-size: 14px;
        }
        .footer {
            text-align: center;
            color: #666;
            font-size: 12px;
            padding: 20px;
            background: #f9f9f9;
            border-top: 1px solid #eee;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h2>{{ title }}</h2>
        </div>
        <div class="content">
            <p>{% if isReminder %}This task is still overdue.{% else %}A task you are assigned to or created is overdue.{% endif %}</p>
            <div class="task-info">
                <div class="title">{{ taskName }}</div>
                <div class="meta">Due: {{ dueDate }} · Status: {{ status }} · Priority: {{ priority }}</div>
            </div>
        </div>
        <div class="footer">
            <p>This is an automated notification from MemberJunction Tasks.</p>
            <p>You can turn Task Overdue emails off in your notification preferences.</p>
        </div>
    </div>
</body>
</html>
', 100, TRUE);
    ELSE
        UPDATE ${mjSchema}."TemplateContent"
        SET "TemplateID" = '19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid,
            "TypeID" = (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1),
            "TemplateText" = '<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, ''Segoe UI'', Roboto, ''Helvetica Neue'', Arial, sans-serif;
            line-height: 1.6;
            color: #333;
            margin: 0;
            padding: 0;
            background-color: #f5f5f5;
        }
        .container {
            max-width: 600px;
            margin: 20px auto;
            background: white;
            border-radius: 8px;
            overflow: hidden;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }
        .header {
            background: #C62828;
            color: white;
            padding: 24px 20px;
            text-align: center;
        }
        .header h2 {
            margin: 0;
            font-size: 22px;
            font-weight: 600;
        }
        .content {
            padding: 24px 20px;
        }
        .content p {
            margin: 0 0 15px 0;
            font-size: 16px;
        }
        .task-info {
            background: #f9f9f9;
            border-left: 4px solid #C62828;
            padding: 15px;
            margin: 20px 0;
        }
        .task-info .title {
            font-weight: 600;
            font-size: 18px;
            margin-bottom: 5px;
        }
        .task-info .meta {
            color: #666;
            font-size: 14px;
        }
        .footer {
            text-align: center;
            color: #666;
            font-size: 12px;
            padding: 20px;
            background: #f9f9f9;
            border-top: 1px solid #eee;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h2>{{ title }}</h2>
        </div>
        <div class="content">
            <p>{% if isReminder %}This task is still overdue.{% else %}A task you are assigned to or created is overdue.{% endif %}</p>
            <div class="task-info">
                <div class="title">{{ taskName }}</div>
                <div class="meta">Due: {{ dueDate }} · Status: {{ status }} · Priority: {{ priority }}</div>
            </div>
        </div>
        <div class="footer">
            <p>This is an automated notification from MemberJunction Tasks.</p>
            <p>You can turn Task Overdue emails off in your notification preferences.</p>
        </div>
    </div>
</body>
</html>
',
            "Priority" = 100,
            "IsActive" = TRUE
        WHERE "ID" = '7D604418-AB5A-4B04-B4BC-6ECA6398C987'::uuid OR ("TemplateID" = '19AEE883-7E5D-4D16-9C9D-8996486411F3'::uuid AND "TypeID" = (SELECT "ID" FROM ${mjSchema}."TemplateContentType" WHERE LOWER("Name") = LOWER('HTML') LIMIT 1));
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: User Notification Types (metadata/notification-types/.task-notification-types.json — 2 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."UserNotificationType" WHERE "ID" = '70112DCC-44C4-4731-B69C-BCC04B5A7AB7'::uuid OR ("Name" = 'Task Completed')) THEN
        INSERT INTO ${mjSchema}."UserNotificationType" ("ID", "Name", "Description", "DefaultInApp", "DefaultEmail", "DefaultSMS", "AllowUserPreference", "EmailTemplateID", "SMSTemplateID", "Icon", "Color", "AutoExpireDays", "Priority")
        VALUES ('70112DCC-44C4-4731-B69C-BCC04B5A7AB7'::uuid, 'Task Completed', 'Sent to a task''s assignees when the task is marked completed.', TRUE, TRUE, FALSE, TRUE, (SELECT "ID" FROM ${mjSchema}."Template" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Completed - Email') LIMIT 1), NULL, 'fa-circle-check', '#2E7D32', 30, 30);
    ELSE
        UPDATE ${mjSchema}."UserNotificationType"
        SET "Name" = 'Task Completed',
            "Description" = 'Sent to a task''s assignees when the task is marked completed.',
            "DefaultInApp" = TRUE,
            "DefaultEmail" = TRUE,
            "DefaultSMS" = FALSE,
            "AllowUserPreference" = TRUE,
            "EmailTemplateID" = (SELECT "ID" FROM ${mjSchema}."Template" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Completed - Email') LIMIT 1),
            "SMSTemplateID" = NULL,
            "Icon" = 'fa-circle-check',
            "Color" = '#2E7D32',
            "AutoExpireDays" = 30,
            "Priority" = 30
        WHERE "ID" = '70112DCC-44C4-4731-B69C-BCC04B5A7AB7'::uuid OR ("Name" = 'Task Completed');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."UserNotificationType" WHERE "ID" = 'BF4B3A3D-E149-41F7-8C6B-2A6A70AB1EBC'::uuid OR ("Name" = 'Task Overdue')) THEN
        INSERT INTO ${mjSchema}."UserNotificationType" ("ID", "Name", "Description", "DefaultInApp", "DefaultEmail", "DefaultSMS", "AllowUserPreference", "EmailTemplateID", "SMSTemplateID", "Icon", "Color", "AutoExpireDays", "Priority")
        VALUES ('BF4B3A3D-E149-41F7-8C6B-2A6A70AB1EBC'::uuid, 'Task Overdue', 'Sent when a task is past its due date and not completed or cancelled, and as a repeat reminder when configured.', TRUE, TRUE, FALSE, TRUE, (SELECT "ID" FROM ${mjSchema}."Template" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Overdue - Email') LIMIT 1), NULL, 'fa-clock', '#C62828', 30, 20);
    ELSE
        UPDATE ${mjSchema}."UserNotificationType"
        SET "Name" = 'Task Overdue',
            "Description" = 'Sent when a task is past its due date and not completed or cancelled, and as a repeat reminder when configured.',
            "DefaultInApp" = TRUE,
            "DefaultEmail" = TRUE,
            "DefaultSMS" = FALSE,
            "AllowUserPreference" = TRUE,
            "EmailTemplateID" = (SELECT "ID" FROM ${mjSchema}."Template" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Overdue - Email') LIMIT 1),
            "SMSTemplateID" = NULL,
            "Icon" = 'fa-clock',
            "Color" = '#C62828',
            "AutoExpireDays" = 30,
            "Priority" = 20
        WHERE "ID" = 'BF4B3A3D-E149-41F7-8C6B-2A6A70AB1EBC'::uuid OR ("Name" = 'Task Overdue');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Actions (metadata/actions/.tasks-actions.json — 5 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action" WHERE "ID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid OR ("Name" = 'Draft Work Report')) THEN
        INSERT INTO ${mjSchema}."Action" ("ID", "Name", "CategoryID", "Description", "Type", "DriverClass", "IconClass", "UserPrompt", "CodeApprovalStatus", "Status")
        VALUES ('9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'Draft Work Report', (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'Reads a person''s task and extension activity during [PeriodStart, PeriodEnd] and creates or updates a Draft MJ_BizApps_Tasks: Work Reports record with linked Work Report Items. Returns NO_ACTIVITY without creating a draft when no tasks changed in the window.', 'Custom', 'Tasks.DraftWorkReport', 'fa-solid fa-clipboard-list', 'Draft a daily or periodic 15Five work report from task activity.', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."Action"
        SET "Name" = 'Draft Work Report',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Description" = 'Reads a person''s task and extension activity during [PeriodStart, PeriodEnd] and creates or updates a Draft MJ_BizApps_Tasks: Work Reports record with linked Work Report Items. Returns NO_ACTIVITY without creating a draft when no tasks changed in the window.',
            "Type" = 'Custom',
            "DriverClass" = 'Tasks.DraftWorkReport',
            "IconClass" = 'fa-solid fa-clipboard-list',
            "UserPrompt" = 'Draft a daily or periodic 15Five work report from task activity.',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid OR ("Name" = 'Draft Work Report');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'AD6742FE-1201-4E27-8BBA-B6ECCC307159'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'PersonID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('AD6742FE-1201-4E27-8BBA-B6ECCC307159'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'PersonID', 'Input', 'Scalar', FALSE, FALSE, 'People record ID to draft for. Defaults to the Person linked to ContextUser.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'PersonID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'People record ID to draft for. Defaults to the Person linked to ContextUser.'
        WHERE "ID" = 'AD6742FE-1201-4E27-8BBA-B6ECCC307159'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'PersonID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A57F5010-1286-4655-8D8A-50A40E14AC3F'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'PeriodStart')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A57F5010-1286-4655-8D8A-50A40E14AC3F'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'PeriodStart', 'Input', 'Scalar', FALSE, FALSE, 'ISO-8601 start timestamp for the report window. Defaults to start of current local calendar day.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'PeriodStart',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'ISO-8601 start timestamp for the report window. Defaults to start of current local calendar day.'
        WHERE "ID" = 'A57F5010-1286-4655-8D8A-50A40E14AC3F'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'PeriodStart');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B8A3D426-E158-44C5-B25C-546F50FCE8AD'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'PeriodEnd')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B8A3D426-E158-44C5-B25C-546F50FCE8AD'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'PeriodEnd', 'Input', 'Scalar', FALSE, FALSE, 'ISO-8601 end timestamp for the report window. Defaults to end of current local calendar day.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'PeriodEnd',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'ISO-8601 end timestamp for the report window. Defaults to end of current local calendar day.'
        WHERE "ID" = 'B8A3D426-E158-44C5-B25C-546F50FCE8AD'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'PeriodEnd');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'E3EDA013-309A-48FB-B71A-B42DC7EB35C8'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'Title')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('E3EDA013-309A-48FB-B71A-B42DC7EB35C8'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'Title', 'Input', 'Scalar', FALSE, FALSE, 'Optional headline for the work report (e.g., Daily 15Five — 2026-11-09).');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'Title',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional headline for the work report (e.g., Daily 15Five — 2026-11-09).'
        WHERE "ID" = 'E3EDA013-309A-48FB-B71A-B42DC7EB35C8'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'Title');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'F514554A-5238-458B-B2B7-0D48C63DB161'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'Body')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('F514554A-5238-458B-B2B7-0D48C63DB161'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'Body', 'Input', 'Scalar', FALSE, FALSE, 'Optional custom markdown body drafted by the agent; when omitted, a concise 5-minute report is synthesized from task activity.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'Body',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional custom markdown body drafted by the agent; when omitted, a concise 5-minute report is synthesized from task activity.'
        WHERE "ID" = 'F514554A-5238-458B-B2B7-0D48C63DB161'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'Body');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '046F6373-300D-42DD-8E2C-41F49D3CDB87'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'AuthoredByAgentRunID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('046F6373-300D-42DD-8E2C-41F49D3CDB87'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'AuthoredByAgentRunID', 'Input', 'Scalar', FALSE, FALSE, 'Optional MJ: AI Agent Runs ID that authored the draft.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'AuthoredByAgentRunID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional MJ: AI Agent Runs ID that authored the draft.'
        WHERE "ID" = '046F6373-300D-42DD-8E2C-41F49D3CDB87'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'AuthoredByAgentRunID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'AF6103FC-AC52-4A3C-9054-74D24C613A25'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'TimezoneOffsetMinutes')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('AF6103FC-AC52-4A3C-9054-74D24C613A25'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'TimezoneOffsetMinutes', 'Input', 'Scalar', FALSE, FALSE, 'Optional caller timezone offset in minutes ( matching Date.prototype.getTimezoneOffset(), e.g., 300 for UTC-5 ) used to bound the default local day window and format the report headline date.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'TimezoneOffsetMinutes',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional caller timezone offset in minutes ( matching Date.prototype.getTimezoneOffset(), e.g., 300 for UTC-5 ) used to bound the default local day window and format the report headline date.'
        WHERE "ID" = 'AF6103FC-AC52-4A3C-9054-74D24C613A25'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'TimezoneOffsetMinutes');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '11851A6B-FAE6-437D-A51D-D825EF841B72'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'WorkReportID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('11851A6B-FAE6-437D-A51D-D825EF841B72'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'WorkReportID', 'Output', 'Scalar', FALSE, FALSE, 'ID of the created or updated Draft WorkReport, or empty when no activity was found.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'WorkReportID',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'ID of the created or updated Draft WorkReport, or empty when no activity was found.'
        WHERE "ID" = '11851A6B-FAE6-437D-A51D-D825EF841B72'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'WorkReportID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A5C0CF9B-FF25-405E-ADFA-0F7A9C5BDE0A'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'WorkReportItemsCreated')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A5C0CF9B-FF25-405E-ADFA-0F7A9C5BDE0A'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'WorkReportItemsCreated', 'Output', 'Scalar', FALSE, FALSE, 'Count of WorkReportItem rows linked to the drafted report.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "Name" = 'WorkReportItemsCreated',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Count of WorkReportItem rows linked to the drafted report.'
        WHERE "ID" = 'A5C0CF9B-FF25-405E-ADFA-0F7A9C5BDE0A'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "Name" = 'WorkReportItemsCreated');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = '117F8F05-B955-4B2E-850D-80664AAF3C9E'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "ResultCode" = 'SUCCESS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('117F8F05-B955-4B2E-850D-80664AAF3C9E'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'SUCCESS', TRUE, 'Draft WorkReport and linked WorkReportItems created or updated.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "ResultCode" = 'SUCCESS',
            "IsSuccess" = TRUE,
            "Description" = 'Draft WorkReport and linked WorkReportItems created or updated.'
        WHERE "ID" = '117F8F05-B955-4B2E-850D-80664AAF3C9E'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "ResultCode" = 'SUCCESS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = '83966F93-F49A-4535-A80F-1EE9B10E33D9'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "ResultCode" = 'NO_ACTIVITY')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('83966F93-F49A-4535-A80F-1EE9B10E33D9'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'NO_ACTIVITY', TRUE, 'Zero task activity in the requested window; no draft created.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "ResultCode" = 'NO_ACTIVITY',
            "IsSuccess" = TRUE,
            "Description" = 'Zero task activity in the requested window; no draft created.'
        WHERE "ID" = '83966F93-F49A-4535-A80F-1EE9B10E33D9'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "ResultCode" = 'NO_ACTIVITY');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = '630C2ADF-D202-4374-B37B-18B4E97385D7'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "ResultCode" = 'ERROR')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('630C2ADF-D202-4374-B37B-18B4E97385D7'::uuid, '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid, 'ERROR', FALSE, 'Validation or persistence error while drafting.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid,
            "ResultCode" = 'ERROR',
            "IsSuccess" = FALSE,
            "Description" = 'Validation or persistence error while drafting.'
        WHERE "ID" = '630C2ADF-D202-4374-B37B-18B4E97385D7'::uuid OR ("ActionID" = '9F5124A5-64F2-4C06-8D71-60710DCB531B'::uuid AND "ResultCode" = 'ERROR');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action" WHERE "ID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid OR ("Name" = 'Submit Work Report')) THEN
        INSERT INTO ${mjSchema}."Action" ("ID", "Name", "CategoryID", "Description", "Type", "DriverClass", "IconClass", "UserPrompt", "CodeApprovalStatus", "Status")
        VALUES ('856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'Submit Work Report', (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'Marks an author-approved Draft WorkReport as Submitted and creates an MJ: AI Agent Requests review request routed to the supervisor''s Chief of Staff via MJ: Employees.SupervisorID.', 'Custom', 'Tasks.SubmitWorkReport', 'fa-solid fa-paper-plane', 'Submit an approved 15Five work report and notify the supervisor''s Chief of Staff.', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."Action"
        SET "Name" = 'Submit Work Report',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Description" = 'Marks an author-approved Draft WorkReport as Submitted and creates an MJ: AI Agent Requests review request routed to the supervisor''s Chief of Staff via MJ: Employees.SupervisorID.',
            "Type" = 'Custom',
            "DriverClass" = 'Tasks.SubmitWorkReport',
            "IconClass" = 'fa-solid fa-paper-plane',
            "UserPrompt" = 'Submit an approved 15Five work report and notify the supervisor''s Chief of Staff.',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid OR ("Name" = 'Submit Work Report');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '4AE09CBB-A3F9-4C88-BAE9-41195F3DD113'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'WorkReportID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('4AE09CBB-A3F9-4C88-BAE9-41195F3DD113'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'WorkReportID', 'Input', 'Scalar', FALSE, TRUE, 'ID of the Draft WorkReport approved by the author.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'WorkReportID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = TRUE,
            "Description" = 'ID of the Draft WorkReport approved by the author.'
        WHERE "ID" = '4AE09CBB-A3F9-4C88-BAE9-41195F3DD113'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'WorkReportID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'D030195B-2167-45BF-91C0-C664D8787E14'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'Body')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('D030195B-2167-45BF-91C0-C664D8787E14'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'Body', 'Input', 'Scalar', FALSE, FALSE, 'Optional updated markdown body approved by the author.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'Body',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional updated markdown body approved by the author.'
        WHERE "ID" = 'D030195B-2167-45BF-91C0-C664D8787E14'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'Body');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '06BEE7CB-3D88-4D71-AB47-E0C35F8BA5F7'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'Title')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('06BEE7CB-3D88-4D71-AB47-E0C35F8BA5F7'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'Title', 'Input', 'Scalar', FALSE, FALSE, 'Optional updated headline approved by the author.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'Title',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional updated headline approved by the author.'
        WHERE "ID" = '06BEE7CB-3D88-4D71-AB47-E0C35F8BA5F7'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'Title');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '029FB3D0-05FF-4810-A16C-D78696CFF9D6'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'CallerPersonID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('029FB3D0-05FF-4810-A16C-D78696CFF9D6'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'CallerPersonID', 'Input', 'Scalar', FALSE, FALSE, 'Optional author People record ID. Defaults to the Person linked to ContextUser.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'CallerPersonID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional author People record ID. Defaults to the Person linked to ContextUser.'
        WHERE "ID" = '029FB3D0-05FF-4810-A16C-D78696CFF9D6'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'CallerPersonID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '1E99F346-8762-45E1-A98A-8700794F7657'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'SupervisorRequestID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('1E99F346-8762-45E1-A98A-8700794F7657'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'SupervisorRequestID', 'Output', 'Scalar', FALSE, FALSE, 'ID of the MJ: AI Agent Requests record created for the supervisor''s Chief of Staff, if a supervisor is mapped.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'SupervisorRequestID',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'ID of the MJ: AI Agent Requests record created for the supervisor''s Chief of Staff, if a supervisor is mapped.'
        WHERE "ID" = '1E99F346-8762-45E1-A98A-8700794F7657'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'SupervisorRequestID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '3B020E92-0BE1-4C11-B562-7FD324E78080'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'SupervisorNotified')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('3B020E92-0BE1-4C11-B562-7FD324E78080'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'SupervisorNotified', 'Output', 'Scalar', FALSE, FALSE, 'String ''true'' when the supervisor''s Chief of Staff AI Agent Request was persisted, otherwise ''false''.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'SupervisorNotified',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'String ''true'' when the supervisor''s Chief of Staff AI Agent Request was persisted, otherwise ''false''.'
        WHERE "ID" = '3B020E92-0BE1-4C11-B562-7FD324E78080'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'SupervisorNotified');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '1A3DA284-E5BE-4B6A-B572-185B49889D39'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'SupervisorName')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('1A3DA284-E5BE-4B6A-B572-185B49889D39'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'SupervisorName', 'Output', 'Scalar', FALSE, FALSE, 'Display name of the resolved supervisor when mapped.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "Name" = 'SupervisorName',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Display name of the resolved supervisor when mapped.'
        WHERE "ID" = '1A3DA284-E5BE-4B6A-B572-185B49889D39'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "Name" = 'SupervisorName');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'BAC061D8-7780-4FAA-818C-204DFF41A001'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "ResultCode" = 'SUCCESS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('BAC061D8-7780-4FAA-818C-204DFF41A001'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'SUCCESS', TRUE, 'WorkReport marked Submitted and supervisor Chief of Staff notified.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "ResultCode" = 'SUCCESS',
            "IsSuccess" = TRUE,
            "Description" = 'WorkReport marked Submitted and supervisor Chief of Staff notified.'
        WHERE "ID" = 'BAC061D8-7780-4FAA-818C-204DFF41A001'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "ResultCode" = 'SUCCESS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'BE572342-8B26-4BE8-8129-5D81F02052CD'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "ResultCode" = 'ERROR')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('BE572342-8B26-4BE8-8129-5D81F02052CD'::uuid, '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid, 'ERROR', FALSE, 'WorkReport not found, not in Draft status, or caller is not the author.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid,
            "ResultCode" = 'ERROR',
            "IsSuccess" = FALSE,
            "Description" = 'WorkReport not found, not in Draft status, or caller is not the author.'
        WHERE "ID" = 'BE572342-8B26-4BE8-8129-5D81F02052CD'::uuid OR ("ActionID" = '856D4E92-79B4-486A-A092-48CF5FC22998'::uuid AND "ResultCode" = 'ERROR');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action" WHERE "ID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid OR ("Name" = 'Review Work Report')) THEN
        INSERT INTO ${mjSchema}."Action" ("ID", "Name", "CategoryID", "Description", "Type", "DriverClass", "IconClass", "UserPrompt", "CodeApprovalStatus", "Status")
        VALUES ('B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid, 'Review Work Report', (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'Records supervisor-approved feedback on a Submitted WorkReport and marks it Reviewed.', 'Custom', 'Tasks.ReviewWorkReport', 'fa-solid fa-user-check', 'Record supervisor feedback on a submitted 15Five work report.', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."Action"
        SET "Name" = 'Review Work Report',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Description" = 'Records supervisor-approved feedback on a Submitted WorkReport and marks it Reviewed.',
            "Type" = 'Custom',
            "DriverClass" = 'Tasks.ReviewWorkReport',
            "IconClass" = 'fa-solid fa-user-check',
            "UserPrompt" = 'Record supervisor feedback on a submitted 15Five work report.',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid OR ("Name" = 'Review Work Report');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'CCA6751A-8242-4530-9679-07C8B3039806'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "Name" = 'WorkReportID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('CCA6751A-8242-4530-9679-07C8B3039806'::uuid, 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid, 'WorkReportID', 'Input', 'Scalar', FALSE, TRUE, 'ID of the Submitted WorkReport being reviewed.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid,
            "Name" = 'WorkReportID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = TRUE,
            "Description" = 'ID of the Submitted WorkReport being reviewed.'
        WHERE "ID" = 'CCA6751A-8242-4530-9679-07C8B3039806'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "Name" = 'WorkReportID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = '989C471B-899C-4C1B-BADA-87CC05F71F58'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "Name" = 'SupervisorFeedback')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('989C471B-899C-4C1B-BADA-87CC05F71F58'::uuid, 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid, 'SupervisorFeedback', 'Input', 'Scalar', FALSE, TRUE, 'Feedback text approved by the supervisor.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid,
            "Name" = 'SupervisorFeedback',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = TRUE,
            "Description" = 'Feedback text approved by the supervisor.'
        WHERE "ID" = '989C471B-899C-4C1B-BADA-87CC05F71F58'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "Name" = 'SupervisorFeedback');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'C73F19D6-B164-4AE4-8B5F-C541D3058F56'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "Name" = 'ReviewerPersonID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('C73F19D6-B164-4AE4-8B5F-C541D3058F56'::uuid, 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid, 'ReviewerPersonID', 'Input', 'Scalar', FALSE, FALSE, 'Optional supervisor People record ID. Defaults to the Person linked to ContextUser.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid,
            "Name" = 'ReviewerPersonID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional supervisor People record ID. Defaults to the Person linked to ContextUser.'
        WHERE "ID" = 'C73F19D6-B164-4AE4-8B5F-C541D3058F56'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "Name" = 'ReviewerPersonID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'C8DC18C9-1C24-4762-BA04-68088D867C9D'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "ResultCode" = 'SUCCESS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('C8DC18C9-1C24-4762-BA04-68088D867C9D'::uuid, 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid, 'SUCCESS', TRUE, 'Supervisor feedback recorded and WorkReport marked Reviewed.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid,
            "ResultCode" = 'SUCCESS',
            "IsSuccess" = TRUE,
            "Description" = 'Supervisor feedback recorded and WorkReport marked Reviewed.'
        WHERE "ID" = 'C8DC18C9-1C24-4762-BA04-68088D867C9D'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "ResultCode" = 'SUCCESS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = '0879080E-20D3-4918-97B2-998D136DFCE3'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "ResultCode" = 'ERROR')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('0879080E-20D3-4918-97B2-998D136DFCE3'::uuid, 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid, 'ERROR', FALSE, 'WorkReport not found, not in Submitted status, or caller is not the mapped supervisor.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid,
            "ResultCode" = 'ERROR',
            "IsSuccess" = FALSE,
            "Description" = 'WorkReport not found, not in Submitted status, or caller is not the mapped supervisor.'
        WHERE "ID" = '0879080E-20D3-4918-97B2-998D136DFCE3'::uuid OR ("ActionID" = 'B880DABA-0FC1-4012-9C3B-92694D99985E'::uuid AND "ResultCode" = 'ERROR');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid OR ("Name" = 'Link Agent Run to Task')) THEN
        INSERT INTO ${mjSchema}."Action" ("ID", "Name", "CategoryID", "Description", "Type", "DriverClass", "IconClass", "UserPrompt", "CodeApprovalStatus", "Status")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'Link Agent Run to Task', (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'Idempotently links an MJ: AI Agent Runs record to a Task (creating or returning the TaskAgentRun row) and optionally creates a TaskTimeEntry row with Source = ''Agent'' from the agent run''s elapsed duration.', 'Custom', 'LinkAgentRunToTaskAction', 'fa-solid fa-robot', 'Link an AI Agent Run to a Task and optionally log its wall-clock duration as an Agent time entry.', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."Action"
        SET "Name" = 'Link Agent Run to Task',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Description" = 'Idempotently links an MJ: AI Agent Runs record to a Task (creating or returning the TaskAgentRun row) and optionally creates a TaskTimeEntry row with Source = ''Agent'' from the agent run''s elapsed duration.',
            "Type" = 'Custom',
            "DriverClass" = 'LinkAgentRunToTaskAction',
            "IconClass" = 'fa-solid fa-robot',
            "UserPrompt" = 'Link an AI Agent Run to a Task and optionally log its wall-clock duration as an Agent time entry.',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid OR ("Name" = 'Link Agent Run to Task');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666602'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'TaskID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666602'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'TaskID', 'Input', 'Scalar', FALSE, TRUE, 'UUID of the Task to link the AI agent run to.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'TaskID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = TRUE,
            "Description" = 'UUID of the Task to link the AI agent run to.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666602'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'TaskID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666603'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'AIAgentRunID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666603'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'AIAgentRunID', 'Input', 'Scalar', FALSE, TRUE, 'UUID of the MJ: AI Agent Runs record to link.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'AIAgentRunID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = TRUE,
            "Description" = 'UUID of the MJ: AI Agent Runs record to link.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666603'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'AIAgentRunID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666604'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'Role')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "DefaultValue", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666604'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'Role', 'Input', 'Scalar', FALSE, FALSE, 'Executed', 'How the agent run contributed to the task: Executed, Assisted, Reviewed, Planned, or Triaged.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'Role',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "DefaultValue" = 'Executed',
            "Description" = 'How the agent run contributed to the task: Executed, Assisted, Reviewed, Planned, or Triaged.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666604'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'Role');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666605'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'Notes')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666605'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'Notes', 'Input', 'Scalar', FALSE, FALSE, 'Optional notes describing the agent run''s contribution.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'Notes',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional notes describing the agent run''s contribution.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666605'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'Notes');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666606'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'LogWallClockAsTimeEntry')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "DefaultValue", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666606'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'LogWallClockAsTimeEntry', 'Input', 'Scalar', FALSE, FALSE, 'false', 'When true, also creates a TaskTimeEntry row with Source = ''Agent'' for the agent run''s elapsed minutes.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'LogWallClockAsTimeEntry',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "DefaultValue" = 'false',
            "Description" = 'When true, also creates a TaskTimeEntry row with Source = ''Agent'' for the agent run''s elapsed minutes.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666606'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'LogWallClockAsTimeEntry');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666607'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'PersonID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666607'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'PersonID', 'Input', 'Scalar', FALSE, FALSE, 'PersonID to attribute the Agent time entry to when LogWallClockAsTimeEntry is true (defaults to the current user''s linked Person).');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'PersonID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'PersonID to attribute the Agent time entry to when LogWallClockAsTimeEntry is true (defaults to the current user''s linked Person).'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666607'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'PersonID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666608'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'TaskAgentRunID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666608'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'TaskAgentRunID', 'Output', 'Scalar', FALSE, FALSE, 'ID of the created or existing TaskAgentRun record.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'TaskAgentRunID',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'ID of the created or existing TaskAgentRun record.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666608'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'TaskAgentRunID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666609'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'TaskTimeEntryID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666609'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'TaskTimeEntryID', 'Output', 'Scalar', FALSE, FALSE, 'ID of the created TaskTimeEntry record when LogWallClockAsTimeEntry is true.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "Name" = 'TaskTimeEntryID',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'ID of the created TaskTimeEntry record when LogWallClockAsTimeEntry is true.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666609'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "Name" = 'TaskTimeEntryID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666610'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'SUCCESS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666610'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'SUCCESS', TRUE, 'The AI Agent Run was linked to the Task.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "ResultCode" = 'SUCCESS',
            "IsSuccess" = TRUE,
            "Description" = 'The AI Agent Run was linked to the Task.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666610'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'SUCCESS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666611'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'MISSING_PARAMS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666611'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'MISSING_PARAMS', FALSE, 'TaskID or AIAgentRunID was not supplied or is invalid.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "ResultCode" = 'MISSING_PARAMS',
            "IsSuccess" = FALSE,
            "Description" = 'TaskID or AIAgentRunID was not supplied or is invalid.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666611'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'MISSING_PARAMS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666612'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'NOT_FOUND')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666612'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'NOT_FOUND', FALSE, 'The specified Task or AI Agent Run could not be found.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "ResultCode" = 'NOT_FOUND',
            "IsSuccess" = FALSE,
            "Description" = 'The specified Task or AI Agent Run could not be found.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666612'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'NOT_FOUND');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666613'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'ERROR')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('A1B2C3D4-6666-4A66-8666-666666666613'::uuid, 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid, 'ERROR', FALSE, 'An error occurred while linking the AI Agent Run to the Task.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid,
            "ResultCode" = 'ERROR',
            "IsSuccess" = FALSE,
            "Description" = 'An error occurred while linking the AI Agent Run to the Task.'
        WHERE "ID" = 'A1B2C3D4-6666-4A66-8666-666666666613'::uuid OR ("ActionID" = 'A1B2C3D4-6666-4A66-8666-666666666601'::uuid AND "ResultCode" = 'ERROR');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."Action" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid OR ("Name" = 'Run Recurring Playbooks')) THEN
        INSERT INTO ${mjSchema}."Action" ("ID", "Name", "CategoryID", "Description", "Type", "DriverClass", "IconClass", "UserPrompt", "CodeApprovalStatus", "Status")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'Run Recurring Playbooks', (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'Idempotently launches a Task Template playbook (such as Month-End Financial Close) across explicit Organizations or every active mirrored internal Company for a fiscal PeriodKey. Backed by BizAppsTasks.RunRecurringPlaybooks.', 'Custom', 'RunRecurringPlaybooksAction', 'fa-solid fa-calendar-check', 'Launch a recurring playbook template across one or more organizations or all mirrored companies for a fiscal period.', 'Approved', 'Active');
    ELSE
        UPDATE ${mjSchema}."Action"
        SET "Name" = 'Run Recurring Playbooks',
            "CategoryID" = (SELECT "ID" FROM ${mjSchema}."ActionCategory" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Description" = 'Idempotently launches a Task Template playbook (such as Month-End Financial Close) across explicit Organizations or every active mirrored internal Company for a fiscal PeriodKey. Backed by BizAppsTasks.RunRecurringPlaybooks.',
            "Type" = 'Custom',
            "DriverClass" = 'RunRecurringPlaybooksAction',
            "IconClass" = 'fa-solid fa-calendar-check',
            "UserPrompt" = 'Launch a recurring playbook template across one or more organizations or all mirrored companies for a fiscal period.',
            "CodeApprovalStatus" = 'Approved',
            "Status" = 'Active'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid OR ("Name" = 'Run Recurring Playbooks');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B11'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'TemplateID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B11'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'TemplateID', 'Input', 'Scalar', FALSE, TRUE, 'UUID of the MJ_BizApps_Tasks: Task Templates record to instantiate.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'TemplateID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = TRUE,
            "Description" = 'UUID of the MJ_BizApps_Tasks: Task Templates record to instantiate.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B11'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'TemplateID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B12'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'AnchorDate')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B12'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'AnchorDate', 'Input', 'Scalar', FALSE, FALSE, 'Kickoff date (YYYY-MM-DD) for relative due-date offsets. Defaults to today.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'AnchorDate',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Kickoff date (YYYY-MM-DD) for relative due-date offsets. Defaults to today.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B12'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'AnchorDate');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B13'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'PeriodKey')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B13'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'PeriodKey', 'Input', 'Scalar', FALSE, FALSE, 'Idempotency key (e.g., ''2026-12'' or ''2026-Q4''). Defaults to AnchorDate YYYY-MM.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'PeriodKey',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Idempotency key (e.g., ''2026-12'' or ''2026-Q4''). Defaults to AnchorDate YYYY-MM.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B13'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'PeriodKey');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B14'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'OrganizationIDs')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B14'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'OrganizationIDs', 'Input', 'Scalar', FALSE, FALSE, 'Optional JSON array or comma-separated list of Organization UUIDs.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'OrganizationIDs',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional JSON array or comma-separated list of Organization UUIDs.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B14'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'OrganizationIDs');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B15'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'AllMirroredCompanies')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "DefaultValue", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B15'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'AllMirroredCompanies', 'Input', 'Scalar', FALSE, FALSE, 'true', 'When true and OrganizationIDs is omitted, targets every active Organization mirrored from MJ: Companies.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'AllMirroredCompanies',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "DefaultValue" = 'true',
            "Description" = 'When true and OrganizationIDs is omitted, targets every active Organization mirrored from MJ: Companies.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B15'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'AllMirroredCompanies');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B16'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'CategoryID')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B16'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'CategoryID', 'Input', 'Scalar', FALSE, FALSE, 'Optional Task Category UUID override.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'CategoryID',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional Task Category UUID override.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B16'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'CategoryID');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B17'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'RoleAssignmentsJSON')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B17'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'RoleAssignmentsJSON', 'Input', 'Scalar', FALSE, FALSE, 'Optional JSON array of { RoleID, EntityName, RecordID } role bindings.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'RoleAssignmentsJSON',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Optional JSON array of { RoleID, EntityName, RecordID } role bindings.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B17'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'RoleAssignmentsJSON');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B18'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'DryRun')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "DefaultValue", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B18'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'DryRun', 'Input', 'Scalar', FALSE, FALSE, 'false', 'When true, evaluates targets and idempotency without creating tasks.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'DryRun',
            "Type" = 'Input',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "DefaultValue" = 'false',
            "Description" = 'When true, evaluates targets and idempotency without creating tasks.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B18'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'DryRun');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B19'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'LaunchedCount')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B19'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'LaunchedCount', 'Output', 'Scalar', FALSE, FALSE, 'Number of organizations for which the playbook was launched.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'LaunchedCount',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Number of organizations for which the playbook was launched.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B19'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'LaunchedCount');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1A'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'SkippedCount')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1A'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'SkippedCount', 'Output', 'Scalar', FALSE, FALSE, 'Number of organizations skipped because the PeriodKey already existed.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'SkippedCount',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Number of organizations skipped because the PeriodKey already existed.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1A'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'SkippedCount');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1B'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'FailedCount')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1B'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'FailedCount', 'Output', 'Scalar', FALSE, FALSE, 'Number of organizations that encountered an error.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'FailedCount',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Number of organizations that encountered an error.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1B'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'FailedCount');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1C'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'TotalTasksCreated')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1C'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'TotalTasksCreated', 'Output', 'Scalar', FALSE, FALSE, 'Total number of Task records created across all organizations.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'TotalTasksCreated',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Total number of Task records created across all organizations.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1C'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'TotalTasksCreated');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionParam" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1D'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'ResultJSON')) THEN
        INSERT INTO ${mjSchema}."ActionParam" ("ID", "ActionID", "Name", "Type", "ValueType", "IsArray", "IsRequired", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1D'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'ResultJSON', 'Output', 'Scalar', FALSE, FALSE, 'Full serialized TasksRunRecurringPlaybooksOutput payload.');
    ELSE
        UPDATE ${mjSchema}."ActionParam"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "Name" = 'ResultJSON',
            "Type" = 'Output',
            "ValueType" = 'Scalar',
            "IsArray" = FALSE,
            "IsRequired" = FALSE,
            "Description" = 'Full serialized TasksRunRecurringPlaybooksOutput payload.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1D'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "Name" = 'ResultJSON');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1E'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'SUCCESS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1E'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'SUCCESS', TRUE, 'All target organizations processed without errors.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "ResultCode" = 'SUCCESS',
            "IsSuccess" = TRUE,
            "Description" = 'All target organizations processed without errors.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1E'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'SUCCESS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1F'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'PARTIAL_FAILURE')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1F'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'PARTIAL_FAILURE', FALSE, 'One or more target organizations failed while others succeeded.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "ResultCode" = 'PARTIAL_FAILURE',
            "IsSuccess" = FALSE,
            "Description" = 'One or more target organizations failed while others succeeded.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1F'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'PARTIAL_FAILURE');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B20'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'MISSING_PARAMS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B20'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'MISSING_PARAMS', FALSE, 'TemplateID was not provided.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "ResultCode" = 'MISSING_PARAMS',
            "IsSuccess" = FALSE,
            "Description" = 'TemplateID was not provided.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B20'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'MISSING_PARAMS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B21'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'INVALID_PARAMS')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B21'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'INVALID_PARAMS', FALSE, 'RoleAssignmentsJSON was not a valid JSON array.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "ResultCode" = 'INVALID_PARAMS',
            "IsSuccess" = FALSE,
            "Description" = 'RoleAssignmentsJSON was not a valid JSON array.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B21'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'INVALID_PARAMS');
    END IF;
END $mj$;
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ActionResultCode" WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B22'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'ERROR')) THEN
        INSERT INTO ${mjSchema}."ActionResultCode" ("ID", "ActionID", "ResultCode", "IsSuccess", "Description")
        VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B22'::uuid, 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid, 'ERROR', FALSE, 'Execution error while running recurring playbooks.');
    ELSE
        UPDATE ${mjSchema}."ActionResultCode"
        SET "ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid,
            "ResultCode" = 'ERROR',
            "IsSuccess" = FALSE,
            "Description" = 'Execution error while running recurring playbooks.'
        WHERE "ID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B22'::uuid OR ("ActionID" = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10'::uuid AND "ResultCode" = 'ERROR');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Applications (metadata/applications/.tasks-application.json — 1 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_rec_id_113 UUID := '22541055-8ED4-4850-8ACD-E5EE1887B15B'::uuid;
BEGIN
    IF v_rec_id_113 IS NOT NULL THEN
        UPDATE ${mjSchema}."Application"
        SET "Name" = 'Tasks',
            "Description" = 'Comprehensive task management, sub-task breakdowns, Kanban workflows, Gantt scheduling, multi-person assignments, and template automation across MemberJunction.',
            "Icon" = 'fa-solid fa-list-check',
            "DefaultForNewUser" = TRUE,
            "DefaultNavItems" = '[{"Label":"My Work","Icon":"fa-solid fa-user-check","ResourceType":"Custom","DriverClass":"MyTasksSectionResource","isDefault":true},{"Label":"All Work","Icon":"fa-solid fa-list-check","ResourceType":"Custom","DriverClass":"TasksSectionResource","isDefault":false},{"Label":"My Time","Icon":"fa-solid fa-clock","ResourceType":"Custom","DriverClass":"MyTimeSectionResource","isDefault":false},{"Label":"Approvals","Icon":"fa-solid fa-stamp","ResourceType":"Custom","DriverClass":"ApprovalsSectionResource","isDefault":false},{"Label":"Templates","Icon":"fa-solid fa-copy","ResourceType":"Custom","DriverClass":"TemplatesSectionResource","isDefault":false}]'
        WHERE "ID" = v_rec_id_113;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Application Settings (metadata/application-settings/.tasks-settings.json — 10 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '03CB418F-59E6-4838-9DA7-5646502D3D79'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'PreventSelfApproval')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('03CB418F-59E6-4838-9DA7-5646502D3D79'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'PreventSelfApproval', 'true', 'When true, a decision on an approval task (a task whose type has IsApproval set) is accepted only from one of the task''s assignees, recorded as that assignee''s own decision, and never from the person who created the task (bc-aidp-next-golive#320). Checked on the server for every path that records a decision: the approval panel, the Tasks inbox and other apps'' server code. True is the default — the guard is on unless this is explicitly set to false, which accepts every decision unchecked.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'PreventSelfApproval',
            "Value" = 'true',
            "Comments" = 'When true, a decision on an approval task (a task whose type has IsApproval set) is accepted only from one of the task''s assignees, recorded as that assignee''s own decision, and never from the person who created the task (bc-aidp-next-golive#320). Checked on the server for every path that records a decision: the approval panel, the Tasks inbox and other apps'' server code. True is the default — the guard is on unless this is explicitly set to false, which accepts every decision unchecked.'
        WHERE "ID" = '03CB418F-59E6-4838-9DA7-5646502D3D79'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'PreventSelfApproval');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = 'C0B1BDD6-77A1-436C-9BCF-577BFFEC741A'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimeTrackingEnabled')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('C0B1BDD6-77A1-436C-9BCF-577BFFEC741A'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimeTrackingEnabled', 'true', 'Show timer controls, Log Time buttons, and task effort sections across the Tasks application.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimeTrackingEnabled',
            "Value" = 'true',
            "Comments" = 'Show timer controls, Log Time buttons, and task effort sections across the Tasks application.'
        WHERE "ID" = 'C0B1BDD6-77A1-436C-9BCF-577BFFEC741A'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimeTrackingEnabled');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '0231A967-2BC6-49D7-B2EB-27A70F850F76'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetsEnabled')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('0231A967-2BC6-49D7-B2EB-27A70F850F76'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimesheetsEnabled', 'true', 'Show the My Time nav item and enable timesheet submission and approval.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimesheetsEnabled',
            "Value" = 'true',
            "Comments" = 'Show the My Time nav item and enable timesheet submission and approval.'
        WHERE "ID" = '0231A967-2BC6-49D7-B2EB-27A70F850F76'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetsEnabled');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = 'FD091417-4868-4916-B8DD-CF0B3A6B2274'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetCadence')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('FD091417-4868-4916-B8DD-CF0B3A6B2274'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimesheetCadence', 'Weekly', 'Default timesheet period cadence when no TimesheetSchedule row applies: Weekly, BiWeekly, SemiMonthly, or Monthly.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimesheetCadence',
            "Value" = 'Weekly',
            "Comments" = 'Default timesheet period cadence when no TimesheetSchedule row applies: Weekly, BiWeekly, SemiMonthly, or Monthly.'
        WHERE "ID" = 'FD091417-4868-4916-B8DD-CF0B3A6B2274'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetCadence');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '10BBD73C-8334-4E1B-80F4-0FCCEF996DAF'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetWeekStartDay')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('10BBD73C-8334-4E1B-80F4-0FCCEF996DAF'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimesheetWeekStartDay', 'Monday', 'Default first day of the week for Weekly and BiWeekly timesheet periods and the My Time weekly grid: Monday, Sunday, or Saturday.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimesheetWeekStartDay',
            "Value" = 'Monday',
            "Comments" = 'Default first day of the week for Weekly and BiWeekly timesheet periods and the My Time weekly grid: Monday, Sunday, or Saturday.'
        WHERE "ID" = '10BBD73C-8334-4E1B-80F4-0FCCEF996DAF'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetWeekStartDay');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '654E1B0D-4178-4D26-B801-18A600E293A3'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetBiWeeklyAnchorDate')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('654E1B0D-4178-4D26-B801-18A600E293A3'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimesheetBiWeeklyAnchorDate', '2026-01-05', 'Anchor date (which must fall on TimesheetWeekStartDay) defining the 14-day period boundary for BiWeekly timesheets.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimesheetBiWeeklyAnchorDate',
            "Value" = '2026-01-05',
            "Comments" = 'Anchor date (which must fall on TimesheetWeekStartDay) defining the 14-day period boundary for BiWeekly timesheets.'
        WHERE "ID" = '654E1B0D-4178-4D26-B801-18A600E293A3'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetBiWeeklyAnchorDate');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '3AFCF173-1AF0-4AEF-8CE9-D9B274A9B48C'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetApprovalRouting')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('3AFCF173-1AF0-4AEF-8CE9-D9B274A9B48C'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimesheetApprovalRouting', 'ProjectApproval', 'Timesheet approval routing mode: ProjectApproval (one TimesheetApproval part per root project task), SingleApproval (one whole-timesheet approval task), or AutoApprove (immediately Approved on submit).');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimesheetApprovalRouting',
            "Value" = 'ProjectApproval',
            "Comments" = 'Timesheet approval routing mode: ProjectApproval (one TimesheetApproval part per root project task), SingleApproval (one whole-timesheet approval task), or AutoApprove (immediately Approved on submit).'
        WHERE "ID" = '3AFCF173-1AF0-4AEF-8CE9-D9B274A9B48C'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimesheetApprovalRouting');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '871D622F-24B2-4EEB-9A17-D231F2BC0BD5'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'LockApprovedTimeEntries')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('871D622F-24B2-4EEB-9A17-D231F2BC0BD5'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'LockApprovedTimeEntries', 'true', 'When true, TaskTimeEntry rows cannot be created, modified, or deleted on Submitted or Approved timesheets, or on dates within a Submitted or Approved timesheet period.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'LockApprovedTimeEntries',
            "Value" = 'true',
            "Comments" = 'When true, TaskTimeEntry rows cannot be created, modified, or deleted on Submitted or Approved timesheets, or on dates within a Submitted or Approved timesheet period.'
        WHERE "ID" = '871D622F-24B2-4EEB-9A17-D231F2BC0BD5'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'LockApprovedTimeEntries');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '3A8D3074-59BF-461A-9C9F-B2383F5AE1D7'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'MaxDailyLoggedMinutes')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('3A8D3074-59BF-461A-9C9F-B2383F5AE1D7'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'MaxDailyLoggedMinutes', '720', 'Soft warning threshold (in minutes) for a person''s total logged time on a single WorkDate in the My Time UI (default 720 = 12 hours; hard DB cap is 1440 per entry).');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'MaxDailyLoggedMinutes',
            "Value" = '720',
            "Comments" = 'Soft warning threshold (in minutes) for a person''s total logged time on a single WorkDate in the My Time UI (default 720 = 12 hours; hard DB cap is 1440 per entry).'
        WHERE "ID" = '3A8D3074-59BF-461A-9C9F-B2383F5AE1D7'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'MaxDailyLoggedMinutes');
    END IF;
END $mj$;

DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '6DCD3F6B-F831-4E25-B134-7E7FA1F78F96'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimeEntryRoundingMinutes')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('6DCD3F6B-F831-4E25-B134-7E7FA1F78F96'::uuid, (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1), 'TimeEntryRoundingMinutes', '0', 'Optional minute rounding increment applied when stopping a timer (0 = exact 1-minute rounding, 5, 6, or 15 = round up to nearest N minutes).');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1),
            "Name" = 'TimeEntryRoundingMinutes',
            "Value" = '0',
            "Comments" = 'Optional minute rounding increment applied when stopping a timer (0 = exact 1-minute rounding, 5, 6, or 15 = round up to nearest N minutes).'
        WHERE "ID" = '6DCD3F6B-F831-4E25-B134-7E7FA1F78F96'::uuid OR ("ApplicationID" = (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Tasks') LIMIT 1) AND "Name" = 'TimeEntryRoundingMinutes');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Application Settings (metadata/chief-of-staff-nav-items/.chief-of-staff-work-reports-nav-item.json — 1 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_fk_id_124 UUID := (SELECT "ID" FROM ${mjSchema}."Application" WHERE LOWER("Name") = LOWER('Chief of Staff') LIMIT 1);
BEGIN
    IF v_fk_id_124 IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."ApplicationSetting" WHERE "ID" = '3503CDCE-C0F2-48AC-B034-5D74C9E0432B'::uuid OR ("ApplicationID" = v_fk_id_124 AND "Name" = 'NavItem.bizapps-tasks.work-reports')) THEN
        INSERT INTO ${mjSchema}."ApplicationSetting" ("ID", "ApplicationID", "Name", "Value", "Comments")
        VALUES ('3503CDCE-C0F2-48AC-B034-5D74C9E0432B'::uuid, v_fk_id_124, 'NavItem.bizapps-tasks.work-reports', '{"Label": "Reports", "Description": "Daily 15Five work reports drafted from Tasks and GitHub, plus supervisor reviews for direct reports", "Icon": "fa-solid fa-clipboard-check", "ResourceType": "Custom", "DriverClass": "BizAppsTasksChiefOfStaffWorkReports", "Sequence": 25}', 'Adds the Tasks app''s 15Five Work Reports page to the Chief of Staff application after Approvals & Wakes (20). Read by BaseApplication.GetNavItems() in MJ core; removed by this app''s teardown.');
    ELSE
        UPDATE ${mjSchema}."ApplicationSetting"
        SET "ApplicationID" = v_fk_id_124,
            "Name" = 'NavItem.bizapps-tasks.work-reports',
            "Value" = '{"Label": "Reports", "Description": "Daily 15Five work reports drafted from Tasks and GitHub, plus supervisor reviews for direct reports", "Icon": "fa-solid fa-clipboard-check", "ResourceType": "Custom", "DriverClass": "BizAppsTasksChiefOfStaffWorkReports", "Sequence": 25}',
            "Comments" = 'Adds the Tasks app''s 15Five Work Reports page to the Chief of Staff application after Approvals & Wakes (20). Read by BaseApplication.GetNavItems() in MJ core; removed by this app''s teardown.'
        WHERE "ID" = '3503CDCE-C0F2-48AC-B034-5D74C9E0432B'::uuid OR ("ApplicationID" = v_fk_id_124 AND "Name" = 'NavItem.bizapps-tasks.work-reports');
    END IF;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: AI Skills (metadata/chief-of-staff-skills/.chief-of-staff-work-reports-skill.json — 1 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."AISkill" WHERE "ID" = '235CA346-1759-481C-AEAD-1F2123D4E331'::uuid OR ("Name" = 'Work reports')) THEN
        INSERT INTO ${mjSchema}."AISkill" ("ID", "Name", "Description", "Instructions", "Status", "ActivationMode", "Category", "IconClass", "CreatedByUserID")
        VALUES ('235CA346-1759-481C-AEAD-1F2123D4E331'::uuid, 'Work reports', 'Draft daily 15Five work reports from BizApps Tasks and extension activity, route author approval, and coordinate supervisor review via MJ: Employees.SupervisorID. Installed by the BizApps Tasks app.', '# Work Reports (Daily 15Five Flow)

Use this skill whenever the user asks about daily or periodic 15Five work reports, when a recurring `daily-15five` wake runs, or when an inter-agent supervisor review request arrives.

## 1. Resolving People & Reporting Lines

- Every `MJ_BizApps_Tasks: Work Reports` record belongs to a `PersonID` (`MJ_BizApps_Common: People`).
- Resolve the user''s `PersonID` from their linked `MJ: Users` record (`LinkedEntityRecordID` when `LinkedEntityID` points to `MJ_BizApps_Common: People`, falling back to `People.LinkedUserID = User.ID` where `Status = ''Active''`). Fail closed if no active `Person` record exists.
- Resolve the reporting line from core MJ''s `MJ: Employees` table (`SupervisorID` / `SupervisorEmail`), matched to `MJ: Users` and `MJ_BizApps_Common: People` by case-insensitive email (`LOWER(Email)`). Do **not** invent a parallel supervisor table in BizApps Common.

## 2. Daily Drafting (`WorkstreamKey: "daily-15five"`)

1. **Zero-activity skip**: Call `Draft Work Report` (`Tasks.DraftWorkReport`) for `[PeriodStart, PeriodEnd]` (defaulting to the current day in the user''s time zone). If the action returns `NO_ACTIVITY` (no tasks changed status, completed, logged time, received check-ins, or updated extension rows such as GitHub issues/PRs in the window), **stop immediately without creating a draft or waking the user**.
2. **Five-minute structure**: Keep every report concise enough to read in five minutes or less, organized into:
   - **Completed** (`Section = ''Completed''`) — tasks finished during the window.
   - **In Progress & Next** (`Section = ''InProgress''` / `''Next''`) — active tasks that moved forward and the concrete next step.
   - **Blockers** (`Section = ''Blockers''`) — blocked tasks or unresolved dependencies needing help.
   - **At-Risk Objectives** (`Section = ''AtRisk''`) — priority objectives (`HealthStatus IN (''AtRisk'', ''OffTrack'')` or overdue milestones) linked to the person''s work.
3. **Human approval first**: `Draft Work Report` saves the report with `Status = ''Draft''`, creates `MJ_BizApps_Tasks: Work Report Items` linking each bullet to its `TaskID`, and opens an approval request for the author. Never mark a report `Submitted` without the author''s explicit approval. Tell the user they can review, edit, and submit the draft on the **Reports** page of the Chief of Staff app.

## 3. Submitting & Supervisor Review

1. When the author approves (either in chat or on the **Reports** page), invoke `Submit Work Report` (`Tasks.SubmitWorkReport`). That transitions `Status` from `''Draft''` to `''Submitted''` and dispatches an inter-agent review request to the supervisor''s Chief of Staff (`ForUserID` = supervisor''s `MJ: Users.ID`).
2. When acting as the **supervisor''s Chief of Staff** on a submitted report:
   - Read the `WorkReport` and its `WorkReportItem` links alongside the supervisor''s priority objectives and team milestones.
   - Draft constructive, specific feedback highlighting alignment with team priorities, unblocking actions the supervisor can take, and recognition of completed work.
   - Present the drafted feedback to the supervisor in their approvals queue / **Reports -> Team Reviews** tab for human review. Never send supervisor feedback without the supervisor''s approval.
3. Once the supervisor edits and approves the feedback, invoke `Review Work Report` (`Tasks.ReviewWorkReport`) to stamp `SupervisorFeedback`, `ReviewedByPersonID`, `ReviewedAt`, and `Status = ''Reviewed''`, delivering the feedback onto the report and back to the author''s Chief of Staff conversation.
', 'Active', 'Auto', 'Productivity', 'fa-solid fa-clipboard-check', (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1));
    ELSE
        UPDATE ${mjSchema}."AISkill"
        SET "Name" = 'Work reports',
            "Description" = 'Draft daily 15Five work reports from BizApps Tasks and extension activity, route author approval, and coordinate supervisor review via MJ: Employees.SupervisorID. Installed by the BizApps Tasks app.',
            "Instructions" = '# Work Reports (Daily 15Five Flow)

Use this skill whenever the user asks about daily or periodic 15Five work reports, when a recurring `daily-15five` wake runs, or when an inter-agent supervisor review request arrives.

## 1. Resolving People & Reporting Lines

- Every `MJ_BizApps_Tasks: Work Reports` record belongs to a `PersonID` (`MJ_BizApps_Common: People`).
- Resolve the user''s `PersonID` from their linked `MJ: Users` record (`LinkedEntityRecordID` when `LinkedEntityID` points to `MJ_BizApps_Common: People`, falling back to `People.LinkedUserID = User.ID` where `Status = ''Active''`). Fail closed if no active `Person` record exists.
- Resolve the reporting line from core MJ''s `MJ: Employees` table (`SupervisorID` / `SupervisorEmail`), matched to `MJ: Users` and `MJ_BizApps_Common: People` by case-insensitive email (`LOWER(Email)`). Do **not** invent a parallel supervisor table in BizApps Common.

## 2. Daily Drafting (`WorkstreamKey: "daily-15five"`)

1. **Zero-activity skip**: Call `Draft Work Report` (`Tasks.DraftWorkReport`) for `[PeriodStart, PeriodEnd]` (defaulting to the current day in the user''s time zone). If the action returns `NO_ACTIVITY` (no tasks changed status, completed, logged time, received check-ins, or updated extension rows such as GitHub issues/PRs in the window), **stop immediately without creating a draft or waking the user**.
2. **Five-minute structure**: Keep every report concise enough to read in five minutes or less, organized into:
   - **Completed** (`Section = ''Completed''`) — tasks finished during the window.
   - **In Progress & Next** (`Section = ''InProgress''` / `''Next''`) — active tasks that moved forward and the concrete next step.
   - **Blockers** (`Section = ''Blockers''`) — blocked tasks or unresolved dependencies needing help.
   - **At-Risk Objectives** (`Section = ''AtRisk''`) — priority objectives (`HealthStatus IN (''AtRisk'', ''OffTrack'')` or overdue milestones) linked to the person''s work.
3. **Human approval first**: `Draft Work Report` saves the report with `Status = ''Draft''`, creates `MJ_BizApps_Tasks: Work Report Items` linking each bullet to its `TaskID`, and opens an approval request for the author. Never mark a report `Submitted` without the author''s explicit approval. Tell the user they can review, edit, and submit the draft on the **Reports** page of the Chief of Staff app.

## 3. Submitting & Supervisor Review

1. When the author approves (either in chat or on the **Reports** page), invoke `Submit Work Report` (`Tasks.SubmitWorkReport`). That transitions `Status` from `''Draft''` to `''Submitted''` and dispatches an inter-agent review request to the supervisor''s Chief of Staff (`ForUserID` = supervisor''s `MJ: Users.ID`).
2. When acting as the **supervisor''s Chief of Staff** on a submitted report:
   - Read the `WorkReport` and its `WorkReportItem` links alongside the supervisor''s priority objectives and team milestones.
   - Draft constructive, specific feedback highlighting alignment with team priorities, unblocking actions the supervisor can take, and recognition of completed work.
   - Present the drafted feedback to the supervisor in their approvals queue / **Reports -> Team Reviews** tab for human review. Never send supervisor feedback without the supervisor''s approval.
3. Once the supervisor edits and approves the feedback, invoke `Review Work Report` (`Tasks.ReviewWorkReport`) to stamp `SupervisorFeedback`, `ReviewedByPersonID`, `ReviewedAt`, and `Status = ''Reviewed''`, delivering the feedback onto the report and back to the author''s Chief of Staff conversation.
',
            "Status" = 'Active',
            "ActivationMode" = 'Auto',
            "Category" = 'Productivity',
            "IconClass" = 'fa-solid fa-clipboard-check',
            "CreatedByUserID" = (SELECT "ID" FROM ${mjSchema}."User" WHERE LOWER("Name") = LOWER('System') LIMIT 1)
        WHERE "ID" = '235CA346-1759-481C-AEAD-1F2123D4E331'::uuid OR ("Name" = 'Work reports');
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_fk_id_126 UUID := (SELECT "ID" FROM ${mjSchema}."AIAgent" WHERE LOWER("Name") = LOWER('Chief of Staff') LIMIT 1);
BEGIN
    IF v_fk_id_126 IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM ${mjSchema}."AIAgentSkill" WHERE "ID" = 'A4E5A956-6837-4361-AD54-B8862F7850C6'::uuid OR ("AgentID" = v_fk_id_126 AND "SkillID" = '235CA346-1759-481C-AEAD-1F2123D4E331'::uuid)) THEN
        INSERT INTO ${mjSchema}."AIAgentSkill" ("ID", "AgentID", "SkillID", "Status")
        VALUES ('A4E5A956-6837-4361-AD54-B8862F7850C6'::uuid, v_fk_id_126, '235CA346-1759-481C-AEAD-1F2123D4E331'::uuid, 'Active');
    ELSE
        UPDATE ${mjSchema}."AIAgentSkill"
        SET "AgentID" = v_fk_id_126,
            "SkillID" = '235CA346-1759-481C-AEAD-1F2123D4E331'::uuid,
            "Status" = 'Active'
        WHERE "ID" = 'A4E5A956-6837-4361-AD54-B8862F7850C6'::uuid OR ("AgentID" = v_fk_id_126 AND "SkillID" = '235CA346-1759-481C-AEAD-1F2123D4E331'::uuid);
    END IF;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.display-names.json — 3 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_rec_id_127 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Tasks') LIMIT 1);
BEGIN
    IF v_rec_id_127 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "DisplayName" = 'Tasks',
            "Configuration" = '{"UI":{"Form":{"Layout":"left-nav","RelatedRolePolicy":"smart","PrimaryRelatedBudget":6}},"Comments":{"Enabled":true,"AllowedCommentTypes":["COMMENT","FIELD_SUGGESTION"]}}'
        WHERE "ID" = v_rec_id_127;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_128 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Report Items') LIMIT 1);
BEGIN
    IF v_rec_id_128 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "DisplayName" = 'Work Report Items'
        WHERE "ID" = v_rec_id_128;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_129 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Reports') LIMIT 1);
BEGIN
    IF v_rec_id_129 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "DisplayName" = 'Work Reports'
        WHERE "ID" = v_rec_id_129;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.entities.json — 3 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_rec_id_130 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Tasks') LIMIT 1);
BEGIN
    IF v_rec_id_130 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "SubtypeSelector" = '{"Path": "TypeID.ExtensionEntity", "AutoEnsureOnSave": true, "OnSubtypeChange": "Replace", "FoldIntoForm": true}',
            "AllowUserSearchAPI" = TRUE,
            "AutoUpdateAllowUserSearchAPI" = FALSE
        WHERE "ID" = v_rec_id_130;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_131 UUID := (SELECT "ID" FROM ${mjSchema}."EntityField" WHERE LOWER("Name") = LOWER('Name') AND "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Tasks') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_131 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityField"
        SET "IncludeInUserSearchAPI" = TRUE,
            "UserSearchPredicateAPI" = 'BeginsWith',
            "AutoUpdateIncludeInUserSearchAPI" = FALSE
        WHERE "ID" = v_rec_id_131;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_132 UUID := (SELECT "ID" FROM ${mjSchema}."EntityField" WHERE LOWER("Name") = LOWER('ID') AND "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Tasks') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_132 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityField"
        SET "IncludeInUserSearchAPI" = FALSE,
            "AutoUpdateIncludeInUserSearchAPI" = FALSE
        WHERE "ID" = v_rec_id_132;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_133 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Reports') LIMIT 1);
BEGIN
    IF v_rec_id_133 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "AllowUserSearchAPI" = FALSE,
            "AutoUpdateAllowUserSearchAPI" = FALSE
        WHERE "ID" = v_rec_id_133;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_134 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Report Items') LIMIT 1);
BEGIN
    IF v_rec_id_134 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "AllowUserSearchAPI" = FALSE,
            "AutoUpdateAllowUserSearchAPI" = FALSE
        WHERE "ID" = v_rec_id_134;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.polymorphic-fk-entity-fields.json — 5 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_rec_id_135 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Time Approvers') LIMIT 1);
BEGIN
    IF v_rec_id_135 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Time Approvers'
        WHERE "ID" = v_rec_id_135;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_136 UUID := (SELECT "ID" FROM ${mjSchema}."EntityField" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Time Approvers') LIMIT 1) AND LOWER("Name") = LOWER('ScopeRecordID') LIMIT 1);
BEGIN
    IF v_rec_id_136 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityField"
        SET "EntityIDFieldName" = 'ScopeEntityID'
        WHERE "ID" = v_rec_id_136;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_137 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Schedules') LIMIT 1);
BEGIN
    IF v_rec_id_137 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Timesheet Schedules'
        WHERE "ID" = v_rec_id_137;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_138 UUID := (SELECT "ID" FROM ${mjSchema}."EntityField" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Schedules') LIMIT 1) AND LOWER("Name") = LOWER('ScopeRecordID') LIMIT 1);
BEGIN
    IF v_rec_id_138 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityField"
        SET "EntityIDFieldName" = 'ScopeEntityID'
        WHERE "ID" = v_rec_id_138;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_139 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Links') LIMIT 1);
BEGIN
    IF v_rec_id_139 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Timesheet Links'
        WHERE "ID" = v_rec_id_139;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_140 UUID := (SELECT "ID" FROM ${mjSchema}."EntityField" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Links') LIMIT 1) AND LOWER("Name") = LOWER('RecordID') LIMIT 1);
BEGIN
    IF v_rec_id_140 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityField"
        SET "EntityIDFieldName" = 'EntityID'
        WHERE "ID" = v_rec_id_140;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_141 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Time Entry Links') LIMIT 1);
BEGIN
    IF v_rec_id_141 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Task Time Entry Links'
        WHERE "ID" = v_rec_id_141;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_142 UUID := (SELECT "ID" FROM ${mjSchema}."EntityField" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Time Entry Links') LIMIT 1) AND LOWER("Name") = LOWER('RecordID') LIMIT 1);
BEGIN
    IF v_rec_id_142 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityField"
        SET "EntityIDFieldName" = 'EntityID'
        WHERE "ID" = v_rec_id_142;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_143 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Timers') LIMIT 1);
BEGIN
    IF v_rec_id_143 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Task Timers',
            "TrackRecordChanges" = FALSE
        WHERE "ID" = v_rec_id_143;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.ui-role-permissions.json — 12 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_rec_id_144 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Tasks') LIMIT 1);
BEGIN
    IF v_rec_id_144 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Tasks'
        WHERE "ID" = v_rec_id_144;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_145 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Tasks') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_145 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE
        WHERE "ID" = v_rec_id_145;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_146 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Reports') LIMIT 1);
BEGIN
    IF v_rec_id_146 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Work Reports'
        WHERE "ID" = v_rec_id_146;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_147 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Reports') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_147 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE,
            "ReadRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Reports - Author or Supervisor Chain') LIMIT 1),
            "UpdateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Reports - Author or Supervisor Chain') LIMIT 1)
        WHERE "ID" = v_rec_id_147;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_148 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Reports') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_148 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE,
            "ReadRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Reports - Author or Supervisor Chain') LIMIT 1),
            "UpdateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Reports - Author or Supervisor Chain') LIMIT 1)
        WHERE "ID" = v_rec_id_148;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_149 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Reports') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_149 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE,
            "ReadRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Reports - Author or Supervisor Chain') LIMIT 1),
            "UpdateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Reports - Author or Supervisor Chain') LIMIT 1)
        WHERE "ID" = v_rec_id_149;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_150 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Report Items') LIMIT 1);
BEGIN
    IF v_rec_id_150 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Work Report Items'
        WHERE "ID" = v_rec_id_150;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_151 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Report Items') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_151 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE,
            "ReadRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Author or Supervisor Chain') LIMIT 1),
            "CreateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Draft Author Only') LIMIT 1),
            "UpdateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Draft Author Only') LIMIT 1)
        WHERE "ID" = v_rec_id_151;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_152 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Report Items') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Developer') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_152 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE,
            "ReadRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Author or Supervisor Chain') LIMIT 1),
            "CreateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Draft Author Only') LIMIT 1),
            "UpdateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Draft Author Only') LIMIT 1)
        WHERE "ID" = v_rec_id_152;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_153 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Work Report Items') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('Integration') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_153 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE,
            "ReadRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Author or Supervisor Chain') LIMIT 1),
            "CreateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Draft Author Only') LIMIT 1),
            "UpdateRLSFilterID" = (SELECT "ID" FROM ${mjSchema}."RowLevelSecurityFilter" WHERE LOWER("Name") = LOWER('UI: Work Report Items - Draft Author Only') LIMIT 1)
        WHERE "ID" = v_rec_id_153;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_154 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Time Entries') LIMIT 1);
BEGIN
    IF v_rec_id_154 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Task Time Entries'
        WHERE "ID" = v_rec_id_154;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_155 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Time Entries') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_155 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_155;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_156 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Timers') LIMIT 1);
BEGIN
    IF v_rec_id_156 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Task Timers'
        WHERE "ID" = v_rec_id_156;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_157 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Timers') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_157 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_157;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_158 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Agent Runs') LIMIT 1);
BEGIN
    IF v_rec_id_158 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Task Agent Runs'
        WHERE "ID" = v_rec_id_158;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_159 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Agent Runs') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_159 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_159;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_160 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Time Entry Links') LIMIT 1);
BEGIN
    IF v_rec_id_160 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Task Time Entry Links'
        WHERE "ID" = v_rec_id_160;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_161 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Task Time Entry Links') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_161 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_161;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_162 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Schedules') LIMIT 1);
BEGIN
    IF v_rec_id_162 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Timesheet Schedules'
        WHERE "ID" = v_rec_id_162;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_163 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Schedules') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_163 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_163;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_164 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheets') LIMIT 1);
BEGIN
    IF v_rec_id_164 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Timesheets'
        WHERE "ID" = v_rec_id_164;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_165 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheets') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_165 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE
        WHERE "ID" = v_rec_id_165;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_166 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Approvals') LIMIT 1);
BEGIN
    IF v_rec_id_166 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Timesheet Approvals'
        WHERE "ID" = v_rec_id_166;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_167 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Approvals') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_167 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = FALSE
        WHERE "ID" = v_rec_id_167;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_168 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Links') LIMIT 1);
BEGIN
    IF v_rec_id_168 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Timesheet Links'
        WHERE "ID" = v_rec_id_168;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_169 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Timesheet Links') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_169 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_169;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_170 UUID := (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Time Approvers') LIMIT 1);
BEGIN
    IF v_rec_id_170 IS NOT NULL THEN
        UPDATE ${mjSchema}."Entity"
        SET "Name" = 'MJ_BizApps_Tasks: Time Approvers'
        WHERE "ID" = v_rec_id_170;
    END IF;
END $mj$;
DO $mj$
DECLARE
    v_rec_id_171 UUID := (SELECT "ID" FROM ${mjSchema}."EntityPermission" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE LOWER("Name") = LOWER('MJ_BizApps_Tasks: Time Approvers') LIMIT 1) AND "RoleID" = (SELECT "ID" FROM ${mjSchema}."Role" WHERE LOWER("Name") = LOWER('UI') LIMIT 1) LIMIT 1);
BEGIN
    IF v_rec_id_171 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityPermission"
        SET "CanRead" = TRUE,
            "CanCreate" = TRUE,
            "CanUpdate" = TRUE,
            "CanDelete" = TRUE
        WHERE "ID" = v_rec_id_171;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ: Entity Relationships (metadata/entity-relationships/.entity-relationships.json — 15 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
DECLARE
    v_rec_id_172 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Assignments') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_172 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Assignments",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_172;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_173 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Tag Links') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_173 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "TagLinks",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_173;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_174 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Links') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_174 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Links",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_174;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_175 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Dependencies') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_175 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Dependencies",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_175;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_176 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Decisions') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_176 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Decisions",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "refuse",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_176;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_177 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Comments') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_177 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Comments",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_177;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_178 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Check Ins') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_178 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "CheckIns",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "CheckInAt DESC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_178;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_179 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Activities') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_179 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Activities",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt DESC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_179;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_180 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Notification Logs') AND "RelatedEntityJoinField" = 'TaskID' LIMIT 1);
BEGIN
    IF v_rec_id_180 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "NotificationLogs",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt DESC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_180;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_181 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Tasks') AND "RelatedEntityJoinField" = 'ParentID' LIMIT 1);
BEGIN
    IF v_rec_id_181 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "SubTasks",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "orphan",
  "OrderBy": "Sequence ASC, __mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_181;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_182 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Types') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Type Status') AND "RelatedEntityJoinField" = 'TaskTypeID' LIMIT 1);
BEGIN
    IF v_rec_id_182 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Statuses",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "Sequence ASC",
  "Sequence": {
    "Field": "Sequence",
    "From": 1
  },
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_182;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_183 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Templates') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Template Items') AND "RelatedEntityJoinField" = 'TemplateID' LIMIT 1);
BEGIN
    IF v_rec_id_183 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Items",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "Sequence ASC",
  "Sequence": {
    "Field": "Sequence",
    "From": 1
  },
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_183;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_184 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Template Items') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Template Item Roles') AND "RelatedEntityJoinField" = 'ItemID' LIMIT 1);
BEGIN
    IF v_rec_id_184 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Roles",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_184;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_185 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Template Items') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Task Template Item Dependencies') AND "RelatedEntityJoinField" = 'ItemID' LIMIT 1);
BEGIN
    IF v_rec_id_185 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Dependencies",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_185;
    END IF;
END $mj$;

DO $mj$
DECLARE
    v_rec_id_186 UUID := (SELECT "ID" FROM ${mjSchema}."EntityRelationship" WHERE "EntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Work Reports') AND "RelatedEntityID" = (SELECT "ID" FROM ${mjSchema}."Entity" WHERE "Name" = 'MJ_BizApps_Tasks: Work Report Items') AND "RelatedEntityJoinField" = 'WorkReportID' LIMIT 1);
BEGIN
    IF v_rec_id_186 IS NOT NULL THEN
        UPDATE ${mjSchema}."EntityRelationship"
        SET "RelatedRecordCollection" = '{
  "Name": "Items",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "Sequence ASC",
  "Sequence": {
    "Field": "Sequence",
    "From": 1
  },
  "ClearAfterSave": false
}
'
        WHERE "ID" = v_rec_id_186;
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- MJ_BizApps_Tasks: Task Types (metadata/task-types/.task-types.json — 1 record(s))
-- -----------------------------------------------------------------------------
DO $mj$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM __mj_bizappstasks."TaskType" WHERE "ID" = 'A1B2C3D4-4444-4A44-8444-444444444401'::uuid OR ("Name" = 'Timesheet Approval')) THEN
        INSERT INTO __mj_bizappstasks."TaskType" ("ID", "Name", "Code", "Description", "IconClass", "DefaultPriority", "IsApproval", "RequiresAssigneeDecision")
        VALUES ('A1B2C3D4-4444-4A44-8444-444444444401'::uuid, 'Timesheet Approval', 'TIMESHEET_APPROVAL', 'Approval task for a submitted timesheet or project slice of a timesheet. Deciding this task updates the corresponding TimesheetApproval and Timesheet status.', 'fa-solid fa-business-time', 'High', TRUE, TRUE);
    ELSE
        UPDATE __mj_bizappstasks."TaskType"
        SET "Name" = 'Timesheet Approval',
            "Code" = 'TIMESHEET_APPROVAL',
            "Description" = 'Approval task for a submitted timesheet or project slice of a timesheet. Deciding this task updates the corresponding TimesheetApproval and Timesheet status.',
            "IconClass" = 'fa-solid fa-business-time',
            "DefaultPriority" = 'High',
            "IsApproval" = TRUE,
            "RequiresAssigneeDecision" = TRUE
        WHERE "ID" = 'A1B2C3D4-4444-4A44-8444-444444444401'::uuid OR ("Name" = 'Timesheet Approval');
    END IF;
END $mj$;

-- -----------------------------------------------------------------------------
-- Normalize mixed-case Entity.SchemaName from legacy V202611171200__v1.14.x__Meetings.pg.sql
-- so OpenApp's post-migrate schema refresh resolves all Tasks entities on PostgreSQL.
-- -----------------------------------------------------------------------------
UPDATE __mj."Entity"
SET "SchemaName" = '__mj_bizappstasks'
WHERE "SchemaName" = '__mj_BizAppsTasks';

