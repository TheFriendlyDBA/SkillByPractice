/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: ROW_NUMBER delete. Number the copies of each order, newest first, and delete
everything after number 1. One read of the table to find them.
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
