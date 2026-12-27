/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: ROW_NUMBER and COUNT. Line up each store's deliveries and pick the middle.
The slowest 25% start at the first row that is three quarters down the line.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test1;
GO
WITH Numbered AS
(
    SELECT StoreID, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY StoreID)                          AS cnt
    FROM dbo.Deliveries
)
SELECT StoreID,
       AVG(CASE WHEN rn IN ((cnt + 1) / 2, (cnt + 2) / 2)
                THEN 1.0 * DeliveryMinutes END)                 AS MedianMinutes,
       MIN(CASE WHEN rn * 4 >= cnt * 3 THEN DeliveryMinutes END) AS Slowest25StartsAt
INTO #Test1
FROM Numbered
GROUP BY StoreID;
GO
SET STATISTICS IO, TIME OFF;
GO
