/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: filter the view on the PARTITION BY column, then on another column.
Problem:  the view numbers each customer's orders (PARTITION BY CustomerID).
          A filter on CustomerID can be applied first: it keeps whole partitions.
          A filter on StoreID cannot: removing rows first would change the numbers.
          So SQL Server computes the window for every row in the table, then filters.
Symptoms: 1a: index seek, 100 rows read, instant.
          1b: full scan of all 200,000 orders, a big Sort, the window operators, and a Filter
              at the very top. Every row is read, sorted and numbered; 98% are thrown away.
          1c shows why: filtering first gives different answers.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run 1a and 1b.
*****************************************************************************************/

USE WindowViewDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 1a. Filter on the PARTITION BY column: one customer's history
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = 42;
GO

-- 1b. Filter on another column: every order at store 7
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE StoreID = 7;
GO

SET STATISTICS IO, TIME OFF;
GO

-- 1c. Why can't SQL Server filter first? Customer 42 at store 7, both ways.
-- Through the view: numbered among ALL of customer 42's orders, total of all 100 orders
SELECT OrderID, StoreID, OrderDate, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = 42 AND StoreID = 7;

-- Filter first, then number: only the 2 store-7 orders are numbered and added up
SELECT OrderID, StoreID, OrderDate,
       ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC) AS OrderNo_NewestFirst,
       SUM(Amount)  OVER (PARTITION BY CustomerID)                         AS CustomerTotal
FROM dbo.Orders
WHERE CustomerID = 42 AND StoreID = 7;
GO
