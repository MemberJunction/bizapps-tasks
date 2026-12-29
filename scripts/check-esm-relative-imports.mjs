#!/usr/bin/env node
/**
 * Emitted ESM relative-import guard for MemberJunction/bizapps-tasks.
 *
 * Ensures every relative import/export specifier (`./...` or `../...`) in emitted
 * ESM `.js` / `.mjs` (and `.d.ts` / `.d.mts`) files includes an explicit runtime
 * extension (`.js`, `.mjs`, `.cjs`, or `.json`) and resolves to an existing file
 * on disk. Prevents Node ESM `ERR_MODULE_NOT_FOUND` failures when published
 * `"type": "module"` packages are loaded outside a bundler.
 *
 * Zero external dependencies (strict ESM Node.js).
 *
 * Usage:
 *   node scripts/check-esm-relative-imports.mjs <dir-or-file> [...]
 *   node scripts/check-esm-relative-imports.mjs --json <dir-or-file> [...]
 */

import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, extname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const SKIP_DIRS = new Set(['node_modules', '.git', '.turbo', 'coverage']);
const EXPLICIT_ESM_EXT_RE = /\.(?:m?js|cjs|json)$/;
const REGEX_PRECEDING_KEYWORDS = new Set([
    'return',
    'throw',
    'case',
    'delete',
    'void',
    'typeof',
    'yield',
    'await',
    'in',
    'instanceof',
    'of',
    'new',
    'do',
    'else',
]);
const REGEX_PRECEDING_PUNCT = new Set([
    '(',
    '[',
    '{',
    ',',
    ';',
    ':',
    '?',
    '=',
    '!',
    '&',
    '|',
    '^',
    '~',
    '+',
    '-',
    '*',
    '%',
    '<',
    '>',
    '=>',
]);

function isIdentStart(ch) {
    return (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || ch === '_' || ch === '$';
}

function isIdentPart(ch) {
    return isIdentStart(ch) || (ch >= '0' && ch <= '9');
}

function canStartRegex(prevToken) {
    if (!prevToken) return true;
    if (prevToken.type === 'ident') return REGEX_PRECEDING_KEYWORDS.has(prevToken.value);
    if (prevToken.type === 'punct') return REGEX_PRECEDING_PUNCT.has(prevToken.value);
    return false;
}

/**
 * Lightweight JS/TS lexer that strips comments, strings, template literals, and
 * regex literals so module specifier extraction never false-positives on comments
 * or inline Angular templates/CSS.
 */
function tokenize(source) {
    const tokens = [];
    const templateBraceStack = [];
    let i = 0;
    let line = 1;
    const n = source.length;

    const advance = () => {
        if (source[i] === '\n') line++;
        i++;
    };

    const scanTemplateSegment = () => {
        while (i < n) {
            const ch = source[i];
            if (ch === '\\') {
                advance();
                if (i < n) advance();
                continue;
            }
            if (ch === '`') {
                advance();
                return;
            }
            if (ch === '$' && source[i + 1] === '{') {
                advance();
                advance();
                templateBraceStack.push(0);
                return;
            }
            advance();
        }
    };

    while (i < n) {
        const ch = source[i];

        if (ch === ' ' || ch === '\t' || ch === '\r' || ch === '\n' || ch === '\f' || ch === '\v') {
            advance();
            continue;
        }

        // Single-line comment
        if (ch === '/' && source[i + 1] === '/') {
            while (i < n && source[i] !== '\n') advance();
            continue;
        }

        // Block comment
        if (ch === '/' && source[i + 1] === '*') {
            advance();
            advance();
            while (i < n && !(source[i] === '*' && source[i + 1] === '/')) advance();
            if (i < n) {
                advance();
                advance();
            }
            continue;
        }

        // String literal
        if (ch === "'" || ch === '"') {
            const quote = ch;
            const startLine = line;
            advance();
            let value = '';
            while (i < n && source[i] !== quote) {
                if (source[i] === '\\') {
                    advance();
                    if (i < n) {
                        value += source[i];
                        advance();
                    }
                    continue;
                }
                if (source[i] === '\n') break;
                value += source[i];
                advance();
            }
            if (i < n && source[i] === quote) advance();
            tokens.push({ type: 'string', value, line: startLine });
            continue;
        }

        // Template literal
        if (ch === '`') {
            const startLine = line;
            advance();
            scanTemplateSegment();
            tokens.push({ type: 'template', value: '`', line: startLine });
            continue;
        }

        // Regex literal vs division operator
        if (ch === '/' && canStartRegex(tokens[tokens.length - 1])) {
            const startLine = line;
            advance();
            let inCharClass = false;
            while (i < n) {
                const c = source[i];
                if (c === '\\') {
                    advance();
                    if (i < n) advance();
                    continue;
                }
                if (c === '[') inCharClass = true;
                else if (c === ']') inCharClass = false;
                else if (c === '/' && !inCharClass) {
                    advance();
                    while (i < n && isIdentPart(source[i])) advance();
                    break;
                } else if (c === '\n') {
                    break;
                }
                advance();
            }
            tokens.push({ type: 'regex', value: '/.../', line: startLine });
            continue;
        }

        // Identifier / keyword
        if (isIdentStart(ch)) {
            const start = i;
            const startLine = line;
            while (i < n && isIdentPart(source[i])) advance();
            tokens.push({ type: 'ident', value: source.slice(start, i), line: startLine });
            continue;
        }

        // Number literal
        if (ch >= '0' && ch <= '9') {
            const start = i;
            const startLine = line;
            while (i < n && (isIdentPart(source[i]) || source[i] === '.')) advance();
            tokens.push({ type: 'number', value: source.slice(start, i), line: startLine });
            continue;
        }

        // Track nested braces inside template `${...}` expressions
        if (ch === '{') {
            if (templateBraceStack.length > 0) {
                templateBraceStack[templateBraceStack.length - 1]++;
            }
            tokens.push({ type: 'punct', value: '{', line });
            advance();
            continue;
        }

        if (ch === '}') {
            if (templateBraceStack.length > 0) {
                if (templateBraceStack[templateBraceStack.length - 1] === 0) {
                    templateBraceStack.pop();
                    advance();
                    scanTemplateSegment();
                    continue;
                }
                templateBraceStack[templateBraceStack.length - 1]--;
            }
            tokens.push({ type: 'punct', value: '}', line });
            advance();
            continue;
        }

        // Multi-char punctuation relevant to regex-start disambiguation
        const two = source.slice(i, i + 2);
        if (two === '=>' || two === '++' || two === '--') {
            tokens.push({ type: 'punct', value: two, line });
            advance();
            advance();
            continue;
        }

        tokens.push({ type: 'punct', value: ch, line });
        advance();
    }

    return tokens;
}

function skipBraceBlock(tokens, idx) {
    if (tokens[idx]?.type !== 'punct' || tokens[idx]?.value !== '{') return -1;
    let depth = 0;
    let i = idx;
    while (i < tokens.length) {
        if (tokens[i].type === 'punct' && tokens[i].value === '{') depth++;
        else if (tokens[i].type === 'punct' && tokens[i].value === '}') {
            depth--;
            if (depth === 0) return i + 1;
        }
        i++;
    }
    return -1;
}

/**
 * Extracts all ESM module specifiers from `import` / `export` statements and
 * dynamic `import('...')` expressions in JS/MJS/DTS source text.
 */
export function ExtractModuleSpecifiers(source) {
    const tokens = tokenize(source);
    const specifiers = [];

    for (let i = 0; i < tokens.length; i++) {
        const tok = tokens[i];
        const prev = i > 0 ? tokens[i - 1] : null;
        if (tok.type !== 'ident') continue;

        // Ignore member access (`obj.import(...)`, `obj.export`) and object property keys (`import: ...`)
        if (prev?.type === 'punct' && prev.value === '.') continue;
        if (tokens[i + 1]?.type === 'punct' && tokens[i + 1].value === ':') continue;

        if (tok.value === 'import') {
            const next = tokens[i + 1];
            if (!next) continue;

            // Side-effect import: `import './foo.js'`
            if (next.type === 'string') {
                specifiers.push({ specifier: next.value, line: next.line, kind: 'import' });
                i += 1;
                continue;
            }

            // Dynamic import / TS import type: `import('./foo.js')`
            if (next.type === 'punct' && next.value === '(') {
                if (prev?.type === 'ident' && prev.value === 'function') continue;
                const arg = tokens[i + 2];
                if (arg?.type === 'string') {
                    specifiers.push({ specifier: arg.value, line: arg.line, kind: 'dynamic-import' });
                    i += 2;
                }
                continue;
            }

            // Static import with clause: `import [type] ... from './foo.js'`
            let j = i + 1;
            if (tokens[j]?.type === 'ident' && tokens[j].value === 'type') {
                const afterType = tokens[j + 1];
                if (
                    afterType &&
                    !(afterType.type === 'ident' && afterType.value === 'from') &&
                    !(afterType.type === 'punct' && afterType.value === ',')
                ) {
                    j++;
                }
            }

            if (tokens[j]?.type === 'punct' && tokens[j].value === '*') {
                // `import * as ns from '...'`
                if (tokens[j + 1]?.type === 'ident' && tokens[j + 1].value === 'as' && tokens[j + 2]?.type === 'ident') {
                    j += 3;
                } else {
                    continue;
                }
            } else if (tokens[j]?.type === 'punct' && tokens[j].value === '{') {
                j = skipBraceBlock(tokens, j);
                if (j < 0) continue;
            } else if (tokens[j]?.type === 'ident') {
                // Default import, optionally followed by `, * as ns` or `, { ... }`
                j++;
                if (tokens[j]?.type === 'punct' && tokens[j].value === ',') {
                    j++;
                    if (tokens[j]?.type === 'punct' && tokens[j].value === '*') {
                        if (tokens[j + 1]?.type === 'ident' && tokens[j + 1].value === 'as' && tokens[j + 2]?.type === 'ident') {
                            j += 3;
                        } else {
                            continue;
                        }
                    } else if (tokens[j]?.type === 'punct' && tokens[j].value === '{') {
                        j = skipBraceBlock(tokens, j);
                        if (j < 0) continue;
                    } else {
                        continue;
                    }
                }
            } else {
                continue;
            }

            if (tokens[j]?.type === 'ident' && tokens[j].value === 'from' && tokens[j + 1]?.type === 'string') {
                specifiers.push({ specifier: tokens[j + 1].value, line: tokens[j + 1].line, kind: 'import' });
                i = j + 1;
            }
            continue;
        }

        if (tok.value === 'export') {
            let j = i + 1;
            if (tokens[j]?.type === 'ident' && tokens[j].value === 'type') {
                j++;
            }

            if (tokens[j]?.type === 'punct' && tokens[j].value === '*') {
                j++;
                if (tokens[j]?.type === 'ident' && tokens[j].value === 'as' && tokens[j + 1]?.type === 'ident') {
                    j += 2;
                }
            } else if (tokens[j]?.type === 'punct' && tokens[j].value === '{') {
                j = skipBraceBlock(tokens, j);
                if (j < 0) continue;
            } else {
                continue;
            }

            if (tokens[j]?.type === 'ident' && tokens[j].value === 'from' && tokens[j + 1]?.type === 'string') {
                specifiers.push({ specifier: tokens[j + 1].value, line: tokens[j + 1].line, kind: 'export' });
                i = j + 1;
            }
        }
    }

    return specifiers;
}

function isSupportedFile(filename) {
    return (
        filename.endsWith('.js') ||
        filename.endsWith('.mjs') ||
        filename.endsWith('.d.ts') ||
        filename.endsWith('.d.mts')
    );
}

function collectFiles(targetPath, out = []) {
    const abs = resolve(targetPath);
    if (!existsSync(abs)) return out;
    const st = statSync(abs);
    if (st.isFile()) {
        if (isSupportedFile(abs)) out.push(abs);
        return out;
    }
    const entries = readdirSync(abs, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name));
    for (const entry of entries) {
        if (SKIP_DIRS.has(entry.name)) continue;
        const full = join(abs, entry.name);
        if (entry.isDirectory()) {
            collectFiles(full, out);
        } else if (entry.isFile() && isSupportedFile(entry.name)) {
            out.push(full);
        }
    }
    return out;
}

function targetExistsOnDisk(fromFile, specifier) {
    const isDts = fromFile.endsWith('.d.ts') || fromFile.endsWith('.d.mts');
    const candidate = resolve(dirname(fromFile), specifier);
    if (existsSync(candidate) && statSync(candidate).isFile()) {
        return true;
    }
    if (isDts) {
        const dtsCandidate = candidate
            .replace(/\.js$/, '.d.ts')
            .replace(/\.mjs$/, '.d.mts')
            .replace(/\.cjs$/, '.d.cts');
        if (existsSync(dtsCandidate) && statSync(dtsCandidate).isFile()) {
            return true;
        }
    }
    return false;
}

/**
 * Validates that every relative ESM import/export specifier in the given
 * directories or files includes an explicit runtime extension and resolves
 * to an existing file on disk.
 */
export function CheckEsmRelativeImports(targets, options = {}) {
    const baseDir = resolve(options.baseDir ?? process.cwd());
    const checkTargets = options.checkTargets ?? true;
    const files = [];
    const violations = [];

    for (const target of targets) {
        const absTarget = resolve(baseDir, target);
        if (!existsSync(absTarget)) {
            violations.push({
                file: relative(baseDir, absTarget).split('\\').join('/'),
                line: 1,
                rule: 'esm-target-missing',
                specifier: target,
                message: `Target path does not exist: ${target}`,
            });
            continue;
        }
        collectFiles(absTarget, files);
    }

    for (const absFile of files) {
        const relFile = relative(baseDir, absFile).split('\\').join('/');
        const source = readFileSync(absFile, 'utf8');
        const specifiers = ExtractModuleSpecifiers(source);

        for (const entry of specifiers) {
            const { specifier, line, kind } = entry;
            if (!specifier.startsWith('./') && !specifier.startsWith('../')) continue;

            if (!EXPLICIT_ESM_EXT_RE.test(specifier)) {
                violations.push({
                    file: relFile,
                    line,
                    rule: 'esm-missing-extension',
                    specifier,
                    message: `Extensionless relative ${kind} '${specifier}' will fail under Node ESM; add an explicit '.js' extension.`,
                });
                continue;
            }

            if (checkTargets && !targetExistsOnDisk(absFile, specifier)) {
                violations.push({
                    file: relFile,
                    line,
                    rule: 'esm-unresolved-target',
                    specifier,
                    message: `Relative ${kind} '${specifier}' does not resolve to an existing file on disk.`,
                });
            }
        }
    }

    return {
        ok: violations.length === 0,
        filesScanned: files.length,
        violations,
    };
}

function main() {
    const argv = process.argv.slice(2);
    let json = false;
    let baseDir = process.cwd();
    const targets = [];

    for (let i = 0; i < argv.length; i++) {
        if (argv[i] === '--json') {
            json = true;
        } else if (argv[i] === '--root' && argv[i + 1]) {
            baseDir = resolve(argv[++i]);
        } else {
            targets.push(argv[i]);
        }
    }

    if (targets.length === 0) {
        console.error('Usage: node scripts/check-esm-relative-imports.mjs [--json] [--root <dir>] <dir-or-file> [...]');
        process.exit(2);
    }

    const result = CheckEsmRelativeImports(targets, { baseDir });
    if (json) {
        console.log(JSON.stringify(result, null, 2));
    } else if (!result.ok) {
        console.error(`✗ check-esm-relative-imports failed with ${result.violations.length} violation(s):`);
        for (const v of result.violations) {
            console.error(`  ${v.file}:${v.line}  [${v.rule}] ${v.message}`);
        }
    } else {
        console.log(
            `✓ check-esm-relative-imports passed (${result.filesScanned} emitted file(s) scanned, 0 extensionless relative imports).`,
        );
    }

    if (!result.ok) {
        process.exit(1);
    }
}

const isEntrypoint = process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isEntrypoint) {
    main();
}
