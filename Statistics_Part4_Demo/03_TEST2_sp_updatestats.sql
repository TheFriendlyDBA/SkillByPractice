/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: one more step in the job, for the whole database.
*****************************************************************************************/
USE SupportDemo;
GO
-- 2a. Read the messages: which statistics were updated, and which were not?
EXEC sp_updatestats;
GO
-- 2b. The statistics after the job
SELECT s.name, p.last_updated, p.rows_sampled, p.modification_counter, s.no_recompute
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
