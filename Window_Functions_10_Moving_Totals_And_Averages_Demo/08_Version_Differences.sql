/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES: the self-join of TEST 1 without and with batch mode, on about 1 million rows.
Batch mode on normal tables needs SQL Server 2019, compatibility level 150 and Enterprise (or Developer) edition.
8a uses the optimizer rules of SQL Server 2017 (level 140): no batch mode on normal tables. Also runs on 2017.
8b is the same query with the default rules. On SQL Server 2017 both are the same.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 8a. The rules of SQL Server 2017
DROP TABLE IF EXISTS #Test1;
GO
SELECT c.CustomerID, c.MonthStart, c.Sales,
       SUM(p.Sales)                             AS Total3,
       CAST(SUM(p.Sales) / 3 AS decimal(12,2)) AS Avg3
INTO #Test1
FROM dbo.CustomerMonths1M AS c
JOIN dbo.CustomerMonths1M AS p
  ON  p.CustomerID = c.CustomerID
  AND p.MonthStart BETWEEN DATEADD(MONTH, -2, c.MonthStart) AND c.MonthStart
GROUP BY c.CustomerID, c.MonthStart, c.Sales
OPTION (USE HINT ('QUERY_OPTIMIZER_COMPATIBILITY_LEVEL_140'));
GO

-- 8b. The default rules: batch mode is allowed
DROP TABLE IF EXISTS #Test1;
GO
SELECT c.CustomerID, c.MonthStart, c.Sales,
       SUM(p.Sales)                             AS Total3,
       CAST(SUM(p.Sales) / 3 AS decimal(12,2)) AS Avg3
INTO #Test1
FROM dbo.CustomerMonths1M AS c
JOIN dbo.CustomerMonths1M AS p
  ON  p.CustomerID = c.CustomerID
  AND p.MonthStart BETWEEN DATEADD(MONTH, -2, c.MonthStart) AND c.MonthStart
GROUP BY c.CustomerID, c.MonthStart, c.Sales;
GO
SET STATISTICS IO, TIME OFF;
GO
