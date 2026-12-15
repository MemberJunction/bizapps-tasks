import { LogError, Metadata, RunView, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import type { MJAIAgentUserPolicyEntity, MJFieldSuggestionEntity } from '@memberjunction/core-entities';
import { ActionEngineServer } from '@memberjunction/actions';
import { EscapeSQLString, IsValidUUID, NormalizeUUID, UUIDsEqual } from '@memberjunction/global';
import {
    CORE_TRANSCRIPT_SEGMENT_ENTITY,
    TasksLimitsResolver,
    entityFailure,
    personIdForUser,
    type TaskSimilarityCandidate,
} from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    MEETINGS_ENTITY,
    TASK_ASSIGNMENTS_ENTITY,
    TASK_DEPENDENCIES_ENTITY,
    TASK_LINKS_ENTITY,
    TASKS_ENTITY,
} from '../custom/action-helpers.js';

export const FIELD_SUGGESTIONS_ENTITY = 'MJ: Field Suggestions';
export const GITHUB_PR_TASKS_ENTITY = 'MJ_BizApps_Tasks_GitHub: Git Hub Pull Request Tasks';
export const GITHUB_ISSUE_TASKS_ENTITY = 'MJ_BizApps_Tasks_GitHub: Git Hub Issue Tasks';
export const GITHUB_SYNC_ACTION_NAME = 'Sync GitHub Repository Tasks';
export function getDefaultGitHubSyncStaleMs(): number {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    return TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.GitHubSyncStaleMs;
}

export type TaskUpdateSourceKind = 'Meeting' | 'Email' | 'SMS' | 'Conversation';
export type SuggestedTaskFieldName = 'Status' | 'DueAt' | 'Priority';
export type TaskSuggestionChangeType = 'Complete' | 'Status' | 'DueDate' | 'Priority';
export type CompletionEvidenceVerdict = 'Supported' | 'Contradicted' | 'Missing';

export interface TaskUpdateEvidenceRef {
    /** Polymorphic target entity name (e.g. 'MJ_BizApps_Tasks: Meetings', 'MJ: Transcript Segments', 'MJ: Conversations'). */
    EvidenceEntityName: string;
    /** Target record UUID governed by its own RLS so unauthorized readers never see private meeting passages. */
    EvidenceRecordID: string;
    /** Opaque locator (e.g. 't=00:14:22-00:15:08' or 'line=4'). NEVER raw private meeting text. */
    EvidencePassageRef: string | null;
}

export interface ExtractedTaskFieldUpdate {
    TaskID: string;
    TaskName: string;
    FieldName: SuggestedTaskFieldName;
    ChangeType: TaskSuggestionChangeType;
    ProposedValue: string;
    Confidence: number;
    /** Opaque locator (`t=...` or `line=N`) safe to store on FieldSuggestion.EvidencePassageRef. */
    PassageRef: string;
    /** Optional matched `MJ: Transcript Segments` ID when extracted from a normalized transcript. */
    TranscriptSegmentID: string | null;
}

export interface CompletionEvidenceCheckResult {
    Verdict: CompletionEvidenceVerdict;
    Contradictions: string[];
    SupportingSignals: string[];
    RefreshedGitHubRepositories: string[];
}

export interface TaskSuggestionOutcomeItem {
    TaskID: string;
    TaskName: string;
    FieldName: SuggestedTaskFieldName;
    ChangeType: TaskSuggestionChangeType;
    ProposedValue: string;
    Confidence: number;
    IsOwnTask: boolean;
    Disposition: 'AutoApplied' | 'Suggested' | 'Contradicted';
    SuggestionID: string | null;
    SuggestionGroupID: string;
    EvidencePassageRef: string | null;
    Reason: string;
    Contradictions: string[];
}

export interface ProcessTaskUpdatesInput {
    SourceKind: TaskUpdateSourceKind;
    Text: string;
    Evidence: TaskUpdateEvidenceRef;
    /** Optional normalized transcript segments for exact `TranscriptSegmentID` & `t=HH:MM:SS-HH:MM:SS` citations. */
    TranscriptSegments?: ReadonlyArray<{ ID: string; StartMs: number; EndMs: number; Text: string }>;
    /** Optional pre-loaded task candidates; when omitted, loads caller's visible open/recent tasks. */
    TaskCandidates?: ReadonlyArray<TaskSimilarityCandidate>;
    /** Optional Agent User Policy used to evaluate D9 auto-apply (defaults to null -> auto-apply OFF). */
    AgentUserPolicy?: MJAIAgentUserPolicyEntity | null;
    /** Reference clock for relative date phrases like "move X to Friday". Defaults to `new Date()`. */
    ReferenceDate?: Date;
    /** Optional stale threshold (ms) for GitHub `LastSyncedAt` refresh. Default 15 minutes. */
    GitHubSyncStaleMs?: number;
}

export interface ProcessTaskUpdatesResult {
    SuggestionGroupID: string;
    AutoApplied: TaskSuggestionOutcomeItem[];
    Suggested: TaskSuggestionOutcomeItem[];
    Contradicted: TaskSuggestionOutcomeItem[];
    Summary: string;
}

export type RefreshGitHubRepoFn = (repositoryId: string, contextUser: UserInfo) => Promise<boolean>;

interface RawSubtaskRow {
    ID: string;
    Name: string;
    Status: string;
}

interface RawGitHubPRRow {
    ID: string;
    Number: number | null;
    State: 'open' | 'closed' | 'merged';
    MergedAt: Date | string | null;
    RepositoryID: string | null;
    LastSyncedAt: Date | string | null;
}

interface RawGitHubIssueRow {
    ID: string;
    Number: number | null;
    State: 'open' | 'closed';
    RepositoryID: string | null;
    LastSyncedAt: Date | string | null;
}

const WEEKDAY_INDEX: Record<string, number> = {
    sunday: 0,
    monday: 1,
    tuesday: 2,
    wednesday: 3,
    thursday: 4,
    friday: 5,
    saturday: 6,
};

const STOP_WORDS = new Set([
    'the', 'and', 'for', 'with', 'that', 'this', 'from', 'have', 'been', 'will', 'would',
    'task', 'item', 'please', 'done', 'finished', 'completed', 'complete', 'move', 'push',
    'reschedule', 'update', 'mark', 'change', 'priority', 'high', 'critical', 'medium', 'low',
    'friday', 'monday', 'tuesday', 'wednesday', 'thursday', 'saturday', 'sunday', 'next', 'tomorrow',
]);

function tokenizeSignificant(text: string): string[] {
    return text
        .toLowerCase()
        .split(/[^a-z0-9]+/)
        .filter((t) => t.length >= 2 && !STOP_WORDS.has(t));
}

function scoreTaskMentionInLine(line: string, task: TaskSimilarityCandidate): number {
    const lineLower = line.toLowerCase();
    const taskNameLower = task.Name.trim().toLowerCase();
    if (!taskNameLower) return 0;

    // Exact task title substring match is highest confidence
    if (taskNameLower.length >= 4 && lineLower.includes(taskNameLower)) {
        return 0.94;
    }

    const taskTokens = tokenizeSignificant(task.Name);
    if (taskTokens.length === 0) return 0;
    const lineTokenSet = new Set(tokenizeSignificant(line));
    let matched = 0;
    for (const tok of taskTokens) {
        if (lineTokenSet.has(tok)) matched += 1;
    }
    const coverage = matched / taskTokens.length;
    if (matched >= 2 && coverage >= 0.6) {
        return Math.min(0.92, 0.72 + coverage * 0.2);
    }
    if (taskTokens.length === 1 && matched === 1 && taskTokens[0].length >= 4) {
        return 0.85;
    }
    return 0;
}

function resolveDatePhrase(phrase: string, referenceDate: Date): string | null {
    const clean = phrase.trim().toLowerCase();
    const isoMatch = /\b(\d{4}-\d{2}-\d{2})\b/.exec(clean);
    if (isoMatch) {
        return `${isoMatch[1]}T17:00:00.000Z`;
    }
    if (/\btomorrow\b/.test(clean)) {
        const d = new Date(referenceDate.getTime() + 24 * 60 * 60 * 1000);
        return `${d.toISOString().slice(0, 10)}T17:00:00.000Z`;
    }
    for (const [dayName, targetDow] of Object.entries(WEEKDAY_INDEX)) {
        if (new RegExp(`\\b(?:next\\s+)?${dayName}\\b`, 'i').test(clean)) {
            const currentDow = referenceDate.getUTCDay();
            let delta = (targetDow - currentDow + 7) % 7;
            if (delta === 0) delta = 7;
            if (new RegExp(`\\bnext\\s+${dayName}\\b`, 'i').test(clean) && delta < 7) {
                delta += 7;
            }
            const d = new Date(referenceDate.getTime() + delta * 24 * 60 * 60 * 1000);
            return `${d.toISOString().slice(0, 10)}T17:00:00.000Z`;
        }
    }
    return null;
}

function formatMs(ms: number): string {
    const sec = Math.max(0, Math.floor(ms / 1000));
    const h = Math.floor(sec / 3600);
    const m = Math.floor((sec % 3600) / 60);
    const s = sec % 60;
    const pad = (n: number): string => String(n).padStart(2, '0');
    return `${pad(h)}:${pad(m)}:${pad(s)}`;
}

/**
 * Pure deterministic extractor that scans meeting transcripts, inbound emails, SMS messages,
 * or conversation turns for field update claims on existing visible tasks (Phase T3).
 *
 * Emits ONLY opaque passage locators (`t=HH:MM:SS-HH:MM:SS` or `line=N`) so private meeting
 * prose is never copied into Field Suggestion fields visible to unauthorized readers.
 */
export function ExtractTaskUpdateProposalsFromText(
    text: string,
    tasks: ReadonlyArray<TaskSimilarityCandidate>,
    options: {
        referenceDate?: Date;
        segments?: ReadonlyArray<{ ID: string; StartMs: number; EndMs: number; Text: string }>;
    } = {},
): ExtractedTaskFieldUpdate[] {
    if (!text.trim() || tasks.length === 0) return [];
    const refDate = options.referenceDate ?? new Date();
    const segments = options.segments ?? [];
    const lines = text.split(/\r?\n/);
    const proposals: ExtractedTaskFieldUpdate[] = [];
    const seenKeys = new Set<string>();

    const completionRe = /\b(?:finished|completed|done\s+with|wrapped\s+up|shipped|closed|is\s+done|is\s+complete(?:d)?)\b/i;
    const dueDateRe = /\b(?:move|push|reschedule|delay|set\s+due(?:\s+date)?|due(?:\s+date)?(?:\s+is|\s+to)?)\b/i;
    const priorityRe = /\b(?:escalate|bump|mark|set|raise|lower)\b.*\b(critical|high|medium|low)\b(?:\s+priority)?/i;

    const findSegment = (lineText: string): { ID: string; StartMs: number; EndMs: number } | null => {
        if (segments.length === 0) return null;
        const prefixChars = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.TranscriptSegmentMatchPrefixChars;
        const needle = lineText.trim().toLowerCase().slice(0, prefixChars);
        if (!needle) return null;
        for (const seg of segments) {
            if ((seg.Text ?? '').toLowerCase().includes(needle)) {
                return seg;
            }
        }
        return null;
    };

    for (let idx = 0; idx < lines.length; idx += 1) {
        const line = lines[idx].trim();
        if (!line) continue;

        const hasCompletion = completionRe.test(line);
        const hasDueDate = dueDateRe.test(line);
        const priorityMatch = priorityRe.exec(line);
        if (!hasCompletion && !hasDueDate && !priorityMatch) continue;

        // Pick best-matching existing task mentioned on this line
        let bestTask: TaskSimilarityCandidate | null = null;
        let bestScore = 0;
        for (const task of tasks) {
            const score = scoreTaskMentionInLine(line, task);
            if (score > bestScore) {
                bestScore = score;
                bestTask = task;
            }
        }
        if (!bestTask || bestScore < 0.7) continue;

        const matchedSeg = findSegment(line);
        const passageRef = matchedSeg
            ? `t=${formatMs(matchedSeg.StartMs)}-${formatMs(matchedSeg.EndMs)}`
            : `line=${idx + 1}`;

        if (hasCompletion && bestTask.Status !== 'Completed' && bestTask.Status !== 'Cancelled') {
            const key = `${NormalizeUUID(bestTask.ID)}|Status|Completed`;
            if (!seenKeys.has(key)) {
                seenKeys.add(key);
                proposals.push({
                    TaskID: bestTask.ID,
                    TaskName: bestTask.Name,
                    FieldName: 'Status',
                    ChangeType: 'Complete',
                    ProposedValue: 'Completed',
                    Confidence: bestScore,
                    PassageRef: passageRef,
                    TranscriptSegmentID: matchedSeg?.ID ?? null,
                });
            }
        }

        if (hasDueDate) {
            const resolvedIso = resolveDatePhrase(line, refDate);
            if (resolvedIso) {
                const key = `${NormalizeUUID(bestTask.ID)}|DueAt|${resolvedIso}`;
                if (!seenKeys.has(key)) {
                    seenKeys.add(key);
                    proposals.push({
                        TaskID: bestTask.ID,
                        TaskName: bestTask.Name,
                        FieldName: 'DueAt',
                        ChangeType: 'DueDate',
                        ProposedValue: resolvedIso,
                        Confidence: bestScore,
                        PassageRef: passageRef,
                        TranscriptSegmentID: matchedSeg?.ID ?? null,
                    });
                }
            }
        }

        if (priorityMatch) {
            const rawPrio = priorityMatch[1].toLowerCase();
            const canonical =
                rawPrio === 'critical'
                    ? 'Critical'
                    : rawPrio === 'high'
                      ? 'High'
                      : rawPrio === 'medium'
                        ? 'Medium'
                        : 'Low';
            const key = `${NormalizeUUID(bestTask.ID)}|Priority|${canonical}`;
            if (!seenKeys.has(key)) {
                seenKeys.add(key);
                proposals.push({
                    TaskID: bestTask.ID,
                    TaskName: bestTask.Name,
                    FieldName: 'Priority',
                    ChangeType: 'Priority',
                    ProposedValue: canonical,
                    Confidence: bestScore,
                    PassageRef: passageRef,
                    TranscriptSegmentID: matchedSeg?.ID ?? null,
                });
            }
        }
    }

    return proposals;
}

/**
 * Evaluates whether a user's `MJAIAgentUserPolicyEntity` authorizes auto-applying a field suggestion
 * on their own task (D9: default OFF — requires explicit `AutoApplyOwnTaskSuggestions = true`,
 * confidence >= threshold, and an allowed change-type rule).
 */
export function EvaluateTaskSuggestionAutoApply(
    policy: MJAIAgentUserPolicyEntity | null | undefined,
    isOwnTask: boolean,
    confidence: number,
    changeType: TaskSuggestionChangeType,
    entityName: string = TASKS_ENTITY,
): { allowed: boolean; reason: string } {
    if (!isOwnTask) {
        return { allowed: false, reason: 'Other people’s tasks always become pending suggestions, never auto-applied.' };
    }
    if (!policy || !policy.AutoApplyOwnTaskSuggestions) {
        return { allowed: false, reason: 'Auto-apply is disabled by default (D9); created pending field suggestion.' };
    }
    const baseThreshold = typeof policy.AutoApplyConfidenceThreshold === 'number'
        ? policy.AutoApplyConfidenceThreshold
        : 0.9;
    const rules = policy.AutoApplyAllowedChangeTypesObject ?? [];
    if (rules.length > 0) {
        const matchedRule = rules.find(
            (r) =>
                r.changeType?.trim().toLowerCase() === changeType.toLowerCase() ||
                r.changeType?.trim() === '*',
        );
        if (!matchedRule) {
            return { allowed: false, reason: `Change type '${changeType}' is not enabled in AutoApplyAllowedChangeTypes.` };
        }
        if (matchedRule.entityNames && matchedRule.entityNames.length > 0) {
            const matchesEntity = matchedRule.entityNames.some(
                (pattern) =>
                    pattern.trim() === '*' ||
                    pattern.trim().toLowerCase() === entityName.toLowerCase(),
            );
            if (!matchesEntity) {
                return { allowed: false, reason: `Entity '${entityName}' is not permitted by the auto-apply rule.` };
            }
        }
        const effectiveThreshold =
            typeof matchedRule.minConfidence === 'number' ? matchedRule.minConfidence : baseThreshold;
        if (confidence < effectiveThreshold) {
            return {
                allowed: false,
                reason: `Confidence ${confidence.toFixed(2)} is below threshold ${effectiveThreshold.toFixed(2)}.`,
            };
        }
        return { allowed: true, reason: `Auto-apply authorized for '${changeType}' at confidence ${confidence.toFixed(2)}.` };
    }

    if (confidence < baseThreshold) {
        return {
            allowed: false,
            reason: `Confidence ${confidence.toFixed(2)} is below threshold ${baseThreshold.toFixed(2)}.`,
        };
    }
    return { allowed: true, reason: `Auto-apply authorized for own task at confidence ${confidence.toFixed(2)}.` };
}

/**
 * Phase T3 Self-Maintaining Tasks service:
 * - Extracts field update proposals from meetings, emails, SMS, or conversations.
 * - Verifies completion claims against caller-visible subtasks, dependencies, and linked GitHub
 *   Issues/PRs (refreshing stale GitHub syncs via `TasksGitHub.SyncRepositoryTasks` before deciding).
 * - Creates grouped `MJ: Field Suggestions` rows carrying reference-only evidence (`EvidenceEntityID`,
 *   `EvidenceRecordID`, opaque `EvidencePassageRef`) so private meeting text never leaks across RLS.
 * - Auto-applies own-task changes ONLY when D9 policy allows AND evidence supports, recording
 *   `PreviousValue` so undo cleanly restores the prior value.
 */
export class MeetingTaskSuggestionService {
    constructor(
        private readonly provider: IMetadataProvider = Metadata.Provider,
        private readonly refreshGitHubRepoFn?: RefreshGitHubRepoFn,
        private readonly nowProvider: () => Date = () => new Date(),
    ) {}

    /**
     * Checks caller-visible evidence before closing a task (`Status = 'Completed'`):
     * 1. Incomplete child subtasks (`ParentID = taskId`).
     * 2. Incomplete blocking dependencies (`TaskDependencies`).
     * 3. Linked GitHub Pull Request / Issue subtype rows in `bizapps-tasks-github`, refreshing stale
     *    repositories (`LastSyncedAt` older than `staleMs`) through `Sync GitHub Repository Tasks`.
     */
    public async VerifyTaskCompletionEvidence(
        taskId: string,
        contextUser: UserInfo,
        staleMs: number = getDefaultGitHubSyncStaleMs(),
    ): Promise<CompletionEvidenceCheckResult> {
        const contradictions: string[] = [];
        const supportingSignals: string[] = [];
        const refreshedRepos: string[] = [];
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const safeTaskId = EscapeSQLString(taskId);

        // 1. Check caller-visible child subtasks
        const childRes = await rv.RunView<RawSubtaskRow>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `ParentID = '${safeTaskId}'`,
                Fields: ['ID', 'Name', 'Status'],
                MaxRows: limits.ResourceGuards.StandardBatchMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const childTasks = childRes.Success ? (childRes.Results ?? []) : [];
        for (const child of childTasks) {
            if (child.Status !== 'Completed' && child.Status !== 'Cancelled') {
                contradictions.push(`Child subtask "${child.Name}" is still ${child.Status}.`);
            }
        }
        if (childTasks.length > 0 && contradictions.length === 0) {
            supportingSignals.push(`All ${childTasks.length} child subtask(s) are already completed.`);
        }

        // 2. Check caller-visible blocking dependencies
        const depsRes = await rv.RunView<{ DependsOnTaskID: string }>(
            {
                EntityName: TASK_DEPENDENCIES_ENTITY,
                ExtraFilter: `TaskID = '${safeTaskId}'`,
                Fields: ['DependsOnTaskID'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const depIds = (depsRes.Success ? (depsRes.Results ?? []) : [])
            .map((d) => d.DependsOnTaskID)
            .filter((id) => IsValidUUID(id));
        if (depIds.length > 0) {
            const depTasksRes = await rv.RunView<RawSubtaskRow>(
                {
                    EntityName: TASKS_ENTITY,
                    ExtraFilter: `ID IN (${depIds.map((id) => `'${EscapeSQLString(id)}'`).join(', ')})`,
                    Fields: ['ID', 'Name', 'Status'],
                    MaxRows: depIds.length,
                    ResultType: 'simple',
                },
                contextUser,
            );
            for (const dep of depTasksRes.Success ? (depTasksRes.Results ?? []) : []) {
                if (dep.Status !== 'Completed' && dep.Status !== 'Cancelled') {
                    contradictions.push(`Blocking dependency "${dep.Name}" is still ${dep.Status}.`);
                }
            }
        }

        // 3. Check linked GitHub PR / Issue rows (when bizapps-tasks-github is installed)
        const entities = this.provider.Entities ?? [];
        const hasGitHubPR = entities.some((e) => e.Name.toLowerCase() === GITHUB_PR_TASKS_ENTITY.toLowerCase());
        const hasGitHubIssue = entities.some((e) => e.Name.toLowerCase() === GITHUB_ISSUE_TASKS_ENTITY.toLowerCase());

        if (hasGitHubPR || hasGitHubIssue) {
            // Collect taskId plus any linked task IDs from TaskLinks (e.g. a Task linked to a GitHub PR task)
            const candidateIds = new Set<string>([taskId]);
            const linksRes = await rv.RunView<{ RecordID: string }>(
                {
                    EntityName: TASK_LINKS_ENTITY,
                    ExtraFilter: `TaskID = '${safeTaskId}'`,
                    Fields: ['RecordID'],
                    MaxRows: limits.ResourceGuards.StandardListMaxRows,
                    ResultType: 'simple',
                },
                contextUser,
            );
            for (const l of linksRes.Success ? (linksRes.Results ?? []) : []) {
                if (IsValidUUID(l.RecordID)) candidateIds.add(l.RecordID);
            }
            const inIds = Array.from(candidateIds)
                .map((id) => `'${EscapeSQLString(id)}'`)
                .join(', ');

            const checkAndRefreshIfStale = async (
                rows: ReadonlyArray<{ RepositoryID: string | null; LastSyncedAt: Date | string | null }>,
            ): Promise<boolean> => {
                const nowMs = this.nowProvider().getTime();
                const staleRepoIds = new Set<string>();
                for (const row of rows) {
                    if (!row.RepositoryID || !IsValidUUID(row.RepositoryID)) continue;
                    const syncedMs = row.LastSyncedAt ? new Date(row.LastSyncedAt).getTime() : 0;
                    if (!syncedMs || Number.isNaN(syncedMs) || nowMs - syncedMs > staleMs) {
                        staleRepoIds.add(row.RepositoryID);
                    }
                }
                let refreshedAny = false;
                for (const repoId of staleRepoIds) {
                    const ok = await this.refreshGitHubRepository(repoId, contextUser);
                    if (ok) {
                        refreshedRepos.push(repoId);
                        refreshedAny = true;
                    }
                }
                return refreshedAny;
            };

            if (hasGitHubPR) {
                const loadPRs = () =>
                    rv.RunView<RawGitHubPRRow>(
                        {
                            EntityName: GITHUB_PR_TASKS_ENTITY,
                            ExtraFilter: `ID IN (${inIds})`,
                            Fields: ['ID', 'Number', 'State', 'MergedAt', 'RepositoryID', 'LastSyncedAt'],
                            MaxRows: limits.ResourceGuards.StandardListMaxRows,
                            ResultType: 'simple',
                        },
                        contextUser,
                    );
                let prRes = await loadPRs();
                let prs = prRes.Success ? (prRes.Results ?? []) : [];
                if (prs.length > 0 && (await checkAndRefreshIfStale(prs))) {
                    prRes = await loadPRs();
                    prs = prRes.Success ? (prRes.Results ?? []) : [];
                }
                for (const pr of prs) {
                    const label = pr.Number != null ? `GitHub PR #${pr.Number}` : `GitHub PR (${pr.ID})`;
                    if (pr.State === 'open') {
                        contradictions.push(`Linked ${label} is still open.`);
                    } else if (pr.State === 'merged' || pr.MergedAt) {
                        supportingSignals.push(`Linked ${label} is merged.`);
                    } else {
                        supportingSignals.push(`Linked ${label} is closed.`);
                    }
                }
            }

            if (hasGitHubIssue) {
                const loadIssues = () =>
                    rv.RunView<RawGitHubIssueRow>(
                        {
                            EntityName: GITHUB_ISSUE_TASKS_ENTITY,
                            ExtraFilter: `ID IN (${inIds})`,
                            Fields: ['ID', 'Number', 'State', 'RepositoryID', 'LastSyncedAt'],
                            MaxRows: limits.ResourceGuards.StandardListMaxRows,
                            ResultType: 'simple',
                        },
                        contextUser,
                    );
                let issueRes = await loadIssues();
                let issues = issueRes.Success ? (issueRes.Results ?? []) : [];
                if (issues.length > 0 && (await checkAndRefreshIfStale(issues))) {
                    issueRes = await loadIssues();
                    issues = issueRes.Success ? (issueRes.Results ?? []) : [];
                }
                for (const issue of issues) {
                    const label = issue.Number != null ? `GitHub Issue #${issue.Number}` : `GitHub Issue (${issue.ID})`;
                    if (issue.State === 'open') {
                        contradictions.push(`Linked ${label} is still open.`);
                    } else {
                        supportingSignals.push(`Linked ${label} is closed.`);
                    }
                }
            }
        }

        if (contradictions.length > 0) {
            return {
                Verdict: 'Contradicted',
                Contradictions: contradictions,
                SupportingSignals: supportingSignals,
                RefreshedGitHubRepositories: refreshedRepos,
            };
        }
        if (supportingSignals.length > 0) {
            return {
                Verdict: 'Supported',
                Contradictions: [],
                SupportingSignals: supportingSignals,
                RefreshedGitHubRepositories: refreshedRepos,
            };
        }
        return {
            Verdict: 'Missing',
            Contradictions: [],
            SupportingSignals: [],
            RefreshedGitHubRepositories: refreshedRepos,
        };
    }

    /**
     * Extracts task update proposals from text, checks completion evidence, evaluates D9 auto-apply
     * policy, and persists grouped `MJ: Field Suggestions` (auto-applying own tasks only when policy
     * permits and evidence does not contradict or lack backing).
     */
    public async ProcessTaskUpdatesFromText(
        input: ProcessTaskUpdatesInput,
        contextUser: UserInfo,
    ): Promise<ProcessTaskUpdatesResult> {
        const suggestionGroupId = globalThis.crypto.randomUUID();
        const tasks = input.TaskCandidates ?? (await this.loadVisibleTasks(contextUser));
        const proposals = ExtractTaskUpdateProposalsFromText(input.Text, tasks, {
            referenceDate: input.ReferenceDate ?? this.nowProvider(),
            segments: input.TranscriptSegments,
        });

        const autoApplied: TaskSuggestionOutcomeItem[] = [];
        const suggested: TaskSuggestionOutcomeItem[] = [];
        const contradicted: TaskSuggestionOutcomeItem[] = [];

        if (proposals.length === 0) {
            return {
                SuggestionGroupID: suggestionGroupId,
                AutoApplied: autoApplied,
                Suggested: suggested,
                Contradicted: contradicted,
                Summary: 'No existing task updates were identified.',
            };
        }

        const callerPersonId = await personIdForUser(this.provider, contextUser);
        const entities = this.provider.Entities ?? [];
        const tasksEntityId = entities.find((e) => e.Name.toLowerCase() === TASKS_ENTITY.toLowerCase())?.ID ?? null;
        const segmentEntityId =
            entities.find((e) => e.Name.toLowerCase() === CORE_TRANSCRIPT_SEGMENT_ENTITY.toLowerCase())?.ID ?? null;
        const defaultEvidenceEntityId =
            entities.find((e) => e.Name.toLowerCase() === input.Evidence.EvidenceEntityName.toLowerCase())?.ID ??
            entities.find((e) => e.Name.toLowerCase() === MEETINGS_ENTITY.toLowerCase())?.ID ??
            null;

        if (!tasksEntityId) {
            throw new Error(`Entity metadata for '${TASKS_ENTITY}' could not be resolved.`);
        }

        for (const proposal of proposals) {
            const isOwnTask = await this.isCallerOwnTask(proposal.TaskID, callerPersonId, contextUser);
            const evidenceEntityId =
                proposal.TranscriptSegmentID && segmentEntityId ? segmentEntityId : defaultEvidenceEntityId;
            const evidenceRecordId =
                proposal.TranscriptSegmentID && segmentEntityId
                    ? proposal.TranscriptSegmentID
                    : input.Evidence.EvidenceRecordID;
            const passageRef = proposal.PassageRef || input.Evidence.EvidencePassageRef;

            // Evidence check before closing any task
            let evidenceCheck: CompletionEvidenceCheckResult | null = null;
            if (proposal.FieldName === 'Status' && proposal.ProposedValue === 'Completed') {
                evidenceCheck = await this.VerifyTaskCompletionEvidence(
                    proposal.TaskID,
                    contextUser,
                    input.GitHubSyncStaleMs ?? getDefaultGitHubSyncStaleMs(),
                );
                if (evidenceCheck.Verdict === 'Contradicted') {
                    contradicted.push({
                        TaskID: proposal.TaskID,
                        TaskName: proposal.TaskName,
                        FieldName: proposal.FieldName,
                        ChangeType: proposal.ChangeType,
                        ProposedValue: proposal.ProposedValue,
                        Confidence: proposal.Confidence,
                        IsOwnTask: isOwnTask,
                        Disposition: 'Contradicted',
                        SuggestionID: null,
                        SuggestionGroupID: suggestionGroupId,
                        EvidencePassageRef: passageRef,
                        Reason: `Refused to close "${proposal.TaskName}" due to contradicting evidence: ${evidenceCheck.Contradictions.join(' ')}`,
                        Contradictions: evidenceCheck.Contradictions,
                    });
                    continue;
                }
            }

            const policyEval = EvaluateTaskSuggestionAutoApply(
                input.AgentUserPolicy,
                isOwnTask,
                proposal.Confidence,
                proposal.ChangeType,
                TASKS_ENTITY,
            );
            const canAutoApply =
                policyEval.allowed &&
                (proposal.ChangeType !== 'Complete' || evidenceCheck?.Verdict === 'Supported');

            const suggestion = await this.provider.GetEntityObject<MJFieldSuggestionEntity>(
                FIELD_SUGGESTIONS_ENTITY,
                contextUser,
            );
            suggestion.NewRecord();
            // Safe generic title — NEVER copy private meeting transcript text into Name!
            suggestion.Name = `${input.SourceKind} update: ${proposal.FieldName} -> ${proposal.ProposedValue}`;
            suggestion.UserID = contextUser.ID;
            suggestion.LinkedEntityID = tasksEntityId;
            suggestion.LinkedRecordID = proposal.TaskID;
            suggestion.AnchorType = 'Field';
            suggestion.AnchorKey = proposal.FieldName;
            suggestion.SuggestedValue = proposal.ProposedValue;
            suggestion.Confidence = proposal.Confidence;
            suggestion.Source = 'Agent';
            suggestion.SuggestionGroupID = suggestionGroupId;
            if (evidenceEntityId && evidenceRecordId) {
                suggestion.EvidenceEntityID = evidenceEntityId;
                suggestion.EvidenceRecordID = evidenceRecordId;
            }
            suggestion.EvidencePassageRef = passageRef;

            if (canAutoApply) {
                // Save the task update FIRST; only mark the suggestion 'Auto Applied' after task.Save() succeeds (ADV-7).
                const task = await this.provider.GetEntityObject<mjBizAppsTasksTaskEntity>(
                    TASKS_ENTITY,
                    contextUser,
                );
                if (await task.Load(proposal.TaskID)) {
                    const prevVal = this.readTaskFieldAsString(task, proposal.FieldName);
                    this.writeTaskFieldFromString(task, proposal.FieldName, proposal.ProposedValue);
                    if (await task.Save()) {
                        suggestion.PreviousValue = prevVal;
                        suggestion.Outcome = 'Auto Applied';
                        suggestion.AppliedAt = this.nowProvider();
                        suggestion.AppliedByUserID = contextUser.ID;
                        if (!(await suggestion.Save())) {
                            throw new Error(`Failed to save auto-applied field suggestion: ${entityFailure(suggestion)}`);
                        }
                        autoApplied.push({
                            TaskID: proposal.TaskID,
                            TaskName: proposal.TaskName,
                            FieldName: proposal.FieldName,
                            ChangeType: proposal.ChangeType,
                            ProposedValue: proposal.ProposedValue,
                            Confidence: proposal.Confidence,
                            IsOwnTask: isOwnTask,
                            Disposition: 'AutoApplied',
                            SuggestionID: suggestion.ID,
                            SuggestionGroupID: suggestionGroupId,
                            EvidencePassageRef: passageRef,
                            Reason: policyEval.reason,
                            Contradictions: [],
                        });
                        continue;
                    }
                    // Task update failed -> fall through and persist as a pending suggestion rather than a false Auto Applied row.
                }
            }

            if (!(await suggestion.Save())) {
                throw new Error(`Failed to save field suggestion for task '${proposal.TaskID}': ${entityFailure(suggestion)}`);
            }
            const reason =
                proposal.ChangeType === 'Complete' && evidenceCheck?.Verdict === 'Missing'
                    ? 'No supporting completion evidence found; created pending suggestion for confirmation.'
                    : policyEval.reason;
            suggested.push({
                TaskID: proposal.TaskID,
                TaskName: proposal.TaskName,
                FieldName: proposal.FieldName,
                ChangeType: proposal.ChangeType,
                ProposedValue: proposal.ProposedValue,
                Confidence: proposal.Confidence,
                IsOwnTask: isOwnTask,
                Disposition: 'Suggested',
                SuggestionID: suggestion.ID,
                SuggestionGroupID: suggestionGroupId,
                EvidencePassageRef: passageRef,
                Reason: reason,
                Contradictions: [],
            });
        }

        const summary =
            `Evaluated ${proposals.length} task update(s): ` +
            `${autoApplied.length} auto-applied, ${suggested.length} suggested, ${contradicted.length} contradicted.`;

        return {
            SuggestionGroupID: suggestionGroupId,
            AutoApplied: autoApplied,
            Suggested: suggested,
            Contradicted: contradicted,
            Summary: summary,
        };
    }

    /**
     * Undoes a previously applied (`'Accepted'` or `'Auto Applied'`) field suggestion on a task,
     * restoring `PreviousValue` onto the task and marking the suggestion `'Undone'` (Frozen Test #4).
     */
    public async UndoAppliedTaskSuggestion(
        suggestionId: string,
        contextUser: UserInfo,
    ): Promise<{ SuggestionID: string; TaskID: string; FieldName: string; RestoredValue: string | null }> {
        const suggestion = await this.provider.GetEntityObject<MJFieldSuggestionEntity>(
            FIELD_SUGGESTIONS_ENTITY,
            contextUser,
        );
        if (!(await suggestion.Load(suggestionId))) {
            throw new Error(`Field suggestion '${suggestionId}' was not found or is not accessible.`);
        }
        if (suggestion.Outcome !== 'Accepted' && suggestion.Outcome !== 'Auto Applied') {
            throw new Error(`Field suggestion '${suggestionId}' cannot be undone from outcome '${suggestion.Outcome ?? 'Pending'}'.`);
        }
        const fieldName = suggestion.AnchorKey as SuggestedTaskFieldName | null;
        if (!fieldName || !suggestion.LinkedRecordID) {
            throw new Error(`Field suggestion '${suggestionId}' is missing LinkedRecordID or AnchorKey.`);
        }

        const task = await this.provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASKS_ENTITY, contextUser);
        if (!(await task.Load(suggestion.LinkedRecordID))) {
            throw new Error(`Task '${suggestion.LinkedRecordID}' was not found or is not accessible.`);
        }

        this.writeTaskFieldFromString(task, fieldName, suggestion.PreviousValue);
        if (!(await task.Save())) {
            throw new Error(`Failed to restore task '${task.ID}' during undo: ${entityFailure(task)}`);
        }

        suggestion.Outcome = 'Undone';
        suggestion.UndoneAt = this.nowProvider();
        suggestion.UndoneByUserID = contextUser.ID;
        if (!(await suggestion.Save())) {
            throw new Error(`Failed to mark field suggestion '${suggestion.ID}' as Undone: ${entityFailure(suggestion)}`);
        }

        return {
            SuggestionID: suggestion.ID,
            TaskID: task.ID,
            FieldName: fieldName,
            RestoredValue: suggestion.PreviousValue ?? null,
        };
    }

    private readTaskFieldAsString(task: mjBizAppsTasksTaskEntity, fieldName: SuggestedTaskFieldName): string | null {
        if (fieldName === 'Status') return task.Status ?? null;
        if (fieldName === 'Priority') return task.Priority ?? null;
        if (fieldName === 'DueAt') {
            if (!task.DueAt) return null;
            return task.DueAt instanceof Date ? task.DueAt.toISOString() : String(task.DueAt);
        }
        return null;
    }

    private writeTaskFieldFromString(
        task: mjBizAppsTasksTaskEntity,
        fieldName: SuggestedTaskFieldName,
        value: string | null,
    ): void {
        if (fieldName === 'Status' && value) {
            task.Status = value as mjBizAppsTasksTaskEntity['Status'];
        } else if (fieldName === 'Priority' && value) {
            task.Priority = value as mjBizAppsTasksTaskEntity['Priority'];
        } else if (fieldName === 'DueAt') {
            task.DueAt = value ? new Date(value) : null;
        }
    }

    private async isCallerOwnTask(
        taskId: string,
        callerPersonId: string | null,
        contextUser: UserInfo,
    ): Promise<boolean> {
        const rv = RunView.FromMetadataProvider(this.provider);
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const assignRes = await rv.RunView<{ AssigneeRecordID: string }>(
            {
                EntityName: TASK_ASSIGNMENTS_ENTITY,
                ExtraFilter: `TaskID = '${EscapeSQLString(taskId)}'`,
                Fields: ['AssigneeRecordID'],
                MaxRows: limits.ResourceGuards.StandardListMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        const assignees = assignRes.Success ? (assignRes.Results ?? []) : [];
        if (assignees.length > 0) {
            return assignees.some(
                (a) =>
                    UUIDsEqual(a.AssigneeRecordID, contextUser.ID) ||
                    Boolean(callerPersonId && UUIDsEqual(a.AssigneeRecordID, callerPersonId)),
            );
        }

        // Unassigned task: check if caller created it
        if (!callerPersonId) return false;
        const taskRes = await rv.RunView<{ CreatedByPersonID: string | null }>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `ID = '${EscapeSQLString(taskId)}'`,
                Fields: ['CreatedByPersonID'],
                MaxRows: limits.ResourceGuards.DefaultLookupSingleRow,
                ResultType: 'simple',
            },
            contextUser,
        );
        const creator = taskRes.Success ? taskRes.Results?.[0]?.CreatedByPersonID : null;
        return Boolean(creator && UUIDsEqual(creator, callerPersonId));
    }

    private async loadVisibleTasks(contextUser: UserInfo): Promise<TaskSimilarityCandidate[]> {
        const limits = TasksLimitsResolver.Instance.GetCurrentLimits();
        const rv = RunView.FromMetadataProvider(this.provider);
        const res = await rv.RunView<{
            ID: string;
            Name: string;
            Description?: string | null;
            Status: string;
            Priority?: string | null;
            DueAt?: string | Date | null;
        }>(
            {
                EntityName: TASKS_ENTITY,
                ExtraFilter: `Status IN ('Open', 'InProgress', 'Blocked')`,
                Fields: ['ID', 'Name', 'Description', 'Status', 'Priority', 'DueAt'],
                OrderBy: '__mj_UpdatedAt DESC',
                MaxRows: limits.ResourceGuards.BriefingTasksMaxRows,
                ResultType: 'simple',
            },
            contextUser,
        );
        if (!res.Success || !Array.isArray(res.Results)) return [];
        return res.Results.map((r) => ({
            ID: r.ID,
            Name: r.Name,
            Description: r.Description ?? null,
            Status: r.Status,
            Priority: r.Priority ?? null,
            DueAt: r.DueAt instanceof Date ? r.DueAt.toISOString() : (r.DueAt ?? null),
            AssigneePersonIDs: [],
        }));
    }

    private async refreshGitHubRepository(repositoryId: string, contextUser: UserInfo): Promise<boolean> {
        if (this.refreshGitHubRepoFn) {
            return this.refreshGitHubRepoFn(repositoryId, contextUser);
        }
        try {
            await ActionEngineServer.Instance.Config(false, contextUser);
            const action = ActionEngineServer.Instance.Actions.find(
                (a) => a.Name.toLowerCase() === GITHUB_SYNC_ACTION_NAME.toLowerCase(),
            );
            if (!action) return false;
            const res = await ActionEngineServer.Instance.RunAction({
                Action: action,
                ContextUser: contextUser,
                Params: [{ Name: 'RepositoryID', Value: repositoryId, Type: 'Input' }],
                Filters: [],
            });
            return Boolean(res?.Success);
        } catch (err) {
            LogError(
                `MeetingTaskSuggestionService: best-effort GitHub refresh failed for repo '${repositoryId}': ${
                    err instanceof Error ? err.message : String(err)
                }`,
            );
            return false;
        }
    }
}
