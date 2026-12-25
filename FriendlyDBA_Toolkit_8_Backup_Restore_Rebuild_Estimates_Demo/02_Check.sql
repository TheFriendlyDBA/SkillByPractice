/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CHECK: keep this open in a second query window. Run it while a TEST is running.
Needs sp_Estimates and fn_GetSessionsActivity from the free FriendlyDBA Toolkit.
*****************************************************************************************/
USE master;
GO
-- how SQL Server itself reports progress
SELECT session_id, command, percent_complete, estimated_completion_time
FROM sys.dm_exec_requests
WHERE command LIKE 'BACKUP%' OR command LIKE 'RESTORE%' OR command LIKE 'ALTER INDEX%';
GO
-- how far is it, and when will it finish?
EXEC sp_Estimates;
GO
