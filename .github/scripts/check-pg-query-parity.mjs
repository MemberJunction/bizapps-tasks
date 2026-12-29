#!/usr/bin/env node
/**
 * PostgreSQL stored-query & SQL-filter metadata parity guard for BizApps Tasks.
 *
 * Enforces:
 *   1. Stored query SQL file parity under `metadata/queries/SQL/`:
 *        - Every base `<stem>.sql` file has a non-empty `<stem>.pg.sql` counterpart.
 *        - No orphaned `<stem>.pg.sql` file exists without a base `<stem>.sql`.
 *   2. Stored query metadata wiring under `metadata/queries/.*.json`:
 *        - Every query referencing `@file:SQL/<stem>.sql` wires a `relatedEntities["MJ: Query SQLs"]`
 *          record with `SQLDialectID: "@lookup:MJ: SQL Dialects.PlatformKey=postgresql"`,
 *          `QueryID: "@parent:ID"`, `SQL: "@file:SQL/<stem>.pg.sql"`, and a valid UUID `primaryKey.ID`.
 *        - Every `@file:` target referenced by `MJ: Query SQLs` exists on disk.
 *        - Nunjucks template parameters in `<stem>.pg.sql` match `<stem>.sql`.
 *   3. PostgreSQL dialect hygiene in `.pg.sql` files:
 *        - No T-SQL bracketed identifiers (`[col]`, `[__mj_BizAppsTasks]`), `ISNULL(`, `DATEDIFF(`,
 *          `DATEADD(`, `GETDATE(`, `GETUTCDATE(`, `TRY_CAST(`, `TRY_CONVERT(`, `CONVERT(`, `NVARCHAR`,
 *          `UNIQUEIDENTIFIER`, `TOP n`, `N'...'`, uppercase `__mj_BizApps*` schema names, or Flyway
 *          `${...}` placeholders.
 *   4. Dual-dialect parity for RLS and record-process SQL filters:
 *        - Any record in `metadata/row-level-security-filters/` or `metadata/record-processes/` whose
 *          SQL filter field contains bracketed schema references (`[schema].[object]`) must declare a
 *          non-empty `PlatformVariants.<field>.postgresql` variant free of T-SQLisms.
 *
 * Usage:
 *   node ./.github/scripts/check-pg-query-parity.mjs [--root <repo-root>]
 *   node ./.github/scripts/check-pg-query-parity.mjs --self-test
 */
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

export const PG_DIALECT_LOOKUP = '@lookup:MJ: SQL Dialects.PlatformKey=postgresql';
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const FILTER_SQL_FIELDS = ['FilterText', 'WhereClause', 'ExtraFilter', 'SQL', 'ConditionSQL'];
const BRACKETED_SCHEMA_RE = /\[[A-Za-z_][A-Za-z0-9_]*\]\s*\.\s*\[[A-Za-z_][A-Za-z0-9_]*\]/;

/**
 * Strips SQL line comments (`-- ...`), block comments (`/* ... *\/`), and single-quoted literals
 * while preserving Nunjucks tags and checking for T-SQL `N'...'` national string literals separately.
 */
function stripCommentsAndStrings(sql) {
    let out = '';
    let i = 0;
    const len = sql.length;
    while (i < len) {
        const ch = sql[i];
        const next = sql[i + 1];
        // Line comment
        if (ch === '-' && next === '-') {
            while (i < len && sql[i] !== '\n') i++;
            continue;
        }
        // Block comment
        if (ch === '/' && next === '*') {
            i += 2;
            while (i < len && !(sql[i] === '*' && sql[i + 1] === '/')) i++;
            i += 2;
            out += ' ';
            continue;
        }
        // Single-quoted string literal
        if (ch === "'") {
            i++;
            while (i < len) {
                if (sql[i] === "'" && sql[i + 1] === "'") {
                    i += 2;
                    continue;
                }
                if (sql[i] === "'") {
                    i++;
                    break;
                }
                i++;
            }
            out += "''";
            continue;
        }
        out += ch;
        i++;
    }
    return out;
}

/**
 * Strips only SQL comments (preserving string literals) so `N'...'` literals can be detected cleanly.
 */
function stripCommentsOnly(sql) {
    let out = '';
    let i = 0;
    const len = sql.length;
    while (i < len) {
        const ch = sql[i];
        const next = sql[i + 1];
        if (ch === '-' && next === '-') {
            while (i < len && sql[i] !== '\n') i++;
            continue;
        }
        if (ch === '/' && next === '*') {
            i += 2;
            while (i < len && !(sql[i] === '*' && sql[i + 1] === '/')) i++;
            i += 2;
            out += ' ';
            continue;
        }
        if (ch === "'") {
            out += ch;
            i++;
            while (i < len) {
                out += sql[i];
                if (sql[i] === "'" && sql[i + 1] === "'") {
                    out += sql[i + 1];
                    i += 2;
                    continue;
                }
                if (sql[i] === "'") {
                    i++;
                    break;
                }
                i++;
            }
            continue;
        }
        out += ch;
        i++;
    }
    return out;
}

/**
 * Returns a list of T-SQLism violation descriptions found in a PostgreSQL SQL string.
 */
export function FindPgSqlViolations(sql, { allowFlywayPlaceholders = false } = {}) {
    const violations = [];
    const noComments = stripCommentsOnly(sql);
    const codeOnly = stripCommentsAndStrings(sql);

    if (/\bN'/.test(noComments)) {
        violations.push("contains T-SQL national string literal `N'...'` (use standard single-quoted `'...'` in PostgreSQL)");
    }

    const rules = [
        { re: /\[[A-Za-z_][A-Za-z0-9_]*\]/, msg: 'contains T-SQL bracket-quoted identifier `[...]` (use double quotes `"..."` in PostgreSQL)' },
        { re: /\bISNULL\s*\(/i, msg: 'contains T-SQL `ISNULL(...)` (use `COALESCE(...)` in PostgreSQL)' },
        { re: /\bDATEDIFF\s*\(/i, msg: 'contains T-SQL `DATEDIFF(...)` (use `EXTRACT(EPOCH FROM ...)` or date subtraction in PostgreSQL)' },
        { re: /\bDATEADD\s*\(/i, msg: 'contains T-SQL `DATEADD(...)` (use interval arithmetic in PostgreSQL)' },
        { re: /\bGETUTCDATE\s*\(/i, msg: 'contains T-SQL `GETUTCDATE()` (use `NOW()` or `(NOW() AT TIME ZONE \'UTC\')` in PostgreSQL)' },
        { re: /\bGETDATE\s*\(/i, msg: 'contains T-SQL `GETDATE()` (use `NOW()` in PostgreSQL)' },
        { re: /\bSYSDATETIME\s*\(/i, msg: 'contains T-SQL `SYSDATETIME()` (use `NOW()` in PostgreSQL)' },
        { re: /\bSYSUTCDATETIME\s*\(/i, msg: 'contains T-SQL `SYSUTCDATETIME()` (use `NOW()` in PostgreSQL)' },
        { re: /\bTRY_CAST\s*\(/i, msg: 'contains T-SQL `TRY_CAST(...)` (use regex-guarded `CASE` cast in PostgreSQL)' },
        { re: /\bTRY_CONVERT\s*\(/i, msg: 'contains T-SQL `TRY_CONVERT(...)` (not supported in PostgreSQL)' },
        { re: /\bCONVERT\s*\(/i, msg: 'contains T-SQL `CONVERT(...)` (use `CAST(... AS ...)` in PostgreSQL)' },
        { re: /\bNVARCHAR\b/i, msg: 'contains T-SQL type `NVARCHAR` (use `VARCHAR` or `TEXT` in PostgreSQL)' },
        { re: /\bNCHAR\b/i, msg: 'contains T-SQL type `NCHAR` (use `CHAR` or `TEXT` in PostgreSQL)' },
        { re: /\bUNIQUEIDENTIFIER\b/i, msg: 'contains T-SQL type `UNIQUEIDENTIFIER` (use `UUID` in PostgreSQL)' },
        { re: /\bSELECT\s+(?:DISTINCT\s+)?TOP\s+(?:\d+|\()/i, msg: 'contains T-SQL `SELECT TOP` (use `LIMIT` in PostgreSQL)' },
        { re: /\bCHARINDEX\s*\(/i, msg: 'contains T-SQL `CHARINDEX(...)` (use `POSITION(... IN ...)` or `STRPOS(...)` in PostgreSQL)' },
        { re: /\bLEN\s*\(/i, msg: 'contains T-SQL `LEN(...)` (use `LENGTH(...)` in PostgreSQL)' },
        { re: /\bIIF\s*\(/i, msg: 'contains T-SQL `IIF(...)` (use `CASE WHEN ... THEN ... ELSE ... END` in PostgreSQL)' },
        { re: /__mj_BizApps[A-Za-z]*/, msg: 'contains mixed-case `__mj_BizApps*` schema name (use lowercase `__mj_bizappstasks` / `__mj_bizappscommon` in PostgreSQL)' },
    ];

    if (!allowFlywayPlaceholders) {
        rules.push({
            re: /\$\{(?:mjSchema|flyway:[A-Za-z0-9_]+)\}/,
            msg: 'contains Flyway placeholder `${...}` (stored queries run at runtime and must use literal `__mj` / `__mj_bizappstasks`)',
        });
    }

    for (const rule of rules) {
        if (rule.re.test(codeOnly)) {
            violations.push(rule.msg);
        }
    }

    return violations;
}

/**
 * Extracts sorted unique Nunjucks parameter names referenced via `{% if Param %}` or `{{ Param | ... }}`.
 */
export function ExtractTemplateParams(sql) {
    const names = new Set();
    for (const m of sql.matchAll(/\{%\s*if\s+([A-Za-z_][A-Za-z0-9_]*)\b/g)) {
        names.add(m[1]);
    }
    for (const m of sql.matchAll(/\{\{\s*([A-Za-z_][A-Za-z0-9_]*)\b/g)) {
        names.add(m[1]);
    }
    return [...names].sort();
}

function hasBalancedParens(sql) {
    const codeOnly = stripCommentsAndStrings(sql);
    let depth = 0;
    for (const ch of codeOnly) {
        if (ch === '(') depth++;
        else if (ch === ')') {
            depth--;
            if (depth < 0) return false;
        }
    }
    return depth === 0;
}

function readMetadataJsonFiles(dir) {
    if (!existsSync(dir)) return [];
    return readdirSync(dir)
        .filter((f) => f.endsWith('.json') && f !== '.mj-sync.json')
        .sort()
        .map((f) => ({ file: join(dir, f), name: f }));
}

/**
 * Audits stored queries and RLS/record-process filters under `repoRoot`.
 */
export function CheckPgQueryParity(repoRoot) {
    const errors = [];
    const stats = {
        baseSqlFiles: 0,
        pgSqlFiles: 0,
        queryRecords: 0,
        filterRecordsChecked: 0,
    };

    const queriesDir = join(repoRoot, 'metadata', 'queries');
    const sqlDir = join(queriesDir, 'SQL');

    // 1. Check SQL file pairing and PostgreSQL hygiene
    if (existsSync(sqlDir)) {
        const sqlFiles = readdirSync(sqlDir).filter((f) => f.endsWith('.sql')).sort();
        const baseStems = new Set();
        const pgStems = new Set();

        for (const f of sqlFiles) {
            if (f.endsWith('.pg.sql')) {
                pgStems.add(f.slice(0, -'.pg.sql'.length));
            } else {
                baseStems.add(f.slice(0, -'.sql'.length));
            }
        }

        stats.baseSqlFiles = baseStems.size;
        stats.pgSqlFiles = pgStems.size;

        for (const stem of baseStems) {
            const baseRel = relative(repoRoot, join(sqlDir, `${stem}.sql`));
            const pgAbs = join(sqlDir, `${stem}.pg.sql`);
            const pgRel = relative(repoRoot, pgAbs);

            if (!pgStems.has(stem)) {
                errors.push({
                    file: baseRel,
                    message: `Missing PostgreSQL stored query counterpart '${pgRel}'.`,
                });
                continue;
            }

            const baseSql = readFileSync(join(sqlDir, `${stem}.sql`), 'utf8');
            const pgSql = readFileSync(pgAbs, 'utf8');

            if (pgSql.trim().length === 0) {
                errors.push({
                    file: pgRel,
                    message: `PostgreSQL stored query '${pgRel}' is empty.`,
                });
                continue;
            }

            for (const violation of FindPgSqlViolations(pgSql)) {
                errors.push({
                    file: pgRel,
                    message: `PostgreSQL stored query '${pgRel}' ${violation}.`,
                });
            }

            if (!hasBalancedParens(pgSql)) {
                errors.push({
                    file: pgRel,
                    message: `PostgreSQL stored query '${pgRel}' has unbalanced parentheses.`,
                });
            }

            const baseParams = ExtractTemplateParams(baseSql);
            const pgParams = ExtractTemplateParams(pgSql);
            if (baseParams.join(',') !== pgParams.join(',')) {
                errors.push({
                    file: pgRel,
                    message: `Template parameter mismatch between '${baseRel}' [${baseParams.join(', ')}] and '${pgRel}' [${pgParams.join(', ')}].`,
                });
            }
        }

        for (const stem of pgStems) {
            if (!baseStems.has(stem)) {
                const pgRel = relative(repoRoot, join(sqlDir, `${stem}.pg.sql`));
                errors.push({
                    file: pgRel,
                    message: `Orphaned PostgreSQL stored query '${pgRel}' has no base '${stem}.sql' file.`,
                });
            }
        }
    }

    // 2. Check metadata/queries/.*.json wiring of relatedEntities["MJ: Query SQLs"]
    const seenIds = new Set();
    for (const { file } of readMetadataJsonFiles(queriesDir)) {
        const relFile = relative(repoRoot, file);
        let records;
        try {
            records = JSON.parse(readFileSync(file, 'utf8'));
        } catch (err) {
            errors.push({ file: relFile, message: `Invalid JSON in '${relFile}': ${err.message}` });
            continue;
        }
        if (!Array.isArray(records)) continue;

        for (const rec of records) {
            stats.queryRecords++;
            const queryName = rec?.fields?.Name ?? '(unnamed query)';
            const sqlRef = rec?.fields?.SQL ?? '';
            if (rec?.primaryKey?.ID) {
                seenIds.add(rec.primaryKey.ID.toUpperCase());
            }

            const fileMatch = /^@file:(.+)\.sql$/i.exec(sqlRef);
            if (!fileMatch || sqlRef.toLowerCase().endsWith('.pg.sql')) {
                continue;
            }

            const expectedPgRef = `@file:${fileMatch[1]}.pg.sql`;
            const expectedPgAbs = join(queriesDir, `${fileMatch[1]}.pg.sql`);
            const querySqls = rec?.relatedEntities?.['MJ: Query SQLs'];

            if (!Array.isArray(querySqls) || querySqls.length === 0) {
                errors.push({
                    file: relFile,
                    message: `Query '${queryName}' is missing relatedEntities["MJ: Query SQLs"] entry for PostgreSQL ('${expectedPgRef}').`,
                });
                continue;
            }

            const pgEntry = querySqls.find((entry) => entry?.fields?.SQLDialectID === PG_DIALECT_LOOKUP);
            if (!pgEntry) {
                errors.push({
                    file: relFile,
                    message: `Query '${queryName}' has relatedEntities["MJ: Query SQLs"] but no entry with SQLDialectID '${PG_DIALECT_LOOKUP}'.`,
                });
                continue;
            }

            if (pgEntry.fields?.QueryID !== '@parent:ID') {
                errors.push({
                    file: relFile,
                    message: `Query '${queryName}' PostgreSQL Query SQL entry must set QueryID to '@parent:ID'.`,
                });
            }

            if (pgEntry.fields?.SQL !== expectedPgRef) {
                errors.push({
                    file: relFile,
                    message: `Query '${queryName}' PostgreSQL Query SQL entry has SQL='${pgEntry.fields?.SQL ?? ''}', expected '${expectedPgRef}'.`,
                });
            }

            if (!existsSync(expectedPgAbs)) {
                errors.push({
                    file: relFile,
                    message: `Query '${queryName}' references missing PostgreSQL SQL file '${relative(repoRoot, expectedPgAbs)}'.`,
                });
            }

            const entryId = pgEntry?.primaryKey?.ID;
            if (!entryId || !UUID_RE.test(entryId)) {
                errors.push({
                    file: relFile,
                    message: `Query '${queryName}' PostgreSQL Query SQL entry must have a valid UUID primaryKey.ID.`,
                });
            } else {
                const upper = entryId.toUpperCase();
                if (seenIds.has(upper)) {
                    errors.push({
                        file: relFile,
                        message: `Query '${queryName}' PostgreSQL Query SQL primaryKey.ID '${entryId}' duplicates another metadata UUID.`,
                    });
                }
                seenIds.add(upper);
            }
        }
    }

    // 3. Check RLS and record-process metadata for unguarded [schema].[object] brackets
    const filterDirs = [
        join(repoRoot, 'metadata', 'row-level-security-filters'),
        join(repoRoot, 'metadata', 'record-processes'),
    ];

    for (const dir of filterDirs) {
        for (const { file } of readMetadataJsonFiles(dir)) {
            const relFile = relative(repoRoot, file);
            let records;
            try {
                records = JSON.parse(readFileSync(file, 'utf8'));
            } catch (err) {
                errors.push({ file: relFile, message: `Invalid JSON in '${relFile}': ${err.message}` });
                continue;
            }
            if (!Array.isArray(records)) continue;

            for (const rec of records) {
                const recName = rec?.fields?.Name ?? rec?.primaryKey?.ID ?? '(unnamed record)';
                const fields = rec?.fields;
                if (!fields || typeof fields !== 'object') continue;

                for (const fieldName of FILTER_SQL_FIELDS) {
                    const sqlText = fields[fieldName];
                    if (typeof sqlText !== 'string' || sqlText.trim().length === 0) continue;
                    stats.filterRecordsChecked++;

                    if (!BRACKETED_SCHEMA_RE.test(sqlText)) continue;

                    const rawVariants = fields.PlatformVariants;
                    if (!rawVariants || typeof rawVariants !== 'string') {
                        errors.push({
                            file: relFile,
                            message: `'${recName}' (${fieldName}) contains T-SQL [schema].[object] brackets without a PostgreSQL PlatformVariants.${fieldName}.postgresql entry.`,
                        });
                        continue;
                    }

                    let parsedVariants;
                    try {
                        parsedVariants = JSON.parse(rawVariants);
                    } catch (err) {
                        errors.push({
                            file: relFile,
                            message: `'${recName}' has invalid JSON in PlatformVariants: ${err.message}`,
                        });
                        continue;
                    }

                    const pgSql = parsedVariants?.[fieldName]?.postgresql;
                    if (typeof pgSql !== 'string' || pgSql.trim().length === 0) {
                        errors.push({
                            file: relFile,
                            message: `'${recName}' (${fieldName}) has PlatformVariants but is missing a non-empty PlatformVariants.${fieldName}.postgresql entry.`,
                        });
                        continue;
                    }

                    for (const violation of FindPgSqlViolations(pgSql)) {
                        errors.push({
                            file: relFile,
                            message: `'${recName}' PlatformVariants.${fieldName}.postgresql ${violation}.`,
                        });
                    }

                    if (!hasBalancedParens(pgSql)) {
                        errors.push({
                            file: relFile,
                            message: `'${recName}' PlatformVariants.${fieldName}.postgresql has unbalanced parentheses.`,
                        });
                    }
                }
            }
        }
    }

    return { ok: errors.length === 0, errors, stats };
}

function makeFixture(populate) {
    const dir = mkdtempSync(join(tmpdir(), 'pg-query-parity-self-'));
    try {
        populate(dir);
    } catch (err) {
        rmSync(dir, { recursive: true, force: true });
        throw err;
    }
    return dir;
}

function writeValidBaseFixture(dir) {
    mkdirSync(join(dir, 'metadata', 'queries', 'SQL'), { recursive: true });
    mkdirSync(join(dir, 'metadata', 'row-level-security-filters'), { recursive: true });
    writeFileSync(
        join(dir, 'metadata', 'queries', 'SQL', 'sample.sql'),
        'SELECT t.[ID] FROM [__mj_BizAppsTasks].[vwTasks] t WHERE 1=1 {% if TaskID %} AND t.[ID] = {{ TaskID | sqlString }} {% endif %};\n',
        'utf8',
    );
    writeFileSync(
        join(dir, 'metadata', 'queries', 'SQL', 'sample.pg.sql'),
        'SELECT t."ID" FROM __mj_bizappstasks."vwTasks" t WHERE 1=1 {% if TaskID %} AND t."ID" = {{ TaskID | sqlString }}::uuid {% endif %};\n',
        'utf8',
    );
    writeFileSync(
        join(dir, 'metadata', 'queries', '.sample.json'),
        JSON.stringify(
            [
                {
                    fields: {
                        Name: 'Sample Query',
                        SQL: '@file:SQL/sample.sql',
                    },
                    relatedEntities: {
                        'MJ: Query SQLs': [
                            {
                                fields: {
                                    QueryID: '@parent:ID',
                                    SQLDialectID: PG_DIALECT_LOOKUP,
                                    SQL: '@file:SQL/sample.pg.sql',
                                },
                                primaryKey: {
                                    ID: '11111111-1111-4111-8111-111111111112',
                                },
                            },
                        ],
                    },
                    primaryKey: {
                        ID: '11111111-1111-4111-8111-111111111111',
                    },
                },
            ],
            null,
            2,
        ),
        'utf8',
    );
    writeFileSync(
        join(dir, 'metadata', 'row-level-security-filters', '.rls.json'),
        JSON.stringify(
            [
                {
                    primaryKey: { ID: '22222222-2222-4222-8222-222222222222' },
                    fields: {
                        Name: 'Sample RLS',
                        FilterText: '([ID] IN (SELECT [t].[ID] FROM [__mj_BizAppsTasks].[Task] [t]))',
                        PlatformVariants: JSON.stringify({
                            FilterText: {
                                postgresql: '("ID" IN (SELECT t."ID" FROM "__mj_bizappstasks"."Task" t))',
                            },
                        }),
                    },
                },
            ],
            null,
            2,
        ),
        'utf8',
    );
}

function runFixtureTest(name, setupFn, expectOk, expectedMessageRe) {
    const dir = makeFixture(setupFn);
    try {
        const res = CheckPgQueryParity(dir);
        if (expectOk && !res.ok) {
            throw new Error(`Self-test '${name}' expected pass, got errors: ${res.errors.map((e) => e.message).join('; ')}`);
        }
        if (!expectOk) {
            if (res.ok) {
                throw new Error(`Self-test '${name}' expected failure, but passed`);
            }
            if (expectedMessageRe && !res.errors.some((e) => expectedMessageRe.test(e.message))) {
                throw new Error(
                    `Self-test '${name}' failed, but no error matched ${expectedMessageRe}: ${res.errors.map((e) => e.message).join('; ')}`,
                );
            }
        }
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
}

function selfTest() {
    // 1. Clean fixture passes
    runFixtureTest('valid-parity', (dir) => {
        writeValidBaseFixture(dir);
    }, true);

    // 2. Missing .pg.sql fails
    runFixtureTest(
        'missing-pg-sql',
        (dir) => {
            writeValidBaseFixture(dir);
            rmSync(join(dir, 'metadata', 'queries', 'SQL', 'sample.pg.sql'));
        },
        false,
        /Missing PostgreSQL stored query counterpart/,
    );

    // 3. Missing MJ: Query SQLs postgresql entry fails
    runFixtureTest(
        'missing-query-sqls-entry',
        (dir) => {
            writeValidBaseFixture(dir);
            const metaPath = join(dir, 'metadata', 'queries', '.sample.json');
            const parsed = JSON.parse(readFileSync(metaPath, 'utf8'));
            delete parsed[0].relatedEntities['MJ: Query SQLs'];
            writeFileSync(metaPath, JSON.stringify(parsed, null, 2), 'utf8');
        },
        false,
        /missing relatedEntities\["MJ: Query SQLs"\]/,
    );

    // 4. Orphaned .pg.sql fails
    runFixtureTest(
        'orphaned-pg-sql',
        (dir) => {
            writeValidBaseFixture(dir);
            writeFileSync(
                join(dir, 'metadata', 'queries', 'SQL', 'orphan.pg.sql'),
                'SELECT 1;\n',
                'utf8',
            );
        },
        false,
        /Orphaned PostgreSQL stored query/,
    );

    // 5. T-SQLisms in .pg.sql fail
    runFixtureTest(
        'tsqlisms-in-pg-sql',
        (dir) => {
            writeValidBaseFixture(dir);
            writeFileSync(
                join(dir, 'metadata', 'queries', 'SQL', 'sample.pg.sql'),
                "SELECT ISNULL(t.[ID], N'x'), DATEDIFF(SECOND, t.[A], t.[B]) FROM [__mj_BizAppsTasks].[vwTasks] t WHERE 1=1 {% if TaskID %} AND t.[ID] = {{ TaskID | sqlString }} {% endif %};\n",
                'utf8',
            );
        },
        false,
        /ISNULL/,
    );

    // 6. Unguarded [schema] brackets in RLS filter without PG PlatformVariants fails
    runFixtureTest(
        'unguarded-rls-filter',
        (dir) => {
            writeValidBaseFixture(dir);
            const rlsPath = join(dir, 'metadata', 'row-level-security-filters', '.rls.json');
            const parsed = JSON.parse(readFileSync(rlsPath, 'utf8'));
            delete parsed[0].fields.PlatformVariants;
            writeFileSync(rlsPath, JSON.stringify(parsed, null, 2), 'utf8');
        },
        false,
        /without a PostgreSQL PlatformVariants\.FilterText\.postgresql entry/,
    );

    // 7. Unguarded [schema] brackets in record-process filter without PG PlatformVariants fails
    runFixtureTest(
        'unguarded-record-process-filter',
        (dir) => {
            writeValidBaseFixture(dir);
            mkdirSync(join(dir, 'metadata', 'record-processes'), { recursive: true });
            writeFileSync(
                join(dir, 'metadata', 'record-processes', '.rp.json'),
                JSON.stringify([
                    {
                        primaryKey: { ID: '33333333-3333-4333-8333-333333333333' },
                        fields: {
                            Name: 'Sample Record Process',
                            WhereClause: 'ID IN (SELECT ID FROM [__mj_BizAppsTasks].[Task])',
                        },
                    },
                ]),
                'utf8',
            );
        },
        false,
        /without a PostgreSQL PlatformVariants\.WhereClause\.postgresql entry/,
    );

    // 8. T-SQLism inside PG PlatformVariants fails
    runFixtureTest(
        'tsqlism-in-rls-pg-variant',
        (dir) => {
            writeValidBaseFixture(dir);
            const rlsPath = join(dir, 'metadata', 'row-level-security-filters', '.rls.json');
            const parsed = JSON.parse(readFileSync(rlsPath, 'utf8'));
            parsed[0].fields.PlatformVariants = JSON.stringify({
                FilterText: {
                    postgresql: '("ID" IN (SELECT t."ID" FROM "__mj_BizAppsTasks"."Task" t WHERE t."CreatedAt" > GETUTCDATE()))',
                },
            });
            writeFileSync(rlsPath, JSON.stringify(parsed, null, 2), 'utf8');
        },
        false,
        /GETUTCDATE/,
    );

    console.log('✓ check-pg-query-parity self-test passed (8 fixtures).');
    return 0;
}

function isDirectlyExecuted() {
    if (!process.argv[1]) return false;
    try {
        return realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url));
    } catch {
        return false;
    }
}

if (isDirectlyExecuted()) {
    const args = process.argv.slice(2);
    if (args[0] === '--self-test') {
        process.exit(selfTest());
    }

    let rootDir = process.cwd();
    const rootIdx = args.indexOf('--root');
    if (rootIdx >= 0 && args[rootIdx + 1]) {
        rootDir = args[rootIdx + 1];
    }

    const result = CheckPgQueryParity(rootDir);
    if (!result.ok) {
        for (const err of result.errors) {
            console.error(`::error file=${err.file}::${err.message}`);
        }
        console.error(`\n✗ PostgreSQL query & filter parity check failed (${result.errors.length} issue(s)).`);
        process.exit(1);
    }

    console.log(
        `✓ PostgreSQL query & filter parity verified (${result.stats.baseSqlFiles} stored quer${result.stats.baseSqlFiles === 1 ? 'y' : 'ies'}, ${result.stats.filterRecordsChecked} SQL filter(s)).`,
    );
}
