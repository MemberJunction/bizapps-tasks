---
"@mj-biz-apps/tasks-entities": minor
---

MJ's System role (held only by the system user) gets full, unfiltered access to the nine meetings entities, as it has on MJ core's own row-filtered entities. Since Wave 6 removed the Developer and Integration grants, a server routine acting as the system user could not read a Private meeting it does not attend, so an app scheduling a meeting on a person's behalf had its attendee rows refused ("The meeting was not found, or you may not see it."). The Tasks entity's `Configuration` (form layout plus Comments with Field Suggestions) is now set in one metadata file: two files set it to different values, which mj-sync refuses.
