# sp_Stats: design

## The question it answers
"**Which statistics are out of date, and will SQL Server update them by itself?**"

## How it works

```
sys.stats + sys.indexes ─────► which statistics exist, and who made them (INDEX, SYSTEM, CUSTOM)
sys.dm_db_stats_properties ──► last update, changes since then, sample
sys.partitions ──────────────► rows in the table now ──► automatic update limit
sys.stats_columns ───────────► column names
              all of it ─────► one row per statistic: status first, update command last
```

It lives in master and reads the database you are in, or the one in `@database`.

## The automatic update limit
| Table rows (n) | Changes needed |
|---|---|
| 500 or fewer | 500 |
| More, compatibility level 130+ (or trace flag 2371) | the smaller of `500 + 0.20 * n` and `SQRT(1000 * n)` |
| More, compatibility level 120 or lower | `500 + 0.20 * n` |

Example: 200,000 rows need 14,142 changes, 20 million rows need 141,421. On an old compatibility
level, 200,000 rows need 40,500. This is Microsoft's published formula, so treat it as a close guide.

## Status
| Status | Meaning |
|---|---|
| `NEVER UPDATED` | The table has rows, the statistic has no data |
| `AUTO-UPDATE OFF` | Has changes, and SQL Server will not update it: NORECOMPUTE, or the database setting is OFF |
| `LIMIT REACHED` | The next query that needs it updates it first |
| `BELOW LIMIT` | Has changes, not enough for an automatic update |
| `NO CHANGES` | Nothing changed since the last update |
| `EMPTY TABLE` | No rows |
| `COLUMNSTORE` | Belongs to a columnstore index, normally without data |
| `NO PERMISSION` | You may not read this statistic |

## Choices
| Choice | Why |
|---|---|
| Name `sp_Stats` | SQL Server already has system procedures `sp_statistics` and `sp_updatestats` |
| `auto_created = 1`, not `LIKE '_WA%'` | In LIKE, `_` means any character. The flag is exact |
| Each source is read once into a temp table | One big query took over 6 seconds on SQL Server 2025 |
| `NO PERMISSION` is its own status | Without it, such a statistic looked like `NEVER UPDATED` |
| Shows the update command, never runs it | The tool only reads |

## When something goes wrong
| Situation | What you see |
|---|---|
| A table is locked by a schema change | It stops after 2 seconds with a message |
| First run in a database | Can take a few seconds while SQL Server compiles it (seen on 2025), then well under a second |
| Wrong `@type`, `@orderBy`, `@database` or `@table` | A message that says what is wrong |

## Tests (December 2026)
SQL Server 2017, 2019, 2022 and 2025, with `99_Test.sql` and temp tables: every status, auto-update
turned off for the whole database, compatibility level 120, both limit formulas, the three types, a locked table, a user without
permission, wrong parameters. The number of statistics with changes was compared with a plain query
on the lab databases.
