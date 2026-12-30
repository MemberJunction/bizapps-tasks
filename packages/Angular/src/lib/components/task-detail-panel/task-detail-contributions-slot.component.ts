import {
    ChangeDetectionStrategy,
    Component,
    ComponentRef,
    EventEmitter,
    Input,
    OnChanges,
    OnDestroy,
    Output,
    SimpleChanges,
    ViewChild,
    ViewContainerRef,
} from '@angular/core';
import { LogError, Metadata, type IMetadataProvider } from '@memberjunction/core';
import type { TaskConfiguration } from '@mj-biz-apps/tasks-core';
import type { mjBizAppsTasksTaskEntity } from '@mj-biz-apps/tasks-entities';
import {
    ResolveTaskDetailContributionPlan,
    type ResolvedTaskDetailContribution,
    type TaskDetailContributionContext,
    type TaskDetailContributionInstance,
    type TaskDetailContributionLink,
} from '../../task-detail-contribution';

interface MountedContributionEntry {
    Contribution: ResolvedTaskDetailContribution;
    Ref: ComponentRef<TaskDetailContributionInstance>;
}

/**
 * Dynamic host slot rendered inside {@link TaskDetailPanelComponent} that discovers and
 * mounts downstream Open App contributions registered in `MJGlobal.Instance.ClassFactory`
 * for the inspected task, its resolved `TaskTypeCode`, and its linked entity records.
 *
 * Supports filtering by `ModeFilter`:
 * - `'all'` (default): mounts all matched contributions (backwards-compatible default).
 * - `'replace-body'`: mounts the highest-precedence `'replace-body'` winner, gracefully
 *   falling back to the next candidate (or `0` mounted) if instantiation fails.
 * - `'append'`: mounts all matched `'append'` contributions in sort order.
 *
 * Renders zero DOM when no downstream contributions match.
 */
@Component({
    selector: 'bizapps-task-detail-contributions',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `<ng-container #anchor></ng-container>`,
    styles: [`:host { display: contents; }`],
})
export class TaskDetailContributionsSlotComponent implements OnChanges, OnDestroy {
    @Input() TaskID: string | null = null;
    @Input() TaskEntity: mjBizAppsTasksTaskEntity | null = null;
    @Input() TaskLinks: readonly TaskDetailContributionLink[] = [];
    @Input() TaskTypeCode: string | null = null;
    @Input() TaskConfiguration: TaskConfiguration = {};
    @Input() SaveTaskConfiguration?: (patch: Partial<TaskConfiguration>) => Promise<boolean>;
    @Input() ModeFilter: 'all' | 'append' | 'replace-body' = 'all';
    @Input() Provider: IMetadataProvider | null = null;
    @Input() ReadOnly = false;
    @Input() OpenEntityRecord?: (entityName: string, recordId: string) => void;

    @Output() MountedCountChange = new EventEmitter<number>();

    @ViewChild('anchor', { read: ViewContainerRef, static: true })
    private anchor!: ViewContainerRef;

    public mounted: MountedContributionEntry[] = [];
    private lastEmittedCount = 0;

    public ngOnChanges(_changes: SimpleChanges): void {
        this.syncContributions();
    }

    public ngOnDestroy(): void {
        this.unmountAll();
    }

    /** Re-evaluates registered contributions against the current task, type code, and links. */
    public syncContributions(): void {
        if (!this.TaskID) {
            this.unmountAll();
            return;
        }

        const plan = ResolveTaskDetailContributionPlan(this.TaskLinks ?? [], {
            TaskTypeCode: this.TaskTypeCode,
        });

        if (this.ModeFilter === 'replace-body') {
            this.syncReplaceBody(plan.BodyReplacementCandidates);
            return;
        }

        const resolved = this.ModeFilter === 'append' ? plan.AppendContributions : plan.AllMatched;
        this.syncContributionList(resolved);
    }

    private syncReplaceBody(candidates: readonly ResolvedTaskDetailContribution[]): void {
        if (candidates.length === 0) {
            this.unmountAll();
            return;
        }

        // Preserve mounted instance if the winning candidate has not changed.
        const current = this.mounted[0];
        if (this.mounted.length === 1 && current && current.Contribution.ComponentType === candidates[0].ComponentType) {
            current.Contribution = candidates[0];
            this.applyContext(current.Ref, candidates[0]);
            this.emitMountedCountIfChanged();
            return;
        }

        this.unmountAll(false);
        if (!this.anchor) {
            this.emitMountedCountIfChanged();
            return;
        }

        for (const candidate of candidates) {
            if (this.tryMountEntry(candidate)) {
                break;
            }
        }
        this.emitMountedCountIfChanged();
    }

    private syncContributionList(resolved: readonly ResolvedTaskDetailContribution[]): void {
        if (resolved.length === 0) {
            this.unmountAll();
            return;
        }

        const sameSet =
            resolved.length === this.mounted.length &&
            resolved.every((entry, idx) => entry.ComponentType === this.mounted[idx]?.Contribution.ComponentType);

        if (sameSet) {
            for (let i = 0; i < resolved.length; i++) {
                this.mounted[i].Contribution = resolved[i];
                this.applyContext(this.mounted[i].Ref, resolved[i]);
            }
            this.emitMountedCountIfChanged();
            return;
        }

        this.unmountAll(false);
        if (!this.anchor) {
            this.emitMountedCountIfChanged();
            return;
        }

        for (const entry of resolved) {
            this.tryMountEntry(entry);
        }
        this.emitMountedCountIfChanged();
    }

    private tryMountEntry(entry: ResolvedTaskDetailContribution): boolean {
        let ref: ComponentRef<TaskDetailContributionInstance> | null = null;
        try {
            ref = this.anchor.createComponent(entry.ComponentType);
            this.applyContext(ref, entry);
            this.mounted.push({ Contribution: entry, Ref: ref });
            return true;
        } catch (err) {
            if (ref && typeof ref.destroy === 'function') {
                ref.destroy();
            }
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[bizapps-task-detail-contributions] Failed to mount contribution ${entry.Registration.Key ?? entry.ComponentType.name}: ${msg}`);
            return false;
        }
    }

    private applyContext(
        ref: ComponentRef<TaskDetailContributionInstance>,
        entry: ResolvedTaskDetailContribution,
    ): void {
        const provider = this.Provider ?? Metadata.Provider;
        const openCallback = this.OpenEntityRecord ?? (() => {});
        const context: TaskDetailContributionContext = {
            TaskID: this.TaskID!,
            TaskEntity: this.TaskEntity,
            TaskLinks: this.TaskLinks ?? [],
            MatchedTaskLinks: entry.MatchedTaskLinks,
            Provider: provider,
            ReadOnly: this.ReadOnly,
            OpenEntityRecord: openCallback,
            TaskTypeCode: this.TaskTypeCode,
            TaskConfiguration: this.TaskConfiguration,
            SaveTaskConfiguration: this.SaveTaskConfiguration,
        };

        const instance = ref.instance;
        if (this.TaskEntity) {
            instance.Record = this.TaskEntity;
        }
        instance.TaskID = context.TaskID;
        instance.TaskEntity = context.TaskEntity;
        instance.TaskLinks = context.TaskLinks;
        instance.MatchedTaskLinks = context.MatchedTaskLinks;
        instance.Provider = context.Provider;
        instance.ReadOnly = context.ReadOnly;
        instance.OpenEntityRecord = context.OpenEntityRecord;
        instance.TaskTypeCode = context.TaskTypeCode;
        instance.TaskConfiguration = context.TaskConfiguration;
        instance.SaveTaskConfiguration = context.SaveTaskConfiguration;

        if (typeof instance.OnTaskContextChanged === 'function') {
            instance.OnTaskContextChanged(context);
        }
        ref.changeDetectorRef.markForCheck();
    }

    private unmountAll(emitChange = true): void {
        this.anchor?.clear();
        this.mounted = [];
        if (emitChange) {
            this.emitMountedCountIfChanged();
        }
    }

    private emitMountedCountIfChanged(): void {
        const nextCount = this.mounted.length;
        if (nextCount !== this.lastEmittedCount) {
            this.lastEmittedCount = nextCount;
            this.MountedCountChange.emit(nextCount);
        }
    }
}
