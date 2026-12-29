import { describe, it, expect } from 'vitest';
import type {
    mjBizAppsTasksTaskCheckInEntity,
    mjBizAppsTasksTaskEntity,
    mjBizAppsTasksWorkReportEntity,
    mjBizAppsTasksWorkReportItemEntity,
} from '@mj-biz-apps/tasks-entities';
import {
    EnterTaskCheckInGraphScope,
    EnterTaskGraphScope,
    EnterWorkReportGraphScope,
    FindInFlightParentTaskForChild,
    FindInFlightParentWorkReportForItem,
    IsCheckInInParentTaskGraph,
    IsChildInInFlightParentTaskGraph,
} from '../composite-graph-scope.js';

describe('composite-graph-scope re-entrancy', () => {
    it('preserves in-flight WorkReport across nested Save() -> ValidateAsync() scopes until outermost exit', () => {
        const item = { ID: '22222222-2222-4222-8222-222222222222' } as mjBizAppsTasksWorkReportItemEntity;
        const report = {
            ID: '11111111-1111-4111-8111-111111111111',
            Items: { Items: [item] },
        } as mjBizAppsTasksWorkReportEntity;

        const exitSave = EnterWorkReportGraphScope(report);
        try {
            const exitValidate = EnterWorkReportGraphScope(report);
            try {
                expect(FindInFlightParentWorkReportForItem(report.ID, item)).toBe(report);
            } finally {
                exitValidate();
            }
            // Inner ValidateAsync exit must NOT evict the outer Save() scope!
            expect(FindInFlightParentWorkReportForItem(report.ID, item)).toBe(report);
        } finally {
            exitSave();
        }
        // After outermost Save() exits, scope is completely cleared
        expect(FindInFlightParentWorkReportForItem(report.ID, item)).toBeNull();
    });

    it('preserves in-flight Task check-ins across nested scopes until outermost exit', () => {
        const taskID = '33333333-3333-4333-8333-333333333333';
        const checkIn = { ID: '44444444-4444-4444-8444-444444444444' } as mjBizAppsTasksTaskCheckInEntity;

        const exitOuter = EnterTaskCheckInGraphScope(taskID, [checkIn]);
        try {
            const exitInner = EnterTaskCheckInGraphScope(taskID, [checkIn]);
            exitInner();
            // Calling exitInner twice must be idempotent and never under-decrement outer scope
            exitInner();
            expect(IsCheckInInParentTaskGraph(taskID, checkIn)).toBe(true);
        } finally {
            exitOuter();
        }
        expect(IsCheckInInParentTaskGraph(taskID, checkIn)).toBe(false);
    });

    it('only registers brand-new unsaved Tasks in EnterTaskGraphScope and refuses IsSaved Tasks', () => {
        const taskID = '55555555-5555-4555-8555-555555555555';
        const child = { ID: '66666666-6666-4666-8666-666666666666' };
        const savedTask = {
            ID: taskID,
            IsSaved: true,
            SubTasks: { Items: [child] },
        } as unknown as mjBizAppsTasksTaskEntity;

        const exitSaved = EnterTaskGraphScope(savedTask);
        try {
            expect(IsChildInInFlightParentTaskGraph(taskID, child)).toBe(false);
        } finally {
            exitSaved();
        }

        const newTask = {
            ID: taskID,
            IsSaved: false,
            SubTasks: { Items: [child] },
        } as unknown as mjBizAppsTasksTaskEntity;

        const exitNew = EnterTaskGraphScope(newTask);
        try {
            expect(IsChildInInFlightParentTaskGraph(taskID, child)).toBe(true);
            expect(FindInFlightParentTaskForChild(taskID, child)).toBe(newTask);
            // Unrelated standalone child with the same taskID must never observe the in-flight parent
            expect(FindInFlightParentTaskForChild(taskID, { ID: 'unrelated' })).toBeNull();
            // Flipping IsSaved to true mid-flight immediately invalidates bypass
            newTask.IsSaved = true;
            expect(IsChildInInFlightParentTaskGraph(taskID, child)).toBe(false);
            expect(FindInFlightParentTaskForChild(taskID, child)).toBeNull();
        } finally {
            exitNew();
        }
        expect(FindInFlightParentTaskForChild(taskID, child)).toBeNull();
    });
});
