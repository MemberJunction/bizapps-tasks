# README & Showcase Screenshots Playbook (BizApps Tasks & Meetings)

This playbook documents the repeatable workflow for regenerating the More Cheese (International Cheese Federation — ICF) marketing screenshots in `docs/images/readme/` for `README.md` and `docs/SHOWCASE_GUIDE.md`.

## Prerequisites

1. **Isolated MemberJunction host running**:
   - `MJAPI` serving on `http://localhost:4135` backed by SQL Server with MJ Core, `bizapps-common`, and `bizapps-tasks` migrations + metadata applied.
   - `MJExplorer` serving on `http://localhost:4205` with local presenter dev-auth set to `claire.dubois@morecheese.org` (*Claire Dubois*, Managing Director, ICF).
2. **`playwright-cli` installed**: `npm i -g @playwright/cli`.
3. **Active LLM provider key** in `MJAPI`'s `.env` for Shot 07 (Chief of Staff live Tasks & Meetings briefing).

## Exact Two-Command Refresh Workflow

```bash
# 1. Seed (or re-seed idempotently) the public-safe More Cheese (ICF) Tasks & Meetings dataset
pnpm run seed:showcase

# 2. Capture all 7 HiDPI (1440x900 @2x) screenshots with zero-console-error assertions
pnpm run screenshots:refresh
```

## Curated 7-Shot Catalog

| # | File | Surface Shown |
|---|---|---|
| 01 | `docs/images/readme/01-tasks-my-work-dashboard.png` | My Work Dashboard — personal ICF deliverables, deadlines, and priority focus |
| 02 | `docs/images/readme/02-tasks-all-work-wbs-hierarchy.png` | All Work WBS Hierarchy — World Cheese Championship & ICF-STD-202 multi-level deliverables |
| 03 | `docs/images/readme/03-tasks-approvals-inbox.png` | Approvals Inbox — executive grant & logistics decisions governed by no-self-approval |
| 04 | `docs/images/readme/04-tasks-my-time-tracking.png` | My Time — weekly billable & internal effort log across ICF operations |
| 05 | `docs/images/readme/05-tasks-workflow-templates.png` | Workflow Templates — repeatable Standards Publication & Cave Accreditation playbooks |
| 06 | `docs/images/readme/06-meetings-and-agendas-hub.png` | Meetings & Agendas (`/app/meetings`) — ICF Q4 Executive Board Review with agenda items & attendees |
| 07 | `docs/images/readme/07-chief-of-staff-tasks-copilot.png` | Chief of Staff AI Copilot — live grounded Tasks, Approvals & Meetings briefing |

## Visual Quality Gate & Live Integration Verification

Inspect every PNG visually (`< 500 KB`, `0` console errors, zero `undefined` or raw UUID leaks) and run:

```bash
pnpm run test:integration:live
```
