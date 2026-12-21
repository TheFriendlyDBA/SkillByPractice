# TEST 3 (command line): start SQL Server once with a trace flag

Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. No warranty.

Lab server used: VM01 (AG secondary, default instance MSSQLSERVER), 2026-12-20. Run in a Command Prompt **as administrator**.
For a named instance the service is `MSSQL$<name>` (e.g. `MSSQL$SQL2019`).
Both methods are ONE-OFF: the flag is not saved, the next normal start does not have it.

## 1. net start with a slash option
```cmd
net stop MSSQLSERVER /y
net start MSSQLSERVER /T3226
net start SQLSERVERAGENT
```
- `/y` answers yes to stopping SQL Server Agent too (it depends on SQL Server); start Agent again afterwards.
- Lab: `DBCC TRACESTATUS (3226, -1)` -> 1 / 1 / 0. The error log shows it on its own line:
  `Command Line Startup Parameters: -s "MSSQLSERVER" -T 3226` (the -T12606 from the registry is under "Registry startup parameters").
- `04_Check_Trace_Flags.sql` -> 3226 "WARNING: lost at the next restart".
- `net stop` + `net start` (no /T) -> only 12606 left (lab, 2:16:59 PM).

## 2. sqlservr.exe in a console window (troubleshooting only; explain only, not run on the AG nodes)
```cmd
net stop "MSSQL$SQL2019"
cd /d "C:\Program Files\Microsoft SQL Server\MSSQL15.SQL2019\MSSQL\Binn"
sqlservr.exe -s SQL2019 -T3226
```
- `-s` = instance name; you must be in that instance's `Binn` folder.
- The error log scrolls in the window. SQL Server runs as YOUR Windows account, not the service account.
- Stop it with Ctrl+C (answer Y), then `net start "MSSQL$SQL2019"`.

## 3. What not to type
| Typed | What happens |
|---|---|
| `-T3226` | Correct |
| `-t3226` | Lowercase t: SQL Server accepts it, but it "sets other internal trace flags that are required only by SQL Server support engineers" (Microsoft Learn) |
| `-T 3226` | Space: not tested (it could stop the service from starting); keep to `-T3226` |
