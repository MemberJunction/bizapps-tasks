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

ALTER TABLE [${flyway:defaultSchema}].[TaskAssignment] ADD
    HideAssigneeIdentity BIT NOT NULL CONSTRAINT DF_TaskAssignment_HideAssigneeIdentity DEFAULT 0,
    AssigneeLabel NVARCHAR(100) COLLATE SQL_Latin1_General_CP1_CI_AS NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'When 1, readers who may not know who the assignee is (anyone but the assignee and the staff of the task''s organization) never read this assignment row; they see AssigneeLabel through BizAppsTasks.GetTaskAssignees instead.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE', @level1name = N'TaskAssignment',
    @level2type = N'COLUMN', @level2name = N'HideAssigneeIdentity';

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'What a reader who may not know the assignee sees in place of the person, for example Reviewer 2. When empty, Tasks shows the role and the assignment''s position (Reviewer 2, Assignee 1).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE', @level1name = N'TaskAssignment',
    @level2type = N'COLUMN', @level2name = N'AssigneeLabel';
