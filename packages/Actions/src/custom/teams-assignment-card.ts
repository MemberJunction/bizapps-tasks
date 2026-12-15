/**
 * Pure helpers for posting a task assignment to a Microsoft Teams channel. Kept free of MJ
 * runtime imports so they can be unit tested directly.
 */

/** Credential type holding a Teams channel's webhook URL. Shipped in this repo's metadata. */
export const TEAMS_WEBHOOK_CREDENTIAL_TYPE = 'Teams Channel Webhook';

/** Fields of a {@link TEAMS_WEBHOOK_CREDENTIAL_TYPE} credential. */
export type TeamsWebhookCredentialValues = {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    /** The channel's incoming webhook URL. */
    webhookUrl: string;
    /** Explorer base URL, used to link the card to the task. Optional. */
    explorerUrl?: string;
};

/**
 * Hosts a Teams channel webhook may live on: Office 365 connector webhooks, and the Power
 * Automate Workflows webhooks that replace them.
 */
const TEAMS_WEBHOOK_HOST_SUFFIXES = ['.webhook.office.com', '.environment.api.powerplatform.com', '.logic.azure.com'];

/** True when `url` is an https URL on a Teams connector or Power Automate Workflows host. */
export function IsSupportedTeamsWebhookURL(url: string): boolean {
    let parsed: URL;
    try {
        parsed = new URL(url);
    } catch {
        return false;
    }
    if (parsed.protocol !== 'https:') return false;
    const host = parsed.hostname.toLowerCase();
    return TEAMS_WEBHOOK_HOST_SUFFIXES.some((suffix) => host.endsWith(suffix));
}

/** Explorer link to a task record, or null when no Explorer base URL is configured. */
export function BuildTaskLink(explorerUrl: string | undefined, taskID: string): string | null {
    const base = explorerUrl?.trim().replace(/\/+$/, '');
    if (!base) return null;
    return `${base}/resource/record/${encodeURIComponent('MJ_BizApps_Tasks: Tasks')}/${encodeURIComponent(taskID)}`;
}

/**
 * Escapes the characters Teams reads as markdown in a TextBlock or fact value, so a task or
 * person name such as `[click](http://evil)` shows as typed instead of becoming a link.
 */
export function EscapeTeamsMarkdown(text: string): string {
    return text.replace(/[\\*_[\]]/g, (ch) => `\\${ch}`);
}

/** What the card says about the assignment. */
export type AssignmentCardInput = {
    TaskName: string;
    TaskTypeName: string | null;
    AssigneeName: string | null;
    TaskLink: string | null;
};

export type AdaptiveCardBodyBlock =  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    | { type: 'TextBlock'; text: string; weight: string; size: string; wrap: boolean }
    | { type: 'FactSet'; facts: Array<{ title: string; value: string }> };

export type AdaptiveCardPayload = {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    $schema: string;
    type: 'AdaptiveCard';
    version: string;
    body: AdaptiveCardBodyBlock[];
    actions?: Array<{ type: 'Action.OpenUrl'; title: string; url: string }>;
};

export type TeamsAssignmentMessagePayload = {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    type: 'message';
    attachments: Array<{
        contentType: string;
        contentUrl: null;
        content: AdaptiveCardPayload;
    }>;
};

/**
 * Teams message payload carrying an Adaptive Card. Both connector and Workflows webhooks
 * accept this `message` + `attachments` shape.
 */
export function BuildAssignmentCardPayload(input: AssignmentCardInput): TeamsAssignmentMessagePayload {
    const heading = input.TaskTypeName ? `New ${EscapeTeamsMarkdown(input.TaskTypeName.toLowerCase())}` : 'New task assigned';
    const facts = [
        { title: 'Task', value: EscapeTeamsMarkdown(input.TaskName) },
        ...(input.AssigneeName ? [{ title: 'Assigned to', value: EscapeTeamsMarkdown(input.AssigneeName) }] : []),
    ];
    const card: AdaptiveCardPayload = {
        $schema: 'http://adaptivecards.io/schemas/adaptive-card.json',
        type: 'AdaptiveCard',
        version: '1.4',
        body: [
            { type: 'TextBlock', text: heading, weight: 'Bolder', size: 'Medium', wrap: true },
            { type: 'FactSet', facts },
        ],
        ...(input.TaskLink ? { actions: [{ type: 'Action.OpenUrl', title: 'Open task', url: input.TaskLink }] } : {}),
    };
    return {
        type: 'message',
        attachments: [{ contentType: 'application/vnd.microsoft.card.adaptive', contentUrl: null, content: card }],
    };
}
