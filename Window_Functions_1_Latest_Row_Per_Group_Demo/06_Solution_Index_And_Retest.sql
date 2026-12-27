/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: one index that matches the question. (Partition column, Order columns) + the rest.
  PARTITION BY CustomerID, ORDER BY OrderDate DESC, OrderID DESC, and INCLUDE the Amount.
Every customer's latest order is now the first row of that customer in the index.
Then run the same three tests again, and prove they return the same rows.
Surprise to look for: TEST 3 loses its Sort and its big memory grant, but it did not get
faster on SQL Server 2019, 2022 and 2025. 6d runs it on one core: faster on 2017, 2019 and
2022. SQL Server 2025 already chose one core by itself, so 6c and 6d are the same there.
Compare elapsed time, CPU time and reads.
Trade-off: the index takes disk space and every insert has one more place to write to.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan. Create the index only once.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE INDEX IX_Orders_Customer_Latest
    ON dbo.Orders (CustomerID, OrderDate DESC, OrderID DESC)
    INCLUDE (Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 6a. TEST 1 again: MAX and join
DROP TABLE IF EXISTS #Test1;
GO
WITH LastDate AS
(
    SELECT CustomerID, MAX(OrderDate) AS LatestDate
    FROM dbo.Orders
    GROUP BY CustomerID
),
LastOrder AS                                   -- the tiebreaker: highest OrderID on that date
(
    SELECT MAX(o.OrderID) AS OrderID
    FROM dbo.Orders AS o
    JOIN LastDate   AS d ON d.CustomerID = o.CustomerID AND d.LatestDate = o.OrderDate
    GROUP BY o.CustomerID
)
SELECT o.CustomerID, o.OrderID, o.OrderDate, o.Amount
INTO #Test1
FROM LastOrder  AS l
JOIN dbo.Orders AS o ON o.OrderID = l.OrderID;
GO

-- 6b. TEST 2 again: CROSS APPLY with TOP (1)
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
) AS x;
GO

-- 6c. TEST 3 again: ROW_NUMBER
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

-- 6d. TEST 3 on one core. The index is already in the right order, so one core just reads and
--     numbers. A parallel plan first has to pass all 20 million rows between the cores.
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
WHERE rn = 1
OPTION (MAXDOP 1);
GO
SET STATISTICS IO, TIME OFF;
GO

-- Do all three return the same rows? Same count, and nothing left over either way.
SELECT (SELECT COUNT(*) FROM #Test1) AS Test1_Rows,
       (SELECT COUNT(*) FROM #Test2) AS Test2_Rows,
       (SELECT COUNT(*) FROM #Test3) AS Test3_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test1 EXCEPT SELECT * FROM #Test3) AS a) AS In1_Not3,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test2 EXCEPT SELECT * FROM #Test3) AS b) AS In2_Not3;
GO

-- What does the index cost?
SELECT i.name AS IndexName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.Orders')
GROUP BY i.name;
GO
