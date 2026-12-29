/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Four ways to check statistics. They only read.
*****************************************************************************************/
USE StatisticsDemo;
GO
-- 1. In the actual plan: compare estimated rows with actual rows

-- 2. How many changes since the last update?
SELECT s.name, p.last_updated, p.rows, p.rows_sampled, p.modification_counter
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 3. What does SQL Server believe? The histogram as a normal query
SELECT h.range_high_key, h.equal_rows, h.range_rows, h.average_range_rows
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_histogram(s.object_id, s.stats_id) AS h
WHERE s.object_id = OBJECT_ID('dbo.Orders') AND s.name = 'IX_Orders_Status';
GO
-- 4. Are the settings right?
SELECT name, is_auto_create_stats_on, is_auto_update_stats_on, is_auto_update_stats_async_on
FROM sys.databases
WHERE name = DB_NAME();
GO
