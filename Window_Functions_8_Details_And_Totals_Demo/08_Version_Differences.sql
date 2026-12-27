/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES: batch mode on normal tables (SQL Server 2019 and later).
Needs compatibility level 150 or higher and Enterprise (or Developer) edition.
The hint plans one query with the rules of SQL Server 2017: no batch mode on normal tables.
About 1 million orders: the 2,400 biggest customers.
8a. SUM OVER, row mode.   8b. SUM OVER, batch mode allowed (the default).
8c. TEST 2 in row mode: what to use when you do not get batch mode.
On SQL Server 2017, 8a and 8b are the same: there is no batch mode for this table.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO
SET STATISTICS IO, TIME ON;
GO

-- 8a. SUM OVER, row mode
DROP TABLE IF EXISTS #Test3;
GO
SELECT OrderID, CustomerID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
INTO #Test3
FROM dbo.Orders
WHERE CustomerID <= 2400
OPTION (USE HINT ('QUERY_OPTIMIZER_COMPATIBILITY_LEVEL_140'));
GO

-- 8b. SUM OVER, batch mode allowed (the default)
DROP TABLE IF EXISTS #Test3;
GO
SELECT OrderID, CustomerID, Amount,
       SUM(Amount) OVER (PARTITION BY CustomerID) AS CustomerTotal
INTO #Test3
FROM dbo.Orders
WHERE CustomerID <= 2400;
GO

-- 8c. GROUP BY and join, row mode
DROP TABLE IF EXISTS #Test2;
GO
WITH Totals AS
(
    SELECT CustomerID, SUM(Amount) AS CustomerTotal
    FROM dbo.Orders
    GROUP BY CustomerID
)
SELECT o.OrderID, o.CustomerID, o.Amount, t.CustomerTotal
INTO #Test2
FROM dbo.Orders AS o
JOIN Totals     AS t ON t.CustomerID = o.CustomerID
WHERE o.CustomerID <= 2400
OPTION (USE HINT ('QUERY_OPTIMIZER_COMPATIBILITY_LEVEL_140'));
GO
SET STATISTICS IO, TIME OFF;
GO
