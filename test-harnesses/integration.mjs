/**
 * Integration suite dispatcher for BizApps Tasks.
 *
 * Supports direct SQLServerDataProvider (default), PostgreSQLDataProvider (`DB_PLATFORM=postgresql`),
 * and GraphQLDataProvider → MJAPI (`IT_TRANSPORT=graphql` or `--graphql`).
 *
 * Dependency-ordered execution & sharding:
 *   - `WORLD_BUNDLES` (`task-world`) initializes shared world fixtures and MUST run first.
 *   - `DOMAIN_BUNDLES` are deterministic domain suites partitioned across `--shard=K/N`.
 *   - `LIVE_BUNDLES` (`task-cos-live`) require live LLM credentials and are opt-in via `--live`
 *     or `RUN_LIVE_AGENT_TESTS=true`.
 *
 * Usage:
 *   node test-harnesses/integration.mjs                     # world + all deterministic domain bundles
 *   node test-harnesses/integration.mjs --world-only        # prerequisite world bundle only
 *   node test-harnesses/integration.mjs --shard=1/3         # domain shard 1 of 3 (after --world-only)
 *   node test-harnesses/integration.mjs --list              # print JSON plan (no DB required)
 *   node test-harnesses/integration.mjs --live              # include live-LLM bundles
 *   IT_TRANSPORT=graphql node test-harnesses/integration.mjs task-world
 */
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));

process.env.MJ_INTEGRATION_TEST = '1';
process.env.RUN_MUTATION_TESTS = process.env.RUN_MUTATION_TESTS ?? '1';

export const WORLD_BUNDLES = ['task-world'];

export const DOMAIN_BUNDLES = [
    'task-hierarchy',
    'task-dependencies',
    'task-assignments',
    'task-scoped-roles',
    'task-decisions',
    'task-templates',
    'task-statuses',
    'task-action-hooks',
    'time-entries',
    'timers',
    'agent-effort',
    'time-reporting',
    'timesheets',
    'meetings',
    'task-org-bulk-ops',
    'task-cos-typed-skills',
    'task-cos-message-proposals',
    'project-risk-assessments',
    'artifact-convergence',
    'task-get-my-day-contract',
    'task-hook-routing',
    'task-work-bus-and-reports',
];

export const LIVE_BUNDLES = ['task-cos-live'];

export const OPT_IN_BUNDLES = ['workflow-human-tasks'];

export const ALL_BUNDLES = [...WORLD_BUNDLES, ...DOMAIN_BUNDLES];

export function ParseShardSpec(spec) {
    if (typeof spec !== 'string' || !/^\d+\/\d+$/.test(spec.trim())) {
        return { error: `Invalid --shard spec '${String(spec)}'. Expected K/N (1-indexed), e.g. 1/3.` };
    }
    const [idxStr, totalStr] = spec.trim().split('/');
    const index = Number(idxStr);
    const total = Number(totalStr);
    if (!Number.isInteger(index) || !Number.isInteger(total) || total < 1 || index < 1 || index > total) {
        return { error: `Invalid --shard bounds '${spec}': index must satisfy 1 <= index <= total.` };
    }
    return { index, total };
}

export function PartitionBundles(bundles, shard) {
    if (!shard) return [...bundles];
    return bundles.filter((_, idx) => idx % shard.total === shard.index - 1);
}

function parseCliArgs(argv) {
    const only = [];
    let listOnly = false;
    let worldOnly = false;
    let useGraphQL = process.env.IT_TRANSPORT === 'graphql';
    let includeLive = process.env.RUN_LIVE_AGENT_TESTS === 'true';
    let shard = null;

    for (let i = 0; i < argv.length; i++) {
        const arg = argv[i];
        if (arg === '--list') {
            listOnly = true;
        } else if (arg === '--world-only') {
            worldOnly = true;
        } else if (arg === '--graphql') {
            useGraphQL = true;
        } else if (arg === '--live') {
            includeLive = true;
        } else if (arg === '--shard') {
            const val = argv[i + 1];
            if (!val || val.startsWith('-')) {
                console.error('--shard requires a K/N value (e.g. --shard 1/3).');
                process.exit(2);
            }
            const parsed = ParseShardSpec(val);
            if (parsed.error) {
                console.error(parsed.error);
                process.exit(2);
            }
            shard = parsed;
            i++;
        } else if (arg.startsWith('--shard=')) {
            const parsed = ParseShardSpec(arg.slice('--shard='.length));
            if (parsed.error) {
                console.error(parsed.error);
                process.exit(2);
            }
            shard = parsed;
        } else if (arg.startsWith('-')) {
            console.error(`Unknown option: ${arg}`);
            process.exit(2);
        } else {
            only.push(arg);
        }
    }

    if (worldOnly && shard) {
        console.error('--world-only cannot be combined with --shard.');
        process.exit(2);
    }

    return { only, listOnly, worldOnly, useGraphQL, includeLive, shard };
}

const { only, listOnly, worldOnly, useGraphQL, includeLive, shard } = parseCliArgs(process.argv.slice(2));
const candidateDomains = includeLive ? [...DOMAIN_BUNDLES, ...LIVE_BUNDLES] : DOMAIN_BUNDLES;
const requested = only.length
    ? only
    : worldOnly
        ? WORLD_BUNDLES
        : shard
            ? PartitionBundles(candidateDomains, shard)
            : [...WORLD_BUNDLES, ...candidateDomains];

if (listOnly) {
    console.log(JSON.stringify({
        worldBundles: WORLD_BUNDLES,
        domainBundles: DOMAIN_BUNDLES,
        liveBundles: LIVE_BUNDLES,
        optInBundles: OPT_IN_BUNDLES,
        includeLive,
        shard: shard ? `${shard.index}/${shard.total}` : null,
        worldOnly,
        selected: requested,
    }, null, 2));
    process.exit(0);
}

const dotenv = await import('dotenv');
dotenv.default.config({ path: path.resolve(here, '..', '.env'), quiet: true });
dotenv.default.config({ path: path.resolve(here, '../../MJ/.env'), quiet: true });

const dbPlatform = (process.env.DB_PLATFORM ?? 'sqlserver').trim().toLowerCase();
const usePostgres = !useGraphQL && (dbPlatform === 'postgresql' || dbPlatform === 'postgres' || dbPlatform === 'pg');

let provider;
let user;
let pool = null;
let closePool = null;

if (useGraphQL) {
    const { bootstrapIntegrationClient } = await import('@memberjunction/testing-integration/client');
    const { Metadata } = await import('@memberjunction/core');
    await bootstrapIntegrationClient();
    await import('../packages/IntegrationTests/dist/index.js');
    provider = Metadata.Provider;
    user = provider.CurrentUser;
    if (!user) {
        console.error('GraphQL provider has no CurrentUser — check MJ_API_KEY and MJAPI.');
        process.exit(1);
    }
    console.log(`\n  Tasks integration (GraphQL → ${process.env.MJAPI_URL ?? `http://localhost:${process.env.GRAPHQL_PORT ?? 4000}`})\n`);
} else if (usePostgres) {
    let pgProviderMod;
    try {
        pgProviderMod = await import('@memberjunction/postgresql-dataprovider');
    } catch {
        pgProviderMod = await import(path.resolve(here, '../../MJ/packages/PostgreSQLDataProvider/dist/index.js'));
    }
    const { PostgreSQLDataProvider, PostgreSQLProviderConfigData } = pgProviderMod;
    const { SetProvider, StartupManager } = await import('@memberjunction/core');
    let coreEntitiesMod;
    try {
        coreEntitiesMod = await import('@memberjunction/core-entities');
    } catch {
        coreEntitiesMod = await import(path.resolve(here, '../../MJ/packages/MJCoreEntities/dist/index.js'));
    }
    const { QueryEngine } = coreEntitiesMod;
    const { UserCache, GetServerPrincipal } = await import('@memberjunction/generic-database-provider');
    const pgHost = process.env.PG_HOST || process.env.DB_HOST || 'localhost';
    const pgPort = Number(process.env.PG_PORT ?? process.env.DB_PORT ?? 5432);
    const pgDatabase = process.env.PG_DATABASE || process.env.DB_DATABASE;
    const pgUser = process.env.PG_USERNAME || process.env.DB_USERNAME || 'mj_admin';
    const pgPassword = process.env.PG_PASSWORD ?? process.env.DB_PASSWORD ?? '';
    const coreSchema = process.env.MJ_CORE_SCHEMA || '__mj';

    const pgProvider = new PostgreSQLDataProvider();
    const pgConfig = new PostgreSQLProviderConfigData(
        { Host: pgHost, Port: pgPort, Database: pgDatabase, User: pgUser, Password: pgPassword },
        coreSchema,
        1,
    );
    await pgProvider.Config(pgConfig);
    SetProvider(pgProvider);
    await UserCache.Instance.Refresh(pgProvider);
    const systemUser = GetServerPrincipal() ?? undefined;
    await StartupManager.Instance.Startup(false, systemUser, pgProvider);

    provider = pgProvider;
    user = UserCache.Users.find((u) => u?.Type?.trim().toLowerCase() === 'owner') ?? UserCache.Users[0];
    if (!user) {
        console.error('No context user in UserCache (PostgreSQL).');
        process.exit(1);
    }
    await QueryEngine.Instance.Config(false, user, pgProvider);
    closePool = async () => {
        const pgPool = pgProvider.DatabaseConnection;
        await pgPool?.end?.();
    };

    process.env.MJ_IT_LOAD_ENTITIES_SERVER = process.env.MJ_IT_LOAD_ENTITIES_SERVER ?? '1';
    await import('../packages/IntegrationTests/dist/index.js');
    console.log(`\n  Tasks integration (PostgreSQL → ${pgHost}:${pgPort}/${pgDatabase})\n`);
} else {
    const sqlMod = await import('mssql');
    const sql = sqlMod.default ?? sqlMod;
    const { DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME, DB_PASSWORD } = process.env;
    pool = await new sql.ConnectionPool({
        server: DB_HOST || 'localhost',
        port: Number(DB_PORT ?? 1433),
        database: DB_DATABASE,
        user: DB_USERNAME,
        password: DB_PASSWORD,
        options: { trustServerCertificate: true, encrypt: false },
        pool: { max: 10, min: 1 },
        requestTimeout: 60_000,
    }).connect();

    const { setupSQLServerClient, SQLServerProviderConfigData, UserCache } = await import(
        '@memberjunction/sqlserver-dataprovider'
    );
    provider = await setupSQLServerClient(
        new SQLServerProviderConfigData(pool, process.env.MJ_CORE_SCHEMA || '__mj'),
    );
    await UserCache.Instance.Refresh(provider);
    user = UserCache.Users.find((u) => u?.Type?.trim().toLowerCase() === 'owner') ?? UserCache.Users[0];
    if (!user) {
        console.error('No context user in UserCache.');
        process.exit(1);
    }
    closePool = async () => {
        if (pool) await pool.close();
    };

    process.env.MJ_IT_LOAD_ENTITIES_SERVER = process.env.MJ_IT_LOAD_ENTITIES_SERVER ?? '1';
    await import('../packages/IntegrationTests/dist/index.js');
    console.log(`\n  Tasks integration (SQL Server → ${DB_HOST || 'localhost'}:${DB_PORT ?? 1433}/${DB_DATABASE})\n`);
}

const { IntegrationCheckRegistry } = await import('@memberjunction/testing-integration/registry');

const ctx = { User: user, Provider: provider, Pool: pool, Schema: process.env.MJ_CORE_SCHEMA || '__mj', Storage: undefined };
const registry = IntegrationCheckRegistry.Instance;
let pass = 0;
let fail = 0;

for (const request of requested) {
    const [bundle, localId] = request.includes('.') ? request.split('.') : [request, null];
    const checks = registry.GetBundle(bundle).filter((c) => !localId || c.Id === request);
    if (checks.length === 0) {
        console.error(`  unknown: ${request}`);
        fail += 1;
        continue;
    }
    const lifecycle = registry.GetLifecycle(bundle);
    try {
        if (lifecycle) await lifecycle.Setup(ctx);
        for (const check of checks) {
            const started = Date.now();
            try {
                await check.Fn(ctx);
                console.log(`  ok   ${check.Id.padEnd(32)} ${Date.now() - started}ms  ${check.Name}`);
                pass += 1;
            } catch (err) {
                const message = err instanceof Error ? err.message : String(err);
                console.error(`  FAIL ${check.Id.padEnd(32)} ${Date.now() - started}ms  ${message}`);
                if (process.env.IT_VERBOSE === '1' && err instanceof Error) console.error(err.stack);
                fail += 1;
            }
        }
    } finally {
        if (lifecycle) {
            await lifecycle.Teardown(ctx).catch((e) => console.warn(`  teardown warn: ${e?.message}`));
        }
    }
}

console.log(`\n  ${pass} passed / ${fail} failed\n`);
if (closePool) await closePool();
if (pass === 0 && fail === 0) {
    console.error('  ERROR: 0 integration checks executed (vacuous pass prevented).');
    process.exit(1);
}
process.exit(fail === 0 ? 0 : 1);
