/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 1: get the filter below the window function.
6a. Variable at level 150: add OPTION (RECOMPILE). SQL Server compiles the query with the
    value 42 in place of the variable, so it is treated like the literal and pushed down.
    Trade-off: a fresh compile on every run (CPU), and the plan is not reused.
    (On SQL Server 2016-2019 the hint USE HINT('ENABLE_QUERY_OPTIMIZER_HOTFIXES'), or trace
    flag 4199, also pushes it down. Tested on SQL Server 2017.)
6b. An inline table-valued function with a parameter. The filter sits INSIDE, on the
    table, before the window function. Same answers as the view, seeks on any version
    and any compatibility level.
    Trade-off: one more object to maintain, and callers must use it instead of the view.
6c. TEST 3 rewritten with CROSS APPLY to the function: one seek per VIP customer.
6d. For a store filter, decide what the numbers should mean. If you really want them
    counted per customer across ALL stores, the whole history must be read (see 07).
    If "per customer, at this store" is what you need, filter first on purpose.
    Trade-off: different answers, so it is a business decision, not a tuning trick.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE WindowViewDemo;
GO

-- The function used in 6b and 6c
CREATE OR ALTER FUNCTION dbo.CustomerOrderHistoryFor (@CustomerID int)
RETURNS TABLE
AS
RETURN
SELECT  OrderID,
        CustomerID,
        StoreID,
        OrderDate,
        Amount,
        ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC) AS OrderNo_NewestFirst,
        SUM(Amount)  OVER (PARTITION BY CustomerID)                         AS CustomerTotal
FROM dbo.Orders
WHERE CustomerID = @CustomerID;     -- the filter runs first
GO

-- Level 150, like TEST 2b (already set if you ran 03)
ALTER DATABASE WindowViewDemo SET COMPATIBILITY_LEVEL = 150;
GO

SET STATISTICS IO, TIME ON;
GO

-- 6a. At level 150: the variable query with OPTION (RECOMPILE)
DECLARE @CustomerID int = 42;

SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = @CustomerID
OPTION (RECOMPILE);
GO

-- 6b. At level 150: the function, with a variable
DECLARE @CustomerID int = 42;

SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistoryFor(@CustomerID);
GO

-- Back to the level this server normally uses (170 = SQL Server 2025, 160 = 2022)
ALTER DATABASE WindowViewDemo SET COMPATIBILITY_LEVEL = 170;
GO

-- 6c. TEST 3 rewritten: VIP customers, one function call each
SELECT c.CustomerName, h.OrderID, h.StoreID, h.OrderDate, h.Amount,
       h.OrderNo_NewestFirst, h.CustomerTotal
FROM dbo.Customers AS c
CROSS APPLY dbo.CustomerOrderHistoryFor(c.CustomerID) AS h
WHERE c.Tier = 'VIP';
GO

-- 6d. Store 7, numbered per customer AT THIS STORE (a different question, on purpose)
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount,
       ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY OrderDate DESC) AS OrderNo_AtThisStore,
       SUM(Amount)  OVER (PARTITION BY CustomerID)                         AS CustomerTotal_AtThisStore
FROM dbo.Orders
WHERE StoreID = 7;
GO

SET STATISTICS IO, TIME OFF;
GO
