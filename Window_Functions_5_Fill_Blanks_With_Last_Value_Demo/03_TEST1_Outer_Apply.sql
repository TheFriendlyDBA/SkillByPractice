/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: a subquery for every row. Go back in time and take the first price that is not blank.
For every row it walks back through the blanks, again and again.
3a. 500 products: 1 million rows, 5 percent of the table.
3b. All 20 million rows. Stop it (red square) if it is not finished after 3 minutes.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 3a. 500 products, 1 million rows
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

-- 3b. The whole table, 20 million rows. Stop it after 3 minutes.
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
) AS x;
GO
SET STATISTICS IO, TIME OFF;
GO
