import { existsSync, readFileSync, statSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Assert, IntegrationCheckRegistry, type IntegrationCheckContext, type NamedCheck } from '@memberjunction/testing-integration/registry';
import {
    ACME_ORG_NAME,
    APEX_ORG_NAME,
    LoadWorld,
} from '../world/load-world.js';
import {
    AssertValidGitSha,
    BuildTasksWorldManifestFromWorldState,
    NIL_UUID,
    WriteWorldManifestFile,
    type BuildTasksWorldManifestOptions,
} from '../world/export-world-manifest.js';
import { World, type WorldState } from '../world/world.js';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = resolve(HERE, '../../../..');

/**
 * Reads the current app version dynamically from `mj-app.json` (falling back to `package.json`).
 */
export function ReadTasksAppVersion(repoRoot: string = REPO_ROOT): string {
    for (const candidate of ['mj-app.json', 'package.json']) {
        const candidatePath = resolve(repoRoot, candidate);
        if (!existsSync(candidatePath)) continue;
        try {
            const parsed = JSON.parse(readFileSync(candidatePath, 'utf8')) as { version?: unknown };
            if (typeof parsed.version === 'string' && parsed.version.trim().length > 0) {
                return parsed.version.trim();
            }
        } catch {
            // Try next candidate
        }
    }
    throw new Error(`Unable to determine tasks app version from mj-app.json or package.json under '${repoRoot}'`);
}

export interface ResolvedManifestEmissionRequest {
    outputPath: string;
    options: BuildTasksWorldManifestOptions;
}

function readNonEmptyString(value: unknown): string | undefined {
    if (typeof value !== 'string') return undefined;
    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : undefined;
}

function readConfigString(config: Record<string, unknown> | undefined, key: string): string | undefined {
    return config ? readNonEmptyString(config[key]) : undefined;
}

function readConfigBoolean(config: Record<string, unknown> | undefined, key: string): boolean | undefined {
    if (!config) return undefined;
    const value = config[key];
    return typeof value === 'boolean' ? value : undefined;
}

/**
 * Resolves world manifest emission options from check selector `config` (`ctx.Config`),
 * with `process.env` taking precedence as runtime override.
 *
 * Defaults:
 *   - `Version`: read dynamically from `mj-app.json` (fallback `package.json`).
 *   - `HasNewCommitsSincePriorEdge`: `true` (matching `bizapps-common#574`).
 *   - `GitSha`: warns loudly when neither `GIT_SHA` nor `config.gitSha` is provided.
 */
export function ResolveTaskWorldManifestRequest(
    config: Record<string, unknown> | undefined,
    env: Readonly<Record<string, string | undefined>> = process.env,
    warn: (message: string) => void = (msg) => console.warn(msg),
): ResolvedManifestEmissionRequest | null {
    const outputPath =
        readNonEmptyString(env['WORLD_MANIFEST_OUT']) ??
        readNonEmptyString(env['TASK_WORLD_MANIFEST_PATH']) ??
        readConfigString(config, 'worldManifestOut') ??
        readConfigString(config, 'worldManifestOutput');
    if (!outputPath) {
        return null;
    }

    const envCoreManifestPath = readNonEmptyString(env['WORLD_MANIFEST_CORE_PATH']);
    const coreManifestPath =
        envCoreManifestPath ??
        readConfigString(config, 'worldManifestCorePath');
    const envCommonManifestPath = readNonEmptyString(env['WORLD_MANIFEST_COMMON_PATH']);
    const commonManifestPath =
        envCommonManifestPath ??
        readConfigString(config, 'worldManifestCommonPath') ??
        readConfigString(config, 'worldManifestInput');
    const version =
        readNonEmptyString(env['TASKS_APP_VERSION']) ??
        readConfigString(config, 'version') ??
        ReadTasksAppVersion();
    const explicitGitSha =
        readNonEmptyString(env['GIT_SHA']) ??
        readConfigString(config, 'gitSha');
    let gitSha: string;
    if (explicitGitSha) {
        gitSha = AssertValidGitSha(explicitGitSha, 'GIT_SHA / config.gitSha');
    } else {
        gitSha = '0000000000000000000000000000000000000000';
        warn(
            `[task-world] WARNING: GIT_SHA is not set (and config.gitSha is missing); falling back to placeholder SHA ${gitSha} in world-manifest.tasks.json. Set GIT_SHA in CI for accurate provenance (nil UUID ${NIL_UUID} is never used for entity IDs).`,
        );
    }
    const envHasNew = readNonEmptyString(env['HAS_NEW_COMMITS_SINCE_PRIOR_EDGE']);
    const hasNewCommitsSincePriorEdge =
        envHasNew !== undefined
            ? envHasNew !== 'false' && envHasNew !== '0'
            : readConfigBoolean(config, 'hasNewCommitsSincePriorEdge') ?? true;
    const generatedAt =
        readNonEmptyString(env['WORLD_MANIFEST_GENERATED_AT']) ??
        readConfigString(config, 'generatedAt');

    return {
        outputPath,
        options: {
            Version: version,
            GitSha: gitSha,
            HasNewCommitsSincePriorEdge: hasNewCommitsSincePriorEdge,
            ...(generatedAt ? { GeneratedAt: generatedAt } : {}),
            ...(coreManifestPath ? { CoreManifestPath: coreManifestPath, CoreManifestRequired: Boolean(envCoreManifestPath) } : {}),
            ...(commonManifestPath ? { CommonManifestPath: commonManifestPath, CommonManifestRequired: Boolean(envCommonManifestPath) } : {}),
            Warn: warn,
        },
    };
}

/**
 * Emits `world-manifest.tasks.json` when requested via `ctx.Config` or env vars,
 * and fails closed if no non-empty file exists after writing.
 */
export function EmitTaskWorldManifestIfRequested(
    world: WorldState,
    config: Record<string, unknown> | undefined,
    env: Readonly<Record<string, string | undefined>> = process.env,
): string | null {
    const request = ResolveTaskWorldManifestRequest(config, env);
    if (!request) {
        return null;
    }
    const manifest = BuildTasksWorldManifestFromWorldState(world, request.options);
    const writtenPath = WriteWorldManifestFile(request.outputPath, manifest);
    Assert(
        existsSync(writtenPath) && statSync(writtenPath).size > 0,
        `World manifest emission was requested at '${request.outputPath}', but no non-empty file was produced at '${writtenPath}'`,
    );
    return writtenPath;
}

const checks: NamedCheck[] = [
    {
        Id: 'task-world.TW1',
        Name: 'TW1 — TASK-WORLD loads over GraphQL; types, statuses, actions, and 3 project hierarchies establish baseline',
        RequiresMutation: true,
        Fn: async (ctx: IntegrationCheckContext) => {
            const world = await LoadWorld(ctx);

            // 1. Shipped and Custom Task Types with unique Codes
            Assert(!!world.TaskTypes['General'] || !!world.TaskTypes['GENERAL'], 'General task type missing');
            Assert(!!world.TaskTypes['Deliverable'] || !!world.TaskTypes['DELIVERABLE'], 'Deliverable task type missing');
            Assert(!!world.TaskTypes['Approval Request'] || !!world.TaskTypes['APPROVAL_REQUEST'], 'Approval Request task type missing');
            Assert(!!world.TaskTypes['Action Item'] || !!world.TaskTypes['ACTION_ITEM'], 'Action Item task type missing');
            Assert(!!world.TaskTypes['CONSTRUCTION_MILESTONE'], 'Construction Milestone task type missing');
            Assert(!!world.TaskTypes['MEDIA_PRODUCTION'], 'Media Production Stage task type missing');

            // 2. Dynamic TaskTypeStatus Stages
            Assert(!!world.TaskTypeStatuses['DELIVERABLE.DRAFT'], 'DELIVERABLE.DRAFT status missing');
            Assert(world.TaskTypeStatuses['DELIVERABLE.DRAFT'].IsDefault === true, 'DELIVERABLE.DRAFT must be default');
            Assert(!!world.TaskTypeStatuses['DELIVERABLE.APPROVED'], 'DELIVERABLE.APPROVED status missing');
            Assert(world.TaskTypeStatuses['DELIVERABLE.APPROVED'].IsTerminal === true, 'DELIVERABLE.APPROVED must be terminal');

            Assert(!!world.TaskTypeStatuses['APPROVAL_REQUEST.SUBMITTED'], 'APPROVAL_REQUEST.SUBMITTED status missing');
            Assert(!!world.TaskTypeStatuses['APPROVAL_REQUEST.APPROVED'], 'APPROVAL_REQUEST.APPROVED status missing');
            Assert(!!world.TaskTypeStatuses['APPROVAL_REQUEST.REJECTED'], 'APPROVAL_REQUEST.REJECTED status missing');

            Assert(!!world.TaskTypeStatuses['CONSTRUCTION_MILESTONE.PLANNING'], 'CONSTRUCTION_MILESTONE.PLANNING missing');
            Assert(!!world.TaskTypeStatuses['CONSTRUCTION_MILESTONE.INSPECTION_PASSED'], 'CONSTRUCTION_MILESTONE.INSPECTION_PASSED missing');

            Assert(!!world.TaskTypeStatuses['MEDIA_PRODUCTION.PRE_PRODUCTION'], 'MEDIA_PRODUCTION.PRE_PRODUCTION missing');
            Assert(!!world.TaskTypeStatuses['MEDIA_PRODUCTION.COLOR_AND_SOUND'], 'MEDIA_PRODUCTION.COLOR_AND_SOUND missing');
            Assert(!!world.TaskTypeStatuses['MEDIA_PRODUCTION.RELEASED'], 'MEDIA_PRODUCTION.RELEASED missing');

            // 3. Multi-domain Categories
            Assert(!!world.Categories['Engineering & Development'], 'Engineering category missing');
            Assert(!!world.Categories['Core Platform & API'], 'Core Platform category missing');
            Assert(!!world.Categories['Corporate Real Estate & Facilities'], 'Corporate Real Estate category missing');
            Assert(!!world.Categories['Architecture & Civil Engineering'], 'Architecture category missing');
            Assert(!!world.Categories['General Contracting & Construction'], 'General Contracting category missing');
            Assert(!!world.Categories['Media & Creative Production'], 'Media & Creative Production category missing');
            Assert(!!world.Categories['Principal Photography & Sound'], 'Principal Photography category missing');
            Assert(!!world.Categories['Post-Production, VFX & Color'], 'Post-Production category missing');

            // 4. People across operational roles
            Assert(!!world.People['sarah.connor@task-world.test'], 'Sarah Connor missing');
            Assert(!!world.People['alex.chen@task-world.test'], 'Alex Chen missing');
            Assert(!!world.People['david.miller@task-world.test'], 'David Miller missing');
            Assert(!!world.People['maya.lin@task-world.test'], 'Maya Lin missing');

            // 5. 3 Divergent Top-Level Projects Seeded
            Assert(!!world.SeedTaskIDs['Website Redesign & Portal Launch'], 'P1 Software Launch root task missing');
            Assert(!!world.SeedTaskIDs['GraphQL API Resolvers'], 'P1 GraphQL Resolvers subtask missing');

            Assert(!!world.SeedTaskIDs['Corporate HQ Campus Construction & Relocation'], 'P2 HQ Construction root task missing');
            Assert(!!world.SeedTaskIDs['Architectural Blueprints & Structural Engineering'], 'P2 Architectural Blueprints missing');
            Assert(!!world.SeedTaskIDs['Site Excavation & Deep Foundation Concrete Pour'], 'P2 Foundation Pour missing');
            Assert(!!world.SeedTaskIDs['Structural Steel Erection & Building Envelope'], 'P2 Structural Steel missing');

            Assert(!!world.SeedTaskIDs['50-Year Company Heritage Documentary Film'], 'P3 Documentary Film root task missing');
            Assert(!!world.SeedTaskIDs['Founder & Early Pioneer 4K On-Camera Interviews'], 'P3 Founder Interviews missing');
            Assert(!!world.SeedTaskIDs['Assembly Edit & Storyline Rough Cut'], 'P3 Assembly Edit missing');
            Assert(!!world.SeedTaskIDs['Original Cinematic Score Recording & Sound Mix'], 'P3 Score Recording missing');

            // 6. Roles and Decision Outcomes
            Assert(Object.keys(world.Roles).length > 0, 'no task roles');
            Assert(Object.keys(world.DecisionOutcomes).length > 0, 'no decision outcomes');

            // 7. CoS Wave 2 Persistent Sample Data (Organizations, Close Playbook, Weekly Work Report, Meeting w/ WebVTT)
            Assert(!!world.Organizations[APEX_ORG_NAME]?.ID, `${APEX_ORG_NAME} organization missing`);
            Assert(!!world.Organizations[ACME_ORG_NAME]?.ID, `${ACME_ORG_NAME} organization missing`);
            Assert(!!world.Categories['Client Delivery — Acme Enterprise']?.ID, 'Acme client delivery category missing');
            Assert(!!world.SeedTaskIDs['Acme Q4 Enterprise Renewal Review'], 'Acme Q4 renewal client task missing');
            Assert(!!world.SeedTaskIDs['Acme Security Compliance Sign-Off'], 'Acme security sign-off client task missing');
            Assert(!!world.CloseTemplateID, 'Monthly Financial Close TaskTemplate ID missing');
            Assert(!!world.WorkReportID, 'Seeded Weekly WorkReport ID missing');
            Assert(!!world.TranscriptMeetingID, 'Seeded completed Q4 Executive Alignment Sync Meeting ID missing');

            World();

            EmitTaskWorldManifestIfRequested(world, ctx.Config, process.env);
        },
    },
];

for (const check of checks) IntegrationCheckRegistry.Instance.Register(check);
IntegrationCheckRegistry.Instance.RegisterLifecycle('task-world', { Setup: async () => {}, Teardown: async () => {} });
