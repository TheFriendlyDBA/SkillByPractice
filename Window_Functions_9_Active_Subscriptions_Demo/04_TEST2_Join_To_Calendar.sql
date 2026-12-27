/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: join every subscription to every month it was active in, then GROUP BY month.
Correct, but one subscription becomes one row for each of its months.
Run it with the actual plan OFF. With "Include Actual Execution Plan" ON this query is many
times slower. To see the plan, use "Display Estimated Execution Plan" (Ctrl+L): it runs nothing.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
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
SET STATISTICS IO, TIME OFF;
GO
