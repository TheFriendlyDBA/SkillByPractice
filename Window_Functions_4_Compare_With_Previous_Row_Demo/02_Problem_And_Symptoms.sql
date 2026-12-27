/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  compare every order with the same customer's previous order.
SYMPTOMS: a date filter in the wrong place. Old customers look like new customers.
2a. Ten rows to see the idea.
2b. The filter in WHERE: customers 1 and 2 lose their previous order.
2c. The filter outside: the previous order is there.
2d. The same mistake on 20 million orders: count the "new" customers of 2025.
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

-- 2a. Ten orders, three customers. Only customer 3 is new in 2025
SELECT * FROM #Sample ORDER BY CustomerID, OrderDate;
GO

-- 2b. Wrong: WHERE runs first, so LAG never sees the 2024 orders
SELECT CustomerID, OrderID, OrderDate,
       LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
FROM #Sample
WHERE OrderDate >= '2025-01-01'
ORDER BY CustomerID, OrderDate;
GO

-- 2c. Right: LAG first, the filter outside
WITH WithPrevious AS
(
    SELECT CustomerID, OrderID, OrderDate,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
    FROM #Sample
)
SELECT CustomerID, OrderID, OrderDate, PrevDate
FROM WithPrevious
WHERE OrderDate >= '2025-01-01'
ORDER BY CustomerID, OrderDate;
GO
DROP TABLE #Sample;
GO

-- 2d. New customers in 2025 = orders of 2025 with no previous order
WITH FilterInside AS
(
    SELECT LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
    FROM dbo.Orders
    WHERE OrderDate >= '2025-01-01'
),
FilterOutside AS
(
    SELECT OrderDate, LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate
    FROM dbo.Orders
)
SELECT (SELECT COUNT(*) FROM FilterInside WHERE PrevDate IS NULL) AS NewCustomers_Wrong,
       (SELECT COUNT(*) FROM FilterOutside
        WHERE PrevDate IS NULL AND OrderDate >= '2025-01-01')     AS NewCustomers_Right;
GO
