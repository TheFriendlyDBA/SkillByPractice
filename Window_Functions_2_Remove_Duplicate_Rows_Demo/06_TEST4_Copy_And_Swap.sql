/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: copy and swap. Copy only the rows we keep into a new table, build the primary key,
then swap the names. Very little log (not in FULL recovery), but it copies every good row.
The new table does not get the other indexes, permissions or defaults: see file 09.
In production nobody may write to the table while this runs.
EXEC dbo.ResetImport makes the same rows again before every run. It is not part of the timing.
Run each test twice. First with the actual plan OFF: that is the honest time.
Then with "Include Actual Execution Plan" (Ctrl+M) ON, only to read the plan.
*****************************************************************************************/

USE SalesLab;
GO
EXEC dbo.ResetImport 5;
SELECT SUM(CAST(Amount AS float)) AS WarmTheCache FROM dbo.OrderImport;
GO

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
