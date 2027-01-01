import { LoadGeneratedEntities as LoadTaskEntities } from '@mj-biz-apps/tasks-entities';
import { LoadGeneratedEntities as LoadCommonEntities } from '@mj-biz-apps/common-entities';

LoadCommonEntities();
LoadTaskEntities();

// The harness is a GraphQL CLIENT: MJAPI runs TaskEntityServer (status sync, activity logging,
// lifecycle hook dispatch) on every save. Registering server subclasses (including via video-stub,
// which imports tasks-entities-server) here makes the client entity re-run those post-save side
// effects over GraphQL — duplicate TaskActivity rows and a second hook dispatch from a process
// that has no action classes. The @RegisterClass decorators fire on module evaluation, so this
// must be a guarded dynamic import (runtime opt-in for direct-DB runs only), not a static import
// behind an `if`. MJAPI loads the video stub separately via the `./video-stub` package subpath.
if (process.env.MJ_IT_LOAD_ENTITIES_SERVER === '1') {
    const { LoadBizAppsTasksEntitiesServer } = await import('@mj-biz-apps/tasks-entities-server');
    const { LoadBizAppsTasksServer } = await import('@mj-biz-apps/tasks-server');
    const { LoadFakeVideoProvider } = await import('./video-stub.js');
    LoadBizAppsTasksEntitiesServer();
    LoadBizAppsTasksServer();
    LoadFakeVideoProvider();
}

export * from './entity-names.js';
export * from './wire.js';
export * from './world/world.js';
export * from './world/canonical-ids.js';
export * from './world/export-world-manifest.js';
export * from './world/load-world.js';
export * from './world/meeting-world.js';
export * from './world/artifact-convergence-world.js';
export * from './world/get-my-day-world.js';
export * from './persona-provider.js';
export * from './checks/task-world.checks.js';
export * from './checks/task-hierarchy.checks.js';
export * from './checks/task-dependencies.checks.js';
export * from './checks/task-assignments.checks.js';
export * from './checks/task-scoped-roles.checks.js';
export * from './checks/task-decisions.checks.js';
export * from './checks/task-templates.checks.js';
export * from './checks/task-statuses.checks.js';
export * from './checks/task-action-hooks.checks.js';
export * from './checks/task-work-bus-and-reports.checks.js';
export * from './checks/task-hook-routing.checks.js';
export * from './checks/time-entries.checks.js';
export * from './checks/timers.checks.js';
export * from './checks/workflow-human-tasks.checks.js';
export * from './checks/agent-effort.checks.js';
export * from './checks/time-reporting.checks.js';
export * from './checks/timesheets.checks.js';
export * from './checks/meetings.checks.js';
export * from './checks/task-org-bulk-ops.checks.js';
export * from './checks/task-cos-typed-skills.checks.js';
export * from './checks/task-cos-message-proposals.checks.js';
export * from './checks/task-cos-live.checks.js';
export * from './checks/project-risk-assessments.checks.js';
export * from './checks/ArtifactConvergence.check.js';
export * from './checks/task-get-my-day-contract.checks.js';
export * from './checks/task-workspace-projects.checks.js';

export function LoadTasksIntegrationTests(): void {}
