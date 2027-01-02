-- Keep snapshots and diffs out of MJ: Record Changes, even before a meeting
-- becomes Private. Leave shared configuration and existing audit history intact.
-- Matches metadata/entities/.meeting-privacy.json. MJ enforces target-record
-- read access on existing history.
UPDATE [${mjSchema}].[Entity]
SET [TrackRecordChanges] = 0
WHERE [SchemaName] = N'${flyway:defaultSchema}'
  AND [TrackRecordChanges] = 1
  AND [BaseTable] IN (
      N'Meeting', N'MeetingSeries', N'MeetingSeriesAttendee', N'MeetingAttendee',
      N'MeetingAgendaItem', N'MeetingLink', N'MeetingNote', N'MeetingDecision', N'MeetingTranscript'
  );
GO

-- SQL Server already has spDeleteMeetingAgendaItemType from v1.14.
