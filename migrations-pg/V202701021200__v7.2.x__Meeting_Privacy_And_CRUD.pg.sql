-- @mj-pg-provenance: split-bake v1 source=V202701021200__v7.2.x__Meeting_Privacy_And_CRUD.sql source-sha256=78e5fcf9a6f32ae15d8f3bcea77c436262fa6c49501983ce4b0900c6d7304199 mode=needs-hand-rebaked
-- Keep snapshots and diffs out of MJ: Record Changes, even before a meeting
-- becomes Private. Leave shared configuration and existing audit history intact.
-- Matches metadata/entities/.meeting-privacy.json. MJ enforces target-record
-- read access on existing history.
UPDATE ${mjSchema}."Entity"
SET "TrackRecordChanges" = FALSE
WHERE lower("SchemaName") = '__mj_bizappstasks'
  AND "TrackRecordChanges"
  AND "BaseTable" IN (
      'Meeting', 'MeetingSeries', 'MeetingSeriesAttendee', 'MeetingAttendee',
      'MeetingAgendaItem', 'MeetingLink', 'MeetingNote', 'MeetingDecision', 'MeetingTranscript'
  );

-- v1.14 skipped the original procedures. v7 retired VideoProvider and
-- regenerated the remaining CRUD functions except this delete. Match the
-- CodeGen delete contract, including a single NULL result for a missing ID.
CREATE OR REPLACE FUNCTION __mj_bizappstasks."spDeleteMeetingAgendaItemType"(IN p_ID UUID)
RETURNS TABLE("_result_id" UUID)
LANGUAGE plpgsql AS $$
DECLARE
    deleted_id UUID;
BEGIN
    DELETE FROM __mj_bizappstasks."MeetingAgendaItemType"
    WHERE "ID" = p_ID
    RETURNING "ID" INTO deleted_id;
    RETURN QUERY SELECT deleted_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION __mj_bizappstasks."spDeleteMeetingAgendaItemType"(UUID) FROM PUBLIC;
DO $$
DECLARE
    role_name TEXT;
BEGIN
    FOR role_name IN SELECT rolname FROM pg_catalog.pg_roles WHERE rolname IN ('cdp_Developer', 'cdp_Integration')
    LOOP
        EXECUTE format('GRANT EXECUTE ON FUNCTION __mj_bizappstasks."spDeleteMeetingAgendaItemType"(UUID) TO %I', role_name);
    END LOOP;
END;
$$;
