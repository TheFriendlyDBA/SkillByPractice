/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Two orders in the same second. That's all it takes to break a very common "latest order"
query. On 20 million orders, it gave us 95,821 extra rows.

PROBLEM:  "Show me the latest order of every customer." One row per customer.
SYMPTOMS: the easy queries return too many rows.
2a. Ten rows to see the idea: customer 2 has a split order, two orders in the same second.
2b. GROUP BY with the amount added: one row per amount, not per customer.
2c. MAX date joined back to the table: customer 2 comes back twice.
2d. The same mistake on 20 million orders: count the extra rows.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Ten orders, three customers
CREATE TABLE #Sample (OrderID int PRIMARY KEY, CustomerID int, OrderDate datetime2(0), Amount decimal(10,2));
INSERT #Sample VALUES
(1, 1, '2025-01-05 09:00', 20), (2, 2, '2025-01-09 10:00', 35), (3, 1, '2025-02-11 14:00', 50),
(4, 3, '2025-02-20 08:30', 15), (5, 2, '2025-03-02 16:45', 80), (6, 1, '2025-03-15 11:20', 25),
(7, 3, '2025-04-01 12:00', 60), (8, 2, '2025-04-18 13:10', 45), (9, 2, '2025-04-18 13:10', 70),
(10, 3, '2025-05-06 17:30', 90);

SELECT * FROM #Sample ORDER BY CustomerID, OrderDate, OrderID;
GO

-- 2b. Wrong: we wanted 3 rows
SELECT CustomerID, Amount, MAX(OrderDate) AS LatestOrder
FROM #Sample
GROUP BY CustomerID, Amount
ORDER BY CustomerID, LatestOrder;
GO

-- 2c. Better, but customer 2 is there twice
SELECT s.CustomerID, s.OrderID, s.OrderDate, s.Amount
FROM #Sample AS s
JOIN (SELECT CustomerID, MAX(OrderDate) AS LatestOrder FROM #Sample GROUP BY CustomerID) AS m
  ON m.CustomerID = s.CustomerID AND m.LatestOrder = s.OrderDate
ORDER BY s.CustomerID, s.OrderID;
GO
DROP TABLE #Sample;
GO

-- 2d. The same query on the real table: more rows than customers
SELECT COUNT(*)                                AS RowsReturned,
       COUNT(DISTINCT o.CustomerID)            AS Customers,
       COUNT(*) - COUNT(DISTINCT o.CustomerID) AS ExtraRows
FROM dbo.Orders AS o
JOIN (SELECT CustomerID, MAX(OrderDate) AS LatestOrder FROM dbo.Orders GROUP BY CustomerID) AS m
  ON m.CustomerID = o.CustomerID AND m.LatestOrder = o.OrderDate;
GO
