/**
 * The scoped roles' hidden-assignee read filters (metadata/row-level-security-filters/.scoped-roles-rls-filters.json).
 *
 * A hidden assignee's comments, activities and check-ins are excluded from other readers. The exclusion
 * must cover an assignee that is a user (MJ: Users) as well as one that is a person, and must not use a
 * `NOT IN (subquery)` over a column that can be NULL: one NULL in the subquery makes `NOT IN` UNKNOWN for
 * every row, so nothing is excluded (a caller whose People link has no record ID saw every hidden row).

 *
 * row-level-security-filters.screen.test.ts runs MJ's save-time screen on these filters and every other.
 */
import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';

interface FilterRecord { fields: { Name: string; Description: string; FilterText: string } }

const FILE = resolve(dirname(fileURLToPath(import.meta.url)), '../../../../metadata/row-level-security-filters/.scoped-roles-rls-filters.json');
const FILTERS = JSON.parse(readFileSync(FILE, 'utf8')) as FilterRecord[];
const HIDDEN_FILTERS: Record<string, { view: string; authorUserColumn: string | null }> = {
    'Tasks: Comments On Tasks Assigned To Me': { view: 'vwTaskComments', authorUserColumn: null },
    'Tasks: Organization Visible Comments': { view: 'vwTaskComments', authorUserColumn: null },
    'Tasks: Activities On Tasks Assigned To Me': { view: 'vwTaskActivities', authorUserColumn: null },
    'Tasks: Organization Visible Activities': { view: 'vwTaskActivities', authorUserColumn: null },
    'Tasks: Check Ins On Tasks Assigned To Me': { view: 'vwTaskCheckIns', authorUserColumn: 'AuthorUserID' },
    'Tasks: Organization Visible Check Ins': { view: 'vwTaskCheckIns', authorUserColumn: 'AuthorUserID' },
};

function filterText(name: string): string {
    const record = FILTERS.find((f) => f.fields.Name === name);
    if (!record) throw new Error(`no filter named '${name}'`);
    return record.fields.FilterText;
}

/** The hidden-assignee exclusion clause of a filter: everything from its `ID NOT IN (SELECT hx.ID`. */
function exclusion(name: string): string {
    const text = filterText(name);
    const at = text.indexOf('ID NOT IN (SELECT hx.ID');
    if (at < 0) throw new Error(`'${name}' has no hidden-assignee exclusion`);
    return text.slice(at);
}

describe('scoped roles — hidden-assignee read filters', () => {
    it.each(Object.keys(HIDDEN_FILTERS))('%s uses NOT IN only over the primary key, which is never NULL', (name) => {
        const notIns = [...filterText(name).matchAll(/(\S+) NOT IN \(SELECT (\S+)/g)].map((m) => `${m[1]} NOT IN (SELECT ${m[2]}`);
        expect(notIns).toEqual(['ID NOT IN (SELECT hx.ID']);
    });

    it.each(Object.keys(HIDDEN_FILTERS))('%s excludes the rows of a hidden assignee that is a user, not only a person', (name) => {
        const clause = exclusion(name);
        expect(clause).toContain(`FROM [__mj_BizAppsTasks].[${HIDDEN_FILTERS[name].view}] hx`);
        expect(clause).toContain("ha.AssigneeEntityID IN (SELECT ue.ID FROM [__mj].[vwEntities] ue WHERE ue.Name = N'MJ: Users')");
        expect(clause).toContain("ha.AssigneeEntityID IN (SELECT pe0.ID FROM [__mj].[vwEntities] pe0 WHERE pe0.Name = N'MJ_BizApps_Common: People'");
        const userColumn = HIDDEN_FILTERS[name].authorUserColumn;
        if (userColumn) expect(clause).toContain(`hx.${userColumn} = TRY_CAST(ha.AssigneeRecordID AS UNIQUEIDENTIFIER)`);
    });

    it.each(Object.keys(HIDDEN_FILTERS))("%s keeps the caller's own rows with COUNT(*) = 0 tests, never a NOT IN", (name) => {
        const clause = exclusion(name);
        expect(clause).toMatch(/\(SELECT COUNT\(\*\) FROM \[__mj\]\.\[vwUsers\] mu WHERE mu\.ID = TRY_CAST\('\{\{UserID\}\}' AS UNIQUEIDENTIFIER\) .*?\) = 0/);
        expect(clause).toMatch(/\(SELECT COUNT\(\*\) FROM \[__mj_BizAppsCommon\]\.\[vwPeople\] mp WHERE mp\.ID = hx\.\w+ AND mp\.LinkedUserID = TRY_CAST\('\{\{UserID\}\}' AS UNIQUEIDENTIFIER\)\) = 0/);
        if (HIDDEN_FILTERS[name].authorUserColumn) expect(clause).toContain("(hx.AuthorUserID IS NULL OR hx.AuthorUserID <> TRY_CAST('{{UserID}}' AS UNIQUEIDENTIFIER))");
    });

    it('balances the parentheses of every filter', () => {
        for (const f of FILTERS) {
            let depth = 0;
            for (const ch of f.fields.FilterText) {
                depth += ch === '(' ? 1 : ch === ')' ? -1 : 0;
                expect(depth, f.fields.Name).toBeGreaterThanOrEqual(0);
            }
            expect(depth, f.fields.Name).toBe(0);
        }
    });
});
