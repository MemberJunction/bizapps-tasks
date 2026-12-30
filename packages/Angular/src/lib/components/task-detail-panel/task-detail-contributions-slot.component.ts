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
 *   falling back to the next candidate (or `0` mounted) if instantiation, initialization,
 *   or context refresh fails.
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
    private destroyed = false;
    private pendingEmitScheduled = false;

    public ngOnChanges(_changes: SimpleChanges): void {
        if (this.destroyed) {
            return;
        }
        this.syncContributions();
    }

    public ngOnDestroy(): void {
        this.destroyed = true;
        this.unmountAll(false);
    }

    /** Re-evaluates registered contributions against the current task, type code, and links. */
    public syncContributions(): void {
        if (this.destroyed) {
            return;
        }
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

        // Preserve mounted instance if the winning candidate has not changed, guarding refresh.
        const current = this.mounted[0];
        if (this.mounted.length === 1 && current && current.Contribution.ComponentType === candidates[0].ComponentType) {
            if (this.tryRefreshEntry(current, candidates[0])) {
                this.scheduleMountedCountEmit();
                return;
            }
            // Reused winner failed during refresh: unmount it and try remaining fallback candidates.
            this.unmountAll(false);
            if (this.anchor) {
                for (let i = 1; i < candidates.length; i++) {
                    if (this.tryMountEntry(candidates[i])) {
                        break;
                    }
                }
            }
            this.scheduleMountedCountEmit();
            return;
        }

        this.unmountAll(false);
        if (!this.anchor) {
            this.scheduleMountedCountEmit();
            return;
        }

        for (const candidate of candidates) {
            if (this.tryMountEntry(candidate)) {
                break;
            }
        }
        this.scheduleMountedCountEmit();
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
            const surviving: MountedContributionEntry[] = [];
            for (let i = 0; i < resolved.length; i++) {
                const entry = this.mounted[i];
                if (this.tryRefreshEntry(entry, resolved[i])) {
                    surviving.push(entry);
                } else {
                    this.safeDestroyRef(entry.Ref);
                }
            }
            this.mounted = surviving;
            this.scheduleMountedCountEmit();
            return;
        }

        this.unmountAll(false);
        if (!this.anchor) {
            this.scheduleMountedCountEmit();
            return;
        }

        for (const entry of resolved) {
            this.tryMountEntry(entry);
        }
        this.scheduleMountedCountEmit();
    }

    private tryMountEntry(entry: ResolvedTaskDetailContribution): boolean {
        let ref: ComponentRef<TaskDetailContributionInstance> | null = null;
        try {
            ref = this.anchor.createComponent(entry.ComponentType);
            this.applyContext(ref, entry);
            this.detectOrMarkForCheck(ref);
            this.mounted.push({ Contribution: entry, Ref: ref });
            return true;
        } catch (err) {
            if (ref) {
                this.safeDestroyRef(ref);
            }
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[bizapps-task-detail-contributions] Failed to mount contribution ${entry.Registration.Key ?? entry.ComponentType.name}: ${msg}`);
            return false;
        }
    }

    private tryRefreshEntry(
        mountedEntry: MountedContributionEntry,
        nextContribution: ResolvedTaskDetailContribution,
    ): boolean {
        try {
            mountedEntry.Contribution = nextContribution;
            this.applyContext(mountedEntry.Ref, nextContribution);
            this.detectOrMarkForCheck(mountedEntry.Ref);
            return true;
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[bizapps-task-detail-contributions] Failed to refresh contribution ${nextContribution.Registration.Key ?? nextContribution.ComponentType.name}: ${msg}`);
            return false;
        }
    }

    private detectOrMarkForCheck(ref: ComponentRef<TaskDetailContributionInstance>): void {
        if (typeof ref.changeDetectorRef?.markForCheck === 'function') {
            ref.changeDetectorRef.markForCheck();
        }
        if (typeof ref.changeDetectorRef?.detectChanges === 'function') {
            ref.changeDetectorRef.detectChanges();
        }
    }

    private safeDestroyRef(ref: ComponentRef<TaskDetailContributionInstance>): void {
        if (typeof ref.destroy === 'function') {
            try {
                ref.destroy();
            } catch {
                // Ignore secondary teardown failures after an erroring plugin.
            }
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
        const assignProp = <K extends keyof TaskDetailContributionInstance>(
            key: K,
            value: TaskDetailContributionInstance[K],
        ): void => {
            let appliedViaInput = false;
            if (typeof ref.setInput === 'function') {
                try {
                    ref.setInput(key, value);
                    appliedViaInput = true;
                } catch {
                    // Structural BaseFormPanel subclasses may not declare every contribution property as @Input().
                }
            }
            if (!appliedViaInput) {
                instance[key] = value;
            }
        };

        if (this.TaskEntity) {
            assignProp('Record', this.TaskEntity);
        }
        assignProp('TaskID', context.TaskID);
        assignProp('TaskEntity', context.TaskEntity);
        assignProp('TaskLinks', context.TaskLinks);
        assignProp('MatchedTaskLinks', context.MatchedTaskLinks);
        assignProp('Provider', context.Provider);
        assignProp('ReadOnly', context.ReadOnly);
        assignProp('OpenEntityRecord', context.OpenEntityRecord);
        assignProp('TaskTypeCode', context.TaskTypeCode);
        assignProp('TaskConfiguration', context.TaskConfiguration);
        assignProp('SaveTaskConfiguration', context.SaveTaskConfiguration);

        if (typeof instance.OnTaskContextChanged === 'function') {
            instance.OnTaskContextChanged(context);
        }
    }

    private unmountAll(emitChange = true): void {
        this.anchor?.clear();
        this.mounted = [];
        if (emitChange) {
            this.scheduleMountedCountEmit();
        }
    }

    /**
     * Defers and coalesces `MountedCountChange` to a microtask so parent `OnPush`
     * bindings (`[hidden]`, standard-fields toggle) are never mutated synchronously
     * inside the parent's active change-detection pass.
     */
    private scheduleMountedCountEmit(): void {
        if (this.destroyed || this.pendingEmitScheduled) {
            return;
        }
        this.pendingEmitScheduled = true;
        queueMicrotask(() => {
            this.pendingEmitScheduled = false;
            if (this.destroyed) {
                return;
            }
            const nextCount = this.mounted.length;
            if (nextCount !== this.lastEmittedCount) {
                this.lastEmittedCount = nextCount;
                this.MountedCountChange.emit(nextCount);
            }
        });
    }
}
