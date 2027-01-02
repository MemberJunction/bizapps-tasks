-- Run against a fresh install as the migration login, without a pre-existing CREATE grant.
BEGIN;
DO $$
DECLARE
    table_name text;
    base_view regclass;
    operation text;
    routine text;
    item_id uuid;
    result_id uuid;
BEGIN
    IF current_setting('is_superuser') <> 'off' OR NOT pg_has_role(current_user, 'mj_rls_bypass', 'MEMBER') THEN
        RAISE EXCEPTION 'Expected a non-superuser installer with mj_rls_bypass membership';
    END IF;
    IF has_schema_privilege('mj_rls_bypass', '__mj_bizappstasks', 'CREATE') THEN
        RAISE EXCEPTION 'Installer left CREATE on the Tasks schema';
    END IF;
    IF (SELECT count(*) FROM pg_proc
        WHERE pronamespace = '__mj_bizappstasks'::regnamespace AND proowner = 'mj_rls_bypass'::regrole
          AND prorettype = 'trigger'::regtype AND prosecdef) < 18 THEN
        RAISE EXCEPTION 'Missing mj_rls_bypass trigger ownership';
    END IF;

    FOREACH table_name IN ARRAY ARRAY[
        'Meeting', 'MeetingSeries', 'MeetingSeriesAttendee', 'MeetingAttendee', 'MeetingAgendaItem',
        'MeetingLink', 'MeetingNote', 'MeetingDecision', 'MeetingTranscript', 'MeetingType', 'MeetingAgendaItemType'
    ] LOOP
        -- Resolve the physical view in PostgreSQL's folded namespace. Entity
        -- metadata may retain the mixed-case schema name from SQL Server.
        SELECT c.oid INTO STRICT base_view
        FROM __mj."Entity" e
        JOIN pg_namespace n ON n.nspname = lower(e."SchemaName")
        JOIN pg_class c ON c.relnamespace = n.oid AND c.relname = e."BaseView" AND c.relkind = 'v'
        WHERE n.nspname = '__mj_bizappstasks' AND e."BaseTable" = table_name
          AND e."TrackRecordChanges" = (table_name IN ('MeetingType', 'MeetingAgendaItemType'));

        FOREACH operation IN ARRAY ARRAY['Create', 'Update', 'Delete'] LOOP
            routine := 'sp' || operation || table_name;
            IF (SELECT count(*) FROM pg_proc
                WHERE pronamespace = '__mj_bizappstasks'::regnamespace AND proname = routine
                  AND prokind = 'f' AND proretset AND proargtypes[0] = 'uuid'::regtype
                  AND CASE WHEN operation = 'Delete' THEN pronargs = 1 AND prorettype = 'uuid'::regtype
                           ELSE prorettype = (SELECT reltype FROM pg_class WHERE oid = base_view) END
                  AND has_function_privilege('cdp_Developer', oid, 'EXECUTE')
                  AND has_function_privilege('cdp_Integration', oid, 'EXECUTE')) <> 1 THEN
                RAISE EXCEPTION 'Expected one callable MJ routine for %', routine;
            END IF;
        END LOOP;
    END LOOP;

    SELECT "ID" INTO STRICT item_id FROM __mj_bizappstasks."spCreateMeetingAgendaItemType"(
        p_name => 'CI agenda item type', p_code => 'ci-meeting-crud');
    SELECT "ID" INTO STRICT result_id FROM __mj_bizappstasks."spUpdateMeetingAgendaItemType"(
        item_id, p_name => 'Updated by CI') WHERE "Name" = 'Updated by CI';
    IF result_id IS DISTINCT FROM item_id THEN
        RAISE EXCEPTION 'Update returned an unexpected ID';
    END IF;
    SELECT * INTO STRICT result_id FROM __mj_bizappstasks."spDeleteMeetingAgendaItemType"(item_id);
    IF result_id IS DISTINCT FROM item_id THEN
        RAISE EXCEPTION 'Delete did not return the deleted ID';
    END IF;
    SELECT * INTO STRICT result_id FROM __mj_bizappstasks."spDeleteMeetingAgendaItemType"(item_id);
    IF result_id IS NOT NULL THEN
        RAISE EXCEPTION 'Deleting a missing ID should return one NULL row';
    END IF;
END;
$$;


-- Exercise the proposed metadata before the release engineer bakes Metadata_Sync.
-- Use actual PostgreSQL UUID/text semantics and real owner grants from the triggers.
\set filters `cat metadata/row-level-security-filters/.row-level-security-filters.json`
CREATE TEMP TABLE series_filters AS
SELECT item->'fields'->>'Name' AS name,
       (item->'fields'->>'PlatformVariants')::jsonb #>> '{FilterText,postgresql}' AS predicate
FROM jsonb_array_elements(:'filters'::jsonb) AS item;

DO $$
DECLARE
    organizer CONSTANT uuid := 'abcdefab-1234-4321-8765-abcdefabcdef';
    caller CONSTANT uuid := 'defdefab-1234-4321-8765-abcdefabcdef';
    series_id uuid;
    linked_id text;
    filter_name text;
    relation_name text;
    predicate_sql text;
    visible boolean;
BEGIN
    INSERT INTO __mj_bizappscommon."Person" ("ID", "FirstName", "LastName")
    VALUES (organizer, 'Series', 'Organizer');
    INSERT INTO __mj."User" ("ID", "Type", "Email", "Name", "LinkedEntityID", "IsActive")
    VALUES (caller, 'User', 'series@example.test', 'Series Test', '7a94ada9-7880-4fae-97d8-db0e934c3f5f', true);
    SELECT "ID" INTO STRICT series_id FROM __mj_bizappstasks."spCreateMeetingSeries"(
        p_name => 'Private series', p_organizerpersonid => organizer, p_recurrencerule => 'FREQ=WEEKLY',
        p_timezone => 'UTC', p_firststartsat => now(), p_durationminutes => 15, p_visibility => 'Private');
    PERFORM * FROM __mj_bizappstasks."spCreateMeetingSeriesAttendee"(
        p_seriesid => series_id, p_email => 'attendee@example.test');
    PERFORM * FROM __mj_bizappstasks."spCreateMeetingLink"(
        p_seriesid => series_id, p_entityid => '7a94ada9-7880-4fae-97d8-db0e934c3f5f', p_recordid => organizer::text);

    FOREACH linked_id IN ARRAY ARRAY[upper(organizer::text), organizer::text, '', 'invalid', caller::text] LOOP
        UPDATE __mj."User" SET "LinkedEntityRecordID" = linked_id WHERE "ID" = caller;
        FOR filter_name, relation_name IN VALUES
            ('Tasks: Visible Meeting Series', 'MeetingSeries'),
            ('Tasks: Visible Meeting Series Attendees', 'MeetingSeriesAttendee'),
            ('Tasks: Visible Meeting Links', 'MeetingLink')
        LOOP
            SELECT replace(replace(predicate, '{{UserID}}', caller::text), '{{IsAnonymous}}', '0')
            INTO STRICT predicate_sql FROM series_filters WHERE name = filter_name;
            EXECUTE format('SELECT EXISTS (SELECT FROM __mj_bizappstasks.%I WHERE %I = $1 AND (%s))',
                relation_name, CASE WHEN relation_name = 'MeetingSeries' THEN 'ID' ELSE 'SeriesID' END, predicate_sql)
            INTO visible USING series_id;
            IF visible <> (lower(linked_id) = organizer::text) THEN
                RAISE EXCEPTION 'Incorrect organizer visibility for %, link %', filter_name, linked_id;
            END IF;
        END LOOP;
    END LOOP;
END;
$$;
ROLLBACK;
