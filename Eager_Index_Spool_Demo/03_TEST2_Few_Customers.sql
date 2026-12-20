/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the same query for only 100 customers.
Problem:  the spool is built from scratch on every execution, and always from the whole
          table: all 1,000,000 orders go into the temporary index, even when we only need
          the orders of 100 customers. When the query ends, the index is thrown away.
Symptoms: 100 rows back, but the same full scan, the same build, about the same time as
          TEST 1. Run it again and it pays the whole build again.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SpoolDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 2. Latest order for the first 100 West customers (CustomerID 1 to 500, one in five is West)
SELECT c.CustomerID, c.FullName, o.OrderDate, o.Amount
FROM dbo.Customers AS c
CROSS APPLY (SELECT TOP (1) o.OrderDate, o.Amount
             FROM dbo.Orders AS o
             WHERE o.CustomerID = c.CustomerID
             ORDER BY o.OrderDate DESC) AS o
WHERE c.Region = 'West'
  AND c.CustomerID <= 500
OPTION (MAXDOP 1);
GO
