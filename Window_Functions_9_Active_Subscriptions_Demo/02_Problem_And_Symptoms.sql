/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM:  "How many subscriptions were active at the end of every month?"
SYMPTOMS: a month without new sign-ups disappears, its cancellations are never subtracted,
          and every month after it is too high. No error.
2a. Ten rows to see the idea: nobody joins in March, two people leave.
2b. New per month minus left per month, as a running total. March is missing.
2c. The same query on 5 million subscriptions, next to the correct count.
*****************************************************************************************/

USE SalesLab;
GO

-- 2a. Ten subscriptions. EndDate is the first day that is not active any more
DROP TABLE IF EXISTS #Sample;
CREATE TABLE #Sample (SubscriptionID int PRIMARY KEY, StartDate date, EndDate date);
INSERT #Sample VALUES
(1, '2025-01-05', NULL), (2, '2025-01-12', '2025-03-10'), (3, '2025-01-20', '2025-02-15'),
(4, '2025-02-03', NULL), (5, '2025-02-10', '2025-03-22'), (6, '2025-02-18', NULL),
(7, '2025-04-02', NULL), (8, '2025-04-09', '2025-05-14'), (9, '2025-04-25', NULL),
(10, '2025-05-06', NULL);
SELECT * FROM #Sample;
GO

-- 2b. No March, and April and May are too high
WITH Joined AS
(
    SELECT DATEFROMPARTS(YEAR(StartDate), MONTH(StartDate), 1) AS MonthStart, COUNT(*) AS Joined
    FROM #Sample
    GROUP BY DATEFROMPARTS(YEAR(StartDate), MONTH(StartDate), 1)
),
Leavers AS
(
    SELECT DATEFROMPARTS(YEAR(EndDate), MONTH(EndDate), 1) AS MonthStart, COUNT(*) AS Leavers
    FROM #Sample
    WHERE EndDate IS NOT NULL
    GROUP BY DATEFROMPARTS(YEAR(EndDate), MONTH(EndDate), 1)
)
SELECT j.MonthStart, j.Joined, ISNULL(l.Leavers, 0) AS Leavers,
       SUM(j.Joined - ISNULL(l.Leavers, 0)) OVER (ORDER BY j.MonthStart ROWS UNBOUNDED PRECEDING) AS Active
FROM Joined AS j
LEFT JOIN Leavers AS l ON l.MonthStart = j.MonthStart
ORDER BY j.MonthStart;
GO

-- 2b check. Count May by hand: who started before June 1 and had not left by then?
SELECT COUNT(*) AS ActiveEndOfMay
FROM #Sample
WHERE StartDate < '2025-06-01' AND (EndDate >= '2025-06-01' OR EndDate IS NULL);
GO
DROP TABLE #Sample;
GO

-- 2c. The same query on the real table
DROP TABLE IF EXISTS #Report;
GO
WITH Joined AS
(
    SELECT DATEFROMPARTS(YEAR(StartDate), MONTH(StartDate), 1) AS MonthStart, COUNT(*) AS Joined
    FROM dbo.Subscriptions
    GROUP BY DATEFROMPARTS(YEAR(StartDate), MONTH(StartDate), 1)
),
Leavers AS
(
    SELECT DATEFROMPARTS(YEAR(EndDate), MONTH(EndDate), 1) AS MonthStart, COUNT(*) AS Leavers
    FROM dbo.Subscriptions
    WHERE EndDate IS NOT NULL
    GROUP BY DATEFROMPARTS(YEAR(EndDate), MONTH(EndDate), 1)
)
SELECT j.MonthStart, j.Joined, ISNULL(l.Leavers, 0) AS Leavers,
       SUM(j.Joined - ISNULL(l.Leavers, 0)) OVER (ORDER BY j.MonthStart ROWS UNBOUNDED PRECEDING) AS Active
INTO #Report
FROM Joined AS j
LEFT JOIN Leavers AS l ON l.MonthStart = j.MonthStart;
GO

SELECT r.MonthStart, r.Active AS ReportSays, c.Correct, r.Active - c.Correct AS TooHigh
FROM #Report AS r
JOIN dbo.ReportMonths AS m ON m.MonthStart = r.MonthStart
CROSS APPLY (SELECT COUNT(*) AS Correct FROM dbo.Subscriptions AS s
             WHERE s.StartDate < m.NextMonth AND (s.EndDate >= m.NextMonth OR s.EndDate IS NULL)) AS c
WHERE r.MonthStart IN ('2023-01-01', '2023-02-01', '2023-03-01', '2023-04-01', '2025-12-01')
ORDER BY r.MonthStart;
GO
