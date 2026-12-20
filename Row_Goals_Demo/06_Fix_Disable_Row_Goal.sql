/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 1: tell SQL Server not to use the row goal for this query.
USE HINT ('DISABLE_OPTIMIZER_ROWGOAL') (SQL Server 2016 SP1+). Older versions: trace flag 4138.
Trade-off: it is a hint. It applies to this one query, and it also turns off row goals that help
(customer 1 was faster with the row goal: a handful of reads instead of a few thousand).
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE RowGoalDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 6a. TEST 1b again, with the hint
SELECT TOP (1) OrderID, OrderDate, Amount, Status
FROM dbo.Orders
WHERE CustomerID = 1000
ORDER BY OrderDate
OPTION (USE HINT ('DISABLE_OPTIMIZER_ROWGOAL'));
GO
