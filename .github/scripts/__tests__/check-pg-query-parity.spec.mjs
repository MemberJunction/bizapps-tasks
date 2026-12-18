import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { CheckPgQueryParity, PG_DIALECT_LOOKUP } from '../check-pg-query-parity.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const SCRIPT = join(HERE, '..', 'check-pg-query-parity.mjs');
const REPO_ROOT = resolve(HERE, '../../..');

function makeDir() {
    return mkdtempSync(join(tmpdir(), 'pg-query-parity-spec-'));
}

test('check-pg-query-parity --self-test passes', () => {
    const res = spawnSync(process.execPath, [SCRIPT, '--self-test'], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr || res.stdout);
    assert.match(res.stdout, /self-test passed/);
});

test('check-pg-query-parity passes on the repository root', () => {
    const res = spawnSync(process.execPath, [SCRIPT, '--root', REPO_ROOT], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr || res.stdout);
    assert.match(res.stdout, /PostgreSQL query & filter parity verified/);
});

test('catches template parameter drift between .sql and .pg.sql', (t) => {
    const dir = makeDir();
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    mkdirSync(join(dir, 'metadata', 'queries', 'SQL'), { recursive: true });
    writeFileSync(
        join(dir, 'metadata', 'queries', 'SQL', 'q.sql'),
        'SELECT 1 WHERE 1=1 {% if StartDate %} AND d >= {{ StartDate | sqlDate }} {% endif %};\n',
        'utf8',
    );
    writeFileSync(
        join(dir, 'metadata', 'queries', 'SQL', 'q.pg.sql'),
        'SELECT 1;\n',
        'utf8',
    );
    writeFileSync(
        join(dir, 'metadata', 'queries', '.q.json'),
        JSON.stringify([
            {
                fields: { Name: 'Q', SQL: '@file:SQL/q.sql' },
                relatedEntities: {
                    'MJ: Query SQLs': [
                        {
                            fields: {
                                QueryID: '@parent:ID',
                                SQLDialectID: PG_DIALECT_LOOKUP,
                                SQL: '@file:SQL/q.pg.sql',
                            },
                            primaryKey: { ID: '11111111-1111-4111-8111-111111111112' },
                        },
                    ],
                },
                primaryKey: { ID: '11111111-1111-4111-8111-111111111111' },
            },
        ]),
        'utf8',
    );

    const res = CheckPgQueryParity(dir);
    assert.equal(res.ok, false);
    assert.ok(res.errors.some((e) => /Template parameter mismatch/.test(e.message)));
});

test('catches Flyway placeholder leakage in stored query .pg.sql', (t) => {
    const dir = makeDir();
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    mkdirSync(join(dir, 'metadata', 'queries', 'SQL'), { recursive: true });
    writeFileSync(join(dir, 'metadata', 'queries', 'SQL', 'q.sql'), 'SELECT 1 FROM [__mj].[User];\n', 'utf8');
    writeFileSync(join(dir, 'metadata', 'queries', 'SQL', 'q.pg.sql'), 'SELECT 1 FROM ${mjSchema}."User";\n', 'utf8');
    writeFileSync(
        join(dir, 'metadata', 'queries', '.q.json'),
        JSON.stringify([
            {
                fields: { Name: 'Q', SQL: '@file:SQL/q.sql' },
                relatedEntities: {
                    'MJ: Query SQLs': [
                        {
                            fields: {
                                QueryID: '@parent:ID',
                                SQLDialectID: PG_DIALECT_LOOKUP,
                                SQL: '@file:SQL/q.pg.sql',
                            },
                            primaryKey: { ID: '11111111-1111-4111-8111-111111111113' },
                        },
                    ],
                },
                primaryKey: { ID: '11111111-1111-4111-8111-111111111111' },
            },
        ]),
        'utf8',
    );

    const res = CheckPgQueryParity(dir);
    assert.equal(res.ok, false);
    assert.ok(res.errors.some((e) => /Flyway placeholder/.test(e.message)));
});
