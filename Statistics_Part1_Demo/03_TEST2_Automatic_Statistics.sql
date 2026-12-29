/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: SQL Server creates statistics by itself, for a column without an index.
*****************************************************************************************/
USE StatisticsDemo;
GO
-- 2a. Which statistics exist now?
SELECT s.name, c.name AS column_name, s.auto_created
FROM sys.stats AS s
JOIN sys.stats_columns AS sc ON sc.object_id = s.object_id AND sc.stats_id = s.stats_id
JOIN sys.columns AS c ON c.object_id = sc.object_id AND c.column_id = sc.column_id
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 2b. Filter on a column without an index
SELECT COUNT(*) AS Orders
FROM dbo.Orders
WHERE OrderTotal > 400
OPTION (RECOMPILE);
GO
-- 2c. Now run 2a again: there is a new one, _WA_Sys_...
SELECT s.name, c.name AS column_name, s.auto_created, p.rows, p.rows_sampled
FROM sys.stats AS s
JOIN sys.stats_columns AS sc ON sc.object_id = s.object_id AND sc.stats_id = s.stats_id
JOIN sys.columns AS c ON c.object_id = sc.object_id AND c.column_id = sc.column_id
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
