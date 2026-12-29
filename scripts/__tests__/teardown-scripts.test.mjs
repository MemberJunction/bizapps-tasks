import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { test } from 'node:test';

const REPO_ROOT = resolve(import.meta.dirname, '..', '..');
const TSQL_DIR = join(REPO_ROOT, 'teardown');
const PG_DIR = join(REPO_ROOT, 'teardown-pg');

const AISKILL_REFERENCING_TABLES = [
  'AIAgentRhythmTemplate',
  'AIAgentContextItem',
  'AIAgentLearningCycleProposal',
  'SearchExecutionLog',
  'ConversationSkill',
  'AISkillPermission',
  'AISkillSearchScope',
  'AISkillSubAgent',
  'AISkillAction',
  'AIAgentSkill',
];

test('teardown/ and teardown-pg/ maintain 1:1 file parity', () => {
  const tsqlFiles = readdirSync(TSQL_DIR).filter((f) => f.endsWith('.sql')).sort();
  const pgFiles = readdirSync(PG_DIR).filter((f) => f.endsWith('.pg.sql')).sort();

  const expectedPg = tsqlFiles.map((f) => f.replace(/\.sql$/, '.pg.sql'));
  assert.deepEqual(pgFiles, expectedPg, 'Every teardown/*.sql file must have a matching teardown-pg/*.pg.sql twin');
});

for (const [label, dir, ext, identWrap] of [
  ['SQL Server', TSQL_DIR, '.sql', (name) => `[${name}]`],
  ['PostgreSQL', PG_DIR, '.pg.sql', (name) => `"${name}"`],
]) {
  test(`${label} teardown scripts clear all AISkill FK dependents before deleting AISkill`, () => {
    const files = readdirSync(dir).filter((f) => f.endsWith(ext)).sort();
    assert.ok(files.length > 0, `Expected teardown files in ${dir}`);

    for (const file of files) {
      const sql = readFileSync(join(dir, file), 'utf8');
      const deleteSkillToken = `DELETE FROM ${identWrap('${mjSchema}')}.${identWrap('AISkill')}`;
      const deleteIdx = sql.indexOf(deleteSkillToken);
      if (deleteIdx === -1) {
        continue;
      }

      const beforeDelete = sql.slice(0, deleteIdx);
      for (const table of AISKILL_REFERENCING_TABLES) {
        const tableToken = `${identWrap('${mjSchema}')}.${identWrap(table)}`;
        assert.ok(
          beforeDelete.includes(tableToken),
          `${file} deletes AISkill without first clearing referencing table ${table} (expected ${tableToken} before ${deleteSkillToken})`
        );
      }
    }
  });

  test(`${label} teardown covers daily-work-report rhythm template key`, () => {
    const v2 = readFileSync(join(dir, `V2__Remove_Chief_of_Staff_Tasks_Skills${ext}`), 'utf8');
    assert.ok(
      v2.includes('daily-work-report'),
      `V2 teardown (${label}) must include WorkstreamKey 'daily-work-report'`
    );
  });

  test(`${label} V2 teardown clears bizapps-tasks Action FKs before deleting Action`, () => {
    const v2 = readFileSync(join(dir, `V2__Remove_Chief_of_Staff_Tasks_Skills${ext}`), 'utf8');
    const deleteActionToken = `DELETE FROM ${identWrap('${mjSchema}')}.${identWrap('Action')}`;
    const deleteIdx = v2.indexOf(deleteActionToken);
    assert.ok(deleteIdx !== -1, `Expected ${deleteActionToken} in V2 teardown (${label})`);
    const beforeDelete = v2.slice(0, deleteIdx);
    for (const table of ['TaskType', 'TaskTypeStatus', 'TaskNotificationConfig']) {
      assert.ok(
        beforeDelete.includes(identWrap(table)),
        `V2 teardown (${label}) must clear Action FKs on ${table} before deleting Action`
      );
    }
  });
}
