---
"@mj-biz-apps/tasks-ng": patch
"@mj-biz-apps/tasks-ng-widgets": patch
---

Replace undefined `--mj-*` CSS custom properties (`--mj-text-md` -> `--mj-text-base` in `WIDGET_STYLES`, and `--mj-brand-primary-subtle` -> `color-mix(in srgb, var(--mj-brand-primary, #0076b6) 8%, transparent)` in `MEETING_TOKENS_CSS`) and add `check:mj-tokens` token-gate enforcement against MemberJunction's design token allowlist.
