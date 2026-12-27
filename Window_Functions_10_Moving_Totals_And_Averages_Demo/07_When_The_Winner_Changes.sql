/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: a longer window, and one customer only.
Stores have sales every day, so ROWS is correct without a calendar.
7a / 7b. 7 days:   self-join, then ROWS.
7c / 7d. 365 days: self-join, then ROWS. The join reads 365 rows for each row. ROWS does not.
7e. One customer: OUTER APPLY on the dates.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 7a. 7 days, self-join
DROP TABLE IF EXISTS #Join7;
GO
SELECT c.StoreID, c.SaleDate, SUM(p.Sales) AS Total
INTO #Join7
FROM dbo.StoreDailySales AS c
JOIN dbo.StoreDailySales AS p
  ON  p.StoreID = c.StoreID
  AND p.SaleDate BETWEEN DATEADD(DAY, -6, c.SaleDate) AND c.SaleDate
GROUP BY c.StoreID, c.SaleDate;
GO

-- 7b. 7 days, ROWS
DROP TABLE IF EXISTS #Rows7;
GO
SELECT StoreID, SaleDate,
       SUM(Sales) OVER (PARTITION BY StoreID ORDER BY SaleDate
                        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS Total
INTO #Rows7
FROM dbo.StoreDailySales;
GO

-- 7c. 365 days, self-join
DROP TABLE IF EXISTS #Join365;
GO
SELECT c.StoreID, c.SaleDate, SUM(p.Sales) AS Total
INTO #Join365
FROM dbo.StoreDailySales AS c
JOIN dbo.StoreDailySales AS p
  ON  p.StoreID = c.StoreID
  AND p.SaleDate BETWEEN DATEADD(DAY, -364, c.SaleDate) AND c.SaleDate
GROUP BY c.StoreID, c.SaleDate;
GO

-- 7d. 365 days, ROWS
DROP TABLE IF EXISTS #Rows365;
GO
SELECT StoreID, SaleDate,
       SUM(Sales) OVER (PARTITION BY StoreID ORDER BY SaleDate
                        ROWS BETWEEN 364 PRECEDING AND CURRENT ROW) AS Total
INTO #Rows365
FROM dbo.StoreDailySales;
GO

-- 7e. One customer
SELECT c.CustomerID, c.MonthStart, c.Sales, x.Total3
FROM dbo.CustomerMonths AS c
OUTER APPLY
(
    SELECT SUM(p.Sales) AS Total3
    FROM dbo.CustomerMonths AS p
    WHERE p.CustomerID = c.CustomerID
      AND p.MonthStart BETWEEN DATEADD(MONTH, -2, c.MonthStart) AND c.MonthStart
) AS x
WHERE c.CustomerID = 250000
ORDER BY c.MonthStart;
GO
SET STATISTICS IO, TIME OFF;
GO

-- Same rows?
SELECT (SELECT COUNT(*) FROM (SELECT * FROM #Join7   EXCEPT SELECT * FROM #Rows7)   AS a) AS Diff7,
       (SELECT COUNT(*) FROM (SELECT * FROM #Join365 EXCEPT SELECT * FROM #Rows365) AS b) AS Diff365;
GO
