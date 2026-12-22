/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHO HOLDS WHICH LOCK: fn_GetLockInfo
Problem:  the shop slows down and you need to know which table is locked, by whom,
          and who waits for whom.
Symptoms: sp_lock shows rows of numbers (ObjId, IndId) and no blocker. A home-made
          lock query with OBJECT_NAME() hangs while a table is being created.
Solution: fn_GetLockInfo: table names (temp tables too), lock counts, and the session
          that blocks each waiting lock. It never hangs on a table being created.
Requires: FriendlyDBA Toolkit (Sessions) in master, ToolkitShop (01), Start-ShopLoad.ps1.
*****************************************************************************************/

-- SYMPTOMS: the old way.
EXEC sp_lock;
GO

-- TEST 1: only the waiting locks, and who blocks each one
SELECT * FROM master.dbo.fn_GetLockInfo(NULL, 'ToolkitShop') WHERE request_status = 'WAIT';
GO

-- TEST 1: how many locks each session holds
SELECT request_session_id, objectName, resource_type, request_mode, SUM(lock_count) AS locks
FROM master.dbo.fn_GetLockInfo(NULL, 'ToolkitShop')
GROUP BY request_session_id, objectName, resource_type, request_mode ORDER BY locks DESC;
GO

-- TEST 2 SYMPTOMS: a home-made lock query with OBJECT_NAME()
SELECT request_session_id, OBJECT_NAME(resource_associated_entity_id, resource_database_id) AS object_name,
       request_mode, request_status FROM sys.dm_tran_locks WHERE resource_type = 'OBJECT';
GO

-- TEST 2: the deploy session (put its session_id here)
SELECT * FROM master.dbo.fn_GetLockInfo(0, NULL) WHERE resource_type = 'OBJECT';
GO
