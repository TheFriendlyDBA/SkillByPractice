/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SOLUTION: one index with the rows already in line: StoreID, then DeliveryMinutes.
6a. TEST 4: count each store, then jump to the middle with OFFSET and FETCH.
6b. TEST 1 again, now with the index.
6c. Same answers? DifferentRows must be 0. And what the index costs on disk.
Do not run TEST 2 (file 04) with this index on the big table: file 07 shows why.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

DROP INDEX IF EXISTS IX_Deliveries_Store_Minutes ON dbo.Deliveries;
CREATE INDEX IX_Deliveries_Store_Minutes ON dbo.Deliveries (StoreID, DeliveryMinutes);
GO

SET STATISTICS IO, TIME ON;
GO
-- 6a. TEST 4
DROP TABLE IF EXISTS #Test4;
GO
SELECT c.StoreID, m.MedianMinutes, q.DeliveryMinutes AS Slowest25StartsAt
INTO #Test4
FROM (SELECT StoreID, COUNT(*) AS cnt FROM dbo.Deliveries GROUP BY StoreID) AS c
CROSS APPLY
(
    SELECT AVG(1.0 * x.DeliveryMinutes) AS MedianMinutes      -- one middle row, or two
    FROM (SELECT d.DeliveryMinutes
          FROM dbo.Deliveries AS d
          WHERE d.StoreID = c.StoreID
          ORDER BY d.DeliveryMinutes
          OFFSET (c.cnt - 1) / 2 ROWS FETCH NEXT 2 - c.cnt % 2 ROWS ONLY) AS x
) AS m
CROSS APPLY
(
    SELECT d.DeliveryMinutes
    FROM dbo.Deliveries AS d
    WHERE d.StoreID = c.StoreID
    ORDER BY d.DeliveryMinutes
    OFFSET (c.cnt * 3 + 3) / 4 - 1 ROWS FETCH NEXT 1 ROWS ONLY
) AS q;
GO

-- 6b. TEST 1 again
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

-- 6c. Same answers? DifferentRows must be 0
SELECT COUNT(*) AS Stores,
       SUM(CASE WHEN ABS(a.MedianMinutes - b.MedianMinutes) < 0.001
                 AND a.Slowest25StartsAt = b.Slowest25StartsAt THEN 0 ELSE 1 END) AS DifferentRows
FROM #Test1 AS a FULL JOIN #Test4 AS b ON b.StoreID = a.StoreID;

-- What the index costs
SELECT i.name, SUM(p.used_page_count) / 128 AS SizeMB
FROM sys.dm_db_partition_stats AS p
JOIN sys.indexes AS i ON i.object_id = p.object_id AND i.index_id = p.index_id
WHERE p.object_id = OBJECT_ID('dbo.Deliveries')
GROUP BY i.name;
GO
