/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: APPROX_PERCENTILE_CONT and APPROX_PERCENTILE_DISC. SQL Server 2022 and later only.
These are real GROUP BY functions. The answer is close, not exact:
Microsoft documents a rank error of up to 1.33% with 99% confidence.
5a is the test. 5b gets the exact answer again and shows how far away the approximate one is.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

-- 5a. The approximate functions
SET STATISTICS IO, TIME ON;
GO
DROP TABLE IF EXISTS #Test3;
GO
SELECT StoreID,
       APPROX_PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) AS MedianMinutes,
       APPROX_PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) AS Slowest25StartsAt
INTO #Test3
FROM dbo.Deliveries
GROUP BY StoreID;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 5b. How far is it from the exact answer?
DROP TABLE IF EXISTS #Exact;
GO
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Slowest25StartsAt
INTO #Exact
FROM dbo.Deliveries;
GO
SELECT COUNT(*) AS Stores,
       SUM(CASE WHEN ABS(e.MedianMinutes - a.MedianMinutes) < 0.001 THEN 1 ELSE 0 END) AS SameMedian,
       CAST(MAX(ABS(e.MedianMinutes - a.MedianMinutes)) AS decimal(9,1)) AS BiggestDifferenceMinutes
FROM #Exact AS e JOIN #Test3 AS a ON a.StoreID = e.StoreID;
GO
