/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  "For every customer and month, show the total and the average of the last 3 months."
SYMPTOMS: wrong numbers, no error. ROWS counts rows, not months.
2a. Ten rows: customer 2 bought nothing in March and April.
2b. 3 PRECEDING looks like 3 months. It is 4 rows.
2c. 2 PRECEDING is 3 rows. Right for customer 1, still wrong for customer 2.
2d. The same mistake on the real table: count the wrong totals.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Ten rows, two customers
DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (CustomerID int, MonthStart date, Sales decimal(12,2), PRIMARY KEY (CustomerID, MonthStart));
INSERT #Sample VALUES                          -- customer 2 bought nothing in March and April
(1, '2025-01-01', 10), (1, '2025-02-01', 20), (1, '2025-03-01', 30), (1, '2025-04-01', 40), (1, '2025-05-01', 50),
(2, '2025-01-01', 100), (2, '2025-02-01', 200), (2, '2025-05-01', 500), (2, '2025-06-01', 600), (2, '2025-07-01', 700);
GO
SELECT * FROM #Sample ORDER BY CustomerID, MonthStart;
GO

-- 2b. Wrong: 3 rows before, plus this one, is 4 rows
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (PARTITION BY CustomerID ORDER BY MonthStart
                        ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS Total3
FROM #Sample
ORDER BY CustomerID, MonthStart;
GO

-- 2c. 3 rows now. Customer 2 in May: 800, but January and February are not in the last 3 months
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (PARTITION BY CustomerID ORDER BY MonthStart
                        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS Total3
FROM #Sample
ORDER BY CustomerID, MonthStart;
GO
DROP TABLE #Sample;
GO

-- 2d. The real table: how many "3 month" totals reach back further than 3 months?
SELECT COUNT(*) AS TotalRows,
       SUM(CASE WHEN OldestMonth < DATEADD(MONTH, -2, MonthStart) THEN 1 ELSE 0 END) AS WrongTotals
FROM (SELECT MonthStart,
             MIN(MonthStart) OVER (PARTITION BY CustomerID ORDER BY MonthStart
                                   ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS OldestMonth
      FROM dbo.CustomerMonths) AS x;
GO
