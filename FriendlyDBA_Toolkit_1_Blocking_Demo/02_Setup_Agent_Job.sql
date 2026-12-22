/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: a SQL Agent job, "Nightly stock import", that blocks like a real slow import:
it opens a transaction, updates 100 products, then waits 90 seconds (a stand-in for
reading a slow file) before it commits. Needs SQL Server Agent running.
*****************************************************************************************/
USE msdb;
GO
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'Nightly stock import')
    EXEC msdb.dbo.sp_delete_job @job_name = N'Nightly stock import';
EXEC msdb.dbo.sp_add_job @job_name = N'Nightly stock import', @description = N'Demo job: holds locks on Products 401-500 for 90 s.';
EXEC msdb.dbo.sp_add_jobstep @job_name = N'Nightly stock import', @step_id = 1, @step_name = N'Load stock file',
     @subsystem = N'TSQL', @database_name = N'ToolkitShop',
     @command = N'BEGIN TRAN;
UPDATE dbo.Products SET Stock = Stock + 500 WHERE ProductId BETWEEN 401 AND 500;
WAITFOR DELAY ''00:01:30'';   -- the slow part of the import
COMMIT;';
EXEC msdb.dbo.sp_add_jobserver @job_name = N'Nightly stock import';
GO
