/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES: batch mode on normal tables (SQL Server 2019 and later).
Row mode handles one row at a time. Batch mode handles up to about 900 rows at a time.
Needs compatibility level 150 or higher and Enterprise (or Developer) edition.
Same query twice on the same server: 8a without batch mode, 8b with it.
In the plan, look at the Sort and Window Aggregate operators: "Actual Execution Mode".
The INDEX hint makes both read the whole table, as if our new index did not exist,
so there is a Sort to compare. It is here for the test only.
On SQL Server 2017 the hints do not exist, so this file is for 2019 and later.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
Collecting the plan slows the query down, in our lab by up to about 60 times.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 8a. Row mode
DROP TABLE IF EXISTS #Test3;
GO
WITH Numbered AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY OrderDate DESC, OrderID DESC) AS rn   -- OrderID is the tiebreaker
    FROM dbo.Orders WITH (INDEX (PK_Orders))
)
SELECT CustomerID, OrderID, OrderDate, Amount
INTO #Test3
FROM Numbered
WHERE rn = 1
OPTION (USE HINT ('DISALLOW_BATCH_MODE'));
GO

-- 8b. Batch mode allowed (the default)
DROP TABLE IF EXISTS #Test3;
GO
WITH Numbered AS
(
    SELECT CustomerID, OrderID, OrderDate, Amount,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY OrderDate DESC, OrderID DESC) AS rn   -- OrderID is the tiebreaker
    FROM dbo.Orders WITH (INDEX (PK_Orders))
)
SELECT CustomerID, OrderID, OrderDate, Amount
INTO #Test3
FROM Numbered
WHERE rn = 1;
GO
SET STATISTICS IO, TIME OFF;
GO
