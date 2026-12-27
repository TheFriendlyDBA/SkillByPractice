/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: a subquery in the SELECT. For each order, add up all the orders of that customer.
The December report: every order of December 2025, next to the all-time total of its customer.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test1;
GO
SELECT o.OrderID, o.CustomerID, o.Amount,
       (SELECT SUM(t.Amount)
        FROM dbo.Orders AS t
        WHERE t.CustomerID = o.CustomerID) AS CustomerTotal
INTO #Test1
FROM dbo.Orders AS o
WHERE o.OrderDate >= '2025-12-01' AND o.OrderDate < '2026-01-01';
GO
SET STATISTICS IO, TIME OFF;
GO
