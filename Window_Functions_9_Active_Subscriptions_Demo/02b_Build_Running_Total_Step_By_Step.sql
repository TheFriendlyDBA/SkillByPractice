/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BUILD THE REPORT PART BY PART, on the same 10 subscriptions as file 02.
Already know running totals? Skip to file 03.
Step 1. Look at the rows.
Step 2. Turn every subscription into events: +1 when it starts, -1 when it ends.
Step 3. Start from a list of months, so no month can disappear.
Step 4. SUM OVER: add up all changes from the first month to this one.
*****************************************************************************************/

USE SalesLab;
GO

DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (SubscriptionID int PRIMARY KEY, StartDate date, EndDate date);
INSERT #Sample VALUES
(1, '2025-01-05', NULL), (2, '2025-01-12', '2025-03-10'), (3, '2025-01-20', '2025-02-15'),
(4, '2025-02-03', NULL), (5, '2025-02-10', '2025-03-22'), (6, '2025-02-18', NULL),
(7, '2025-04-02', NULL), (8, '2025-04-09', '2025-05-14'), (9, '2025-04-25', NULL),
(10, '2025-05-06', NULL);
GO

-- Step 1. Ten subscriptions
SELECT *
FROM #Sample;
GO

-- Step 2. Events: +1 for a start, -1 for an end. No end date, no second event.
SELECT StartDate AS EventDate, +1 AS Change, SubscriptionID FROM #Sample
UNION ALL
SELECT EndDate, -1, SubscriptionID FROM #Sample WHERE EndDate IS NOT NULL
ORDER BY EventDate;
GO

-- Step 3. A list of months on the left. LEFT JOIN keeps March.
SELECT m.MonthStart, ISNULL(SUM(e.Change), 0) AS Change
FROM (VALUES (CAST('2025-01-01' AS date)), ('2025-02-01'), ('2025-03-01'), ('2025-04-01'), ('2025-05-01')) AS m (MonthStart)
LEFT JOIN (SELECT StartDate AS EventDate, +1 AS Change FROM #Sample
           UNION ALL
           SELECT EndDate, -1 FROM #Sample WHERE EndDate IS NOT NULL) AS e
  ON e.EventDate >= m.MonthStart AND e.EventDate < DATEADD(MONTH, 1, m.MonthStart)
GROUP BY m.MonthStart
ORDER BY m.MonthStart;
GO

-- Step 4. SUM OVER adds up the changes, month after month
SELECT m.MonthStart, ISNULL(SUM(e.Change), 0) AS Change,
       SUM(ISNULL(SUM(e.Change), 0)) OVER (ORDER BY m.MonthStart ROWS UNBOUNDED PRECEDING) AS Active
FROM (VALUES (CAST('2025-01-01' AS date)), ('2025-02-01'), ('2025-03-01'), ('2025-04-01'), ('2025-05-01')) AS m (MonthStart)
LEFT JOIN (SELECT StartDate AS EventDate, +1 AS Change FROM #Sample
           UNION ALL
           SELECT EndDate, -1 FROM #Sample WHERE EndDate IS NOT NULL) AS e
  ON e.EventDate >= m.MonthStart AND e.EventDate < DATEADD(MONTH, 1, m.MonthStart)
GROUP BY m.MonthStart
ORDER BY m.MonthStart;
GO
DROP TABLE #Sample;
GO
