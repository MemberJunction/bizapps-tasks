-- =============================================================================
-- Slice 5B: BizApps Tasks — Record Access Framework Adoption (SQL Server)
-- =============================================================================
-- Plan: MJ/plans/mj-core-record-access-framework.md (Sections 4-7, Slice 5)
--
-- Scope:
--   1. Persisted computed UUID columns + covering indexes + extended properties
--      on TaskLink, MeetingLink, TimesheetLink, TaskTimeEntryLink, TimeApprover,
--      and TimesheetSchedule (matching Slice 4 CompositeKey extraction).
--   2. Least-privilege SELECT grants for [mj_rls_trigger_exec] on source tables.
--   3. Cycle-safe MaintainClosure trigger on Task.ParentID (Containment scope,
--      ClosureInheritanceCondition: Visibility <> 'Private' so Private subtasks
--      suppress Depth > 0 ancestor edges while keeping Depth = 0 self-rows).
--   4. Consolidated Tier-1 EntityAccessPolicy projection triggers for Task,
--      TaskAssignment (Roles), Meeting, MeetingSeries, and WorkReport.
--   5. Single-pass parent-visibility-aware CustomProjector triggers (SourceKind
--      = 'Projector', strictly disjoint from declarative triggers/reconciler)
--      for TaskAssignment (People/Users), MeetingAttendee (Person/User), and
--      MeetingSeriesAttendee (Person/User), plus parent Visibility-change sync.
--   6. Atomic single-transaction backfill of Task Containment closure and
--      RecordAccessGrant rows followed strictly by Entity.RecordAccessModel =
--      'RecordGrant' and Entity.HasContainmentClosure = 1 flips.
-- =============================================================================

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO

-- -----------------------------------------------------------------------------
-- 1. Persisted Computed UUID Columns & Covering Indexes for Polymorphic Links
-- -----------------------------------------------------------------------------

IF COL_LENGTH(N'${flyway:defaultSchema}.TaskLink', N'RecordUUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[TaskLink]
        ADD [RecordUUID] AS (
            TRY_CONVERT(UNIQUEIDENTIFIER,
                CASE
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 39
                         AND LOWER(LEFT(LTRIM(RTRIM([RecordID])), 3)) = N'id|'
                        THEN SUBSTRING(LTRIM(RTRIM([RecordID])), 4, 36)
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 36
                        THEN LTRIM(RTRIM([RecordID]))
                    ELSE NULL
                END
            )
        ) PERSISTED;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_TaskLink_EntityID_RecordUUID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TaskLink]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TaskLink_EntityID_RecordUUID]
        ON [${flyway:defaultSchema}].[TaskLink] ([EntityID], [RecordUUID])
    INCLUDE ([TaskID]);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns col ON col.object_id = ep.major_id AND col.column_id = ep.minor_id
    WHERE ep.name = N'MS_Description'
      AND ep.major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TaskLink]')
      AND col.name = N'RecordUUID'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'TaskLink',
        @level2type = N'COLUMN', @level2name = N'RecordUUID';
END;
GO

IF COL_LENGTH(N'${flyway:defaultSchema}.MeetingLink', N'RecordUUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingLink]
        ADD [RecordUUID] AS (
            TRY_CONVERT(UNIQUEIDENTIFIER,
                CASE
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 39
                         AND LOWER(LEFT(LTRIM(RTRIM([RecordID])), 3)) = N'id|'
                        THEN SUBSTRING(LTRIM(RTRIM([RecordID])), 4, 36)
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 36
                        THEN LTRIM(RTRIM([RecordID]))
                    ELSE NULL
                END
            )
        ) PERSISTED;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_MeetingLink_EntityID_RecordUUID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingLink]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_MeetingLink_EntityID_RecordUUID]
        ON [${flyway:defaultSchema}].[MeetingLink] ([EntityID], [RecordUUID])
    INCLUDE ([MeetingID], [SeriesID]);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns col ON col.object_id = ep.major_id AND col.column_id = ep.minor_id
    WHERE ep.name = N'MS_Description'
      AND ep.major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[MeetingLink]')
      AND col.name = N'RecordUUID'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'MeetingLink',
        @level2type = N'COLUMN', @level2name = N'RecordUUID';
END;
GO

IF COL_LENGTH(N'${flyway:defaultSchema}.TimesheetLink', N'RecordUUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[TimesheetLink]
        ADD [RecordUUID] AS (
            TRY_CONVERT(UNIQUEIDENTIFIER,
                CASE
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 39
                         AND LOWER(LEFT(LTRIM(RTRIM([RecordID])), 3)) = N'id|'
                        THEN SUBSTRING(LTRIM(RTRIM([RecordID])), 4, 36)
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 36
                        THEN LTRIM(RTRIM([RecordID]))
                    ELSE NULL
                END
            )
        ) PERSISTED;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_TimesheetLink_EntityID_RecordUUID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TimesheetLink]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TimesheetLink_EntityID_RecordUUID]
        ON [${flyway:defaultSchema}].[TimesheetLink] ([EntityID], [RecordUUID])
    INCLUDE ([TimesheetID]);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns col ON col.object_id = ep.major_id AND col.column_id = ep.minor_id
    WHERE ep.name = N'MS_Description'
      AND ep.major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TimesheetLink]')
      AND col.name = N'RecordUUID'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'TimesheetLink',
        @level2type = N'COLUMN', @level2name = N'RecordUUID';
END;
GO

IF COL_LENGTH(N'${flyway:defaultSchema}.TaskTimeEntryLink', N'RecordUUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[TaskTimeEntryLink]
        ADD [RecordUUID] AS (
            TRY_CONVERT(UNIQUEIDENTIFIER,
                CASE
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 39
                         AND LOWER(LEFT(LTRIM(RTRIM([RecordID])), 3)) = N'id|'
                        THEN SUBSTRING(LTRIM(RTRIM([RecordID])), 4, 36)
                    WHEN LEN(LTRIM(RTRIM([RecordID]))) = 36
                        THEN LTRIM(RTRIM([RecordID]))
                    ELSE NULL
                END
            )
        ) PERSISTED;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_TaskTimeEntryLink_EntityID_RecordUUID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TaskTimeEntryLink]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TaskTimeEntryLink_EntityID_RecordUUID]
        ON [${flyway:defaultSchema}].[TaskTimeEntryLink] ([EntityID], [RecordUUID])
    INCLUDE ([TaskTimeEntryID]);
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns col ON col.object_id = ep.major_id AND col.column_id = ep.minor_id
    WHERE ep.name = N'MS_Description'
      AND ep.major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TaskTimeEntryLink]')
      AND col.name = N'RecordUUID'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'TaskTimeEntryLink',
        @level2type = N'COLUMN', @level2name = N'RecordUUID';
END;
GO

IF COL_LENGTH(N'${flyway:defaultSchema}.TimeApprover', N'ScopeRecordUUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[TimeApprover]
        ADD [ScopeRecordUUID] AS (
            TRY_CONVERT(UNIQUEIDENTIFIER,
                CASE
                    WHEN LEN(LTRIM(RTRIM([ScopeRecordID]))) = 39
                         AND LOWER(LEFT(LTRIM(RTRIM([ScopeRecordID])), 3)) = N'id|'
                        THEN SUBSTRING(LTRIM(RTRIM([ScopeRecordID])), 4, 36)
                    WHEN LEN(LTRIM(RTRIM([ScopeRecordID]))) = 36
                        THEN LTRIM(RTRIM([ScopeRecordID]))
                    ELSE NULL
                END
            )
        ) PERSISTED;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_TimeApprover_ScopeEntityID_ScopeRecordUUID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TimeApprover]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TimeApprover_ScopeEntityID_ScopeRecordUUID]
        ON [${flyway:defaultSchema}].[TimeApprover] ([ScopeEntityID], [ScopeRecordUUID])
    WHERE [ScopeEntityID] IS NOT NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns col ON col.object_id = ep.major_id AND col.column_id = ep.minor_id
    WHERE ep.name = N'MS_Description'
      AND ep.major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TimeApprover]')
      AND col.name = N'ScopeRecordUUID'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'TimeApprover',
        @level2type = N'COLUMN', @level2name = N'ScopeRecordUUID';
END;
GO

IF COL_LENGTH(N'${flyway:defaultSchema}.TimesheetSchedule', N'ScopeRecordUUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[TimesheetSchedule]
        ADD [ScopeRecordUUID] AS (
            TRY_CONVERT(UNIQUEIDENTIFIER,
                CASE
                    WHEN LEN(LTRIM(RTRIM([ScopeRecordID]))) = 39
                         AND LOWER(LEFT(LTRIM(RTRIM([ScopeRecordID])), 3)) = N'id|'
                        THEN SUBSTRING(LTRIM(RTRIM([ScopeRecordID])), 4, 36)
                    WHEN LEN(LTRIM(RTRIM([ScopeRecordID]))) = 36
                        THEN LTRIM(RTRIM([ScopeRecordID]))
                    ELSE NULL
                END
            )
        ) PERSISTED;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = N'IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TimesheetSchedule]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_TimesheetSchedule_ScopeEntityID_ScopeRecordUUID]
        ON [${flyway:defaultSchema}].[TimesheetSchedule] ([ScopeEntityID], [ScopeRecordUUID])
    WHERE [ScopeEntityID] IS NOT NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns col ON col.object_id = ep.major_id AND col.column_id = ep.minor_id
    WHERE ep.name = N'MS_Description'
      AND ep.major_id = OBJECT_ID(N'[${flyway:defaultSchema}].[TimesheetSchedule]')
      AND col.name = N'ScopeRecordUUID'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'TimesheetSchedule',
        @level2type = N'COLUMN', @level2name = N'ScopeRecordUUID';
END;
GO

-- Refresh base views and register EntityField metadata for the 6 new persisted computed UUID columns
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwTaskLinks]', N'V') IS NOT NULL
    EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwTaskLinks]';
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwMeetingLinks]', N'V') IS NOT NULL
    EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwMeetingLinks]';
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwTimesheetLinks]', N'V') IS NOT NULL
    EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwTimesheetLinks]';
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwTaskTimeEntryLinks]', N'V') IS NOT NULL
    EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwTaskTimeEntryLinks]';
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwTimeApprovers]', N'V') IS NOT NULL
    EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwTimeApprovers]';
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwTimesheetSchedules]', N'V') IS NOT NULL
    EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwTimesheetSchedules]';
GO

IF NOT EXISTS (
    SELECT 1 FROM [${mjSchema}].[EntityField]
    WHERE [ID] = '792c81a0-d6c2-49d7-8eed-120aea7f632d'
       OR ([EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND [Name] = N'RecordUUID')
)
BEGIN
    INSERT INTO [${mjSchema}].[EntityField]
    ([ID], [EntityID], [Sequence], [Name], [DisplayName], [Description], [Type], [Length], [Precision], [Scale],
     [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI], [IsVirtual], [IsComputed],
     [RelatedEntityID], [RelatedEntityFieldName], [IsNameField], [IncludeInUserSearchAPI],
     [IncludeRelatedEntityNameFieldInBaseView], [DefaultInView], [IsPrimaryKey], [IsUnique],
     [RelatedEntityDisplayType], [__mj_CreatedAt], [__mj_UpdatedAt])
    VALUES
    ('792c81a0-d6c2-49d7-8eed-120aea7f632d', 'B92E802C-5C1B-486D-B021-03E47069502C',
     (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C'),
     N'RecordUUID', N'Record UUID',
     N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
     N'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 0, 1, 1, NULL, NULL, 0, 0, 0, 0, 0, 0, N'Search', GETUTCDATE(), GETUTCDATE());
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM [${mjSchema}].[EntityField]
    WHERE [ID] = '50b58133-a162-4a4f-a785-e33f0d2f3a5a'
       OR ([EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND [Name] = N'RecordUUID')
)
BEGIN
    INSERT INTO [${mjSchema}].[EntityField]
    ([ID], [EntityID], [Sequence], [Name], [DisplayName], [Description], [Type], [Length], [Precision], [Scale],
     [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI], [IsVirtual], [IsComputed],
     [RelatedEntityID], [RelatedEntityFieldName], [IsNameField], [IncludeInUserSearchAPI],
     [IncludeRelatedEntityNameFieldInBaseView], [DefaultInView], [IsPrimaryKey], [IsUnique],
     [RelatedEntityDisplayType], [__mj_CreatedAt], [__mj_UpdatedAt])
    VALUES
    ('50b58133-a162-4a4f-a785-e33f0d2f3a5a', '3418E742-27E0-4DF9-9030-84EE319851F2',
     (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2'),
     N'RecordUUID', N'Record UUID',
     N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
     N'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 0, 1, 1, NULL, NULL, 0, 0, 0, 0, 0, 0, N'Search', GETUTCDATE(), GETUTCDATE());
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM [${mjSchema}].[EntityField]
    WHERE [ID] = '5a089b9a-2efc-4451-b6c7-0725db4658cb'
       OR ([EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND [Name] = N'RecordUUID')
)
BEGIN
    INSERT INTO [${mjSchema}].[EntityField]
    ([ID], [EntityID], [Sequence], [Name], [DisplayName], [Description], [Type], [Length], [Precision], [Scale],
     [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI], [IsVirtual], [IsComputed],
     [RelatedEntityID], [RelatedEntityFieldName], [IsNameField], [IncludeInUserSearchAPI],
     [IncludeRelatedEntityNameFieldInBaseView], [DefaultInView], [IsPrimaryKey], [IsUnique],
     [RelatedEntityDisplayType], [__mj_CreatedAt], [__mj_UpdatedAt])
    VALUES
    ('5a089b9a-2efc-4451-b6c7-0725db4658cb', 'D594B91D-4DE0-4D20-8D71-21F041FA505D',
     (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D'),
     N'RecordUUID', N'Record UUID',
     N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
     N'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 0, 1, 1, NULL, NULL, 0, 0, 0, 0, 0, 0, N'Search', GETUTCDATE(), GETUTCDATE());
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM [${mjSchema}].[EntityField]
    WHERE [ID] = '7a71ac66-d13e-498e-a3c9-1971a5c1acee'
       OR ([EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND [Name] = N'RecordUUID')
)
BEGIN
    INSERT INTO [${mjSchema}].[EntityField]
    ([ID], [EntityID], [Sequence], [Name], [DisplayName], [Description], [Type], [Length], [Precision], [Scale],
     [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI], [IsVirtual], [IsComputed],
     [RelatedEntityID], [RelatedEntityFieldName], [IsNameField], [IncludeInUserSearchAPI],
     [IncludeRelatedEntityNameFieldInBaseView], [DefaultInView], [IsPrimaryKey], [IsUnique],
     [RelatedEntityDisplayType], [__mj_CreatedAt], [__mj_UpdatedAt])
    VALUES
    ('7a71ac66-d13e-498e-a3c9-1971a5c1acee', '5A25B67B-D67D-453F-8340-94BF69CF8CEE',
     (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE'),
     N'RecordUUID', N'Record UUID',
     N'Persisted canonical UUID parsed from RecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
     N'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 0, 1, 1, NULL, NULL, 0, 0, 0, 0, 0, 0, N'Search', GETUTCDATE(), GETUTCDATE());
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM [${mjSchema}].[EntityField]
    WHERE [ID] = 'b574f649-3392-45d3-aefa-e5c9e2eafd9e'
       OR ([EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND [Name] = N'ScopeRecordUUID')
)
BEGIN
    INSERT INTO [${mjSchema}].[EntityField]
    ([ID], [EntityID], [Sequence], [Name], [DisplayName], [Description], [Type], [Length], [Precision], [Scale],
     [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI], [IsVirtual], [IsComputed],
     [RelatedEntityID], [RelatedEntityFieldName], [IsNameField], [IncludeInUserSearchAPI],
     [IncludeRelatedEntityNameFieldInBaseView], [DefaultInView], [IsPrimaryKey], [IsUnique],
     [RelatedEntityDisplayType], [__mj_CreatedAt], [__mj_UpdatedAt])
    VALUES
    ('b574f649-3392-45d3-aefa-e5c9e2eafd9e', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133',
     (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133'),
     N'ScopeRecordUUID', N'Scope Record UUID',
     N'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
     N'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 0, 1, 1, NULL, NULL, 0, 0, 0, 0, 0, 0, N'Search', GETUTCDATE(), GETUTCDATE());
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM [${mjSchema}].[EntityField]
    WHERE [ID] = '6d86dc36-2336-4563-9fe3-08db474046f5'
       OR ([EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND [Name] = N'ScopeRecordUUID')
)
BEGIN
    INSERT INTO [${mjSchema}].[EntityField]
    ([ID], [EntityID], [Sequence], [Name], [DisplayName], [Description], [Type], [Length], [Precision], [Scale],
     [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI], [IsVirtual], [IsComputed],
     [RelatedEntityID], [RelatedEntityFieldName], [IsNameField], [IncludeInUserSearchAPI],
     [IncludeRelatedEntityNameFieldInBaseView], [DefaultInView], [IsPrimaryKey], [IsUnique],
     [RelatedEntityDisplayType], [__mj_CreatedAt], [__mj_UpdatedAt])
    VALUES
    ('6d86dc36-2336-4563-9fe3-08db474046f5', '6A27830F-A203-4D3E-8ADF-B1085E1F908C',
     (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C'),
     N'ScopeRecordUUID', N'Scope Record UUID',
     N'Persisted canonical UUID parsed from ScopeRecordID (supporting raw UUIDs and ID|<uuid> composite keys; NULL for non-UUID composite keys) for indexed polymorphic RecordAccessGrant joins.',
     N'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 0, 1, 1, NULL, NULL, 0, 0, 0, 0, 0, 0, N'Search', GETUTCDATE(), GETUTCDATE());
END;
GO

-- -----------------------------------------------------------------------------
-- 2. MaintainClosure Trigger: Task.ParentID (Containment, Visibility <> 'Private')
-- -----------------------------------------------------------------------------

GRANT SELECT ON [${flyway:defaultSchema}].[Task] TO [mj_rls_trigger_exec];
GO
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgTask_MaintainHierarchyClosure];
GO
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgTask_ParentID_HierarchyClosure]
ON [${flyway:defaultSchema}].[Task]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
-- @mj-rls-closure-hash: 49393a03e8906d7cfd4c45851ad4a81185f7c69e1ea0715b6158007029cb5c6e
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted AS i WHERE i.[ID] = i.[ParentID])
        THROW 50001, N'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): a record cannot be its own ancestor.', 1;

    DECLARE @IsUpdate BIT = CASE WHEN EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted) THEN 1 ELSE 0 END;

    IF @IsUpdate = 1
    BEGIN
        IF NOT (UPDATE([ParentID]) OR UPDATE([Visibility]))
            RETURN;
    END;

    DECLARE @LockRes INT;
    EXEC @LockRes = sp_getapplock
        @Resource = N'MJ_RHC:B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466:Containment',
        @LockMode = 'Exclusive',
        @LockOwner = 'Transaction',
        @LockTimeout = 30000;
    IF @LockRes < 0
        THROW 50002, N'Failed to acquire hierarchy closure lock for MJ_BizApps_Tasks: Tasks (ParentID).', 1;

    IF EXISTS (SELECT 1 FROM inserted) AND (NOT EXISTS (SELECT 1 FROM deleted) OR UPDATE([ParentID]))
    BEGIN
        DECLARE @HasPhysicalCycle BIT = 0;
        ;WITH _phys_anc AS (
            SELECT
                i.[ID] AS StartID,
                i.[ParentID] AS AncID,
                CONVERT(NVARCHAR(MAX), LOWER(CONVERT(NVARCHAR(36), i.[ID]))) AS VisitedPath
            FROM inserted AS i
            WHERE i.[ParentID] IS NOT NULL
              AND (
                  NOT EXISTS (SELECT 1 FROM deleted AS d WHERE d.[ID] = i.[ID])
                  OR EXISTS (
                      SELECT 1 FROM deleted AS d
                      WHERE d.[ID] = i.[ID]
                        AND (d.[ParentID] <> i.[ParentID] OR d.[ParentID] IS NULL)
                  )
              )
            UNION ALL
            SELECT
                p.StartID,
                t.[ParentID] AS AncID,
                p.VisitedPath + N',' + LOWER(CONVERT(NVARCHAR(36), p.AncID))
            FROM _phys_anc AS p
            INNER JOIN [${flyway:defaultSchema}].[Task] AS t ON t.[ID] = p.AncID
            WHERE t.[ParentID] IS NOT NULL
              AND p.AncID <> p.StartID
              AND CHARINDEX(LOWER(CONVERT(NVARCHAR(36), p.AncID)), p.VisitedPath) = 0
        )
        SELECT @HasPhysicalCycle = CASE WHEN EXISTS (SELECT 1 FROM _phys_anc WHERE AncID = StartID) THEN 1 ELSE 0 END
        OPTION (MAXRECURSION 0);
        IF @HasPhysicalCycle = 1
            THROW 50001, N'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): target parent is within subtree.', 1;
    END;

    IF @IsUpdate = 1
    BEGIN
        IF NOT EXISTS (
            SELECT 1
            FROM inserted AS i
            INNER JOIN deleted AS d ON i.[ID] = d.[ID]
            CROSS APPLY (SELECT (CASE WHEN i.[ParentID] IS NOT NULL AND (i.[Visibility] <> N'Private') THEN i.[ParentID] ELSE CAST(NULL AS UNIQUEIDENTIFIER) END) AS NewEff, (CASE WHEN d.[ParentID] IS NOT NULL AND (d.[Visibility] <> N'Private') THEN d.[ParentID] ELSE CAST(NULL AS UNIQUEIDENTIFIER) END) AS OldEff) AS eff
            WHERE eff.NewEff <> eff.OldEff
               OR (eff.NewEff IS NULL AND eff.OldEff IS NOT NULL)
               OR (eff.NewEff IS NOT NULL AND eff.OldEff IS NULL)
        )
            RETURN;
    END;

    DECLARE @DeletedIds TABLE (ID UNIQUEIDENTIFIER NOT NULL PRIMARY KEY);
    DECLARE @InsertedIds TABLE (ID UNIQUEIDENTIFIER NOT NULL PRIMARY KEY, NewParentID UNIQUEIDENTIFIER NULL);
    DECLARE @MovedIds TABLE (ID UNIQUEIDENTIFIER NOT NULL PRIMARY KEY, NewParentID UNIQUEIDENTIFIER NULL);
    DECLARE @Reattach TABLE (ChildID UNIQUEIDENTIFIER NOT NULL PRIMARY KEY, NewParentID UNIQUEIDENTIFIER NOT NULL);

    INSERT INTO @DeletedIds (ID)
    SELECT d.[ID]
    FROM deleted AS d
    WHERE NOT EXISTS (SELECT 1 FROM inserted AS i WHERE i.[ID] = d.[ID]);

    INSERT INTO @InsertedIds (ID, NewParentID)
    SELECT i.[ID], CASE WHEN i.[ParentID] IS NOT NULL AND (i.[Visibility] <> N'Private') THEN i.[ParentID] ELSE CAST(NULL AS UNIQUEIDENTIFIER) END
    FROM inserted AS i
    WHERE NOT EXISTS (SELECT 1 FROM deleted AS d WHERE d.[ID] = i.[ID]);

    INSERT INTO @MovedIds (ID, NewParentID)
    SELECT i.[ID], eff.NewEff
    FROM inserted AS i
    INNER JOIN deleted AS d ON i.[ID] = d.[ID]
    CROSS APPLY (SELECT (CASE WHEN i.[ParentID] IS NOT NULL AND (i.[Visibility] <> N'Private') THEN i.[ParentID] ELSE CAST(NULL AS UNIQUEIDENTIFIER) END) AS NewEff, (CASE WHEN d.[ParentID] IS NOT NULL AND (d.[Visibility] <> N'Private') THEN d.[ParentID] ELSE CAST(NULL AS UNIQUEIDENTIFIER) END) AS OldEff) AS eff
    WHERE eff.NewEff <> eff.OldEff
       OR (eff.NewEff IS NULL AND eff.OldEff IS NOT NULL)
       OR (eff.NewEff IS NOT NULL AND eff.OldEff IS NULL);

    INSERT INTO @Reattach (ChildID, NewParentID)
    SELECT [ID], [NewParentID] FROM @InsertedIds WHERE [NewParentID] IS NOT NULL
    UNION ALL
    SELECT [ID], [NewParentID] FROM @MovedIds WHERE [NewParentID] IS NOT NULL;

    IF EXISTS (SELECT 1 FROM @Reattach WHERE ChildID = NewParentID)
        THROW 50001, N'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): a record cannot be its own ancestor.', 1;

    IF EXISTS (SELECT 1 FROM @DeletedIds)
    BEGIN
        DELETE rhc
        FROM [__mj].[RecordHierarchyClosure] AS rhc
        WHERE rhc.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
          AND rhc.[InheritanceScope] = N'Containment'
          AND (
              EXISTS (SELECT 1 FROM @DeletedIds AS del WHERE del.ID = rhc.[AncestorUUID])
              OR EXISTS (SELECT 1 FROM @DeletedIds AS del WHERE del.ID = rhc.[DescendantUUID])
          );
    END;

    IF EXISTS (SELECT 1 FROM @MovedIds)
    BEGIN
        DELETE rhc
        FROM [__mj].[RecordHierarchyClosure] AS rhc
        WHERE rhc.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
          AND rhc.[InheritanceScope] = N'Containment'
          AND rhc.[Depth] > 0
          AND EXISTS (
              SELECT 1
              FROM @MovedIds AS m
              INNER JOIN [__mj].[RecordHierarchyClosure] AS up
                  ON up.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
                 AND up.[InheritanceScope] = N'Containment'
                 AND up.[DescendantUUID] = m.ID
                 AND up.[AncestorUUID] = rhc.[AncestorUUID]
                 AND up.[Depth] > 0
              INNER JOIN [__mj].[RecordHierarchyClosure] AS dn
                  ON dn.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
                 AND dn.[InheritanceScope] = N'Containment'
                 AND dn.[AncestorUUID] = m.ID
                 AND dn.[DescendantUUID] = rhc.[DescendantUUID]
          );
    END;

    IF EXISTS (SELECT 1 FROM @InsertedIds)
    BEGIN
        INSERT INTO [__mj].[RecordHierarchyClosure]
            ([EntityID], [AncestorUUID], [DescendantUUID], [AncestorKey], [DescendantKey], [Depth], [InheritanceScope])
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466',
            ins.ID,
            ins.ID,
            LOWER(CONVERT(NVARCHAR(36), ins.ID)),
            LOWER(CONVERT(NVARCHAR(36), ins.ID)),
            0,
            N'Containment'
        FROM @InsertedIds AS ins
        WHERE NOT EXISTS (
            SELECT 1 FROM [__mj].[RecordHierarchyClosure] AS ex
            WHERE ex.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
              AND ex.[InheritanceScope] = N'Containment'
              AND ex.[AncestorKey] = LOWER(CONVERT(NVARCHAR(36), ins.ID))
              AND ex.[DescendantKey] = LOWER(CONVERT(NVARCHAR(36), ins.ID))
        );
    END;

    DECLARE @Wave TABLE (ChildID UNIQUEIDENTIFIER NOT NULL PRIMARY KEY, NewParentID UNIQUEIDENTIFIER NOT NULL);

    WHILE EXISTS (SELECT 1 FROM @Reattach)
    BEGIN
        DELETE FROM @Wave;

        INSERT INTO @Wave (ChildID, NewParentID)
        SELECT r.ChildID, r.NewParentID
        FROM @Reattach AS r
        WHERE NOT EXISTS (
            SELECT 1 FROM @Reattach AS r2 WHERE r2.ChildID = r.NewParentID
        );

        IF NOT EXISTS (SELECT 1 FROM @Wave)
            THROW 50001, N'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): cyclic parent chain.', 1;

        IF EXISTS (
            SELECT 1
            FROM @Wave AS w
            INNER JOIN [__mj].[RecordHierarchyClosure] AS ex
                ON ex.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
               AND ex.[InheritanceScope] = N'Containment'
               AND ex.[AncestorUUID] = w.ChildID
               AND ex.[DescendantUUID] = w.NewParentID
        )
            THROW 50001, N'Hierarchy cycle detected in MJ_BizApps_Tasks: Tasks (ParentID): target parent is within subtree.', 1;

        IF EXISTS (
            SELECT 1
            FROM @Wave AS w
            INNER JOIN [__mj].[RecordHierarchyClosure] AS anc
                ON anc.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
               AND anc.[InheritanceScope] = N'Containment'
               AND anc.[DescendantUUID] = w.NewParentID
            INNER JOIN [__mj].[RecordHierarchyClosure] AS dsc
                ON dsc.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
               AND dsc.[InheritanceScope] = N'Containment'
               AND dsc.[AncestorUUID] = w.ChildID
            WHERE anc.[Depth] + 1 + dsc.[Depth] > 32
        )
            THROW 50001, N'Hierarchy maximum depth (32) exceeded in MJ_BizApps_Tasks: Tasks (ParentID).', 1;

        INSERT INTO [__mj].[RecordHierarchyClosure]
            ([EntityID], [AncestorUUID], [DescendantUUID], [AncestorKey], [DescendantKey], [Depth], [InheritanceScope])
        SELECT
            'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466',
            anc.[AncestorUUID],
            dsc.[DescendantUUID],
            anc.[AncestorKey],
            dsc.[DescendantKey],
            MIN(anc.[Depth] + 1 + dsc.[Depth]),
            N'Containment'
        FROM @Wave AS w
        INNER JOIN [__mj].[RecordHierarchyClosure] AS anc
            ON anc.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
           AND anc.[InheritanceScope] = N'Containment'
           AND anc.[DescendantUUID] = w.NewParentID
        INNER JOIN [__mj].[RecordHierarchyClosure] AS dsc
            ON dsc.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
           AND dsc.[InheritanceScope] = N'Containment'
           AND dsc.[AncestorUUID] = w.ChildID
        WHERE NOT EXISTS (
            SELECT 1 FROM [__mj].[RecordHierarchyClosure] AS ex
            WHERE ex.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
              AND ex.[InheritanceScope] = N'Containment'
              AND ex.[AncestorKey] = anc.[AncestorKey]
              AND ex.[DescendantKey] = dsc.[DescendantKey]
        )
        GROUP BY anc.[AncestorUUID], dsc.[DescendantUUID], anc.[AncestorKey], dsc.[DescendantKey];

        DELETE r
        FROM @Reattach AS r
        INNER JOIN @Wave AS w ON w.ChildID = r.ChildID;
    END;
END;
GO

-- -----------------------------------------------------------------------------
-- 3. Tier-1 Declarative EntityAccessPolicy Projection Triggers
-- -----------------------------------------------------------------------------

GRANT SELECT ON [${flyway:defaultSchema}].[Meeting] TO [mj_rls_trigger_exec];
GO
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgMeeting_ProjectEntityAccessPolicy]
ON [${flyway:defaultSchema}].[Meeting]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
-- @mj-rls-policy-hash: f9b1808e8360c8c4950f741c894077c54d1dd5fa6c145543828f3c2187dcc8cf
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF NOT (UPDATE([CreatedByPersonID]) OR UPDATE([ID]) OR UPDATE([OrganizerPersonID]) OR UPDATE([Visibility]))
            RETURN;
    END;

    DECLARE @AffectedKeys TABLE (SourceKey NVARCHAR(250) NOT NULL PRIMARY KEY);

    INSERT INTO @AffectedKeys (SourceKey)
    SELECT DISTINCT LOWER(CONVERT(NVARCHAR(36), src.[ID]))
    FROM (
        SELECT [ID] FROM deleted
        UNION ALL
        SELECT [ID] FROM inserted
    ) AS src;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN @AffectedKeys AS ak
        ON rag.[SourceRecordKey] = ak.SourceKey
    WHERE rag.[SourceEntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
      AND rag.[SourceKind] IN (N'Owner');

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            u.[EntityID],
            u.[RecordUUID],
            u.[RecordKey],
            u.[PrincipalType],
            u.[PrincipalID],
            CAST(MAX(CAST(u.[CanRead] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanUpdate] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanDelete] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanShare] AS TINYINT)) AS BIT),
            CAST(MAX(u.[MaxVisibilityTier]) AS TINYINT),
            CAST(MAX(CAST(u.[InheritUpHierarchy] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[PropagatesToLinked] AS TINYINT)) AS BIT),
            u.[SourceKind],
            u.[SourceEntityID],
            u.[SourceRecordKey],
            MAX(u.[ExpiresAt])
        FROM (
            SELECT
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(1 AS BIT) AS [CanDelete],
                CAST(1 AS BIT) AS [CanShare],
                CAST(0 AS TINYINT) AS [MaxVisibilityTier],
                CAST(0 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Private')
            UNION ALL
            SELECT
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(1 AS BIT) AS [CanDelete],
                CAST(1 AS BIT) AS [CanShare],
                CAST(2 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Standard')
            UNION ALL
            SELECT
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(0 AS TINYINT) AS [MaxVisibilityTier],
                CAST(0 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Private')
            UNION ALL
            SELECT
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(2 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Standard')
        ) AS u
        GROUP BY u.[EntityID], u.[RecordUUID], u.[RecordKey], u.[PrincipalType], u.[PrincipalID], u.[SourceKind], u.[SourceEntityID], u.[SourceRecordKey];
    END;
END;
GO

GRANT SELECT ON [${flyway:defaultSchema}].[MeetingSeries] TO [mj_rls_trigger_exec];
GO
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgMeetingSeries_ProjectEntityAccessPolicy]
ON [${flyway:defaultSchema}].[MeetingSeries]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
-- @mj-rls-policy-hash: 91214f1530d2c2302555c67e5cf1e91c75fad8eb29fa45561f932214595a5a3e
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF NOT (UPDATE([CreatedByPersonID]) OR UPDATE([ID]) OR UPDATE([OrganizerPersonID]) OR UPDATE([Visibility]))
            RETURN;
    END;

    DECLARE @AffectedKeys TABLE (SourceKey NVARCHAR(250) NOT NULL PRIMARY KEY);

    INSERT INTO @AffectedKeys (SourceKey)
    SELECT DISTINCT LOWER(CONVERT(NVARCHAR(36), src.[ID]))
    FROM (
        SELECT [ID] FROM deleted
        UNION ALL
        SELECT [ID] FROM inserted
    ) AS src;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN @AffectedKeys AS ak
        ON rag.[SourceRecordKey] = ak.SourceKey
    WHERE rag.[SourceEntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'
      AND rag.[SourceKind] IN (N'Owner');

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            u.[EntityID],
            u.[RecordUUID],
            u.[RecordKey],
            u.[PrincipalType],
            u.[PrincipalID],
            CAST(MAX(CAST(u.[CanRead] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanUpdate] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanDelete] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanShare] AS TINYINT)) AS BIT),
            CAST(MAX(u.[MaxVisibilityTier]) AS TINYINT),
            CAST(MAX(CAST(u.[InheritUpHierarchy] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[PropagatesToLinked] AS TINYINT)) AS BIT),
            u.[SourceKind],
            u.[SourceEntityID],
            u.[SourceRecordKey],
            MAX(u.[ExpiresAt])
        FROM (
            SELECT
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(1 AS BIT) AS [CanDelete],
                CAST(1 AS BIT) AS [CanShare],
                CAST(0 AS TINYINT) AS [MaxVisibilityTier],
                CAST(0 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Private')
            UNION ALL
            SELECT
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(1 AS BIT) AS [CanDelete],
                CAST(1 AS BIT) AS [CanShare],
                CAST(2 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizerPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Standard')
            UNION ALL
            SELECT
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(0 AS TINYINT) AS [MaxVisibilityTier],
                CAST(0 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Private')
            UNION ALL
            SELECT
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(2 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Standard')
        ) AS u
        GROUP BY u.[EntityID], u.[RecordUUID], u.[RecordKey], u.[PrincipalType], u.[PrincipalID], u.[SourceKind], u.[SourceEntityID], u.[SourceRecordKey];
    END;
END;
GO

GRANT SELECT ON [${flyway:defaultSchema}].[Task] TO [mj_rls_trigger_exec];
GO
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgTask_ProjectEntityAccessPolicy]
ON [${flyway:defaultSchema}].[Task]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
-- @mj-rls-policy-hash: 1c9d5ddd2749bbe1c3afefe0e577cdb901e57f55a955c84f8614798a99f46358
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF NOT (UPDATE([CreatedByPersonID]) OR UPDATE([ID]) OR UPDATE([OrganizationID]) OR UPDATE([Visibility]))
            RETURN;
    END;

    DECLARE @AffectedKeys TABLE (SourceKey NVARCHAR(250) NOT NULL PRIMARY KEY);

    INSERT INTO @AffectedKeys (SourceKey)
    SELECT DISTINCT LOWER(CONVERT(NVARCHAR(36), src.[ID]))
    FROM (
        SELECT [ID] FROM deleted
        UNION ALL
        SELECT [ID] FROM inserted
    ) AS src;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN @AffectedKeys AS ak
        ON rag.[SourceRecordKey] = ak.SourceKey
    WHERE rag.[SourceEntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
      AND rag.[SourceKind] IN (N'Organization', N'Owner');

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            u.[EntityID],
            u.[RecordUUID],
            u.[RecordKey],
            u.[PrincipalType],
            u.[PrincipalID],
            CAST(MAX(CAST(u.[CanRead] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanUpdate] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanDelete] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanShare] AS TINYINT)) AS BIT),
            CAST(MAX(u.[MaxVisibilityTier]) AS TINYINT),
            CAST(MAX(CAST(u.[InheritUpHierarchy] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[PropagatesToLinked] AS TINYINT)) AS BIT),
            u.[SourceKind],
            u.[SourceEntityID],
            u.[SourceRecordKey],
            MAX(u.[ExpiresAt])
        FROM (
            SELECT
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(1 AS BIT) AS [CanDelete],
                CAST(1 AS BIT) AS [CanShare],
                CAST(0 AS TINYINT) AS [MaxVisibilityTier],
                CAST(0 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) IS NOT NULL
  AND (i.[Visibility] = N'Private')
            UNION ALL
            SELECT
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(1 AS BIT) AS [CanDelete],
                CAST(1 AS BIT) AS [CanShare],
                CAST(1 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[CreatedByPersonID]) IS NOT NULL
  AND (i.[Visibility] IN (N'Team', N'Organization'))
            UNION ALL
            SELECT
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Organization' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizationID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(1 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Organization' AS NVARCHAR(30)) AS [SourceKind],
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[OrganizationID]) IS NOT NULL
  AND (i.[Visibility] = N'Organization')
        ) AS u
        GROUP BY u.[EntityID], u.[RecordUUID], u.[RecordKey], u.[PrincipalType], u.[PrincipalID], u.[SourceKind], u.[SourceEntityID], u.[SourceRecordKey];
    END;
END;
GO

GRANT SELECT ON [${flyway:defaultSchema}].[TaskAssignment] TO [mj_rls_trigger_exec];
GO
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgTaskAssignment_ProjectEntityAccessPolicy]
ON [${flyway:defaultSchema}].[TaskAssignment]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
-- @mj-rls-policy-hash: 1bfe7ea0e7b972f5674bedf53ca146b0a17c9b1ab32baa22c511e0dd74d86a53
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF NOT (UPDATE([AssigneeEntityID]) OR UPDATE([AssigneeRecordID]) OR UPDATE([ID]) OR UPDATE([TaskID]))
            RETURN;
    END;

    DECLARE @AffectedKeys TABLE (SourceKey NVARCHAR(250) NOT NULL PRIMARY KEY);

    INSERT INTO @AffectedKeys (SourceKey)
    SELECT DISTINCT LOWER(CONVERT(NVARCHAR(36), src.[ID]))
    FROM (
        SELECT [ID] FROM deleted
        UNION ALL
        SELECT [ID] FROM inserted
    ) AS src;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN @AffectedKeys AS ak
        ON rag.[SourceRecordKey] = ak.SourceKey
    WHERE rag.[SourceEntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52'
      AND rag.[SourceKind] IN (N'Team');

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            u.[EntityID],
            u.[RecordUUID],
            u.[RecordKey],
            u.[PrincipalType],
            u.[PrincipalID],
            CAST(MAX(CAST(u.[CanRead] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanUpdate] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanDelete] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanShare] AS TINYINT)) AS BIT),
            CAST(MAX(u.[MaxVisibilityTier]) AS TINYINT),
            CAST(MAX(CAST(u.[InheritUpHierarchy] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[PropagatesToLinked] AS TINYINT)) AS BIT),
            u.[SourceKind],
            u.[SourceEntityID],
            u.[SourceRecordKey],
            MAX(u.[ExpiresAt])
        FROM (
            SELECT
                CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[TaskID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[TaskID])) AS [RecordKey],
                CAST(N'Role' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, TRIM(N' ' + NCHAR(9) + NCHAR(10) + NCHAR(11) + NCHAR(12) + NCHAR(13) + NCHAR(160) FROM CONVERT(NVARCHAR(MAX), i.[AssigneeRecordID]))) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(1 AS TINYINT) AS [MaxVisibilityTier],
                CAST(0 AS BIT) AS [InheritUpHierarchy],
                CAST(1 AS BIT) AS [PropagatesToLinked],
                CAST(N'Team' AS NVARCHAR(30)) AS [SourceKind],
                CAST('DF98E700-1992-442B-B93E-E47379F2CA52' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[TaskID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[TaskID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, TRIM(N' ' + NCHAR(9) + NCHAR(10) + NCHAR(11) + NCHAR(12) + NCHAR(13) + NCHAR(160) FROM CONVERT(NVARCHAR(MAX), i.[AssigneeRecordID]))) IS NOT NULL
  AND (i.[AssigneeEntityID] = N'DA238F34-2837-EF11-86D4-6045BDEE16E6')
        ) AS u
        GROUP BY u.[EntityID], u.[RecordUUID], u.[RecordKey], u.[PrincipalType], u.[PrincipalID], u.[SourceKind], u.[SourceEntityID], u.[SourceRecordKey];
    END;
END;
GO

GRANT SELECT ON [${flyway:defaultSchema}].[WorkReport] TO [mj_rls_trigger_exec];
GO
SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgWorkReport_ProjectEntityAccessPolicy]
ON [${flyway:defaultSchema}].[WorkReport]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
-- @mj-rls-policy-hash: 6151a5d561e42d7fffe61e222684050099a19e0cc683ddac68f485dcc16af6b2
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        IF NOT (UPDATE([ID]) OR UPDATE([PersonID]))
            RETURN;
    END;

    DECLARE @AffectedKeys TABLE (SourceKey NVARCHAR(250) NOT NULL PRIMARY KEY);

    INSERT INTO @AffectedKeys (SourceKey)
    SELECT DISTINCT LOWER(CONVERT(NVARCHAR(36), src.[ID]))
    FROM (
        SELECT [ID] FROM deleted
        UNION ALL
        SELECT [ID] FROM inserted
    ) AS src;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN @AffectedKeys AS ak
        ON rag.[SourceRecordKey] = ak.SourceKey
    WHERE rag.[SourceEntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A'
      AND rag.[SourceKind] IN (N'Owner');

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            u.[EntityID],
            u.[RecordUUID],
            u.[RecordKey],
            u.[PrincipalType],
            u.[PrincipalID],
            CAST(MAX(CAST(u.[CanRead] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanUpdate] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanDelete] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[CanShare] AS TINYINT)) AS BIT),
            CAST(MAX(u.[MaxVisibilityTier]) AS TINYINT),
            CAST(MAX(CAST(u.[InheritUpHierarchy] AS TINYINT)) AS BIT),
            CAST(MAX(CAST(u.[PropagatesToLinked] AS TINYINT)) AS BIT),
            u.[SourceKind],
            u.[SourceEntityID],
            u.[SourceRecordKey],
            MAX(u.[ExpiresAt])
        FROM (
            SELECT
                CAST('A9038030-2DBD-48E1-9075-03ED5373B85A' AS UNIQUEIDENTIFIER) AS [EntityID],
                i.[ID] AS [RecordUUID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [RecordKey],
                CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
                TRY_CONVERT(UNIQUEIDENTIFIER, i.[PersonID]) AS [PrincipalID],
                CAST(1 AS BIT) AS [CanRead],
                CAST(1 AS BIT) AS [CanUpdate],
                CAST(0 AS BIT) AS [CanDelete],
                CAST(0 AS BIT) AS [CanShare],
                CAST(0 AS TINYINT) AS [MaxVisibilityTier],
                CAST(1 AS BIT) AS [InheritUpHierarchy],
                CAST(0 AS BIT) AS [PropagatesToLinked],
                CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
                CAST('A9038030-2DBD-48E1-9075-03ED5373B85A' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
                LOWER(CONVERT(NVARCHAR(36), i.[ID])) AS [SourceRecordKey],
                CAST(NULL AS DATETIMEOFFSET(7)) AS [ExpiresAt]
            FROM inserted AS i
            WHERE i.[ID] IS NOT NULL
  AND DATALENGTH(LOWER(CONVERT(NVARCHAR(36), i.[ID]))) > 0
  AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[PersonID]) IS NOT NULL
        ) AS u
        GROUP BY u.[EntityID], u.[RecordUUID], u.[RecordKey], u.[PrincipalType], u.[PrincipalID], u.[SourceKind], u.[SourceEntityID], u.[SourceRecordKey];
    END;
END;
GO

-- -----------------------------------------------------------------------------
-- 3b. Parent-Visibility-Aware CustomProjector Triggers (SourceKind = 'Projector')
-- -----------------------------------------------------------------------------
-- Strictly disjoint from declarative EntityAccessPolicy triggers (SourceKind IN
-- ('Owner','Organization','Team')) so mj rls reconcile --check-grants and
-- --rebuild-grants report zero drift and never overwrite Private visibility.
-- Each child trigger joins to the parent Task / Meeting / MeetingSeries row in
-- a single pass so MaxVisibilityTier and InheritUpHierarchy are exact on INSERT
-- and UPDATE with zero intra-statement drift.
GRANT SELECT ON [${flyway:defaultSchema}].[TaskAssignment] TO [mj_rls_trigger_exec];
GRANT SELECT ON [${flyway:defaultSchema}].[MeetingAttendee] TO [mj_rls_trigger_exec];
GRANT SELECT ON [${flyway:defaultSchema}].[MeetingSeriesAttendee] TO [mj_rls_trigger_exec];
GO

-- Clean up any legacy two-pass or declarative attendee triggers if present
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgMeetingAttendee_ProjectEntityAccessPolicy];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgMeetingSeriesAttendee_ProjectEntityAccessPolicy];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgTask_SyncPrivateAssignmentGrants];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgTaskAssignment_SyncPrivateVisibility];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgMeeting_SyncPrivateAttendeeGrants];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgMeetingAttendee_SyncPrivateVisibility];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgMeetingSeries_SyncPrivateAttendeeGrants];
DROP TRIGGER IF EXISTS [${flyway:defaultSchema}].[trgMeetingSeriesAttendee_SyncPrivateVisibility];
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgTaskAssignment_ProjectCustomGrants]
ON [${flyway:defaultSchema}].[TaskAssignment]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE([TaskID]) OR UPDATE([AssigneeEntityID]) OR UPDATE([AssigneeRecordID]))
        RETURN;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    WHERE rag.[SourceEntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52'
      AND rag.[SourceKind] = N'Projector'
      AND rag.[SourceRecordKey] IN (
          SELECT LOWER(CONVERT(NVARCHAR(36), [ID])) FROM deleted
          UNION
          SELECT LOWER(CONVERT(NVARCHAR(36), [ID])) FROM inserted
      );

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER),
            i.[TaskID],
            LOWER(CONVERT(NVARCHAR(36), i.[TaskID])),
            CASE
                WHEN i.[AssigneeEntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' THEN CAST(N'Person' AS NVARCHAR(50))
                ELSE CAST(N'User' AS NVARCHAR(50))
            END,
            TRY_CONVERT(UNIQUEIDENTIFIER, i.[AssigneeRecordID]),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN t.[Visibility] = N'Private' THEN 0 ELSE 1 END AS TINYINT),
            CAST(CASE WHEN t.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('DF98E700-1992-442B-B93E-E47379F2CA52' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), i.[ID])),
            CAST(NULL AS DATETIMEOFFSET(7))
        FROM inserted AS i
        INNER JOIN [${flyway:defaultSchema}].[Task] AS t ON t.[ID] = i.[TaskID]
        WHERE i.[AssigneeEntityID] IN ('7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'E1238F34-2837-EF11-86D4-6045BDEE16E6')
          AND TRY_CONVERT(UNIQUEIDENTIFIER, i.[AssigneeRecordID]) IS NOT NULL;
    END;
END;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgTask_SyncProjectorAssigneeGrants]
ON [${flyway:defaultSchema}].[Task]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([Visibility])
        RETURN;

    UPDATE rag
       SET rag.[InheritUpHierarchy] = CASE WHEN i.[Visibility] = N'Private' THEN CAST(0 AS BIT) ELSE CAST(1 AS BIT) END,
           rag.[MaxVisibilityTier] = CASE WHEN i.[Visibility] = N'Private' THEN CAST(0 AS TINYINT) ELSE CAST(1 AS TINYINT) END
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN inserted AS i ON i.[ID] = rag.[RecordUUID]
    INNER JOIN deleted AS d ON d.[ID] = i.[ID]
    WHERE rag.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
      AND rag.[SourceEntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52'
      AND rag.[SourceKind] = N'Projector'
      AND i.[Visibility] <> d.[Visibility];
END;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgMeetingAttendee_ProjectCustomGrants]
ON [${flyway:defaultSchema}].[MeetingAttendee]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE([MeetingID]) OR UPDATE([PersonID]) OR UPDATE([UserID]))
        RETURN;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    WHERE rag.[SourceEntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'
      AND rag.[SourceKind] = N'Projector'
      AND rag.[SourceRecordKey] IN (
          SELECT LOWER(CONVERT(NVARCHAR(36), [ID])) FROM deleted
          UNION
          SELECT LOWER(CONVERT(NVARCHAR(36), [ID])) FROM inserted
      );

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            i.[MeetingID],
            LOWER(CONVERT(NVARCHAR(36), i.[MeetingID])),
            CAST(N'Person' AS NVARCHAR(50)),
            i.[PersonID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('87EF481F-8E24-4863-B5DE-1E31B17E89F3' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), i.[ID])),
            CAST(NULL AS DATETIMEOFFSET(7))
        FROM inserted AS i
        INNER JOIN [${flyway:defaultSchema}].[Meeting] AS m ON m.[ID] = i.[MeetingID]
        WHERE i.[PersonID] IS NOT NULL

        UNION ALL

        SELECT
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            i.[MeetingID],
            LOWER(CONVERT(NVARCHAR(36), i.[MeetingID])),
            CAST(N'User' AS NVARCHAR(50)),
            i.[UserID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('87EF481F-8E24-4863-B5DE-1E31B17E89F3' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), i.[ID])),
            CAST(NULL AS DATETIMEOFFSET(7))
        FROM inserted AS i
        INNER JOIN [${flyway:defaultSchema}].[Meeting] AS m ON m.[ID] = i.[MeetingID]
        WHERE i.[UserID] IS NOT NULL;
    END;
END;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgMeeting_SyncProjectorAttendeeGrants]
ON [${flyway:defaultSchema}].[Meeting]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([Visibility])
        RETURN;

    UPDATE rag
       SET rag.[InheritUpHierarchy] = CASE WHEN i.[Visibility] = N'Private' THEN CAST(0 AS BIT) ELSE CAST(1 AS BIT) END,
           rag.[MaxVisibilityTier] = CASE WHEN i.[Visibility] = N'Private' THEN CAST(0 AS TINYINT) ELSE CAST(2 AS TINYINT) END
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN inserted AS i ON i.[ID] = rag.[RecordUUID]
    INNER JOIN deleted AS d ON d.[ID] = i.[ID]
    WHERE rag.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
      AND rag.[SourceEntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3'
      AND rag.[SourceKind] = N'Projector'
      AND i.[Visibility] <> d.[Visibility];
END;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgMeetingSeriesAttendee_ProjectCustomGrants]
ON [${flyway:defaultSchema}].[MeetingSeriesAttendee]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
        RETURN;

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE([SeriesID]) OR UPDATE([PersonID]) OR UPDATE([UserID]))
        RETURN;

    DELETE rag
    FROM [__mj].[RecordAccessGrant] AS rag
    WHERE rag.[SourceEntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62'
      AND rag.[SourceKind] = N'Projector'
      AND rag.[SourceRecordKey] IN (
          SELECT LOWER(CONVERT(NVARCHAR(36), [ID])) FROM deleted
          UNION
          SELECT LOWER(CONVERT(NVARCHAR(36), [ID])) FROM inserted
      );

    IF EXISTS (SELECT 1 FROM inserted)
    BEGIN
        INSERT INTO [__mj].[RecordAccessGrant]
            ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
             [CanRead], [CanUpdate], [CanDelete], [CanShare],
             [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
             [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
        SELECT
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            i.[SeriesID],
            LOWER(CONVERT(NVARCHAR(36), i.[SeriesID])),
            CAST(N'Person' AS NVARCHAR(50)),
            i.[PersonID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('E4283E35-10E3-41AC-AA30-D28890A55D62' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), i.[ID])),
            CAST(NULL AS DATETIMEOFFSET(7))
        FROM inserted AS i
        INNER JOIN [${flyway:defaultSchema}].[MeetingSeries] AS ms ON ms.[ID] = i.[SeriesID]
        WHERE i.[PersonID] IS NOT NULL

        UNION ALL

        SELECT
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            i.[SeriesID],
            LOWER(CONVERT(NVARCHAR(36), i.[SeriesID])),
            CAST(N'User' AS NVARCHAR(50)),
            i.[UserID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('E4283E35-10E3-41AC-AA30-D28890A55D62' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), i.[ID])),
            CAST(NULL AS DATETIMEOFFSET(7))
        FROM inserted AS i
        INNER JOIN [${flyway:defaultSchema}].[MeetingSeries] AS ms ON ms.[ID] = i.[SeriesID]
        WHERE i.[UserID] IS NOT NULL;
    END;
END;
GO

SET ANSI_NULLS ON;
GO
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgMeetingSeries_SyncProjectorAttendeeGrants]
ON [${flyway:defaultSchema}].[MeetingSeries]
WITH EXECUTE AS N'mj_rls_trigger_exec'
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([Visibility])
        RETURN;

    UPDATE rag
       SET rag.[InheritUpHierarchy] = CASE WHEN i.[Visibility] = N'Private' THEN CAST(0 AS BIT) ELSE CAST(1 AS BIT) END,
           rag.[MaxVisibilityTier] = CASE WHEN i.[Visibility] = N'Private' THEN CAST(0 AS TINYINT) ELSE CAST(2 AS TINYINT) END
    FROM [__mj].[RecordAccessGrant] AS rag
    INNER JOIN inserted AS i ON i.[ID] = rag.[RecordUUID]
    INNER JOIN deleted AS d ON d.[ID] = i.[ID]
    WHERE rag.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28'
      AND rag.[SourceEntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62'
      AND rag.[SourceKind] = N'Projector'
      AND i.[Visibility] <> d.[Visibility];
END;
GO

-- -----------------------------------------------------------------------------
-- 4. Atomic Backfill-Before-Flip (Single Transaction)
-- -----------------------------------------------------------------------------
BEGIN TRY
    BEGIN TRANSACTION;

    -- 4a. Backfill Task Containment closure (honoring Visibility <> 'Private' cutoff)
    DELETE FROM [__mj].[RecordHierarchyClosure]
    WHERE [EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466'
      AND [InheritanceScope] = N'Containment';

    ;WITH TaskClosureCTE AS (
        SELECT
            t.[ID] AS [AncestorUUID],
            t.[ID] AS [DescendantUUID],
            0 AS [Depth]
        FROM [${flyway:defaultSchema}].[Task] AS t
        UNION ALL
        SELECT
            c.[AncestorUUID],
            ch.[ID] AS [DescendantUUID],
            c.[Depth] + 1 AS [Depth]
        FROM TaskClosureCTE AS c
        INNER JOIN [${flyway:defaultSchema}].[Task] AS ch
            ON ch.[ParentID] = c.[DescendantUUID]
        WHERE ch.[Visibility] <> N'Private'
          AND ch.[ID] <> c.[AncestorUUID]
          AND c.[Depth] < 32
    )
    INSERT INTO [__mj].[RecordHierarchyClosure]
        ([EntityID], [AncestorUUID], [DescendantUUID], [AncestorKey], [DescendantKey], [Depth], [InheritanceScope])
    SELECT
        CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER),
        [AncestorUUID],
        [DescendantUUID],
        LOWER(CONVERT(NVARCHAR(36), [AncestorUUID])),
        LOWER(CONVERT(NVARCHAR(36), [DescendantUUID])),
        MIN([Depth]),
        N'Containment'
    FROM TaskClosureCTE
    GROUP BY [AncestorUUID], [DescendantUUID]
    OPTION (MAXRECURSION 64);

    -- 4b. Backfill RecordAccessGrant across Tasks, Meetings, Meeting Series, and Work Reports
    DELETE FROM [__mj].[RecordAccessGrant]
    WHERE [SourceEntityID] IN (
        'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466',
        'DF98E700-1992-442B-B93E-E47379F2CA52',
        'D8B37817-4EB1-414C-9273-5977AB80DB63',
        '87EF481F-8E24-4863-B5DE-1E31B17E89F3',
        '02B53C81-832E-428A-8CE8-493189EE4B28',
        'E4283E35-10E3-41AC-AA30-D28890A55D62',
        'A9038030-2DBD-48E1-9075-03ED5373B85A'
    );

    INSERT INTO [__mj].[RecordAccessGrant]
        ([EntityID], [RecordUUID], [RecordKey], [PrincipalType], [PrincipalID],
         [CanRead], [CanUpdate], [CanDelete], [CanShare],
         [MaxVisibilityTier], [InheritUpHierarchy], [PropagatesToLinked],
         [SourceKind], [SourceEntityID], [SourceRecordKey], [ExpiresAt])
    SELECT
        u.[EntityID],
        u.[RecordUUID],
        u.[RecordKey],
        u.[PrincipalType],
        u.[PrincipalID],
        CAST(MAX(CAST(u.[CanRead] AS TINYINT)) AS BIT),
        CAST(MAX(CAST(u.[CanUpdate] AS TINYINT)) AS BIT),
        CAST(MAX(CAST(u.[CanDelete] AS TINYINT)) AS BIT),
        CAST(MAX(CAST(u.[CanShare] AS TINYINT)) AS BIT),
        CAST(MAX(u.[MaxVisibilityTier]) AS TINYINT),
        CAST(MAX(CAST(u.[InheritUpHierarchy] AS TINYINT)) AS BIT),
        CAST(MAX(CAST(u.[PropagatesToLinked] AS TINYINT)) AS BIT),
        u.[SourceKind],
        u.[SourceEntityID],
        u.[SourceRecordKey],
        CAST(NULL AS DATETIMEOFFSET(7))
    FROM (
        -- Task: Creator (Owner)
        SELECT
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [EntityID],
            t.[ID] AS [RecordUUID],
            LOWER(CONVERT(NVARCHAR(36), t.[ID])) AS [RecordKey],
            CAST(N'Person' AS NVARCHAR(50)) AS [PrincipalType],
            t.[CreatedByPersonID] AS [PrincipalID],
            CAST(1 AS BIT) AS [CanRead],
            CAST(1 AS BIT) AS [CanUpdate],
            CAST(1 AS BIT) AS [CanDelete],
            CAST(1 AS BIT) AS [CanShare],
            CAST(CASE WHEN t.[Visibility] = N'Private' THEN 0 ELSE 1 END AS TINYINT) AS [MaxVisibilityTier],
            CAST(CASE WHEN t.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT) AS [InheritUpHierarchy],
            CAST(1 AS BIT) AS [PropagatesToLinked],
            CAST(N'Owner' AS NVARCHAR(30)) AS [SourceKind],
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER) AS [SourceEntityID],
            LOWER(CONVERT(NVARCHAR(36), t.[ID])) AS [SourceRecordKey]
        FROM [${flyway:defaultSchema}].[Task] AS t
        WHERE t.[CreatedByPersonID] IS NOT NULL

        UNION ALL

        -- Task: Organization Scope (Organization)
        SELECT
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER),
            t.[ID],
            LOWER(CONVERT(NVARCHAR(36), t.[ID])),
            CAST(N'Organization' AS NVARCHAR(50)),
            t.[OrganizationID],
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(1 AS TINYINT),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(N'Organization' AS NVARCHAR(30)),
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), t.[ID]))
        FROM [${flyway:defaultSchema}].[Task] AS t
        WHERE t.[Visibility] = N'Organization'
          AND t.[OrganizationID] IS NOT NULL

        UNION ALL

        -- TaskAssignment: People / Users (CustomProjector -> SourceKind='Projector')
        SELECT
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER),
            ta.[TaskID],
            LOWER(CONVERT(NVARCHAR(36), ta.[TaskID])),
            CAST(CASE WHEN ta.[AssigneeEntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' THEN N'Person' ELSE N'User' END AS NVARCHAR(50)),
            TRY_CONVERT(UNIQUEIDENTIFIER, ta.[AssigneeRecordID]),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN t.[Visibility] = N'Private' THEN 0 ELSE 1 END AS TINYINT),
            CAST(CASE WHEN t.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('DF98E700-1992-442B-B93E-E47379F2CA52' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), ta.[ID]))
        FROM [${flyway:defaultSchema}].[TaskAssignment] AS ta
        INNER JOIN [${flyway:defaultSchema}].[Task] AS t ON t.[ID] = ta.[TaskID]
        WHERE ta.[AssigneeEntityID] IN ('7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'E1238F34-2837-EF11-86D4-6045BDEE16E6')
          AND TRY_CONVERT(UNIQUEIDENTIFIER, ta.[AssigneeRecordID]) IS NOT NULL

        UNION ALL

        -- TaskAssignment: Roles (Declarative TeamJoin -> SourceKind='Team', InheritUpHierarchy=0)
        SELECT
            CAST('B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AS UNIQUEIDENTIFIER),
            ta.[TaskID],
            LOWER(CONVERT(NVARCHAR(36), ta.[TaskID])),
            CAST(N'Role' AS NVARCHAR(50)),
            TRY_CONVERT(UNIQUEIDENTIFIER, ta.[AssigneeRecordID]),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(1 AS TINYINT),
            CAST(0 AS BIT),
            CAST(1 AS BIT),
            CAST(N'Team' AS NVARCHAR(30)),
            CAST('DF98E700-1992-442B-B93E-E47379F2CA52' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), ta.[ID]))
        FROM [${flyway:defaultSchema}].[TaskAssignment] AS ta
        WHERE ta.[AssigneeEntityID] = 'DA238F34-2837-EF11-86D4-6045BDEE16E6'
          AND TRY_CONVERT(UNIQUEIDENTIFIER, ta.[AssigneeRecordID]) IS NOT NULL

        UNION ALL

        -- Meeting: Organizer (Owner)
        SELECT
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            m.[ID],
            LOWER(CONVERT(NVARCHAR(36), m.[ID])),
            CAST(N'Person' AS NVARCHAR(50)),
            m.[OrganizerPersonID],
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Owner' AS NVARCHAR(30)),
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), m.[ID]))
        FROM [${flyway:defaultSchema}].[Meeting] AS m
        WHERE m.[OrganizerPersonID] IS NOT NULL

        UNION ALL

        -- Meeting: Creator (Owner)
        SELECT
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            m.[ID],
            LOWER(CONVERT(NVARCHAR(36), m.[ID])),
            CAST(N'Person' AS NVARCHAR(50)),
            m.[CreatedByPersonID],
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Owner' AS NVARCHAR(30)),
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), m.[ID]))
        FROM [${flyway:defaultSchema}].[Meeting] AS m
        WHERE m.[CreatedByPersonID] IS NOT NULL

        UNION ALL

        -- MeetingAttendee: Person (CustomProjector -> SourceKind='Projector')
        SELECT
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            ma.[MeetingID],
            LOWER(CONVERT(NVARCHAR(36), ma.[MeetingID])),
            CAST(N'Person' AS NVARCHAR(50)),
            ma.[PersonID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('87EF481F-8E24-4863-B5DE-1E31B17E89F3' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), ma.[ID]))
        FROM [${flyway:defaultSchema}].[MeetingAttendee] AS ma
        INNER JOIN [${flyway:defaultSchema}].[Meeting] AS m ON m.[ID] = ma.[MeetingID]
        WHERE ma.[PersonID] IS NOT NULL

        UNION ALL

        -- MeetingAttendee: User (CustomProjector -> SourceKind='Projector')
        SELECT
            CAST('D8B37817-4EB1-414C-9273-5977AB80DB63' AS UNIQUEIDENTIFIER),
            ma.[MeetingID],
            LOWER(CONVERT(NVARCHAR(36), ma.[MeetingID])),
            CAST(N'User' AS NVARCHAR(50)),
            ma.[UserID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN m.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('87EF481F-8E24-4863-B5DE-1E31B17E89F3' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), ma.[ID]))
        FROM [${flyway:defaultSchema}].[MeetingAttendee] AS ma
        INNER JOIN [${flyway:defaultSchema}].[Meeting] AS m ON m.[ID] = ma.[MeetingID]
        WHERE ma.[UserID] IS NOT NULL

        UNION ALL

        -- MeetingSeries: Organizer (Owner)
        SELECT
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            ms.[ID],
            LOWER(CONVERT(NVARCHAR(36), ms.[ID])),
            CAST(N'Person' AS NVARCHAR(50)),
            ms.[OrganizerPersonID],
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Owner' AS NVARCHAR(30)),
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), ms.[ID]))
        FROM [${flyway:defaultSchema}].[MeetingSeries] AS ms
        WHERE ms.[OrganizerPersonID] IS NOT NULL

        UNION ALL

        -- MeetingSeries: Creator (Owner)
        SELECT
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            ms.[ID],
            LOWER(CONVERT(NVARCHAR(36), ms.[ID])),
            CAST(N'Person' AS NVARCHAR(50)),
            ms.[CreatedByPersonID],
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Owner' AS NVARCHAR(30)),
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), ms.[ID]))
        FROM [${flyway:defaultSchema}].[MeetingSeries] AS ms
        WHERE ms.[CreatedByPersonID] IS NOT NULL

        UNION ALL

        -- MeetingSeriesAttendee: Person (CustomProjector -> SourceKind='Projector')
        SELECT
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            msa.[SeriesID],
            LOWER(CONVERT(NVARCHAR(36), msa.[SeriesID])),
            CAST(N'Person' AS NVARCHAR(50)),
            msa.[PersonID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('E4283E35-10E3-41AC-AA30-D28890A55D62' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), msa.[ID]))
        FROM [${flyway:defaultSchema}].[MeetingSeriesAttendee] AS msa
        INNER JOIN [${flyway:defaultSchema}].[MeetingSeries] AS ms ON ms.[ID] = msa.[SeriesID]
        WHERE msa.[PersonID] IS NOT NULL

        UNION ALL

        -- MeetingSeriesAttendee: User (CustomProjector -> SourceKind='Projector')
        SELECT
            CAST('02B53C81-832E-428A-8CE8-493189EE4B28' AS UNIQUEIDENTIFIER),
            msa.[SeriesID],
            LOWER(CONVERT(NVARCHAR(36), msa.[SeriesID])),
            CAST(N'User' AS NVARCHAR(50)),
            msa.[UserID],
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 2 END AS TINYINT),
            CAST(CASE WHEN ms.[Visibility] = N'Private' THEN 0 ELSE 1 END AS BIT),
            CAST(1 AS BIT),
            CAST(N'Projector' AS NVARCHAR(30)),
            CAST('E4283E35-10E3-41AC-AA30-D28890A55D62' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), msa.[ID]))
        FROM [${flyway:defaultSchema}].[MeetingSeriesAttendee] AS msa
        INNER JOIN [${flyway:defaultSchema}].[MeetingSeries] AS ms ON ms.[ID] = msa.[SeriesID]
        WHERE msa.[UserID] IS NOT NULL

        UNION ALL

        -- WorkReport: Author (Owner)
        SELECT
            CAST('A9038030-2DBD-48E1-9075-03ED5373B85A' AS UNIQUEIDENTIFIER),
            wr.[ID],
            LOWER(CONVERT(NVARCHAR(36), wr.[ID])),
            CAST(N'Person' AS NVARCHAR(50)),
            wr.[PersonID],
            CAST(1 AS BIT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS BIT),
            CAST(0 AS TINYINT),
            CAST(1 AS BIT),
            CAST(0 AS BIT),
            CAST(N'Owner' AS NVARCHAR(30)),
            CAST('A9038030-2DBD-48E1-9075-03ED5373B85A' AS UNIQUEIDENTIFIER),
            LOWER(CONVERT(NVARCHAR(36), wr.[ID]))
        FROM [${flyway:defaultSchema}].[WorkReport] AS wr
        WHERE wr.[PersonID] IS NOT NULL
    ) AS u
    GROUP BY u.[EntityID], u.[RecordUUID], u.[RecordKey], u.[PrincipalType], u.[PrincipalID], u.[SourceKind], u.[SourceEntityID], u.[SourceRecordKey];

    -- 4c. Atomic Model Flip (strictly AFTER backfill completes in the same transaction)
    UPDATE [__mj].[Entity]
       SET [HasContainmentClosure] = 1
     WHERE [ID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466';

    UPDATE [__mj].[Entity]
       SET [RecordAccessModel] = N'RecordGrant'
     WHERE [Name] IN (
        N'MJ_BizApps_Tasks: Tasks',
        N'MJ_BizApps_Tasks: Task Assignments',
        N'MJ_BizApps_Tasks: Task Comments',
        N'MJ_BizApps_Tasks: Task Check Ins',
        N'MJ_BizApps_Tasks: Task Links',
        N'MJ_BizApps_Tasks: Task Activities',
        N'MJ_BizApps_Tasks: Task Decisions',
        N'MJ_BizApps_Tasks: Task Dependencies',
        N'MJ_BizApps_Tasks: Task Tag Links',
        N'MJ_BizApps_Tasks: Task Risk Assessments',
        N'MJ_BizApps_Tasks: Task Agent Runs',
        N'MJ_BizApps_Tasks: Task Notification Logs',
        N'MJ_BizApps_Tasks: Task Time Entries',
        N'MJ_BizApps_Tasks: Task Timers',
        N'MJ_BizApps_Tasks: Meetings',
        N'MJ_BizApps_Tasks: Meeting Series',
        N'MJ_BizApps_Tasks: Meeting Attendees',
        N'MJ_BizApps_Tasks: Meeting Series Attendees',
        N'MJ_BizApps_Tasks: Meeting Agenda Items',
        N'MJ_BizApps_Tasks: Meeting Notes',
        N'MJ_BizApps_Tasks: Meeting Decisions',
        N'MJ_BizApps_Tasks: Meeting Links',
        N'MJ_BizApps_Tasks: Meeting Transcripts',
        N'MJ_BizApps_Tasks: Work Reports',
        N'MJ_BizApps_Tasks: Work Report Items'
     );

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

