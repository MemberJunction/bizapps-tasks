-- =============================================================================
-- BizApps Tasks v1.16.x — Metadata_Sync
-- =============================================================================
-- Ships all unshipped metadata/ changes accumulated since v1.15.0 on lts/6.2:
--   - Authorizations & Authorization Roles (Manage Time Entries, Manage Timesheets)
--   - Work Report Row-Level Security Filters
--   - Time Tracking Query Category & 5 Analytics Queries
--   - Remote Operation Categories & 9 Remote Operations
--   - Task Notification Email Templates (Task Completed, Task Overdue)
--   - Task Notification Types (Task Completed, Task Overdue)
--   - 5 Time Tracking & Timesheet Actions (+ Params & Result Codes)
--   - Tasks Application DefaultNavItems update (My Work / All Work / My Time)
--   - Tasks Application Settings (Time Tracking, Timesheets, Work Reports)
--   - Chief of Staff Work Reports Nav Item & Skill (guarded if CoS installed)
--   - Entity Display Names, SubtypeSelector, Comments config, Polymorphic FKs,
--     UI Role Permissions, and Entity Relationship Collection configs
--   - Timesheet Approval Task Type
-- Idempotent: safe to re-run on databases that already synced metadata/.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- MJ: Authorizations (metadata/authorizations/.tasks-authorizations.json — 3 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Authorization] WHERE [ID] = 'A1B2C3D4-2222-4A22-8222-222222222201' OR ([Name] = N'Tasks'))
BEGIN
    INSERT INTO [${mjSchema}].[Authorization] ([ID], [Name], [ParentID], [IsActive], [UseAuditLog], [Description])
    VALUES ('A1B2C3D4-2222-4A22-8222-222222222201', N'Tasks', NULL, 1, 1, N'Parent authorization for BizApps Tasks administrative and management permissions.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Authorization]
    SET [Name] = N'Tasks',
        [ParentID] = NULL,
        [IsActive] = 1,
        [UseAuditLog] = 1,
        [Description] = N'Parent authorization for BizApps Tasks administrative and management permissions.'
    WHERE [ID] = 'A1B2C3D4-2222-4A22-8222-222222222201' OR ([Name] = N'Tasks');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Authorization] WHERE [ID] = 'A1B2C3D4-2222-4A22-8222-222222222202' OR ([Name] = N'Manage Time Entries'))
BEGIN
    INSERT INTO [${mjSchema}].[Authorization] ([ID], [Name], [ParentID], [IsActive], [UseAuditLog], [Description])
    VALUES ('A1B2C3D4-2222-4A22-8222-222222222202', N'Manage Time Entries', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Tasks')), 1, 1, N'Allows logging, editing, or deleting TaskTimeEntry rows and starting or stopping TaskTimer rows on behalf of any person.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Authorization]
    SET [Name] = N'Manage Time Entries',
        [ParentID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [IsActive] = 1,
        [UseAuditLog] = 1,
        [Description] = N'Allows logging, editing, or deleting TaskTimeEntry rows and starting or stopping TaskTimer rows on behalf of any person.'
    WHERE [ID] = 'A1B2C3D4-2222-4A22-8222-222222222202' OR ([Name] = N'Manage Time Entries');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Authorization] WHERE [ID] = 'A1B2C3D4-2222-4A22-8222-222222222203' OR ([Name] = N'Manage Timesheets'))
BEGIN
    INSERT INTO [${mjSchema}].[Authorization] ([ID], [Name], [ParentID], [IsActive], [UseAuditLog], [Description])
    VALUES ('A1B2C3D4-2222-4A22-8222-222222222203', N'Manage Timesheets', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Tasks')), 1, 1, N'Allows submitting or withdrawing timesheets on behalf of any person, reopening Approved timesheets, and managing TimeApprover and TimesheetSchedule rules.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Authorization]
    SET [Name] = N'Manage Timesheets',
        [ParentID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [IsActive] = 1,
        [UseAuditLog] = 1,
        [Description] = N'Allows submitting or withdrawing timesheets on behalf of any person, reopening Approved timesheets, and managing TimeApprover and TimesheetSchedule rules.'
    WHERE [ID] = 'A1B2C3D4-2222-4A22-8222-222222222203' OR ([Name] = N'Manage Timesheets');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Authorization Roles (metadata/authorization-roles/.tasks-authorization-roles.json — 4 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[AuthorizationRole] WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333301' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')) AND [Type] = N'Allow'))
BEGIN
    INSERT INTO [${mjSchema}].[AuthorizationRole] ([ID], [AuthorizationID], [RoleID], [Type])
    VALUES ('A1B2C3D4-3333-4A33-8333-333333333301', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')), N'Allow');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[AuthorizationRole]
    SET [AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')),
        [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')),
        [Type] = N'Allow'
    WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333301' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')) AND [Type] = N'Allow');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[AuthorizationRole] WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333302' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')) AND [Type] = N'Allow'))
BEGIN
    INSERT INTO [${mjSchema}].[AuthorizationRole] ([ID], [AuthorizationID], [RoleID], [Type])
    VALUES ('A1B2C3D4-3333-4A33-8333-333333333302', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')), N'Allow');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[AuthorizationRole]
    SET [AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')),
        [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')),
        [Type] = N'Allow'
    WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333302' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Time Entries')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')) AND [Type] = N'Allow');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[AuthorizationRole] WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333303' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')) AND [Type] = N'Allow'))
BEGIN
    INSERT INTO [${mjSchema}].[AuthorizationRole] ([ID], [AuthorizationID], [RoleID], [Type])
    VALUES ('A1B2C3D4-3333-4A33-8333-333333333303', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')), N'Allow');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[AuthorizationRole]
    SET [AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')),
        [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')),
        [Type] = N'Allow'
    WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333303' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')) AND [Type] = N'Allow');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[AuthorizationRole] WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333304' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')) AND [Type] = N'Allow'))
BEGIN
    INSERT INTO [${mjSchema}].[AuthorizationRole] ([ID], [AuthorizationID], [RoleID], [Type])
    VALUES ('A1B2C3D4-3333-4A33-8333-333333333304', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')), N'Allow');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[AuthorizationRole]
    SET [AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')),
        [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')),
        [Type] = N'Allow'
    WHERE [ID] = 'A1B2C3D4-3333-4A33-8333-333333333304' OR ([AuthorizationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Authorization] WHERE LOWER([Name]) = LOWER(N'Manage Timesheets')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')) AND [Type] = N'Allow');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Row Level Security Filters (metadata/row-level-security-filters/.work-report-rls-filters.json — 3 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'DC505938-81AC-4EFF-A6FF-99BFB5B11018' OR ([Name] = N'UI: Work Reports - Author or Supervisor Chain'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('DC505938-81AC-4EFF-A6FF-99BFB5B11018', N'UI: Work Reports - Author or Supervisor Chain', N'Restricts Work Report reads and updates to the report author (via LinkedUserID or unlinked email fallback), their supervisor chain (MJ: Employees.SupervisorID up to 3 levels), or administrative roles (Owner, System Administrator, Administrator, Admin, Administration).', N'([PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' WHERE [p].[LinkedUserID] = [u].[ID] OR [u].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) OR ([p].[LinkedUserID] IS NULL AND LOWER([p].[Email]) = LOWER([u].[Email]))) OR [PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] LEFT JOIN [__mj].[User] [au] ON [au].[ID] = [p].[LinkedUserID] OR [au].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) INNER JOIN [__mj].[Employee] [emp] ON [emp].[ID] = [au].[EmployeeID] OR LOWER([emp].[Email]) = LOWER(COALESCE([au].[Email], CASE WHEN [p].[LinkedUserID] IS NULL THEN [p].[Email] ELSE NULL END)) INNER JOIN [__mj].[Employee] [sup] ON [sup].[Active] = 1 INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' AND ([u].[EmployeeID] = [sup].[ID] OR LOWER([u].[Email]) = LOWER([sup].[Email])) LEFT JOIN [__mj].[Employee] [mgr1] ON [mgr1].[ID] = [emp].[SupervisorID] LEFT JOIN [__mj].[Employee] [mgr2] ON [mgr2].[ID] = [mgr1].[SupervisorID] WHERE [emp].[SupervisorID] = [sup].[ID] OR [mgr1].[SupervisorID] = [sup].[ID] OR [mgr2].[SupervisorID] = [sup].[ID]) OR EXISTS (SELECT 1 FROM [__mj].[User] [u] LEFT JOIN [__mj].[UserRole] [ur] ON [ur].[UserID] = [u].[ID] LEFT JOIN [__mj].[Role] [r] ON [r].[ID] = [ur].[RoleID] WHERE [u].[ID] = ''{{UserID}}'' AND (LTRIM(RTRIM([u].[Type])) = ''Owner'' OR [r].[Name] IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration''))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'UI: Work Reports - Author or Supervisor Chain',
        [Description] = N'Restricts Work Report reads and updates to the report author (via LinkedUserID or unlinked email fallback), their supervisor chain (MJ: Employees.SupervisorID up to 3 levels), or administrative roles (Owner, System Administrator, Administrator, Admin, Administration).',
        [FilterText] = N'([PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' WHERE [p].[LinkedUserID] = [u].[ID] OR [u].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) OR ([p].[LinkedUserID] IS NULL AND LOWER([p].[Email]) = LOWER([u].[Email]))) OR [PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] LEFT JOIN [__mj].[User] [au] ON [au].[ID] = [p].[LinkedUserID] OR [au].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) INNER JOIN [__mj].[Employee] [emp] ON [emp].[ID] = [au].[EmployeeID] OR LOWER([emp].[Email]) = LOWER(COALESCE([au].[Email], CASE WHEN [p].[LinkedUserID] IS NULL THEN [p].[Email] ELSE NULL END)) INNER JOIN [__mj].[Employee] [sup] ON [sup].[Active] = 1 INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' AND ([u].[EmployeeID] = [sup].[ID] OR LOWER([u].[Email]) = LOWER([sup].[Email])) LEFT JOIN [__mj].[Employee] [mgr1] ON [mgr1].[ID] = [emp].[SupervisorID] LEFT JOIN [__mj].[Employee] [mgr2] ON [mgr2].[ID] = [mgr1].[SupervisorID] WHERE [emp].[SupervisorID] = [sup].[ID] OR [mgr1].[SupervisorID] = [sup].[ID] OR [mgr2].[SupervisorID] = [sup].[ID]) OR EXISTS (SELECT 1 FROM [__mj].[User] [u] LEFT JOIN [__mj].[UserRole] [ur] ON [ur].[UserID] = [u].[ID] LEFT JOIN [__mj].[Role] [r] ON [r].[ID] = [ur].[RoleID] WHERE [u].[ID] = ''{{UserID}}'' AND (LTRIM(RTRIM([u].[Type])) = ''Owner'' OR [r].[Name] IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration''))))'
    WHERE ([ID] = 'DC505938-81AC-4EFF-A6FF-99BFB5B11018' OR [Name] = N'UI: Work Reports - Author or Supervisor Chain')
      AND ISNULL([FilterText], N'') NOT LIKE N'%RecordAccessGrant%';
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'E2D9FE26-3490-48C5-A60B-42F1B2973B19' OR ([Name] = N'UI: Work Report Items - Author or Supervisor Chain'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('E2D9FE26-3490-48C5-A60B-42F1B2973B19', N'UI: Work Report Items - Author or Supervisor Chain', N'Restricts Work Report Item reads to items whose parent Work Report belongs to the author, their supervisor chain (up to 3 levels), or an administrative role.', N'([WorkReportID] IN (SELECT [wr].[ID] FROM [__mj_BizAppsTasks].[WorkReport] [wr] WHERE [wr].[PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' WHERE [p].[LinkedUserID] = [u].[ID] OR [u].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) OR ([p].[LinkedUserID] IS NULL AND LOWER([p].[Email]) = LOWER([u].[Email]))) OR [wr].[PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] LEFT JOIN [__mj].[User] [au] ON [au].[ID] = [p].[LinkedUserID] OR [au].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) INNER JOIN [__mj].[Employee] [emp] ON [emp].[ID] = [au].[EmployeeID] OR LOWER([emp].[Email]) = LOWER(COALESCE([au].[Email], CASE WHEN [p].[LinkedUserID] IS NULL THEN [p].[Email] ELSE NULL END)) INNER JOIN [__mj].[Employee] [sup] ON [sup].[Active] = 1 INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' AND ([u].[EmployeeID] = [sup].[ID] OR LOWER([u].[Email]) = LOWER([sup].[Email])) LEFT JOIN [__mj].[Employee] [mgr1] ON [mgr1].[ID] = [emp].[SupervisorID] LEFT JOIN [__mj].[Employee] [mgr2] ON [mgr2].[ID] = [mgr1].[SupervisorID] WHERE [emp].[SupervisorID] = [sup].[ID] OR [mgr1].[SupervisorID] = [sup].[ID] OR [mgr2].[SupervisorID] = [sup].[ID]) OR EXISTS (SELECT 1 FROM [__mj].[User] [u] LEFT JOIN [__mj].[UserRole] [ur] ON [ur].[UserID] = [u].[ID] LEFT JOIN [__mj].[Role] [r] ON [r].[ID] = [ur].[RoleID] WHERE [u].[ID] = ''{{UserID}}'' AND (LTRIM(RTRIM([u].[Type])) = ''Owner'' OR [r].[Name] IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'UI: Work Report Items - Author or Supervisor Chain',
        [Description] = N'Restricts Work Report Item reads to items whose parent Work Report belongs to the author, their supervisor chain (up to 3 levels), or an administrative role.',
        [FilterText] = N'([WorkReportID] IN (SELECT [wr].[ID] FROM [__mj_BizAppsTasks].[WorkReport] [wr] WHERE [wr].[PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' WHERE [p].[LinkedUserID] = [u].[ID] OR [u].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) OR ([p].[LinkedUserID] IS NULL AND LOWER([p].[Email]) = LOWER([u].[Email]))) OR [wr].[PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] LEFT JOIN [__mj].[User] [au] ON [au].[ID] = [p].[LinkedUserID] OR [au].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) INNER JOIN [__mj].[Employee] [emp] ON [emp].[ID] = [au].[EmployeeID] OR LOWER([emp].[Email]) = LOWER(COALESCE([au].[Email], CASE WHEN [p].[LinkedUserID] IS NULL THEN [p].[Email] ELSE NULL END)) INNER JOIN [__mj].[Employee] [sup] ON [sup].[Active] = 1 INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' AND ([u].[EmployeeID] = [sup].[ID] OR LOWER([u].[Email]) = LOWER([sup].[Email])) LEFT JOIN [__mj].[Employee] [mgr1] ON [mgr1].[ID] = [emp].[SupervisorID] LEFT JOIN [__mj].[Employee] [mgr2] ON [mgr2].[ID] = [mgr1].[SupervisorID] WHERE [emp].[SupervisorID] = [sup].[ID] OR [mgr1].[SupervisorID] = [sup].[ID] OR [mgr2].[SupervisorID] = [sup].[ID]) OR EXISTS (SELECT 1 FROM [__mj].[User] [u] LEFT JOIN [__mj].[UserRole] [ur] ON [ur].[UserID] = [u].[ID] LEFT JOIN [__mj].[Role] [r] ON [r].[ID] = [ur].[RoleID] WHERE [u].[ID] = ''{{UserID}}'' AND (LTRIM(RTRIM([u].[Type])) = ''Owner'' OR [r].[Name] IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))'
    WHERE ([ID] = 'E2D9FE26-3490-48C5-A60B-42F1B2973B19' OR [Name] = N'UI: Work Report Items - Author or Supervisor Chain')
      AND ISNULL([FilterText], N'') NOT LIKE N'%RecordAccessGrant%';
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E' OR ([Name] = N'UI: Work Report Items - Draft Author Only'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E', N'UI: Work Report Items - Draft Author Only', N'Restricts Work Report Item creates and updates to items whose parent Work Report is in Draft status and authored by the signed-in user (or an administrative role).', N'([WorkReportID] IN (SELECT [wr].[ID] FROM [__mj_BizAppsTasks].[WorkReport] [wr] WHERE ([wr].[Status] = ''Draft'' AND [wr].[PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' WHERE [p].[LinkedUserID] = [u].[ID] OR [u].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) OR ([p].[LinkedUserID] IS NULL AND LOWER([p].[Email]) = LOWER([u].[Email])))) OR EXISTS (SELECT 1 FROM [__mj].[User] [u] LEFT JOIN [__mj].[UserRole] [ur] ON [ur].[UserID] = [u].[ID] LEFT JOIN [__mj].[Role] [r] ON [r].[ID] = [ur].[RoleID] WHERE [u].[ID] = ''{{UserID}}'' AND (LTRIM(RTRIM([u].[Type])) = ''Owner'' OR [r].[Name] IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'UI: Work Report Items - Draft Author Only',
        [Description] = N'Restricts Work Report Item creates and updates to items whose parent Work Report is in Draft status and authored by the signed-in user (or an administrative role).',
        [FilterText] = N'([WorkReportID] IN (SELECT [wr].[ID] FROM [__mj_BizAppsTasks].[WorkReport] [wr] WHERE ([wr].[Status] = ''Draft'' AND [wr].[PersonID] IN (SELECT [p].[ID] FROM [__mj_BizAppsCommon].[Person] [p] INNER JOIN [__mj].[User] [u] ON [u].[ID] = ''{{UserID}}'' WHERE [p].[LinkedUserID] = [u].[ID] OR [u].[LinkedEntityRecordID] = CAST([p].[ID] AS NVARCHAR(50)) OR ([p].[LinkedUserID] IS NULL AND LOWER([p].[Email]) = LOWER([u].[Email])))) OR EXISTS (SELECT 1 FROM [__mj].[User] [u] LEFT JOIN [__mj].[UserRole] [ur] ON [ur].[UserID] = [u].[ID] LEFT JOIN [__mj].[Role] [r] ON [r].[ID] = [ur].[RoleID] WHERE [u].[ID] = ''{{UserID}}'' AND (LTRIM(RTRIM([u].[Type])) = ''Owner'' OR [r].[Name] IN (''System Administrator'', ''Administrator'', ''Admin'', ''Administration'')))))'
    WHERE ([ID] = 'E3B9CECC-3CEF-4461-8CB1-3DD5A76FB16E' OR [Name] = N'UI: Work Report Items - Draft Author Only')
      AND ISNULL([FilterText], N'') NOT LIKE N'%RecordAccessGrant%';
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Query Categories (metadata/query-categories/.tasks-query-categories.json — 1 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryCategory] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777700' OR ([Name] = N'Tasks'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryCategory] ([ID], [Name], [ParentID], [Description], [UserID])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777700', N'Tasks', NULL, N'BizApps Tasks stored queries for time tracking, project effort vs. estimate rollups, AI agent cost/token attribution, and timesheet approval status.', (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System')));
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryCategory]
    SET [Name] = N'Tasks',
        [ParentID] = NULL,
        [Description] = N'BizApps Tasks stored queries for time tracking, project effort vs. estimate rollups, AI agent cost/token attribution, and timesheet approval status.',
        [UserID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System'))
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777700' OR ([Name] = N'Tasks');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Queries (metadata/queries/.tasks-time-queries.json — 5 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777701' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Time Logged by Person and Period'))
BEGIN
    INSERT INTO [${mjSchema}].[Query] ([ID], [Status], [Name], [CategoryID], [UserQuestion], [Description], [SQL], [TechnicalDescription], [QualityRank], [ExecutionCostRank], [UsesTemplate])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777701', N'Approved', N'Time Logged by Person and Period', (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'How much billable and non-billable time has each person logged per day across a date range?', N'Daily and total minutes (billable vs. non-billable) logged per person across an optional date range and person filter.', N'-- Time Logged by Person and Period
-- Daily and total minutes (billable vs non-billable) per person across a date range.
SELECT
    te.[PersonID],
    te.[Person]                                                             AS [PersonName],
    te.[WorkDate],
    COUNT(*)                                                                AS [EntryCount],
    SUM(te.[Minutes])                                                       AS [TotalMinutes],
    SUM(CASE WHEN te.[IsBillable] = 1 THEN te.[Minutes] ELSE 0 END)         AS [BillableMinutes],
    SUM(CASE WHEN te.[IsBillable] = 0 THEN te.[Minutes] ELSE 0 END)         AS [NonBillableMinutes]
FROM [__mj_BizAppsTasks].[vwTaskTimeEntries] te
WHERE 1 = 1
{% if StartDate %}
  AND te.[WorkDate] >= {{ StartDate | sqlDate }}
{% endif %}
{% if EndDate %}
  AND te.[WorkDate] <= {{ EndDate | sqlDate }}
{% endif %}
{% if PersonID %}
  AND te.[PersonID] = {{ PersonID | sqlString }}
{% endif %}
GROUP BY
    te.[PersonID],
    te.[Person],
    te.[WorkDate]
ORDER BY
    te.[WorkDate] DESC,
    te.[Person] ASC;
', N'Aggregates __mj_BizAppsTasks.vwTaskTimeEntries by PersonID, Person, and WorkDate, with optional Nunjucks filters for StartDate, EndDate, and PersonID.', 9, 2, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Query]
    SET [Status] = N'Approved',
        [Name] = N'Time Logged by Person and Period',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [UserQuestion] = N'How much billable and non-billable time has each person logged per day across a date range?',
        [Description] = N'Daily and total minutes (billable vs. non-billable) logged per person across an optional date range and person filter.',
        [SQL] = N'-- Time Logged by Person and Period
-- Daily and total minutes (billable vs non-billable) per person across a date range.
SELECT
    te.[PersonID],
    te.[Person]                                                             AS [PersonName],
    te.[WorkDate],
    COUNT(*)                                                                AS [EntryCount],
    SUM(te.[Minutes])                                                       AS [TotalMinutes],
    SUM(CASE WHEN te.[IsBillable] = 1 THEN te.[Minutes] ELSE 0 END)         AS [BillableMinutes],
    SUM(CASE WHEN te.[IsBillable] = 0 THEN te.[Minutes] ELSE 0 END)         AS [NonBillableMinutes]
FROM [__mj_BizAppsTasks].[vwTaskTimeEntries] te
WHERE 1 = 1
{% if StartDate %}
  AND te.[WorkDate] >= {{ StartDate | sqlDate }}
{% endif %}
{% if EndDate %}
  AND te.[WorkDate] <= {{ EndDate | sqlDate }}
{% endif %}
{% if PersonID %}
  AND te.[PersonID] = {{ PersonID | sqlString }}
{% endif %}
GROUP BY
    te.[PersonID],
    te.[Person],
    te.[WorkDate]
ORDER BY
    te.[WorkDate] DESC,
    te.[Person] ASC;
',
        [TechnicalDescription] = N'Aggregates __mj_BizAppsTasks.vwTaskTimeEntries by PersonID, Person, and WorkDate, with optional Nunjucks filters for StartDate, EndDate, and PersonID.',
        [QualityRank] = 9,
        [ExecutionCostRank] = 2,
        [UsesTemplate] = 1
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777701' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Time Logged by Person and Period');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777711' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [Name] = N'StartDate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777711', 'A1B2C3D4-7777-4A77-8777-777777777701', N'StartDate', N'date', 0, N'Optional inclusive start date (YYYY-MM-DD) for WorkDate.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701',
        [Name] = N'StartDate',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive start date (YYYY-MM-DD) for WorkDate.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777711' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [Name] = N'StartDate');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777712' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [Name] = N'EndDate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777712', 'A1B2C3D4-7777-4A77-8777-777777777701', N'EndDate', N'date', 0, N'Optional inclusive end date (YYYY-MM-DD) for WorkDate.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701',
        [Name] = N'EndDate',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive end date (YYYY-MM-DD) for WorkDate.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777712' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [Name] = N'EndDate');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777713' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [Name] = N'PersonID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777713', 'A1B2C3D4-7777-4A77-8777-777777777701', N'PersonID', N'string', 0, N'Optional Person UUID filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701',
        [Name] = N'PersonID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional Person UUID filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777713' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [Name] = N'PersonID');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777702' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Task Effort vs Estimate Rollup'))
BEGIN
    INSERT INTO [${mjSchema}].[Query] ([ID], [Status], [Name], [CategoryID], [UserQuestion], [Description], [SQL], [TechnicalDescription], [QualityRank], [ExecutionCostRank], [UsesTemplate])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777702', N'Approved', N'Task Effort vs Estimate Rollup', (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'How does rolled-up logged time and AI agent cost compare against estimated minutes across root project tasks?', N'Root tasks and their sub-trees with EstimatedMinutes, RolledUpLoggedMinutes, VarianceMinutes, PercentOfEstimate, RolledUpAgentRunCount, AgentTotalCost, and AgentTotalTokens.', N'-- Task Effort vs Estimate Rollup
-- Root tasks and their sub-trees with HoursEstimated, EstimatedMinutes, RolledUpLoggedMinutes,
-- VarianceMinutes, % of estimate, and AgentTotalCost.
WITH RootRollups AS (
    SELECT
        t.[RootParentID]                                                        AS [RootTaskID],
        SUM(ISNULL(t.[LoggedMinutes], 0))                                       AS [RolledUpLoggedMinutes],
        SUM(ISNULL(t.[AgentRunCount], 0))                                       AS [RolledUpAgentRunCount],
        SUM(ISNULL(t.[AgentCost], CAST(0 AS DECIMAL(19, 8))))                   AS [AgentTotalCost],
        SUM(ISNULL(t.[AgentTokens], 0))                                         AS [AgentTotalTokens],
        COUNT(*)                                                                AS [TaskCountInTree]
    FROM [__mj_BizAppsTasks].[vwTasks] t
    GROUP BY t.[RootParentID]
)
SELECT
    r.[ID]                                                                      AS [RootTaskID],
    r.[Name]                                                                    AS [RootTaskName],
    r.[CategoryID],
    r.[Category]                                                                AS [CategoryName],
    r.[Status],
    r.[HoursEstimated],
    CASE
        WHEN r.[HoursEstimated] IS NOT NULL
        THEN CAST(ROUND(r.[HoursEstimated] * 60.0, 0) AS INT)
        ELSE NULL
    END                                                                         AS [EstimatedMinutes],
    ISNULL(rr.[RolledUpLoggedMinutes], 0)                                       AS [RolledUpLoggedMinutes],
    CASE
        WHEN r.[HoursEstimated] IS NOT NULL
        THEN ISNULL(rr.[RolledUpLoggedMinutes], 0) - CAST(ROUND(r.[HoursEstimated] * 60.0, 0) AS INT)
        ELSE NULL
    END                                                                         AS [VarianceMinutes],
    CASE
        WHEN r.[HoursEstimated] IS NOT NULL AND r.[HoursEstimated] > 0
        THEN CAST(ROUND((ISNULL(rr.[RolledUpLoggedMinutes], 0) * 100.0) / (r.[HoursEstimated] * 60.0), 2) AS DECIMAL(10, 2))
        ELSE NULL
    END                                                                         AS [PercentOfEstimate],
    ISNULL(rr.[RolledUpAgentRunCount], 0)                                       AS [RolledUpAgentRunCount],
    ISNULL(rr.[AgentTotalCost], CAST(0 AS DECIMAL(19, 8)))                      AS [AgentTotalCost],
    ISNULL(rr.[AgentTotalTokens], 0)                                            AS [AgentTotalTokens],
    ISNULL(rr.[TaskCountInTree], 1)                                             AS [TaskCountInTree]
FROM [__mj_BizAppsTasks].[vwTasks] r
LEFT JOIN RootRollups rr ON rr.[RootTaskID] = r.[ID]
WHERE r.[ParentID] IS NULL
{% if RootTaskID %}
  AND r.[ID] = {{ RootTaskID | sqlString }}
{% endif %}
{% if CategoryID %}
  AND r.[CategoryID] = {{ CategoryID | sqlString }}
{% endif %}
{% if OnlyOverEstimate %}
  AND ({{ OnlyOverEstimate | sqlString }} NOT IN (''1'', ''true'', ''True'', ''TRUE'')
       OR (r.[HoursEstimated] IS NOT NULL AND ISNULL(rr.[RolledUpLoggedMinutes], 0) > CAST(ROUND(r.[HoursEstimated] * 60.0, 0) AS INT)))
{% endif %}
ORDER BY
    ISNULL(rr.[RolledUpLoggedMinutes], 0) DESC,
    r.[Name] ASC;
', N'Groups __mj_BizAppsTasks.vwTasks by RootParentID and joins back to root tasks (ParentID IS NULL) with optional Nunjucks filters for RootTaskID, CategoryID, and OnlyOverEstimate.', 9, 3, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Query]
    SET [Status] = N'Approved',
        [Name] = N'Task Effort vs Estimate Rollup',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [UserQuestion] = N'How does rolled-up logged time and AI agent cost compare against estimated minutes across root project tasks?',
        [Description] = N'Root tasks and their sub-trees with EstimatedMinutes, RolledUpLoggedMinutes, VarianceMinutes, PercentOfEstimate, RolledUpAgentRunCount, AgentTotalCost, and AgentTotalTokens.',
        [SQL] = N'-- Task Effort vs Estimate Rollup
-- Root tasks and their sub-trees with HoursEstimated, EstimatedMinutes, RolledUpLoggedMinutes,
-- VarianceMinutes, % of estimate, and AgentTotalCost.
WITH RootRollups AS (
    SELECT
        t.[RootParentID]                                                        AS [RootTaskID],
        SUM(ISNULL(t.[LoggedMinutes], 0))                                       AS [RolledUpLoggedMinutes],
        SUM(ISNULL(t.[AgentRunCount], 0))                                       AS [RolledUpAgentRunCount],
        SUM(ISNULL(t.[AgentCost], CAST(0 AS DECIMAL(19, 8))))                   AS [AgentTotalCost],
        SUM(ISNULL(t.[AgentTokens], 0))                                         AS [AgentTotalTokens],
        COUNT(*)                                                                AS [TaskCountInTree]
    FROM [__mj_BizAppsTasks].[vwTasks] t
    GROUP BY t.[RootParentID]
)
SELECT
    r.[ID]                                                                      AS [RootTaskID],
    r.[Name]                                                                    AS [RootTaskName],
    r.[CategoryID],
    r.[Category]                                                                AS [CategoryName],
    r.[Status],
    r.[HoursEstimated],
    CASE
        WHEN r.[HoursEstimated] IS NOT NULL
        THEN CAST(ROUND(r.[HoursEstimated] * 60.0, 0) AS INT)
        ELSE NULL
    END                                                                         AS [EstimatedMinutes],
    ISNULL(rr.[RolledUpLoggedMinutes], 0)                                       AS [RolledUpLoggedMinutes],
    CASE
        WHEN r.[HoursEstimated] IS NOT NULL
        THEN ISNULL(rr.[RolledUpLoggedMinutes], 0) - CAST(ROUND(r.[HoursEstimated] * 60.0, 0) AS INT)
        ELSE NULL
    END                                                                         AS [VarianceMinutes],
    CASE
        WHEN r.[HoursEstimated] IS NOT NULL AND r.[HoursEstimated] > 0
        THEN CAST(ROUND((ISNULL(rr.[RolledUpLoggedMinutes], 0) * 100.0) / (r.[HoursEstimated] * 60.0), 2) AS DECIMAL(10, 2))
        ELSE NULL
    END                                                                         AS [PercentOfEstimate],
    ISNULL(rr.[RolledUpAgentRunCount], 0)                                       AS [RolledUpAgentRunCount],
    ISNULL(rr.[AgentTotalCost], CAST(0 AS DECIMAL(19, 8)))                      AS [AgentTotalCost],
    ISNULL(rr.[AgentTotalTokens], 0)                                            AS [AgentTotalTokens],
    ISNULL(rr.[TaskCountInTree], 1)                                             AS [TaskCountInTree]
FROM [__mj_BizAppsTasks].[vwTasks] r
LEFT JOIN RootRollups rr ON rr.[RootTaskID] = r.[ID]
WHERE r.[ParentID] IS NULL
{% if RootTaskID %}
  AND r.[ID] = {{ RootTaskID | sqlString }}
{% endif %}
{% if CategoryID %}
  AND r.[CategoryID] = {{ CategoryID | sqlString }}
{% endif %}
{% if OnlyOverEstimate %}
  AND ({{ OnlyOverEstimate | sqlString }} NOT IN (''1'', ''true'', ''True'', ''TRUE'')
       OR (r.[HoursEstimated] IS NOT NULL AND ISNULL(rr.[RolledUpLoggedMinutes], 0) > CAST(ROUND(r.[HoursEstimated] * 60.0, 0) AS INT)))
{% endif %}
ORDER BY
    ISNULL(rr.[RolledUpLoggedMinutes], 0) DESC,
    r.[Name] ASC;
',
        [TechnicalDescription] = N'Groups __mj_BizAppsTasks.vwTasks by RootParentID and joins back to root tasks (ParentID IS NULL) with optional Nunjucks filters for RootTaskID, CategoryID, and OnlyOverEstimate.',
        [QualityRank] = 9,
        [ExecutionCostRank] = 3,
        [UsesTemplate] = 1
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777702' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Task Effort vs Estimate Rollup');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777721' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [Name] = N'RootTaskID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777721', 'A1B2C3D4-7777-4A77-8777-777777777702', N'RootTaskID', N'string', 0, N'Optional Root Task UUID filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702',
        [Name] = N'RootTaskID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional Root Task UUID filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777721' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [Name] = N'RootTaskID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777722' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [Name] = N'CategoryID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777722', 'A1B2C3D4-7777-4A77-8777-777777777702', N'CategoryID', N'string', 0, N'Optional Task Category UUID filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702',
        [Name] = N'CategoryID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional Task Category UUID filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777722' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [Name] = N'CategoryID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777723' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [Name] = N'OnlyOverEstimate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777723', 'A1B2C3D4-7777-4A77-8777-777777777702', N'OnlyOverEstimate', N'string', 0, N'When ''true'' or ''1'', filters to root tasks whose rolled-up logged minutes exceed EstimatedMinutes.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702',
        [Name] = N'OnlyOverEstimate',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'When ''true'' or ''1'', filters to root tasks whose rolled-up logged minutes exceed EstimatedMinutes.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777723' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [Name] = N'OnlyOverEstimate');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777703' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Agent Effort and Cost by Task'))
BEGIN
    INSERT INTO [${mjSchema}].[Query] ([ID], [Status], [Name], [CategoryID], [UserQuestion], [Description], [SQL], [TechnicalDescription], [QualityRank], [ExecutionCostRank], [UsesTemplate])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777703', N'Approved', N'Agent Effort and Cost by Task', (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'Which tasks incurred AI agent runs, tokens, and model cost, deduplicated across parent and child runs?', N'Tasks with linked AI agent runs (deduplicated against ancestor runs linked to the same task), total tokens, total cost, and wall-clock seconds.', N'-- Agent Effort and Cost by Task
-- Tasks with linked AI agent runs (deduplicated against ancestor runs on the same task),
-- total tokens, total cost, and wall-clock seconds.
WITH DedupedRuns AS (
    SELECT
        tar.[ID]                                                                AS [TaskAgentRunID],
        tar.[TaskID],
        t.[Name]                                                                AS [TaskName],
        t.[RootParentID],
        tar.[AIAgentRunID],
        tar.[Role],
        r.[AgentID],
        r.[Agent]                                                               AS [AgentName],
        r.[Status]                                                              AS [RunStatus],
        r.[StartedAt],
        r.[CompletedAt],
        CASE
            WHEN r.[CompletedAt] IS NOT NULL AND r.[CompletedAt] >= r.[StartedAt]
            THEN DATEDIFF(SECOND, r.[StartedAt], r.[CompletedAt])
            ELSE 0
        END                                                                     AS [DurationSeconds],
        COALESCE(r.[TotalTokensUsedRollup], r.[TotalTokensUsed], 0)             AS [TotalTokensUsed],
        COALESCE(r.[TotalCostRollup], r.[TotalCost], CAST(0 AS DECIMAL(19, 8))) AS [TotalCost]
    FROM [__mj_BizAppsTasks].[TaskAgentRun] tar
    INNER JOIN [__mj_BizAppsTasks].[vwTasks] t ON t.[ID] = tar.[TaskID]
    INNER JOIN [__mj].[vwAIAgentRuns] r ON r.[ID] = tar.[AIAgentRunID]
    WHERE NOT EXISTS (
        SELECT 1
        FROM [__mj_BizAppsTasks].[TaskAgentRun] tar2
        WHERE tar2.[TaskID]       = tar.[TaskID]
          AND tar2.[AIAgentRunID] <> tar.[AIAgentRunID]
          AND r.[ParentRunIDPath] LIKE ''%/'' + CAST(tar2.[AIAgentRunID] AS NVARCHAR(36)) + ''/%''
    )
    {% if StartDate %}
      AND CAST(r.[StartedAt] AS DATE) >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND CAST(r.[StartedAt] AS DATE) <= {{ EndDate | sqlDate }}
    {% endif %}
    {% if AgentID %}
      AND r.[AgentID] = {{ AgentID | sqlString }}
    {% endif %}
    {% if RootTaskID %}
      AND t.[RootParentID] = {{ RootTaskID | sqlString }}
    {% endif %}
)
SELECT
    d.[TaskID],
    d.[TaskName],
    d.[RootParentID],
    COUNT(*)                                                                    AS [CountedAgentRunCount],
    SUM(d.[DurationSeconds])                                                    AS [WallClockSeconds],
    SUM(d.[TotalTokensUsed])                                                    AS [TotalTokensUsed],
    SUM(d.[TotalCost])                                                          AS [TotalCost]
FROM DedupedRuns d
GROUP BY
    d.[TaskID],
    d.[TaskName],
    d.[RootParentID]
ORDER BY
    SUM(d.[TotalCost]) DESC,
    d.[TaskName] ASC;
', N'Joins __mj_BizAppsTasks.TaskAgentRun to __mj_BizAppsTasks.vwTasks and __mj.vwAIAgentRuns, excluding runs whose ParentRunIDPath contains another run linked to the same task. Optional Nunjucks filters for StartDate, EndDate, AgentID, and RootTaskID.', 9, 3, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Query]
    SET [Status] = N'Approved',
        [Name] = N'Agent Effort and Cost by Task',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [UserQuestion] = N'Which tasks incurred AI agent runs, tokens, and model cost, deduplicated across parent and child runs?',
        [Description] = N'Tasks with linked AI agent runs (deduplicated against ancestor runs linked to the same task), total tokens, total cost, and wall-clock seconds.',
        [SQL] = N'-- Agent Effort and Cost by Task
-- Tasks with linked AI agent runs (deduplicated against ancestor runs on the same task),
-- total tokens, total cost, and wall-clock seconds.
WITH DedupedRuns AS (
    SELECT
        tar.[ID]                                                                AS [TaskAgentRunID],
        tar.[TaskID],
        t.[Name]                                                                AS [TaskName],
        t.[RootParentID],
        tar.[AIAgentRunID],
        tar.[Role],
        r.[AgentID],
        r.[Agent]                                                               AS [AgentName],
        r.[Status]                                                              AS [RunStatus],
        r.[StartedAt],
        r.[CompletedAt],
        CASE
            WHEN r.[CompletedAt] IS NOT NULL AND r.[CompletedAt] >= r.[StartedAt]
            THEN DATEDIFF(SECOND, r.[StartedAt], r.[CompletedAt])
            ELSE 0
        END                                                                     AS [DurationSeconds],
        COALESCE(r.[TotalTokensUsedRollup], r.[TotalTokensUsed], 0)             AS [TotalTokensUsed],
        COALESCE(r.[TotalCostRollup], r.[TotalCost], CAST(0 AS DECIMAL(19, 8))) AS [TotalCost]
    FROM [__mj_BizAppsTasks].[TaskAgentRun] tar
    INNER JOIN [__mj_BizAppsTasks].[vwTasks] t ON t.[ID] = tar.[TaskID]
    INNER JOIN [__mj].[vwAIAgentRuns] r ON r.[ID] = tar.[AIAgentRunID]
    WHERE NOT EXISTS (
        SELECT 1
        FROM [__mj_BizAppsTasks].[TaskAgentRun] tar2
        WHERE tar2.[TaskID]       = tar.[TaskID]
          AND tar2.[AIAgentRunID] <> tar.[AIAgentRunID]
          AND r.[ParentRunIDPath] LIKE ''%/'' + CAST(tar2.[AIAgentRunID] AS NVARCHAR(36)) + ''/%''
    )
    {% if StartDate %}
      AND CAST(r.[StartedAt] AS DATE) >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND CAST(r.[StartedAt] AS DATE) <= {{ EndDate | sqlDate }}
    {% endif %}
    {% if AgentID %}
      AND r.[AgentID] = {{ AgentID | sqlString }}
    {% endif %}
    {% if RootTaskID %}
      AND t.[RootParentID] = {{ RootTaskID | sqlString }}
    {% endif %}
)
SELECT
    d.[TaskID],
    d.[TaskName],
    d.[RootParentID],
    COUNT(*)                                                                    AS [CountedAgentRunCount],
    SUM(d.[DurationSeconds])                                                    AS [WallClockSeconds],
    SUM(d.[TotalTokensUsed])                                                    AS [TotalTokensUsed],
    SUM(d.[TotalCost])                                                          AS [TotalCost]
FROM DedupedRuns d
GROUP BY
    d.[TaskID],
    d.[TaskName],
    d.[RootParentID]
ORDER BY
    SUM(d.[TotalCost]) DESC,
    d.[TaskName] ASC;
',
        [TechnicalDescription] = N'Joins __mj_BizAppsTasks.TaskAgentRun to __mj_BizAppsTasks.vwTasks and __mj.vwAIAgentRuns, excluding runs whose ParentRunIDPath contains another run linked to the same task. Optional Nunjucks filters for StartDate, EndDate, AgentID, and RootTaskID.',
        [QualityRank] = 9,
        [ExecutionCostRank] = 3,
        [UsesTemplate] = 1
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777703' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Agent Effort and Cost by Task');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777731' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'StartDate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777731', 'A1B2C3D4-7777-4A77-8777-777777777703', N'StartDate', N'date', 0, N'Optional inclusive start date for agent run StartedAt.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703',
        [Name] = N'StartDate',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive start date for agent run StartedAt.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777731' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'StartDate');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777732' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'EndDate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777732', 'A1B2C3D4-7777-4A77-8777-777777777703', N'EndDate', N'date', 0, N'Optional inclusive end date for agent run StartedAt.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703',
        [Name] = N'EndDate',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive end date for agent run StartedAt.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777732' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'EndDate');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777733' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'AgentID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777733', 'A1B2C3D4-7777-4A77-8777-777777777703', N'AgentID', N'string', 0, N'Optional AI Agent UUID filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703',
        [Name] = N'AgentID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional AI Agent UUID filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777733' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'AgentID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777734' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'RootTaskID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777734', 'A1B2C3D4-7777-4A77-8777-777777777703', N'RootTaskID', N'string', 0, N'Optional Root Task UUID filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703',
        [Name] = N'RootTaskID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional Root Task UUID filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777734' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [Name] = N'RootTaskID');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777704' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Timesheet Approval Status Summary'))
BEGIN
    INSERT INTO [${mjSchema}].[Query] ([ID], [Status], [Name], [CategoryID], [UserQuestion], [Description], [SQL], [TechnicalDescription], [QualityRank], [ExecutionCostRank], [UsesTemplate])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777704', N'Approved', N'Timesheet Approval Status Summary', (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'What is the submission and per-project approval status of timesheets across a period?', N'Timesheets and their latest submission round approval part counts (Approved, Pending, Rejected) with optional period, status, and approver filters.', N'-- Timesheet Approval Status Summary
-- Timesheets and their latest-round approval parts with worker, period, status,
-- approved/pending/rejected part counts, and assigned approvers.
WITH LatestRound AS (
    SELECT
        ta.[TimesheetID],
        MAX(ta.[SubmissionRound]) AS [MaxRound]
    FROM [__mj_BizAppsTasks].[TimesheetApproval] ta
    GROUP BY ta.[TimesheetID]
),
PartAgg AS (
    SELECT
        ta.[TimesheetID],
        ta.[SubmissionRound],
        COUNT(*)                                                                AS [TotalParts],
        SUM(CASE WHEN ta.[Status] = ''Approved'' THEN 1 ELSE 0 END)               AS [ApprovedParts],
        SUM(CASE WHEN ta.[Status] = ''Pending''  THEN 1 ELSE 0 END)               AS [PendingParts],
        SUM(CASE WHEN ta.[Status] = ''Rejected'' THEN 1 ELSE 0 END)               AS [RejectedParts]
    FROM [__mj_BizAppsTasks].[TimesheetApproval] ta
    INNER JOIN LatestRound lr
        ON lr.[TimesheetID] = ta.[TimesheetID]
       AND lr.[MaxRound]    = ta.[SubmissionRound]
    GROUP BY
        ta.[TimesheetID],
        ta.[SubmissionRound]
)
SELECT
    ts.[ID]                                                                     AS [TimesheetID],
    ts.[PersonID],
    ts.[Person]                                                                 AS [WorkerName],
    ts.[PeriodStart],
    ts.[PeriodEnd],
    ts.[Status],
    ts.[SubmittedAt],
    ts.[TotalMinutes],
    ts.[BillableMinutes],
    ISNULL(pa.[SubmissionRound], 0)                                             AS [SubmissionRound],
    ISNULL(pa.[TotalParts], 0)                                                  AS [TotalParts],
    ISNULL(pa.[ApprovedParts], 0)                                               AS [ApprovedParts],
    ISNULL(pa.[PendingParts], 0)                                                AS [PendingParts],
    ISNULL(pa.[RejectedParts], 0)                                               AS [RejectedParts]
FROM [__mj_BizAppsTasks].[vwTimesheets] ts
LEFT JOIN PartAgg pa ON pa.[TimesheetID] = ts.[ID]
WHERE 1 = 1
{% if PeriodStart %}
  AND ts.[PeriodEnd] >= {{ PeriodStart | sqlDate }}
{% endif %}
{% if PeriodEnd %}
  AND ts.[PeriodStart] <= {{ PeriodEnd | sqlDate }}
{% endif %}
{% if Status %}
  AND ts.[Status] = {{ Status | sqlString }}
{% endif %}
{% if ApproverPersonID %}
  AND EXISTS (
      SELECT 1
      FROM [__mj_BizAppsTasks].[TimesheetApproval] ta2
      INNER JOIN LatestRound lr2
          ON lr2.[TimesheetID] = ta2.[TimesheetID]
         AND lr2.[MaxRound]    = ta2.[SubmissionRound]
      INNER JOIN [__mj_BizAppsTasks].[TaskAssignment] asgn
          ON asgn.[TaskID] = ta2.[ApprovalTaskID]
      WHERE ta2.[TimesheetID]         = ts.[ID]
        AND asgn.[AssigneeRecordID]   = {{ ApproverPersonID | sqlString }}
  )
{% endif %}
ORDER BY
    ts.[PeriodStart] DESC,
    ts.[Person] ASC;
', N'Reads __mj_BizAppsTasks.vwTimesheets joined to the latest SubmissionRound in __mj_BizAppsTasks.TimesheetApproval. Optional Nunjucks filters for PeriodStart, PeriodEnd, Status, and ApproverPersonID.', 9, 2, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Query]
    SET [Status] = N'Approved',
        [Name] = N'Timesheet Approval Status Summary',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [UserQuestion] = N'What is the submission and per-project approval status of timesheets across a period?',
        [Description] = N'Timesheets and their latest submission round approval part counts (Approved, Pending, Rejected) with optional period, status, and approver filters.',
        [SQL] = N'-- Timesheet Approval Status Summary
-- Timesheets and their latest-round approval parts with worker, period, status,
-- approved/pending/rejected part counts, and assigned approvers.
WITH LatestRound AS (
    SELECT
        ta.[TimesheetID],
        MAX(ta.[SubmissionRound]) AS [MaxRound]
    FROM [__mj_BizAppsTasks].[TimesheetApproval] ta
    GROUP BY ta.[TimesheetID]
),
PartAgg AS (
    SELECT
        ta.[TimesheetID],
        ta.[SubmissionRound],
        COUNT(*)                                                                AS [TotalParts],
        SUM(CASE WHEN ta.[Status] = ''Approved'' THEN 1 ELSE 0 END)               AS [ApprovedParts],
        SUM(CASE WHEN ta.[Status] = ''Pending''  THEN 1 ELSE 0 END)               AS [PendingParts],
        SUM(CASE WHEN ta.[Status] = ''Rejected'' THEN 1 ELSE 0 END)               AS [RejectedParts]
    FROM [__mj_BizAppsTasks].[TimesheetApproval] ta
    INNER JOIN LatestRound lr
        ON lr.[TimesheetID] = ta.[TimesheetID]
       AND lr.[MaxRound]    = ta.[SubmissionRound]
    GROUP BY
        ta.[TimesheetID],
        ta.[SubmissionRound]
)
SELECT
    ts.[ID]                                                                     AS [TimesheetID],
    ts.[PersonID],
    ts.[Person]                                                                 AS [WorkerName],
    ts.[PeriodStart],
    ts.[PeriodEnd],
    ts.[Status],
    ts.[SubmittedAt],
    ts.[TotalMinutes],
    ts.[BillableMinutes],
    ISNULL(pa.[SubmissionRound], 0)                                             AS [SubmissionRound],
    ISNULL(pa.[TotalParts], 0)                                                  AS [TotalParts],
    ISNULL(pa.[ApprovedParts], 0)                                               AS [ApprovedParts],
    ISNULL(pa.[PendingParts], 0)                                                AS [PendingParts],
    ISNULL(pa.[RejectedParts], 0)                                               AS [RejectedParts]
FROM [__mj_BizAppsTasks].[vwTimesheets] ts
LEFT JOIN PartAgg pa ON pa.[TimesheetID] = ts.[ID]
WHERE 1 = 1
{% if PeriodStart %}
  AND ts.[PeriodEnd] >= {{ PeriodStart | sqlDate }}
{% endif %}
{% if PeriodEnd %}
  AND ts.[PeriodStart] <= {{ PeriodEnd | sqlDate }}
{% endif %}
{% if Status %}
  AND ts.[Status] = {{ Status | sqlString }}
{% endif %}
{% if ApproverPersonID %}
  AND EXISTS (
      SELECT 1
      FROM [__mj_BizAppsTasks].[TimesheetApproval] ta2
      INNER JOIN LatestRound lr2
          ON lr2.[TimesheetID] = ta2.[TimesheetID]
         AND lr2.[MaxRound]    = ta2.[SubmissionRound]
      INNER JOIN [__mj_BizAppsTasks].[TaskAssignment] asgn
          ON asgn.[TaskID] = ta2.[ApprovalTaskID]
      WHERE ta2.[TimesheetID]         = ts.[ID]
        AND asgn.[AssigneeRecordID]   = {{ ApproverPersonID | sqlString }}
  )
{% endif %}
ORDER BY
    ts.[PeriodStart] DESC,
    ts.[Person] ASC;
',
        [TechnicalDescription] = N'Reads __mj_BizAppsTasks.vwTimesheets joined to the latest SubmissionRound in __mj_BizAppsTasks.TimesheetApproval. Optional Nunjucks filters for PeriodStart, PeriodEnd, Status, and ApproverPersonID.',
        [QualityRank] = 9,
        [ExecutionCostRank] = 2,
        [UsesTemplate] = 1
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777704' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Timesheet Approval Status Summary');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777741' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'PeriodStart'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777741', 'A1B2C3D4-7777-4A77-8777-777777777704', N'PeriodStart', N'date', 0, N'Optional inclusive period start filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704',
        [Name] = N'PeriodStart',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive period start filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777741' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'PeriodStart');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777742' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'PeriodEnd'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777742', 'A1B2C3D4-7777-4A77-8777-777777777704', N'PeriodEnd', N'date', 0, N'Optional inclusive period end filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704',
        [Name] = N'PeriodEnd',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive period end filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777742' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'PeriodEnd');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777743' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'Status'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777743', 'A1B2C3D4-7777-4A77-8777-777777777704', N'Status', N'string', 0, N'Optional Timesheet status filter (Draft, Submitted, Approved, Rejected).', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704',
        [Name] = N'Status',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional Timesheet status filter (Draft, Submitted, Approved, Rejected).',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777743' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'Status');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777744' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'ApproverPersonID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777744', 'A1B2C3D4-7777-4A77-8777-777777777704', N'ApproverPersonID', N'string', 0, N'Optional Approver Person UUID filter.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704',
        [Name] = N'ApproverPersonID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional Approver Person UUID filter.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777744' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [Name] = N'ApproverPersonID');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777705' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Logged Time by Linked Record'))
BEGIN
    INSERT INTO [${mjSchema}].[Query] ([ID], [Status], [Name], [CategoryID], [UserQuestion], [Description], [SQL], [TechnicalDescription], [QualityRank], [ExecutionCostRank], [UsesTemplate])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777705', N'Approved', N'Logged Time by Linked Record', (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'How much human time, billable time, and AI agent cost has been logged across tasks linked to an external record?', N'Total human minutes, billable minutes, and AI agent cost across all tasks (and their descendant sub-tasks) linked to an external entity/record via TaskLink.', N'-- Logged Time by Linked Record
-- Total human minutes, billable minutes, and AI agent cost across all tasks
-- linked to an external entity/record via TaskLink (including descendant sub-tasks).
WITH LinkedTasks AS (
    SELECT DISTINCT
        tl.[EntityID],
        tl.[Entity]                                                             AS [EntityName],
        tl.[RecordID],
        t.[ID]                                                                  AS [TaskID],
        t.[Name]                                                                AS [TaskName],
        t.[AgentRunCount],
        t.[AgentCost],
        t.[AgentTokens]
    FROM [__mj_BizAppsTasks].[vwTaskLinks] tl
    INNER JOIN [__mj_BizAppsTasks].[vwTasks] t
        ON t.[ID] = tl.[TaskID]
        OR t.[RootParentID] = tl.[TaskID]
    WHERE 1 = 1
    {% if EntityName %}
      AND tl.[Entity] = {{ EntityName | sqlString }}
    {% endif %}
    {% if RecordID %}
      AND tl.[RecordID] = {{ RecordID | sqlString }}
    {% endif %}
),
FilteredEntries AS (
    SELECT
        te.[TaskID],
        SUM(te.[Minutes])                                                       AS [TotalMinutes],
        SUM(CASE WHEN te.[IsBillable] = 1 THEN te.[Minutes] ELSE 0 END)         AS [BillableMinutes],
        COUNT(*)                                                                AS [EntryCount]
    FROM [__mj_BizAppsTasks].[TaskTimeEntry] te
    WHERE 1 = 1
    {% if StartDate %}
      AND te.[WorkDate] >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND te.[WorkDate] <= {{ EndDate | sqlDate }}
    {% endif %}
    GROUP BY te.[TaskID]
)
SELECT
    lt.[EntityID],
    lt.[EntityName],
    lt.[RecordID],
    COUNT(DISTINCT lt.[TaskID])                                                 AS [TaskCount],
    SUM(ISNULL(fe.[EntryCount], 0))                                             AS [TimeEntryCount],
    SUM(ISNULL(fe.[TotalMinutes], 0))                                           AS [TotalMinutes],
    SUM(ISNULL(fe.[BillableMinutes], 0))                                        AS [BillableMinutes],
    SUM(ISNULL(lt.[AgentRunCount], 0))                                          AS [AgentRunCount],
    SUM(ISNULL(lt.[AgentCost], CAST(0 AS DECIMAL(19, 8))))                      AS [AgentTotalCost],
    SUM(ISNULL(lt.[AgentTokens], 0))                                            AS [AgentTotalTokens]
FROM LinkedTasks lt
LEFT JOIN FilteredEntries fe ON fe.[TaskID] = lt.[TaskID]
GROUP BY
    lt.[EntityID],
    lt.[EntityName],
    lt.[RecordID]
ORDER BY
    SUM(ISNULL(fe.[TotalMinutes], 0)) DESC,
    lt.[EntityName] ASC,
    lt.[RecordID] ASC;
', N'Joins __mj_BizAppsTasks.vwTaskLinks to __mj_BizAppsTasks.vwTasks (matching TaskID or RootParentID) and aggregates __mj_BizAppsTasks.TaskTimeEntry. Optional Nunjucks filters for EntityName, RecordID, StartDate, and EndDate.', 9, 3, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Query]
    SET [Status] = N'Approved',
        [Name] = N'Logged Time by Linked Record',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [UserQuestion] = N'How much human time, billable time, and AI agent cost has been logged across tasks linked to an external record?',
        [Description] = N'Total human minutes, billable minutes, and AI agent cost across all tasks (and their descendant sub-tasks) linked to an external entity/record via TaskLink.',
        [SQL] = N'-- Logged Time by Linked Record
-- Total human minutes, billable minutes, and AI agent cost across all tasks
-- linked to an external entity/record via TaskLink (including descendant sub-tasks).
WITH LinkedTasks AS (
    SELECT DISTINCT
        tl.[EntityID],
        tl.[Entity]                                                             AS [EntityName],
        tl.[RecordID],
        t.[ID]                                                                  AS [TaskID],
        t.[Name]                                                                AS [TaskName],
        t.[AgentRunCount],
        t.[AgentCost],
        t.[AgentTokens]
    FROM [__mj_BizAppsTasks].[vwTaskLinks] tl
    INNER JOIN [__mj_BizAppsTasks].[vwTasks] t
        ON t.[ID] = tl.[TaskID]
        OR t.[RootParentID] = tl.[TaskID]
    WHERE 1 = 1
    {% if EntityName %}
      AND tl.[Entity] = {{ EntityName | sqlString }}
    {% endif %}
    {% if RecordID %}
      AND tl.[RecordID] = {{ RecordID | sqlString }}
    {% endif %}
),
FilteredEntries AS (
    SELECT
        te.[TaskID],
        SUM(te.[Minutes])                                                       AS [TotalMinutes],
        SUM(CASE WHEN te.[IsBillable] = 1 THEN te.[Minutes] ELSE 0 END)         AS [BillableMinutes],
        COUNT(*)                                                                AS [EntryCount]
    FROM [__mj_BizAppsTasks].[TaskTimeEntry] te
    WHERE 1 = 1
    {% if StartDate %}
      AND te.[WorkDate] >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND te.[WorkDate] <= {{ EndDate | sqlDate }}
    {% endif %}
    GROUP BY te.[TaskID]
)
SELECT
    lt.[EntityID],
    lt.[EntityName],
    lt.[RecordID],
    COUNT(DISTINCT lt.[TaskID])                                                 AS [TaskCount],
    SUM(ISNULL(fe.[EntryCount], 0))                                             AS [TimeEntryCount],
    SUM(ISNULL(fe.[TotalMinutes], 0))                                           AS [TotalMinutes],
    SUM(ISNULL(fe.[BillableMinutes], 0))                                        AS [BillableMinutes],
    SUM(ISNULL(lt.[AgentRunCount], 0))                                          AS [AgentRunCount],
    SUM(ISNULL(lt.[AgentCost], CAST(0 AS DECIMAL(19, 8))))                      AS [AgentTotalCost],
    SUM(ISNULL(lt.[AgentTokens], 0))                                            AS [AgentTotalTokens]
FROM LinkedTasks lt
LEFT JOIN FilteredEntries fe ON fe.[TaskID] = lt.[TaskID]
GROUP BY
    lt.[EntityID],
    lt.[EntityName],
    lt.[RecordID]
ORDER BY
    SUM(ISNULL(fe.[TotalMinutes], 0)) DESC,
    lt.[EntityName] ASC,
    lt.[RecordID] ASC;
',
        [TechnicalDescription] = N'Joins __mj_BizAppsTasks.vwTaskLinks to __mj_BizAppsTasks.vwTasks (matching TaskID or RootParentID) and aggregates __mj_BizAppsTasks.TaskTimeEntry. Optional Nunjucks filters for EntityName, RecordID, StartDate, and EndDate.',
        [QualityRank] = 9,
        [ExecutionCostRank] = 3,
        [UsesTemplate] = 1
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777705' OR ([CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[QueryCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'Logged Time by Linked Record');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777751' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'EntityName'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777751', 'A1B2C3D4-7777-4A77-8777-777777777705', N'EntityName', N'string', 0, N'Optional target Entity Name filter on TaskLink.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705',
        [Name] = N'EntityName',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional target Entity Name filter on TaskLink.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777751' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'EntityName');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777752' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'RecordID'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777752', 'A1B2C3D4-7777-4A77-8777-777777777705', N'RecordID', N'string', 0, N'Optional target RecordID filter on TaskLink.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705',
        [Name] = N'RecordID',
        [Type] = N'string',
        [IsRequired] = 0,
        [Description] = N'Optional target RecordID filter on TaskLink.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777752' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'RecordID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777753' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'StartDate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777753', 'A1B2C3D4-7777-4A77-8777-777777777705', N'StartDate', N'date', 0, N'Optional inclusive start date for TaskTimeEntry.WorkDate.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705',
        [Name] = N'StartDate',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive start date for TaskTimeEntry.WorkDate.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777753' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'StartDate');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[QueryParameter] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777754' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'EndDate'))
BEGIN
    INSERT INTO [${mjSchema}].[QueryParameter] ([ID], [QueryID], [Name], [Type], [IsRequired], [Description], [DetectionMethod])
    VALUES ('A1B2C3D4-7777-4A77-8777-777777777754', 'A1B2C3D4-7777-4A77-8777-777777777705', N'EndDate', N'date', 0, N'Optional inclusive end date for TaskTimeEntry.WorkDate.', N'Manual');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[QueryParameter]
    SET [QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705',
        [Name] = N'EndDate',
        [Type] = N'date',
        [IsRequired] = 0,
        [Description] = N'Optional inclusive end date for TaskTimeEntry.WorkDate.',
        [DetectionMethod] = N'Manual'
    WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777754' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [Name] = N'EndDate');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Remote Operation Categories (metadata/remote-operation-categories/.tasks-remote-operation-categories.json — 2 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperationCategory] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555500' OR ([Name] = N'Time Tracking'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperationCategory] ([ID], [Name], [Description], [ParentID])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555500', N'Time Tracking', N'Remote operations for BizApps Tasks time tracking, stopwatch timers, combined human + agent task effort rollups, and timesheet submission/approval workflows.', NULL);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperationCategory]
    SET [Name] = N'Time Tracking',
        [Description] = N'Remote operations for BizApps Tasks time tracking, stopwatch timers, combined human + agent task effort rollups, and timesheet submission/approval workflows.',
        [ParentID] = NULL
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555500' OR ([Name] = N'Time Tracking');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperationCategory] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B00' OR ([Name] = N'Tasks and Playbooks'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperationCategory] ([ID], [Name], [Description], [ParentID])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B00', N'Tasks and Playbooks', N'Remote operations for bulk task mutations, multi-entity template playbooks, and scheduled recurring close/rollover launches.', NULL);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperationCategory]
    SET [Name] = N'Tasks and Playbooks',
        [Description] = N'Remote operations for bulk task mutations, multi-entity template playbooks, and scheduled recurring close/rollover launches.',
        [ParentID] = NULL
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B00' OR ([Name] = N'Tasks and Playbooks');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Remote Operations (metadata/remote-operations/.tasks-remote-operations.json — 9 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555501' OR ([Name] = N'Start Timer'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555501', N'Start Timer', N'Tasks.StartTimer', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')), N'Starts a stopwatch timer on a task for the given person (defaulting to the current user''s linked Person). If a timer is already running for that person on the same task, returns the existing timer idempotently. If a timer is running on a different task, atomically stops it (splitting any cross-midnight interval into business-day TaskTimeEntry rows) and starts the new timer inside one database transaction.', N'StartTimerInput', N'/**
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
', 0, N'StartTimerOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Start Timer',
        [OperationKey] = N'Tasks.StartTimer',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')),
        [Description] = N'Starts a stopwatch timer on a task for the given person (defaulting to the current user''s linked Person). If a timer is already running for that person on the same task, returns the existing timer idempotently. If a timer is running on a different task, atomically stops it (splitting any cross-midnight interval into business-day TaskTimeEntry rows) and starts the new timer inside one database transaction.',
        [InputTypeName] = N'StartTimerInput',
        [InputTypeDefinition] = N'/**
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
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'StartTimerOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555501' OR ([Name] = N'Start Timer');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555502' OR ([Name] = N'Stop Timer'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555502', N'Stop Timer', N'Tasks.StopTimer', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')), N'Stops the active stopwatch timer for the given person (defaulting to the current user''s linked Person), converts the elapsed interval into one or more business-day TaskTimeEntry rows with Source = ''Timer'' using the person''s resolved business timezone, and deletes the TaskTimer row inside one database transaction.', N'StopTimerInput', N'/**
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
', 0, N'StopTimerOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Stop Timer',
        [OperationKey] = N'Tasks.StopTimer',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')),
        [Description] = N'Stops the active stopwatch timer for the given person (defaulting to the current user''s linked Person), converts the elapsed interval into one or more business-day TaskTimeEntry rows with Source = ''Timer'' using the person''s resolved business timezone, and deletes the TaskTimer row inside one database transaction.',
        [InputTypeName] = N'StopTimerInput',
        [InputTypeDefinition] = N'/**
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
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'StopTimerOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555502' OR ([Name] = N'Stop Timer');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555503' OR ([Name] = N'Get Task Effort'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555503', N'Get Task Effort', N'Tasks.GetTaskEffort', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')), N'Returns the complete human and AI agent effort breakdown for a task, optionally rolled up across all descendant sub-tasks via Task.RootParentID, with ancestor deduplication across linked AI agent runs.', N'GetTaskEffortInput', N'/**
 * Input for `Tasks.GetTaskEffort`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface GetTaskEffortInput {
    TaskID: string;
    IncludeDescendants?: boolean;
}
', 0, N'GetTaskEffortOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Get Task Effort',
        [OperationKey] = N'Tasks.GetTaskEffort',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')),
        [Description] = N'Returns the complete human and AI agent effort breakdown for a task, optionally rolled up across all descendant sub-tasks via Task.RootParentID, with ancestor deduplication across linked AI agent runs.',
        [InputTypeName] = N'GetTaskEffortInput',
        [InputTypeDefinition] = N'/**
 * Input for `Tasks.GetTaskEffort`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface GetTaskEffortInput {
    TaskID: string;
    IncludeDescendants?: boolean;
}
',
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'GetTaskEffortOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555503' OR ([Name] = N'Get Task Effort');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555504' OR ([Name] = N'Submit Timesheet'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555504', N'Submit Timesheet', N'Tasks.SubmitTimesheet', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')), N'Submits a Draft or Rejected timesheet for a period: stops any running timer whose business date falls in the period, attaches all unlinked TaskTimeEntry rows in [PeriodStart..PeriodEnd], computes TotalMinutes and BillableMinutes, resolves approvers per part (carrying forward unchanged Approved parts on resubmit), and spawns TIMESHEET_APPROVAL tasks in the Tasks inbox inside one database transaction.', N'SubmitTimesheetInput', N'/**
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
', 0, N'SubmitTimesheetOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Submit Timesheet',
        [OperationKey] = N'Tasks.SubmitTimesheet',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')),
        [Description] = N'Submits a Draft or Rejected timesheet for a period: stops any running timer whose business date falls in the period, attaches all unlinked TaskTimeEntry rows in [PeriodStart..PeriodEnd], computes TotalMinutes and BillableMinutes, resolves approvers per part (carrying forward unchanged Approved parts on resubmit), and spawns TIMESHEET_APPROVAL tasks in the Tasks inbox inside one database transaction.',
        [InputTypeName] = N'SubmitTimesheetInput',
        [InputTypeDefinition] = N'/**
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
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'SubmitTimesheetOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555504' OR ([Name] = N'Submit Timesheet');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555505' OR ([Name] = N'Withdraw Timesheet'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555505', N'Withdraw Timesheet', N'Tasks.WithdrawTimesheet', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')), N'Withdraws a Submitted timesheet back to Draft so the worker can edit time entries, canceling all Pending TimesheetApproval rows and their backing approval tasks inside one database transaction.', N'WithdrawTimesheetInput', N'/**
 * Input for `Tasks.WithdrawTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawTimesheetInput {
    TimesheetID: string;
    Reason?: string;
}
', 0, N'WithdrawTimesheetOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Withdraw Timesheet',
        [OperationKey] = N'Tasks.WithdrawTimesheet',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')),
        [Description] = N'Withdraws a Submitted timesheet back to Draft so the worker can edit time entries, canceling all Pending TimesheetApproval rows and their backing approval tasks inside one database transaction.',
        [InputTypeName] = N'WithdrawTimesheetInput',
        [InputTypeDefinition] = N'/**
 * Input for `Tasks.WithdrawTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawTimesheetInput {
    TimesheetID: string;
    Reason?: string;
}
',
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'WithdrawTimesheetOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555505' OR ([Name] = N'Withdraw Timesheet');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555506' OR ([Name] = N'Reopen Timesheet'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-5555-4A55-8555-555555555506', N'Reopen Timesheet', N'Tasks.ReopenTimesheet', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')), N'Reopens an Approved timesheet back to Draft for correction. Requires the Manage Timesheets authorization and a non-empty Reason, and records a TaskActivity audit entry.', N'ReopenTimesheetInput', N'/**
 * Input for `Tasks.ReopenTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReopenTimesheetInput {
    TimesheetID: string;
    Reason: string;
}
', 0, N'ReopenTimesheetOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Reopen Timesheet',
        [OperationKey] = N'Tasks.ReopenTimesheet',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Time Tracking')),
        [Description] = N'Reopens an Approved timesheet back to Draft for correction. Requires the Manage Timesheets authorization and a non-empty Reason, and records a TaskActivity audit entry.',
        [InputTypeName] = N'ReopenTimesheetInput',
        [InputTypeDefinition] = N'/**
 * Input for `Tasks.ReopenTimesheet`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ReopenTimesheetInput {
    TimesheetID: string;
    Reason: string;
}
',
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'ReopenTimesheetOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-5555-4A55-8555-555555555506' OR ([Name] = N'Reopen Timesheet');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B01' OR ([Name] = N'Bulk Update Tasks'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B01', N'Bulk Update Tasks', N'BizAppsTasks.BulkUpdateTasks', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')), N'Performs server-side Asana-grade bulk mutations on up to 500 tasks (reassign, set or shift due/start dates, update status, priority, organization/company scope, category, task type/stage, or attach a tag) through BaseEntity save pipelines with per-task partial-failure reporting.', N'TasksBulkUpdateInput', N'/**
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
', 0, N'TasksBulkUpdateOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Bulk Update Tasks',
        [OperationKey] = N'BizAppsTasks.BulkUpdateTasks',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')),
        [Description] = N'Performs server-side Asana-grade bulk mutations on up to 500 tasks (reassign, set or shift due/start dates, update status, priority, organization/company scope, category, task type/stage, or attach a tag) through BaseEntity save pipelines with per-task partial-failure reporting.',
        [InputTypeName] = N'TasksBulkUpdateInput',
        [InputTypeDefinition] = N'/**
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
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'TasksBulkUpdateOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B01' OR ([Name] = N'Bulk Update Tasks');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B02' OR ([Name] = N'Instantiate Template'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B02', N'Instantiate Template', N'BizAppsTasks.InstantiateTemplate', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')), N'Instantiates a Task Template playbook on the server with relative due-date offsets from StartDate, parent/child hierarchy, TaskDependency wiring, role placeholder assignments, and optional target Organization/Company scoping.', N'TasksInstantiateTemplateInput', N'/**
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
', 0, N'TasksInstantiateTemplateOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Instantiate Template',
        [OperationKey] = N'BizAppsTasks.InstantiateTemplate',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')),
        [Description] = N'Instantiates a Task Template playbook on the server with relative due-date offsets from StartDate, parent/child hierarchy, TaskDependency wiring, role placeholder assignments, and optional target Organization/Company scoping.',
        [InputTypeName] = N'TasksInstantiateTemplateInput',
        [InputTypeDefinition] = N'/**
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
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'TasksInstantiateTemplateOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B02' OR ([Name] = N'Instantiate Template');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B03' OR ([Name] = N'Run Recurring Playbooks'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B03', N'Run Recurring Playbooks', N'BizAppsTasks.RunRecurringPlaybooks', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')), N'Idempotently instantiates a recurring Task Template playbook (such as Month-End or Quarter-End Financial Close) across explicit Organizations or every active mirrored internal Company (Organization.LinkedCompanyID IS NOT NULL) using a PeriodKey marker to prevent duplicate launches.', N'TasksRunRecurringPlaybooksInput', N'/**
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
', 0, N'TasksRunRecurringPlaybooksOutput', N'/**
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
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Run Recurring Playbooks',
        [OperationKey] = N'BizAppsTasks.RunRecurringPlaybooks',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')),
        [Description] = N'Idempotently instantiates a recurring Task Template playbook (such as Month-End or Quarter-End Financial Close) across explicit Organizations or every active mirrored internal Company (Organization.LinkedCompanyID IS NOT NULL) using a PeriodKey marker to prevent duplicate launches.',
        [InputTypeName] = N'TasksRunRecurringPlaybooksInput',
        [InputTypeDefinition] = N'/**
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
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'TasksRunRecurringPlaybooksOutput',
        [OutputTypeDefinition] = N'/**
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
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B03' OR ([Name] = N'Run Recurring Playbooks');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Templates (metadata/templates/.task-notification-email-templates.json — 2 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Template] WHERE [ID] = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C' OR ([Name] = N'MJ_BizApps_Tasks: Task Completed - Email'))
BEGIN
    INSERT INTO [${mjSchema}].[Template] ([ID], [IsActive], [Name], [Description], [UserID])
    VALUES ('CC8F07F6-6E18-4EF4-943C-392764BB9D1C', 1, N'MJ_BizApps_Tasks: Task Completed - Email', N'Email sent to a task''s assignees when the task is marked completed. Rendered by MJ''s NotificationEngine with { taskName, title, message }.', (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System')));
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Template]
    SET [IsActive] = 1,
        [Name] = N'MJ_BizApps_Tasks: Task Completed - Email',
        [Description] = N'Email sent to a task''s assignees when the task is marked completed. Rendered by MJ''s NotificationEngine with { taskName, title, message }.',
        [UserID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System'))
    WHERE [ID] = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C' OR ([Name] = N'MJ_BizApps_Tasks: Task Completed - Email');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[TemplateContent] WHERE [ID] = 'DB800A95-FC85-4E23-B84A-6B1FBB9A1207' OR ([TemplateID] = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C' AND [TypeID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML'))))
BEGIN
    INSERT INTO [${mjSchema}].[TemplateContent] ([ID], [TemplateID], [TypeID], [TemplateText], [Priority], [IsActive])
    VALUES ('DB800A95-FC85-4E23-B84A-6B1FBB9A1207', 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C', (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML')), N'<!DOCTYPE html>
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
', 100, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[TemplateContent]
    SET [TemplateID] = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C',
        [TypeID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML')),
        [TemplateText] = N'<!DOCTYPE html>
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
        [Priority] = 100,
        [IsActive] = 1
    WHERE [ID] = 'DB800A95-FC85-4E23-B84A-6B1FBB9A1207' OR ([TemplateID] = 'CC8F07F6-6E18-4EF4-943C-392764BB9D1C' AND [TypeID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML')));
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Template] WHERE [ID] = '19AEE883-7E5D-4D16-9C9D-8996486411F3' OR ([Name] = N'MJ_BizApps_Tasks: Task Overdue - Email'))
BEGIN
    INSERT INTO [${mjSchema}].[Template] ([ID], [IsActive], [Name], [Description], [UserID])
    VALUES ('19AEE883-7E5D-4D16-9C9D-8996486411F3', 1, N'MJ_BizApps_Tasks: Task Overdue - Email', N'Email sent to a task''s assignees and creator when the task is past its due date, and again as a reminder when the task''s notification config repeats. Rendered by MJ''s NotificationEngine with { taskName, title, message, dueDate, status, priority, isReminder }.', (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System')));
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Template]
    SET [IsActive] = 1,
        [Name] = N'MJ_BizApps_Tasks: Task Overdue - Email',
        [Description] = N'Email sent to a task''s assignees and creator when the task is past its due date, and again as a reminder when the task''s notification config repeats. Rendered by MJ''s NotificationEngine with { taskName, title, message, dueDate, status, priority, isReminder }.',
        [UserID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System'))
    WHERE [ID] = '19AEE883-7E5D-4D16-9C9D-8996486411F3' OR ([Name] = N'MJ_BizApps_Tasks: Task Overdue - Email');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[TemplateContent] WHERE [ID] = '7D604418-AB5A-4B04-B4BC-6ECA6398C987' OR ([TemplateID] = '19AEE883-7E5D-4D16-9C9D-8996486411F3' AND [TypeID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML'))))
BEGIN
    INSERT INTO [${mjSchema}].[TemplateContent] ([ID], [TemplateID], [TypeID], [TemplateText], [Priority], [IsActive])
    VALUES ('7D604418-AB5A-4B04-B4BC-6ECA6398C987', '19AEE883-7E5D-4D16-9C9D-8996486411F3', (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML')), N'<!DOCTYPE html>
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
', 100, 1);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[TemplateContent]
    SET [TemplateID] = '19AEE883-7E5D-4D16-9C9D-8996486411F3',
        [TypeID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML')),
        [TemplateText] = N'<!DOCTYPE html>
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
        [Priority] = 100,
        [IsActive] = 1
    WHERE [ID] = '7D604418-AB5A-4B04-B4BC-6ECA6398C987' OR ([TemplateID] = '19AEE883-7E5D-4D16-9C9D-8996486411F3' AND [TypeID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[TemplateContentType] WHERE LOWER([Name]) = LOWER(N'HTML')));
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: User Notification Types (metadata/notification-types/.task-notification-types.json — 2 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[UserNotificationType] WHERE [ID] = '70112DCC-44C4-4731-B69C-BCC04B5A7AB7' OR ([Name] = N'Task Completed'))
BEGIN
    INSERT INTO [${mjSchema}].[UserNotificationType] ([ID], [Name], [Description], [DefaultInApp], [DefaultEmail], [DefaultSMS], [AllowUserPreference], [EmailTemplateID], [SMSTemplateID], [Icon], [Color], [AutoExpireDays], [Priority])
    VALUES ('70112DCC-44C4-4731-B69C-BCC04B5A7AB7', N'Task Completed', N'Sent to a task''s assignees when the task is marked completed.', 1, 1, 0, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[Template] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Completed - Email')), NULL, N'fa-circle-check', N'#2E7D32', 30, 30);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[UserNotificationType]
    SET [Name] = N'Task Completed',
        [Description] = N'Sent to a task''s assignees when the task is marked completed.',
        [DefaultInApp] = 1,
        [DefaultEmail] = 1,
        [DefaultSMS] = 0,
        [AllowUserPreference] = 1,
        [EmailTemplateID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Template] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Completed - Email')),
        [SMSTemplateID] = NULL,
        [Icon] = N'fa-circle-check',
        [Color] = N'#2E7D32',
        [AutoExpireDays] = 30,
        [Priority] = 30
    WHERE [ID] = '70112DCC-44C4-4731-B69C-BCC04B5A7AB7' OR ([Name] = N'Task Completed');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[UserNotificationType] WHERE [ID] = 'BF4B3A3D-E149-41F7-8C6B-2A6A70AB1EBC' OR ([Name] = N'Task Overdue'))
BEGIN
    INSERT INTO [${mjSchema}].[UserNotificationType] ([ID], [Name], [Description], [DefaultInApp], [DefaultEmail], [DefaultSMS], [AllowUserPreference], [EmailTemplateID], [SMSTemplateID], [Icon], [Color], [AutoExpireDays], [Priority])
    VALUES ('BF4B3A3D-E149-41F7-8C6B-2A6A70AB1EBC', N'Task Overdue', N'Sent when a task is past its due date and not completed or cancelled, and as a repeat reminder when configured.', 1, 1, 0, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[Template] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Overdue - Email')), NULL, N'fa-clock', N'#C62828', 30, 20);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[UserNotificationType]
    SET [Name] = N'Task Overdue',
        [Description] = N'Sent when a task is past its due date and not completed or cancelled, and as a repeat reminder when configured.',
        [DefaultInApp] = 1,
        [DefaultEmail] = 1,
        [DefaultSMS] = 0,
        [AllowUserPreference] = 1,
        [EmailTemplateID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Template] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Overdue - Email')),
        [SMSTemplateID] = NULL,
        [Icon] = N'fa-clock',
        [Color] = N'#C62828',
        [AutoExpireDays] = 30,
        [Priority] = 20
    WHERE [ID] = 'BF4B3A3D-E149-41F7-8C6B-2A6A70AB1EBC' OR ([Name] = N'Task Overdue');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Actions (metadata/actions/.tasks-actions.json — 5 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [ID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' OR ([Name] = N'Draft Work Report'))
BEGIN
    INSERT INTO [${mjSchema}].[Action] ([ID], [Name], [CategoryID], [Description], [Type], [DriverClass], [IconClass], [UserPrompt], [CodeApprovalStatus], [Status])
    VALUES ('9F5124A5-64F2-4C06-8D71-60710DCB531B', N'Draft Work Report', (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'Reads a person''s task and extension activity during [PeriodStart, PeriodEnd] and creates or updates a Draft MJ_BizApps_Tasks: Work Reports record with linked Work Report Items. Returns NO_ACTIVITY without creating a draft when no tasks changed in the window.', N'Custom', N'Tasks.DraftWorkReport', N'fa-solid fa-clipboard-list', N'Draft a daily or periodic 15Five work report from task activity.', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Action]
    SET [Name] = N'Draft Work Report',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Description] = N'Reads a person''s task and extension activity during [PeriodStart, PeriodEnd] and creates or updates a Draft MJ_BizApps_Tasks: Work Reports record with linked Work Report Items. Returns NO_ACTIVITY without creating a draft when no tasks changed in the window.',
        [Type] = N'Custom',
        [DriverClass] = N'Tasks.DraftWorkReport',
        [IconClass] = N'fa-solid fa-clipboard-list',
        [UserPrompt] = N'Draft a daily or periodic 15Five work report from task activity.',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' OR ([Name] = N'Draft Work Report');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'AD6742FE-1201-4E27-8BBA-B6ECCC307159' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'PersonID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('AD6742FE-1201-4E27-8BBA-B6ECCC307159', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'PersonID', N'Input', N'Scalar', 0, 0, N'People record ID to draft for. Defaults to the Person linked to ContextUser.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'PersonID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'People record ID to draft for. Defaults to the Person linked to ContextUser.'
    WHERE [ID] = 'AD6742FE-1201-4E27-8BBA-B6ECCC307159' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'PersonID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A57F5010-1286-4655-8D8A-50A40E14AC3F' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'PeriodStart'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A57F5010-1286-4655-8D8A-50A40E14AC3F', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'PeriodStart', N'Input', N'Scalar', 0, 0, N'ISO-8601 start timestamp for the report window. Defaults to start of current local calendar day.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'PeriodStart',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'ISO-8601 start timestamp for the report window. Defaults to start of current local calendar day.'
    WHERE [ID] = 'A57F5010-1286-4655-8D8A-50A40E14AC3F' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'PeriodStart');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B8A3D426-E158-44C5-B25C-546F50FCE8AD' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'PeriodEnd'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B8A3D426-E158-44C5-B25C-546F50FCE8AD', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'PeriodEnd', N'Input', N'Scalar', 0, 0, N'ISO-8601 end timestamp for the report window. Defaults to end of current local calendar day.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'PeriodEnd',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'ISO-8601 end timestamp for the report window. Defaults to end of current local calendar day.'
    WHERE [ID] = 'B8A3D426-E158-44C5-B25C-546F50FCE8AD' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'PeriodEnd');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'E3EDA013-309A-48FB-B71A-B42DC7EB35C8' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'Title'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('E3EDA013-309A-48FB-B71A-B42DC7EB35C8', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'Title', N'Input', N'Scalar', 0, 0, N'Optional headline for the work report (e.g., Daily 15Five — 2026-11-09).');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'Title',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional headline for the work report (e.g., Daily 15Five — 2026-11-09).'
    WHERE [ID] = 'E3EDA013-309A-48FB-B71A-B42DC7EB35C8' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'Title');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'F514554A-5238-458B-B2B7-0D48C63DB161' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'Body'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('F514554A-5238-458B-B2B7-0D48C63DB161', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'Body', N'Input', N'Scalar', 0, 0, N'Optional custom markdown body drafted by the agent; when omitted, a concise 5-minute report is synthesized from task activity.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'Body',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional custom markdown body drafted by the agent; when omitted, a concise 5-minute report is synthesized from task activity.'
    WHERE [ID] = 'F514554A-5238-458B-B2B7-0D48C63DB161' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'Body');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '046F6373-300D-42DD-8E2C-41F49D3CDB87' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'AuthoredByAgentRunID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('046F6373-300D-42DD-8E2C-41F49D3CDB87', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'AuthoredByAgentRunID', N'Input', N'Scalar', 0, 0, N'Optional MJ: AI Agent Runs ID that authored the draft.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'AuthoredByAgentRunID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional MJ: AI Agent Runs ID that authored the draft.'
    WHERE [ID] = '046F6373-300D-42DD-8E2C-41F49D3CDB87' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'AuthoredByAgentRunID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'AF6103FC-AC52-4A3C-9054-74D24C613A25' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'TimezoneOffsetMinutes'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('AF6103FC-AC52-4A3C-9054-74D24C613A25', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'TimezoneOffsetMinutes', N'Input', N'Scalar', 0, 0, N'Optional caller timezone offset in minutes ( matching Date.prototype.getTimezoneOffset(), e.g., 300 for UTC-5 ) used to bound the default local day window and format the report headline date.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'TimezoneOffsetMinutes',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional caller timezone offset in minutes ( matching Date.prototype.getTimezoneOffset(), e.g., 300 for UTC-5 ) used to bound the default local day window and format the report headline date.'
    WHERE [ID] = 'AF6103FC-AC52-4A3C-9054-74D24C613A25' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'TimezoneOffsetMinutes');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '11851A6B-FAE6-437D-A51D-D825EF841B72' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'WorkReportID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('11851A6B-FAE6-437D-A51D-D825EF841B72', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'WorkReportID', N'Output', N'Scalar', 0, 0, N'ID of the created or updated Draft WorkReport, or empty when no activity was found.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'WorkReportID',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'ID of the created or updated Draft WorkReport, or empty when no activity was found.'
    WHERE [ID] = '11851A6B-FAE6-437D-A51D-D825EF841B72' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'WorkReportID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A5C0CF9B-FF25-405E-ADFA-0F7A9C5BDE0A' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'WorkReportItemsCreated'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A5C0CF9B-FF25-405E-ADFA-0F7A9C5BDE0A', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'WorkReportItemsCreated', N'Output', N'Scalar', 0, 0, N'Count of WorkReportItem rows linked to the drafted report.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [Name] = N'WorkReportItemsCreated',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Count of WorkReportItem rows linked to the drafted report.'
    WHERE [ID] = 'A5C0CF9B-FF25-405E-ADFA-0F7A9C5BDE0A' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [Name] = N'WorkReportItemsCreated');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = '117F8F05-B955-4B2E-850D-80664AAF3C9E' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [ResultCode] = N'SUCCESS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('117F8F05-B955-4B2E-850D-80664AAF3C9E', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'SUCCESS', 1, N'Draft WorkReport and linked WorkReportItems created or updated.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [ResultCode] = N'SUCCESS',
        [IsSuccess] = 1,
        [Description] = N'Draft WorkReport and linked WorkReportItems created or updated.'
    WHERE [ID] = '117F8F05-B955-4B2E-850D-80664AAF3C9E' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [ResultCode] = N'SUCCESS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = '83966F93-F49A-4535-A80F-1EE9B10E33D9' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [ResultCode] = N'NO_ACTIVITY'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('83966F93-F49A-4535-A80F-1EE9B10E33D9', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'NO_ACTIVITY', 1, N'Zero task activity in the requested window; no draft created.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [ResultCode] = N'NO_ACTIVITY',
        [IsSuccess] = 1,
        [Description] = N'Zero task activity in the requested window; no draft created.'
    WHERE [ID] = '83966F93-F49A-4535-A80F-1EE9B10E33D9' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [ResultCode] = N'NO_ACTIVITY');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = '630C2ADF-D202-4374-B37B-18B4E97385D7' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [ResultCode] = N'ERROR'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('630C2ADF-D202-4374-B37B-18B4E97385D7', '9F5124A5-64F2-4C06-8D71-60710DCB531B', N'ERROR', 0, N'Validation or persistence error while drafting.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B',
        [ResultCode] = N'ERROR',
        [IsSuccess] = 0,
        [Description] = N'Validation or persistence error while drafting.'
    WHERE [ID] = '630C2ADF-D202-4374-B37B-18B4E97385D7' OR ([ActionID] = '9F5124A5-64F2-4C06-8D71-60710DCB531B' AND [ResultCode] = N'ERROR');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [ID] = '856D4E92-79B4-486A-A092-48CF5FC22998' OR ([Name] = N'Submit Work Report'))
BEGIN
    INSERT INTO [${mjSchema}].[Action] ([ID], [Name], [CategoryID], [Description], [Type], [DriverClass], [IconClass], [UserPrompt], [CodeApprovalStatus], [Status])
    VALUES ('856D4E92-79B4-486A-A092-48CF5FC22998', N'Submit Work Report', (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'Marks an author-approved Draft WorkReport as Submitted and creates an MJ: AI Agent Requests review request routed to the supervisor''s Chief of Staff via MJ: Employees.SupervisorID.', N'Custom', N'Tasks.SubmitWorkReport', N'fa-solid fa-paper-plane', N'Submit an approved 15Five work report and notify the supervisor''s Chief of Staff.', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Action]
    SET [Name] = N'Submit Work Report',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Description] = N'Marks an author-approved Draft WorkReport as Submitted and creates an MJ: AI Agent Requests review request routed to the supervisor''s Chief of Staff via MJ: Employees.SupervisorID.',
        [Type] = N'Custom',
        [DriverClass] = N'Tasks.SubmitWorkReport',
        [IconClass] = N'fa-solid fa-paper-plane',
        [UserPrompt] = N'Submit an approved 15Five work report and notify the supervisor''s Chief of Staff.',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = '856D4E92-79B4-486A-A092-48CF5FC22998' OR ([Name] = N'Submit Work Report');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '4AE09CBB-A3F9-4C88-BAE9-41195F3DD113' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'WorkReportID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('4AE09CBB-A3F9-4C88-BAE9-41195F3DD113', '856D4E92-79B4-486A-A092-48CF5FC22998', N'WorkReportID', N'Input', N'Scalar', 0, 1, N'ID of the Draft WorkReport approved by the author.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'WorkReportID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 1,
        [Description] = N'ID of the Draft WorkReport approved by the author.'
    WHERE [ID] = '4AE09CBB-A3F9-4C88-BAE9-41195F3DD113' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'WorkReportID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'D030195B-2167-45BF-91C0-C664D8787E14' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'Body'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('D030195B-2167-45BF-91C0-C664D8787E14', '856D4E92-79B4-486A-A092-48CF5FC22998', N'Body', N'Input', N'Scalar', 0, 0, N'Optional updated markdown body approved by the author.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'Body',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional updated markdown body approved by the author.'
    WHERE [ID] = 'D030195B-2167-45BF-91C0-C664D8787E14' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'Body');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '06BEE7CB-3D88-4D71-AB47-E0C35F8BA5F7' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'Title'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('06BEE7CB-3D88-4D71-AB47-E0C35F8BA5F7', '856D4E92-79B4-486A-A092-48CF5FC22998', N'Title', N'Input', N'Scalar', 0, 0, N'Optional updated headline approved by the author.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'Title',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional updated headline approved by the author.'
    WHERE [ID] = '06BEE7CB-3D88-4D71-AB47-E0C35F8BA5F7' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'Title');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '029FB3D0-05FF-4810-A16C-D78696CFF9D6' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'CallerPersonID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('029FB3D0-05FF-4810-A16C-D78696CFF9D6', '856D4E92-79B4-486A-A092-48CF5FC22998', N'CallerPersonID', N'Input', N'Scalar', 0, 0, N'Optional author People record ID. Defaults to the Person linked to ContextUser.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'CallerPersonID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional author People record ID. Defaults to the Person linked to ContextUser.'
    WHERE [ID] = '029FB3D0-05FF-4810-A16C-D78696CFF9D6' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'CallerPersonID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '1E99F346-8762-45E1-A98A-8700794F7657' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'SupervisorRequestID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('1E99F346-8762-45E1-A98A-8700794F7657', '856D4E92-79B4-486A-A092-48CF5FC22998', N'SupervisorRequestID', N'Output', N'Scalar', 0, 0, N'ID of the MJ: AI Agent Requests record created for the supervisor''s Chief of Staff, if a supervisor is mapped.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'SupervisorRequestID',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'ID of the MJ: AI Agent Requests record created for the supervisor''s Chief of Staff, if a supervisor is mapped.'
    WHERE [ID] = '1E99F346-8762-45E1-A98A-8700794F7657' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'SupervisorRequestID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '3B020E92-0BE1-4C11-B562-7FD324E78080' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'SupervisorNotified'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('3B020E92-0BE1-4C11-B562-7FD324E78080', '856D4E92-79B4-486A-A092-48CF5FC22998', N'SupervisorNotified', N'Output', N'Scalar', 0, 0, N'String ''true'' when the supervisor''s Chief of Staff AI Agent Request was persisted, otherwise ''false''.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'SupervisorNotified',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'String ''true'' when the supervisor''s Chief of Staff AI Agent Request was persisted, otherwise ''false''.'
    WHERE [ID] = '3B020E92-0BE1-4C11-B562-7FD324E78080' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'SupervisorNotified');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '1A3DA284-E5BE-4B6A-B572-185B49889D39' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'SupervisorName'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('1A3DA284-E5BE-4B6A-B572-185B49889D39', '856D4E92-79B4-486A-A092-48CF5FC22998', N'SupervisorName', N'Output', N'Scalar', 0, 0, N'Display name of the resolved supervisor when mapped.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [Name] = N'SupervisorName',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Display name of the resolved supervisor when mapped.'
    WHERE [ID] = '1A3DA284-E5BE-4B6A-B572-185B49889D39' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [Name] = N'SupervisorName');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'BAC061D8-7780-4FAA-818C-204DFF41A001' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [ResultCode] = N'SUCCESS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('BAC061D8-7780-4FAA-818C-204DFF41A001', '856D4E92-79B4-486A-A092-48CF5FC22998', N'SUCCESS', 1, N'WorkReport marked Submitted and supervisor Chief of Staff notified.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [ResultCode] = N'SUCCESS',
        [IsSuccess] = 1,
        [Description] = N'WorkReport marked Submitted and supervisor Chief of Staff notified.'
    WHERE [ID] = 'BAC061D8-7780-4FAA-818C-204DFF41A001' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [ResultCode] = N'SUCCESS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'BE572342-8B26-4BE8-8129-5D81F02052CD' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [ResultCode] = N'ERROR'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('BE572342-8B26-4BE8-8129-5D81F02052CD', '856D4E92-79B4-486A-A092-48CF5FC22998', N'ERROR', 0, N'WorkReport not found, not in Draft status, or caller is not the author.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998',
        [ResultCode] = N'ERROR',
        [IsSuccess] = 0,
        [Description] = N'WorkReport not found, not in Draft status, or caller is not the author.'
    WHERE [ID] = 'BE572342-8B26-4BE8-8129-5D81F02052CD' OR ([ActionID] = '856D4E92-79B4-486A-A092-48CF5FC22998' AND [ResultCode] = N'ERROR');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [ID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' OR ([Name] = N'Review Work Report'))
BEGIN
    INSERT INTO [${mjSchema}].[Action] ([ID], [Name], [CategoryID], [Description], [Type], [DriverClass], [IconClass], [UserPrompt], [CodeApprovalStatus], [Status])
    VALUES ('B880DABA-0FC1-4012-9C3B-92694D99985E', N'Review Work Report', (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'Records supervisor-approved feedback on a Submitted WorkReport and marks it Reviewed.', N'Custom', N'Tasks.ReviewWorkReport', N'fa-solid fa-user-check', N'Record supervisor feedback on a submitted 15Five work report.', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Action]
    SET [Name] = N'Review Work Report',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Description] = N'Records supervisor-approved feedback on a Submitted WorkReport and marks it Reviewed.',
        [Type] = N'Custom',
        [DriverClass] = N'Tasks.ReviewWorkReport',
        [IconClass] = N'fa-solid fa-user-check',
        [UserPrompt] = N'Record supervisor feedback on a submitted 15Five work report.',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' OR ([Name] = N'Review Work Report');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'CCA6751A-8242-4530-9679-07C8B3039806' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [Name] = N'WorkReportID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('CCA6751A-8242-4530-9679-07C8B3039806', 'B880DABA-0FC1-4012-9C3B-92694D99985E', N'WorkReportID', N'Input', N'Scalar', 0, 1, N'ID of the Submitted WorkReport being reviewed.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E',
        [Name] = N'WorkReportID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 1,
        [Description] = N'ID of the Submitted WorkReport being reviewed.'
    WHERE [ID] = 'CCA6751A-8242-4530-9679-07C8B3039806' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [Name] = N'WorkReportID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '989C471B-899C-4C1B-BADA-87CC05F71F58' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [Name] = N'SupervisorFeedback'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('989C471B-899C-4C1B-BADA-87CC05F71F58', 'B880DABA-0FC1-4012-9C3B-92694D99985E', N'SupervisorFeedback', N'Input', N'Scalar', 0, 1, N'Feedback text approved by the supervisor.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E',
        [Name] = N'SupervisorFeedback',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 1,
        [Description] = N'Feedback text approved by the supervisor.'
    WHERE [ID] = '989C471B-899C-4C1B-BADA-87CC05F71F58' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [Name] = N'SupervisorFeedback');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'C73F19D6-B164-4AE4-8B5F-C541D3058F56' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [Name] = N'ReviewerPersonID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('C73F19D6-B164-4AE4-8B5F-C541D3058F56', 'B880DABA-0FC1-4012-9C3B-92694D99985E', N'ReviewerPersonID', N'Input', N'Scalar', 0, 0, N'Optional supervisor People record ID. Defaults to the Person linked to ContextUser.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E',
        [Name] = N'ReviewerPersonID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional supervisor People record ID. Defaults to the Person linked to ContextUser.'
    WHERE [ID] = 'C73F19D6-B164-4AE4-8B5F-C541D3058F56' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [Name] = N'ReviewerPersonID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'C8DC18C9-1C24-4762-BA04-68088D867C9D' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [ResultCode] = N'SUCCESS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('C8DC18C9-1C24-4762-BA04-68088D867C9D', 'B880DABA-0FC1-4012-9C3B-92694D99985E', N'SUCCESS', 1, N'Supervisor feedback recorded and WorkReport marked Reviewed.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E',
        [ResultCode] = N'SUCCESS',
        [IsSuccess] = 1,
        [Description] = N'Supervisor feedback recorded and WorkReport marked Reviewed.'
    WHERE [ID] = 'C8DC18C9-1C24-4762-BA04-68088D867C9D' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [ResultCode] = N'SUCCESS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = '0879080E-20D3-4918-97B2-998D136DFCE3' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [ResultCode] = N'ERROR'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('0879080E-20D3-4918-97B2-998D136DFCE3', 'B880DABA-0FC1-4012-9C3B-92694D99985E', N'ERROR', 0, N'WorkReport not found, not in Submitted status, or caller is not the mapped supervisor.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E',
        [ResultCode] = N'ERROR',
        [IsSuccess] = 0,
        [Description] = N'WorkReport not found, not in Submitted status, or caller is not the mapped supervisor.'
    WHERE [ID] = '0879080E-20D3-4918-97B2-998D136DFCE3' OR ([ActionID] = 'B880DABA-0FC1-4012-9C3B-92694D99985E' AND [ResultCode] = N'ERROR');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666601' OR ([Name] = N'Link Agent Run to Task'))
BEGIN
    INSERT INTO [${mjSchema}].[Action] ([ID], [Name], [CategoryID], [Description], [Type], [DriverClass], [IconClass], [UserPrompt], [CodeApprovalStatus], [Status])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666601', N'Link Agent Run to Task', (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'Idempotently links an MJ: AI Agent Runs record to a Task (creating or returning the TaskAgentRun row) and optionally creates a TaskTimeEntry row with Source = ''Agent'' from the agent run''s elapsed duration.', N'Custom', N'LinkAgentRunToTaskAction', N'fa-solid fa-robot', N'Link an AI Agent Run to a Task and optionally log its wall-clock duration as an Agent time entry.', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Action]
    SET [Name] = N'Link Agent Run to Task',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Description] = N'Idempotently links an MJ: AI Agent Runs record to a Task (creating or returning the TaskAgentRun row) and optionally creates a TaskTimeEntry row with Source = ''Agent'' from the agent run''s elapsed duration.',
        [Type] = N'Custom',
        [DriverClass] = N'LinkAgentRunToTaskAction',
        [IconClass] = N'fa-solid fa-robot',
        [UserPrompt] = N'Link an AI Agent Run to a Task and optionally log its wall-clock duration as an Agent time entry.',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666601' OR ([Name] = N'Link Agent Run to Task');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666602' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'TaskID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666602', 'A1B2C3D4-6666-4A66-8666-666666666601', N'TaskID', N'Input', N'Scalar', 0, 1, N'UUID of the Task to link the AI agent run to.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'TaskID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 1,
        [Description] = N'UUID of the Task to link the AI agent run to.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666602' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'TaskID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666603' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'AIAgentRunID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666603', 'A1B2C3D4-6666-4A66-8666-666666666601', N'AIAgentRunID', N'Input', N'Scalar', 0, 1, N'UUID of the MJ: AI Agent Runs record to link.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'AIAgentRunID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 1,
        [Description] = N'UUID of the MJ: AI Agent Runs record to link.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666603' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'AIAgentRunID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666604' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'Role'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [DefaultValue], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666604', 'A1B2C3D4-6666-4A66-8666-666666666601', N'Role', N'Input', N'Scalar', 0, 0, N'Executed', N'How the agent run contributed to the task: Executed, Assisted, Reviewed, Planned, or Triaged.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'Role',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [DefaultValue] = N'Executed',
        [Description] = N'How the agent run contributed to the task: Executed, Assisted, Reviewed, Planned, or Triaged.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666604' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'Role');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666605' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'Notes'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666605', 'A1B2C3D4-6666-4A66-8666-666666666601', N'Notes', N'Input', N'Scalar', 0, 0, N'Optional notes describing the agent run''s contribution.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'Notes',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional notes describing the agent run''s contribution.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666605' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'Notes');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666606' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'LogWallClockAsTimeEntry'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [DefaultValue], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666606', 'A1B2C3D4-6666-4A66-8666-666666666601', N'LogWallClockAsTimeEntry', N'Input', N'Scalar', 0, 0, N'false', N'When true, also creates a TaskTimeEntry row with Source = ''Agent'' for the agent run''s elapsed minutes.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'LogWallClockAsTimeEntry',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [DefaultValue] = N'false',
        [Description] = N'When true, also creates a TaskTimeEntry row with Source = ''Agent'' for the agent run''s elapsed minutes.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666606' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'LogWallClockAsTimeEntry');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666607' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'PersonID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666607', 'A1B2C3D4-6666-4A66-8666-666666666601', N'PersonID', N'Input', N'Scalar', 0, 0, N'PersonID to attribute the Agent time entry to when LogWallClockAsTimeEntry is true (defaults to the current user''s linked Person).');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'PersonID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'PersonID to attribute the Agent time entry to when LogWallClockAsTimeEntry is true (defaults to the current user''s linked Person).'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666607' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'PersonID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666608' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'TaskAgentRunID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666608', 'A1B2C3D4-6666-4A66-8666-666666666601', N'TaskAgentRunID', N'Output', N'Scalar', 0, 0, N'ID of the created or existing TaskAgentRun record.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'TaskAgentRunID',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'ID of the created or existing TaskAgentRun record.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666608' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'TaskAgentRunID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666609' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'TaskTimeEntryID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666609', 'A1B2C3D4-6666-4A66-8666-666666666601', N'TaskTimeEntryID', N'Output', N'Scalar', 0, 0, N'ID of the created TaskTimeEntry record when LogWallClockAsTimeEntry is true.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [Name] = N'TaskTimeEntryID',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'ID of the created TaskTimeEntry record when LogWallClockAsTimeEntry is true.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666609' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [Name] = N'TaskTimeEntryID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666610' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'SUCCESS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666610', 'A1B2C3D4-6666-4A66-8666-666666666601', N'SUCCESS', 1, N'The AI Agent Run was linked to the Task.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [ResultCode] = N'SUCCESS',
        [IsSuccess] = 1,
        [Description] = N'The AI Agent Run was linked to the Task.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666610' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'SUCCESS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666611' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'MISSING_PARAMS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666611', 'A1B2C3D4-6666-4A66-8666-666666666601', N'MISSING_PARAMS', 0, N'TaskID or AIAgentRunID was not supplied or is invalid.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [ResultCode] = N'MISSING_PARAMS',
        [IsSuccess] = 0,
        [Description] = N'TaskID or AIAgentRunID was not supplied or is invalid.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666611' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'MISSING_PARAMS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666612' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'NOT_FOUND'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666612', 'A1B2C3D4-6666-4A66-8666-666666666601', N'NOT_FOUND', 0, N'The specified Task or AI Agent Run could not be found.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [ResultCode] = N'NOT_FOUND',
        [IsSuccess] = 0,
        [Description] = N'The specified Task or AI Agent Run could not be found.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666612' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'NOT_FOUND');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666613' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'ERROR'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('A1B2C3D4-6666-4A66-8666-666666666613', 'A1B2C3D4-6666-4A66-8666-666666666601', N'ERROR', 0, N'An error occurred while linking the AI Agent Run to the Task.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601',
        [ResultCode] = N'ERROR',
        [IsSuccess] = 0,
        [Description] = N'An error occurred while linking the AI Agent Run to the Task.'
    WHERE [ID] = 'A1B2C3D4-6666-4A66-8666-666666666613' OR ([ActionID] = 'A1B2C3D4-6666-4A66-8666-666666666601' AND [ResultCode] = N'ERROR');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' OR ([Name] = N'Run Recurring Playbooks'))
BEGIN
    INSERT INTO [${mjSchema}].[Action] ([ID], [Name], [CategoryID], [Description], [Type], [DriverClass], [IconClass], [UserPrompt], [CodeApprovalStatus], [Status])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'Run Recurring Playbooks', (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'Idempotently launches a Task Template playbook (such as Month-End Financial Close) across explicit Organizations or every active mirrored internal Company for a fiscal PeriodKey. Backed by BizAppsTasks.RunRecurringPlaybooks.', N'Custom', N'RunRecurringPlaybooksAction', N'fa-solid fa-calendar-check', N'Launch a recurring playbook template across one or more organizations or all mirrored companies for a fiscal period.', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Action]
    SET [Name] = N'Run Recurring Playbooks',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Description] = N'Idempotently launches a Task Template playbook (such as Month-End Financial Close) across explicit Organizations or every active mirrored internal Company for a fiscal PeriodKey. Backed by BizAppsTasks.RunRecurringPlaybooks.',
        [Type] = N'Custom',
        [DriverClass] = N'RunRecurringPlaybooksAction',
        [IconClass] = N'fa-solid fa-calendar-check',
        [UserPrompt] = N'Launch a recurring playbook template across one or more organizations or all mirrored companies for a fiscal period.',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' OR ([Name] = N'Run Recurring Playbooks');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B11' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'TemplateID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B11', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'TemplateID', N'Input', N'Scalar', 0, 1, N'UUID of the MJ_BizApps_Tasks: Task Templates record to instantiate.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'TemplateID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 1,
        [Description] = N'UUID of the MJ_BizApps_Tasks: Task Templates record to instantiate.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B11' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'TemplateID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B12' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'AnchorDate'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B12', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'AnchorDate', N'Input', N'Scalar', 0, 0, N'Kickoff date (YYYY-MM-DD) for relative due-date offsets. Defaults to today.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'AnchorDate',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Kickoff date (YYYY-MM-DD) for relative due-date offsets. Defaults to today.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B12' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'AnchorDate');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B13' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'PeriodKey'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B13', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'PeriodKey', N'Input', N'Scalar', 0, 0, N'Idempotency key (e.g., ''2026-12'' or ''2026-Q4''). Defaults to AnchorDate YYYY-MM.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'PeriodKey',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Idempotency key (e.g., ''2026-12'' or ''2026-Q4''). Defaults to AnchorDate YYYY-MM.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B13' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'PeriodKey');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B14' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'OrganizationIDs'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B14', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'OrganizationIDs', N'Input', N'Scalar', 0, 0, N'Optional JSON array or comma-separated list of Organization UUIDs.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'OrganizationIDs',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional JSON array or comma-separated list of Organization UUIDs.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B14' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'OrganizationIDs');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B15' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'AllMirroredCompanies'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [DefaultValue], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B15', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'AllMirroredCompanies', N'Input', N'Scalar', 0, 0, N'true', N'When true and OrganizationIDs is omitted, targets every active Organization mirrored from MJ: Companies.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'AllMirroredCompanies',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [DefaultValue] = N'true',
        [Description] = N'When true and OrganizationIDs is omitted, targets every active Organization mirrored from MJ: Companies.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B15' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'AllMirroredCompanies');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B16' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'CategoryID'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B16', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'CategoryID', N'Input', N'Scalar', 0, 0, N'Optional Task Category UUID override.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'CategoryID',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional Task Category UUID override.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B16' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'CategoryID');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B17' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'RoleAssignmentsJSON'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B17', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'RoleAssignmentsJSON', N'Input', N'Scalar', 0, 0, N'Optional JSON array of { RoleID, EntityName, RecordID } role bindings.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'RoleAssignmentsJSON',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Optional JSON array of { RoleID, EntityName, RecordID } role bindings.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B17' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'RoleAssignmentsJSON');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B18' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'DryRun'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [DefaultValue], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B18', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'DryRun', N'Input', N'Scalar', 0, 0, N'false', N'When true, evaluates targets and idempotency without creating tasks.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'DryRun',
        [Type] = N'Input',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [DefaultValue] = N'false',
        [Description] = N'When true, evaluates targets and idempotency without creating tasks.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B18' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'DryRun');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B19' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'LaunchedCount'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B19', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'LaunchedCount', N'Output', N'Scalar', 0, 0, N'Number of organizations for which the playbook was launched.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'LaunchedCount',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Number of organizations for which the playbook was launched.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B19' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'LaunchedCount');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1A' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'SkippedCount'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1A', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'SkippedCount', N'Output', N'Scalar', 0, 0, N'Number of organizations skipped because the PeriodKey already existed.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'SkippedCount',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Number of organizations skipped because the PeriodKey already existed.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1A' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'SkippedCount');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1B' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'FailedCount'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1B', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'FailedCount', N'Output', N'Scalar', 0, 0, N'Number of organizations that encountered an error.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'FailedCount',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Number of organizations that encountered an error.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1B' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'FailedCount');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1C' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'TotalTasksCreated'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1C', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'TotalTasksCreated', N'Output', N'Scalar', 0, 0, N'Total number of Task records created across all organizations.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'TotalTasksCreated',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Total number of Task records created across all organizations.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1C' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'TotalTasksCreated');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1D' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'ResultJSON'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionParam] ([ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1D', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'ResultJSON', N'Output', N'Scalar', 0, 0, N'Full serialized TasksRunRecurringPlaybooksOutput payload.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionParam]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [Name] = N'ResultJSON',
        [Type] = N'Output',
        [ValueType] = N'Scalar',
        [IsArray] = 0,
        [IsRequired] = 0,
        [Description] = N'Full serialized TasksRunRecurringPlaybooksOutput payload.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1D' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [Name] = N'ResultJSON');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1E' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'SUCCESS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1E', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'SUCCESS', 1, N'All target organizations processed without errors.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [ResultCode] = N'SUCCESS',
        [IsSuccess] = 1,
        [Description] = N'All target organizations processed without errors.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1E' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'SUCCESS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1F' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'PARTIAL_FAILURE'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1F', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'PARTIAL_FAILURE', 0, N'One or more target organizations failed while others succeeded.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [ResultCode] = N'PARTIAL_FAILURE',
        [IsSuccess] = 0,
        [Description] = N'One or more target organizations failed while others succeeded.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B1F' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'PARTIAL_FAILURE');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B20' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'MISSING_PARAMS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B20', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'MISSING_PARAMS', 0, N'TemplateID was not provided.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [ResultCode] = N'MISSING_PARAMS',
        [IsSuccess] = 0,
        [Description] = N'TemplateID was not provided.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B20' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'MISSING_PARAMS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B21' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'INVALID_PARAMS'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B21', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'INVALID_PARAMS', 0, N'RoleAssignmentsJSON was not a valid JSON array.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [ResultCode] = N'INVALID_PARAMS',
        [IsSuccess] = 0,
        [Description] = N'RoleAssignmentsJSON was not a valid JSON array.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B21' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'INVALID_PARAMS');
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ActionResultCode] WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B22' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'ERROR'))
BEGIN
    INSERT INTO [${mjSchema}].[ActionResultCode] ([ID], [ActionID], [ResultCode], [IsSuccess], [Description])
    VALUES ('B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B22', 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10', N'ERROR', 0, N'Execution error while running recurring playbooks.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ActionResultCode]
    SET [ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10',
        [ResultCode] = N'ERROR',
        [IsSuccess] = 0,
        [Description] = N'Execution error while running recurring playbooks.'
    WHERE [ID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B22' OR ([ActionID] = 'B7E41C20-9A1F-4D83-8C5A-1F2E3D4C5B10' AND [ResultCode] = N'ERROR');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Applications (metadata/applications/.tasks-application.json — 1 record(s))
-- -----------------------------------------------------------------------------
DECLARE @recID_113 UNIQUEIDENTIFIER = '22541055-8ED4-4850-8ACD-E5EE1887B15B';
IF @recID_113 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Application]
    SET [Name] = N'Tasks',
        [Description] = N'Comprehensive task management, sub-task breakdowns, Kanban workflows, Gantt scheduling, multi-person assignments, and template automation across MemberJunction.',
        [Icon] = N'fa-solid fa-list-check',
        [DefaultForNewUser] = 1,
        [DefaultNavItems] = N'[{"Label":"My Work","Icon":"fa-solid fa-user-check","ResourceType":"Custom","DriverClass":"MyTasksSectionResource","isDefault":true},{"Label":"All Work","Icon":"fa-solid fa-list-check","ResourceType":"Custom","DriverClass":"TasksSectionResource","isDefault":false},{"Label":"My Time","Icon":"fa-solid fa-clock","ResourceType":"Custom","DriverClass":"MyTimeSectionResource","isDefault":false},{"Label":"Approvals","Icon":"fa-solid fa-stamp","ResourceType":"Custom","DriverClass":"ApprovalsSectionResource","isDefault":false},{"Label":"Templates","Icon":"fa-solid fa-copy","ResourceType":"Custom","DriverClass":"TemplatesSectionResource","isDefault":false}]'
    WHERE [ID] = @recID_113;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Application Settings (metadata/application-settings/.tasks-settings.json — 10 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '03CB418F-59E6-4838-9DA7-5646502D3D79' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'PreventSelfApproval'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('03CB418F-59E6-4838-9DA7-5646502D3D79', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'PreventSelfApproval', N'true', N'When true, a decision on an approval task (a task whose type has IsApproval set) is accepted only from one of the task''s assignees, recorded as that assignee''s own decision, and never from the person who created the task (bc-aidp-next-golive#320). Checked on the server for every path that records a decision: the approval panel, the Tasks inbox and other apps'' server code. True is the default — the guard is on unless this is explicitly set to false, which accepts every decision unchecked.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'PreventSelfApproval',
        [Value] = N'true',
        [Comments] = N'When true, a decision on an approval task (a task whose type has IsApproval set) is accepted only from one of the task''s assignees, recorded as that assignee''s own decision, and never from the person who created the task (bc-aidp-next-golive#320). Checked on the server for every path that records a decision: the approval panel, the Tasks inbox and other apps'' server code. True is the default — the guard is on unless this is explicitly set to false, which accepts every decision unchecked.'
    WHERE [ID] = '03CB418F-59E6-4838-9DA7-5646502D3D79' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'PreventSelfApproval');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = 'C0B1BDD6-77A1-436C-9BCF-577BFFEC741A' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimeTrackingEnabled'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('C0B1BDD6-77A1-436C-9BCF-577BFFEC741A', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimeTrackingEnabled', N'true', N'Show timer controls, Log Time buttons, and task effort sections across the Tasks application.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimeTrackingEnabled',
        [Value] = N'true',
        [Comments] = N'Show timer controls, Log Time buttons, and task effort sections across the Tasks application.'
    WHERE [ID] = 'C0B1BDD6-77A1-436C-9BCF-577BFFEC741A' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimeTrackingEnabled');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '0231A967-2BC6-49D7-B2EB-27A70F850F76' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetsEnabled'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('0231A967-2BC6-49D7-B2EB-27A70F850F76', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimesheetsEnabled', N'true', N'Show the My Time nav item and enable timesheet submission and approval.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimesheetsEnabled',
        [Value] = N'true',
        [Comments] = N'Show the My Time nav item and enable timesheet submission and approval.'
    WHERE [ID] = '0231A967-2BC6-49D7-B2EB-27A70F850F76' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetsEnabled');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = 'FD091417-4868-4916-B8DD-CF0B3A6B2274' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetCadence'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('FD091417-4868-4916-B8DD-CF0B3A6B2274', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimesheetCadence', N'Weekly', N'Default timesheet period cadence when no TimesheetSchedule row applies: Weekly, BiWeekly, SemiMonthly, or Monthly.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimesheetCadence',
        [Value] = N'Weekly',
        [Comments] = N'Default timesheet period cadence when no TimesheetSchedule row applies: Weekly, BiWeekly, SemiMonthly, or Monthly.'
    WHERE [ID] = 'FD091417-4868-4916-B8DD-CF0B3A6B2274' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetCadence');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '10BBD73C-8334-4E1B-80F4-0FCCEF996DAF' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetWeekStartDay'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('10BBD73C-8334-4E1B-80F4-0FCCEF996DAF', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimesheetWeekStartDay', N'Monday', N'Default first day of the week for Weekly and BiWeekly timesheet periods and the My Time weekly grid: Monday, Sunday, or Saturday.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimesheetWeekStartDay',
        [Value] = N'Monday',
        [Comments] = N'Default first day of the week for Weekly and BiWeekly timesheet periods and the My Time weekly grid: Monday, Sunday, or Saturday.'
    WHERE [ID] = '10BBD73C-8334-4E1B-80F4-0FCCEF996DAF' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetWeekStartDay');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '654E1B0D-4178-4D26-B801-18A600E293A3' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetBiWeeklyAnchorDate'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('654E1B0D-4178-4D26-B801-18A600E293A3', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimesheetBiWeeklyAnchorDate', N'2026-01-05', N'Anchor date (which must fall on TimesheetWeekStartDay) defining the 14-day period boundary for BiWeekly timesheets.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimesheetBiWeeklyAnchorDate',
        [Value] = N'2026-01-05',
        [Comments] = N'Anchor date (which must fall on TimesheetWeekStartDay) defining the 14-day period boundary for BiWeekly timesheets.'
    WHERE [ID] = '654E1B0D-4178-4D26-B801-18A600E293A3' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetBiWeeklyAnchorDate');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '3AFCF173-1AF0-4AEF-8CE9-D9B274A9B48C' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetApprovalRouting'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('3AFCF173-1AF0-4AEF-8CE9-D9B274A9B48C', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimesheetApprovalRouting', N'ProjectApproval', N'Timesheet approval routing mode: ProjectApproval (one TimesheetApproval part per root project task), SingleApproval (one whole-timesheet approval task), or AutoApprove (immediately Approved on submit).');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimesheetApprovalRouting',
        [Value] = N'ProjectApproval',
        [Comments] = N'Timesheet approval routing mode: ProjectApproval (one TimesheetApproval part per root project task), SingleApproval (one whole-timesheet approval task), or AutoApprove (immediately Approved on submit).'
    WHERE [ID] = '3AFCF173-1AF0-4AEF-8CE9-D9B274A9B48C' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimesheetApprovalRouting');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '871D622F-24B2-4EEB-9A17-D231F2BC0BD5' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'LockApprovedTimeEntries'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('871D622F-24B2-4EEB-9A17-D231F2BC0BD5', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'LockApprovedTimeEntries', N'true', N'When true, TaskTimeEntry rows cannot be created, modified, or deleted on Submitted or Approved timesheets, or on dates within a Submitted or Approved timesheet period.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'LockApprovedTimeEntries',
        [Value] = N'true',
        [Comments] = N'When true, TaskTimeEntry rows cannot be created, modified, or deleted on Submitted or Approved timesheets, or on dates within a Submitted or Approved timesheet period.'
    WHERE [ID] = '871D622F-24B2-4EEB-9A17-D231F2BC0BD5' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'LockApprovedTimeEntries');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '3A8D3074-59BF-461A-9C9F-B2383F5AE1D7' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'MaxDailyLoggedMinutes'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('3A8D3074-59BF-461A-9C9F-B2383F5AE1D7', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'MaxDailyLoggedMinutes', N'720', N'Soft warning threshold (in minutes) for a person''s total logged time on a single WorkDate in the My Time UI (default 720 = 12 hours; hard DB cap is 1440 per entry).');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'MaxDailyLoggedMinutes',
        [Value] = N'720',
        [Comments] = N'Soft warning threshold (in minutes) for a person''s total logged time on a single WorkDate in the My Time UI (default 720 = 12 hours; hard DB cap is 1440 per entry).'
    WHERE [ID] = '3A8D3074-59BF-461A-9C9F-B2383F5AE1D7' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'MaxDailyLoggedMinutes');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '6DCD3F6B-F831-4E25-B134-7E7FA1F78F96' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimeEntryRoundingMinutes'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('6DCD3F6B-F831-4E25-B134-7E7FA1F78F96', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')), N'TimeEntryRoundingMinutes', N'0', N'Optional minute rounding increment applied when stopping a timer (0 = exact 1-minute rounding, 5, 6, or 15 = round up to nearest N minutes).');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')),
        [Name] = N'TimeEntryRoundingMinutes',
        [Value] = N'0',
        [Comments] = N'Optional minute rounding increment applied when stopping a timer (0 = exact 1-minute rounding, 5, 6, or 15 = round up to nearest N minutes).'
    WHERE [ID] = '6DCD3F6B-F831-4E25-B134-7E7FA1F78F96' OR ([ApplicationID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Tasks')) AND [Name] = N'TimeEntryRoundingMinutes');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Application Settings (metadata/chief-of-staff-nav-items/.chief-of-staff-work-reports-nav-item.json — 1 record(s))
-- -----------------------------------------------------------------------------
DECLARE @fkID_124 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE LOWER([Name]) = LOWER(N'Chief of Staff'));
IF @fkID_124 IS NOT NULL
BEGIN
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = '3503CDCE-C0F2-48AC-B034-5D74C9E0432B' OR ([ApplicationID] = @fkID_124 AND [Name] = N'NavItem.bizapps-tasks.work-reports'))
BEGIN
    INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
    VALUES ('3503CDCE-C0F2-48AC-B034-5D74C9E0432B', @fkID_124, N'NavItem.bizapps-tasks.work-reports', N'{"Label": "Reports", "Description": "Daily 15Five work reports drafted from Tasks and GitHub, plus supervisor reviews for direct reports", "Icon": "fa-solid fa-clipboard-check", "ResourceType": "Custom", "DriverClass": "BizAppsTasksChiefOfStaffWorkReports", "Sequence": 25}', N'Adds the Tasks app''s 15Five Work Reports page to the Chief of Staff application after Approvals & Wakes (20). Read by BaseApplication.GetNavItems() in MJ core; removed by this app''s teardown.');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [ApplicationID] = @fkID_124,
        [Name] = N'NavItem.bizapps-tasks.work-reports',
        [Value] = N'{"Label": "Reports", "Description": "Daily 15Five work reports drafted from Tasks and GitHub, plus supervisor reviews for direct reports", "Icon": "fa-solid fa-clipboard-check", "ResourceType": "Custom", "DriverClass": "BizAppsTasksChiefOfStaffWorkReports", "Sequence": 25}',
        [Comments] = N'Adds the Tasks app''s 15Five Work Reports page to the Chief of Staff application after Approvals & Wakes (20). Read by BaseApplication.GetNavItems() in MJ core; removed by this app''s teardown.'
    WHERE [ID] = '3503CDCE-C0F2-48AC-B034-5D74C9E0432B' OR ([ApplicationID] = @fkID_124 AND [Name] = N'NavItem.bizapps-tasks.work-reports');
END;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: AI Skills (metadata/chief-of-staff-skills/.chief-of-staff-work-reports-skill.json — 1 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[AISkill] WHERE [ID] = '235CA346-1759-481C-AEAD-1F2123D4E331' OR ([Name] = N'Work reports'))
BEGIN
    INSERT INTO [${mjSchema}].[AISkill] ([ID], [Name], [Description], [Instructions], [Status], [ActivationMode], [Category], [IconClass], [CreatedByUserID])
    VALUES ('235CA346-1759-481C-AEAD-1F2123D4E331', N'Work reports', N'Draft daily 15Five work reports from BizApps Tasks and extension activity, route author approval, and coordinate supervisor review via MJ: Employees.SupervisorID. Installed by the BizApps Tasks app.', N'# Work Reports (Daily 15Five Flow)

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
', N'Active', N'Auto', N'Productivity', N'fa-solid fa-clipboard-check', (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System')));
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[AISkill]
    SET [Name] = N'Work reports',
        [Description] = N'Draft daily 15Five work reports from BizApps Tasks and extension activity, route author approval, and coordinate supervisor review via MJ: Employees.SupervisorID. Installed by the BizApps Tasks app.',
        [Instructions] = N'# Work Reports (Daily 15Five Flow)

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
        [Status] = N'Active',
        [ActivationMode] = N'Auto',
        [Category] = N'Productivity',
        [IconClass] = N'fa-solid fa-clipboard-check',
        [CreatedByUserID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE LOWER([Name]) = LOWER(N'System'))
    WHERE [ID] = '235CA346-1759-481C-AEAD-1F2123D4E331' OR ([Name] = N'Work reports');
END;
GO
DECLARE @fkID_126 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[AIAgent] WHERE LOWER([Name]) = LOWER(N'Chief of Staff'));
IF @fkID_126 IS NOT NULL
BEGIN
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[AIAgentSkill] WHERE [ID] = 'A4E5A956-6837-4361-AD54-B8862F7850C6' OR ([AgentID] = @fkID_126 AND [SkillID] = '235CA346-1759-481C-AEAD-1F2123D4E331'))
BEGIN
    INSERT INTO [${mjSchema}].[AIAgentSkill] ([ID], [AgentID], [SkillID], [Status])
    VALUES ('A4E5A956-6837-4361-AD54-B8862F7850C6', @fkID_126, '235CA346-1759-481C-AEAD-1F2123D4E331', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[AIAgentSkill]
    SET [AgentID] = @fkID_126,
        [SkillID] = '235CA346-1759-481C-AEAD-1F2123D4E331',
        [Status] = N'Active'
    WHERE [ID] = 'A4E5A956-6837-4361-AD54-B8862F7850C6' OR ([AgentID] = @fkID_126 AND [SkillID] = '235CA346-1759-481C-AEAD-1F2123D4E331');
END;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.display-names.json — 3 record(s))
-- -----------------------------------------------------------------------------
DECLARE @recID_127 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks'));
IF @recID_127 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [DisplayName] = N'Tasks',
        [Configuration] = N'{"UI":{"Form":{"Layout":"left-nav","RelatedRolePolicy":"smart","PrimaryRelatedBudget":6}},"Comments":{"Enabled":true,"AllowedCommentTypes":["COMMENT","FIELD_SUGGESTION"]}}'
    WHERE [ID] = @recID_127;
END;
GO

DECLARE @recID_128 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Report Items'));
IF @recID_128 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [DisplayName] = N'Work Report Items'
    WHERE [ID] = @recID_128;
END;
GO

DECLARE @recID_129 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Reports'));
IF @recID_129 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [DisplayName] = N'Work Reports'
    WHERE [ID] = @recID_129;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.entities.json — 3 record(s))
-- -----------------------------------------------------------------------------
DECLARE @recID_130 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks'));
IF @recID_130 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [SubtypeSelector] = N'{"Path": "TypeID.ExtensionEntity", "AutoEnsureOnSave": true, "OnSubtypeChange": "Replace", "FoldIntoForm": true}',
        [AllowUserSearchAPI] = 1,
        [AutoUpdateAllowUserSearchAPI] = 0
    WHERE [ID] = @recID_130;
END;
GO
DECLARE @recID_131 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityField] WHERE LOWER([Name]) = LOWER(N'Name') AND [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')));
IF @recID_131 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityField]
    SET [IncludeInUserSearchAPI] = 1,
        [UserSearchPredicateAPI] = N'BeginsWith',
        [AutoUpdateIncludeInUserSearchAPI] = 0
    WHERE [ID] = @recID_131;
END;
GO
DECLARE @recID_132 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityField] WHERE LOWER([Name]) = LOWER(N'ID') AND [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')));
IF @recID_132 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityField]
    SET [IncludeInUserSearchAPI] = 0,
        [AutoUpdateIncludeInUserSearchAPI] = 0
    WHERE [ID] = @recID_132;
END;
GO

DECLARE @recID_133 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Reports'));
IF @recID_133 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [AllowUserSearchAPI] = 0,
        [AutoUpdateAllowUserSearchAPI] = 0
    WHERE [ID] = @recID_133;
END;
GO

DECLARE @recID_134 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Report Items'));
IF @recID_134 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [AllowUserSearchAPI] = 0,
        [AutoUpdateAllowUserSearchAPI] = 0
    WHERE [ID] = @recID_134;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.polymorphic-fk-entity-fields.json — 5 record(s))
-- -----------------------------------------------------------------------------
DECLARE @recID_135 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Time Approvers'));
IF @recID_135 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Time Approvers'
    WHERE [ID] = @recID_135;
END;
GO
DECLARE @recID_136 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityField] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Time Approvers')) AND LOWER([Name]) = LOWER(N'ScopeRecordID'));
IF @recID_136 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityField]
    SET [EntityIDFieldName] = N'ScopeEntityID'
    WHERE [ID] = @recID_136;
END;
GO

DECLARE @recID_137 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Schedules'));
IF @recID_137 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Timesheet Schedules'
    WHERE [ID] = @recID_137;
END;
GO
DECLARE @recID_138 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityField] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Schedules')) AND LOWER([Name]) = LOWER(N'ScopeRecordID'));
IF @recID_138 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityField]
    SET [EntityIDFieldName] = N'ScopeEntityID'
    WHERE [ID] = @recID_138;
END;
GO

DECLARE @recID_139 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Links'));
IF @recID_139 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Timesheet Links'
    WHERE [ID] = @recID_139;
END;
GO
DECLARE @recID_140 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityField] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Links')) AND LOWER([Name]) = LOWER(N'RecordID'));
IF @recID_140 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityField]
    SET [EntityIDFieldName] = N'EntityID'
    WHERE [ID] = @recID_140;
END;
GO

DECLARE @recID_141 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Time Entry Links'));
IF @recID_141 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Task Time Entry Links'
    WHERE [ID] = @recID_141;
END;
GO
DECLARE @recID_142 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityField] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Time Entry Links')) AND LOWER([Name]) = LOWER(N'RecordID'));
IF @recID_142 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityField]
    SET [EntityIDFieldName] = N'EntityID'
    WHERE [ID] = @recID_142;
END;
GO

DECLARE @recID_143 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Timers'));
IF @recID_143 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Task Timers',
        [TrackRecordChanges] = 0
    WHERE [ID] = @recID_143;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entities (metadata/entities/.ui-role-permissions.json — 12 record(s))
-- -----------------------------------------------------------------------------
DECLARE @recID_144 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks'));
IF @recID_144 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Tasks'
    WHERE [ID] = @recID_144;
END;
GO
DECLARE @recID_145 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_145 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0
    WHERE [ID] = @recID_145;
END;
GO

DECLARE @recID_146 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Reports'));
IF @recID_146 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Work Reports'
    WHERE [ID] = @recID_146;
END;
GO
DECLARE @recID_147 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Reports')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_147 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0,
        [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Reports - Author or Supervisor Chain')),
        [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Reports - Author or Supervisor Chain'))
    WHERE [ID] = @recID_147;
END;
GO
DECLARE @recID_148 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Reports')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')));
IF @recID_148 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0,
        [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Reports - Author or Supervisor Chain')),
        [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Reports - Author or Supervisor Chain'))
    WHERE [ID] = @recID_148;
END;
GO
DECLARE @recID_149 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Reports')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')));
IF @recID_149 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0,
        [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Reports - Author or Supervisor Chain')),
        [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Reports - Author or Supervisor Chain'))
    WHERE [ID] = @recID_149;
END;
GO

DECLARE @recID_150 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Report Items'));
IF @recID_150 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Work Report Items'
    WHERE [ID] = @recID_150;
END;
GO
DECLARE @recID_151 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Report Items')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_151 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0,
        [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Author or Supervisor Chain')),
        [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Draft Author Only')),
        [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Draft Author Only'))
    WHERE [ID] = @recID_151;
END;
GO
DECLARE @recID_152 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Report Items')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Developer')));
IF @recID_152 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0,
        [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Author or Supervisor Chain')),
        [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Draft Author Only')),
        [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Draft Author Only'))
    WHERE [ID] = @recID_152;
END;
GO
DECLARE @recID_153 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Work Report Items')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Integration')));
IF @recID_153 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0,
        [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Author or Supervisor Chain')),
        [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Draft Author Only')),
        [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'UI: Work Report Items - Draft Author Only'))
    WHERE [ID] = @recID_153;
END;
GO

DECLARE @recID_154 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Time Entries'));
IF @recID_154 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Task Time Entries'
    WHERE [ID] = @recID_154;
END;
GO
DECLARE @recID_155 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Time Entries')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_155 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_155;
END;
GO

DECLARE @recID_156 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Timers'));
IF @recID_156 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Task Timers'
    WHERE [ID] = @recID_156;
END;
GO
DECLARE @recID_157 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Timers')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_157 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_157;
END;
GO

DECLARE @recID_158 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Agent Runs'));
IF @recID_158 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Task Agent Runs'
    WHERE [ID] = @recID_158;
END;
GO
DECLARE @recID_159 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Agent Runs')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_159 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_159;
END;
GO

DECLARE @recID_160 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Time Entry Links'));
IF @recID_160 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Task Time Entry Links'
    WHERE [ID] = @recID_160;
END;
GO
DECLARE @recID_161 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Time Entry Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_161 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_161;
END;
GO

DECLARE @recID_162 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Schedules'));
IF @recID_162 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Timesheet Schedules'
    WHERE [ID] = @recID_162;
END;
GO
DECLARE @recID_163 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Schedules')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_163 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_163;
END;
GO

DECLARE @recID_164 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheets'));
IF @recID_164 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Timesheets'
    WHERE [ID] = @recID_164;
END;
GO
DECLARE @recID_165 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheets')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_165 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0
    WHERE [ID] = @recID_165;
END;
GO

DECLARE @recID_166 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Approvals'));
IF @recID_166 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Timesheet Approvals'
    WHERE [ID] = @recID_166;
END;
GO
DECLARE @recID_167 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Approvals')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_167 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 0
    WHERE [ID] = @recID_167;
END;
GO

DECLARE @recID_168 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Links'));
IF @recID_168 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Timesheet Links'
    WHERE [ID] = @recID_168;
END;
GO
DECLARE @recID_169 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Timesheet Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_169 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_169;
END;
GO

DECLARE @recID_170 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Time Approvers'));
IF @recID_170 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[Entity]
    SET [Name] = N'MJ_BizApps_Tasks: Time Approvers'
    WHERE [ID] = @recID_170;
END;
GO
DECLARE @recID_171 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Time Approvers')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'UI')));
IF @recID_171 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityPermission]
    SET [CanRead] = 1,
        [CanCreate] = 1,
        [CanUpdate] = 1,
        [CanDelete] = 1
    WHERE [ID] = @recID_171;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entity Relationships (metadata/entity-relationships/.entity-relationships.json — 15 record(s))
-- -----------------------------------------------------------------------------
DECLARE @recID_172 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Assignments') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_172 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Assignments",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_172;
END;
GO

DECLARE @recID_173 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Tag Links') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_173 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "TagLinks",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_173;
END;
GO

DECLARE @recID_174 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Links') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_174 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Links",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_174;
END;
GO

DECLARE @recID_175 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Dependencies') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_175 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Dependencies",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_175;
END;
GO

DECLARE @recID_176 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Decisions') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_176 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Decisions",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "refuse",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_176;
END;
GO

DECLARE @recID_177 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Comments') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_177 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Comments",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_177;
END;
GO

DECLARE @recID_178 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Check Ins') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_178 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "CheckIns",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "CheckInAt DESC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_178;
END;
GO

DECLARE @recID_179 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Activities') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_179 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Activities",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt DESC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_179;
END;
GO

DECLARE @recID_180 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Notification Logs') AND [RelatedEntityJoinField] = N'TaskID');
IF @recID_180 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "NotificationLogs",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt DESC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_180;
END;
GO

DECLARE @recID_181 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Tasks') AND [RelatedEntityJoinField] = N'ParentID');
IF @recID_181 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "SubTasks",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "orphan",
  "OrderBy": "Sequence ASC, __mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_181;
END;
GO

DECLARE @recID_182 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Types') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Type Status') AND [RelatedEntityJoinField] = N'TaskTypeID');
IF @recID_182 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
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
    WHERE [ID] = @recID_182;
END;
GO

DECLARE @recID_183 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Templates') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Template Items') AND [RelatedEntityJoinField] = N'TemplateID');
IF @recID_183 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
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
    WHERE [ID] = @recID_183;
END;
GO

DECLARE @recID_184 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Template Items') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Template Item Roles') AND [RelatedEntityJoinField] = N'ItemID');
IF @recID_184 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Roles",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_184;
END;
GO

DECLARE @recID_185 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Template Items') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Task Template Item Dependencies') AND [RelatedEntityJoinField] = N'ItemID');
IF @recID_185 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
  "Name": "Dependencies",
  "Source": "database",
  "Load": "explicit",
  "OnRemove": "delete",
  "OrderBy": "__mj_CreatedAt ASC",
  "ClearAfterSave": false
}
'
    WHERE [ID] = @recID_185;
END;
GO

DECLARE @recID_186 UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[EntityRelationship] WHERE [EntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Work Reports') AND [RelatedEntityID] = (SELECT [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Tasks: Work Report Items') AND [RelatedEntityJoinField] = N'WorkReportID');
IF @recID_186 IS NOT NULL
BEGIN
    UPDATE [${mjSchema}].[EntityRelationship]
    SET [RelatedRecordCollection] = N'{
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
    WHERE [ID] = @recID_186;
END;
GO

-- -----------------------------------------------------------------------------
-- MJ_BizApps_Tasks: Task Types (metadata/task-types/.task-types.json — 1 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${flyway:defaultSchema}].[TaskType] WHERE [ID] = 'A1B2C3D4-4444-4A44-8444-444444444401' OR ([Name] = N'Timesheet Approval'))
BEGIN
    INSERT INTO [${flyway:defaultSchema}].[TaskType] ([ID], [Name], [Code], [Description], [IconClass], [DefaultPriority], [IsApproval], [RequiresAssigneeDecision])
    VALUES ('A1B2C3D4-4444-4A44-8444-444444444401', N'Timesheet Approval', N'TIMESHEET_APPROVAL', N'Approval task for a submitted timesheet or project slice of a timesheet. Deciding this task updates the corresponding TimesheetApproval and Timesheet status.', N'fa-solid fa-business-time', N'High', 1, 1);
END
ELSE
BEGIN
    UPDATE [${flyway:defaultSchema}].[TaskType]
    SET [Name] = N'Timesheet Approval',
        [Code] = N'TIMESHEET_APPROVAL',
        [Description] = N'Approval task for a submitted timesheet or project slice of a timesheet. Deciding this task updates the corresponding TimesheetApproval and Timesheet status.',
        [IconClass] = N'fa-solid fa-business-time',
        [DefaultPriority] = N'High',
        [IsApproval] = 1,
        [RequiresAssigneeDecision] = 1
    WHERE [ID] = 'A1B2C3D4-4444-4A44-8444-444444444401' OR ([Name] = N'Timesheet Approval');
END;
GO

