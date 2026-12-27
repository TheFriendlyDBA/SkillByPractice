/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: PERCENTILE_CONT and PERCENTILE_DISC. Short to write.
CONT may return a value between two rows (the median of an even count). DISC returns a real value from the table.
They are window functions, not GROUP BY functions, so DISTINCT is needed.
4a is the test. 4b runs TEST 1 again and proves that both give the same answers.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 4a. The test
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test2;
GO
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Slowest25StartsAt
INTO #Test2
FROM dbo.Deliveries;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 4b. Same answers as TEST 1? DifferentRows must be 0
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
SELECT COUNT(*) AS Stores,
       SUM(CASE WHEN ABS(a.MedianMinutes - b.MedianMinutes) < 0.001
                 AND a.Slowest25StartsAt = b.Slowest25StartsAt THEN 0 ELSE 1 END) AS DifferentRows
FROM #Test1 AS a FULL JOIN #Test2 AS b ON b.StoreID = a.StoreID;
GO
