/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: GROUP BY delete. Keep the highest ImportID of each order, delete the older copies.
1a. The usual way: NOT IN (SELECT MAX ...). MAX could return NULL, so SQL Server adds a NULL check for every row.
1b. The same idea with a join. No NULL check.
EXEC dbo.ResetImport makes the same rows again before every run. It is not part of the timing.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
*****************************************************************************************/

USE SalesLab;
GO
EXEC dbo.ResetImport 5;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 1a. NOT IN
DECLARE @start datetime2 = SYSDATETIME(),
        @cpu   int = (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID);
BEGIN TRAN;

DELETE FROM dbo.OrderImport
WHERE ImportID NOT IN
(
    SELECT MAX(ImportID)                       -- the newest copy
    FROM dbo.OrderImport
    GROUP BY OrderID
);

EXEC dbo.ShowCost @start, @cpu;      -- time, CPU time, and log written by this one transaction
COMMIT;
GO
EXEC dbo.CheckImport;
GO

EXEC dbo.ResetImport 5;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 1b. JOIN
DECLARE @start datetime2 = SYSDATETIME(),
        @cpu   int = (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID);
BEGIN TRAN;

DELETE o
FROM dbo.OrderImport AS o
JOIN
(
    SELECT OrderID, MAX(ImportID) AS KeepID    -- the newest copy
    FROM dbo.OrderImport
    GROUP BY OrderID
) AS k ON k.OrderID = o.OrderID
WHERE o.ImportID < k.KeepID;                   -- every older copy

EXEC dbo.ShowCost @start, @cpu;      -- time, CPU time, and log written by this one transaction
COMMIT;
GO
EXEC dbo.CheckImport;
GO
