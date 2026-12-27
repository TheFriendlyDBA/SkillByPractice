/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: a calendar table first, then LAG 12. Every product gets all 60 months,
so 12 rows back is always 12 months back. Missing months show as 0.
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
WITH Filled AS                                 -- every product, every month
(
    SELECT p.ProductID, m.MonthStart, ISNULL(s.Amount, 0) AS Amount
    FROM dbo.SalesProducts AS p
    CROSS JOIN dbo.Months AS m
    LEFT JOIN dbo.ProductSales AS s
           ON s.ProductID = p.ProductID AND s.MonthStart = m.MonthStart
)
SELECT ProductID, MonthStart, Amount,
       LAG(Amount, 12) OVER (PARTITION BY ProductID ORDER BY MonthStart) AS LastYear
INTO #Test3
FROM Filled;
GO
SET STATISTICS IO, TIME OFF;
GO
