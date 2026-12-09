---
'@mj-biz-apps/tasks-entities': minor
---

Fix PostgreSQL 17 clean-room apply failures in `migrations-pg/V202611171200__v1.14.x__Meetings.pg.sql` (convert integer booleans `0`/`1` in `EntityPermission` inserts and `COALESCE(..., 0) = 0` checks to `FALSE`/`TRUE`).
