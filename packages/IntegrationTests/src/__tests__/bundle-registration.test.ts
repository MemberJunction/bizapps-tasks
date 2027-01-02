import { describe, it, expect } from 'vitest';
import '../index.js';
import { IntegrationCheckRegistry } from '@memberjunction/testing-integration/registry';

describe('Tasks Integration Test Bundles', () => {
    it('registers all 20 task integration check bundles including artifact-convergence', () => {
        const bundleNames = IntegrationCheckRegistry.Instance.GetBundleNames();
        expect(bundleNames.length).toBeGreaterThanOrEqual(20);

        expect(bundleNames).toContain('task-world');
        expect(bundleNames).toContain('task-hierarchy');
        expect(bundleNames).toContain('task-dependencies');
        expect(bundleNames).toContain('task-assignments');
        expect(bundleNames).toContain('task-decisions');
        expect(bundleNames).toContain('task-templates');
        expect(bundleNames).toContain('task-statuses');
        expect(bundleNames).toContain('task-action-hooks');
        expect(bundleNames).toContain('task-work-bus-and-reports');
        expect(bundleNames).toContain('task-hook-routing');
        expect(bundleNames).toContain('time-entries');
        expect(bundleNames).toContain('timers');
        expect(bundleNames).toContain('agent-effort');
        expect(bundleNames).toContain('time-reporting');
        expect(bundleNames).toContain('timesheets');
        expect(bundleNames).toContain('task-org-bulk-ops');
        expect(bundleNames).toContain('task-cos-typed-skills');
        expect(bundleNames).toContain('task-cos-message-proposals');
        expect(bundleNames).toContain('task-cos-live');
        expect(bundleNames).toContain('project-risk-assessments');
        expect(bundleNames).toContain('artifact-convergence');
        expect(bundleNames).toContain('task-get-my-day-contract');
        expect(bundleNames).toContain('task-workspace-projects');

        const cmpChecks = IntegrationCheckRegistry.Instance.GetBundle('task-cos-message-proposals');
        expect(cmpChecks.map((c) => c.Id)).toEqual([
            'task-cos-message-proposals.CMP1',
            'task-cos-message-proposals.CMP2',
            'task-cos-message-proposals.CMP3',
            'task-cos-message-proposals.CMP4',
            'task-cos-message-proposals.CMP5',
        ]);

        const gmdChecks = IntegrationCheckRegistry.Instance.GetBundle('task-get-my-day-contract');
        expect(gmdChecks.map((c) => c.Id)).toEqual([
            'task-get-my-day-contract.GMD1',
            'task-get-my-day-contract.GMD2',
            'task-get-my-day-contract.GMD3',
            'task-get-my-day-contract.GMD4',
        ]);

        const acvChecks = IntegrationCheckRegistry.Instance.GetBundle('artifact-convergence');
        expect(acvChecks.map((c) => c.Id)).toEqual([
            'artifact-convergence.ACV1',
            'artifact-convergence.ACV2',
            'artifact-convergence.ACV3',
            'artifact-convergence.ACV4',
            'artifact-convergence.ACV5',
            'artifact-convergence.ACV6',
        ]);

        const twpChecks = IntegrationCheckRegistry.Instance.GetBundle('task-workspace-projects');
        expect(twpChecks.map((c) => c.Id)).toEqual([
            'task-workspace-projects.TWP1',
            'task-workspace-projects.TWP2',
            'task-workspace-projects.TWP3',
        ]);
    });
});
