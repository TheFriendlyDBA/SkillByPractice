/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHY IS 2017 SLOWER? The same query two times: with batch mode, and without it.
It only counts the duplicates, it deletes nothing.
7c. Batch mode: SQL Server works on many rows at a time. Needs 2019 or later, Enterprise or Developer edition.
7d. DISALLOW_BATCH_MODE: one row at a time, like 2017 or Standard edition.
*****************************************************************************************/

USE SalesLab;
GO
EXEC dbo.ResetImport 5;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 7c. Batch mode
DECLARE @start datetime2 = SYSDATETIME();
WITH Numbered AS
(
    SELECT ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
)
SELECT COUNT(*) AS Duplicates
FROM Numbered
WHERE rn > 1;

SELECT CAST(DATEDIFF(MILLISECOND, @start, SYSDATETIME()) / 1000.0 AS decimal(9,1)) AS Seconds;
GO

-- 7d. The same query, one row at a time
DECLARE @start datetime2 = SYSDATETIME();
WITH Numbered AS
(
    SELECT ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
)
SELECT COUNT(*) AS Duplicates
FROM Numbered
WHERE rn > 1
OPTION (USE HINT('DISALLOW_BATCH_MODE'));

SELECT CAST(DATEDIFF(MILLISECOND, @start, SYSDATETIME()) / 1000.0 AS decimal(9,1)) AS Seconds;
GO
