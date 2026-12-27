/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSIONS: SQL Server 2019 and later can use batch mode on normal tables (Enterprise edition). SQL Server 2017 cannot.
This is TEST 1 again. The hint asks the optimizer to plan the query like SQL Server 2017 does (level 140).
On SQL Server 2017 the hint changes nothing. Look for the Table Spool: that is how row mode counts the rows for NTILE.
The hint is only here to show the difference. Do not use it as a fix.
*****************************************************************************************/

USE SalesLab;
GO

SELECT SERVERPROPERTY('ProductMajorVersion') AS Version, compatibility_level AS DatabaseLevel
FROM sys.databases WHERE name = 'SalesLab';
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test8;
GO
WITH CustomerCounts AS        -- 20 million orders become one row per customer
(
    SELECT CustomerID, COUNT(*) AS OrderCount
    FROM dbo.Orders
    GROUP BY CustomerID
)
SELECT CustomerID, OrderCount,
       NTILE(10) OVER (ORDER BY OrderCount DESC, CustomerID) AS Score
INTO #Test8
FROM CustomerCounts
OPTION (USE HINT('QUERY_OPTIMIZER_COMPATIBILITY_LEVEL_140'));
GO
SET STATISTICS IO, TIME OFF;
GO
