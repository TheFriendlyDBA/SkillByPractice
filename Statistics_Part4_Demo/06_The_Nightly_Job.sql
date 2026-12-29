/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

The nightly job, in this order: indexes first, statistics second.
Put it in a SQL Server Agent job, one step per database.
*****************************************************************************************/
USE SupportDemo;
GO
-- Step 1: your index maintenance, as you have it today

-- Step 2: every statistics object with changes, in this database
EXEC sp_updatestats;
GO
-- Step 3: is anything left? NORECOMPUTE, or statistics that are still old
SELECT OBJECT_NAME(s.object_id) AS table_name, s.name, s.no_recompute,
       p.last_updated, p.rows, p.modification_counter
FROM sys.stats AS s
JOIN sys.tables AS t ON t.object_id = s.object_id
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.no_recompute = 1 OR p.modification_counter > 0
ORDER BY p.modification_counter DESC;
GO
-- The same check with our free tool, if sp_Stats is installed
EXEC sp_Stats;
GO
