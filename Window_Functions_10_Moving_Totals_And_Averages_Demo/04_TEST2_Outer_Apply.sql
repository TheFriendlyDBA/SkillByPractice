/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: OUTER APPLY. For each row, go and add up its last 3 months.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test2;
GO
SELECT c.CustomerID, c.MonthStart, c.Sales,
       x.Total3,
       CAST(x.Total3 / 3 AS decimal(12,2)) AS Avg3
INTO #Test2
FROM dbo.CustomerMonths AS c
OUTER APPLY
(
    SELECT SUM(p.Sales) AS Total3
    FROM dbo.CustomerMonths AS p
    WHERE p.CustomerID = c.CustomerID
      AND p.MonthStart BETWEEN DATEADD(MONTH, -2, c.MonthStart) AND c.MonthStart
) AS x;
GO
SET STATISTICS IO, TIME OFF;
GO
