/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: THE TRADE-OFF OF MEMORY-OPTIMIZED TEMPDB METADATA
The system tables now live in memory (In-Memory OLTP, "XTP"). That memory is not free, and
dropped temp tables are cleaned up in the background. Under heavy create/drop churn a stuck
call can hold that cleanup back, and tempdb keeps growing.
Watch: XTP memory, tempdb size and user objects, and any report call that runs long.
Fixes if it happens: sys.sp_xtp_force_gc, or cap XTP memory with a Resource Governor pool.
*****************************************************************************************/
-- 1. memory used by the in-memory system tables
SELECT type, CAST(SUM(pages_kb) / 1024.0 AS decimal(9,1)) AS memory_mb
FROM sys.dm_os_memory_clerks WHERE type = 'MEMORYCLERK_XTP' GROUP BY type;
GO

-- 2. tempdb size, and how much of it is temp tables
SELECT (SELECT SUM(size) / 128 FROM tempdb.sys.database_files WHERE type = 0) AS tempdb_data_mb,
       CAST(SUM(user_object_reserved_page_count) / 128.0 AS decimal(9,1)) AS user_objects_mb
FROM tempdb.sys.dm_db_file_space_usage;
GO

-- 3. report calls that run longer than 5 seconds
SELECT session_id, command, total_elapsed_time / 1000 AS seconds, wait_type, last_wait_type
FROM sys.dm_exec_requests WHERE total_elapsed_time > 5000 AND command <> 'AWAITING COMMAND'
AND session_id IN (SELECT session_id FROM sys.dm_exec_sessions WHERE program_name = 'ShopReports');
GO
