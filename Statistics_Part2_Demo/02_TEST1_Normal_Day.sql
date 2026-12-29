/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: a normal day. 50 orders wait for their payment.
*****************************************************************************************/
USE SupportDemo;
GO
CREATE INDEX IX_Orders_Status ON dbo.Orders (Status);
GO
SET STATISTICS TIME ON;
GO
-- 1a. The support screen: every pending order, with the history of the customer
SELECT o.OrderID, c.CustomerName, h.Orders, h.TotalSpent
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
JOIN (SELECT CustomerID, COUNT(*) AS Orders, SUM(OrderTotal) AS TotalSpent
      FROM dbo.Orders GROUP BY CustomerID) AS h ON h.CustomerID = o.CustomerID
WHERE o.Status = 'Pending'
ORDER BY h.TotalSpent DESC;
GO
-- 1b. What do the statistics say about Pending?
SELECT h.range_high_key AS Status, h.equal_rows AS expected_rows
FROM sys.stats AS s
CROSS APPLY sys.dm_db_stats_histogram(s.object_id, s.stats_id) AS h
WHERE s.object_id = OBJECT_ID('dbo.Orders') AND s.name = 'IX_Orders_Status';
GO
