# BizApps Tasks & Meetings — International Cheese Federation (ICF) Showcase Guide

This public walkthrough demonstrates **MemberJunction BizApps Tasks & Meetings** end-to-end using the **International Cheese Federation (ICF)** (*More Cheese*) showcase world. Every WBS hierarchy, approval workflow, weekly time entry, reusable template, executive meeting, and Chief of Staff prompt below is seeded idempotently via `pnpm run seed:showcase` and verified live against MJAPI via `pnpm run test:integration:live`.

---

## 1. Cast of ICF Personas & Governance Roles

| Persona | Email | Role in ICF Operations |
|---|---|---|
| **Claire Dubois** *(Presenter)* | `claire.dubois@morecheese.org` | Managing Director — owns the World Cheese Championship program, serves as executive approver for capital grants & logistics variances, logs weekly effort, and chairs the Q4 Executive Board Review. |
| **Bianca Fonseca** | `bianca.fonseca@morecheese.org` | Head of Technical Standards — leads `ICF-STD-202 Global Labeling Rollout`, requests the €48k Alpine Cave Accreditation Grant (blocked from self-approving her own request!), and presents lab findings. |
| **Marco Bellini** | `marco.bellini@morecheese.org` | Director of Cave Accreditation — owns cold-chain customs clearance and requests Q3 Microbiology Lab Audit funding. |
| **Haruto Yamamoto** | `haruto.yamamoto@morecheese.org` | Asia-Pacific Guild Chair — co-leads 240 blind-tasting judge calibration and requests the $14.5k Cold-Chain Logistics Variance. |
| **Astrid Lindqvist** | `astrid.lindqvist@morecheese.org` | Nordic Creamery Delegate — distributes retail cut-wedge compliance kits across 42 chapters. |
| **Lucas Moreau** | `lucas.moreau@morecheese.org` | Loire Valley Standards Reviewer — invited to the Judges Calibration Sync, excluded from the private 3-person Microbiology Working Session via Meetings RLS. |

---

## 2. Action Horizons (`My Work`) & Multi-Level WBS Execution (`All Work`)

Claire Dubois starts her day in **My Work**, where pending approvals requiring her executive decision (`Approve` / `Conditions` / `Reject`) surface directly above her `Focus Today` deliverables and blocked items.

![My Work Dashboard — Executive Decisions & Daily Focus](./images/readme/01-tasks-my-work-dashboard.png)

Switching to **All Work** expands the multi-level WBS tree across both ICF flagship programs (`2026 World Cheese Championship — Global Operations Program` and `ICF-STD-202 Global Labeling Rollout & Lab Harmonization`) with live KPI counters (`15 Total Tasks`, `56% Completion`, `7 In Progress`, `1 Blocked`) and red blocked-item callouts.

![All Work WBS Hierarchy](./images/readme/02-tasks-all-work-wbs-hierarchy.png)

---

## 3. Atomic Approval Orchestration & No-Self-Approval Governance

The **Approvals** inbox gives executives a keyboard-friendly decision queue paired with a live **Record Decision** panel showing the downstream `OnApprove` / `OnReject` lifecycle actions (`Process Approval Request Outcome`).

![Approvals Inbox & Record Decision Panel](./images/readme/03-tasks-approvals-inbox.png)

### How Atomic Approval Decisions Work on the Server

1. `TaskOrchestrationService.RecordDecision` creates the `TaskDecision`, creates the `TaskActivity`, and sets `Task.Status = 'Completed'` (or `'Cancelled'`) inside ONE `task.Save()` graph.
2. `TaskEntityServer.BuildSavePlan()` orders the pending `TaskDecision` node **before** the root `Task` status update inside the single SQL transaction.
3. `TaskDecisionEntityServer.ValidateAsync()` validates against the task's pre-transition open status — enforcing **no self-approval**, **assignee standing**, **organization isolation**, and **`CLOSED_TASK_DECISION_REFUSAL`** on already-closed tasks.
4. `TaskEntityServer.ValidateAsync()` verifies the travelling closing decision, commits the terminal status atomically, and dispatches post-commit lifecycle actions.

---

## 4. Weekly Effort (`My Time`), Workflow Playbooks (`Templates`) & Structured Meetings

### My Time & Timesheets

Claire's weekly effort grid totals `14:00` (`Billable 9:00 · Non-billable 5:00`) across Championship and Standards tasks, ready for one-click timesheet submission.

![My Time Weekly Grid](./images/readme/04-tasks-my-time-tracking.png)

### Reusable Workflow Templates

Repeatable multi-step processes (`Artisanal Creamery Cave Accreditation Audit` and `ICF Standards Publication & Committee Ballot Workflow`) stamp full task hierarchies with relative due-date offsets in one click.

![Workflow Templates Catalog](./images/readme/05-tasks-workflow-templates.png)

### Meetings & Agendas (`/app/meetings`)

Opening **`ICF Q4 Executive Board & Standards Review`** in the companion **Meetings** app displays series linkage, 5 invited attendees, time-budgeted agenda items (`1 h 20 min of 1 h 30 min`), and AI-assisted agenda drafting.

![Meetings & Agendas — ICF Q4 Executive Board Review](./images/readme/06-meetings-and-agendas-hub.png)

---

## 5. Chief of Staff AI Tasks & Meetings Copilot

Try these live prompts in `/app/chat` as `Claire Dubois`:

- **Executive Briefing (Read-Only):**
  > *"Using your Tasks and Meetings skills, list my open ICF approval requests and upcoming meetings, plus the current status of the 2026 World Cheese Championship program. Do not modify any records."*
- **Blocker Triage:**
  > *"Which deliverables across our ICF programs are currently blocked or critical priority, and who is assigned to each?"*

![Chief of Staff Tasks & Meetings Copilot](./images/readme/07-chief-of-staff-tasks-copilot.png)

---

## 6. Live Integration & Security Verification Matrix

Run `pnpm run test:integration:live` against your local `MJAPI` (`http://localhost:4135`) to execute all **7 live verification checks**:

| Check | Pillar | What Is Proven Live |
|---|---|---|
| **L1** | Atomic `RecordDecision` Regression | Executes real `TaskOrchestrationService.RecordDecision` (`Approved`) against SQL Server — proves terminal completion succeeds cleanly AND a subsequent decision on the closed task is refused with `CLOSED_TASK_DECISION_REFUSAL`. |
| **L2** | WBS & Meetings CRUD | Creates parent/child WBS tasks + Meeting + Agenda Item through live entity servers. |
| **L3** | Clean Teardown | Removes every temporary smoke task and meeting cleanly. |
| **R1** | GraphQL Wire — Executive | `Claire Dubois` reads tasks, approvals, meetings, and templates over GraphQL. |
| **R2** | No-Self-Approval Guard | Requester `Bianca Fonseca` is blocked from self-approving her own Alpine Cave Accreditation Grant task. |
| **R3** | Meetings Privacy RLS | External reviewer `Lucas Moreau` cannot read the `Private` 3-person Microbiology Working Session he is not invited to. |
| **AI1** | Live-LLM Chief of Staff | Executes real `RunAIAgent` against Tasks & Meetings skills with `3/3` grounded ICF facts and **0** mutations. |

---

## 7. Reproducing This Showcase

```bash
pnpm run seed:showcase
pnpm run test:integration:live
pnpm run screenshots:refresh
```

See [`README_SCREENSHOTS_PLAYBOOK.md`](README_SCREENSHOTS_PLAYBOOK.md) for screenshot refresh guidelines.
