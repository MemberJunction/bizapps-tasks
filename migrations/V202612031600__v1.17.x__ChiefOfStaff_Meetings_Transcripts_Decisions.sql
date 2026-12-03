-- =============================================================================
-- Migration: V202612031600__v1.17.x__ChiefOfStaff_Meetings_Transcripts_Decisions.sql
-- Description:
--   Unified additive schema for Chief of Staff meetings, transcripts, decisions,
--   and self-maintaining task provenance in BizApps Tasks (Phases T1-T3 +
--   Wave 7 MJNotetakerTranscriptSource; bizapps-tasks#263 / MJ#7139):
--     1. Meeting (ALTER): code-level transcript fetch retry tracking
--        (TranscriptFetchStatus, TranscriptFetchAttempts, TranscriptNextRetryAt,
--        TranscriptLastAttemptAt, TranscriptLastError), soft NotetakerSessionID
--        reference, and filtered retry-polling index.
--     2. MeetingNote (ALTER): per-attendee private/shared scope (defaults to
--        'Private' per D8/D9), OwnerUserID, TranscriptSourceCode, PublishedAt,
--        and PublishedByUserID.
--     3. MeetingDecision (CREATE): first-class decision rows extracted from or
--        authored for meetings with owner, scope, status, and evidence passage.
--     4. MeetingTranscript (CREATE): per-source chunked, searchable meeting
--        transcript records supporting Teams, Zoom, Google Meet, MJ Notetaker,
--        attached files, and pasted text.
--   Strictly additive. CodeGen system columns (__mj_CreatedAt, __mj_UpdatedAt)
--   and FK auto-indexes are left to MemberJunction CodeGen below the banner.
-- =============================================================================

---------------------------------------------------------------------------
-- 1. Meeting: Transcript retry state and NotetakerSessionID reference
---------------------------------------------------------------------------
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
    ADD CONSTRAINT [CK_Meeting_TranscriptFetchStatus]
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
    @value = N'Optional soft reference to an MJ: Notetaker Sessions record capturing audio and transcript for this meeting.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Meeting',
    @level2type = N'COLUMN', @level2name = N'NotetakerSessionID';
GO

---------------------------------------------------------------------------
-- 2. MeetingNote: Per-attendee Private/Shared scope and publish provenance
---------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[MeetingNote]
    ADD [Scope] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL
            CONSTRAINT [DF_MeetingNote_Scope] DEFAULT N'Private',
        [OwnerUserID] UNIQUEIDENTIFIER NULL,
        [TranscriptSourceCode] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
        [PublishedAt] DATETIMEOFFSET NULL,
        [PublishedByUserID] UNIQUEIDENTIFIER NULL;
GO

ALTER TABLE [${flyway:defaultSchema}].[MeetingNote]
    ADD CONSTRAINT [FK_MeetingNote_OwnerUser]
            FOREIGN KEY ([OwnerUserID]) REFERENCES [${mjSchema}].[User]([ID]),
        CONSTRAINT [FK_MeetingNote_PublishedByUser]
            FOREIGN KEY ([PublishedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
        CONSTRAINT [CK_MeetingNote_Scope]
            CHECK ([Scope] IN (N'Private', N'Shared'));
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Visibility scope of this meeting note: Private (default, owned by an individual attendee) or Shared (published for all meeting attendees).',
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
    @value = N'Stable code of the TranscriptSourceBase plug-in that supplied the source transcript (for example TEAMS, ZOOM, GOOGLE_MEET, MJ_NOTETAKER, FILE, or PASTED).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingNote',
    @level2type = N'COLUMN', @level2name = N'TranscriptSourceCode';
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
-- 3. MeetingDecision: First-class structured decision records
---------------------------------------------------------------------------
CREATE TABLE [${flyway:defaultSchema}].[MeetingDecision] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_MeetingDecision_ID] DEFAULT NEWSEQUENTIALID(),
    [MeetingID] UNIQUEIDENTIFIER NOT NULL,
    [MeetingNoteID] UNIQUEIDENTIFIER NULL,
    [AgendaItemID] UNIQUEIDENTIFIER NULL,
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
    @value = N'A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and transcript passage citation.',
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
    @value = N'Visibility scope of this decision: Private (default, visible only to OwnerUserID) or Shared (visible to meeting attendees).',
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
    @value = N'Locator referencing the supporting transcript segment or timestamp range (for example t=00:14:22-00:15:08).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingDecision',
    @level2type = N'COLUMN', @level2name = N'PassageRef';
GO

---------------------------------------------------------------------------
-- 4. MeetingTranscript: Chunked, searchable multi-source transcripts
---------------------------------------------------------------------------
CREATE TABLE [${flyway:defaultSchema}].[MeetingTranscript] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_MeetingTranscript_ID] DEFAULT NEWSEQUENTIALID(),
    [MeetingID] UNIQUEIDENTIFIER NOT NULL,
    [SourceCode] NVARCHAR(50) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL,
    [ExternalTranscriptID] NVARCHAR(255) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [FileID] UNIQUEIDENTIFIER NULL,
    [NotetakerSessionID] UNIQUEIDENTIFIER NULL,
    [OwnerUserID] UNIQUEIDENTIFIER NULL,
    [Scope] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [DF_MeetingTranscript_Scope] DEFAULT N'Private',
    [LanguageCode] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [FullText] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [SegmentsJSON] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    [CharacterCount] INT NULL,
    [ChunkCount] INT NULL,
    [CapturedAt] DATETIMEOFFSET NULL,
    [Status] NVARCHAR(20) COLLATE SQL_Latin1_General_CP1_CI_AS NOT NULL CONSTRAINT [DF_MeetingTranscript_Status] DEFAULT N'Pending',
    [ErrorMessage] NVARCHAR(MAX) COLLATE SQL_Latin1_General_CP1_CI_AS NULL,
    CONSTRAINT [PK_MeetingTranscript] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_MeetingTranscript_Meeting] FOREIGN KEY ([MeetingID]) REFERENCES [${flyway:defaultSchema}].[Meeting]([ID]),
    CONSTRAINT [FK_MeetingTranscript_File] FOREIGN KEY ([FileID]) REFERENCES [${mjSchema}].[File]([ID]),
    CONSTRAINT [FK_MeetingTranscript_OwnerUser] FOREIGN KEY ([OwnerUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [CK_MeetingTranscript_Scope] CHECK ([Scope] IN (N'Private', N'Shared')),
    CONSTRAINT [CK_MeetingTranscript_Status] CHECK ([Status] IN (N'Pending', N'Ready', N'Failed')),
    CONSTRAINT [CK_MeetingTranscript_CharacterCount] CHECK ([CharacterCount] IS NULL OR [CharacterCount] >= 0),
    CONSTRAINT [CK_MeetingTranscript_ChunkCount] CHECK ([ChunkCount] IS NULL OR [ChunkCount] >= 0)
);
GO

CREATE NONCLUSTERED INDEX [IDX_MeetingTranscript_MeetingID_SourceCode]
    ON [${flyway:defaultSchema}].[MeetingTranscript] ([MeetingID], [SourceCode]);
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'A captured transcript for a meeting from any TranscriptSourceBase plug-in (Microsoft Teams, Zoom, Google Meet, MJ Notetaker, attached file, or pasted text), supporting chunked processing and RLS-scoped search.',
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
    @value = N'The meeting this transcript belongs to.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'MeetingID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Stable code identifying the transcript source plug-in (TEAMS, ZOOM, GOOGLE_MEET, MJ_NOTETAKER, FILE, or PASTED).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'SourceCode';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Provider-assigned external identifier for idempotent transcript ingestion and deduplication.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'ExternalTranscriptID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional MJ: Files record storing the raw transcript artifact (VTT, SRT, or plain text).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'FileID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional soft reference to the MJ: Notetaker Sessions record that produced this transcript.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'NotetakerSessionID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'MJ: Users ID of the attendee who fetched or captured this transcript.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'OwnerUserID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Visibility scope of this transcript: Private (default, owned by OwnerUserID) or Shared (visible to meeting attendees).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'Scope';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'BCP-47 language code of the transcript content (for example en-US).',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'LanguageCode';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Normalized plain-text transcript used for chunked summarization and scoped full-text/vector search.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'FullText';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'JSON array of speaker-attributed timestamped transcript segments.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'SegmentsJSON';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Total character length of FullText for chunking budget and diagnostics.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'CharacterCount';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Number of processing chunks produced when summarizing a long transcript.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'ChunkCount';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'UTC timestamp when the transcript was captured or ingested.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'CapturedAt';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Ingestion status of this transcript record: Pending, Ready, or Failed.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'Status';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Diagnostic error message when transcript ingestion or normalization fails.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'MeetingTranscript',
    @level2type = N'COLUMN', @level2name = N'ErrorMessage';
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
         '780730df-4c98-468e-bcb9-cf2331e91b5b',
         'MJ_BizApps_Tasks: Meeting Decisions',
         'Meeting Decisions',
         'A structured decision captured in a meeting, extracted from a transcript or authored manually, with ownership, visibility scope, lifecycle status, and transcript passage citation.',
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
                                    ('22541055-8ED4-4850-8ACD-E5EE1887B15B', '780730df-4c98-468e-bcb9-cf2331e91b5b', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B'), GETUTCDATE(), GETUTCDATE());

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role UI */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('780730df-4c98-468e-bcb9-cf2331e91b5b' AS uniqueidentifier), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('780730df-4c98-468e-bcb9-cf2331e91b5b' AS uniqueidentifier) AND [RoleID] = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role Developer */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('780730df-4c98-468e-bcb9-cf2331e91b5b' AS uniqueidentifier), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('780730df-4c98-468e-bcb9-cf2331e91b5b' AS uniqueidentifier) AND [RoleID] = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Decisions for role Integration */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('780730df-4c98-468e-bcb9-cf2331e91b5b' AS uniqueidentifier), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('780730df-4c98-468e-bcb9-cf2331e91b5b' AS uniqueidentifier) AND [RoleID] = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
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
         '02dc542f-516b-4975-bb6e-c86ce2d67538',
         'MJ_BizApps_Tasks: Meeting Transcripts',
         'Meeting Transcripts',
         'A captured transcript for a meeting from any TranscriptSourceBase plug-in (Microsoft Teams, Zoom, Google Meet, MJ Notetaker, attached file, or pasted text), supporting chunked processing and RLS-scoped search.',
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
                                    ('22541055-8ED4-4850-8ACD-E5EE1887B15B', '02dc542f-516b-4975-bb6e-c86ce2d67538', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = '22541055-8ED4-4850-8ACD-E5EE1887B15B'), GETUTCDATE(), GETUTCDATE());

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role UI */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('02dc542f-516b-4975-bb6e-c86ce2d67538' AS uniqueidentifier), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('02dc542f-516b-4975-bb6e-c86ce2d67538' AS uniqueidentifier) AND [RoleID] = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role Developer */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('02dc542f-516b-4975-bb6e-c86ce2d67538' AS uniqueidentifier), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('02dc542f-516b-4975-bb6e-c86ce2d67538' AS uniqueidentifier) AND [RoleID] = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Tasks: Meeting Transcripts for role Integration */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('02dc542f-516b-4975-bb6e-c86ce2d67538' AS uniqueidentifier), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('02dc542f-516b-4975-bb6e-c86ce2d67538' AS uniqueidentifier) AND [RoleID] = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL text to update existing entities from schema */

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

/* SQL text to insert 44 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2c8d11d6-5d75-46b0-bede-4d6d5a56deb4' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'Scope')) BEGIN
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
            '2c8d11d6-5d75-46b0-bede-4d6d5a56deb4',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fc07c659-9f01-45c1-8bf6-6b3cb689904b' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'OwnerUserID')) BEGIN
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
            'fc07c659-9f01-45c1-8bf6-6b3cb689904b',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'cf59fdea-3a87-45e4-89d2-24e9c40bb36f' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'TranscriptSourceCode')) BEGIN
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
            'cf59fdea-3a87-45e4-89d2-24e9c40bb36f',
            '02892041-B070-475D-9486-5570486DDBEC', -- Entity: MJ_BizApps_Tasks: Meeting Notes
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02892041-B070-475D-9486-5570486DDBEC'),
            'TranscriptSourceCode',
            'Transcript Source Code',
            'Stable code of the TranscriptSourceBase plug-in that supplied the source transcript (for example TEAMS, ZOOM, GOOGLE_MEET, MJ_NOTETAKER, FILE, or PASTED).',
            'nvarchar',
            100,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '13483992-b0bc-4047-841b-6781b789a056' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'PublishedAt')) BEGIN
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
            '13483992-b0bc-4047-841b-6781b789a056',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1d945b0f-a7a9-48ee-b206-37e93601594b' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'PublishedByUserID')) BEGIN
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
            '1d945b0f-a7a9-48ee-b206-37e93601594b',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'bd633990-d98f-478b-8194-08b6f5cc09b9' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptFetchStatus')) BEGIN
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
            'bd633990-d98f-478b-8194-08b6f5cc09b9',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5a459a04-3ebb-499a-be93-4bb72bd88c77' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptFetchAttempts')) BEGIN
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
            '5a459a04-3ebb-499a-be93-4bb72bd88c77',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ca0b81f4-4cf6-491b-bb4a-f81d4829e830' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptNextRetryAt')) BEGIN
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
            'ca0b81f4-4cf6-491b-bb4a-f81d4829e830',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '14e4f739-fbc4-4f7a-bff9-e6294b7fd29f' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptLastAttemptAt')) BEGIN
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
            '14e4f739-fbc4-4f7a-bff9-e6294b7fd29f',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '49c938dc-f8cc-4c67-a37d-c2125271fce3' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'TranscriptLastError')) BEGIN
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
            '49c938dc-f8cc-4c67-a37d-c2125271fce3',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '46fe9fa0-93d7-48f4-86af-b2d71b5c16a0' OR (EntityID = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND Name = 'NotetakerSessionID')) BEGIN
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
            '46fe9fa0-93d7-48f4-86af-b2d71b5c16a0',
            'D8B37817-4EB1-414C-9273-5977AB80DB63', -- Entity: MJ_BizApps_Tasks: Meetings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63'),
            'NotetakerSessionID',
            'Notetaker Session ID',
            'Optional soft reference to an MJ: Notetaker Sessions record capturing audio and transcript for this meeting.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b510a508-53b2-4a54-bfeb-63d7ab6225c2' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'ID')) BEGIN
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
            'b510a508-53b2-4a54-bfeb-63d7ab6225c2',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '90d1a92c-dce9-40ee-bada-66f752fbecfc' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'MeetingID')) BEGIN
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
            '90d1a92c-dce9-40ee-bada-66f752fbecfc',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'MeetingID',
            'Meeting ID',
            'The meeting this transcript belongs to.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9dedc91b-92aa-4815-b7e5-e0e34c8e6a39' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'SourceCode')) BEGIN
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
            '9dedc91b-92aa-4815-b7e5-e0e34c8e6a39',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'SourceCode',
            'Source Code',
            'Stable code identifying the transcript source plug-in (TEAMS, ZOOM, GOOGLE_MEET, MJ_NOTETAKER, FILE, or PASTED).',
            'nvarchar',
            100,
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
            1,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fd3313e1-4e9a-4cdd-99ce-62325f34435c' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'ExternalTranscriptID')) BEGIN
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
            'fd3313e1-4e9a-4cdd-99ce-62325f34435c',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'ExternalTranscriptID',
            'External Transcript ID',
            'Provider-assigned external identifier for idempotent transcript ingestion and deduplication.',
            'nvarchar',
            510,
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
            1,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3a1ae07e-c92a-4ae1-91f5-8c4a815862ac' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'FileID')) BEGIN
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
            '3a1ae07e-c92a-4ae1-91f5-8c4a815862ac',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'FileID',
            'File ID',
            'Optional MJ: Files record storing the raw transcript artifact (VTT, SRT, or plain text).',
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
            '29248F34-2837-EF11-86D4-6045BDEE16E6',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5fa149b6-885f-47a1-a458-5510df218423' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'NotetakerSessionID')) BEGIN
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
            '5fa149b6-885f-47a1-a458-5510df218423',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'NotetakerSessionID',
            'Notetaker Session ID',
            'Optional soft reference to the MJ: Notetaker Sessions record that produced this transcript.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1dd07c24-53fe-433e-9c55-d6cbe54d6347' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'OwnerUserID')) BEGIN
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
            '1dd07c24-53fe-433e-9c55-d6cbe54d6347',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'OwnerUserID',
            'Owner User ID',
            'MJ: Users ID of the attendee who fetched or captured this transcript.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ce5f42d2-07d7-4419-82d1-68bf7d1550ff' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'Scope')) BEGIN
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
            'ce5f42d2-07d7-4419-82d1-68bf7d1550ff',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'Scope',
            'Scope',
            'Visibility scope of this transcript: Private (default, owned by OwnerUserID) or Shared (visible to meeting attendees).',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'cfd1fa00-9fb3-477a-b6c2-b723f8356652' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'LanguageCode')) BEGIN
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
            'cfd1fa00-9fb3-477a-b6c2-b723f8356652',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'LanguageCode',
            'Language Code',
            'BCP-47 language code of the transcript content (for example en-US).',
            'nvarchar',
            40,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9c5771d0-cf32-4169-9290-5a8c9b96b027' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'FullText')) BEGIN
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
            '9c5771d0-cf32-4169-9290-5a8c9b96b027',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'FullText',
            'Full Text',
            'Normalized plain-text transcript used for chunked summarization and scoped full-text/vector search.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '93b6ede4-6f79-418e-b3e3-3ac7e32ee948' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'SegmentsJSON')) BEGIN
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
            '93b6ede4-6f79-418e-b3e3-3ac7e32ee948',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'SegmentsJSON',
            'Segments JSON',
            'JSON array of speaker-attributed timestamped transcript segments.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6e7bee7c-8824-40fa-ab64-2ecb3b5ff44f' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'CharacterCount')) BEGIN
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
            '6e7bee7c-8824-40fa-ab64-2ecb3b5ff44f',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'CharacterCount',
            'Character Count',
            'Total character length of FullText for chunking budget and diagnostics.',
            'int',
            4,
            10,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5fdd04db-76fb-45d3-8384-8fdf47e33b14' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'ChunkCount')) BEGIN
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
            '5fdd04db-76fb-45d3-8384-8fdf47e33b14',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'ChunkCount',
            'Chunk Count',
            'Number of processing chunks produced when summarizing a long transcript.',
            'int',
            4,
            10,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f1b5775b-67f1-4318-835a-c6babfe6f7de' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'CapturedAt')) BEGIN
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
            'f1b5775b-67f1-4318-835a-c6babfe6f7de',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'CapturedAt',
            'Captured At',
            'UTC timestamp when the transcript was captured or ingested.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8b75578e-77e2-46e3-a398-d6cfa0a9e6d6' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'Status')) BEGIN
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
            '8b75578e-77e2-46e3-a398-d6cfa0a9e6d6',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'Status',
            'Status',
            'Ingestion status of this transcript record: Pending, Ready, or Failed.',
            'nvarchar',
            40,
            0,
            0,
            0,
            'Pending',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'dfea6161-18e1-4d11-8453-c3de965d9af5' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'ErrorMessage')) BEGIN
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
            'dfea6161-18e1-4d11-8453-c3de965d9af5',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'ErrorMessage',
            'Error Message',
            'Diagnostic error message when transcript ingestion or normalization fails.',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b3a33dbf-9e15-4f0d-a1ab-9fde16fbfc45' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = '__mj_CreatedAt')) BEGIN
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
            'b3a33dbf-9e15-4f0d-a1ab-9fde16fbfc45',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '505b4c31-a469-4330-af86-ea35ee0752a2' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = '__mj_UpdatedAt')) BEGIN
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
            '505b4c31-a469-4330-af86-ea35ee0752a2',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1328a358-46cf-474d-944e-3cb03f554432' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'ID')) BEGIN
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
            '1328a358-46cf-474d-944e-3cb03f554432',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '104d09b8-4cdb-451f-8af4-7edc677294e3' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'MeetingID')) BEGIN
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
            '104d09b8-4cdb-451f-8af4-7edc677294e3',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e8432dcc-7474-409e-bbfc-daf14aba898e' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'MeetingNoteID')) BEGIN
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
            'e8432dcc-7474-409e-bbfc-daf14aba898e',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '79f333ef-d918-4108-b1a3-28e6a004a8e2' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'AgendaItemID')) BEGIN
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
            '79f333ef-d918-4108-b1a3-28e6a004a8e2',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '68f05875-dc69-4325-a4ad-b0b67dab6114' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'Title')) BEGIN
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
            '68f05875-dc69-4325-a4ad-b0b67dab6114',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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
            1,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'dcfbbe39-a5d5-4827-8eb2-e78ce2d36633' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'DecisionText')) BEGIN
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
            'dcfbbe39-a5d5-4827-8eb2-e78ce2d36633',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f85cbe85-74c8-4c8c-a244-7641bf99b287' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'Rationale')) BEGIN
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
            'f85cbe85-74c8-4c8c-a244-7641bf99b287',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '68d6bc30-1ecd-488f-9f01-365e6499d3dc' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'OwnerPersonID')) BEGIN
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
            '68d6bc30-1ecd-488f-9f01-365e6499d3dc',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fd8120be-8b55-4fac-b018-c3069631563e' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'OwnerUserID')) BEGIN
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
            'fd8120be-8b55-4fac-b018-c3069631563e',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '90eae105-5540-4b67-bd1d-ba7b01856215' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'Scope')) BEGIN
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
            '90eae105-5540-4b67-bd1d-ba7b01856215',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'bd69b0ac-1fc6-487e-969a-437b54bdf51f' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'Status')) BEGIN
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
            'bd69b0ac-1fc6-487e-969a-437b54bdf51f',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b2ff32fd-5511-49c1-a2f1-1cfdadfdaada' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'DecidedAt')) BEGIN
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
            'b2ff32fd-5511-49c1-a2f1-1cfdadfdaada',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ee204b04-342e-4055-867d-77b6ab7d867b' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'PassageRef')) BEGIN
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
            'ee204b04-342e-4055-867d-77b6ab7d867b',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
            'PassageRef',
            'Passage Ref',
            'Locator referencing the supporting transcript segment or timestamp range (for example t=00:14:22-00:15:08).',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4d2a2005-59fa-415c-8e68-21597d57e7d1' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = '__mj_CreatedAt')) BEGIN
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
            '4d2a2005-59fa-415c-8e68-21597d57e7d1',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'de003ffd-16ab-419f-a561-07c09b7bf7be' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = '__mj_UpdatedAt')) BEGIN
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
            'de003ffd-16ab-419f-a561-07c09b7bf7be',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

/* SQL text to sync entity unique keys (39 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('50d9c7f8-f727-4646-a936-c800a04a2b12', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_ApprovalTask', 'ApprovalTaskID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('39f04230-2b8a-482c-9e7d-d7089c2ba44f', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_Part_Round', 'TimesheetID,SubmissionRound,ScopeTaskID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('f0202285-e64c-49f8-88d5-d35a53612de9', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'UQ_TaskAgentRun_Task_Run', 'TaskID,AIAgentRunID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('da3a0596-6586-4622-a612-7b2b3f3a38b9', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'UQ_TaskDependency_Unique', 'TaskID,DependsOnTaskID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('96849a24-eb26-4e79-8c62-0fd44273b4f3', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('0a5db7cd-9e8d-4c96-97f3-020a97aecb56', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('63ff8ec2-5c6c-4745-b860-8a6bf61a67e0', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Meeting', 'MeetingID,EntityID,RecordID', '([MeetingID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('de3021da-fdc7-4f75-8a08-5e622ef7758e', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Series', 'SeriesID,EntityID,RecordID', '([SeriesID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('d5f3d2b0-118e-41b2-b5cf-6e7eba0246e7', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'UQ_TaskRole_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('74ae7b1b-4682-4db5-a32a-4bb28ef9e20a', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'UQ_TaskTimeEntryLink_Target', 'TaskTimeEntryID,EntityID,RecordID,Relationship', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('bec95717-096f-4871-b351-5cb2607a05dc', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'UQ_TaskTag_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('705b18a6-e838-4182-a617-a20a4cb36d80', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('5105ff8a-cad6-4ed6-b9ee-689058b9fd54', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('85030046-78eb-485e-8750-f8f9ecfae47f', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Code', 'TaskTypeID,Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('b88d8d27-42e8-41b6-95f7-ac0d52f7407c', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Name', 'TaskTypeID,Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('aa31b24b-03e8-4ffb-8e4f-8106f8bd5b84', '79634853-B251-4DD5-B1D3-35001E4A0824', 'UQ_VideoProvider_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('44b617b4-f8f7-477f-beb0-0bd66e319176', '79634853-B251-4DD5-B1D3-35001E4A0824', 'UQ_VideoProvider_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('b79e3973-549d-4b34-92b7-503e488a31d2', '79634853-B251-4DD5-B1D3-35001E4A0824', 'UX_VideoProvider_IsDefault', 'IsDefault', '([IsDefault]=(1))');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('c3183fbe-c0c2-4b6f-a987-b98979bb0c95', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'UQ_TaskTimer_Person', 'PersonID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('63830602-e207-4d82-97e4-9afa9fd992cb', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Email', 'MeetingID,Email', '([PersonID] IS NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('80aab1e3-30c0-4f78-b701-55da64fccf82', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Organizer', 'MeetingID', '([Role]=''Organizer'')');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('176900b3-020b-4fdc-9808-17d7f23049ea', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Person', 'MeetingID,PersonID', '([PersonID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('ddb7725b-82d3-4864-9aa2-923c4eb07133', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'UQ_TaskTemplateItemDep_Unique', 'ItemID,DependsOnItemID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('db3f8625-d4c0-4d27-bcf4-02ef5e683cf7', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'UQ_TaskNotificationConfig_TaskType', 'TaskTypeID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('5e799a70-c672-4cf4-a59a-00e452003e8b', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'UQ_WorkReport_Person_Period', 'PersonID,PeriodStart,PeriodEnd', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('8b86e093-4fec-4a1d-ab13-d02bd0589a79', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'UQ_TaskTemplateItemRole_Unique', 'ItemID,RoleID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('16686f94-cb83-472b-9331-7433a57745ed', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'UX_Task_RecurringPlaybook_Org_Period', 'RecurrenceTemplateID,OrganizationID,RecurrencePeriodKey', '([RecurrenceTemplateID] IS NOT NULL AND [OrganizationID] IS NOT NULL AND [RecurrencePeriodKey] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('68a4e74e-f13b-4b6c-a703-606f38588e31', 'B92E802C-5C1B-486D-B021-03E47069502C', 'UQ_TaskLink_Unique', 'TaskID,EntityID,RecordID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('1f34756f-b03e-440d-bce9-a6e31cbdce37', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('0d21e21a-bf79-456e-856c-b7b8bb665d02', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('d430e9f6-cd08-4261-bfbb-9056002c328f', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('766738a7-1ebf-4774-b1fd-a40a991b1742', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Name', 'Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('58f28cde-49e5-4b5f-9f23-b1f80e40de01', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'UQ_TimesheetLink_Target', 'TimesheetID,EntityID,RecordID,Relationship', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('fc48d3be-0be2-483c-b081-bf3938c40329', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'UX_Meeting_Series_Occurrence', 'SeriesID,OccurrenceStartsAt', '([SeriesID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('4f0345ea-034c-487e-8da2-8e788dc4717f', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'UQ_TaskAssignment_Unique', 'TaskID,AssigneeEntityID,AssigneeRecordID,RoleID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('326b4329-2c5c-4108-9012-a3906d0b5af7', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Email', 'SeriesID,Email', '([PersonID] IS NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('53926088-1ae4-482c-9403-aa250d6f9eae', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Person', 'SeriesID,PersonID', '([PersonID] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('e0ae6524-d8fb-4330-9edf-507bcda0f307', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'UQ_TaskTagLink_Unique', 'TaskID,TagID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('f3248a50-a4b1-4e08-8228-7508a0ab51d4', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'UQ_Timesheet_Person_Period', 'PersonID,PeriodStart,PeriodEnd', NULL);

/* SQL text to sync entity indexes (226 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '77b77064-e26e-4405-8018-fd41d3c7bf25', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0f8b6950-9fb5-4e15-9398-827073860270', ei.[ID], '0DD12734-CA7B-42E5-B658-B2BF2B210658', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AgendaItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '576593c2-bcbc-4f54-b257-fa310be41c6c', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '373e0b24-1b71-402e-aa8f-453ba228b7d3', ei.[ID], 'DE0E4D3F-A983-4D85-9C30-7D4A033B72AF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AIPromptRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0aae7f79-a1d4-4bd8-b711-8fdff7f1b6d2', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ArtifactID] IS NOT NULL)', 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '391a1834-539b-4e71-9ea6-0e650399d37a', ei.[ID], '13C9A065-8889-43C8-83BE-209259A0BBDC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_ArtifactID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'eb9f64c1-4bd4-40e7-a2ea-3b7caa8d6be7', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e72c492a-7995-4c68-b22b-053a5a4145d8', ei.[ID], '0278FEAE-9F92-43C6-AFBD-E19EF9712866', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_AuthorPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9a762bb1-52d5-41d2-bc9e-98f1e77a40c3', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f8ef5592-8799-4729-9c90-c14110c60f33', ei.[ID], '8DB670A7-1316-4EEA-99B4-91D32AA896FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '95240fbb-0e4d-4b43-a2ff-18a16edcff16', '02892041-B070-475D-9486-5570486DDBEC', 'PK_MeetingNote', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'PK_MeetingNote');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f75d5211-2fec-4c86-ad0a-f1d4f1cee51e', ei.[ID], '097E582B-9CD6-40BB-A382-152FF2EAB44D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'PK_MeetingNote' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'aa087bbf-6c03-4f81-b104-ff8079f71a54', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5d425150-8939-4059-ad1b-90cb459b3a1a', ei.[ID], '099563E0-AEB7-4EEF-871E-9F2EB3B0CB38', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_CreatedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6d2acbf5-c48e-4f9e-99af-e02600937137', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6f97b84f-20c3-4b24-8243-0806c350740b', ei.[ID], 'C3CE03E6-250D-4CB3-A6C1-9BA1F1FA3A68', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_OrganizerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '53f5de8b-e56a-4442-bc38-810a56df2ab8', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8c54e20d-cc02-467b-a22d-d3887e8dd436', ei.[ID], '5899CC1B-C4AC-44B6-97F4-7F7816FB6276', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0ca5feb8-a293-4de4-84dd-2767b792513e', '02B53C81-832E-428A-8CE8-493189EE4B28', 'IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd99a14ca-cfff-4f66-8659-9a1000767556', ei.[ID], 'CFB8D479-8D27-4C4D-A97D-02B3954E21A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e7b1ee20-2e64-4919-b87b-cb9c09822748', '02B53C81-832E-428A-8CE8-493189EE4B28', 'PK_MeetingSeries', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND existing.[Name] = 'PK_MeetingSeries');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4c84cd89-f91a-4f4e-966d-dcc1976f26da', ei.[ID], '867DF080-F43E-4003-91C1-1DD75F11D8BF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02B53C81-832E-428A-8CE8-493189EE4B28' AND ei.[Name] = 'PK_MeetingSeries' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'af101ec2-ba0b-4116-986a-1922a8172595', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '71bae1e9-2889-4863-8ee6-5a20567fe2fd', ei.[ID], 'DA4B81FD-828E-4B52-B51E-A56A2216A124', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ApprovalTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4c729506-d3bf-4666-85e3-9e70a8b85b56', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5d5a8ce7-7d69-4ec2-a80d-e3b6d67c180b', ei.[ID], '8BEE7526-7AFF-4767-8BA2-6A752B8B7000', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_DecidedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a41caae1-6736-4e51-97e3-a6528922f13c', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '768a0d19-53e0-4431-95cb-903e0565d163', ei.[ID], '313378B3-A046-4A6E-A58D-7D1CE9486988', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_ScopeTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4ac9ee3b-2ef1-4c7a-a32e-9d8284e1734e', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd2bbce45-af52-47c0-bf61-dafcfe6939c5', ei.[ID], '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetApproval_TimesheetID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b592e0ce-5946-4f93-a73f-700e82b8282e', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'IDX_TimesheetApproval_Timesheet', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'IDX_TimesheetApproval_Timesheet');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b82386db-a77a-46db-b403-123fded73c84', ei.[ID], '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_TimesheetApproval_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a2ab89b3-46f5-4503-a591-3428f050fc23', ei.[ID], 'BDBEC7EF-0A27-480E-8DD3-B1697358CF3A', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'IDX_TimesheetApproval_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '30c03b88-80ea-46e1-957a-56c7a4920986', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'PK_TimesheetApproval', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'PK_TimesheetApproval');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b512f16c-421f-4f2d-b1ff-3197708de426', ei.[ID], '4F2AE59E-B44E-457D-8F74-FB49960B042C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'PK_TimesheetApproval' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '96eefe9d-806e-42a8-9c54-669314acdbd5', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_ApprovalTask', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'UQ_TimesheetApproval_ApprovalTask');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '98155de6-f7bd-41b3-a91b-7745f6a184ee', ei.[ID], 'DA4B81FD-828E-4B52-B51E-A56A2216A124', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_ApprovalTask' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7175a434-2422-49bd-9aaa-581c142d4e99', '02C38B1A-6987-463D-8B6B-4C86E0887D42', 'UQ_TimesheetApproval_Part_Round', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND existing.[Name] = 'UQ_TimesheetApproval_Part_Round');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7b7cbc85-f88a-443f-8ab4-24bdb547dc63', ei.[ID], '31C7941C-E273-4217-A603-01A8E961BB25', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_Part_Round' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0aa370fd-e7a6-4ed9-9a2a-494c73b94a50', ei.[ID], 'BDBEC7EF-0A27-480E-8DD3-B1697358CF3A', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_Part_Round' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b64b2cc4-3aa9-4f1e-a4e9-87f2598142dc', ei.[ID], '313378B3-A046-4A6E-A58D-7D1CE9486988', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02C38B1A-6987-463D-8B6B-4C86E0887D42' AND ei.[Name] = 'UQ_TimesheetApproval_Part_Round' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6a92f5b0-0f37-44c8-b7f2-0ae471cf230a', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'IDX_MeetingTranscript_MeetingID_SourceCode', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND existing.[Name] = 'IDX_MeetingTranscript_MeetingID_SourceCode');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e506d6b1-40d8-49d7-a336-31d717677a81', ei.[ID], '90D1A92C-DCE9-40EE-BADA-66F752FBECFC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND ei.[Name] = 'IDX_MeetingTranscript_MeetingID_SourceCode' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3ba55f1d-4299-46de-b6e3-9c53f5bbccad', ei.[ID], '9DEDC91B-92AA-4815-B7E5-E0E34C8E6A39', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND ei.[Name] = 'IDX_MeetingTranscript_MeetingID_SourceCode' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b02c7675-9746-46a2-81bb-6cfa9c5879ed', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'PK_MeetingTranscript', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND existing.[Name] = 'PK_MeetingTranscript');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ead1abfc-c281-4601-bca0-751b1f72a289', ei.[ID], 'B510A508-53B2-4A54-BFEB-63D7AB6225C2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND ei.[Name] = 'PK_MeetingTranscript' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f3760a34-2c9d-47ad-8276-dd8ae715c083', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9ab4734a-99f6-4c94-a17c-cb5781b744d4', ei.[ID], 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_AIAgentRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fb55448f-0c0e-43c8-ba51-e22d2d06986c', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f2bbb0e4-0b78-48f3-b864-bbc2f6d15e13', ei.[ID], '16554986-6995-435A-A9F6-62C837D5FD72', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAgentRun_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '04a83bbb-10d5-4b4c-bcef-b4a8c93b69fb', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'IDX_TaskAgentRun_AIAgentRun', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'IDX_TaskAgentRun_AIAgentRun');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f143b85a-0671-429d-a29c-01cf7465cabb', ei.[ID], 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'IDX_TaskAgentRun_AIAgentRun' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f5ef5078-3cac-44c2-ab4e-d64d3159b4ce', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'PK_TaskAgentRun', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'PK_TaskAgentRun');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '481950cc-b8e4-4c8c-bc83-d21260606b48', ei.[ID], '10A4264B-9519-4C9D-8F43-855A97D402A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'PK_TaskAgentRun' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ce0e5192-c165-489e-ba87-65d08b5a14f8', '03A6558C-487B-4A91-B7C6-0BC1B54A65F3', 'UQ_TaskAgentRun_Task_Run', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND existing.[Name] = 'UQ_TaskAgentRun_Task_Run');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '699da1af-8b09-422f-b6ff-511a1617fae1', ei.[ID], '16554986-6995-435A-A9F6-62C837D5FD72', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'UQ_TaskAgentRun_Task_Run' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5f666f72-233b-4723-897d-e26c9a3ad5aa', ei.[ID], 'AB51A173-82C1-4F42-86A6-8CC30CCD8048', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '03A6558C-487B-4A91-B7C6-0BC1B54A65F3' AND ei.[Name] = 'UQ_TaskAgentRun_Task_Run' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e4afa67e-2958-48c5-a840-328f97c41daa', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '915cc1ec-d9ae-4807-86ec-2421e782dbcf', ei.[ID], 'C1AB9B69-EDB0-4326-9DAD-420D0436C3F1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd66b1532-e968-48c0-8684-ac4512dcd10a', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5c5b66ed-c733-46e6-85cb-4697ac9f6817', ei.[ID], '4DA0EEC6-3DC7-404C-9694-A65E1B58093C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCategory_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0028b7d1-6386-4064-b163-487ff06aecad', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'IX_TaskCategory_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrganizationID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'IX_TaskCategory_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e7ba729a-ebb7-4b9a-b195-436a33d63315', ei.[ID], 'C1AB9B69-EDB0-4326-9DAD-420D0436C3F1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'IX_TaskCategory_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8856b881-e093-49e9-9018-ad469aa52dbd', '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6', 'PK_TaskCategory', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND existing.[Name] = 'PK_TaskCategory');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'adb690db-7237-470f-a469-35b1834219e0', ei.[ID], 'C2856D8E-31D8-4F13-A94A-2254C7427C69', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '06303FA3-48F0-45B7-BC6A-F3EBDFEE5CB6' AND ei.[Name] = 'PK_TaskCategory' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9296de60-3b00-42a1-9e29-3a1eeba92db0', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1aacb671-005e-462e-b068-2915330bbb1d', ei.[ID], '0704AD59-838F-49D6-9891-C5930C890258', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_DependsOnTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'eed566d4-3e8b-48c7-a672-706895496dbe', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c4dbcf90-fd1d-473a-80bb-54b50d259fc2', ei.[ID], '9CCC0485-5B84-4120-9E9B-4D1A89999973', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDependency_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ac472d39-a4ee-48af-ada9-195f07c7eca5', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'PK_TaskDependency', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'PK_TaskDependency');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dc524a21-f762-4b1a-b98d-4fd18cf5a824', ei.[ID], '6C4A40DA-0866-4CA0-9F7D-12EC6064AEF1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'PK_TaskDependency' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cc936bc0-d297-4ba3-97f3-8f52428268f0', '0662FC0F-3F2B-49C9-9BE8-5B59E036044A', 'UQ_TaskDependency_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND existing.[Name] = 'UQ_TaskDependency_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2f5b7de2-19eb-438d-90ec-8aa49a4493af', ei.[ID], '9CCC0485-5B84-4120-9E9B-4D1A89999973', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'UQ_TaskDependency_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b105b96c-96b1-4b59-b489-491b8487d328', ei.[ID], '0704AD59-838F-49D6-9891-C5930C890258', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '0662FC0F-3F2B-49C9-9BE8-5B59E036044A' AND ei.[Name] = 'UQ_TaskDependency_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3ee62046-90e5-4f07-9e76-44cebda142ef', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4cd01c26-4791-4ecb-a8b2-c86913261ac2', ei.[ID], '2352E1F5-18CA-4495-85DA-516FEFC20463', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnAssignActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c69cd688-1af3-4af2-9600-abe2d4f8f15b', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f17add9c-96e6-401c-84a8-d95652f3d26a', ei.[ID], 'A86F3057-5E26-450F-A958-2C1F63DD2A88', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCancelActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b02bbc6e-08d9-4752-b31b-5bc81889a82c', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '16b9fa28-c5da-4d8f-9553-a2706420affb', ei.[ID], '31F3F7CC-C0D0-4DD9-84F1-255BDB54DFAE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCompleteActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2179162e-9c95-4395-998a-f2170b47c350', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1dd3c817-8557-43b8-ba47-491985356c52', ei.[ID], '555144F5-34AE-40A7-8C06-DE892DE859B7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnCreateActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '374ec5c1-967e-4e0d-9a65-3171c9e18588', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f3c8356c-1e9b-4797-8e23-afb5696dc494', ei.[ID], '86E954FA-9304-49F6-AD53-7EA09875FD87', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnOverdueActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f4e382f1-ff37-4f2f-a52a-5f1ac98450bb', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a8d04bb7-6a6b-40a6-b293-1fa3f01ede35', ei.[ID], 'D6D015D3-C9D9-4EAC-B17C-4EAD902B6322', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnPercentChangeActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3d077eef-ac9e-4308-97d3-6108229b167e', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9725e1c6-7d4b-4b73-9564-05a2bdc3c155', ei.[ID], '04B4F98D-F79D-4A84-9F63-FB5FFAC014D5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnRejectActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f35fbb03-b8ad-417e-8b2e-114c1768137b', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7d35e566-e9bb-4073-8447-284d8909f541', ei.[ID], '31C5FB7D-2FD4-4D32-85ED-2E3771A083E0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskType_OnStatusChangeActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'eec59e26-df69-45cc-87e6-a694fbbb75ae', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'PK_TaskType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'PK_TaskType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3ee89930-403e-4f1a-91f7-23812313a43d', ei.[ID], 'B5D4A231-3F9F-45F8-B1E5-3B0FCCABFE8B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'PK_TaskType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b092fca5-2321-4bde-8ffc-a37a6a7425d7', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'UQ_TaskType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fedb351a-197e-4649-bb71-8ea08a913df0', ei.[ID], 'D010DCC4-5E0C-4FE2-BFF4-C35328BF48B0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'UQ_TaskType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9f13a028-a4eb-4b23-902b-ff3fdd4e437d', '1E30141A-826F-4278-BAA9-BBE14D29E606', 'UQ_TaskType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND existing.[Name] = 'UQ_TaskType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '67ad6958-17a3-422e-af08-388f7f1ad496', ei.[ID], '00619351-6557-42B0-B412-1FC4283CB682', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '1E30141A-826F-4278-BAA9-BBE14D29E606' AND ei.[Name] = 'UQ_TaskType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5f5891ae-6e84-40b4-a221-ec24c0163fb8', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f41ec79a-d9f2-49ed-8f5d-ef82598bb620', ei.[ID], '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e891c031-5f88-4375-b866-0025b78873c5', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cc1433a6-51b2-4d25-894a-abc4e1b2c7ca', ei.[ID], 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f551a40b-cda1-4e59-bfef-1c6b006840a6', '3418E742-27E0-4DF9-9030-84EE319851F2', 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '182116b5-0978-4885-9bd7-5b387edb48d5', ei.[ID], '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingLink_SeriesID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c829066d-2848-428c-bf21-5e8a84fd5540', '3418E742-27E0-4DF9-9030-84EE319851F2', 'PK_MeetingLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'PK_MeetingLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a4844b9a-d7a9-40a6-bf4c-d762982f35ba', ei.[ID], 'A8F459DE-0ED1-4C98-9545-2070AD4C5028', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'PK_MeetingLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '047664c7-7960-4587-b719-f04779eb3edf', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Meeting', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([MeetingID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'UX_MeetingLink_Meeting');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9276586c-6593-42f8-99bd-7167179c045b', ei.[ID], 'D5566483-0FF3-4062-B3E9-1B49B4F31487', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7e4a33d8-42d3-4e49-99fc-8b05014fbd44', ei.[ID], '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '658c867d-0fc0-4787-95ca-144c1aa2001f', ei.[ID], '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f9203b2c-ecd7-40b2-84d1-854048e17082', '3418E742-27E0-4DF9-9030-84EE319851F2', 'UX_MeetingLink_Series', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([SeriesID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND existing.[Name] = 'UX_MeetingLink_Series');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2b6ed414-c5e8-4366-9fe5-61873003ae9d', ei.[ID], '18E983F3-AEA7-455F-9553-ECF122CD946D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Series' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dc8896fe-b370-48cd-97cf-b4f6e108531f', ei.[ID], '2444DBA8-3236-4F5C-92C3-9FF53E182466', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Series' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e24f95a6-2e6d-44e2-b46b-c2c074f22e5a', ei.[ID], '4EC6EB44-E01F-4858-A80F-0533C9CFF85A', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '3418E742-27E0-4DF9-9030-84EE319851F2' AND ei.[Name] = 'UX_MeetingLink_Series' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '086e36b0-da65-49f4-baea-3ef5792117a1', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '250fdf67-9906-44cb-89c3-83abb199b53d', ei.[ID], 'C7DB972B-3CB3-48AB-81EF-AC4F4D9801A1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e7cf544a-fded-4fc0-9c44-2beaa6dcdc17', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6f06550e-d045-4fa0-a92f-dc3ed06fb6c8', ei.[ID], '8B69C4D1-C536-4063-B775-FBEE891CCA7A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_AuthorUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fb382de7-7ed5-491c-a0a1-3eab57d53d59', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f8343a2a-4c02-402c-8d42-f11988b26ea8', ei.[ID], '8D0D30AE-8449-4921-B155-3EB275E824D1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_ReportedByAIAgentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4899d0a2-5926-4dd6-b779-15b1efce363b', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '29571681-fc83-4b38-9b9a-ea82f5feafe3', ei.[ID], '228C3AD3-A70A-44AB-8D35-49ACD8450741', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskCheckIn_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'bcc60c80-bfec-4909-b4ba-0cf6ef6586bc', '360CE0DB-7207-4D3C-A35F-2F45C22A5399', 'PK_TaskCheckIn', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND existing.[Name] = 'PK_TaskCheckIn');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '78584efa-537c-4b48-953e-8197ac5a645c', ei.[ID], 'B4B892AF-BAA4-4ECD-A99B-1A34BBB21723', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '360CE0DB-7207-4D3C-A35F-2F45C22A5399' AND ei.[Name] = 'PK_TaskCheckIn' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '77c205d5-d55f-434c-9e68-890646d6a448', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b34f8d50-63d0-48d3-9f90-9c58f4a044e4', ei.[ID], '18D0D5BF-D2BF-4647-B0F1-4FB477D4753F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_AgentRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a43741df-af2e-451e-80a1-6c381e4b2e62', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '10bb77c3-c16c-4282-b170-9fef97e85424', ei.[ID], 'D5514B62-2D3E-4552-A46B-1FDF38E80353', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskRiskAssessment_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a605d7c9-3ee2-47d4-8ea1-9ac80404d75c', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'IX_TaskRiskAssessment_Task_AssessedAt', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'IX_TaskRiskAssessment_Task_AssessedAt');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b4e865ea-217a-451a-ac60-ee0cc6db6ff6', ei.[ID], 'D5514B62-2D3E-4552-A46B-1FDF38E80353', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IX_TaskRiskAssessment_Task_AssessedAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6d2b42ac-8661-40e6-a0eb-54b08dae70fd', ei.[ID], 'FF6995C4-122E-4146-BB29-05EA29FE0D54', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'IX_TaskRiskAssessment_Task_AssessedAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '63825357-45c0-4841-bdf2-d6dda692bfd8', '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE', 'PK_TaskRiskAssessment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND existing.[Name] = 'PK_TaskRiskAssessment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ddec854a-d31c-4c4d-b233-5832160fdfa5', ei.[ID], '1BC39B54-2A9C-41FF-B4AC-C213AE224465', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '4F3289E7-C7D2-4EB1-9975-108CE39BB0CE' AND ei.[Name] = 'PK_TaskRiskAssessment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9322ad6d-9c47-4a5f-85a7-f0a9ad9f3afa', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'PK_TaskRole', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND existing.[Name] = 'PK_TaskRole');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bf7786f4-dd6f-4c53-a5e5-593cd5ab89c1', ei.[ID], '39289AF3-6BB0-4697-981B-8F39C47FEED1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND ei.[Name] = 'PK_TaskRole' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '56d27f91-08c7-442f-b556-7a222c4fb981', '559054C2-8F03-4A66-B4FD-70DE5948ACE2', 'UQ_TaskRole_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND existing.[Name] = 'UQ_TaskRole_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '29ae6b1f-1bc9-49e3-ae00-3a34e1007a59', ei.[ID], '23A93766-7D80-4B7C-BC0B-EF716E8E97AA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '559054C2-8F03-4A66-B4FD-70DE5948ACE2' AND ei.[Name] = 'UQ_TaskRole_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c311240b-d774-4d6a-b239-ab07d68ebbe5', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ad83f784-f6a5-4c19-a250-e7b849214d73', ei.[ID], '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ae4a6008-fe67-4cc3-8390-95b2c4fc4e43', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a1db1a5c-e53f-4442-bace-d71c82c42e31', ei.[ID], 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntryLink_TaskTimeEntryID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5a7224be-da06-4d7d-a397-55a2affd6de0', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'IDX_TaskTimeEntryLink_Entity_Record', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'IDX_TaskTimeEntryLink_Entity_Record');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4e68b0ef-b02f-43df-8154-ebfcaae18921', ei.[ID], '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_TaskTimeEntryLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '55847841-ba8b-46a0-abdd-e568df0102b0', ei.[ID], '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'IDX_TaskTimeEntryLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fc3513b2-a736-4b5f-aa46-5091cdcf3389', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'PK_TaskTimeEntryLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'PK_TaskTimeEntryLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ab24e52d-ffa3-47e0-877e-f474f4c06c6d', ei.[ID], '32C6E1E7-7717-47E7-99B7-5DD4EFD42895', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'PK_TaskTimeEntryLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '56b06ce2-152b-4e78-aef3-39c4fd500016', '5A25B67B-D67D-453F-8340-94BF69CF8CEE', 'UQ_TaskTimeEntryLink_Target', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND existing.[Name] = 'UQ_TaskTimeEntryLink_Target');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dcc07e17-92f2-462e-bec0-2c4ca95306f1', ei.[ID], 'ECFD46FE-63D5-445D-8282-3BC018676CBA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1ca54409-eccb-4df9-a5b8-700a15d7aadc', ei.[ID], '023BF220-43DA-42B1-B24D-331243BDB452', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c023bc46-73aa-4883-aa14-37e63911ad99', ei.[ID], '6721C788-1070-4DC1-876D-F67307AAFEB7', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '905b0961-db46-4745-b6bb-eacd20a0e661', ei.[ID], '3D44D5B8-B4FE-4929-8980-7967F79E8E7D', NULL, 4, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5A25B67B-D67D-453F-8340-94BF69CF8CEE' AND ei.[Name] = 'UQ_TaskTimeEntryLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f97a0141-b688-48b3-b511-21da1ae6fc3d', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'PK_TaskTag', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND existing.[Name] = 'PK_TaskTag');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '615e4a82-010c-4e16-a809-bcf312393fd4', ei.[ID], '133050EE-20CF-45B3-A567-2AA95C0019F2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND ei.[Name] = 'PK_TaskTag' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '94cb295d-2c3d-4286-9e67-ab8e1a009197', '5DB17493-CD0A-4633-80D4-D4A499662C76', 'UQ_TaskTag_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND existing.[Name] = 'UQ_TaskTag_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '41fe5e92-d98c-47ea-8b83-3d7fcd00b105', ei.[ID], 'C7699D28-7075-435B-8A6F-1912B09A3469', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '5DB17493-CD0A-4633-80D4-D4A499662C76' AND ei.[Name] = 'UQ_TaskTag_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '77200dba-9cad-4879-ab61-0652ce03806b', '6615EF77-83F1-49F1-B717-80EC31F77486', 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3b6b20ad-7948-43ea-9639-66f5c08935ab', ei.[ID], 'C885176B-BCCD-4D0A-BDFC-B624394404B4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9f488ae0-63df-4a2a-aaa7-395fcc2d83fa', '6615EF77-83F1-49F1-B717-80EC31F77486', 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ecdd966c-3b95-4377-ab2f-4e94b891afc9', ei.[ID], '4E49C2FD-9527-484D-97ED-2AFE4EE0E3E6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskActivity_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9f52f0e4-6cde-45ab-b828-b2786f534a84', '6615EF77-83F1-49F1-B717-80EC31F77486', 'PK_TaskActivity', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND existing.[Name] = 'PK_TaskActivity');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'eb74fcda-3afe-4c61-808b-7ec024dcda45', ei.[ID], 'E5F115D0-A541-463B-87D1-224FB396E4CF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6615EF77-83F1-49F1-B717-80EC31F77486' AND ei.[Name] = 'PK_TaskActivity' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '847afb3a-cbe6-42a8-9bbf-396593bcbc05', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '53d92b80-02ee-44b5-a37f-255309400df4', ei.[ID], '73405DD0-FAD3-4C48-948D-58D729E26521', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ca6684ba-230a-470d-9a66-36ce0e3c5392', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '990a91af-cd92-48ea-aabb-463c875c19a1', ei.[ID], '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetSchedule_ScopeEntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4d6af45b-4794-4db3-9e05-1f79bd6d7fb0', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'IDX_TimesheetSchedule_Lookup', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'IDX_TimesheetSchedule_Lookup');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5c91ad0f-870f-4de3-a067-af9c19663ceb', ei.[ID], '73405DD0-FAD3-4C48-948D-58D729E26521', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8bd5b44c-f3f4-4d1f-b094-68847bd4fab2', ei.[ID], '2CE5F2B1-19BC-444F-8EBB-96263103B081', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '34d916ab-ea1b-4cc1-825c-e554131cba38', ei.[ID], 'D5C5FBF0-F90A-48CD-A06E-34CEA9B924FE', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7265c131-b07c-4f7d-b200-6064f8bb0b70', ei.[ID], 'F01AC808-CEF3-40E0-8693-CF9CBEB878A7', NULL, 4, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'IDX_TimesheetSchedule_Lookup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9057d439-73a7-4acb-ac02-ff7066e326fb', '6A27830F-A203-4D3E-8ADF-B1085E1F908C', 'PK_TimesheetSchedule', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND existing.[Name] = 'PK_TimesheetSchedule');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '47e9a104-0809-417a-8272-edbb1f6b13f1', ei.[ID], 'DCB405A1-7F31-4016-B177-EB813DF88895', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6A27830F-A203-4D3E-8ADF-B1085E1F908C' AND ei.[Name] = 'PK_TimesheetSchedule' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2e5f8748-a38c-480c-a629-f7dd439cb7a0', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ccdb14a5-23f0-4b7c-b1bd-9d0eb2906b9c', ei.[ID], '62354BB6-0E02-41EE-97E7-F402FEBB9EED', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '46f84242-8c98-43b0-aa50-77c5bbc4fe07', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '720cd8f8-9de9-47d2-a10e-1ecdb9003634', ei.[ID], 'D5CB2596-C53E-411D-A198-8C71DBBF8745', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingType_NotesPromptID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '90ce9655-8240-400a-8376-e61187bf341d', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'PK_MeetingType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'PK_MeetingType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '40dceb92-31e4-4ec5-826d-a1104a184006', ei.[ID], '7D4D4B41-8187-46D6-87B0-A34CAAA744A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'PK_MeetingType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8433170f-6efb-4a18-a52c-fa5e340c92cd', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'UQ_MeetingType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9eaed01c-5d29-49ef-b32f-fa70fc5ff1af', ei.[ID], 'A1F409B1-5577-4B03-981E-7CC316C09853', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'UQ_MeetingType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cfbc67e5-b888-4bd3-99d4-cc324ce7a560', '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4', 'UQ_MeetingType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND existing.[Name] = 'UQ_MeetingType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7d15a445-fe20-42d0-8f01-a1d4efdbbe4d', ei.[ID], '8D1BD6AA-FAC2-424D-A25C-24F0D2F965D4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6AAF3FEB-AC7F-4B1A-AC08-A9AA43AE5AA4' AND ei.[Name] = 'UQ_MeetingType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c1617705-1dff-4b03-895a-4c82c5e5e8e0', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e5303e48-bd1a-4f53-aea1-7d28472c9456', ei.[ID], '910020AC-5D20-486C-97FF-846504F38E63', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnEnterActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7ce66958-52e7-4910-990b-717539435d01', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '367da1fd-f67b-4808-bb53-9144ed12f09d', ei.[ID], '182BF4C0-6850-4641-83A9-C97B8ABD16E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_OnExitActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8ee777ec-c9c2-4857-9515-10286e6a21ce', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6620f8a3-89e2-42a2-a6ea-ad0c1f2f151c', ei.[ID], '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTypeStatus_TaskTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f162e89e-7c99-4836-81df-eb9550197823', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'PK_TaskTypeStatus', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'PK_TaskTypeStatus');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '984017e5-375b-4978-ac57-5dc7a9a45749', ei.[ID], '164ADEB0-E6AA-4CA4-BDD2-09532549A425', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'PK_TaskTypeStatus' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '553fd1c9-9e56-4bc0-9793-742e510d6f0b', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'UQ_TaskTypeStatus_TaskType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '227814da-3511-4c37-9c0d-7947328cab54', ei.[ID], '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6c7045a7-78f8-43c0-a888-3ee0c435aabe', ei.[ID], '6F02DDCA-2018-4F9A-B39E-3F5068D9401D', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4d104e8e-afbd-47fa-ae99-d98aa219beec', '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9', 'UQ_TaskTypeStatus_TaskType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND existing.[Name] = 'UQ_TaskTypeStatus_TaskType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '017d4461-2bfe-4d9b-abb8-d1fa4396560f', ei.[ID], '79A984FE-76F4-4C83-B03F-360369C18898', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e331a084-54f2-4af2-9073-7201b88c1ed6', ei.[ID], '824E1D6B-5A3A-4211-8A05-0DA2E15499C2', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '6C8516B0-D87C-4B57-87F8-474D7FF6CDD9' AND ei.[Name] = 'UQ_TaskTypeStatus_TaskType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c91fea21-257c-47bd-adc6-1fd17b8b846f', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'IDX_MeetingDecision_MeetingID_Scope', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND existing.[Name] = 'IDX_MeetingDecision_MeetingID_Scope');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1dc7ad2a-a7c1-44eb-9e85-4fc82efe6d8a', ei.[ID], '104D09B8-4CDB-451F-8AF4-7EDC677294E3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'IDX_MeetingDecision_MeetingID_Scope' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2bd93f4f-747d-4a9c-891b-e59905b315d6', ei.[ID], '90EAE105-5540-4B67-BD1D-BA7B01856215', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'IDX_MeetingDecision_MeetingID_Scope' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e018d355-dfeb-4fdd-aca3-6e06a0f7df09', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'PK_MeetingDecision', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND existing.[Name] = 'PK_MeetingDecision');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5deefff2-6496-46a5-b8b1-d8fb7e8c7e2a', ei.[ID], '1328A358-46CF-474D-944E-3CB03F554432', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'PK_MeetingDecision' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '600fd39e-45e0-41b3-a491-4b68c0dd648c', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '348a8c13-54fe-4953-af7c-b86821c640d7', ei.[ID], 'DE230AB6-50C3-47EE-9BD8-761CAAC10A01', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_DecidedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5729577d-ebdd-4beb-8336-fc24cc7b4f8b', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b05280a9-8b47-43a8-bb1f-5503e6a40a7a', ei.[ID], '1F74F328-548C-418D-AC2B-ADE7CD40907C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_OutcomeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '247ae748-af00-469c-a3d7-9b3d3c54424c', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6f285938-d20c-4d93-b34e-598f46b4abe5', ei.[ID], 'B075C87D-5E21-4B94-B77A-CC5D2E59D909', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskAssignmentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ec438949-a952-40f1-afb7-35e34eac66ac', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd8cbecef-a6b0-40ae-8ed1-2f65383e407f', ei.[ID], '16B9251A-BCB9-454B-99BC-29CB6C39D590', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskDecision_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '265b6a33-ed19-4506-af3c-7b8b1c0a980f', '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF', 'PK_TaskDecision', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND existing.[Name] = 'PK_TaskDecision');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a25f13b2-b455-43dc-bf4b-ea70f8517cbf', ei.[ID], '9E1A5E43-07A2-4F96-BCA6-0C47444ECFF9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '78EF0BE0-1A0B-48D3-BE06-8524E3CD7FDF' AND ei.[Name] = 'PK_TaskDecision' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e95c3f3a-553d-485e-bb42-e21728406389', '79634853-B251-4DD5-B1D3-35001E4A0824', 'IDX_AUTO_MJ_FKEY_VideoProvider_CredentialID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_VideoProvider_CredentialID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b628c526-382e-4fb4-8be9-7f8d781ded9c', ei.[ID], '38C035DE-701C-4B03-920C-DBCFC6B753D3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_VideoProvider_CredentialID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6e925666-4ce9-458a-b58b-c89ea2fa9f2a', '79634853-B251-4DD5-B1D3-35001E4A0824', 'PK_VideoProvider', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND existing.[Name] = 'PK_VideoProvider');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bb7923aa-8297-474a-950c-37af91be0690', ei.[ID], '8D9FDBBC-67BD-427D-83DF-9CBF6B51B62A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND ei.[Name] = 'PK_VideoProvider' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0007e8b0-2ab8-4680-bb3c-ff8acfdc6771', '79634853-B251-4DD5-B1D3-35001E4A0824', 'UQ_VideoProvider_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND existing.[Name] = 'UQ_VideoProvider_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c541b5f9-a10b-48eb-81cb-63f4521fe7c5', ei.[ID], '38020AD6-CC04-4CD0-9591-30B60B56BC9E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND ei.[Name] = 'UQ_VideoProvider_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '885eb0bb-6380-4b35-8ffc-320cefe63375', '79634853-B251-4DD5-B1D3-35001E4A0824', 'UQ_VideoProvider_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND existing.[Name] = 'UQ_VideoProvider_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c98d7cfe-973b-4ad4-88e6-5dfc1ba4baa8', ei.[ID], '8BECB11A-BF8B-436C-8774-52DC88BC86DB', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND ei.[Name] = 'UQ_VideoProvider_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '48ed0377-b80e-484b-b3f7-b826b6dc7138', '79634853-B251-4DD5-B1D3-35001E4A0824', 'UX_VideoProvider_IsDefault', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([IsDefault]=(1))', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND existing.[Name] = 'UX_VideoProvider_IsDefault');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3aeb54a6-9bdb-46ec-8f3b-0024914e2ff1', ei.[ID], '67AA8309-1039-4554-B846-A9D3BDA3FD9D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '79634853-B251-4DD5-B1D3-35001E4A0824' AND ei.[Name] = 'UX_VideoProvider_IsDefault' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1a0fe610-c355-4311-b2f7-06eb8f23d645', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '825636dd-5a3a-48ea-b3aa-d47d8bc2c6e7', ei.[ID], '9B39D77B-ACEC-40F7-B933-456760238D14', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_CategoryID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c69cacdf-c3df-4552-8bd4-4e7959fc27f8', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '84d9ab56-6653-4df6-b278-4a5539a241a6', ei.[ID], 'B2B8967C-A603-4B3B-B56A-2BAE915208FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7980f0d4-1d2b-43e1-a3a1-e3226fa598b1', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e9a058a8-cb80-4c80-8851-2bf5ce1bd72b', ei.[ID], 'F3908C0C-6C75-4A8D-8C7F-38C9535BFFC2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplate_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '29995ae4-2f28-4935-81cf-21c67b300dbf', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'IX_TaskTemplate_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrganizationID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'IX_TaskTemplate_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '548cd8c5-197f-49a5-a12e-7046d62e625e', ei.[ID], 'B2B8967C-A603-4B3B-B56A-2BAE915208FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'IX_TaskTemplate_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'df2c5803-6aeb-4ee9-8377-c0dbeca5b409', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'PK_TaskTemplate', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND existing.[Name] = 'PK_TaskTemplate');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '547cd1ba-ddbe-4f34-ac44-565194c30eff', ei.[ID], '94FCEABF-A622-4502-820A-9E1F1533567D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND ei.[Name] = 'PK_TaskTemplate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1f770d95-e561-46fc-a60a-1657eb274aa8', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ffa60e82-ed9e-41b3-8b97-60ad5e4cb291', ei.[ID], '033E45DF-D452-4846-BF76-537937EEF114', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2db7c6ca-aeaa-4d00-bfeb-233de96a2c39', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '304bf45a-2c74-4e72-949f-3ebdd91183a0', ei.[ID], 'C331DDD2-06CC-4DEA-833F-BDAEAFC80DB8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimer_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7ac08e72-2eff-4915-a81f-5b18d0cb2290', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'IDX_TaskTimer_Task', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'IDX_TaskTimer_Task');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a7ec2364-6467-4324-8833-d4ecc6dd034d', ei.[ID], 'C331DDD2-06CC-4DEA-833F-BDAEAFC80DB8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'IDX_TaskTimer_Task' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a6effa7f-0f58-4c66-b08d-16009518b806', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'PK_TaskTimer', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'PK_TaskTimer');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cc6d1630-0328-4cdb-bf12-1e655ace3995', ei.[ID], 'DEC85961-3349-4F5E-A436-D24FC71EF6FF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'PK_TaskTimer' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c64f3071-7b66-44b3-a572-f676b3232603', '87C6F7FF-3752-48D2-B382-30B9A4D1CF51', 'UQ_TaskTimer_Person', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND existing.[Name] = 'UQ_TaskTimer_Person');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd290fa3b-274b-4e6e-9aaf-e966c5a36268', ei.[ID], '033E45DF-D452-4846-BF76-537937EEF114', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87C6F7FF-3752-48D2-B382-30B9A4D1CF51' AND ei.[Name] = 'UQ_TaskTimer_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '585dfbda-1551-4715-a8ee-147e6c1531d9', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '53dff3d0-f0a5-4db9-b228-396d883d3f5d', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a4b7bc69-1664-4adf-812a-437b4ca15cc6', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2721743d-c964-460b-833a-135cd695f4d7', ei.[ID], '73883756-7863-4284-8CBF-D406D435D7D1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7195a879-099b-49c2-8138-78ca2a5ef95c', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2c844050-389f-4adf-b711-aca087443d38', ei.[ID], '251F26F7-3D9F-4B1A-AA82-66C121D54F1E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAttendee_UserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '28208375-bfa7-4497-af8b-a8d942b0e2ed', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'PK_MeetingAttendee', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'PK_MeetingAttendee');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a9f9284b-2cfd-4b71-8601-417e13ccf9a0', ei.[ID], '10EA6D37-2EE3-4233-B36B-0F57DA1CB6A4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'PK_MeetingAttendee' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c63dc75b-0952-4ab7-a8b1-430f957ec48f', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Email', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'UX_MeetingAttendee_Email');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dda3522c-b97d-4a75-a17d-29bdcdd5f5ec', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '713a6271-1d53-4f61-a6a2-482f13935b8e', ei.[ID], 'C29FA445-E38E-490A-B9BB-7F2F5325499A', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a1b95b14-aee3-4290-a156-2feaf7ceaa37', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Organizer', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([Role]=''Organizer'')', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'UX_MeetingAttendee_Organizer');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '24a3e766-dae0-4fd1-afe8-c3190a33447e', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Organizer' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6d70b0cf-fd3b-46e3-adec-c67180ee8272', '87EF481F-8E24-4863-B5DE-1E31B17E89F3', 'UX_MeetingAttendee_Person', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND existing.[Name] = 'UX_MeetingAttendee_Person');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a76239f8-d1af-438a-9650-1cad77016eef', ei.[ID], '0E80D78D-2A5F-4C54-88AE-E18959DF40D6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f0c92d1b-5ed0-4b23-8778-594ae1307ada', ei.[ID], '73883756-7863-4284-8CBF-D406D435D7D1', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '87EF481F-8E24-4863-B5DE-1E31B17E89F3' AND ei.[Name] = 'UX_MeetingAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b81f7b10-f567-4780-b0c8-0e1413552c8f', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '666567f5-cf59-4739-9158-855d0dc00d2c', ei.[ID], 'F3EC22F4-D9CD-4C05-A31D-84EFDC3D30DE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_DependsOnItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f749cb84-08e1-46c0-bff5-6bbd2a1f93fd', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'add78868-0d29-451e-bfaf-556a6ee6999f', ei.[ID], '910121C9-19BF-4A58-B76A-491CCE751333', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemDependency_ItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '24c7d2dc-1b49-49ed-85fd-6d06c12f716c', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'PK_TaskTemplateItemDependency', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'PK_TaskTemplateItemDependency');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '78c43db5-88e9-4335-975a-c7ad34b4dc7c', ei.[ID], '6FAC4BFE-77AE-4F46-902B-467ACFFDC4F5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'PK_TaskTemplateItemDependency' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9231f159-496d-4b2b-a2d6-0ad0dd9816ec', '8A30F14C-26FF-476E-8CA1-B10EAD29A428', 'UQ_TaskTemplateItemDep_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND existing.[Name] = 'UQ_TaskTemplateItemDep_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '323794b4-722b-446f-b7a2-95dc1c851df0', ei.[ID], '910121C9-19BF-4A58-B76A-491CCE751333', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'UQ_TaskTemplateItemDep_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '425063bb-f140-4a0c-8af4-beca1cade8ea', ei.[ID], 'F3EC22F4-D9CD-4C05-A31D-84EFDC3D30DE', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '8A30F14C-26FF-476E-8CA1-B10EAD29A428' AND ei.[Name] = 'UQ_TaskTemplateItemDep_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8babb295-2b9c-4700-a761-e0561c5b6fe9', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0f6f0149-f301-4a6b-900b-14a320198b32', ei.[ID], '467E00ED-F642-4F09-B316-FA6159F7392C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_DeferredToMeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e26baf30-8154-41ff-adb9-07e2250911f6', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '74473848-7485-4d01-bd36-da83bfa35694', ei.[ID], '1F36C7FB-F776-4D69-9E39-021E3AA51D91', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_MeetingID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '02cde337-8e93-4d70-8d09-409ab19b974f', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '70914786-480a-4a4c-b013-65f9db3a398b', ei.[ID], '3B19AD0B-10CF-4248-8036-C185CEF7D16A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2e5e21f8-d9ce-49c7-8b5c-39d9b75df37f', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8493caed-9b3c-4566-84cd-efe06c2fbe09', ei.[ID], 'A62402CB-1548-41C0-BCEE-2602A6A23F44', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_PresenterPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ce846ef2-6ca1-48ce-bb44-5525ad489385', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e82baf40-e9d7-46bc-9ebd-22fd48845524', ei.[ID], '65C28E8B-D16C-4F3F-A48E-02A18C5F18F7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingAgendaItem_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b75ce9cf-ab4e-490e-9d43-d1187b31c361', '9C171F1D-86F9-4630-8548-1DC6163272CA', 'PK_MeetingAgendaItem', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND existing.[Name] = 'PK_MeetingAgendaItem');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f4430b1f-a81e-405e-9650-4e4f4dfb6651', ei.[ID], '85F2793A-4930-4265-BD01-FB35E75FCDB5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND ei.[Name] = 'PK_MeetingAgendaItem' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'dadf6754-11c9-4e4a-a967-d8e74d610c3b', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b207af09-d46d-471e-b571-1c0fe875aabf', ei.[ID], '62E69520-B969-41DA-88E0-58EC3AFA0783', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_OverdueActionID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '118408a0-2f4b-4053-b493-c36876360963', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ba17715a-3eba-4bc8-a36c-f61cf6559ff1', ei.[ID], '3A3DC1EE-3B5D-4ECB-9E63-FB061C37951F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationConfig_TaskTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd34c9788-80ed-4e73-85a2-b9269200b55b', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'PK_TaskNotificationConfig', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'PK_TaskNotificationConfig');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd3b4a450-c47c-490b-b0a3-6c02bff75fb8', ei.[ID], '9A5D15D2-BF9C-4566-9CB3-127C036A2297', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'PK_TaskNotificationConfig' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f6c5b246-db48-4242-9ec9-7b83d7dae341', 'A210AF26-629A-4E0A-A90A-1CCE33F5D095', 'UQ_TaskNotificationConfig_TaskType', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND existing.[Name] = 'UQ_TaskNotificationConfig_TaskType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ea1047ab-259c-4a4f-be60-15f9fee94372', ei.[ID], '3A3DC1EE-3B5D-4ECB-9E63-FB061C37951F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A210AF26-629A-4E0A-A90A-1CCE33F5D095' AND ei.[Name] = 'UQ_TaskNotificationConfig_TaskType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '12c77895-4cdc-4130-9505-afea4569aaf3', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '26aa27bc-5e0e-4621-ab5f-e05db35bc211', ei.[ID], '97D8E900-6AF3-4A75-92DA-1EAA66984AAE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_ParentItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6f4e4e25-68eb-4d12-bde5-10a92b305cc4', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0526a3be-c4cf-4261-ac66-3eb383cf340b', ei.[ID], '2E782CEC-CBDF-4FF0-AD79-254E2E2A6C62', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItem_TemplateID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '44964bb3-4909-450f-860c-abb53365e7e7', 'A28FDD91-D380-427E-B374-BCEC56ED75B7', 'PK_TaskTemplateItem', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND existing.[Name] = 'PK_TaskTemplateItem');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '35f92768-7e36-40da-bd56-d901e248c195', ei.[ID], '45CA153F-265A-4AC1-82F3-2EE0F76A0C91', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A28FDD91-D380-427E-B374-BCEC56ED75B7' AND ei.[Name] = 'PK_TaskTemplateItem' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6805917f-af98-4f91-9b0e-21afeb312a43', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ArtifactID] IS NOT NULL)', 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7c020ba3-5460-414e-93aa-3ee26ba560d5', ei.[ID], '8BDD9F20-70ED-45E6-A38F-F83799AE8F3F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ArtifactID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '92513693-7469-409b-bbc1-734aad35f393', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '40571f24-c3c3-4e0d-bfd2-a227f0b12e2a', ei.[ID], '0E7A4D77-5AD4-408A-8331-EE2D6CF84149', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_AuthoredByAgentRunID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ccf43332-f21e-432d-866e-7bbcd26895c7', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9d85c223-4b37-4108-ba9e-e1c9272fdfd3', ei.[ID], 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '35a2c315-c7bd-4b69-89d9-883cef6cd66e', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'db8a1fdc-2561-4cb5-b1fc-97b89447053a', ei.[ID], '884AFCEB-89E4-4DEB-91CF-7334AB075CB2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReport_ReviewedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f39e82bd-43cf-4c3d-a4a9-40609ae436d2', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IX_WorkReport_Person_PeriodEnd', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IX_WorkReport_Person_PeriodEnd');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3c758703-e87c-4e8c-8870-3831cb47c107', ei.[ID], 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_Person_PeriodEnd' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0992a058-9f13-4193-a369-b195545ac0e2', ei.[ID], 'F8887BD2-78F6-429A-B7BD-F814D4F7A37C', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_Person_PeriodEnd' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '877386b8-a139-4137-a572-bb9f318534a4', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'IX_WorkReport_ReviewedByPerson_Status', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'IX_WorkReport_ReviewedByPerson_Status');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b06b9cba-e91b-49f0-84e2-e7543a8568f9', ei.[ID], '884AFCEB-89E4-4DEB-91CF-7334AB075CB2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_ReviewedByPerson_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e2b10dd7-764b-4ab5-b975-fc99d26a2f6a', ei.[ID], '5C7FC965-777E-4B95-8C42-D7372122849B', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'IX_WorkReport_ReviewedByPerson_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '04e7b89e-eb68-47b2-910d-27dff6a5e82a', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'PK_WorkReport', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'PK_WorkReport');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0e2b6389-e710-4b33-b6eb-5b43db26585f', ei.[ID], 'D6B740E7-DFA0-4FD7-9C9C-96BDF9182B0A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'PK_WorkReport' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '22dafb36-907c-475d-ae89-49b82fa79020', 'A9038030-2DBD-48E1-9075-03ED5373B85A', 'UQ_WorkReport_Person_Period', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND existing.[Name] = 'UQ_WorkReport_Person_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8a9094db-aa46-47e9-8305-0886591569fb', ei.[ID], 'EB682468-BFE5-402F-9560-F97A34282275', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'UQ_WorkReport_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3cc3fd9f-2e87-4cd2-a318-d0abf75a1afb', ei.[ID], 'BBB95BB8-04AD-4F28-9408-3C8E9773305D', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'UQ_WorkReport_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3de044b6-e0f1-47e8-ae67-b68ece76fc71', ei.[ID], 'F8887BD2-78F6-429A-B7BD-F814D4F7A37C', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A9038030-2DBD-48E1-9075-03ED5373B85A' AND ei.[Name] = 'UQ_WorkReport_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9b6728b7-813c-4ce7-8569-2b9e01e43acd', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3cfe397a-71a1-47ba-ae0b-b915399cdf8e', ei.[ID], '64A2358A-484A-4C2A-989B-2687DAA39FAD', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_ItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5911e4f5-bc06-4c3f-bfb2-15c6cedce6b1', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fcdbfef4-b827-4072-95be-7d0078878b75', ei.[ID], 'FC504621-F102-43FA-B6AF-820E0FD0C366', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTemplateItemRole_RoleID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '19acdb91-9a29-48de-b71d-525983c21419', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'PK_TaskTemplateItemRole', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'PK_TaskTemplateItemRole');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bde719fb-c175-4c72-85b2-1a56d356ccfb', ei.[ID], '36AA7F8F-44BF-4D37-A1C7-E446D7E95094', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'PK_TaskTemplateItemRole' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a34feb67-c7a6-4ac9-bb71-86b7bdd42683', 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3', 'UQ_TaskTemplateItemRole_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND existing.[Name] = 'UQ_TaskTemplateItemRole_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '05e68c04-13eb-469d-9632-38ae56fac520', ei.[ID], '64A2358A-484A-4C2A-989B-2687DAA39FAD', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'UQ_TaskTemplateItemRole_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f05ac358-777a-41fd-be70-7d03744704de', ei.[ID], 'FC504621-F102-43FA-B6AF-820E0FD0C366', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ABFCFE68-F3AA-4401-A547-0FC01F27E3F3' AND ei.[Name] = 'UQ_TaskTemplateItemRole_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5f92c360-a19f-4bed-bdde-75ac082aa941', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_CategoryID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CategoryID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '498b6581-cea4-4444-8503-23c226ca96c3', ei.[ID], '4E328156-A0FF-4D3F-8C01-C75B89F235A6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CategoryID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7de0b09d-ba81-442e-a199-e22801bf40f3', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '43b4fa4b-7ff2-4223-987e-12aecbfc7fd3', ei.[ID], '0259C564-2DFE-480B-9075-3FD4C71FA46C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_CreatedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e972cd36-15b0-4851-aaa8-c36d823982a3', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7250466b-c846-4bbe-a2dc-b3f685e91ad6', ei.[ID], 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'adc93a31-3590-49f9-8b09-331073f472c1', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a688ca6b-d120-4855-84de-6d744edd915a', ei.[ID], 'D419FC58-9802-454E-8D34-1DFAEBEE7DF4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '88a6e16d-f5e8-4562-8b4c-9c3b013f5ec2', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f9733182-0c0e-48fa-8c90-ee588b69b6a5', ei.[ID], '020F4305-A70A-44EA-B5DA-7242434E2297', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_RecurrenceTemplateID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a556663c-003d-403a-bb0a-8ebfc72b45b5', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'db41a235-b984-4203-bff2-eac300918662', ei.[ID], '70558CBD-0D69-41FB-A453-526878CD83D0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TaskTypeStatusID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7437a6ff-8e7e-40d2-9e7c-13a0c10a928f', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IDX_AUTO_MJ_FKEY_Task_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6ea2e9f8-9fcc-4f5c-bddf-61a506699ec8', ei.[ID], '7EA597ED-DA32-4CBC-A774-AD5E1986586A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Task_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '94e5e907-0b03-4340-b17b-68081c7117cb', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'IX_Task_OrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrganizationID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'IX_Task_OrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '18af459f-8e0a-436b-8baa-c6d2857ae19c', ei.[ID], 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'IX_Task_OrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '04497ac0-9dc6-44a2-b466-e85acc174b28', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'PK_Task', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'PK_Task');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0163ad1c-5324-4fe6-89c3-0c32cea19bff', ei.[ID], 'B8AD1F96-886C-4903-8D8D-FBEBB27BB506', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'PK_Task' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0c733c3e-59f9-4c9b-a7cb-f7bc46938287', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'UX_Task_RecurringPlaybook_Org_Period', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([RecurrenceTemplateID] IS NOT NULL AND [OrganizationID] IS NOT NULL AND [RecurrencePeriodKey] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND existing.[Name] = 'UX_Task_RecurringPlaybook_Org_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '92d0da7b-464d-4f63-98d7-4f99e77b9b9b', ei.[ID], '020F4305-A70A-44EA-B5DA-7242434E2297', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'UX_Task_RecurringPlaybook_Org_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '57d43f8b-89ef-4f49-b1b5-01acf7763a90', ei.[ID], 'FA50B3B5-ED92-44A0-B984-E31DBE368D09', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'UX_Task_RecurringPlaybook_Org_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c721b753-a571-4326-978c-ced0eb93f734', ei.[ID], '7D7DBFB9-615B-4E6F-AB3B-9F9CEF8FBD0E', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND ei.[Name] = 'UX_Task_RecurringPlaybook_Org_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd2738517-fba7-41ac-8e44-5b25abdc5816', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '306ce40c-aaa0-495a-999e-0fe475d75b65', ei.[ID], '926DE279-27FF-43D5-9F02-CB5C8CB25ED5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_ParentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8c4ccb41-abc9-4725-a2fb-652b8d777048', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e5089eb9-6fc7-4b46-992d-671fce9c6dd6', ei.[ID], 'BFF49CE0-1E51-4F11-9D1D-CB1C1D014AD5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4b91c287-4409-4e2a-a5fe-5f6e9183f36d', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '591370d2-276e-4ece-92d6-65fbca840a4e', ei.[ID], '1B0590EB-D333-46E2-BA4C-2328430FD472', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskComment_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'dbd68e33-66d2-482f-bd03-04c4e256889b', 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865', 'PK_TaskComment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND existing.[Name] = 'PK_TaskComment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e60b4266-0d7c-412f-bc99-cd8ed7bb1065', ei.[ID], '1D9BA99A-0CB9-4A1B-A1A9-3D4DE2324CDE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B8B2C72F-44FB-4C6E-9E4F-D42AEE1C1865' AND ei.[Name] = 'PK_TaskComment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2da7a33c-21f2-4769-b94e-2385994a0766', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a07215ef-ffec-48cf-af64-c2c1ea4f401c', ei.[ID], '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6d3e4634-20e6-433e-a39d-213282822149', 'B92E802C-5C1B-486D-B021-03E47069502C', 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cf55bc75-679d-4dd5-b2bb-6b4b232f9aa5', ei.[ID], 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskLink_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f4350727-818c-46a2-a1b6-70b774fe3015', 'B92E802C-5C1B-486D-B021-03E47069502C', 'PK_TaskLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'PK_TaskLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b6a2bb44-655a-482c-a36d-8341669d66fc', ei.[ID], '99B41590-910A-448B-AD24-1E0F5585DA26', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'PK_TaskLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '40f12128-8a0b-40aa-bc77-262f3426311f', 'B92E802C-5C1B-486D-B021-03E47069502C', 'UQ_TaskLink_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND existing.[Name] = 'UQ_TaskLink_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '92d168e9-7219-4317-a63b-65173563a540', ei.[ID], 'C6E39EDF-D1B0-4571-9A35-22A4D7FD595E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'UQ_TaskLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '03a8633f-1675-41f5-aee6-35028a80e13e', ei.[ID], '2DEE15AB-8820-448F-B3CE-AE79A8B82B6F', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'UQ_TaskLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '34944640-729a-476e-b4f6-7c273b62c43b', ei.[ID], '820857F0-CB09-4EBE-AC47-145B55F61814', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B92E802C-5C1B-486D-B021-03E47069502C' AND ei.[Name] = 'UQ_TaskLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2159c59e-310b-4348-992e-186d4d7af070', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'PK_MeetingAgendaItemType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing.[Name] = 'PK_MeetingAgendaItemType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5f8ea222-53a1-41ef-93e2-637ddb19c4f2', ei.[ID], 'FA6CBF53-2A76-4A3F-9B1A-AE765E74CDFF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei.[Name] = 'PK_MeetingAgendaItemType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6dc78ea9-ea80-43b6-ba99-efcd8c5433e0', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing.[Name] = 'UQ_MeetingAgendaItemType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c9cc9855-5a6a-47ac-aab2-607f058cbd18', ei.[ID], '331177A0-9B29-4AA3-8940-6EDF14AA1048', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei.[Name] = 'UQ_MeetingAgendaItemType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '13da38fc-ad19-44a1-a0ca-139cab6194e8', 'C625AAE9-906F-4056-90AC-C655886D3F69', 'UQ_MeetingAgendaItemType_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND existing.[Name] = 'UQ_MeetingAgendaItemType_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5f64549f-7dfa-48ee-a67e-34d1945cf5ab', ei.[ID], '678F782D-06C0-45F6-88A8-D2E762610CB1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C625AAE9-906F-4056-90AC-C655886D3F69' AND ei.[Name] = 'UQ_MeetingAgendaItemType_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '18a9d49d-570f-4e00-b7bc-3b464e4ce0bd', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7ddd9c61-ee46-4b8c-84d8-6411b1078d4b', ei.[ID], '384549E1-5DDD-481C-A809-862C39893966', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ApproverPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c2bcb862-0608-411f-aaf8-97e4a8b606e0', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b5dcf0e0-dc8a-42b0-ad23-e2984f50faa7', ei.[ID], 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeEntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ae90d27f-87fd-4085-90ba-3330830eda90', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4c8a4acc-54b0-455e-b8a6-d792b5165cda', ei.[ID], '690C2A28-5F12-47DE-8580-12E6F0990EC7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_ScopeTaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a76f9466-9552-4126-9ba8-dc2cf3a966ed', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'daa98fd0-8d6a-4d89-ab3a-7d0116e7f0cb', ei.[ID], '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimeApprover_WorkerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a9a2262d-bfb7-47d7-b400-3035b7f743b6', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_ScopeRecord', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ScopeEntityID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_TimeApprover_ScopeRecord');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '96ed3ec7-1303-46cb-b8eb-882ebe6779eb', ei.[ID], 'FE1BF4B9-32B1-4EDC-9E13-DBE524F895A6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeRecord' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cae5ee08-9031-453a-bf5f-0f3c7a84b4ba', ei.[ID], '96BC903C-08E1-45AD-8A02-4078F80383D4', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeRecord' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c28ce755-7579-4eb3-a19c-e8963f6b6f60', ei.[ID], '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeRecord' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0c0c4fe5-50f7-43cd-bb40-a0091f287948', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_ScopeTask', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([ScopeTaskID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_TimeApprover_ScopeTask');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b52a9db4-97e4-4ff3-9146-359ad72d98a4', ei.[ID], '690C2A28-5F12-47DE-8580-12E6F0990EC7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeTask' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '89ec2477-e95a-47fc-8ef7-f2561911300a', ei.[ID], '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_ScopeTask' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '262bcc32-9bfa-483c-9305-be660650d0e0', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'IDX_TimeApprover_Worker', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'IDX_TimeApprover_Worker');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '48a80599-eb9c-4462-8d1d-694f9b89fc0b', ei.[ID], '0C2C4D67-B8A8-442A-9CE8-E2F0D35A183E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_Worker' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '77f47a04-0d03-4fa3-bbe9-ffc5e5f11bc7', ei.[ID], '4B175A4F-EC87-44C5-8A07-7DDE597D6130', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'IDX_TimeApprover_Worker' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a301da31-e684-45d1-8433-f19cc5ed33a2', 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133', 'PK_TimeApprover', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND existing.[Name] = 'PK_TimeApprover');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b5c8af79-0983-469f-b2e7-0cc20af41afa', ei.[ID], 'EFB188D4-046B-4904-B1CC-7CE66B6AADC2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C82F6EF9-B9C4-4387-8C10-F5B59FA24133' AND ei.[Name] = 'PK_TimeApprover' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '332f05c3-1459-405e-8c0a-8b07473f1658', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'PK_TaskDecisionOutcome', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing.[Name] = 'PK_TaskDecisionOutcome');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '54f11325-096f-4e4d-88b1-d7fe5eafd182', ei.[ID], '062009D5-6662-48CE-8DB6-EE9B68EF38C2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei.[Name] = 'PK_TaskDecisionOutcome' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '67264437-afd8-45ce-b0a5-6f55947f92e5', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing.[Name] = 'UQ_TaskDecisionOutcome_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '30f5a853-28e7-4ab7-9516-248b7af06df6', ei.[ID], '1CCF7E45-4E05-4621-ADE8-DEC702A85F30', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei.[Name] = 'UQ_TaskDecisionOutcome_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f79076c3-a18a-43e1-8e0e-c644c5a74e0e', 'D3868906-E957-4061-A79D-6CE7A96DC0ED', 'UQ_TaskDecisionOutcome_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND existing.[Name] = 'UQ_TaskDecisionOutcome_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f0154fa9-8e6a-44a9-9449-e3e1311728e1', ei.[ID], '13307CB7-4C4C-49B1-9DDD-BC6BF31D5AA2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D3868906-E957-4061-A79D-6CE7A96DC0ED' AND ei.[Name] = 'UQ_TaskDecisionOutcome_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b53761ad-656f-4da3-a8b7-add1eb272031', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2e7942e3-c23d-477e-bc49-3d41b2f6d66c', ei.[ID], 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_EntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0b4721b8-df11-4b14-a13c-8090e5dc58f5', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4a07ac10-e4c1-40fc-a7ac-bdb78cf873b3', ei.[ID], '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TimesheetLink_TimesheetID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0fc76c40-540c-43ae-89a2-e5fca48ffee7', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'IDX_TimesheetLink_Entity_Record', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'IDX_TimesheetLink_Entity_Record');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bd1cb49b-4a91-48db-8edb-bb442670ecf2', ei.[ID], 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_TimesheetLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fc209ac4-4d16-4e47-b6b5-4bb7393409aa', ei.[ID], 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'IDX_TimesheetLink_Entity_Record' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fb77dd01-fe43-4f23-9401-03317dc849ae', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'PK_TimesheetLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'PK_TimesheetLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0eff16bd-cc15-4b6f-95be-1ff08f620808', ei.[ID], '008647C6-3662-4DF7-8897-C6A98C0C5330', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'PK_TimesheetLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'adcf55ab-b5b3-4fa7-9ee2-1b7280cea5b5', 'D594B91D-4DE0-4D20-8D71-21F041FA505D', 'UQ_TimesheetLink_Target', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND existing.[Name] = 'UQ_TimesheetLink_Target');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd2d6d340-c096-4446-ae5f-9085b252d1cc', ei.[ID], '19DCC9EA-6024-4C8C-A595-651B4D7915A7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6d3113dd-61fa-43dc-8adb-a8af85a3fa87', ei.[ID], 'D14542B0-ED38-4ECD-83CF-6645EEB5BE2E', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7fbc9f21-d25c-476a-9a10-593bf8cda253', ei.[ID], 'FA2E8A87-CB72-4491-AB69-706BD03F32DA', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '932de5d2-cb95-4c51-ad9b-b63e690e8b8a', ei.[ID], '2EA93151-5257-4972-BE84-6CB41D3541D8', NULL, 4, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D594B91D-4DE0-4D20-8D71-21F041FA505D' AND ei.[Name] = 'UQ_TimesheetLink_Target' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4ca22850-f0a3-4e09-9d40-076934bc9921', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '011fb37d-ddeb-42fb-8537-fd8b6211d0d8', ei.[ID], '974D8B4D-A629-442F-B2ED-F257BED9A76D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_CreatedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '859665fa-0270-4d72-bd02-ed2b6c770483', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '36750cf5-cd08-4eea-beeb-298e5170df02', ei.[ID], '764C5E86-EC9E-4A51-BE4A-C9FB68BFF4AB', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_OrganizerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4f78ffe9-e22d-4589-9f15-64d8599d1439', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2340b7b8-4340-49e5-a2b1-e9a55970575a', ei.[ID], '15E79801-5CB1-463A-B7F3-DC95C99D58E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_SeriesID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4e149c32-5d5f-40fb-8d53-1e44538b1451', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1f71bb1e-c901-4806-bcd4-f51c2d51cc03', ei.[ID], 'A8457025-454C-4428-8C0C-BDC5AD82AF69', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8ac08404-6a05-427d-b418-aacead272ca1', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_TypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '95b078f8-8f73-4135-a2d2-a94ed21a7411', ei.[ID], 'E74A1A70-6545-48B6-939D-DCFF634C18E3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_TypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1da33b90-ad44-4ff2-8fbd-84cf9e9e7aa0', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bc4709e6-1a65-413e-9983-257d831e85c9', ei.[ID], 'D9E32E66-93D9-4689-B94C-81886E712A85', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Meeting_VideoProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b101f299-5f18-431a-9244-4a0ff2b61aac', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'IDX_Meeting_TranscriptRetry', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([TranscriptNextRetryAt] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'IDX_Meeting_TranscriptRetry');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c2d3eeaf-c152-4080-b474-1be1502cc387', ei.[ID], 'BD633990-D98F-478B-8194-08B6F5CC09B9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_Meeting_TranscriptRetry' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ea384a4b-e343-43d6-8de4-728a0a18bbf7', ei.[ID], 'CA0B81F4-4CF6-491B-BB4A-F81D4829E830', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'IDX_Meeting_TranscriptRetry' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1e601547-4d81-4c4d-97a1-539d010edd24', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'PK_Meeting', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'PK_Meeting');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '26ecd218-ce26-45d8-ae34-6d50e5b75aab', ei.[ID], 'C83AFDD2-03D6-4B09-9AE7-6A3E806B254E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'PK_Meeting' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2e4d9bf8-4a84-49e8-abe1-587a4f20d9c1', 'D8B37817-4EB1-414C-9273-5977AB80DB63', 'UX_Meeting_Series_Occurrence', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([SeriesID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND existing.[Name] = 'UX_Meeting_Series_Occurrence');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3a2a93c4-732d-4054-8dc8-41e2347960d8', ei.[ID], '15E79801-5CB1-463A-B7F3-DC95C99D58E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'UX_Meeting_Series_Occurrence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '767576ca-3c13-4c28-b799-d313aae33311', ei.[ID], 'A5DFB76C-7839-474A-B9DA-A7E5EC9080E6', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND ei.[Name] = 'UX_Meeting_Series_Occurrence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '09d7533c-e425-4ef5-82c5-bfec6d134cd1', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8326fa19-8524-47f5-97ba-5dc6519ad24f', ei.[ID], 'D7C0EEA5-0AB9-429C-A21E-B3B9D8E7161E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e1d38f21-071e-44e7-a356-b2c07322611f', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '14da98d6-6d01-4ce7-b725-eab21502b38f', ei.[ID], '74C73051-9DC1-42D9-ADD4-95469FE48087', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_WorkReportItem_WorkReportID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5e6d3d37-414f-4237-a156-60906f97aa52', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'IX_WorkReportItem_WorkReport_Sequence', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'IX_WorkReportItem_WorkReport_Sequence');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '152a9910-4076-4bae-a4e2-75bf75719f92', ei.[ID], '74C73051-9DC1-42D9-ADD4-95469FE48087', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IX_WorkReportItem_WorkReport_Sequence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd028b786-8b4b-4d30-9308-b7620f33070c', ei.[ID], '60CE469E-CC17-49B0-9C68-4C53887F0B86', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'IX_WorkReportItem_WorkReport_Sequence' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6dbcbabd-83fd-4b91-85bd-188bb5112f17', 'D9E9EE62-78CE-4E89-8ED0-35378358E321', 'PK_WorkReportItem', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND existing.[Name] = 'PK_WorkReportItem');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '30615061-f2ed-445d-a6ef-284d5a948b03', ei.[ID], '273826B0-2B87-4A25-A69C-4FB46312B01F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND ei.[Name] = 'PK_WorkReportItem' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9b2fce2f-8979-45d3-ac1e-877d7e5abae5', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5ec90cc2-8b39-43ab-9b37-8290c6fff114', ei.[ID], '66BD853F-28CA-4592-8409-C114EFB477A2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_NotifiedUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3fd7abe8-6e2e-4e43-8b7f-f72055d09c99', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '61822b70-746b-4eb4-8fc8-3884a3ea0e17', ei.[ID], 'E1E634A8-E437-4CF7-9C01-9272A0FD5C35', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskNotificationLog_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6370bfaf-3fd0-4681-8c07-83113efd7a35', 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4', 'PK_TaskNotificationLog', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND existing.[Name] = 'PK_TaskNotificationLog');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5e0436a9-6666-457b-96e1-d708cf046b25', ei.[ID], 'E59D0690-163E-433C-B408-DF6AE4EC4747', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DD0C62ED-7960-4D0A-A1FC-C0E0754DE1D4' AND ei.[Name] = 'PK_TaskNotificationLog' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ceb30fbf-eeec-4119-a343-75cf161123e5', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b8eaa911-792a-49d9-9547-37be83909e14', ei.[ID], 'D472964E-4AAF-44E6-A01A-E2A92AAA44DA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssignedByPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '62f1e7d4-db8d-4d3b-ad6e-c2bd2fa6e622', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '277ba78f-00c4-49c1-a0ad-1c59f1373a8a', ei.[ID], '01494276-140C-474D-A810-56C05F06B47E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_AssigneeEntityID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c81b5d75-36c8-4dab-bb0f-eb11df1be609', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd6c2b9b1-ea0d-4b7b-91c3-5c17e7cc1ddc', ei.[ID], '0B8E91BF-8429-46C3-ACAE-D930B6C032E8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_RoleID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd8f933b0-176b-45ed-9582-7c08a42a2263', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9e76ba29-6efb-4d98-a042-2ea5ebd49049', ei.[ID], '8D982A22-F541-479B-AD71-E30667F21E32', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskAssignment_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9aace7a6-1319-4adc-ae32-5eec9ea7fcfe', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'PK_TaskAssignment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'PK_TaskAssignment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '112ec0b3-0caa-4bff-9113-8581ea5f032b', ei.[ID], '7FFA1073-B7A2-46DF-A943-D10DA3673C9B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'PK_TaskAssignment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6bd4f20f-e058-459e-892c-ed7ca1a2e287', 'DF98E700-1992-442B-B93E-E47379F2CA52', 'UQ_TaskAssignment_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND existing.[Name] = 'UQ_TaskAssignment_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a60bb436-be36-4442-bd99-9b552a5515f3', ei.[ID], '8D982A22-F541-479B-AD71-E30667F21E32', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7e1d7b74-e460-4ce6-84e2-863a21266cd0', ei.[ID], '01494276-140C-474D-A810-56C05F06B47E', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a8a89a24-12c0-42ff-bc28-32e6daedcc82', ei.[ID], 'A88CB22D-56CF-4506-9AC0-22DD89C7481C', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ab9f6476-21b3-4c07-b310-1016baed289c', ei.[ID], '0B8E91BF-8429-46C3-ACAE-D930B6C032E8', NULL, 4, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'DF98E700-1992-442B-B93E-E47379F2CA52' AND ei.[Name] = 'UQ_TaskAssignment_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7edcf349-cd42-4063-ac00-b9a739039543', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f9eee55f-1fda-4713-b599-aef6914f8a75', ei.[ID], 'C729C24F-EDCB-4A72-AE37-C5B3399D1126', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '92e8a91f-317b-4aeb-a691-feac0ff1a913', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd292fe33-f030-4781-b61e-af2828b5efac', ei.[ID], '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_SeriesID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '80765f8a-2a60-4e28-9b05-8a29340a288d', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6cf74f17-b1c2-4420-a68e-0636a2a69129', ei.[ID], '27389469-CC0E-4958-AF50-E3C7181545FE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingSeriesAttendee_UserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '84b01493-e90f-4840-a265-186fa6bcdcab', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'PK_MeetingSeriesAttendee', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'PK_MeetingSeriesAttendee');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '59515f44-7ded-4506-8606-8f1d24bb9f8a', ei.[ID], '267EF6C9-58B0-4271-B942-E68B732E0BBD', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'PK_MeetingSeriesAttendee' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c2653e0b-aa46-40f8-be4c-60860bdc1a25', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Email', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'UX_MeetingSeriesAttendee_Email');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '15146347-30ac-4559-b6bd-fd03a081377a', ei.[ID], '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '53bb4dad-d641-4735-a430-d3b1812df1e4', ei.[ID], '45DB4CE2-68BF-41E7-AD0C-65B44BC5CE97', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Email' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a4c6f0b3-2dd1-4e47-b02b-f733c6cdd091', 'E4283E35-10E3-41AC-AA30-D28890A55D62', 'UX_MeetingSeriesAttendee_Person', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([PersonID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND existing.[Name] = 'UX_MeetingSeriesAttendee_Person');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e2ac183a-80aa-4b33-a844-5c2b26d63f89', ei.[ID], '9D7DC0DD-DED6-4EF1-AB1E-9E64B20BA454', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3c3bb055-323a-4e3d-9db0-c7934b72cdf2', ei.[ID], 'C729C24F-EDCB-4A72-AE37-C5B3399D1126', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E4283E35-10E3-41AC-AA30-D28890A55D62' AND ei.[Name] = 'UX_MeetingSeriesAttendee_Person' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '13aeaf26-1e6c-401c-948f-c64124e960a3', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '484daca3-b890-406c-87b8-5e169e5bf0f0', ei.[ID], '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1c1d894c-7254-4585-b97f-e0c177a22a20', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cae728e7-3c13-4b98-9a1a-a17e3fecd761', ei.[ID], '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e1043d33-ea51-4e38-afe1-321fd3e2e67f', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '647426f3-163e-4231-94d1-c6c95a54c4e9', ei.[ID], '27604C00-3920-4C53-A0A7-182421DB2D65', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTimeEntry_TimesheetID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ae89731d-8005-497a-8109-dc2f82a8306b', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Person_WorkDate', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c1490795-d881-4157-bffc-691bde79a02b', ei.[ID], '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4b3d8637-87d8-461c-a0b9-4de0f7ca0f89', ei.[ID], '74D80D59-9934-4656-BD13-3D919F088ACA', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0c56c8a9-152c-4357-adfd-0a688da63ab1', ei.[ID], 'A4B7B796-99D1-4283-BC8A-94F6DCD24F4F', NULL, 3, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '11f44746-4325-4c6b-a9da-f17a02394ca9', ei.[ID], '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 4, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a55ed0d5-38cf-4f42-a9d9-9288bb35114f', ei.[ID], '6E75E4AB-B38B-42CC-8958-AF5D1BC5313C', NULL, 5, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Person_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 5);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3e74bea3-ca05-40a0-8018-14337755bfea', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Task_WorkDate', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bbd71722-bf4c-4f08-9a03-652c73febcf1', ei.[ID], '91493F5A-6B8C-48B4-82DC-4455A88797A8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '72b44182-7c63-4299-a6ca-c1b22227c685', ei.[ID], '74D80D59-9934-4656-BD13-3D919F088ACA', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'aebfba6f-a15b-4226-aa77-3c6a8a7de600', ei.[ID], 'A4B7B796-99D1-4283-BC8A-94F6DCD24F4F', NULL, 3, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '73c47650-87be-4af8-a2dd-3f59e21975d3', ei.[ID], '5CC9964F-5CA5-4BE3-9237-9901052413B3', NULL, 4, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 4);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7e120664-43da-4051-9f6b-dd3e9986e1d7', ei.[ID], '6E75E4AB-B38B-42CC-8958-AF5D1BC5313C', NULL, 5, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Task_WorkDate' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 5);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '417db59c-d366-48ed-88f4-79d3b8b90545', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'IDX_TaskTimeEntry_Timesheet', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([TimesheetID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'IDX_TaskTimeEntry_Timesheet');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1118017c-e764-42b0-a430-4a5582fc5974', ei.[ID], '27604C00-3920-4C53-A0A7-182421DB2D65', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'IDX_TaskTimeEntry_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ea03838a-9cbd-400f-a9c6-96f14a54c9e3', 'EA40801A-DF1B-443A-B0D3-EA0415645603', 'PK_TaskTimeEntry', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND existing.[Name] = 'PK_TaskTimeEntry');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5d88d903-b17d-4287-8ac2-4d6266dea511', ei.[ID], '11176EE4-DE36-49C9-97AE-854962530DC8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA40801A-DF1B-443A-B0D3-EA0415645603' AND ei.[Name] = 'PK_TaskTimeEntry' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2d7b46f0-c7aa-4651-9ede-29cb4a17f916', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8b09a664-8d67-403a-9bdb-a7010938b4a6', ei.[ID], 'E2740C12-01C0-4F86-ADA4-F0CEA1180DAC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TagID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fcca7401-6fd1-40ea-9d17-1ef8992de7cb', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7d06ff7b-2c31-41bd-80c6-5075011aef0a', ei.[ID], '34A075FF-EA19-4045-89BB-8FE767ECDBF6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_TaskTagLink_TaskID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '3f1637c1-ead8-4bd0-a924-6e31eceb1c2c', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'PK_TaskTagLink', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'PK_TaskTagLink');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '921d30cc-47fa-48db-b5d9-acb18aec59b4', ei.[ID], 'B0210863-91B0-4B0B-A277-F5B2F85FAC80', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'PK_TaskTagLink' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c4885b9f-f82c-4ab3-92cf-fdd43af46ae0', 'EA953D6B-524E-4A09-A842-9A0B0F1F850C', 'UQ_TaskTagLink_Unique', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND existing.[Name] = 'UQ_TaskTagLink_Unique');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'aa32faf3-cc1a-4fc9-b2ae-13eb53d0b45e', ei.[ID], '34A075FF-EA19-4045-89BB-8FE767ECDBF6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'UQ_TaskTagLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3798d3a9-72b4-46b3-8cdc-a10abea9bfb2', ei.[ID], 'E2740C12-01C0-4F86-ADA4-F0CEA1180DAC', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'EA953D6B-524E-4A09-A842-9A0B0F1F850C' AND ei.[Name] = 'UQ_TaskTagLink_Unique' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'dc2381ce-6599-4d05-81d3-78aaadafb005', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '07aa1a97-3194-4b30-91c4-485dde75d0ea', ei.[ID], 'C5D5C45E-61C7-45F9-AFCE-2A9798F84AA2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_PersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '509de1b7-9e03-442e-b05c-a91085c79543', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '19ca2988-5410-4a21-be01-5c3084c433f6', ei.[ID], 'BC31C246-345F-4A54-8C9F-A09F01295492', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_Timesheet_SubmittedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f8e7a96d-c29f-42e1-bd78-858c67d674f8', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'IDX_Timesheet_Status_Period', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'IDX_Timesheet_Status_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5fb7dfb0-2784-4c47-9319-691183a68ab7', ei.[ID], 'DCAFD61E-A2F4-4D42-819C-F37B9638CF35', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_Timesheet_Status_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a6907dd8-5e98-48f8-945f-ddca0fcd6da3', ei.[ID], '4EB77AEA-41C5-4FAB-BDBA-0D15C5AE3101', NULL, 2, 'Key', 'DESC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'IDX_Timesheet_Status_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a513b167-f6d0-4e21-8cf9-4ebba6853a51', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'PK_Timesheet', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'PK_Timesheet');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7dc7c31b-65c3-4635-a8ab-4b6120036231', ei.[ID], '5BB85555-0B3C-4A59-88D5-C9308CD72A46', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'PK_Timesheet' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '294eb4f9-6ba4-4f17-a6b3-4048eea63ccd', 'ED90EE09-0D39-4298-93DC-77C057FCE97A', 'UQ_Timesheet_Person_Period', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND existing.[Name] = 'UQ_Timesheet_Person_Period');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8d7cc1ff-8e9e-4c88-94f2-592733b41070', ei.[ID], 'C5D5C45E-61C7-45F9-AFCE-2A9798F84AA2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'UQ_Timesheet_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '87cf59b6-b100-44f0-b479-d1c7e8478774', ei.[ID], '4EB77AEA-41C5-4FAB-BDBA-0D15C5AE3101', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'UQ_Timesheet_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7146fd9c-0887-40e1-972e-3c170f834cea', ei.[ID], 'F6C58764-9078-4AC5-9F88-B7F3685E2AAE', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'ED90EE09-0D39-4298-93DC-77C057FCE97A' AND ei.[Name] = 'UQ_Timesheet_Person_Period' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);

/* SQL text to set default column width where needed */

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

/* SQL text to sync 6 entity field value row(s) for entity field ID BD633990-D98F-478B-8194-08B6F5CC09B9 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('8932e166-9522-4460-8629-0b1d04823962', 'BD633990-D98F-478B-8194-08B6F5CC09B9', 1, 'Completed', 'Completed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('e4ebe22a-d166-438b-a15c-8974043802b2', 'BD633990-D98F-478B-8194-08B6F5CC09B9', 2, 'Exhausted', 'Exhausted', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('2977db46-bcbc-41c7-9e60-9d1aa3226c24', 'BD633990-D98F-478B-8194-08B6F5CC09B9', 3, 'Failed', 'Failed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('8fb63845-042e-4f71-83b5-c1f3db1f8681', 'BD633990-D98F-478B-8194-08B6F5CC09B9', 4, 'Fetching', 'Fetching', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('ec8130ed-5354-4c35-bd03-b40baac06e18', 'BD633990-D98F-478B-8194-08B6F5CC09B9', 5, 'Not Started', 'Not Started', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('8726a32b-ed27-4e69-beaa-87619a47edde', 'BD633990-D98F-478B-8194-08B6F5CC09B9', 6, 'Pending', 'Pending', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID BD633990-D98F-478B-8194-08B6F5CC09B9 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='BD633990-D98F-478B-8194-08B6F5CC09B9';

/* SQL text to sync 4 entity field value row(s) for entity field ID 3030C13C-E3DF-45F7-BF41-5237C6D30717 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='BD23D982-0C79-4E11-8552-BA0509571200';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='C98FDD7A-6662-4473-8C89-C9D9874D5A06';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5BC312AB-4363-4ADA-B72B-AD2ECF152B0E';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='29903903-4000-4571-AE77-320EDA42AADA';

/* SQL text to sync 2 entity field value row(s) for entity field ID 2C8D11D6-5D75-46B0-BEDE-4D6D5A56DEB4 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('f04c58e4-eda9-41f2-9406-57bc6ad2cc0c', '2C8D11D6-5D75-46B0-BEDE-4D6D5A56DEB4', 1, 'Private', 'Private', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('2124745b-cab3-41f0-9521-99f25299296b', '2C8D11D6-5D75-46B0-BEDE-4D6D5A56DEB4', 2, 'Shared', 'Shared', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID 2C8D11D6-5D75-46B0-BEDE-4D6D5A56DEB4 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='2C8D11D6-5D75-46B0-BEDE-4D6D5A56DEB4';

/* SQL text to sync 2 entity field value row(s) for entity field ID 17E6CE8C-7E00-4637-ACA6-32D507C97096 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='A4808995-38FB-4AB3-96CF-1DC4FCC5649A';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='67B20B88-C4B2-40A9-8738-A86AF50A7620';

/* SQL text to sync 2 entity field value row(s) for entity field ID 90EAE105-5540-4B67-BD1D-BA7B01856215 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('78b7e6f8-62c6-4761-9c3c-800ccb5ed859', '90EAE105-5540-4B67-BD1D-BA7B01856215', 1, 'Private', 'Private', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('e09e010a-f63d-4f06-80b0-a9131fc8286b', '90EAE105-5540-4B67-BD1D-BA7B01856215', 2, 'Shared', 'Shared', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID 90EAE105-5540-4B67-BD1D-BA7B01856215 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='90EAE105-5540-4B67-BD1D-BA7B01856215';

/* SQL text to sync 4 entity field value row(s) for entity field ID BD69B0AC-1FC6-487E-969A-437B54BDF51F */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('b8c8fbfa-f2b6-4ab3-841f-4251e51f9f53', 'BD69B0AC-1FC6-487E-969A-437B54BDF51F', 1, 'Confirmed', 'Confirmed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('b646582b-7502-40c2-8ad1-9028465d34d8', 'BD69B0AC-1FC6-487E-969A-437B54BDF51F', 2, 'Proposed', 'Proposed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('a15e239b-9ad8-4d5c-a33e-99989e392064', 'BD69B0AC-1FC6-487E-969A-437B54BDF51F', 3, 'Revoked', 'Revoked', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('2174287f-6bbf-434f-8df6-9774ddbdb3f5', 'BD69B0AC-1FC6-487E-969A-437B54BDF51F', 4, 'Superseded', 'Superseded', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID BD69B0AC-1FC6-487E-969A-437B54BDF51F */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='BD69B0AC-1FC6-487E-969A-437B54BDF51F';

/* SQL text to sync 4 entity field value row(s) for entity field ID 1EB94D6A-4B9F-4D56-B3BC-DE310B093445 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1013D846-3BA0-4500-B372-0638E49EF333';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='DF535442-3010-427B-B71A-F934E066EF84';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='1ED12BF3-A046-49FD-8139-C5C6D0753464';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='7C330526-0A41-448C-BCFE-4859A63C81EB';

/* SQL text to sync 2 entity field value row(s) for entity field ID CE5F42D2-07D7-4419-82D1-68BF7D1550FF */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('af86f1b9-dcc8-48c5-8129-02ddb8cdfb81', 'CE5F42D2-07D7-4419-82D1-68BF7D1550FF', 1, 'Private', 'Private', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('7ef7b9f8-557e-4075-b0a9-b48b7cfb29dd', 'CE5F42D2-07D7-4419-82D1-68BF7D1550FF', 2, 'Shared', 'Shared', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID CE5F42D2-07D7-4419-82D1-68BF7D1550FF */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='CE5F42D2-07D7-4419-82D1-68BF7D1550FF';

/* SQL text to sync 2 entity field value row(s) for entity field ID 0241843F-271F-4EC4-88BF-0DD8D7AACA46 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='2DF122C5-5621-497A-B62C-1E010C2EF5BA';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='12C1C28D-B126-4AC7-B948-F19D345ABDBD';

/* SQL text to sync 3 entity field value row(s) for entity field ID 8B75578E-77E2-46E3-A398-D6CFA0A9E6D6 */
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('1d274302-f8a5-417a-86c9-07117e928562', '8B75578E-77E2-46E3-A398-D6CFA0A9E6D6', 1, 'Failed', 'Failed', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('1b9853c2-47d4-4574-b164-e252724eac74', '8B75578E-77E2-46E3-A398-D6CFA0A9E6D6', 2, 'Pending', 'Pending', 'Check', GETUTCDATE(), GETUTCDATE());
INSERT INTO [${mjSchema}].[EntityFieldValue]
                                       ([ID], [EntityFieldID], [Sequence], [Value], [Code], [Source], [__mj_CreatedAt], [__mj_UpdatedAt])
                                    VALUES
                                       ('6d7d8bf0-7ea2-4aa9-9f97-e541494228c3', '8B75578E-77E2-46E3-A398-D6CFA0A9E6D6', 3, 'Ready', 'Ready', 'Check', GETUTCDATE(), GETUTCDATE());

/* SQL text to update ValueListType for entity field ID 8B75578E-77E2-46E3-A398-D6CFA0A9E6D6 */
UPDATE [${mjSchema}].[EntityField] SET ValueListType='List' WHERE ID='8B75578E-77E2-46E3-A398-D6CFA0A9E6D6';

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
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'bdcbd82f-b3ce-490c-9956-11e6c3ac9d4a' OR ([EntityID] = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND [RelatedEntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND [RelatedEntityJoinField] = 'AgendaItemID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('bdcbd82f-b3ce-490c-9956-11e6c3ac9d4a', '9C171F1D-86F9-4630-8548-1DC6163272CA', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'AgendaItemID', 'One To Many', 1, 1, 3, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Tasks: Meeting Notes -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via MeetingNoteID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '9d0d0368-326e-4292-93b3-7937b2f4048f' OR ([EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND [RelatedEntityJoinField] = 'MeetingNoteID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('9d0d0368-326e-4292-93b3-7937b2f4048f', '02892041-B070-475D-9486-5570486DDBEC', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'MeetingNoteID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Tasks: Meetings -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via MeetingID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '5ec67d7b-7550-4592-ba3f-0b164be455c5' OR ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [RelatedEntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND [RelatedEntityJoinField] = 'MeetingID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('5ec67d7b-7550-4592-ba3f-0b164be455c5', 'D8B37817-4EB1-414C-9273-5977AB80DB63', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'MeetingID', 'One To Many', 1, 1, 6, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Tasks: Meetings -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via MeetingID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'b5266967-1e36-4f12-9714-f54a7348552e' OR ([EntityID] = 'D8B37817-4EB1-414C-9273-5977AB80DB63' AND [RelatedEntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND [RelatedEntityJoinField] = 'MeetingID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('b5266967-1e36-4f12-9714-f54a7348552e', 'D8B37817-4EB1-414C-9273-5977AB80DB63', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'MeetingID', 'One To Many', 1, 1, 7, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Tasks: Task Templates -> MJ_BizApps_Tasks: Tasks (One To Many via RecurrenceTemplateID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '1485e348-4715-4079-9b0e-d09ab9ddd138' OR ([EntityID] = '802AEF11-BFE2-4B46-98B2-5FEBD4E35923' AND [RelatedEntityID] = 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466' AND [RelatedEntityJoinField] = 'RecurrenceTemplateID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('1485e348-4715-4079-9b0e-d09ab9ddd138', '802AEF11-BFE2-4B46-98B2-5FEBD4E35923', 'B348FFA2-B1A7-4AC2-B6FD-F4E0C0697466', 'RecurrenceTemplateID', 'One To Many', 1, 1, 2, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Notes (One To Many via OwnerUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '02dd1b9d-384a-4937-b291-3e01c250fea6' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityJoinField] = 'OwnerUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('02dd1b9d-384a-4937-b291-3e01c250fea6', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02892041-B070-475D-9486-5570486DDBEC', 'OwnerUserID', 'One To Many', 1, 1, 162, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Notes (One To Many via PublishedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '4fd4813a-bb85-46a8-96a0-9ef5c5732e54' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND [RelatedEntityJoinField] = 'PublishedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('4fd4813a-bb85-46a8-96a0-9ef5c5732e54', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02892041-B070-475D-9486-5570486DDBEC', 'PublishedByUserID', 'One To Many', 1, 1, 163, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via OwnerUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'a90f0cda-b1d4-4e8c-a4b2-2ec2a3886818' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND [RelatedEntityJoinField] = 'OwnerUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('a90f0cda-b1d4-4e8c-a4b2-2ec2a3886818', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'OwnerUserID', 'One To Many', 1, 1, 164, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via OwnerUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '33f19259-0094-4388-84ce-4e8752f6f26a' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND [RelatedEntityJoinField] = 'OwnerUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('33f19259-0094-4388-84ce-4e8752f6f26a', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'OwnerUserID', 'One To Many', 1, 1, 165, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Files -> MJ_BizApps_Tasks: Meeting Transcripts (One To Many via FileID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '6301ab0e-a0c6-4069-a3ae-8ec2a412ae0c' OR ([EntityID] = '29248F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND [RelatedEntityJoinField] = 'FileID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('6301ab0e-a0c6-4069-a3ae-8ec2a412ae0c', '29248F34-2837-EF11-86D4-6045BDEE16E6', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'FileID', 'One To Many', 1, 1, 18, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: People -> MJ_BizApps_Tasks: Meeting Decisions (One To Many via OwnerPersonID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '1dca5d1a-cbd3-4220-be6f-07f5440240ba' OR ([EntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND [RelatedEntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND [RelatedEntityJoinField] = 'OwnerPersonID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('1dca5d1a-cbd3-4220-be6f-07f5440240ba', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'OwnerPersonID', 'One To Many', 1, 1, 30, GETUTCDATE(), GETUTCDATE())
   END;

/* SQL text to sync schema info from database schemas */

/* SQL text to update entity field related entity name field map for entity field ID 104D09B8-4CDB-451F-8AF4-7EDC677294E3 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='104D09B8-4CDB-451F-8AF4-7EDC677294E3', @RelatedEntityNameFieldMap='Meeting';

/* SQL text to update entity field related entity name field map for entity field ID FC07C659-9F01-45C1-8BF6-6B3CB689904B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='FC07C659-9F01-45C1-8BF6-6B3CB689904B', @RelatedEntityNameFieldMap='OwnerUser';

/* SQL text to update entity field related entity name field map for entity field ID 79F333EF-D918-4108-B1A3-28E6A004A8E2 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='79F333EF-D918-4108-B1A3-28E6A004A8E2', @RelatedEntityNameFieldMap='AgendaItem';

/* SQL text to update entity field related entity name field map for entity field ID 1D945B0F-A7A9-48EE-B206-37E93601594B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='1D945B0F-A7A9-48EE-B206-37E93601594B', @RelatedEntityNameFieldMap='PublishedByUser';

/* SQL text to update entity field related entity name field map for entity field ID 68D6BC30-1ECD-488F-9F01-365E6499D3DC */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='68D6BC30-1ECD-488F-9F01-365E6499D3DC', @RelatedEntityNameFieldMap='OwnerPerson';

/* SQL text to update entity field related entity name field map for entity field ID FD8120BE-8B55-4FAC-B018-C3069631563E */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='FD8120BE-8B55-4FAC-B018-C3069631563E', @RelatedEntityNameFieldMap='OwnerUser';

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
    @TranscriptSourceCode_Clear bit = 0,
    @TranscriptSourceCode nvarchar(50) = NULL,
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
                [TranscriptSourceCode],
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
                CASE WHEN @TranscriptSourceCode_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptSourceCode, NULL) END,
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
                [TranscriptSourceCode],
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
                CASE WHEN @TranscriptSourceCode_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptSourceCode, NULL) END,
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
    @TranscriptSourceCode_Clear bit = 0,
    @TranscriptSourceCode nvarchar(50) = NULL,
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
        [TranscriptSourceCode] = CASE WHEN @TranscriptSourceCode_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptSourceCode, [TranscriptSourceCode]) END,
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

-- Index for foreign key VideoProviderID in table MeetingSeries
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID'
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
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'VideoProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingSeries_VideoProviderID ON [${flyway:defaultSchema}].[MeetingSeries] ([VideoProviderID]);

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
    mjBizAppsTasksVideoProvider_VideoProviderID.[Name] AS [VideoProvider],
    mjBizAppsCommonPerson_CreatedByPersonID.[DisplayName] AS [CreatedByPerson]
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
    [${flyway:defaultSchema}].[VideoProvider] AS mjBizAppsTasksVideoProvider_VideoProviderID
  ON
    [m].[VideoProviderID] = mjBizAppsTasksVideoProvider_VideoProviderID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_CreatedByPersonID
  ON
    [m].[CreatedByPersonID] = mjBizAppsCommonPerson_CreatedByPersonID.[ID]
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
    @VideoProviderID_Clear bit = 0,
    @VideoProviderID uniqueidentifier = NULL,
    @Visibility nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @MaterializedThrough_Clear bit = 0,
    @MaterializedThrough datetimeoffset = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL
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
                [VideoProviderID],
                [Visibility],
                [Status],
                [MaterializedThrough],
                [CreatedByPersonID]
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
                CASE WHEN @VideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@VideoProviderID, NULL) END,
                ISNULL(@Visibility, 'Standard'),
                ISNULL(@Status, 'Active'),
                CASE WHEN @MaterializedThrough_Clear = 1 THEN NULL ELSE ISNULL(@MaterializedThrough, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END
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
                [VideoProviderID],
                [Visibility],
                [Status],
                [MaterializedThrough],
                [CreatedByPersonID]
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
                CASE WHEN @VideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@VideoProviderID, NULL) END,
                ISNULL(@Visibility, 'Standard'),
                ISNULL(@Status, 'Active'),
                CASE WHEN @MaterializedThrough_Clear = 1 THEN NULL ELSE ISNULL(@MaterializedThrough, NULL) END,
                CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, NULL) END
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
    @VideoProviderID_Clear bit = 0,
    @VideoProviderID uniqueidentifier = NULL,
    @Visibility nvarchar(20) = NULL,
    @Status nvarchar(20) = NULL,
    @MaterializedThrough_Clear bit = 0,
    @MaterializedThrough datetimeoffset = NULL,
    @CreatedByPersonID_Clear bit = 0,
    @CreatedByPersonID uniqueidentifier = NULL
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
        [VideoProviderID] = CASE WHEN @VideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@VideoProviderID, [VideoProviderID]) END,
        [Visibility] = ISNULL(@Visibility, [Visibility]),
        [Status] = ISNULL(@Status, [Status]),
        [MaterializedThrough] = CASE WHEN @MaterializedThrough_Clear = 1 THEN NULL ELSE ISNULL(@MaterializedThrough, [MaterializedThrough]) END,
        [CreatedByPersonID] = CASE WHEN @CreatedByPersonID_Clear = 1 THEN NULL ELSE ISNULL(@CreatedByPersonID, [CreatedByPersonID]) END,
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

/* SQL text to update entity field related entity name field map for entity field ID 90D1A92C-DCE9-40EE-BADA-66F752FBECFC */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='90D1A92C-DCE9-40EE-BADA-66F752FBECFC', @RelatedEntityNameFieldMap='Meeting';

/* SQL text to update entity field related entity name field map for entity field ID 3A1AE07E-C92A-4AE1-91F5-8C4A815862AC */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='3A1AE07E-C92A-4AE1-91F5-8C4A815862AC', @RelatedEntityNameFieldMap='File';

/* SQL text to update entity field related entity name field map for entity field ID 1DD07C24-53FE-433E-9C55-D6CBE54D6347 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='1DD07C24-53FE-433E-9C55-D6CBE54D6347', @RelatedEntityNameFieldMap='OwnerUser';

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

-- Index for foreign key FileID in table MeetingTranscript
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_FileID'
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
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'FileID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingTranscript_FileID ON [${flyway:defaultSchema}].[MeetingTranscript] ([FileID]);

-- Index for foreign key OwnerUserID in table MeetingTranscript
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_OwnerUserID'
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
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OwnerUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingTranscript_OwnerUserID ON [${flyway:defaultSchema}].[MeetingTranscript] ([OwnerUserID]);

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
    MJFile_FileID.[Name] AS [File],
    MJUser_OwnerUserID.[Name] AS [OwnerUser]
FROM
    [${flyway:defaultSchema}].[MeetingTranscript] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Meeting] AS mjBizAppsTasksMeeting_MeetingID
  ON
    [m].[MeetingID] = mjBizAppsTasksMeeting_MeetingID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[File] AS MJFile_FileID
  ON
    [m].[FileID] = MJFile_FileID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_OwnerUserID
  ON
    [m].[OwnerUserID] = MJUser_OwnerUserID.[ID]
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
    @SourceCode nvarchar(50),
    @ExternalTranscriptID_Clear bit = 0,
    @ExternalTranscriptID nvarchar(255) = NULL,
    @FileID_Clear bit = 0,
    @FileID uniqueidentifier = NULL,
    @NotetakerSessionID_Clear bit = 0,
    @NotetakerSessionID uniqueidentifier = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @Scope nvarchar(20) = NULL,
    @LanguageCode_Clear bit = 0,
    @LanguageCode nvarchar(20) = NULL,
    @FullText_Clear bit = 0,
    @FullText nvarchar(MAX) = NULL,
    @SegmentsJSON_Clear bit = 0,
    @SegmentsJSON nvarchar(MAX) = NULL,
    @CharacterCount_Clear bit = 0,
    @CharacterCount int = NULL,
    @ChunkCount_Clear bit = 0,
    @ChunkCount int = NULL,
    @CapturedAt_Clear bit = 0,
    @CapturedAt datetimeoffset = NULL,
    @Status nvarchar(20) = NULL,
    @ErrorMessage_Clear bit = 0,
    @ErrorMessage nvarchar(MAX) = NULL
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
                [SourceCode],
                [ExternalTranscriptID],
                [FileID],
                [NotetakerSessionID],
                [OwnerUserID],
                [Scope],
                [LanguageCode],
                [FullText],
                [SegmentsJSON],
                [CharacterCount],
                [ChunkCount],
                [CapturedAt],
                [Status],
                [ErrorMessage]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @MeetingID,
                @SourceCode,
                CASE WHEN @ExternalTranscriptID_Clear = 1 THEN NULL ELSE ISNULL(@ExternalTranscriptID, NULL) END,
                CASE WHEN @FileID_Clear = 1 THEN NULL ELSE ISNULL(@FileID, NULL) END,
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END,
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                ISNULL(@Scope, 'Private'),
                CASE WHEN @LanguageCode_Clear = 1 THEN NULL ELSE ISNULL(@LanguageCode, NULL) END,
                CASE WHEN @FullText_Clear = 1 THEN NULL ELSE ISNULL(@FullText, NULL) END,
                CASE WHEN @SegmentsJSON_Clear = 1 THEN NULL ELSE ISNULL(@SegmentsJSON, NULL) END,
                CASE WHEN @CharacterCount_Clear = 1 THEN NULL ELSE ISNULL(@CharacterCount, NULL) END,
                CASE WHEN @ChunkCount_Clear = 1 THEN NULL ELSE ISNULL(@ChunkCount, NULL) END,
                CASE WHEN @CapturedAt_Clear = 1 THEN NULL ELSE ISNULL(@CapturedAt, NULL) END,
                ISNULL(@Status, 'Pending'),
                CASE WHEN @ErrorMessage_Clear = 1 THEN NULL ELSE ISNULL(@ErrorMessage, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[MeetingTranscript]
            (
                [MeetingID],
                [SourceCode],
                [ExternalTranscriptID],
                [FileID],
                [NotetakerSessionID],
                [OwnerUserID],
                [Scope],
                [LanguageCode],
                [FullText],
                [SegmentsJSON],
                [CharacterCount],
                [ChunkCount],
                [CapturedAt],
                [Status],
                [ErrorMessage]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @MeetingID,
                @SourceCode,
                CASE WHEN @ExternalTranscriptID_Clear = 1 THEN NULL ELSE ISNULL(@ExternalTranscriptID, NULL) END,
                CASE WHEN @FileID_Clear = 1 THEN NULL ELSE ISNULL(@FileID, NULL) END,
                CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, NULL) END,
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                ISNULL(@Scope, 'Private'),
                CASE WHEN @LanguageCode_Clear = 1 THEN NULL ELSE ISNULL(@LanguageCode, NULL) END,
                CASE WHEN @FullText_Clear = 1 THEN NULL ELSE ISNULL(@FullText, NULL) END,
                CASE WHEN @SegmentsJSON_Clear = 1 THEN NULL ELSE ISNULL(@SegmentsJSON, NULL) END,
                CASE WHEN @CharacterCount_Clear = 1 THEN NULL ELSE ISNULL(@CharacterCount, NULL) END,
                CASE WHEN @ChunkCount_Clear = 1 THEN NULL ELSE ISNULL(@ChunkCount, NULL) END,
                CASE WHEN @CapturedAt_Clear = 1 THEN NULL ELSE ISNULL(@CapturedAt, NULL) END,
                ISNULL(@Status, 'Pending'),
                CASE WHEN @ErrorMessage_Clear = 1 THEN NULL ELSE ISNULL(@ErrorMessage, NULL) END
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
    @SourceCode nvarchar(50) = NULL,
    @ExternalTranscriptID_Clear bit = 0,
    @ExternalTranscriptID nvarchar(255) = NULL,
    @FileID_Clear bit = 0,
    @FileID uniqueidentifier = NULL,
    @NotetakerSessionID_Clear bit = 0,
    @NotetakerSessionID uniqueidentifier = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @Scope nvarchar(20) = NULL,
    @LanguageCode_Clear bit = 0,
    @LanguageCode nvarchar(20) = NULL,
    @FullText_Clear bit = 0,
    @FullText nvarchar(MAX) = NULL,
    @SegmentsJSON_Clear bit = 0,
    @SegmentsJSON nvarchar(MAX) = NULL,
    @CharacterCount_Clear bit = 0,
    @CharacterCount int = NULL,
    @ChunkCount_Clear bit = 0,
    @ChunkCount int = NULL,
    @CapturedAt_Clear bit = 0,
    @CapturedAt datetimeoffset = NULL,
    @Status nvarchar(20) = NULL,
    @ErrorMessage_Clear bit = 0,
    @ErrorMessage nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[MeetingTranscript]
    SET
        [MeetingID] = ISNULL(@MeetingID, [MeetingID]),
        [SourceCode] = ISNULL(@SourceCode, [SourceCode]),
        [ExternalTranscriptID] = CASE WHEN @ExternalTranscriptID_Clear = 1 THEN NULL ELSE ISNULL(@ExternalTranscriptID, [ExternalTranscriptID]) END,
        [FileID] = CASE WHEN @FileID_Clear = 1 THEN NULL ELSE ISNULL(@FileID, [FileID]) END,
        [NotetakerSessionID] = CASE WHEN @NotetakerSessionID_Clear = 1 THEN NULL ELSE ISNULL(@NotetakerSessionID, [NotetakerSessionID]) END,
        [OwnerUserID] = CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, [OwnerUserID]) END,
        [Scope] = ISNULL(@Scope, [Scope]),
        [LanguageCode] = CASE WHEN @LanguageCode_Clear = 1 THEN NULL ELSE ISNULL(@LanguageCode, [LanguageCode]) END,
        [FullText] = CASE WHEN @FullText_Clear = 1 THEN NULL ELSE ISNULL(@FullText, [FullText]) END,
        [SegmentsJSON] = CASE WHEN @SegmentsJSON_Clear = 1 THEN NULL ELSE ISNULL(@SegmentsJSON, [SegmentsJSON]) END,
        [CharacterCount] = CASE WHEN @CharacterCount_Clear = 1 THEN NULL ELSE ISNULL(@CharacterCount, [CharacterCount]) END,
        [ChunkCount] = CASE WHEN @ChunkCount_Clear = 1 THEN NULL ELSE ISNULL(@ChunkCount, [ChunkCount]) END,
        [CapturedAt] = CASE WHEN @CapturedAt_Clear = 1 THEN NULL ELSE ISNULL(@CapturedAt, [CapturedAt]) END,
        [Status] = ISNULL(@Status, [Status]),
        [ErrorMessage] = CASE WHEN @ErrorMessage_Clear = 1 THEN NULL ELSE ISNULL(@ErrorMessage, [ErrorMessage]) END,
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

/* Index for Foreign Keys for MeetingType */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Meeting Types
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key DefaultVideoProviderID in table MeetingType
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID'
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
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'DefaultVideoProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_MeetingType_DefaultVideoProviderID ON [${flyway:defaultSchema}].[MeetingType] ([DefaultVideoProviderID]);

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
    mjBizAppsTasksVideoProvider_DefaultVideoProviderID.[Name] AS [DefaultVideoProvider],
    MJAIPrompt_NotesPromptID.[Name] AS [NotesPrompt]
FROM
    [${flyway:defaultSchema}].[MeetingType] AS m
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[VideoProvider] AS mjBizAppsTasksVideoProvider_DefaultVideoProviderID
  ON
    [m].[DefaultVideoProviderID] = mjBizAppsTasksVideoProvider_DefaultVideoProviderID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[AIPrompt] AS MJAIPrompt_NotesPromptID
  ON
    [m].[NotesPromptID] = MJAIPrompt_NotesPromptID.[ID]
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
    @DefaultVideoProviderID_Clear bit = 0,
    @DefaultVideoProviderID uniqueidentifier = NULL,
    @DefaultVisibility_Clear bit = 0,
    @DefaultVisibility nvarchar(20) = NULL,
    @AgendaTemplate_Clear bit = 0,
    @AgendaTemplate nvarchar(MAX) = NULL,
    @NotesPromptID_Clear bit = 0,
    @NotesPromptID uniqueidentifier = NULL,
    @IsActive bit = NULL,
    @Sequence int = NULL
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
                [DefaultVideoProviderID],
                [DefaultVisibility],
                [AgendaTemplate],
                [NotesPromptID],
                [IsActive],
                [Sequence]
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
                CASE WHEN @DefaultVideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVideoProviderID, NULL) END,
                CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, NULL) END,
                CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, NULL) END,
                CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, NULL) END,
                ISNULL(@IsActive, 1),
                ISNULL(@Sequence, 100)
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
                [DefaultVideoProviderID],
                [DefaultVisibility],
                [AgendaTemplate],
                [NotesPromptID],
                [IsActive],
                [Sequence]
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
                CASE WHEN @DefaultVideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVideoProviderID, NULL) END,
                CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, NULL) END,
                CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, NULL) END,
                CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, NULL) END,
                ISNULL(@IsActive, 1),
                ISNULL(@Sequence, 100)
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
    @DefaultVideoProviderID_Clear bit = 0,
    @DefaultVideoProviderID uniqueidentifier = NULL,
    @DefaultVisibility_Clear bit = 0,
    @DefaultVisibility nvarchar(20) = NULL,
    @AgendaTemplate_Clear bit = 0,
    @AgendaTemplate nvarchar(MAX) = NULL,
    @NotesPromptID_Clear bit = 0,
    @NotesPromptID uniqueidentifier = NULL,
    @IsActive bit = NULL,
    @Sequence int = NULL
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
        [DefaultVideoProviderID] = CASE WHEN @DefaultVideoProviderID_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVideoProviderID, [DefaultVideoProviderID]) END,
        [DefaultVisibility] = CASE WHEN @DefaultVisibility_Clear = 1 THEN NULL ELSE ISNULL(@DefaultVisibility, [DefaultVisibility]) END,
        [AgendaTemplate] = CASE WHEN @AgendaTemplate_Clear = 1 THEN NULL ELSE ISNULL(@AgendaTemplate, [AgendaTemplate]) END,
        [NotesPromptID] = CASE WHEN @NotesPromptID_Clear = 1 THEN NULL ELSE ISNULL(@NotesPromptID, [NotesPromptID]) END,
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [Sequence] = ISNULL(@Sequence, [Sequence]),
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

-- Index for foreign key TranscriptFileID in table Meeting
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID'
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
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TranscriptFileID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_Meeting_TranscriptFileID ON [${flyway:defaultSchema}].[Meeting] ([TranscriptFileID]);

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
    MJFile_TranscriptFileID.[Name] AS [TranscriptFile],
    mjBizAppsCommonPerson_CreatedByPersonID.[DisplayName] AS [CreatedByPerson]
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
    [${mjSchema}].[File] AS MJFile_TranscriptFileID
  ON
    [m].[TranscriptFileID] = MJFile_TranscriptFileID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_CreatedByPersonID
  ON
    [m].[CreatedByPersonID] = mjBizAppsCommonPerson_CreatedByPersonID.[ID]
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
    @TranscriptFileID_Clear bit = 0,
    @TranscriptFileID uniqueidentifier = NULL,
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
                [TranscriptFileID],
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
                CASE WHEN @TranscriptFileID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptFileID, NULL) END,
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
                [TranscriptFileID],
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
                CASE WHEN @TranscriptFileID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptFileID, NULL) END,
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
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Tasks: Meetings */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateMeeting] FROM [cdp_Integration]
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
    @TranscriptFileID_Clear bit = 0,
    @TranscriptFileID uniqueidentifier = NULL,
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
        [TranscriptFileID] = CASE WHEN @TranscriptFileID_Clear = 1 THEN NULL ELSE ISNULL(@TranscriptFileID, [TranscriptFileID]) END,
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

/* spUpdate SQL for MJ_BizApps_Tasks: Video Providers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Tasks: Video Providers
-- Item: spUpdateVideoProvider
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR VideoProvider
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateVideoProvider]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateVideoProvider];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateVideoProvider]
    @ID uniqueidentifier,
    @Name nvarchar(100) = NULL,
    @Code nvarchar(50) = NULL,
    @DriverClass nvarchar(255) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @IconClass_Clear bit = 0,
    @IconClass nvarchar(100) = NULL,
    @CredentialID_Clear bit = 0,
    @CredentialID uniqueidentifier = NULL,
    @Configuration_Clear bit = 0,
    @Configuration nvarchar(MAX) = NULL,
    @SupportsTranscripts bit = NULL,
    @IsDefault bit = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[VideoProvider]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [Code] = ISNULL(@Code, [Code]),
        [DriverClass] = ISNULL(@DriverClass, [DriverClass]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [IconClass] = CASE WHEN @IconClass_Clear = 1 THEN NULL ELSE ISNULL(@IconClass, [IconClass]) END,
        [CredentialID] = CASE WHEN @CredentialID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialID, [CredentialID]) END,
        [Configuration] = CASE WHEN @Configuration_Clear = 1 THEN NULL ELSE ISNULL(@Configuration, [Configuration]) END,
        [SupportsTranscripts] = ISNULL(@SupportsTranscripts, [SupportsTranscripts]),
        [IsDefault] = ISNULL(@IsDefault, [IsDefault]),
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwVideoProviders] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwVideoProviders]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateVideoProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateVideoProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateVideoProvider] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the VideoProvider table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateVideoProvider]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateVideoProvider];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateVideoProvider
ON [${flyway:defaultSchema}].[VideoProvider]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[VideoProvider]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[VideoProvider] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Tasks: Video Providers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateVideoProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateVideoProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateVideoProvider] TO [cdp_Developer], [cdp_Integration];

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

/* SQL text to delete unneeded entity fields */

/* SQL text to insert 15 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '49427be0-b967-4b2d-a941-04e4f25e4aff' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'RootParentID')) BEGIN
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
            '49427be0-b967-4b2d-a941-04e4f25e4aff',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c1652b1f-f683-4dda-ac11-a8ed3b142335' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDDepth')) BEGIN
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
            'c1652b1f-f683-4dda-ac11-a8ed3b142335',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f141af51-f3ed-496a-9574-761e089a27f4' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDPath')) BEGIN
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
            'f141af51-f3ed-496a-9574-761e089a27f4',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a0dc6923-c6d0-40a8-a921-10ce7df41c90' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDIsLeaf')) BEGIN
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
            'a0dc6923-c6d0-40a8-a921-10ce7df41c90',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3d67d58f-5276-4069-b9e8-755e641c9eed' OR (EntityID = '9C171F1D-86F9-4630-8548-1DC6163272CA' AND Name = 'ParentIDChildCount')) BEGIN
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
            '3d67d58f-5276-4069-b9e8-755e641c9eed',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3beca244-6115-4efa-a127-48b81a89fb96' OR (EntityID = 'D9E9EE62-78CE-4E89-8ED0-35378358E321' AND Name = 'WorkReport')) BEGIN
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
            '3beca244-6115-4efa-a127-48b81a89fb96',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd22efc49-fd83-42d5-83f4-62ff1a7c1700' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'OwnerUser')) BEGIN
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
            'd22efc49-fd83-42d5-83f4-62ff1a7c1700',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'edb15e19-b1a0-4816-b462-461941a4c338' OR (EntityID = '02892041-B070-475D-9486-5570486DDBEC' AND Name = 'PublishedByUser')) BEGIN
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
            'edb15e19-b1a0-4816-b462-461941a4c338',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f9977998-f678-415e-b92c-49c33b535347' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'Meeting')) BEGIN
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
            'f9977998-f678-415e-b92c-49c33b535347',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4694bd4d-8c5b-4437-936f-ed187459c1a2' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'File')) BEGIN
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
            '4694bd4d-8c5b-4437-936f-ed187459c1a2',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
            'File',
            'File',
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c0bccd57-33d1-4990-8ebc-d77a50127a0f' OR (EntityID = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND Name = 'OwnerUser')) BEGIN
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
            'c0bccd57-33d1-4990-8ebc-d77a50127a0f',
            '02DC542F-516B-4975-BB6E-C86CE2D67538', -- Entity: MJ_BizApps_Tasks: Meeting Transcripts
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '68a84dbb-7602-4a91-9006-0bb0d8970aa6' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'Meeting')) BEGIN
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
            '68a84dbb-7602-4a91-9006-0bb0d8970aa6',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ebe0d1e5-bf48-4efe-a85f-795ad53c17c7' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'AgendaItem')) BEGIN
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
            'ebe0d1e5-bf48-4efe-a85f-795ad53c17c7',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'bafd46be-46e8-4b49-8cd8-835fc7a14688' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'OwnerPerson')) BEGIN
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
            'bafd46be-46e8-4b49-8cd8-835fc7a14688',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '40e2ea31-a17e-4aa6-b6a0-baaf9d922456' OR (EntityID = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND Name = 'OwnerUser')) BEGIN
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
            '40e2ea31-a17e-4aa6-b6a0-baaf9d922456',
            '780730DF-4C98-468E-BCB9-CF2331E91B5B', -- Entity: MJ_BizApps_Tasks: Meeting Decisions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B'),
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

/* SQL text to update existing entity fields from schema (18 scoped entities) */

/* SQL text to sync entity indexes (8 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f36acdf4-8d5e-424a-98c0-ad6f477d3d53', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '829093fb-9388-413a-a22d-40ef0e51bca5', ei.[ID], 'FC07C659-9F01-45C1-8BF6-6B3CB689904B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_OwnerUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ea35b76d-0160-40d6-bf73-ce948fc1723c', '02892041-B070-475D-9486-5570486DDBEC', 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4148fb7f-1276-49eb-8e78-536b4c3e1bc6', ei.[ID], '1D945B0F-A7A9-48EE-B206-37E93601594B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02892041-B070-475D-9486-5570486DDBEC' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingNote_PublishedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fa29f446-ca6e-4bf8-9462-2c7fb59abf46', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_FileID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_FileID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a7d222f6-e860-4e1e-abc0-eb03f459ce91', ei.[ID], '3A1AE07E-C92A-4AE1-91F5-8C4A815862AC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_FileID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ba6da3aa-4668-4a1a-a371-8ef55a037a08', '02DC542F-516B-4975-BB6E-C86CE2D67538', 'IDX_AUTO_MJ_FKEY_MeetingTranscript_OwnerUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_OwnerUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bc8fd923-cdb1-4390-978c-9b1bfdbbf52b', ei.[ID], '1DD07C24-53FE-433E-9C55-D6CBE54D6347', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC542F-516B-4975-BB6E-C86CE2D67538' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingTranscript_OwnerUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c819d400-3ca6-4c37-8c5d-8c1b102a0e21', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5d6c4c8b-5859-4138-8462-d6d550dc6f9a', ei.[ID], '79F333EF-D918-4108-B1A3-28E6A004A8E2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_AgendaItemID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6e7118f1-75ec-4145-982c-5c6296f634c0', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '29e28289-f4db-48ca-b622-1adced3ddb16', ei.[ID], 'E8432DCC-7474-409E-BBFC-DAF14ABA898E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_MeetingNoteID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5d564d33-42c7-4bb4-afb1-d86073317037', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'aa5f0dc1-ec40-477a-ba7b-b1f04ab4260e', ei.[ID], '68D6BC30-1ECD-488F-9F01-365E6499D3DC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0061d84a-99b6-4ea3-a35e-50dad1cf5fc8', '780730DF-4C98-468E-BCB9-CF2331E91B5B', 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '15d5c508-dfbb-4675-ab99-a382e062325a', ei.[ID], 'FD8120BE-8B55-4FAC-B018-C3069631563E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '780730DF-4C98-468E-BCB9-CF2331E91B5B' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_MeetingDecision_OwnerUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);

/* SQL text to set default column width where needed */

