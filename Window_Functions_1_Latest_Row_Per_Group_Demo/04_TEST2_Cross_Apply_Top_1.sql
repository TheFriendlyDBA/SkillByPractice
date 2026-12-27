/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: CROSS APPLY with TOP (1). For each customer, go and fetch one order.
Only 10,000 of the 1,000,000 customers here (every 100th). Without the right index, all of
them took 10 minutes on our lab server (SQL Server 2025). File 06 runs it for everyone.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test2;
GO
SELECT c.CustomerID, x.OrderID, x.OrderDate, x.Amount
INTO #Test2
FROM dbo.Customers AS c
CROSS APPLY
(
    SELECT TOP (1) o.OrderID, o.OrderDate, o.Amount
    FROM dbo.Orders AS o
    WHERE o.CustomerID = c.CustomerID
    ORDER BY o.OrderDate DESC, o.OrderID DESC  -- OrderID is the tiebreaker
) AS x
WHERE c.CustomerID % 100 = 0;                -- every 100th customer
GO
SET STATISTICS IO, TIME OFF;
GO
