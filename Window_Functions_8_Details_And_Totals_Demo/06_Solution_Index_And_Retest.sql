/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: one index with the PARTITION BY column as key, and the other columns included.
Then the same three tests again, and the proof that they return the same rows.
Compare time, CPU and memory: an index does not make every query faster.
Trade-off: the index takes disk space and every insert has one more place to write to.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE INDEX IX_Orders_Customer_Amount ON dbo.Orders (CustomerID) INCLUDE (OrderDate, Amount);
GO
SET STATISTICS IO, TIME ON;
GO

-- 6a. TEST 1 again: subquery per row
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

-- 6b. TEST 2 again: GROUP BY and join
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
WHERE o.OrderDate >= '2025-12-01' AND o.OrderDate < '2026-01-01';
GO

-- 6c. TEST 3 again: SUM OVER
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

-- Do all three return the same rows? Same count, and nothing left over.
SELECT (SELECT COUNT_BIG(*) FROM #Test1) AS Test1_Rows,
       (SELECT COUNT_BIG(*) FROM #Test2) AS Test2_Rows,
       (SELECT COUNT_BIG(*) FROM #Test3) AS Test3_Rows,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM #Test1 EXCEPT SELECT * FROM #Test3) AS a) AS In1_Not3,
       (SELECT COUNT_BIG(*) FROM (SELECT * FROM #Test2 EXCEPT SELECT * FROM #Test3) AS b) AS In2_Not3;
GO

-- What does the index cost?
SELECT i.name AS IndexName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.Orders')
GROUP BY i.name;
GO
