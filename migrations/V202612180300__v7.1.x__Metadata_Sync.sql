-- =============================================================================
-- BizApps Tasks v7.1.x — Metadata_Sync (MJ 6.3)
-- =============================================================================
-- Ships all metadata/ changes accumulated on next since v7.0.0:
--   - 3 scoped security roles (Tasks Assignee, Tasks Organization Manager,
--     Tasks Organization Viewer)
--   - 14 scoped Row-Level Security Filters (Tasks: ...)
--   - Entity Permissions for the 3 scoped roles across Tasks & Catalog entities
--   - System role Entity Permissions on the 9 Meetings entities
--   - Remote Operation BizAppsTasks.GetTaskAssignees
--
-- Idempotent: safe to re-run on databases that already synced metadata/.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- MJ: Roles (metadata/security-roles/.security-roles.json — 3 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Role] WHERE [ID] = '40DDF6B1-4448-4018-A624-35848A1D562D' OR LOWER([Name]) = LOWER(N'Tasks Assignee'))
BEGIN
    INSERT INTO [${mjSchema}].[Role] ([ID], [Name], [Description], [SQLName])
    VALUES ('40DDF6B1-4448-4018-A624-35848A1D562D', N'Tasks Assignee', N'Works the tasks assigned to them (as their BizApps Common person or as their user): reads and updates those tasks and their own assignment, reads the tasks'' links, comments, activities and check-ins (except those of another assignee whose identity is hidden), and writes comments, activities and check-ins on them. Never reads another assignee''s assignment. Every grant is row-filtered; holds no dependency on UI.', NULL);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Role]
    SET [Name] = N'Tasks Assignee',
        [Description] = N'Works the tasks assigned to them (as their BizApps Common person or as their user): reads and updates those tasks and their own assignment, reads the tasks'' links, comments, activities and check-ins (except those of another assignee whose identity is hidden), and writes comments, activities and check-ins on them. Never reads another assignee''s assignment. Every grant is row-filtered; holds no dependency on UI.',
        [SQLName] = NULL
    WHERE [ID] = '40DDF6B1-4448-4018-A624-35848A1D562D' OR LOWER([Name]) = LOWER(N'Tasks Assignee');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Role] WHERE [ID] = '9311A434-7FFA-4772-956C-AD00A2F14512' OR LOWER([Name]) = LOWER(N'Tasks Organization Manager'))
BEGIN
    INSERT INTO [${mjSchema}].[Role] ([ID], [Name], [Description], [SQLName])
    VALUES ('9311A434-7FFA-4772-956C-AD00A2F14512', N'Tasks Organization Manager', N'Manages the tasks of the BizApps Common organizations the user belongs to (Task.OrganizationID; an Active Member, Employee, Board Member or Volunteer relationship of their person): create, read, update and delete those tasks and their assignments (hidden assignees included), comments, activities, links and check-ins. Every grant is row-filtered.', NULL);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Role]
    SET [Name] = N'Tasks Organization Manager',
        [Description] = N'Manages the tasks of the BizApps Common organizations the user belongs to (Task.OrganizationID; an Active Member, Employee, Board Member or Volunteer relationship of their person): create, read, update and delete those tasks and their assignments (hidden assignees included), comments, activities, links and check-ins. Every grant is row-filtered.',
        [SQLName] = NULL
    WHERE [ID] = '9311A434-7FFA-4772-956C-AD00A2F14512' OR LOWER([Name]) = LOWER(N'Tasks Organization Manager');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Role] WHERE [ID] = 'E850AD0A-98B9-4727-8044-0BBED475830E' OR LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))
BEGIN
    INSERT INTO [${mjSchema}].[Role] ([ID], [Name], [Description], [SQLName])
    VALUES ('E850AD0A-98B9-4727-8044-0BBED475830E', N'Tasks Organization Viewer', N'Reads the tasks of the BizApps Common organizations the user belongs to, their links, and their assignments, comments, activities and check-ins except those of an assignee whose identity is hidden (the user sees that assignee''s label through BizAppsTasks.GetTaskAssignees). Every grant is row-filtered.', NULL);
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[Role]
    SET [Name] = N'Tasks Organization Viewer',
        [Description] = N'Reads the tasks of the BizApps Common organizations the user belongs to, their links, and their assignments, comments, activities and check-ins except those of an assignee whose identity is hidden (the user sees that assignee''s label through BizAppsTasks.GetTaskAssignees). Every grant is row-filtered.',
        [SQLName] = NULL
    WHERE [ID] = 'E850AD0A-98B9-4727-8044-0BBED475830E' OR LOWER([Name]) = LOWER(N'Tasks Organization Viewer');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Row Level Security Filters (metadata/row-level-security-filters/.scoped-roles-rls-filters.json — 14 record(s))
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '488B3401-E108-488A-A01C-8D1159CA2903' OR LOWER([Name]) = LOWER(N'Tasks: Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('488B3401-E108-488A-A01C-8D1159CA2903', N'Tasks: Assigned To Me', N'Tasks with an assignment of the caller. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Tasks for Tasks Assignee.', N'(ID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Assigned To Me',
        [Description] = N'Tasks with an assignment of the caller. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Tasks for Tasks Assignee.',
        [FilterText] = N'(ID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))'
    WHERE [ID] = '488B3401-E108-488A-A01C-8D1159CA2903' OR LOWER([Name]) = LOWER(N'Tasks: Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'CF4687B9-7C52-464F-99DB-0B681AF7BE8B' OR LOWER([Name]) = LOWER(N'Tasks: My Assignments'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('CF4687B9-7C52-464F-99DB-0B681AF7BE8B', N'Tasks: My Assignments', N'The caller''s own assignment rows, never another assignee''s. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Assignments for Tasks Assignee.', N'(((AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: My Assignments',
        [Description] = N'The caller''s own assignment rows, never another assignee''s. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Assignments for Tasks Assignee.',
        [FilterText] = N'(((AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))'
    WHERE [ID] = 'CF4687B9-7C52-464F-99DB-0B681AF7BE8B' OR LOWER([Name]) = LOWER(N'Tasks: My Assignments');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'A2A81DC8-8D52-499A-AD24-F666E2464F30' OR LOWER([Name]) = LOWER(N'Tasks: Rows Of Tasks Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('A2A81DC8-8D52-499A-AD24-F666E2464F30', N'Tasks: Rows Of Tasks Assigned To Me', N'Links of a task assigned to the caller. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Links for Tasks Assignee.', N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Rows Of Tasks Assigned To Me',
        [Description] = N'Links of a task assigned to the caller. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Links for Tasks Assignee.',
        [FilterText] = N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))'
    WHERE [ID] = 'A2A81DC8-8D52-499A-AD24-F666E2464F30' OR LOWER([Name]) = LOWER(N'Tasks: Rows Of Tasks Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '3C9324D0-0990-40D6-9CE7-DF37AF44C9C2' OR LOWER([Name]) = LOWER(N'Tasks: Comments On Tasks Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('3C9324D0-0990-40D6-9CE7-DF37AF44C9C2', N'Tasks: Comments On Tasks Assigned To Me', N'Comments of a task assigned to the caller, except those written by another assignee whose identity is hidden (HideAssigneeIdentity). The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Comments (read) for Tasks Assignee.', N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskComments] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Comments On Tasks Assigned To Me',
        [Description] = N'Comments of a task assigned to the caller, except those written by another assignee whose identity is hidden (HideAssigneeIdentity). The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Comments (read) for Tasks Assignee.',
        [FilterText] = N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskComments] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))'
    WHERE [ID] = '3C9324D0-0990-40D6-9CE7-DF37AF44C9C2' OR LOWER([Name]) = LOWER(N'Tasks: Comments On Tasks Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '3FB5BF3E-9F7F-4912-9BCE-F843A80B839F' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Comments'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('3FB5BF3E-9F7F-4912-9BCE-F843A80B839F', N'Tasks: Organization Visible Comments', N'Comments of a task of the caller''s organizations, except those written by an assignee whose identity is hidden, unless the caller wrote them. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Comments (read) for Tasks Organization Viewer.', N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskComments] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Organization Visible Comments',
        [Description] = N'Comments of a task of the caller''s organizations, except those written by an assignee whose identity is hidden, unless the caller wrote them. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Comments (read) for Tasks Organization Viewer.',
        [FilterText] = N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskComments] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))'
    WHERE [ID] = '3FB5BF3E-9F7F-4912-9BCE-F843A80B839F' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Comments');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '25E4A5A7-6BC0-41F0-8D81-81108A120869' OR LOWER([Name]) = LOWER(N'Tasks: Activities On Tasks Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('25E4A5A7-6BC0-41F0-8D81-81108A120869', N'Tasks: Activities On Tasks Assigned To Me', N'Activities of a task assigned to the caller, except those written by another assignee whose identity is hidden (HideAssigneeIdentity). The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Activities (read) for Tasks Assignee.', N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskActivities] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Activities On Tasks Assigned To Me',
        [Description] = N'Activities of a task assigned to the caller, except those written by another assignee whose identity is hidden (HideAssigneeIdentity). The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Activities (read) for Tasks Assignee.',
        [FilterText] = N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskActivities] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))'
    WHERE [ID] = '25E4A5A7-6BC0-41F0-8D81-81108A120869' OR LOWER([Name]) = LOWER(N'Tasks: Activities On Tasks Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '74978B37-B786-4279-9602-290B556DC0EC' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Activities'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('74978B37-B786-4279-9602-290B556DC0EC', N'Tasks: Organization Visible Activities', N'Activities of a task of the caller''s organizations, except those written by an assignee whose identity is hidden, unless the caller wrote them. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Activities (read) for Tasks Organization Viewer.', N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskActivities] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Organization Visible Activities',
        [Description] = N'Activities of a task of the caller''s organizations, except those written by an assignee whose identity is hidden, unless the caller wrote them. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Activities (read) for Tasks Organization Viewer.',
        [FilterText] = N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskActivities] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.PersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER))) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.PersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.PersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.PersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0))'
    WHERE [ID] = '74978B37-B786-4279-9602-290B556DC0EC' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Activities');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'A81E1758-C67A-4FC3-A8EE-53134FA7F8EF' OR LOWER([Name]) = LOWER(N'Tasks: Check Ins On Tasks Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('A81E1758-C67A-4FC3-A8EE-53134FA7F8EF', N'Tasks: Check Ins On Tasks Assigned To Me', N'Check Ins of a task assigned to the caller, except those written by another assignee whose identity is hidden (HideAssigneeIdentity). The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Check Ins (read) for Tasks Assignee.', N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskCheckIns] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.AuthorPersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) OR (SELECT COUNT(*) FROM [__mj].[vwUsers] hbu WHERE hbu.ID = hx.AuthorUserID AND hbu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hbu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hbp WHERE hbp.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hbp.LinkedUserID = hx.AuthorUserID) > 0)) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.AuthorPersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR hx.AuthorUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.AuthorPersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0 AND (hx.AuthorUserID IS NULL OR hx.AuthorUserID <> TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Check Ins On Tasks Assigned To Me',
        [Description] = N'Check Ins of a task assigned to the caller, except those written by another assignee whose identity is hidden (HideAssigneeIdentity). The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Check Ins (read) for Tasks Assignee.',
        [FilterText] = N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskCheckIns] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.AuthorPersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) OR (SELECT COUNT(*) FROM [__mj].[vwUsers] hbu WHERE hbu.ID = hx.AuthorUserID AND hbu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hbu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hbp WHERE hbp.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hbp.LinkedUserID = hx.AuthorUserID) > 0)) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.AuthorPersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR hx.AuthorUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.AuthorPersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0 AND (hx.AuthorUserID IS NULL OR hx.AuthorUserID <> TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))'
    WHERE [ID] = 'A81E1758-C67A-4FC3-A8EE-53134FA7F8EF' OR LOWER([Name]) = LOWER(N'Tasks: Check Ins On Tasks Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '157F7D07-960D-4C0B-8449-FF38AB02F1BD' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Check Ins'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('157F7D07-960D-4C0B-8449-FF38AB02F1BD', N'Tasks: Organization Visible Check Ins', N'Check Ins of a task of the caller''s organizations, except those written by an assignee whose identity is hidden, unless the caller wrote them. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Check Ins (read) for Tasks Organization Viewer.', N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskCheckIns] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.AuthorPersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) OR (SELECT COUNT(*) FROM [__mj].[vwUsers] hbu WHERE hbu.ID = hx.AuthorUserID AND hbu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hbu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hbp WHERE hbp.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hbp.LinkedUserID = hx.AuthorUserID) > 0)) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.AuthorPersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR hx.AuthorUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.AuthorPersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0 AND (hx.AuthorUserID IS NULL OR hx.AuthorUserID <> TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Organization Visible Check Ins',
        [Description] = N'Check Ins of a task of the caller''s organizations, except those written by an assignee whose identity is hidden, unless the caller wrote them. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). A hidden assignee is one of the task''s assignments with HideAssigneeIdentity, whether its assignee is a person (People or a subtype) or a user (MJ: Users); a row is theirs when its author is that person, a person bound to that user, or (check-ins) that user or a user bound to that person. The exclusion is NULL-safe: it is an ID NOT IN over the primary key, which is never NULL (the filter cannot name the outer row, because MJ applies it to the bare view and, on writes, to a synthetic row), and every test of the caller inside it is a (SELECT COUNT(*) ...) = 0 comparison. The text uses no UNION, which the MJ row-filter screen refuses: a person match is an OR of two IN subqueries. An existence test compares a COUNT(*). Parenthesised so it ANDs onto any other filter. Attached to Task Check Ins (read) for Tasks Organization Viewer.',
        [FilterText] = N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND ID NOT IN (SELECT hx.ID FROM [__mj_BizAppsTasks].[vwTaskCheckIns] hx INNER JOIN [__mj_BizAppsTasks].[vwTaskAssignments] ha ON ha.TaskID = hx.TaskID WHERE ha.HideAssigneeIdentity = 1 AND ((ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (hx.AuthorPersonID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) OR (SELECT COUNT(*) FROM [__mj].[vwUsers] hbu WHERE hbu.ID = hx.AuthorUserID AND hbu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hbu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hbp WHERE hbp.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hbp.LinkedUserID = hx.AuthorUserID) > 0)) OR (ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND ((SELECT COUNT(*) FROM [__mj].[vwUsers] hu WHERE hu.ID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER) AND hu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(hu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) > 0 OR (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] hp WHERE hp.ID = hx.AuthorPersonID AND hp.LinkedUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)) > 0 OR hx.AuthorUserID = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)))) AND (SELECT COUNT(*) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) = hx.AuthorPersonID) = 0 AND (SELECT COUNT(*) FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.ID = hx.AuthorPersonID AND mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)) = 0 AND (hx.AuthorUserID IS NULL OR hx.AuthorUserID <> TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))'
    WHERE [ID] = '157F7D07-960D-4C0B-8449-FF38AB02F1BD' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Check Ins');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '39301699-CF3D-4C8B-BA16-AA2684DD493D' OR LOWER([Name]) = LOWER(N'Tasks: My Writes On Tasks Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('39301699-CF3D-4C8B-BA16-AA2684DD493D', N'Tasks: My Writes On Tasks Assigned To Me', N'A comment or check-in the caller writes as themselves on a task assigned to them. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Comments (create) for Tasks Assignee.', N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND (PersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR PersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: My Writes On Tasks Assigned To Me',
        [Description] = N'A comment or check-in the caller writes as themselves on a task assigned to them. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Comments (create) for Tasks Assignee.',
        [FilterText] = N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND (PersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR PersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))'
    WHERE [ID] = '39301699-CF3D-4C8B-BA16-AA2684DD493D' OR LOWER([Name]) = LOWER(N'Tasks: My Writes On Tasks Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '06DF7E41-0F1B-4E37-92E5-549B9038E77C' OR LOWER([Name]) = LOWER(N'Tasks: My Check Ins On Tasks Assigned To Me'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('06DF7E41-0F1B-4E37-92E5-549B9038E77C', N'Tasks: My Check Ins On Tasks Assigned To Me', N'A check-in the caller writes as themselves on a task assigned to them. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Check Ins (create) for Tasks Assignee.', N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND (AuthorPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR AuthorPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: My Check Ins On Tasks Assigned To Me',
        [Description] = N'A check-in the caller writes as themselves on a task assigned to them. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Check Ins (create) for Tasks Assignee.',
        [FilterText] = N'(TaskID IN (SELECT ma.TaskID FROM [__mj_BizAppsTasks].[vwTaskAssignments] ma WHERE ((ma.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (ma.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(ma.AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) AND (AuthorPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR AuthorPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))'
    WHERE [ID] = '06DF7E41-0F1B-4E37-92E5-549B9038E77C' OR LOWER([Name]) = LOWER(N'Tasks: My Check Ins On Tasks Assigned To Me');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'C7012239-1AF6-4BA2-8508-F15439E516F6' OR LOWER([Name]) = LOWER(N'Tasks: Organization Tasks'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('C7012239-1AF6-4BA2-8508-F15439E516F6', N'Tasks: Organization Tasks', N'Tasks of the caller''s organizations (Task.OrganizationID). The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. Attached to Tasks for the Tasks Organization roles.', N'(OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Organization Tasks',
        [Description] = N'Tasks of the caller''s organizations (Task.OrganizationID). The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. Attached to Tasks for the Tasks Organization roles.',
        [FilterText] = N'(OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))'
    WHERE [ID] = 'C7012239-1AF6-4BA2-8508-F15439E516F6' OR LOWER([Name]) = LOWER(N'Tasks: Organization Tasks');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = 'EB41F4AD-4579-481C-957A-0DDC4A58ABC0' OR LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('EB41F4AD-4579-481C-957A-0DDC4A58ABC0', N'Tasks: Organization Task Rows', N'Rows of a task of the caller''s organizations (TaskID). The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. Attached to Task Assignments, Comments, Activities, Links and Check Ins for Tasks Organization Manager, and Task Links for Tasks Organization Viewer.', N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Organization Task Rows',
        [Description] = N'Rows of a task of the caller''s organizations (TaskID). The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. Attached to Task Assignments, Comments, Activities, Links and Check Ins for Tasks Organization Manager, and Task Links for Tasks Organization Viewer.',
        [FilterText] = N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))))'
    WHERE [ID] = 'EB41F4AD-4579-481C-957A-0DDC4A58ABC0' OR LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows');
END;
GO

IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [ID] = '732E7EC5-FC17-4CB8-8F15-460F7036256E' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Assignments'))
BEGIN
    INSERT INTO [${mjSchema}].[RowLevelSecurityFilter] ([ID], [Name], [Description], [FilterText])
    VALUES ('732E7EC5-FC17-4CB8-8F15-460F7036256E', N'Tasks: Organization Visible Assignments', N'Assignments of a task of the caller''s organizations whose identity is not hidden, and the caller''s own. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Assignments for Tasks Organization Viewer.', N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND (HideAssigneeIdentity = 0 OR ((AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RowLevelSecurityFilter]
    SET [Name] = N'Tasks: Organization Visible Assignments',
        [Description] = N'Assignments of a task of the caller''s organizations whose identity is not hidden, and the caller''s own. The caller''s organizations are the BizApps Common organizations their person has an Active, unended Member, Employee, Board Member or Volunteer relationship to. The caller''s person is the user''s own People link (LinkedEntityID/LinkedEntityRecordID to People or a subtype) or the person whose deprecated LinkedUserID names the user. An assignment is the caller''s when its assignee is that person (People or a subtype) or the user (MJ: Users). Parenthesised so it ANDs onto any other filter. Attached to Task Assignments for Tasks Organization Viewer.',
        [FilterText] = N'(TaskID IN (SELECT ot.ID FROM [__mj_BizAppsTasks].[vwTasks] ot WHERE ot.OrganizationID IN (SELECT r.ToOrganizationID FROM [__mj_BizAppsCommon].[vwRelationships] r WHERE r.ToOrganizationID IS NOT NULL AND r.Status = N''Active'' AND (r.EndDate IS NULL OR r.EndDate >= CAST(GETUTCDATE() AS DATE)) AND r.RelationshipType IN (N''Member'', N''Employee'', N''Board Member'', N''Volunteer'') AND (r.FromPersonID IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR r.FromPersonID IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER))))) AND (HideAssigneeIdentity = 0 OR ((AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People'')) AND (TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT TRY_CAST(mu.LinkedEntityRecordID AS UNIQUEIDENTIFIER) FROM [__mj].[vwUsers] mu WHERE mu.ID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER) AND mu.LinkedEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N''MJ_BizApps_Common: People'' OR pe0.ParentID IN (SELECT pe1.ID FROM [__mj].[vwEntities] pe1 WHERE pe1.Name = N''MJ_BizApps_Common: People''))) OR TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) IN (SELECT mp.ID FROM [__mj_BizAppsCommon].[vwPeople] mp WHERE mp.LinkedUserID = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))) OR (AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N''MJ: Users'') AND TRY_CAST(AssigneeRecordID AS UNIQUEIDENTIFIER) = TRY_CAST(''{{UserID}}'' AS UNIQUEIDENTIFIER)))))'
    WHERE [ID] = '732E7EC5-FC17-4CB8-8F15-460F7036256E' OR LOWER([Name]) = LOWER(N'Tasks: Organization Visible Assignments');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entity Permissions (metadata/entities/.scoped-role-permissions.json)
-- -----------------------------------------------------------------------------
IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '71BEB3E6-661C-4DF5-936C-A6DC67F2A158' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 1,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Assigned To Me')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Assigned To Me')),
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '71BEB3E6-661C-4DF5-936C-A6DC67F2A158' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('71BEB3E6-661C-4DF5-936C-A6DC67F2A158', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 0, 1, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Assigned To Me')), NULL, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Assigned To Me')), NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '84EE85CA-E511-48D8-8612-10CB7F38D30F' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 1,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')),
            [DeleteRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks'))
        WHERE [ID] = '84EE85CA-E511-48D8-8612-10CB7F38D30F' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('84EE85CA-E511-48D8-8612-10CB7F38D30F', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 1, 1, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')));
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '712DE6B3-4E08-4F67-ACB9-D0F3DEB2151E' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '712DE6B3-4E08-4F67-ACB9-D0F3DEB2151E' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('712DE6B3-4E08-4F67-ACB9-D0F3DEB2151E', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Tasks')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Tasks')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '5F1A98AC-0AD4-416F-A7BE-188E06D79B69' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 1,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Assignments')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Assignments')),
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '5F1A98AC-0AD4-416F-A7BE-188E06D79B69' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('5F1A98AC-0AD4-416F-A7BE-188E06D79B69', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 0, 1, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Assignments')), NULL, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Assignments')), NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'F80F5EBE-1794-40D0-BBBF-005D25B3C79B' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 1,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [DeleteRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows'))
        WHERE [ID] = 'F80F5EBE-1794-40D0-BBBF-005D25B3C79B' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('F80F5EBE-1794-40D0-BBBF-005D25B3C79B', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 1, 1, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')));
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'EE521D86-BC8D-4822-BCB1-9E8F90B27C2A' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Assignments')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'EE521D86-BC8D-4822-BCB1-9E8F90B27C2A' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('EE521D86-BC8D-4822-BCB1-9E8F90B27C2A', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Assignments')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Assignments')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'C9ABF061-82D3-42E6-9D5E-11D34564FBAA' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Rows Of Tasks Assigned To Me')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'C9ABF061-82D3-42E6-9D5E-11D34564FBAA' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('C9ABF061-82D3-42E6-9D5E-11D34564FBAA', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Rows Of Tasks Assigned To Me')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '14F6A85F-8550-48E6-A36C-464FCE13A408' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 1,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [DeleteRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows'))
        WHERE [ID] = '14F6A85F-8550-48E6-A36C-464FCE13A408' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('14F6A85F-8550-48E6-A36C-464FCE13A408', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 1, 1, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')));
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '3C93FBB2-289E-496F-9726-AFF933799F92' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '3C93FBB2-289E-496F-9726-AFF933799F92' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('3C93FBB2-289E-496F-9726-AFF933799F92', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Links')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '9F66901E-FC66-4571-93EA-1132D4668750' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Comments On Tasks Assigned To Me')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Writes On Tasks Assigned To Me')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Writes On Tasks Assigned To Me')),
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '9F66901E-FC66-4571-93EA-1132D4668750' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('9F66901E-FC66-4571-93EA-1132D4668750', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 1, 1, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Comments On Tasks Assigned To Me')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Writes On Tasks Assigned To Me')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Writes On Tasks Assigned To Me')), NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'A768FE5D-5113-45C9-8C9A-BE14BB536D64' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 1,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [DeleteRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows'))
        WHERE [ID] = 'A768FE5D-5113-45C9-8C9A-BE14BB536D64' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('A768FE5D-5113-45C9-8C9A-BE14BB536D64', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 1, 1, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')));
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '180152CF-8D7A-4631-A8E8-40A9E5A34274' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Comments')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '180152CF-8D7A-4631-A8E8-40A9E5A34274' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('180152CF-8D7A-4631-A8E8-40A9E5A34274', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Comments')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Comments')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'AAEE4FC2-B1D1-4475-AF14-D48B4424C10A' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Activities On Tasks Assigned To Me')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Rows Of Tasks Assigned To Me')),
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'AAEE4FC2-B1D1-4475-AF14-D48B4424C10A' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('AAEE4FC2-B1D1-4475-AF14-D48B4424C10A', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 1, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Activities On Tasks Assigned To Me')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Rows Of Tasks Assigned To Me')), NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'DC92A889-15EC-46B2-BCEC-236D3E74F1E5' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 1,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [DeleteRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows'))
        WHERE [ID] = 'DC92A889-15EC-46B2-BCEC-236D3E74F1E5' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('DC92A889-15EC-46B2-BCEC-236D3E74F1E5', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 1, 1, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')));
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '64360FF1-85C5-45C1-865F-6437DDCD2EAA' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Activities')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '64360FF1-85C5-45C1-865F-6437DDCD2EAA' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('64360FF1-85C5-45C1-865F-6437DDCD2EAA', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Activities')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Activities')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '11252B0A-4D72-4A71-ADEF-096FD625FD0B' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Check Ins On Tasks Assigned To Me')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Check Ins On Tasks Assigned To Me')),
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '11252B0A-4D72-4A71-ADEF-096FD625FD0B' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('11252B0A-4D72-4A71-ADEF-096FD625FD0B', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 1, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Check Ins On Tasks Assigned To Me')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: My Check Ins On Tasks Assigned To Me')), NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '08DCA501-3B62-4E76-BCCF-4590BADCEF11' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 1,
            [CanUpdate] = 1,
            [CanDelete] = 1,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [CreateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [UpdateRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')),
            [DeleteRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows'))
        WHERE [ID] = '08DCA501-3B62-4E76-BCCF-4590BADCEF11' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('08DCA501-3B62-4E76-BCCF-4590BADCEF11', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 1, 1, 1, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Task Rows')));
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '4FD0A4FE-81C1-4095-8461-195B50A7153A' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Check Ins')),
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '4FD0A4FE-81C1-4095-8461-195B50A7153A' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('4FD0A4FE-81C1-4095-8461-195B50A7153A', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Check Ins')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE LOWER([Name]) = LOWER(N'Tasks: Organization Visible Check Ins')), NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '456482EF-12AB-4FE2-A094-E623FFFC42BE' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '456482EF-12AB-4FE2-A094-E623FFFC42BE' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('456482EF-12AB-4FE2-A094-E623FFFC42BE', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'CC510354-3C00-47B0-AC0A-0EF3679CDBE4' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'CC510354-3C00-47B0-AC0A-0EF3679CDBE4' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('CC510354-3C00-47B0-AC0A-0EF3679CDBE4', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'E8EB973B-6A41-47BD-9645-8DFD078C2D76' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'E8EB973B-6A41-47BD-9645-8DFD078C2D76' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('E8EB973B-6A41-47BD-9645-8DFD078C2D76', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Types')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '900BB8DF-13AE-431A-95D0-622AFFD0E2B6' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '900BB8DF-13AE-431A-95D0-622AFFD0E2B6' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('900BB8DF-13AE-431A-95D0-622AFFD0E2B6', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '63533185-3249-4039-B1FA-F6E36CC0EFB6' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '63533185-3249-4039-B1FA-F6E36CC0EFB6' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('63533185-3249-4039-B1FA-F6E36CC0EFB6', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '3FFDF28C-EDBA-4362-A679-B089198E7F0C' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '3FFDF28C-EDBA-4362-A679-B089198E7F0C' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('3FFDF28C-EDBA-4362-A679-B089198E7F0C', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Roles')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'EB0D34B8-2717-41ED-A647-EE29A684B002' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'EB0D34B8-2717-41ED-A647-EE29A684B002' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('EB0D34B8-2717-41ED-A647-EE29A684B002', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Assignee')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'BD9186D8-5441-4E14-80F5-FF136E7EF3CF' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = 'BD9186D8-5441-4E14-80F5-FF136E7EF3CF' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('BD9186D8-5441-4E14-80F5-FF136E7EF3CF', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Manager')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '5FCF7D1C-7A34-4B13-A2C8-48B471B065CE' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer'))))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [Type] = N'Allow',
            [CanRead] = 1,
            [CanCreate] = 0,
            [CanUpdate] = 0,
            [CanDelete] = 0,
            [ReadRLSFilterID] = NULL,
            [CreateRLSFilterID] = NULL,
            [UpdateRLSFilterID] = NULL,
            [DeleteRLSFilterID] = NULL
        WHERE [ID] = '5FCF7D1C-7A34-4B13-A2C8-48B471B065CE' OR ([EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [ReadRLSFilterID], [CreateRLSFilterID], [UpdateRLSFilterID], [DeleteRLSFilterID])
        VALUES ('5FCF7D1C-7A34-4B13-A2C8-48B471B065CE', (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Task Type Status')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'Tasks Organization Viewer')), N'Allow', 1, 0, 0, 0, NULL, NULL, NULL, NULL);
    END
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Entity Permissions — System role on Meetings entities (metadata/entities/.ui-role-permissions.json — 9 record(s))
-- -----------------------------------------------------------------------------
IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meetings')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meetings')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meetings')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meetings')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series Attendees')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series Attendees')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series Attendees')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Series Attendees')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Attendees')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Attendees')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Attendees')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Attendees')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Agenda Items')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Agenda Items')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Agenda Items')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Agenda Items')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Notes')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Notes')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Notes')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Notes')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Links')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Links')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Links')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Transcripts')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Transcripts')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Transcripts')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Transcripts')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

IF (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Decisions')) IS NOT NULL AND (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')) IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Decisions')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')))
    BEGIN
        UPDATE [${mjSchema}].[EntityPermission]
        SET [CanRead] = 1, [CanCreate] = 1, [CanUpdate] = 1, [CanDelete] = 1
        WHERE [EntityID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Decisions')) AND [RoleID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System'));
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete])
        VALUES (NEWID(), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE LOWER([Name]) = LOWER(N'MJ_BizApps_Tasks: Meeting Decisions')), (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE LOWER([Name]) = LOWER(N'System')), 1, 1, 1, 1);
    END
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Remote Operations (metadata/remote-operations/.tasks-remote-operations.json — BizAppsTasks.GetTaskAssignees)
-- -----------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'AF1C5AFB-6D60-44F6-99F6-2C6ABF782D7F' OR LOWER([OperationKey]) = LOWER(N'BizAppsTasks.GetTaskAssignees'))
BEGIN
    INSERT INTO [${mjSchema}].[RemoteOperation] ([ID], [Name], [OperationKey], [CategoryID], [Description], [InputTypeName], [InputTypeDefinition], [InputTypeIsArray], [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray], [ExecutionMode], [RequiresSystemUser], [GenerationType], [CodeApprovalStatus], [Status])
    VALUES ('AF1C5AFB-6D60-44F6-99F6-2C6ABF782D7F', N'Get Task Assignees', N'BizAppsTasks.GetTaskAssignees', (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')), N'Returns a task''s assignees as the caller may see them. The caller must be able to read the task (their own row filters decide). An assignment whose HideAssigneeIdentity is set shows its AssigneeLabel (else the role and position, for example Reviewer 2) to anyone but the assignee themselves and the staff of the task''s organization (Tasks Organization Manager, or a role with unfiltered read on Task Assignments); every other assignment shows the assignee''s name.', N'GetTaskAssigneesInput', N'/**
 * Input for `BizAppsTasks.GetTaskAssignees`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface GetTaskAssigneesInput {
    /** The task. The caller must be able to read it. */
    TaskID: string;
}
', 0, N'GetTaskAssigneesOutput', N'/**
 * Output for `BizAppsTasks.GetTaskAssignees`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TaskAssigneeView {
    /** The assignment. */
    AssignmentID: string;
    /** The assignment''s task role name (for example Reviewer), or null. */
    RoleName: string | null;
    Status: string;
    /** What to show for the assignee: the person''s name, or the label when the caller may not know who it is. */
    DisplayName: string;
    /** True when DisplayName is a label standing in for a hidden assignee. */
    IsIdentityHidden: boolean;
    /** True when this is the caller''s own assignment. */
    IsCaller: boolean;
    /** The assignee''s entity and record; null when the identity is hidden from the caller. */
    AssigneeEntityID: string | null;
    AssigneeRecordID: string | null;
}

export interface GetTaskAssigneesOutput {
    TaskID: string;
    Assignees: TaskAssigneeView[];
}
', 0, N'Sync', 0, N'Manual', N'Approved', N'Active');
END
ELSE
BEGIN
    UPDATE [${mjSchema}].[RemoteOperation]
    SET [Name] = N'Get Task Assignees',
        [CategoryID] = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE LOWER([Name]) = LOWER(N'Tasks and Playbooks')),
        [Description] = N'Returns a task''s assignees as the caller may see them. The caller must be able to read the task (their own row filters decide). An assignment whose HideAssigneeIdentity is set shows its AssigneeLabel (else the role and position, for example Reviewer 2) to anyone but the assignee themselves and the staff of the task''s organization (Tasks Organization Manager, or a role with unfiltered read on Task Assignments); every other assignment shows the assignee''s name.',
        [InputTypeName] = N'GetTaskAssigneesInput',
        [InputTypeDefinition] = N'/**
 * Input for `BizAppsTasks.GetTaskAssignees`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface GetTaskAssigneesInput {
    /** The task. The caller must be able to read it. */
    TaskID: string;
}
',
        [InputTypeIsArray] = 0,
        [OutputTypeName] = N'GetTaskAssigneesOutput',
        [OutputTypeDefinition] = N'/**
 * Output for `BizAppsTasks.GetTaskAssignees`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TaskAssigneeView {
    /** The assignment. */
    AssignmentID: string;
    /** The assignment''s task role name (for example Reviewer), or null. */
    RoleName: string | null;
    Status: string;
    /** What to show for the assignee: the person''s name, or the label when the caller may not know who it is. */
    DisplayName: string;
    /** True when DisplayName is a label standing in for a hidden assignee. */
    IsIdentityHidden: boolean;
    /** True when this is the caller''s own assignment. */
    IsCaller: boolean;
    /** The assignee''s entity and record; null when the identity is hidden from the caller. */
    AssigneeEntityID: string | null;
    AssigneeRecordID: string | null;
}

export interface GetTaskAssigneesOutput {
    TaskID: string;
    Assignees: TaskAssigneeView[];
}
',
        [OutputTypeIsArray] = 0,
        [ExecutionMode] = N'Sync',
        [RequiresSystemUser] = 0,
        [GenerationType] = N'Manual',
        [CodeApprovalStatus] = N'Approved',
        [Status] = N'Active'
    WHERE [ID] = 'AF1C5AFB-6D60-44F6-99F6-2C6ABF782D7F' OR LOWER([OperationKey]) = LOWER(N'BizAppsTasks.GetTaskAssignees');
END;
GO

-- -----------------------------------------------------------------------------
-- MJ: Row Level Security Filters — PostgreSQL PlatformVariants (PR #301, 14 rows)
-- -----------------------------------------------------------------------------
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"ID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '488B3401-E108-488A-A01C-8D1159CA2903';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(((\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = 'CF4687B9-7C52-464F-99DB-0B681AF7BE8B';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = 'A2A81DC8-8D52-499A-AD24-F666E2464F30';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) AND \"ID\" NOT IN (SELECT hx.\"ID\" FROM \"__mj_bizappstasks\".\"vwTaskComments\" hx INNER JOIN \"__mj_bizappstasks\".\"vwTaskAssignments\" ha ON ha.\"TaskID\" = hx.\"TaskID\" WHERE ha.\"HideAssigneeIdentity\" = TRUE AND ((ha.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (hx.\"PersonID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END))) OR (ha.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND ((SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hu WHERE hu.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hp WHERE hp.\"ID\" = hx.\"PersonID\" AND hp.\"LinkedUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0))) AND (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") = 0 AND (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"ID\" = hx.\"PersonID\" AND mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)) = 0))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '3C9324D0-0990-40D6-9CE7-DF37AF44C9C2';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ot.\"ID\" FROM \"__mj_bizappstasks\".\"vwTasks\" ot WHERE ot.\"OrganizationID\" IN (SELECT r.\"ToOrganizationID\" FROM \"__mj_bizappscommon\".\"vwRelationships\" r WHERE r.\"ToOrganizationID\" IS NOT NULL AND r.\"Status\" = ''Active'' AND (r.\"EndDate\" IS NULL OR r.\"EndDate\" >= (NOW() AT TIME ZONE ''UTC'')::date) AND r.\"RelationshipType\" IN (''Member'', ''Employee'', ''Board Member'', ''Volunteer'') AND (r.\"FromPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR r.\"FromPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))) AND \"ID\" NOT IN (SELECT hx.\"ID\" FROM \"__mj_bizappstasks\".\"vwTaskComments\" hx INNER JOIN \"__mj_bizappstasks\".\"vwTaskAssignments\" ha ON ha.\"TaskID\" = hx.\"TaskID\" WHERE ha.\"HideAssigneeIdentity\" = TRUE AND ((ha.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (hx.\"PersonID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END))) OR (ha.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND ((SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hu WHERE hu.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hp WHERE hp.\"ID\" = hx.\"PersonID\" AND hp.\"LinkedUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0))) AND (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") = 0 AND (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"ID\" = hx.\"PersonID\" AND mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)) = 0))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '3FB5BF3E-9F7F-4912-9BCE-F843A80B839F';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) AND \"ID\" NOT IN (SELECT hx.\"ID\" FROM \"__mj_bizappstasks\".\"vwTaskActivities\" hx INNER JOIN \"__mj_bizappstasks\".\"vwTaskAssignments\" ha ON ha.\"TaskID\" = hx.\"TaskID\" WHERE ha.\"HideAssigneeIdentity\" = TRUE AND ((ha.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (hx.\"PersonID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END))) OR (ha.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND ((SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hu WHERE hu.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hp WHERE hp.\"ID\" = hx.\"PersonID\" AND hp.\"LinkedUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0))) AND (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") = 0 AND (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"ID\" = hx.\"PersonID\" AND mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)) = 0))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '25E4A5A7-6BC0-41F0-8D81-81108A120869';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ot.\"ID\" FROM \"__mj_bizappstasks\".\"vwTasks\" ot WHERE ot.\"OrganizationID\" IN (SELECT r.\"ToOrganizationID\" FROM \"__mj_bizappscommon\".\"vwRelationships\" r WHERE r.\"ToOrganizationID\" IS NOT NULL AND r.\"Status\" = ''Active'' AND (r.\"EndDate\" IS NULL OR r.\"EndDate\" >= (NOW() AT TIME ZONE ''UTC'')::date) AND r.\"RelationshipType\" IN (''Member'', ''Employee'', ''Board Member'', ''Volunteer'') AND (r.\"FromPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR r.\"FromPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))) AND \"ID\" NOT IN (SELECT hx.\"ID\" FROM \"__mj_bizappstasks\".\"vwTaskActivities\" hx INNER JOIN \"__mj_bizappstasks\".\"vwTaskAssignments\" ha ON ha.\"TaskID\" = hx.\"TaskID\" WHERE ha.\"HideAssigneeIdentity\" = TRUE AND ((ha.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (hx.\"PersonID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END))) OR (ha.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND ((SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hu WHERE hu.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hp WHERE hp.\"ID\" = hx.\"PersonID\" AND hp.\"LinkedUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0))) AND (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"PersonID\") = 0 AND (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"ID\" = hx.\"PersonID\" AND mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)) = 0))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '74978B37-B786-4279-9602-290B556DC0EC';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) AND \"ID\" NOT IN (SELECT hx.\"ID\" FROM \"__mj_bizappstasks\".\"vwTaskCheckIns\" hx INNER JOIN \"__mj_bizappstasks\".\"vwTaskAssignments\" ha ON ha.\"TaskID\" = hx.\"TaskID\" WHERE ha.\"HideAssigneeIdentity\" = TRUE AND ((ha.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (hx.\"AuthorPersonID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) OR (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hbu WHERE hbu.\"ID\" = hx.\"AuthorUserID\" AND hbu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hbu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hbu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hbp WHERE hbp.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hbp.\"LinkedUserID\" = hx.\"AuthorUserID\") > 0)) OR (ha.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND ((SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hu WHERE hu.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"AuthorPersonID\") > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hp WHERE hp.\"ID\" = hx.\"AuthorPersonID\" AND hp.\"LinkedUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0 OR hx.\"AuthorUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)))) AND (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"AuthorPersonID\") = 0 AND (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"ID\" = hx.\"AuthorPersonID\" AND mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)) = 0 AND (hx.\"AuthorUserID\" IS NULL OR hx.\"AuthorUserID\" <> (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = 'A81E1758-C67A-4FC3-A8EE-53134FA7F8EF';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ot.\"ID\" FROM \"__mj_bizappstasks\".\"vwTasks\" ot WHERE ot.\"OrganizationID\" IN (SELECT r.\"ToOrganizationID\" FROM \"__mj_bizappscommon\".\"vwRelationships\" r WHERE r.\"ToOrganizationID\" IS NOT NULL AND r.\"Status\" = ''Active'' AND (r.\"EndDate\" IS NULL OR r.\"EndDate\" >= (NOW() AT TIME ZONE ''UTC'')::date) AND r.\"RelationshipType\" IN (''Member'', ''Employee'', ''Board Member'', ''Volunteer'') AND (r.\"FromPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR r.\"FromPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))) AND \"ID\" NOT IN (SELECT hx.\"ID\" FROM \"__mj_bizappstasks\".\"vwTaskCheckIns\" hx INNER JOIN \"__mj_bizappstasks\".\"vwTaskAssignments\" ha ON ha.\"TaskID\" = hx.\"TaskID\" WHERE ha.\"HideAssigneeIdentity\" = TRUE AND ((ha.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (hx.\"AuthorPersonID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) OR (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hbu WHERE hbu.\"ID\" = hx.\"AuthorUserID\" AND hbu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hbu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hbu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hbp WHERE hbp.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hbp.\"LinkedUserID\" = hx.\"AuthorUserID\") > 0)) OR (ha.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND ((SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" hu WHERE hu.\"ID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END) AND hu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (hu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (hu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"AuthorPersonID\") > 0 OR (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" hp WHERE hp.\"ID\" = hx.\"AuthorPersonID\" AND hp.\"LinkedUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)) > 0 OR hx.\"AuthorUserID\" = (CASE WHEN (ha.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ha.\"AssigneeRecordID\")::uuid ELSE NULL END)))) AND (SELECT COUNT(*) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) = hx.\"AuthorPersonID\") = 0 AND (SELECT COUNT(*) FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"ID\" = hx.\"AuthorPersonID\" AND mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)) = 0 AND (hx.\"AuthorUserID\" IS NULL OR hx.\"AuthorUserID\" <> (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '157F7D07-960D-4C0B-8449-FF38AB02F1BD';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) AND (\"PersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR \"PersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '39301699-CF3D-4C8B-BA16-AA2684DD493D';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ma.\"TaskID\" FROM \"__mj_bizappstasks\".\"vwTaskAssignments\" ma WHERE ((ma.\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (ma.\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (ma.\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (ma.\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) AND (\"AuthorPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR \"AuthorPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '06DF7E41-0F1B-4E37-92E5-549B9038E77C';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"OrganizationID\" IN (SELECT r.\"ToOrganizationID\" FROM \"__mj_bizappscommon\".\"vwRelationships\" r WHERE r.\"ToOrganizationID\" IS NOT NULL AND r.\"Status\" = ''Active'' AND (r.\"EndDate\" IS NULL OR r.\"EndDate\" >= (NOW() AT TIME ZONE ''UTC'')::date) AND r.\"RelationshipType\" IN (''Member'', ''Employee'', ''Board Member'', ''Volunteer'') AND (r.\"FromPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR r.\"FromPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = 'C7012239-1AF6-4BA2-8508-F15439E516F6';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ot.\"ID\" FROM \"__mj_bizappstasks\".\"vwTasks\" ot WHERE ot.\"OrganizationID\" IN (SELECT r.\"ToOrganizationID\" FROM \"__mj_bizappscommon\".\"vwRelationships\" r WHERE r.\"ToOrganizationID\" IS NOT NULL AND r.\"Status\" = ''Active'' AND (r.\"EndDate\" IS NULL OR r.\"EndDate\" >= (NOW() AT TIME ZONE ''UTC'')::date) AND r.\"RelationshipType\" IN (''Member'', ''Employee'', ''Board Member'', ''Volunteer'') AND (r.\"FromPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR r.\"FromPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = 'EB41F4AD-4579-481C-957A-0DDC4A58ABC0';
UPDATE [${mjSchema}].[RowLevelSecurityFilter]
SET [PlatformVariants] = N'{"FilterText":{"postgresql":"(\"TaskID\" IN (SELECT ot.\"ID\" FROM \"__mj_bizappstasks\".\"vwTasks\" ot WHERE ot.\"OrganizationID\" IN (SELECT r.\"ToOrganizationID\" FROM \"__mj_bizappscommon\".\"vwRelationships\" r WHERE r.\"ToOrganizationID\" IS NOT NULL AND r.\"Status\" = ''Active'' AND (r.\"EndDate\" IS NULL OR r.\"EndDate\" >= (NOW() AT TIME ZONE ''UTC'')::date) AND r.\"RelationshipType\" IN (''Member'', ''Employee'', ''Board Member'', ''Volunteer'') AND (r.\"FromPersonID\" IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR r.\"FromPersonID\" IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END))))) AND (\"HideAssigneeIdentity\" = FALSE OR ((\"AssigneeEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People'')) AND ((CASE WHEN (\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT (CASE WHEN (mu.\"LinkedEntityRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (mu.\"LinkedEntityRecordID\")::uuid ELSE NULL END) FROM \"__mj\".\"vwUsers\" mu WHERE mu.\"ID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END) AND mu.\"LinkedEntityID\" IN (SELECT pe0.\"ID\" FROM \"__mj\".\"vwEntities\" pe0 WHERE pe0.\"Name\" = ''MJ_BizApps_Common: People'' OR pe0.\"ParentID\" IN (SELECT pe1.\"ID\" FROM \"__mj\".\"vwEntities\" pe1 WHERE pe1.\"Name\" = ''MJ_BizApps_Common: People''))) OR (CASE WHEN (\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (\"AssigneeRecordID\")::uuid ELSE NULL END) IN (SELECT mp.\"ID\" FROM \"__mj_bizappscommon\".\"vwPeople\" mp WHERE mp.\"LinkedUserID\" = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))) OR (\"AssigneeEntityID\" IN (SELECT ue.\"ID\" FROM \"__mj\".\"vwEntities\" ue WHERE ue.\"Name\" = ''MJ: Users'') AND (CASE WHEN (\"AssigneeRecordID\")::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (\"AssigneeRecordID\")::uuid ELSE NULL END) = (CASE WHEN (''{{UserID}}'')::text ~* ''^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'' THEN (''{{UserID}}'')::uuid ELSE NULL END)))))"},"_meta":{"translatedBy":"manual","sourceDialect":"sqlserver","verified":true}}'
WHERE [ID] = '732E7EC5-FC17-4CB8-8F15-460F7036256E';
GO

-- -----------------------------------------------------------------------------
-- MJ: Query SQLs — PostgreSQL stored query variants (PR #301, 5 rows)
-- -----------------------------------------------------------------------------
DECLARE @pgDialectID UNIQUEIDENTIFIER;
SELECT @pgDialectID = [ID] FROM [${mjSchema}].[SQLDialect] WHERE [PlatformKey] = N'postgresql';
IF @pgDialectID IS NOT NULL
BEGIN
    -- Time Logged by Person and Period
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777701')
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[QuerySQL] WHERE [ID] = 'C4D487B5-3CE0-4457-B2C9-C789031496BC' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [SQLDialectID] = @pgDialectID))
        BEGIN
            UPDATE [${mjSchema}].[QuerySQL]
            SET [SQL] = N'-- Time Logged by Person and Period
-- Daily and total minutes (billable vs non-billable) per person across a date range.
SELECT
    te."PersonID",
    te."Person"                                                             AS "PersonName",
    te."WorkDate",
    COUNT(*)                                                                AS "EntryCount",
    SUM(te."Minutes")                                                       AS "TotalMinutes",
    SUM(CASE WHEN te."IsBillable" = TRUE  THEN te."Minutes" ELSE 0 END)     AS "BillableMinutes",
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
    te."Person" ASC;'
            WHERE [ID] = 'C4D487B5-3CE0-4457-B2C9-C789031496BC' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777701' AND [SQLDialectID] = @pgDialectID);
        END
        ELSE
        BEGIN
            INSERT INTO [${mjSchema}].[QuerySQL] ([ID], [QueryID], [SQLDialectID], [SQL])
            VALUES ('C4D487B5-3CE0-4457-B2C9-C789031496BC', 'A1B2C3D4-7777-4A77-8777-777777777701', @pgDialectID, N'-- Time Logged by Person and Period
-- Daily and total minutes (billable vs non-billable) per person across a date range.
SELECT
    te."PersonID",
    te."Person"                                                             AS "PersonName",
    te."WorkDate",
    COUNT(*)                                                                AS "EntryCount",
    SUM(te."Minutes")                                                       AS "TotalMinutes",
    SUM(CASE WHEN te."IsBillable" = TRUE  THEN te."Minutes" ELSE 0 END)     AS "BillableMinutes",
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
    te."Person" ASC;');
        END
    END
    -- Task Effort vs Estimate Rollup
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777702')
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[QuerySQL] WHERE [ID] = '2F064195-C23D-402B-939E-11726A058ED6' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [SQLDialectID] = @pgDialectID))
        BEGIN
            UPDATE [${mjSchema}].[QuerySQL]
            SET [SQL] = N'-- Task Effort vs Estimate Rollup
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
    r."Name" ASC;'
            WHERE [ID] = '2F064195-C23D-402B-939E-11726A058ED6' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777702' AND [SQLDialectID] = @pgDialectID);
        END
        ELSE
        BEGIN
            INSERT INTO [${mjSchema}].[QuerySQL] ([ID], [QueryID], [SQLDialectID], [SQL])
            VALUES ('2F064195-C23D-402B-939E-11726A058ED6', 'A1B2C3D4-7777-4A77-8777-777777777702', @pgDialectID, N'-- Task Effort vs Estimate Rollup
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
    r."Name" ASC;');
        END
    END
    -- Agent Effort and Cost by Task
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777703')
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[QuerySQL] WHERE [ID] = 'E9D48834-50BB-4D9E-A1D5-DD9AF2ABCE3A' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [SQLDialectID] = @pgDialectID))
        BEGIN
            UPDATE [${mjSchema}].[QuerySQL]
            SET [SQL] = N'-- Agent Effort and Cost by Task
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
            THEN CAST(EXTRACT(EPOCH FROM (r."CompletedAt" - r."StartedAt")) AS INTEGER)
            ELSE 0
        END                                                                     AS "DurationSeconds",
        COALESCE(r."TotalTokensUsedRollup", r."TotalTokensUsed", 0)             AS "TotalTokensUsed",
        COALESCE(r."TotalCostRollup", r."TotalCost", CAST(0 AS NUMERIC(19, 8))) AS "TotalCost"
    FROM __mj_bizappstasks."TaskAgentRun" tar
    INNER JOIN __mj_bizappstasks."vwTasks" t ON t."ID" = tar."TaskID"
    INNER JOIN __mj."vwAIAgentRuns" r ON r."ID" = tar."AIAgentRunID"
    WHERE NOT EXISTS (
        SELECT 1
        FROM __mj_bizappstasks."TaskAgentRun" tar2
        WHERE tar2."TaskID"       = tar."TaskID"
          AND tar2."AIAgentRunID" <> tar."AIAgentRunID"
          AND r."ParentRunIDPath" ILIKE ''%/'' || tar2."AIAgentRunID"::text || ''/%''
    )
    {% if StartDate %}
      AND CAST(r."StartedAt" AS DATE) >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND CAST(r."StartedAt" AS DATE) <= {{ EndDate | sqlDate }}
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
    d."TaskName" ASC;'
            WHERE [ID] = 'E9D48834-50BB-4D9E-A1D5-DD9AF2ABCE3A' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777703' AND [SQLDialectID] = @pgDialectID);
        END
        ELSE
        BEGIN
            INSERT INTO [${mjSchema}].[QuerySQL] ([ID], [QueryID], [SQLDialectID], [SQL])
            VALUES ('E9D48834-50BB-4D9E-A1D5-DD9AF2ABCE3A', 'A1B2C3D4-7777-4A77-8777-777777777703', @pgDialectID, N'-- Agent Effort and Cost by Task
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
            THEN CAST(EXTRACT(EPOCH FROM (r."CompletedAt" - r."StartedAt")) AS INTEGER)
            ELSE 0
        END                                                                     AS "DurationSeconds",
        COALESCE(r."TotalTokensUsedRollup", r."TotalTokensUsed", 0)             AS "TotalTokensUsed",
        COALESCE(r."TotalCostRollup", r."TotalCost", CAST(0 AS NUMERIC(19, 8))) AS "TotalCost"
    FROM __mj_bizappstasks."TaskAgentRun" tar
    INNER JOIN __mj_bizappstasks."vwTasks" t ON t."ID" = tar."TaskID"
    INNER JOIN __mj."vwAIAgentRuns" r ON r."ID" = tar."AIAgentRunID"
    WHERE NOT EXISTS (
        SELECT 1
        FROM __mj_bizappstasks."TaskAgentRun" tar2
        WHERE tar2."TaskID"       = tar."TaskID"
          AND tar2."AIAgentRunID" <> tar."AIAgentRunID"
          AND r."ParentRunIDPath" ILIKE ''%/'' || tar2."AIAgentRunID"::text || ''/%''
    )
    {% if StartDate %}
      AND CAST(r."StartedAt" AS DATE) >= {{ StartDate | sqlDate }}
    {% endif %}
    {% if EndDate %}
      AND CAST(r."StartedAt" AS DATE) <= {{ EndDate | sqlDate }}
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
    d."TaskName" ASC;');
        END
    END
    -- Timesheet Approval Status Summary
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777704')
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[QuerySQL] WHERE [ID] = '0B061606-37FF-48EF-9F9A-47066BF737C6' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [SQLDialectID] = @pgDialectID))
        BEGIN
            UPDATE [${mjSchema}].[QuerySQL]
            SET [SQL] = N'-- Timesheet Approval Status Summary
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
    ts."Person" ASC;'
            WHERE [ID] = '0B061606-37FF-48EF-9F9A-47066BF737C6' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777704' AND [SQLDialectID] = @pgDialectID);
        END
        ELSE
        BEGIN
            INSERT INTO [${mjSchema}].[QuerySQL] ([ID], [QueryID], [SQLDialectID], [SQL])
            VALUES ('0B061606-37FF-48EF-9F9A-47066BF737C6', 'A1B2C3D4-7777-4A77-8777-777777777704', @pgDialectID, N'-- Timesheet Approval Status Summary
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
    ts."Person" ASC;');
        END
    END
    -- Logged Time by Linked Record
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Query] WHERE [ID] = 'A1B2C3D4-7777-4A77-8777-777777777705')
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[QuerySQL] WHERE [ID] = 'D0E4A257-0B95-4F17-B001-4DE13D14F13B' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [SQLDialectID] = @pgDialectID))
        BEGIN
            UPDATE [${mjSchema}].[QuerySQL]
            SET [SQL] = N'-- Logged Time by Linked Record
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
    lt."RecordID" ASC;'
            WHERE [ID] = 'D0E4A257-0B95-4F17-B001-4DE13D14F13B' OR ([QueryID] = 'A1B2C3D4-7777-4A77-8777-777777777705' AND [SQLDialectID] = @pgDialectID);
        END
        ELSE
        BEGIN
            INSERT INTO [${mjSchema}].[QuerySQL] ([ID], [QueryID], [SQLDialectID], [SQL])
            VALUES ('D0E4A257-0B95-4F17-B001-4DE13D14F13B', 'A1B2C3D4-7777-4A77-8777-777777777705', @pgDialectID, N'-- Logged Time by Linked Record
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
    lt."RecordID" ASC;');
        END
    END
END
GO

-- -----------------------------------------------------------------------------
-- MJ: Components — Tasks & Meetings compiled dashboard widgets (16 rows)
-- -----------------------------------------------------------------------------
IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = 'E0FF0D55-F58E-415F-A478-E240C4E14C25')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'MyTasks',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'My tasks',
            [Description] = N'Search and filter personal and role assignments and unassigned tasks you created.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.MyTasksWidget',
            [Icon] = N'fa-solid fa-user-check',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"MyTasks","namespace":"Tasks/Widgets","version":"1.0.0","title":"My tasks","description":"Search and filter personal and role assignments and unassigned tasks you created.","type":"widget","driverClass":"BizAppsTasks.MyTasksWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = 'E0FF0D55-F58E-415F-A478-E240C4E14C25';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            'E0FF0D55-F58E-415F-A478-E240C4E14C25', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'MyTasks', N'Tasks/Widgets', N'1.0.0', N'My tasks', N'Search and filter personal and role assignments and unassigned tasks you created.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.MyTasksWidget', N'fa-solid fa-user-check',
            N'Tasks', N'home,dashboard', N'{"name":"MyTasks","namespace":"Tasks/Widgets","version":"1.0.0","title":"My tasks","description":"Search and filter personal and role assignments and unassigned tasks you created.","type":"widget","driverClass":"BizAppsTasks.MyTasksWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = 'FCA1D1F2-BF1D-4DE2-829A-466ED835C9BB')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'TaskList',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Task list',
            [Description] = N'Search visible tasks by status, priority and due date, optionally within a project.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.TaskListWidget',
            [Icon] = N'fa-solid fa-list-check',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"TaskList","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task list","description":"Search visible tasks by status, priority and due date, optionally within a project.","type":"widget","driverClass":"BizAppsTasks.TaskListWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = 'FCA1D1F2-BF1D-4DE2-829A-466ED835C9BB';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            'FCA1D1F2-BF1D-4DE2-829A-466ED835C9BB', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'TaskList', N'Tasks/Widgets', N'1.0.0', N'Task list', N'Search visible tasks by status, priority and due date, optionally within a project.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.TaskListWidget', N'fa-solid fa-list-check',
            N'Tasks', N'home,dashboard', N'{"name":"TaskList","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task list","description":"Search visible tasks by status, priority and due date, optionally within a project.","type":"widget","driverClass":"BizAppsTasks.TaskListWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '54935724-2FC0-4910-A26A-6713DE682D8B')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'TaskKanban',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Task board',
            [Description] = N'Move task cards between statuses and group work by priority, organization or assignee.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.TaskKanbanWidget',
            [Icon] = N'fa-solid fa-table-columns',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"TaskKanban","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task board","description":"Move task cards between statuses and group work by priority, organization or assignee.","type":"widget","driverClass":"BizAppsTasks.TaskKanbanWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = '54935724-2FC0-4910-A26A-6713DE682D8B';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '54935724-2FC0-4910-A26A-6713DE682D8B', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'TaskKanban', N'Tasks/Widgets', N'1.0.0', N'Task board', N'Move task cards between statuses and group work by priority, organization or assignee.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.TaskKanbanWidget', N'fa-solid fa-table-columns',
            N'Tasks', N'home,dashboard', N'{"name":"TaskKanban","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task board","description":"Move task cards between statuses and group work by priority, organization or assignee.","type":"widget","driverClass":"BizAppsTasks.TaskKanbanWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = 'C7F7D745-FAFC-45EC-B7FB-B9A951BB8DF4')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'TaskGantt',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Task timeline',
            [Description] = N'Explore task schedules, progress and dependencies on a zoomable timeline.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.TaskGanttWidget',
            [Icon] = N'fa-solid fa-chart-gantt',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"TaskGantt","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task timeline","description":"Explore task schedules, progress and dependencies on a zoomable timeline.","type":"widget","driverClass":"BizAppsTasks.TaskGanttWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = 'C7F7D745-FAFC-45EC-B7FB-B9A951BB8DF4';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            'C7F7D745-FAFC-45EC-B7FB-B9A951BB8DF4', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'TaskGantt', N'Tasks/Widgets', N'1.0.0', N'Task timeline', N'Explore task schedules, progress and dependencies on a zoomable timeline.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.TaskGanttWidget', N'fa-solid fa-chart-gantt',
            N'Tasks', N'home,dashboard', N'{"name":"TaskGantt","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task timeline","description":"Explore task schedules, progress and dependencies on a zoomable timeline.","type":"widget","driverClass":"BizAppsTasks.TaskGanttWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = 'F4FA6060-CD4F-4356-8334-9402D07E87DF')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'WbsTree',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Work breakdown',
            [Description] = N'Browse the task hierarchy of your active work or a selected project.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.WbsTreeWidget',
            [Icon] = N'fa-solid fa-sitemap',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"WbsTree","namespace":"Tasks/Widgets","version":"1.0.0","title":"Work breakdown","description":"Browse the task hierarchy of your active work or a selected project.","type":"widget","driverClass":"BizAppsTasks.WbsTreeWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = 'F4FA6060-CD4F-4356-8334-9402D07E87DF';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            'F4FA6060-CD4F-4356-8334-9402D07E87DF', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'WbsTree', N'Tasks/Widgets', N'1.0.0', N'Work breakdown', N'Browse the task hierarchy of your active work or a selected project.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.WbsTreeWidget', N'fa-solid fa-sitemap',
            N'Tasks', N'home,dashboard', N'{"name":"WbsTree","namespace":"Tasks/Widgets","version":"1.0.0","title":"Work breakdown","description":"Browse the task hierarchy of your active work or a selected project.","type":"widget","driverClass":"BizAppsTasks.WbsTreeWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '5E685698-F363-4CD3-B4E5-7B933634934C')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'TaskOverview',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Task overview',
            [Description] = N'Review completion, in-progress and blocked counts and inspect the tasks behind each total.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.TaskOverviewWidget',
            [Icon] = N'fa-solid fa-chart-pie',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"TaskOverview","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task overview","description":"Review completion, in-progress and blocked counts and inspect the tasks behind each total.","type":"widget","driverClass":"BizAppsTasks.TaskOverviewWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '5E685698-F363-4CD3-B4E5-7B933634934C';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '5E685698-F363-4CD3-B4E5-7B933634934C', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'TaskOverview', N'Tasks/Widgets', N'1.0.0', N'Task overview', N'Review completion, in-progress and blocked counts and inspect the tasks behind each total.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.TaskOverviewWidget', N'fa-solid fa-chart-pie',
            N'Tasks', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"TaskOverview","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task overview","description":"Review completion, in-progress and blocked counts and inspect the tasks behind each total.","type":"widget","driverClass":"BizAppsTasks.TaskOverviewWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '0B85119C-412B-40F5-A1FE-0754564F0F7B')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'Milestones',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Milestones',
            [Description] = N'Scan your work or a selected project by due period with progress for each task.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.MilestonesWidget',
            [Icon] = N'fa-solid fa-flag-checkered',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"Milestones","namespace":"Tasks/Widgets","version":"1.0.0","title":"Milestones","description":"Scan your work or a selected project by due period with progress for each task.","type":"widget","driverClass":"BizAppsTasks.MilestonesWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '0B85119C-412B-40F5-A1FE-0754564F0F7B';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '0B85119C-412B-40F5-A1FE-0754564F0F7B', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'Milestones', N'Tasks/Widgets', N'1.0.0', N'Milestones', N'Scan your work or a selected project by due period with progress for each task.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.MilestonesWidget', N'fa-solid fa-flag-checkered',
            N'Tasks', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"Milestones","namespace":"Tasks/Widgets","version":"1.0.0","title":"Milestones","description":"Scan your work or a selected project by due period with progress for each task.","type":"widget","driverClass":"BizAppsTasks.MilestonesWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '2471A564-EE4F-409E-B7BD-2C66A7B73174')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'ConnectedTasks',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Connected tasks',
            [Description] = N'See your work linked to other records or enter an entity name and record ID to follow one record.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.ConnectedTasksWidget',
            [Icon] = N'fa-solid fa-link',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"ConnectedTasks","namespace":"Tasks/Widgets","version":"1.0.0","title":"Connected tasks","description":"See your work linked to other records or enter an entity name and record ID to follow one record.","type":"widget","driverClass":"BizAppsTasks.ConnectedTasksWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '2471A564-EE4F-409E-B7BD-2C66A7B73174';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '2471A564-EE4F-409E-B7BD-2C66A7B73174', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'ConnectedTasks', N'Tasks/Widgets', N'1.0.0', N'Connected tasks', N'See your work linked to other records or enter an entity name and record ID to follow one record.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.ConnectedTasksWidget', N'fa-solid fa-link',
            N'Tasks', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"ConnectedTasks","namespace":"Tasks/Widgets","version":"1.0.0","title":"Connected tasks","description":"See your work linked to other records or enter an entity name and record ID to follow one record.","type":"widget","driverClass":"BizAppsTasks.ConnectedTasksWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '20E70855-8587-4D89-8735-83084988AEF5')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'ApprovalInbox',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Approval inbox',
            [Description] = N'Search and sort outstanding approvals by organization, priority and waiting time. Open a task to decide.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.ApprovalInboxWidget',
            [Icon] = N'fa-solid fa-inbox',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"ApprovalInbox","namespace":"Tasks/Widgets","version":"1.0.0","title":"Approval inbox","description":"Search and sort outstanding approvals by organization, priority and waiting time. Open a task to decide.","type":"widget","driverClass":"BizAppsTasks.ApprovalInboxWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = '20E70855-8587-4D89-8735-83084988AEF5';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '20E70855-8587-4D89-8735-83084988AEF5', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'ApprovalInbox', N'Tasks/Widgets', N'1.0.0', N'Approval inbox', N'Search and sort outstanding approvals by organization, priority and waiting time. Open a task to decide.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.ApprovalInboxWidget', N'fa-solid fa-inbox',
            N'Tasks', N'home,dashboard', N'{"name":"ApprovalInbox","namespace":"Tasks/Widgets","version":"1.0.0","title":"Approval inbox","description":"Search and sort outstanding approvals by organization, priority and waiting time. Open a task to decide.","type":"widget","driverClass":"BizAppsTasks.ApprovalInboxWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '2428127D-2662-4FF3-AA58-42667544DA45')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'AdaptiveSpotlight',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Task spotlight',
            [Description] = N'Focus on a blocked, at-risk or overdue task from your work queue.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.AdaptiveSpotlightWidget',
            [Icon] = N'fa-solid fa-bullseye',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"AdaptiveSpotlight","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task spotlight","description":"Focus on a blocked, at-risk or overdue task from your work queue.","type":"widget","driverClass":"BizAppsTasks.AdaptiveSpotlightWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '2428127D-2662-4FF3-AA58-42667544DA45';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '2428127D-2662-4FF3-AA58-42667544DA45', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'AdaptiveSpotlight', N'Tasks/Widgets', N'1.0.0', N'Task spotlight', N'Focus on a blocked, at-risk or overdue task from your work queue.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.AdaptiveSpotlightWidget', N'fa-solid fa-bullseye',
            N'Tasks', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"AdaptiveSpotlight","namespace":"Tasks/Widgets","version":"1.0.0","title":"Task spotlight","description":"Focus on a blocked, at-risk or overdue task from your work queue.","type":"widget","driverClass":"BizAppsTasks.AdaptiveSpotlightWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '5FF02C2A-0A97-4FAD-AD02-F88000190656')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'OkrCheckIn',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'OKR check-in',
            [Description] = N'Review active key results and record progress, confidence and blockers.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.OkrCheckInWidget',
            [Icon] = N'fa-solid fa-crosshairs',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"OkrCheckIn","namespace":"Tasks/Widgets","version":"1.0.0","title":"OKR check-in","description":"Review active key results and record progress, confidence and blockers.","type":"widget","driverClass":"BizAppsTasks.OkrCheckInWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '5FF02C2A-0A97-4FAD-AD02-F88000190656';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '5FF02C2A-0A97-4FAD-AD02-F88000190656', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'OkrCheckIn', N'Tasks/Widgets', N'1.0.0', N'OKR check-in', N'Review active key results and record progress, confidence and blockers.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.OkrCheckInWidget', N'fa-solid fa-crosshairs',
            N'Tasks', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"OkrCheckIn","namespace":"Tasks/Widgets","version":"1.0.0","title":"OKR check-in","description":"Review active key results and record progress, confidence and blockers.","type":"widget","driverClass":"BizAppsTasks.OkrCheckInWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = 'F0D3A96B-CE8F-46EE-B07A-7390690AF663')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'MyTime',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'My time',
            [Description] = N'Review the last seven days of logged time by task and manage your active timer.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.MyTimeWidget',
            [Icon] = N'fa-solid fa-clock',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard',
            [Specification] = N'{"name":"MyTime","namespace":"Tasks/Widgets","version":"1.0.0","title":"My time","description":"Review the last seven days of logged time by task and manage your active timer.","type":"widget","driverClass":"BizAppsTasks.MyTimeWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        WHERE [ID] = 'F0D3A96B-CE8F-46EE-B07A-7390690AF663';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            'F0D3A96B-CE8F-46EE-B07A-7390690AF663', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'MyTime', N'Tasks/Widgets', N'1.0.0', N'My time', N'Review the last seven days of logged time by task and manage your active timer.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.MyTimeWidget', N'fa-solid fa-clock',
            N'Tasks', N'home,dashboard', N'{"name":"MyTime","namespace":"Tasks/Widgets","version":"1.0.0","title":"My time","description":"Review the last seven days of logged time by task and manage your active timer.","type":"widget","driverClass":"BizAppsTasks.MyTimeWidget","defaultColSpan":12,"supportedSurfaces":["home","dashboard"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '27E1EDB4-D3A6-4840-8634-D1C9BD28088F')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B',
            [Name] = N'RunningTimer',
            [Namespace] = N'Tasks/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Running timer',
            [Description] = N'See elapsed time, open the timed task, stop and log time or discard the running timer.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsTasks.RunningTimerWidget',
            [Icon] = N'fa-solid fa-stopwatch',
            [Category] = N'Tasks',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"RunningTimer","namespace":"Tasks/Widgets","version":"1.0.0","title":"Running timer","description":"See elapsed time, open the timed task, stop and log time or discard the running timer.","type":"widget","driverClass":"BizAppsTasks.RunningTimerWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '27E1EDB4-D3A6-4840-8634-D1C9BD28088F';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '27E1EDB4-D3A6-4840-8634-D1C9BD28088F', '22541055-8ED4-4850-8ACD-E5EE1887B15B', N'RunningTimer', N'Tasks/Widgets', N'1.0.0', N'Running timer', N'See elapsed time, open the timed task, stop and log time or discard the running timer.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsTasks.RunningTimerWidget', N'fa-solid fa-stopwatch',
            N'Tasks', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"RunningTimer","namespace":"Tasks/Widgets","version":"1.0.0","title":"Running timer","description":"See elapsed time, open the timed task, stop and log time or discard the running timer.","type":"widget","driverClass":"BizAppsTasks.RunningTimerWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '14C40AAC-D873-4206-9735-8EC26A72FADF')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = 'F5DA67CB-1161-495C-B34B-20A3732E19FB')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '14C40AAC-D873-4206-9735-8EC26A72FADF',
            [Name] = N'UpcomingMeetings',
            [Namespace] = N'Meetings/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Upcoming meetings',
            [Description] = N'See meetings you organize or attend, grouped by day, with join links and record navigation.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsMeetings.UpcomingMeetingsWidget',
            [Icon] = N'fa-solid fa-calendar-days',
            [Category] = N'Meetings',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"UpcomingMeetings","namespace":"Meetings/Widgets","version":"1.0.0","title":"Upcoming meetings","description":"See meetings you organize or attend, grouped by day, with join links and record navigation.","type":"widget","driverClass":"BizAppsMeetings.UpcomingMeetingsWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = 'F5DA67CB-1161-495C-B34B-20A3732E19FB';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            'F5DA67CB-1161-495C-B34B-20A3732E19FB', '14C40AAC-D873-4206-9735-8EC26A72FADF', N'UpcomingMeetings', N'Meetings/Widgets', N'1.0.0', N'Upcoming meetings', N'See meetings you organize or attend, grouped by day, with join links and record navigation.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsMeetings.UpcomingMeetingsWidget', N'fa-solid fa-calendar-days',
            N'Meetings', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"UpcomingMeetings","namespace":"Meetings/Widgets","version":"1.0.0","title":"Upcoming meetings","description":"See meetings you organize or attend, grouped by day, with join links and record navigation.","type":"widget","driverClass":"BizAppsMeetings.UpcomingMeetingsWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '14C40AAC-D873-4206-9735-8EC26A72FADF')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '8F173F15-A2EC-4A7B-BFEF-266E710EDF41')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '14C40AAC-D873-4206-9735-8EC26A72FADF',
            [Name] = N'MeetingFollowUps',
            [Namespace] = N'Meetings/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Meeting follow-ups',
            [Description] = N'Open tasks linked to your meetings and agenda items from the last 30 days, ordered by due date.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsMeetings.MeetingFollowUpsWidget',
            [Icon] = N'fa-solid fa-clipboard-check',
            [Category] = N'Meetings',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"MeetingFollowUps","namespace":"Meetings/Widgets","version":"1.0.0","title":"Meeting follow-ups","description":"Open tasks linked to your meetings and agenda items from the last 30 days, ordered by due date.","type":"widget","driverClass":"BizAppsMeetings.MeetingFollowUpsWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '8F173F15-A2EC-4A7B-BFEF-266E710EDF41';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '8F173F15-A2EC-4A7B-BFEF-266E710EDF41', '14C40AAC-D873-4206-9735-8EC26A72FADF', N'MeetingFollowUps', N'Meetings/Widgets', N'1.0.0', N'Meeting follow-ups', N'Open tasks linked to your meetings and agenda items from the last 30 days, ordered by due date.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsMeetings.MeetingFollowUpsWidget', N'fa-solid fa-clipboard-check',
            N'Meetings', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"MeetingFollowUps","namespace":"Meetings/Widgets","version":"1.0.0","title":"Meeting follow-ups","description":"Open tasks linked to your meetings and agenda items from the last 30 days, ordered by due date.","type":"widget","driverClass":"BizAppsMeetings.MeetingFollowUpsWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO

IF EXISTS (SELECT 1 FROM [${mjSchema}].[Application] WHERE [ID] = '14C40AAC-D873-4206-9735-8EC26A72FADF')
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '3284C360-471F-4ED4-ABD3-F2D266D59118')
    BEGIN
        UPDATE [${mjSchema}].[Component]
        SET [ApplicationID] = '14C40AAC-D873-4206-9735-8EC26A72FADF',
            [Name] = N'NextMeeting',
            [Namespace] = N'Meetings/Widgets',
            [Version] = N'1.0.0',
            [Title] = N'Next meeting',
            [Description] = N'Preview your next meeting, its agenda, presenters and planned duration.',
            [Type] = N'Widget',
            [Status] = N'Published',
            [ApprovalStatus] = N'Approved',
            [ExecutionMode] = N'Compiled',
            [DriverClass] = N'BizAppsMeetings.NextMeetingWidget',
            [Icon] = N'fa-solid fa-calendar-day',
            [Category] = N'Meetings',
            [SupportedSurfaces] = N'home,dashboard,tray,desktop-widget,companion',
            [Specification] = N'{"name":"NextMeeting","namespace":"Meetings/Widgets","version":"1.0.0","title":"Next meeting","description":"Preview your next meeting, its agenda, presenters and planned duration.","type":"widget","driverClass":"BizAppsMeetings.NextMeetingWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        WHERE [ID] = '3284C360-471F-4ED4-ABD3-F2D266D59118';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[Component] (
            [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
            [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
            [Category], [SupportedSurfaces], [Specification]
        ) VALUES (
            '3284C360-471F-4ED4-ABD3-F2D266D59118', '14C40AAC-D873-4206-9735-8EC26A72FADF', N'NextMeeting', N'Meetings/Widgets', N'1.0.0', N'Next meeting', N'Preview your next meeting, its agenda, presenters and planned duration.',
            N'Widget', N'Published', N'Approved', N'Compiled', N'BizAppsMeetings.NextMeetingWidget', N'fa-solid fa-calendar-day',
            N'Meetings', N'home,dashboard,tray,desktop-widget,companion', N'{"name":"NextMeeting","namespace":"Meetings/Widgets","version":"1.0.0","title":"Next meeting","description":"Preview your next meeting, its agenda, presenters and planned duration.","type":"widget","driverClass":"BizAppsMeetings.NextMeetingWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","tray","desktop-widget","companion"]}'
        );
    END
END
GO
