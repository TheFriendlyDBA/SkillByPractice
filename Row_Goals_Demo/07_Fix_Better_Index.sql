/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 2: give SQL Server an index that answers the question directly.
An index on (CustomerID, OrderDate) holds each customer's orders already sorted by date,
so the first row of the seek IS the answer. No scan, no sort, no guessing.
Trade-off: one more index to store and maintain on every insert and update.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE RowGoalDemo;
GO

CREATE INDEX IX_Orders_CustomerID_OrderDate
ON dbo.Orders (CustomerID, OrderDate)
INCLUDE (Amount, Status);
GO

SET STATISTICS IO, TIME ON;
GO

-- 7a. TEST 1b again, no hint: customer 1000
SELECT TOP (1) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate;
GO

-- 7b. TEST 2a again: customer 1
SELECT TOP (1) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1
ORDER BY OrderDate;
GO
