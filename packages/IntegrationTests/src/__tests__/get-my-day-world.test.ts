import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import {
    BaseEntity,
    UserInfo,
    type EntityInfo,
    type IMetadataProvider,
    type IRunViewProvider,
    type RoleInfo,
    type RunViewParams,
    type RunViewResult,
} from '@memberjunction/core';
import { ActionEngineServer } from '@memberjunction/actions';
import { IntegrationCheckRegistry, type IntegrationCheckContext } from '@memberjunction/testing-integration/registry';
import { TasksEngineBase } from '@mj-biz-apps/tasks-core';
import type {
    mjBizAppsTasksTaskRoleEntity,
    mjBizAppsTasksTaskTypeEntity,
} from '@mj-biz-apps/tasks-entities';
import '../index.js';
import {
    CleanupGetMyDayWorld,
    GMD_PRIVATE_TASK_NAME,
    LoadGetMyDayWorld,
} from '../world/get-my-day-world.js';
import * as loadWorldModule from '../world/load-world.js';
import type { WorldState } from '../world/world.js';

interface StoredRecord {
    ID: string;
    Name?: string;
    Description?: string;
    TypeID?: string;
    CategoryID?: string | null;
    OrganizationID?: string | null;
    Status?: string;
    Priority?: string;
    Visibility?: string;
    DueAt?: Date | string | null;
    CreatedByPersonID?: string | null;
    BlockedReason?: string | null;
    PredictedSLARiskBand?: string | null;
    TaskID?: string;
    DependsOnTaskID?: string;
    DependencyType?: string;
    AssigneeEntityID?: string;
    AssigneeRecordID?: string;
    RoleID?: string;
    OperationKey?: string;
    InputTypeName?: string;
    OutputTypeName?: string;
}

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(here, '../../../..');
const remoteOpsJsonPath = resolve(repoRoot, 'metadata/remote-operations/.tasks-remote-operations.json');

function createMultiEntityWorldFixture(): WorldState {
    return {
        Categories: {
            'Engineering & Development': { ID: 'cat-eng', Name: 'Engineering & Development' },
            'Client Delivery — Acme Enterprise': { ID: 'cat-acme', Name: 'Client Delivery — Acme Enterprise' },
        },
        Organizations: {
            [loadWorldModule.APEX_ORG_NAME]: { ID: 'org-apex', Name: loadWorldModule.APEX_ORG_NAME },
            [loadWorldModule.ACME_ORG_NAME]: { ID: 'org-acme', Name: loadWorldModule.ACME_ORG_NAME },
        },
        Roles: {
            Primary: { ID: 'role-primary', Name: 'Primary' },
        },
        DecisionOutcomes: {
            Approved: { ID: 'dec-approved', Name: 'Approved' },
        },
        TaskTypes: {
            APPROVAL_REQUEST: { ID: 'type-approval', Name: 'Approval Request', Code: 'APPROVAL_REQUEST' },
            ACTION_ITEM: { ID: 'type-action', Name: 'Action Item', Code: 'ACTION_ITEM' },
            DELIVERABLE: { ID: 'type-deliv', Name: 'Deliverable', Code: 'DELIVERABLE' },
            GENERAL: { ID: 'type-general', Name: 'General', Code: 'GENERAL' },
        },
        TaskTypeStatuses: {},
        Actions: {},
        People: {
            'sarah.connor@task-world.test': {
                ID: 'person-sarah',
                Email: 'sarah.connor@task-world.test',
                FirstName: 'Sarah',
                LastName: 'Connor',
            },
            'alex.chen@task-world.test': {
                ID: 'person-alex',
                Email: 'alex.chen@task-world.test',
                FirstName: 'Alex',
                LastName: 'Chen',
            },
            'david.miller@task-world.test': {
                ID: 'person-david',
                Email: 'david.miller@task-world.test',
                FirstName: 'David',
                LastName: 'Miller',
            },
        },
        SeedTaskIDs: {},
        CloseTemplateID: 'tpl-close',
        WorkReportID: 'wr-1',
        TranscriptMeetingID: 'mtg-1',
    };
}

describe('task-get-my-day-contract world & checks', () => {
    beforeEach(() => {
        vi.restoreAllMocks();
    });

    it('seeds multi-entity fixtures, passes GMD1-GMD4 including RLS Private isolation, and cleans up', async () => {
        const baseWorld = createMultiEntityWorldFixture();
        vi.spyOn(loadWorldModule, 'GetOrLoadWorld').mockResolvedValue(baseWorld);

        const rawRemoteOps = JSON.parse(readFileSync(remoteOpsJsonPath, 'utf8')) as Array<{
            fields: {
                OperationKey: string;
                InputTypeName: string;
                OutputTypeName: string;
                Status: string;
            };
            primaryKey: { ID: string };
        }>;
        const getMyDayMeta = rawRemoteOps.find((r) => r.fields.OperationKey === 'BizAppsTasks.GetMyDay');
        expect(getMyDayMeta).toBeDefined();

        const tables = new Map<string, StoredRecord[]>([
            ['MJ_BizApps_Tasks: Tasks', []],
            ['MJ_BizApps_Tasks: Task Assignments', []],
            ['MJ_BizApps_Tasks: Task Dependencies', []],
            [
                'MJ: Remote Operations',
                getMyDayMeta
                    ? [
                          {
                              ID: getMyDayMeta.primaryKey.ID,
                              OperationKey: getMyDayMeta.fields.OperationKey,
                              InputTypeName: getMyDayMeta.fields.InputTypeName,
                              OutputTypeName: getMyDayMeta.fields.OutputTypeName,
                              Status: getMyDayMeta.fields.Status,
                          },
                      ]
                    : [],
            ],
        ]);
        let seq = 1;

        const peopleEntity = { ID: 'ent-people', Name: 'MJ_BizApps_Common: People' } as EntityInfo;
        const uiRole = { ID: 'role-ui', Name: 'UI', SQLName: 'UI' } as RoleInfo;
        const getEntityObjectFn: IMetadataProvider['GetEntityObject'] = async (entityName: string) => {
            const store = tables.get(entityName) ?? [];
            const record: StoredRecord = { ID: '' };
            const entityProxy = new Proxy(record as StoredRecord & {
                NewRecord: () => boolean;
                Load: (id: string) => Promise<boolean>;
                Save: () => Promise<boolean>;
                Delete: () => Promise<boolean>;
            }, {
                get(target, prop) {
                    if (prop === 'NewRecord') {
                        return () => {
                            target.ID = `id-${seq++}`;
                            return true;
                        };
                    }
                    if (prop === 'Load') {
                        return async (id: string) => {
                            const found = store.find((r) => r.ID === id);
                            if (!found) return false;
                            Object.assign(target, found);
                            return true;
                        };
                    }
                    if (prop === 'Save') {
                        return async () => {
                            const idx = store.findIndex((r) => r.ID === target.ID);
                            const copy: StoredRecord = { ...target };
                            if (idx >= 0) store[idx] = copy;
                            else store.push(copy);
                            return true;
                        };
                    }
                    if (prop === 'Delete') {
                        return async () => {
                            const idx = store.findIndex((r) => r.ID === target.ID);
                            if (idx >= 0) store.splice(idx, 1);
                            return true;
                        };
                    }
                    return Reflect.get(target, prop);
                },
                set(target, prop, value) {
                    return Reflect.set(target, prop, value);
                },
            });
            return entityProxy as BaseEntity & typeof entityProxy;
        };

        const runViewFn: IRunViewProvider['RunView'] = async <T = StoredRecord>(
            params: RunViewParams,
            contextUser?: UserInfo,
        ): Promise<RunViewResult<T>> => {
            const entityKey = params.EntityName ?? '';
            const rows = tables.get(entityKey) ?? [];
            const filter = typeof params.ExtraFilter === 'string' ? params.ExtraFilter : '';
            let filtered = rows;

            // Simulate row-level security for Private tasks on non-owners
            if (entityKey === 'MJ_BizApps_Tasks: Tasks' && contextUser?.LinkedEntityRecordID) {
                const callerPerson = contextUser.LinkedEntityRecordID;
                filtered = filtered.filter(
                    (r) => r.Visibility !== 'Private' || r.CreatedByPersonID === callerPerson,
                );
            }

            const singleIdMatch = /^ID\s*=\s*'([^']+)'$/i.exec(filter);
            if (singleIdMatch) {
                filtered = filtered.filter((r) => r.ID === singleIdMatch[1]);
            } else if (/^ID\s+IN\s*\(/i.test(filter)) {
                const ids = Array.from(filter.matchAll(/'([^']+)'/g), (m) => m[1]);
                filtered = filtered.filter((r) => ids.includes(r.ID));
            } else {
                const nameMatch = /^Name\s*=\s*'([^']+)'$/i.exec(filter);
                if (nameMatch) {
                    filtered = filtered.filter((r) => r.Name === nameMatch[1]);
                }
                const opKeyMatch = /^OperationKey\s*=\s*'([^']+)'$/i.exec(filter);
                if (opKeyMatch) {
                    filtered = filtered.filter((r) => r.OperationKey === opKeyMatch[1]);
                }
                const assignMatch = /TaskID\s*=\s*'([^']+)'.*AssigneeRecordID\s*=\s*'([^']+)'/i.exec(filter);
                if (assignMatch) {
                    filtered = filtered.filter(
                        (r) => r.TaskID === assignMatch[1] && r.AssigneeRecordID === assignMatch[2],
                    );
                }
                const depAndMatch = /TaskID\s*=\s*'([^']+)'\s+AND\s+DependsOnTaskID\s*=\s*'([^']+)'/i.exec(filter);
                const depOrMatch = /TaskID\s*=\s*'([^']+)'\s+OR\s+DependsOnTaskID\s*=\s*'([^']+)'/i.exec(filter);
                if (depAndMatch) {
                    filtered = filtered.filter(
                        (r) => r.TaskID === depAndMatch[1] && r.DependsOnTaskID === depAndMatch[2],
                    );
                } else if (depOrMatch) {
                    filtered = filtered.filter(
                        (r) => r.TaskID === depOrMatch[1] || r.DependsOnTaskID === depOrMatch[2],
                    );
                } else if (!assignMatch) {
                    const taskIdMatch = /^TaskID\s*=\s*'([^']+)'$/i.exec(filter);
                    if (taskIdMatch) {
                        filtered = filtered.filter((r) => r.TaskID === taskIdMatch[1]);
                    }
                }
            }
            return {
                Success: true,
                Results: filtered as T[],
                UserView: null,
                RowCount: filtered.length,
                TotalRowCount: filtered.length,
                ExecutionTime: 0,
                ErrorMessage: '',
            } as RunViewResult<T>;
        };

        const providerPartial: Partial<IMetadataProvider & IRunViewProvider> = {
            Entities: [peopleEntity],
            Roles: [uiRole],
            EntityByName: (name: string) => (name === 'MJ_BizApps_Common: People' ? peopleEntity : undefined),
            RunView: runViewFn,
            GetEntityObject: getEntityObjectFn,
        };
        const provider = providerPartial as IMetadataProvider;

        vi.spyOn(TasksEngineBase.Instance, 'Config').mockResolvedValue(undefined);
        vi.spyOn(TasksEngineBase.Instance, 'TaskTypes', 'get').mockReturnValue([
            { ID: 'type-approval', Name: 'Approval Request' } as mjBizAppsTasksTaskTypeEntity,
        ]);
        vi.spyOn(TasksEngineBase.Instance, 'TaskRoles', 'get').mockReturnValue([
            { ID: 'role-primary', Name: 'Primary' } as mjBizAppsTasksTaskRoleEntity,
        ]);

        vi.spyOn(ActionEngineServer.Instance, 'Config').mockResolvedValue(undefined);
        vi.spyOn(ActionEngineServer.Instance, 'Actions', 'get').mockReturnValue([]);

        const ctx: IntegrationCheckContext = {
            User: new UserInfo(provider, { ID: 'user-owner', Name: 'Owner', Type: 'Owner', IsActive: true }),
            Provider: provider,
            Pool: null,
            Schema: '__mj',
            Storage: {} as IntegrationCheckContext['Storage'],
        };

        const lifecycle = IntegrationCheckRegistry.Instance.GetLifecycle('task-get-my-day-contract');
        expect(lifecycle).toBeDefined();

        const state = await LoadGetMyDayWorld(ctx);
        expect(state.CreatedTaskIDs).toHaveLength(7);
        expect(tables.get('MJ_BizApps_Tasks: Tasks')).toHaveLength(7);
        expect(tables.get('MJ_BizApps_Tasks: Task Assignments')).toHaveLength(7);
        expect(tables.get('MJ_BizApps_Tasks: Task Dependencies')).toHaveLength(1);
        expect(
            tables.get('MJ_BizApps_Tasks: Tasks')?.some((t) => t.Name === GMD_PRIVATE_TASK_NAME),
        ).toBe(true);

        // Re-running LoadGetMyDayWorld must be strictly idempotent
        const rerunState = await LoadGetMyDayWorld(ctx);
        expect(rerunState.CreatedTaskIDs).toHaveLength(0);
        expect(tables.get('MJ_BizApps_Tasks: Tasks')).toHaveLength(7);
        expect(tables.get('MJ_BizApps_Tasks: Task Assignments')).toHaveLength(7);
        expect(tables.get('MJ_BizApps_Tasks: Task Dependencies')).toHaveLength(1);

        const checks = IntegrationCheckRegistry.Instance.GetBundle('task-get-my-day-contract');
        for (const check of checks) {
            await check.Fn(ctx);
        }

        await CleanupGetMyDayWorld(ctx, state);
        expect(tables.get('MJ_BizApps_Tasks: Tasks')).toHaveLength(0);
        expect(tables.get('MJ_BizApps_Tasks: Task Assignments')).toHaveLength(0);
        expect(tables.get('MJ_BizApps_Tasks: Task Dependencies')).toHaveLength(0);
    });
});
