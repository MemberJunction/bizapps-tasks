/**
 * The `--mj-*` token check (#130): unknown names are reported with or without a fallback, dynamic
 * prefixes like `var(--mj-status-${tone})` are caught, the allowlist must match the Angular
 * package's MJ floor, and both Angular UI packages use only tokens MemberJunction defines.
 */
import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { mjFloor, readAllowlist, scanRepo, unknownTokenUses } from '../check-mj-tokens.mjs';

const KNOWN = new Set(['--mj-bg-surface', '--mj-text-primary', '--mj-text-base', '--mj-brand-primary']);

describe('scripts/check-mj-tokens.mjs', () => {
    it('passes a defined token', () => {
        assert.deepEqual(unknownTokenUses('color: var(--mj-text-primary);', KNOWN), []);
    });

    it('reports an undefined token with its 1-based line number', () => {
        assert.deepEqual(unknownTokenUses('a {}\nbackground: var(--mj-bg-hover);', KNOWN), [
            { line: 2, name: '--mj-bg-hover' },
        ]);
    });

    it('reports an undefined token even when a fallback is supplied', () => {
        assert.deepEqual(unknownTokenUses('font-family: var(--mj-font-mono, monospace);', KNOWN), [
            { line: 1, name: '--mj-font-mono' },
        ]);
        assert.deepEqual(unknownTokenUses('font-size: var(--mj-text-md, 1rem);', KNOWN), [
            { line: 1, name: '--mj-text-md' },
        ]);
        assert.deepEqual(
            unknownTokenUses('--mjt-brand-subtle: var(--mj-brand-primary-subtle, rgba(0, 118, 182, 0.08));', KNOWN),
            [{ line: 1, name: '--mj-brand-primary-subtle' }],
        );
    });

    it('checks nested var() fallbacks independently of the outer defined token', () => {
        assert.deepEqual(unknownTokenUses('color: var(--mj-text-primary, var(--mj-nope));', KNOWN), [
            { line: 1, name: '--mj-nope' },
        ]);
    });

    it('flags runtime-constructed --mj-status- prefix expressions', () => {
        assert.deepEqual(unknownTokenUses('color: var(--mj-status-${tone});', KNOWN), [
            { line: 1, name: '--mj-status-' },
        ]);
    });

    it('reads the floor from a caret range, exact version, or semver prerelease', () => {
        assert.equal(mjFloor('^6.1.5'), '6.1.5');
        assert.equal(mjFloor('6.2.0'), '6.2.0');
        assert.equal(mjFloor('^6.3.0-edge.1'), '6.3.0');
        assert.equal(mjFloor('6.3.0-edge.6'), '6.3.0');
        assert.equal(mjFloor('6.3.0-rc.2'), '6.3.0');
        assert.throws(() => mjFloor('^6.3.0-'));
        assert.throws(() => mjFloor('~6.1.5'));
        assert.throws(() => mjFloor(undefined));
    });

    it('throws when scripts/mj-tokens.json disagrees with packages/Angular @memberjunction/core floor', () => {
        const dir = mkdtempSync(join(tmpdir(), 'bizapps-tasks-mj-tokens-'));
        try {
            mkdirSync(join(dir, 'scripts'), { recursive: true });
            mkdirSync(join(dir, 'packages/Angular'), { recursive: true });
            writeFileSync(
                join(dir, 'scripts/mj-tokens.json'),
                JSON.stringify({ mjVersion: '6.1.5', tokens: ['--mj-text-primary'] }),
            );
            writeFileSync(
                join(dir, 'packages/Angular/package.json'),
                JSON.stringify({ devDependencies: { '@memberjunction/core': '6.3.0-edge.6' } }),
            );
            assert.throws(() => readAllowlist(dir), /MJ 6\.1\.5.*floors at 6\.3\.0/);
        } finally {
            rmSync(dir, { recursive: true, force: true });
        }
    });

    it('ensures packages/Angular and packages/AngularWidgets use only tokens MemberJunction defines', () => {
        const { violations, emptyRoots } = scanRepo();
        assert.deepEqual(emptyRoots, []);
        assert.deepEqual(violations, []);
    });
});
