/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: create the index the spool was building, once, for good.
The spool's recipe (from the plan, or from 05_Find): seek on CustomerID, carry OrderDate
and Amount. So: key CustomerID, then OrderDate (the TOP (1) ORDER BY column, which also
removes the sort), and INCLUDE Amount.
Result: an Index Seek + Top per customer. No spool, no Worktable, under a second, and
without the MAXDOP hint (6d) SQL Server no longer needs a parallel plan.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run the queries.
*****************************************************************************************/

USE SpoolDemo;
GO

-- 6a. The index the spool was building on every run
CREATE INDEX IX_Orders_CustomerID_OrderDate
    ON dbo.Orders (CustomerID, OrderDate)
    INCLUDE (Amount);
GO

SET STATISTICS IO, TIME ON;
GO

-- 6b. TEST 1 again: all 10,000 West customers, one thread
SELECT c.CustomerID, c.FullName, o.OrderDate, o.Amount
FROM dbo.Customers AS c
CROSS APPLY (SELECT TOP (1) o.OrderDate, o.Amount
             FROM dbo.Orders AS o
             WHERE o.CustomerID = c.CustomerID
             ORDER BY o.OrderDate DESC) AS o
WHERE c.Region = 'West'
OPTION (MAXDOP 1);
GO

-- 6c. TEST 2 again: only 100 customers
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

-- 6d. TEST 3 again: no MAXDOP hint. Is a parallel plan still needed?
SELECT c.CustomerID, c.FullName, o.OrderDate, o.Amount
FROM dbo.Customers AS c
CROSS APPLY (SELECT TOP (1) o.OrderDate, o.Amount
             FROM dbo.Orders AS o
             WHERE o.CustomerID = c.CustomerID
             ORDER BY o.OrderDate DESC) AS o
WHERE c.Region = 'West';
GO
