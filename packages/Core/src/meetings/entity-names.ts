/** The meetings entities, by the names CodeGen gave them (the meetings plan, § 2). */
export const MEETING_ENTITY = 'MJ_BizApps_Tasks: Meetings';
export const MEETING_SERIES_ENTITY = 'MJ_BizApps_Tasks: Meeting Series';
export const MEETING_SERIES_ATTENDEE_ENTITY = 'MJ_BizApps_Tasks: Meeting Series Attendees';
export const MEETING_ATTENDEE_ENTITY = 'MJ_BizApps_Tasks: Meeting Attendees';
export const MEETING_AGENDA_ITEM_ENTITY = 'MJ_BizApps_Tasks: Meeting Agenda Items';
export const MEETING_AGENDA_ITEM_TYPE_ENTITY = 'MJ_BizApps_Tasks: Meeting Agenda Item Types';
export const MEETING_NOTE_ENTITY = 'MJ_BizApps_Tasks: Meeting Notes';
export const MEETING_DECISION_ENTITY = 'MJ_BizApps_Tasks: Meeting Decisions';
export const MEETING_TRANSCRIPT_ENTITY = 'MJ_BizApps_Tasks: Meeting Transcripts';
export const MEETING_LINK_ENTITY = 'MJ_BizApps_Tasks: Meeting Links';
export const MEETING_TYPE_ENTITY = 'MJ_BizApps_Tasks: Meeting Types';
export const CORE_MEETING_PROVIDER_ENTITY = 'MJ: Meeting Providers';
export const CORE_TRANSCRIPT_ENTITY = 'MJ: Transcripts';
export const CORE_TRANSCRIPT_SEGMENT_ENTITY = 'MJ: Transcript Segments';

/** The reason a save or delete failed, as the entity reports it: over the wire the full text, locally the short one. */
export function entityFailure(entity: { LatestResult?: { CompleteMessage?: string | null; Message?: string | null } | null }, fallback = 'unknown error'): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    return entity.LatestResult?.CompleteMessage || entity.LatestResult?.Message || fallback;
}
