/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  "Show every order, next to the total of its customer." Details and totals in one result.
SYMPTOMS: an error, or a total that is wrong and says nothing.
2a. Ten rows to see the idea.
2b. GROUP BY with OrderID in the SELECT: fails.
2c. The quick fix, OrderID and Amount added to GROUP BY: every total is just the order itself.
2d. A date filter next to SUM OVER: the "customer total" becomes the total of that month.
2e. The same mistake on 20 million orders: count the customers with a wrong total.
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

-- 2a. Ten orders, three customers
SELECT * FROM #Sample ORDER BY CustomerID, OrderID;
GO

-- 2b. This one FAILS on purpose: OrderID is not in the GROUP BY
SELECT CustomerID, OrderID, Amount, SUM(Amount) AS CustomerTotal
FROM #Sample
GROUP BY CustomerID;
GO

-- 2c. No error now, but every "total" is one order
SELECT CustomerID, OrderID, Amount, SUM(Amount) AS CustomerTotal
FROM #Sample
GROUP BY CustomerID, OrderID, Amount
ORDER BY CustomerID, OrderID;
GO

-- 2d. Orders since April, with the customer total. WHERE runs first, so SUM only sees those orders.
SELECT CustomerID, OrderID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
FROM #Sample
WHERE OrderDate >= '2025-04-01'
ORDER BY CustomerID, OrderID;
GO
DROP TABLE #Sample;
GO

-- 2e. The real table: customers with an order in December 2025, and how many got a wrong total
WITH Shown AS
(
    SELECT DISTINCT CustomerID,
           SUM(Amount) OVER (PARTITION BY CustomerID) AS ShownTotal
    FROM dbo.Orders
    WHERE OrderDate >= '2025-12-01' AND OrderDate < '2026-01-01'
),
RealTotals AS
(
    SELECT CustomerID, SUM(Amount) AS RealTotal
    FROM dbo.Orders
    GROUP BY CustomerID
)
SELECT COUNT(*) AS CustomersInReport,
       SUM(CASE WHEN s.ShownTotal <> r.RealTotal THEN 1 ELSE 0 END) AS WrongTotals
FROM Shown      AS s
JOIN RealTotals AS r ON r.CustomerID = s.CustomerID;
GO
