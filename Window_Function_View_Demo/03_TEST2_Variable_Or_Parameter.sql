/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the same CustomerID filter, but the value comes from a variable or a parameter.
Problem:  with a literal (42) the filter goes below the window function and seeks.
          With a variable or a parameter, older optimizer rules leave the filter ABOVE
          the window function. In the lab that happens on SQL Server 2017 and 2019, and
          on SQL Server 2022 and 2025 when the database is at compatibility level 150 or
          lower (common after an upgrade). Level 160 and higher pushes it down.
Symptoms: the query that read 100 rows now reads, sorts and numbers all 200,000 orders
          and filters at the top, exactly like TEST 1b.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE WindowViewDemo;
GO

-- The procedure used in 2c
CREATE OR ALTER PROCEDURE dbo.GetCustomerHistory
    @CustomerID int
AS
SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = @CustomerID;
GO

SET STATISTICS IO, TIME ON;
GO

-- 2a. A variable, at today's compatibility level
DECLARE @CustomerID int = 42;

SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = @CustomerID;
GO

-- 2b. Same query, database at compatibility level 150 (SQL Server 2019)
ALTER DATABASE WindowViewDemo SET COMPATIBILITY_LEVEL = 150;
GO

DECLARE @CustomerID int = 42;

SELECT OrderID, CustomerID, StoreID, OrderDate, Amount, OrderNo_NewestFirst, CustomerTotal
FROM dbo.CustomerOrderHistory
WHERE CustomerID = @CustomerID;
GO

-- 2c. A stored procedure parameter, still at level 150
EXEC dbo.GetCustomerHistory @CustomerID = 42;
GO

SET STATISTICS IO, TIME OFF;
GO
-- The database stays at level 150 until 06_Fix_Rewrite_The_Query.sql sets it back.
-- (Changing the level also empties this database's plan cache, so 05 starts from 2b.)
