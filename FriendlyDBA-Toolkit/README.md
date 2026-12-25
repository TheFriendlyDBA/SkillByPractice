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
| `Sessions/02_sp_Sessions.sql` | `sp_Sessions`: a **blocking tree** (lead blocker first, level, chain, sessions blocked), then all sessions, blockers and longest-running first. `@showThreadLevelDetail = 1` shows every thread of a parallel query. `@showResourceGovernor = 1` adds each session's **workload group, resource pool, limits and whether it is held back right now**. |
| `Sessions/03_fn_GetLockInfo.sql` | `fn_GetLockInfo(@spid, @database)`: locks per session with table names, lock counts and **who blocks each waiting lock**. Never hangs on a table being created in an open transaction. |

### Tempdb: who is filling tempdb, and why
| Script | What it gives you |
|---|---|
| `Tempdb/01_fn_GetTempdbUsage.sql` | `fn_GetTempdbUsage(@spid)`: tempdb space per session: temp tables, sorts/spills/spools, the running query, tempdb log and snapshot transactions. |
| `Tempdb/02_sp_Tempdb.sql` | `sp_Tempdb`: the full picture: summary, **findings with what to do**, top consumers, version store and who holds it, files, live PFS/GAM/SGAM/metadata contention, and SQL 2025 Resource Governor tempdb limits. |

See `Tempdb/DESIGN.md` for how tempdb space is measured.

### Estimates: how far is it, and when will it finish
| Script | What it gives you |
|---|---|
| `Estimates/01_sp_Estimates.sql` | `sp_Estimates`: percent, **time left and finish time** of running backups, restores and index rebuilds, including normal rebuilds where SQL Server itself always shows 0 %. Also lists paused resumable operations with the command to resume them. Also shows the session details of `sp_Sessions`. On SQL Server 2017, normal rebuilds need trace flag 7412. |

See `Estimates/DESIGN.md` for how the time left is worked out.

## Install
Run in **master**, in this order (each folder also has a `00_Install.sql` for SSMS SQLCMD mode):
1. `Sessions/01_fn_GetSessionsActivity.sql`
2. `Sessions/02_sp_Sessions.sql`
3. `Sessions/03_fn_GetLockInfo.sql`
4. `Tempdb/01_fn_GetTempdbUsage.sql`
5. `Tempdb/02_sp_Tempdb.sql`
6. `Estimates/01_sp_Estimates.sql` (needs script 1)

Permission needed: `VIEW SERVER STATE` (SQL 2022+: `VIEW SERVER PERFORMANCE STATE`).
Re-running a script upgrades it in place, including from the older multi-statement versions.

## Quick start
```sql
EXEC sp_Sessions;                                   -- who is blocking whom, then every session
EXEC sp_Sessions @showThreadLevelDetail = 1;        -- every thread of parallel queries
EXEC sp_Sessions @showResourceGovernor = 1;         -- who is held back by Resource Governor
SELECT * FROM master.dbo.fn_GetLockInfo(NULL, NULL) WHERE request_status = 'WAIT';
EXEC sp_Tempdb;                                     -- the full tempdb report
SELECT * FROM master.dbo.fn_GetTempdbUsage(NULL) ORDER BY tempdb_mb DESC;
EXEC sp_Estimates;                                  -- time left for backups, restores, rebuilds
```

## Try them safely
Each folder has a `99_Test.sql` (LEARNING ONLY: run on a test or lab server, never in production)
that builds a small blocking chain or tempdb load so you can see the tools at work.

## Licence
Free to download and use for personal, educational and internal corporate purposes, provided the
header in each script is kept. Redistribution or sale, in whole or in part, is not allowed without
the author's written consent. © The Friendly DBA
