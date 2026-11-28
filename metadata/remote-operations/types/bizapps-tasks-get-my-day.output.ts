/**
 * Output for `BizAppsTasks.GetMyDay`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface TasksGetMyDayOrganization {
    ID: string;
    Name: string;
}

export interface TasksGetMyDayTaskItem {
    ID: string;
    Name: string;
    Status: 'Blocked' | 'Cancelled' | 'Completed' | 'InProgress' | 'Open';
    Priority: 'Critical' | 'High' | 'Low' | 'Medium';
    Visibility: 'Organization' | 'Private' | 'Team';
    DueAt: string | null;
    PercentComplete: number;
    TypeID: string;
    Type: string;
    Category: string | null;
    OrganizationID: string | null;
    Organization: string | null;
    ParentID: string | null;
    BlockedReason: string | null;
    HealthStatus: 'AtRisk' | 'Completed' | 'OffTrack' | 'OnTrack' | 'Paused' | null;
    PredictedSLARiskBand: 'Critical' | 'High' | 'Low' | 'Medium' | null;
    IsApproval: boolean;
    DeepLink: string;
}

export interface TasksGetMyDayUrgencyCounts {
    Overdue: number;
    DueToday: number;
    Upcoming: number;
    Blocked: number;
    WaitingOnOthers: number;
    PendingApprovals: number;
    SlaAtRisk: number;
}

export interface TasksGetMyDayOutput {
    ApprovalsWaitingOnMe: TasksGetMyDayTaskItem[];
    DueToday: TasksGetMyDayTaskItem[];
    Overdue: TasksGetMyDayTaskItem[];
    Upcoming: TasksGetMyDayTaskItem[];
    WaitingOnOthers: TasksGetMyDayTaskItem[];
    UrgencyCounts: TasksGetMyDayUrgencyCounts;
    CallerPersonID: string;
    ResolvedOrganization: TasksGetMyDayOrganization | null;
    AsOfIso: string;
}
