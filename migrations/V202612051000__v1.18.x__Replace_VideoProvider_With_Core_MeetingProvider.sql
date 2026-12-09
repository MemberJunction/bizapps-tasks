-- =============================================================================
-- Migration: V202612051000__v1.18.x__Replace_VideoProvider_With_Core_MeetingProvider.sql
-- Description:
--   Replaces BizApps Tasks' app-local VideoProvider table and foreign keys with
--   real upward foreign keys to MJ Core's shared __mj.MeetingProvider registry
--   (MJ#7139 Section 8 / Wave 8B):
--     1. Meeting: adds MeetingProviderID -> __mj.MeetingProvider(ID) and drops
--        VideoProviderID.
--     2. MeetingSeries: adds MeetingProviderID -> __mj.MeetingProvider(ID) and
--        drops VideoProviderID.
--     3. MeetingType: adds DefaultMeetingProviderID -> __mj.MeetingProvider(ID)
--        and drops DefaultVideoProviderID.
--     4. Drops VideoProvider table, its views/procedures/triggers, and removes
--        its MJ metadata rows explicitly (replay-safe; zero shims).
--   CodeGen views, procedures, auto-indexes, and metadata are appended below
--   the banner.
-- =============================================================================

---------------------------------------------------------------------------
-- 1. Add core MeetingProvider foreign keys on Meeting, MeetingSeries, MeetingType
---------------------------------------------------------------------------
IF COL_LENGTH(N'[${flyway:defaultSchema}].[Meeting]', N'MeetingProviderID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting]
        ADD [MeetingProviderID] UNIQUEIDENTIFIER NULL;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_Meeting_MeetingProvider'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting]
        ADD CONSTRAINT [FK_Meeting_MeetingProvider]
            FOREIGN KEY ([MeetingProviderID]) REFERENCES [${mjSchema}].[MeetingProvider]([ID]);
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]'), N'MeetingProviderID', 'ColumnId')
      AND name = N'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Optional MJ Core MeetingProvider (Zoom, Teams, Google Meet) that provisions and maintains this meeting''s platform join link.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE',  @level1name = N'Meeting',
        @level2type = N'COLUMN', @level2name = N'MeetingProviderID';
END
GO

IF COL_LENGTH(N'[${flyway:defaultSchema}].[MeetingSeries]', N'MeetingProviderID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingSeries]
        ADD [MeetingProviderID] UNIQUEIDENTIFIER NULL;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_MeetingSeries_MeetingProvider'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingSeries]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingSeries]
        ADD CONSTRAINT [FK_MeetingSeries_MeetingProvider]
            FOREIGN KEY ([MeetingProviderID]) REFERENCES [${mjSchema}].[MeetingProvider]([ID]);
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingSeries]')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingSeries]'), N'MeetingProviderID', 'ColumnId')
      AND name = N'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Optional MJ Core MeetingProvider used by occurrences generated from this series.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE',  @level1name = N'MeetingSeries',
        @level2type = N'COLUMN', @level2name = N'MeetingProviderID';
END
GO

IF COL_LENGTH(N'[${flyway:defaultSchema}].[MeetingType]', N'DefaultMeetingProviderID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingType]
        ADD [DefaultMeetingProviderID] UNIQUEIDENTIFIER NULL;
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_MeetingType_DefaultMeetingProvider'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingType]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingType]
        ADD CONSTRAINT [FK_MeetingType_DefaultMeetingProvider]
            FOREIGN KEY ([DefaultMeetingProviderID]) REFERENCES [${mjSchema}].[MeetingProvider]([ID]);
END
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.extended_properties
    WHERE major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingType]')
      AND minor_id = COLUMNPROPERTY(OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingType]'), N'DefaultMeetingProviderID', 'ColumnId')
      AND name = N'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Default MJ Core MeetingProvider pre-selected when creating meetings of this type.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE',  @level1name = N'MeetingType',
        @level2type = N'COLUMN', @level2name = N'DefaultMeetingProviderID';
END
GO

---------------------------------------------------------------------------
-- 2. Drop legacy VideoProviderID / DefaultVideoProviderID FKs, indexes & columns
---------------------------------------------------------------------------
IF EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_Meeting_VideoProvider'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting]
        DROP CONSTRAINT [FK_Meeting_VideoProvider];
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    DROP INDEX [IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID]
        ON [${flyway:defaultSchema}].[Meeting];
END
GO

IF COL_LENGTH(N'[${flyway:defaultSchema}].[Meeting]', N'VideoProviderID') IS NOT NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting]
        DROP COLUMN [VideoProviderID];
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_MeetingSeries_VideoProvider'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingSeries]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingSeries]
        DROP CONSTRAINT [FK_MeetingSeries_VideoProvider];
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingSeries]')
)
BEGIN
    DROP INDEX [IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID]
        ON [${flyway:defaultSchema}].[MeetingSeries];
END
GO

IF COL_LENGTH(N'[${flyway:defaultSchema}].[MeetingSeries]', N'VideoProviderID') IS NOT NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingSeries]
        DROP COLUMN [VideoProviderID];
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_MeetingType_DefaultVideoProvider'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingType]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingType]
        DROP CONSTRAINT [FK_MeetingType_DefaultVideoProvider];
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingType]')
)
BEGIN
    DROP INDEX [IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID]
        ON [${flyway:defaultSchema}].[MeetingType];
END
GO

IF COL_LENGTH(N'[${flyway:defaultSchema}].[MeetingType]', N'DefaultVideoProviderID') IS NOT NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingType]
        DROP COLUMN [DefaultVideoProviderID];
END
GO

---------------------------------------------------------------------------
-- 3. Refresh dependent views temporarily before dropping VideoProvider table;
--    CodeGen regenerates the full joined views below.
---------------------------------------------------------------------------
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwMeetings]
AS
SELECT m.*
FROM [${flyway:defaultSchema}].[Meeting] AS m;
GO

CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwMeetingSeries]
AS
SELECT ms.*
FROM [${flyway:defaultSchema}].[MeetingSeries] AS ms;
GO

CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwMeetingTypes]
AS
SELECT mt.*
FROM [${flyway:defaultSchema}].[MeetingType] AS mt;
GO

---------------------------------------------------------------------------
-- 4. Drop VideoProvider view, procedures, trigger, and table
---------------------------------------------------------------------------
IF OBJECT_ID(N'[${flyway:defaultSchema}].[spDeleteVideoProvider]', N'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteVideoProvider];
GO

IF OBJECT_ID(N'[${flyway:defaultSchema}].[spUpdateVideoProvider]', N'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateVideoProvider];
GO

IF OBJECT_ID(N'[${flyway:defaultSchema}].[spCreateVideoProvider]', N'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateVideoProvider];
GO

IF OBJECT_ID(N'[${flyway:defaultSchema}].[trgUpdateVideoProvider]', N'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateVideoProvider];
GO

IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwVideoProviders]', N'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwVideoProviders];
GO

IF OBJECT_ID(N'[${flyway:defaultSchema}].[VideoProvider]', N'U') IS NOT NULL
    DROP TABLE [${flyway:defaultSchema}].[VideoProvider];
GO

---------------------------------------------------------------------------
-- 5. Remove dropped VideoProvider and legacy column MJ metadata explicitly
---------------------------------------------------------------------------
DELETE FROM [${mjSchema}].[EntityRelationship]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
   OR [RelatedEntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[EntityIndexField]
WHERE [EntityFieldID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[EntityField]
    WHERE ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [Name] IN (N'VideoProviderID', N'VideoProvider'))
       OR ([EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND [Name] IN (N'VideoProviderID', N'VideoProvider'))
       OR ([EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND [Name] IN (N'DefaultVideoProviderID', N'DefaultVideoProvider'))
       OR [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
)
   OR [EntityIndexID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[EntityIndex]
    WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
);
GO

DELETE FROM [${mjSchema}].[EntityIndex]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[EntityUniqueKey]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[EntityFieldValue]
WHERE [EntityFieldID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[EntityField]
    WHERE ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [Name] IN (N'VideoProviderID', N'VideoProvider'))
       OR ([EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND [Name] IN (N'VideoProviderID', N'VideoProvider'))
       OR ([EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND [Name] IN (N'DefaultVideoProviderID', N'DefaultVideoProvider'))
       OR [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
);
GO

DELETE FROM [${mjSchema}].[EntityField]
WHERE ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [Name] IN (N'VideoProviderID', N'VideoProvider'))
   OR ([EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND [Name] IN (N'VideoProviderID', N'VideoProvider'))
   OR ([EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND [Name] IN (N'DefaultVideoProviderID', N'DefaultVideoProvider'))
   OR [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

UPDATE [${mjSchema}].[EntityField]
SET [RelatedEntityID] = NULL
WHERE [RelatedEntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[EntityPermission]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[ApplicationEntity]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[UserApplicationEntity]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[UserFavorite]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[UserRecordLog]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

UPDATE [${mjSchema}].[AuditLog]
SET [EntityID] = NULL
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[VersionLabelItem]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
   OR [RecordChangeID] IN (
       SELECT [ID]
       FROM [${mjSchema}].[RecordChange]
       WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
   );
GO

UPDATE [${mjSchema}].[RecordChange]
SET [RestoredFromID] = NULL
WHERE [RestoredFromID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[RecordChange]
    WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
);
GO

DELETE FROM [${mjSchema}].[RecordChange]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[UserViewRunDetail]
WHERE [UserViewRunID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[UserViewRun]
    WHERE [UserViewID] IN (
        SELECT [ID]
        FROM [${mjSchema}].[UserView]
        WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
    )
);
GO

DELETE FROM [${mjSchema}].[UserViewRun]
WHERE [UserViewID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[UserView]
    WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824'
);
GO

DELETE FROM [${mjSchema}].[UserView]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

UPDATE [${mjSchema}].[UserViewCategory]
SET [ParentID] = NULL
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[UserViewCategory]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[EntitySetting]
WHERE [EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO

DELETE FROM [${mjSchema}].[Entity]
WHERE [ID] = '79634853-B251-4DD5-B1D3-35001E4A0824';
GO



















































-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

/* SQL text to update existing entities from schema */
EXEC [${mjSchema}].[spUpdateExistingEntitiesFromSchema] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to insert 3 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ea2b4df2-4ee6-4604-b8de-05a7a96a0653' OR (EntityID = '02B53C81-832E-428A-8CE8-493189EE4B28' AND Name = 'MeetingProviderID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'ea2b4df2-4ee6-4604-b8de-05a7a96a0653',
            '02B53C81-832E-428A-8CE8-493189EE4B28', -- Entity: MJ_BizApps_Tasks: Meeting Series
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'),
            'MeetingProviderID',
            'Meeting Provider ID',
            'Optional MJ Core MeetingProvider used by occurrences generated from this series.',
            'uniqueidentifier',
            16,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9',
            'ID',
            0,
            0,
            1,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1e8984ce-e559-43cb-a1c0-c451e9e1e6a7' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'MeetingProviderID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '1e8984ce-e559-43cb-a1c0-c451e9e1e6a7',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'MeetingProviderID',
            'Meeting Provider ID',
            'Optional MJ Core MeetingProvider (Zoom, Teams, Google Meet) that provisions and maintains this meeting''s platform join link.',
            'uniqueidentifier',
            16,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9',
            'ID',
            0,
            0,
            1,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '33209986-9b0d-498c-97fa-66c103d1a5e8' OR (EntityID = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND Name = 'DefaultMeetingProviderID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '33209986-9b0d-498c-97fa-66c103d1a5e8',
            '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', -- Entity: MJ_BizApps_Tasks: Meeting Types
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4'),
            'DefaultMeetingProviderID',
            'Default Meeting Provider ID',
            'Default MJ Core MeetingProvider pre-selected when creating meetings of this type.',
            'uniqueidentifier',
            16,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9',
            'ID',
            0,
            0,
            1,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

/* SQL text to update existing entity fields from schema */
EXEC [${mjSchema}].[spUpdateExistingEntityFieldsFromSchema] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to sync entity unique keys (37 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('405584fc-7686-4073-8347-b8b89e7ce353', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_ApprovalTask', 'ApprovalTaskID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('bd8b4083-5d55-46dd-bbd6-c88e45bee7f6', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_Part_Round', 'TimesheetID,SubmissionRound,ScopeTaskID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('4afa69db-6b8a-449d-8b44-711b7187884e', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'UQ_TaskAgentRun_Task_Run', 'TaskID,AIAgentRunID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('91f8802b-b2c6-40f5-8d4e-8c9dc8982152', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'UQ_TaskDependency_Unique', 'TaskID,DependsOnTaskID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('3b7fac45-cf82-4da7-88f8-8f261c5f2fba', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('6891cf3b-f131-4c8e-90f3-bb8f606834c2', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('07d9c994-a9f7-4cdd-b35e-12fd226c5efd', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Meeting', 'MeetingID,EntityID,RecordID', '([MeetingID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('9e18deee-475f-4267-8002-108cc9289635', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Series', 'SeriesID,EntityID,RecordID', '([SeriesID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('3d63e40d-008f-49b4-9ece-62260cd569cc', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'UQ_TaskRole_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('aafc5fca-6cad-4511-9c18-aed3e7c147ca', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'UQ_TaskTimeEntryLink_Target', 'TaskTimeEntryID,EntityID,RecordID,Relationship', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('bbb5af5d-1b31-4da3-986a-264b6786d219', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'UQ_TaskTag_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('a7aa3c37-ff35-4287-bf45-8246ef85ff2a', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('46078b64-203e-47a2-b796-3f4290e08ea6', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('66a67747-9f84-478c-8125-c779b7b30cb2', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Code', 'TaskTypeID,Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('b9a1111a-9ccc-49aa-9011-4b8e45f3974d', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Name', 'TaskTypeID,Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('9aad77e0-62cf-471b-9cd3-8b7e1bdf643e', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Primary', 'MeetingID', '([IsPrimary]=(1))');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('030e78d1-edf5-442d-b37d-cb02132cf208', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'UQ_TaskTimer_Person', 'PersonID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('5d18ee45-89dc-4064-98de-205a976d0bfc', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Email', 'MeetingID,Email', '([PersonID] IS NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('fece26a2-5f6e-4c07-a592-e1f7b1c8a6de', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Organizer', 'MeetingID', '([Role]=''Organizer'')');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('cae19ba4-cbdf-4faa-9197-e0dbaa2f292c', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Person', 'MeetingID,PersonID', '([PersonID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('45a007f7-e593-4874-9ea0-adecdada13d9', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'UQ_TaskTemplateItemDep_Unique', 'ItemID,DependsOnItemID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('ef924dd7-9740-4458-a199-5d3d9dbb40be', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'UQ_TaskNotificationConfig_TaskType', 'TaskTypeID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('bef86b25-6b85-4f8d-b10d-27885cff597d', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'UQ_WorkReport_Person_Period', 'PersonID,PeriodStart,PeriodEnd', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('0c51b204-c20d-4dc3-98b4-727d416f8705', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'UQ_TaskTemplateItemRole_Unique', 'ItemID,RoleID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('f47ee68a-13c3-4970-96ec-1a6689d221dd', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'UX_Task_RecurringPlaybook_Org_Period', 'RecurrenceTemplateID,OrganizationID,RecurrencePeriodKey', '([RecurrenceTemplateID] IS NOT NULL AND [OrganizationID] IS NOT NULL AND [RecurrencePeriodKey] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('ee295984-8859-4208-919d-5bc84233d76e', 'B92E802C-5C1B-486D-B021-03E47069502C', 'UQ_TaskLink_Unique', 'TaskID,EntityID,RecordID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('86a60683-7e2d-4458-833d-23c5e489264c', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('98ff682f-3280-4f4f-8f1d-c3ef12df4098', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('1b9fb4f4-f6af-4450-8313-95644b949e6f', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('0421c9a4-44aa-4011-bcc9-6111a136458a', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('8dc543e3-1be2-4a1f-97a1-fd881c415ffe', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'UQ_TimesheetLink_Target', 'TimesheetID,EntityID,RecordID,Relationship', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('7cb48ffb-5e7b-4990-85e9-0016f3686ad8', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'UX_Meeting_Series_Occurrence', 'SeriesID,OccurrenceStartsAt', '([SeriesID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('a9fcab97-2f73-4e18-91ec-e0fc6ae03087', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'UQ_TaskAssignment_Unique', 'TaskID,AssigneeEntityID,AssigneeRecordID,RoleID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('70f2971b-a3b4-4ac5-b65c-0d706691e88e', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Email', 'SeriesID,Email', '([PersonID] IS NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('430e1089-5fff-4569-9a0a-a14d655021eb', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Person', 'SeriesID,PersonID', '([PersonID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('701f7989-4300-4d74-91e4-db6d4328e8a2', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'UQ_TaskTagLink_Unique', 'TaskID,TagID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('dba93d60-8123-4498-b8d5-bc4f6dfd966b', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'UQ_Timesheet_Person_Period', 'PersonID,PeriodStart,PeriodEnd', NULL);

/* SQL text to sync entity indexes (213 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6877ce57-ff53-4755-848d-c49c90f895d0', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f6dd83f4-7df6-4c2f-86b1-5542bf3c75cb', ei.[ID], '0DD12734-CA7B-42E5-B658-B2BF2B210658', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '598698fb-79a0-49bc-8f84-40e8f1561dc1', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3d3273e5-383f-447f-a719-2f424af6ccae', ei.[ID], 'DE0E4D3F-A983-4D85-9C30-7D4A033B72AF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '005b2f72-ff75-4abc-90c5-4917aff377a4', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ArtifactID] IS NOT NULL)', 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7e8e2c2f-efa8-4e8d-b4d8-30fc5170b57c', ei.[ID], '13C9A065-8889-43C8-83BE-209259A0BBDC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '95688ef7-384f-4386-be7b-ef918d4a91f2', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '35c49d97-01c4-4b26-a853-87905502af17', ei.[ID], '0278FEAE-9F92-43C6-AFBD-E19EF9712866', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a420e198-8525-4eae-a285-2ca7d61dd516', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '15647567-2f3a-4d4a-a4ac-5f27e44691cf', ei.[ID], '8DB670A7-1316-4EEA-99B4-91D32AA896FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '678871fd-44aa-4861-9ee3-c58670fea3e0', '02892041-B070-475D-9486-5570486DDBEC', 'PK_MeetingNote', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'PK_MeetingNote');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '45ebad14-425c-446a-8d61-e0b8d337ab98', ei.[ID], '097E582B-9CD6-40BB-A382-152FF2EAB44D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'PK_MeetingNote' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c0c062de-8269-49de-8eb5-0708e4b71c2c', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9ed75b91-ff0c-41a0-a883-8b1a673bff8d', ei.[ID], '099563E0-AEB7-4EEF-871E-9F2EB3B0CB38', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'be51239f-178b-479b-aa87-8cdd03c5b5f8', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f42c18fe-0d34-4259-8240-e364af418e62', ei.[ID], 'C3CE03E6-250D-4CB3-A6C1-9BA1F1FA3A68', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd9c7e993-b52e-4af3-8700-41b98b020fb5', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1dc0232d-e123-43bc-b7f9-a3f7be0cf7d6', ei.[ID], '5899CC1B-C4AC-44B6-97F4-7F7816FB6276', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '35b86cc7-06eb-4142-9c3f-cb35a29043f5', '02B53C81-832E-428A-8CE8-493189EE4B28', 'PK_MeetingSeries', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'PK_MeetingSeries');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bf36ef49-60b6-4930-a290-11ea262ca6f3', ei.[ID], '867DF080-F43E-4003-91C1-1DD75F11D8BF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'PK_MeetingSeries' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd4fdf19b-f2a9-4a81-8801-6d8c246d7752', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3b619727-01e1-4aa2-8f76-b3f7b6020596', ei.[ID], 'DA4B81FD-828E-4B52-B51E-A56A2216A124', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '92bda277-b3c4-44dd-a152-cb2e226f960d', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1459b0b9-8012-494b-8e54-c18552bb32f5', ei.[ID], '8BEE7526-7AFF-4767-8BA2-6A752B8B7000', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'acf08738-a412-4a3b-8eb4-d0d09380763d', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5ba009d7-9d7b-4f8f-999a-f42b47c6bcfe', ei.[ID], '313378B3-A046-4A6E-A58D-7D1CE9486988', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '161f0258-789f-4b87-a17f-aa1c6e251194', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f89a7d37-c686-4a2a-a8c7-ee71c06cb7bb', ei.[ID], '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fb934b1a-b29c-4863-9c1d-5944bdb55ce1', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_TimesheetApproval_Timesheet', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_TimesheetApproval_Timesheet');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '18f776ad-0312-4aa3-8ac4-d073dc5380bd', ei.[ID], '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_TimesheetApproval_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fd9fa707-8f58-4e86-b817-1ebe1b4ee445', ei.[ID], 'BDBEC7EF-0A27-480E-8DD3-B1697358CF3A', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_TimesheetApproval_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6891c391-f7fb-4797-8601-1b18198b1000', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'PK_TimesheetApproval', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'PK_TimesheetApproval');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5324d3d4-92d2-49bb-bd5f-d74bf667cdbd', ei.[ID], '4F2AE59E-B44E-457D-8F74-FB49960B042C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'PK_TimesheetApproval' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a56d27d1-3be2-45b1-b042-d7d01efad569', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_ApprovalTask', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'UQ_TimesheetApproval_ApprovalTask');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '71947bdb-fb7b-4353-847a-520c0c291c62', ei.[ID], 'DA4B81FD-828E-4B52-B51E-A56A2216A124', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_ApprovalTask' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4c2adb81-e6d8-42d0-a5aa-aebdc8e7ae6c', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_Part_Round', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'UQ_TimesheetApproval_Part_Round');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b84fe76e-6cf1-43f7-8722-75616345691e', ei.[ID], '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_Part_Round' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9db5ba7c-311a-4e7c-b2cb-38c85462cbad', ei.[ID], 'BDBEC7EF-0A27-480E-8DD3-B1697358CF3A', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_Part_Round' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8550828a-a283-4fd1-84d3-a0ac01bb5eee', ei.[ID], '313378B3-A046-4A6E-A58D-7D1CE9486988', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_Part_Round' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fac0a6a8-1eca-4fdd-9ae7-e82622aed4b3', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '27dd16b3-4b53-4238-b5e1-06c8521bb677', ei.[ID], 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '294d9421-2178-4757-85c9-270448c44ff9', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9b038757-a7bb-474a-9940-cdc8263ae1c9', ei.[ID], '16554986-6995-435A-A9F6-62C837D5FD72', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6e009c50-70eb-4258-b75e-02359484e185', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_TaskAgentRun_AIAgentRun', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'IDX_TaskAgentRun_AIAgentRun');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5f2fcea2-9f45-49d1-81d3-1e2412e0f608', ei.[ID], 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'IDX_TaskAgentRun_AIAgentRun' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f1dc8f8c-84ba-4838-ba7c-04c677703f57', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'PK_TaskAgentRun', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'PK_TaskAgentRun');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'adb1278c-78ae-4d06-b1f9-e347f9c66df7', ei.[ID], '10A4264B-9519-4C9D-8F43-855A97D402A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'PK_TaskAgentRun' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9c6d1cd2-757f-4c8d-9d6a-d4691a05c167', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'UQ_TaskAgentRun_Task_Run', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'UQ_TaskAgentRun_Task_Run');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '26486c61-1301-43a8-9e28-60a6201a4305', ei.[ID], '16554986-6995-435A-A9F6-62C837D5FD72', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'UQ_TaskAgentRun_Task_Run' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c73a58de-0f89-482f-9309-f1c8c695ee29', ei.[ID], 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'UQ_TaskAgentRun_Task_Run' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0e5f17f2-0575-4129-9ebc-13a166abc827', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '834dad47-e201-46dc-b234-26a2c00fca85', ei.[ID], 'C1AB9B69-EDB0-4326-9DAD-420D0436C3F1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e48e45b5-000e-4669-87dc-50c13f963027', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3757725c-925e-4cff-968c-5479ad3f1b92', ei.[ID], '4DA0EEC6-3DC7-404C-9694-A65E1B58093C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5896426f-b087-4425-a6c7-ef8ac61eb5ae', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IX_TaskCategory_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrganizationID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'IX_TaskCategory_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd82754c5-d6b5-4363-a51f-80a4b4da0f9b', ei.[ID], 'C1AB9B69-EDB0-4326-9DAD-420D0436C3F1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'IX_TaskCategory_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'bccc1a8d-818a-4aa8-bf79-b89a0e133b1e', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'PK_TaskCategory', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'PK_TaskCategory');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bf823ffa-fb3c-4f18-a211-9040b831eaa4', ei.[ID], 'C2856D8E-31D8-4F13-A94A-2254C7427C69', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'PK_TaskCategory' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '27379038-4c0e-499e-9fff-43e04dfdcf2b', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '62fa5fec-6f35-41fb-ace1-d49a2c1c41eb', ei.[ID], '0704AD59-838F-49D6-9891-C5930C890258', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b56ec80f-f52a-4b00-8994-a9f206489698', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '89d97830-7ce4-42fb-b81b-9c87b989e195', ei.[ID], '9CCC0485-5B84-4120-9E9B-4D1A89999973', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '462d41f5-9c7d-49e4-a7ad-323d06a38e47', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'PK_TaskDependency', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'PK_TaskDependency');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'acc83b7b-37ec-4563-a79c-0be33ff22224', ei.[ID], '6C4A40DA-0866-4CA0-9F7D-12EC6064AEF1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'PK_TaskDependency' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f1cd475a-fd52-4e94-99c9-5f82bd284cfc', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'UQ_TaskDependency_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'UQ_TaskDependency_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3332bfdd-6153-420d-bde0-55a4b1d9c43e', ei.[ID], '9CCC0485-5B84-4120-9E9B-4D1A89999973', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'UQ_TaskDependency_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e3864966-506d-4ec4-b7cc-62a03dd7e6ea', ei.[ID], '0704AD59-838F-49D6-9891-C5930C890258', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'UQ_TaskDependency_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ec6bd095-30d8-44a6-9cf7-d9049f446988', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'af8daa81-a610-4eb2-a83c-f2ab6d8790d4', ei.[ID], '2352E1F5-18CA-4495-85DA-516FEFC20463', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3a5994d2-e9e8-4447-93b2-5f6019c699bc', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2987a510-3405-4ea5-aec1-e87ba44ef865', ei.[ID], 'A86F3057-5E26-450F-A958-2C1F63DD2A88', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '31233425-ef71-4624-b2ea-7c811a70f436', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a1c922a8-88ae-423e-baf0-747f5ecc23a9', ei.[ID], '31F3F7CC-C0D0-4DD9-84F1-255BDB54DFAE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '79f96f47-22e2-4c79-ba72-d07d74ae6ad8', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '77a20127-ada0-4c04-8aeb-c6170cec0d3c', ei.[ID], '555144F5-34AE-40A7-8C06-DE892DE859B7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '952e22a3-531f-4797-95d2-336edb0bdc70', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '944f1673-814b-4429-871e-83a6225924b9', ei.[ID], '86E954FA-9304-49F6-AD53-7EA09875FD87', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '35cca6b2-6416-4d0f-b2a4-9209aeed5ab3', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7a0f7fa7-3313-4195-b3f5-76214f6e2a4b', ei.[ID], 'D6D015D3-C9D9-4EAC-B17C-4EAD902B6322', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a7082bb2-e72d-4093-825d-2a7c0f61bb96', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2b119670-7adf-4357-86b0-5589cff82d88', ei.[ID], '04B4F98D-F79D-4A84-9F63-FB5FFAC014D5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fe96f76e-7373-4da0-8eee-1c87203b223b', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c6869ec6-e537-40b3-b27a-fc721ea7be1d', ei.[ID], '31C5FB7D-2FD4-4D32-85ED-2E3771A083E0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '00dd7f85-bbe4-4245-9696-f1ee5cf8af82', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'PK_TaskType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'PK_TaskType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '85939732-9c55-4e61-a10c-ded0d1374b8e', ei.[ID], 'B5D4A231-3F9F-45F8-B1E5-3B0FCCABFE8B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'PK_TaskType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ed2c6175-198d-4ced-8681-a1c57041c956', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'UQ_TaskType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '33377ab4-46b6-42cf-ad2e-0d1c36549bbf', ei.[ID], 'D010DCC4-5E0C-4FE2-BFF4-C35328BF48B0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'UQ_TaskType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fd5bf1eb-e092-4616-ae9a-cd1738fb8780', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'UQ_TaskType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5bb079d1-23c9-40f0-a71a-a9321a429943', ei.[ID], '00619351-6557-42B0-B412-1FC4283CB682', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'UQ_TaskType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e5a55e6b-6f6b-4856-98ab-218f80f8fdc3', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '684ea3fe-6173-4088-a2d7-d57f488078fd', ei.[ID], '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1e9d6d45-2084-475c-83d8-85912bac5c34', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7511aded-b6b9-41da-ab82-e2b0ee637274', ei.[ID], 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3f537a0d-b274-4e56-a182-dbb315e1a855', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6c475309-b0df-433c-a06a-6129349e2f5b', ei.[ID], '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1c8049da-efda-4f17-8cc3-91d90dae9aae', '3418E742-27E0-4DF9-9030-84EE319851F2', 'PK_MeetingLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'PK_MeetingLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e792f738-1699-4b3a-a5b9-d0c3625ed26c', ei.[ID], 'A8F459DE-0ED1-4C98-9545-2070AD4C5028', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'PK_MeetingLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '42bad82e-b228-47e8-b43b-d4ac2e491917', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Meeting', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([MeetingID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'UX_MeetingLink_Meeting');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b53ac17f-a2e9-48de-9a2b-4e78c9da2aa7', ei.[ID], 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3ffbe24b-b5aa-4f80-b1e3-d494af1bf40d', ei.[ID], '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd9b57fd2-5a73-4931-aa96-9aa6de485987', ei.[ID], '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8876535a-a2c3-472d-80a1-4b44416c4380', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Series', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([SeriesID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'UX_MeetingLink_Series');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2f66b816-6053-40c1-9116-121cf51ada27', ei.[ID], '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Series' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ffd26112-d96f-4162-9100-4f7def201792', ei.[ID], '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Series' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '75200a84-0b82-4f45-b4dd-382f5acd8ec0', ei.[ID], '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Series' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fe7bcfa5-ccf7-4c46-81e5-e36feea24214', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ac3f78c8-c7a5-46f4-896a-3564458afc2d', ei.[ID], 'C7DB972B-3CB3-48AB-81EF-AC4F4D9801A1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd71a8ce2-d487-4b25-8a08-cc657e029159', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0c54941f-c0ec-4d48-96ef-2511bc632933', ei.[ID], '8B69C4D1-C536-4063-B775-FBEE891CCA7A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7f4e0a41-feaa-418e-85a7-1b0ac241699b', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0837c470-e958-4386-bc12-6aa9c52157b8', ei.[ID], '8D0D30AE-8449-4921-B155-3EB275E824D1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3908275c-53d3-4be3-b260-f1207591228b', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b7314678-6f8d-43e6-bf84-4a959c01382e', ei.[ID], '228C3AD3-A70A-44AB-8D35-49ACD8450741', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ad028067-08c9-4541-8422-261b867a46d3', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'PK_TaskCheckIn', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'PK_TaskCheckIn');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0bb13904-ead3-4346-ba31-c46207fe2c76', ei.[ID], 'B4B892AF-BAA4-4ECD-A99B-1A34BBB21723', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'PK_TaskCheckIn' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '78e1d044-fd12-4f49-b860-4a429caf594b', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '53f0cd71-57b9-48b7-b714-ff232498c6b3', ei.[ID], '18D0D5BF-D2BF-4647-B0F1-4FB477D4753F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9bc0051b-b4c8-48f4-a8b5-7510d7e8b77d', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '19a31d1b-fce3-4cfe-aa59-8b1f300461d7', ei.[ID], 'D5514B62-2D3E-4552-A46B-1FDF38E80353', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '59ce0aac-f138-441d-a0f5-c33a8f3cf46e', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IX_TaskRiskAssessment_Task_AssessedAt', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'IX_TaskRiskAssessment_Task_AssessedAt');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '62232159-fcb6-44ef-8314-80130b9046bf', ei.[ID], 'D5514B62-2D3E-4552-A46B-1FDF38E80353', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IX_TaskRiskAssessment_Task_AssessedAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a8241552-5063-4f82-b000-efab015fb893', ei.[ID], 'FF6995C4-122E-4146-BB29-05EA29FE0D54', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IX_TaskRiskAssessment_Task_AssessedAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd84c1730-4c9a-4752-ada8-c9f9fdc44a97', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'PK_TaskRiskAssessment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'PK_TaskRiskAssessment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '626d31b3-9b1d-4035-8234-f4164b378c82', ei.[ID], '1BC39B54-2A9C-41FF-B4AC-C213AE224465', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'PK_TaskRiskAssessment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b7d7f111-8515-4fa3-b20a-09a3940a8417', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'PK_TaskRole', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND existing.[Name] = 'PK_TaskRole');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '76fa919d-5a8f-4120-9098-376b7d5e56c1', ei.[ID], '39289AF3-6BB0-4697-981B-8F39C47FEED1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND ei.[Name] = 'PK_TaskRole' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7bce7024-bec7-4b74-8792-df0ff6943971', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'UQ_TaskRole_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND existing.[Name] = 'UQ_TaskRole_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5775087a-4edc-4dab-b786-4b8d2f94d431', ei.[ID], '23A93766-7D80-4B7C-BC0B-EF716E8E97AA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND ei.[Name] = 'UQ_TaskRole_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e9181c95-cac9-4d41-8484-52dae9d289aa', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bbe4dc7c-cee7-4a98-b9a6-cf1be3d5377c', ei.[ID], '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4e88fc48-863a-4690-9c08-7bd5fcd2260c', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '113b4b30-2ab2-423c-8320-329283052204', ei.[ID], 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'aa7725c2-a5ac-44a6-8732-2eb247d83378', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_TaskTimeEntryLink_Entity_Record', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'IDX_TaskTimeEntryLink_Entity_Record');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'da0938d3-5d0f-41ac-b629-7c045edb3a59', ei.[ID], '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_TaskTimeEntryLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '22c84e26-c449-4731-9f53-d0e4b305ee8f', ei.[ID], '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_TaskTimeEntryLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8a30e8fa-1d9d-4e0d-acab-5b6cb1de8275', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'PK_TaskTimeEntryLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'PK_TaskTimeEntryLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e2ce0db1-ff08-4771-be7e-986fb788c50c', ei.[ID], '32C6E1E7-7717-47E7-99B7-5DD4EFD42895', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'PK_TaskTimeEntryLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'df9b54d5-e24d-4798-bfa5-d533d641333d', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'UQ_TaskTimeEntryLink_Target', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'UQ_TaskTimeEntryLink_Target');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '42cbe094-b430-4441-9605-33331d2c7de4', ei.[ID], 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2a9107fd-5bd0-4bf2-9137-b1a21e94ccbc', ei.[ID], '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a2f2a501-8305-454e-a1ac-32d65710743e', ei.[ID], '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bbc7fb0b-97cc-4870-b032-0ea78cdb35d1', ei.[ID], '3D44D5B8-B4FE-4929-8980-7967F79E8E7D', NULL, 4, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd787bb37-05dd-4838-9c6f-89d51410a558', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'PK_TaskTag', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND existing.[Name] = 'PK_TaskTag');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3ca9f7ae-f55a-47e8-9fd5-7fca138c4370', ei.[ID], '133050EE-20CF-45B3-A567-2AA95C0019F2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND ei.[Name] = 'PK_TaskTag' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd28deeff-2766-46cd-8c24-83df0d3435cf', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'UQ_TaskTag_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND existing.[Name] = 'UQ_TaskTag_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dd2c5770-1eb8-46f1-8620-52718459e4bb', ei.[ID], 'C7699D28-7075-435B-8A6F-1912B09A3469', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND ei.[Name] = 'UQ_TaskTag_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '009c280a-58e3-4299-b30d-6801a2e38894', '6615EF77-83F1-49F1-B717-80EC31F77486', 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '040b7822-6c5a-4143-946f-92a871b77552', ei.[ID], 'C885176B-BCCD-4D0A-BDFC-B624394404B4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '18f9f84d-e570-413d-8654-69139e36b7b7', '6615EF77-83F1-49F1-B717-80EC31F77486', 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4aa2333e-a962-4de9-b7f3-ac7b9b55a998', ei.[ID], '4E49C2FD-9527-484D-97ED-2AFE4EE0E3E6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '564cc9f7-f665-4e77-bfc0-e124b8267549', '6615EF77-83F1-49F1-B717-80EC31F77486', 'PK_TaskActivity', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing.[Name] = 'PK_TaskActivity');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '89eecc0a-67f8-4ab0-9155-13dcb5081f31', ei.[ID], 'E5F115D0-A541-463B-87D1-224FB396E4CF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei.[Name] = 'PK_TaskActivity' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ada13c38-dfaf-43c5-9bc3-f99dfb3f31db', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '04fa7300-9c84-4e56-894e-9093f948443e', ei.[ID], '73405DD0-FAD3-4C48-948D-58D729E26521', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c02039f9-325c-4ec8-8e24-d312c7472455', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dbffeb43-98d8-411a-8e38-7e7a12806392', ei.[ID], '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '57d05514-1782-409d-bdbe-e2abb88b6c06', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_TimesheetSchedule_Lookup', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'IDX_TimesheetSchedule_Lookup');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '206c3b9d-8dcf-4017-83ee-54e9033eeb4a', ei.[ID], '73405DD0-FAD3-4C48-948D-58D729E26521', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '97a2812c-3380-49c4-9cd4-cb0c238baa9e', ei.[ID], '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5ffc93d7-d3ee-4f68-b752-c887e300a38c', ei.[ID], 'D5C5FBF0-F90A-48CD-A06E-34CEA9B924FE', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1301b889-c801-4762-9b0f-9701f949e964', ei.[ID], 'F01AC808-CEF3-40E0-8693-CF9CBEB878A7', NULL, 4, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '89f808af-34ce-40a2-8af9-d364a560d72a', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'PK_TimesheetSchedule', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'PK_TimesheetSchedule');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3fe04f9d-0a5d-4ea1-82ac-4229ff2d1573', ei.[ID], 'DCB405A1-7F31-4016-B177-EB813DF88895', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'PK_TimesheetSchedule' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '10539bde-ac1a-4274-aa7d-e13090956250', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '077a016b-eae3-4586-a1e9-412bdc822d10', ei.[ID], 'D5CB2596-C53E-411D-A198-8C71DBBF8745', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '787cefb9-f08f-406d-a38c-62642288d266', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'PK_MeetingType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'PK_MeetingType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '825cf743-0452-45f0-a760-35858d6d428a', ei.[ID], '7D4D4B41-8187-46D6-87B0-A34CAAA744A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'PK_MeetingType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '350e8d9c-5e34-44a2-af75-6479b70d365e', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'UQ_MeetingType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '63e94637-b4c3-407f-b089-fed455be665e', ei.[ID], 'A1F409B1-5577-4B03-981E-7CC316C09853', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'UQ_MeetingType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'de1a6e30-e122-42f3-80c5-4bf630927139', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'UQ_MeetingType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0cf34c23-625b-4869-ae3f-33671916e811', ei.[ID], '8D1BD6AA-FAC2-424D-A25C-24F0D2F965D4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'UQ_MeetingType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '42ffad7e-e48c-415d-9492-99df39f30827', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0bcb18d0-44e5-4692-b949-9ad7795aa11d', ei.[ID], '910020AC-5D20-486C-97FF-846504F38E63', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f8a3a936-2a4a-4664-a641-7e9a607ba4ef', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '40eab528-a895-4fe9-8c36-9591391f0e3a', ei.[ID], '182BF4C0-6850-4641-83A9-C97B8ABD16E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5375e8ad-2068-47c4-b9fe-f3486eb29226', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4e4e5acd-b630-4bcd-b935-4c1d3739dd08', ei.[ID], '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e32d30f8-2222-4111-8b04-68c6ca8cfe24', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'PK_TaskTypeStatus', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'PK_TaskTypeStatus');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '40895c4d-2f7f-429b-856d-d764f2518974', ei.[ID], '164ADEB0-E6AA-4CA4-BDD2-09532549A425', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'PK_TaskTypeStatus' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '175ba76e-348c-45ea-9bfe-c9e1db866467', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'UQ_TaskTypeStatus_TaskType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6a4a8d20-15f6-4b90-9ff6-4cf8a9d3a2f6', ei.[ID], '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c46d01f3-8691-4346-baf8-764853754468', ei.[ID], '6F02DDCA-2018-4F9A-B39E-3F5068D9401D', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '48717522-a09c-45fd-9a43-589087a3f229', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'UQ_TaskTypeStatus_TaskType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1dae964f-fb1e-4312-83a4-ab5ed42e4ff7', ei.[ID], '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '48d61c5d-328a-467e-a769-fdf69a7ae011', ei.[ID], '824E1D6B-5A3A-4211-8A05-0DA2E15499C2', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c7a32627-01d6-4c72-8451-05943500a609', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2c45a217-52a8-4367-abab-4fd30adb89bd', ei.[ID], 'DE230AB6-50C3-47EE-9BD8-761CAAC10A01', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e40ddcc9-acf3-498a-afd2-a5b5ffd47144', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e93e332c-074d-40a7-b1b7-af0db0c88abe', ei.[ID], '1F74F328-548C-418D-AC2B-ADE7CD40907C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8fda38dc-4df0-4ff0-8bf2-7dc6d8c4fa2d', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd383efcb-f237-4aec-b467-28b6fde48987', ei.[ID], 'B075C87D-5E21-4B94-B77A-CC5D2E59D909', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5a41a323-b2e1-4353-86ff-b86baa92f928', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '56ae0ae3-aa90-47f7-9c75-7ccb8e0674b2', ei.[ID], '16B9251A-BCB9-454B-99BC-29CB6C39D590', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '073d797b-2c03-4e34-a8f8-a5bd1858c229', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'PK_TaskDecision', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'PK_TaskDecision');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e7b1137e-6b1a-419c-965e-b3def6095bd0', ei.[ID], '9E1A5E43-07A2-4F96-BCA6-0C47444ECFF9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'PK_TaskDecision' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd496c269-f4a6-4925-a22b-25d4d40b5cf6', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e0ae0cd2-57a3-4724-b3bd-c5440c0f436b', ei.[ID], '9B39D77B-ACEC-40F7-B933-456760238D14', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '79466842-4d42-46ca-95bc-cc0f65f52259', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0e4bc266-7d9f-4a35-ba19-7c6dbfa01125', ei.[ID], 'B2B8967C-A603-4B3B-B56A-2BAE915208FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f7266aa8-d459-4dfe-85f3-0e257580eead', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '337bae14-36ba-4546-a1b8-bfe2ead415cb', ei.[ID], 'F3908C0C-6C75-4A8D-8C7F-38C9535BFFC2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7562c4ab-4d4b-4be7-bea5-8832a2ef5c24', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IX_TaskTemplate_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrganizationID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IX_TaskTemplate_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0dd17401-1c75-47a6-8047-2b41a8bc3e18', ei.[ID], 'B2B8967C-A603-4B3B-B56A-2BAE915208FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IX_TaskTemplate_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c976b855-0c7d-41a0-96c0-17e421b8f0a3', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'PK_TaskTemplate', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'PK_TaskTemplate');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '16e7b789-1141-4019-8c5f-55460cd0cf29', ei.[ID], '94FCEABF-A622-4502-820A-9E1F1533567D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'PK_TaskTemplate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'de77a4e0-be34-474f-989c-f81d612c5a8d', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Primary', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([IsPrimary]=(1))', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing.[Name] = 'UQ_MeetingTranscript_Meeting_Primary');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4272c413-be2b-4024-b2ce-ad81143dd624', ei.[ID], 'B65949E3-963E-467A-BE5F-29BA2AB28B59', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'UQ_MeetingTranscript_Meeting_Primary' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1d455024-eb94-4d7d-a7a4-90699d71c09e', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fb87e40d-a24f-4422-8f88-a78558b8fe3d', ei.[ID], '033E45DF-D452-4846-BF76-537937EEF114', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '798bee99-c314-4607-9bab-02520cbec208', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e33d5dd1-386b-4b89-aaa8-993cfc02f918', ei.[ID], 'C331DDD2-06CC-4DEA-833F-BDAEAFC80DB8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2acf803e-39c8-4808-b6e3-272bc2fc7ced', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_TaskTimer_Task', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'IDX_TaskTimer_Task');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b58083aa-4593-4582-a9cb-89276d21ee3d', ei.[ID], 'C331DDD2-06CC-4DEA-833F-BDAEAFC80DB8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'IDX_TaskTimer_Task' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '20c69be9-4a4f-4e7f-9f0d-1dbb9886870f', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'PK_TaskTimer', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'PK_TaskTimer');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd23581c8-2ce7-4400-a0ee-b421670d8ce7', ei.[ID], 'DEC85961-3349-4F5E-A436-D24FC71EF6FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'PK_TaskTimer' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '869c6bdc-5957-424b-9ee1-f4e38a24e0b6', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'UQ_TaskTimer_Person', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'UQ_TaskTimer_Person');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e5399667-9ff5-4d40-b397-0480b2241fd9', ei.[ID], '033E45DF-D452-4846-BF76-537937EEF114', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'UQ_TaskTimer_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f5522872-798b-41a0-b8cb-8975046795df', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b8dbaa11-c7af-4566-bf95-cce9f5bd9f4a', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ef8717a9-695c-4eb1-ad12-35cf018042cd', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '07aac457-dfef-4730-9f96-bf2b213b817a', ei.[ID], '73883756-7863-4284-8CBF-D406D435D7D1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c881121c-bf1f-4c75-b7a3-092343d139e7', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e64fcc1d-0f2c-4429-b19c-81564a5a56b6', ei.[ID], '251F26F7-3D9F-4B1A-AA82-66C121D54F1E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '49ea4498-1791-4b90-82be-b5f7d869df49', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'PK_MeetingAttendee', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'PK_MeetingAttendee');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9e53076d-cc76-447c-84c9-78b7252d1c0f', ei.[ID], '10EA6D37-2EE3-4233-B36B-0F57DA1CB6A4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'PK_MeetingAttendee' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '778091d2-8268-4191-9a63-20f4f79ca291', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Email', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'UX_MeetingAttendee_Email');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '60144ae8-462c-4168-a4f4-b9331bd2629d', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ba1e0b5c-1069-4bf8-bdec-4e00bf303f13', ei.[ID], 'C29FA445-E38E-490A-B9BB-7F2F5325499A', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd419980a-7062-4f86-b368-ef2d76b74bb2', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Organizer', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([Role]=''Organizer'')', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'UX_MeetingAttendee_Organizer');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ba19a81d-7a6a-4d85-ada6-d54762dd1741', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Organizer' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ca4614c7-518e-498a-8d02-d46b9415a826', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Person', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'UX_MeetingAttendee_Person');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e7346ffa-8382-4a38-96b2-47f078ed46b4', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd6bcf15f-cc63-4cd4-af22-0f0aa80e9089', ei.[ID], '73883756-7863-4284-8CBF-D406D435D7D1', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7751fefa-909b-4497-b149-d5f7e14b0a56', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '892726b6-182c-472f-93aa-fd159a4d8663', ei.[ID], 'F3EC22F4-D9CD-4C05-A31D-84EFDC3D30DE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '16a652ee-a145-429b-9f93-d293e8949210', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3fecb136-b005-4dfe-8b2a-185be739ef11', ei.[ID], '910121C9-19BF-4A58-B76A-491CCE751333', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '604c6542-3214-4dc5-9068-cb4b1a027ec4', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'PK_TaskTemplateItemDependency', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'PK_TaskTemplateItemDependency');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '02f455fe-3ea6-409d-bf27-d60c0238f710', ei.[ID], '6FAC4BFE-77AE-4F46-902B-467ACFFDC4F5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'PK_TaskTemplateItemDependency' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '66ce5b8e-0e21-4ed6-be25-5116b1257494', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'UQ_TaskTemplateItemDep_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'UQ_TaskTemplateItemDep_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2588ae90-d1d2-4bd7-bb43-08588e4b4fc7', ei.[ID], '910121C9-19BF-4A58-B76A-491CCE751333', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'UQ_TaskTemplateItemDep_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '43cd3ed4-5c2b-425a-8bb5-2114939ff372', ei.[ID], 'F3EC22F4-D9CD-4C05-A31D-84EFDC3D30DE', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'UQ_TaskTemplateItemDep_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2f5d16bc-757d-4f6d-a5c1-e4f20dc98970', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b9e786d0-db7d-49a2-b373-b9ca7ac60811', ei.[ID], '467E00ED-F642-4F09-B316-FA6159F7392C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9026f34b-8f52-4059-89ff-6b8b728b3b6d', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '454c981a-dc5f-4630-b066-82872b35e8a9', ei.[ID], '1F36C7FB-F776-4D69-9E39-021E3AA51D91', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd206f4f9-0628-4fd0-8148-b9fd74546fed', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1e8fb897-7fe0-4b60-a057-3c58b61de6b5', ei.[ID], '3B19AD0B-10CF-4248-8036-C185CEF7D16A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '27109ec8-0b40-4527-b168-834270bbc01c', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b1dfc6d8-29ae-4a3c-a346-174f20a75923', ei.[ID], 'A62402CB-1548-41C0-BCEE-2602A6A23F44', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '64fb68c1-0c5e-4bcf-8e2e-166fdf4018e8', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '881f14f4-82b1-47cd-a34b-3f3643d49fdc', ei.[ID], '65C28E8B-D16C-4F3F-A48E-02A18C5F18F7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3915bc74-52ac-4c22-9861-23ec07f2ea70', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'PK_MeetingAgendaItem', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'PK_MeetingAgendaItem');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0423da88-9bef-41d5-8e27-31a128dfbd86', ei.[ID], '85F2793A-4930-4265-BD01-FB35E75FCDB5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'PK_MeetingAgendaItem' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a307a8ce-5234-4fdc-a859-efa4b65dcb6b', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8f602adf-aff0-457b-b8de-7067592067be', ei.[ID], '62E69520-B969-41DA-88E0-58EC3AFA0783', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'edea446b-9900-4aa1-9389-21a53172b311', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bb4279cb-b5a2-4887-8af7-fbd2c2291643', ei.[ID], '3A3DC1EE-3B5D-4ECB-9E63-FB061C37951F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '39b7c5b0-58a3-4c02-8646-c6f1443c3b5b', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'PK_TaskNotificationConfig', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'PK_TaskNotificationConfig');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fc91aa09-3bb4-4eee-b02f-b9ec2a00b1e1', ei.[ID], '9A5D15D2-BF9C-4566-9CB3-127C036A2297', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'PK_TaskNotificationConfig' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6085ad50-eeab-45d3-b95b-70025e1310cd', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'UQ_TaskNotificationConfig_TaskType', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'UQ_TaskNotificationConfig_TaskType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '34f02228-01be-4db0-abc4-21f340f8fe81', ei.[ID], '3A3DC1EE-3B5D-4ECB-9E63-FB061C37951F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'UQ_TaskNotificationConfig_TaskType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'de5754e7-2d77-4d76-8450-add689558c82', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '94cf054d-8e3c-4ce6-8dda-e36ac3dceb2d', ei.[ID], '97D8E900-6AF3-4A75-92DA-1EAA66984AAE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2d4ecc8a-9347-448c-a6be-3bb7d12d9f15', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6b65033d-b80a-4454-b391-bf68f597f36a', ei.[ID], '2E782CEC-CBDF-4FF0-AD79-254E2E2A6C62', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'bb3c22d9-c65d-4433-8aa2-037643df8db2', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'PK_TaskTemplateItem', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing.[Name] = 'PK_TaskTemplateItem');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9bab6c16-9fc0-4da3-a0fc-b0a87895ebfc', ei.[ID], '45CA153F-265A-4AC1-82F3-2EE0F76A0C91', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei.[Name] = 'PK_TaskTemplateItem' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '175fdd67-1486-4124-b08d-e3d0c6baa823', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ArtifactID] IS NOT NULL)', 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'eac8198d-5a70-4706-982f-5ada9470ade8', ei.[ID], '8BDD9F20-70ED-45E6-A38F-F83799AE8F3F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f748408b-e8df-4e01-ba78-9fab9d7c4d31', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'da094087-5a59-4f62-a4dd-efe58626faeb', ei.[ID], '0E7A4D77-5AD4-408A-8331-EE2D6CF84149', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f148bf92-2c20-4a9f-9d7c-b02f0b8ee041', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '06f0b76a-cdf7-442d-be09-bd3e401973e1', ei.[ID], 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e26e3243-39f7-4022-a634-553779026ee0', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4ae4a1d1-72e2-4c63-9d00-07e1f18c459a', ei.[ID], '884AFCEB-89E4-4DEB-91CF-7334AB075CB2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2a4abbee-a75c-438c-9482-78e18213bdbc', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IX_WorkReport_Person_PeriodEnd', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IX_WorkReport_Person_PeriodEnd');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '13265db1-d470-4245-9576-fcd424d0c0d9', ei.[ID], 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_Person_PeriodEnd' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1f35e7be-b023-488a-abea-828b92e48eb6', ei.[ID], 'F8887BD2-78F6-429A-B7BD-F814D4F7A37C', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_Person_PeriodEnd' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7d874c1a-4ee1-4f00-8f41-7cd616b80758', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IX_WorkReport_ReviewedByPerson_Status', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IX_WorkReport_ReviewedByPerson_Status');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '16fd58b7-30bb-4439-a8af-30594b3de403', ei.[ID], '884AFCEB-89E4-4DEB-91CF-7334AB075CB2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_ReviewedByPerson_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c9f0d7b7-4488-4bad-8860-4290b13c4dd5', ei.[ID], '5C7FC965-777E-4B95-8C42-D7372122849B', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_ReviewedByPerson_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a3ad3267-4b59-4d49-9756-a4777fcb72dd', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'PK_WorkReport', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'PK_WorkReport');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e2c9c558-ad56-4cf5-ac09-09578ec82037', ei.[ID], 'D6B740E7-DFA0-4FD7-9C9C-96BDF9182B0A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'PK_WorkReport' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e99f666e-19de-413d-90fc-18b4b7fcab2a', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'UQ_WorkReport_Person_Period', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'UQ_WorkReport_Person_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '697978d3-00af-4b48-adcb-f19ab805822f', ei.[ID], 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'UQ_WorkReport_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '74186497-7eaa-4e10-a99f-e3f4aba7bf8e', ei.[ID], 'BBB95BB8-04AD-4F28-9408-3C8E9773305D', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'UQ_WorkReport_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1ca709d5-2606-4ae9-b24f-c28a5627b833', ei.[ID], 'F8887BD2-78F6-429A-B7BD-F814D4F7A37C', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'UQ_WorkReport_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '87300686-e79c-4e47-9c94-ecf3a361fe62', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '10cd2d7c-e7f1-4438-9fb7-91274a7f55d3', ei.[ID], '64A2358A-484A-4C2A-989B-2687DAA39FAD', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b0ff1876-0cb0-40ac-b262-6d7c8a112a07', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ef6bcb2c-a6e7-4c28-a966-dde3581ae2a9', ei.[ID], 'FC504621-F102-43FA-B6AF-820E0FD0C366', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9b06bca9-cdb5-443f-bb13-088650c506a6', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'PK_TaskTemplateItemRole', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'PK_TaskTemplateItemRole');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4d342df6-7037-42ba-8d81-aed9da4ab1f1', ei.[ID], '36AA7F8F-44BF-4D37-A1C7-E446D7E95094', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'PK_TaskTemplateItemRole' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5611423a-f037-44ed-828f-6cc9d12674e8', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'UQ_TaskTemplateItemRole_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'UQ_TaskTemplateItemRole_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7325e940-a2f7-4f2c-973f-24e31391e973', ei.[ID], '64A2358A-484A-4C2A-989B-2687DAA39FAD', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'UQ_TaskTemplateItemRole_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c7d2558b-4e63-4db3-96f3-ac9f64bdc21c', ei.[ID], 'FC504621-F102-43FA-B6AF-820E0FD0C366', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'UQ_TaskTemplateItemRole_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9533abff-6cdf-410c-9ace-fa1e24f5f478', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_CategoryID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CategoryID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '06bd413b-2244-4a4b-ba62-6d527e2d9bc8', ei.[ID], '4E328156-A0FF-4D3F-8C01-C75B89F235A6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CategoryID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '92f65545-714d-41da-9d9e-acc6cf738ac0', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a2d5396c-7c8b-4681-bbf6-651c983ed90f', ei.[ID], '0259C564-2DFE-480B-9075-3FD4C71FA46C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f99d1d0f-3e38-46a5-b840-5c6bb91965a0', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3231004b-5d87-4137-bc7b-922fb9288099', ei.[ID], 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd34153b9-7b86-44fe-a2cf-a76a63e7861b', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '842382c8-9280-499e-9451-f88be8462e0a', ei.[ID], 'D419FC58-9802-454E-8D34-1DFAEBEE7DF4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e39be8bf-5b3e-4417-a8cd-b1dcf207f6ba', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0391e052-4edc-40ee-9068-4e7f7dddba79', ei.[ID], '020F4305-A70A-44EA-B5DA-7242434E2297', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '68c86c63-767a-48c7-ab53-29760905b795', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1cd75248-014d-4f4f-9168-9210adfcb75f', ei.[ID], '70558CBD-0D69-41FB-A453-526878CD83D0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '82e7e447-b89c-48a7-b6bd-fefee776c60c', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '18854bf5-1159-42da-8e99-fc64c2305579', ei.[ID], '7EA597ED-DA32-4CBC-A774-AD5E1986586A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '77d5f0f6-5d92-4930-9eb2-bb446117a29c', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IX_Task_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrganizationID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IX_Task_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f983c1b1-b726-451b-b445-9e7402ef16b6', ei.[ID], 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IX_Task_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '123d7023-ae30-4472-9d23-9b42d9b2a5ab', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'PK_Task', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'PK_Task');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b48fd5b1-8620-434f-a0ba-500cbbc9459b', ei.[ID], 'B8AD1F96-886C-4903-8D8D-FBEBB27BB506', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'PK_Task' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '401f8b0f-b46c-431e-81f1-605be9dbd511', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'UX_Task_RecurringPlaybook_Org_Period', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([RecurrenceTemplateID] IS NOT NULL AND [OrganizationID] IS NOT NULL AND [RecurrencePeriodKey] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'UX_Task_RecurringPlaybook_Org_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ec59432c-4444-4653-b697-4d9d2f2f77fc', ei.[ID], '020F4305-A70A-44EA-B5DA-7242434E2297', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'UX_Task_RecurringPlaybook_Org_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3aff1470-fb82-42fe-a2f9-e41bea60e821', ei.[ID], 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'UX_Task_RecurringPlaybook_Org_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '19e9ccc0-0089-431c-8ae2-c9b743475659', ei.[ID], '7D7DBFB9-615B-4E6F-AB3B-9F9CEF8FBD0E', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'UX_Task_RecurringPlaybook_Org_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '17ebd979-01a4-4ad0-9909-d00b9c06ec88', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9171baa6-8c8a-45af-a372-1445646c1ec5', ei.[ID], '926DE279-27FF-43D5-9F02-CB5C8CB25ED5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f3a0692f-3470-4458-bfe8-faa625f145c4', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c0a710c9-ed92-4149-9241-8c38572ece6e', ei.[ID], 'BFF49CE0-1E51-4F11-9D1D-CB1C1D014AD5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5320f7ac-c578-4602-ae7c-42ab981a0008', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '185f3456-5067-4699-91d6-d6e45368ce90', ei.[ID], '1B0590EB-D333-46E2-BA4C-2328430FD472', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2ad2af3e-50be-4475-b9b4-3a911e86828c', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'PK_TaskComment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'PK_TaskComment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b5668a61-ab3e-4952-8f3c-b998bbcaad14', ei.[ID], '1D9BA99A-0CB9-4A1B-A1A9-3D4DE2324CDE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'PK_TaskComment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6ca70a3a-d6eb-4665-bea6-4be50dc4226c', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'aee2445e-40f4-4420-ac0f-d95d244c3e60', ei.[ID], '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '87dc5990-6a40-4b86-a817-57f27a9e486b', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8873ca02-906c-453f-aa17-b5d3e2dc7c7e', ei.[ID], 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4e0f183a-e7a1-4b62-ae8b-b24526f38143', 'B92E802C-5C1B-486D-B021-03E47069502C', 'PK_TaskLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'PK_TaskLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '53ea0a26-7ab8-4ecb-ab15-8221e121df54', ei.[ID], '99B41590-910A-448B-AD24-1E0F5585DA26', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'PK_TaskLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fa6558d4-ac10-46bb-8c82-3c8818682670', 'B92E802C-5C1B-486D-B021-03E47069502C', 'UQ_TaskLink_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'UQ_TaskLink_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6ae78c9d-8541-4c20-8510-7374ae5504ad', ei.[ID], 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'UQ_TaskLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '09c8b27f-7112-4140-bd87-808cf5a2da99', ei.[ID], '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'UQ_TaskLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '899749cc-ea00-45a8-a231-c11b76aed29b', ei.[ID], '820857F0-CB09-4EBE-AC47-145B55F61814', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'UQ_TaskLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd9b6c5e9-1cd3-4b78-8d29-90a5a57f1fec', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'PK_MeetingAgendaItemType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing.[Name] = 'PK_MeetingAgendaItemType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '498452e4-91f0-4d7d-834f-784d4f5085c3', ei.[ID], 'FA6CBF53-2A76-4A3F-9B1A-AE765E74CDFF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei.[Name] = 'PK_MeetingAgendaItemType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a0612150-bd0b-46d1-9682-9d1dd31caf56', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing.[Name] = 'UQ_MeetingAgendaItemType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '42db784c-c522-4c19-93da-3a01ae8b9df3', ei.[ID], '331177A0-9B29-4AA3-8940-6EDF14AA1048', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei.[Name] = 'UQ_MeetingAgendaItemType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2be683c0-b3ef-442d-a7d2-cb9ab6c04c00', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing.[Name] = 'UQ_MeetingAgendaItemType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8ff35ab6-75c6-4e9a-9913-27ce0c45e3f9', ei.[ID], '678F782D-06C0-45F6-88A8-D2E762610CB1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei.[Name] = 'UQ_MeetingAgendaItemType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cab7205f-700c-488b-8a2f-a5ff47645265', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b2854ada-fe21-40ee-9feb-43bb00cb025d', ei.[ID], '384549E1-5DDD-481C-A809-862C39893966', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ff79ddd7-0f67-4098-9a73-0350f879477e', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3c3ca6e4-9636-4846-ba3a-0c2bdadc129d', ei.[ID], 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cbac98fe-45e3-444a-8456-da6ba51458a9', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6698ca31-41e1-4cfa-826d-54690ca6dd54', ei.[ID], '690C2A28-5F12-47DE-8580-12E6F0990EC7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f26cf7e4-00fd-43d7-bcc7-258f4492cc17', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8bf2d47e-0fda-4d94-b073-e1e51c822269', ei.[ID], '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e232defa-43c4-48b6-ac7c-7144992ad9ef', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_ScopeRecord', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ScopeEntityID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_TimeApprover_ScopeRecord');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c1b2b76e-0d01-4737-a6b4-1d9c2c570972', ei.[ID], 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeRecord' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9679379c-c1f7-44ed-b044-fb57f414bab1', ei.[ID], '96BC903C-08E1-45AD-8A02-4078F80383D4', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeRecord' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'efdf5482-2d0a-4dc4-9728-855f712539a9', ei.[ID], '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeRecord' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '894a9521-caff-42b4-afe7-a1f7eecf6c9a', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_ScopeTask', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ScopeTaskID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_TimeApprover_ScopeTask');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1f7175ee-5eb6-4fa6-a115-b6492609869f', ei.[ID], '690C2A28-5F12-47DE-8580-12E6F0990EC7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeTask' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7533a446-8474-4f89-acc8-167356b62839', ei.[ID], '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeTask' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f1ce6da4-edac-4dad-94e3-56d79fd23a56', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_Worker', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_TimeApprover_Worker');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '673ab8e8-31f3-4385-9ca7-417c3f60745b', ei.[ID], '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_Worker' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'eb317b34-324d-4a1d-aeb4-0cf6f6eb1dad', ei.[ID], '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_Worker' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '745489f9-37ac-45fc-97a1-49187a08afa5', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'PK_TimeApprover', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'PK_TimeApprover');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7269ff6f-75b6-45b6-ac35-ab4d5b94da39', ei.[ID], 'EFB188D4-046B-4904-B1CC-7CE66B6AADC2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'PK_TimeApprover' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6cebf4b0-ce9b-4dba-92e8-3fc14aa4019c', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'PK_TaskDecisionOutcome', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing.[Name] = 'PK_TaskDecisionOutcome');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e45ea495-a52f-4953-b781-f2d3a3b8727c', ei.[ID], '062009D5-6662-48CE-8DB6-EE9B68EF38C2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei.[Name] = 'PK_TaskDecisionOutcome' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6ca704c7-916a-4277-88b7-b50337980bdb', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing.[Name] = 'UQ_TaskDecisionOutcome_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9bdea618-79a4-4de5-80ca-8f3c9a2573ca', ei.[ID], '1CCF7E45-4E05-4621-ADE8-DEC702A85F30', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei.[Name] = 'UQ_TaskDecisionOutcome_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '56291bf9-e14f-405f-99a7-153cebba2d0f', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing.[Name] = 'UQ_TaskDecisionOutcome_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b8a6abb8-c8bb-40e8-bd67-ef21bd1e9b3b', ei.[ID], '13307CB7-4C4C-49B1-9DDD-BC6BF31D5AA2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei.[Name] = 'UQ_TaskDecisionOutcome_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a4fd816d-0ed5-4804-800e-4678cd1a375e', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1f13de79-e6b7-4d75-95ba-59b4b876542f', ei.[ID], 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b0bea186-b19f-42ee-95ad-126a4dda898a', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9e7c9fca-29c0-4a33-9d94-da7103079fd3', ei.[ID], '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c5ae7fe1-3d8e-4428-8042-def00362897e', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_TimesheetLink_Entity_Record', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'IDX_TimesheetLink_Entity_Record');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6992fe38-8a07-4ec9-a3c4-37bd3a04b7b8', ei.[ID], 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_TimesheetLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1d787189-24b9-41e1-ab74-508e1339005c', ei.[ID], 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_TimesheetLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fdfc7545-0cc4-4f4f-af70-6cb22be0d28c', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'PK_TimesheetLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'PK_TimesheetLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8805f101-321f-4fb9-bf99-99ea77ac21dc', ei.[ID], '008647C6-3662-4DF7-8897-C6A98C0C5330', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'PK_TimesheetLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6e1ef7b3-a7d5-432b-8214-0c4d30965382', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'UQ_TimesheetLink_Target', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'UQ_TimesheetLink_Target');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9311fec3-cca5-4e18-9bd2-c4c91c64a450', ei.[ID], '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b57412bc-6725-4e20-bc32-023c00981210', ei.[ID], 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '585c41d7-c5b7-43c7-9428-68710cd607e8', ei.[ID], 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0b24cc95-12f4-43a8-8302-c8f6059fa0e2', ei.[ID], '2EA93151-5257-4972-BE84-6CB41D3541D8', NULL, 4, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '95666206-8bcc-48ac-b8a5-20b71ebebbd0', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '57add372-2543-4a85-8952-337562c527dc', ei.[ID], '974D8B4D-A629-442F-B2ED-F257BED9A76D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9c46a898-d4d2-4412-bc65-11985745e83a', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '55cb8659-6975-4d5a-94d6-882f3c9e201e', ei.[ID], '764C5E86-EC9E-4A51-BE4A-C9FB68BFF4AB', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '89f8ad1b-ce69-4d2b-bc64-aa771191d6b3', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9c3ad71b-58c7-4a45-bbac-342fdcbbc92b', ei.[ID], '15E79801-5CB1-463A-B7F3-DC95C99D58E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '29be44bc-8e13-416a-883b-9b32c1726507', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c88b80e9-c775-4686-b203-52cef9362547', ei.[ID], 'E74A1A70-6545-48B6-939D-DCFF634C18E3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a8cabbc6-9678-45ee-8a82-37dc358686d4', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'PK_Meeting', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'PK_Meeting');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c4c10a05-8d85-4096-a217-1b48ea2dfb77', ei.[ID], 'C83AFDD2-03D6-4B09-9AE7-6A3E806B254E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'PK_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '23ab86ad-49e2-4ee3-b4e3-e5a9edcacd7a', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'UX_Meeting_Series_Occurrence', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([SeriesID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'UX_Meeting_Series_Occurrence');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '13d5e80b-f559-4c10-842b-b2b2f77d00b3', ei.[ID], '15E79801-5CB1-463A-B7F3-DC95C99D58E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'UX_Meeting_Series_Occurrence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c775e20e-9f49-46a1-a987-e5915bb3c69d', ei.[ID], 'A5DFB76C-7839-474A-B9DA-A7E5EC9080E6', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'UX_Meeting_Series_Occurrence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9b152193-a283-4db5-9336-0dba4a7dbadf', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ebb72b4c-4ef1-46b4-becb-621f1be169ce', ei.[ID], 'D7C0EEA5-0AB9-429C-A21E-B3B9D8E7161E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b1d69c17-d553-4588-a3d6-a42b40e47daa', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '188824e3-7585-4973-b002-a2bad739063c', ei.[ID], '74C73051-9DC1-42D9-ADD4-95469FE48087', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ecd4afb1-e2b3-4767-af48-450effc18ca3', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IX_WorkReportItem_WorkReport_Sequence', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'IX_WorkReportItem_WorkReport_Sequence');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cb2ee6ac-fd6a-4966-b790-2549ed95b3ec', ei.[ID], '74C73051-9DC1-42D9-ADD4-95469FE48087', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IX_WorkReportItem_WorkReport_Sequence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '716117bd-0a97-48b3-8ba1-c05550fcfe00', ei.[ID], '60CE469E-CC17-49B0-9C68-4C53887F0B86', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IX_WorkReportItem_WorkReport_Sequence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e2a50072-6241-4f53-afbc-3aa5ddf6618b', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'PK_WorkReportItem', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'PK_WorkReportItem');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c2172fb7-aa81-4131-a4e5-300de367485f', ei.[ID], '273826B0-2B87-4A25-A69C-4FB46312B01F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'PK_WorkReportItem' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'de2c99d2-162a-4878-9feb-f9b064ecfa17', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '03c60a18-b824-407a-8583-59df61da71e8', ei.[ID], '66BD853F-28CA-4592-8409-C114EFB477A2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e56e82c5-e2f1-42b7-afcf-a5782f617b8e', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '16d2d497-ed3d-42f9-b1dd-bf53132503df', ei.[ID], 'E1E634A8-E437-4CF7-9C01-9272A0FD5C35', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1a34a2e7-1b0c-45a6-bce0-6b789f68b544', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'PK_TaskNotificationLog', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing.[Name] = 'PK_TaskNotificationLog');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f4601266-2155-44ac-bcf5-b4021ef80b7a', ei.[ID], 'E59D0690-163E-433C-B408-DF6AE4EC4747', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei.[Name] = 'PK_TaskNotificationLog' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fbcd602f-5407-4c96-b5a9-537f17a528ed', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0bb7e2a0-3f6f-46ab-8897-f6f64fbcff55', ei.[ID], 'D472964E-4AAF-44E6-A01A-E2A92AAA44DA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'bf9fb019-7ca4-4e19-8697-cddc4792bc70', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5fc549f9-7e2c-40d8-9333-57253ffbafc4', ei.[ID], '01494276-140C-474D-A810-56C05F06B47E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cb58058a-6c16-4b1f-868b-b944dd6d15e8', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '61b6e177-7a05-44b3-902a-64e5fb4b8a04', ei.[ID], '0B8E91BF-8429-46C3-ACAE-D930B6C032E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5d4ee5c5-51d7-460a-ab6a-d38048978767', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '732fb089-b195-4269-b0a9-f7549238805b', ei.[ID], '8D982A22-F541-479B-AD71-E30667F21E32', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9c790cc5-ac18-4f7b-a5da-f39c21c4a31e', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'PK_TaskAssignment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'PK_TaskAssignment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '716769f0-e635-4f5b-823d-cbf22071b47a', ei.[ID], '7FFA1073-B7A2-46DF-A943-D10DA3673C9B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'PK_TaskAssignment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ba523c2a-06a7-475e-92a2-138375dca7c9', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'UQ_TaskAssignment_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'UQ_TaskAssignment_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '73238ab9-9f28-4c9b-b960-e469e627bac5', ei.[ID], '8D982A22-F541-479B-AD71-E30667F21E32', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e65afcbd-c6e1-400d-a9ba-90c103b281b6', ei.[ID], '01494276-140C-474D-A810-56C05F06B47E', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd3b70def-3a1e-4e37-ac71-c20f890bbcf3', ei.[ID], 'A88CB22D-56CF-4506-9AC0-22DD89C7481C', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ed99e50c-2bdb-40af-b9ce-690d237e72e9', ei.[ID], '0B8E91BF-8429-46C3-ACAE-D930B6C032E8', NULL, 4, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8f00f6ca-4f54-41d6-bdb3-4f713796a274', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3b95c4a2-01aa-4d28-8859-32f8ce173c49', ei.[ID], 'C729C24F-EDCB-4A72-AE37-C5B3399D1126', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c54357e2-6ca8-4b48-809d-bbf83c333399', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5c30c774-d6e6-4787-a55f-8cf8df9d6461', ei.[ID], '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4b33f852-7416-47c6-b731-5b971f67cccf', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4dda3e16-948d-43b6-928c-57319ae90016', ei.[ID], '27389469-CC0E-4958-AF50-E3C7181545FE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1f72140a-c31d-42e6-941a-5b745dc3cd67', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'PK_MeetingSeriesAttendee', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'PK_MeetingSeriesAttendee');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd88d8919-cfc6-434c-b384-25de3e3e30f6', ei.[ID], '267EF6C9-58B0-4271-B942-E68B732E0BBD', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'PK_MeetingSeriesAttendee' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2be2e929-4aa8-42b3-a70c-f65fae0f9e3d', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Email', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'UX_MeetingSeriesAttendee_Email');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1bce4b8d-33f4-4476-a6ba-742cfd08ae61', ei.[ID], '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '455c5b64-c637-47f8-802f-52fbf854e9b8', ei.[ID], '45DB4CE2-68BF-41E7-AD0C-65B44BC5CE97', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2f547732-d756-4a21-a56e-78bfa91366a8', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Person', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'UX_MeetingSeriesAttendee_Person');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '81c3c95f-aea9-49b3-9f3a-d58e80780df4', ei.[ID], '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '454985e1-4d03-46c5-8a5f-0f041e37c869', ei.[ID], 'C729C24F-EDCB-4A72-AE37-C5B3399D1126', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '604ec864-4a3f-46bd-b743-8143af69c613', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bc8e043a-16ed-43d2-8cd9-42bc1c15c096', ei.[ID], '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3651ec06-5c5f-495d-a7b4-3ca608c6bfb0', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '43aef30c-76bf-4c44-afe9-61dc7da8c907', ei.[ID], '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '25b68e8e-b58b-48c1-9677-83eb4bc82399', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fe836c8a-0f36-4824-af15-3f3c22c737b7', ei.[ID], '27604C00-3920-4C53-A0A7-182421DB2D65', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e0c02926-328c-42bb-89f6-e0014d228aad', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Person_WorkDate', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9f91122f-a15c-46e5-ba5f-c9cccbcce09d', ei.[ID], '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ad9b8db3-fb80-4288-9407-d31434194215', ei.[ID], '74D80D59-9934-4656-BD13-3D919F088ACA', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fdead6ee-bc0a-41f7-bb0e-e802dd61c6de', ei.[ID], 'A4B7B796-99D1-4283-BC8A-94F6DCD24F4F', NULL, 3, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'daa35782-e51f-4070-ba83-c7583a74ae72', ei.[ID], '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 4, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cb54a871-1769-4c59-917c-b83fe5c554da', ei.[ID], '6E75E4AB-B38B-42CC-8958-AF5D1BC5313C', NULL, 5, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 5);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2350c135-fd3e-4ba8-8423-098345d15930', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Task_WorkDate', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9ac1cb62-708f-4774-bbc3-b006dc995abe', ei.[ID], '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b1e296ff-38a7-4748-aaa4-e9d4b4d1073b', ei.[ID], '74D80D59-9934-4656-BD13-3D919F088ACA', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ae415a4f-1638-4911-a4bd-868b73e9d9d8', ei.[ID], 'A4B7B796-99D1-4283-BC8A-94F6DCD24F4F', NULL, 3, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4189b40d-9a4b-4d94-a925-34e96e009bc9', ei.[ID], '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 4, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a3075d6b-7cd1-4c7d-80d5-6d92ed97251a', ei.[ID], '6E75E4AB-B38B-42CC-8958-AF5D1BC5313C', NULL, 5, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 5);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8593d662-93e7-4af6-9295-d4e55ca18191', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Timesheet', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([TimesheetID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_TaskTimeEntry_Timesheet');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7e8a04d6-e288-477b-82fe-6f5ad941fade', ei.[ID], '27604C00-3920-4C53-A0A7-182421DB2D65', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3f5b1a85-d6b2-46b6-8cc0-cc280ce03cdb', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'PK_TaskTimeEntry', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'PK_TaskTimeEntry');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6c4c9e82-5d77-415d-be33-7540b9b27f6e', ei.[ID], '11176EE4-DE36-49C9-97AE-854962530DC8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'PK_TaskTimeEntry' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1c11c28f-b5b5-436d-a19e-802a6a63febe', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '59d8dc92-f6e6-41df-8413-02259eca044a', ei.[ID], 'E2740C12-01C0-4F86-ADA4-F0CEA1180DAC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '646ec7b3-0d03-410c-aa86-efdf78c19438', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fbf9ad33-86bb-477a-9ae5-c0d7bf173757', ei.[ID], '34A075FF-EA19-4045-89BB-8FE767ECDBF6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '831e4d1f-c278-4656-bf31-45e53a896a8d', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'PK_TaskTagLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'PK_TaskTagLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6797de24-2512-417e-8f0b-4feaf894830d', ei.[ID], 'B0210863-91B0-4B0B-A277-F5B2F85FAC80', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'PK_TaskTagLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2e971d1b-b2cf-4805-8485-e5f2e81f8867', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'UQ_TaskTagLink_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'UQ_TaskTagLink_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5a87c8af-f144-40ee-bedc-0c14e2d6bd47', ei.[ID], '34A075FF-EA19-4045-89BB-8FE767ECDBF6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'UQ_TaskTagLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8afe9b11-dcc7-493e-859a-7b6e1b283399', ei.[ID], 'E2740C12-01C0-4F86-ADA4-F0CEA1180DAC', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'UQ_TaskTagLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c20514b7-bb8c-47a6-81ca-e330b8bea3e7', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd8e8b3a0-3941-4f7a-8a5d-e9d605b85ac6', ei.[ID], 'C5D5C45E-61C7-45F9-AFCE-2A9798F84AA2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fff57a19-1b11-4ce7-91b9-4491f25bb3f1', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '00c9240e-5cb7-4fc4-b75b-75d71ff5802e', ei.[ID], 'BC31C246-345F-4A54-8C9F-A09F01295492', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '572677c3-2c25-4493-befa-5e5a356ba34f', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_Timesheet_Status_Period', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'IDX_Timesheet_Status_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e50956ef-44e8-491a-b982-e66b4320d40d', ei.[ID], 'DCAFD61E-A2F4-4D42-819C-F37B9638CF35', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_Timesheet_Status_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a9156979-6d16-4282-98d2-1c6a7a1f94a8', ei.[ID], '4EB77AEA-41C5-4FAB-BDBA-0D15C5AE3101', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_Timesheet_Status_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f67d8a01-459b-4fe2-9d8e-373c75b641d6', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'PK_Timesheet', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'PK_Timesheet');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '14f1a063-7d54-40fd-921e-e8b9705b43c4', ei.[ID], '5BB85555-0B3C-4A59-88D5-C9308CD72A46', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'PK_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ebd591c5-b262-4d1c-b6a5-36e6a1521e0d', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'UQ_Timesheet_Person_Period', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'UQ_Timesheet_Person_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '30d12d3b-ba05-4fba-b9cd-88972808b869', ei.[ID], 'C5D5C45E-61C7-45F9-AFCE-2A9798F84AA2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'UQ_Timesheet_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '515e76e7-50e8-4805-917c-0b26ae26d1ef', ei.[ID], '4EB77AEA-41C5-4FAB-BDBA-0D15C5AE3101', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'UQ_Timesheet_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bc0b1804-a37c-452c-818b-c74e8ced083c', ei.[ID], 'F6C58764-9078-4AC5-9F88-B7F3685E2AAE', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'UQ_Timesheet_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);

/* SQL text to set default column width where needed */
EXEC [${mjSchema}].[spSetDefaultColumnWidthWhereNeeded] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to sync 4 entity field value row(s) for entity field ID 1EB94D6A-4B9F-4D56-B3BC-DE310B093445 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1013D846-3BA0-4500-B372-0638E49EF333';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='DF535442-3010-427B-B71A-F934E066EF84';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1ED12BF3-A046-49FD-8139-C5C6D0753464';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='7C330526-0A41-448C-BCFE-4859A63C81EB';

/* SQL text to sync 2 entity field value row(s) for entity field ID 0241843F-271F-4EC4-88BF-0DD8D7AACA46 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='2DF122C5-5621-497A-B62C-1E010C2EF5BA';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='12C1C28D-B126-4AC7-B948-F19D345ABDBD';

/* SQL text to sync 3 entity field value row(s) for entity field ID A0F5F602-1388-4C16-9B16-2B597449C880 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='9C0A4C95-6D8B-4D1F-8240-4429DD75E3CB';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='E4C86FB0-C3A7-4FBE-9268-291708734252';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='F0590C92-348C-40DC-8AB9-7B3991A433CA';

/* SQL text to sync 4 entity field value row(s) for entity field ID 73B9B79B-BDB8-479F-8DB1-4677DA98F85F */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='0F7ADB8A-27F4-45B5-9CE4-9B8441FF54ED';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='83D181DB-A0AF-412A-9A74-922E5086C460';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='AE1EEB3A-87AB-4F74-9F8D-C56F1098D625';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='9AEF775A-FEFF-421F-AAA8-9E8DE6FC3088';

/* SQL text to sync 6 entity field value row(s) for entity field ID 1AFF37CD-ACE0-4E81-858F-E099A19914F6 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='50B0D32F-7DDE-427A-A8A9-A33B7956A8DB';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='BEE1F983-AA89-459F-9387-7B379E40907F';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='FBD039AF-FC15-4FEB-B4C3-087FBFC7B346';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='16AEB99A-F2B2-408B-9A3C-3D24D1E7B18E';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='13B75FEB-9C24-4866-A6C2-080B682AE086';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='8EFBC57C-D2BA-448F-A614-155303F719C9';

/* SQL text to sync 4 entity field value row(s) for entity field ID 31D45B39-D108-48F8-B956-C938D098D85F */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1397CA30-2DED-4B59-9735-FE6E9B726447';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='31FE8BA0-B102-4C9F-866B-A2D7C7FFD16B';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='55AF678C-5FBE-4947-B659-D446B4AF7938';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='4AB9AB95-3864-4F02-82BB-A58192FE0309';

/* SQL text to sync 2 entity field value row(s) for entity field ID D2E8257E-A25B-4DB2-AD31-11580E9C4F95 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A49CB6B4-A540-4871-A898-48BF5DEF1F53';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='01CAB17D-6ABA-4B75-AFB4-CB616449451D';

/* SQL text to sync 5 entity field value row(s) for entity field ID 8AD0134D-2F51-4FDD-BAF2-4FE7CB8F8F82 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1173DF07-4C7E-4F5F-B2EC-A19B473DAB36';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='FF4FB037-6572-48C2-B88F-8676A49C874A';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='EE2AE9D4-43FD-49CD-A68E-BE20DBF0C6AC';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='F7767307-FD6C-4F40-B083-C8F1EC1B56FF';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='D15DA97E-9AFB-428C-83CE-D8F954B7175C';

/* SQL text to sync 2 entity field value row(s) for entity field ID C1D21AA8-11E7-4A36-879E-5055DA726FE0 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='75B27ACB-B3D0-4C96-A4E1-A043A2CA4F4A';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='C2C19A9C-99B5-4658-810B-827D54514B5B';

/* SQL text to sync 4 entity field value row(s) for entity field ID DCAFD61E-A2F4-4D42-819C-F37B9638CF35 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='7C83F162-21A1-441F-B322-3A474C9491BD';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='82AE3360-A5B5-4485-9410-CA14F79AFA44';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A75AA577-37BC-4B42-90E7-ED43FF91BC78';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='6476977A-F0DD-450C-9E82-91CF26D60DB4';

/* SQL text to sync 3 entity field value row(s) for entity field ID C0ACE054-8F8B-4E8A-9130-279BA291A5D6 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='13887626-90F9-4655-B663-7AD1873618C0';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A7D7DC55-AB4B-4589-A46D-14EBBB4B48ED';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='0BE05059-2F86-43B8-B6E4-D0A0222B4492';

/* SQL text to sync 4 entity field value row(s) for entity field ID BEEAD1D3-223D-44E7-B3C6-F4EC0B41EF1B */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='0DC579F4-9344-4965-B699-B7AA3DFE79FD';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='FF694A0B-2075-4723-BDD4-686445F3AB62';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='B885B238-08ED-4D80-B4A5-F2C5DA8228B3';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5953629F-82AA-46FF-9F8C-A8083ABDE96D';

/* SQL text to sync 6 entity field value row(s) for entity field ID 54779B4A-7EE4-4D06-AC1F-1AF4EDA94EE4 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1A7F4605-2041-4832-B910-6F4D406792D0';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='36FD3591-FC42-4BD8-BDDF-68780CBB7AF8';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5AB7E030-03AF-4877-80D9-976822FA269F';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='9910FC24-763A-4060-B78C-DB7EF2A35797';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='7D1DEBBB-29A2-49B5-94C8-41A7BEB1309A';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='F15309CD-2E73-477B-BCF5-6C8EA5B6C74F';

/* SQL text to sync 4 entity field value row(s) for entity field ID 062734FE-AC90-42BB-B3BA-09FDA28A517E */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5F1CCD70-1333-4753-B13F-70821662790B';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='942CDDF9-F28E-4AD6-9A33-540E15A53F47';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='2771390D-69D9-4120-93BD-7CBDB2C5ED29';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='3DBFF4A8-79D5-49A8-BCE4-AE0E191D4096';

/* SQL text to sync 5 entity field value row(s) for entity field ID D54A48C4-278A-471D-B4C8-9A5B4C2CCD14 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='FCD49D08-E972-435A-9EA4-EF726CD1D422';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='8883FC1E-19FE-43D1-8E43-A9FAE0318729';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A24C53F8-A0AF-407A-AEE7-50424364E1F6';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='7DEBE633-32CA-46E0-B65A-CB7E8BE63BF7';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A8E1256F-C5E8-46C8-8B2E-55616F2F031F';

/* SQL text to sync 3 entity field value row(s) for entity field ID 621DACE8-6B57-4A39-9A9F-25BE8EA57A5C */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='2D7A9B0C-E48A-4A35-9B5F-FE92F168171B';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='F0A5281C-6269-42F2-BE2D-E763567893C9';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='C5C8B4A6-2214-4FA7-B641-2550FEC393E7';

/* SQL text to sync 2 entity field value row(s) for entity field ID CB39F3E7-BE6E-453C-A089-409076E50D53 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='55AB7578-485E-4125-A0A4-E4B05FD4B007';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='2EEF9420-3DAD-43D2-B122-D8AC6D1549C3';

/* SQL text to sync 2 entity field value row(s) for entity field ID 1290ADBA-E74C-4C38-9BD1-3FC468FC343E */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='47E4D1BD-7BD4-4EEA-B491-EE480370C889';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='23F19B93-BB7C-4637-AD81-1A47609AE446';

/* SQL text to sync 4 entity field value row(s) for entity field ID 2EA93151-5257-4972-BE84-6CB41D3541D8 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='EA3D3016-EBD1-4E4C-94ED-EF996514230D';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='C731A73B-C7E7-4A38-A979-01550B305872';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='308CE7C0-5108-4FFE-9AB2-25A7CEAF2E51';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='422D0A4B-6E93-42C3-AC01-73AED562C6B0';

/* SQL text to sync 5 entity field value row(s) for entity field ID 3D44D5B8-B4FE-4929-8980-7967F79E8E7D */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='32792CA1-BB61-4BC1-B627-FDE08BCDE748';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='B08CCC00-43D2-4582-BCBD-5AB274D045BA';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='6E6946EA-EC62-4A62-92BE-9EB7F6744C6C';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='9AC28AD0-0824-4326-A764-25E4448B75FB';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1FBAC371-F9D5-4389-9015-23E68E667F9F';

/* SQL text to sync 4 entity field value row(s) for entity field ID 8A2BE0BF-64C1-4429-A821-8C8213FDC3C5 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='13852A60-9A05-43C8-912C-D6807380368D';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='ADB4881E-62B3-4577-9B7B-F95D822B7D61';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='15F9974A-0B7A-4615-AA45-708E271149B7';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='6EDF9D40-3007-43C4-A3B5-A82B056AD0F8';

/* SQL text to sync 3 entity field value row(s) for entity field ID E423A509-1F64-48D0-A6C9-E40FCAABBC39 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='73EB2C1E-7E5D-4133-935E-6ED0A1CDE9D8';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='F3147050-847B-4245-ABB8-977E64BF72BF';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='110A599E-D733-403D-9095-A99030EEB2BF';

/* SQL text to sync 4 entity field value row(s) for entity field ID 3030C13C-E3DF-45F7-BF41-5237C6D30717 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='BD23D982-0C79-4E11-8552-BA0509571200';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='C98FDD7A-6662-4473-8C89-C9D9874D5A06';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5BC312AB-4363-4ADA-B72B-AD2ECF152B0E';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='29903903-4000-4571-AE77-320EDA42AADA';

/* SQL text to sync 2 entity field value row(s) for entity field ID 17E6CE8C-7E00-4637-ACA6-32D507C97096 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A4808995-38FB-4AB3-96CF-1DC4FCC5649A';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='67B20B88-C4B2-40A9-8738-A86AF50A7620';


/* Create Entity Relationship: MJ: Meeting Providers -> MJ_BizApps_Tasks: Meeting Series (One To Many via MeetingProviderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '328a7581-398c-432b-adb2-ae27abdb49a5' OR ([EntityID] = '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9' AND [RelatedEntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND [RelatedEntityJoinField] = 'MeetingProviderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('328a7581-398c-432b-adb2-ae27abdb49a5', '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9', '02B53C81-832E-428A-8CE8-493189EE4B28', 'MeetingProviderID', 'One To Many', 1, 1, 2, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Meeting Providers -> MJ_BizApps_Tasks: Meetings (One To Many via MeetingProviderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '952c97f5-a630-45bf-8e80-5aa670e7c38b' OR ([EntityID] = '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9' AND [RelatedEntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [RelatedEntityJoinField] = 'MeetingProviderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('952c97f5-a630-45bf-8e80-5aa670e7c38b', '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'MeetingProviderID', 'One To Many', 1, 1, 3, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Meeting Providers -> MJ_BizApps_Tasks: Meeting Types (One To Many via DefaultMeetingProviderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '5d98d292-48c3-4f35-b131-eaadbf49a366' OR ([EntityID] = '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9' AND [RelatedEntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND [RelatedEntityJoinField] = 'DefaultMeetingProviderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('5d98d292-48c3-4f35-b131-eaadbf49a366', '73D6F8FB-F3B6-4894-B0AB-3A68F0864EF9', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'DefaultMeetingProviderID', 'One To Many', 1, 1, 4, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Tasks: Task Templates -> MJ_BizApps_Tasks: Tasks (One To Many via RecurrenceTemplateID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '410b111c-bfaa-42bb-9b01-e934cfc87f5a' OR ([EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND [RelatedEntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND [RelatedEntityJoinField] = 'RecurrenceTemplateID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('410b111c-bfaa-42bb-9b01-e934cfc87f5a', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'RecurrenceTemplateID', 'One To Many', 1, 1, 2, GETUTCDATE(), GETUTCDATE())
   END;

/* SQL text to sync schema info from database schemas */
EXEC [${mjSchema}].[spUpdateSchemaInfoFromDatabase] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to update entity field related entity name field map for entity field ID EA2B4DF2-4EE6-4604-B8DE-05A7A96A0653 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='EA2B4DF2-4EE6-4604-B8DE-05A7A96A0653', @RelatedEntityNameFieldMap='MeetingProvider';

/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Agenda Item Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Item Types
-- Item: spUpdateMeetingAgendaItemType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingAgendaItemType
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @Code nvarchar(50) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @IconClass_Clear bit = 0,
    @IconClass nvarchar(100) = NULL,
    @DefaultDurationMinutes_Clear bit = 0,
    @DefaultDurationMinutes int = NULL,
    @IsActive bit = NULL,
    @Sequence int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingAgendaItemType]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Code] = ISNULL(@Code, [Code]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [IconClass] = CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, [IconClass]) END,
        [DefaultDurationMinutes] = CASE WHEN @DefaultDurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DefaultDurationMinutes, [DefaultDurationMinutes]) END,
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingAgendaItemTypes] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingAgendaItemTypes]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingAgendaItemType table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingAgendaItemType]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingAgendaItemType];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingAgendaItemType
ON [${flyway:defaultSchema}].[MeetingAgendaItemType]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingAgendaItemType]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItemType] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Agenda Item Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItemType] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'MeetingID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID ON [${flyway:defaultSchema}].[MeetingAgendaItem] ([MeetingID]);

-- Index for foreign key ParentID in table MeetingAgendaItem
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ParentID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID ON [${flyway:defaultSchema}].[MeetingAgendaItem] ([ParentID]);

-- Index for foreign key TypeID in table MeetingAgendaItem
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID ON [${flyway:defaultSchema}].[MeetingAgendaItem] ([TypeID]);

-- Index for foreign key PresenterPersonID in table MeetingAgendaItem
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PresenterPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID ON [${flyway:defaultSchema}].[MeetingAgendaItem] ([PresenterPersonID]);

-- Index for foreign key DeferredToMeetingID in table MeetingAgendaItem
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAgendaItem]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'DeferredToMeetingID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID ON [${flyway:defaultSchema}].[MeetingAgendaItem] ([DeferredToMeetingID]);

/* Hierarchy Metadata Function SQL for MJ_BizApps_Tasks: Meeting Agenda Items.ParentID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: fnMeetingAgendaItemParentID_GetHierarchyMeta
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- HIERARCHY METADATA FUNCTION FOR: [MeetingAgendaItem].[ParentID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetHierarchyMeta]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetHierarchyMeta];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetHierarchyMeta]
(
    @RecordID uniqueidentifier,
    @ParentID uniqueidentifier
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_Ancestors AS (
        SELECT
            [ID],
            [ParentID],
            0 AS [Depth],
            CAST('/' + CAST([ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem]
        WHERE
            [ID] = @RecordID

        UNION ALL

        SELECT
            p.[ID],
            p.[ParentID],
            c.[Depth] + 1 AS [Depth],
            CAST('/' + CAST(p.[ID] AS NVARCHAR(36)) + c.[Path] AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem] p
        INNER JOIN
            CTE_Ancestors c ON p.[ID] = c.[ParentID]
        WHERE
            c.[Depth] < 100
    )
    SELECT TOP 1
        a.[ID] AS [RootID],
        a.[Depth] AS [Depth],
        a.[Path] AS [Path],
        CAST(CASE WHEN ch.[ChildCount] > 0 THEN 0 ELSE 1 END AS BIT) AS [IsLeaf],
        ch.[ChildCount] AS [ChildCount]
    FROM
        CTE_Ancestors a
    OUTER APPLY (
        SELECT COUNT(1) AS [ChildCount]
        FROM [${flyway:defaultSchema}].[MeetingAgendaItem]
        WHERE [ParentID] = @RecordID
    ) ch
    WHERE
        a.[ParentID] IS NULL OR @ParentID IS NULL
    ORDER BY
        a.[Depth] DESC
);
GO

/* Descendants Traversal Function SQL for MJ_BizApps_Tasks: Meeting Agenda Items.ParentID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: fnMeetingAgendaItemParentID_GetDescendants
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- DESCENDANTS FUNCTION FOR: [MeetingAgendaItem].[ParentID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetDescendants]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetDescendants];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetDescendants]
(
    @RootID uniqueidentifier,
    @MaxDepth INT = NULL
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_Descendants AS (
        SELECT
            [ID],
            [ParentID],
            0 AS [RelativeDepth],
            CAST('/' + CAST([ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem]
        WHERE
            [ID] = @RootID

        UNION ALL

        SELECT
            c.[ID],
            c.[ParentID],
            p.[RelativeDepth] + 1 AS [RelativeDepth],
            CAST(p.[Path] + CAST(c.[ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem] c
        INNER JOIN
            CTE_Descendants p ON c.[ParentID] = p.[ID]
        WHERE
            (@MaxDepth IS NULL OR p.[RelativeDepth] < @MaxDepth)
            AND p.[RelativeDepth] < 100
    )
    SELECT
        d.[ID] AS [ID],
        d.[RelativeDepth] AS [Depth],
        d.[Path],
        CAST(CASE WHEN EXISTS (SELECT 1 FROM [${flyway:defaultSchema}].[MeetingAgendaItem] WHERE [ParentID] = d.[ID]) THEN 0 ELSE 1 END AS BIT) AS [IsLeaf],
        (SELECT COUNT(1) FROM [${flyway:defaultSchema}].[MeetingAgendaItem] WHERE [ParentID] = d.[ID]) AS [ChildCount]
    FROM
        CTE_Descendants d
);
GO

/* Ancestors Traversal Function SQL for MJ_BizApps_Tasks: Meeting Agenda Items.ParentID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: fnMeetingAgendaItemParentID_GetAncestors
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- ANCESTORS FUNCTION FOR: [MeetingAgendaItem].[ParentID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetAncestors]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetAncestors];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetAncestors]
(
    @RecordID uniqueidentifier
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_Ancestors AS (
        SELECT
            [ID],
            [ParentID],
            0 AS [LevelUp],
            CAST('/' + CAST([ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem]
        WHERE
            [ID] = @RecordID

        UNION ALL

        SELECT
            p.[ID],
            p.[ParentID],
            c.[LevelUp] + 1 AS [LevelUp],
            CAST('/' + CAST(p.[ID] AS NVARCHAR(36)) + c.[Path] AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem] p
        INNER JOIN
            CTE_Ancestors c ON p.[ID] = c.[ParentID]
        WHERE
            c.[LevelUp] < 100
    )
    SELECT
        a.[ID] AS [ID],
        a.[LevelUp],
        a.[Path]
    FROM
        CTE_Ancestors a
);
GO

/* Root ID Function SQL for MJ_BizApps_Tasks: Meeting Agenda Items.ParentID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: fnMeetingAgendaItemParentID_GetRootID
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- ROOT ID FUNCTION FOR: [MeetingAgendaItem].[ParentID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetRootID]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetRootID];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetRootID]
(
    @RecordID uniqueidentifier,
    @ParentID uniqueidentifier
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_RootParent AS (
        SELECT
            [ID],
            [ParentID],
            [ID] AS [RootParentID],
            0 AS [Depth]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem]
        WHERE
            [ID] = COALESCE(@ParentID, @RecordID)

        UNION ALL

        SELECT
            c.[ID],
            c.[ParentID],
            c.[ID] AS [RootParentID],
            p.[Depth] + 1 AS [Depth]
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem] c
        INNER JOIN
            CTE_RootParent p ON c.[ID] = p.[ParentID]
        WHERE
            p.[Depth] < 100
    )
    SELECT TOP 1
        [RootParentID] AS RootID
    FROM
        CTE_RootParent
    WHERE
        [ParentID] IS NULL
    ORDER BY
        [RootParentID]
);
GO

/* Base View SQL for MJ_BizApps_Tasks: Meeting Agenda Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: vwMeetingAgendaItems
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Agenda Items
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingAgendaItem
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingAgendaItems]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingAgendaItems];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingAgendaItems]
AS
SELECT
    m.*,
    mjBizAppsTasksMeeting_MeetingID.[Name] AS [Meeting],
    mjBizAppsTasksMeetingAgendaItem_ParentID.[Name] AS [Parent],
    mjBizAppsTasksMeetingAgendaItemType_TypeID.[Name] AS [Type],
    mjBizAppsCommonPerson_PresenterPersonID.[DisplayName] AS [PresenterPerson],
    mjBizAppsTasksMeeting_DeferredToMeetingID.[Name] AS [DeferredToMeeting],
    hier_ParentID.RootID AS [RootParentID],
    hier_ParentID.Depth AS [ParentIDDepth],
    hier_ParentID.Path AS [ParentIDPath],
    hier_ParentID.IsLeaf AS [ParentIDIsLeaf],
    hier_ParentID.ChildCount AS [ParentIDChildCount]
FROM
    [${flyway:defaultSchema}].[MeetingAgendaItem] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingAgendaItem] AS mjBizAppsTasksMeetingAgendaItem_ParentID
  ON
    [m].[ParentID] = mjBizAppsTasksMeetingAgendaItem_ParentID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingAgendaItemType] AS mjBizAppsTasksMeetingAgendaItemType_TypeID
  ON
    [m].[TypeID] = mjBizAppsTasksMeetingAgendaItemType_TypeID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PresenterPersonID
  ON
    [m].[PresenterPersonID] = mjBizAppsCommonPerson_PresenterPersonID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_DeferredToMeetingID
  ON
    [m].[DeferredToMeetingID] = mjBizAppsTasksMeeting_DeferredToMeetingID.[ID]
OUTER APPLY
    [${flyway:defaultSchema}].[fnMeetingAgendaItemParentID_GetHierarchyMeta]([m].[ID], [m].[ParentID]) AS hier_ParentID
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Agenda Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
-- Item: Permissions for vwMeetingAgendaItems
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingAgendaItems] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingAgendaItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingAgendaItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingAgendaItem]
    @ID uniqueidentifier = NULL,
    @MeetingID uniqueidentifier,
    @ParentID_Clear bit = 0,
    @ParentID uniqueidentifier = NULL,
    @Sequence int = NULL,
    @Name nvarchar(500),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID_Clear bit = 0,
    @TypeID uniqueidentifier = NULL,
    @PresenterPersonID_Clear bit = 0,
    @PresenterPersonID uniqueidentifier = NULL,
    @DurationMinutes_Clear bit = 0,
    @DurationMinutes int = NULL,
    @Status nvarchar(20) = NULL,
    @StartedAt_Clear bit = 0,
    @StartedAt datetimeoffset = NULL,
    @EndedAt_Clear bit = 0,
    @EndedAt datetimeoffset = NULL,
    @Outcome_Clear bit = 0,
    @Outcome nvarchar(MAX) = NULL,
    @DeferredToMeetingID_Clear bit = 0,
    @DeferredToMeetingID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingAgendaItem]
            (
                [ID],
                [MeetingID],
                [ParentID],
                [Sequence],
                [Name],
                [Description],
                [TypeID],
                [PresenterPersonID],
                [DurationMinutes],
                [Status],
                [StartedAt],
                [EndedAt],
                [Outcome],
                [DeferredToMeetingID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @MeetingID,
                CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, NULL) END,
                ISNULL(@Sequence, 100),
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                CASE WHEN @PresenterPersonID_Clear = 1 THEN NULL ELSE ISNULL(@PresenterPersonID, NULL) END,
                CASE WHEN @DurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DurationMinutes, NULL) END,
                ISNULL(@Status, 'Planned'),
                CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, NULL) END,
                CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, NULL) END,
                CASE WHEN @Outcome_Clear = 1 THEN NULL ELSE ISNULL(@Outcome, NULL) END,
                CASE WHEN @DeferredToMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@DeferredToMeetingID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingAgendaItem]
            (
                [MeetingID],
                [ParentID],
                [Sequence],
                [Name],
                [Description],
                [TypeID],
                [PresenterPersonID],
                [DurationMinutes],
                [Status],
                [StartedAt],
                [EndedAt],
                [Outcome],
                [DeferredToMeetingID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @MeetingID,
                CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, NULL) END,
                ISNULL(@Sequence, 100),
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                CASE WHEN @PresenterPersonID_Clear = 1 THEN NULL ELSE ISNULL(@PresenterPersonID, NULL) END,
                CASE WHEN @DurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DurationMinutes, NULL) END,
                ISNULL(@Status, 'Planned'),
                CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, NULL) END,
                CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, NULL) END,
                CASE WHEN @Outcome_Clear = 1 THEN NULL ELSE ISNULL(@Outcome, NULL) END,
                CASE WHEN @DeferredToMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@DeferredToMeetingID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingAgendaItems] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAgendaItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAgendaItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAgendaItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAgendaItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAgendaItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAgendaItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingAgendaItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem]
    @ID uniqueidentifier,
    @MeetingID uniqueidentifier = NULL,
    @ParentID_Clear bit = 0,
    @ParentID uniqueidentifier = NULL,
    @Sequence int = NULL,
    @Name nvarchar(500) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID_Clear bit = 0,
    @TypeID uniqueidentifier = NULL,
    @PresenterPersonID_Clear bit = 0,
    @PresenterPersonID uniqueidentifier = NULL,
    @DurationMinutes_Clear bit = 0,
    @DurationMinutes int = NULL,
    @Status nvarchar(20) = NULL,
    @StartedAt_Clear bit = 0,
    @StartedAt datetimeoffset = NULL,
    @EndedAt_Clear bit = 0,
    @EndedAt datetimeoffset = NULL,
    @Outcome_Clear bit = 0,
    @Outcome nvarchar(MAX) = NULL,
    @DeferredToMeetingID_Clear bit = 0,
    @DeferredToMeetingID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingAgendaItem]
    SET
        [MeetingID] = ISNULL(@MeetingID, [MeetingID]),
        [ParentID] = CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, [ParentID]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [TypeID] = CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, [TypeID]) END,
        [PresenterPersonID] = CASE WHEN @PresenterPersonID_Clear = 1 THEN NULL ELSE ISNULL(@PresenterPersonID, [PresenterPersonID]) END,
        [DurationMinutes] = CASE WHEN @DurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DurationMinutes, [DurationMinutes]) END,
        [Status] = ISNULL(@Status, [Status]),
        [StartedAt] = CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, [StartedAt]) END,
        [EndedAt] = CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, [EndedAt]) END,
        [Outcome] = CASE WHEN @Outcome_Clear = 1 THEN NULL ELSE ISNULL(@Outcome, [Outcome]) END,
        [DeferredToMeetingID] = CASE WHEN @DeferredToMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@DeferredToMeetingID, [DeferredToMeetingID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingAgendaItems] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingAgendaItems]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingAgendaItem table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingAgendaItem]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingAgendaItem];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingAgendaItem
ON [${flyway:defaultSchema}].[MeetingAgendaItem]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingAgendaItem]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingAgendaItem] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAgendaItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingAgendaItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingAgendaItem]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Agenda Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAgendaItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAttendee]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAttendee]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'MeetingID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID ON [${flyway:defaultSchema}].[MeetingAttendee] ([MeetingID]);

-- Index for foreign key PersonID in table MeetingAttendee
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAttendee]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAttendee]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID ON [${flyway:defaultSchema}].[MeetingAttendee] ([PersonID]);

-- Index for foreign key UserID in table MeetingAttendee
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAttendee]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingAttendee]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'UserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID ON [${flyway:defaultSchema}].[MeetingAttendee] ([UserID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: vwMeetingAttendees
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Attendees
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingAttendee
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingAttendees]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingAttendees];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingAttendees]
AS
SELECT
    m.*,
    mjBizAppsTasksMeeting_MeetingID.[Name] AS [Meeting],
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person],
    MJUser_UserID.[Name] AS [User]
FROM
    [${flyway:defaultSchema}].[MeetingAttendee] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [m].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_UserID
  ON
    [m].[UserID] = MJUser_UserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Attendees
-- Item: Permissions for vwMeetingAttendees
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingAttendees] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingAttendee]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingAttendee];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingAttendee]
    @ID uniqueidentifier = NULL,
    @MeetingID uniqueidentifier,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @UserID_Clear bit = 0,
    @UserID uniqueidentifier = NULL,
    @Email_Clear bit = 0,
    @Email nvarchar(255) = NULL,
    @DisplayName_Clear bit = 0,
    @DisplayName nvarchar(255) = NULL,
    @Role nvarchar(20) = NULL,
    @ResponseStatus nvarchar(20) = NULL,
    @RespondedAt_Clear bit = 0,
    @RespondedAt datetimeoffset = NULL,
    @AttendanceStatus nvarchar(20) = NULL,
    @JoinedAt_Clear bit = 0,
    @JoinedAt datetimeoffset = NULL,
    @LeftAt_Clear bit = 0,
    @LeftAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingAttendee]
            (
                [ID],
                [MeetingID],
                [PersonID],
                [UserID],
                [Email],
                [DisplayName],
                [Role],
                [ResponseStatus],
                [RespondedAt],
                [AttendanceStatus],
                [JoinedAt],
                [LeftAt],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @MeetingID,
                CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, NULL) END,
                CASE WHEN @UserID_Clear = 1 THEN NULL ELSE ISNULL(@UserID, NULL) END,
                CASE WHEN @Email_Clear = 1 THEN NULL ELSE ISNULL(@Email, NULL) END,
                CASE WHEN @DisplayName_Clear = 1 THEN NULL ELSE ISNULL(@DisplayName, NULL) END,
                ISNULL(@Role, 'Required'),
                ISNULL(@ResponseStatus, 'None'),
                CASE WHEN @RespondedAt_Clear = 1 THEN NULL ELSE ISNULL(@RespondedAt, NULL) END,
                ISNULL(@AttendanceStatus, 'Unknown'),
                CASE WHEN @JoinedAt_Clear = 1 THEN NULL ELSE ISNULL(@JoinedAt, NULL) END,
                CASE WHEN @LeftAt_Clear = 1 THEN NULL ELSE ISNULL(@LeftAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingAttendee]
            (
                [MeetingID],
                [PersonID],
                [UserID],
                [Email],
                [DisplayName],
                [Role],
                [ResponseStatus],
                [RespondedAt],
                [AttendanceStatus],
                [JoinedAt],
                [LeftAt],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @MeetingID,
                CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, NULL) END,
                CASE WHEN @UserID_Clear = 1 THEN NULL ELSE ISNULL(@UserID, NULL) END,
                CASE WHEN @Email_Clear = 1 THEN NULL ELSE ISNULL(@Email, NULL) END,
                CASE WHEN @DisplayName_Clear = 1 THEN NULL ELSE ISNULL(@DisplayName, NULL) END,
                ISNULL(@Role, 'Required'),
                ISNULL(@ResponseStatus, 'None'),
                CASE WHEN @RespondedAt_Clear = 1 THEN NULL ELSE ISNULL(@RespondedAt, NULL) END,
                ISNULL(@AttendanceStatus, 'Unknown'),
                CASE WHEN @JoinedAt_Clear = 1 THEN NULL ELSE ISNULL(@JoinedAt, NULL) END,
                CASE WHEN @LeftAt_Clear = 1 THEN NULL ELSE ISNULL(@LeftAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingAttendees] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Attendees */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingAttendee]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingAttendee];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingAttendee]
    @ID uniqueidentifier,
    @MeetingID uniqueidentifier = NULL,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @UserID_Clear bit = 0,
    @UserID uniqueidentifier = NULL,
    @Email_Clear bit = 0,
    @Email nvarchar(255) = NULL,
    @DisplayName_Clear bit = 0,
    @DisplayName nvarchar(255) = NULL,
    @Role nvarchar(20) = NULL,
    @ResponseStatus nvarchar(20) = NULL,
    @RespondedAt_Clear bit = 0,
    @RespondedAt datetimeoffset = NULL,
    @AttendanceStatus nvarchar(20) = NULL,
    @JoinedAt_Clear bit = 0,
    @JoinedAt datetimeoffset = NULL,
    @LeftAt_Clear bit = 0,
    @LeftAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingAttendee]
    SET
        [MeetingID] = ISNULL(@MeetingID, [MeetingID]),
        [PersonID] = CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, [PersonID]) END,
        [UserID] = CASE WHEN @UserID_Clear = 1 THEN NULL ELSE ISNULL(@UserID, [UserID]) END,
        [Email] = CASE WHEN @Email_Clear = 1 THEN NULL ELSE ISNULL(@Email, [Email]) END,
        [DisplayName] = CASE WHEN @DisplayName_Clear = 1 THEN NULL ELSE ISNULL(@DisplayName, [DisplayName]) END,
        [Role] = ISNULL(@Role, [Role]),
        [ResponseStatus] = ISNULL(@ResponseStatus, [ResponseStatus]),
        [RespondedAt] = CASE WHEN @RespondedAt_Clear = 1 THEN NULL ELSE ISNULL(@RespondedAt, [RespondedAt]) END,
        [AttendanceStatus] = ISNULL(@AttendanceStatus, [AttendanceStatus]),
        [JoinedAt] = CASE WHEN @JoinedAt_Clear = 1 THEN NULL ELSE ISNULL(@JoinedAt, [JoinedAt]) END,
        [LeftAt] = CASE WHEN @LeftAt_Clear = 1 THEN NULL ELSE ISNULL(@LeftAt, [LeftAt]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingAttendees] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingAttendees]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingAttendee table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingAttendee]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingAttendee];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingAttendee
ON [${flyway:defaultSchema}].[MeetingAttendee]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingAttendee]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingAttendee] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Attendees */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingAttendee]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingAttendee];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingAttendee]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingAttendee]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Attendees */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingLink
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingLinks]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingLinks];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingLinks]
AS
SELECT
    m.*,
    mjBizAppsTasksMeeting_MeetingID.[Name] AS [Meeting],
    mjBizAppsTasksMeetingSeries_SeriesID.[Name] AS [Series],
    MJEntity_EntityID.[Name] AS [Entity]
FROM
    [${flyway:defaultSchema}].[MeetingLink] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingSeries] AS mjBizAppsTasksMeetingSeries_SeriesID
  ON
    [m].[SeriesID] = mjBizAppsTasksMeetingSeries_SeriesID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Entity] AS MJEntity_EntityID
  ON
    [m].[EntityID] = MJEntity_EntityID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Links
-- Item: Permissions for vwMeetingLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingLinks] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingLink]
    @ID uniqueidentifier = NULL,
    @MeetingID_Clear bit = 0,
    @MeetingID uniqueidentifier = NULL,
    @SeriesID_Clear bit = 0,
    @SeriesID uniqueidentifier = NULL,
    @EntityID uniqueidentifier,
    @RecordID nvarchar(450),
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingLink]
            (
                [ID],
                [MeetingID],
                [SeriesID],
                [EntityID],
                [RecordID],
                [Description]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                CASE WHEN @MeetingID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingID, NULL) END,
                CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, NULL) END,
                @EntityID,
                @RecordID,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingLink]
            (
                [MeetingID],
                [SeriesID],
                [EntityID],
                [RecordID],
                [Description]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                CASE WHEN @MeetingID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingID, NULL) END,
                CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, NULL) END,
                @EntityID,
                @RecordID,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingLinks] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingLink] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingLink] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingLink]
    @ID uniqueidentifier,
    @MeetingID_Clear bit = 0,
    @MeetingID uniqueidentifier = NULL,
    @SeriesID_Clear bit = 0,
    @SeriesID uniqueidentifier = NULL,
    @EntityID uniqueidentifier = NULL,
    @RecordID nvarchar(450) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingLink]
    SET
        [MeetingID] = CASE WHEN @MeetingID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingID, [MeetingID]) END,
        [SeriesID] = CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, [SeriesID]) END,
        [EntityID] = ISNULL(@EntityID, [EntityID]),
        [RecordID] = ISNULL(@RecordID, [RecordID]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingLinks] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingLinks]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingLink] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingLink table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingLink]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingLink];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingLink
ON [${flyway:defaultSchema}].[MeetingLink]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingLink]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingLink] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingLink] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingLink]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingLink]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingLink] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingLink] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'MeetingID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID ON [${flyway:defaultSchema}].[MeetingNote] ([MeetingID]);

-- Index for foreign key AgendaItemID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AgendaItemID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID ON [${flyway:defaultSchema}].[MeetingNote] ([AgendaItemID]);

-- Index for foreign key AuthorPersonID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AuthorPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID ON [${flyway:defaultSchema}].[MeetingNote] ([AuthorPersonID]);

-- Index for foreign key AIPromptRunID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AIPromptRunID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID ON [${flyway:defaultSchema}].[MeetingNote] ([AIPromptRunID]);

-- Index for foreign key ArtifactID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ArtifactID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID ON [${flyway:defaultSchema}].[MeetingNote] ([ArtifactID]);

-- Index for foreign key OwnerUserID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OwnerUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID ON [${flyway:defaultSchema}].[MeetingNote] ([OwnerUserID]);

-- Index for foreign key TranscriptID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TranscriptID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID ON [${flyway:defaultSchema}].[MeetingNote] ([TranscriptID]);

-- Index for foreign key PublishedByUserID in table MeetingNote
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingNote]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PublishedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID ON [${flyway:defaultSchema}].[MeetingNote] ([PublishedByUserID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Notes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: vwMeetingNotes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Notes
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingNote
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingNotes]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingNotes];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingNotes]
AS
SELECT
    m.*,
    mjBizAppsTasksMeeting_MeetingID.[Name] AS [Meeting],
    mjBizAppsTasksMeetingAgendaItem_AgendaItemID.[Name] AS [AgendaItem],
    mjBizAppsCommonPerson_AuthorPersonID.[DisplayName] AS [AuthorPerson],
    MJAIPromptRun_AIPromptRunID.[RunName] AS [AIPromptRun],
    MJArtifact_ArtifactID.[Name] AS [Artifact],
    MJUser_OwnerUserID.[Name] AS [OwnerUser],
    MJTranscript_TranscriptID.[Title] AS [Transcript],
    MJUser_PublishedByUserID.[Name] AS [PublishedByUser]
FROM
    [${flyway:defaultSchema}].[MeetingNote] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingAgendaItem] AS mjBizAppsTasksMeetingAgendaItem_AgendaItemID
  ON
    [m].[AgendaItemID] = mjBizAppsTasksMeetingAgendaItem_AgendaItemID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_AuthorPersonID
  ON
    [m].[AuthorPersonID] = mjBizAppsCommonPerson_AuthorPersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[AIPromptRun] AS MJAIPromptRun_AIPromptRunID
  ON
    [m].[AIPromptRunID] = MJAIPromptRun_AIPromptRunID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Artifact] AS MJArtifact_ArtifactID
  ON
    [m].[ArtifactID] = MJArtifact_ArtifactID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_OwnerUserID
  ON
    [m].[OwnerUserID] = MJUser_OwnerUserID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Transcript] AS MJTranscript_TranscriptID
  ON
    [m].[TranscriptID] = MJTranscript_TranscriptID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_PublishedByUserID
  ON
    [m].[PublishedByUserID] = MJUser_PublishedByUserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Notes */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Notes
-- Item: Permissions for vwMeetingNotes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingNotes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingNote]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingNote];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingNote]
    @ID uniqueidentifier = NULL,
    @MeetingID uniqueidentifier,
    @AgendaItemID_Clear bit = 0,
    @AgendaItemID uniqueidentifier = NULL,
    @Kind nvarchar(20) = NULL,
    @Title_Clear bit = 0,
    @Title nvarchar(255) = NULL,
    @Body nvarchar(MAX),
    @Source nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @AuthorPersonID_Clear bit = 0,
    @AuthorPersonID uniqueidentifier = NULL,
    @AIPromptRunID_Clear bit = 0,
    @AIPromptRunID uniqueidentifier = NULL,
    @ProposedTasks_Clear bit = 0,
    @ProposedTasks nvarchar(MAX) = NULL,
    @ArtifactID_Clear bit = 0,
    @ArtifactID uniqueidentifier = NULL,
    @Scope nvarchar(20) = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @TranscriptID_Clear bit = 0,
    @TranscriptID uniqueidentifier = NULL,
    @PublishedAt_Clear bit = 0,
    @PublishedAt datetimeoffset = NULL,
    @PublishedByUserID_Clear bit = 0,
    @PublishedByUserID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingNote]
            (
                [ID],
                [MeetingID],
                [AgendaItemID],
                [Kind],
                [Title],
                [Body],
                [Source],
                [Status],
                [AuthorPersonID],
                [AIPromptRunID],
                [ProposedTasks],
                [ArtifactID],
                [Scope],
                [OwnerUserID],
                [TranscriptID],
                [PublishedAt],
                [PublishedByUserID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @MeetingID,
                CASE WHEN @AgendaItemID_Clear = 1 THEN NULL ELSE ISNULL(@AgendaItemID, NULL) END,
                ISNULL(@Kind, 'Notes'),
                CASE WHEN @Title_Clear = 1 THEN NULL ELSE ISNULL(@Title, NULL) END,
                @Body,
                ISNULL(@Source, 'Manual'),
                ISNULL(@Status, 'Draft'),
                CASE WHEN @AuthorPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AuthorPersonID, NULL) END,
                CASE WHEN @AIPromptRunID_Clear = 1 THEN NULL ELSE ISNULL(@AIPromptRunID, NULL) END,
                CASE WHEN @ProposedTasks_Clear = 1 THEN NULL ELSE ISNULL(@ProposedTasks, NULL) END,
                CASE WHEN @ArtifactID_Clear = 1 THEN NULL ELSE ISNULL(@ArtifactID, NULL) END,
                ISNULL(@Scope, 'Private'),
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                CASE WHEN @TranscriptID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptID, NULL) END,
                CASE WHEN @PublishedAt_Clear = 1 THEN NULL ELSE ISNULL(@PublishedAt, NULL) END,
                CASE WHEN @PublishedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PublishedByUserID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingNote]
            (
                [MeetingID],
                [AgendaItemID],
                [Kind],
                [Title],
                [Body],
                [Source],
                [Status],
                [AuthorPersonID],
                [AIPromptRunID],
                [ProposedTasks],
                [ArtifactID],
                [Scope],
                [OwnerUserID],
                [TranscriptID],
                [PublishedAt],
                [PublishedByUserID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @MeetingID,
                CASE WHEN @AgendaItemID_Clear = 1 THEN NULL ELSE ISNULL(@AgendaItemID, NULL) END,
                ISNULL(@Kind, 'Notes'),
                CASE WHEN @Title_Clear = 1 THEN NULL ELSE ISNULL(@Title, NULL) END,
                @Body,
                ISNULL(@Source, 'Manual'),
                ISNULL(@Status, 'Draft'),
                CASE WHEN @AuthorPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AuthorPersonID, NULL) END,
                CASE WHEN @AIPromptRunID_Clear = 1 THEN NULL ELSE ISNULL(@AIPromptRunID, NULL) END,
                CASE WHEN @ProposedTasks_Clear = 1 THEN NULL ELSE ISNULL(@ProposedTasks, NULL) END,
                CASE WHEN @ArtifactID_Clear = 1 THEN NULL ELSE ISNULL(@ArtifactID, NULL) END,
                ISNULL(@Scope, 'Private'),
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                CASE WHEN @TranscriptID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptID, NULL) END,
                CASE WHEN @PublishedAt_Clear = 1 THEN NULL ELSE ISNULL(@PublishedAt, NULL) END,
                CASE WHEN @PublishedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PublishedByUserID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingNotes] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Notes */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingNote] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingNote]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingNote];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingNote]
    @ID uniqueidentifier,
    @MeetingID uniqueidentifier = NULL,
    @AgendaItemID_Clear bit = 0,
    @AgendaItemID uniqueidentifier = NULL,
    @Kind nvarchar(20) = NULL,
    @Title_Clear bit = 0,
    @Title nvarchar(255) = NULL,
    @Body nvarchar(MAX) = NULL,
    @Source nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @AuthorPersonID_Clear bit = 0,
    @AuthorPersonID uniqueidentifier = NULL,
    @AIPromptRunID_Clear bit = 0,
    @AIPromptRunID uniqueidentifier = NULL,
    @ProposedTasks_Clear bit = 0,
    @ProposedTasks nvarchar(MAX) = NULL,
    @ArtifactID_Clear bit = 0,
    @ArtifactID uniqueidentifier = NULL,
    @Scope nvarchar(20) = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @TranscriptID_Clear bit = 0,
    @TranscriptID uniqueidentifier = NULL,
    @PublishedAt_Clear bit = 0,
    @PublishedAt datetimeoffset = NULL,
    @PublishedByUserID_Clear bit = 0,
    @PublishedByUserID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingNote]
    SET
        [MeetingID] = ISNULL(@MeetingID, [MeetingID]),
        [AgendaItemID] = CASE WHEN @AgendaItemID_Clear = 1 THEN NULL ELSE ISNULL(@AgendaItemID, [AgendaItemID]) END,
        [Kind] = ISNULL(@Kind, [Kind]),
        [Title] = CASE WHEN @Title_Clear = 1 THEN NULL ELSE ISNULL(@Title, [Title]) END,
        [Body] = ISNULL(@Body, [Body]),
        [Source] = ISNULL(@Source, [Source]),
        [Status] = ISNULL(@Status, [Status]),
        [AuthorPersonID] = CASE WHEN @AuthorPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AuthorPersonID, [AuthorPersonID]) END,
        [AIPromptRunID] = CASE WHEN @AIPromptRunID_Clear = 1 THEN NULL ELSE ISNULL(@AIPromptRunID, [AIPromptRunID]) END,
        [ProposedTasks] = CASE WHEN @ProposedTasks_Clear = 1 THEN NULL ELSE ISNULL(@ProposedTasks, [ProposedTasks]) END,
        [ArtifactID] = CASE WHEN @ArtifactID_Clear = 1 THEN NULL ELSE ISNULL(@ArtifactID, [ArtifactID]) END,
        [Scope] = ISNULL(@Scope, [Scope]),
        [OwnerUserID] = CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, [OwnerUserID]) END,
        [TranscriptID] = CASE WHEN @TranscriptID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptID, [TranscriptID]) END,
        [PublishedAt] = CASE WHEN @PublishedAt_Clear = 1 THEN NULL ELSE ISNULL(@PublishedAt, [PublishedAt]) END,
        [PublishedByUserID] = CASE WHEN @PublishedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PublishedByUserID, [PublishedByUserID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingNotes] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingNotes]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingNote table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingNote]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingNote];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingNote
ON [${flyway:defaultSchema}].[MeetingNote]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingNote]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingNote] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Notes */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingNote] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingNote]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingNote];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingNote]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingNote]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Notes */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingNote] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID ON [${flyway:defaultSchema}].[MeetingSeries] ([TypeID]);

-- Index for foreign key OrganizerPersonID in table MeetingSeries
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrganizerPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID ON [${flyway:defaultSchema}].[MeetingSeries] ([OrganizerPersonID]);

-- Index for foreign key CreatedByPersonID in table MeetingSeries
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CreatedByPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID ON [${flyway:defaultSchema}].[MeetingSeries] ([CreatedByPersonID]);

-- Index for foreign key MeetingProviderID in table MeetingSeries
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeries]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'MeetingProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID ON [${flyway:defaultSchema}].[MeetingSeries] ([MeetingProviderID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Series */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: vwMeetingSeries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Series
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingSeries
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingSeries]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingSeries];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingSeries]
AS
SELECT
    m.*,
    mjBizAppsTasksMeetingType_TypeID.[Name] AS [Type],
    mjBizAppsCommonPerson_OrganizerPersonID.[DisplayName] AS [OrganizerPerson],
    mjBizAppsCommonPerson_CreatedByPersonID.[DisplayName] AS [CreatedByPerson],
    MJMeetingProvider_MeetingProviderID.[Name] AS [MeetingProvider]
FROM
    [${flyway:defaultSchema}].[MeetingSeries] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingType] AS mjBizAppsTasksMeetingType_TypeID
  ON
    [m].[TypeID] = mjBizAppsTasksMeetingType_TypeID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_OrganizerPersonID
  ON
    [m].[OrganizerPersonID] = mjBizAppsCommonPerson_OrganizerPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_CreatedByPersonID
  ON
    [m].[CreatedByPersonID] = mjBizAppsCommonPerson_CreatedByPersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[MeetingProvider] AS MJMeetingProvider_MeetingProviderID
  ON
    [m].[MeetingProviderID] = MJMeetingProvider_MeetingProviderID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Series */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series
-- Item: Permissions for vwMeetingSeries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingSeries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingSeries]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingSeries];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingSeries]
    @ID uniqueidentifier = NULL,
    @Name nvarchar(255),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID_Clear bit = 0,
    @TypeID uniqueidentifier = NULL,
    @OrganizerPersonID uniqueidentifier,
    @RecurrenceRule nvarchar(500),
    @TimeZone nvarchar(64),
    @FirstStartsAt datetimeoffset,
    @DurationMinutes int,
    @LocationType nvarchar(20) = NULL,
    @Location_Clear bit = 0,
    @Location nvarchar(500) = NULL,
    @Visibility nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @MaterializedThrough_Clear bit = 0,
    @MaterializedThrough datetimeoffset = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL,
    @MeetingProviderID_Clear bit = 0,
    @MeetingProviderID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingSeries]
            (
                [ID],
                [Name],
                [Description],
                [TypeID],
                [OrganizerPersonID],
                [RecurrenceRule],
                [TimeZone],
                [FirstStartsAt],
                [DurationMinutes],
                [LocationType],
                [Location],
                [Visibility],
                [Status],
                [MaterializedThrough],
                [CreatedByPersonID],
                [MeetingProviderID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                @OrganizerPersonID,
                @RecurrenceRule,
                @TimeZone,
                @FirstStartsAt,
                @DurationMinutes,
                ISNULL(@LocationType, 'Virtual'),
                CASE WHEN @Location_Clear = 1 THEN NULL ELSE ISNULL(@Location, NULL) END,
                ISNULL(@Visibility, 'Standard'),
                ISNULL(@Status, 'Active'),
                CASE WHEN @MaterializedThrough_Clear = 1 THEN NULL ELSE ISNULL(@MaterializedThrough, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END,
                CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingSeries]
            (
                [Name],
                [Description],
                [TypeID],
                [OrganizerPersonID],
                [RecurrenceRule],
                [TimeZone],
                [FirstStartsAt],
                [DurationMinutes],
                [LocationType],
                [Location],
                [Visibility],
                [Status],
                [MaterializedThrough],
                [CreatedByPersonID],
                [MeetingProviderID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                @OrganizerPersonID,
                @RecurrenceRule,
                @TimeZone,
                @FirstStartsAt,
                @DurationMinutes,
                ISNULL(@LocationType, 'Virtual'),
                CASE WHEN @Location_Clear = 1 THEN NULL ELSE ISNULL(@Location, NULL) END,
                ISNULL(@Visibility, 'Standard'),
                ISNULL(@Status, 'Active'),
                CASE WHEN @MaterializedThrough_Clear = 1 THEN NULL ELSE ISNULL(@MaterializedThrough, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END,
                CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingSeries] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeries] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeries] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Series */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeries] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeries] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingSeries]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingSeries];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingSeries]
    @ID uniqueidentifier,
    @Name nvarchar(255) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID_Clear bit = 0,
    @TypeID uniqueidentifier = NULL,
    @OrganizerPersonID uniqueidentifier = NULL,
    @RecurrenceRule nvarchar(500) = NULL,
    @TimeZone nvarchar(64) = NULL,
    @FirstStartsAt datetimeoffset = NULL,
    @DurationMinutes int = NULL,
    @LocationType nvarchar(20) = NULL,
    @Location_Clear bit = 0,
    @Location nvarchar(500) = NULL,
    @Visibility nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @MaterializedThrough_Clear bit = 0,
    @MaterializedThrough datetimeoffset = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL,
    @MeetingProviderID_Clear bit = 0,
    @MeetingProviderID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingSeries]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [TypeID] = CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, [TypeID]) END,
        [OrganizerPersonID] = ISNULL(@OrganizerPersonID, [OrganizerPersonID]),
        [RecurrenceRule] = ISNULL(@RecurrenceRule, [RecurrenceRule]),
        [TimeZone] = ISNULL(@TimeZone, [TimeZone]),
        [FirstStartsAt] = ISNULL(@FirstStartsAt, [FirstStartsAt]),
        [DurationMinutes] = ISNULL(@DurationMinutes, [DurationMinutes]),
        [LocationType] = ISNULL(@LocationType, [LocationType]),
        [Location] = CASE WHEN @Location_Clear = 1 THEN NULL ELSE ISNULL(@Location, [Location]) END,
        [Visibility] = ISNULL(@Visibility, [Visibility]),
        [Status] = ISNULL(@Status, [Status]),
        [MaterializedThrough] = CASE WHEN @MaterializedThrough_Clear = 1 THEN NULL ELSE ISNULL(@MaterializedThrough, [MaterializedThrough]) END,
        [CreatedByPersonID] = CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, [CreatedByPersonID]) END,
        [MeetingProviderID] = CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, [MeetingProviderID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingSeries] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingSeries]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeries] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeries] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeries] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingSeries table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingSeries]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingSeries];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingSeries
ON [${flyway:defaultSchema}].[MeetingSeries]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingSeries]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingSeries] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Series */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeries] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeries] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingSeries]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingSeries];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingSeries]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingSeries]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeries] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeries] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeries] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Series */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeries] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeries] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeries] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeriesAttendee]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeriesAttendee]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SeriesID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID ON [${flyway:defaultSchema}].[MeetingSeriesAttendee] ([SeriesID]);

-- Index for foreign key PersonID in table MeetingSeriesAttendee
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeriesAttendee]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeriesAttendee]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID ON [${flyway:defaultSchema}].[MeetingSeriesAttendee] ([PersonID]);

-- Index for foreign key UserID in table MeetingSeriesAttendee
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeriesAttendee]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingSeriesAttendee]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'UserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID ON [${flyway:defaultSchema}].[MeetingSeriesAttendee] ([UserID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Series Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: vwMeetingSeriesAttendees
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Series Attendees
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingSeriesAttendee
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingSeriesAttendees]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingSeriesAttendees];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingSeriesAttendees]
AS
SELECT
    m.*,
    mjBizAppsTasksMeetingSeries_SeriesID.[Name] AS [Series],
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person],
    MJUser_UserID.[Name] AS [User]
FROM
    [${flyway:defaultSchema}].[MeetingSeriesAttendee] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingSeries] AS mjBizAppsTasksMeetingSeries_SeriesID
  ON
    [m].[SeriesID] = mjBizAppsTasksMeetingSeries_SeriesID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [m].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_UserID
  ON
    [m].[UserID] = MJUser_UserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Series Attendees */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Series Attendees
-- Item: Permissions for vwMeetingSeriesAttendees
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee]
    @ID uniqueidentifier = NULL,
    @SeriesID uniqueidentifier,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @UserID_Clear bit = 0,
    @UserID uniqueidentifier = NULL,
    @Email_Clear bit = 0,
    @Email nvarchar(255) = NULL,
    @DisplayName_Clear bit = 0,
    @DisplayName nvarchar(255) = NULL,
    @Role nvarchar(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingSeriesAttendee]
            (
                [ID],
                [SeriesID],
                [PersonID],
                [UserID],
                [Email],
                [DisplayName],
                [Role]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @SeriesID,
                CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, NULL) END,
                CASE WHEN @UserID_Clear = 1 THEN NULL ELSE ISNULL(@UserID, NULL) END,
                CASE WHEN @Email_Clear = 1 THEN NULL ELSE ISNULL(@Email, NULL) END,
                CASE WHEN @DisplayName_Clear = 1 THEN NULL ELSE ISNULL(@DisplayName, NULL) END,
                ISNULL(@Role, 'Required')
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingSeriesAttendee]
            (
                [SeriesID],
                [PersonID],
                [UserID],
                [Email],
                [DisplayName],
                [Role]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @SeriesID,
                CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, NULL) END,
                CASE WHEN @UserID_Clear = 1 THEN NULL ELSE ISNULL(@UserID, NULL) END,
                CASE WHEN @Email_Clear = 1 THEN NULL ELSE ISNULL(@Email, NULL) END,
                CASE WHEN @DisplayName_Clear = 1 THEN NULL ELSE ISNULL(@DisplayName, NULL) END,
                ISNULL(@Role, 'Required')
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingSeriesAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee]
    @ID uniqueidentifier,
    @SeriesID uniqueidentifier = NULL,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @UserID_Clear bit = 0,
    @UserID uniqueidentifier = NULL,
    @Email_Clear bit = 0,
    @Email nvarchar(255) = NULL,
    @DisplayName_Clear bit = 0,
    @DisplayName nvarchar(255) = NULL,
    @Role nvarchar(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingSeriesAttendee]
    SET
        [SeriesID] = ISNULL(@SeriesID, [SeriesID]),
        [PersonID] = CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, [PersonID]) END,
        [UserID] = CASE WHEN @UserID_Clear = 1 THEN NULL ELSE ISNULL(@UserID, [UserID]) END,
        [Email] = CASE WHEN @Email_Clear = 1 THEN NULL ELSE ISNULL(@Email, [Email]) END,
        [DisplayName] = CASE WHEN @DisplayName_Clear = 1 THEN NULL ELSE ISNULL(@DisplayName, [DisplayName]) END,
        [Role] = ISNULL(@Role, [Role]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingSeriesAttendees] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingSeriesAttendees]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingSeriesAttendee table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingSeriesAttendee]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingSeriesAttendee];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingSeriesAttendee
ON [${flyway:defaultSchema}].[MeetingSeriesAttendee]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingSeriesAttendee]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingSeriesAttendee] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingSeriesAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingSeriesAttendee]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Series Attendees */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingSeriesAttendee] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID 33209986-9B0D-498C-97FA-66C103D1A5E8 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='33209986-9B0D-498C-97FA-66C103D1A5E8', @RelatedEntityNameFieldMap='DefaultMeetingProvider';

/* SQL text to update entity field related entity name field map for entity field ID 1E8984CE-E559-43CB-A1C0-C451E9E1E6A7 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='1E8984CE-E559-43CB-A1C0-C451E9E1E6A7', @RelatedEntityNameFieldMap='MeetingProvider';

/* Index for Foreign Keys for MeetingType */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key NotesPromptID in table MeetingType
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingType]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingType]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'NotesPromptID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID ON [${flyway:defaultSchema}].[MeetingType] ([NotesPromptID]);

-- Index for foreign key DefaultMeetingProviderID in table MeetingType
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingType]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingType]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'DefaultMeetingProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID ON [${flyway:defaultSchema}].[MeetingType] ([DefaultMeetingProviderID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: vwMeetingTypes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Types
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingType
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingTypes]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingTypes];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingTypes]
AS
SELECT
    m.*,
    MJAIPrompt_NotesPromptID.[Name] AS [NotesPrompt],
    MJMeetingProvider_DefaultMeetingProviderID.[Name] AS [DefaultMeetingProvider]
FROM
    [${flyway:defaultSchema}].[MeetingType] AS m
LEFT OUTER JOIN
    [${mjSchema}].[AIPrompt] AS MJAIPrompt_NotesPromptID
  ON
    [m].[NotesPromptID] = MJAIPrompt_NotesPromptID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[MeetingProvider] AS MJMeetingProvider_DefaultMeetingProviderID
  ON
    [m].[DefaultMeetingProviderID] = MJMeetingProvider_DefaultMeetingProviderID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: Permissions for vwMeetingTypes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingType]
    @ID uniqueidentifier = NULL,
    @Name nvarchar(100),
    @Code nvarchar(50),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @IconClass_Clear bit = 0,
    @IconClass nvarchar(100) = NULL,
    @DefaultDurationMinutes_Clear bit = 0,
    @DefaultDurationMinutes int = NULL,
    @DefaultLocationType_Clear bit = 0,
    @DefaultLocationType nvarchar(20) = NULL,
    @DefaultVisibility_Clear bit = 0,
    @DefaultVisibility nvarchar(20) = NULL,
    @AgendaTemplate_Clear bit = 0,
    @AgendaTemplate nvarchar(MAX) = NULL,
    @NotesPromptID_Clear bit = 0,
    @NotesPromptID uniqueidentifier = NULL,
    @IsActive bit = NULL,
    @Sequence int = NULL,
    @DefaultMeetingProviderID_Clear bit = 0,
    @DefaultMeetingProviderID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingType]
            (
                [ID],
                [Name],
                [Code],
                [Description],
                [IconClass],
                [DefaultDurationMinutes],
                [DefaultLocationType],
                [DefaultVisibility],
                [AgendaTemplate],
                [NotesPromptID],
                [IsActive],
                [Sequence],
                [DefaultMeetingProviderID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Name,
                @Code,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, NULL) END,
                CASE WHEN @DefaultDurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DefaultDurationMinutes, NULL) END,
                CASE WHEN @DefaultLocationType_Clear = 1 THEN NULL ELSE ISNULL(@DefaultLocationType, NULL) END,
                CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, NULL) END,
                CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, NULL) END,
                CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, NULL) END,
                ISNULL(@IsActive, 1),
                ISNULL(@Sequence, 100),
                CASE WHEN @DefaultMeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultMeetingProviderID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingType]
            (
                [Name],
                [Code],
                [Description],
                [IconClass],
                [DefaultDurationMinutes],
                [DefaultLocationType],
                [DefaultVisibility],
                [AgendaTemplate],
                [NotesPromptID],
                [IsActive],
                [Sequence],
                [DefaultMeetingProviderID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Name,
                @Code,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, NULL) END,
                CASE WHEN @DefaultDurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DefaultDurationMinutes, NULL) END,
                CASE WHEN @DefaultLocationType_Clear = 1 THEN NULL ELSE ISNULL(@DefaultLocationType, NULL) END,
                CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, NULL) END,
                CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, NULL) END,
                CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, NULL) END,
                ISNULL(@IsActive, 1),
                ISNULL(@Sequence, 100),
                CASE WHEN @DefaultMeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultMeetingProviderID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingTypes] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingType]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @Code nvarchar(50) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @IconClass_Clear bit = 0,
    @IconClass nvarchar(100) = NULL,
    @DefaultDurationMinutes_Clear bit = 0,
    @DefaultDurationMinutes int = NULL,
    @DefaultLocationType_Clear bit = 0,
    @DefaultLocationType nvarchar(20) = NULL,
    @DefaultVisibility_Clear bit = 0,
    @DefaultVisibility nvarchar(20) = NULL,
    @AgendaTemplate_Clear bit = 0,
    @AgendaTemplate nvarchar(MAX) = NULL,
    @NotesPromptID_Clear bit = 0,
    @NotesPromptID uniqueidentifier = NULL,
    @IsActive bit = NULL,
    @Sequence int = NULL,
    @DefaultMeetingProviderID_Clear bit = 0,
    @DefaultMeetingProviderID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingType]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Code] = ISNULL(@Code, [Code]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [IconClass] = CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, [IconClass]) END,
        [DefaultDurationMinutes] = CASE WHEN @DefaultDurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DefaultDurationMinutes, [DefaultDurationMinutes]) END,
        [DefaultLocationType] = CASE WHEN @DefaultLocationType_Clear = 1 THEN NULL ELSE ISNULL(@DefaultLocationType, [DefaultLocationType]) END,
        [DefaultVisibility] = CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, [DefaultVisibility]) END,
        [AgendaTemplate] = CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, [AgendaTemplate]) END,
        [NotesPromptID] = CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, [NotesPromptID]) END,
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [DefaultMeetingProviderID] = CASE WHEN @DefaultMeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultMeetingProviderID, [DefaultMeetingProviderID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingTypes] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingTypes]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingType table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingType]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingType];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingType
ON [${flyway:defaultSchema}].[MeetingType]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingType]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingType] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingType]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingType]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingType] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingType] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_TypeID ON [${flyway:defaultSchema}].[Meeting] ([TypeID]);

-- Index for foreign key SeriesID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SeriesID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_SeriesID ON [${flyway:defaultSchema}].[Meeting] ([SeriesID]);

-- Index for foreign key OrganizerPersonID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrganizerPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID ON [${flyway:defaultSchema}].[Meeting] ([OrganizerPersonID]);

-- Index for foreign key CreatedByPersonID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CreatedByPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID ON [${flyway:defaultSchema}].[Meeting] ([CreatedByPersonID]);

-- Index for foreign key NotetakerSessionID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'NotetakerSessionID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID ON [${flyway:defaultSchema}].[Meeting] ([NotetakerSessionID]);

-- Index for foreign key MeetingProviderID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'MeetingProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID ON [${flyway:defaultSchema}].[Meeting] ([MeetingProviderID]);

/* Base View SQL for MJ_BizApps_Tasks: Meetings */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: vwMeetings
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meetings
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  Meeting
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetings]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetings];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetings]
AS
SELECT
    m.*,
    mjBizAppsTasksMeetingType_TypeID.[Name] AS [Type],
    mjBizAppsTasksMeetingSeries_SeriesID.[Name] AS [Series],
    mjBizAppsCommonPerson_OrganizerPersonID.[DisplayName] AS [OrganizerPerson],
    mjBizAppsCommonPerson_CreatedByPersonID.[DisplayName] AS [CreatedByPerson],
    MJNotetakerSession_NotetakerSessionID.[Title] AS [NotetakerSession],
    MJMeetingProvider_MeetingProviderID.[Name] AS [MeetingProvider]
FROM
    [${flyway:defaultSchema}].[Meeting] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingType] AS mjBizAppsTasksMeetingType_TypeID
  ON
    [m].[TypeID] = mjBizAppsTasksMeetingType_TypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingSeries] AS mjBizAppsTasksMeetingSeries_SeriesID
  ON
    [m].[SeriesID] = mjBizAppsTasksMeetingSeries_SeriesID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_OrganizerPersonID
  ON
    [m].[OrganizerPersonID] = mjBizAppsCommonPerson_OrganizerPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_CreatedByPersonID
  ON
    [m].[CreatedByPersonID] = mjBizAppsCommonPerson_CreatedByPersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[NotetakerSession] AS MJNotetakerSession_NotetakerSessionID
  ON
    [m].[NotetakerSessionID] = MJNotetakerSession_NotetakerSessionID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[MeetingProvider] AS MJMeetingProvider_MeetingProviderID
  ON
    [m].[MeetingProviderID] = MJMeetingProvider_MeetingProviderID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetings] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetings] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetings] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetings] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meetings */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meetings
-- Item: Permissions for vwMeetings
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetings] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetings] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwMeetings] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetings] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeeting]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeeting];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeeting]
    @ID uniqueidentifier = NULL,
    @Name nvarchar(255),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID_Clear bit = 0,
    @TypeID uniqueidentifier = NULL,
    @SeriesID_Clear bit = 0,
    @SeriesID uniqueidentifier = NULL,
    @OccurrenceStartsAt_Clear bit = 0,
    @OccurrenceStartsAt datetimeoffset = NULL,
    @Status nvarchar(20) = NULL,
    @StartsAt datetimeoffset,
    @EndsAt datetimeoffset,
    @TimeZone nvarchar(64),
    @LocationType nvarchar(20) = NULL,
    @Location_Clear bit = 0,
    @Location nvarchar(500) = NULL,
    @VideoMeetingID_Clear bit = 0,
    @VideoMeetingID nvarchar(255) = NULL,
    @VideoJoinURL_Clear bit = 0,
    @VideoJoinURL nvarchar(1000) = NULL,
    @DialInDetails_Clear bit = 0,
    @DialInDetails nvarchar(1000) = NULL,
    @OrganizerPersonID uniqueidentifier,
    @Visibility nvarchar(20) = NULL,
    @ActualStartedAt_Clear bit = 0,
    @ActualStartedAt datetimeoffset = NULL,
    @ActualEndedAt_Clear bit = 0,
    @ActualEndedAt datetimeoffset = NULL,
    @CancelledAt_Clear bit = 0,
    @CancelledAt datetimeoffset = NULL,
    @CancellationReason_Clear bit = 0,
    @CancellationReason nvarchar(500) = NULL,
    @VideoRecordingURL_Clear bit = 0,
    @VideoRecordingURL nvarchar(1000) = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL,
    @TranscriptFetchStatus nvarchar(20) = NULL,
    @TranscriptFetchAttempts int = NULL,
    @TranscriptNextRetryAt_Clear bit = 0,
    @TranscriptNextRetryAt datetimeoffset = NULL,
    @TranscriptLastAttemptAt_Clear bit = 0,
    @TranscriptLastAttemptAt datetimeoffset = NULL,
    @TranscriptLastError_Clear bit = 0,
    @TranscriptLastError nvarchar(MAX) = NULL,
    @NotetakerSessionID_Clear bit = 0,
    @NotetakerSessionID uniqueidentifier = NULL,
    @MeetingProviderID_Clear bit = 0,
    @MeetingProviderID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[Meeting]
            (
                [ID],
                [Name],
                [Description],
                [TypeID],
                [SeriesID],
                [OccurrenceStartsAt],
                [Status],
                [StartsAt],
                [EndsAt],
                [TimeZone],
                [LocationType],
                [Location],
                [VideoMeetingID],
                [VideoJoinURL],
                [DialInDetails],
                [OrganizerPersonID],
                [Visibility],
                [ActualStartedAt],
                [ActualEndedAt],
                [CancelledAt],
                [CancellationReason],
                [VideoRecordingURL],
                [CreatedByPersonID],
                [TranscriptFetchStatus],
                [TranscriptFetchAttempts],
                [TranscriptNextRetryAt],
                [TranscriptLastAttemptAt],
                [TranscriptLastError],
                [NotetakerSessionID],
                [MeetingProviderID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, NULL) END,
                CASE WHEN @OccurrenceStartsAt_Clear = 1 THEN NULL ELSE ISNULL(@OccurrenceStartsAt, NULL) END,
                ISNULL(@Status, 'Scheduled'),
                @StartsAt,
                @EndsAt,
                @TimeZone,
                ISNULL(@LocationType, 'Virtual'),
                CASE WHEN @Location_Clear = 1 THEN NULL ELSE ISNULL(@Location, NULL) END,
                CASE WHEN @VideoMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@VideoMeetingID, NULL) END,
                CASE WHEN @VideoJoinURL_Clear = 1 THEN NULL ELSE ISNULL(@VideoJoinURL, NULL) END,
                CASE WHEN @DialInDetails_Clear = 1 THEN NULL ELSE ISNULL(@DialInDetails, NULL) END,
                @OrganizerPersonID,
                ISNULL(@Visibility, 'Standard'),
                CASE WHEN @ActualStartedAt_Clear = 1 THEN NULL ELSE ISNULL(@ActualStartedAt, NULL) END,
                CASE WHEN @ActualEndedAt_Clear = 1 THEN NULL ELSE ISNULL(@ActualEndedAt, NULL) END,
                CASE WHEN @CancelledAt_Clear = 1 THEN NULL ELSE ISNULL(@CancelledAt, NULL) END,
                CASE WHEN @CancellationReason_Clear = 1 THEN NULL ELSE ISNULL(@CancellationReason, NULL) END,
                CASE WHEN @VideoRecordingURL_Clear = 1 THEN NULL ELSE ISNULL(@VideoRecordingURL, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END,
                ISNULL(@TranscriptFetchStatus, 'Not Started'),
                ISNULL(@TranscriptFetchAttempts, 0),
                CASE WHEN @TranscriptNextRetryAt_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptNextRetryAt, NULL) END,
                CASE WHEN @TranscriptLastAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptLastAttemptAt, NULL) END,
                CASE WHEN @TranscriptLastError_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptLastError, NULL) END,
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END,
                CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[Meeting]
            (
                [Name],
                [Description],
                [TypeID],
                [SeriesID],
                [OccurrenceStartsAt],
                [Status],
                [StartsAt],
                [EndsAt],
                [TimeZone],
                [LocationType],
                [Location],
                [VideoMeetingID],
                [VideoJoinURL],
                [DialInDetails],
                [OrganizerPersonID],
                [Visibility],
                [ActualStartedAt],
                [ActualEndedAt],
                [CancelledAt],
                [CancellationReason],
                [VideoRecordingURL],
                [CreatedByPersonID],
                [TranscriptFetchStatus],
                [TranscriptFetchAttempts],
                [TranscriptNextRetryAt],
                [TranscriptLastAttemptAt],
                [TranscriptLastError],
                [NotetakerSessionID],
                [MeetingProviderID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, NULL) END,
                CASE WHEN @OccurrenceStartsAt_Clear = 1 THEN NULL ELSE ISNULL(@OccurrenceStartsAt, NULL) END,
                ISNULL(@Status, 'Scheduled'),
                @StartsAt,
                @EndsAt,
                @TimeZone,
                ISNULL(@LocationType, 'Virtual'),
                CASE WHEN @Location_Clear = 1 THEN NULL ELSE ISNULL(@Location, NULL) END,
                CASE WHEN @VideoMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@VideoMeetingID, NULL) END,
                CASE WHEN @VideoJoinURL_Clear = 1 THEN NULL ELSE ISNULL(@VideoJoinURL, NULL) END,
                CASE WHEN @DialInDetails_Clear = 1 THEN NULL ELSE ISNULL(@DialInDetails, NULL) END,
                @OrganizerPersonID,
                ISNULL(@Visibility, 'Standard'),
                CASE WHEN @ActualStartedAt_Clear = 1 THEN NULL ELSE ISNULL(@ActualStartedAt, NULL) END,
                CASE WHEN @ActualEndedAt_Clear = 1 THEN NULL ELSE ISNULL(@ActualEndedAt, NULL) END,
                CASE WHEN @CancelledAt_Clear = 1 THEN NULL ELSE ISNULL(@CancelledAt, NULL) END,
                CASE WHEN @CancellationReason_Clear = 1 THEN NULL ELSE ISNULL(@CancellationReason, NULL) END,
                CASE WHEN @VideoRecordingURL_Clear = 1 THEN NULL ELSE ISNULL(@VideoRecordingURL, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END,
                ISNULL(@TranscriptFetchStatus, 'Not Started'),
                ISNULL(@TranscriptFetchAttempts, 0),
                CASE WHEN @TranscriptNextRetryAt_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptNextRetryAt, NULL) END,
                CASE WHEN @TranscriptLastAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptLastAttemptAt, NULL) END,
                CASE WHEN @TranscriptLastError_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptLastError, NULL) END,
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END,
                CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetings] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meetings */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeeting]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeeting];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeeting]
    @ID uniqueidentifier,
    @Name nvarchar(255) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID_Clear bit = 0,
    @TypeID uniqueidentifier = NULL,
    @SeriesID_Clear bit = 0,
    @SeriesID uniqueidentifier = NULL,
    @OccurrenceStartsAt_Clear bit = 0,
    @OccurrenceStartsAt datetimeoffset = NULL,
    @Status nvarchar(20) = NULL,
    @StartsAt datetimeoffset = NULL,
    @EndsAt datetimeoffset = NULL,
    @TimeZone nvarchar(64) = NULL,
    @LocationType nvarchar(20) = NULL,
    @Location_Clear bit = 0,
    @Location nvarchar(500) = NULL,
    @VideoMeetingID_Clear bit = 0,
    @VideoMeetingID nvarchar(255) = NULL,
    @VideoJoinURL_Clear bit = 0,
    @VideoJoinURL nvarchar(1000) = NULL,
    @DialInDetails_Clear bit = 0,
    @DialInDetails nvarchar(1000) = NULL,
    @OrganizerPersonID uniqueidentifier = NULL,
    @Visibility nvarchar(20) = NULL,
    @ActualStartedAt_Clear bit = 0,
    @ActualStartedAt datetimeoffset = NULL,
    @ActualEndedAt_Clear bit = 0,
    @ActualEndedAt datetimeoffset = NULL,
    @CancelledAt_Clear bit = 0,
    @CancelledAt datetimeoffset = NULL,
    @CancellationReason_Clear bit = 0,
    @CancellationReason nvarchar(500) = NULL,
    @VideoRecordingURL_Clear bit = 0,
    @VideoRecordingURL nvarchar(1000) = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL,
    @TranscriptFetchStatus nvarchar(20) = NULL,
    @TranscriptFetchAttempts int = NULL,
    @TranscriptNextRetryAt_Clear bit = 0,
    @TranscriptNextRetryAt datetimeoffset = NULL,
    @TranscriptLastAttemptAt_Clear bit = 0,
    @TranscriptLastAttemptAt datetimeoffset = NULL,
    @TranscriptLastError_Clear bit = 0,
    @TranscriptLastError nvarchar(MAX) = NULL,
    @NotetakerSessionID_Clear bit = 0,
    @NotetakerSessionID uniqueidentifier = NULL,
    @MeetingProviderID_Clear bit = 0,
    @MeetingProviderID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[Meeting]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [TypeID] = CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, [TypeID]) END,
        [SeriesID] = CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, [SeriesID]) END,
        [OccurrenceStartsAt] = CASE WHEN @OccurrenceStartsAt_Clear = 1 THEN NULL ELSE ISNULL(@OccurrenceStartsAt, [OccurrenceStartsAt]) END,
        [Status] = ISNULL(@Status, [Status]),
        [StartsAt] = ISNULL(@StartsAt, [StartsAt]),
        [EndsAt] = ISNULL(@EndsAt, [EndsAt]),
        [TimeZone] = ISNULL(@TimeZone, [TimeZone]),
        [LocationType] = ISNULL(@LocationType, [LocationType]),
        [Location] = CASE WHEN @Location_Clear = 1 THEN NULL ELSE ISNULL(@Location, [Location]) END,
        [VideoMeetingID] = CASE WHEN @VideoMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@VideoMeetingID, [VideoMeetingID]) END,
        [VideoJoinURL] = CASE WHEN @VideoJoinURL_Clear = 1 THEN NULL ELSE ISNULL(@VideoJoinURL, [VideoJoinURL]) END,
        [DialInDetails] = CASE WHEN @DialInDetails_Clear = 1 THEN NULL ELSE ISNULL(@DialInDetails, [DialInDetails]) END,
        [OrganizerPersonID] = ISNULL(@OrganizerPersonID, [OrganizerPersonID]),
        [Visibility] = ISNULL(@Visibility, [Visibility]),
        [ActualStartedAt] = CASE WHEN @ActualStartedAt_Clear = 1 THEN NULL ELSE ISNULL(@ActualStartedAt, [ActualStartedAt]) END,
        [ActualEndedAt] = CASE WHEN @ActualEndedAt_Clear = 1 THEN NULL ELSE ISNULL(@ActualEndedAt, [ActualEndedAt]) END,
        [CancelledAt] = CASE WHEN @CancelledAt_Clear = 1 THEN NULL ELSE ISNULL(@CancelledAt, [CancelledAt]) END,
        [CancellationReason] = CASE WHEN @CancellationReason_Clear = 1 THEN NULL ELSE ISNULL(@CancellationReason, [CancellationReason]) END,
        [VideoRecordingURL] = CASE WHEN @VideoRecordingURL_Clear = 1 THEN NULL ELSE ISNULL(@VideoRecordingURL, [VideoRecordingURL]) END,
        [CreatedByPersonID] = CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, [CreatedByPersonID]) END,
        [TranscriptFetchStatus] = ISNULL(@TranscriptFetchStatus, [TranscriptFetchStatus]),
        [TranscriptFetchAttempts] = ISNULL(@TranscriptFetchAttempts, [TranscriptFetchAttempts]),
        [TranscriptNextRetryAt] = CASE WHEN @TranscriptNextRetryAt_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptNextRetryAt, [TranscriptNextRetryAt]) END,
        [TranscriptLastAttemptAt] = CASE WHEN @TranscriptLastAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptLastAttemptAt, [TranscriptLastAttemptAt]) END,
        [TranscriptLastError] = CASE WHEN @TranscriptLastError_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptLastError, [TranscriptLastError]) END,
        [NotetakerSessionID] = CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, [NotetakerSessionID]) END,
        [MeetingProviderID] = CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, [MeetingProviderID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetings] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetings]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the Meeting table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeeting]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeeting];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeeting
ON [${flyway:defaultSchema}].[Meeting]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[Meeting]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[Meeting] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meetings */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeeting]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeeting];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeeting]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[Meeting]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeeting] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeeting] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meetings */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeeting] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeeting] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskActivity]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskActivity];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskActivity]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @ActivityType nvarchar(50) = NULL,
    @PreviousValue_Clear bit = 0,
    @PreviousValue nvarchar(500) = NULL,
    @NewValue_Clear bit = 0,
    @NewValue nvarchar(500) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskActivity]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [PersonID] = CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, [PersonID]) END,
        [ActivityType] = ISNULL(@ActivityType, [ActivityType]),
        [PreviousValue] = CASE WHEN @PreviousValue_Clear = 1 THEN NULL ELSE ISNULL(@PreviousValue, [PreviousValue]) END,
        [NewValue] = CASE WHEN @NewValue_Clear = 1 THEN NULL ELSE ISNULL(@NewValue, [NewValue]) END,
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[TaskActivity] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[TaskActivity] WHERE [ID] = @ID
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskActivity] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskActivity] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskActivity] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskActivity table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskActivity]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskActivity];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskActivity
ON [${flyway:defaultSchema}].[TaskActivity]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskActivity]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskActivity] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Activities */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskActivity] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskActivity] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskActivity] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAgentRun]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAgentRun]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TaskID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID ON [${flyway:defaultSchema}].[TaskAgentRun] ([TaskID]);

-- Index for foreign key AIAgentRunID in table TaskAgentRun
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAgentRun]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAgentRun]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AIAgentRunID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID ON [${flyway:defaultSchema}].[TaskAgentRun] ([AIAgentRunID]);

/* Base View SQL for MJ_BizApps_Tasks: Task Agent Runs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: vwTaskAgentRuns
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Task Agent Runs
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TaskAgentRun
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTaskAgentRuns]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTaskAgentRuns];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTaskAgentRuns]
AS
SELECT
    t.*,
    mjBizAppsTasksTask_TaskID.[Name] AS [Task],
    MJAIAgentRun_AIAgentRunID.[RunName] AS [AIAgentRun]
FROM
    [${flyway:defaultSchema}].[TaskAgentRun] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_TaskID
  ON
    [t].[TaskID] = mjBizAppsTasksTask_TaskID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[AIAgentRun] AS MJAIAgentRun_AIAgentRunID
  ON
    [t].[AIAgentRunID] = MJAIAgentRun_AIAgentRunID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Agent Runs */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Agent Runs
-- Item: Permissions for vwTaskAgentRuns
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskAgentRuns] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTaskAgentRun]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTaskAgentRun];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTaskAgentRun]
    @ID uniqueidentifier = NULL,
    @TaskID uniqueidentifier,
    @AIAgentRunID uniqueidentifier,
    @Role nvarchar(30) = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TaskAgentRun]
            (
                [ID],
                [TaskID],
                [AIAgentRunID],
                [Role],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TaskID,
                @AIAgentRunID,
                ISNULL(@Role, 'Executed'),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TaskAgentRun]
            (
                [TaskID],
                [AIAgentRunID],
                [Role],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TaskID,
                @AIAgentRunID,
                ISNULL(@Role, 'Executed'),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTaskAgentRuns] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAgentRun] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAgentRun] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAgentRun] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Task Agent Runs */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAgentRun] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAgentRun] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAgentRun] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskAgentRun]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskAgentRun];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskAgentRun]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @AIAgentRunID uniqueidentifier = NULL,
    @Role nvarchar(30) = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskAgentRun]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [AIAgentRunID] = ISNULL(@AIAgentRunID, [AIAgentRunID]),
        [Role] = ISNULL(@Role, [Role]),
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskAgentRuns] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskAgentRuns]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAgentRun] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAgentRun] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAgentRun] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskAgentRun table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskAgentRun]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskAgentRun];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskAgentRun
ON [${flyway:defaultSchema}].[TaskAgentRun]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskAgentRun]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskAgentRun] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Agent Runs */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAgentRun] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAgentRun] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAgentRun] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTaskAgentRun]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskAgentRun];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskAgentRun]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TaskAgentRun]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAgentRun] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAgentRun] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAgentRun] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Task Agent Runs */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAgentRun] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAgentRun] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAgentRun] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskAssignment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskAssignment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskAssignment]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @AssigneeEntityID uniqueidentifier = NULL,
    @AssigneeRecordID nvarchar(450) = NULL,
    @RoleID_Clear bit = 0,
    @RoleID uniqueidentifier = NULL,
    @RoleNotes_Clear bit = 0,
    @RoleNotes nvarchar(255) = NULL,
    @Status nvarchar(50) = NULL,
    @AssignedByPersonID_Clear bit = 0,
    @AssignedByPersonID uniqueidentifier = NULL,
    @AssignedAt datetimeoffset = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskAssignment]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [AssigneeEntityID] = ISNULL(@AssigneeEntityID, [AssigneeEntityID]),
        [AssigneeRecordID] = ISNULL(@AssigneeRecordID, [AssigneeRecordID]),
        [RoleID] = CASE WHEN @RoleID_Clear = 1 THEN NULL ELSE ISNULL(@RoleID, [RoleID]) END,
        [RoleNotes] = CASE WHEN @RoleNotes_Clear = 1 THEN NULL ELSE ISNULL(@RoleNotes, [RoleNotes]) END,
        [Status] = ISNULL(@Status, [Status]),
        [AssignedByPersonID] = CASE WHEN @AssignedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AssignedByPersonID, [AssignedByPersonID]) END,
        [AssignedAt] = ISNULL(@AssignedAt, [AssignedAt]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskAssignments] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskAssignments]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskAssignment table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskAssignment]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskAssignment];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskAssignment
ON [${flyway:defaultSchema}].[TaskAssignment]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskAssignment]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskAssignment] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Assignments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskAssignment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskCheckIn]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskCheckIn];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskCheckIn]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @AuthorPersonID_Clear bit = 0,
    @AuthorPersonID uniqueidentifier = NULL,
    @AuthorUserID_Clear bit = 0,
    @AuthorUserID uniqueidentifier = NULL,
    @ReportedByAIAgentID_Clear bit = 0,
    @ReportedByAIAgentID uniqueidentifier = NULL,
    @CheckInAt datetimeoffset = NULL,
    @HealthStatus nvarchar(20) = NULL,
    @ConfidenceScore_Clear bit = 0,
    @ConfidenceScore int = NULL,
    @PreviousValue_Clear bit = 0,
    @PreviousValue decimal(18, 4) = NULL,
    @NewValue_Clear bit = 0,
    @NewValue decimal(18, 4) = NULL,
    @PercentComplete_Clear bit = 0,
    @PercentComplete int = NULL,
    @Summary nvarchar(MAX) = NULL,
    @Blockers_Clear bit = 0,
    @Blockers nvarchar(MAX) = NULL,
    @NextSteps_Clear bit = 0,
    @NextSteps nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskCheckIn]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [AuthorPersonID] = CASE WHEN @AuthorPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AuthorPersonID, [AuthorPersonID]) END,
        [AuthorUserID] = CASE WHEN @AuthorUserID_Clear = 1 THEN NULL ELSE ISNULL(@AuthorUserID, [AuthorUserID]) END,
        [ReportedByAIAgentID] = CASE WHEN @ReportedByAIAgentID_Clear = 1 THEN NULL ELSE ISNULL(@ReportedByAIAgentID, [ReportedByAIAgentID]) END,
        [CheckInAt] = ISNULL(@CheckInAt, [CheckInAt]),
        [HealthStatus] = ISNULL(@HealthStatus, [HealthStatus]),
        [ConfidenceScore] = CASE WHEN @ConfidenceScore_Clear = 1 THEN NULL ELSE ISNULL(@ConfidenceScore, [ConfidenceScore]) END,
        [PreviousValue] = CASE WHEN @PreviousValue_Clear = 1 THEN NULL ELSE ISNULL(@PreviousValue, [PreviousValue]) END,
        [NewValue] = CASE WHEN @NewValue_Clear = 1 THEN NULL ELSE ISNULL(@NewValue, [NewValue]) END,
        [PercentComplete] = CASE WHEN @PercentComplete_Clear = 1 THEN NULL ELSE ISNULL(@PercentComplete, [PercentComplete]) END,
        [Summary] = ISNULL(@Summary, [Summary]),
        [Blockers] = CASE WHEN @Blockers_Clear = 1 THEN NULL ELSE ISNULL(@Blockers, [Blockers]) END,
        [NextSteps] = CASE WHEN @NextSteps_Clear = 1 THEN NULL ELSE ISNULL(@NextSteps, [NextSteps]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskCheckIns] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskCheckIns]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskCheckIn] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskCheckIn] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskCheckIn] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskCheckIn table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskCheckIn]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskCheckIn];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskCheckIn
ON [${flyway:defaultSchema}].[TaskCheckIn]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskCheckIn]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskCheckIn] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Check Ins */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskCheckIn] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskCheckIn] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskCheckIn] TO [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID D5514B62-2D3E-4552-A46B-1FDF38E80353 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='D5514B62-2D3E-4552-A46B-1FDF38E80353', @RelatedEntityNameFieldMap='Task';

/* SQL text to update entity field related entity name field map for entity field ID 18D0D5BF-D2BF-4647-B0F1-4FB477D4753F */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='18D0D5BF-D2BF-4647-B0F1-4FB477D4753F', @RelatedEntityNameFieldMap='AgentRun';

/* spUpdate SQL for MJ_BizApps_Tasks: Task Comments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Comments
-- Item: spUpdateTaskComment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR TaskComment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskComment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskComment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskComment]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @ParentID_Clear bit = 0,
    @ParentID uniqueidentifier = NULL,
    @PersonID uniqueidentifier = NULL,
    @Content nvarchar(MAX) = NULL,
    @IsEdited bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskComment]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [ParentID] = CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, [ParentID]) END,
        [PersonID] = ISNULL(@PersonID, [PersonID]),
        [Content] = ISNULL(@Content, [Content]),
        [IsEdited] = ISNULL(@IsEdited, [IsEdited]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskComments] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskComments]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskComment table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskComment]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskComment];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskComment
ON [${flyway:defaultSchema}].[TaskComment]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskComment]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskComment] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Comments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskComment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @Code nvarchar(50) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @Sequence int = NULL,
    @IsTerminal bit = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskDecisionOutcome]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Code] = ISNULL(@Code, [Code]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [IsTerminal] = ISNULL(@IsTerminal, [IsTerminal]),
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskDecisionOutcomes] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskDecisionOutcomes]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskDecisionOutcome table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskDecisionOutcome]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskDecisionOutcome];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskDecisionOutcome
ON [${flyway:defaultSchema}].[TaskDecisionOutcome]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskDecisionOutcome]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskDecisionOutcome] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Decision Outcomes */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecisionOutcome] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskDecision]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskDecision];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskDecision]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @OutcomeID uniqueidentifier = NULL,
    @DecidedByPersonID_Clear bit = 0,
    @DecidedByPersonID uniqueidentifier = NULL,
    @DecidedAt datetimeoffset = NULL,
    @DecisionNotes_Clear bit = 0,
    @DecisionNotes nvarchar(MAX) = NULL,
    @TaskAssignmentID_Clear bit = 0,
    @TaskAssignmentID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskDecision]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [OutcomeID] = ISNULL(@OutcomeID, [OutcomeID]),
        [DecidedByPersonID] = CASE WHEN @DecidedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@DecidedByPersonID, [DecidedByPersonID]) END,
        [DecidedAt] = ISNULL(@DecidedAt, [DecidedAt]),
        [DecisionNotes] = CASE WHEN @DecisionNotes_Clear = 1 THEN NULL ELSE ISNULL(@DecisionNotes, [DecisionNotes]) END,
        [TaskAssignmentID] = CASE WHEN @TaskAssignmentID_Clear = 1 THEN NULL ELSE ISNULL(@TaskAssignmentID, [TaskAssignmentID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskDecisions] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskDecisions]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecision] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecision] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecision] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskDecision table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskDecision]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskDecision];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskDecision
ON [${flyway:defaultSchema}].[TaskDecision]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskDecision]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskDecision] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Decisions */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecision] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecision] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDecision] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskDependency]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskDependency];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskDependency]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @DependsOnTaskID uniqueidentifier = NULL,
    @DependencyType nvarchar(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskDependency]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [DependsOnTaskID] = ISNULL(@DependsOnTaskID, [DependsOnTaskID]),
        [DependencyType] = ISNULL(@DependencyType, [DependencyType]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskDependencies] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskDependencies]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDependency] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDependency] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDependency] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskDependency table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskDependency]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskDependency];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskDependency
ON [${flyway:defaultSchema}].[TaskDependency]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskDependency]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskDependency] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Dependencies */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDependency] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDependency] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskDependency] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskLink]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @EntityID uniqueidentifier = NULL,
    @RecordID nvarchar(450) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskLink]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [EntityID] = ISNULL(@EntityID, [EntityID]),
        [RecordID] = ISNULL(@RecordID, [RecordID]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskLinks] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskLinks]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskLink] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskLink table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskLink]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskLink];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskLink
ON [${flyway:defaultSchema}].[TaskLink]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskLink]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskLink] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskLink] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskNotificationConfig]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig]
    @ID uniqueidentifier,
    @TaskTypeID_Clear bit = 0,
    @TaskTypeID uniqueidentifier = NULL,
    @OverdueNotificationsEnabled bit = NULL,
    @OverdueGracePeriodHours int = NULL,
    @OverdueRepeatIntervalHours_Clear bit = 0,
    @OverdueRepeatIntervalHours int = NULL,
    @NotifyAssignees bit = NULL,
    @NotifyCreator bit = NULL,
    @OverdueActionID_Clear bit = 0,
    @OverdueActionID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskNotificationConfig]
    SET
        [TaskTypeID] = CASE WHEN @TaskTypeID_Clear = 1 THEN NULL ELSE ISNULL(@TaskTypeID, [TaskTypeID]) END,
        [OverdueNotificationsEnabled] = ISNULL(@OverdueNotificationsEnabled, [OverdueNotificationsEnabled]),
        [OverdueGracePeriodHours] = ISNULL(@OverdueGracePeriodHours, [OverdueGracePeriodHours]),
        [OverdueRepeatIntervalHours] = CASE WHEN @OverdueRepeatIntervalHours_Clear = 1 THEN NULL ELSE ISNULL(@OverdueRepeatIntervalHours, [OverdueRepeatIntervalHours]) END,
        [NotifyAssignees] = ISNULL(@NotifyAssignees, [NotifyAssignees]),
        [NotifyCreator] = ISNULL(@NotifyCreator, [NotifyCreator]),
        [OverdueActionID] = CASE WHEN @OverdueActionID_Clear = 1 THEN NULL ELSE ISNULL(@OverdueActionID, [OverdueActionID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskNotificationConfigs] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskNotificationConfigs]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskNotificationConfig table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskNotificationConfig]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskNotificationConfig];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskNotificationConfig
ON [${flyway:defaultSchema}].[TaskNotificationConfig]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskNotificationConfig]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskNotificationConfig] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Notification Configs */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationConfig] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskNotificationLog]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskNotificationLog];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskNotificationLog]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @NotificationType nvarchar(50) = NULL,
    @NotifiedUserID uniqueidentifier = NULL,
    @NotifiedAt datetimeoffset = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskNotificationLog]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [NotificationType] = ISNULL(@NotificationType, [NotificationType]),
        [NotifiedUserID] = ISNULL(@NotifiedUserID, [NotifiedUserID]),
        [NotifiedAt] = ISNULL(@NotifiedAt, [NotifiedAt]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[TaskNotificationLog] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[TaskNotificationLog] WHERE [ID] = @ID
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationLog] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationLog] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationLog] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskNotificationLog table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskNotificationLog]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskNotificationLog];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskNotificationLog
ON [${flyway:defaultSchema}].[TaskNotificationLog]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskNotificationLog]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskNotificationLog] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Notification Logs */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationLog] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationLog] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskNotificationLog] TO [cdp_Developer], [cdp_Integration];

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
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TaskRiskAssessment
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTaskRiskAssessments]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTaskRiskAssessments];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTaskRiskAssessments]
AS
SELECT
    t.*,
    mjBizAppsTasksTask_TaskID.[Name] AS [Task],
    MJAIAgentRun_AgentRunID.[RunName] AS [AgentRun]
FROM
    [${flyway:defaultSchema}].[TaskRiskAssessment] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_TaskID
  ON
    [t].[TaskID] = mjBizAppsTasksTask_TaskID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[AIAgentRun] AS MJAIAgentRun_AgentRunID
  ON
    [t].[AgentRunID] = MJAIAgentRun_AgentRunID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Risk Assessments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Risk Assessments
-- Item: Permissions for vwTaskRiskAssessments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskRiskAssessments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTaskRiskAssessment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTaskRiskAssessment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTaskRiskAssessment]
    @ID uniqueidentifier = NULL,
    @TaskID uniqueidentifier,
    @AssessedAt datetimeoffset = NULL,
    @ForecastCompletionDate_Clear bit = 0,
    @ForecastCompletionDate datetimeoffset = NULL,
    @ForecastConfidence_Clear bit = 0,
    @ForecastConfidence int = NULL,
    @HealthStatus nvarchar(20) = NULL,
    @MLBreachProbability_Clear bit = 0,
    @MLBreachProbability decimal(5, 4) = NULL,
    @Risks nvarchar(MAX) = NULL,
    @AgentRunID_Clear bit = 0,
    @AgentRunID uniqueidentifier = NULL,
    @PromptTokens_Clear bit = 0,
    @PromptTokens int = NULL,
    @CompletionTokens_Clear bit = 0,
    @CompletionTokens int = NULL,
    @TotalCostUSD_Clear bit = 0,
    @TotalCostUSD decimal(19, 8) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TaskRiskAssessment]
            (
                [ID],
                [TaskID],
                [AssessedAt],
                [ForecastCompletionDate],
                [ForecastConfidence],
                [HealthStatus],
                [MLBreachProbability],
                [Risks],
                [AgentRunID],
                [PromptTokens],
                [CompletionTokens],
                [TotalCostUSD]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TaskID,
                ISNULL(@AssessedAt, sysdatetimeoffset()),
                CASE WHEN @ForecastCompletionDate_Clear = 1 THEN NULL ELSE ISNULL(@ForecastCompletionDate, NULL) END,
                CASE WHEN @ForecastConfidence_Clear = 1 THEN NULL ELSE ISNULL(@ForecastConfidence, NULL) END,
                ISNULL(@HealthStatus, 'OnTrack'),
                CASE WHEN @MLBreachProbability_Clear = 1 THEN NULL ELSE ISNULL(@MLBreachProbability, NULL) END,
                ISNULL(@Risks, '[]'),
                CASE WHEN @AgentRunID_Clear = 1 THEN NULL ELSE ISNULL(@AgentRunID, NULL) END,
                CASE WHEN @PromptTokens_Clear = 1 THEN NULL ELSE ISNULL(@PromptTokens, NULL) END,
                CASE WHEN @CompletionTokens_Clear = 1 THEN NULL ELSE ISNULL(@CompletionTokens, NULL) END,
                CASE WHEN @TotalCostUSD_Clear = 1 THEN NULL ELSE ISNULL(@TotalCostUSD, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TaskRiskAssessment]
            (
                [TaskID],
                [AssessedAt],
                [ForecastCompletionDate],
                [ForecastConfidence],
                [HealthStatus],
                [MLBreachProbability],
                [Risks],
                [AgentRunID],
                [PromptTokens],
                [CompletionTokens],
                [TotalCostUSD]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TaskID,
                ISNULL(@AssessedAt, sysdatetimeoffset()),
                CASE WHEN @ForecastCompletionDate_Clear = 1 THEN NULL ELSE ISNULL(@ForecastCompletionDate, NULL) END,
                CASE WHEN @ForecastConfidence_Clear = 1 THEN NULL ELSE ISNULL(@ForecastConfidence, NULL) END,
                ISNULL(@HealthStatus, 'OnTrack'),
                CASE WHEN @MLBreachProbability_Clear = 1 THEN NULL ELSE ISNULL(@MLBreachProbability, NULL) END,
                ISNULL(@Risks, '[]'),
                CASE WHEN @AgentRunID_Clear = 1 THEN NULL ELSE ISNULL(@AgentRunID, NULL) END,
                CASE WHEN @PromptTokens_Clear = 1 THEN NULL ELSE ISNULL(@PromptTokens, NULL) END,
                CASE WHEN @CompletionTokens_Clear = 1 THEN NULL ELSE ISNULL(@CompletionTokens, NULL) END,
                CASE WHEN @TotalCostUSD_Clear = 1 THEN NULL ELSE ISNULL(@TotalCostUSD, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTaskRiskAssessments] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Task Risk Assessments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskRiskAssessment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskRiskAssessment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @AssessedAt datetimeoffset = NULL,
    @ForecastCompletionDate_Clear bit = 0,
    @ForecastCompletionDate datetimeoffset = NULL,
    @ForecastConfidence_Clear bit = 0,
    @ForecastConfidence int = NULL,
    @HealthStatus nvarchar(20) = NULL,
    @MLBreachProbability_Clear bit = 0,
    @MLBreachProbability decimal(5, 4) = NULL,
    @Risks nvarchar(MAX) = NULL,
    @AgentRunID_Clear bit = 0,
    @AgentRunID uniqueidentifier = NULL,
    @PromptTokens_Clear bit = 0,
    @PromptTokens int = NULL,
    @CompletionTokens_Clear bit = 0,
    @CompletionTokens int = NULL,
    @TotalCostUSD_Clear bit = 0,
    @TotalCostUSD decimal(19, 8) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskRiskAssessment]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [AssessedAt] = ISNULL(@AssessedAt, [AssessedAt]),
        [ForecastCompletionDate] = CASE WHEN @ForecastCompletionDate_Clear = 1 THEN NULL ELSE ISNULL(@ForecastCompletionDate, [ForecastCompletionDate]) END,
        [ForecastConfidence] = CASE WHEN @ForecastConfidence_Clear = 1 THEN NULL ELSE ISNULL(@ForecastConfidence, [ForecastConfidence]) END,
        [HealthStatus] = ISNULL(@HealthStatus, [HealthStatus]),
        [MLBreachProbability] = CASE WHEN @MLBreachProbability_Clear = 1 THEN NULL ELSE ISNULL(@MLBreachProbability, [MLBreachProbability]) END,
        [Risks] = ISNULL(@Risks, [Risks]),
        [AgentRunID] = CASE WHEN @AgentRunID_Clear = 1 THEN NULL ELSE ISNULL(@AgentRunID, [AgentRunID]) END,
        [PromptTokens] = CASE WHEN @PromptTokens_Clear = 1 THEN NULL ELSE ISNULL(@PromptTokens, [PromptTokens]) END,
        [CompletionTokens] = CASE WHEN @CompletionTokens_Clear = 1 THEN NULL ELSE ISNULL(@CompletionTokens, [CompletionTokens]) END,
        [TotalCostUSD] = CASE WHEN @TotalCostUSD_Clear = 1 THEN NULL ELSE ISNULL(@TotalCostUSD, [TotalCostUSD]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskRiskAssessments] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskRiskAssessments]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskRiskAssessment table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskRiskAssessment]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskRiskAssessment];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskRiskAssessment
ON [${flyway:defaultSchema}].[TaskRiskAssessment]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskRiskAssessment]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskRiskAssessment] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Risk Assessments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRiskAssessment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTaskRiskAssessment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TaskRiskAssessment]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Task Risk Assessments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskRiskAssessment] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskRole]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskRole];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskRole]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @Sequence int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskRole]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskRoles] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskRoles]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRole] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRole] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRole] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskRole table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskRole]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskRole];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskRole
ON [${flyway:defaultSchema}].[TaskRole]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskRole]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskRole] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Roles */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRole] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRole] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskRole] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTagLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTagLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTagLink]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @TagID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTagLink]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [TagID] = ISNULL(@TagID, [TagID]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTagLinks] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTagLinks]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTagLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTagLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTagLink] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTagLink table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTagLink]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTagLink];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTagLink
ON [${flyway:defaultSchema}].[TaskTagLink]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTagLink]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTagLink] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Tag Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTagLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTagLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTagLink] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTag]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTag];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTag]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @ColorCode_Clear bit = 0,
    @ColorCode nvarchar(20) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTag]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [ColorCode] = CASE WHEN @ColorCode_Clear = 1 THEN NULL ELSE ISNULL(@ColorCode, [ColorCode]) END,
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTags] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTags]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTag] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTag] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTag] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTag table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTag]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTag];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTag
ON [${flyway:defaultSchema}].[TaskTag]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTag]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTag] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Tags */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTag] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTag] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTag] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency]
    @ID uniqueidentifier,
    @ItemID uniqueidentifier = NULL,
    @DependsOnItemID uniqueidentifier = NULL,
    @DependencyType nvarchar(50) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTemplateItemDependency]
    SET
        [ItemID] = ISNULL(@ItemID, [ItemID]),
        [DependsOnItemID] = ISNULL(@DependsOnItemID, [DependsOnItemID]),
        [DependencyType] = ISNULL(@DependencyType, [DependencyType]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTemplateItemDependencies] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTemplateItemDependencies]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTemplateItemDependency table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTemplateItemDependency]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTemplateItemDependency];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTemplateItemDependency
ON [${flyway:defaultSchema}].[TaskTemplateItemDependency]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTemplateItemDependency]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTemplateItemDependency] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Template Item Dependencies */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemDependency] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole]
    @ID uniqueidentifier,
    @ItemID uniqueidentifier = NULL,
    @RoleID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTemplateItemRole]
    SET
        [ItemID] = ISNULL(@ItemID, [ItemID]),
        [RoleID] = ISNULL(@RoleID, [RoleID]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTemplateItemRoles] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTemplateItemRoles]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTemplateItemRole table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTemplateItemRole]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTemplateItemRole];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTemplateItemRole
ON [${flyway:defaultSchema}].[TaskTemplateItemRole]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTemplateItemRole]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTemplateItemRole] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Template Item Roles */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItemRole] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTemplateItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTemplateItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTemplateItem]
    @ID uniqueidentifier,
    @TemplateID uniqueidentifier = NULL,
    @Name nvarchar(255) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @ParentItemID_Clear bit = 0,
    @ParentItemID uniqueidentifier = NULL,
    @Priority nvarchar(20) = NULL,
    @DaysFromStart_Clear bit = 0,
    @DaysFromStart int = NULL,
    @HoursEstimated_Clear bit = 0,
    @HoursEstimated decimal(8, 2) = NULL,
    @Sequence int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTemplateItem]
    SET
        [TemplateID] = ISNULL(@TemplateID, [TemplateID]),
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [ParentItemID] = CASE WHEN @ParentItemID_Clear = 1 THEN NULL ELSE ISNULL(@ParentItemID, [ParentItemID]) END,
        [Priority] = ISNULL(@Priority, [Priority]),
        [DaysFromStart] = CASE WHEN @DaysFromStart_Clear = 1 THEN NULL ELSE ISNULL(@DaysFromStart, [DaysFromStart]) END,
        [HoursEstimated] = CASE WHEN @HoursEstimated_Clear = 1 THEN NULL ELSE ISNULL(@HoursEstimated, [HoursEstimated]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTemplateItems] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTemplateItems]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItem] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTemplateItem table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTemplateItem]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTemplateItem];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTemplateItem
ON [${flyway:defaultSchema}].[TaskTemplateItem]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTemplateItem]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTemplateItem] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Template Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTemplateItem] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntry]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntry]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TaskID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID ON [${flyway:defaultSchema}].[TaskTimeEntry] ([TaskID]);

-- Index for foreign key PersonID in table TaskTimeEntry
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntry]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntry]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID ON [${flyway:defaultSchema}].[TaskTimeEntry] ([PersonID]);

-- Index for foreign key TimesheetID in table TaskTimeEntry
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntry]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntry]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TimesheetID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID ON [${flyway:defaultSchema}].[TaskTimeEntry] ([TimesheetID]);

/* Base View SQL for MJ_BizApps_Tasks: Task Time Entries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: vwTaskTimeEntries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Task Time Entries
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TaskTimeEntry
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTaskTimeEntries]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTaskTimeEntries];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTaskTimeEntries]
AS
SELECT
    t.*,
    mjBizAppsTasksTask_TaskID.[Name] AS [Task],
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person]
FROM
    [${flyway:defaultSchema}].[TaskTimeEntry] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_TaskID
  ON
    [t].[TaskID] = mjBizAppsTasksTask_TaskID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [t].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Time Entries */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entries
-- Item: Permissions for vwTaskTimeEntries
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntries] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTaskTimeEntry]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTaskTimeEntry];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTaskTimeEntry]
    @ID uniqueidentifier = NULL,
    @TaskID uniqueidentifier,
    @PersonID uniqueidentifier,
    @WorkDate date,
    @Minutes int,
    @StartedAt_Clear bit = 0,
    @StartedAt datetimeoffset = NULL,
    @EndedAt_Clear bit = 0,
    @EndedAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @Source nvarchar(20) = NULL,
    @IsBillable bit = NULL,
    @TimesheetID_Clear bit = 0,
    @TimesheetID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TaskTimeEntry]
            (
                [ID],
                [TaskID],
                [PersonID],
                [WorkDate],
                [Minutes],
                [StartedAt],
                [EndedAt],
                [Notes],
                [Source],
                [IsBillable],
                [TimesheetID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TaskID,
                @PersonID,
                @WorkDate,
                @Minutes,
                CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, NULL) END,
                CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                ISNULL(@Source, 'Manual'),
                ISNULL(@IsBillable, 0),
                CASE WHEN @TimesheetID_Clear = 1 THEN NULL ELSE ISNULL(@TimesheetID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TaskTimeEntry]
            (
                [TaskID],
                [PersonID],
                [WorkDate],
                [Minutes],
                [StartedAt],
                [EndedAt],
                [Notes],
                [Source],
                [IsBillable],
                [TimesheetID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TaskID,
                @PersonID,
                @WorkDate,
                @Minutes,
                CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, NULL) END,
                CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                ISNULL(@Source, 'Manual'),
                ISNULL(@IsBillable, 0),
                CASE WHEN @TimesheetID_Clear = 1 THEN NULL ELSE ISNULL(@TimesheetID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTaskTimeEntries] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntry] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntry] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntry] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entries */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntry] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntry] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntry] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTimeEntry]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTimeEntry];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTimeEntry]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @PersonID uniqueidentifier = NULL,
    @WorkDate date = NULL,
    @Minutes int = NULL,
    @StartedAt_Clear bit = 0,
    @StartedAt datetimeoffset = NULL,
    @EndedAt_Clear bit = 0,
    @EndedAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @Source nvarchar(20) = NULL,
    @IsBillable bit = NULL,
    @TimesheetID_Clear bit = 0,
    @TimesheetID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTimeEntry]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [PersonID] = ISNULL(@PersonID, [PersonID]),
        [WorkDate] = ISNULL(@WorkDate, [WorkDate]),
        [Minutes] = ISNULL(@Minutes, [Minutes]),
        [StartedAt] = CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, [StartedAt]) END,
        [EndedAt] = CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, [EndedAt]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [Source] = ISNULL(@Source, [Source]),
        [IsBillable] = ISNULL(@IsBillable, [IsBillable]),
        [TimesheetID] = CASE WHEN @TimesheetID_Clear = 1 THEN NULL ELSE ISNULL(@TimesheetID, [TimesheetID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTimeEntries] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTimeEntries]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntry] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntry] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntry] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTimeEntry table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTimeEntry]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTimeEntry];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTimeEntry
ON [${flyway:defaultSchema}].[TaskTimeEntry]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTimeEntry]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTimeEntry] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Time Entries */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntry] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntry] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntry] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTaskTimeEntry]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskTimeEntry];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskTimeEntry]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TaskTimeEntry]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntry] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntry] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntry] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Task Time Entries */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntry] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntry] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntry] TO [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID 020F4305-A70A-44EA-B5DA-7242434E2297 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='020F4305-A70A-44EA-B5DA-7242434E2297', @RelatedEntityNameFieldMap='RecurrenceTemplate';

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntryLink]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntryLink]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TaskTimeEntryID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID ON [${flyway:defaultSchema}].[TaskTimeEntryLink] ([TaskTimeEntryID]);

-- Index for foreign key EntityID in table TaskTimeEntryLink
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntryLink]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskTimeEntryLink]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'EntityID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID ON [${flyway:defaultSchema}].[TaskTimeEntryLink] ([EntityID]);

/* Base View SQL for MJ_BizApps_Tasks: Task Time Entry Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: vwTaskTimeEntryLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Task Time Entry Links
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TaskTimeEntryLink
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTaskTimeEntryLinks]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTaskTimeEntryLinks];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTaskTimeEntryLinks]
AS
SELECT
    t.*,
    MJEntity_EntityID.[Name] AS [Entity]
FROM
    [${flyway:defaultSchema}].[TaskTimeEntryLink] AS t
LEFT OUTER JOIN
    [${mjSchema}].[Entity] AS MJEntity_EntityID
  ON
    [t].[EntityID] = MJEntity_EntityID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Time Entry Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Time Entry Links
-- Item: Permissions for vwTaskTimeEntryLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTaskTimeEntryLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink]
    @ID uniqueidentifier = NULL,
    @TaskTimeEntryID uniqueidentifier,
    @EntityID uniqueidentifier,
    @RecordID nvarchar(450),
    @Relationship nvarchar(30) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TaskTimeEntryLink]
            (
                [ID],
                [TaskTimeEntryID],
                [EntityID],
                [RecordID],
                [Relationship]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TaskTimeEntryID,
                @EntityID,
                @RecordID,
                ISNULL(@Relationship, 'Related')
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TaskTimeEntryLink]
            (
                [TaskTimeEntryID],
                [EntityID],
                [RecordID],
                [Relationship]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TaskTimeEntryID,
                @EntityID,
                @RecordID,
                ISNULL(@Relationship, 'Related')
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimeEntryLink] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink]
    @ID uniqueidentifier,
    @TaskTimeEntryID uniqueidentifier = NULL,
    @EntityID uniqueidentifier = NULL,
    @RecordID nvarchar(450) = NULL,
    @Relationship nvarchar(30) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTimeEntryLink]
    SET
        [TaskTimeEntryID] = ISNULL(@TaskTimeEntryID, [TaskTimeEntryID]),
        [EntityID] = ISNULL(@EntityID, [EntityID]),
        [RecordID] = ISNULL(@RecordID, [RecordID]),
        [Relationship] = ISNULL(@Relationship, [Relationship]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTimeEntryLinks] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTimeEntryLinks]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTimeEntryLink table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTimeEntryLink]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTimeEntryLink];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTimeEntryLink
ON [${flyway:defaultSchema}].[TaskTimeEntryLink]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTimeEntryLink]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTimeEntryLink] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimeEntryLink] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TaskTimeEntryLink]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Task Time Entry Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimeEntryLink] TO [cdp_Developer], [cdp_Integration];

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
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TaskTimer
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTaskTimers]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTaskTimers];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTaskTimers]
AS
SELECT
    t.*,
    mjBizAppsTasksTask_TaskID.[Name] AS [Task],
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person]
FROM
    [${flyway:defaultSchema}].[TaskTimer] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_TaskID
  ON
    [t].[TaskID] = mjBizAppsTasksTask_TaskID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [t].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Timers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Timers
-- Item: Permissions for vwTaskTimers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskTimers] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTaskTimer]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTaskTimer];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTaskTimer]
    @ID uniqueidentifier = NULL,
    @TaskID uniqueidentifier,
    @PersonID uniqueidentifier,
    @StartedAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @IsBillable bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TaskTimer]
            (
                [ID],
                [TaskID],
                [PersonID],
                [StartedAt],
                [Notes],
                [IsBillable]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TaskID,
                @PersonID,
                ISNULL(@StartedAt, sysdatetimeoffset()),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                ISNULL(@IsBillable, 0)
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TaskTimer]
            (
                [TaskID],
                [PersonID],
                [StartedAt],
                [Notes],
                [IsBillable]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TaskID,
                @PersonID,
                ISNULL(@StartedAt, sysdatetimeoffset()),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                ISNULL(@IsBillable, 0)
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTaskTimers] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimer] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimer] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimer] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Task Timers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimer] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimer] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskTimer] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTimer]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTimer];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTimer]
    @ID uniqueidentifier,
    @TaskID uniqueidentifier = NULL,
    @PersonID uniqueidentifier = NULL,
    @StartedAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @IsBillable bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTimer]
    SET
        [TaskID] = ISNULL(@TaskID, [TaskID]),
        [PersonID] = ISNULL(@PersonID, [PersonID]),
        [StartedAt] = ISNULL(@StartedAt, [StartedAt]),
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [IsBillable] = ISNULL(@IsBillable, [IsBillable]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTimers] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTimers]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimer] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimer] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimer] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTimer table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTimer]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTimer];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTimer
ON [${flyway:defaultSchema}].[TaskTimer]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTimer]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTimer] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Timers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimer] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimer] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTimer] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTaskTimer]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskTimer];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskTimer]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TaskTimer]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimer] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimer] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimer] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Task Timers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimer] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimer] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskTimer] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskTypeStatus]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTypeStatus];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskTypeStatus]
    @ID uniqueidentifier,
    @TaskTypeID uniqueidentifier = NULL,
    @Name nvarchar(100) = NULL,
    @Code nvarchar(50) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @MacroStatus nvarchar(20) = NULL,
    @Sequence int = NULL,
    @IsDefault bit = NULL,
    @IsTerminal bit = NULL,
    @Color_Clear bit = 0,
    @Color nvarchar(50) = NULL,
    @IconClass_Clear bit = 0,
    @IconClass nvarchar(100) = NULL,
    @OnEnterActionID_Clear bit = 0,
    @OnEnterActionID uniqueidentifier = NULL,
    @OnExitActionID_Clear bit = 0,
    @OnExitActionID uniqueidentifier = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskTypeStatus]
    SET
        [TaskTypeID] = ISNULL(@TaskTypeID, [TaskTypeID]),
        [Name] = ISNULL(@Name, [Name]),
        [Code] = ISNULL(@Code, [Code]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [MacroStatus] = ISNULL(@MacroStatus, [MacroStatus]),
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [IsDefault] = ISNULL(@IsDefault, [IsDefault]),
        [IsTerminal] = ISNULL(@IsTerminal, [IsTerminal]),
        [Color] = CASE WHEN @Color_Clear = 1 THEN NULL ELSE ISNULL(@Color, [Color]) END,
        [IconClass] = CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, [IconClass]) END,
        [OnEnterActionID] = CASE WHEN @OnEnterActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnEnterActionID, [OnEnterActionID]) END,
        [OnExitActionID] = CASE WHEN @OnExitActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnExitActionID, [OnExitActionID]) END,
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTypeStatus] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTypeStatus]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTypeStatus] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTypeStatus] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTypeStatus] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskTypeStatus table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskTypeStatus]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskTypeStatus];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskTypeStatus
ON [${flyway:defaultSchema}].[TaskTypeStatus]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskTypeStatus]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskTypeStatus] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Type Status */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTypeStatus] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTypeStatus] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskTypeStatus] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTaskType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTaskType]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @IconClass_Clear bit = 0,
    @IconClass nvarchar(100) = NULL,
    @DefaultPriority nvarchar(20) = NULL,
    @OnAssignActionID_Clear bit = 0,
    @OnAssignActionID uniqueidentifier = NULL,
    @OnCompleteActionID_Clear bit = 0,
    @OnCompleteActionID uniqueidentifier = NULL,
    @OnOverdueActionID_Clear bit = 0,
    @OnOverdueActionID uniqueidentifier = NULL,
    @OnPercentChangeActionID_Clear bit = 0,
    @OnPercentChangeActionID uniqueidentifier = NULL,
    @IsActive bit = NULL,
    @OnRejectActionID_Clear bit = 0,
    @OnRejectActionID uniqueidentifier = NULL,
    @OnCancelActionID_Clear bit = 0,
    @OnCancelActionID uniqueidentifier = NULL,
    @Code nvarchar(50) = NULL,
    @OnCreateActionID_Clear bit = 0,
    @OnCreateActionID uniqueidentifier = NULL,
    @OnStatusChangeActionID_Clear bit = 0,
    @OnStatusChangeActionID uniqueidentifier = NULL,
    @IsApproval bit = NULL,
    @ExtensionEntity_Clear bit = 0,
    @ExtensionEntity nvarchar(255) = NULL,
    @RequiresAssigneeDecision bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TaskType]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [IconClass] = CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, [IconClass]) END,
        [DefaultPriority] = ISNULL(@DefaultPriority, [DefaultPriority]),
        [OnAssignActionID] = CASE WHEN @OnAssignActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnAssignActionID, [OnAssignActionID]) END,
        [OnCompleteActionID] = CASE WHEN @OnCompleteActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnCompleteActionID, [OnCompleteActionID]) END,
        [OnOverdueActionID] = CASE WHEN @OnOverdueActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnOverdueActionID, [OnOverdueActionID]) END,
        [OnPercentChangeActionID] = CASE WHEN @OnPercentChangeActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnPercentChangeActionID, [OnPercentChangeActionID]) END,
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [OnRejectActionID] = CASE WHEN @OnRejectActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnRejectActionID, [OnRejectActionID]) END,
        [OnCancelActionID] = CASE WHEN @OnCancelActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnCancelActionID, [OnCancelActionID]) END,
        [Code] = ISNULL(@Code, [Code]),
        [OnCreateActionID] = CASE WHEN @OnCreateActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnCreateActionID, [OnCreateActionID]) END,
        [OnStatusChangeActionID] = CASE WHEN @OnStatusChangeActionID_Clear = 1 THEN NULL ELSE ISNULL(@OnStatusChangeActionID, [OnStatusChangeActionID]) END,
        [IsApproval] = ISNULL(@IsApproval, [IsApproval]),
        [ExtensionEntity] = CASE WHEN @ExtensionEntity_Clear = 1 THEN NULL ELSE ISNULL(@ExtensionEntity, [ExtensionEntity]) END,
        [RequiresAssigneeDecision] = ISNULL(@RequiresAssigneeDecision, [RequiresAssigneeDecision]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTaskTypes] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTaskTypes]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskType] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TaskType table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTaskType]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTaskType];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTaskType
ON [${flyway:defaultSchema}].[TaskType]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TaskType]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TaskType] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Task Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTaskType] TO [cdp_Developer], [cdp_Integration];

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
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  Task
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTasksGenerated]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTasksGenerated];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTasksGenerated]
AS
SELECT
    t.*,
    mjBizAppsTasksTaskType_TypeID.[Name] AS [Type],
    mjBizAppsTasksTaskCategory_CategoryID.[Name] AS [Category],
    mjBizAppsTasksTask_ParentID.[Name] AS [Parent],
    mjBizAppsCommonPerson_CreatedByPersonID.[DisplayName] AS [CreatedByPerson],
    mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID.[Name] AS [TaskTypeStatus],
    mjBizAppsCommonOrganization_OrganizationID.[Name] AS [Organization],
    mjBizAppsTasksTaskTemplate_RecurrenceTemplateID.[Name] AS [RecurrenceTemplate]
FROM
    [${flyway:defaultSchema}].[Task] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[TaskType] AS mjBizAppsTasksTaskType_TypeID
  ON
    [t].[TypeID] = mjBizAppsTasksTaskType_TypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[TaskCategory] AS mjBizAppsTasksTaskCategory_CategoryID
  ON
    [t].[CategoryID] = mjBizAppsTasksTaskCategory_CategoryID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_ParentID
  ON
    [t].[ParentID] = mjBizAppsTasksTask_ParentID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_CreatedByPersonID
  ON
    [t].[CreatedByPersonID] = mjBizAppsCommonPerson_CreatedByPersonID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[TaskTypeStatus] AS mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID
  ON
    [t].[TaskTypeStatusID] = mjBizAppsTasksTaskTypeStatus_TaskTypeStatusID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_OrganizationID
  ON
    [t].[OrganizationID] = mjBizAppsCommonOrganization_OrganizationID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[TaskTemplate] AS mjBizAppsTasksTaskTemplate_RecurrenceTemplateID
  ON
    [t].[RecurrenceTemplateID] = mjBizAppsTasksTaskTemplate_RecurrenceTemplateID.[ID]
GO
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTasks]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'REVOKE SELECT ON [${flyway:defaultSchema}].[vwTasks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTasks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTasks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTasks] TO [cdp_UI], [cdp_Developer], [cdp_Integration]';
END;

/* Refresh layered base view for MJ_BizApps_Tasks: Tasks after its inner view changed */
EXEC sp_refreshview '${flyway:defaultSchema}.vwTasksGenerated';
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTasks]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'EXEC sp_refreshview ''${flyway:defaultSchema}.vwTasks'';';
END

GO

/* Base View Permissions SQL for MJ_BizApps_Tasks: Tasks */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: Permissions for vwTasks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

IF OBJECT_ID('[${flyway:defaultSchema}].[vwTasks]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'REVOKE SELECT ON [${flyway:defaultSchema}].[vwTasks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTasks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTasks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTasks] TO [cdp_UI], [cdp_Developer], [cdp_Integration]';
END;

/* spCreate SQL for MJ_BizApps_Tasks: Tasks */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Tasks
-- Item: spCreateTask
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR Task
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTask]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTask];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTask]
    @ID uniqueidentifier = NULL,
    @Name nvarchar(255),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID uniqueidentifier,
    @CategoryID_Clear bit = 0,
    @CategoryID uniqueidentifier = NULL,
    @ParentID_Clear bit = 0,
    @ParentID uniqueidentifier = NULL,
    @Status nvarchar(50) = NULL,
    @Priority nvarchar(20) = NULL,
    @StartedAt_Clear bit = 0,
    @StartedAt datetimeoffset = NULL,
    @DueAt_Clear bit = 0,
    @DueAt datetimeoffset = NULL,
    @CompletedAt_Clear bit = 0,
    @CompletedAt datetimeoffset = NULL,
    @HoursEstimated_Clear bit = 0,
    @HoursEstimated decimal(8, 2) = NULL,
    @HoursActual_Clear bit = 0,
    @HoursActual decimal(8, 2) = NULL,
    @PercentComplete int = NULL,
    @Sequence int = NULL,
    @BlockedReason_Clear bit = 0,
    @BlockedReason nvarchar(MAX) = NULL,
    @CompletionNotes_Clear bit = 0,
    @CompletionNotes nvarchar(MAX) = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL,
    @OverdueNotifiedAt_Clear bit = 0,
    @OverdueNotifiedAt datetimeoffset = NULL,
    @TaskTypeStatusID_Clear bit = 0,
    @TaskTypeStatusID uniqueidentifier = NULL,
    @PredictedSLABreachProbability_Clear bit = 0,
    @PredictedSLABreachProbability decimal(5, 4) = NULL,
    @PredictedSLARiskBand_Clear bit = 0,
    @PredictedSLARiskBand nvarchar(20) = NULL,
    @PredictedSLAScoredAt_Clear bit = 0,
    @PredictedSLAScoredAt datetimeoffset = NULL,
    @HealthStatus_Clear bit = 0,
    @HealthStatus nvarchar(20) = NULL,
    @ConfidenceScore_Clear bit = 0,
    @ConfidenceScore int = NULL,
    @BaselineValue_Clear bit = 0,
    @BaselineValue decimal(18, 4) = NULL,
    @TargetValue_Clear bit = 0,
    @TargetValue decimal(18, 4) = NULL,
    @CurrentValue_Clear bit = 0,
    @CurrentValue decimal(18, 4) = NULL,
    @UnitOfMeasure_Clear bit = 0,
    @UnitOfMeasure nvarchar(50) = NULL,
    @MetricDirection_Clear bit = 0,
    @MetricDirection nvarchar(20) = NULL,
    @RollupWeight decimal(8, 2) = NULL,
    @PlanningPeriod_Clear bit = 0,
    @PlanningPeriod nvarchar(50) = NULL,
    @CheckInCadence_Clear bit = 0,
    @CheckInCadence nvarchar(20) = NULL,
    @LastCheckInAt_Clear bit = 0,
    @LastCheckInAt datetimeoffset = NULL,
    @NextCheckInDueAt_Clear bit = 0,
    @NextCheckInDueAt datetimeoffset = NULL,
    @OrganizationID_Clear bit = 0,
    @OrganizationID uniqueidentifier = NULL,
    @Visibility nvarchar(20) = NULL,
    @ForecastCompletionDate_Clear bit = 0,
    @ForecastCompletionDate datetimeoffset = NULL,
    @RecurrenceTemplateID_Clear bit = 0,
    @RecurrenceTemplateID uniqueidentifier = NULL,
    @RecurrencePeriodKey_Clear bit = 0,
    @RecurrencePeriodKey nvarchar(40) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[Task]
            (
                [ID],
                [Name],
                [Description],
                [TypeID],
                [CategoryID],
                [ParentID],
                [Status],
                [Priority],
                [StartedAt],
                [DueAt],
                [CompletedAt],
                [HoursEstimated],
                [HoursActual],
                [PercentComplete],
                [Sequence],
                [BlockedReason],
                [CompletionNotes],
                [CreatedByPersonID],
                [OverdueNotifiedAt],
                [TaskTypeStatusID],
                [PredictedSLABreachProbability],
                [PredictedSLARiskBand],
                [PredictedSLAScoredAt],
                [HealthStatus],
                [ConfidenceScore],
                [BaselineValue],
                [TargetValue],
                [CurrentValue],
                [UnitOfMeasure],
                [MetricDirection],
                [RollupWeight],
                [PlanningPeriod],
                [CheckInCadence],
                [LastCheckInAt],
                [NextCheckInDueAt],
                [OrganizationID],
                [Visibility],
                [ForecastCompletionDate],
                [RecurrenceTemplateID],
                [RecurrencePeriodKey]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                @TypeID,
                CASE WHEN @CategoryID_Clear = 1 THEN NULL ELSE ISNULL(@CategoryID, NULL) END,
                CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, NULL) END,
                ISNULL(@Status, 'Open'),
                ISNULL(@Priority, 'Medium'),
                CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, NULL) END,
                CASE WHEN @DueAt_Clear = 1 THEN NULL ELSE ISNULL(@DueAt, NULL) END,
                CASE WHEN @CompletedAt_Clear = 1 THEN NULL ELSE ISNULL(@CompletedAt, NULL) END,
                CASE WHEN @HoursEstimated_Clear = 1 THEN NULL ELSE ISNULL(@HoursEstimated, NULL) END,
                CASE WHEN @HoursActual_Clear = 1 THEN NULL ELSE ISNULL(@HoursActual, NULL) END,
                ISNULL(@PercentComplete, 0),
                ISNULL(@Sequence, 100),
                CASE WHEN @BlockedReason_Clear = 1 THEN NULL ELSE ISNULL(@BlockedReason, NULL) END,
                CASE WHEN @CompletionNotes_Clear = 1 THEN NULL ELSE ISNULL(@CompletionNotes, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END,
                CASE WHEN @OverdueNotifiedAt_Clear = 1 THEN NULL ELSE ISNULL(@OverdueNotifiedAt, NULL) END,
                CASE WHEN @TaskTypeStatusID_Clear = 1 THEN NULL ELSE ISNULL(@TaskTypeStatusID, NULL) END,
                CASE WHEN @PredictedSLABreachProbability_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLABreachProbability, NULL) END,
                CASE WHEN @PredictedSLARiskBand_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLARiskBand, NULL) END,
                CASE WHEN @PredictedSLAScoredAt_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLAScoredAt, NULL) END,
                CASE WHEN @HealthStatus_Clear = 1 THEN NULL ELSE ISNULL(@HealthStatus, NULL) END,
                CASE WHEN @ConfidenceScore_Clear = 1 THEN NULL ELSE ISNULL(@ConfidenceScore, NULL) END,
                CASE WHEN @BaselineValue_Clear = 1 THEN NULL ELSE ISNULL(@BaselineValue, NULL) END,
                CASE WHEN @TargetValue_Clear = 1 THEN NULL ELSE ISNULL(@TargetValue, NULL) END,
                CASE WHEN @CurrentValue_Clear = 1 THEN NULL ELSE ISNULL(@CurrentValue, NULL) END,
                CASE WHEN @UnitOfMeasure_Clear = 1 THEN NULL ELSE ISNULL(@UnitOfMeasure, NULL) END,
                CASE WHEN @MetricDirection_Clear = 1 THEN NULL ELSE ISNULL(@MetricDirection, NULL) END,
                ISNULL(@RollupWeight, 1.00),
                CASE WHEN @PlanningPeriod_Clear = 1 THEN NULL ELSE ISNULL(@PlanningPeriod, NULL) END,
                CASE WHEN @CheckInCadence_Clear = 1 THEN NULL ELSE ISNULL(@CheckInCadence, NULL) END,
                CASE WHEN @LastCheckInAt_Clear = 1 THEN NULL ELSE ISNULL(@LastCheckInAt, NULL) END,
                CASE WHEN @NextCheckInDueAt_Clear = 1 THEN NULL ELSE ISNULL(@NextCheckInDueAt, NULL) END,
                CASE WHEN @OrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@OrganizationID, NULL) END,
                ISNULL(@Visibility, 'Team'),
                CASE WHEN @ForecastCompletionDate_Clear = 1 THEN NULL ELSE ISNULL(@ForecastCompletionDate, NULL) END,
                CASE WHEN @RecurrenceTemplateID_Clear = 1 THEN NULL ELSE ISNULL(@RecurrenceTemplateID, NULL) END,
                CASE WHEN @RecurrencePeriodKey_Clear = 1 THEN NULL ELSE ISNULL(@RecurrencePeriodKey, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[Task]
            (
                [Name],
                [Description],
                [TypeID],
                [CategoryID],
                [ParentID],
                [Status],
                [Priority],
                [StartedAt],
                [DueAt],
                [CompletedAt],
                [HoursEstimated],
                [HoursActual],
                [PercentComplete],
                [Sequence],
                [BlockedReason],
                [CompletionNotes],
                [CreatedByPersonID],
                [OverdueNotifiedAt],
                [TaskTypeStatusID],
                [PredictedSLABreachProbability],
                [PredictedSLARiskBand],
                [PredictedSLAScoredAt],
                [HealthStatus],
                [ConfidenceScore],
                [BaselineValue],
                [TargetValue],
                [CurrentValue],
                [UnitOfMeasure],
                [MetricDirection],
                [RollupWeight],
                [PlanningPeriod],
                [CheckInCadence],
                [LastCheckInAt],
                [NextCheckInDueAt],
                [OrganizationID],
                [Visibility],
                [ForecastCompletionDate],
                [RecurrenceTemplateID],
                [RecurrencePeriodKey]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                @TypeID,
                CASE WHEN @CategoryID_Clear = 1 THEN NULL ELSE ISNULL(@CategoryID, NULL) END,
                CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, NULL) END,
                ISNULL(@Status, 'Open'),
                ISNULL(@Priority, 'Medium'),
                CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, NULL) END,
                CASE WHEN @DueAt_Clear = 1 THEN NULL ELSE ISNULL(@DueAt, NULL) END,
                CASE WHEN @CompletedAt_Clear = 1 THEN NULL ELSE ISNULL(@CompletedAt, NULL) END,
                CASE WHEN @HoursEstimated_Clear = 1 THEN NULL ELSE ISNULL(@HoursEstimated, NULL) END,
                CASE WHEN @HoursActual_Clear = 1 THEN NULL ELSE ISNULL(@HoursActual, NULL) END,
                ISNULL(@PercentComplete, 0),
                ISNULL(@Sequence, 100),
                CASE WHEN @BlockedReason_Clear = 1 THEN NULL ELSE ISNULL(@BlockedReason, NULL) END,
                CASE WHEN @CompletionNotes_Clear = 1 THEN NULL ELSE ISNULL(@CompletionNotes, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END,
                CASE WHEN @OverdueNotifiedAt_Clear = 1 THEN NULL ELSE ISNULL(@OverdueNotifiedAt, NULL) END,
                CASE WHEN @TaskTypeStatusID_Clear = 1 THEN NULL ELSE ISNULL(@TaskTypeStatusID, NULL) END,
                CASE WHEN @PredictedSLABreachProbability_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLABreachProbability, NULL) END,
                CASE WHEN @PredictedSLARiskBand_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLARiskBand, NULL) END,
                CASE WHEN @PredictedSLAScoredAt_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLAScoredAt, NULL) END,
                CASE WHEN @HealthStatus_Clear = 1 THEN NULL ELSE ISNULL(@HealthStatus, NULL) END,
                CASE WHEN @ConfidenceScore_Clear = 1 THEN NULL ELSE ISNULL(@ConfidenceScore, NULL) END,
                CASE WHEN @BaselineValue_Clear = 1 THEN NULL ELSE ISNULL(@BaselineValue, NULL) END,
                CASE WHEN @TargetValue_Clear = 1 THEN NULL ELSE ISNULL(@TargetValue, NULL) END,
                CASE WHEN @CurrentValue_Clear = 1 THEN NULL ELSE ISNULL(@CurrentValue, NULL) END,
                CASE WHEN @UnitOfMeasure_Clear = 1 THEN NULL ELSE ISNULL(@UnitOfMeasure, NULL) END,
                CASE WHEN @MetricDirection_Clear = 1 THEN NULL ELSE ISNULL(@MetricDirection, NULL) END,
                ISNULL(@RollupWeight, 1.00),
                CASE WHEN @PlanningPeriod_Clear = 1 THEN NULL ELSE ISNULL(@PlanningPeriod, NULL) END,
                CASE WHEN @CheckInCadence_Clear = 1 THEN NULL ELSE ISNULL(@CheckInCadence, NULL) END,
                CASE WHEN @LastCheckInAt_Clear = 1 THEN NULL ELSE ISNULL(@LastCheckInAt, NULL) END,
                CASE WHEN @NextCheckInDueAt_Clear = 1 THEN NULL ELSE ISNULL(@NextCheckInDueAt, NULL) END,
                CASE WHEN @OrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@OrganizationID, NULL) END,
                ISNULL(@Visibility, 'Team'),
                CASE WHEN @ForecastCompletionDate_Clear = 1 THEN NULL ELSE ISNULL(@ForecastCompletionDate, NULL) END,
                CASE WHEN @RecurrenceTemplateID_Clear = 1 THEN NULL ELSE ISNULL(@RecurrenceTemplateID, NULL) END,
                CASE WHEN @RecurrencePeriodKey_Clear = 1 THEN NULL ELSE ISNULL(@RecurrencePeriodKey, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTasks] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Tasks */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTask] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTask]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTask];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTask]
    @ID uniqueidentifier,
    @Name nvarchar(255) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TypeID uniqueidentifier = NULL,
    @CategoryID_Clear bit = 0,
    @CategoryID uniqueidentifier = NULL,
    @ParentID_Clear bit = 0,
    @ParentID uniqueidentifier = NULL,
    @Status nvarchar(50) = NULL,
    @Priority nvarchar(20) = NULL,
    @StartedAt_Clear bit = 0,
    @StartedAt datetimeoffset = NULL,
    @DueAt_Clear bit = 0,
    @DueAt datetimeoffset = NULL,
    @CompletedAt_Clear bit = 0,
    @CompletedAt datetimeoffset = NULL,
    @HoursEstimated_Clear bit = 0,
    @HoursEstimated decimal(8, 2) = NULL,
    @HoursActual_Clear bit = 0,
    @HoursActual decimal(8, 2) = NULL,
    @PercentComplete int = NULL,
    @Sequence int = NULL,
    @BlockedReason_Clear bit = 0,
    @BlockedReason nvarchar(MAX) = NULL,
    @CompletionNotes_Clear bit = 0,
    @CompletionNotes nvarchar(MAX) = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL,
    @OverdueNotifiedAt_Clear bit = 0,
    @OverdueNotifiedAt datetimeoffset = NULL,
    @TaskTypeStatusID_Clear bit = 0,
    @TaskTypeStatusID uniqueidentifier = NULL,
    @PredictedSLABreachProbability_Clear bit = 0,
    @PredictedSLABreachProbability decimal(5, 4) = NULL,
    @PredictedSLARiskBand_Clear bit = 0,
    @PredictedSLARiskBand nvarchar(20) = NULL,
    @PredictedSLAScoredAt_Clear bit = 0,
    @PredictedSLAScoredAt datetimeoffset = NULL,
    @HealthStatus_Clear bit = 0,
    @HealthStatus nvarchar(20) = NULL,
    @ConfidenceScore_Clear bit = 0,
    @ConfidenceScore int = NULL,
    @BaselineValue_Clear bit = 0,
    @BaselineValue decimal(18, 4) = NULL,
    @TargetValue_Clear bit = 0,
    @TargetValue decimal(18, 4) = NULL,
    @CurrentValue_Clear bit = 0,
    @CurrentValue decimal(18, 4) = NULL,
    @UnitOfMeasure_Clear bit = 0,
    @UnitOfMeasure nvarchar(50) = NULL,
    @MetricDirection_Clear bit = 0,
    @MetricDirection nvarchar(20) = NULL,
    @RollupWeight decimal(8, 2) = NULL,
    @PlanningPeriod_Clear bit = 0,
    @PlanningPeriod nvarchar(50) = NULL,
    @CheckInCadence_Clear bit = 0,
    @CheckInCadence nvarchar(20) = NULL,
    @LastCheckInAt_Clear bit = 0,
    @LastCheckInAt datetimeoffset = NULL,
    @NextCheckInDueAt_Clear bit = 0,
    @NextCheckInDueAt datetimeoffset = NULL,
    @OrganizationID_Clear bit = 0,
    @OrganizationID uniqueidentifier = NULL,
    @Visibility nvarchar(20) = NULL,
    @ForecastCompletionDate_Clear bit = 0,
    @ForecastCompletionDate datetimeoffset = NULL,
    @RecurrenceTemplateID_Clear bit = 0,
    @RecurrenceTemplateID uniqueidentifier = NULL,
    @RecurrencePeriodKey_Clear bit = 0,
    @RecurrencePeriodKey nvarchar(40) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[Task]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [TypeID] = ISNULL(@TypeID, [TypeID]),
        [CategoryID] = CASE WHEN @CategoryID_Clear = 1 THEN NULL ELSE ISNULL(@CategoryID, [CategoryID]) END,
        [ParentID] = CASE WHEN @ParentID_Clear = 1 THEN NULL ELSE ISNULL(@ParentID, [ParentID]) END,
        [Status] = ISNULL(@Status, [Status]),
        [Priority] = ISNULL(@Priority, [Priority]),
        [StartedAt] = CASE WHEN @StartedAt_Clear = 1 THEN NULL ELSE ISNULL(@StartedAt, [StartedAt]) END,
        [DueAt] = CASE WHEN @DueAt_Clear = 1 THEN NULL ELSE ISNULL(@DueAt, [DueAt]) END,
        [CompletedAt] = CASE WHEN @CompletedAt_Clear = 1 THEN NULL ELSE ISNULL(@CompletedAt, [CompletedAt]) END,
        [HoursEstimated] = CASE WHEN @HoursEstimated_Clear = 1 THEN NULL ELSE ISNULL(@HoursEstimated, [HoursEstimated]) END,
        [HoursActual] = CASE WHEN @HoursActual_Clear = 1 THEN NULL ELSE ISNULL(@HoursActual, [HoursActual]) END,
        [PercentComplete] = ISNULL(@PercentComplete, [PercentComplete]),
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [BlockedReason] = CASE WHEN @BlockedReason_Clear = 1 THEN NULL ELSE ISNULL(@BlockedReason, [BlockedReason]) END,
        [CompletionNotes] = CASE WHEN @CompletionNotes_Clear = 1 THEN NULL ELSE ISNULL(@CompletionNotes, [CompletionNotes]) END,
        [CreatedByPersonID] = CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, [CreatedByPersonID]) END,
        [OverdueNotifiedAt] = CASE WHEN @OverdueNotifiedAt_Clear = 1 THEN NULL ELSE ISNULL(@OverdueNotifiedAt, [OverdueNotifiedAt]) END,
        [TaskTypeStatusID] = CASE WHEN @TaskTypeStatusID_Clear = 1 THEN NULL ELSE ISNULL(@TaskTypeStatusID, [TaskTypeStatusID]) END,
        [PredictedSLABreachProbability] = CASE WHEN @PredictedSLABreachProbability_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLABreachProbability, [PredictedSLABreachProbability]) END,
        [PredictedSLARiskBand] = CASE WHEN @PredictedSLARiskBand_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLARiskBand, [PredictedSLARiskBand]) END,
        [PredictedSLAScoredAt] = CASE WHEN @PredictedSLAScoredAt_Clear = 1 THEN NULL ELSE ISNULL(@PredictedSLAScoredAt, [PredictedSLAScoredAt]) END,
        [HealthStatus] = CASE WHEN @HealthStatus_Clear = 1 THEN NULL ELSE ISNULL(@HealthStatus, [HealthStatus]) END,
        [ConfidenceScore] = CASE WHEN @ConfidenceScore_Clear = 1 THEN NULL ELSE ISNULL(@ConfidenceScore, [ConfidenceScore]) END,
        [BaselineValue] = CASE WHEN @BaselineValue_Clear = 1 THEN NULL ELSE ISNULL(@BaselineValue, [BaselineValue]) END,
        [TargetValue] = CASE WHEN @TargetValue_Clear = 1 THEN NULL ELSE ISNULL(@TargetValue, [TargetValue]) END,
        [CurrentValue] = CASE WHEN @CurrentValue_Clear = 1 THEN NULL ELSE ISNULL(@CurrentValue, [CurrentValue]) END,
        [UnitOfMeasure] = CASE WHEN @UnitOfMeasure_Clear = 1 THEN NULL ELSE ISNULL(@UnitOfMeasure, [UnitOfMeasure]) END,
        [MetricDirection] = CASE WHEN @MetricDirection_Clear = 1 THEN NULL ELSE ISNULL(@MetricDirection, [MetricDirection]) END,
        [RollupWeight] = ISNULL(@RollupWeight, [RollupWeight]),
        [PlanningPeriod] = CASE WHEN @PlanningPeriod_Clear = 1 THEN NULL ELSE ISNULL(@PlanningPeriod, [PlanningPeriod]) END,
        [CheckInCadence] = CASE WHEN @CheckInCadence_Clear = 1 THEN NULL ELSE ISNULL(@CheckInCadence, [CheckInCadence]) END,
        [LastCheckInAt] = CASE WHEN @LastCheckInAt_Clear = 1 THEN NULL ELSE ISNULL(@LastCheckInAt, [LastCheckInAt]) END,
        [NextCheckInDueAt] = CASE WHEN @NextCheckInDueAt_Clear = 1 THEN NULL ELSE ISNULL(@NextCheckInDueAt, [NextCheckInDueAt]) END,
        [OrganizationID] = CASE WHEN @OrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@OrganizationID, [OrganizationID]) END,
        [Visibility] = ISNULL(@Visibility, [Visibility]),
        [ForecastCompletionDate] = CASE WHEN @ForecastCompletionDate_Clear = 1 THEN NULL ELSE ISNULL(@ForecastCompletionDate, [ForecastCompletionDate]) END,
        [RecurrenceTemplateID] = CASE WHEN @RecurrenceTemplateID_Clear = 1 THEN NULL ELSE ISNULL(@RecurrenceTemplateID, [RecurrenceTemplateID]) END,
        [RecurrencePeriodKey] = CASE WHEN @RecurrencePeriodKey_Clear = 1 THEN NULL ELSE ISNULL(@RecurrencePeriodKey, [RecurrencePeriodKey]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTasks] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTasks]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the Task table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTask]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTask];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTask
ON [${flyway:defaultSchema}].[Task]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[Task]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[Task] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Tasks */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTask] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTask]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTask];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTask]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[Task]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTask] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTask] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTask] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Tasks */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTask] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTask] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTask] TO [cdp_Developer], [cdp_Integration];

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
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TimeApprover
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTimeApprovers]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTimeApprovers];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTimeApprovers]
AS
SELECT
    t.*,
    mjBizAppsCommonPerson_ApproverPersonID.[DisplayName] AS [ApproverPerson],
    mjBizAppsCommonPerson_WorkerPersonID.[DisplayName] AS [WorkerPerson],
    mjBizAppsTasksTask_ScopeTaskID.[Name] AS [ScopeTask],
    MJEntity_ScopeEntityID.[Name] AS [ScopeEntity]
FROM
    [${flyway:defaultSchema}].[TimeApprover] AS t
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ApproverPersonID
  ON
    [t].[ApproverPersonID] = mjBizAppsCommonPerson_ApproverPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_WorkerPersonID
  ON
    [t].[WorkerPersonID] = mjBizAppsCommonPerson_WorkerPersonID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_ScopeTaskID
  ON
    [t].[ScopeTaskID] = mjBizAppsTasksTask_ScopeTaskID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Entity] AS MJEntity_ScopeEntityID
  ON
    [t].[ScopeEntityID] = MJEntity_ScopeEntityID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Time Approvers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Time Approvers
-- Item: Permissions for vwTimeApprovers
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimeApprovers] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTimeApprover]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTimeApprover];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTimeApprover]
    @ID uniqueidentifier = NULL,
    @ApproverPersonID uniqueidentifier,
    @WorkerPersonID_Clear bit = 0,
    @WorkerPersonID uniqueidentifier = NULL,
    @ScopeTaskID_Clear bit = 0,
    @ScopeTaskID uniqueidentifier = NULL,
    @IncludeDescendants bit = NULL,
    @ScopeEntityID_Clear bit = 0,
    @ScopeEntityID uniqueidentifier = NULL,
    @ScopeRecordID_Clear bit = 0,
    @ScopeRecordID nvarchar(450) = NULL,
    @EffectiveFrom_Clear bit = 0,
    @EffectiveFrom date = NULL,
    @EffectiveTo_Clear bit = 0,
    @EffectiveTo date = NULL,
    @IsActive bit = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TimeApprover]
            (
                [ID],
                [ApproverPersonID],
                [WorkerPersonID],
                [ScopeTaskID],
                [IncludeDescendants],
                [ScopeEntityID],
                [ScopeRecordID],
                [EffectiveFrom],
                [EffectiveTo],
                [IsActive],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @ApproverPersonID,
                CASE WHEN @WorkerPersonID_Clear = 1 THEN NULL ELSE ISNULL(@WorkerPersonID, NULL) END,
                CASE WHEN @ScopeTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeTaskID, NULL) END,
                ISNULL(@IncludeDescendants, 1),
                CASE WHEN @ScopeEntityID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeEntityID, NULL) END,
                CASE WHEN @ScopeRecordID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeRecordID, NULL) END,
                CASE WHEN @EffectiveFrom_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveFrom, NULL) END,
                CASE WHEN @EffectiveTo_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveTo, NULL) END,
                ISNULL(@IsActive, 1),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TimeApprover]
            (
                [ApproverPersonID],
                [WorkerPersonID],
                [ScopeTaskID],
                [IncludeDescendants],
                [ScopeEntityID],
                [ScopeRecordID],
                [EffectiveFrom],
                [EffectiveTo],
                [IsActive],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ApproverPersonID,
                CASE WHEN @WorkerPersonID_Clear = 1 THEN NULL ELSE ISNULL(@WorkerPersonID, NULL) END,
                CASE WHEN @ScopeTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeTaskID, NULL) END,
                ISNULL(@IncludeDescendants, 1),
                CASE WHEN @ScopeEntityID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeEntityID, NULL) END,
                CASE WHEN @ScopeRecordID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeRecordID, NULL) END,
                CASE WHEN @EffectiveFrom_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveFrom, NULL) END,
                CASE WHEN @EffectiveTo_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveTo, NULL) END,
                ISNULL(@IsActive, 1),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTimeApprovers] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimeApprover] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimeApprover] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimeApprover] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Time Approvers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimeApprover] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimeApprover] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimeApprover] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTimeApprover]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTimeApprover];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTimeApprover]
    @ID uniqueidentifier,
    @ApproverPersonID uniqueidentifier = NULL,
    @WorkerPersonID_Clear bit = 0,
    @WorkerPersonID uniqueidentifier = NULL,
    @ScopeTaskID_Clear bit = 0,
    @ScopeTaskID uniqueidentifier = NULL,
    @IncludeDescendants bit = NULL,
    @ScopeEntityID_Clear bit = 0,
    @ScopeEntityID uniqueidentifier = NULL,
    @ScopeRecordID_Clear bit = 0,
    @ScopeRecordID nvarchar(450) = NULL,
    @EffectiveFrom_Clear bit = 0,
    @EffectiveFrom date = NULL,
    @EffectiveTo_Clear bit = 0,
    @EffectiveTo date = NULL,
    @IsActive bit = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TimeApprover]
    SET
        [ApproverPersonID] = ISNULL(@ApproverPersonID, [ApproverPersonID]),
        [WorkerPersonID] = CASE WHEN @WorkerPersonID_Clear = 1 THEN NULL ELSE ISNULL(@WorkerPersonID, [WorkerPersonID]) END,
        [ScopeTaskID] = CASE WHEN @ScopeTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeTaskID, [ScopeTaskID]) END,
        [IncludeDescendants] = ISNULL(@IncludeDescendants, [IncludeDescendants]),
        [ScopeEntityID] = CASE WHEN @ScopeEntityID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeEntityID, [ScopeEntityID]) END,
        [ScopeRecordID] = CASE WHEN @ScopeRecordID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeRecordID, [ScopeRecordID]) END,
        [EffectiveFrom] = CASE WHEN @EffectiveFrom_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveFrom, [EffectiveFrom]) END,
        [EffectiveTo] = CASE WHEN @EffectiveTo_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveTo, [EffectiveTo]) END,
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTimeApprovers] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTimeApprovers]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimeApprover] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimeApprover] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimeApprover] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TimeApprover table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTimeApprover]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTimeApprover];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTimeApprover
ON [${flyway:defaultSchema}].[TimeApprover]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TimeApprover]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TimeApprover] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Time Approvers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimeApprover] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimeApprover] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimeApprover] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTimeApprover]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTimeApprover];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTimeApprover]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TimeApprover]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimeApprover] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimeApprover] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimeApprover] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Time Approvers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimeApprover] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimeApprover] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimeApprover] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TimesheetID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID ON [${flyway:defaultSchema}].[TimesheetApproval] ([TimesheetID]);

-- Index for foreign key ScopeTaskID in table TimesheetApproval
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ScopeTaskID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID ON [${flyway:defaultSchema}].[TimesheetApproval] ([ScopeTaskID]);

-- Index for foreign key ApprovalTaskID in table TimesheetApproval
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ApprovalTaskID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID ON [${flyway:defaultSchema}].[TimesheetApproval] ([ApprovalTaskID]);

-- Index for foreign key DecidedByPersonID in table TimesheetApproval
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetApproval]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'DecidedByPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID ON [${flyway:defaultSchema}].[TimesheetApproval] ([DecidedByPersonID]);

/* Base View SQL for MJ_BizApps_Tasks: Timesheet Approvals */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: vwTimesheetApprovals
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Timesheet Approvals
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TimesheetApproval
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTimesheetApprovals]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTimesheetApprovals];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTimesheetApprovals]
AS
SELECT
    t.*,
    mjBizAppsTasksTask_ScopeTaskID.[Name] AS [ScopeTask],
    mjBizAppsTasksTask_ApprovalTaskID.[Name] AS [ApprovalTask],
    mjBizAppsCommonPerson_DecidedByPersonID.[DisplayName] AS [DecidedByPerson]
FROM
    [${flyway:defaultSchema}].[TimesheetApproval] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_ScopeTaskID
  ON
    [t].[ScopeTaskID] = mjBizAppsTasksTask_ScopeTaskID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_ApprovalTaskID
  ON
    [t].[ApprovalTaskID] = mjBizAppsTasksTask_ApprovalTaskID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_DecidedByPersonID
  ON
    [t].[DecidedByPersonID] = mjBizAppsCommonPerson_DecidedByPersonID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheet Approvals */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Approvals
-- Item: Permissions for vwTimesheetApprovals
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheetApprovals] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTimesheetApproval]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheetApproval];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheetApproval]
    @ID uniqueidentifier = NULL,
    @TimesheetID uniqueidentifier,
    @SubmissionRound int = NULL,
    @ScopeTaskID_Clear bit = 0,
    @ScopeTaskID uniqueidentifier = NULL,
    @ApprovalTaskID uniqueidentifier,
    @Minutes int = NULL,
    @BillableMinutes int = NULL,
    @EntryCount int = NULL,
    @SnapshotHash nvarchar(64),
    @Status nvarchar(20) = NULL,
    @DecidedByPersonID_Clear bit = 0,
    @DecidedByPersonID uniqueidentifier = NULL,
    @DecidedAt_Clear bit = 0,
    @DecidedAt datetimeoffset = NULL,
    @DecisionNotes_Clear bit = 0,
    @DecisionNotes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TimesheetApproval]
            (
                [ID],
                [TimesheetID],
                [SubmissionRound],
                [ScopeTaskID],
                [ApprovalTaskID],
                [Minutes],
                [BillableMinutes],
                [EntryCount],
                [SnapshotHash],
                [Status],
                [DecidedByPersonID],
                [DecidedAt],
                [DecisionNotes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TimesheetID,
                ISNULL(@SubmissionRound, 1),
                CASE WHEN @ScopeTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeTaskID, NULL) END,
                @ApprovalTaskID,
                ISNULL(@Minutes, 0),
                ISNULL(@BillableMinutes, 0),
                ISNULL(@EntryCount, 0),
                @SnapshotHash,
                ISNULL(@Status, 'Pending'),
                CASE WHEN @DecidedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@DecidedByPersonID, NULL) END,
                CASE WHEN @DecidedAt_Clear = 1 THEN NULL ELSE ISNULL(@DecidedAt, NULL) END,
                CASE WHEN @DecisionNotes_Clear = 1 THEN NULL ELSE ISNULL(@DecisionNotes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TimesheetApproval]
            (
                [TimesheetID],
                [SubmissionRound],
                [ScopeTaskID],
                [ApprovalTaskID],
                [Minutes],
                [BillableMinutes],
                [EntryCount],
                [SnapshotHash],
                [Status],
                [DecidedByPersonID],
                [DecidedAt],
                [DecisionNotes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TimesheetID,
                ISNULL(@SubmissionRound, 1),
                CASE WHEN @ScopeTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeTaskID, NULL) END,
                @ApprovalTaskID,
                ISNULL(@Minutes, 0),
                ISNULL(@BillableMinutes, 0),
                ISNULL(@EntryCount, 0),
                @SnapshotHash,
                ISNULL(@Status, 'Pending'),
                CASE WHEN @DecidedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@DecidedByPersonID, NULL) END,
                CASE WHEN @DecidedAt_Clear = 1 THEN NULL ELSE ISNULL(@DecidedAt, NULL) END,
                CASE WHEN @DecisionNotes_Clear = 1 THEN NULL ELSE ISNULL(@DecisionNotes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTimesheetApprovals] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetApproval] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetApproval] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetApproval] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetApproval] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetApproval] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetApproval] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTimesheetApproval]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheetApproval];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheetApproval]
    @ID uniqueidentifier,
    @TimesheetID uniqueidentifier = NULL,
    @SubmissionRound int = NULL,
    @ScopeTaskID_Clear bit = 0,
    @ScopeTaskID uniqueidentifier = NULL,
    @ApprovalTaskID uniqueidentifier = NULL,
    @Minutes int = NULL,
    @BillableMinutes int = NULL,
    @EntryCount int = NULL,
    @SnapshotHash nvarchar(64) = NULL,
    @Status nvarchar(20) = NULL,
    @DecidedByPersonID_Clear bit = 0,
    @DecidedByPersonID uniqueidentifier = NULL,
    @DecidedAt_Clear bit = 0,
    @DecidedAt datetimeoffset = NULL,
    @DecisionNotes_Clear bit = 0,
    @DecisionNotes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TimesheetApproval]
    SET
        [TimesheetID] = ISNULL(@TimesheetID, [TimesheetID]),
        [SubmissionRound] = ISNULL(@SubmissionRound, [SubmissionRound]),
        [ScopeTaskID] = CASE WHEN @ScopeTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeTaskID, [ScopeTaskID]) END,
        [ApprovalTaskID] = ISNULL(@ApprovalTaskID, [ApprovalTaskID]),
        [Minutes] = ISNULL(@Minutes, [Minutes]),
        [BillableMinutes] = ISNULL(@BillableMinutes, [BillableMinutes]),
        [EntryCount] = ISNULL(@EntryCount, [EntryCount]),
        [SnapshotHash] = ISNULL(@SnapshotHash, [SnapshotHash]),
        [Status] = ISNULL(@Status, [Status]),
        [DecidedByPersonID] = CASE WHEN @DecidedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@DecidedByPersonID, [DecidedByPersonID]) END,
        [DecidedAt] = CASE WHEN @DecidedAt_Clear = 1 THEN NULL ELSE ISNULL(@DecidedAt, [DecidedAt]) END,
        [DecisionNotes] = CASE WHEN @DecisionNotes_Clear = 1 THEN NULL ELSE ISNULL(@DecisionNotes, [DecisionNotes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTimesheetApprovals] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTimesheetApprovals]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetApproval] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetApproval] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetApproval] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TimesheetApproval table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTimesheetApproval]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTimesheetApproval];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTimesheetApproval
ON [${flyway:defaultSchema}].[TimesheetApproval]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TimesheetApproval]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TimesheetApproval] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetApproval] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetApproval] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetApproval] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTimesheetApproval]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheetApproval];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheetApproval]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TimesheetApproval]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetApproval] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetApproval] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetApproval] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Approvals */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetApproval] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetApproval] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetApproval] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetLink]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetLink]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TimesheetID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID ON [${flyway:defaultSchema}].[TimesheetLink] ([TimesheetID]);

-- Index for foreign key EntityID in table TimesheetLink
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetLink]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetLink]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'EntityID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID ON [${flyway:defaultSchema}].[TimesheetLink] ([EntityID]);

/* Base View SQL for MJ_BizApps_Tasks: Timesheet Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: vwTimesheetLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Timesheet Links
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TimesheetLink
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTimesheetLinks]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTimesheetLinks];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTimesheetLinks]
AS
SELECT
    t.*,
    MJEntity_EntityID.[Name] AS [Entity]
FROM
    [${flyway:defaultSchema}].[TimesheetLink] AS t
LEFT OUTER JOIN
    [${mjSchema}].[Entity] AS MJEntity_EntityID
  ON
    [t].[EntityID] = MJEntity_EntityID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheet Links */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Links
-- Item: Permissions for vwTimesheetLinks
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheetLinks] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTimesheetLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheetLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheetLink]
    @ID uniqueidentifier = NULL,
    @TimesheetID uniqueidentifier,
    @EntityID uniqueidentifier,
    @RecordID nvarchar(450),
    @Relationship nvarchar(30) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TimesheetLink]
            (
                [ID],
                [TimesheetID],
                [EntityID],
                [RecordID],
                [Relationship]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TimesheetID,
                @EntityID,
                @RecordID,
                ISNULL(@Relationship, 'Related')
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TimesheetLink]
            (
                [TimesheetID],
                [EntityID],
                [RecordID],
                [Relationship]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TimesheetID,
                @EntityID,
                @RecordID,
                ISNULL(@Relationship, 'Related')
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTimesheetLinks] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetLink] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetLink] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTimesheetLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheetLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheetLink]
    @ID uniqueidentifier,
    @TimesheetID uniqueidentifier = NULL,
    @EntityID uniqueidentifier = NULL,
    @RecordID nvarchar(450) = NULL,
    @Relationship nvarchar(30) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TimesheetLink]
    SET
        [TimesheetID] = ISNULL(@TimesheetID, [TimesheetID]),
        [EntityID] = ISNULL(@EntityID, [EntityID]),
        [RecordID] = ISNULL(@RecordID, [RecordID]),
        [Relationship] = ISNULL(@Relationship, [Relationship]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTimesheetLinks] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTimesheetLinks]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetLink] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TimesheetLink table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTimesheetLink]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTimesheetLink];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTimesheetLink
ON [${flyway:defaultSchema}].[TimesheetLink]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TimesheetLink]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TimesheetLink] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetLink] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTimesheetLink]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheetLink];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheetLink]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TimesheetLink]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetLink] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Links */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetLink] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetLink] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetLink] TO [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID 74C73051-9DC1-42D9-ADD4-95469FE48087 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='74C73051-9DC1-42D9-ADD4-95469FE48087', @RelatedEntityNameFieldMap='WorkReport';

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetSchedule]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetSchedule]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID ON [${flyway:defaultSchema}].[TimesheetSchedule] ([PersonID]);

-- Index for foreign key ScopeEntityID in table TimesheetSchedule
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetSchedule]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TimesheetSchedule]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ScopeEntityID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID ON [${flyway:defaultSchema}].[TimesheetSchedule] ([ScopeEntityID]);

/* Base View SQL for MJ_BizApps_Tasks: Timesheet Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: vwTimesheetSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Timesheet Schedules
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TimesheetSchedule
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTimesheetSchedules]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTimesheetSchedules];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTimesheetSchedules]
AS
SELECT
    t.*,
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person],
    MJEntity_ScopeEntityID.[Name] AS [ScopeEntity]
FROM
    [${flyway:defaultSchema}].[TimesheetSchedule] AS t
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [t].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Entity] AS MJEntity_ScopeEntityID
  ON
    [t].[ScopeEntityID] = MJEntity_ScopeEntityID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheet Schedules */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheet Schedules
-- Item: Permissions for vwTimesheetSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheetSchedules] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTimesheetSchedule]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheetSchedule];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheetSchedule]
    @ID uniqueidentifier = NULL,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @ScopeEntityID_Clear bit = 0,
    @ScopeEntityID uniqueidentifier = NULL,
    @ScopeRecordID_Clear bit = 0,
    @ScopeRecordID nvarchar(450) = NULL,
    @Cadence nvarchar(20),
    @WeekStartDay nvarchar(10) = NULL,
    @BiWeeklyAnchorDate date = NULL,
    @EffectiveFrom date,
    @EffectiveTo_Clear bit = 0,
    @EffectiveTo date = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TimesheetSchedule]
            (
                [ID],
                [PersonID],
                [ScopeEntityID],
                [ScopeRecordID],
                [Cadence],
                [WeekStartDay],
                [BiWeeklyAnchorDate],
                [EffectiveFrom],
                [EffectiveTo],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, NULL) END,
                CASE WHEN @ScopeEntityID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeEntityID, NULL) END,
                CASE WHEN @ScopeRecordID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeRecordID, NULL) END,
                @Cadence,
                ISNULL(@WeekStartDay, 'Monday'),
                ISNULL(@BiWeeklyAnchorDate, '2026-01-05'),
                @EffectiveFrom,
                CASE WHEN @EffectiveTo_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveTo, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TimesheetSchedule]
            (
                [PersonID],
                [ScopeEntityID],
                [ScopeRecordID],
                [Cadence],
                [WeekStartDay],
                [BiWeeklyAnchorDate],
                [EffectiveFrom],
                [EffectiveTo],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, NULL) END,
                CASE WHEN @ScopeEntityID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeEntityID, NULL) END,
                CASE WHEN @ScopeRecordID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeRecordID, NULL) END,
                @Cadence,
                ISNULL(@WeekStartDay, 'Monday'),
                ISNULL(@BiWeeklyAnchorDate, '2026-01-05'),
                @EffectiveFrom,
                CASE WHEN @EffectiveTo_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveTo, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTimesheetSchedules] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetSchedule] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheetSchedule] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTimesheetSchedule]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheetSchedule];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheetSchedule]
    @ID uniqueidentifier,
    @PersonID_Clear bit = 0,
    @PersonID uniqueidentifier = NULL,
    @ScopeEntityID_Clear bit = 0,
    @ScopeEntityID uniqueidentifier = NULL,
    @ScopeRecordID_Clear bit = 0,
    @ScopeRecordID nvarchar(450) = NULL,
    @Cadence nvarchar(20) = NULL,
    @WeekStartDay nvarchar(10) = NULL,
    @BiWeeklyAnchorDate date = NULL,
    @EffectiveFrom date = NULL,
    @EffectiveTo_Clear bit = 0,
    @EffectiveTo date = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[TimesheetSchedule]
    SET
        [PersonID] = CASE WHEN @PersonID_Clear = 1 THEN NULL ELSE ISNULL(@PersonID, [PersonID]) END,
        [ScopeEntityID] = CASE WHEN @ScopeEntityID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeEntityID, [ScopeEntityID]) END,
        [ScopeRecordID] = CASE WHEN @ScopeRecordID_Clear = 1 THEN NULL ELSE ISNULL(@ScopeRecordID, [ScopeRecordID]) END,
        [Cadence] = ISNULL(@Cadence, [Cadence]),
        [WeekStartDay] = ISNULL(@WeekStartDay, [WeekStartDay]),
        [BiWeeklyAnchorDate] = ISNULL(@BiWeeklyAnchorDate, [BiWeeklyAnchorDate]),
        [EffectiveFrom] = ISNULL(@EffectiveFrom, [EffectiveFrom]),
        [EffectiveTo] = CASE WHEN @EffectiveTo_Clear = 1 THEN NULL ELSE ISNULL(@EffectiveTo, [EffectiveTo]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTimesheetSchedules] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTimesheetSchedules]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetSchedule] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the TimesheetSchedule table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTimesheetSchedule]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTimesheetSchedule];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTimesheetSchedule
ON [${flyway:defaultSchema}].[TimesheetSchedule]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[TimesheetSchedule]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[TimesheetSchedule] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheetSchedule] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTimesheetSchedule]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheetSchedule];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheetSchedule]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TimesheetSchedule]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetSchedule] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Timesheet Schedules */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheetSchedule] TO [cdp_Developer], [cdp_Integration];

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
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Timesheet]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Timesheet]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Timesheet_PersonID ON [${flyway:defaultSchema}].[Timesheet] ([PersonID]);

-- Index for foreign key SubmittedByUserID in table Timesheet
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Timesheet]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[Timesheet]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SubmittedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID ON [${flyway:defaultSchema}].[Timesheet] ([SubmittedByUserID]);

/* Base View SQL for MJ_BizApps_Tasks: Timesheets */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: vwTimesheets
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Timesheets
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  Timesheet
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTimesheets]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTimesheets];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTimesheets]
AS
SELECT
    t.*,
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person],
    MJUser_SubmittedByUserID.[Name] AS [SubmittedByUser]
FROM
    [${flyway:defaultSchema}].[Timesheet] AS t
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [t].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_SubmittedByUserID
  ON
    [t].[SubmittedByUserID] = MJUser_SubmittedByUserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheets] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheets] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheets] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheets] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Timesheets */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Timesheets
-- Item: Permissions for vwTimesheets
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheets] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheets] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTimesheets] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTimesheets] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTimesheet]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheet];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTimesheet]
    @ID uniqueidentifier = NULL,
    @PersonID uniqueidentifier,
    @PeriodStart date,
    @PeriodEnd date,
    @Status nvarchar(20) = NULL,
    @SubmittedAt_Clear bit = 0,
    @SubmittedAt datetimeoffset = NULL,
    @SubmittedByUserID_Clear bit = 0,
    @SubmittedByUserID uniqueidentifier = NULL,
    @TotalMinutes int = NULL,
    @BillableMinutes int = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[Timesheet]
            (
                [ID],
                [PersonID],
                [PeriodStart],
                [PeriodEnd],
                [Status],
                [SubmittedAt],
                [SubmittedByUserID],
                [TotalMinutes],
                [BillableMinutes],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @PersonID,
                @PeriodStart,
                @PeriodEnd,
                ISNULL(@Status, 'Draft'),
                CASE WHEN @SubmittedAt_Clear = 1 THEN NULL ELSE ISNULL(@SubmittedAt, NULL) END,
                CASE WHEN @SubmittedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@SubmittedByUserID, NULL) END,
                ISNULL(@TotalMinutes, 0),
                ISNULL(@BillableMinutes, 0),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[Timesheet]
            (
                [PersonID],
                [PeriodStart],
                [PeriodEnd],
                [Status],
                [SubmittedAt],
                [SubmittedByUserID],
                [TotalMinutes],
                [BillableMinutes],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @PersonID,
                @PeriodStart,
                @PeriodEnd,
                ISNULL(@Status, 'Draft'),
                CASE WHEN @SubmittedAt_Clear = 1 THEN NULL ELSE ISNULL(@SubmittedAt, NULL) END,
                CASE WHEN @SubmittedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@SubmittedByUserID, NULL) END,
                ISNULL(@TotalMinutes, 0),
                ISNULL(@BillableMinutes, 0),
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTimesheets] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheet] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheet] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheet] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Timesheets */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheet] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheet] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTimesheet] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateTimesheet]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheet];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateTimesheet]
    @ID uniqueidentifier,
    @PersonID uniqueidentifier = NULL,
    @PeriodStart date = NULL,
    @PeriodEnd date = NULL,
    @Status nvarchar(20) = NULL,
    @SubmittedAt_Clear bit = 0,
    @SubmittedAt datetimeoffset = NULL,
    @SubmittedByUserID_Clear bit = 0,
    @SubmittedByUserID uniqueidentifier = NULL,
    @TotalMinutes int = NULL,
    @BillableMinutes int = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[Timesheet]
    SET
        [PersonID] = ISNULL(@PersonID, [PersonID]),
        [PeriodStart] = ISNULL(@PeriodStart, [PeriodStart]),
        [PeriodEnd] = ISNULL(@PeriodEnd, [PeriodEnd]),
        [Status] = ISNULL(@Status, [Status]),
        [SubmittedAt] = CASE WHEN @SubmittedAt_Clear = 1 THEN NULL ELSE ISNULL(@SubmittedAt, [SubmittedAt]) END,
        [SubmittedByUserID] = CASE WHEN @SubmittedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@SubmittedByUserID, [SubmittedByUserID]) END,
        [TotalMinutes] = ISNULL(@TotalMinutes, [TotalMinutes]),
        [BillableMinutes] = ISNULL(@BillableMinutes, [BillableMinutes]),
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwTimesheets] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwTimesheets]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheet] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheet] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheet] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the Timesheet table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateTimesheet]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateTimesheet];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateTimesheet
ON [${flyway:defaultSchema}].[Timesheet]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[Timesheet]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[Timesheet] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Timesheets */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheet] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheet] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateTimesheet] TO [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTimesheet]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheet];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTimesheet]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[Timesheet]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheet] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheet] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheet] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Timesheets */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheet] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheet] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTimesheet] TO [cdp_Developer], [cdp_Integration];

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
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  WorkReportItem
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwWorkReportItems]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwWorkReportItems];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwWorkReportItems]
AS
SELECT
    w.*,
    mjBizAppsTasksWorkReport_WorkReportID.[Title] AS [WorkReport],
    mjBizAppsTasksTask_TaskID.[Name] AS [Task]
FROM
    [${flyway:defaultSchema}].[WorkReportItem] AS w
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[WorkReport] AS mjBizAppsTasksWorkReport_WorkReportID
  ON
    [w].[WorkReportID] = mjBizAppsTasksWorkReport_WorkReportID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_TaskID
  ON
    [w].[TaskID] = mjBizAppsTasksTask_TaskID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Work Report Items */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Work Report Items
-- Item: Permissions for vwWorkReportItems
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwWorkReportItems] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateWorkReportItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateWorkReportItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateWorkReportItem]
    @ID uniqueidentifier = NULL,
    @WorkReportID uniqueidentifier,
    @TaskID_Clear bit = 0,
    @TaskID uniqueidentifier = NULL,
    @Section nvarchar(50) = NULL,
    @Summary nvarchar(MAX),
    @Sequence int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[WorkReportItem]
            (
                [ID],
                [WorkReportID],
                [TaskID],
                [Section],
                [Summary],
                [Sequence]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @WorkReportID,
                CASE WHEN @TaskID_Clear = 1 THEN NULL ELSE ISNULL(@TaskID, NULL) END,
                ISNULL(@Section, 'Completed'),
                @Summary,
                ISNULL(@Sequence, 0)
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[WorkReportItem]
            (
                [WorkReportID],
                [TaskID],
                [Section],
                [Summary],
                [Sequence]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @WorkReportID,
                CASE WHEN @TaskID_Clear = 1 THEN NULL ELSE ISNULL(@TaskID, NULL) END,
                ISNULL(@Section, 'Completed'),
                @Summary,
                ISNULL(@Sequence, 0)
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwWorkReportItems] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateWorkReportItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateWorkReportItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateWorkReportItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Work Report Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateWorkReportItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateWorkReportItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateWorkReportItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateWorkReportItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateWorkReportItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateWorkReportItem]
    @ID uniqueidentifier,
    @WorkReportID uniqueidentifier = NULL,
    @TaskID_Clear bit = 0,
    @TaskID uniqueidentifier = NULL,
    @Section nvarchar(50) = NULL,
    @Summary nvarchar(MAX) = NULL,
    @Sequence int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[WorkReportItem]
    SET
        [WorkReportID] = ISNULL(@WorkReportID, [WorkReportID]),
        [TaskID] = CASE WHEN @TaskID_Clear = 1 THEN NULL ELSE ISNULL(@TaskID, [TaskID]) END,
        [Section] = ISNULL(@Section, [Section]),
        [Summary] = ISNULL(@Summary, [Summary]),
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwWorkReportItems] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwWorkReportItems]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateWorkReportItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateWorkReportItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateWorkReportItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the WorkReportItem table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateWorkReportItem]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateWorkReportItem];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateWorkReportItem
ON [${flyway:defaultSchema}].[WorkReportItem]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[WorkReportItem]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[WorkReportItem] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Work Report Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateWorkReportItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateWorkReportItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateWorkReportItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteWorkReportItem]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteWorkReportItem];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteWorkReportItem]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[WorkReportItem]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteWorkReportItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteWorkReportItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteWorkReportItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Work Report Items */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteWorkReportItem] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteWorkReportItem] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteWorkReportItem] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* SQL text to insert 18 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '145e2a17-776a-4bb4-badb-0233f885a012' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'RootParentID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '145e2a17-776a-4bb4-badb-0233f885a012',
            '9C171F1D-86F9-4630-8548-1DC6163272CA', -- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
            'RootParentID',
            'Root Parent ID',
            NULL,
            'uniqueidentifier',
            16,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3a591ab4-1149-4fbf-a720-58a41d951b74' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDDepth')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '3a591ab4-1149-4fbf-a720-58a41d951b74',
            '9C171F1D-86F9-4630-8548-1DC6163272CA', -- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
            'ParentIDDepth',
            'Parent ID Depth',
            NULL,
            'int',
            4,
            10,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6ccd68ff-5c18-4b4b-9d5d-2565da6897a7' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDPath')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '6ccd68ff-5c18-4b4b-9d5d-2565da6897a7',
            '9C171F1D-86F9-4630-8548-1DC6163272CA', -- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
            'ParentIDPath',
            'Parent ID Path',
            NULL,
            'nvarchar',
            -1,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '32ea22db-adc3-471b-91a1-f0a275e04e61' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDIsLeaf')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '32ea22db-adc3-471b-91a1-f0a275e04e61',
            '9C171F1D-86F9-4630-8548-1DC6163272CA', -- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
            'ParentIDIsLeaf',
            'Parent ID Is Leaf',
            NULL,
            'bit',
            1,
            1,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3031fd7d-cbca-43db-a3ab-896e3343b907' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDChildCount')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '3031fd7d-cbca-43db-a3ab-896e3343b907',
            '9C171F1D-86F9-4630-8548-1DC6163272CA', -- Entity: MJ_BizApps_Tasks: Meeting Agenda Items
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA'),
            'ParentIDChildCount',
            'Parent ID Child Count',
            NULL,
            'int',
            4,
            10,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'baeeb479-5dc8-4ed2-8e0c-d57707857978' OR (EntityID = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND Name = 'WorkReport')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'baeeb479-5dc8-4ed2-8e0c-d57707857978',
            'D9E9EE62-78CE-4E89-8ED0-35378358E321', -- Entity: MJ_BizApps_Tasks: Work Report Items
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321'),
            'WorkReport',
            'Work Report',
            NULL,
            'nvarchar',
            510,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a75871e0-6152-4d1b-93bc-1d9da21b5edf' OR (EntityID = '02B53C81-832E-428A-8CE8-493189EE4B28' AND Name = 'Type')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'a75871e0-6152-4d1b-93bc-1d9da21b5edf',
            '02B53C81-832E-428A-8CE8-493189EE4B28', -- Entity: MJ_BizApps_Tasks: Meeting Series
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'),
            'Type',
            'Type',
            NULL,
            'nvarchar',
            200,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fe71115f-bfef-49ac-b576-3fa9faf53852' OR (EntityID = '02B53C81-832E-428A-8CE8-493189EE4B28' AND Name = 'OrganizerPerson')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'fe71115f-bfef-49ac-b576-3fa9faf53852',
            '02B53C81-832E-428A-8CE8-493189EE4B28', -- Entity: MJ_BizApps_Tasks: Meeting Series
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'),
            'OrganizerPerson',
            'Organizer Person',
            NULL,
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '166b43bf-1f29-4650-be1b-1e4a0d76a949' OR (EntityID = '02B53C81-832E-428A-8CE8-493189EE4B28' AND Name = 'CreatedByPerson')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '166b43bf-1f29-4650-be1b-1e4a0d76a949',
            '02B53C81-832E-428A-8CE8-493189EE4B28', -- Entity: MJ_BizApps_Tasks: Meeting Series
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'),
            'CreatedByPerson',
            'Created By Person',
            NULL,
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '02db7c9a-34f5-43e6-ad8b-ac749b94ce7c' OR (EntityID = '02B53C81-832E-428A-8CE8-493189EE4B28' AND Name = 'MeetingProvider')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '02db7c9a-34f5-43e6-ad8b-ac749b94ce7c',
            '02B53C81-832E-428A-8CE8-493189EE4B28', -- Entity: MJ_BizApps_Tasks: Meeting Series
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'),
            'MeetingProvider',
            'Meeting Provider',
            NULL,
            'nvarchar',
            200,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f016521a-9125-47d9-8e7a-9c77f20253a6' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'Type')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'f016521a-9125-47d9-8e7a-9c77f20253a6',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'Type',
            'Type',
            NULL,
            'nvarchar',
            200,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ec5fbd91-98cc-43e3-a501-5431e6dfe1a4' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'Series')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'ec5fbd91-98cc-43e3-a501-5431e6dfe1a4',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'Series',
            'Series',
            NULL,
            'nvarchar',
            510,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b82a318c-547e-473e-8bec-a0f081100569' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'OrganizerPerson')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'b82a318c-547e-473e-8bec-a0f081100569',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'OrganizerPerson',
            'Organizer Person',
            NULL,
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '68b25d5b-d1c9-436f-b712-0c339b80278f' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'CreatedByPerson')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '68b25d5b-d1c9-436f-b712-0c339b80278f',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'CreatedByPerson',
            'Created By Person',
            NULL,
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8d961813-529f-41e9-9ed3-f856a3ec12e1' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'NotetakerSession')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '8d961813-529f-41e9-9ed3-f856a3ec12e1',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'NotetakerSession',
            'Notetaker Session',
            NULL,
            'nvarchar',
            510,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '40019e41-4d8b-4efb-9937-dbd64e39ad8a' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'MeetingProvider')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '40019e41-4d8b-4efb-9937-dbd64e39ad8a',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'MeetingProvider',
            'Meeting Provider',
            NULL,
            'nvarchar',
            200,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '18258631-c146-49d9-aaa5-4df1094eb822' OR (EntityID = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND Name = 'NotesPrompt')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '18258631-c146-49d9-aaa5-4df1094eb822',
            '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', -- Entity: MJ_BizApps_Tasks: Meeting Types
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4'),
            'NotesPrompt',
            'Notes Prompt',
            NULL,
            'nvarchar',
            510,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '995701da-fd62-4427-a3b1-8f457af7df99' OR (EntityID = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND Name = 'DefaultMeetingProvider')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '995701da-fd62-4427-a3b1-8f457af7df99',
            '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', -- Entity: MJ_BizApps_Tasks: Meeting Types
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4'),
            'DefaultMeetingProvider',
            'Default Meeting Provider',
            NULL,
            'nvarchar',
            200,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

/* SQL text to update existing entity fields from schema (16 scoped entities) */
EXEC [${mjSchema}].[spUpdateExistingEntityFieldsFromSchema] @ExcludedSchemaNames='', @EntityIDs='02B53C81-832E-428A-8CE8-493189EE4B28,D8B37817-4EB1-414C-9273-5977AB80DB63,6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4,EA40801A-DF1B-443A-B0D3-EA0415645603,03A6558C-487B-4A91-B7C6-0BC1B54A65F3,E4283E35-10E3-41AC-AA30-D28890A55D62,ED90EE09-0D39-4298-93DC-77C057FCE97A,87EF481F-8E24-4863-B5DE-1E31B17E89F3,02C38B1A-6987-463D-8B6B-4C86E0887D42,9C171F1D-86F9-4630-8548-1DC6163272CA,02892041-B070-475D-9486-5570486DDBEC,D594B91D-4DE0-4D20-8D71-21F041FA505D,5A25B67B-D67D-453F-8340-94BF69CF8CEE,6A27830F-A203-4D3E-8ADF-B1085E1F908C,D9E9EE62-78CE-4E89-8ED0-35378358E321,B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to sync entity indexes (3 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '22871bb3-4e13-4743-9ad7-6052e2600810', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0794ac39-869e-4037-839d-4da5e941b0b3', ei.[ID], 'EA2B4DF2-4EE6-4604-B8DE-05A7A96A0653', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_MeetingProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f839f680-005f-497f-a6e7-a951621a1a12', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c96b58db-cedd-4133-9e10-6159d4fd8d1a', ei.[ID], '33209986-9B0D-498C-97FA-66C103D1A5E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultMeetingProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '69732473-fe2b-462d-9b0b-74da540675c6', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8ca7273b-9c9a-4cac-bba0-7eb6f6fcc41f', ei.[ID], '1E8984CE-E559-43CB-A1C0-C451E9E1E6A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_MeetingProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);

/* SQL text to set default column width where needed */
EXEC [${mjSchema}].[spSetDefaultColumnWidthWhereNeeded] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

