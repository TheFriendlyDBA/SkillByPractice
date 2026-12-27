/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  "After every order, show how much the customer has spent so far."
          The shop gives rewards, so it needs a running total for every customer.
SYMPTOMS: some totals are wrong, and nothing warns you.
2a. Ten rows to see the idea: customer 2 has two orders in the same second.
2b. The query most people write. Look at orders 8 and 9.
2c. The same query on 20 million orders: count the wrong totals.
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

-- 2a. Ten orders, three customers
SELECT * FROM #Sample ORDER BY CustomerID, OrderDate, OrderID;
GO

-- 2b. The usual query. Orders 8 and 9 get the same total.
SELECT CustomerID, OrderID, OrderDate, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID
                         ORDER BY OrderDate) AS RunningTotal
FROM #Sample
ORDER BY CustomerID, OrderDate, OrderID;
GO
DROP TABLE #Sample;
GO

-- 2c. The same query on the real table, next to the correct one: how many totals are wrong?
WITH Totals AS
(
    SELECT SUM(Amount) OVER (PARTITION BY CustomerID
                             ORDER BY OrderDate) AS UsualTotal,
           SUM(Amount) OVER (PARTITION BY CustomerID
                             ORDER BY OrderDate, OrderID
                             ROWS UNBOUNDED PRECEDING) AS CorrectTotal
    FROM dbo.Orders
)
SELECT COUNT(*) AS Orders,
       SUM(CASE WHEN UsualTotal <> CorrectTotal THEN 1 ELSE 0 END) AS WrongTotals
FROM Totals;
GO
