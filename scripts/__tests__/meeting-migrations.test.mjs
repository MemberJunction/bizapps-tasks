import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';
import { CompareSemver } from '../../.github/scripts/release-lines.mjs';

const root = resolve(import.meta.dirname, '../..');
const read = path => readFileSync(resolve(root, path), 'utf8');
const stem = 'V202701021200__v7.2.x__Meeting_Privacy_And_CRUD';
const pg = read(`migrations-pg/${stem}.pg.sql`);
const tsql = read(`migrations/${stem}.sql`);
const contentTables = new Map([
  ['Meeting', 'Meetings'],
  ['MeetingSeries', 'Meeting Series'],
  ['MeetingSeriesAttendee', 'Meeting Series Attendees'],
  ['MeetingAttendee', 'Meeting Attendees'],
  ['MeetingAgendaItem', 'Meeting Agenda Items'],
  ['MeetingNote', 'Meeting Notes'],
  ['MeetingLink', 'Meeting Links'],
  ['MeetingDecision', 'Meeting Decisions'],
  ['MeetingTranscript', 'Meeting Transcripts'],
]);

test('meeting content opts out of Record Changes in release metadata', () => {
  const records = JSON.parse(read('metadata/entities/.meeting-privacy.json'));
  assert.equal(records.length, contentTables.size);
  for (const suffix of contentTables.values()) {
    const name = `MJ_BizApps_Tasks: ${suffix}`;
    const record = records.find(r => r.fields.Name === name);
    assert.equal(record?.primaryKey.ID, `@lookup:MJ: Entities.Name=${name}`);
    assert.equal(record.fields.TrackRecordChanges, false, name);
  }
});

for (const [platform, sql] of [['SQL Server', tsql], ['PostgreSQL', pg]]) {
  test(`${platform} disables tracking only for Tasks meeting content and replays safely`, () => {
    // Exercise the actual UPDATE on a minimal catalogue, normalizing schema placeholders
    // and SQL Server's Unicode literal prefix for SQLite.
    const update = sql.match(/UPDATE [^;]+;/)[0]
      .replaceAll('${mjSchema}', 'core')
      .replaceAll('${flyway:defaultSchema}', '__mj_BizAppsTasks')
      .replace(/\bN'/g, "'");
    const db = new DatabaseSync(':memory:');
    try {
      db.exec("ATTACH ':memory:' AS core");
      db.exec('CREATE TABLE core.Entity (SchemaName TEXT, BaseTable TEXT, TrackRecordChanges INTEGER)');
      const seed = db.prepare('INSERT INTO core.Entity VALUES (?, ?, 1)');
      const schema = platform === 'PostgreSQL' ? '__mj_bizappstasks' : '__mj_BizAppsTasks';
      for (const table of [...contentTables.keys(), 'MeetingType', 'MeetingAgendaItemType', 'Task']) {
        seed.run(schema, table);
      }
      seed.run('__mj', 'Meeting');
      const apply = db.prepare(update);
      assert.equal(apply.run().changes, contentTables.size);
      assert.equal(apply.run().changes, 0);
      const rows = db.prepare('SELECT * FROM core.Entity').all();
      for (const row of rows) {
        const protectedContent = row.SchemaName === schema && contentTables.has(row.BaseTable);
        assert.equal(row.TrackRecordChanges, protectedContent ? 0 : 1, row.BaseTable);
      }
    } finally {
      db.close();
    }
  });
}

test('the PostgreSQL repair preserves existing CRUD overloads and never grants PUBLIC execute', () => {
  const routine = '__mj_bizappstasks."spDeleteMeetingAgendaItemType"';
  assert.ok(pg.includes(`CREATE OR REPLACE FUNCTION ${routine}(IN p_ID UUID)`));
  assert.ok(pg.includes(`REVOKE EXECUTE ON FUNCTION ${routine}(UUID) FROM PUBLIC`));
  assert.doesNotMatch(pg, /DROP\s+(?:FUNCTION|VIEW)|SECURITY DEFINER|WHEN OTHERS/i);
  assert.match(pg, /RETURNS TABLE\("_result_id" UUID\)/);
});

test('the installer and host require MJ with temporary schema grants for non-superusers', () => {
  const { mjVersionRange } = JSON.parse(read('mj-app.json'));
  const { devDependencies } = JSON.parse(read('package.json'));
  for (const version of [mjVersionRange, devDependencies['@memberjunction/cli']]) {
    const minimum = version.split(' ')[0].replace(/^>=/, '');
    assert.ok(CompareSemver(minimum, '6.3.0-edge.8') >= 0, version);
  }
});
