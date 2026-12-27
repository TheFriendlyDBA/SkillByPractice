/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD SUM OVER PART BY PART, on the same 10 orders as file 02.
Already know SUM OVER? Skip to file 03.
Step 1. Look at the rows.
Step 2. SUM with empty brackets: one total for everybody, and no row disappears.
Step 3. PARTITION BY: one total for each customer.
Step 4. The share of each order. Whole numbers divide to 0, so multiply by 100.0 first.
Step 5. Two totals in one row: the customer total and the grand total.
Step 6. Only orders since April, but the total of ALL orders: sum first, filter outside.
*****************************************************************************************/

USE SalesLab;
GO
DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (OrderID int PRIMARY KEY, CustomerID int, OrderDate date, Amount int);
INSERT #Sample VALUES
(1, 1, '2025-01-05', 20), (2, 2, '2025-01-09', 40), (3, 1, '2025-02-11', 50),
(4, 3, '2025-02-20', 15), (5, 2, '2025-03-02', 80), (6, 1, '2025-03-15', 30),
(7, 3, '2025-04-01', 60), (8, 2, '2025-04-18', 10), (9, 2, '2025-05-02', 70),
(10, 3, '2025-05-06', 25);
GO

-- Step 1. Ten orders, three customers. We want all ten rows, plus a total.
SELECT *
FROM #Sample;
GO

-- Step 2. OVER () means: all the rows. Ten rows stay, each one shows the grand total.
SELECT CustomerID, OrderID, Amount,
       SUM(Amount) OVER () AS GrandTotal
FROM #Sample
ORDER BY CustomerID, OrderID;
GO

-- Step 3. PARTITION BY: a separate total for every customer
SELECT CustomerID, OrderID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
FROM #Sample
ORDER BY CustomerID, OrderID;
GO

-- Step 4. Share of the customer total. The first column is wrong: int / int is 0.
SELECT CustomerID, OrderID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal,
       Amount / SUM(Amount) OVER (PARTITION BY CustomerID) AS WrongShare,
       CAST(100.0 * Amount / SUM(Amount) OVER (PARTITION BY CustomerID) AS decimal(5,1)) AS SharePct
FROM #Sample
ORDER BY CustomerID, OrderID;
GO

-- Step 5. Every OVER has its own brackets, so one row can show two totals
SELECT CustomerID, OrderID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal,
       SUM(Amount) OVER ()                        AS GrandTotal
FROM #Sample
ORDER BY CustomerID, OrderID;
GO

-- Step 6. Total first, filter outside: the total still has all the orders of the customer
WITH WithTotal AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
    FROM #Sample
)
SELECT CustomerID, OrderID, Amount, CustomerTotal
FROM WithTotal
WHERE OrderDate >= '2025-04-01'
ORDER BY CustomerID, OrderID;
GO
DROP TABLE #Sample;
GO
