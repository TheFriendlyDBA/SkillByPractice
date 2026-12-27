/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. No tiebreaker: which of two orders in the same second is "latest" is up to SQL Server.
9b. Customers without orders disappear. OUTER APPLY keeps them.
9c. DISTINCT used to hide duplicates that a join made. EXISTS never makes them.
    Here SQL Server builds the same plan for both, so EXISTS is not faster. It says what we
    mean, and it stays correct when someone adds a column to the SELECT later.
9d. SELECT * makes the Sort carry every column: compare the memory grants.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Customers whose latest order is a tie. Without OrderID in the ORDER BY,
--     nothing guarantees which of the two orders you get.
SELECT COUNT(*) AS CustomersWithATie
FROM (SELECT CustomerID, OrderDate,
             ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC, OrderID DESC) AS rn,
             LEAD(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC, OrderID DESC) AS NextDate
      FROM dbo.Orders) AS x
WHERE rn = 1 AND NextDate = OrderDate;
GO

-- 9b. CROSS APPLY drops customers with no orders, OUTER APPLY keeps them (NULL order)
SELECT (SELECT COUNT(*) FROM dbo.Customers AS c
        CROSS APPLY (SELECT TOP (1) o.OrderID FROM dbo.Orders AS o WHERE o.CustomerID = c.CustomerID
                     ORDER BY o.OrderDate DESC, o.OrderID DESC) AS x) AS CrossApply_Rows,
       (SELECT COUNT(*) FROM dbo.Customers AS c
        OUTER APPLY (SELECT TOP (1) o.OrderID FROM dbo.Orders AS o WHERE o.CustomerID = c.CustomerID
                     ORDER BY o.OrderDate DESC, o.OrderID DESC) AS x) AS OuterApply_Rows;
GO

SET STATISTICS IO, TIME ON;
GO

-- 9c. Customers who ordered in 2025: DISTINCT after a join, then EXISTS
DROP TABLE IF EXISTS #Distinct;
GO
SELECT DISTINCT c.CustomerID, c.CustomerName, c.Country
INTO #Distinct
FROM dbo.Customers AS c
JOIN dbo.Orders    AS o ON o.CustomerID = c.CustomerID
WHERE o.OrderDate >= '2025-01-01';
GO
DROP TABLE IF EXISTS #Exists;
GO
SELECT c.CustomerID, c.CustomerName, c.Country
INTO #Exists
FROM dbo.Customers AS c
WHERE EXISTS (SELECT 1 FROM dbo.Orders AS o
              WHERE o.CustomerID = c.CustomerID AND o.OrderDate >= '2025-01-01');
GO

-- 9d. TEST 3 with every column: the Sort now carries the address of 20 million orders
DROP TABLE IF EXISTS #Wide;
GO
WITH Numbered AS
(
    SELECT *, ROW_NUMBER() OVER (PARTITION BY CustomerID
                                 ORDER BY OrderDate DESC, OrderID DESC) AS rn
    FROM dbo.Orders
)
SELECT *
INTO #Wide
FROM Numbered
WHERE rn = 1;
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT (SELECT COUNT(*) FROM #Distinct) AS Distinct_Rows, (SELECT COUNT(*) FROM #Exists) AS Exists_Rows;
GO
