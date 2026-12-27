/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES: batch mode on normal tables (SQL Server 2019 and later).
Needs compatibility level 150 or higher and Enterprise (or Developer) edition.
The same LAG query twice: without batch mode, then with it.
The INDEX hint makes both read the whole table, so there is a Sort to compare. For the test only.
SQL Server 2017 does not know the DISALLOW_BATCH_MODE hint, so this file is for 2019 and later.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 8c. Row mode
DROP TABLE IF EXISTS #RowMode;
GO
WITH WithPrevious AS
(
    SELECT CustomerID, OrderDate, Amount,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate,
           LAG(Amount)    OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount
    FROM dbo.Orders1M WITH (INDEX (PK_Orders1M))
)
SELECT CustomerID,
       MAX(DATEDIFF(DAY, PrevDate, OrderDate)) AS LongestGapDays,
       MIN(Amount - PrevAmount)                AS BiggestDrop
INTO #RowMode
FROM WithPrevious
GROUP BY CustomerID
OPTION (USE HINT ('DISALLOW_BATCH_MODE'));
GO

-- 8d. Batch mode allowed (the default)
DROP TABLE IF EXISTS #BatchMode;
GO
WITH WithPrevious AS
(
    SELECT CustomerID, OrderDate, Amount,
           LAG(OrderDate) OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevDate,
           LAG(Amount)    OVER (PARTITION BY CustomerID ORDER BY OrderDate, OrderID) AS PrevAmount
    FROM dbo.Orders1M WITH (INDEX (PK_Orders1M))
)
SELECT CustomerID,
       MAX(DATEDIFF(DAY, PrevDate, OrderDate)) AS LongestGapDays,
       MIN(Amount - PrevAmount)                AS BiggestDrop
INTO #BatchMode
FROM WithPrevious
GROUP BY CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO
