---
name: refresh-readme-screenshots
description: Deterministically re-seed the public-safe More Cheese (ICF) BizApps Tasks & Meetings dataset and regenerate all 7 HiDPI marketing screenshots in docs/images/readme/ using playwright-cli with zero console errors.
---

# Refresh README & Showcase Screenshots (`bizapps-tasks`)

Use this skill whenever BizApps Tasks (`My Work`, `All Work`, `Approvals`, `My Time`, `Templates`), Meetings (`/app/meetings`), or Chief of Staff Tasks/Meetings skills change and `docs/images/readme/01-*.png`..`07-*.png` need to be refreshed.

## Pre-Flight Checklist

1. Confirm `MJAPI` (`:4135`) and `MJExplorer` (`:4205`) are running with `MJ_DEV_AUTH_DEFAULT_EMAIL=claire.dubois@morecheese.org` (*Claire Dubois*, Managing Director, ICF).
2. Confirm `playwright-cli` is available (`which playwright-cli`).
3. Keep all data 100% public-safe International Cheese Federation (`@morecheese.org`) personas and programs.

## Workflow

### Step 1: Seed the Showcase Dataset (Idempotent)

```bash
pnpm run seed:showcase
```

### Step 2: Capture All 7 HiDPI Screenshots

```bash
pnpm run screenshots:refresh
```

### Step 3: Mandatory Visual Inspection

Read every PNG in `docs/images/readme/` and confirm `< 500 KB`, `0` console errors, zero `undefined`, raw UUIDs, or empty tables, and clean ICF (`@morecheese.org`) branding.

### Step 4: Verify Live Integration Suite

```bash
pnpm run test:integration:live
```

Confirm all 7 live checks (including terminal `TaskOrchestrationService.RecordDecision` regression check + post-close `CLOSED_TASK_DECISION_REFUSAL` proof, WBS/Meeting CRUD, multi-persona GraphQL & self-approval isolation, and live-LLM Chief of Staff briefing) pass.
