/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: one index that matches the question: product first, then month, and the amount included.
Then run the same three tests again, and compare the rows.
Trade-off: the index takes disk space, and every load has one more place to write to.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE UNIQUE INDEX IX_ProductSales_Product_Month
    ON dbo.ProductSales (ProductID, MonthStart)
    INCLUDE (Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 6a. TEST 1 again: LAG 12
DROP TABLE IF EXISTS #Test1;
GO
SELECT ProductID, MonthStart, Amount,
       LAG(Amount, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS LastYear
INTO #Test1
FROM dbo.ProductSales;
GO

-- 6b. TEST 2 again: self-join on the date
DROP TABLE IF EXISTS #Test2;
GO
SELECT s.ProductID, s.MonthStart, s.Amount, ly.Amount AS LastYear
INTO #Test2
FROM dbo.ProductSales AS s
LEFT JOIN dbo.ProductSales AS ly
       ON ly.ProductID  = s.ProductID
      AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart);
GO

-- 6c. TEST 3 again: calendar table and LAG 12
DROP TABLE IF EXISTS #Test3;
GO
WITH Filled AS                                 -- every product, every month
(
    SELECT p.ProductID, m.MonthStart, ISNULL(s.Amount, 0) AS Amount
    FROM dbo.SalesProducts AS p
    CROSS JOIN dbo.Months AS m
    LEFT JOIN dbo.ProductSales AS s
           ON s.ProductID = p.ProductID AND s.MonthStart = m.MonthStart
)
SELECT ProductID, MonthStart, Amount,
       LAG(Amount, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS LastYear
INTO #Test3
FROM Filled;
GO
SET STATISTICS IO, TIME OFF;
GO

-- Which ones are correct? Compare every sold month. NULL and 0 both mean "no sales last year".
SELECT COUNT(*) AS SoldMonths,
       SUM(CASE WHEN ISNULL(t1.LastYear, 0) <> ISNULL(t2.LastYear, 0) THEN 1 ELSE 0 END) AS LAG12_vs_SelfJoin,
       SUM(CASE WHEN ISNULL(t3.LastYear, 0) <> ISNULL(t2.LastYear, 0) THEN 1 ELSE 0 END) AS Calendar_vs_SelfJoin
FROM #Test2 AS t2
JOIN #Test1 AS t1 ON t1.ProductID = t2.ProductID AND t1.MonthStart = t2.MonthStart
JOIN #Test3 AS t3 ON t3.ProductID = t2.ProductID AND t3.MonthStart = t2.MonthStart;
GO

-- What does the index cost?
SELECT i.name AS IndexName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.ProductSales')
GROUP BY i.name;
GO
