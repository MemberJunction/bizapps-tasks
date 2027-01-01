import { Injectable } from '@angular/core';
import { LogError, Metadata, type IMetadataProvider } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import {
    ParseApprovalInboxPreferences,
    ParseApprovalsPagePreferences,
    SerializeApprovalInboxPreferences,
    SerializeApprovalsPagePreferences,
    type ApprovalInboxPreferences,
    type ApprovalsPagePreferences,
} from '../components/approval-inbox/approval-inbox-grouping';
import {
    ParseTasksGanttPref,
    SerializeTasksGanttPref,
    TASKS_GANTT_PREF_SETTING,
    TASKS_GANTT_ZOOM_SETTING,
    type TasksGanttPref,
} from '../components/task-gantt/gantt-zoom-pref';
import {
    ParseAllWorkPreferences,
    ParseMeetingSeriesPreferences,
    ParseMeetingsPreferences,
    ParseMyMeetingsPreferences,
    ParseMyTimePreferences,
    ParseMyWorkPreferences,
    ParseWorkReportsPreferences,
    SerializeAllWorkPreferences,
    SerializeMeetingSeriesPreferences,
    SerializeMeetingsPreferences,
    SerializeMyMeetingsPreferences,
    SerializeMyTimePreferences,
    SerializeMyWorkPreferences,
    SerializeWorkReportsPreferences,
    TASKS_USER_PREF_KEYS,
    type AllWorkPreferences,
    type MeetingSeriesPreferences,
    type MeetingsPreferences,
    type MyMeetingsPreferences,
    type MyTimePreferences,
    type MyWorkPreferences,
    type WorkReportsPreferences,
} from './tasks-user-preferences';

/**
 * Centralized, multi-provider-safe persistence service for BizApps Tasks & Meetings
 * user preferences backed strictly by `UserInfoEngine` (`MJ: User Settings`).
 *
 * - Never touches `localStorage` or `sessionStorage`.
 * - Guards cold-load sessions via {@link EnsureReady}: when a live `CurrentUser` exists
 *   and `UserInfoEngine` has not yet finished loading (`engine.Loaded === false`), awaits
 *   `engine.Config(...)` and refuses to overwrite server settings with factory defaults
 *   until hydration succeeds.
 * - Uses `SetSettingDebounced` for interactive UI updates and chains `.catch(LogError)`
 *   onto `FlushPendingSettings()` in {@link FlushPending} so teardown never raises
 *   unhandled rejections or drops final state.
 */
@Injectable({ providedIn: 'root' })
export class TasksUserPreferencesService {
    private readonly inFlightConfigs = new WeakMap<UserInfoEngine, Promise<boolean>>();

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

    private activeProvider(provider?: IMetadataProvider | null): IMetadataProvider | undefined {
        return provider ?? Metadata.Provider;
    }

    private canWrite(engine: UserInfoEngine, provider?: IMetadataProvider | null): boolean {
        if (engine.Loaded) return true;
        // When a real signed-in user context exists on the provider but UserInfoEngine has
        // not finished loading (cold-load or Config() failure), block writes so factory
        // defaults never clobber persisted server settings.
        const currentUserId = this.activeProvider(provider)?.CurrentUser?.ID;
        return !currentUserId;
    }

    public IsLoaded(provider?: IMetadataProvider | null): boolean {
        try {
            return Boolean(this.resolveEngine(provider).Loaded);
        } catch {
            return false;
        }
    }

    public async EnsureReady(provider?: IMetadataProvider | null): Promise<boolean> {
        let engine: UserInfoEngine;
        try {
            engine = this.resolveEngine(provider);
        } catch (err) {
            LogError(err);
            return false;
        }

        if (engine.Loaded) {
            return true;
        }

        const active = this.activeProvider(provider);
        const currentUser = active?.CurrentUser;
        if (!currentUser?.ID) {
            // Isolated unit-test environment with no signed-in provider session
            return true;
        }

        const existing = this.inFlightConfigs.get(engine);
        if (existing) {
            return existing;
        }

        const loadPromise = (async (): Promise<boolean> => {
            try {
                await engine.Config(false, currentUser, active);
                return Boolean(engine.Loaded);
            } catch (err) {
                LogError(err);
                return false;
            } finally {
                this.inFlightConfigs.delete(engine);
            }
        })();

        this.inFlightConfigs.set(engine, loadPromise);
        return loadPromise;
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
            const engine = this.resolveEngine(provider);
            if (!this.canWrite(engine, provider)) {
                return;
            }
            engine.SetSettingDebounced(key, value);
        } catch {
            // Safe fallback when UserInfoEngine is not initialized in isolated tests
        }
    }

    public FlushPending(provider?: IMetadataProvider | null): void {
        try {
            const engine = this.resolveEngine(provider);
            if (typeof engine.FlushPendingSettings === 'function') {
                void Promise.resolve(engine.FlushPendingSettings()).catch((err: unknown) => {
                    LogError(err);
                });
            }
        } catch (err) {
            LogError(err);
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

    public LoadApprovalsPage(provider?: IMetadataProvider | null): ApprovalsPagePreferences {
        return ParseApprovalsPagePreferences(
            this.ReadRaw(TASKS_USER_PREF_KEYS.ApprovalsPage, provider),
            this.ReadRaw(TASKS_USER_PREF_KEYS.ApprovalInbox, provider),
        );
    }

    public SaveApprovalsPage(prefs: ApprovalsPagePreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.ApprovalsPage,
            SerializeApprovalsPagePreferences(prefs),
            provider,
        );
    }

    public LoadApprovalInbox(provider?: IMetadataProvider | null): ApprovalInboxPreferences {
        return ParseApprovalInboxPreferences(this.ReadRaw(TASKS_USER_PREF_KEYS.ApprovalInbox, provider));
    }

    public SaveApprovalInbox(prefs: ApprovalInboxPreferences, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(
            TASKS_USER_PREF_KEYS.ApprovalInbox,
            SerializeApprovalInboxPreferences(prefs),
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

    public LoadGantt(provider?: IMetadataProvider | null): TasksGanttPref {
        return ParseTasksGanttPref(
            this.ReadRaw(TASKS_GANTT_PREF_SETTING, provider),
            this.ReadRaw(TASKS_GANTT_ZOOM_SETTING, provider),
        );
    }

    public SaveGantt(prefs: TasksGanttPref, provider?: IMetadataProvider | null): void {
        this.WriteRawDebounced(TASKS_GANTT_PREF_SETTING, SerializeTasksGanttPref(prefs), provider);
    }
}
