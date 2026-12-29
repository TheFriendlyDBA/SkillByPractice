/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the statistics are only a few minutes old, and the newest day is missing.
*****************************************************************************************/
USE SupportDemo;
GO
-- 2a. A new index on OrderDate, with fresh statistics. The newest order is from December 24
CREATE INDEX IX_Orders_OrderDate ON dbo.Orders (OrderDate);
GO
-- 2b. The next day: 100,000 new orders
INSERT dbo.Orders (OrderID, CustomerID, Status, OrderDate, OrderTotal, Notes)
SELECT 20000000 + n, n * 37 % 100003 + 1, 'Processing', '2026-12-25', n % 50000 / 100.0, ''
FROM (SELECT TOP (100000) CONVERT(bigint, ROW_NUMBER() OVER (ORDER BY (SELECT NULL))) AS n
      FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b) AS x;
GO
-- 2c. Where does the histogram end?
SELECT TOP (3) h.range_high_key, h.equal_rows
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_histogram(s.object_id, s.stats_id) AS h
WHERE s.object_id = OBJECT_ID('dbo.Orders') AND s.name = 'IX_Orders_OrderDate'
ORDER BY h.step_number DESC;
GO
SET STATISTICS TIME ON;
GO
-- 2d. The orders of the new day
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.OrderDate = '2026-12-25'
ORDER BY h.TotalSpent DESC;
GO
-- 2e. Update these statistics, and run it again
UPDATE STATISTICS dbo.Orders IX_Orders_OrderDate;
GO
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.OrderDate = '2026-12-25'
ORDER BY h.TotalSpent DESC;
GO
