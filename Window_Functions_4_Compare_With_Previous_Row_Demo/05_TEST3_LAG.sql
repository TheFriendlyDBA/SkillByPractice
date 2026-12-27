/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: LAG. Read the orders once, in order, and remember the row before.
In the plan: one read of the table, one Sort.
Want to compare the work of one core? Add OPTION (MAXDOP 1) at the end of the query.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- TEST 3
DROP TABLE IF EXISTS #Test3;
GO
WITH WithPrevious AS
(
    SELECT CustomerID, OrderDate, Amount,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate,
           LAG(Amount)    OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount
    FROM dbo.Orders
)
SELECT CustomerID,
       MAX(DATEDIFF(DAY, PrevDate, OrderDate)) AS LongestGapDays,
       MIN(Amount - PrevAmount)                AS BiggestDrop
INTO #Test3
FROM WithPrevious
GROUP BY CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO
