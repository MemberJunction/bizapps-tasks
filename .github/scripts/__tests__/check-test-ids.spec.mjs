import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, rmSync, unlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { CheckTestIds } from '../check-test-ids.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const SCRIPT = join(HERE, '..', 'check-test-ids.mjs');
const REPO_ROOT = join(HERE, '..', '..', '..');

function makeTestJson({
    id,
    name,
    status = 'Active',
    configuration = {},
    typeName = 'Integration Test',
    deleteRecord,
    syncDeleteRecord,
    relatedEntities,
}) {
    const obj = {
        fields: {
            TypeID: `@lookup:MJ: Test Types.Name=${typeName}`,
            Name: name,
            Description: 'Fixture test record',
            InputDefinition: {},
            ExpectedOutcomes: { summary: 'Passes' },
            Configuration: configuration,
            Status: status,
        },
        primaryKey: { ID: id },
    };
    if (deleteRecord !== undefined) obj.deleteRecord = deleteRecord;
    if (syncDeleteRecord !== undefined) obj.sync = { deleteRecord: syncDeleteRecord };
    if (relatedEntities !== undefined) obj.relatedEntities = relatedEntities;
    return `${JSON.stringify(obj, null, 2)}\n`;
}

function initRepo(files = {}) {
    const dir = mkdtempSync(join(tmpdir(), 'check-test-ids-spec-'));
    execFileSync('git', ['init', '-q'], { cwd: dir });
    execFileSync('git', ['config', 'user.email', 'test@example.com'], { cwd: dir });
    execFileSync('git', ['config', 'user.name', 'Test'], { cwd: dir });
    mkdirSync(join(dir, 'metadata-optional/integration-test/tests'), { recursive: true });
    mkdirSync(join(dir, 'metadata-optional/regression-test/tests'), { recursive: true });
    mkdirSync(join(dir, 'metadata-tests/tests'), { recursive: true });
    writeFileSync(join(dir, 'README.md'), '# test\n', 'utf8');
    for (const [rel, content] of Object.entries(files)) {
        const full = join(dir, rel);
        mkdirSync(dirname(full), { recursive: true });
        writeFileSync(full, content, 'utf8');
    }
    execFileSync('git', ['add', '-A'], { cwd: dir });
    execFileSync('git', ['commit', '-q', '-m', 'base'], { cwd: dir });
    return dir;
}

test('real bizapps-tasks repo passes check:test-ids', () => {
    const res = spawnSync(process.execPath, [SCRIPT, '--root', REPO_ROOT], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr || res.stdout);
    assert.match(res.stdout, /check:test-ids passed/);
});

test('accepts valid universal IT/REG/EVAL IDs and legacy TSK-NN IDs', (t) => {
    const dir = initRepo({
        'metadata-optional/integration-test/tests/IT-TASKS-0001.json': makeTestJson({
            id: '11111111-1111-4111-8111-111111111101',
            name: 'IT-TASKS-0001 - Seed',
        }),
        'metadata-optional/regression-test/tests/REG-TASKS-0001.json': makeTestJson({
            id: '11111111-1111-4111-8111-111111111102',
            name: 'REG-TASKS-0001 - Smoke',
            typeName: 'Computer Use',
        }),
        'metadata-tests/tests/.TSK-00-world.json': makeTestJson({
            id: '11111111-1111-4111-8111-111111111103',
            name: 'TSK-00 - Legacy World',
        }),
    });
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    const result = CheckTestIds({ repoRoot: dir, baseRef: 'HEAD' });
    assert.equal(result.ok, true);
    assert.equal(result.scannedCount, 3);
});

test('rejects invalid test ID format in metadata-optional/', (t) => {
    const dir = initRepo({
        'metadata-optional/integration-test/tests/BAD-01.json': makeTestJson({
            id: '22222222-2222-4222-8222-222222222201',
            name: 'BAD-01 - Wrong format',
        }),
    });
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    const result = CheckTestIds({ repoRoot: dir });
    assert.equal(result.ok, false);
    assert.ok(result.violations.some((v) => v.code === 'INVALID_TEST_ID_FORMAT'));
});

test('rejects DUPLICATE_TEST_ID and DUPLICATE_PRIMARY_KEY', (t) => {
    const dir = initRepo({
        'metadata-optional/integration-test/tests/IT-TASKS-0001.json': makeTestJson({
            id: '33333333-3333-4333-8333-333333333301',
            name: 'IT-TASKS-0001 - First',
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0002.json': makeTestJson({
            id: '33333333-3333-4333-8333-333333333301',
            name: 'IT-TASKS-0001 - Duplicate ID and PK',
        }),
    });
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    const result = CheckTestIds({ repoRoot: dir });
    assert.equal(result.ok, false);
    assert.ok(result.violations.some((v) => v.code === 'DUPLICATE_TEST_ID'));
    assert.ok(result.violations.some((v) => v.code === 'DUPLICATE_PRIMARY_KEY'));
});

test('rejects mj-sync deleteRecord object, boolean, sync, and nested relatedEntities forms', (t) => {
    const dir = initRepo({
        'metadata-optional/integration-test/tests/IT-TASKS-0001.json': makeTestJson({
            id: '44444444-4444-4444-8444-444444444401',
            name: 'IT-TASKS-0001 - Object deleteRecord',
            deleteRecord: { delete: true },
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0002.json': makeTestJson({
            id: '44444444-4444-4444-8444-444444444402',
            name: 'IT-TASKS-0002 - Boolean deleteRecord',
            deleteRecord: true,
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0003.json': makeTestJson({
            id: '44444444-4444-4444-8444-444444444403',
            name: 'IT-TASKS-0003 - Sync deleteRecord',
            syncDeleteRecord: { delete: true },
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0004.json': makeTestJson({
            id: '44444444-4444-4444-8444-444444444404',
            name: 'IT-TASKS-0004 - Nested deleteRecord',
            relatedEntities: {
                'MJ: Test Suite Tests': [
                    {
                        primaryKey: { ID: '44444444-4444-4444-8444-444444444499' },
                        deleteRecord: { delete: true },
                    },
                ],
            },
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0005.json': makeTestJson({
            id: '44444444-4444-4444-8444-444444444405',
            name: 'IT-TASKS-0005 - deleteRecord false still forbidden',
            deleteRecord: { delete: false },
        }),
    });
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    const result = CheckTestIds({ repoRoot: dir });
    assert.equal(result.ok, false);
    const deleteViolations = result.violations.filter((v) => v.code === 'DELETE_RECORD_FORBIDDEN');
    assert.equal(deleteViolations.length, 5);
    assert.match(deleteViolations[0].message, /deleteRecord: \{ delete: true \}/);
    assert.match(deleteViolations[3].message, /relatedEntities\["MJ: Test Suite Tests"\]\[0\]/);
});

test('enforces CK_Test_Status and requires deprecatedReason when Disabled', (t) => {
    const dir = initRepo({
        'metadata-optional/integration-test/tests/IT-TASKS-0001.json': makeTestJson({
            id: '55555555-5555-4555-8555-555555555501',
            name: 'IT-TASKS-0001 - Disabled with reason',
            status: 'Disabled',
            configuration: { deprecatedReason: 'Superseded by IT-TASKS-0002' },
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0002.json': makeTestJson({
            id: '55555555-5555-4555-8555-555555555502',
            name: 'IT-TASKS-0002 - Disabled without reason',
            status: 'Disabled',
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0003.json': makeTestJson({
            id: '55555555-5555-4555-8555-555555555503',
            name: 'IT-TASKS-0003 - Invalid status',
            status: 'Deprecated',
        }),
    });
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    const result = CheckTestIds({ repoRoot: dir });
    assert.equal(result.ok, false);
    assert.ok(result.violations.some((v) => v.code === 'MISSING_DEPRECATED_REASON' && v.testId === 'IT-TASKS-0002'));
    assert.ok(result.violations.some((v) => v.code === 'INVALID_STATUS' && v.testId === 'IT-TASKS-0003'));
    assert.ok(!result.violations.some((v) => v.testId === 'IT-TASKS-0001'));
});

test('detects deleted, renamed, and reused test IDs against --base including non-ASCII filenames', (t) => {
    const nonAsciiPath = 'metadata-optional/integration-test/tests/IT-TASKS-0001-café.json';
    const dir = initRepo({
        [nonAsciiPath]: makeTestJson({
            id: '66666666-6666-4666-8666-666666666601',
            name: 'IT-TASKS-0001 - Café check',
        }),
        'metadata-optional/integration-test/tests/IT-TASKS-0002.json': makeTestJson({
            id: '66666666-6666-4666-8666-666666666602',
            name: 'IT-TASKS-0002 - Will be deleted',
        }),
    });
    t.after(() => rmSync(dir, { recursive: true, force: true }));

    // Delete IT-TASKS-0002 and rename IT-TASKS-0001 while keeping its primaryKey.ID
    unlinkSync(join(dir, nonAsciiPath));
    unlinkSync(join(dir, 'metadata-optional/integration-test/tests/IT-TASKS-0002.json'));
    writeFileSync(
        join(dir, 'metadata-optional/integration-test/tests/IT-TASKS-0099.json'),
        makeTestJson({
            id: '66666666-6666-4666-8666-666666666601',
            name: 'IT-TASKS-0099 - Renamed ID reusing PK',
        }),
        'utf8',
    );

    const result = CheckTestIds({ repoRoot: dir, baseRef: 'HEAD' });
    assert.equal(result.ok, false);
    assert.ok(result.violations.some((v) => v.code === 'TEST_ID_RENAMED' && v.testId === 'IT-TASKS-0001'));
    assert.ok(result.violations.some((v) => v.code === 'TEST_ID_REUSED' && v.testId === 'IT-TASKS-0099'));
    assert.ok(result.violations.some((v) => v.code === 'TEST_ID_DELETED' && v.testId === 'IT-TASKS-0002'));
});
