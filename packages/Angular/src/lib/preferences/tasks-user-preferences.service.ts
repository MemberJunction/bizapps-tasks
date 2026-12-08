import { Injectable } from '@angular/core';
import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import {
    ParseApprovalInboxPreferences,
    SerializeApprovalInboxPreferences,
    type ApprovalInboxPreferences,
} from '../components/approval-inbox/approval-inbox-grouping';
import {
    ParseAllWorkPreferences,
    ParseMeetingSeriesPreferences,
    ParseMeetingsPreferences,
    ParseMyMeetingsPreferences,
    ParseMyTimePreferences,
    ParseMyWorkPreferences,
    ParseTemplatesPreferences,
    ParseWorkReportsPreferences,
    SerializeAllWorkPreferences,
    SerializeMeetingSeriesPreferences,
    SerializeMeetingsPreferences,
    SerializeMyMeetingsPreferences,
    SerializeMyTimePreferences,
    SerializeMyWorkPreferences,
    SerializeTemplatesPreferences,
    SerializeWorkReportsPreferences,
    TASKS_USER_PREF_KEYS,
    type AllWorkPreferences,
    type MeetingSeriesPreferences,
    type MeetingsPreferences,
    type MyMeetingsPreferences,
    type MyTimePreferences,
    type MyWorkPreferences,
    type TemplatesPreferences,
    type WorkReportsPreferences,
} from './tasks-user-preferences';

/**
 * Centralized, multi-provider-safe persistence service for BizApps Tasks & Meetings
 * user preferences backed strictly by `UserInfoEngine` (`MJ: User Settings`).
 *
 * Never touches `localStorage` or `sessionStorage`. Uses `SetSettingDebounced` for
 * interactive UI updates and exposes {@link FlushPending} for `ngOnDestroy` teardown
 * so debounced preference changes are never dropped on tab switches or unmount.
 */
@Injectable({ providedIn: 'root' })
export class TasksUserPreferencesService {
    private resolveEngine(provider?: IMetadataProvider | null): UserInfoEngine {
        if (
            provider &&
            provider !== Metadata.Provider &&
            provider.InstanceConnectionString &&
            typeof UserInfoEngine.GetProviderInstance === 'function'
        ) {
            return UserInfoEngine.GetProviderInstance<UserInfoEngine>(provider, UserInfoEngine) as UserInfoEngine;
        }
        return UserInfoEngine.Instance;
    }

    public ReadRaw(key: string, provider?: IMetadataProvider | null): string | undefined {
        try {
            return this.resolveEngine(provider).GetSetting(key);
        } catch {
            return undefined;
        }
    }

    public WriteRawDebounced(key: string, value: string, provider?: IMetadataProvider | null): void {
        try {
            this.resolveEngine(provider).SetSettingDebounced(key, value);
        } catch {
            // Safe fallback when UserInfoEngine is not initialized in isolated tests
        }
    }

    public FlushPending(provider?: IMetadataProvider | null): void {
        try {
            const engine = this.resolveEngine(provider);
            if (typeof engine.FlushPendingSettings === 'function') {
                void engine.FlushPendingSettings();
            }
        } catch {
            // Safe fallback when UserInfoEngine is not initialized in isolated tests
        }
    }

    public LoadMyWork(provider?: IMetadataProvider | null): MyWorkPreferences {
        return ParseMyWorkPreferences(
            this.ReadRaw(TASKS_USER_PREF_KEYS.MyWork, provider),
            this.ReadRaw(TASKS_USER_PREF_KEYS.MyWorkLegacyViewMode, provider),
        );
    }

    public SaveMyWork(prefs: MyWorkPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(TASKS_USER_PREF_KEYS.MyWork, SerializeMyWorkPreferences(prefs), provider);
    }

    public LoadAllWork(provider?: IMetadataProvider | null): AllWorkPreferences {
        return ParseAllWorkPreferences(
            this.ReadRaw(TASKS_USER_PREF_KEYS.AllWork, provider),
            this.ReadRaw(TASKS_USER_PREF_KEYS.AllWorkLegacyViewMode, provider),
            this.ReadRaw(TASKS_USER_PREF_KEYS.AllWorkLegacyRailCollapsed, provider),
        );
    }

    public SaveAllWork(prefs: AllWorkPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(TASKS_USER_PREF_KEYS.AllWork, SerializeAllWorkPreferences(prefs), provider);
    }

    public LoadMyTime(provider?: IMetadataProvider | null): MyTimePreferences {
        return ParseMyTimePreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.MyTime, provider));
    }

    public SaveMyTime(prefs: MyTimePreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(TASKS_USER_PREF_KEYS.MyTime, SerializeMyTimePreferences(prefs), provider);
    }

    public LoadApprovals(provider?: IMetadataProvider | null): ApprovalInboxPreferences {
        return ParseApprovalInboxPreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.Approvals, provider));
    }

    public SaveApprovals(prefs: ApprovalInboxPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.Approvals,
            SerializeApprovalInboxPreferences(prefs),
            provider,
        );
    }

    public LoadTemplates(provider?: IMetadataProvider | null): TemplatesPreferences {
        return ParseTemplatesPreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.Templates, provider));
    }

    public SaveTemplates(prefs: TemplatesPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.Templates,
            SerializeTemplatesPreferences(prefs),
            provider,
        );
    }

    public LoadMyMeetings(provider?: IMetadataProvider | null): MyMeetingsPreferences {
        return ParseMyMeetingsPreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.MyMeetings, provider));
    }

    public SaveMyMeetings(prefs: MyMeetingsPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.MyMeetings,
            SerializeMyMeetingsPreferences(prefs),
            provider,
        );
    }

    public LoadMeetings(provider?: IMetadataProvider | null): MeetingsPreferences {
        return ParseMeetingsPreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.Meetings, provider));
    }

    public SaveMeetings(prefs: MeetingsPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.Meetings,
            SerializeMeetingsPreferences(prefs),
            provider,
        );
    }

    public LoadMeetingSeries(provider?: IMetadataProvider | null): MeetingSeriesPreferences {
        return ParseMeetingSeriesPreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.MeetingSeries, provider));
    }

    public SaveMeetingSeries(prefs: MeetingSeriesPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.MeetingSeries,
            SerializeMeetingSeriesPreferences(prefs),
            provider,
        );
    }

    public LoadWorkReports(provider?: IMetadataProvider | null): WorkReportsPreferences {
        return ParseWorkReportsPreferences(
            this.ReadRaw(TASKS_USER_PREF_KEYS.WorkReports, provider),
            this.ReadRaw(TASKS_USER_PREF_KEYS.WorkReportsLegacyDocumentView, provider),
        );
    }

    public SaveWorkReports(prefs: WorkReportsPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.WorkReports,
            SerializeWorkReportsPreferences(prefs),
            provider,
        );
    }
}
