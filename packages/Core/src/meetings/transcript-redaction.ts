/**
 * Pure utilities for minimizing PII sent to LLMs when drafting meeting notes and
 * chunking long transcripts instead of rejecting them at fixed character limits
 * (Chief of Staff Tasks plan, Phase T1 & T2).
 */

import { TasksLimitsResolver } from '../config/TasksLimits.js';

export interface RedactableAttendee {
    Email?: string | null;
}

export interface TranscriptRedactionResult<T extends RedactableAttendee> {  // case-violation-ok-legacy-back-compat: Published exported type contract — preserved for zero-breakage rollout
    /** Transcript with all attendee and inline email addresses replaced by stable placeholders. */
    redactedTranscript: string;
    /** Shallow copies of attendee objects with `Email` replaced by the corresponding placeholder. */
    redactedAttendees: T[];
    /** Lowercased original email -> stable placeholder (`[ATTENDEE_EMAIL_N]` or `[EMAIL_REDACTED_N]`). */
    emailToPlaceholder: Map<string, string>;
}

const GENERIC_EMAIL_PATTERN = /\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/gi;

/**
 * Replaces every attendee email address (in both the attendee metadata list and the transcript text)
 * with a stable, deterministic placeholder (`[ATTENDEE_EMAIL_1]`, `[ATTENDEE_EMAIL_2]`, ...), and
 * redacts any additional inline email addresses in the transcript as `[EMAIL_REDACTED_N]`.
 */
export function redactAttendeeEmails<T extends RedactableAttendee>(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    transcript: string,
    attendees: ReadonlyArray<T>,
): TranscriptRedactionResult<T> {
    const emailToPlaceholder = new Map<string, string>();
    let attendeeCounter = 0;

    const redactedAttendees: T[] = attendees.map((att) => {
        const rawEmail = att.Email?.trim();
        if (!rawEmail) {
            return { ...att };
        }
        const key = rawEmail.toLowerCase();
        let placeholder = emailToPlaceholder.get(key);
        if (!placeholder) {
            attendeeCounter += 1;
            placeholder = `[ATTENDEE_EMAIL_${attendeeCounter}]`;
            emailToPlaceholder.set(key, placeholder);
        }
        return {
            ...att,
            Email: placeholder,
        };
    });

    let genericCounter = 0;
    const redactedTranscript = transcript.replace(GENERIC_EMAIL_PATTERN, (matched) => {
        const key = matched.toLowerCase();
        const existing = emailToPlaceholder.get(key);
        if (existing) {
            return existing;
        }
        genericCounter += 1;
        const placeholder = `[EMAIL_REDACTED_${genericCounter}]`;
        emailToPlaceholder.set(key, placeholder);
        return placeholder;
    });

    return {
        redactedTranscript,
        redactedAttendees,
        emailToPlaceholder,
    };
}

/**
 * Restores `[ATTENDEE_EMAIL_N]` and `[EMAIL_REDACTED_N]` placeholders produced by
 * {@link redactAttendeeEmails} back to their original email addresses in saved model output.
 */
export function restoreRedactedEmails(  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    text: string,
    emailToPlaceholder: ReadonlyMap<string, string>,
): string {
    if (!text || emailToPlaceholder.size === 0) return text;
    let restored = text;
    for (const [email, placeholder] of emailToPlaceholder.entries()) {
        if (restored.includes(placeholder)) {
            restored = restored.split(placeholder).join(email);
        }
    }
    return restored;
}

/**
 * Splits a long transcript into bounded chunks along newline or whitespace boundaries
 * so arbitrarily long transcripts are processed in stages instead of rejected at a fixed limit.
 */
export function chunkTranscriptText(transcript: string, maxChunkChars: number): string[] {  // case-violation-ok-legacy-back-compat: Published public API / selector binding — preserved for zero-breakage rollout
    const clean = transcript.trim();
    if (!clean) return [];
    const minChunkChars = TasksLimitsResolver.Instance.GetCurrentLimits().Tuning.TranscriptChunkMinChars;
    const safeMax = Math.max(minChunkChars, Math.floor(maxChunkChars));
    if (clean.length <= safeMax) {
        return [clean];
    }

    const lines = clean.split(/\r?\n/);
    const chunks: string[] = [];
    let current = '';

    const flush = (): void => {
        const trimmed = current.trim();
        if (trimmed) {
            chunks.push(trimmed);
        }
        current = '';
    };

    for (const line of lines) {
        if (line.length > safeMax) {
            flush();
            // Split oversized single line on whitespace boundaries where possible
            let remaining = line;
            while (remaining.length > safeMax) {
                let splitAt = remaining.lastIndexOf(' ', safeMax);
                if (splitAt < Math.floor(safeMax * 0.5)) {
                    splitAt = safeMax;
                }
                const piece = remaining.slice(0, splitAt).trim();
                if (piece) chunks.push(piece);
                remaining = remaining.slice(splitAt).trim();
            }
            if (remaining) {
                current = remaining;
            }
            continue;
        }

        const candidate = current ? `${current}\n${line}` : line;
        if (candidate.length > safeMax) {
            flush();
            current = line;
        } else {
            current = candidate;
        }
    }

    flush();
    return chunks;
}
