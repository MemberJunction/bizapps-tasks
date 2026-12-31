import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const HARNESS = join(HERE, 'integration.mjs');

test('bizapps-tasks integration.mjs: --world-only selects task-world and excludes live-LLM bundles by default', () => {
    const res = spawnSync(process.execPath, [HARNESS, '--list', '--world-only'], { encoding: 'utf8' });
    assert.equal(res.status, 0, res.stderr);
    const plan = JSON.parse(res.stdout);
    assert.deepEqual(plan.selected, ['task-world']);
    assert.equal(plan.includeLive, false);
    assert.ok(!plan.domainBundles.includes('task-cos-live'));
});

test('bizapps-tasks integration.mjs: --shard=1/3..3/3 partition all deterministic domain bundles disjointly', () => {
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
    const all = plans.flatMap((p) => p.selected);
    assert.equal(new Set(all).size, all.length, 'shards must be disjoint');
    assert.deepEqual(all.sort(), [...plans[0].domainBundles].sort(), 'shards must cover all deterministic bundles');
});

test('bizapps-tasks integration.mjs: invalid --shard args exit 2 cleanly', () => {
    for (const args of [['--shard'], ['--shard=0/3'], ['--shard=4/3'], ['--world-only', '--shard=1/3']]) {
        const res = spawnSync(process.execPath, [HARNESS, ...args], { encoding: 'utf8' });
        assert.equal(res.status, 2, `expected exit 2 for ${args.join(' ')}, got ${res.status}`);
        assert.doesNotMatch(res.stderr, /\n\s+at /);
    }
});

test('integration.yml: preserves DAG order (MJ -> common -> tasks) and world-before-shards on SQL + PG', () => {
    const yml = readFileSync(join(HERE, '..', '.github', 'workflows', 'integration.yml'), 'utf8');
    assert.ok(yml.includes('integration-sqlserver:'));
    assert.ok(yml.includes('integration-postgres:'));
    const mjIdx = yml.indexOf('Apply MJ Core migrations');
    const commonIdx = yml.indexOf('Apply BizApps Common migrations');
    const tasksIdx = yml.indexOf('Apply BizApps Tasks migrations');
    const worldIdx = yml.indexOf('node test-harnesses/integration.mjs --world-only');
    const shardIdx = yml.indexOf('--shard="${n}/3"');
    assert.ok(mjIdx > 0 && commonIdx > mjIdx && tasksIdx > commonIdx && worldIdx > tasksIdx && shardIdx > worldIdx);
});
