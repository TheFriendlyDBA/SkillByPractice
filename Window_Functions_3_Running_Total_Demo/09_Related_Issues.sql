/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. WHERE runs before the window function. Ask for 2025 only, and the total starts at zero in 2025.
    Calculate first, filter outside.
9b. ROWS without a tiebreaker: which of two orders in the same second comes first is up to
    SQL Server. Count the orders where that can happen.
9c. Only a tiebreaker, no ROWS: the totals are right, but it is as slow as the default.
    Same slice as the tests: the 2,400 best customers.
Practice question at the end.
Run it twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. Customer 1, first orders of 2025: WHERE inside against filter outside
WITH Inside AS
(
    SELECT OrderID, OrderDate, Amount,
           SUM(Amount) OVER (ORDER BY OrderDate, OrderID ROWS UNBOUNDED PRECEDING) AS StartsAtZero
    FROM dbo.Orders
    WHERE CustomerID = 1 AND OrderDate >= '2025-01-01'
),
Outside AS
(
    SELECT OrderID, OrderDate,
           SUM(Amount) OVER (ORDER BY OrderDate, OrderID ROWS UNBOUNDED PRECEDING) AS CorrectTotal
    FROM dbo.Orders
    WHERE CustomerID = 1
)
SELECT TOP (5) i.OrderID, i.OrderDate, i.Amount, i.StartsAtZero, o.CorrectTotal
FROM Inside  AS i
JOIN Outside AS o ON o.OrderID = i.OrderID
WHERE o.OrderDate >= '2025-01-01'                    -- filter after the total is ready
ORDER BY i.OrderDate, i.OrderID;
GO

-- 9b. Orders that share their second with another order of the same customer
SELECT SUM(cnt) AS OrdersInATie
FROM (SELECT COUNT(*) AS cnt
      FROM dbo.Orders
      GROUP BY CustomerID, OrderDate
      HAVING COUNT(*) > 1) AS t;
GO

SET STATISTICS IO, TIME ON;
GO
-- 9c. Tiebreaker but no ROWS: correct, and still slow
DROP TABLE IF EXISTS #NoRows;
GO
SELECT CustomerID, OrderID,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate, OrderID) AS RunningTotal
INTO #NoRows
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO
SET STATISTICS IO, TIME OFF;
GO

-- PRACTICE QUESTION
-- Show the first order where each customer's total spending passes 1,000.
-- One row per customer: CustomerID, OrderID, OrderDate, RunningTotal.
-- Try it yourself first. One possible answer is in file 10.
