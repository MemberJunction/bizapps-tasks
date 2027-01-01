import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = join(HERE, '..');
const HARNESS = join(HERE, 'integration.mjs');

test('bizapps-tasks integration.mjs: --world-only selects task-world and excludes live-LLM bundles by default', () => {
    const res = spawnSync(process.execPath, [HARNESS, '--list', '--world-only'], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr);
    const plan = JSON.parse(res.stdout);
    assert.deepEqual(plan.selected, ['task-world']);
    assert.equal(plan.includeLive, false);
    assert.ok(!plan.domainBundles.includes('task-cos-live'));
});

test('bizapps-tasks integration.mjs: --shard=1/3..3/3 partition all registered deterministic bundles disjointly (non-circular)', () => {
    const plans = [1, 2, 3].map((k) => {
        const res = spawnSync(process.execPath, [HARNESS, '--list', `--shard=${k}/3`], { encoding: 'utf8' });
        assert.equal(res.status, 0, res.stderr);
        return JSON.parse(res.stdout);
    });
    for (const p of plans) {
        assert.ok(p.selected.length > 0, 'each shard must be non-empty');
        assert.ok(!p.selected.includes('task-world'), 'shards must not re-run task-world');
        assert.ok(!p.selected.includes('task-cos-live'), 'default shards must exclude live-LLM bundle');
    }
    const sharded = plans.flatMap((p) => p.selected);
    assert.equal(new Set(sharded).size, sharded.length, 'shards must be disjoint');
    assert.deepEqual(sharded.sort(), [...plans[0].domainBundles].sort());

    // Non-circular guard: compare harness bundle lists against every RegisterLifecycle() in packages/IntegrationTests/src/checks/*.ts
    const checksDir = join(REPO_ROOT, 'packages', 'IntegrationTests', 'src', 'checks');
    const registeredOnDisk = new Set();
    for (const file of readdirSync(checksDir).filter((f) => f.endsWith('.ts'))) {
        const src = readFileSync(join(checksDir, file), 'utf8');
        for (const [, name] of src.matchAll(/RegisterLifecycle\(\s*['"]([^'"]+)['"]/g)) {
            registeredOnDisk.add(name);
        }
    }
    const knownInHarness = new Set([
        ...plans[0].worldBundles,
        ...plans[0].domainBundles,
        ...plans[0].liveBundles,
        ...plans[0].optInBundles,
    ]);
    const unregistered = [...registeredOnDisk].filter((b) => !knownInHarness.has(b));
    assert.deepEqual(unregistered, [], `Registered bundles missing from integration.mjs: ${unregistered.join(', ')}`);
});

test('bizapps-tasks domain checks never call bare World() (must use GetOrLoadWorld for cross-process sharding)', () => {
    const checksDir = join(REPO_ROOT, 'packages', 'IntegrationTests', 'src', 'checks');
    const offenders = [];
    for (const file of readdirSync(checksDir).filter((f) => f.endsWith('.ts') && !f.includes('task-world'))) {
        const src = readFileSync(join(checksDir, file), 'utf8');
        if (/\bWorld\(\)/.test(src)) {
            offenders.push(file);
        }
    }
    assert.deepEqual(offenders, [], `Checks calling in-process World() instead of GetOrLoadWorld(ctx): ${offenders.join(', ')}`);
});

test('bizapps-tasks integration.mjs: invalid --shard args exit 2 cleanly', () => {
    for (const args of [['--shard'], ['--shard=0/3'], ['--shard=4/3'], ['--world-only', '--shard=1/3']]) {
        const res = spawnSync(process.execPath, [HARNESS, ...args], { encoding: 'utf8' });
        assert.equal(res.status, 2, `expected exit 2 for ${args.join(' ')}, got ${res.status}`);
        assert.doesNotMatch(res.stderr, /\n\s+at /);
    }
});

test('integration.yml: preserves DAG order (MJ -> common -> tasks) and world-before-shards on BOTH SQL + PG', () => {
    const yml = readFileSync(join(REPO_ROOT, '.github', 'workflows', 'integration.yml'), 'utf8');
    const sqlBlock = yml.split('\n  integration-sqlserver:\n')[1].split('\n  integration-postgres:\n')[0];
    const pgBlock = yml.split('\n  integration-postgres:\n')[1];

    for (const [label, block] of [['integration-sqlserver', sqlBlock], ['integration-postgres', pgBlock]]) {
        assert.ok(block, `missing ${label}`);
        const mjIdx = block.indexOf('Apply MJ Core');
        const commonIdx = block.indexOf('Apply BizApps Common');
        const tasksIdx = block.indexOf('Apply BizApps Tasks');
        const worldIdx = block.indexOf('node test-harnesses/integration.mjs --world-only');
        const shardIdx = block.indexOf('--shard="${n}/3"');
        assert.ok(
            mjIdx > 0 && commonIdx > mjIdx && tasksIdx > commonIdx && worldIdx > tasksIdx && shardIdx > worldIdx,
            `${label}: invalid DAG/world/shard step ordering`,
        );
    }
});
