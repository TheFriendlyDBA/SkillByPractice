/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: the running total, a month list, and a small index with only the two dates.
Then run the same three tests again, and prove they return the same rows.
Trade-off: the index takes disk space, and every new or ended subscription writes to it.
Run each test with the actual plan OFF: that is the honest time. "Include Actual Execution
Plan" makes the counting queries many times slower. Use the estimated plan (Ctrl+L) for them.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

CREATE INDEX IX_Subscriptions_Dates ON dbo.Subscriptions (StartDate, EndDate);
GO

SET STATISTICS IO, TIME ON;
GO

-- 6a. TEST 1 again: count every month
DROP TABLE IF EXISTS #Test1;
GO
SELECT m.MonthStart, c.Active
INTO #Test1
FROM dbo.ReportMonths AS m
CROSS APPLY
(
    SELECT COUNT(*) AS Active
    FROM dbo.Subscriptions AS s
    WHERE s.StartDate < m.NextMonth
      AND (s.EndDate >= m.NextMonth OR s.EndDate IS NULL)
) AS c;
GO

-- 6b. TEST 2 again: join to the calendar
DROP TABLE IF EXISTS #Test2;
GO
SELECT m.MonthStart, COUNT(s.SubscriptionID) AS Active
INTO #Test2
FROM dbo.ReportMonths AS m
LEFT JOIN dbo.Subscriptions AS s
  ON  s.StartDate < m.NextMonth
  AND (s.EndDate >= m.NextMonth OR s.EndDate IS NULL)
GROUP BY m.MonthStart;
GO

-- 6c. TEST 3 again: the running total
DROP TABLE IF EXISTS #Test3;
GO
WITH Changes AS                                -- one row per month with joins, one with leavers
(
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, StartDate), 0) AS MonthStart, COUNT(*) AS Change
    FROM dbo.Subscriptions
    GROUP BY DATEDIFF(MONTH, 0, StartDate)
    UNION ALL
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, EndDate), 0), -COUNT(*)
    FROM dbo.Subscriptions
    WHERE EndDate IS NOT NULL
    GROUP BY DATEDIFF(MONTH, 0, EndDate)
)
SELECT m.MonthStart,
       SUM(ISNULL(SUM(c.Change), 0)) OVER (ORDER BY m.MonthStart ROWS UNBOUNDED PRECEDING) AS Active
INTO #Test3
FROM dbo.ReportMonths AS m                     -- the month list, so no month disappears
LEFT JOIN Changes     AS c ON c.MonthStart = m.MonthStart
GROUP BY m.MonthStart;
GO
SET STATISTICS IO, TIME OFF;
GO

-- Do all three return the same rows? Same count, and nothing left over either way.
SELECT (SELECT COUNT(*) FROM #Test1) AS Test1_Rows,
       (SELECT COUNT(*) FROM #Test2) AS Test2_Rows,
       (SELECT COUNT(*) FROM #Test3) AS Test3_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test1 EXCEPT SELECT * FROM #Test3) AS a) AS In1_Not3,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test2 EXCEPT SELECT * FROM #Test3) AS b) AS In2_Not3;
GO

-- What does the index cost?
SELECT i.name AS IndexName, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.Subscriptions')
GROUP BY i.name;
GO
