/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: the statistics were updated a second ago, and they missed a value.
*****************************************************************************************/
USE SupportDemo;
GO
-- 3a. An import: 1,000 orders in one block get a new status
UPDATE dbo.Orders SET Status = 'Imported' WHERE OrderID BETWEEN 15000001 AND 15001000;
GO
-- 3b. Update everything, with the default sample
UPDATE STATISTICS dbo.Orders;
GO
-- 3c. Compare estimated and actual rows
-- (A sample is random. If it finds the block on your server, repeat 3a and 3b with another block)
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE Status = 'Imported' OPTION (RECOMPILE);
GO
-- 3d. How many rows did SQL Server read?
SELECT s.name, c.name AS column_name, p.last_updated, p.rows_sampled, p.modification_counter
FROM sys.stats AS s
JOIN sys.stats_columns AS sc ON sc.object_id = s.object_id AND sc.stats_id = s.stats_id
JOIN sys.columns AS c ON c.object_id = sc.object_id AND c.column_id = sc.column_id
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 3e. Read every row, and keep it like that for the next updates
UPDATE STATISTICS dbo.Orders WITH FULLSCAN, COLUMNS, PERSIST_SAMPLE_PERCENT = ON;
GO
SELECT COUNT(*) AS Orders FROM dbo.Orders WHERE Status = 'Imported' OPTION (RECOMPILE);
GO
