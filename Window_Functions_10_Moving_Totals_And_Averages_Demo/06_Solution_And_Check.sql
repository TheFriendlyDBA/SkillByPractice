/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: 6a. No calendar: LAG with a date check. Good for a short window, 3 months here.
6b. Prove that all four ways return the same rows. It runs all four again.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 6a. TEST 4: LAG, and check the date
DROP TABLE IF EXISTS #Test4;
GO
WITH Prev AS
(
    SELECT CustomerID, MonthStart, Sales,
           LAG(MonthStart, 1) OVER (PARTITION BY CustomerID ORDER BY MonthStart) AS Month1,
           LAG(Sales, 1)      OVER (PARTITION BY CustomerID ORDER BY MonthStart) AS Sales1,
           LAG(MonthStart, 2) OVER (PARTITION BY CustomerID ORDER BY MonthStart) AS Month2,
           LAG(Sales, 2)      OVER (PARTITION BY CustomerID ORDER BY MonthStart) AS Sales2
    FROM dbo.CustomerMonths
),
Moving AS                                      -- count an older row only if its date is inside the 3 months
(
    SELECT CustomerID, MonthStart, Sales,
           Sales + CASE WHEN Month1 >= DATEADD(MONTH, -2, MonthStart) THEN Sales1 ELSE 0 END
                 + CASE WHEN Month2 >= DATEADD(MONTH, -2, MonthStart) THEN Sales2 ELSE 0 END AS Total3
    FROM Prev
)
SELECT CustomerID, MonthStart, Sales,
       Total3,
       CAST(Total3 / 3 AS decimal(12,2)) AS Avg3
INTO #Test4
FROM Moving;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 6b. Make the other three again, then compare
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
SELECT (SELECT COUNT(*) FROM #Test1) AS Test1_Rows, (SELECT COUNT(*) FROM #Test2) AS Test2_Rows,
       (SELECT COUNT(*) FROM #Test3) AS Test3_Rows, (SELECT COUNT(*) FROM #Test4) AS Test4_Rows,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test1 EXCEPT SELECT * FROM #Test3) AS a) AS In1_Not3,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test2 EXCEPT SELECT * FROM #Test3) AS b) AS In2_Not3,
       (SELECT COUNT(*) FROM (SELECT * FROM #Test4 EXCEPT SELECT * FROM #Test3) AS c) AS In4_Not3;
GO
