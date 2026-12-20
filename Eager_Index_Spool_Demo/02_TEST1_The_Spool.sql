/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: latest order for every West customer. No index on Orders.CustomerID.
Problem:  for each customer, SQL Server must find that customer's orders. With no index to
          seek into, it builds one itself: an EAGER INDEX SPOOL. It reads the whole Orders
          table, writes every row into a temporary index in tempdb, then seeks into that.
Symptoms: an "Index Spool (Eager Spool)" operator in the plan, under a nested loops join.
          A full scan of Orders feeding it (1,000,000 rows). Millions of Worktable reads in
          STATISTICS IO. Many seconds for 10,000 small rows.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SpoolDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 1. Latest order per West customer. One thread (MAXDOP 1) so the plan is simple to read.
SELECT c.CustomerID, c.FullName, o.OrderDate, o.Amount
FROM dbo.Customers AS c
CROSS APPLY (SELECT TOP (1) o.OrderDate, o.Amount
             FROM dbo.Orders AS o
             WHERE o.CustomerID = c.CustomerID
             ORDER BY o.OrderDate DESC) AS o
WHERE c.Region = 'West'
OPTION (MAXDOP 1);
GO
