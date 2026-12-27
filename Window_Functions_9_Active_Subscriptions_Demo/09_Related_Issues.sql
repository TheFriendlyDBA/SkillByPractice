/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

RELATED ISSUES: mistakes that come with this problem.
9a. "EndDate IS NULL" as the test for active: cancellations booked for the future are missed.
9b. "EndDate >= date" alone: every subscription without an end date is lost.
9c. "Active in the month": on the last day, or on any day? Two different numbers. Ask first.
9d. A small group has quiet months: plan 5 without a month list has missing rows.
9e. Events after the report ends: end dates in 2026 add months that have not happened yet.
*****************************************************************************************/

USE SalesLab;
GO

-- 9a and 9b. Active at the end of 2025, three ways
SELECT COUNT(CASE WHEN EndDate >= '2026-01-01' OR EndDate IS NULL THEN 1 END) AS Correct,
       COUNT(CASE WHEN EndDate IS NULL THEN 1 END)                            AS OnlyIsNull,
       COUNT(CASE WHEN EndDate >= '2026-01-01' THEN 1 END)                    AS ForgotTheNulls
FROM dbo.Subscriptions
WHERE StartDate < '2026-01-01';
GO

-- 9c. December 2025: active at the end of the month, or on any day of it
SELECT COUNT(CASE WHEN EndDate >= '2026-01-01' OR EndDate IS NULL THEN 1 END) AS ActiveAtTheEnd,
       COUNT(CASE WHEN EndDate >  '2025-12-01' OR EndDate IS NULL THEN 1 END) AS ActiveOnAnyDay
FROM dbo.Subscriptions
WHERE StartDate < '2026-01-01';
GO

-- 9d. Plan 5 has 40 subscriptions. How many of the 60 months have any change?
SELECT COUNT(DISTINCT DATEDIFF(MONTH, 0, d.EventDate)) AS MonthsWithAChange, 60 AS MonthsInTheReport
FROM dbo.Subscriptions AS s
CROSS APPLY (VALUES (s.StartDate), (s.EndDate)) AS d (EventDate)
WHERE s.PlanID = 5 AND d.EventDate < '2026-01-01';
GO

-- 9d. The fix: start from every plan and every month, then PARTITION BY the plan
WITH Changes AS
(
    SELECT PlanID, DATEADD(MONTH, DATEDIFF(MONTH, 0, StartDate), 0) AS MonthStart, COUNT(*) AS Change
    FROM dbo.Subscriptions
    GROUP BY PlanID, DATEDIFF(MONTH, 0, StartDate)
    UNION ALL
    SELECT PlanID, DATEADD(MONTH, DATEDIFF(MONTH, 0, EndDate), 0), -COUNT(*)
    FROM dbo.Subscriptions
    WHERE EndDate IS NOT NULL
    GROUP BY PlanID, DATEDIFF(MONTH, 0, EndDate)
)
SELECT p.PlanID, m.MonthStart,
       SUM(ISNULL(SUM(c.Change), 0)) OVER (PARTITION BY p.PlanID ORDER BY m.MonthStart
                                           ROWS UNBOUNDED PRECEDING) AS Active
FROM (VALUES (1), (2), (3), (4), (5)) AS p (PlanID)
CROSS JOIN dbo.ReportMonths AS m
LEFT JOIN Changes AS c ON c.PlanID = p.PlanID AND c.MonthStart = m.MonthStart
GROUP BY p.PlanID, m.MonthStart
ORDER BY p.PlanID DESC, m.MonthStart;
GO

-- 9e. Events without a month list: months that have not happened yet
SELECT DATEFROMPARTS(YEAR(EndDate), MONTH(EndDate), 1) AS MonthStart, COUNT(*) AS Leavers
FROM dbo.Subscriptions
WHERE EndDate >= '2026-01-01'
GROUP BY DATEFROMPARTS(YEAR(EndDate), MONTH(EndDate), 1)
ORDER BY MonthStart;
GO

-- PRACTICE: show the active subscriptions and the monthly income (MonthlyFee) for every month.
-- Hint: the same events, but add and subtract the fee as well as the 1.
