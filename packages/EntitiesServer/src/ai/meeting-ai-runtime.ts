import { BaseEntity, LogError, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import {
    AI_PROMPTS_ENTITY,
    parseJsonFenceOrObject,
    registerMeetingAIPromptExecutor,
    type ExecutedMeetingPromptResult,
} from '@mj-biz-apps/tasks-core';

const dynamicImport = (specifier: string): Promise<Record<string, unknown>> =>
    import(/* webpackIgnore: true */ specifier) as Promise<Record<string, unknown>>;

/**
 * Server-side AI prompt executor for `MeetingNotesService` and `MeetingAgendaService`:
 * loads the `MJ: AI Prompts` entity for `promptId`, configures `AIEngine`, and runs `AIPromptRunner.ExecutePrompt`.
 * Throws when the prompt is inactive or execution fails so callers never silently save un-run AI results.
 */
export async function executeServerMeetingAIPrompt(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    provider: IMetadataProvider,
    promptId: string,
    data: Record<string, unknown>,
    contextUser: UserInfo,
): Promise<ExecutedMeetingPromptResult> {
    const promptEntity = await provider.GetEntityObject<
        BaseEntity & {
            ID: string;
            Name: string;
            Status: string;
            Load: (id: string) => Promise<boolean>;
        }
    >(AI_PROMPTS_ENTITY, contextUser);
    if (!(await promptEntity.Load(promptId)) || promptEntity.Status !== 'Active') {
        throw new Error(`AI prompt ${promptId} was not found or is not Active.`);
    }

    const [aiEngineMod, aiPromptsMod, aiCorePlusMod] = await Promise.all([
        dynamicImport('@memberjunction/aiengine'),
        dynamicImport('@memberjunction/ai-prompts'),
        dynamicImport('@memberjunction/ai-core-plus'),
    ]);

    const AIEngine = aiEngineMod.AIEngine as {
        Instance: { Config: (forceRefresh?: boolean, contextUser?: UserInfo, provider?: IMetadataProvider) => Promise<void> };
    };
    const AIPromptRunner = aiPromptsMod.AIPromptRunner as new () => {
        ExecutePrompt: (params: Record<string, unknown>) => Promise<{
            success?: boolean;
            errorMessage?: string | null;
            result?: unknown;
            rawResult?: string | null;
            promptRun?: { ID?: string | null } | null;
        }>;
    };
    const AIPromptParams = aiCorePlusMod.AIPromptParams as new () => Record<string, unknown>;

    await AIEngine.Instance.Config(false, contextUser, provider);
    const params = new AIPromptParams();
    params.prompt = promptEntity;
    params.data = data;
    params.contextUser = contextUser;

    const runner = new AIPromptRunner();
    const runResult = await runner.ExecutePrompt(params);
    if (!runResult?.success) {
        const reason = runResult?.errorMessage ?? `AI prompt execution failed for "${promptEntity.Name}".`;
        LogError(`MeetingAI: ${reason}`);
        throw new Error(reason);
    }

    const parsed = parseJsonFenceOrObject(runResult.result ?? runResult.rawResult);
    if (!parsed) {
        throw new Error(`AI prompt "${promptEntity.Name}" did not return valid JSON output.`);
    }

    return {
        parsed,
        promptRunId: runResult.promptRun?.ID ?? null,
    };
}

/** Registers the server-side AI prompt executor for `MeetingNotesService` and `MeetingAgendaService`. */
export function registerMeetingServerAIRuntime(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    registerMeetingAIPromptExecutor(executeServerMeetingAIPrompt);
}
