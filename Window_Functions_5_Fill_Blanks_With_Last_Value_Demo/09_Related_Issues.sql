/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem. (9a to 9c: SQL Server 2022 and later. 9d: every version.)
9a. LAST_VALUE without a frame: it looks from the first row to the current row, so the
    "last" price of the product is just the price of the row itself.
9b. A date filter in the same query: WHERE runs first, so the older prices are gone
    before LAST_VALUE can see them. Fill first, filter outside.
9c. One CTE used three times: SQL Server fills the rows three times.
    A temp table fills them once. (9b and 9c use 500 products, 1 million rows.)
9d. How old is the price? Filling hides that. Keep the date of the known price next to it.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. What does this product cost at the end of the period, on every row?
SELECT TOP (6) ProductID, PriceDate, Price,
       LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID ORDER BY PriceDate) AS DefaultFrame,
       LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID ORDER BY PriceDate
                                            ROWS BETWEEN UNBOUNDED PRECEDING
                                                     AND UNBOUNDED FOLLOWING)          AS WholePartition
FROM dbo.DailyPrices
WHERE ProductID = 2
  AND Price IS NOT NULL
ORDER BY PriceDate;
GO

-- 9b. December 2025: filter first (wrong), then fill first (right)
SELECT COUNT(*) AS AllRows, COUNT(*) - COUNT(FilledPrice) AS StillBlank_FilterFirst
FROM (SELECT LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID ORDER BY PriceDate
                                                  ROWS UNBOUNDED PRECEDING) AS FilledPrice
      FROM dbo.DailyPrices
      WHERE ProductID <= 500
        AND PriceDate >= '2025-12-01') AS x;

SELECT COUNT(*) AS AllRows, COUNT(*) - COUNT(FilledPrice) AS StillBlank_FillFirst
FROM (SELECT PriceDate,
             LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID ORDER BY PriceDate
                                                  ROWS UNBOUNDED PRECEDING) AS FilledPrice
      FROM dbo.DailyPrices
      WHERE ProductID <= 500) AS x
WHERE PriceDate >= '2025-12-01';
GO

SET STATISTICS IO, TIME ON;
GO
-- 9c. The price today, one year ago and two years ago. One CTE, used three times.
WITH Filled AS
(
    SELECT ProductID, PriceDate,
           LAST_VALUE(Price) IGNORE NULLS OVER (PARTITION BY ProductID
                                                ORDER BY PriceDate
                                                ROWS UNBOUNDED PRECEDING) AS FilledPrice
    FROM dbo.DailyPrices
    WHERE ProductID <= 500
)
SELECT COUNT(*) AS Products, SUM(a.FilledPrice) AS Today, SUM(b.FilledPrice) AS OneYearAgo, SUM(c.FilledPrice) AS TwoYearsAgo
FROM Filled AS a
JOIN Filled AS b ON b.ProductID = a.ProductID AND b.PriceDate = '2024-12-31'
JOIN Filled AS c ON c.ProductID = a.ProductID AND c.PriceDate = '2023-12-31'
WHERE a.PriceDate = '2025-12-31';
GO

-- The same report, filled once into a temp table with only the three days we need
DROP TABLE IF EXISTS #Filled;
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
SELECT ProductID, PriceDate, FilledPrice
INTO #Filled
FROM Filled
WHERE PriceDate IN ('2025-12-31', '2024-12-31', '2023-12-31');

SELECT COUNT(*) AS Products, SUM(a.FilledPrice) AS Today, SUM(b.FilledPrice) AS OneYearAgo, SUM(c.FilledPrice) AS TwoYearsAgo
FROM #Filled AS a
JOIN #Filled AS b ON b.ProductID = a.ProductID AND b.PriceDate = '2024-12-31'
JOIN #Filled AS c ON c.ProductID = a.ProductID AND c.PriceDate = '2023-12-31'
WHERE a.PriceDate = '2025-12-31';
GO
SET STATISTICS IO, TIME OFF;
GO

-- 9d. Filled prices on the last day, by age
SELECT CASE WHEN DATEDIFF(DAY, KnownDate, '2025-12-31') <= 30  THEN '1. up to 30 days old'
            WHEN DATEDIFF(DAY, KnownDate, '2025-12-31') <= 365 THEN '2. up to 1 year old'
            ELSE '3. more than 1 year old' END AS PriceAge,
       COUNT(*) AS Products
FROM (SELECT ProductID, MAX(PriceDate) AS KnownDate FROM dbo.DailyPrices WHERE Price IS NOT NULL GROUP BY ProductID) AS x
GROUP BY CASE WHEN DATEDIFF(DAY, KnownDate, '2025-12-31') <= 30  THEN '1. up to 30 days old'
              WHEN DATEDIFF(DAY, KnownDate, '2025-12-31') <= 365 THEN '2. up to 1 year old'
              ELSE '3. more than 1 year old' END
ORDER BY PriceAge;
GO

-- PRACTICE: some products have blank days BEFORE their first price. Fill those with the NEXT known
-- price, and leave all other rows as they are. Which direction must the window look?
GO
