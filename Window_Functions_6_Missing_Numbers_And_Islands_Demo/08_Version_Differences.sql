/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES: GENERATE_SERIES needs SQL Server 2022 and compatibility level 160.
A side test, so it checks only the first 1 million invoice numbers.
8a. Which version and compatibility level is this?
8b. A number generator that works on every version: ROW_NUMBER over two system tables.
8c. GENERATE_SERIES. On SQL Server 2017 and 2019 this one FAILS: "Invalid object name".
8d. The same numbers in variables: SQL Server guesses 50 rows, and picks a slow join.
8e. OPTION (RECOMPILE) fixes that guess on SQL Server 2025, but not on SQL Server 2022.
*****************************************************************************************/

USE SalesLab;
GO

-- 8a.
SELECT SERVERPROPERTY('ProductMajorVersion') AS MajorVersion, compatibility_level
FROM sys.databases
WHERE name = 'SalesLab';
GO
SET STATISTICS IO, TIME ON;
GO

-- 8b. Works everywhere
DROP TABLE IF EXISTS #Test1;
GO
WITH Nums AS
(
    SELECT TOP (1000000) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS int) AS n
    FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b
)
SELECT n AS MissingNo
INTO #Test1
FROM Nums
WHERE NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = n);
GO

-- 8c. SQL Server 2022 and later
DROP TABLE IF EXISTS #Test3;
GO
SELECT s.value AS MissingNo
INTO #Test3
FROM GENERATE_SERIES(1, 1000000) AS s
WHERE NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = s.value);
GO

-- 8d. The same query, with variables
DROP TABLE IF EXISTS #Variables;
GO
DECLARE @First int = 1, @Last int = 1000000;

SELECT s.value AS MissingNo
INTO #Variables
FROM GENERATE_SERIES(@First, @Last) AS s
WHERE NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = s.value);
GO

-- 8e. With variables and RECOMPILE. Compare 2025 and 2022.
DROP TABLE IF EXISTS #Recompile;
GO
DECLARE @First int = 1, @Last int = 1000000;

SELECT s.value AS MissingNo
INTO #Recompile
FROM GENERATE_SERIES(@First, @Last) AS s
WHERE NOT EXISTS (SELECT 1 FROM dbo.Invoices AS i WHERE i.InvoiceNo = s.value)
OPTION (RECOMPILE);
GO
SET STATISTICS IO, TIME OFF;
GO
