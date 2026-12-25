# sp_Estimates: design

## The question it answers
"A backup, restore or index rebuild is running. **How far is it, and when will it finish?**"

## How it works

```
sys.dm_exec_requests ──► running backup / restore / index operations
        │
        ├─ backup, restore ─────────────────────► SQL Server's own percent and time left
        │
        ├─ resumable rebuild ───────────────────► SQL Server's percent, read twice
        │                                         time left = percent still to do / percent per second
        │
        ├─ normal rebuild (percent always 0) ───► sys.dm_exec_query_profiles, read twice
        │                                         percent   = rows done / rows total
        │                                         time left = rows still to do / rows per second
        │
        └─ reorganize ──────────────────────────► percent only (moves in big steps)

sys.index_resumable_operations (each database) ─► PAUSED operations + the RESUME command
fn_GetSessionsActivity (Sessions folder) ──────► login, job, waits, CPU, reads, query text
                         all of it ─────────────► one result set: blocked, running, paused
```

## Code, step by step (numbers match the comments in the script)
| Step | What it does | Why |
|---|---|---|
| 1 | Finds the operations in `sys.dm_exec_requests` | One read, everything else builds on it |
| 1 | Reads `fn_GetSessionsActivity` and task counts for those sessions | The same details as `sp_Sessions`, from the same code |
| 2 | Finds the real target from `sys.dm_tran_locks` | A RESTORE runs from master, so its `database_id` is the wrong one |
| 3 | Lists databases it may read, then gets table names with NOLOCK | `OBJECT_NAME()` would wait for the rebuild's Sch-M lock |
| 4 | Reads row counts, waits `@sampleSeconds`, reads again | Current speed. Time since the batch started is wrong in jobs that rebuild many indexes |
| 4 | Reads the percent of resumable rebuilds twice too | After a RESUME, SQL Server's own time left is far too low: it divides the total percent by the time since the resume |
| 4 | Ignores plans that do not insert into an index | A partitioned rebuild first runs a statistics query (`StatMan`), which looked like 99.9 % |
| 5 | Lists paused resumable operations | They wait until somebody resumes them |
| 6 | Builds the result and a `note` per row | Says when a number is missing or not to be trusted |

A build that sorts has two passes (read, then write sorted rows), so the sort's rows count as
a second half of the work.

## Output
The estimate columns come first, then the columns of `sp_Sessions` with the same names and order.
Left out: `Query_plan` and `plan_handle` (use `sp_Sessions @spid = <session_id>`), and its
`percent_complete`, which is 0 for a normal rebuild. Its `ddhhmmss` is called `running_for_ddhhmmss` here.

| Column | Meaning |
|---|---|
| `time_left_ddhhmmss` | Still to go, dd:hh:mm:ss (estimate) |
| `estimated_finish_time` | Server time now + time left (estimate) |
| `running_for_ddhhmmss` | Since the whole batch started, dd:hh:mm:ss (measured) |
| `target_database` / `database` | The database being worked on / the session's own, often master for a restore |

Reads and writes are the session's own counters. For a backup or restore they do not show the data copied.

## When something goes wrong
| Situation | What you see |
|---|---|
| Lightweight profiling is off | percent empty, the note says what to turn on |
| Rebuild is blocked | `BLOCKED`, the blocker, no time left |
| Catalog locked for more than 2 s | The rest of the report, with a printed message |
| Closed AUTO_CLOSE database | Skipped and a message printed: checking it would start it up |
| AG secondary that refuses connections | Skipped |
| Operation ends during the sample | Its row is left out |

## Limits
- All times are estimates at the current speed. A restore's recovery phase, after 100 %, has none.
- The start of a restore reads slow, because creating the files is part of the elapsed time.
- Speed is measured over a short sample. A sorting build, or a busy disk, can make it swing a lot:
  in the lab a rebuild sharing the disk with a backup showed 77 s left and finished within 15 s.
  Run it twice, or use a longer `@sampleSeconds`.
- `ALTER INDEX ALL`: the numbers are for the index being built now.

## Dependencies
`Sessions/01_fn_GetSessionsActivity.sql`, used as it is. If it is missing, sp_Estimates says so and
stops. Permission `VIEW SERVER STATE`
(SQL 2022+: `VIEW SERVER PERFORMANCE STATE`). No AI runs inside it; Claude Code was used to build it.

## Tests
Lab-tested 12/2026 on SQL Server 2017 (14.0.3580.5), 2019 (15.0.4430.1), 2022 (16.0.4235.2 and
16.0.4325.4) and 2025 (17.0.5065.9): backup, restore, offline / online / partitioned / resumable /
columnstore / heap rebuilds, ALTER INDEX ALL, reorganize, blocked and paused operations, and names
with quotes and brackets. Parallel rebuilds and CREATE INDEX with a sort: 2022 only.

On short runs, backup and rebuild estimates were within about 3 seconds of the real finish on every
version. SQL 2017 without trace flag 7412 shows a normal rebuild with a note but no percent; with it, all works.

Not tested yet: an AG secondary, and a login without sysadmin.
