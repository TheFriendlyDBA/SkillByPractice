/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the payment system fails, and 100,000 orders get stuck.

PROBLEM : the same query, the same index, and suddenly it is slow.
SYMPTOMS: 50 rows estimated, 100,050 rows returned. Automatic update is ON.
SOLUTION: TEST 3
*****************************************************************************************/
USE SupportDemo;
GO
SET STATISTICS TIME ON;
GO
-- 2a. The payment system fails
UPDATE TOP (100000) dbo.Orders SET Status = 'Pending' WHERE Status = 'Processing';
GO
-- 2b. The same support screen
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
-- 2c. Is automatic update ON?
SELECT name, is_auto_update_stats_on FROM sys.databases WHERE name = DB_NAME();
GO
-- 2d. Changes since the last update, and the limit for an automatic update
SELECT s.name, p.last_updated, p.rows, p.modification_counter,
       CONVERT(int, SQRT(1000.0 * p.rows)) AS auto_update_limit
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 2e. Does it help to clear the plan cache?
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
