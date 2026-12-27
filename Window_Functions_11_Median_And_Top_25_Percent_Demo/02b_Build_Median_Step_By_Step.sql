/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD THE MEDIAN PART BY PART, on the same nine rows as file 02.
Already know this? Skip to file 03.
Step 1. ROW_NUMBER: line up each store's deliveries, fastest first.
Step 2. COUNT OVER: how many are in the line?
Step 3. The middle: one row when the count is odd, two rows when it is even.
Step 4. Average the middle: that is the median.
Step 5. PERCENTILE_CONT does the same, but repeats the answer on every row. DISTINCT removes the repeats.
Step 6. The slowest 25%: the first row that is three quarters down the line.
Step 7. CONT or DISC: a calculated value, or a real value from the table.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (OrderID int PRIMARY KEY, StoreID int, DeliveryMinutes int);
INSERT #Sample VALUES
(1, 1, 300), (2, 1, 420), (3, 1, 480), (4, 1, 600), (5, 1, 9000),
(6, 2, 240), (7, 2, 360), (8, 2, 500), (9, 2, 700);
GO

-- Step 1. Fastest is number 1, for each store
SELECT StoreID, DeliveryMinutes,
       ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn
FROM #Sample
ORDER BY StoreID, rn;
GO

-- Step 2. Store 1 has 5 deliveries, store 2 has 4
-- Step 3. First and second middle: the same row number when the count is odd
SELECT StoreID, DeliveryMinutes,
       ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn,
       COUNT(*)     OVER (PARTITION BY StoreID)                          AS cnt,
       (COUNT(*) OVER (PARTITION BY StoreID) + 1) / 2                    AS middle1,
       (COUNT(*) OVER (PARTITION BY StoreID) + 2) / 2                    AS middle2
FROM #Sample
ORDER BY StoreID, rn;
GO

-- Step 4. Keep the middle and average it: 480 and 430
WITH Numbered AS
(
    SELECT StoreID, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY StoreID)                          AS cnt
    FROM #Sample
)
SELECT StoreID, AVG(1.0 * DeliveryMinutes) AS MedianMinutes
FROM Numbered
WHERE rn IN ((cnt + 1) / 2, (cnt + 2) / 2)
GROUP BY StoreID;
GO

-- Step 5a. The built-in function: right answer, but on all nine rows
SELECT StoreID, DeliveryMinutes,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes
FROM #Sample;

-- Step 5b. One row per store
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes
FROM #Sample;
GO

-- Step 6. rn / cnt >= 3 / 4, written without a division: 600 and 500
WITH Numbered AS
(
    SELECT StoreID, DeliveryMinutes,
           ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes) AS rn,
           COUNT(*)     OVER (PARTITION BY StoreID)                          AS cnt
    FROM #Sample
)
SELECT StoreID, MIN(DeliveryMinutes) AS Slowest25StartsAt
FROM Numbered
WHERE rn * 4 >= cnt * 3
GROUP BY StoreID;
GO

-- Step 7. Store 2: CONT says 550, but no delivery took 550 minutes. DISC says 500, a real one.
SELECT DISTINCT StoreID,
       PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Cont75,
       PERCENTILE_DISC(0.75) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS Disc75
FROM #Sample;
GO
DROP TABLE #Sample;
GO
