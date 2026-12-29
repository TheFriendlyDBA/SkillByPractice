/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: one word turns the automatic update off, for one statistics object.
*****************************************************************************************/
USE SupportDemo;
GO
-- 3a. An old script, with one word too many
UPDATE STATISTICS dbo.Orders IX_Orders_Status WITH FULLSCAN, NORECOMPUTE;
GO
-- 3b. 150,000 changes. That is over the limit of 141,421
UPDATE TOP (150000) dbo.Orders SET Status = 'Returned' WHERE Status = 'Cancelled';
GO
-- 3c. This query should start the automatic update. Compare estimated and actual rows
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE Status = 'Returned' OPTION (RECOMPILE);
GO
-- 3d. The database setting says ON
SELECT name, is_auto_update_stats_on FROM sys.databases WHERE name = DB_NAME();
GO
-- 3e. Find every statistics object with NORECOMPUTE
SELECT OBJECT_NAME(object_id) AS table_name, name, no_recompute FROM sys.stats WHERE no_recompute = 1;
GO
-- 3f. sp_updatestats updates it, but look at rows_sampled and no_recompute
EXEC sp_updatestats;
GO
SELECT s.name, p.last_updated, p.rows_sampled, p.modification_counter, s.no_recompute
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 3g. The fix: update it once without the word
UPDATE STATISTICS dbo.Orders IX_Orders_Status WITH FULLSCAN;
GO
SELECT s.name, p.last_updated, p.rows_sampled, p.modification_counter, s.no_recompute
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
