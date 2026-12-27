/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

VERSION DIFFERENCES: batch mode on normal tables. SQL Server 2019 and later only.
Needs compatibility level 150 or higher and Enterprise (or Developer) edition.
On the 1 million row table: 8a and 8b are TEST 1 without and with batch mode, 8c and 8d are TEST 2.
The hint does not exist on SQL Server 2017.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 8a. TEST 1, row mode
DROP TABLE IF EXISTS #Test1;
GO
WITH Numbered AS
(
    SELECT StoreID, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY StoreID)                          AS cnt
    FROM dbo.DeliveriesSmall
)
SELECT StoreID,
       AVG(CASE WHEN rn IN ((cnt + 1) / 2, (cnt + 2) / 2)
                THEN 1.0 * DeliveryMinutes END)                 AS MedianMinutes,
       MIN(CASE WHEN rn * 4 >= cnt * 3 THEN DeliveryMinutes END) AS Slowest25StartsAt
INTO #Test1
FROM Numbered
GROUP BY StoreID
OPTION (USE HINT ('DISALLOW_BATCH_MODE'));
GO

-- 8b. TEST 1, batch mode allowed (the default)
DROP TABLE IF EXISTS #Test1;
GO
WITH Numbered AS
(
    SELECT StoreID, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY StoreID)                          AS cnt
    FROM dbo.DeliveriesSmall
)
SELECT StoreID,
       AVG(CASE WHEN rn IN ((cnt + 1) / 2, (cnt + 2) / 2)
                THEN 1.0 * DeliveryMinutes END)                 AS MedianMinutes,
       MIN(CASE WHEN rn * 4 >= cnt * 3 THEN DeliveryMinutes END) AS Slowest25StartsAt
INTO #Test1
FROM Numbered
GROUP BY StoreID;
GO

-- 8c. TEST 2, row mode
DROP TABLE IF EXISTS #Test2;
GO
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Slowest25StartsAt
INTO #Test2
FROM dbo.DeliveriesSmall
OPTION (USE HINT ('DISALLOW_BATCH_MODE'));
GO

-- 8d. TEST 2, batch mode allowed
DROP TABLE IF EXISTS #Test2;
GO
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Slowest25StartsAt
INTO #Test2
FROM dbo.DeliveriesSmall;
GO
SET STATISTICS IO, TIME OFF;
GO
