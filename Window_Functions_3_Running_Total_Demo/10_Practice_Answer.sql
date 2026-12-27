/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: the first order where each customer's total spending passes 1,000.
The total is above 1,000 now, and it was 1,000 or less before this order.
That is true for only one order of each customer, because amounts are never negative.
10a. One customer, to see the idea.
10b. The first ten customers, one row each.
*****************************************************************************************/

USE SalesLab;
GO

-- 10a. Customer 50000: the total before and after each order
SELECT TOP (10) OrderID, OrderDate, Amount,
       SUM(Amount) OVER (ORDER BY OrderDate, OrderID ROWS UNBOUNDED PRECEDING) - Amount AS TotalBefore,
       SUM(Amount) OVER (ORDER BY OrderDate, OrderID ROWS UNBOUNDED PRECEDING)          AS TotalAfter
FROM dbo.Orders
WHERE CustomerID = 50000
ORDER BY OrderDate, OrderID;
GO

-- 10b. One row per customer: the order that passes 1,000
WITH Totals AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           SUM(Amount) OVER (PARTITION BY CustomerID
                             ORDER BY OrderDate, OrderID
                             ROWS UNBOUNDED PRECEDING) AS RunningTotal
    FROM dbo.Orders
    WHERE CustomerID BETWEEN 50000 AND 50009
)
SELECT CustomerID, OrderID, OrderDate, Amount, RunningTotal
FROM Totals
WHERE RunningTotal > 1000
  AND RunningTotal - Amount <= 1000
ORDER BY CustomerID;
GO
