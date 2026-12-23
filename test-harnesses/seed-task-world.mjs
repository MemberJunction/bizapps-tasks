/**
 * No-argument Layer 2 world seed wrapper for `mj test estate-certify`.
 *
 * `estate-certify` resolves `mj-app.json`'s `certification.worldSeedScript` as a
 * file path and spawns `process.execPath [thatPath]` with no shell and no args.
 * This wrapper:
 *   1. Defaults `WORLD_MANIFEST_OUT` to `<repoRoot>/world-manifest.tasks.json`
 *      when neither `WORLD_MANIFEST_OUT` nor `TASK_WORLD_MANIFEST_PATH` is set.
 *      It intentionally never writes to `WORLD_MANIFEST_PATH` (the runner may
 *      point that env var at an upstream composed manifest).
 *   2. Defaults `GIT_SHA` to `git rev-parse HEAD` run in `<repoRoot>` and fails
 *      closed if a strict 40-hex SHA cannot be resolved.
 *   3. Runs only the `task-world` bundle via `test-harnesses/integration.mjs`.
 */
import { execFileSync, spawn } from 'node:child_process';
import { existsSync, realpathSync, statSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
export const REPO_ROOT = path.resolve(HERE, '..');
export const DEFAULT_WORLD_MANIFEST_FILENAME = 'world-manifest.tasks.json';
export const GIT_SHA_RE = /^[0-9a-fA-F]{40}$/;

function readNonEmpty(value) {
    if (typeof value !== 'string') return undefined;
    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : undefined;
}

/**
 * Resolves the repository HEAD commit SHA as a strict 40-character hex string.
 * Throws if `git rev-parse HEAD` fails or returns an invalid value.
 */
export function resolveHeadGitSha(repoRoot = REPO_ROOT) {
    let raw;
    try {
        raw = execFileSync('git', ['rev-parse', 'HEAD'], {
            cwd: repoRoot,
            encoding: 'utf8',
            stdio: ['ignore', 'pipe', 'pipe'],
        });
    } catch (err) {
        const detail = err instanceof Error ? err.message : String(err);
        throw new Error(`Failed to resolve GIT_SHA via 'git rev-parse HEAD' in '${repoRoot}': ${detail}`);
    }
    const sha = raw.trim();
    if (!GIT_SHA_RE.test(sha)) {
        throw new Error(`Expected 40-character hexadecimal Git SHA from 'git rev-parse HEAD' in '${repoRoot}', received '${sha}'.`);
    }
    return sha;
}

/**
 * Resolves the child environment passed to `test-harnesses/integration.mjs task-world`.
 * Preserves `WORLD_MANIFEST_PATH` / `MJ_WORLD_MANIFEST_PATH` untouched so we never
 * overwrite an upstream composed manifest that `estate-certify` may point them at.
 */
export function resolveSeedTaskWorldEnv(baseEnv = process.env, options = {}) {
    const repoRoot = options.repoRoot ?? REPO_ROOT;
    const getHeadSha = options.resolveGitSha ?? (() => resolveHeadGitSha(repoRoot));
    const env = { ...baseEnv };

    const explicitOut = readNonEmpty(env.WORLD_MANIFEST_OUT);
    const explicitTaskOut = readNonEmpty(env.TASK_WORLD_MANIFEST_PATH);
    if (!explicitOut && !explicitTaskOut) {
        env.WORLD_MANIFEST_OUT = path.resolve(repoRoot, DEFAULT_WORLD_MANIFEST_FILENAME);
    }

    const explicitSha = readNonEmpty(env.GIT_SHA);
    if (explicitSha) {
        if (!GIT_SHA_RE.test(explicitSha)) {
            throw new Error(`Invalid GIT_SHA '${explicitSha}': expected a 40-character hexadecimal Git SHA.`);
        }
        env.GIT_SHA = explicitSha;
    } else {
        const resolvedSha = readNonEmpty(getHeadSha());
        if (!resolvedSha || !GIT_SHA_RE.test(resolvedSha)) {
            throw new Error(`Failed to resolve a valid 40-character hexadecimal GIT_SHA in '${repoRoot}'.`);
        }
        env.GIT_SHA = resolvedSha;
    }

    return env;
}

/**
 * Resolves the world manifest output path that `integration.mjs task-world`
 * will write to, resolving relative paths against `repoRoot`.
 */
export function resolveWorldManifestOutputPath(env = process.env, repoRoot = REPO_ROOT) {
    const out = readNonEmpty(env.WORLD_MANIFEST_OUT) ?? readNonEmpty(env.TASK_WORLD_MANIFEST_PATH);
    return out ? path.resolve(repoRoot, out) : undefined;
}

function hasNonEmptyFile(filePath) {
    if (!filePath || !existsSync(filePath)) return false;
    try {
        const stat = statSync(filePath);
        return stat.isFile() && stat.size > 0;
    } catch {
        return false;
    }
}

function isEntrypointModule() {
    if (!process.argv[1]) return false;
    try {
        return realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url));
    } catch {
        return false;
    }
}

async function main() {
    const env = resolveSeedTaskWorldEnv(process.env, { repoRoot: REPO_ROOT });
    const manifestOutputPath = resolveWorldManifestOutputPath(env, REPO_ROOT);
    const integrationScript = path.resolve(HERE, 'integration.mjs');

    const child = spawn(process.execPath, [integrationScript, 'task-world'], {
        cwd: REPO_ROOT,
        env,
        stdio: 'inherit',
    });

    const onSignal = (signal) => {
        if (!child.killed) {
            child.kill(signal);
        }
    };
    process.on('SIGINT', onSignal);
    process.on('SIGTERM', onSignal);

    const exitCode = await new Promise((resolveExit, rejectExit) => {
        child.once('error', rejectExit);
        child.once('exit', (code, signal) => {
            if (typeof code === 'number') {
                resolveExit(code);
            } else {
                resolveExit(signal ? 1 : 0);
            }
        });
    });

    process.off('SIGINT', onSignal);
    process.off('SIGTERM', onSignal);
    if (exitCode !== 0) {
        process.exit(exitCode);
    }
    if (!hasNonEmptyFile(manifestOutputPath)) {
        throw new Error(
            `Expected non-empty world manifest at '${manifestOutputPath ?? '<unset>'}' after 'integration.mjs task-world' exited 0, but none was found.`,
        );
    }
    process.exit(0);
}

if (isEntrypointModule()) {
    main().catch((err) => {
        const message = err instanceof Error ? err.message : String(err);
        console.error(`[seed-task-world] ${message}`);
        process.exit(1);
    });
}
