/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: a screen with only the newest 1,000 orders, next to the all-time total.
7a. Subquery: totals only for the customers on the screen.
7b. GROUP BY and join.
7c. SUM OVER, with the filter outside: it has to add up all 20 million orders first.
Needs the index from file 06.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO

-- 7a. Subquery
DROP TABLE IF EXISTS #Test1;
GO
SELECT o.OrderID, o.CustomerID, o.Amount,
       (SELECT SUM(t.Amount)
        FROM dbo.Orders AS t
        WHERE t.CustomerID = o.CustomerID) AS CustomerTotal
INTO #Test1
FROM dbo.Orders AS o
WHERE o.OrderID > 19999000;
GO

-- 7b. GROUP BY and join
DROP TABLE IF EXISTS #Test2;
GO
WITH Totals AS
(
    SELECT CustomerID, SUM(Amount) AS CustomerTotal
    FROM dbo.Orders
    GROUP BY CustomerID
)
SELECT o.OrderID, o.CustomerID, o.Amount, t.CustomerTotal
INTO #Test2
FROM dbo.Orders AS o
JOIN Totals     AS t ON t.CustomerID = o.CustomerID
WHERE o.OrderID > 19999000;
GO

-- 7c. SUM OVER, filter outside
DROP TABLE IF EXISTS #Test3;
GO
WITH WithTotal AS
(
    SELECT OrderID, CustomerID, Amount,
           SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
    FROM dbo.Orders                                          -- all orders: the total needs them
)
SELECT OrderID, CustomerID, Amount, CustomerTotal
INTO #Test3
FROM WithTotal
WHERE OrderID > 19999000;
GO
SET STATISTICS IO, TIME OFF;
GO

-- Do all three return the same rows? Same count, and nothing left over.
SELECT (SELECT COUNT_BIG(*) FROM #Test1) AS Test1_Rows,
       (SELECT COUNT_BIG(*) FROM #Test2) AS Test2_Rows,
       (SELECT COUNT_BIG(*) FROM #Test3) AS Test3_Rows,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM #Test1 EXCEPT SELECT * FROM #Test3) AS a) AS In1_Not3,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM #Test2 EXCEPT SELECT * FROM #Test3) AS b) AS In2_Not3;
GO
