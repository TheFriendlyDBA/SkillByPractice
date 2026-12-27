/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD ROW_NUMBER PART BY PART, on the same 10 orders as file 02.
Already know ROW_NUMBER? Skip to file 03.
Step 1. Look at the rows.
Step 2. ORDER BY: number all the orders, newest first.
Step 3. PARTITION BY: start again at 1 for every customer.
Step 4. The tiebreaker: OrderID decides when two orders have the same second.
Step 5. Keep number 1. WHERE cannot see rn yet, so wrap the query first.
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

-- Step 1. Ten orders, three customers. We want one row per customer.
SELECT *
FROM #Sample;
GO

-- Step 2. ORDER BY: one list for everybody, newest order is number 1
SELECT CustomerID, OrderID, OrderDate, Amount,
       ROW_NUMBER() OVER (ORDER BY OrderDate DESC) AS rn
FROM #Sample
ORDER BY rn;
GO

-- Step 3. PARTITION BY: every customer gets their own list, starting at 1
SELECT CustomerID, OrderID, OrderDate, Amount,
       ROW_NUMBER() OVER (PARTITION BY CustomerID
                          ORDER BY OrderDate DESC) AS rn
FROM #Sample
ORDER BY CustomerID, rn;
GO

-- Step 4. The tiebreaker. Customer 2 has orders 8 and 9 in the same second.
--         In step 3, SQL Server could pick either one. Now it is always order 9.
SELECT CustomerID, OrderID, OrderDate, Amount,
       ROW_NUMBER() OVER (PARTITION BY CustomerID
                          ORDER BY OrderDate DESC, OrderID DESC) AS rn
FROM #Sample
ORDER BY CustomerID, rn;
GO

-- Step 5a. This one FAILS on purpose: "Invalid column name 'rn'".
--          WHERE runs before SELECT, so rn does not exist yet.
SELECT CustomerID, OrderID, OrderDate, Amount,
       ROW_NUMBER() OVER (PARTITION BY CustomerID
                          ORDER BY OrderDate DESC, OrderID DESC) AS rn
FROM #Sample
WHERE rn = 1;
GO

-- Step 5b. Give the numbered list a name first, then keep number 1: one row per customer
WITH Numbered AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY OrderDate DESC, OrderID DESC) AS rn
    FROM #Sample
)
SELECT CustomerID, OrderID, OrderDate, Amount
FROM Numbered
WHERE rn = 1
ORDER BY CustomerID;
GO
DROP TABLE #Sample;
GO
