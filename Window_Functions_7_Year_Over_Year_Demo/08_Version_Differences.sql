/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES.
8a and 8b need the index from file 06. They run TEST 2 without batch mode, then with it, for the
first 20,000 products (1.2 million rows). Batch mode on normal tables: SQL Server 2019 and later,
compatibility level 150 or higher, Enterprise or Developer edition.
8c. GENERATE_SERIES: SQL Server 2022 and later, compatibility level 160 or higher.
It makes the list of months without a table.
On SQL Server 2017 the hint in 8a does not exist.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 8a. Row mode
DROP TABLE IF EXISTS #Test2;
GO
SELECT s.ProductID, s.MonthStart, s.Amount, ly.Amount AS LastYear
INTO #Test2
FROM dbo.ProductSales AS s
LEFT JOIN dbo.ProductSales AS ly
       ON ly.ProductID  = s.ProductID
      AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart)
WHERE s.ProductID <= 20000
OPTION (USE HINT ('DISALLOW_BATCH_MODE'));
GO

-- 8b. Batch mode allowed (the default)
DROP TABLE IF EXISTS #Test2;
GO
SELECT s.ProductID, s.MonthStart, s.Amount, ly.Amount AS LastYear
INTO #Test2
FROM dbo.ProductSales AS s
LEFT JOIN dbo.ProductSales AS ly
       ON ly.ProductID  = s.ProductID
      AND ly.MonthStart = DATEADD(YEAR, -1, s.MonthStart)
WHERE s.ProductID <= 20000;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 8c. The calendar without a table (2022 and later)
SELECT DATEADD(MONTH, value, CAST('2021-01-01' AS date)) AS MonthStart
FROM GENERATE_SERIES(0, 59);
GO
