import { Metadata } from '@memberjunction/core';
import type { ActionResultSimple, RunActionParams } from '@memberjunction/actions-base';
import { BaseAction } from '@memberjunction/actions';
import { IsValidUUID, RegisterClass } from '@memberjunction/global';
import {
    MeetingTaskSuggestionService,
    type TaskUpdateSourceKind,
} from '../meetings/MeetingTaskSuggestionService.js';
import {
    checkTypedPolicyGuard,
    failResult,
    getStringParam,
    MEETINGS_ENTITY,
    setOutputParam,
    successResult,
    TASKS_ENTITY,
} from './action-helpers.js';

const VALID_SOURCES = new Set<TaskUpdateSourceKind>(['Meeting', 'Email', 'SMS', 'Conversation']);

/**
 * Extracts task update proposals (completion, due-date, priority) from a meeting transcript,
 * inbound email, SMS message, or conversation turn, checks completion evidence (subtasks,
 * dependencies, linked GitHub PRs/Issues), and creates grouped `MJ: Field Suggestions` (Phase T3).
 */
@RegisterClass(BaseAction, 'ProposeTaskUpdatesFromTextAction')
export class ProposeTaskUpdatesFromTextAction extends BaseAction {
    public static override readonly AuthorizesCaller = true;

    protected override async InternalRunAction(params: RunActionParams): Promise<ActionResultSimple> {
        const user = params.ContextUser;
        if (!user) return failResult('PERMISSION_DENIED', 'ContextUser is required.', params);

        const text = getStringParam(params, 'Text', 'TranscriptText');
        if (!text) {
            return failResult('VALIDATION_ERROR', 'Text is required.', params);
        }

        const rawSource = (getStringParam(params, 'SourceKind') ?? 'Meeting') as TaskUpdateSourceKind;
        if (!VALID_SOURCES.has(rawSource)) {
            return failResult(
                'VALIDATION_ERROR',
                "SourceKind must be one of 'Meeting', 'Email', 'SMS', or 'Conversation'.",
                params,
            );
        }

        const evidenceEntityName = getStringParam(params, 'EvidenceEntityName') ?? MEETINGS_ENTITY;
        const evidenceRecordID = getStringParam(params, 'EvidenceRecordID', 'MeetingID');
        if (!evidenceRecordID || !IsValidUUID(evidenceRecordID)) {
            return failResult('VALIDATION_ERROR', 'A valid EvidenceRecordID (or MeetingID) UUID is required.', params);
        }

        const readGuard = await checkTypedPolicyGuard({
            params,
            entityName: TASKS_ENTITY,
            operation: 'Read',
        });
        if (!readGuard.Allowed) return readGuard.Failure;

        try {
            const service = new MeetingTaskSuggestionService(Metadata.Provider);
            const result = await service.ProcessTaskUpdatesFromText(
                {
                    SourceKind: rawSource,
                    Text: text,
                    Evidence: {
                        EvidenceEntityName: evidenceEntityName,
                        EvidenceRecordID: evidenceRecordID,
                        EvidencePassageRef: getStringParam(params, 'EvidencePassageRef'),
                    },
                },
                user,
            );

            setOutputParam(params, 'SuggestionGroupID', result.SuggestionGroupID);
            setOutputParam(params, 'Result', JSON.stringify(result));
            setOutputParam(params, 'Summary', result.Summary);
            return successResult(result.Summary, params);
        } catch (err) {
            return failResult('ERROR', err instanceof Error ? err.message : String(err), params);
        }
    }
}
