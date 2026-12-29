#!/usr/bin/env node
/**
 * Append-only Test ID guard for MemberJunction/bizapps-tasks.
 *
 * Scans:
 *   - metadata-optional/integration-test/tests/*.json
 *   - metadata-optional/regression-test/tests/*.json
 *   - metadata-tests/tests/.*.json and *.json (legacy TSK-NN IDs preserved append-only)
 *
 * Enforces:
 *   - Universal test ID format `^(?:IT|REG|EVAL)-[A-Z0-9]+-\d{4,}$` under `metadata-optional/`.
 *   - Legacy `TSK-NN` preservation under `metadata-tests/` (still append-only & unique).
 *   - Valid RFC-4122 non-nil `primaryKey.ID`.
 *   - No `DUPLICATE_TEST_ID` and no `DUPLICATE_PRIMARY_KEY`.
 *   - No `mj-sync deleteRecord` (`record.deleteRecord === true` or `record.sync?.deleteRecord === true`).
 *   - Valid `CK_Test_Status`: `Pending | Active | Disabled`.
 *   - `Status: "Disabled"` requires non-empty `Configuration.deprecatedReason`.
 *   - With `--base <ref>`: uses NUL-delimited `git ls-tree -r -z` (non-ASCII safe) and rejects
 *     `TEST_ID_DELETED`, `TEST_ID_RENAMED`, and `TEST_ID_REUSED` (`primaryKey.ID` reassigned).
 *
 * Usage:
 *   node ./.github/scripts/check-test-ids.mjs
 *   node ./.github/scripts/check-test-ids.mjs --base origin/next
 *   node ./.github/scripts/check-test-ids.mjs --root /path/to/repo --base HEAD~1 --json
 */
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { basename, dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const DEFAULT_REPO_ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..', '..');

export const UNIVERSAL_TEST_ID_RE = /^(?:IT|REG|EVAL)-[A-Z0-9]+-\d{4,}$/;
export const LEGACY_TASKS_TEST_ID_RE = /^TSK-\d{2,}$/;
export const RFC4122_UUID_RE =
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
export const NIL_UUID = '00000000-0000-0000-0000-000000000000';
export const VALID_TEST_STATUSES = new Set(['Pending', 'Active', 'Disabled']);

const SCAN_ROOTS = [
    'metadata-optional/integration-test/tests',
    'metadata-optional/regression-test/tests',
    'metadata-tests/tests',
];

function isTrackedTestJsonPath(relPath) {
    const normalized = relPath.split('\\').join('/');
    if (!normalized.endsWith('.json')) return false;
    const base = basename(normalized);
    if (base === '.mj-sync.json') return false;
    return SCAN_ROOTS.some((root) => normalized.startsWith(`${root}/`));
}

function isLegacyPath(relPath) {
    return relPath.split('\\').join('/').startsWith('metadata-tests/tests/');
}

function extractTestId(name, filePath) {
    if (typeof name === 'string' && name.trim().length > 0) {
        const prefix = name.trim().split(/\s+-\s+|\s+/)[0];
        if (prefix) return prefix;
    }
    const base = basename(filePath, '.json').replace(/^\./, '');
    return base;
}

function walkJsonFiles(absDir, repoRoot, out = []) {
    if (!existsSync(absDir)) return out;
    const entries = readdirSync(absDir, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name));
    for (const entry of entries) {
        const full = join(absDir, entry.name);
        if (entry.isDirectory()) {
            walkJsonFiles(full, repoRoot, out);
        } else if (entry.isFile() && entry.name.endsWith('.json') && entry.name !== '.mj-sync.json') {
            out.push(relative(repoRoot, full).split('\\').join('/'));
        }
    }
    return out;
}

function normalizeRecords(parsed) {
    if (Array.isArray(parsed)) return parsed;
    if (parsed && typeof parsed === 'object') return [parsed];
    return [];
}

function parseTestEntriesFromText(rawText, relPath) {
    const parsed = JSON.parse(rawText);
    const records = normalizeRecords(parsed);
    return records.map((rec, index) => ({
        relPath,
        index,
        record: rec,
    }));
}

function checkDeleteRecordRecursive(node, relPath, location, violations) {
    if (!node || typeof node !== 'object' || Array.isArray(node)) return;

    const hasRootDelete = Object.prototype.hasOwnProperty.call(node, 'deleteRecord');
    const hasSyncDelete =
        node.sync &&
        typeof node.sync === 'object' &&
        !Array.isArray(node.sync) &&
        Object.prototype.hasOwnProperty.call(node.sync, 'deleteRecord');

    if (hasRootDelete || hasSyncDelete) {
        const directive = hasRootDelete ? node.deleteRecord : node.sync.deleteRecord;
        const detail =
            directive && typeof directive === 'object' && directive.delete === true
                ? 'deleteRecord: { delete: true }'
                : 'deleteRecord';
        violations.push({
            code: 'DELETE_RECORD_FORBIDDEN',
            file: relPath,
            message: `mj-sync ${detail} is forbidden in append-only test metadata (${location}). Set Status: "Disabled" with Configuration.deprecatedReason instead.`,
        });
    }

    if (node.relatedEntities && typeof node.relatedEntities === 'object' && !Array.isArray(node.relatedEntities)) {
        for (const [entityName, children] of Object.entries(node.relatedEntities)) {
            if (!Array.isArray(children)) continue;
            for (let i = 0; i < children.length; i += 1) {
                checkDeleteRecordRecursive(
                    children[i],
                    relPath,
                    `${location} -> relatedEntities["${entityName}"][${i}]`,
                    violations,
                );
            }
        }
    }
}

function validateRecordShape(entry, isBase, violations) {
    const { relPath, record } = entry;
    if (!record || typeof record !== 'object') {
        violations.push({
            code: 'INVALID_RECORD',
            file: relPath,
            message: `Test metadata entry in ${relPath} must be a JSON object.`,
        });
        return null;
    }

    if (!isBase) {
        checkDeleteRecordRecursive(record, relPath, relPath, violations);
    }

    const fields = record.fields && typeof record.fields === 'object' ? record.fields : {};
    const testId = extractTestId(fields.Name, relPath);
    const legacy = isLegacyPath(relPath);

    if (!isBase) {
        const validId = legacy
            ? LEGACY_TASKS_TEST_ID_RE.test(testId) || UNIVERSAL_TEST_ID_RE.test(testId)
            : UNIVERSAL_TEST_ID_RE.test(testId);
        if (!validId) {
            violations.push({
                code: 'INVALID_TEST_ID_FORMAT',
                file: relPath,
                testId,
                message: legacy
                    ? `Test ID '${testId}' in ${relPath} must match TSK-NN or ^(?:IT|REG|EVAL)-[A-Z0-9]+-\\d{4,}$.`
                    : `Test ID '${testId}' in ${relPath} must match ^(?:IT|REG|EVAL)-[A-Z0-9]+-\\d{4,}$.`,
            });
        }
    }

    const rawPk = record.primaryKey && typeof record.primaryKey === 'object' ? record.primaryKey.ID : undefined;
    let primaryKeyId = null;
    if (typeof rawPk !== 'string' || rawPk.trim().length === 0) {
        if (!isBase) {
            violations.push({
                code: 'MISSING_PRIMARY_KEY',
                file: relPath,
                testId,
                message: `Test '${testId}' in ${relPath} must declare a hardcoded RFC-4122 primaryKey.ID.`,
            });
        }
    } else {
        const upper = rawPk.trim().toUpperCase();
        if (!isBase && (upper === NIL_UUID || !RFC4122_UUID_RE.test(upper))) {
            violations.push({
                code: 'INVALID_PRIMARY_KEY',
                file: relPath,
                testId,
                primaryKeyId: rawPk,
                message: `Test '${testId}' in ${relPath} has invalid or nil primaryKey.ID '${rawPk}'.`,
            });
        }
        primaryKeyId = upper;
    }

    const status = fields.Status;
    if (!isBase) {
        if (typeof status !== 'string' || !VALID_TEST_STATUSES.has(status)) {
            violations.push({
                code: 'INVALID_STATUS',
                file: relPath,
                testId,
                message: `Test '${testId}' in ${relPath} has invalid Status '${String(status)}'; expected Pending | Active | Disabled (CK_Test_Status).`,
            });
        } else if (status === 'Disabled') {
            const config = fields.Configuration && typeof fields.Configuration === 'object' ? fields.Configuration : {};
            const reason = typeof config.deprecatedReason === 'string' ? config.deprecatedReason.trim() : '';
            if (!reason) {
                violations.push({
                    code: 'MISSING_DEPRECATED_REASON',
                    file: relPath,
                    testId,
                    message: `Disabled test '${testId}' in ${relPath} must provide a non-empty Configuration.deprecatedReason.`,
                });
            }
        }
    }

    return {
        testId,
        primaryKeyId,
        relPath,
        status: typeof status === 'string' ? status : undefined,
        name: typeof fields.Name === 'string' ? fields.Name : '',
    };
}

function collectCurrentTests(repoRoot) {
    const files = [];
    for (const scanRoot of SCAN_ROOTS) {
        walkJsonFiles(join(repoRoot, scanRoot), repoRoot, files);
    }
    const violations = [];
    const tests = [];
    for (const relPath of files) {
        const raw = readFileSync(join(repoRoot, relPath), 'utf8');
        let entries;
        try {
            entries = parseTestEntriesFromText(raw, relPath);
        } catch (err) {
            violations.push({
                code: 'INVALID_JSON',
                file: relPath,
                message: `Failed to parse JSON in ${relPath}: ${err instanceof Error ? err.message : String(err)}`,
            });
            continue;
        }
        for (const entry of entries) {
            const info = validateRecordShape(entry, false, violations);
            if (info) tests.push(info);
        }
    }

    const byId = new Map();
    const byPk = new Map();
    for (const info of tests) {
        const prevId = byId.get(info.testId);
        if (prevId) {
            violations.push({
                code: 'DUPLICATE_TEST_ID',
                file: info.relPath,
                testId: info.testId,
                message: `Duplicate test ID '${info.testId}' found in ${prevId.relPath} and ${info.relPath}.`,
            });
        } else {
            byId.set(info.testId, info);
        }

        if (info.primaryKeyId) {
            const prevPk = byPk.get(info.primaryKeyId);
            if (prevPk) {
                violations.push({
                    code: 'DUPLICATE_PRIMARY_KEY',
                    file: info.relPath,
                    testId: info.testId,
                    primaryKeyId: info.primaryKeyId,
                    message: `Duplicate primaryKey.ID '${info.primaryKeyId}' shared by ${prevPk.testId} (${prevPk.relPath}) and ${info.testId} (${info.relPath}).`,
                });
            } else {
                byPk.set(info.primaryKeyId, info);
            }
        }
    }

    return { tests, byId, byPk, violations };
}

function collectBaseTests(repoRoot, baseRef) {
    const out = execFileSync(
        'git',
        ['ls-tree', '-r', '-z', '--name-only', baseRef, '--', 'metadata-optional', 'metadata-tests'],
        { cwd: repoRoot, encoding: 'buffer' },
    );
    const paths = out
        .toString('utf8')
        .split('\0')
        .filter((p) => p.length > 0 && isTrackedTestJsonPath(p));

    const tests = [];
    const byId = new Map();
    const byPk = new Map();
    const dummyViolations = [];

    for (const relPath of paths) {
        const raw = execFileSync('git', ['show', `${baseRef}:${relPath}`], {
            cwd: repoRoot,
            encoding: 'utf8',
        });
        let entries;
        try {
            entries = parseTestEntriesFromText(raw, relPath);
        } catch {
            continue;
        }
        for (const entry of entries) {
            const info = validateRecordShape(entry, true, dummyViolations);
            if (!info) continue;
            tests.push(info);
            byId.set(info.testId, info);
            if (info.primaryKeyId) {
                byPk.set(info.primaryKeyId, info);
            }
        }
    }
    return { tests, byId, byPk };
}

export function CheckTestIds(options = {}) {
    const repoRoot = resolve(options.repoRoot ?? DEFAULT_REPO_ROOT);
    const baseRef = typeof options.baseRef === 'string' && options.baseRef.trim().length > 0
        ? options.baseRef.trim()
        : null;

    const current = collectCurrentTests(repoRoot);
    const violations = [...current.violations];
    let baseCount = 0;

    if (baseRef) {
        const base = collectBaseTests(repoRoot, baseRef);
        baseCount = base.tests.length;

        for (const [baseTestId, baseInfo] of base.byId.entries()) {
            const curById = current.byId.get(baseTestId);
            if (!curById) {
                const curByPk = baseInfo.primaryKeyId ? current.byPk.get(baseInfo.primaryKeyId) : undefined;
                if (curByPk && curByPk.testId !== baseTestId) {
                    violations.push({
                        code: 'TEST_ID_RENAMED',
                        file: curByPk.relPath,
                        testId: baseTestId,
                        primaryKeyId: baseInfo.primaryKeyId,
                        message: `Test '${baseTestId}' (${baseInfo.relPath}) was renamed to '${curByPk.testId}' (${curByPk.relPath}) keeping primaryKey.ID ${baseInfo.primaryKeyId}. Test IDs are append-only.`,
                    });
                    violations.push({
                        code: 'TEST_ID_REUSED',
                        file: curByPk.relPath,
                        testId: curByPk.testId,
                        primaryKeyId: baseInfo.primaryKeyId,
                        message: `primaryKey.ID '${baseInfo.primaryKeyId}' from '${baseTestId}' was reused by '${curByPk.testId}'.`,
                    });
                } else {
                    violations.push({
                        code: 'TEST_ID_DELETED',
                        file: baseInfo.relPath,
                        testId: baseTestId,
                        primaryKeyId: baseInfo.primaryKeyId,
                        message: `Test '${baseTestId}' (${baseInfo.relPath}) from '${baseRef}' was deleted. Retire it with Status: "Disabled" and Configuration.deprecatedReason instead.`,
                    });
                }
            } else if (
                baseInfo.primaryKeyId &&
                curById.primaryKeyId &&
                curById.primaryKeyId !== baseInfo.primaryKeyId
            ) {
                violations.push({
                    code: 'PRIMARY_KEY_CHANGED',
                    file: curById.relPath,
                    testId: baseTestId,
                    primaryKeyId: curById.primaryKeyId,
                    message: `Test '${baseTestId}' changed primaryKey.ID from ${baseInfo.primaryKeyId} to ${curById.primaryKeyId}.`,
                });
            }
        }

        for (const [curPk, curInfo] of current.byPk.entries()) {
            const baseByPk = base.byPk.get(curPk);
            if (baseByPk && baseByPk.testId !== curInfo.testId && current.byId.has(baseByPk.testId)) {
                violations.push({
                    code: 'TEST_ID_REUSED',
                    file: curInfo.relPath,
                    testId: curInfo.testId,
                    primaryKeyId: curPk,
                    message: `primaryKey.ID '${curPk}' from baseline test '${baseByPk.testId}' was reused by '${curInfo.testId}'.`,
                });
            }
        }
    }

    return {
        ok: violations.length === 0,
        baseRef,
        baseCount,
        scannedCount: current.tests.length,
        violations,
    };
}

function parseCliArgs(argv) {
    let repoRoot = DEFAULT_REPO_ROOT;
    let baseRef = null;
    let json = false;
    for (let i = 0; i < argv.length; i += 1) {
        const arg = argv[i];
        if (arg === '--root' && argv[i + 1]) {
            repoRoot = resolve(argv[++i]);
        } else if (arg === '--base' && argv[i + 1]) {
            baseRef = argv[++i];
        } else if (arg === '--json') {
            json = true;
        }
    }
    return { repoRoot, baseRef, json };
}

function main() {
    const opts = parseCliArgs(process.argv.slice(2));
    const result = CheckTestIds(opts);
    if (opts.json) {
        console.log(JSON.stringify(result, null, 2));
    } else if (!result.ok) {
        console.error(`✗ check:test-ids failed with ${result.violations.length} violation(s):`);
        for (const v of result.violations) {
            console.error(`  [${v.code}] ${v.file}: ${v.message}`);
        }
    } else {
        const baseNote = result.baseRef ? ` against base '${result.baseRef}' (${result.baseCount} baseline tests)` : '';
        console.log(`✓ check:test-ids passed (${result.scannedCount} tests scanned${baseNote}).`);
    }
    if (!result.ok) {
        process.exit(1);
    }
}

const isEntrypoint = process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntrypoint) {
    main();
}
