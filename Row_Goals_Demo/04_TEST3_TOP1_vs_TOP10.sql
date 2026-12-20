/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: a bigger TOP can be faster.
Problem:  the row goal is the TOP number. A small goal makes the "scan and stop early" plan
          look cheap. A bigger goal makes it look expensive, so SQL Server picks the seek.
Symptoms: TOP (10) and TOP (100) for customer 1000 seek and sort: instant.
          TOP (1) for the same customer scans: many seconds.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE RowGoalDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 3a. TOP (10) for customer 1000
SELECT TOP (10) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate;
GO

-- 3b. TOP (100) for customer 1000
SELECT TOP (100) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate;
GO
