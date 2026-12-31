-- =============================================================================
-- BizAppsTasks: Canonical Meeting Spine & Declarative IS-A Subtypes
--
-- Strictly additive migration (PUBLISH_NO_BREAK_POLICY.md):
-- 1. Adds correlation columns onto [${flyway:defaultSchema}].[Meeting]:
--      - [CoreMeetingID] UNIQUEIDENTIFIER NULL (correlates with MJ Core Meeting / MJ Meet)
--      - [SchedulingBookingID] UNIQUEIDENTIFIER NULL (correlates with MJ Scheduling /book)
--      - [ICalUID] NVARCHAR(255) NULL (lowercase RFC 5545 UID for cross-mailbox & CRM dedup)
--    plus filtered non-clustered indexes for O(log N) correlation lookups.
-- 2. Adds [ExtensionEntity] NVARCHAR(255) NULL onto [${flyway:defaultSchema}].[MeetingType]
--    so downstream vertical apps (Committees, Planning, Events, etc.) declare disjoint IS-A
--    Meeting subtypes via MJ's declarative SubtypeSelector (TypeID.ExtensionEntity), achieving
--    exact parity with TaskType.ExtensionEntity.
--
-- The deterministic PostgreSQL counterpart lives under migrations-pg/.
-- =============================================================================

IF COL_LENGTH('[${flyway:defaultSchema}].[Meeting]', 'CoreMeetingID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting] ADD
        [CoreMeetingID] UNIQUEIDENTIFIER NULL;
END
GO

IF COL_LENGTH('[${flyway:defaultSchema}].[Meeting]', 'SchedulingBookingID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting] ADD
        [SchedulingBookingID] UNIQUEIDENTIFIER NULL;
END
GO

IF COL_LENGTH('[${flyway:defaultSchema}].[Meeting]', 'ICalUID') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting] ADD
        [ICalUID] NVARCHAR(255) NULL;
END
GO

IF COL_LENGTH('[${flyway:defaultSchema}].[MeetingType]', 'ExtensionEntity') IS NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[MeetingType] ADD
        [ExtensionEntity] NVARCHAR(255) NULL;
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_Meeting_CoreMeetingID'
      AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Meeting_CoreMeetingID]
        ON [${flyway:defaultSchema}].[Meeting] ([CoreMeetingID])
        WHERE [CoreMeetingID] IS NOT NULL;
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'UX_Meeting_SchedulingBookingID'
      AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX [UX_Meeting_SchedulingBookingID]
        ON [${flyway:defaultSchema}].[Meeting] ([SchedulingBookingID])
        WHERE [SchedulingBookingID] IS NOT NULL;
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_Meeting_ICalUID'
      AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    CREATE NONCLUSTERED INDEX [IX_Meeting_ICalUID]
        ON [${flyway:defaultSchema}].[Meeting] ([ICalUID], [StartsAt])
        WHERE [ICalUID] IS NOT NULL;
END
GO

-- Extended properties (MS_Description)
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
    INNER JOIN sys.tables t ON c.object_id = t.object_id
    INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = '${flyway:defaultSchema}' AND t.name = 'Meeting' AND c.name = 'CoreMeetingID' AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Optional correlation UUID linking this canonical BizApps Tasks meeting to an MJ Core Meeting (MJ Meet) session record.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'Meeting',
        @level2type = N'COLUMN', @level2name = N'CoreMeetingID';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
    INNER JOIN sys.tables t ON c.object_id = t.object_id
    INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = '${flyway:defaultSchema}' AND t.name = 'Meeting' AND c.name = 'SchedulingBookingID' AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Optional correlation UUID linking this meeting to the MJ Scheduling (/book) booking record that originated it for idempotent booking-to-meeting sync.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'Meeting',
        @level2type = N'COLUMN', @level2name = N'SchedulingBookingID';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
    INNER JOIN sys.tables t ON c.object_id = t.object_id
    INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = '${flyway:defaultSchema}' AND t.name = 'Meeting' AND c.name = 'ICalUID' AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Lowercase RFC 5545 iCalendar UID (or deterministic hash-keyed form when longer than 255 characters) for cross-mailbox deduplication and CRM Activity timeline correlation.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'Meeting',
        @level2type = N'COLUMN', @level2name = N'ICalUID';
END
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    INNER JOIN sys.columns c ON ep.major_id = c.object_id AND ep.minor_id = c.column_id
    INNER JOIN sys.tables t ON c.object_id = t.object_id
    INNER JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = '${flyway:defaultSchema}' AND t.name = 'MeetingType' AND c.name = 'ExtensionEntity' AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Optional MemberJunction entity name (e.g. MJ_BizApps_Committees: Meeting Governance) declaring the disjoint IS-A subtype automatically ensured when a Meeting uses this MeetingType.',
        @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
        @level1type = N'TABLE', @level1name = N'MeetingType',
        @level2type = N'COLUMN', @level2name = N'ExtensionEntity';
END
GO
























































-- CODE GEN RUN
-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

/* SQL text to update existing entities from schema */
EXEC [${mjSchema}].[spUpdateExistingEntitiesFromSchema] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to insert 4 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3f270158-abfc-4de1-aa11-7d44ee6cdadc' OR (EntityID = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND Name = 'CoreMeetingID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID], [EntityID], [Sequence], [Name], [DisplayName], [Description],
            [AutoUpdateDescription], [Type], [Length], [Precision], [Scale],
            [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI],
            [IsVirtual], [IsComputed], [RelatedEntityID], [RelatedEntityFieldName],
            [IsNameField], [IncludeInUserSearchAPI], [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView], [IsPrimaryKey], [IsUnique], [RelatedEntityDisplayType],
            [__mj_CreatedAt], [__mj_UpdatedAt]
         )
         VALUES
         (
            '3f270158-abfc-4de1-aa11-7d44ee6cdadc',
            'd8b37817-4eb1-414c-9273-5977ab80db63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63'),
            'CoreMeetingID',
            'Core Meeting ID',
            N'Optional correlation UUID linking this canonical BizApps Tasks meeting to an MJ Core Meeting (MJ Meet) session record.',
            0, 'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 1, 0, 0, NULL, NULL, 0, 0, 0, 0, 0, 0, 'Search',
            GETUTCDATE(), GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '27164f8c-5199-4e5e-8c21-84e129e83c73' OR (EntityID = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND Name = 'SchedulingBookingID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID], [EntityID], [Sequence], [Name], [DisplayName], [Description],
            [AutoUpdateDescription], [Type], [Length], [Precision], [Scale],
            [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI],
            [IsVirtual], [IsComputed], [RelatedEntityID], [RelatedEntityFieldName],
            [IsNameField], [IncludeInUserSearchAPI], [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView], [IsPrimaryKey], [IsUnique], [RelatedEntityDisplayType],
            [__mj_CreatedAt], [__mj_UpdatedAt]
         )
         VALUES
         (
            '27164f8c-5199-4e5e-8c21-84e129e83c73',
            'd8b37817-4eb1-414c-9273-5977ab80db63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63'),
            'SchedulingBookingID',
            'Scheduling Booking ID',
            N'Optional correlation UUID linking this meeting to the MJ Scheduling (/book) booking record that originated it for idempotent booking-to-meeting sync.',
            0, 'uniqueidentifier', 16, 0, 0, 1, NULL, 0, 1, 0, 0, NULL, NULL, 0, 0, 0, 0, 0, 0, 'Search',
            GETUTCDATE(), GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e63a9022-9d05-4dd7-b52e-b6d71c61d875' OR (EntityID = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND Name = 'ICalUID')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID], [EntityID], [Sequence], [Name], [DisplayName], [Description],
            [AutoUpdateDescription], [Type], [Length], [Precision], [Scale],
            [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI],
            [IsVirtual], [IsComputed], [RelatedEntityID], [RelatedEntityFieldName],
            [IsNameField], [IncludeInUserSearchAPI], [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView], [IsPrimaryKey], [IsUnique], [RelatedEntityDisplayType],
            [__mj_CreatedAt], [__mj_UpdatedAt]
         )
         VALUES
         (
            'e63a9022-9d05-4dd7-b52e-b6d71c61d875',
            'd8b37817-4eb1-414c-9273-5977ab80db63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63'),
            'ICalUID',
            'ICal UID',
            N'Lowercase RFC 5545 iCalendar UID (or deterministic hash-keyed form when longer than 255 characters) for cross-mailbox deduplication and CRM Activity timeline correlation.',
            0, 'nvarchar', 510, 0, 0, 1, NULL, 0, 1, 0, 0, NULL, NULL, 0, 0, 0, 0, 0, 0, 'Search',
            GETUTCDATE(), GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e68a057a-0bb2-4969-a4e5-06a852ee96c2' OR (EntityID = '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4' AND Name = 'ExtensionEntity')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID], [EntityID], [Sequence], [Name], [DisplayName], [Description],
            [AutoUpdateDescription], [Type], [Length], [Precision], [Scale],
            [AllowsNull], [DefaultValue], [AutoIncrement], [AllowUpdateAPI],
            [IsVirtual], [IsComputed], [RelatedEntityID], [RelatedEntityFieldName],
            [IsNameField], [IncludeInUserSearchAPI], [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView], [IsPrimaryKey], [IsUnique], [RelatedEntityDisplayType],
            [__mj_CreatedAt], [__mj_UpdatedAt]
         )
         VALUES
         (
            'e68a057a-0bb2-4969-a4e5-06a852ee96c2',
            '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4', -- Entity: MJ_BizApps_Tasks: Meeting Types
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '6aaf3feb-ac7f-4b1a-ac08-a9aa43ae5aa4'),
            'ExtensionEntity',
            'Extension Entity',
            N'Optional MemberJunction entity name (e.g. MJ_BizApps_Committees: Meeting Governance) declaring the disjoint IS-A subtype automatically ensured when a Meeting uses this MeetingType.',
            0, 'nvarchar', 510, 0, 0, 1, NULL, 0, 1, 0, 0, NULL, NULL, 0, 0, 0, 0, 0, 0, 'Search',
            GETUTCDATE(), GETUTCDATE()
         )
      END;
GO

/* Register EntityIndex and EntityIndexField metadata for new filtered indexes */
IF OBJECT_ID('[${mjSchema}].[EntityIndex]', 'U') IS NOT NULL
BEGIN
    INSERT INTO [${mjSchema}].[EntityIndex]
        ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description])
    SELECT '354d392e-27c4-458e-9e00-62ed63f13bb5', 'd8b37817-4eb1-414c-9273-5977ab80db63', 'IX_Meeting_CoreMeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([CoreMeetingID] IS NOT NULL)', 0, 'Database', 'Active', 'Lookup index correlating canonical BizApps Tasks meetings with MJ Core Meetings.'
    WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] WHERE [EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND [Name] = 'IX_Meeting_CoreMeetingID');

    INSERT INTO [${mjSchema}].[EntityIndex]
        ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description])
    SELECT '2e37e832-d004-45b5-8261-de2d36936ba6', 'd8b37817-4eb1-414c-9273-5977ab80db63', 'UX_Meeting_SchedulingBookingID', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([SchedulingBookingID] IS NOT NULL)', 0, 'Database', 'Active', 'Unique filtered index correlating canonical BizApps Tasks meetings 1:1 with MJ Scheduling bookings.'
    WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] WHERE [EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND [Name] = 'UX_Meeting_SchedulingBookingID');

    INSERT INTO [${mjSchema}].[EntityIndex]
        ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description])
    SELECT '27be51f6-7219-4002-b506-3e536d30304e', 'd8b37817-4eb1-414c-9273-5977ab80db63', 'IX_Meeting_ICalUID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ICalUID] IS NOT NULL)', 0, 'Database', 'Active', 'Lookup index correlating canonical BizApps Tasks meetings by lowercase RFC 5545 ICalUID and start timestamp.'
    WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] WHERE [EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND [Name] = 'IX_Meeting_ICalUID');
END
GO

IF OBJECT_ID('[${mjSchema}].[EntityIndexField]', 'U') IS NOT NULL
BEGIN
    INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection])
    SELECT '23b83fae-6772-4942-9238-04e6e2dac528', ei.[ID], ef.[ID], NULL, 1, 'Key', 'ASC'
    FROM [${mjSchema}].[EntityIndex] ei
    INNER JOIN [${mjSchema}].[EntityField] ef ON ef.[EntityID] = ei.[EntityID] AND ef.[Name] = 'CoreMeetingID'
    WHERE ei.[EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei.[Name] = 'IX_Meeting_CoreMeetingID'
      AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] f WHERE f.[EntityIndexID] = ei.[ID] AND f.[Sequence] = 1);

    INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection])
    SELECT '02505367-51ab-40f9-bb08-901503c3ef2e', ei.[ID], ef.[ID], NULL, 1, 'Key', 'ASC'
    FROM [${mjSchema}].[EntityIndex] ei
    INNER JOIN [${mjSchema}].[EntityField] ef ON ef.[EntityID] = ei.[EntityID] AND ef.[Name] = 'SchedulingBookingID'
    WHERE ei.[EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei.[Name] = 'UX_Meeting_SchedulingBookingID'
      AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] f WHERE f.[EntityIndexID] = ei.[ID] AND f.[Sequence] = 1);

    INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection])
    SELECT '0276b8a8-02fa-447f-934b-01b0303ec10f', ei.[ID], ef.[ID], NULL, 1, 'Key', 'ASC'
    FROM [${mjSchema}].[EntityIndex] ei
    INNER JOIN [${mjSchema}].[EntityField] ef ON ef.[EntityID] = ei.[EntityID] AND ef.[Name] = 'ICalUID'
    WHERE ei.[EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei.[Name] = 'IX_Meeting_ICalUID'
      AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] f WHERE f.[EntityIndexID] = ei.[ID] AND f.[Sequence] = 1);

    INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection])
    SELECT 'a6f448e9-1896-41e0-8f0d-63c3a4f7822e', ei.[ID], ef.[ID], NULL, 2, 'Key', 'ASC'
    FROM [${mjSchema}].[EntityIndex] ei
    INNER JOIN [${mjSchema}].[EntityField] ef ON ef.[EntityID] = ei.[EntityID] AND ef.[Name] = 'StartsAt'
    WHERE ei.[EntityID] = 'd8b37817-4eb1-414c-9273-5977ab80db63' AND ei.[Name] = 'IX_Meeting_ICalUID'
      AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] f WHERE f.[EntityIndexID] = ei.[ID] AND f.[Sequence] = 2);
END
GO

/* Declarative IS-A SubtypeSelector on MJ_BizApps_Tasks: Meetings (matches Tasks) */
UPDATE [${mjSchema}].[Entity]
SET [SubtypeSelector] = N'{"Path": "TypeID.ExtensionEntity", "AutoEnsureOnSave": true, "OnSubtypeChange": "Replace", "FoldIntoForm": true}',
    [__mj_UpdatedAt] = GETUTCDATE()
WHERE [ID] = 'd8b37817-4eb1-414c-9273-5977ab80db63'
  AND ([SubtypeSelector] IS NULL OR [SubtypeSelector] = N'');
GO

/* Capture fresh-install objects BEFORE CREATE OR ALTER so existing GRANT/DENY/REVOKE decisions are NEVER overwritten (H-03) */
CREATE TABLE #FreshObjects ([ObjectName] SYSNAME NOT NULL PRIMARY KEY);
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwMeetingTypes]', N'V') IS NULL INSERT INTO #FreshObjects VALUES (N'vwMeetingTypes');
IF OBJECT_ID(N'[${flyway:defaultSchema}].[spCreateMeetingType]', N'P') IS NULL INSERT INTO #FreshObjects VALUES (N'spCreateMeetingType');
IF OBJECT_ID(N'[${flyway:defaultSchema}].[spUpdateMeetingType]', N'P') IS NULL INSERT INTO #FreshObjects VALUES (N'spUpdateMeetingType');
IF OBJECT_ID(N'[${flyway:defaultSchema}].[vwMeetings]', N'V') IS NULL INSERT INTO #FreshObjects VALUES (N'vwMeetings');
IF OBJECT_ID(N'[${flyway:defaultSchema}].[spCreateMeeting]', N'P') IS NULL INSERT INTO #FreshObjects VALUES (N'spCreateMeeting');
IF OBJECT_ID(N'[${flyway:defaultSchema}].[spUpdateMeeting]', N'P') IS NULL INSERT INTO #FreshObjects VALUES (N'spUpdateMeeting');
GO

/* Base View SQL for MJ_BizApps_Tasks: Meeting Types (CREATE OR ALTER preserves custom grants) */
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwMeetingTypes]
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
IF EXISTS (SELECT 1 FROM #FreshObjects WHERE [ObjectName] = N'vwMeetingTypes')
    GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingTypes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO

/* spCreate SQL for MJ_BizApps_Tasks: Meeting Types */
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingType]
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
    @DefaultMeetingProviderID uniqueidentifier = NULL,
    @ExtensionEntity_Clear bit = 0,
    @ExtensionEntity nvarchar(255) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        INSERT INTO [${flyway:defaultSchema}].[MeetingType]
            (
                [ID], [Name], [Code], [Description], [IconClass],
                [DefaultDurationMinutes], [DefaultLocationType], [DefaultVisibility],
                [AgendaTemplate], [NotesPromptID], [IsActive], [Sequence],
                [DefaultMeetingProviderID], [ExtensionEntity]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID, @Name, @Code,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, NULL) END,
                CASE WHEN @DefaultDurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DefaultDurationMinutes, NULL) END,
                CASE WHEN @DefaultLocationType_Clear = 1 THEN NULL ELSE ISNULL(@DefaultLocationType, NULL) END,
                CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, NULL) END,
                CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, NULL) END,
                CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, NULL) END,
                ISNULL(@IsActive, 1),
                ISNULL(@Sequence, 100),
                CASE WHEN @DefaultMeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultMeetingProviderID, NULL) END,
                CASE WHEN @ExtensionEntity_Clear = 1 THEN NULL ELSE ISNULL(@ExtensionEntity, NULL) END
            )
    END
    ELSE
    BEGIN
        INSERT INTO [${flyway:defaultSchema}].[MeetingType]
            (
                [Name], [Code], [Description], [IconClass],
                [DefaultDurationMinutes], [DefaultLocationType], [DefaultVisibility],
                [AgendaTemplate], [NotesPromptID], [IsActive], [Sequence],
                [DefaultMeetingProviderID], [ExtensionEntity]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Name, @Code,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, NULL) END,
                CASE WHEN @DefaultDurationMinutes_Clear = 1 THEN NULL ELSE ISNULL(@DefaultDurationMinutes, NULL) END,
                CASE WHEN @DefaultLocationType_Clear = 1 THEN NULL ELSE ISNULL(@DefaultLocationType, NULL) END,
                CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, NULL) END,
                CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, NULL) END,
                CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, NULL) END,
                ISNULL(@IsActive, 1),
                ISNULL(@Sequence, 100),
                CASE WHEN @DefaultMeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultMeetingProviderID, NULL) END,
                CASE WHEN @ExtensionEntity_Clear = 1 THEN NULL ELSE ISNULL(@ExtensionEntity, NULL) END
            )
    END
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingTypes] WHERE [ID] = @__mj_InsertedID
END
GO
IF EXISTS (SELECT 1 FROM #FreshObjects WHERE [ObjectName] = N'spCreateMeetingType')
    GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingType] TO [cdp_Developer], [cdp_Integration];
GO

/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Types */
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingType]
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
    @DefaultMeetingProviderID uniqueidentifier = NULL,
    @ExtensionEntity_Clear bit = 0,
    @ExtensionEntity nvarchar(255) = NULL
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
        [ExtensionEntity] = CASE WHEN @ExtensionEntity_Clear = 1 THEN NULL ELSE ISNULL(@ExtensionEntity, [ExtensionEntity]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    IF @@ROWCOUNT = 0
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingTypes] WHERE 1=0
    ELSE
        SELECT * FROM [${flyway:defaultSchema}].[vwMeetingTypes] WHERE [ID] = @ID
END
GO
IF EXISTS (SELECT 1 FROM #FreshObjects WHERE [ObjectName] = N'spUpdateMeetingType')
    GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingType] TO [cdp_Developer], [cdp_Integration];
GO

/* Base View SQL for MJ_BizApps_Tasks: Meetings (CREATE OR ALTER preserves custom grants) */
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwMeetings]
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
IF EXISTS (SELECT 1 FROM #FreshObjects WHERE [ObjectName] = N'vwMeetings')
    GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetings] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO

/* spCreate SQL for MJ_BizApps_Tasks: Meetings */
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateMeeting]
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
    @MeetingProviderID uniqueidentifier = NULL,
    @CoreMeetingID_Clear bit = 0,
    @CoreMeetingID uniqueidentifier = NULL,
    @SchedulingBookingID_Clear bit = 0,
    @SchedulingBookingID uniqueidentifier = NULL,
    @ICalUID_Clear bit = 0,
    @ICalUID nvarchar(255) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)
    DECLARE @NormICalUID nvarchar(255) = CASE WHEN @ICalUID_Clear = 1 THEN NULL ELSE NULLIF(TRANSLATE(TRIM(N' ' + NCHAR(9) + NCHAR(10) + NCHAR(13) FROM @ICalUID) COLLATE Latin1_General_BIN2, N'ABCDEFGHIJKLMNOPQRSTUVWXYZ' COLLATE Latin1_General_BIN2, N'abcdefghijklmnopqrstuvwxyz' COLLATE Latin1_General_BIN2) COLLATE DATABASE_DEFAULT, N'') END;

    IF @ID IS NOT NULL
    BEGIN
        INSERT INTO [${flyway:defaultSchema}].[Meeting]
            (
                [ID], [Name], [Description], [TypeID], [SeriesID], [OccurrenceStartsAt],
                [Status], [StartsAt], [EndsAt], [TimeZone], [LocationType], [Location],
                [VideoMeetingID], [VideoJoinURL], [DialInDetails], [OrganizerPersonID],
                [Visibility], [ActualStartedAt], [ActualEndedAt], [CancelledAt],
                [CancellationReason], [VideoRecordingURL], [CreatedByPersonID],
                [TranscriptFetchStatus], [TranscriptFetchAttempts], [TranscriptNextRetryAt],
                [TranscriptLastAttemptAt], [TranscriptLastError], [NotetakerSessionID],
                [MeetingProviderID], [CoreMeetingID], [SchedulingBookingID], [ICalUID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID, @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TypeID_Clear = 1 THEN NULL ELSE ISNULL(@TypeID, NULL) END,
                CASE WHEN @SeriesID_Clear = 1 THEN NULL ELSE ISNULL(@SeriesID, NULL) END,
                CASE WHEN @OccurrenceStartsAt_Clear = 1 THEN NULL ELSE ISNULL(@OccurrenceStartsAt, NULL) END,
                ISNULL(@Status, 'Scheduled'),
                @StartsAt, @EndsAt, @TimeZone,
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
                CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, NULL) END,
                CASE WHEN @CoreMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@CoreMeetingID, NULL) END,
                CASE WHEN @SchedulingBookingID_Clear = 1 THEN NULL ELSE ISNULL(@SchedulingBookingID, NULL) END,
                @NormICalUID
            )
    END
    ELSE
    BEGIN
        INSERT INTO [${flyway:defaultSchema}].[Meeting]
            (
                [Name], [Description], [TypeID], [SeriesID], [OccurrenceStartsAt],
                [Status], [StartsAt], [EndsAt], [TimeZone], [LocationType], [Location],
                [VideoMeetingID], [VideoJoinURL], [DialInDetails], [OrganizerPersonID],
                [Visibility], [ActualStartedAt], [ActualEndedAt], [CancelledAt],
                [CancellationReason], [VideoRecordingURL], [CreatedByPersonID],
                [TranscriptFetchStatus], [TranscriptFetchAttempts], [TranscriptNextRetryAt],
                [TranscriptLastAttemptAt], [TranscriptLastError], [NotetakerSessionID],
                [MeetingProviderID], [CoreMeetingID], [SchedulingBookingID], [ICalUID]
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
                @StartsAt, @EndsAt, @TimeZone,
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
                CASE WHEN @MeetingProviderID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingProviderID, NULL) END,
                CASE WHEN @CoreMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@CoreMeetingID, NULL) END,
                CASE WHEN @SchedulingBookingID_Clear = 1 THEN NULL ELSE ISNULL(@SchedulingBookingID, NULL) END,
                @NormICalUID
            )
    END
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetings] WHERE [ID] = @__mj_InsertedID
END
GO
IF EXISTS (SELECT 1 FROM #FreshObjects WHERE [ObjectName] = N'spCreateMeeting')
    GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] TO [cdp_UI];
GO

/* spUpdate SQL for MJ_BizApps_Tasks: Meetings */
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateMeeting]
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
    @MeetingProviderID uniqueidentifier = NULL,
    @CoreMeetingID_Clear bit = 0,
    @CoreMeetingID uniqueidentifier = NULL,
    @SchedulingBookingID_Clear bit = 0,
    @SchedulingBookingID uniqueidentifier = NULL,
    @ICalUID_Clear bit = 0,
    @ICalUID nvarchar(255) = NULL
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
        [CoreMeetingID] = CASE WHEN @CoreMeetingID_Clear = 1 THEN NULL ELSE ISNULL(@CoreMeetingID, [CoreMeetingID]) END,
        [SchedulingBookingID] = CASE WHEN @SchedulingBookingID_Clear = 1 THEN NULL ELSE ISNULL(@SchedulingBookingID, [SchedulingBookingID]) END,
        [ICalUID] = CASE WHEN @ICalUID_Clear = 1 THEN NULL ELSE ISNULL(NULLIF(TRANSLATE(TRIM(N' ' + NCHAR(9) + NCHAR(10) + NCHAR(13) FROM @ICalUID) COLLATE Latin1_General_BIN2, N'ABCDEFGHIJKLMNOPQRSTUVWXYZ' COLLATE Latin1_General_BIN2, N'abcdefghijklmnopqrstuvwxyz' COLLATE Latin1_General_BIN2) COLLATE DATABASE_DEFAULT, N''), [ICalUID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    IF @@ROWCOUNT = 0
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetings] WHERE 1=0
    ELSE
        SELECT * FROM [${flyway:defaultSchema}].[vwMeetings] WHERE [ID] = @ID
END
GO
IF EXISTS (SELECT 1 FROM #FreshObjects WHERE [ObjectName] = N'spUpdateMeeting')
    GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeeting] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO

DROP TABLE #FreshObjects;
GO
