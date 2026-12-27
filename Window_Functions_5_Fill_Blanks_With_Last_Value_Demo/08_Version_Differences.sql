/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES
IGNORE NULLS: SQL Server 2022 and later. On 2017 and 2019, file 05 fails with an error.
Batch mode on normal tables: SQL Server 2019 and later, compatibility level 150 or higher,
Enterprise (or Developer) edition. Same query twice, on 500 products (1 million rows): 8a without batch mode, 8b with it allowed.
On SQL Server 2017 the hint does not exist, so this file is for 2019 and later.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 8a. TEST 2 in row mode: one row at a time
DROP TABLE IF EXISTS #Test2;
GO
WITH Marked AS
(
    SELECT ProductID, PriceDate, Price,
           MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
               OVER (PARTITION BY ProductID ORDER BY PriceDate
                     ROWS UNBOUNDED PRECEDING) AS KnownDate      -- date of the last known price
    FROM dbo.DailyPrices
    WHERE ProductID <= 500
)
SELECT ProductID, PriceDate,
       MAX(Price) OVER (PARTITION BY ProductID, KnownDate) AS FilledPrice
INTO #Test2
FROM Marked
OPTION (USE HINT ('DISALLOW_BATCH_MODE'));
GO

-- 8b. TEST 2 with batch mode allowed (the default)
DROP TABLE IF EXISTS #Test2;
GO
WITH Marked AS
(
    SELECT ProductID, PriceDate, Price,
           MAX(CASE WHEN Price IS NOT NULL THEN PriceDate END)
               OVER (PARTITION BY ProductID ORDER BY PriceDate
                     ROWS UNBOUNDED PRECEDING) AS KnownDate      -- date of the last known price
    FROM dbo.DailyPrices
    WHERE ProductID <= 500
)
SELECT ProductID, PriceDate,
       MAX(Price) OVER (PARTITION BY ProductID, KnownDate) AS FilledPrice
INTO #Test2
FROM Marked;
GO
SET STATISTICS IO, TIME OFF;
GO
