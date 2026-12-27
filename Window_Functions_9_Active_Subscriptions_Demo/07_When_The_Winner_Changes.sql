/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES
7a. One month only: one count, on all 5 million subscriptions. Needs the index from file 06.
7b. Every day for five years, 1,826 days, on 1 million subscriptions (every fifth one):
    count every day, against the running total.
Run each test with the actual plan OFF: that is the honest time. "Include Actual Execution
Plan" makes the counting queries many times slower. Use the estimated plan (Ctrl+L) for them.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 7a. December 2025 only: one count, no window function
SET STATISTICS IO, TIME ON;
GO
SELECT COUNT(*) AS ActiveEndOfDecember
FROM dbo.Subscriptions
WHERE StartDate < '2026-01-01' AND (EndDate >= '2026-01-01' OR EndDate IS NULL);
GO
SET STATISTICS IO, TIME OFF;
GO

-- 7b. Prepare: a list of days, and 1 million subscriptions
DROP TABLE IF EXISTS #Days, #Slice;
CREATE TABLE #Days (TheDay date NOT NULL PRIMARY KEY, NextDay date NOT NULL);
INSERT #Days (TheDay, NextDay)
SELECT DATEADD(DAY, n, '2021-01-01'), DATEADD(DAY, n + 1, '2021-01-01')
FROM (SELECT TOP (1826) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n FROM sys.all_columns) AS x;
GO
SELECT StartDate, EndDate INTO #Slice FROM dbo.Subscriptions WHERE SubscriptionID % 5 = 0;
CREATE CLUSTERED INDEX CIX_Slice ON #Slice (StartDate, EndDate);
GO
SET STATISTICS IO, TIME ON;
GO

-- 7b. Count every day
DROP TABLE IF EXISTS #CountDays;
GO
SELECT d.TheDay, c.Active
INTO #CountDays
FROM #Days AS d
CROSS APPLY (SELECT COUNT(*) AS Active FROM #Slice AS s
             WHERE s.StartDate < d.NextDay AND (s.EndDate >= d.NextDay OR s.EndDate IS NULL)) AS c;
GO

-- 7b. The running total, one row per day
DROP TABLE IF EXISTS #RunningDays;
GO
WITH Changes AS
(
    SELECT StartDate AS TheDay, COUNT(*) AS Change FROM #Slice GROUP BY StartDate
    UNION ALL
    SELECT EndDate, -COUNT(*) FROM #Slice WHERE EndDate IS NOT NULL GROUP BY EndDate
)
SELECT d.TheDay, SUM(ISNULL(SUM(c.Change), 0)) OVER (ORDER BY d.TheDay ROWS UNBOUNDED PRECEDING) AS Active
INTO #RunningDays
FROM #Days AS d
LEFT JOIN Changes AS c ON c.TheDay = d.TheDay
GROUP BY d.TheDay;
GO
SET STATISTICS IO, TIME OFF;
GO

-- The same answer for every day?
SELECT COUNT(*) AS DaysCompared, SUM(CASE WHEN r.Active <> c.Active THEN 1 ELSE 0 END) AS DifferentDays
FROM #CountDays AS c JOIN #RunningDays AS r ON r.TheDay = c.TheDay;
GO
