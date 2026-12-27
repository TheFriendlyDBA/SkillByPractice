/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES. Needs the index from file 06.
7a to 7c use the first 20,000 products, about 1.2 million rows.
7a. To-date totals with the self-join: a missing month last year hides last year's total to date.
7b. To-date totals with the calendar table: every month has a total.
7c. Count the difference for 2025.
7d. Only one month in the report: the self-join on the date.
7e. The same report, with both dates in the query. Same rows, far fewer reads.
7f. Is LAG 12 safe on your table? Count the products with a gap.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 7a. Total to date, self-join
DROP TABLE IF EXISTS #ToDateJoin;
GO
WITH ToDate AS
(
    SELECT s.ProductID, s.MonthStart,
           SUM(s.Amount) OVER (PARTITION BY s.ProductID, m.SalesYear ORDER BY s.MonthStart
                               ROWS UNBOUNDED PRECEDING) AS YearToDate
    FROM dbo.ProductSales AS s
    JOIN dbo.Months AS m ON m.MonthStart = s.MonthStart
    WHERE s.ProductID <= 20000
)
SELECT t.ProductID, t.MonthStart, t.YearToDate, ly.YearToDate AS LastYearToDate
INTO #ToDateJoin
FROM ToDate AS t
LEFT JOIN ToDate AS ly ON ly.ProductID = t.ProductID AND ly.MonthStart = DATEADD(YEAR, -1, t.MonthStart);
GO

-- 7b. Total to date, calendar table
DROP TABLE IF EXISTS #ToDateCalendar;
GO
WITH ToDate AS
(
    SELECT p.ProductID, m.MonthStart,
           SUM(ISNULL(s.Amount, 0)) OVER (PARTITION BY p.ProductID, m.SalesYear ORDER BY m.MonthStart
                                          ROWS UNBOUNDED PRECEDING) AS YearToDate
    FROM dbo.SalesProducts AS p
    CROSS JOIN dbo.Months AS m
    LEFT JOIN dbo.ProductSales AS s ON s.ProductID = p.ProductID AND s.MonthStart = m.MonthStart
    WHERE p.ProductID <= 20000
)
SELECT ProductID, MonthStart, YearToDate,
       LAG(YearToDate, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS LastYearToDate
INTO #ToDateCalendar
FROM ToDate;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 7c. December 2025: one row for each of the 20,000 products?
SELECT (SELECT COUNT(*) FROM #ToDateJoin     WHERE MonthStart = '2025-12-01') AS Join_Rows,
       (SELECT COUNT(*) FROM #ToDateJoin     WHERE MonthStart = '2025-12-01' AND LastYearToDate IS NULL) AS Join_NoLastYear,
       (SELECT COUNT(*) FROM #ToDateCalendar WHERE MonthStart = '2025-12-01') AS Calendar_Rows,
       (SELECT COUNT(*) FROM #ToDateCalendar WHERE MonthStart = '2025-12-01' AND LastYearToDate IS NULL) AS Calendar_NoLastYear;
GO

SET STATISTICS IO, TIME ON;
GO

-- 7d. Only December 2025
DROP TABLE IF EXISTS #OneMonthJoin;
GO
SELECT s.ProductID, s.Amount, ly.Amount AS LastYear
INTO #OneMonthJoin
FROM dbo.ProductSales AS s
LEFT JOIN dbo.ProductSales AS ly
       ON ly.ProductID = s.ProductID AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart)
WHERE s.MonthStart = '2025-12-01';
GO

-- 7e. The same report, but now last year's month is a fixed date too
DROP TABLE IF EXISTS #OneMonthDates;
GO
SELECT s.ProductID, s.Amount, ly.Amount AS LastYear
INTO #OneMonthDates
FROM dbo.ProductSales AS s
LEFT JOIN dbo.ProductSales AS ly
       ON ly.ProductID = s.ProductID AND ly.MonthStart = '2024-12-01'
WHERE s.MonthStart = '2025-12-01';
GO

SET STATISTICS IO, TIME OFF;
GO

-- 7f. A product has a gap when it has fewer rows than months between its first and last sale
SELECT COUNT(*) AS Products,
       SUM(CASE WHEN SalesRows < Months THEN 1 ELSE 0 END) AS ProductsWithAGap
FROM (SELECT ProductID, COUNT(*) AS SalesRows,
             DATEDIFF(MONTH, MIN(MonthStart), MAX(MonthStart)) + 1 AS Months
      FROM dbo.ProductSales
      GROUP BY ProductID) AS x;
GO
