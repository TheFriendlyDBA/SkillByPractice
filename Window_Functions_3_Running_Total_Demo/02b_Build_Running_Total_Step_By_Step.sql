/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD THE RUNNING TOTAL PART BY PART, on the same 10 orders as file 02.
Already know SUM with OVER? Skip to file 03.
Step 1. OVER (): the total of everything, on every row.
Step 2. PARTITION BY: one total for every customer.
Step 3. ORDER BY: now the total grows, order by order. But look at orders 8 and 9.
Step 4. ROWS: add one row at a time.
Step 5. The tiebreaker: OrderID decides which of two orders in the same second is first.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (OrderID int PRIMARY KEY, CustomerID int, OrderDate datetime2(0), Amount decimal(10,2));
INSERT #Sample VALUES
(1, 1, '2025-01-05 09:00', 20), (2, 2, '2025-01-09 10:00', 35), (3, 1, '2025-02-11 14:00', 50),
(4, 3, '2025-02-20 08:30', 15), (5, 2, '2025-03-02 16:45', 80), (6, 1, '2025-03-15 11:20', 25),
(7, 3, '2025-04-01 12:00', 60), (8, 2, '2025-04-18 13:10', 45), (9, 2, '2025-04-18 13:10', 70),
(10, 3, '2025-05-06 17:30', 90);
GO

-- Step 1. OVER (): the grand total, on every row
SELECT CustomerID, OrderID, OrderDate, Amount,
       SUM(Amount) OVER () AS Total
FROM #Sample
ORDER BY CustomerID, OrderDate, OrderID;
GO

-- Step 2. PARTITION BY: one total for every customer
SELECT CustomerID, OrderID, OrderDate, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS Total
FROM #Sample
ORDER BY CustomerID, OrderDate, OrderID;
GO

-- Step 3. ORDER BY: a running total. We did not say which rows to add, so SQL Server uses
--         its default: RANGE UNBOUNDED PRECEDING. That means every row up to this DATE,
--         and that includes the other order of the same second.
SELECT CustomerID, OrderID, OrderDate, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS Total
FROM #Sample
ORDER BY CustomerID, OrderDate, OrderID;
GO

-- Step 4. ROWS: every row up to this ROW. Orders 8 and 9 now get their own total.
SELECT CustomerID, OrderID, OrderDate, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate
                         ROWS UNBOUNDED PRECEDING) AS Total
FROM #Sample
ORDER BY CustomerID, OrderDate, OrderID;
GO

-- Step 5. The tiebreaker. Without it, SQL Server may add order 9 before order 8.
SELECT CustomerID, OrderID, OrderDate, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate, OrderID
                         ROWS UNBOUNDED PRECEDING) AS Total
FROM #Sample
ORDER BY CustomerID, OrderDate, OrderID;
GO
DROP TABLE #Sample;
GO
