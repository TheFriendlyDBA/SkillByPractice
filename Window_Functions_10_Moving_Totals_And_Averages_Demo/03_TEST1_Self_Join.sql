/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: self-join on the dates. Each row finds its own last 3 months, then GROUP BY.
The join uses dates, so missing months are not a problem.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test1;
GO
SELECT c.CustomerID, c.MonthStart, c.Sales,
       SUM(p.Sales)                             AS Total3,
       CAST(SUM(p.Sales) / 3 AS decimal(12,2)) AS Avg3
INTO #Test1
FROM dbo.CustomerMonths AS c
JOIN dbo.CustomerMonths AS p
  ON  p.CustomerID = c.CustomerID
  AND p.MonthStart BETWEEN DATEADD(MONTH, -2, c.MonthStart) AND c.MonthStart
GROUP BY c.CustomerID, c.MonthStart, c.Sales;
GO
SET STATISTICS IO, TIME OFF;
GO
