/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHO IS FILLING TEMPDB: fn_GetTempdbUsage and sp_Tempdb
Problem:  tempdb keeps growing and you need to know who is using it, and for what.
Symptoms: sys.dm_db_file_space_usage gives totals only. sys.dm_db_session_space_usage
          counts a task's pages only when the task ends, so a running query shows 0.
Solution: fn_GetTempdbUsage: one row per session, finished plus running tasks.
          sp_Tempdb: the full picture, including the version store and who holds it.
Requires: FriendlyDBA Toolkit (Sessions + Tempdb) in master, ToolkitShop (01).
*****************************************************************************************/
-- SYMPTOMS: totals only, and the session view
SELECT SUM(user_object_reserved_page_count) / 128 AS user_mb,
       SUM(internal_object_reserved_page_count) / 128 AS internal_mb,
       SUM(version_store_reserved_page_count) / 128 AS version_store_mb
FROM tempdb.sys.dm_db_file_space_usage;
GO
SELECT session_id, user_objects_alloc_page_count / 128 AS user_mb,
       internal_objects_alloc_page_count / 128 AS internal_mb
FROM sys.dm_db_session_space_usage
WHERE user_objects_alloc_page_count + internal_objects_alloc_page_count > 0
ORDER BY user_objects_alloc_page_count + internal_objects_alloc_page_count DESC;
GO

-- TEST 1: who is using tempdb
SELECT * FROM master.dbo.fn_GetTempdbUsage(NULL) ORDER BY tempdb_mb DESC;
GO

-- TEST 2: the full picture
EXEC master.dbo.sp_Tempdb @top = 5;
GO
