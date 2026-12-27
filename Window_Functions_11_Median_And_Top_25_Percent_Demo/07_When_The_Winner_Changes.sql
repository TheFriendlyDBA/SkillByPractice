/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES, on the 1 million row table.
7a. TEST 2 (PERCENTILE_CONT) without an index on StoreID.
7b. The same query after creating the matching index. The index is dropped again at the end of 7b.
7c and 7d. 50,000 small groups, 20 deliveries each: OFFSET, then ROW_NUMBER.
    They use the index on CustomerID, DeliveryMinutes from file 01.
7e. Same answers? DifferentRows must be 0.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
The result goes into a temp table so we time the query, not the SSMS grid.
*****************************************************************************************/

USE SalesLab;
GO

SET STATISTICS IO, TIME ON;
GO
-- 7a. TEST 2 without the index
DROP INDEX IF EXISTS IX_DeliveriesSmall_Store_Minutes ON dbo.DeliveriesSmall;
GO
DROP TABLE IF EXISTS #NoIndex;
GO
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Slowest25StartsAt
INTO #NoIndex
FROM dbo.DeliveriesSmall;
GO

-- 7b. TEST 2 with the index
CREATE INDEX IX_DeliveriesSmall_Store_Minutes ON dbo.DeliveriesSmall (StoreID, DeliveryMinutes);
GO
DROP TABLE IF EXISTS #WithIndex;
GO
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5)  WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Slowest25StartsAt
INTO #WithIndex
FROM dbo.DeliveriesSmall;
GO
DROP INDEX IF EXISTS IX_DeliveriesSmall_Store_Minutes ON dbo.DeliveriesSmall;
GO

-- 7c. Many small groups, OFFSET
DROP TABLE IF EXISTS #SmallOffset;
GO
SELECT c.CustomerID, m.MedianMinutes, q.DeliveryMinutes AS Slowest25StartsAt
INTO #SmallOffset
FROM (SELECT CustomerID, COUNT(*) AS cnt FROM dbo.DeliveriesSmall GROUP BY CustomerID) AS c
CROSS APPLY
(
    SELECT AVG(1.0 * x.DeliveryMinutes) AS MedianMinutes      -- one middle row, or two
    FROM (SELECT d.DeliveryMinutes
          FROM dbo.DeliveriesSmall AS d
          WHERE d.CustomerID = c.CustomerID
          ORDER BY d.DeliveryMinutes
          OFFSET (c.cnt - 1) / 2 ROWS FETCH NEXT 2 - c.cnt % 2 ROWS ONLY) AS x
) AS m
CROSS APPLY
(
    SELECT d.DeliveryMinutes
    FROM dbo.DeliveriesSmall AS d
    WHERE d.CustomerID = c.CustomerID
    ORDER BY d.DeliveryMinutes
    OFFSET (c.cnt * 3 + 3) / 4 - 1 ROWS FETCH NEXT 1 ROWS ONLY
) AS q;
GO

-- 7d. Many small groups, ROW_NUMBER
DROP TABLE IF EXISTS #SmallNumber;
GO
WITH Numbered AS
(
    SELECT CustomerID, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY CustomerID ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY CustomerID)                          AS cnt
    FROM dbo.DeliveriesSmall
)
SELECT CustomerID,
       AVG(CASE WHEN rn IN ((cnt + 1) / 2, (cnt + 2) / 2)
                THEN 1.0 * DeliveryMinutes END)                 AS MedianMinutes,
       MIN(CASE WHEN rn * 4 >= cnt * 3 THEN DeliveryMinutes END) AS Slowest25StartsAt
INTO #SmallNumber
FROM Numbered
GROUP BY CustomerID;
GO
SET STATISTICS IO, TIME OFF;
GO

-- 7e. Same answers?
SELECT COUNT(*) AS Stores,
       SUM(CASE WHEN ABS(a.MedianMinutes - b.MedianMinutes) < 0.001
                 AND a.Slowest25StartsAt = b.Slowest25StartsAt THEN 0 ELSE 1 END) AS DifferentRows
FROM #NoIndex AS a FULL JOIN #WithIndex AS b ON b.StoreID = a.StoreID;
SELECT COUNT(*) AS Customers,
       SUM(CASE WHEN ABS(a.MedianMinutes - b.MedianMinutes) < 0.001
                 AND a.Slowest25StartsAt = b.Slowest25StartsAt THEN 0 ELSE 1 END) AS DifferentRows
FROM #SmallOffset AS a FULL JOIN #SmallNumber AS b ON b.CustomerID = a.CustomerID;
GO
