/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: the ROWS frame, on filled months. The calendar adds the missing months with 0.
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
WITH Span AS                                   -- first and last month of each customer
(
    SELECT CustomerID, MIN(MonthStart) AS FirstMonth, MAX(MonthStart) AS LastMonth
    FROM dbo.CustomerMonths
    GROUP BY CustomerID
),
Filled AS                                      -- every month in between, 0 when nothing was sold
(
    SELECT s.CustomerID, m.MonthStart, c.Sales, ISNULL(c.Sales, 0) AS SalesOrZero
    FROM Span       AS s
    JOIN dbo.SalesMonths AS m ON m.MonthStart BETWEEN s.FirstMonth AND s.LastMonth
    LEFT JOIN dbo.CustomerMonths AS c ON c.CustomerID = s.CustomerID AND c.MonthStart = m.MonthStart
),
Moving AS
(
    SELECT CustomerID, MonthStart, Sales,
           SUM(SalesOrZero) OVER (PARTITION BY CustomerID
                                  ORDER BY MonthStart
                                  ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS Total3
    FROM Filled
)
SELECT CustomerID, MonthStart, Sales,
       Total3,
       CAST(Total3 / 3 AS decimal(12,2)) AS Avg3
INTO #Test3
FROM Moving
WHERE Sales IS NOT NULL;                       -- keep the months that were really there
GO
SET STATISTICS IO, TIME OFF;
GO
