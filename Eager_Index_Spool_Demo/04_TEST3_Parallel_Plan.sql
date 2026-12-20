/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: the TEST 1 query with parallelism allowed (server MAXDOP 4).
Problem:  more threads should make it faster. But an eager index spool is built by ONE
          thread. The other threads sit and wait for the build to finish.
Symptoms: a parallel plan (yellow arrows), but about the same time as TEST 1.
          Properties of the Orders scan > Actual Number of Rows: all 1,000,000 rows on
          one thread, 0 on the others. Wait stats in the plan: EXECSYNC.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SpoolDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 3. Same query as TEST 1, no MAXDOP hint: SQL Server may use 4 threads
SELECT c.CustomerID, c.FullName, o.OrderDate, o.Amount
FROM dbo.Customers AS c
CROSS APPLY (SELECT TOP (1) o.OrderDate, o.Amount
             FROM dbo.Orders AS o
             WHERE o.CustomerID = c.CustomerID
             ORDER BY o.OrderDate DESC) AS o
WHERE c.Region = 'West';
GO
