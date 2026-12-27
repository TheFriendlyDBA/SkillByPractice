/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD LAG PART BY PART, on the same 10 orders as file 02.
Already know LAG? Skip to file 03.
Step 1. Look at the rows.
Step 2. ORDER BY: the previous row in one list for everybody.
Step 3. PARTITION BY: the previous row of the same customer.
Step 4. Use it: days since the previous order, and the change in amount.
Step 5. The first order has no previous row: NULL, or a default value.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (OrderID int PRIMARY KEY, CustomerID int, OrderDate date, Amount decimal(10,2));
INSERT #Sample VALUES
(1, 1, '2024-10-05', 20), (2, 2, '2024-11-09', 35), (3, 1, '2024-12-11', 50), (4, 3, '2025-01-20', 15),
(5, 2, '2025-02-02', 80), (6, 1, '2025-03-15', 25), (7, 3, '2025-04-01', 60), (8, 2, '2025-04-18', 45),
(9, 1, '2025-05-02', 70), (10, 3, '2025-05-06', 90);
GO

-- Step 1. Ten orders, three customers
SELECT *
FROM #Sample;
GO

-- Step 2. LAG goes one row back. One list: customer 2 gets the date of customer 1
SELECT CustomerID, OrderID, OrderDate,
       LAG(OrderDate) OVER (ORDER BY OrderDate, OrderID) AS PrevDate
FROM #Sample
ORDER BY OrderDate, OrderID;
GO

-- Step 3. PARTITION BY: every customer gets their own list
SELECT CustomerID, OrderID, OrderDate,
       LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
FROM #Sample
ORDER BY CustomerID, OrderDate;
GO

-- Step 4. Days since the previous order, and the change in amount
SELECT CustomerID, OrderID, OrderDate, Amount,
       DATEDIFF(DAY, LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID), OrderDate) AS DaysSince,
       Amount - LAG(Amount) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS Change
FROM #Sample
ORDER BY CustomerID, OrderDate;
GO

-- Step 5. LAG(column, how many rows back, value when there is no row)
SELECT CustomerID, OrderID, Amount,
       LAG(Amount)       OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount,
       LAG(Amount, 1, 0) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevOrZero
FROM #Sample
ORDER BY CustomerID, OrderDate;
GO
DROP TABLE #Sample;
GO
