/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: adds dbo.Subscriptions (5,000,000 rows) and dbo.ReportMonths (60 rows) to SalesLab.
Creates the SalesLab database if you do not have it. Other tables in it are not changed.
Safe to re-run: Subscriptions is kept if it is already there.

Data (the same rows on every server and every version, nothing is random):
  2021 to 2025, a growing company, so later months have more new subscriptions.
  March 2023: sign-ups were closed for the whole month. Cancellations went on as usual.
  StartDate  first active day.
  EndDate    first day that is NOT active any more. NULL = no end date.
  Some end dates are in 2026: cancellations already booked for the future.
  Plan 5 is an old plan with only 40 subscriptions, so it has quiet months.
"Active in a month" means: active at the end of the last day of that month.
*****************************************************************************************/

IF DB_ID('SalesLab') IS NULL
BEGIN
    CREATE DATABASE SalesLab;
    ALTER DATABASE SalesLab SET RECOVERY SIMPLE;
END
GO
USE SalesLab;
GO

IF OBJECT_ID('dbo.Subscriptions') IS NULL
BEGIN
    CREATE TABLE dbo.Subscriptions
    (
        SubscriptionID int          NOT NULL CONSTRAINT PK_Subscriptions PRIMARY KEY CLUSTERED,
        CustomerID     int          NOT NULL,
        PlanID         tinyint      NOT NULL,
        StartDate      date         NOT NULL,
        EndDate        date         NULL,
        MonthlyFee     decimal(9,2) NOT NULL,
        Notes          varchar(100) NOT NULL      -- makes each row wide, like a real table
    );

    WITH n AS
    (
        SELECT TOP (5000000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
        FROM sys.all_columns a CROSS JOIN sys.all_columns b CROSS JOIN sys.all_columns c
    ),
    s AS       -- the square root makes the company grow: more new subscriptions every month
    (
        SELECT i, DATEADD(DAY, CAST(SQRT(i / 5000001.0E0) * 1826 AS int), CAST('2021-01-01' AS date)) AS d
        FROM n
    ),
    f AS       -- no sign-ups in March 2023: those people started in April
    (
        SELECT i, CASE WHEN d >= '2023-03-01' AND d < '2023-04-01' THEN DATEADD(MONTH, 1, d) ELSE d END AS StartDate
        FROM s
    ),
    e AS       -- a fixed formula that looks random decides how many days each one stays
    (
        SELECT i, StartDate, ((i * 1220703125) % 2147483647) / 2147483647.0E0 AS u
        FROM f
    ),
    x AS
    (
        SELECT i, StartDate, DATEADD(DAY, 10 + CAST(u * u * 2500 AS int), StartDate) AS EndDate
        FROM e
    )
    INSERT dbo.Subscriptions WITH (TABLOCK) (SubscriptionID, CustomerID, PlanID, StartDate, EndDate, MonthlyFee, Notes)
    SELECT i,
           CAST((i * 630360016) % 2147483647 % 1000000 AS int) + 1,
           CASE WHEN i % 125000 = 0 THEN 5 ELSE i % 4 + 1 END,
           StartDate,
           CASE WHEN EndDate < '2026-04-01' THEN EndDate END,       -- later than that: no end date
           CASE i % 4 WHEN 0 THEN 9.99 WHEN 1 THEN 14.99 WHEN 2 THEN 24.99 ELSE 49.99 END,
           CONCAT('Signed up on the website, campaign ', i % 900 + 1, ', region ', i % 40 + 1, ', paid by card')
    FROM x
    OPTION (RECOMPILE);

    UPDATE STATISTICS dbo.Subscriptions WITH FULLSCAN;
END
GO

DROP TABLE IF EXISTS dbo.ReportMonths;
CREATE TABLE dbo.ReportMonths
(
    MonthStart date NOT NULL CONSTRAINT PK_ReportMonths PRIMARY KEY CLUSTERED,
    NextMonth  date NOT NULL                       -- first day of the month after
);
INSERT dbo.ReportMonths (MonthStart, NextMonth)
SELECT DATEADD(MONTH, n, '2021-01-01'), DATEADD(MONTH, n + 1, '2021-01-01')
FROM (SELECT TOP (60) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n FROM sys.all_columns) AS x;
GO

-- What we built
SELECT COUNT(*) AS Subscriptions, COUNT(EndDate) AS WithEndDate,
       SUM(CASE WHEN EndDate >= '2026-01-01' THEN 1 ELSE 0 END) AS EndsInTheFuture,
       MIN(StartDate) AS FirstStart, MAX(StartDate) AS LastStart, MAX(EndDate) AS LastEnd
FROM dbo.Subscriptions;

SELECT SUM(CASE WHEN StartDate >= '2023-03-01' AND StartDate < '2023-04-01' THEN 1 ELSE 0 END) AS JoinedMarch2023,
       SUM(CASE WHEN EndDate   >= '2023-03-01' AND EndDate   < '2023-04-01' THEN 1 ELSE 0 END) AS LeftMarch2023
FROM dbo.Subscriptions;
GO
