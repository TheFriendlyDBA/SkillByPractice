/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: functions on a date column.
Problem:  the report wants December 2025. There is an index on OrderDate, but the WHERE
          clause wraps OrderDate in YEAR() and MONTH().
Symptoms: Index Scan of the whole index, thousands of logical reads for one month.
Solution: compare the bare column with a date range. Same rows, Index Seek.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE SargDemo;
GO
SET STATISTICS IO ON;
GO

-- 1a. Function on the column: SQL Server must calculate YEAR() and MONTH() for every row
SELECT COUNT(*) AS Orders, SUM(Amount) AS Total
FROM dbo.Orders
WHERE YEAR(OrderDate) = 2025 AND MONTH(OrderDate) = 12;
GO

-- 1b. The same filter as a range on the bare column
SELECT COUNT(*) AS Orders, SUM(Amount) AS Total
FROM dbo.Orders
WHERE OrderDate >= '2025-12-01' AND OrderDate < '2026-01-01';
GO

-- 1c. One day, by converting the date to text: scan again
SELECT COUNT(*) AS Orders, SUM(Amount) AS Total
FROM dbo.Orders
WHERE CONVERT(char(8), OrderDate, 112) = '20251203';
GO

-- 1d. Surprise: CAST to date is the one function SQL Server can still seek with
SELECT COUNT(*) AS Orders, SUM(Amount) AS Total
FROM dbo.Orders
WHERE CAST(OrderDate AS date) = '2025-12-03';
GO
