/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD THE MOVING TOTAL PART BY PART, on the same 10 rows as file 02.
Already know ROWS BETWEEN? Skip to file 03.
Step 1. SUM OVER with ORDER BY: a running total for everybody.
Step 2. PARTITION BY: start again for every customer.
Step 3. ROWS BETWEEN 2 PRECEDING AND CURRENT ROW: only 3 rows.
Step 4. Fill the missing months with 0, so 3 rows are 3 months.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (CustomerID int, MonthStart date, Sales decimal(12,2), PRIMARY KEY (CustomerID, MonthStart));
INSERT #Sample VALUES                          -- customer 2 bought nothing in March and April
(1, '2025-01-01', 10), (1, '2025-02-01', 20), (1, '2025-03-01', 30), (1, '2025-04-01', 40), (1, '2025-05-01', 50),
(2, '2025-01-01', 100), (2, '2025-02-01', 200), (2, '2025-05-01', 500), (2, '2025-06-01', 600), (2, '2025-07-01', 700);
GO

-- Step 1. One running total for the whole list
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (ORDER BY CustomerID, MonthStart) AS Total
FROM #Sample
ORDER BY CustomerID, MonthStart;
GO

-- Step 2. PARTITION BY: every customer starts again
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (PARTITION BY CustomerID
                        ORDER BY MonthStart) AS Total
FROM #Sample
ORDER BY CustomerID, MonthStart;
GO

-- Step 3. ROWS: this row and the 2 rows before it
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (PARTITION BY CustomerID
                        ORDER BY MonthStart
                        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS Total3
FROM #Sample
ORDER BY CustomerID, MonthStart;
GO

-- Step 4. Fill the missing months first. Now 3 rows are always 3 months
WITH Filled AS
(
    SELECT k.CustomerID, m.MonthStart, ISNULL(s.Sales, 0) AS Sales
    FROM (SELECT CustomerID, MIN(MonthStart) AS FirstMonth, MAX(MonthStart) AS LastMonth
          FROM #Sample GROUP BY CustomerID) AS k
    JOIN dbo.SalesMonths AS m ON m.MonthStart BETWEEN k.FirstMonth AND k.LastMonth
    LEFT JOIN #Sample AS s ON s.CustomerID = k.CustomerID AND s.MonthStart = m.MonthStart
)
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (PARTITION BY CustomerID
                        ORDER BY MonthStart
                        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS Total3
FROM Filled
ORDER BY CustomerID, MonthStart;
GO
DROP TABLE #Sample;
GO
