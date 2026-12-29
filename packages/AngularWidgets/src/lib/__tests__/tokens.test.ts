import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { MEETING_TOKENS_CSS } from '../tokens.js';

const HERE = dirname(fileURLToPath(import.meta.url));
const TOKENS_ALLOWLIST_PATH = resolve(HERE, '../../../../../scripts/mj-tokens.json');

interface MjTokensAllowlist {
    mjVersion: string;
    tokens: string[];
}

describe('MEETING_TOKENS_CSS', () => {
    it('references only MemberJunction-defined --mj-* custom properties', () => {
        const allowlist = JSON.parse(readFileSync(TOKENS_ALLOWLIST_PATH, 'utf8')) as MjTokensAllowlist;
        const known = new Set(allowlist.tokens);
        const referenced = [...MEETING_TOKENS_CSS.matchAll(/var\(\s*(--mj-[a-z0-9-]+)/g)].map((m) => m[1]);
        const unknown = referenced.filter((token) => !known.has(token));

        expect(referenced.length).toBeGreaterThan(0);
        expect(unknown).toEqual([]);
        expect(MEETING_TOKENS_CSS).not.toContain('--mj-brand-primary-subtle');
        expect(MEETING_TOKENS_CSS).toContain('--mjt-brand-subtle: color-mix(');
    });
});
