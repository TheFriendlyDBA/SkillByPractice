/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. 3 PRECEDING is 4 rows. Count them.
9b. The first months are not complete: 1 row, then 2 rows. Show NULL until there are 3.
9c. No ROWS at all: SUM with ORDER BY is a running total, not a moving one.
9d. AVG divides by the rows it finds. A month without a row is not counted as 0.
9e. RANGE 2 PRECEDING sounds like the answer. SQL Server does not allow a number with RANGE: this one returns an error.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Count the rows in each frame
SELECT TOP (6) StoreID, SaleDate,
       COUNT(*) OVER (PARTITION BY StoreID ORDER BY SaleDate ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS With_3_Preceding,
       COUNT(*) OVER (PARTITION BY StoreID ORDER BY SaleDate ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS With_2_Preceding
FROM dbo.StoreDailySales
WHERE StoreID = 1
ORDER BY SaleDate;
GO

-- 9b. Days 1 and 2 are not complete
SELECT TOP (6) StoreID, SaleDate, Sales,
       AVG(Sales) OVER (PARTITION BY StoreID ORDER BY SaleDate ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS Avg3,
       CASE WHEN COUNT(*) OVER (PARTITION BY StoreID ORDER BY SaleDate ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) = 3
            THEN AVG(Sales) OVER (PARTITION BY StoreID ORDER BY SaleDate ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
       END AS Avg3_OnlyComplete
FROM dbo.StoreDailySales
WHERE StoreID = 1
ORDER BY SaleDate;
GO

-- 9c. The missing ROWS
SELECT TOP (6) StoreID, SaleDate, Sales,
       SUM(Sales) OVER (PARTITION BY StoreID ORDER BY SaleDate) AS No_Rows_Running,
       SUM(Sales) OVER (PARTITION BY StoreID ORDER BY SaleDate ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS Rows_Moving
FROM dbo.StoreDailySales
WHERE StoreID = 1
ORDER BY SaleDate;
GO

-- 9d. January 90, February nothing, March 30. Is the average 60 or 40?
SELECT AVG(Sales) AS Avg_Of_Rows, SUM(Sales) / 3 AS Avg_Of_3_Months
FROM (VALUES (90.0), (30.0)) AS v (Sales);
GO

-- 9e. This returns an error on purpose
SELECT CustomerID, MonthStart, Sales,
       SUM(Sales) OVER (PARTITION BY CustomerID ORDER BY MonthStart
                        RANGE BETWEEN 2 PRECEDING AND CURRENT ROW) AS Total3
FROM dbo.CustomerMonths
WHERE CustomerID = 250000;
GO

-- PRACTICE: show the 12 month moving total per customer, and NULL until a customer has 12 months of history.
-- The answer is in 10_Practice_Answer.sql. Try it yourself first.
