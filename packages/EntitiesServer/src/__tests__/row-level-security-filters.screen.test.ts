/**
 * Every row filter this app ships must pass the screen MJ runs when a role filter is saved
 * (`ScreenRoleRowFilterText` in `@memberjunction/core-entities-server`): `SQLExpressionValidator` in the
 * `where_clause` context with subqueries allowed and every called function allowed. It refuses UNION,
 * INTERSECT, EXCEPT, IF and FOR among others (EXISTS, ANY, ALL and SOME are allowed where subqueries are), and
 * `mj sync push` rolls back on the first refusal. That package is not a dependency of this one, so the test
 * makes the same validator call.
 */
import { readdirSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { SQLExpressionValidator } from '@memberjunction/global';
import { describe, expect, it } from 'vitest';

interface FilterRecord { fields: { Name: string; FilterText: string } }

const DIR = resolve(dirname(fileURLToPath(import.meta.url)), '../../../../metadata/row-level-security-filters');
const FILTERS: Array<[string, string]> = readdirSync(DIR)
    .filter((f) => f.startsWith('.') && f.endsWith('.json') && f !== '.mj-sync.json')
    .flatMap((file) => (JSON.parse(readFileSync(join(DIR, file), 'utf8')) as FilterRecord[]).map((r): [string, string] => [`${file}: ${r.fields.Name}`, r.fields.FilterText]));

describe('row-level-security filters — the save-time screen', () => {
    it('finds the filter files', () => {
        expect(FILTERS.length).toBeGreaterThan(0);
    });

    it.each(FILTERS)('%s passes', (_name, text) => {
        const calledFunctions = [...text.matchAll(/\b([A-Za-z_][A-Za-z0-9_]*)\s*\(/g)].map((m) => m[1]);
        const screen = SQLExpressionValidator.Instance.validate(text, { context: 'where_clause', allowSubqueries: true, additionalAllowed: calledFunctions });
        expect(screen.error ?? null).toBeNull();
        expect(screen.valid).toBe(true);
    });
});
