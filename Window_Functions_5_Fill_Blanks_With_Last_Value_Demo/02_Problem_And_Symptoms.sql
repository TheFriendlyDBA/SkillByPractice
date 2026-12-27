/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  the supplier sends a price only when it changes. We need the valid price on every day.
SYMPTOMS: blank prices in the report, and quick fixes that look right but are wrong.
2a. Ten rows to see the idea: two products, five days.
2b. LAG: copies the row before. Two blanks in a row, and the second one stays blank.
2c. MAX "so far": no blanks left, but after a price drop it returns the old, higher price.
2d. The same two mistakes on 20 million rows. No error, no warning.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Two products, five days
DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (ProductID int, PriceDate date, Price decimal(10,2) NULL, PRIMARY KEY (ProductID, PriceDate));
INSERT #Sample VALUES
(1, '2025-01-01', 20), (1, '2025-01-02', NULL), (1, '2025-01-03', NULL), (1, '2025-01-04', 18), (1, '2025-01-05', NULL),
(2, '2025-01-01', NULL), (2, '2025-01-02', 50), (2, '2025-01-03', NULL), (2, '2025-01-04', 55), (2, '2025-01-05', NULL);
GO

SELECT * FROM #Sample ORDER BY ProductID, PriceDate;
GO

-- 2b. Wrong: January 3 is still blank
SELECT ProductID, PriceDate, Price,
       ISNULL(Price, LAG(Price) OVER (PARTITION BY ProductID ORDER BY PriceDate)) AS FilledPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO

-- 2c. Worse: nothing looks wrong, but product 1 costs 18 since January 4, not 20
SELECT ProductID, PriceDate, Price,
       MAX(Price) OVER (PARTITION BY ProductID ORDER BY PriceDate
                        ROWS UNBOUNDED PRECEDING) AS FilledPrice
FROM #Sample
ORDER BY ProductID, PriceDate;
GO
DROP TABLE #Sample;
GO

-- 2d. The real table: compare both quick fixes with the correct price
WITH Marked AS
(
    SELECT ProductID, PriceDate, Price,
           MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
               OVER (PARTITION BY ProductID ORDER BY PriceDate ROWS UNBOUNDED PRECEDING) AS KnownDate,
           ISNULL(Price, LAG(Price) OVER (PARTITION BY ProductID ORDER BY PriceDate))    AS LagPrice,
           MAX(Price) OVER (PARTITION BY ProductID ORDER BY PriceDate
                            ROWS UNBOUNDED PRECEDING)                                    AS MaxPrice
    FROM dbo.DailyPrices
),
Checked AS
(
    SELECT *, MAX(Price) OVER (PARTITION BY ProductID, KnownDate) AS RightPrice
    FROM Marked
)
SELECT COUNT(*)                                                               AS AllRows,
       COUNT(*) - COUNT(Price)                                                AS Blank,
       SUM(CASE WHEN LagPrice IS NULL AND RightPrice IS NOT NULL THEN 1 END)  AS StillBlankWithLag,
       SUM(CASE WHEN MaxPrice <> RightPrice THEN 1 END)                       AS WrongPriceWithMax
FROM Checked;
GO
