---
"@mj-biz-apps/tasks-server": minor
---

Add BizApps Tasks Record Digest source metadata (`tasks.party.open`) for Person and Organization profiles along with the `TasksPartyOpenDigestProvider` server plugin, builder-and-audience RLS/FLS intersection, and startup-order-independent registry hook.

Prerequisites: requires MemberJunction `6.3.x` with Record Digests schema (`MJ: Record Digest Type Sources`) and `mj-bizapps-common >= 7.2.0` providing the canonical `common.person.professional` and `common.organization.profile` Record Digest Types.
