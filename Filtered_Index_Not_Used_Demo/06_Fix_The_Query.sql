/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 1: give SQL Server a query it can PROVE is about open orders.
6a. A separate query for the filtered case: the procedure tests the value, and the open-orders
    branch uses the literal 'Open'.
    Trade-off: two copies of the query to keep in step; only helps the values you write out.
6b. OPTION (RECOMPILE): a fresh plan for each run, built for the actual value, so the
    filtered index qualifies.
    Trade-off: compiles on every call (CPU); fine for a report, not for a query run 1,000 times a second.
6c. Dynamic SQL with the value written into the text (from a fixed list, never raw user input).
    Trade-off: one cached plan per value; SQL injection if done wrong.
Symptoms after each fix: the small filtered index again, a handful of reads on Orders, no warning.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE FilteredIndexDemo;
GO

-- 6a. A separate query for the open orders
CREATE OR ALTER PROCEDURE dbo.GetOrdersByStatus_Split
    @Status varchar(10)
AS
IF @Status = 'Open'
    SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
    FROM dbo.Orders AS o
    JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
    WHERE o.Status = 'Open'
    ORDER BY o.OrderDate;
ELSE
    SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
    FROM dbo.Orders AS o
    JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
    WHERE o.Status = @Status
    ORDER BY o.OrderDate;
GO

-- 6b. OPTION (RECOMPILE)
CREATE OR ALTER PROCEDURE dbo.GetOrdersByStatus_Recompile
    @Status varchar(10)
AS
SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
FROM dbo.Orders AS o
JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
WHERE o.Status = @Status
ORDER BY o.OrderDate
OPTION (RECOMPILE);
GO

-- 6c. Dynamic SQL: the value goes into the text, but only from a fixed list
CREATE OR ALTER PROCEDURE dbo.GetOrdersByStatus_Dynamic
    @Status varchar(10)
AS
IF @Status NOT IN ('Open', 'Shipped', 'Cancelled')
BEGIN
    RAISERROR('Unknown status', 16, 1);
    RETURN;
END;
DECLARE @sql nvarchar(400) =
    N'SELECT o.OrderID, o.OrderDate, c.CustomerName, o.Amount
      FROM dbo.Orders AS o
      JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
      WHERE o.Status = ''' + @Status + N'''
      ORDER BY o.OrderDate;';
EXEC sys.sp_executesql @sql;
GO

SET STATISTICS IO, TIME ON;
GO

EXEC dbo.GetOrdersByStatus_Split     @Status = 'Open';
GO
EXEC dbo.GetOrdersByStatus_Recompile @Status = 'Open';
GO
EXEC dbo.GetOrdersByStatus_Dynamic   @Status = 'Open';
GO
