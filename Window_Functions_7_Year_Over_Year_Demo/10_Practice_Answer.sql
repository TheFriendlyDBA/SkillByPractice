/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PRACTICE: compare each week with the same week last year. How many rows back is that?
ANSWER:   with a full calendar of weeks, 52 rows back. That is 364 days, the same weekday.
          But a year is 365 or 366 days, so some years have 53 weeks. 2020 is one of them.
          After such a year, the week NUMBERS no longer match. Decide first: same number, or 52 weeks back?
*****************************************************************************************/

USE SalesLab;
GO

SET DATEFIRST 1;
WITH Weeks AS         -- every Monday from the last week of 2019
(
    SELECT DATEADD(WEEK, n, CAST('2019-12-30' AS date)) AS WeekStart
    FROM (SELECT TOP (106) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS int) - 1 AS n
          FROM sys.all_columns) AS x
),
Compared AS
(
    SELECT WeekStart, DATEPART(ISO_WEEK, WeekStart) AS WeekNumber,
           LAG(WeekStart, 52) OVER (ORDER BY WeekStart) AS Back52
    FROM Weeks
)
SELECT WeekStart, WeekNumber, Back52, DATEPART(ISO_WEEK, Back52) AS WeekNumberBack52
FROM Compared
WHERE WeekStart BETWEEN '2020-12-14' AND '2021-01-18'
ORDER BY WeekStart;
GO
