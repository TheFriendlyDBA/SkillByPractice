/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 2: an index that matches the window: (PARTITION BY column, ORDER BY column),
plus the other columns the view returns.
The rows come out of the index already in the order the window needs, so the Sort and its
memory grant disappear, and the narrow index is cheaper to read than the whole table.
7a. TEST 1b again: still every row (the filter still can't go below the window), but no Sort.
7b. TEST 1a again: a seek with no key lookups and no Sort.
7c. TEST 3 again.
Trade-off: the filter is still applied late, so 7a still reads every order. The index costs
disk space and slows every insert and update. Use it with Solution 1, not instead of it.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run 7a-7c.
*****************************************************************************************/

USE WindowViewDemo;
GO

CREATE INDEX IX_Orders_CustomerID_OrderDate
    ON dbo.Orders (CustomerID, OrderDate DESC)
    INCLUDE (StoreID, Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 7a. TEST 1b again: every order at store 7
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE StoreID = 7;
GO

-- 7b. TEST 1a again: one customer's history
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = 42;
GO

-- 7c. TEST 3 again: the VIP join
SELECT c.CustomerName, h.OrderID, h.StoreID, h.OrderDate, h.Amount,
       h.OrderNo_NewestFirst, h.CustomerTotal
FROM dbo.Customers AS c
JOIN dbo.CustomerOrderHistory AS h ON h.CustomerID = c.CustomerID
WHERE c.Tier = 'VIP';
GO

SET STATISTICS IO, TIME OFF;
GO
