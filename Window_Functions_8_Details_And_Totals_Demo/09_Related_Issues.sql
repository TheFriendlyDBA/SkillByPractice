/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a and 9b use about 1 million orders, the 2,400 biggest customers.
9a. Three totals with the same OVER: they share the work.
9b. Three totals with different OVER clauses: each one adds a Sort.
9c. A scalar function that looks up the total, called for every row (1 customer in 1,000 here).
9d. COUNT(DISTINCT) does not work with OVER. Two DENSE_RANKs do the same job.
9e. A DBA example: rows per partition as a percent of the table, details and total together.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO

-- 9a. Same OVER three times
DROP TABLE IF EXISTS #Same;
GO
SELECT OrderID, CustomerID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal,
       COUNT(*)    OVER (PARTITION BY CustomerID) AS CustomerOrders,
       MAX(Amount) OVER (PARTITION BY CustomerID) AS CustomerBiggest
INTO #Same
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO

-- 9b. Three different OVER clauses
DROP TABLE IF EXISTS #Different;
GO
SELECT OrderID, CustomerID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID)          AS CustomerTotal,
       SUM(Amount) OVER (PARTITION BY StoreID)             AS StoreTotal,
       SUM(Amount) OVER (PARTITION BY YEAR(OrderDate))     AS YearTotal
INTO #Different
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO

-- 9c. A scalar function hides a query. It runs for every row.
CREATE OR ALTER FUNCTION dbo.CustomerTotal (@CustomerID int)
RETURNS decimal(38,2)
AS
BEGIN
    RETURN (SELECT SUM(Amount) FROM dbo.Orders WHERE CustomerID = @CustomerID);
END
GO
DROP TABLE IF EXISTS #Function;
GO
SELECT OrderID, CustomerID, Amount, dbo.CustomerTotal(CustomerID) AS CustomerTotal
INTO #Function
FROM dbo.Orders
WHERE CustomerID % 1000 = 0;
GO
DROP TABLE IF EXISTS #NoFunction;
GO
SELECT OrderID, CustomerID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
INTO #NoFunction
FROM dbo.Orders
WHERE CustomerID % 1000 = 0;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 9d. In how many stores did each customer buy? The first query FAILS on purpose.
SELECT TOP (10) OrderID, CustomerID, StoreID,
       COUNT(DISTINCT StoreID) OVER (PARTITION BY CustomerID) AS CustomerStores
FROM dbo.Orders
WHERE CustomerID = 900000;
GO
-- Rank from the front + rank from the back - 1 = number of different stores.
-- (StoreID is NOT NULL here. With NULLs, the NULL group would be counted too.)
SELECT OrderID, CustomerID, StoreID,
       DENSE_RANK() OVER (PARTITION BY CustomerID ORDER BY StoreID)
     + DENSE_RANK() OVER (PARTITION BY CustomerID ORDER BY StoreID DESC) - 1 AS CustomerStores
FROM dbo.Orders
WHERE CustomerID = 900000
ORDER BY StoreID, OrderID;
GO

-- 9e. DBA example: details and totals together, no GROUP BY needed
DROP TABLE IF EXISTS dbo.OrdersByYear;
IF EXISTS (SELECT 1 FROM sys.partition_schemes   WHERE name = 'PS_OrderYear') DROP PARTITION SCHEME PS_OrderYear;
IF EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = 'PF_OrderYear') DROP PARTITION FUNCTION PF_OrderYear;
CREATE PARTITION FUNCTION PF_OrderYear (datetime2(0))
    AS RANGE RIGHT FOR VALUES ('2022-01-01', '2023-01-01', '2024-01-01', '2025-01-01', '2026-01-01');
CREATE PARTITION SCHEME PS_OrderYear AS PARTITION PF_OrderYear ALL TO ([PRIMARY]);
CREATE TABLE dbo.OrdersByYear (OrderID int NOT NULL, OrderDate datetime2(0) NOT NULL) ON PS_OrderYear (OrderDate);
INSERT dbo.OrdersByYear WITH (TABLOCK) SELECT OrderID, OrderDate FROM dbo.Orders WHERE OrderID % 10 = 0;
GO
SELECT partition_number, row_count,
       SUM(row_count) OVER () AS TableRows,
       CAST(100.0 * row_count / NULLIF(SUM(row_count) OVER (), 0) AS decimal(5,1)) AS PercentOfTable
FROM sys.dm_db_partition_stats
WHERE object_id = OBJECT_ID('dbo.OrdersByYear') AND index_id < 2
ORDER BY partition_number;
GO
