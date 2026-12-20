/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the same TOP (1) plan for two customers.
Problem:  the row goal assumes matching rows are spread evenly through the table.
          Customer 1 has ordered all along: its first order is near the start. The guess is right.
          Customer 1000 is new: all its orders are at the very end. The guess is badly wrong.
Symptoms: same plan, same estimate (1 row). Customer 1: a handful of reads.
          Customer 1000: about 999,000 rows read and millions of logical reads.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE RowGoalDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 2a. Customer 1: orders spread evenly through the table
SELECT TOP (1) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1
ORDER BY OrderDate;
GO

-- 2b. Customer 1000: every order is at the end of the table
SELECT TOP (1) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate;
GO
