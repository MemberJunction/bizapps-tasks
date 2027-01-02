import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { BaseEntityEvent, UserInfo } from '@memberjunction/core';

const TASK_ID = '11111111-1111-4111-8111-111111111111';
const TYPE_APPROVAL_ID = '22222222-2222-4222-8222-222222222222';
const TYPE_GENERAL_ID = '33333333-3333-4333-8333-333333333333';
const PERSON_ID = '44444444-4444-4444-8444-444444444444';
const AUTHOR_PERSON_ID = '55555555-5555-4555-8555-555555555555';
const USER_ID = '66666666-6666-4666-8666-666666666666';
const AUTHOR_USER_ID = '77777777-7777-4777-8777-777777777777';
const LINK_ENTITY_ID = '88888888-8888-4888-8888-888888888888';
const LINK_RECORD_ID = '99999999-9999-4999-8999-999999999999';
const OUTCOME_APPROVED_ID = 'AAAAAAAA-AAAA-4AAA-8AAA-AAAAAAAAAAAA';

const {
    runView,
    sendNotification,
    configEngine,
    getEntityObject,
    resolveUserIDForPerson,
    resolveUserIDsForPeople,
    mockMetadataProvider,
} = vi.hoisted(() => ({
    runView: vi.fn(),
    sendNotification: vi.fn(),
    configEngine: vi.fn(),
    getEntityObject: vi.fn(),
    resolveUserIDForPerson: vi.fn(),
    resolveUserIDsForPeople: vi.fn(),
    mockMetadataProvider: {
        EntityByName: (name: string) => {
            if (name === 'MJ: User Notifications') {
                return {
                    ID: 'E-NOTIF',
                    Name: 'MJ: User Notifications',
                    Fields: [{ Name: 'ID' }, { Name: 'ActionCompletedAt' }],
                };
            }
            return undefined;
        },
        EntityByID: () => undefined,
        Entities: [] as Array<{ ID: string; Name: string }>,
    },
    systemUser: { ID: 'SYSTEM-USER' } as UserInfo,
}));

vi.mock('@memberjunction/core', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/core')>()),
    LogError: vi.fn(),
    LogStatus: vi.fn(),
    Metadata: Object.assign(
        class {
            GetEntityObject = getEntityObject;
        },
        { Provider: mockMetadataProvider },
    ),
    RunView: Object.assign(
        class {
            RunView = runView;
        },
        {
            FromMetadataProvider: () => ({ RunView: runView }),
        },
    ),
}));

vi.mock('@memberjunction/notifications', () => ({
    NotificationEngine: {
        Instance: {
            Config: configEngine,
            SendNotification: sendNotification,
        },
    },
}));

vi.mock('@memberjunction/sqlserver-dataprovider', () => ({
    UserCache: {
        Instance: {
            GetSystemUser: () => systemUser,
        },
    },
}));

vi.mock('@memberjunction/core-entities', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/core-entities')>()),
    UserInfoEngine: {
        Instance: {
            NotificationTypes: [
                { ID: '8C4F5A21-7D9E-4B83-A1C6-3E9F2D4B7A01', Name: 'Task Approval Requested' },
                { ID: '027B362D-5D3E-46AC-9BB8-5F7B3903417D', Name: 'Task Assignment' },
                { ID: '70112DCC-44C4-4731-B69C-BCC04B5A7AB7', Name: 'Task Completed' },
            ],
        },
    },
}));

vi.mock('@memberjunction/actions', async (importOriginal) => ({
    ...(await importOriginal<typeof import('@memberjunction/actions')>()),
    ActionEngineServer: {
        Instance: {
            Config: vi.fn(),
            Actions: [],
            RunAction: vi.fn(),
        },
    },
}));

vi.mock('@mj-biz-apps/common-entities', () => ({
    ResolveUserIDForPerson: resolveUserIDForPerson,
    ResolveUserIDsForPeople: resolveUserIDsForPeople,
}));

import {
    handleAssignmentSave,
    handleCommentSave,
    handleDecisionSave,
    handleTaskSave,
    RegisterTaskNotificationSuppressor,
    UnregisterTaskNotificationSuppressor,
} from '../event-handlers/TaskNotificationHandler.js';
import {
    StampTaskActionNotificationsCompleted,
    TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE,
    TASK_ASSIGNMENT_NOTIFICATION_TYPE,
    TASK_BLOCKED_NOTIFICATION_TYPE,
    TASK_COMMENT_NOTIFICATION_TYPE,
    TASK_COMPLETED_NOTIFICATION_TYPE,
} from '../notifications/sendTaskNotifications.js';

const contextUser = { ID: 'CTX-USER' } as UserInfo;

describe('TaskNotificationHandler (Wave 4 Unified Inbox)', () => {
    beforeEach(() => {
        runView.mockReset();
        sendNotification.mockReset().mockResolvedValue({ success: true });
        configEngine.mockReset().mockResolvedValue(undefined);
        getEntityObject.mockReset();
        resolveUserIDForPerson.mockReset().mockImplementation(async (personId: string) =>
            personId === AUTHOR_PERSON_ID ? AUTHOR_USER_ID : USER_ID,
        );
        resolveUserIDsForPeople.mockReset().mockResolvedValue(new Map([[PERSON_ID, USER_ID]]));
        UnregisterTaskNotificationSuppressor('test-custom');
    });

    it('emits Task Approval Requested with linked record context for IsApproval=true tasks', async () => {
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [{ Name: 'Approve JE Batch #42', Priority: 'High', DueAt: '2027-01-10T00:00:00Z', TypeID: TYPE_APPROVAL_ID }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return {
                    Success: true,
                    Results: [{ ID: TYPE_APPROVAL_ID, Name: 'Approval Request', Code: 'APPROVAL_REQUEST', IsApproval: true }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [
                        {
                            EntityID: LINK_ENTITY_ID,
                            Entity: 'MJ_BizApps_Accounting: Journal Entry Batches',
                            RecordID: LINK_RECORD_ID,
                            Description: 'JE-2026-042',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        await handleAssignmentSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                AssigneeEntityID: 'PERSON-ENTITY',
                AssigneeRecordID: PERSON_ID,
                TaskID: TASK_ID,
                RoleID: null,
            },
        } as unknown as BaseEntityEvent);

        expect(sendNotification).toHaveBeenCalledOnce();
        const [params] = sendNotification.mock.calls[0];
        expect(params.typeNameOrId).toBe(TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE);
        expect(params.priority).toBe('High');
        expect(params.needsAction).toBe(true);
        expect(params.resourceRecordId).toBe(TASK_ID);
        expect(params.resourceConfiguration).toMatchObject({
            type: 'task-approval',
            taskId: TASK_ID,
            taskTypeCode: 'APPROVAL_REQUEST',
            linkedEntityName: 'MJ_BizApps_Accounting: Journal Entry Batches',
            linkedRecordId: LINK_RECORD_ID,
        });
        // Zero direct writes!
        expect(getEntityObject).not.toHaveBeenCalled();
    });

    it('continues emitting core Task Assignment for non-approval tasks', async () => {
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [{ Name: 'Prepare Slides', Priority: 'Normal', DueAt: null, TypeID: TYPE_GENERAL_ID }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return {
                    Success: true,
                    Results: [{ ID: TYPE_GENERAL_ID, Name: 'General', Code: 'GENERAL', IsApproval: false }],
                };
            }
            return { Success: true, Results: [] };
        });

        await handleAssignmentSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                AssigneeEntityID: 'PERSON-ENTITY',
                AssigneeRecordID: PERSON_ID,
                TaskID: TASK_ID,
                RoleID: null,
            },
        } as unknown as BaseEntityEvent);

        expect(sendNotification).toHaveBeenCalledOnce();
        expect(sendNotification.mock.calls[0][0].typeNameOrId).toBe(TASK_ASSIGNMENT_NOTIFICATION_TYPE);
    });

    it('suppresses duplicate assignment notifications for tasks linked to Collaboration Spaces', async () => {
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [{ Name: 'Space Draft Approval', Priority: 'High', DueAt: null, TypeID: TYPE_APPROVAL_ID }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return {
                    Success: true,
                    Results: [{ ID: TYPE_APPROVAL_ID, Name: 'Approval Request', Code: 'APPROVAL_REQUEST', IsApproval: true }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Links') {
                return {
                    Success: true,
                    Results: [
                        {
                            EntityID: LINK_ENTITY_ID,
                            Entity: 'MJ_BizApps_Collaboration: Spaces',
                            RecordID: LINK_RECORD_ID,
                            Description: 'Executive Space',
                        },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        await handleAssignmentSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                AssigneeEntityID: 'PERSON-ENTITY',
                AssigneeRecordID: PERSON_ID,
                TaskID: TASK_ID,
                RoleID: null,
            },
        } as unknown as BaseEntityEvent);

        expect(sendNotification).not.toHaveBeenCalled();
    });

    it('supports custom registered suppressor predicates', async () => {
        RegisterTaskNotificationSuppressor('test-custom', (ctx) => ctx.TaskID === TASK_ID);
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [{ Name: 'Suppressed Task', Priority: 'Normal', DueAt: null, TypeID: TYPE_GENERAL_ID }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return {
                    Success: true,
                    Results: [{ ID: TYPE_GENERAL_ID, Name: 'General', Code: 'GENERAL', IsApproval: false }],
                };
            }
            return { Success: true, Results: [] };
        });

        await handleAssignmentSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                AssigneeEntityID: 'PERSON-ENTITY',
                AssigneeRecordID: PERSON_ID,
                TaskID: TASK_ID,
                RoleID: null,
            },
        } as unknown as BaseEntityEvent);

        expect(sendNotification).not.toHaveBeenCalled();
    });

    it('routes Task Blocked through NotificationEngine (zero direct writes)', async () => {
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: [{ AssigneeEntityID: 'PERSON', AssigneeRecordID: PERSON_ID }] };
            }
            return { Success: true, Results: [] };
        });

        await handleTaskSave({
            type: 'save',
            saveSubType: 'update',
            baseEntity: {
                ContextCurrentUser: contextUser,
                ID: TASK_ID,
                Name: 'Deploy Migration',
                Status: 'Blocked',
                BlockedReason: 'Waiting on DBA signoff',
            },
        } as unknown as BaseEntityEvent);

        expect(getEntityObject).not.toHaveBeenCalled();
        expect(sendNotification).toHaveBeenCalledOnce();
        const [params] = sendNotification.mock.calls[0];
        expect(params.typeNameOrId).toBe(TASK_BLOCKED_NOTIFICATION_TYPE);
        expect(params.priority).toBe('High');
        expect(params.needsAction).toBe(true);
        expect(params.message).toContain('Waiting on DBA signoff');
    });

    it('routes Task Comment through NotificationEngine and excludes the author (zero direct writes)', async () => {
        resolveUserIDsForPeople.mockResolvedValue(
            new Map([
                [PERSON_ID, USER_ID],
                [AUTHOR_PERSON_ID, AUTHOR_USER_ID],
            ]),
        );
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return { Success: true, Results: [{ Name: 'Q4 Close Checklist' }] };
            }
            if (p.EntityName === 'MJ_BizApps_Common: People') {
                return { Success: true, Results: [{ FirstName: 'Alex', LastName: 'Reviewer' }] };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return {
                    Success: true,
                    Results: [
                        { AssigneeEntityID: 'PERSON', AssigneeRecordID: PERSON_ID },
                        { AssigneeEntityID: 'PERSON', AssigneeRecordID: AUTHOR_PERSON_ID },
                    ],
                };
            }
            return { Success: true, Results: [] };
        });

        await handleCommentSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                ID: 'COMMENT-1',
                TaskID: TASK_ID,
                PersonID: AUTHOR_PERSON_ID,
                Content: 'Please verify line 4 before posting.',
            },
        } as unknown as BaseEntityEvent);

        expect(getEntityObject).not.toHaveBeenCalled();
        expect(sendNotification).toHaveBeenCalledOnce();
        const [params] = sendNotification.mock.calls[0];
        expect(params.userId).toBe(USER_ID);
        expect(params.typeNameOrId).toBe(TASK_COMMENT_NOTIFICATION_TYPE);
        expect(params.priority).toBe('Normal');
        expect(params.needsAction).toBe(false);
    });

    it('stamps ActionCompletedAt across all open notifications when TaskDecision settles', async () => {
        const saveSpy = vi.fn().mockResolvedValue(true);
        const rows = [
            { ID: 'N-1', ActionCompletedAt: null as Date | null, Save: saveSpy },
            { ID: 'N-2', ActionCompletedAt: null as Date | null, Save: saveSpy },
        ];
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Decision Outcomes') {
                return { Success: true, Results: [{ IsTerminal: true }] };
            }
            if (p.EntityName === 'MJ: User Notifications') {
                return { Success: true, Results: rows };
            }
            return { Success: true, Results: [] };
        });

        await handleDecisionSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                TaskID: TASK_ID,
                OutcomeID: OUTCOME_APPROVED_ID,
            },
        } as unknown as BaseEntityEvent);

        expect(rows[0].ActionCompletedAt).toBeInstanceOf(Date);
        expect(rows[1].ActionCompletedAt).toBeInstanceOf(Date);
        expect(saveSpy).toHaveBeenCalledTimes(2);
    });

    it('stamps ActionCompletedAt and emits Low-priority Task Completed when task completes', async () => {
        const saveSpy = vi.fn().mockResolvedValue(true);
        const openRow = { ID: 'N-OPEN', ActionCompletedAt: null as Date | null, Save: saveSpy };
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ: User Notifications') {
                return { Success: true, Results: [openRow] };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Assignments') {
                return { Success: true, Results: [{ AssigneeEntityID: 'PERSON', AssigneeRecordID: PERSON_ID }] };
            }
            return { Success: true, Results: [] };
        });

        await handleTaskSave({
            type: 'save',
            saveSubType: 'update',
            baseEntity: {
                ContextCurrentUser: contextUser,
                ID: TASK_ID,
                Name: 'Finalize Audit',
                Status: 'Completed',
            },
        } as unknown as BaseEntityEvent);

        expect(openRow.ActionCompletedAt).toBeInstanceOf(Date);
        expect(sendNotification).toHaveBeenCalledOnce();
        const [params] = sendNotification.mock.calls[0];
        expect(params.typeNameOrId).toBe(TASK_COMPLETED_NOTIFICATION_TYPE);
        expect(params.priority).toBe('Low');
        expect(params.needsAction).toBe(false);
    });

    it('falls back to Task Assignment when Task Approval Requested type is not yet seeded', async () => {
        sendNotification
            .mockResolvedValueOnce({ success: false, errors: ['Notification type not found: Task Approval Requested'] })
            .mockResolvedValueOnce({ success: true });

        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Tasks') {
                return {
                    Success: true,
                    Results: [{ Name: 'Approve JE Batch #99', Priority: 'High', DueAt: null, TypeID: TYPE_APPROVAL_ID }],
                };
            }
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Types') {
                return {
                    Success: true,
                    Results: [{ ID: TYPE_APPROVAL_ID, Name: 'Approval Request', Code: 'APPROVAL_REQUEST', IsApproval: true }],
                };
            }
            return { Success: true, Results: [] };
        });

        await handleAssignmentSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                AssigneeEntityID: 'PERSON-ENTITY',
                AssigneeRecordID: PERSON_ID,
                TaskID: TASK_ID,
                RoleID: null,
            },
        } as unknown as BaseEntityEvent);

        expect(sendNotification).toHaveBeenCalledTimes(2);
        expect(sendNotification.mock.calls[0][0].typeNameOrId).toBe(TASK_APPROVAL_REQUESTED_NOTIFICATION_TYPE);
        expect(sendNotification.mock.calls[1][0].typeNameOrId).toBe(TASK_ASSIGNMENT_NOTIFICATION_TYPE);
    });

    it('fails closed on non-terminal TaskDecision outcomes and does not stamp ActionCompletedAt', async () => {
        runView.mockImplementation(async (p: { EntityName: string }) => {
            if (p.EntityName === 'MJ_BizApps_Tasks: Task Decision Outcomes') {
                return { Success: true, Results: [{ IsTerminal: false }] };
            }
            return { Success: true, Results: [] };
        });

        await handleDecisionSave({
            type: 'save',
            saveSubType: 'create',
            baseEntity: {
                ContextCurrentUser: contextUser,
                TaskID: TASK_ID,
                OutcomeID: OUTCOME_APPROVED_ID,
            },
        } as unknown as BaseEntityEvent);

        expect(runView.mock.calls.some(([p]) => (p as { EntityName: string }).EntityName === 'MJ: User Notifications')).toBe(
            false,
        );
    });

    it('StampTaskActionNotificationsCompleted safely no-ops when host lacks ActionCompletedAt column', async () => {
        const legacyProvider = {
            EntityByName: () => ({ ID: 'E-NOTIF', Name: 'MJ: User Notifications', Fields: [{ Name: 'ID' }] }),
            Entities: [],
        };
        const count = await StampTaskActionNotificationsCompleted(TASK_ID, contextUser, legacyProvider as never);
        expect(count).toBe(0);
        expect(runView).not.toHaveBeenCalled();
    });
});
