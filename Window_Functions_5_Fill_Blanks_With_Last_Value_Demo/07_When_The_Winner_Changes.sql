/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: we do not need every day. We need the price on ONE day.
We use 500 products, so 1 million rows.
7a. LAST_VALUE has to fill all 1 million rows first, and then keeps 500.
7b. OUTER APPLY: 500 products, one lookup each. It walks back through the blanks.
7c. Does a small index with only the known prices help? Compare the reads and the time with 7b.
An index is not free: disk space, and one more place to write when a price changes.
7d. The same answer? 7e. How big is the index?
On SQL Server 2017 and 2019, skip 7a and 7d.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
DROP INDEX IF EXISTS IX_DailyPrices_Known ON dbo.DailyPrices;   -- from an earlier run
SET STATISTICS IO, TIME ON;
GO

-- 7a. Fill everything, keep one day
DROP TABLE IF EXISTS #Test3;
GO
WITH Filled AS
(
    SELECT ProductID, PriceDate,
           LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                                ORDER BY PriceDate
                                                ROWS UNBOUNDED PRECEDING) AS FilledPrice
    FROM dbo.DailyPrices
    WHERE ProductID <= 500
)
SELECT ProductID, FilledPrice
INTO #Test3
FROM Filled
WHERE PriceDate = '2025-12-31';
GO

-- 7b. One lookup per product, no new index
DROP TABLE IF EXISTS #Test1;
GO
SELECT p.ProductID, x.Price AS FilledPrice
INTO #Test1
FROM dbo.Products AS p
OUTER APPLY
(
    SELECT TOP (1) k.Price                     -- the newest price on or before that day
    FROM dbo.DailyPrices AS k
    WHERE k.ProductID = p.ProductID
      AND k.PriceDate <= '2025-12-31'
      AND k.Price IS NOT NULL
    ORDER BY k.PriceDate DESC
) AS x
WHERE p.ProductID <= 500;
GO

-- 7c. Only the known prices, in the right order. Then the same query again.
CREATE INDEX IX_DailyPrices_Known
    ON dbo.DailyPrices (ProductID, PriceDate)
    INCLUDE (Price)
    WHERE Price IS NOT NULL;
GO
DROP TABLE IF EXISTS #Test1;
GO
SELECT p.ProductID, x.Price AS FilledPrice
INTO #Test1
FROM dbo.Products AS p
OUTER APPLY
(
    SELECT TOP (1) k.Price                     -- the newest price on or before that day
    FROM dbo.DailyPrices AS k
    WHERE k.ProductID = p.ProductID
      AND k.PriceDate <= '2025-12-31'
      AND k.Price IS NOT NULL
    ORDER BY k.PriceDate DESC
) AS x
WHERE p.ProductID <= 500;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 7d. The same answer?
SELECT COUNT(*) AS Products,
       SUM(CASE WHEN a.FilledPrice = b.FilledPrice OR (a.FilledPrice IS NULL AND b.FilledPrice IS NULL) THEN 0 ELSE 1 END) AS Different
FROM #Test1 AS a
JOIN #Test3 AS b ON b.ProductID = a.ProductID;
GO

-- 7e. How big is the index?
SELECT i.name AS IndexName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.DailyPrices')
GROUP BY i.name;
GO
