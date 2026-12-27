/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. PERCENTILE_CONT without DISTINCT: the answer is repeated on every row.
9b. Whole-number maths: AVG of two int values cuts off the half.
9c. TOP (25) PERCENT takes 25% of the whole table, not 25% of each store.
9d. NULL: PERCENTILE_CONT skips it, ROW_NUMBER counts it.
The big queries here use the 1 million row table.
PRACTICE: find the border of the fastest 10% for each Carrier, exactly, with ROW_NUMBER. Answer: file 10.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a. How many rows come back for 200 stores?
SELECT COUNT_BIG(*) AS RowsReturned
FROM (SELECT StoreID,
             PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DeliveryMinutes) OVER (PARTITION BY StoreID) AS MedianMinutes
      FROM dbo.DeliveriesSmall) AS x;
GO

-- 9b. The two middle values 360 and 501
SELECT AVG(v) AS WholeNumbers, AVG(1.0 * v) AS Correct FROM (VALUES (360), (501)) AS t(v);
GO

-- 9c. "The slowest 25% of each store": how many rows does each store really get?
WITH Slowest AS
(
    SELECT TOP (25) PERCENT StoreID
    FROM dbo.DeliveriesSmall
    ORDER BY DeliveryMinutes DESC
),
PerStore AS (SELECT StoreID, COUNT(*) AS cnt FROM dbo.DeliveriesSmall GROUP BY StoreID),
Got      AS (SELECT StoreID, COUNT(*) AS cnt FROM Slowest GROUP BY StoreID)
SELECT MIN(100.0 * ISNULL(g.cnt, 0) / p.cnt) AS LowestPercent,
       MAX(100.0 * ISNULL(g.cnt, 0) / p.cnt) AS HighestPercent
FROM PerStore AS p LEFT JOIN Got AS g ON g.StoreID = p.StoreID;
GO

-- 9c, fixed: number the rows of each store, slowest first, and keep one quarter of each line
WITH Numbered AS
(
    SELECT StoreID,
           ROW_NUMBER() OVER (PARTITION BY StoreID ORDER BY DeliveryMinutes DESC, OrderID) AS rn,
           COUNT(*)     OVER (PARTITION BY StoreID)                                        AS cnt
    FROM dbo.DeliveriesSmall
),
Got AS (SELECT StoreID, 100.0 * COUNT(*) / MAX(cnt) AS Pct FROM Numbered WHERE rn * 4 <= cnt GROUP BY StoreID)
SELECT MIN(Pct) AS LowestPercent, MAX(Pct) AS HighestPercent
FROM Got;
GO

-- 9d. Three deliveries and one that has not arrived yet (NULL). The median of 10, 20, 30 is 20.
WITH v AS (SELECT m FROM (VALUES (NULL), (10), (20), (30)) AS t(m)),
Numbered AS (SELECT m, ROW_NUMBER() OVER (ORDER BY m) AS rn, COUNT(*) OVER () AS cnt FROM v),
NoNulls  AS (SELECT m, ROW_NUMBER() OVER (ORDER BY m) AS rn, COUNT(*) OVER () AS cnt FROM v WHERE m IS NOT NULL)
SELECT (SELECT AVG(1.0 * m) FROM Numbered WHERE rn IN ((cnt + 1) / 2, (cnt + 2) / 2)) AS RowNumber_WithNull,
       (SELECT AVG(1.0 * m) FROM NoNulls  WHERE rn IN ((cnt + 1) / 2, (cnt + 2) / 2)) AS RowNumber_Fixed,
       (SELECT DISTINCT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY m) OVER () FROM v) AS PercentileCont;
GO
