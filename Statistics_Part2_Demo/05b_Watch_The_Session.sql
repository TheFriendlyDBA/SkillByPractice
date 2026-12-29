/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

What is the session doing right now? Run it while TEST 4 is waiting. It only reads.
*****************************************************************************************/
USE SupportDemo;
GO
SELECT r.session_id, r.command, r.wait_type, r.wait_time, r.blocking_session_id, t.text
FROM sys.dm_exec_requests AS r
CROSS APPLY sys.dm_exec_sql_text(r.sql_handle) AS t
WHERE r.database_id = DB_ID('SupportDemo') AND r.session_id <> @@SPID;
GO
-- After the query: how long did the session wait for its statistics? (SQL Server 2019 and higher)
SELECT session_id, wait_type, waiting_tasks_count, wait_time_ms
FROM sys.dm_exec_session_wait_stats
WHERE wait_type = 'WAIT_ON_SYNC_STATISTICS_REFRESH';
GO
