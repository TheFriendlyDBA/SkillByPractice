/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: LAG 12. Short, and it reads the table once.
But it is only correct when no month is missing.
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
SELECT ProductID, MonthStart, Amount,
       LAG(Amount, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS LastYear
INTO #Test1
FROM dbo.ProductSales;
GO
SET STATISTICS IO, TIME OFF;
GO
