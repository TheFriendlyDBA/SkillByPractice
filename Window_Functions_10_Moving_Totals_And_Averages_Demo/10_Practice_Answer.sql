/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: a 12 month moving total, and NULL until the customer has 12 months of history.
1. Fill the missing months, so 12 rows are 12 months.
2. 11 PRECEDING plus the current row is 12 rows.
3. COUNT(*) over the same frame says when the 12 months are complete.
*****************************************************************************************/

USE SalesLab;
GO

WITH Span AS                                   -- first and last month of this customer
(
    SELECT CustomerID, MIN(MonthStart) AS FirstMonth, MAX(MonthStart) AS LastMonth
    FROM dbo.CustomerMonths
    WHERE CustomerID = 250000
    GROUP BY CustomerID
),
Filled AS                                      -- every month in between, 0 when nothing was sold
(
    SELECT s.CustomerID, m.MonthStart, ISNULL(c.Sales, 0) AS Sales
    FROM Span       AS s
    JOIN dbo.SalesMonths AS m ON m.MonthStart BETWEEN s.FirstMonth AND s.LastMonth
    LEFT JOIN dbo.CustomerMonths AS c ON c.CustomerID = s.CustomerID AND c.MonthStart = m.MonthStart
)
SELECT CustomerID, MonthStart, Sales,
       CASE WHEN COUNT(*) OVER (PARTITION BY CustomerID ORDER BY MonthStart
                                ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) = 12
            THEN SUM(Sales) OVER (PARTITION BY CustomerID ORDER BY MonthStart
                                  ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)
       END AS Total12
FROM Filled
ORDER BY CustomerID, MonthStart;
GO
