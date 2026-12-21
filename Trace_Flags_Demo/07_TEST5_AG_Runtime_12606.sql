/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 5 (part 1): try to turn on trace flag 12606 at runtime on EVERY replica of an availability group.
LAB FINDING (2026-12-20): on SQL Server 2022 and 2025 DBCC TRACEON (12606, -1) gives NO error (only the
informational message "Ignoring trace flag 12606 ... can only be specified during server startup"),
writes NO error log line, and TRACESTATUS stays 0. This flag only works as a startup parameter (-T12606) +
restart: see 08 / 09 and 13_AG_Rolling_Restart_Runbook.md.
Lab: AG01 on SQL Server 2022 (VM03 primary, VM01 readable secondary).
12606 = Query Store for readable secondary replicas, SQL Server 2022 only, LIMITED PREVIEW,
"not intended for production deployments" (Microsoft Learn). SQL Server 2025 does not need it.

Video: shown on VM03, the AG01 primary (SQL Server 2022, 16.0.4235.2), before it got -T12606.
On an AG, run it on every replica by its own name, NOT the listener.
*****************************************************************************************/
USE master;
GO
-- 1. Where am I, and what is on now?
SELECT @@SERVERNAME AS server_name, SERVERPROPERTY('ProductVersion') AS version;
DBCC TRACESTATUS (12606, -1);
GO
-- 2. Try to switch it on globally, right now
DBCC TRACEON (12606, -1);
GO
-- 3. Check: still 0. And no 'DBCC TRACEON 12606' line in the error log (3226 does get one)
DBCC TRACESTATUS (12606, -1);
EXEC sys.sp_readerrorlog 0, 1, N'DBCC TRACEON 12606';
GO
