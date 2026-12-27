/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: join the table to itself on the date. A missing month cannot move the others:
if last year's month does not exist, we get NULL.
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
SELECT s.ProductID, s.MonthStart, s.Amount, ly.Amount AS LastYear
INTO #Test2
FROM dbo.ProductSales AS s
LEFT JOIN dbo.ProductSales AS ly
       ON ly.ProductID  = s.ProductID
      AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart);
GO
SET STATISTICS IO, TIME OFF;
GO
