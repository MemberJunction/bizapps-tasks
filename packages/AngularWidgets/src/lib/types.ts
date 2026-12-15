/**
 * What the meeting widgets draw. The host (the Meetings app's pages, a space's Meetings tab) reads the records and
 * builds these; the widgets show them and ask for changes through their outputs. Ids are strings as MemberJunction
 * gives them; dates are instants.
 */
export type MeetingStatus = 'Draft' | 'Scheduled' | 'Postponed' | 'InProgress' | 'Completed' | 'Cancelled';
export type MeetingVisibility = 'Standard' | 'Private';
export type MeetingLocationType = 'Virtual' | 'InPerson' | 'Hybrid' | 'Phone';
export type AttendeeRole = 'Organizer' | 'Required' | 'Optional';
export type ResponseStatus = 'None' | 'Accepted' | 'Tentative' | 'Declined';
export type AttendanceStatus = 'Unknown' | 'Present' | 'Late' | 'LeftEarly' | 'Absent' | 'Excused';
export type AgendaItemStatus = 'Planned' | 'InProgress' | 'Done' | 'Deferred' | 'Skipped';
export type NoteKind = 'Notes' | 'Summary' | 'Decision';

export interface MeetingRow {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    status: MeetingStatus;
    visibility: MeetingVisibility;
    typeName: string | null;
    typeIcon?: string | null;
    startsAt: Date;
    endsAt: Date;
    timeZone: string;
    locationType: MeetingLocationType;
    location: string | null;
    joinUrl: string | null;
    organizerName: string | null;
    seriesId: string | null;
    /** The viewer's own answer, when they are invited; null when they are not. */
    myResponse: ResponseStatus | null;
    /** Whether the viewer organizes it. */
    isMine: boolean;
    attendeeCount?: number;
}

export interface AttendeeModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    personId: string | null;
    userId: string | null;
    email: string | null;
    name: string;
    role: AttendeeRole;
    responseStatus: ResponseStatus;
    attendanceStatus: AttendanceStatus;
    isMe: boolean;
}

export interface AgendaItemModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    parentId: string | null;
    sequence: number;
    name: string;
    description: string | null;
    typeId: string | null;
    typeName: string | null;
    typeCode: string | null;
    presenterPersonId: string | null;
    presenterName: string | null;
    durationMinutes: number | null;
    status: AgendaItemStatus;
    outcome: string | null;
    startedAt: Date | null;
    endedAt: Date | null;
}

export interface AgendaItemDraft {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string | null;
    parentId: string | null;
    name: string;
    description: string;
    typeId: string | null;
    presenterPersonId: string | null;
    durationMinutes: number | null;
}

export interface ProposedTaskModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    title: string;
    description: string | null;
    assigneePersonId: string | null;
    assigneeName: string | null;
    dueAt: string | null;
    agendaItemId: string | null;
    status: 'Pending' | 'Accepted' | 'Dismissed';
    taskId: string | null;
}

export interface TranscriptDraft {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    transcript: string;
    title: string;
    kind: NoteKind;
    agendaItemId: string | null;
}

export interface ProposedTaskAction {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    noteId: string;
    proposal: ProposedTaskModel;
    title?: string;
    assigneePersonId?: string | null;
    dueAt?: string | null;
    agendaItemId?: string | null;
}

export interface NoteModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    agendaItemId: string | null;
    kind: NoteKind;
    title: string | null;
    body: string;
    source: 'Manual' | 'AI';
    status: 'Draft' | 'Final';
    authorName: string | null;
    updatedLabel: string;
    isMine: boolean;
    proposedTasks?: ProposedTaskModel[];
    /** Nullable FK to `[__mj].[Artifact]([ID])` when published as an MJ Doc. */
    artifactId?: string | null;
    /** Display name of the linked MJ Doc artifact when accessible. */
    artifactName?: string | null;
    /** Latest accessible MJ Doc version number when published. */
    artifactVersionNumber?: number | null;
    /** Whether the current user can read a published version of the linked MJ Doc. */
    artifactAccessible?: boolean;
}

export interface NoteDraft {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string | null;
    agendaItemId: string | null;
    kind: NoteKind;
    title: string;
    body: string;
    status: 'Draft' | 'Final';
}

export interface FollowUpModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    status: string;
    priority: string | null;
    dueAt: Date | null;
    assigneeNames: string[];
    agendaItemId: string | null;
}

export interface FollowUpDraft {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    name: string;
    agendaItemId: string | null;
    assigneePersonId: string | null;
    dueAt: Date | null;
}

export interface LinkModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    entityName: string;
    recordId: string;
    recordName: string | null;
    description: string | null;
}

export interface MeetingTypeOption {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    code: string;
    iconClass: string | null;
    defaultDurationMinutes: number | null;
    defaultLocationType: MeetingLocationType | null;
    defaultVisibility: MeetingVisibility | null;
}

export interface AgendaItemTypeOption {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    code: string;
    defaultDurationMinutes: number | null;
}

export interface PersonOption {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    email: string | null;
}

export interface MeetingProviderOption {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    code: string;
}

/** What the viewer may do to this meeting; the host decides from the seat and the status. */
export interface MeetingPermissions {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    canEdit: boolean;
    /** Start, end, cancel: the organizer's, or an administrator's. */
    canRun: boolean;
    canInvite: boolean;
    canWriteNotes: boolean;
    canAddFollowUps: boolean;
}

export interface NewMeetingDraft {  // case-violation-ok-legacy-back-compat: Published exported type contract — preserved for zero-breakage rollout
    name: string;
    typeId: string | null;
    startsAt: Date;
    durationMinutes: number;
    timeZone: string;
    locationType: MeetingLocationType;
    location: string;
    meetingProviderId: string | null;
    joinUrl: string;
    visibility: MeetingVisibility;
    description: string;
    attendeePersonIds: string[];
    guestEmails: string[];
    applyTemplate: boolean;
}

export interface SeriesRuleDraft {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    frequency: 'DAILY' | 'WEEKLY' | 'MONTHLY' | 'YEARLY';
    interval: number;
    /** Two-letter RFC 5545 days, for a weekly rule: MO, TU, … */
    byDay: string[];
    ends: 'never' | 'until' | 'count';
    until: Date | null;
    count: number | null;
}

export interface SeriesModel {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    id: string;
    name: string;
    description: string | null;
    typeName: string | null;
    organizerName: string | null;
    recurrenceRule: string;
    timeZone: string;
    firstStartsAt: Date;
    durationMinutes: number;
    status: 'Active' | 'Ended' | 'Cancelled';
    materializedThrough: Date | null;
    occurrenceCount: number;
    nextOccurrenceAt: Date | null;
}
