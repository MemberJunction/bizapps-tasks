# Built-In Views — BizApps Tasks & Meetings

**BizApps Tasks & Meetings** ships five curated, tenant-agnostic Layer 2 built-in `MJ: User Views` covering execution boards, Work Breakdown Structure (WBS) Gantt schedules, expandable Master-Detail execution consoles, meeting agenda calendars, and workload effort heatmaps.

> For platform-wide architecture, ownership rules, three-layer security enforcement, and authoring standards, see the MemberJunction Core guide: **[`guides/BUILT_IN_VIEWS_GUIDE.md`](https://github.com/MemberJunction/MJ/blob/next/guides/BUILT_IN_VIEWS_GUIDE.md)**.

---

## Built-In Views Catalog

Declared in [`metadata/user-views/.builtin-views.json`](../metadata/user-views/.builtin-views.json) with paired `UI`-role read-only grants in [`metadata/resource-permissions/.builtin-views-permissions.json`](../metadata/resource-permissions/.builtin-views-permissions.json):

| # | Entity | View Name | Modality | Key Interactive Features | Business Workflow & Purpose | Stable View ID |
|---|---|---|---|---|---|---|
| 1 | `MJ_BizApps_Tasks: Tasks` | **Tasks — Execution Kanban Board** | `Kanban` | `Status` lifecycle columns (`Open → InProgress → Blocked → Completed`), `Priority` swimlanes, `HoursEstimated` sum chips, due dates, progress bars, drag-and-drop | Manage active deliverables across workflow stages, spot blocked work immediately, and balance estimated effort by priority | `0107162C-4B6E-47C4-9E66-6CECFC4EEBCB` |
| 2 | `MJ_BizApps_Tasks: Tasks` | **Tasks — WBS Schedule Gantt** | `Gantt` | `StartedAt → DueAt` timeline bars, `ParentID` WBS hierarchy, `Category` swimlanes, `PercentComplete` progress fill, `Priority` coloring, critical path & today marker | Plan and reschedule multi-level project timelines, monitor schedule slippage, and inspect hierarchical dependencies | `488ABAD0-F82C-4295-91C3-1F820301BC04` |
| 3 | `MJ_BizApps_Tasks: Tasks` | **Tasks — WBS Hierarchy & Execution Console** | `Grid` | Sticky totals (`HoursEstimated`, `HoursActual`, `LoggedMinutes`, `AgentCost`), Status/Priority/Health badges, Tabbed Master-Detail (`Sub-Tasks` recursive `self-hierarchy`, live `Time Tracking` form panel, `Assignments`, `Check-Ins` timeline, `Decisions`, and `Task Effort vs Estimate Rollup` query) | Run end-to-end operational reviews across WBS trees, track human time and AI agent spend, and audit decisions inline | `59122190-EA52-4A14-991F-622552282858` |
| 4 | `MJ_BizApps_Tasks: Meetings` | **Meetings — Agenda & Follow-Up Calendar** | `Calendar` | Agenda mode (`StartsAt → EndsAt`), `Status` color coding, mini-month picker, plus switchable Master-Detail Grid (`Agenda` & `Notes` form panels, `Meeting Attendees`, `Meeting Decisions`) | Navigate upcoming and completed meetings chronologically and inspect agendas, attendees, notes, and confirmed decisions without leaving the view | `D8ABE168-9379-4C96-872D-6CD176FBA4FF` |
| 5 | `MJ_BizApps_Tasks: Tasks` | **Tasks — Workload & Effort Heatmap** | `Pivot` | `Category → Type × Status` multi-level Pivot with `warm-heat` heatmap shading, `dots` icons, task counts, estimated/actual hour sums, average progress, and drill-down `GridState` | Analyze workload distribution and effort variance across categories and task types, clicking any cell to inspect underlying tasks | `3C406DD4-765D-4790-BB79-23A409A98EDF` |

---

## Stable Deep Links

Because every built-in view uses a deterministic UUID, you can bookmark or embed direct links in dashboards, operational runbooks, and notifications:

- **Tasks — Execution Kanban Board:**
  `/app/data-explorer/Data?entity=MJ_BizApps_Tasks%3A%20Tasks&viewId=0107162C-4B6E-47C4-9E66-6CECFC4EEBCB`
- **Tasks — WBS Schedule Gantt:**
  `/app/data-explorer/Data?entity=MJ_BizApps_Tasks%3A%20Tasks&viewId=488ABAD0-F82C-4295-91C3-1F820301BC04`
- **Tasks — WBS Hierarchy & Execution Console:**
  `/app/data-explorer/Data?entity=MJ_BizApps_Tasks%3A%20Tasks&viewId=59122190-EA52-4A14-991F-622552282858`
- **Meetings — Agenda & Follow-Up Calendar:**
  `/app/data-explorer/Data?entity=MJ_BizApps_Tasks%3A%20Meetings&viewId=D8ABE168-9379-4C96-872D-6CD176FBA4FF`
- **Tasks — Workload & Effort Heatmap:**
  `/app/data-explorer/Data?entity=MJ_BizApps_Tasks%3A%20Tasks&viewId=3C406DD4-765D-4790-BB79-23A409A98EDF`

---

## Administration, Customization & Security

All built-in views are owned by the platform `System` user (`not.set@nowhere.com`), ship with `IsDefault = false` (preserving each entity's default grid), and grant read-only `View` permission to the `UI` role. Entity-level permissions, Row-Level Security (RLS), and Field-Level Security (FLS) are always enforced for the active viewer.

- **Turn Off Globally:** Administrators (`User.Type = 'Owner'`) can open **Data Explorer → Configure View → Properties** and set **`IsShared = false`** to hide a built-in view from non-owner users without deleting its record.
- **Restrict by Role:** Open **Configure View → Sharing** (`MJ: Resource Permissions`), remove the `UI` role grant, and assign `View` access only to specific operational roles.
- **Customize Safely (`Save As`):** Open any built-in view and click **Save As** to create a team-owned copy with custom filters, columns, or Master-Detail tabs so future Open App metadata upgrades never overwrite your customizations.
