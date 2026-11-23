/* SQL text to update existing entities from schema */
EXEC [${mjSchema}].[spUpdateExistingEntitiesFromSchema] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to insert 2 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '62841ca6-5e43-4157-b750-6caefe80f830' OR (EntityID = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND Name = 'HideAssigneeIdentity')) BEGIN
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
            '62841ca6-5e43-4157-b750-6caefe80f830',
            'DF98E700-1992-442B-B93E-E47379F2CA52', -- Entity: MJ_BizApps_Tasks: Task Assignments
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52'),
            'HideAssigneeIdentity',
            'Hide Assignee Identity',
            'When 1, readers who may not know who the assignee is (anyone but the assignee and the staff of the task''s organization) never read this assignment row; they see AssigneeLabel through Tasks.GetTaskAssignees instead.',
            'bit',
            1,
            1,
            0,
            0,
            '(0)',
            0,
            1,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4e9a3fff-fbd3-470b-b8aa-7aa9dbc901b4' OR (EntityID = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND Name = 'AssigneeLabel')) BEGIN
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
            '4e9a3fff-fbd3-470b-b8aa-7aa9dbc901b4',
            'DF98E700-1992-442B-B93E-E47379F2CA52', -- Entity: MJ_BizApps_Tasks: Task Assignments
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52'),
            'AssigneeLabel',
            'Assignee Label',
            'What a reader who may not know the assignee sees in place of the person, for example Reviewer 2. When empty, Tasks shows the role and the assignment''s position (Reviewer 2, Assignee 1).',
            'nvarchar',
            200,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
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

/* SQL text to update existing entity fields from schema */
EXEC [${mjSchema}].[spUpdateExistingEntityFieldsFromSchema] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to set default column width where needed */
EXEC [${mjSchema}].[spSetDefaultColumnWidthWhereNeeded] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to sync schema info from database schemas */
EXEC [${mjSchema}].[spUpdateSchemaInfoFromDatabase] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* Index for Foreign Keys for TaskAssignment */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key TaskID in table TaskAssignment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID ON [${flyway:defaultSchema}].[TaskAssignment] ([TaskID]);

-- Index for foreign key AssigneeEntityID in table TaskAssignment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AssigneeEntityID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID ON [${flyway:defaultSchema}].[TaskAssignment] ([AssigneeEntityID]);

-- Index for foreign key AssigneeRecordID in table TaskAssignment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AssigneeRecordID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeRecordID ON [${flyway:defaultSchema}].[TaskAssignment] ([AssigneeRecordID]);

-- Index for foreign key RoleID in table TaskAssignment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'RoleID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID ON [${flyway:defaultSchema}].[TaskAssignment] ([RoleID]);

-- Index for foreign key AssignedByPersonID in table TaskAssignment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[TaskAssignment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'AssignedByPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID ON [${flyway:defaultSchema}].[TaskAssignment] ([AssignedByPersonID]);

/* Base View SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: vwTaskAssignments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Task Assignments
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  TaskAssignment
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwTaskAssignments]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwTaskAssignments];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwTaskAssignments]
AS
SELECT
    t.*,
    mjBizAppsTasksTask_TaskID.[Name] AS [Task],
    MJEntity_AssigneeEntityID.[Name] AS [AssigneeEntity],
    mjBizAppsTasksTaskRole_RoleID.[Name] AS [Role],
    mjBizAppsCommonPerson_AssignedByPersonID.[DisplayName] AS [AssignedByPerson]
FROM
    [${flyway:defaultSchema}].[TaskAssignment] AS t
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Task] AS mjBizAppsTasksTask_TaskID
  ON
    [t].[TaskID] = mjBizAppsTasksTask_TaskID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Entity] AS MJEntity_AssigneeEntityID
  ON
    [t].[AssigneeEntityID] = MJEntity_AssigneeEntityID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[TaskRole] AS mjBizAppsTasksTaskRole_RoleID
  ON
    [t].[RoleID] = mjBizAppsTasksTaskRole_RoleID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_AssignedByPersonID
  ON
    [t].[AssignedByPersonID] = mjBizAppsCommonPerson_AssignedByPersonID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: Permissions for vwTaskAssignments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwTaskAssignments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: spCreateTaskAssignment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR TaskAssignment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateTaskAssignment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateTaskAssignment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateTaskAssignment]
    @ID uniqueidentifier = NULL,
    @TaskID uniqueidentifier,
    @AssigneeEntityID uniqueidentifier,
    @AssigneeRecordID nvarchar(450),
    @RoleID_Clear bit = 0,
    @RoleID uniqueidentifier = NULL,
    @RoleNotes_Clear bit = 0,
    @RoleNotes nvarchar(255) = NULL,
    @Status nvarchar(50) = NULL,
    @AssignedByPersonID_Clear bit = 0,
    @AssignedByPersonID uniqueidentifier = NULL,
    @AssignedAt datetimeoffset = NULL,
    @HideAssigneeIdentity bit = NULL,
    @AssigneeLabel_Clear bit = 0,
    @AssigneeLabel nvarchar(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[TaskAssignment]
            (
                [ID],
                [TaskID],
                [AssigneeEntityID],
                [AssigneeRecordID],
                [RoleID],
                [RoleNotes],
                [Status],
                [AssignedByPersonID],
                [AssignedAt],
                [HideAssigneeIdentity],
                [AssigneeLabel]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @TaskID,
                @AssigneeEntityID,
                @AssigneeRecordID,
                CASE WHEN @RoleID_Clear = 1 THEN NULL ELSE ISNULL(@RoleID, NULL) END,
                CASE WHEN @RoleNotes_Clear = 1 THEN NULL ELSE ISNULL(@RoleNotes, NULL) END,
                ISNULL(@Status, 'Pending'),
                CASE WHEN @AssignedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AssignedByPersonID, NULL) END,
                ISNULL(@AssignedAt, getutcdate()),
                ISNULL(@HideAssigneeIdentity, 0),
                CASE WHEN @AssigneeLabel_Clear = 1 THEN NULL ELSE ISNULL(@AssigneeLabel, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[TaskAssignment]
            (
                [TaskID],
                [AssigneeEntityID],
                [AssigneeRecordID],
                [RoleID],
                [RoleNotes],
                [Status],
                [AssignedByPersonID],
                [AssignedAt],
                [HideAssigneeIdentity],
                [AssigneeLabel]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @TaskID,
                @AssigneeEntityID,
                @AssigneeRecordID,
                CASE WHEN @RoleID_Clear = 1 THEN NULL ELSE ISNULL(@RoleID, NULL) END,
                CASE WHEN @RoleNotes_Clear = 1 THEN NULL ELSE ISNULL(@RoleNotes, NULL) END,
                ISNULL(@Status, 'Pending'),
                CASE WHEN @AssignedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@AssignedByPersonID, NULL) END,
                ISNULL(@AssignedAt, getutcdate()),
                ISNULL(@HideAssigneeIdentity, 0),
                CASE WHEN @AssigneeLabel_Clear = 1 THEN NULL ELSE ISNULL(@AssigneeLabel, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwTaskAssignments] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Task Assignments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateTaskAssignment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
    @AssignedAt datetimeoffset = NULL,
    @HideAssigneeIdentity bit = NULL,
    @AssigneeLabel_Clear bit = 0,
    @AssigneeLabel nvarchar(100) = NULL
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
        [HideAssigneeIdentity] = ISNULL(@HideAssigneeIdentity, [HideAssigneeIdentity]),
        [AssigneeLabel] = CASE WHEN @AssigneeLabel_Clear = 1 THEN NULL ELSE ISNULL(@AssigneeLabel, [AssigneeLabel]) END,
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

/* spDelete SQL for MJ_BizApps_Tasks: Task Assignments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Task Assignments
-- Item: spDeleteTaskAssignment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR TaskAssignment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteTaskAssignment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskAssignment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteTaskAssignment]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[TaskAssignment]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Task Assignments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] FROM [cdp_Integration]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] FROM [cdp_UI]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteTaskAssignment] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* SQL text to delete unneeded entity fields */
EXEC [${mjSchema}].[spDeleteUnneededEntityFields] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to update existing entity fields from schema (1 scoped entities) */
EXEC [${mjSchema}].[spUpdateExistingEntityFieldsFromSchema] @ExcludedSchemaNames='', @EntityIDs='DF98E700-1992-442B-B93E-E47379F2CA52', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to set default column width where needed */
EXEC [${mjSchema}].[spSetDefaultColumnWidthWhereNeeded] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = '4E9A3FFF-FBD3-470B-B8AA-7AA9DBC901B4'
               AND AutoUpdateDefaultInView = 1;

/* Set categories for 17 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7FFA1073-B7A2-46DF-A943-D10DA3673C9B';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.TaskID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Task Assignment',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8D982A22-F541-479B-AD71-E30667F21E32';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeEntityID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignee Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '01494276-140C-474D-A810-56C05F06B47E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeRecordID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignee Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A88CB22D-56CF-4506-9AC0-22DD89C7481C';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.RoleID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Role and Status',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0B8E91BF-8429-46C3-ACAE-D930B6C032E8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.RoleNotes 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Role and Status',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '79F7AE2E-7760-467F-9147-02EDFCD730CA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Status 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Role and Status',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '4E823E84-05B4-43B4-A651-693798D589A8';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedByPersonID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignment Tracking',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D472964E-4AAF-44E6-A01A-E2A92AAA44DA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignment Tracking',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5B7C8ACC-6FD6-4F9B-84B6-F76FDC4D90FC';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.HideAssigneeIdentity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignee Display Settings',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '62841CA6-5E43-4157-B750-6CAEFE80F830';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeLabel 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignee Display Settings',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '4E9A3FFF-FBD3-470B-B8AA-7AA9DBC901B4';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Task 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Task Assignment',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FD3035A9-13AB-40D2-941A-8E1178B4A797';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssigneeEntity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignee Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3EDFBAFC-EADA-4557-BB45-81127EA36254';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.Role 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Role and Status',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '64C83F45-894F-43A0-AAB1-5AA13F615813';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.AssignedByPerson 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Assignment Tracking',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '1FD8BFAB-20DE-4EF1-8743-FCA5EB95E28E';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '27F4D591-4ACD-4BFE-9AB4-C372CB0533EA';

-- UPDATE Entity Field Category Info MJ_BizApps_Tasks: Task Assignments.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2F422608-152F-4983-83A5-3FD9FE5CE6FB';

/* Set entity icon to fa fa-tasks */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-tasks', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = 'DF98E700-1992-442B-B93E-E47379F2CA52';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('235b88a4-bd6e-5149-81da-b6eebc565c06', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'FieldCategoryInfo', '{
  "Assignee Details": {
    "description": "Information regarding who or what entity is assigned to the task",
    "icon": "fa fa-user"
  },
  "Assignee Display Settings": {
    "description": "Privacy and labeling settings for how the assignee is presented to readers",
    "icon": "fa fa-eye-slash"
  },
  "Assignment Tracking": {
    "description": "Details on who assigned the task and when",
    "icon": "fa fa-clock"
  },
  "Role and Status": {
    "description": "Role definitions, notes, and current status of the assignment",
    "icon": "fa fa-flag"
  },
  "System Metadata": {
    "description": "System-managed audit and tracking fields",
    "icon": "fa fa-cog"
  },
  "Task Assignment": {
    "description": "Core links and details identifying the task assignment",
    "icon": "fa fa-tasks"
  }
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('0fb1552b-10d2-501e-a49c-ee5dbcfc7cb2', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'FieldCategoryIcons', '{
  "Assignee Details": "fa fa-user",
  "Assignee Display Settings": "fa fa-eye-slash",
  "Assignment Tracking": "fa fa-clock",
  "Role and Status": "fa fa-flag",
  "System Metadata": "fa fa-cog",
  "Task Assignment": "fa fa-tasks"
}', GETUTCDATE(), GETUTCDATE())
   END;

