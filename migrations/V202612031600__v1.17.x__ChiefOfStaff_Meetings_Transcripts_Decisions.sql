-- =============================================================================
-- Migration: V202612031600__v1.17.x__ChiefOfStaff_Meetings_Transcripts_Decisions.sql
-- Description:
--   Unified schema for Chief of Staff meetings, slim core-backed transcripts,
--   and structured decisions in BizApps Tasks (bizapps-tasks#263 / MJ#7139):
--     1. Meeting (ALTER): drops legacy TranscriptFileID (replaced by MJ Core
--        __mj.Transcript linked through MeetingTranscript), adds code-level
--        transcript fetch retry tracking (TranscriptFetchStatus,
--        TranscriptFetchAttempts, TranscriptNextRetryAt,
--        TranscriptLastAttemptAt, TranscriptLastError), adds real upward SQL FK
--        NotetakerSessionID -> __mj.NotetakerSession(ID), and adds filtered
--        retry-polling index.
--     2. MeetingNote (ALTER): per-attendee private/shared scope (defaults to
--        'Private' per D8/D9), OwnerUserID, real upward SQL FK TranscriptID ->
--        __mj.Transcript(ID), PublishedAt, and PublishedByUserID.
--     3. MeetingDecision (CREATE): first-class decision rows extracted from or
--        authored for meetings with owner, scope, status, real upward SQL FK
--        TranscriptSegmentID -> __mj.TranscriptSegment(ID) for reference-only
--        evidence citations, and PassageRef locator.
--     4. MeetingTranscript (CREATE): slim join table linking Tasks Meetings to
--        MJ Core __mj.Transcript(ID) and optional __mj.NotetakerSession(ID)
--        without duplicating transcript text or segment blobs.
--   CodeGen system columns (__mj_CreatedAt, __mj_UpdatedAt) and FK auto-indexes
--   are appended by MemberJunction CodeGen below the banner.
-- =============================================================================

---------------------------------------------------------------------------
-- 1. Meeting: Preserve legacy TranscriptFileID links into MeetingLink, then drop column;
--    add retry state & NotetakerSessionID FK
---------------------------------------------------------------------------
IF COL_LENGTH(N'[${flyway:defaultSchema}].[Meeting]', N'TranscriptFileID') IS NOT NULL
BEGIN
    DECLARE @FilesEntityID UNIQUEIDENTIFIER = (
        SELECT TOP 1 [ID]
        FROM [${mjSchema}].[Entity]
        WHERE [Name] = N'MJ: Files'
    );
    IF @FilesEntityID IS NOT NULL
    BEGIN
        INSERT INTO [${flyway:defaultSchema}].[MeetingLink] (
            [MeetingID],
            [EntityID],
            [RecordID],
            [Description]
        )
        SELECT
            m.[ID],
            @FilesEntityID,
            CAST(m.[TranscriptFileID] AS NVARCHAR(450)),
            N'Migrated legacy transcript file attachment'
        FROM [${flyway:defaultSchema}].[Meeting] AS m
        WHERE m.[TranscriptFileID] IS NOT NULL
          AND NOT EXISTS (
              SELECT 1
              FROM [${flyway:defaultSchema}].[MeetingLink] AS ml
              WHERE ml.[MeetingID] = m.[ID]
                AND ml.[EntityID] = @FilesEntityID
                AND ml.[RecordID] = CAST(m.[TranscriptFileID] AS NVARCHAR(450))
          );
    END
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.foreign_keys
    WHERE name = N'FK_Meeting_TranscriptFile'
      AND parent_object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting]
        DROP CONSTRAINT [FK_Meeting_TranscriptFile];
END
GO

IF EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = N'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID'
      AND object_id = OBJECT_ID(N'[${flyway:defaultSchema}].[Meeting]')
)
BEGIN
    DROP INDEX [IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID]
        ON [${flyway:defaultSchema}].[Meeting];
END
GO

IF COL_LENGTH(N'[${flyway:defaultSchema}].[Meeting]', N'TranscriptFileID') IS NOT NULL
BEGIN
    ALTER TABLE [${flyway:defaultSchema}].[Meeting]
        DROP COLUMN [TranscriptFileID];
END
GO

-- Temporarily update vwMeetings to drop the removed TranscriptFileID column reference so
-- post-migration sp_refreshview succeeds; CodeGen regenerates the full joined vwMeetings below.
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwMeetings]
AS
SELECT m.*
FROM [${flyway:defaultSchema}].[Meeting] AS m;
GO

-- Remove dropped-column MJ metadata rows explicitly (replay-safe; never uses spDeleteUnneededEntityFields)
DELETE FROM [${mjSchema}].[EntityRelationship]
WHERE [EntityID] = '29248F34-2837-EF11-86D4-6045BDEE16E6'
  AND [RelatedEntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
  AND [RelatedEntityJoinField] = N'TranscriptFileID';
GO

DELETE FROM [${mjSchema}].[EntityFieldValue]
WHERE [EntityFieldID] IN (
    SELECT [ID]
    FROM [${mjSchema}].[EntityField]
    WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
      AND [Name] IN (N'TranscriptFileID', N'TranscriptFile')
);
GO

DELETE FROM [${mjSchema}].[EntityField]
WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'
  AND [Name] IN (N'TranscriptFileID', N'TranscriptFile');
GO

ALTER TABLE [${flyway:defaultSchema}].[Meeting]
    ADD [TranscriptFetchStatus] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL
            CONSTRAINT [DF_Meeting_TranscriptFetchStatus] DEFAULT N'Not Started',
        [TranscriptFetchAttempts] INT NOT NULL
            CONSTRAINT [DF_Meeting_TranscriptFetchAttempts] DEFAULT 0,
        [TranscriptNextRetryAt] DATETIMEOFFSET NULL,
        [TranscriptLastAttemptAt] DATETIMEOFFSET NULL,
        [TranscriptLastError] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
        [NotetakerSessionID] UNIQUEIDENTIFIER NULL;
GO

ALTER TABLE [${flyway:defaultSchema}].[Meeting]
    ADD CONSTRAINT [FK_Meeting_NotetakerSession]
            FOREIGN KEY ([NotetakerSessionID]) REFERENCES [${mjSchema}].[NotetakerSession]([ID]),
        CONSTRAINT [CK_Meeting_TranscriptFetchStatus]
            CHECK ([TranscriptFetchStatus] IN (N'Not Started', N'Pending', N'Fetching', N'Completed', N'Exhausted', N'Failed')),
        CONSTRAINT [CK_Meeting_TranscriptFetchAttempts]
            CHECK ([TranscriptFetchAttempts] >= 0);
GO

CREATE NONCLUSTERED INDEX [IDX_Meeting_TranscriptRetry]
    ON [${flyway:defaultSchema}].[Meeting] ([TranscriptFetchStatus], [TranscriptNextRetryAt])
    WHERE [TranscriptNextRetryAt] IS NOT NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Code-level transcript acquisition status for this meeting: Not Started, Pending, Fetching, Completed, Exhausted, or Failed.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'TranscriptFetchStatus';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Number of automated transcript fetch attempts completed for this meeting. Must be non-negative.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'TranscriptFetchAttempts';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Scheduled UTC timestamp for the next bounded transcript fetch retry when TranscriptFetchStatus is Pending.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'TranscriptNextRetryAt';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'UTC timestamp of the most recent transcript fetch attempt.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'TranscriptLastAttemptAt';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Diagnostic error message recorded when the most recent transcript fetch attempt failed.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'TranscriptLastError';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional foreign key to the MJ: Notetaker Sessions record capturing audio and transcript for this meeting.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'NotetakerSessionID';
GO

---------------------------------------------------------------------------
-- 2. MeetingNote: Per-attendee Private/Shared scope, TranscriptID FK, publish provenance
---------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[MeetingNote]
    ADD [Scope] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL
            CONSTRAINT [DF_MeetingNote_Scope] DEFAULT N'Private',
        [OwnerUserID] UNIQUEIDENTIFIER NULL,
        [TranscriptID] UNIQUEIDENTIFIER NULL,
        [PublishedAt] DATETIMEOFFSET NULL,
        [PublishedByUserID] UNIQUEIDENTIFIER NULL;
GO

ALTER TABLE [${flyway:defaultSchema}].[MeetingNote]
    ADD CONSTRAINT [FK_MeetingNote_OwnerUser]
            FOREIGN KEY ([OwnerUserID]) REFERENCES [${mjSchema}].[User]([ID]),
        CONSTRAINT [FK_MeetingNote_Transcript]
            FOREIGN KEY ([TranscriptID]) REFERENCES [${mjSchema}].[Transcript]([ID]),
        CONSTRAINT [FK_MeetingNote_PublishedByUser]
            FOREIGN KEY ([PublishedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
        CONSTRAINT [CK_MeetingNote_Scope]
            CHECK ([Scope] IN (N'Private', N'Shared'));
GO

-- Backfill pre-existing notes (which predate per-attendee private scope) to Shared so
-- legacy notes remain visible to meeting attendees once private-note RLS activates.
UPDATE [${flyway:defaultSchema}].[MeetingNote]
SET [Scope] = N'Shared'
WHERE [OwnerUserID] IS NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Visibility scope of this meeting note: Private (default for new attendee-owned drafts) or Shared (visible to meeting attendees; RLS enforcement ships with the private-notes runtime).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingNote',
    @level2type = N'COLUMN', @level2name = N'Scope';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'MJ: Users ID of the attendee who owns this private meeting note (or drafted it prior to publication).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingNote',
    @level2type = N'COLUMN', @level2name = N'OwnerUserID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional foreign key to the MJ: Transcripts record from which this meeting note was drafted.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingNote',
    @level2type = N'COLUMN', @level2name = N'TranscriptID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'UTC timestamp when this meeting note was published to shared scope for meeting attendees.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingNote',
    @level2type = N'COLUMN', @level2name = N'PublishedAt';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'MJ: Users ID of the organizer or administrator who published this meeting note to shared scope.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingNote',
    @level2type = N'COLUMN', @level2name = N'PublishedByUserID';
GO

---------------------------------------------------------------------------
-- 3. MeetingDecision: First-class structured decision records with core TranscriptSegmentID FK
---------------------------------------------------------------------------
CREATE TABLE [${flyway:defaultSchema}].[MeetingDecision] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_MeetingDecision_ID] DEFAULT NEWSEQUENTIALID(),
    [MeetingID] UNIQUEIDENTIFIER NOT NULL,
    [MeetingNoteID] UNIQUEIDENTIFIER NULL,
    [AgendaItemID] UNIQUEIDENTIFIER NULL,
    [TranscriptSegmentID] UNIQUEIDENTIFIER NULL,
    [Title] NVARCHAR(255) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [DecisionText] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [Rationale] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [OwnerPersonID] UNIQUEIDENTIFIER NULL,
    [OwnerUserID] UNIQUEIDENTIFIER NULL,
    [Scope] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [DF_MeetingDecision_Scope] DEFAULT N'Private',
    [Status] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [DF_MeetingDecision_Status] DEFAULT N'Confirmed',
    [DecidedAt] DATETIMEOFFSET NULL,
    [PassageRef] NVARCHAR(500) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK_MeetingDecision] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_MeetingDecision_Meeting] FOREIGN KEY ([MeetingID]) REFERENCES [${flyway:defaultSchema}].[Meeting]([ID]),
    CONSTRAINT [FK_MeetingDecision_MeetingNote] FOREIGN KEY ([MeetingNoteID]) REFERENCES [${flyway:defaultSchema}].[MeetingNote]([ID]),
    CONSTRAINT [FK_MeetingDecision_AgendaItem] FOREIGN KEY ([AgendaItemID]) REFERENCES [${flyway:defaultSchema}].[MeetingAgendaItem]([ID]),
    CONSTRAINT [FK_MeetingDecision_TranscriptSegment] FOREIGN KEY ([TranscriptSegmentID]) REFERENCES [${mjSchema}].[TranscriptSegment]([ID]),
    CONSTRAINT [FK_MeetingDecision_OwnerPerson] FOREIGN KEY ([OwnerPersonID]) REFERENCES [__mj_BizAppsCommon].[Person]([ID]),
    CONSTRAINT [FK_MeetingDecision_OwnerUser] FOREIGN KEY ([OwnerUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [CK_MeetingDecision_Scope] CHECK ([Scope] IN (N'Private', N'Shared')),
    CONSTRAINT [CK_MeetingDecision_Status] CHECK ([Status] IN (N'Proposed', N'Confirmed', N'Superseded', N'Revoked'))
);
GO

CREATE NONCLUSTERED INDEX [IDX_MeetingDecision_MeetingID_Scope]
    ON [${flyway:defaultSchema}].[MeetingDecision] ([MeetingID], [Scope]);
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and reference-only citation to MJ: Transcript Segments.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Primary key.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'ID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The meeting in which this decision was reached.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'MeetingID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional link to the meeting note from which this decision was extracted or published.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'MeetingNoteID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional link to the specific agenda item this decision resolved.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'AgendaItemID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional foreign key to the supporting MJ: Transcript Segments utterance (reference-only evidence citation governed by core transcript RLS).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'TranscriptSegmentID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Short scannable headline summarizing the decision.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'Title';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Full statement of what was decided.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'DecisionText';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional context, trade-offs, or reasoning behind the decision.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'Rationale';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional BizApps Common Person accountable for executing or upholding this decision.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'OwnerPersonID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'MJ: Users ID of the user who owns this private decision record or is accountable for it.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'OwnerUserID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Visibility scope of this decision: Private (default for attendee-owned drafts) or Shared (visible to meeting attendees; RLS enforcement ships with the private-notes runtime).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'Scope';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Lifecycle status of the decision: Proposed, Confirmed, Superseded, or Revoked.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'Status';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'UTC timestamp when the decision was made or confirmed.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'DecidedAt';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional human-readable timestamp locator referencing the supporting transcript range (for example t=00:14:22-00:15:08).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'PassageRef';
GO

---------------------------------------------------------------------------
-- 4. MeetingTranscript: Slim join table pointing upward to MJ Core Transcript & NotetakerSession
---------------------------------------------------------------------------
CREATE TABLE [${flyway:defaultSchema}].[MeetingTranscript] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_MeetingTranscript_ID] DEFAULT NEWSEQUENTIALID(),
    [MeetingID] UNIQUEIDENTIFIER NOT NULL,
    [TranscriptID] UNIQUEIDENTIFIER NOT NULL,
    [NotetakerSessionID] UNIQUEIDENTIFIER NULL,
    [IsPrimary] BIT NOT NULL CONSTRAINT [DF_MeetingTranscript_IsPrimary] DEFAULT 0,
    [LinkedByUserID] UNIQUEIDENTIFIER NULL,
    [LinkedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF_MeetingTranscript_LinkedAt] DEFAULT SYSDATETIMEOFFSET(),
    CONSTRAINT [PK_MeetingTranscript] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_MeetingTranscript_Meeting] FOREIGN KEY ([MeetingID]) REFERENCES [${flyway:defaultSchema}].[Meeting]([ID]),
    CONSTRAINT [FK_MeetingTranscript_Transcript] FOREIGN KEY ([TranscriptID]) REFERENCES [${mjSchema}].[Transcript]([ID]),
    CONSTRAINT [FK_MeetingTranscript_NotetakerSession] FOREIGN KEY ([NotetakerSessionID]) REFERENCES [${mjSchema}].[NotetakerSession]([ID]),
    CONSTRAINT [FK_MeetingTranscript_LinkedByUser] FOREIGN KEY ([LinkedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [UQ_MeetingTranscript_Meeting_Transcript] UNIQUE ([MeetingID], [TranscriptID])
);
GO

CREATE UNIQUE NONCLUSTERED INDEX [UQ_MeetingTranscript_Meeting_Primary]
    ON [${flyway:defaultSchema}].[MeetingTranscript] ([MeetingID])
    WHERE [IsPrimary] = 1;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Slim join table linking a BizApps Tasks Meeting to a normalized MJ: Transcripts record (and optional MJ: Notetaker Sessions capture). Transcript text, segments, language, and Native DB RLS live strictly in MJ Core.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Primary key.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'ID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The BizApps Tasks Meeting linked to the core transcript.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'MeetingID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Foreign key to the normalized MJ: Transcripts header holding runs, segments, ownership, and visibility.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'TranscriptID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional foreign key to the MJ: Notetaker Sessions record that produced this transcript.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'NotetakerSessionID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'When 1, designates this linked transcript as the primary transcript for the meeting.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'IsPrimary';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional MJ: Users ID of the user who linked this core transcript to the meeting.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'LinkedByUserID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'UTC timestamp when this core transcript was linked to the meeting.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'LinkedAt';
GO



















































-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Tasks: Meeting Decisions */

      INSERT INTO [${mjSchema}].[Entity] (
         [ID],
         [Name],
         [DisplayName],
         [Description],
         [NameSuffix],
         [BaseTable],
         [BaseView],
         [SchemaName],
         [IncludeInAPI],
         [AllowUserSearchAPI],
         [AllowCaching],
         [TrackRecordChanges],
         [AuditRecordAccess],
         [AuditViewRuns],
         [AllowAllRowsAPI],
         [AllowCreateAPI],
         [AllowUpdateAPI],
         [AllowDeleteAPI],
         [UserViewMaxRows]
         , [__mj_CreatedAt]
         , [__mj_UpdatedAt]
      )
      VALUES (
         'b49c49c7-b461-4a3a-9a61-bc3fa4c27e97',
         'MJ_BizApps_Tasks: Meeting Decisions',
         'Meeting Decisions',
         'A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and reference-only citation to MJ: Transcript Segments.',
         NULL,
         'MeetingDecision',
         'vwMeetingDecisions',
         '${flyway:defaultSchema}',
         1,
         1,
         0,
         1,
         0,
         0,
         0,
         1,
         1,
         1,
         1000
         , GETUTCDATE()
         , GETUTCDATE()
      );

/* SQL generated to add entity MJ_BizApps_Tasks: Meeting Decisions to application ID: '22541055-8ED4-4850-8ACD-E5EE1887B15B' */
INSERT INTO [${mjSchema}].[ApplicationEntity]
                                    ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES
                                    ('22541055-8ED4-4850-8ACD-E5EE1887B15B', 'b49c49c7-b461-4a3a-9a61-bc3fa4c27e97', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B'), GETUTCDATE(), GETUTCDATE());

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role UI */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS uniqueidentifier), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS uniqueidentifier) AND [RoleID] = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role Developer */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS uniqueidentifier), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS uniqueidentifier) AND [RoleID] = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role Integration */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS uniqueidentifier), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('b49c49c7-b461-4a3a-9a61-bc3fa4c27e97' AS uniqueidentifier) AND [RoleID] = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to create new entity MJ_BizApps_Tasks: Meeting Transcripts */

      INSERT INTO [${mjSchema}].[Entity] (
         [ID],
         [Name],
         [DisplayName],
         [Description],
         [NameSuffix],
         [BaseTable],
         [BaseView],
         [SchemaName],
         [IncludeInAPI],
         [AllowUserSearchAPI],
         [AllowCaching],
         [TrackRecordChanges],
         [AuditRecordAccess],
         [AuditViewRuns],
         [AllowAllRowsAPI],
         [AllowCreateAPI],
         [AllowUpdateAPI],
         [AllowDeleteAPI],
         [UserViewMaxRows]
         , [__mj_CreatedAt]
         , [__mj_UpdatedAt]
      )
      VALUES (
         '817a9533-1ef9-4120-8d07-cb18c792934f',
         'MJ_BizApps_Tasks: Meeting Transcripts',
         'Meeting Transcripts',
         'Slim join table linking a BizApps Tasks Meeting to a normalized MJ: Transcripts record (and optional MJ: Notetaker Sessions capture). Transcript text, segments, language, and Native DB RLS live strictly in MJ Core.',
         NULL,
         'MeetingTranscript',
         'vwMeetingTranscripts',
         '${flyway:defaultSchema}',
         1,
         1,
         0,
         1,
         0,
         0,
         0,
         1,
         1,
         1,
         1000
         , GETUTCDATE()
         , GETUTCDATE()
      );

/* SQL generated to add entity MJ_BizApps_Tasks: Meeting Transcripts to application ID: '22541055-8ED4-4850-8ACD-E5EE1887B15B' */
INSERT INTO [${mjSchema}].[ApplicationEntity]
                                    ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES
                                    ('22541055-8ED4-4850-8ACD-E5EE1887B15B', '817a9533-1ef9-4120-8d07-cb18c792934f', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B'), GETUTCDATE(), GETUTCDATE());

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role UI */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS uniqueidentifier), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS uniqueidentifier) AND [RoleID] = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role Developer */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS uniqueidentifier), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS uniqueidentifier) AND [RoleID] = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role Integration */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS uniqueidentifier), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('817a9533-1ef9-4120-8d07-cb18c792934f' AS uniqueidentifier) AND [RoleID] = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL text to update existing entities from schema */
EXEC [${mjSchema}].[spUpdateExistingEntitiesFromSchema] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to update entity field related entity name field map for entity field ID 005574A9-8DD6-417A-BBC1-E4E7F1B6FEB3 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='005574A9-8DD6-417A-BBC1-E4E7F1B6FEB3', @RelatedEntityNameFieldMap='UserCredentialType';

/* SQL text to update entity field related entity name field map for entity field ID 5883B175-EEEF-43C7-9583-278A396B8B7D */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='5883B175-EEEF-43C7-9583-278A396B8B7D', @RelatedEntityNameFieldMap='OrgCredentialType';

/* SQL text to update entity field related entity name field map for entity field ID 5C39DC2B-86B6-47AC-A83D-80E6416E6FF7 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='5C39DC2B-86B6-47AC-A83D-80E6416E6FF7', @RelatedEntityNameFieldMap='OrgCredential';

/* SQL text to update entity field related entity name field map for entity field ID 411F8F62-2ED5-4ABE-829A-D267A6B4D91E */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='411F8F62-2ED5-4ABE-829A-D267A6B4D91E', @RelatedEntityNameFieldMap='User';

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
ALTER TABLE [${flyway:defaultSchema}].[MeetingDecision] ADD [__mj_CreatedAt] DATETIMEOFFSET NULL;
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
UPDATE [${flyway:defaultSchema}].[MeetingDecision] SET [__mj_CreatedAt] = GETUTCDATE() WHERE [__mj_CreatedAt] IS NULL;
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
ALTER TABLE [${flyway:defaultSchema}].[MeetingDecision] ALTER COLUMN [__mj_CreatedAt] DATETIMEOFFSET NOT NULL;
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
ALTER TABLE [${flyway:defaultSchema}].[MeetingDecision] ADD CONSTRAINT [DF___mj_BizAppsTasks_MeetingDecision___mj_CreatedAt] DEFAULT GETUTCDATE() FOR [__mj_CreatedAt];
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
ALTER TABLE [${flyway:defaultSchema}].[MeetingDecision] ADD [__mj_UpdatedAt] DATETIMEOFFSET NULL;
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
UPDATE [${flyway:defaultSchema}].[MeetingDecision] SET [__mj_UpdatedAt] = GETUTCDATE() WHERE [__mj_UpdatedAt] IS NULL;
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
ALTER TABLE [${flyway:defaultSchema}].[MeetingDecision] ALTER COLUMN [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL;
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingDecision */
ALTER TABLE [${flyway:defaultSchema}].[MeetingDecision] ADD CONSTRAINT [DF___mj_BizAppsTasks_MeetingDecision___mj_UpdatedAt] DEFAULT GETUTCDATE() FOR [__mj_UpdatedAt];
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
ALTER TABLE [${flyway:defaultSchema}].[MeetingTranscript] ADD [__mj_CreatedAt] DATETIMEOFFSET NULL;
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
UPDATE [${flyway:defaultSchema}].[MeetingTranscript] SET [__mj_CreatedAt] = GETUTCDATE() WHERE [__mj_CreatedAt] IS NULL;
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
ALTER TABLE [${flyway:defaultSchema}].[MeetingTranscript] ALTER COLUMN [__mj_CreatedAt] DATETIMEOFFSET NOT NULL;
GO

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
ALTER TABLE [${flyway:defaultSchema}].[MeetingTranscript] ADD CONSTRAINT [DF___mj_BizAppsTasks_MeetingTranscript___mj_CreatedAt] DEFAULT GETUTCDATE() FOR [__mj_CreatedAt];
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
ALTER TABLE [${flyway:defaultSchema}].[MeetingTranscript] ADD [__mj_UpdatedAt] DATETIMEOFFSET NULL;
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
UPDATE [${flyway:defaultSchema}].[MeetingTranscript] SET [__mj_UpdatedAt] = GETUTCDATE() WHERE [__mj_UpdatedAt] IS NULL;
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
ALTER TABLE [${flyway:defaultSchema}].[MeetingTranscript] ALTER COLUMN [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL;
GO

/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.MeetingTranscript */
ALTER TABLE [${flyway:defaultSchema}].[MeetingTranscript] ADD CONSTRAINT [DF___mj_BizAppsTasks_MeetingTranscript___mj_UpdatedAt] DEFAULT GETUTCDATE() FOR [__mj_UpdatedAt];
GO

/* SQL text to insert 36 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '377a866a-5358-4e8b-834f-a4c2249c03e2' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'Scope')) BEGIN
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
            '377a866a-5358-4e8b-834f-a4c2249c03e2',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'Scope',
            'Scope',
            'Visibility scope of this meeting note: Private (default, owned by an individual attendee) or Shared (published for all meeting attendees).',
            'nvarchar',
            40,
            0,
            0,
            0,
            'Private',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4109a887-f0ef-4bae-8e48-5911c38dd8df' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'OwnerUserID')) BEGIN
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
            '4109a887-f0ef-4bae-8e48-5911c38dd8df',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'OwnerUserID',
            'Owner User ID',
            'MJ: Users ID of the attendee who owns this private meeting note (or drafted it prior to publication).',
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
            'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '823cec06-6ad1-4b32-a008-a7978d77c559' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'TranscriptID')) BEGIN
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
            '823cec06-6ad1-4b32-a008-a7978d77c559',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'TranscriptID',
            'Transcript ID',
            'Optional foreign key to the MJ: Transcripts record from which this meeting note was drafted.',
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
            '639299CB-831A-4673-8F6E-7366F6986ACD',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '78fa399a-7216-48f4-b553-d6b684831af9' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'PublishedAt')) BEGIN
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
            '78fa399a-7216-48f4-b553-d6b684831af9',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'PublishedAt',
            'Published At',
            'UTC timestamp when this meeting note was published to shared scope for meeting attendees.',
            'datetimeoffset',
            10,
            34,
            7,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'be8e6a50-a9f1-4e30-8612-bc4b132e2ebf' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'PublishedByUserID')) BEGIN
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
            'be8e6a50-a9f1-4e30-8612-bc4b132e2ebf',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'PublishedByUserID',
            'Published By User ID',
            'MJ: Users ID of the organizer or administrator who published this meeting note to shared scope.',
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
            'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '62db74df-844b-4d45-91cb-88aa14cfa2f6' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptFetchStatus')) BEGIN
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
            '62db74df-844b-4d45-91cb-88aa14cfa2f6',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'TranscriptFetchStatus',
            'Transcript Fetch Status',
            'Code-level transcript acquisition status for this meeting: Not Started, Pending, Fetching, Completed, Exhausted, or Failed.',
            'nvarchar',
            40,
            0,
            0,
            0,
            'Not Started',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7d432e00-70e5-4331-85fa-204e18e0b316' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptFetchAttempts')) BEGIN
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
            '7d432e00-70e5-4331-85fa-204e18e0b316',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'TranscriptFetchAttempts',
            'Transcript Fetch Attempts',
            'Number of automated transcript fetch attempts completed for this meeting. Must be non-negative.',
            'int',
            4,
            10,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd2db4f50-c61b-48e6-8494-e4e07d4ef7c9' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptNextRetryAt')) BEGIN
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
            'd2db4f50-c61b-48e6-8494-e4e07d4ef7c9',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'TranscriptNextRetryAt',
            'Transcript Next Retry At',
            'Scheduled UTC timestamp for the next bounded transcript fetch retry when TranscriptFetchStatus is Pending.',
            'datetimeoffset',
            10,
            34,
            7,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a49814bc-b587-479c-9aa9-69433b1ca883' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptLastAttemptAt')) BEGIN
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
            'a49814bc-b587-479c-9aa9-69433b1ca883',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'TranscriptLastAttemptAt',
            'Transcript Last Attempt At',
            'UTC timestamp of the most recent transcript fetch attempt.',
            'datetimeoffset',
            10,
            34,
            7,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6b66c553-80f4-4606-aa4f-ed4ebf260eb1' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptLastError')) BEGIN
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
            '6b66c553-80f4-4606-aa4f-ed4ebf260eb1',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'TranscriptLastError',
            'Transcript Last Error',
            'Diagnostic error message recorded when the most recent transcript fetch attempt failed.',
            'nvarchar',
            -1,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f14d4761-18dc-4ada-a44f-8528a865bc9b' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'NotetakerSessionID')) BEGIN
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
            'f14d4761-18dc-4ada-a44f-8528a865bc9b',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'NotetakerSessionID',
            'Notetaker Session ID',
            'Optional foreign key to the MJ: Notetaker Sessions record capturing audio and transcript for this meeting.',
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
            'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3dd5bbe4-57c0-4e08-95f7-5997d2b386b3' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'ID')) BEGIN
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
            '3dd5bbe4-57c0-4e08-95f7-5997d2b386b3',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'ID',
            'ID',
            'Primary key.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            'newsequentialid()',
            0,
            0,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            1,
            1,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '55d4ae1c-13b2-44d9-b495-d8a1997ba84e' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'MeetingID')) BEGIN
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
            '55d4ae1c-13b2-44d9-b495-d8a1997ba84e',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'MeetingID',
            'Meeting ID',
            'The meeting in which this decision was reached.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            NULL,
            0,
            1,
            0,
            0,
            'D8B37817-4EB1-414C-9273-5977AB80DB63',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c4db054c-2498-494d-a373-680d5a45140e' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'MeetingNoteID')) BEGIN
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
            'c4db054c-2498-494d-a373-680d5a45140e',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'MeetingNoteID',
            'Meeting Note ID',
            'Optional link to the meeting note from which this decision was extracted or published.',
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
            '02892041-B070-475D-9486-5570486DDBEC',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b0e025a9-e39b-4840-96d4-83581d9b7dba' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'AgendaItemID')) BEGIN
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
            'b0e025a9-e39b-4840-96d4-83581d9b7dba',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'AgendaItemID',
            'Agenda Item ID',
            'Optional link to the specific agenda item this decision resolved.',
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
            '9C171F1D-86F9-4630-8548-1DC6163272CA',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e36e49d8-1ef4-4bf4-ba61-5f10ecb587b1' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'TranscriptSegmentID')) BEGIN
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
            'e36e49d8-1ef4-4bf4-ba61-5f10ecb587b1',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'TranscriptSegmentID',
            'Transcript Segment ID',
            'Optional foreign key to the supporting MJ: Transcript Segments utterance (reference-only evidence citation governed by core transcript RLS).',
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
            '669F9AC2-2A15-4EE0-8012-3709CD861B7C',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7e2ac147-215a-4d10-a430-0db0e83723b2' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'Title')) BEGIN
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
            '7e2ac147-215a-4d10-a430-0db0e83723b2',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'Title',
            'Title',
            'Short scannable headline summarizing the decision.',
            'nvarchar',
            510,
            0,
            0,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b60541cd-8139-4a34-9044-da0ee588e9c6' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'DecisionText')) BEGIN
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
            'b60541cd-8139-4a34-9044-da0ee588e9c6',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'DecisionText',
            'Decision Text',
            'Full statement of what was decided.',
            'nvarchar',
            -1,
            0,
            0,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8e825d18-ec5e-4a6a-a451-dd91d454864d' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'Rationale')) BEGIN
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
            '8e825d18-ec5e-4a6a-a451-dd91d454864d',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'Rationale',
            'Rationale',
            'Optional context, trade-offs, or reasoning behind the decision.',
            'nvarchar',
            -1,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9160938a-ebb5-4891-8ff3-785444dd3121' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'OwnerPersonID')) BEGIN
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
            '9160938a-ebb5-4891-8ff3-785444dd3121',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'OwnerPersonID',
            'Owner Person ID',
            'Optional BizApps Common Person accountable for executing or upholding this decision.',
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
            '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4757d18d-f12e-47e3-93b4-85904e499336' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'OwnerUserID')) BEGIN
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
            '4757d18d-f12e-47e3-93b4-85904e499336',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'OwnerUserID',
            'Owner User ID',
            'MJ: Users ID of the user who owns this private decision record or is accountable for it.',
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
            'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f3bcf929-7f85-47c3-b2d5-ac455b25df52' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'Scope')) BEGIN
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
            'f3bcf929-7f85-47c3-b2d5-ac455b25df52',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'Scope',
            'Scope',
            'Visibility scope of this decision: Private (default, visible only to OwnerUserID) or Shared (visible to meeting attendees).',
            'nvarchar',
            40,
            0,
            0,
            0,
            'Private',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a57a1906-1a75-42ff-bc20-48c10a32ad94' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'Status')) BEGIN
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
            'a57a1906-1a75-42ff-bc20-48c10a32ad94',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'Status',
            'Status',
            'Lifecycle status of the decision: Proposed, Confirmed, Superseded, or Revoked.',
            'nvarchar',
            40,
            0,
            0,
            0,
            'Confirmed',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '28fb8b21-2c02-4d4d-917a-8cd00eca0ac0' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'DecidedAt')) BEGIN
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
            '28fb8b21-2c02-4d4d-917a-8cd00eca0ac0',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'DecidedAt',
            'Decided At',
            'UTC timestamp when the decision was made or confirmed.',
            'datetimeoffset',
            10,
            34,
            7,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9231cdaa-7190-4bd9-82c0-e05fa991132c' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'PassageRef')) BEGIN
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
            '9231cdaa-7190-4bd9-82c0-e05fa991132c',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'PassageRef',
            'Passage Ref',
            'Optional human-readable timestamp locator referencing the supporting transcript range (for example t=00:14:22-00:15:08).',
            'nvarchar',
            1000,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd766436e-6d2e-4568-a3d3-a09eb620f057' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = '__mj_CreatedAt')) BEGIN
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
            'd766436e-6d2e-4568-a3d3-a09eb620f057',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            '__mj_CreatedAt',
            'Created At',
            NULL,
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'getutcdate()',
            0,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '69745038-f530-4160-8795-071d446d2b63' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = '__mj_UpdatedAt')) BEGIN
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
            '69745038-f530-4160-8795-071d446d2b63',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            '__mj_UpdatedAt',
            'Updated At',
            NULL,
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'getutcdate()',
            0,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c55380df-492d-41cd-8536-2b124586a496' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'ID')) BEGIN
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
            'c55380df-492d-41cd-8536-2b124586a496',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'ID',
            'ID',
            'Primary key.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            'newsequentialid()',
            0,
            0,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            1,
            1,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b65949e3-963e-467a-be5f-29ba2ab28b59' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'MeetingID')) BEGIN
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
            'b65949e3-963e-467a-be5f-29ba2ab28b59',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'MeetingID',
            'Meeting ID',
            'The BizApps Tasks Meeting linked to the core transcript.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            NULL,
            0,
            1,
            0,
            0,
            'D8B37817-4EB1-414C-9273-5977AB80DB63',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '929a805f-6775-4b10-a7f7-f3060e11365d' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'TranscriptID')) BEGIN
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
            '929a805f-6775-4b10-a7f7-f3060e11365d',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'TranscriptID',
            'Transcript ID',
            'Foreign key to the normalized MJ: Transcripts header holding runs, segments, ownership, and visibility.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            NULL,
            0,
            1,
            0,
            0,
            '639299CB-831A-4673-8F6E-7366F6986ACD',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f43645d9-d516-4e34-bf5c-8a2ccc13de07' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'NotetakerSessionID')) BEGIN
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
            'f43645d9-d516-4e34-bf5c-8a2ccc13de07',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'NotetakerSessionID',
            'Notetaker Session ID',
            'Optional foreign key to the MJ: Notetaker Sessions record that produced this transcript.',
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
            'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '86c9c6f1-ea81-4294-b638-97065a7be514' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'IsPrimary')) BEGIN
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
            '86c9c6f1-ea81-4294-b638-97065a7be514',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'IsPrimary',
            'Is Primary',
            'When 1, designates this linked transcript as the primary transcript for the meeting.',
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
            1,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'caa2cd89-8d34-470c-83bc-8ea699b7dc3d' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'LinkedByUserID')) BEGIN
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
            'caa2cd89-8d34-470c-83bc-8ea699b7dc3d',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'LinkedByUserID',
            'Linked By User ID',
            'Optional MJ: Users ID of the user who linked this core transcript to the meeting.',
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
            'E1238F34-2837-EF11-86D4-6045BDEE16E6',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a486f695-dc5f-494e-9744-28f1adfeb5fb' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'LinkedAt')) BEGIN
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
            'a486f695-dc5f-494e-9744-28f1adfeb5fb',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'LinkedAt',
            'Linked At',
            'UTC timestamp when this core transcript was linked to the meeting.',
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'sysdatetimeoffset()',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e80506a3-0574-42bc-90a2-4776ec15900f' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = '__mj_CreatedAt')) BEGIN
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
            'e80506a3-0574-42bc-90a2-4776ec15900f',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            '__mj_CreatedAt',
            'Created At',
            NULL,
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'getutcdate()',
            0,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd7377a32-07c9-44a8-8024-ae46a63e4c3d' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = '__mj_UpdatedAt')) BEGIN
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
            'd7377a32-07c9-44a8-8024-ae46a63e4c3d',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            '__mj_UpdatedAt',
            'Updated At',
            NULL,
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'getutcdate()',
            0,
            0,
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

/* SQL text to sync entity unique keys (1 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('d24018ab-ac8c-4656-9c94-e1b8602763ed', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Transcript', 'MeetingID,TranscriptID', NULL);

/* SQL text to sync entity indexes (5 added, 0 updated, 1 removed) */
DELETE FROM [${mjSchema}].[EntityIndex] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID' AND [Status] = 'Active';
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8ecea3e5-b4e1-449d-9cc9-f647d0fa75e0', '817A9533-1EF9-4120-8D07-CB18C792934F', 'PK_MeetingTranscript', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing.[Name] = 'PK_MeetingTranscript');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cd99d824-61d9-48e8-ac02-0e22ac5c4836', ei.[ID], 'C55380DF-492D-41CD-8536-2B124586A496', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'PK_MeetingTranscript' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '217abd5f-eb30-4b54-831d-64b4bddc9939', '817A9533-1EF9-4120-8D07-CB18C792934F', 'UQ_MeetingTranscript_Meeting_Transcript', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing.[Name] = 'UQ_MeetingTranscript_Meeting_Transcript');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3ed8d5d6-0968-4d08-b689-14c13b790b91', ei.[ID], 'B65949E3-963E-467A-BE5F-29BA2AB28B59', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'UQ_MeetingTranscript_Meeting_Transcript' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0bcbc977-6c79-4fc4-be7b-70d9b6db7807', ei.[ID], '929A805F-6775-4B10-A7F7-F3060E11365D', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'UQ_MeetingTranscript_Meeting_Transcript' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8c424fec-8f2f-4802-83bb-f1d3b994202f', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_MeetingDecision_MeetingID_Scope', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'IDX_MeetingDecision_MeetingID_Scope');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5954384e-cd7c-481b-b1b9-5d28b3c3e63d', ei.[ID], '55D4AE1C-13B2-44D9-B495-D8A1997BA84E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_MeetingDecision_MeetingID_Scope' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c5568c72-b03c-4977-bd97-68cb0f9b36c2', ei.[ID], 'F3BCF929-7F85-47C3-B2D5-AC455B25DF52', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_MeetingDecision_MeetingID_Scope' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8ee09008-44f5-43e8-920a-07f65bb1ad92', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'PK_MeetingDecision', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'PK_MeetingDecision');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3bac3a54-da44-4d1f-a5e1-f9bbd0593bdc', ei.[ID], '3DD5BBE4-57C0-4E08-95F7-5997D2B386B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'PK_MeetingDecision' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '59fb163b-46b7-42fe-9d9d-80043cc8159c', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_Meeting_TranscriptRetry', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([TranscriptNextRetryAt] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_Meeting_TranscriptRetry');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cb3d1d7f-60bb-4d16-b4b8-7e8fa72e8b4e', ei.[ID], '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_Meeting_TranscriptRetry' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5497c8ee-686c-4cf3-90e2-95a470ef9052', ei.[ID], 'D2DB4F50-C61B-48E6-8494-E4E07D4EF7C9', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_Meeting_TranscriptRetry' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);

/* SQL text to set default column width where needed */
EXEC [${mjSchema}].[spSetDefaultColumnWidthWhereNeeded] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to sync 2 entity field value row(s) for entity field ID 377A866A-5358-4E8B-834F-A4C2249C03E2 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('c8f3fce8-d2e2-43f0-9131-f3fe20e02c44', '377A866A-5358-4E8B-834F-A4C2249C03E2', 1, 'Private', 'Private', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('2eac2ce9-24b5-4fd0-bba7-dc6e3466c318', '377A866A-5358-4E8B-834F-A4C2249C03E2', 2, 'Shared', 'Shared', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID 377A866A-5358-4E8B-834F-A4C2249C03E2 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='377A866A-5358-4E8B-834F-A4C2249C03E2';

/* SQL text to sync 2 entity field value row(s) for entity field ID F3BCF929-7F85-47C3-B2D5-AC455B25DF52 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('d919a9bb-e4eb-4539-ab62-a50909f12209', 'F3BCF929-7F85-47C3-B2D5-AC455B25DF52', 1, 'Private', 'Private', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('00a1afba-efa7-4251-91d2-f1d790555155', 'F3BCF929-7F85-47C3-B2D5-AC455B25DF52', 2, 'Shared', 'Shared', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID F3BCF929-7F85-47C3-B2D5-AC455B25DF52 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='F3BCF929-7F85-47C3-B2D5-AC455B25DF52';

/* SQL text to sync 4 entity field value row(s) for entity field ID A57A1906-1A75-42FF-BC20-48C10A32AD94 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('3ac350f0-d8d1-475c-840f-83854b3d6c5a', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 1, 'Confirmed', 'Confirmed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('7003c312-5008-428a-aa47-38ce6e4fd19f', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 2, 'Proposed', 'Proposed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('a3a032a0-df7b-4fee-821f-58ddf829203e', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 3, 'Revoked', 'Revoked', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('19c00ea0-b51d-4834-bada-f2c8a00b617e', 'A57A1906-1A75-42FF-BC20-48C10A32AD94', 4, 'Superseded', 'Superseded', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID A57A1906-1A75-42FF-BC20-48C10A32AD94 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='A57A1906-1A75-42FF-BC20-48C10A32AD94';

/* SQL text to sync 6 entity field value row(s) for entity field ID 62DB74DF-844B-4D45-91CB-88AA14CFA2F6 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('7756d682-9c96-4241-8191-9692f2979780', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 1, 'Completed', 'Completed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('f69169a6-e483-47f6-bcae-42a6d50a904e', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 2, 'Exhausted', 'Exhausted', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('8f655fa4-3964-4799-a140-489921a2b20a', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 3, 'Failed', 'Failed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('765a4861-b47c-4433-8ead-a94deb168552', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 4, 'Fetching', 'Fetching', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('a87bcbc5-e652-4a27-8c83-6e366b2a834a', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 5, 'Not Started', 'Not Started', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('b6bb105b-aebc-4e21-be73-8a7e42076e0b', '62DB74DF-844B-4D45-91CB-88AA14CFA2F6', 6, 'Pending', 'Pending', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID 62DB74DF-844B-4D45-91CB-88AA14CFA2F6 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='62DB74DF-844B-4D45-91CB-88AA14CFA2F6';

/* Deterministic search-flag hygiene — seed name fields */

         UPDATE [${mjSchema}].[EntityField]
         SET [IncludeInUserSearchAPI] = 1,
             [UserSearchPredicateAPI] = 'BeginsWith'
         WHERE [ID] IN (
            SELECT ranked.[ID] FROM (
               SELECT f.[ID],
                      ROW_NUMBER() OVER (
                         PARTITION BY f.[EntityID]
                         ORDER BY f.[Sequence], f.[Name]
                      ) AS rn
               FROM [${mjSchema}].[EntityField] f
               INNER JOIN [${mjSchema}].[Entity] e ON e.[ID] = f.[EntityID]
               WHERE LOWER(f.[Name]) IN ('name','title','firstname','lastname','middlename','displayname','fullname','label')
                 AND f.[AutoUpdateIncludeInUserSearchAPI] = 1
                 AND f.[IncludeInUserSearchAPI] = 0
                 AND ISNULL(f.[IsPrimaryKey], 0) = 0
                 AND ISNULL(f.[IsVirtual], 0) = 0
                 AND LOWER(f.[Type]) IN ('nvarchar','varchar','char','nchar')
                 AND ISNULL(f.[Length], 0) <> -1
                 AND e.[VirtualEntity] = 0
                 AND e.[AllowUserSearchAPI] = 1
                 AND ISNULL(e.[FullTextSearchEnabled], 0) = 0
                 AND NOT ((e.[Name] = 'Logs' OR e.[Name] LIKE '% Logs') OR (e.[Name] = 'Log' OR e.[Name] LIKE '% Log') OR (e.[Name] = 'Runs' OR e.[Name] LIKE '% Runs') OR (e.[Name] = 'Run' OR e.[Name] LIKE '% Run') OR (e.[Name] = 'Run History' OR e.[Name] LIKE '% Run History') OR (e.[Name] = 'Run Steps' OR e.[Name] LIKE '% Run Steps') OR (e.[Name] = 'Run Messages' OR e.[Name] LIKE '% Run Messages') OR (e.[Name] = 'Execution Logs' OR e.[Name] LIKE '% Execution Logs') OR (e.[Name] = 'Details' OR e.[Name] LIKE '% Details') OR (e.[Name] = 'Detail' OR e.[Name] LIKE '% Detail') OR (e.[Name] = 'Lines' OR e.[Name] LIKE '% Lines') OR (e.[Name] = 'Line' OR e.[Name] LIKE '% Line') OR (e.[Name] = 'Items' OR e.[Name] LIKE '% Items') OR (e.[Name] = 'Item' OR e.[Name] LIKE '% Item') OR (e.[Name] = 'Steps' OR e.[Name] LIKE '% Steps') OR (e.[Name] = 'Step' OR e.[Name] LIKE '% Step') OR (e.[Name] = 'Params' OR e.[Name] LIKE '% Params') OR (e.[Name] = 'Param' OR e.[Name] LIKE '% Param') OR (e.[Name] = 'Mappings' OR e.[Name] LIKE '% Mappings') OR (e.[Name] = 'Mapping' OR e.[Name] LIKE '% Mapping') OR (e.[Name] = 'Audit' OR e.[Name] LIKE 'Audit %' OR e.[Name] LIKE '% Audit' OR e.[Name] LIKE '% Audit %') OR (e.[Name] = 'Record Change' OR e.[Name] LIKE 'Record Change %' OR e.[Name] LIKE '% Record Change' OR e.[Name] LIKE '% Record Change %'))
                 AND e.[SchemaName] IN ('${flyway:defaultSchema}')
                 AND NOT EXISTS (
               SELECT 1 FROM [${mjSchema}].[EntityField] f2
               WHERE f2.[EntityID] = e.[ID]
                 AND f2.[IncludeInUserSearchAPI] = 1
            )
            ) ranked
            WHERE ranked.rn <= 3
         );

/* Deterministic search-flag hygiene — clear AllowUserSearchAPI */

         UPDATE [${mjSchema}].[Entity]
         SET [AllowUserSearchAPI] = 0
         WHERE [ID] IN (
            SELECT e.[ID]
            FROM [${mjSchema}].[Entity] e
            WHERE e.[AllowUserSearchAPI] = 1
              AND e.[AutoUpdateAllowUserSearchAPI] = 1
              AND e.[VirtualEntity] = 0
              AND ISNULL(e.[FullTextSearchEnabled], 0) = 0
              AND e.[SchemaName] IN ('${flyway:defaultSchema}')
              AND NOT EXISTS (
               SELECT 1 FROM [${mjSchema}].[EntityField] f2
               WHERE f2.[EntityID] = e.[ID]
                 AND f2.[IncludeInUserSearchAPI] = 1
            )
         );


/* Create Entity Relationship: MJ_BizApps_Tasks: Meeting Agenda Items -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via AgendaItemID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'aff8d514-c560-4353-8569-8589ef049f48' OR ([EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND [RelatedEntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND [RelatedEntityJoinField] = 'AgendaItemID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('aff8d514-c560-4353-8569-8589ef049f48', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'AgendaItemID', 'One To Many', 1, 1, 3, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Transcript Segments -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via TranscriptSegmentID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '589724ae-89d9-44c3-971c-a39ba026781f' OR ([EntityID] = '669F9AC2-2A15-4EE0-8012-3709CD861B7C' AND [RelatedEntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND [RelatedEntityJoinField] = 'TranscriptSegmentID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('589724ae-89d9-44c3-971c-a39ba026781f', '669F9AC2-2A15-4EE0-8012-3709CD861B7C', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'TranscriptSegmentID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Tasks: Meeting Notes -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via MeetingNoteID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '84367158-cbb5-4035-b98f-654611d09ac4' OR ([EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND [RelatedEntityJoinField] = 'MeetingNoteID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('84367158-cbb5-4035-b98f-654611d09ac4', '02892041-B070-475D-9486-5570486DDBEC', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'MeetingNoteID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Tasks: Meetings -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via MeetingID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '96272e18-6185-4c06-bd93-bf7bcb224e8b' OR ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [RelatedEntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND [RelatedEntityJoinField] = 'MeetingID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('96272e18-6185-4c06-bd93-bf7bcb224e8b', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'MeetingID', 'One To Many', 1, 1, 6, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Tasks: Meetings -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via MeetingID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '147e0032-4cb5-4e37-977e-7e62709c101a' OR ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [RelatedEntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND [RelatedEntityJoinField] = 'MeetingID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('147e0032-4cb5-4e37-977e-7e62709c101a', 'D8B37817-4EB1-414C-9273-5977AB80DB63', '817A9533-1EF9-4120-8D07-CB18C792934F', 'MeetingID', 'One To Many', 1, 1, 7, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Notes (One To Many via OwnerUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '29c8657a-230d-43c0-8e27-5f7a4bea3999' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityJoinField] = 'OwnerUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('29c8657a-230d-43c0-8e27-5f7a4bea3999', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02892041-B070-475D-9486-5570486DDBEC', 'OwnerUserID', 'One To Many', 1, 1, 169, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Notes (One To Many via PublishedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '9a8d3a59-e5d6-468c-8e93-4ebf6dbc7f65' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityJoinField] = 'PublishedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('9a8d3a59-e5d6-468c-8e93-4ebf6dbc7f65', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02892041-B070-475D-9486-5570486DDBEC', 'PublishedByUserID', 'One To Many', 1, 1, 170, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via OwnerUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'ade7eda8-576c-4ecc-a527-f63a4d6f151c' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND [RelatedEntityJoinField] = 'OwnerUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('ade7eda8-576c-4ecc-a527-f63a4d6f151c', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'OwnerUserID', 'One To Many', 1, 1, 171, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via LinkedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '21667565-3e42-46c3-baf7-3edef5702dae' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND [RelatedEntityJoinField] = 'LinkedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('21667565-3e42-46c3-baf7-3edef5702dae', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '817A9533-1EF9-4120-8D07-CB18C792934F', 'LinkedByUserID', 'One To Many', 1, 1, 172, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Transcripts -> MJ_BizApps_Tasks: Meeting Notes (One To Many via TranscriptID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '922d7eae-52df-4f4f-adce-2fa20b279464' OR ([EntityID] = '639299CB-831A-4673-8F6E-7366F6986ACD' AND [RelatedEntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityJoinField] = 'TranscriptID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('922d7eae-52df-4f4f-adce-2fa20b279464', '639299CB-831A-4673-8F6E-7366F6986ACD', '02892041-B070-475D-9486-5570486DDBEC', 'TranscriptID', 'One To Many', 1, 1, 4, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Transcripts -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via TranscriptID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'f43992d5-d193-4799-88b9-99bbe6364489' OR ([EntityID] = '639299CB-831A-4673-8F6E-7366F6986ACD' AND [RelatedEntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND [RelatedEntityJoinField] = 'TranscriptID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('f43992d5-d193-4799-88b9-99bbe6364489', '639299CB-831A-4673-8F6E-7366F6986ACD', '817A9533-1EF9-4120-8D07-CB18C792934F', 'TranscriptID', 'One To Many', 1, 1, 5, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Notetaker Sessions -> MJ_BizApps_Tasks: Meetings (One To Many via NotetakerSessionID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '304ffbe1-8be3-48a9-8b98-ed3296a41e30' OR ([EntityID] = 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC' AND [RelatedEntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [RelatedEntityJoinField] = 'NotetakerSessionID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('304ffbe1-8be3-48a9-8b98-ed3296a41e30', 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'NotetakerSessionID', 'One To Many', 1, 1, 4, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Notetaker Sessions -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via NotetakerSessionID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '52fce533-f06e-4bcd-8695-e4c65d4d0087' OR ([EntityID] = 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC' AND [RelatedEntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND [RelatedEntityJoinField] = 'NotetakerSessionID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('52fce533-f06e-4bcd-8695-e4c65d4d0087', 'E50C590A-4FA8-4697-9C21-BD6C3A37F7DC', '817A9533-1EF9-4120-8D07-CB18C792934F', 'NotetakerSessionID', 'One To Many', 1, 1, 5, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: People -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via OwnerPersonID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '2ce28b4d-73f8-4144-9085-273113496c88' OR ([EntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND [RelatedEntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND [RelatedEntityJoinField] = 'OwnerPersonID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('2ce28b4d-73f8-4144-9085-273113496c88', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'OwnerPersonID', 'One To Many', 1, 1, 35, GETUTCDATE(), GETUTCDATE())
   END;

/* SQL text to sync schema info from database schemas */
EXEC [${mjSchema}].[spUpdateSchemaInfoFromDatabase] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to update entity field related entity name field map for entity field ID 55D4AE1C-13B2-44D9-B495-D8A1997BA84E */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='55D4AE1C-13B2-44D9-B495-D8A1997BA84E', @RelatedEntityNameFieldMap='Meeting';

/* SQL text to update entity field related entity name field map for entity field ID 4109A887-F0EF-4BAE-8E48-5911C38DD8DF */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='4109A887-F0EF-4BAE-8E48-5911C38DD8DF', @RelatedEntityNameFieldMap='OwnerUser';

/* SQL text to update entity field related entity name field map for entity field ID B0E025A9-E39B-4840-96D4-83581D9B7DBA */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='B0E025A9-E39B-4840-96D4-83581D9B7DBA', @RelatedEntityNameFieldMap='AgendaItem';

/* SQL text to update entity field related entity name field map for entity field ID 823CEC06-6AD1-4B32-A008-A7978D77C559 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='823CEC06-6AD1-4B32-A008-A7978D77C559', @RelatedEntityNameFieldMap='Transcript';

/* SQL text to update entity field related entity name field map for entity field ID BE8E6A50-A9F1-4E30-8612-BC4B132E2EBF */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='BE8E6A50-A9F1-4E30-8612-BC4B132E2EBF', @RelatedEntityNameFieldMap='PublishedByUser';

/* SQL text to update entity field related entity name field map for entity field ID E36E49D8-1EF4-4BF4-BA61-5F10ECB587B1 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='E36E49D8-1EF4-4BF4-BA61-5F10ECB587B1', @RelatedEntityNameFieldMap='TranscriptSegment';

/* SQL text to update entity field related entity name field map for entity field ID 9160938A-EBB5-4891-8FF3-785444DD3121 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='9160938A-EBB5-4891-8FF3-785444DD3121', @RelatedEntityNameFieldMap='OwnerPerson';

/* SQL text to update entity field related entity name field map for entity field ID 4757D18D-F12E-47E3-93B4-85904E499336 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='4757D18D-F12E-47E3-93B4-85904E499336', @RelatedEntityNameFieldMap='OwnerUser';

/* Index for Foreign Keys for MeetingDecision */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key MeetingID in table MeetingDecision
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingID ON [${flyway:defaultSchema}].[MeetingDecision] ([MeetingID]);

-- Index for foreign key MeetingNoteID in table MeetingDecision
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'MeetingNoteID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID ON [${flyway:defaultSchema}].[MeetingDecision] ([MeetingNoteID]);

-- Index for foreign key AgendaItemID in table MeetingDecision
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID ON [${flyway:defaultSchema}].[MeetingDecision] ([AgendaItemID]);

-- Index for foreign key TranscriptSegmentID in table MeetingDecision
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TranscriptSegmentID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID ON [${flyway:defaultSchema}].[MeetingDecision] ([TranscriptSegmentID]);

-- Index for foreign key OwnerPersonID in table MeetingDecision
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OwnerPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID ON [${flyway:defaultSchema}].[MeetingDecision] ([OwnerPersonID]);

-- Index for foreign key OwnerUserID in table MeetingDecision
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingDecision]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID ON [${flyway:defaultSchema}].[MeetingDecision] ([OwnerUserID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: vwMeetingDecisions
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Decisions
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingDecision
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingDecisions]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingDecisions];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingDecisions]
AS
SELECT
    m.*,
    mjBizAppsTasksMeeting_MeetingID.[Name] AS [Meeting],
    mjBizAppsTasksMeetingAgendaItem_AgendaItemID.[Name] AS [AgendaItem],
    MJTranscriptSegment_TranscriptSegmentID.[SpeakerLabel] AS [TranscriptSegment],
    mjBizAppsCommonPerson_OwnerPersonID.[DisplayName] AS [OwnerPerson],
    MJUser_OwnerUserID.[Name] AS [OwnerUser]
FROM
    [${flyway:defaultSchema}].[MeetingDecision] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[MeetingAgendaItem] AS mjBizAppsTasksMeetingAgendaItem_AgendaItemID
  ON
    [m].[AgendaItemID] = mjBizAppsTasksMeetingAgendaItem_AgendaItemID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[TranscriptSegment] AS MJTranscriptSegment_TranscriptSegmentID
  ON
    [m].[TranscriptSegmentID] = MJTranscriptSegment_TranscriptSegmentID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_OwnerPersonID
  ON
    [m].[OwnerPersonID] = mjBizAppsCommonPerson_OwnerPersonID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_OwnerUserID
  ON
    [m].[OwnerUserID] = MJUser_OwnerUserID.[ID]
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingDecisions] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: Permissions for vwMeetingDecisions
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingDecisions] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: spCreateMeetingDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingDecision
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingDecision]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingDecision];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingDecision]
    @ID uniqueidentifier = NULL,
    @MeetingID uniqueidentifier,
    @MeetingNoteID_Clear bit = 0,
    @MeetingNoteID uniqueidentifier = NULL,
    @AgendaItemID_Clear bit = 0,
    @AgendaItemID uniqueidentifier = NULL,
    @TranscriptSegmentID_Clear bit = 0,
    @TranscriptSegmentID uniqueidentifier = NULL,
    @Title nvarchar(255),
    @DecisionText nvarchar(MAX),
    @Rationale_Clear bit = 0,
    @Rationale nvarchar(MAX) = NULL,
    @OwnerPersonID_Clear bit = 0,
    @OwnerPersonID uniqueidentifier = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @Scope nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @DecidedAt_Clear bit = 0,
    @DecidedAt datetimeoffset = NULL,
    @PassageRef_Clear bit = 0,
    @PassageRef nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingDecision]
            (
                [ID],
                [MeetingID],
                [MeetingNoteID],
                [AgendaItemID],
                [TranscriptSegmentID],
                [Title],
                [DecisionText],
                [Rationale],
                [OwnerPersonID],
                [OwnerUserID],
                [Scope],
                [Status],
                [DecidedAt],
                [PassageRef]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @MeetingID,
                CASE WHEN @MeetingNoteID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingNoteID, NULL) END,
                CASE WHEN @AgendaItemID_Clear = 1 THEN NULL ELSE ISNULL(@AgendaItemID, NULL) END,
                CASE WHEN @TranscriptSegmentID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptSegmentID, NULL) END,
                @Title,
                @DecisionText,
                CASE WHEN @Rationale_Clear = 1 THEN NULL ELSE ISNULL(@Rationale, NULL) END,
                CASE WHEN @OwnerPersonID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerPersonID, NULL) END,
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                ISNULL(@Scope, 'Private'),
                ISNULL(@Status, 'Confirmed'),
                CASE WHEN @DecidedAt_Clear = 1 THEN NULL ELSE ISNULL(@DecidedAt, NULL) END,
                CASE WHEN @PassageRef_Clear = 1 THEN NULL ELSE ISNULL(@PassageRef, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingDecision]
            (
                [MeetingID],
                [MeetingNoteID],
                [AgendaItemID],
                [TranscriptSegmentID],
                [Title],
                [DecisionText],
                [Rationale],
                [OwnerPersonID],
                [OwnerUserID],
                [Scope],
                [Status],
                [DecidedAt],
                [PassageRef]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @MeetingID,
                CASE WHEN @MeetingNoteID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingNoteID, NULL) END,
                CASE WHEN @AgendaItemID_Clear = 1 THEN NULL ELSE ISNULL(@AgendaItemID, NULL) END,
                CASE WHEN @TranscriptSegmentID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptSegmentID, NULL) END,
                @Title,
                @DecisionText,
                CASE WHEN @Rationale_Clear = 1 THEN NULL ELSE ISNULL(@Rationale, NULL) END,
                CASE WHEN @OwnerPersonID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerPersonID, NULL) END,
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                ISNULL(@Scope, 'Private'),
                ISNULL(@Status, 'Confirmed'),
                CASE WHEN @DecidedAt_Clear = 1 THEN NULL ELSE ISNULL(@DecidedAt, NULL) END,
                CASE WHEN @PassageRef_Clear = 1 THEN NULL ELSE ISNULL(@PassageRef, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingDecisions] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingDecision] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Decisions */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingDecision] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: spUpdateMeetingDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingDecision
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingDecision]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingDecision];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingDecision]
    @ID uniqueidentifier,
    @MeetingID uniqueidentifier = NULL,
    @MeetingNoteID_Clear bit = 0,
    @MeetingNoteID uniqueidentifier = NULL,
    @AgendaItemID_Clear bit = 0,
    @AgendaItemID uniqueidentifier = NULL,
    @TranscriptSegmentID_Clear bit = 0,
    @TranscriptSegmentID uniqueidentifier = NULL,
    @Title nvarchar(255) = NULL,
    @DecisionText nvarchar(MAX) = NULL,
    @Rationale_Clear bit = 0,
    @Rationale nvarchar(MAX) = NULL,
    @OwnerPersonID_Clear bit = 0,
    @OwnerPersonID uniqueidentifier = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @Scope nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @DecidedAt_Clear bit = 0,
    @DecidedAt datetimeoffset = NULL,
    @PassageRef_Clear bit = 0,
    @PassageRef nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingDecision]
    SET
        [MeetingID] = ISNULL(@MeetingID, [MeetingID]),
        [MeetingNoteID] = CASE WHEN @MeetingNoteID_Clear = 1 THEN NULL ELSE ISNULL(@MeetingNoteID, [MeetingNoteID]) END,
        [AgendaItemID] = CASE WHEN @AgendaItemID_Clear = 1 THEN NULL ELSE ISNULL(@AgendaItemID, [AgendaItemID]) END,
        [TranscriptSegmentID] = CASE WHEN @TranscriptSegmentID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptSegmentID, [TranscriptSegmentID]) END,
        [Title] = ISNULL(@Title, [Title]),
        [DecisionText] = ISNULL(@DecisionText, [DecisionText]),
        [Rationale] = CASE WHEN @Rationale_Clear = 1 THEN NULL ELSE ISNULL(@Rationale, [Rationale]) END,
        [OwnerPersonID] = CASE WHEN @OwnerPersonID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerPersonID, [OwnerPersonID]) END,
        [OwnerUserID] = CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, [OwnerUserID]) END,
        [Scope] = ISNULL(@Scope, [Scope]),
        [Status] = ISNULL(@Status, [Status]),
        [DecidedAt] = CASE WHEN @DecidedAt_Clear = 1 THEN NULL ELSE ISNULL(@DecidedAt, [DecidedAt]) END,
        [PassageRef] = CASE WHEN @PassageRef_Clear = 1 THEN NULL ELSE ISNULL(@PassageRef, [PassageRef]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingDecisions] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingDecisions]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingDecision] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingDecision table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingDecision]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingDecision];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingDecision
ON [${flyway:defaultSchema}].[MeetingDecision]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingDecision]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingDecision] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Decisions */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingDecision] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Tasks: Meeting Decisions */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Decisions
-- Item: spDeleteMeetingDecision
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingDecision
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingDecision]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingDecision];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingDecision]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingDecision]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingDecision] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Decisions */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingDecision] TO [cdp_Developer], [cdp_Integration];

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

/* SQL text to update entity field related entity name field map for entity field ID B65949E3-963E-467A-BE5F-29BA2AB28B59 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='B65949E3-963E-467A-BE5F-29BA2AB28B59', @RelatedEntityNameFieldMap='Meeting';

/* SQL text to update entity field related entity name field map for entity field ID F14D4761-18DC-4ADA-A44F-8528A865BC9B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='F14D4761-18DC-4ADA-A44F-8528A865BC9B', @RelatedEntityNameFieldMap='NotetakerSession';

/* SQL text to update entity field related entity name field map for entity field ID 929A805F-6775-4B10-A7F7-F3060E11365D */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='929A805F-6775-4B10-A7F7-F3060E11365D', @RelatedEntityNameFieldMap='Transcript';

/* SQL text to update entity field related entity name field map for entity field ID F43645D9-D516-4E34-BF5C-8A2CCC13DE07 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='F43645D9-D516-4E34-BF5C-8A2CCC13DE07', @RelatedEntityNameFieldMap='NotetakerSession';

/* SQL text to update entity field related entity name field map for entity field ID CAA2CD89-8D34-470C-83BC-8EA699B7DC3D */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='CAA2CD89-8D34-470C-83BC-8EA699B7DC3D', @RelatedEntityNameFieldMap='LinkedByUser';

/* Index for Foreign Keys for MeetingTranscript */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key MeetingID in table MeetingTranscript
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_MeetingID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingTranscript_MeetingID ON [${flyway:defaultSchema}].[MeetingTranscript] ([MeetingID]);

-- Index for foreign key TranscriptID in table MeetingTranscript
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID ON [${flyway:defaultSchema}].[MeetingTranscript] ([TranscriptID]);

-- Index for foreign key NotetakerSessionID in table MeetingTranscript
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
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
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID ON [${flyway:defaultSchema}].[MeetingTranscript] ([NotetakerSessionID]);

-- Index for foreign key LinkedByUserID in table MeetingTranscript
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[MeetingTranscript]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'LinkedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID ON [${flyway:defaultSchema}].[MeetingTranscript] ([LinkedByUserID]);

/* Base View SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: vwMeetingTranscripts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Tasks: Meeting Transcripts
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  MeetingTranscript
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwMeetingTranscripts]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwMeetingTranscripts];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwMeetingTranscripts]
AS
SELECT
    m.*,
    mjBizAppsTasksMeeting_MeetingID.[Name] AS [Meeting],
    MJTranscript_TranscriptID.[Title] AS [Transcript],
    MJNotetakerSession_NotetakerSessionID.[Title] AS [NotetakerSession],
    MJUser_LinkedByUserID.[Name] AS [LinkedByUser]
FROM
    [${flyway:defaultSchema}].[MeetingTranscript] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Transcript] AS MJTranscript_TranscriptID
  ON
    [m].[TranscriptID] = MJTranscript_TranscriptID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[NotetakerSession] AS MJNotetakerSession_NotetakerSessionID
  ON
    [m].[NotetakerSessionID] = MJNotetakerSession_NotetakerSessionID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_LinkedByUserID
  ON
    [m].[LinkedByUserID] = MJUser_LinkedByUserID.[ID]
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingTranscripts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: Permissions for vwMeetingTranscripts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

GRANT SELECT ON [${flyway:defaultSchema}].[vwMeetingTranscripts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: spCreateMeetingTranscript
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR MeetingTranscript
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateMeetingTranscript]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingTranscript];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateMeetingTranscript]
    @ID uniqueidentifier = NULL,
    @MeetingID uniqueidentifier,
    @TranscriptID uniqueidentifier,
    @NotetakerSessionID_Clear bit = 0,
    @NotetakerSessionID uniqueidentifier = NULL,
    @IsPrimary bit = NULL,
    @LinkedByUserID_Clear bit = 0,
    @LinkedByUserID uniqueidentifier = NULL,
    @LinkedAt datetimeoffset = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[MeetingTranscript]
            (
                [ID],
                [MeetingID],
                [TranscriptID],
                [NotetakerSessionID],
                [IsPrimary],
                [LinkedByUserID],
                [LinkedAt]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @MeetingID,
                @TranscriptID,
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END,
                ISNULL(@IsPrimary, 0),
                CASE WHEN @LinkedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@LinkedByUserID, NULL) END,
                ISNULL(@LinkedAt, sysdatetimeoffset())
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingTranscript]
            (
                [MeetingID],
                [TranscriptID],
                [NotetakerSessionID],
                [IsPrimary],
                [LinkedByUserID],
                [LinkedAt]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @MeetingID,
                @TranscriptID,
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END,
                ISNULL(@IsPrimary, 0),
                CASE WHEN @LinkedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@LinkedByUserID, NULL) END,
                ISNULL(@LinkedAt, sysdatetimeoffset())
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwMeetingTranscripts] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingTranscript] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeetingTranscript] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: spUpdateMeetingTranscript
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR MeetingTranscript
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateMeetingTranscript]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingTranscript];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateMeetingTranscript]
    @ID uniqueidentifier,
    @MeetingID uniqueidentifier = NULL,
    @TranscriptID uniqueidentifier = NULL,
    @NotetakerSessionID_Clear bit = 0,
    @NotetakerSessionID uniqueidentifier = NULL,
    @IsPrimary bit = NULL,
    @LinkedByUserID_Clear bit = 0,
    @LinkedByUserID uniqueidentifier = NULL,
    @LinkedAt datetimeoffset = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingTranscript]
    SET
        [MeetingID] = ISNULL(@MeetingID, [MeetingID]),
        [TranscriptID] = ISNULL(@TranscriptID, [TranscriptID]),
        [NotetakerSessionID] = CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, [NotetakerSessionID]) END,
        [IsPrimary] = ISNULL(@IsPrimary, [IsPrimary]),
        [LinkedByUserID] = CASE WHEN @LinkedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@LinkedByUserID, [LinkedByUserID]) END,
        [LinkedAt] = ISNULL(@LinkedAt, [LinkedAt]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwMeetingTranscripts] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwMeetingTranscripts]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingTranscript] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the MeetingTranscript table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateMeetingTranscript]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateMeetingTranscript];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateMeetingTranscript
ON [${flyway:defaultSchema}].[MeetingTranscript]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[MeetingTranscript]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[MeetingTranscript] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateMeetingTranscript] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Tasks: Meeting Transcripts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Transcripts
-- Item: spDeleteMeetingTranscript
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR MeetingTranscript
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteMeetingTranscript]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingTranscript];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteMeetingTranscript]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[MeetingTranscript]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingTranscript] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Tasks: Meeting Transcripts */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteMeetingTranscript] TO [cdp_Developer], [cdp_Integration];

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

-- Index for foreign key VideoProviderID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID'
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
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'VideoProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID ON [${flyway:defaultSchema}].[Meeting] ([VideoProviderID]);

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
    mjBizAppsTasksVideoProvider_VideoProviderID.[Name] AS [VideoProvider],
    mjBizAppsCommonPerson_OrganizerPersonID.[DisplayName] AS [OrganizerPerson],
    mjBizAppsCommonPerson_CreatedByPersonID.[DisplayName] AS [CreatedByPerson],
    MJNotetakerSession_NotetakerSessionID.[Title] AS [NotetakerSession]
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
    [${flyway:defaultSchema}].[VideoProvider] AS mjBizAppsTasksVideoProvider_VideoProviderID
  ON
    [m].[VideoProviderID] = mjBizAppsTasksVideoProvider_VideoProviderID.[ID]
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
    @VideoProviderID_Clear bit = 0,
    @VideoProviderID uniqueidentifier = NULL,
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
    @NotetakerSessionID uniqueidentifier = NULL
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
                [VideoProviderID],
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
                [NotetakerSessionID]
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
                CASE WHEN @VideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@VideoProviderID, NULL) END,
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
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END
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
                [VideoProviderID],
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
                [NotetakerSessionID]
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
                CASE WHEN @VideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@VideoProviderID, NULL) END,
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
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END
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
    @VideoProviderID_Clear bit = 0,
    @VideoProviderID uniqueidentifier = NULL,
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
    @NotetakerSessionID uniqueidentifier = NULL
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
        [VideoProviderID] = CASE WHEN @VideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@VideoProviderID, [VideoProviderID]) END,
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

/* SQL text to delete unneeded entity fields */

/* SQL text to insert 18 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a2501179-6e69-45d5-8155-101a99585361' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'OwnerUser')) BEGIN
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
            'a2501179-6e69-45d5-8155-101a99585361',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'OwnerUser',
            'Owner User',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2e17023b-d34a-4125-a76a-531efaf7f3b5' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'Transcript')) BEGIN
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
            '2e17023b-d34a-4125-a76a-531efaf7f3b5',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'Transcript',
            'Transcript',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7ac571a7-c877-44f7-9819-2840195f62de' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'PublishedByUser')) BEGIN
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
            '7ac571a7-c877-44f7-9819-2840195f62de',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'PublishedByUser',
            'Published By User',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '072e3f8a-e02c-490f-a4b5-61647b7878ce' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'Type')) BEGIN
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
            '072e3f8a-e02c-490f-a4b5-61647b7878ce',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1adc5104-1e64-4702-8190-d31646580860' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'Series')) BEGIN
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
            '1adc5104-1e64-4702-8190-d31646580860',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '30c88be6-fb1a-41cc-9dbc-700dc6eb7ab8' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'VideoProvider')) BEGIN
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
            '30c88be6-fb1a-41cc-9dbc-700dc6eb7ab8',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'VideoProvider',
            'Video Provider',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '89564ab2-5c50-43e6-92b8-7bd08080764e' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'OrganizerPerson')) BEGIN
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
            '89564ab2-5c50-43e6-92b8-7bd08080764e',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ba1aa4c1-ea2c-476e-a531-a4a2fcb7ed4b' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'CreatedByPerson')) BEGIN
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
            'ba1aa4c1-ea2c-476e-a531-a4a2fcb7ed4b',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '19b8c30e-4157-49e2-b24e-9a22f2ea6971' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'NotetakerSession')) BEGIN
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
            '19b8c30e-4157-49e2-b24e-9a22f2ea6971',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '17d7347e-ee79-4095-bbef-2d8a3951bcf6' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'Meeting')) BEGIN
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
            '17d7347e-ee79-4095-bbef-2d8a3951bcf6',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'Meeting',
            'Meeting',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '35637ac4-3036-4265-979b-724128affa76' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'AgendaItem')) BEGIN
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
            '35637ac4-3036-4265-979b-724128affa76',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'AgendaItem',
            'Agenda Item',
            NULL,
            'nvarchar',
            1000,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6e50cae6-7218-4472-be33-d71e446f87c1' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'TranscriptSegment')) BEGIN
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
            '6e50cae6-7218-4472-be33-d71e446f87c1',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'TranscriptSegment',
            'Transcript Segment',
            NULL,
            'nvarchar',
            400,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c034861e-9543-4131-8b87-e9e87a24f012' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'OwnerPerson')) BEGIN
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
            'c034861e-9543-4131-8b87-e9e87a24f012',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'OwnerPerson',
            'Owner Person',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c04e8ebb-8bd7-404c-9713-5559ead0498b' OR (EntityID = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND Name = 'OwnerUser')) BEGIN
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
            'c04e8ebb-8bd7-404c-9713-5559ead0498b',
            'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97'),
            'OwnerUser',
            'Owner User',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9f753c60-4ff1-499d-bdb9-7d106c13d759' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'Meeting')) BEGIN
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
            '9f753c60-4ff1-499d-bdb9-7d106c13d759',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'Meeting',
            'Meeting',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3b3d8b4d-d48d-405d-901c-5acdc95e744f' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'Transcript')) BEGIN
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
            '3b3d8b4d-d48d-405d-901c-5acdc95e744f',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'Transcript',
            'Transcript',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8aa565db-0b17-456a-86e7-9caf5f3e2cd8' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'NotetakerSession')) BEGIN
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
            '8aa565db-0b17-456a-86e7-9caf5f3e2cd8',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '168090a3-57f7-47e8-8c4e-9cf89a414219' OR (EntityID = '817A9533-1EF9-4120-8D07-CB18C792934F' AND Name = 'LinkedByUser')) BEGIN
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
            '168090a3-57f7-47e8-8c4e-9cf89a414219',
            '817A9533-1EF9-4120-8D07-CB18C792934F', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F'),
            'LinkedByUser',
            'Linked By User',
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

/* SQL text to update existing entity fields from schema (4 scoped entities) */
EXEC [${mjSchema}].[spUpdateExistingEntityFieldsFromSchema] @ExcludedSchemaNames='', @EntityIDs='B49C49C7-B461-4A3A-9A61-BC3FA4C27E97,817A9533-1EF9-4120-8D07-CB18C792934F,02892041-B070-475D-9486-5570486DDBEC,D8B37817-4EB1-414C-9273-5977AB80DB63', @IncludedSchemaNames='${flyway:defaultSchema}';

/* SQL text to sync entity indexes (12 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '265b41d5-f9b4-4358-a588-27949ef142ae', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e9f693c9-f1a6-4858-bab1-3bf0a4e781ca', ei.[ID], '4109A887-F0EF-4BAE-8E48-5911C38DD8DF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '05f60ce0-dce4-4134-9cfa-17dde3de63b0', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8368671f-1933-4c03-9591-27a1bfe7bec0', ei.[ID], 'BE8E6A50-A9F1-4E30-8612-BC4B132E2EBF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5520243a-49bc-480b-aa38-f8b0e9bf1b7a', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'abe74f15-432d-42bb-957c-7295966c9d0d', ei.[ID], '823CEC06-6AD1-4B32-A008-A7978D77C559', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_TranscriptID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cfc684ee-5871-4aca-9d3a-f96e612f03f2', '817A9533-1EF9-4120-8D07-CB18C792934F', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '153940db-719d-48cf-88bb-ff137e0788e7', ei.[ID], 'CAA2CD89-8D34-470C-83BC-8EA699B7DC3D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_LinkedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b0f30758-4cab-4bdd-ab0d-0e03a457d36e', '817A9533-1EF9-4120-8D07-CB18C792934F', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '561d860a-9f61-4119-9ed1-b1ae4c3d6865', ei.[ID], 'F43645D9-D516-4E34-BF5C-8A2CCC13DE07', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_NotetakerSessionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fe40b502-8ef4-43d7-9a63-68a7905cff49', '817A9533-1EF9-4120-8D07-CB18C792934F', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '333fab8c-21bc-4e6a-ac68-91f80218ed8d', ei.[ID], '929A805F-6775-4B10-A7F7-F3060E11365D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '817A9533-1EF9-4120-8D07-CB18C792934F' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_TranscriptID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b5ad7d2f-f265-47b2-9507-ecdb929aae2b', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '649e04f0-eb01-4fa0-95c4-6373ae305f91', ei.[ID], 'B0E025A9-E39B-4840-96D4-83581D9B7DBA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c99e5e2b-24f2-4cf2-9d6b-62e718c5946f', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9a043842-bfaa-437a-a346-1df1aba55bd8', ei.[ID], 'C4DB054C-2498-494D-A373-680D5A45140E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7c120d42-9b0c-4c94-8f26-47feacb7b7e0', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ddae65d0-b97a-4591-8bce-4edf41bc2d5f', ei.[ID], '9160938A-EBB5-4891-8FF3-785444DD3121', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '787bb761-ec63-4203-bab0-85ad0425e06a', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '35d3235b-d528-446c-8c1f-16cff4e677a1', ei.[ID], '4757D18D-F12E-47E3-93B4-85904E499336', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '580907b4-fae4-422b-8cb2-e55b9e5dc0fc', 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97', 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b44ffcf0-2407-4a67-a547-3e3f62a4e7d5', ei.[ID], 'E36E49D8-1EF4-4BF4-BA61-5F10ECB587B1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B49C49C7-B461-4A3A-9A61-BC3FA4C27E97' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_TranscriptSegmentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '419447e5-e7a4-417c-b3ce-2d5a1ea14a40', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7ef2d4e5-d09f-4c98-a529-13ae1ad8ecb9', ei.[ID], 'F14D4761-18DC-4ADA-A44F-8528A865BC9B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_NotetakerSessionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);

/* SQL text to set default column width where needed */
EXEC [${mjSchema}].[spSetDefaultColumnWidthWhereNeeded] @ExcludedSchemaNames='', @IncludedSchemaNames='${flyway:defaultSchema}';
