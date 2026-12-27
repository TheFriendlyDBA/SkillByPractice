/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION, TEST 4: say which rows to add, and add a tiebreaker.
  ROWS UNBOUNDED PRECEDING = from the first row of this customer to this row.
6a. The same slice as TEST 1, 2 and 3.
6b. Now all 20 million orders.
Are the four tests correct? File 06b runs them all and compares the totals.
Run it twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 6a. The 2,400 best customers
DROP TABLE IF EXISTS #Test4;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate, OrderID
                         ROWS UNBOUNDED PRECEDING) AS RunningTotal
INTO #Test4
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO

-- 6b. All 20 million orders
DROP TABLE IF EXISTS #Test4;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate, OrderID
                         ROWS UNBOUNDED PRECEDING) AS RunningTotal
INTO #Test4
FROM dbo.Orders;
GO
SET STATISTICS IO, TIME OFF;
GO
