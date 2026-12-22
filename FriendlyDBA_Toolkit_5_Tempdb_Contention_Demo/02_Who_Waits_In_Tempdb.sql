/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEMPDB METADATA CONTENTION: what the sessions wait on
Problem:  40 report sessions create and drop temp tables as fast as they can. They queue on
          the same few tempdb pages, and the reports slow down.
Symptoms: many PAGELATCH_EX waits on tempdb pages (2:<file>:<page>), all on system tables.
Solution: sp_Tempdb names the page type and the system table, and says what to do.
Requires: FriendlyDBA Toolkit (Sessions + Tempdb) in master, TempdbDemo (01), Start-TempLoad.ps1 running.
*****************************************************************************************/
-- 1. how fast the reports run (the load writes calls per second here every 5 seconds)
SELECT TOP (3) at, calls AS calls_per_second FROM TempdbDemo.dbo.LoadResults ORDER BY at DESC;
GO

-- 2. what the sessions wait on right now
SELECT wait_type, COUNT(*) AS waiting_tasks, MIN(resource_description) AS example
FROM sys.dm_os_waiting_tasks
WHERE wait_type LIKE 'PAGELATCH%'
GROUP BY wait_type;
GO

-- 3. the full picture: findings + result set 7, contention now
EXEC master.dbo.sp_Tempdb @top = 3;
GO
