# FriendlyDBA Toolkit

Free, lightweight SQL Server scripts for a DBA's daily work, by **The Friendly DBA**.
They read only Microsoft's DMVs, fetch no query plans and use no loops, so they are safe to run
on busy servers.

**Works on SQL Server 2017 and higher.** One set of scripts for every version; features from newer
versions are used only when the server has them. Lab-tested on SQL Server 2017 CU31 + KB5136062,
2019 CU32, 2022 CU28 and 2025 CU11 (December 2026).

## What is inside

### Sessions: who is running what, and who is blocking whom
| Script | What it gives you |
|---|---|
| `Sessions/01_fn_GetSessionsActivity.sql` | `fn_GetSessionsActivity(@spid)`: every user session, like a better `sp_who2`: running time, waits, query text, SQL Agent job names, a ready-to-run query-plan lookup. Add your own `WHERE`. |
| `Sessions/02_sp_Sessions.sql` | `sp_Sessions`: a **blocking tree** (lead blocker first, level, chain, sessions blocked), then all sessions, blockers and longest-running first. `@showThreadLevelDetail = 1` shows every thread of a parallel query. |
| `Sessions/03_fn_GetLockInfo.sql` | `fn_GetLockInfo(@spid, @database)`: locks per session with table names, lock counts and **who blocks each waiting lock**. Never hangs on a table being created in an open transaction. |

## Install
Run in **master**, in this order (each folder also has a `00_Install.sql` for SSMS SQLCMD mode):
1. `Sessions/01_fn_GetSessionsActivity.sql`
2. `Sessions/02_sp_Sessions.sql`
3. `Sessions/03_fn_GetLockInfo.sql`
Permission needed: `VIEW SERVER STATE` (SQL 2022+: `VIEW SERVER PERFORMANCE STATE`).
Re-running a script upgrades it in place, including from the older multi-statement versions.

## Quick start
## Try them safely

## Licence
Free to download and use for personal, educational and internal corporate purposes, provided the
header in each script is kept. Redistribution or sale, in whole or in part, is not allowed without
the author's written consent. © The Friendly DBA
