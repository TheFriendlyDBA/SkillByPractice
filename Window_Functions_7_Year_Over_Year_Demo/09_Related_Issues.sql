/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a and 9b use dbo.OrdersSample: 1 million orders, with an index on OrderDate.
9a. BETWEEN on a date and time column: the last day is almost empty.
9b. YEAR(column) in WHERE: SQL Server cannot seek on the date.
9c. Integer division: the growth is 0.
9d. Divide by zero: a month last year with sales of 0. This one FAILS on purpose, 9e fixes it.
9f. WHERE for this year only: last year is gone before LAG can see it.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Orders of December 2025. BETWEEN stops at midnight, when December 31 starts.
SELECT (SELECT COUNT(*) FROM dbo.OrdersSample WHERE OrderDate BETWEEN '2025-12-01' AND '2025-12-31')          AS With_Between,
       (SELECT COUNT(*) FROM dbo.OrdersSample WHERE OrderDate >= '2025-12-01' AND OrderDate < '2026-01-01') AS Correct;
GO

SET STATISTICS IO, TIME ON;
GO

-- 9b. The same total, first with a function on the column, then with a range
SELECT SUM(Amount) AS Sales FROM dbo.OrdersSample WHERE YEAR(OrderDate) = 2025 AND MONTH(OrderDate) = 12;
GO
SELECT SUM(Amount) AS Sales FROM dbo.OrdersSample WHERE OrderDate >= '2025-12-01' AND OrderDate < '2026-01-01';
GO

SET STATISTICS IO, TIME OFF;
GO

-- 9c. Growth in units: int divided by int is int
SELECT TOP (5) s.ProductID, s.Units, ly.Units AS LastYear,
       (s.Units - ly.Units) / ly.Units                                AS Wrong,
       CAST(100.0 * (s.Units - ly.Units) / ly.Units AS decimal(9,1)) AS GrowthPercent
FROM dbo.ProductSales AS s
JOIN dbo.ProductSales AS ly ON ly.ProductID = s.ProductID AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart)
WHERE s.MonthStart = '2025-12-01' AND ly.Units > 0
ORDER BY s.ProductID;
GO

-- 9d. FAILS on purpose: divide by zero
SELECT MAX((s.Amount - ly.Amount) / ly.Amount) AS BiggestGrowth
FROM dbo.ProductSales AS s
JOIN dbo.ProductSales AS ly ON ly.ProductID = s.ProductID AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart);
GO

-- 9e. NULLIF turns the zero into NULL, so the growth is "unknown" and not an error
SELECT MAX((s.Amount - ly.Amount) / NULLIF(ly.Amount, 0)) AS BiggestGrowth
FROM dbo.ProductSales AS s
JOIN dbo.ProductSales AS ly ON ly.ProductID = s.ProductID AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart);
GO

-- 9f. A report for 2025. WHERE runs before LAG, so there is no last year left.
SELECT COUNT(*) AS Rows2025, COUNT(LastYear) AS WithLastYear
FROM (SELECT LAG(Amount, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS LastYear
      FROM dbo.ProductSales
      WHERE MonthStart >= '2025-01-01') AS x;
GO

-- PRACTICE: compare each week with the same week last year.
-- How many rows back is that, and is it always the same week number? Answer: file 10.
