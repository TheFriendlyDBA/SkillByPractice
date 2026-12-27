/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: SUM with OVER, the way most people write it. No word about the rows to add,
so SQL Server uses its default: RANGE UNBOUNDED PRECEDING.
Fast to write, but two orders in the same second get the same total.
Same slice as TEST 1: the 2,400 best customers.
Run it twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test3;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS RunningTotal
INTO #Test3
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO
SET STATISTICS IO, TIME OFF;
GO
