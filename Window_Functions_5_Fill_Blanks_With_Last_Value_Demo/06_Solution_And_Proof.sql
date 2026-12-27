/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION
6a. SQL Server 2022 and later: LAST_VALUE with IGNORE NULLS is file 05.
    Before 2022: put the day and the price in one number, and take one MAX. One window.
    The day is in front, so the newest known price always has the biggest number.
    It needs prices that are 0 or more and below 100 million.
6b. Do TEST 2 and 6a return the same rows? Works on every version.
6c. Do TEST 2 and TEST 3 return the same rows? SQL Server 2022 and later.
6d. Do TEST 1 and TEST 2 return the same rows? 500 products, every version.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 6a. One number, one MAX
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test4;
GO
WITH Packed AS
(
    SELECT ProductID, PriceDate,
           MAX(DATEDIFF(DAY, '2000-01-01', PriceDate) * CAST(10000000000 AS bigint)   -- the day in front
               + CAST(Price * 100 AS bigint))                                         -- the price in cents behind it
               OVER (PARTITION BY ProductID ORDER BY PriceDate
                     ROWS UNBOUNDED PRECEDING) AS DayAndPrice
    FROM dbo.DailyPrices
)
SELECT ProductID, PriceDate,
       CAST((DayAndPrice % 10000000000) / 100.0 AS decimal(10,2)) AS FilledPrice
INTO #Test4
FROM Packed;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 6b. The proof: same number of rows, nothing different
DROP TABLE IF EXISTS #Test2;
GO
WITH Marked AS
(
    SELECT ProductID, PriceDate, Price,
           MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
               OVER (PARTITION BY ProductID ORDER BY PriceDate
                     ROWS UNBOUNDED PRECEDING) AS KnownDate      -- date of the last known price
    FROM dbo.DailyPrices
)
SELECT ProductID, PriceDate,
       MAX(Price) OVER (PARTITION BY ProductID, KnownDate) AS FilledPrice
INTO #Test2
FROM Marked;
GO
SELECT COUNT(a.ProductID) AS Rows_2, COUNT(c.ProductID) AS Rows_6a,
       SUM(CASE WHEN a.FilledPrice = c.FilledPrice OR (a.FilledPrice IS NULL AND c.FilledPrice IS NULL) THEN 0 ELSE 1 END) AS Different_2_6a
FROM #Test2 AS a
FULL JOIN #Test4 AS c ON c.ProductID = a.ProductID AND c.PriceDate = a.PriceDate;
GO

-- 6c. The same proof for LAST_VALUE (SQL Server 2022 and later)
DROP TABLE IF EXISTS #Test3;
GO
SELECT ProductID, PriceDate,
       LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                            ORDER BY PriceDate
                                            ROWS UNBOUNDED PRECEDING) AS FilledPrice
INTO #Test3
FROM dbo.DailyPrices;
GO
SELECT COUNT(a.ProductID) AS Rows_2, COUNT(b.ProductID) AS Rows_3,
       SUM(CASE WHEN a.FilledPrice = b.FilledPrice OR (a.FilledPrice IS NULL AND b.FilledPrice IS NULL) THEN 0 ELSE 1 END) AS Different_2_3
FROM #Test2 AS a
FULL JOIN #Test3 AS b ON b.ProductID = a.ProductID AND b.PriceDate = a.PriceDate;
GO

-- 6d. The same proof for TEST 1, on 500 products
DROP TABLE IF EXISTS #Test1;
GO
SELECT d.ProductID, d.PriceDate, x.Price AS FilledPrice
INTO #Test1
FROM dbo.DailyPrices AS d
OUTER APPLY
(
    SELECT TOP (1) k.Price                     -- the newest price on or before this day
    FROM dbo.DailyPrices AS k
    WHERE k.ProductID = d.ProductID
      AND k.PriceDate <= d.PriceDate
      AND k.Price IS NOT NULL
    ORDER BY k.PriceDate DESC
) AS x
WHERE d.ProductID <= 500;
GO
SELECT COUNT(a.ProductID) AS Rows_2, COUNT(b.ProductID) AS Rows_1,
       SUM(CASE WHEN a.FilledPrice = b.FilledPrice OR (a.FilledPrice IS NULL AND b.FilledPrice IS NULL) THEN 0 ELSE 1 END) AS Different_2_1
FROM (SELECT * FROM #Test2 WHERE ProductID <= 500) AS a
FULL JOIN #Test1 AS b ON b.ProductID = a.ProductID AND b.PriceDate = a.PriceDate;
GO
