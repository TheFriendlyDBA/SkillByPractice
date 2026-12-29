/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: a new index brings its own statistics. They decide between a seek and a scan.
*****************************************************************************************/
USE StatisticsDemo;
GO
-- 1a. One index on Status
CREATE INDEX IX_Orders_Status ON dbo.Orders (Status);
GO
-- 1b. The statistics came with it, with the same name
SELECT s.name, s.auto_created, s.user_created, p.last_updated, p.rows, p.rows_sampled
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 1c. Header, density, histogram
DBCC SHOW_STATISTICS ('dbo.Orders', 'IX_Orders_Status');
GO
-- 1d. Is it true? Count the real rows
SELECT Status, COUNT(*) AS Orders
FROM dbo.Orders
GROUP BY Status
ORDER BY Status;
GO
-- 1e. Few rows expected: seek
SELECT OrderID, CustomerID, OrderTotal
FROM dbo.Orders
WHERE Status = 'Pending';
GO
-- 1f. Many rows expected: scan
SELECT MAX(OrderTotal) AS BiggestOrder
FROM dbo.Orders
WHERE Status = 'Delivered';
GO
