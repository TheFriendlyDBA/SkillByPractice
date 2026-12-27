/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: one index in the same order as the question.
  PARTITION BY CustomerID, ORDER BY OrderDate, OrderID, and INCLUDE the Amount.
Then the same three tests again, and prove they return the same rows.
Trade-off: the index takes disk space, and every insert has one more place to write to.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE INDEX IX_Orders_Customer_Date
    ON dbo.Orders (CustomerID, OrderDate, OrderID)
    INCLUDE (Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 6a. TEST 1 again: self-join
DROP TABLE IF EXISTS #Test1;
GO
WITH Numbered AS
(
    SELECT CustomerID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS rn
    FROM dbo.Orders
)
SELECT cur.CustomerID,
       MAX(DATEDIFF(DAY, prv.OrderDate, cur.OrderDate)) AS LongestGapDays,
       MIN(cur.Amount - prv.Amount)                     AS BiggestDrop
INTO #Test1
FROM Numbered      AS cur
LEFT JOIN Numbered AS prv ON prv.CustomerID = cur.CustomerID AND prv.rn = cur.rn - 1
GROUP BY cur.CustomerID;
GO

-- 6b. TEST 2 again: OUTER APPLY, now for all customers
DROP TABLE IF EXISTS #Test2;
GO
SELECT cur.CustomerID,
       MAX(DATEDIFF(DAY, prv.OrderDate, cur.OrderDate)) AS LongestGapDays,
       MIN(cur.Amount - prv.Amount)                     AS BiggestDrop
INTO #Test2
FROM dbo.Orders AS cur
OUTER APPLY
(
    SELECT TOP (1) p.OrderDate, p.Amount
    FROM dbo.Orders AS p
    WHERE p.CustomerID = cur.CustomerID
      AND p.OrderDate <= cur.OrderDate
      AND (p.OrderDate < cur.OrderDate OR p.OrderID < cur.OrderID)   -- same second: lower OrderID
    ORDER BY p.OrderDate DESC, p.OrderID DESC
) AS prv
GROUP BY cur.CustomerID;
GO

-- 6c. TEST 3 again: LAG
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
