import { describe, it, expect } from 'vitest';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';
import { TASK_ENTITY_NAMES } from '../index.js';

describe('TASK_ENTITY_NAMES (#153)', () => {
    it('matches every generated entity registered in __mj_BizAppsTasks.ts', () => {
        const here = dirname(fileURLToPath(import.meta.url));
        const generatedPath = resolve(here, '../generated/entities/__mj_BizAppsTasks.ts');
        const source = readFileSync(generatedPath, 'utf8');
        const re = /@RegisterClass\(BaseEntity,\s*['"]([^'"]+)['"]\)/g;
        const generatedNames = new Set<string>();
        let match: RegExpExecArray | null;
        while ((match = re.exec(source)) !== null) {
            generatedNames.add(match[1]);
        }

        const exportedNames = new Set<string>(Object.values(TASK_ENTITY_NAMES));
        expect(exportedNames.size).toBeGreaterThan(0);
        expect([...exportedNames].sort()).toEqual([...generatedNames].sort());
    });

    it('exposes canonical keys for core consumer entities', () => {
        expect(TASK_ENTITY_NAMES.TASKS).toBe('MJ_BizApps_Tasks: Tasks');
        expect(TASK_ENTITY_NAMES.TASK_LINKS).toBe('MJ_BizApps_Tasks: Task Links');
        expect(TASK_ENTITY_NAMES.TASK_TYPES).toBe('MJ_BizApps_Tasks: Task Types');
        expect(TASK_ENTITY_NAMES.TASK_ASSIGNMENTS).toBe('MJ_BizApps_Tasks: Task Assignments');
        expect(TASK_ENTITY_NAMES.MEETINGS).toBe('MJ_BizApps_Tasks: Meetings');
    });
});
