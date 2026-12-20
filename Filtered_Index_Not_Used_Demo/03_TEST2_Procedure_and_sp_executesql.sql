/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the same query in a stored procedure and in sp_executesql (how most apps send it).
Problem:  a parameter is worse than a variable: its plan is CACHED and reused for every value.
          A plan built on the filtered index would return only open orders, even when the next
          call asks for 'Cancelled'. So SQL Server never builds that plan.
Symptoms: 2a and 2b: the same full scan of Orders as TEST 1b, even though the value is 'Open'.
          Plan warning on the SELECT operator; the plan XML lists the index under UnmatchedIndexes.
          2c: the cached plan is reused for 'Cancelled' (20,000 rows): it has to work for any value.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE FilteredIndexDemo;
GO

-- The procedure the application calls
CREATE OR ALTER PROCEDURE dbo.GetOrdersByStatus
    @Status varchar(10)
AS
SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = @Status
ORDER BY o.OrderDate;
GO

SET STATISTICS IO, TIME ON;
GO

-- 2a. Stored procedure, asking for the open orders
EXEC dbo.GetOrdersByStatus @Status = 'Open';
GO

-- 2b. sp_executesql (what most apps and ORMs send), asking for the open orders
EXEC sp_executesql
    N'SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
      FROM dbo.Orders AS o
      JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
      WHERE o.Status = @Status
      ORDER BY o.OrderDate;',
    N'@Status varchar(10)',
    @Status = 'Open';
GO

-- 2c. The same procedure for another value: the cached plan must work for this one too
EXEC dbo.GetOrdersByStatus @Status = 'Cancelled';
GO
