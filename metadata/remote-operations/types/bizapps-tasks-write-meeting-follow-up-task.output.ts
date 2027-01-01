export interface WriteMeetingFollowUpTaskOutput {
    Success: boolean;
    ErrorMessage?: string;
    TaskID?: string;
    TargetEntityName?: string;
    Duplicate?: boolean;
}
