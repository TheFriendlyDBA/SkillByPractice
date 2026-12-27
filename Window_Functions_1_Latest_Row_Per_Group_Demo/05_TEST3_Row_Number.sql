/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: ROW_NUMBER. Number each customer's orders, newest first, and keep number 1.
It reads the table once. Look for the Sort in the plan, and its memory grant.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test3;
GO
WITH Numbered AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY OrderDate DESC, OrderID DESC) AS rn   -- OrderID is the tiebreaker
    FROM dbo.Orders
)
SELECT CustomerID, OrderID, OrderDate, Amount
INTO #Test3
FROM Numbered
WHERE rn = 1;
GO
SET STATISTICS IO, TIME OFF;
GO
