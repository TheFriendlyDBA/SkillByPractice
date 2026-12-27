/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: SUM OVER, with the filter outside. Total first, then keep only December.
The December report: every order of December 2025, next to the all-time total of its customer.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test3;
GO
WITH WithTotal AS
(
    SELECT OrderID, CustomerID, OrderDate, Amount,
           SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
    FROM dbo.Orders                                          -- all orders: the total needs them
)
SELECT OrderID, CustomerID, Amount, CustomerTotal
INTO #Test3
FROM WithTotal
WHERE OrderDate >= '2025-12-01' AND OrderDate < '2026-01-01';   -- outside: only what we show
GO
SET STATISTICS IO, TIME OFF;
GO
