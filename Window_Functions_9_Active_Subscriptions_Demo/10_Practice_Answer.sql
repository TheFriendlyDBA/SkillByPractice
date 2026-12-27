/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE ANSWER: active subscriptions and monthly income at the end of every month.
The same events as before. A start adds 1 and adds the fee, an end takes away 1 and the fee.
*****************************************************************************************/

USE SalesLab;
GO

WITH Changes AS
(
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, StartDate), 0) AS MonthStart, COUNT(*) AS Change, SUM(MonthlyFee) AS Fee
    FROM dbo.Subscriptions
    GROUP BY DATEDIFF(MONTH, 0, StartDate)
    UNION ALL
    SELECT DATEADD(MONTH, DATEDIFF(MONTH, 0, EndDate), 0), -COUNT(*), -SUM(MonthlyFee)
    FROM dbo.Subscriptions
    WHERE EndDate IS NOT NULL
    GROUP BY DATEDIFF(MONTH, 0, EndDate)
)
SELECT m.MonthStart,
       SUM(ISNULL(SUM(c.Change), 0)) OVER (ORDER BY m.MonthStart ROWS UNBOUNDED PRECEDING) AS Active,
       SUM(ISNULL(SUM(c.Fee), 0))    OVER (ORDER BY m.MonthStart ROWS UNBOUNDED PRECEDING) AS MonthlyIncome
FROM dbo.ReportMonths AS m
LEFT JOIN Changes     AS c ON c.MonthStart = m.MonthStart
GROUP BY m.MonthStart
ORDER BY m.MonthStart DESC;
GO
