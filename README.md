<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://github.com/MemberJunction/MJ/raw/main/MJ_logo_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="https://github.com/MemberJunction/MJ/raw/main/MJ_logo.webp">
    <img alt="MemberJunction" src="https://github.com/MemberJunction/MJ/raw/main/MJ_logo.webp" width="220">
  </picture>
</p>

<h1 align="center">MemberJunction BizApps Tasks &amp; Meetings</h1>

<p align="center">
  <strong>Hierarchical WBS execution, executive approvals, weekly time tracking, reusable playbooks, and structured meetings — unified natively on MemberJunction.</strong>
</p>

<p align="center">
  <img alt="MemberJunction Open App" src="https://img.shields.io/badge/MemberJunction-Open%20App-264FAF">
  <img alt="Apps: Tasks + Meetings" src="https://img.shields.io/badge/apps-Tasks%20%2B%20Meetings-2563eb">
  <img alt="Security: No-Self-Approval + RLS" src="https://img.shields.io/badge/governance-No--Self--Approval%20%2B%20RLS-0d9488">
  <img alt="License: BUSL-1.1" src="https://img.shields.io/badge/license-BUSL--1.1-475569">
</p>

<p align="center">
  <a href="#why-bizapps-tasks">Why</a> &middot;
  <a href="#feature-tour">Feature Tour</a> &middot;
  <a href="#architecture">Architecture</a> &middot;
  <a href="#get-started">Get Started</a> &middot;
  <a href="docs/SHOWCASE_GUIDE.md"><strong>Showcase Guide</strong></a> &middot;
  <a href="#documentation">Docs</a>
</p>

---

![BizApps Tasks My Work Dashboard — International Cheese Federation Action Horizons](docs/images/readme/01-tasks-my-work-dashboard.png)

> **Want the complete functional, governance, and AI walkthrough?** Read the public **[International Cheese Federation (ICF) Showcase Guide (`docs/SHOWCASE_GUIDE.md`)](docs/SHOWCASE_GUIDE.md)** — covering multi-level WBS hierarchies, atomic approval orchestration (`TaskOrchestrationService.RecordDecision`), no-self-approval guards, weekly timesheets, structured Meetings & Agendas, and live Chief of Staff prompts.

---

## Why BizApps Tasks

Work across modern organizations splits awkwardly between disconnected task trackers, email approval chains, separate timesheet spreadsheets, and unstructured calendar invites. When a decision happens in one tool, the downstream deliverable, budget approval, meeting follow-up, and executive status report drift out of sync.

**MemberJunction BizApps Tasks & Meetings** brings every layer of operational execution into one schema (`__mj_BizAppsTasks`) shared by every Open App on your MemberJunction host:

- **Action-horizon personal focus (`My Work`):** Surfaces pending decisions with one-click `Approve` / `Conditions` / `Reject` actions right above daily deliverables and blocked items.
- **Multi-level WBS execution (`All Work`):** Tree breakdowns (`1` -> `1.1`, `1.2`, `1.3`), Kanban workflow boards, critical-path timelines, automated parent progress rollups, and multi-person role assignments.
- **Server-enforced approval governance (`Approvals`):** Atomic `TaskOrchestrationService.RecordDecision` commits `TaskDecision`, `TaskActivity`, and terminal `Task.Status` transitions in a single SQL transaction while enforcing no-self-approval, assignee-only authority, organization isolation, and post-close immutability (`CLOSED_TASK_DECISION_REFUSAL`).
- **Time tracking & workflow playbooks (`My Time` & `Templates`):** Billable vs. non-billable weekly grids, timesheet submission, and one-click template instantiation for repeatable multi-step programs.
- **Cross-App Workspace Projects (`MJ: Projects`):** Nullable `Task.ProjectID` FK links tasks and root workstreams directly to MemberJunction Workspace Projects, contributing a first-class **Tasks & Workstreams** tab onto `MJ: Projects` and clickable **Workspace Project** pills on Task headers and inspectors. See **[`docs/WORKSPACE_PROJECTS.md`](docs/WORKSPACE_PROJECTS.md)**.
- **First-class Meetings & Agendas (`/app/meetings`):** Recurring series, attendee visibility RLS, timed agenda items with AI agenda drafting, and direct linkage to follow-up tasks.

---

## Feature Tour

All screenshots below are captured directly from a live MemberJunction Explorer instance seeded with our public-safe **International Cheese Federation (ICF)** showcase dataset (`pnpm run seed:showcase`).

### 1. All Work — Multi-Level WBS Hierarchy & Execution KPIs

Track complex cross-chapter programs (`2026 World Cheese Championship — Global Operations Program`, `ICF-STD-202 Global Labeling Rollout`) with live KPI cards (`Total Tasks`, `Completion`, `In Progress`, `Blocked`), WBS / List / Board / Timeline view switching, and instant blocked-item highlighting.

![All Work WBS Hierarchy — World Cheese Championship & ICF-STD-202 Programs](docs/images/readme/02-tasks-all-work-wbs-hierarchy.png)

### 2. Approvals Inbox — Atomic Decisions & Lifecycle Actions

Review pending capital grants and logistics approvals in a dedicated split-pane decision queue. Every decision flows through `TaskOrchestrationService.RecordDecision`, executing `TaskDecision` validation before transitioning `Task.Status` inside one SQL transaction and firing `OnApprove` / `OnReject` lifecycle actions on commit.

![Approvals Inbox — Executive Grant & Logistics Decision Queue](docs/images/readme/03-tasks-approvals-inbox.png)

### 3. My Time & Weekly Timesheets

Log billable and non-billable effort directly against WBS deliverables in a crisp weekly grid (`14:00` total: `Billable 9:00 · Non-billable 5:00`) with one-click timesheet submission and approval routing.

![My Time — Weekly Billable & Internal Effort Tracking](docs/images/readme/04-tasks-my-time-tracking.png)

### 4. Reusable Workflow Playbooks (`Templates`)

Codify recurring multi-stage operational processes — such as `ICF Standards Publication & Committee Ballot Workflow` (4 steps) and `Artisanal Creamery Cave Accreditation Audit` (3 steps) — and launch complete WBS trees with relative due offsets in one click.

![Workflow Templates — Reusable Standards & Cave Accreditation Playbooks](docs/images/readme/05-tasks-workflow-templates.png)

### 5. First-Class Meetings & Structured Agendas (`/app/meetings`)

BizApps Tasks ships **Meetings** as a companion MemberJunction Explorer application featuring recurring series, attendee response tracking, private vs. standard visibility RLS, timed agenda builders (`Agenda 1 h 20 min of 1 h 30 min`), AI-assisted agenda drafting, canonical cross-app correlation (`CoreMeetingID`, `SchedulingBookingID`, `ICalUID`), declarative IS-A subtypes (`MeetingType.ExtensionEntity`), the `tasks.party.meetings` Record Digest contributor, and pluggable booking/follow-up/CRM timeline bridges. See **[`docs/MEETINGS.md`](docs/MEETINGS.md)** for full architecture details.

![Meetings & Agendas — ICF Q4 Executive Board & Standards Review](docs/images/readme/06-meetings-and-agendas-hub.png)

### 6. Chief of Staff AI Tasks & Meetings Copilot

BizApps Tasks registers native **Tasks**, **Meetings**, and **Work Reports** skills on MemberJunction's Chief of Staff (`Sage`). Executives ask natural-language questions in MJ Chat and receive grounded, citation-linked operational briefings across approvals, WBS programs, blockers, and upcoming meetings.

![Chief of Staff AI Tasks & Meetings Copilot — Live Grounded ICF Briefing](docs/images/readme/07-chief-of-staff-tasks-copilot.png)

---

## Architecture

```mermaid
flowchart TB
  subgraph Apps["MemberJunction Explorer Apps"]
    TasksUI["Tasks App - My Work, All Work WBS, Approvals, My Time, Templates"]
    MeetingsUI["Meetings App - My Meetings, Calendar Series, Structured Agendas"]
  end

  subgraph Server["Server Authority (@mj-biz-apps/tasks-entities-server)"]
    TaskSrv["TaskEntityServer - Atomic BuildSavePlan, Rollups, Action Hooks"]
    DecSrv["TaskDecisionEntityServer - No-Self-Approval, Org Scope, Closed-Task Guard"]
    MeetSrv["MeetingEntityServer - Series Materialization, Visibility RLS, Locked Completed Agendas"]
    WorkSrv["WorkReportEntityServer - Draft to Submitted to Reviewed Lifecycle"]
  end

  Orch["TaskOrchestrationService - Atomic RecordDecision and Approval Requests"]
  CoS["Chief of Staff Skills - Tasks, Meetings, and Work Reports"]

  Apps --> Orch
  Orch --> Server
  TaskSrv --> DecSrv
  Server --> CoS
```

### Core Server Invariants

- **Atomic `BuildSavePlan` decision ordering:** When saving an existing approval task alongside unsaved `Decisions`, `TaskEntityServer.BuildSavePlan()` orders `TaskDecision` saves before the root `Task` status transition inside one SQL transaction — allowing `TaskDecisionEntityServer` to validate against the task's pre-transition open status while still refusing genuinely already-closed tasks (`CLOSED_TASK_DECISION_REFUSAL`).
- **No-self-approval & assignee authority:** `TaskDecisionEntityServer` enforces `PreventSelfApproval`, `RequiresAssigneeDecision`, and cross-organization isolation fail-closed on every save path.
- **Completed meeting immutability & attendee privacy:** Completed or cancelled meetings freeze their agendas, and `Private` meetings remain hidden from uninvited users via SQL row-level security.

---

## Get Started

### Install on a MemberJunction Host

Use MJ and its CLI at 6.3.0-edge.8 or later on the 6.3 line. For a managed PostgreSQL install,
use a database owner with membership in `mj_rls_bypass`. The installer temporarily grants the role
schema `CREATE` for function ownership transfers and removes only the grant it added. No change
to default privileges is needed.

```bash
mj app install https://github.com/MemberJunction/bizapps-tasks
```

### Develop, Seed & Test Locally

```bash
# Build all packages & run full unit test + standard/trademark/anchor guards
pnpm run build
pnpm test
pnpm run check:standards && pnpm run check:trademarks && pnpm run check:doc-anchors

# Apply database migrations
pnpm run mj:migrate

# Seed the public-safe More Cheese (ICF) Tasks & Meetings dataset (100% idempotent)
pnpm run seed:showcase

# Run live end-to-end RecordDecision, WBS/Meeting CRUD, RLS & Chief of Staff suite
pnpm run test:integration:live

# Refresh all 7 HiDPI README & Showcase Guide screenshots (requires running MJExplorer)
pnpm run screenshots:refresh
```

---

## Packages

| Package | Responsibility |
|---|---|
| `@mj-biz-apps/tasks-entities` | Generated entity classes (`Task`, `TaskAssignment`, `TaskDecision`, `TaskTimeEntry`, `TaskTemplate`, `Meeting`, `MeetingSeries`, `MeetingAgendaItem`, `WorkReport`) |
| `@mj-biz-apps/tasks-core` | Pure domain services (`TaskOrchestrationService`, `TaskService`, `TasksLimitsResolver`, `TasksSettings`) |
| `@mj-biz-apps/tasks-entities-server` | Server entity subclasses (`TaskEntityServer`, `TaskDecisionEntityServer`, `MeetingEntityServer`, `WorkReportEntityServer`, timesheet outcome hooks) |
| `@mj-biz-apps/tasks-actions` | AI & workflow actions for tasks, approvals, meetings, and work reports |
| `@mj-biz-apps/tasks-server` | MJAPI server bootstrap, notification handlers, and GraphQL resolvers |
| `@mj-biz-apps/tasks-ng-widgets` | Explorer-free L1/L2 task, meeting, and dashboard widgets (`TaskUrgencyStripWidgetComponent`, `TaskMyDayWidgetComponent`, `TaskApprovalsWaitingWidgetComponent`, `TaskQuickAddWidgetComponent`) composing `@memberjunction/ui-primitives-core/angular` |
| `@mj-biz-apps/tasks-ng` | MJ Explorer `Tasks` and `Meetings` Angular applications and L3 Explorer components |

---

## Documentation

| Document | Description |
|---|---|
| **[Workspace Projects Integration (`docs/WORKSPACE_PROJECTS.md`)](docs/WORKSPACE_PROJECTS.md)** | `Task.ProjectID` dual-database schema, the `MJ: Projects` `Tasks & Workstreams` Form Contribution tab, and Workspace Project pill navigation on Task headers |
| **[Notifications & Unified Inbox (`docs/NOTIFICATIONS.md`)](docs/NOTIFICATIONS.md)** | All 6 Tasks notification types, pluggable `TaskApprovalNotificationCard` & `BaseTaskApprovalDetailPlugin` developer contract, email templates, overdue job, and deduplication rules |
| **[Built-In Views Guide (`docs/BUILT_IN_VIEWS.md`)](docs/BUILT_IN_VIEWS.md)** | Catalog of 5 out-of-the-box Kanban, Gantt, Master-Detail WBS, Calendar, and Pivot views with stable deep links & admin governance |
| **[Showcase Guide (`docs/SHOWCASE_GUIDE.md`)](docs/SHOWCASE_GUIDE.md)** | Full International Cheese Federation (ICF) walkthrough covering WBS programs, approvals, meetings & AI prompts |
| **[Screenshot Refresh Playbook (`docs/README_SCREENSHOTS_PLAYBOOK.md`)](docs/README_SCREENSHOTS_PLAYBOOK.md)** | Exact two-command Playwright HiDPI refresh workflow & quality checklist |
| **[Development Guide (`CLAUDE.md`)](CLAUDE.md)** | MemberJunction conventions, strict typing, and caching rules |
