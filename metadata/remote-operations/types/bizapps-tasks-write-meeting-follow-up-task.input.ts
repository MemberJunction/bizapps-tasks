export interface WriteMeetingFollowUpTaskInput {
    ActionID: string;
    Title: string;
    Detail?: string | null;
    ProposedBy?: string | null;
    MeetingID?: string | null;
    MeetingTitle?: string | null;
}
