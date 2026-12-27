/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: per month, new minus left, then a running total with SUM OVER.
The month list keeps the months without any change.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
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
