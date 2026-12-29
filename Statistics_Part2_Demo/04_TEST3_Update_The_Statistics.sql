/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: update the statistics, and change nothing else.
*****************************************************************************************/
USE SupportDemo;
GO
SET STATISTICS TIME ON;
GO
-- 3a. One command
UPDATE STATISTICS dbo.Orders;
GO
-- 3b. The same support screen
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
-- 3c. What do the statistics say now?
SELECT h.range_high_key AS Status, h.equal_rows AS expected_rows
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_histogram(s.object_id, s.stats_id) AS h
WHERE s.object_id = OBJECT_ID('dbo.Orders') AND s.name = 'IX_Orders_Status';
GO
