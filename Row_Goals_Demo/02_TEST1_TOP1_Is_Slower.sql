/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: the same query with and without TOP (1).
Problem:  TOP (1) tells SQL Server "I only need one row". It sets a ROW GOAL and picks the
          plan that is cheapest for finding ONE row, assuming matching rows are spread evenly.
Symptoms: without TOP: seek on CustomerID + sort, a few thousand reads, instant.
          with TOP (1): scan of the OrderDate index + one key lookup per row read,
          about a million lookups and millions of reads. Many seconds for one row.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE RowGoalDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 1a. All orders for customer 1000, oldest first. No TOP.
SELECT OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate;
GO

-- 1b. Only the first order for customer 1000. Same query + TOP (1).
SELECT TOP (1) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate;
GO
