---
"@mj-biz-apps/tasks-server": minor
---

Distill the 9 MJ 6.3 (`next`-only) edge migrations into a single consolidated migration pair (`V202612180000__v7.0.x__MJ_6_3_Consolidated_Edge.sql` / `.pg.sql`) stamped +1 week after the latest `lts/6.2` migration (`V202612101500__v1.16.x__Metadata_Sync.sql`), fix pre-existing PG 17 SQL errors in the consolidated PostgreSQL counterpart, and port the band-aware migration timestamp watermark check to `changes.yml`.
