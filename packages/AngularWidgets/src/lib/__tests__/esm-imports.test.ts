import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync } from 'node:fs';
import { dirname, extname, join, relative, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import ts from 'typescript';
import { afterAll, describe, expect, it } from 'vitest';

const HERE = dirname(fileURLToPath(import.meta.url));
const PKG_ROOT = resolve(HERE, '../../..');
const SRC_ROOT = join(PKG_ROOT, 'src');
const DIST_ROOT = join(PKG_ROOT, 'dist');
const EXPLICIT_ESM_EXT_RE = /\.(?:m?js|cjs|json)$/;
// Tracked upstream in https://github.com/MemberJunction/MJ/issues/8392:
// @memberjunction/ng-markdown and @memberjunction/ng-ui-components still emit
// extensionless relative imports in dist/. Remove this stub list and test an
// unstubbed native Node ESM import of dist/public-api.js once MJ#8392 is fixed.
const UPSTREAM_EXTENSIONLESS_MJ_NG_PACKAGES = new Set([
    '@memberjunction/ng-markdown',
    '@memberjunction/ng-ui-components',
]);

interface RelativeSpecifierViolation {
    file: string;
    line: number;
    specifier: string;
    reason: string;
}

let tempOutDir: string | null = null;

function ensureEmittedOutputDir(): string {
    if (existsSync(join(DIST_ROOT, 'public-api.js'))) {
        return DIST_ROOT;
    }
    if (!tempOutDir) {
        const cacheRoot = join(PKG_ROOT, '.cache');
        mkdirSync(cacheRoot, { recursive: true });
        tempOutDir = mkdtempSync(join(cacheRoot, 'esm-check-'));
        const ngcBin = join(PKG_ROOT, 'node_modules', '.bin', 'ngc');
        const res = spawnSync(ngcBin, ['-p', join(PKG_ROOT, 'tsconfig.json'), '--outDir', tempOutDir], {
            cwd: PKG_ROOT,
            encoding: 'utf8',
        });
        if (res.status !== 0) {
            throw new Error(`ngc fallback build failed:\n${res.stdout}\n${res.stderr}`);
        }
    }
    return tempOutDir;
}

afterAll(() => {
    if (tempOutDir) {
        rmSync(tempOutDir, { recursive: true, force: true });
        tempOutDir = null;
    }
});

function walkFiles(dir: string, predicate: (filename: string) => boolean, out: string[] = []): string[] {
    if (!existsSync(dir)) return out;
    const entries = readdirSync(dir, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name));
    for (const entry of entries) {
        const full = join(dir, entry.name);
        if (entry.isDirectory()) {
            walkFiles(full, predicate, out);
        } else if (entry.isFile() && predicate(entry.name)) {
            out.push(full);
        }
    }
    return out;
}

function collectRelativeSpecifiersAst(absFile: string): Array<{ specifier: string; line: number }> {
    const sourceText = readFileSync(absFile, 'utf8');
    const scriptKind = extname(absFile) === '.js' || extname(absFile) === '.mjs' ? ts.ScriptKind.JS : ts.ScriptKind.TS;
    const sf = ts.createSourceFile(absFile, sourceText, ts.ScriptTarget.Latest, true, scriptKind);
    const found: Array<{ specifier: string; line: number }> = [];

    const record = (specNode: ts.Expression | undefined): void => {
        if (!specNode || !ts.isStringLiteralLike(specNode)) return;
        const text = specNode.text;
        if (!text.startsWith('./') && !text.startsWith('../')) return;
        const line = sf.getLineAndCharacterOfPosition(specNode.getStart(sf)).line + 1;
        found.push({ specifier: text, line });
    };

    const visit = (node: ts.Node): void => {
        if (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) {
            record(node.moduleSpecifier);
        } else if (
            ts.isCallExpression(node) &&
            node.expression.kind === ts.SyntaxKind.ImportKeyword &&
            node.arguments.length >= 1
        ) {
            record(node.arguments[0]);
        } else if (
            ts.isImportTypeNode(node) &&
            ts.isLiteralTypeNode(node.argument) &&
            ts.isStringLiteral(node.argument.literal)
        ) {
            record(node.argument.literal);
        }
        ts.forEachChild(node, visit);
    };

    visit(sf);
    return found;
}

function collectNamedImportsByPackage(jsFiles: string[], targetPackages: ReadonlySet<string>): Record<string, string[]> {
    const byPkg = new Map<string, Set<string>>();
    for (const pkg of targetPackages) {
        byPkg.set(pkg, new Set<string>());
    }

    for (const absFile of jsFiles) {
        const sf = ts.createSourceFile(absFile, readFileSync(absFile, 'utf8'), ts.ScriptTarget.Latest, true, ts.ScriptKind.JS);
        for (const stmt of sf.statements) {
            if (!ts.isImportDeclaration(stmt) || !ts.isStringLiteral(stmt.moduleSpecifier)) continue;
            const pkg = stmt.moduleSpecifier.text;
            const names = byPkg.get(pkg);
            if (!names) continue;
            const bindings = stmt.importClause?.namedBindings;
            if (bindings && ts.isNamedImports(bindings)) {
                for (const spec of bindings.elements) {
                    names.add((spec.propertyName ?? spec.name).text);
                }
            }
        }
    }

    const result: Record<string, string[]> = {};
    for (const [pkg, names] of byPkg.entries()) {
        result[pkg] = [...names].sort();
    }
    return result;
}

describe('tasks-ng-widgets Node ESM relative-import compliance (#230)', () => {
    it('uses explicit .js extensions on every relative import/export in src/**/*.ts and resolves every target', () => {
        const tsFiles = walkFiles(SRC_ROOT, (name) => name.endsWith('.ts') && !name.endsWith('.d.ts'));
        expect(tsFiles.length).toBeGreaterThan(0);

        const violations: RelativeSpecifierViolation[] = [];
        for (const absFile of tsFiles) {
            const relFile = relative(PKG_ROOT, absFile).split('\\').join('/');
            for (const { specifier, line } of collectRelativeSpecifiersAst(absFile)) {
                if (!EXPLICIT_ESM_EXT_RE.test(specifier)) {
                    violations.push({ file: relFile, line, specifier, reason: 'missing explicit .js extension' });
                    continue;
                }
                const targetTs = resolve(dirname(absFile), specifier.replace(/\.js$/, '.ts'));
                const targetExact = resolve(dirname(absFile), specifier);
                if (!existsSync(targetTs) && !existsSync(targetExact)) {
                    violations.push({ file: relFile, line, specifier, reason: 'target source file does not exist' });
                }
            }
        }

        expect(violations).toEqual([]);
    });

    it('emits zero extensionless relative imports/exports in dist/**/*.js and dist/**/*.d.ts', () => {
        const outRoot = ensureEmittedOutputDir();
        const distFiles = walkFiles(
            outRoot,
            (name) => name.endsWith('.js') || name.endsWith('.mjs') || name.endsWith('.d.ts'),
        );
        expect(distFiles.length).toBeGreaterThan(0);

        const violations: RelativeSpecifierViolation[] = [];
        for (const absFile of distFiles) {
            const relFile = relative(outRoot, absFile).split('\\').join('/');
            const isDts = absFile.endsWith('.d.ts');
            for (const { specifier, line } of collectRelativeSpecifiersAst(absFile)) {
                if (!EXPLICIT_ESM_EXT_RE.test(specifier)) {
                    violations.push({ file: relFile, line, specifier, reason: 'missing explicit .js extension' });
                    continue;
                }
                const targetJs = resolve(dirname(absFile), specifier);
                const targetDts = resolve(dirname(absFile), specifier.replace(/\.js$/, '.d.ts'));
                const exists =
                    (existsSync(targetJs) && statSync(targetJs).isFile()) ||
                    (isDts && existsSync(targetDts) && statSync(targetDts).isFile());
                if (!exists) {
                    violations.push({ file: relFile, line, specifier, reason: 'emitted target file does not exist' });
                }
            }
        }

        expect(violations).toEqual([]);
    });

    it('loads emitted component modules with relative imports in bare Node ESM without loader hooks', () => {
        const outRoot = ensureEmittedOutputDir();
        const cardEntry = join(outRoot, 'lib', 'meeting-card.component.js');
        expect(existsSync(cardEntry)).toBe(true);

        const probeScript = `
import '@angular/compiler';
const mod = await import(process.env.TASKS_WIDGETS_MODULE_URL);
if (typeof mod.MeetingCardComponent !== 'function') {
    throw new Error('Expected MeetingCardComponent export');
}
console.log(JSON.stringify({ ok: true }));
`;

        const res = spawnSync(process.execPath, ['--input-type=module', '-e', probeScript], {
            cwd: PKG_ROOT,
            encoding: 'utf8',
            env: {
                ...process.env,
                TASKS_WIDGETS_MODULE_URL: pathToFileURL(cardEntry).href,
            },
        });

        expect(res.status, `Bare Node ESM import failed:\nSTDOUT:\n${res.stdout}\nSTDERR:\n${res.stderr}`).toBe(0);
        const parsed = JSON.parse(res.stdout.trim()) as { ok: boolean };
        expect(parsed.ok).toBe(true);
    });

    it('resolves tasks-ng-widgets own relative import graph in dist/public-api.js under Node ESM (upstream MJ Angular packages stubbed; see MJ#8392)', () => {
        const outRoot = ensureEmittedOutputDir();
        const distEntry = join(outRoot, 'public-api.js');
        expect(existsSync(distEntry)).toBe(true);

        const jsFiles = walkFiles(outRoot, (name) => name.endsWith('.js'));
        const stubExportsByPkg = collectNamedImportsByPackage(jsFiles, UPSTREAM_EXTENSIONLESS_MJ_NG_PACKAGES);
        const stubsMap: Record<string, string> = {};
        for (const [pkg, names] of Object.entries(stubExportsByPkg)) {
            stubsMap[pkg] = names.map((name) => `export class ${name} {}`).join('\n');
        }

        // Stub ONLY the two upstream MJ Angular packages tracked in MemberJunction/MJ#8392
        // that still publish extensionless relative imports; every relative import (`./` / `../`)
        // inside tasks-ng-widgets goes untouched through Node's real native ESM resolver.
        const hookSource = `
const STUBS = ${JSON.stringify(stubsMap)};
const PKG_PARENT_URL = ${JSON.stringify(pathToFileURL(join(PKG_ROOT, 'package.json')).href)};

export async function resolve(specifier, context, nextResolve) {
    if (Object.prototype.hasOwnProperty.call(STUBS, specifier)) {
        return { url: 'stub:' + specifier, shortCircuit: true };
    }
    if (!specifier.startsWith('./') && !specifier.startsWith('../') && !specifier.startsWith('file:') && !specifier.startsWith('node:')) {
        try {
            return await nextResolve(specifier, context);
        } catch {
            return await nextResolve(specifier, { ...context, parentURL: PKG_PARENT_URL });
        }
    }
    return nextResolve(specifier, context);
}

export async function load(url, context, nextLoad) {
    if (url.startsWith('stub:')) {
        const key = url.slice('stub:'.length);
        return { format: 'module', source: STUBS[key], shortCircuit: true };
    }
    return nextLoad(url, context);
}
`;

        const probeScript = `
import '@angular/compiler';
import module from 'node:module';

module.register('data:text/javascript,' + encodeURIComponent(process.env.TASKS_WIDGETS_HOOK_SRC));

const ns = await import(process.env.TASKS_WIDGETS_ENTRY_URL);
const exportedNames = Object.keys(ns).sort();
if (typeof ns.LoadTasksMeetingWidgets !== 'function' || typeof ns.LoadTasksWidgets !== 'function') {
    throw new Error('Expected LoadTasksMeetingWidgets and LoadTasksWidgets exports from dist/public-api.js');
}
console.log(JSON.stringify({ ok: true, exportCount: exportedNames.length }));
`;

        const res = spawnSync(process.execPath, ['--input-type=module', '-e', probeScript], {
            cwd: PKG_ROOT,
            encoding: 'utf8',
            env: {
                ...process.env,
                TASKS_WIDGETS_ENTRY_URL: pathToFileURL(distEntry).href,
                TASKS_WIDGETS_HOOK_SRC: hookSource,
            },
        });

        expect(res.status, `Stubbed Node ESM import of dist/public-api.js failed:\nSTDOUT:\n${res.stdout}\nSTDERR:\n${res.stderr}`).toBe(0);
        const parsed = JSON.parse(res.stdout.trim()) as { ok: boolean; exportCount: number };
        expect(parsed.ok).toBe(true);
        expect(parsed.exportCount).toBeGreaterThan(20);
    });
});
