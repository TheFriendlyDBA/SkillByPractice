/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE QUESTION: show the orders of store 7 from 31 December 2025. Next to each order, show
the store's total of the whole year 2025, and the order's share of it.
Where does each filter go? Try it first, then look at the answer.
Year filter: inside, because it decides what the total is.
Day filter:  outside, because it only decides what we see.
*****************************************************************************************/

USE SalesLab;
GO

WITH YearTotal AS
(
    SELECT OrderID, StoreID, OrderDate, Amount,
           SUM(Amount) OVER (PARTITION BY StoreID) AS StoreYearTotal
    FROM dbo.Orders
    WHERE StoreID = 7
      AND OrderDate >= '2025-01-01' AND OrderDate < '2026-01-01'     -- inside: part of the total
)
SELECT OrderID, OrderDate, Amount, StoreYearTotal,
       CAST(100.0 * Amount / StoreYearTotal AS decimal(9,4)) AS SharePct
FROM YearTotal
WHERE OrderDate >= '2025-12-31'                                      -- outside: what we show
ORDER BY OrderID;
GO

-- Check: the same total the simple way
SELECT SUM(Amount) AS StoreYearTotal
FROM dbo.Orders
WHERE StoreID = 7 AND OrderDate >= '2025-01-01' AND OrderDate < '2026-01-01';
GO
