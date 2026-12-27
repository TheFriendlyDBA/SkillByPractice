/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHEN THE WINNER CHANGES: the import job ran two times, so every order is there twice.
20,000,000 rows, and 10,000,000 of them have to go.
7a. ROW_NUMBER delete: it has to delete and log 10 million rows. In our lab this took almost 6 minutes.
7b. Copy and swap: it copies the 10 million rows we keep.
EXEC dbo.ResetImport makes the same rows again before every run. It is not part of the timing.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
*****************************************************************************************/

USE SalesLab;
GO
EXEC dbo.ResetImport 100;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 7a. ROW_NUMBER delete
DECLARE @start datetime2 = SYSDATETIME(),
        @cpu   int = (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID);
BEGIN TRAN;

WITH Numbered AS
(
    SELECT ROW_NUMBER() OVER (PARTITION BY OrderID
                              ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
)
DELETE FROM Numbered
WHERE rn > 1;

EXEC dbo.ShowCost @start, @cpu;      -- time, CPU time, and log written by this one transaction
COMMIT;
GO
EXEC dbo.CheckImport;
GO

EXEC dbo.ResetImport 100;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

-- 7b. Copy and swap
DECLARE @start datetime2 = SYSDATETIME(),
        @cpu   int = (SELECT cpu_time FROM sys.dm_exec_requests WHERE session_id = @@SPID);
BEGIN TRAN;

SELECT ISNULL(ImportID, 0) AS ImportID,        -- ISNULL: no NULLs, so it can be the primary key
       OrderID, CustomerID, StoreID, OrderDate, Amount, ShipAddress, LoadedAt
INTO dbo.OrderImport_New
FROM
(
    SELECT *, ROW_NUMBER() OVER (PARTITION BY OrderID
                                 ORDER BY ImportID DESC) AS rn
    FROM dbo.OrderImport
) AS x
WHERE rn = 1;

ALTER TABLE dbo.OrderImport_New
ADD CONSTRAINT PK_OrderImport_New PRIMARY KEY CLUSTERED (ImportID);

EXEC sp_rename 'dbo.OrderImport',     'OrderImport_Old';
EXEC sp_rename 'dbo.OrderImport_New', 'OrderImport';

EXEC dbo.ShowCost @start, @cpu;      -- time, CPU time, and log written by this one transaction
COMMIT;
GO
EXEC dbo.CheckImport;
GO
