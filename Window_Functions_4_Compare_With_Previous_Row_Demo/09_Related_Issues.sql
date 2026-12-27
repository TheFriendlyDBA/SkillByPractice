/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. Which filter is safe in WHERE? The PARTITION BY column is. A date is not.
9b. No tiebreaker: two orders in the same second, and "previous" can change.
9c. The number of rows back in a variable: the same answer, but another plan.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. One customer: the filter on CustomerID gives the same rows inside and outside
WITH Outside AS
(
    SELECT CustomerID, OrderID, OrderDate,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
    FROM dbo.Orders1M
)
SELECT COUNT(*) AS DifferentRows
FROM
(
    SELECT CustomerID, OrderID, OrderDate, PrevDate FROM Outside WHERE CustomerID = 1000
    EXCEPT
    SELECT CustomerID, OrderID, OrderDate,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID)
    FROM dbo.Orders1M WHERE CustomerID = 1000
) AS d;
GO

-- 9b. Orders with the same customer and the same second as the order before
SELECT COUNT(*) AS OrdersWithATie
FROM (SELECT OrderDate,
             LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
      FROM dbo.Orders1M) AS x
WHERE PrevDate = OrderDate;
GO

SET STATISTICS IO, TIME ON;
GO

-- 9c. One row back, written as a number
DROP TABLE IF EXISTS #Fixed;
GO
SELECT CustomerID, MIN(Amount - Prev) AS BiggestDrop
INTO #Fixed
FROM (SELECT CustomerID, Amount,
             LAG(Amount, 1) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS Prev
      FROM dbo.Orders1M) AS x
GROUP BY CustomerID;
GO

-- 9c. One row back, in a variable
DROP TABLE IF EXISTS #Variable;
GO
DECLARE @Back int = 1;
SELECT CustomerID, MIN(Amount - Prev) AS BiggestDrop
INTO #Variable
FROM (SELECT CustomerID, Amount,
             LAG(Amount, @Back) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS Prev
      FROM dbo.Orders1M) AS x
GROUP BY CustomerID;
GO

-- 9c. The fix: OPTION (RECOMPILE), so SQL Server sees the 1
DROP TABLE IF EXISTS #Recompiled;
GO
DECLARE @Back int = 1;
SELECT CustomerID, MIN(Amount - Prev) AS BiggestDrop
INTO #Recompiled
FROM (SELECT CustomerID, Amount,
             LAG(Amount, @Back) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS Prev
      FROM dbo.Orders1M) AS x
GROUP BY CustomerID
OPTION (RECOMPILE);
GO
SET STATISTICS IO, TIME OFF;
GO

SELECT COUNT(*) AS DifferentRows FROM (SELECT * FROM #Fixed EXCEPT SELECT * FROM #Variable) AS a;
GO

-- PRACTICE: show the orders where a customer spent more than twice the amount of the order before.
-- Only for 2025, and don't lose the previous order of the first order in 2025.
