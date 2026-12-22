# Tempdb tools: design

## The question they answer
"tempdb is filling up or slow. **Who is using how much, and what is the overall picture?**"

## The two objects

| Object | What it is | Use it for |
|---|---|---|
| `fn_GetTempdbUsage(@spid)` | Inline function, one row per session | "Who is using tempdb?" Add your own WHERE / ORDER BY. |
| `sp_Tempdb @top, @spid` | Procedure, a full report | "What is going on in tempdb?" One command, all the answers. |

`fn_GetTempdbUsage` joins to `fn_GetSessionsActivity` (Sessions folder) for login, program,
query text and waits, so the two toolkits show the same details the same way.

## Where tempdb space goes (and how each part is measured)

```
tempdb data files (tempdb.sys.dm_db_file_space_usage)
├── user objects      #temp tables, table variables      -> per session
├── internal objects  sorts, hash spills, spools, cursors -> per session
├── version store     row versions (RCSI, SNAPSHOT,       -> per database that makes them,
│                     triggers, online index builds)         held by the oldest snapshot transaction
├── other             cached temp tables, deferred drops, -> no session owns it
│                     IAM and system pages
└── free
tempdb log (sys.dm_db_log_stats(2))                       -> per open transaction
```

Per session "now" = **completed tasks** (`sys.dm_db_session_space_usage`)
+ **running tasks** (`sys.dm_db_task_space_usage`), allocated minus deallocated pages.
The session view only adds a task's pages when the task ends, so it alone misses running queries.

**Dropped temp tables (deferred drop).** A dropped temp table is freed by a background task.
Its pages are counted in the session's `user_objects_deferred_dealloc_page_count`, never as
deallocated, so the function subtracts them. A *running* task has no such column (SQL 2017-2025),
so a batch that creates and drops temp tables in a loop looks bigger than it is until it ends:
`space_is_estimate = 1` marks those rows. Lab check on SQL 2019: one session looping a procedure
that makes and drops two small #tables showed 227 MB after 8 s while it held nothing.
Nothing in SQL Server separates those dropped tables from live ones: while the cleanup runs behind,
they stay in `tempdb.sys.objects` and keep their pages (about 3,000 of them, 427 MB, in that lab run,
all gone 5 s after the load stopped). So `sp_Tempdb` compares the session total with tempdb's own
user-object total and raises an INFO finding when the session numbers are estimates.

## sp_Tempdb result sets
1. **Summary**: one row. Size, used, free, the split above, log, files vs CPUs.
2. **Findings**: health checks with severity and what to do (file count and size, growth,
   free space, version store, old snapshot transactions, log, contention, RG limits).
3. **Top consumers**: top @top sessions from `fn_GetTempdbUsage`.
4. **Version store by database**: which databases create row versions, and why (RCSI / SNAPSHOT).
5. **Oldest snapshot transactions**: who keeps the version store from being cleaned up.
6. **Files**: one row per file. Unequal sizes or growth stand out.
7. **Contention now**: PAGELATCH waits on tempdb pages, sorted into PFS / GAM / SGAM / other.
   On SQL 2019+ the busiest "other" pages are looked up with `sys.dm_db_page_info` and named
   (read WITH (NOLOCK) from tempdb.sys.objects), so they show as **metadata (system table)**
   or **object page**.
8. **Workload groups** (SQL 2025+ only): tempdb space per Resource Governor group and limit hits.

## Version support: SQL Server 2017 and higher
One set of scripts for every version (no per-version copies). Lab-tested on
SQL Server 2017 CU31 + KB5136062 (14.0.3580.5), 2019 CU32, 2022 CU28 and 2025 CU11 (12/2026).
| Feature | From | How it is handled |
|---|---|---|
| All DMVs used by the function | 2017 | Used directly |
| `is_accelerated_database_recovery_on` | 2019 | Dynamic SQL, only if the column exists |
| Memory-optimized tempdb metadata | 2019 | `SERVERPROPERTY` (NULL on 2017) |
| GAM/SGAM latch fix | 2022 | Findings give version-aware advice |
| tempdb space resource governance | 2025 | Dynamic SQL, result set 8 only if the columns exist |

## Contention: page types
From `resource_description` `2:<file>:<page>` of PAGELATCH waits:
PFS = page 1 or every 8,088 pages; GAM = page 2 or every 511,232 pages;
SGAM = page 3 or every 511,232 pages + 1; anything else = object or system table (metadata) page.

## Lightweight on purpose
One read of each DMV into temp tables, no query plans, no cursors, no loops.
