/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: for each month, count the subscriptions that are active at its end.
Correct and easy to read, but it is one count over the table for every month.
Run it with the actual plan OFF. With "Include Actual Execution Plan" ON this query is many
times slower. To see the plan, use "Display Estimated Execution Plan" (Ctrl+L): it runs nothing.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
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
SET STATISTICS IO, TIME OFF;
GO
