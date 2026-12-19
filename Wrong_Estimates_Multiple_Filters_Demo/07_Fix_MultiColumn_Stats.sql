/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION 2: when you can't change the query, give SQL Server multi-column statistics.
SQL Server only creates single-column statistics on its own. One statistics object on
(City, Province, AreaCode) also covers (City, Province): it stores how many distinct
combinations exist. 100 combinations -> 1% -> 10,000 rows, with both CEs.
Trade-off: it gives the AVERAGE combination (fine here, every city has 10,000), the column
order matters (the filters must match the leading columns), and it needs updating like any
statistics. An index on the same columns creates these statistics too.
*****************************************************************************************/

USE EstimateDemo;
GO

CREATE STATISTICS st_City_Province_AreaCode
ON dbo.Customers (City, Province, AreaCode) WITH FULLSCAN;
GO

-- The density vector: 1 / distinct combinations
DBCC SHOW_STATISTICS ('dbo.Customers', st_City_Province_AreaCode) WITH DENSITY_VECTOR;
GO

-- 7a. TEST 1 query, unchanged
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS'
ORDER BY SignupDate DESC;
GO

-- 7b. TEST 3 query on the old CE, unchanged
SELECT CustomerID, FullName, Email, SignupDate, Notes
FROM dbo.Customers
WHERE City = 'Halifax' AND Province = 'NS' AND AreaCode = '902'
ORDER BY SignupDate DESC
OPTION (USE HINT('FORCE_LEGACY_CARDINALITY_ESTIMATION'));
GO
