/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

LAG 12 does not mean 12 months back. It means 12 ROWS back.
One missing month, and the next 12 months compare with the wrong month. There is no error.

PROBLEM:  compare every month with the same month last year.
SYMPTOMS: wrong last-year numbers, only for products with a missing month.
2a. Ten rows to see the idea, by quarter: LAG 4 should mean "same quarter last year".
2b. One real product with a missing month, before and after the gap.
2c. The same mistake on the whole table: count the wrong rows.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Ten quarters. 2024 Q2 had no sales, so it has no row.
DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (QuarterStart date PRIMARY KEY, Amount int NOT NULL);
INSERT #Sample VALUES
('2023-01-01', 100), ('2023-04-01', 110), ('2023-07-01', 120), ('2023-10-01', 130),
('2024-01-01', 140),                      ('2024-07-01', 160), ('2024-10-01', 170),
('2025-01-01', 180), ('2025-04-01', 190), ('2025-07-01', 200);

SELECT QuarterStart, Amount,
       LAG(QuarterStart, 4) OVER (ORDER BY QuarterStart) AS ComparedWith,
       LAG(Amount, 4)       OVER (ORDER BY QuarterStart) AS LastYear
FROM #Sample
ORDER BY QuarterStart;
GO
DROP TABLE #Sample;
GO

-- 2b. The first product with a missing month in 2023. Look at its rows in 2023 and 2024.
DECLARE @ProductID int =
    (SELECT MIN(p.ProductID)
     FROM dbo.SalesProducts AS p
     WHERE 11 = (SELECT COUNT(*) FROM dbo.ProductSales AS s
                 WHERE s.ProductID = p.ProductID AND s.MonthStart >= '2023-01-01' AND s.MonthStart < '2024-01-01')
       AND 48 = (SELECT COUNT(*) FROM dbo.ProductSales AS s
                 WHERE s.ProductID = p.ProductID AND s.MonthStart NOT BETWEEN '2023-01-01' AND '2023-12-01'));
WITH Compared AS
(
    SELECT ProductID, MonthStart, Amount,
           LAG(MonthStart, 12) OVER (ORDER BY MonthStart) AS ComparedWith,
           LAG(Amount, 12)     OVER (ORDER BY MonthStart) AS LastYear
    FROM dbo.ProductSales
    WHERE ProductID = @ProductID
)
SELECT ProductID, MonthStart, Amount, ComparedWith, LastYear,
       CASE WHEN ComparedWith = DATEADD(YEAR, -1, MonthStart) THEN 'ok' ELSE 'WRONG' END AS SameMonth
FROM Compared
WHERE MonthStart >= '2023-01-01' AND MonthStart < '2025-01-01'
ORDER BY MonthStart;
GO

-- 2c. How many of the real rows compare with the wrong month?
WITH Compared AS
(
    SELECT MonthStart,
           LAG(MonthStart, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS ComparedWith
    FROM dbo.ProductSales
)
SELECT COUNT(*) AS RowsWithLastYear,
       SUM(CASE WHEN ComparedWith <> DATEADD(MONTH, -12, MonthStart) THEN 1 ELSE 0 END) AS WrongMonth
FROM Compared
WHERE ComparedWith IS NOT NULL;
GO
