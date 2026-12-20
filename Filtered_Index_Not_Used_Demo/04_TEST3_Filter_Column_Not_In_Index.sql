/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: the filtered index is used, but the filter column is not IN the index.
Problem:  IX_Orders_Open is filtered on Status, but Status is not a key or INCLUDE column.
          Ask for Status in the result and SQL Server goes back to the table for it,
          one key lookup per row, even though every row in that index is 'Open'.
Symptoms: 3a: filtered index scan only, a handful of reads on Orders.
          3b: filtered index scan + nested loops + key lookup (1,000 lookups), about 3,000 reads.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE FilteredIndexDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 3a. Open orders, the same columns as TEST 1
SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = 'Open'
ORDER BY o.OrderDate;
GO

-- 3b. The same query, and the Status column in the result
SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount, o.Status
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = 'Open'
ORDER BY o.OrderDate;
GO
