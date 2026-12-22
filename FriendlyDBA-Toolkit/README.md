# FriendlyDBA Toolkit

Free, lightweight SQL Server scripts for a DBA's daily work, by **The Friendly DBA**.
They read only Microsoft's DMVs, fetch no query plans and use no loops, so they are safe to run
on busy servers.

**Works on SQL Server 2017 and higher.** One set of scripts for every version; features from newer
versions are used only when the server has them. Lab-tested on SQL Server 2017 CU31 + KB5136062,
2019 CU32, 2022 CU28 and 2025 CU11 (December 2026).

## What is inside

## Install
Run in **master**, in this order (each folder also has a `00_Install.sql` for SSMS SQLCMD mode):
Permission needed: `VIEW SERVER STATE` (SQL 2022+: `VIEW SERVER PERFORMANCE STATE`).
Re-running a script upgrades it in place, including from the older multi-statement versions.

## Quick start
## Try them safely

## Licence
Free to download and use for personal, educational and internal corporate purposes, provided the
header in each script is kept. Redistribution or sale, in whole or in part, is not allowed without
the author's written consent. © The Friendly DBA
