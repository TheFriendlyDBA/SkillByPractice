/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: every index is rebuilt, and the query is still slow.

PROBLEM : the statistics of a column without an index are old.
SYMPTOMS: all index statistics are fresh, and the estimate is still wrong.
SOLUTION: UPDATE STATISTICS ... WITH COLUMNS
*****************************************************************************************/
USE SupportDemo;
GO
SET STATISTICS TIME ON;
GO
-- 1a. A normal day. Status has no index, so SQL Server creates _WA_Sys statistics
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
-- 1b. The payment system fails: 100,000 orders get stuck
UPDATE TOP (100000) dbo.Orders SET Status = 'Pending' WHERE Status = 'Processing';
GO
-- 1c. The nightly job: rebuild every index
ALTER INDEX ALL ON dbo.Orders REBUILD;
GO
-- 1d. Which statistics are fresh, and which are old?
SELECT s.name, c.name AS column_name, p.last_updated, p.rows_sampled, p.modification_counter
FROM sys.stats AS s
JOIN sys.stats_columns AS sc ON sc.object_id = s.object_id AND sc.stats_id = s.stats_id
JOIN sys.columns AS c ON c.object_id = sc.object_id AND c.column_id = sc.column_id
CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS p
WHERE s.object_id = OBJECT_ID('dbo.Orders');
GO
-- 1e. The support screen, the next morning
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
-- 1f. The fix: only the statistics that do not belong to an index
UPDATE STATISTICS dbo.Orders WITH COLUMNS;
GO
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
