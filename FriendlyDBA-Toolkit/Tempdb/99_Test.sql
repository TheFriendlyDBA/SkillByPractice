/*
       Author: The Friendly DBA
       Purpose: LEARNING ONLY. Run on a test or lab server, never in production.
                Uses tempdb in four different ways so you can see who uses how much
                with sp_Tempdb and fn_GetTempdbUsage. Needs 5 query windows in SSMS.

       Order:
       1. SETUP     (any window)
       2. WINDOWS 1-4 each use tempdb in a different way, then sit idle
       3. WINDOW 5  run the checks
       4. CLEANUP   close windows 1-4 (or ROLLBACK / CLOSE where shown), then run cleanup
*/

------------------------------------------------------------------------------------------
-- SETUP
------------------------------------------------------------------------------------------
USE master;
GO
CREATE DATABASE FDBA_TempdbTest;
GO
ALTER DATABASE FDBA_TempdbTest SET ALLOW_SNAPSHOT_ISOLATION ON;
GO
USE FDBA_TempdbTest;
GO
CREATE TABLE dbo.Big (id INT IDENTITY PRIMARY KEY, pad CHAR(2000) NOT NULL DEFAULT 'a');
INSERT dbo.Big (pad) SELECT TOP (5000) 'a' FROM sys.all_objects a CROSS JOIN sys.all_objects b;
GO

------------------------------------------------------------------------------------------
-- WINDOW 1: user objects - a 20 MB #temp table
------------------------------------------------------------------------------------------
USE FDBA_TempdbTest;
CREATE TABLE #u (pad CHAR(8000) NOT NULL);
INSERT #u SELECT TOP (2560) 'u' FROM sys.all_objects a CROSS JOIN sys.all_objects b;

------------------------------------------------------------------------------------------
-- WINDOW 2: internal objects - a static cursor keeps a worktable in tempdb
------------------------------------------------------------------------------------------
USE FDBA_TempdbTest;
DECLARE cur CURSOR GLOBAL STATIC FOR SELECT id, pad FROM dbo.Big;
OPEN cur;
-- later: CLOSE cur; DEALLOCATE cur;

------------------------------------------------------------------------------------------
-- WINDOW 3: tempdb log - an open transaction that changed a temp table
------------------------------------------------------------------------------------------
USE FDBA_TempdbTest;
BEGIN TRAN;
CREATE TABLE #l (pad CHAR(8000) NOT NULL);
INSERT #l SELECT TOP (1000) 'l' FROM sys.all_objects a CROSS JOIN sys.all_objects b;
DELETE #l;
-- later: ROLLBACK;

------------------------------------------------------------------------------------------
-- WINDOW 4: version store - a snapshot transaction stays open while rows change
------------------------------------------------------------------------------------------
USE FDBA_TempdbTest;
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;
BEGIN TRAN;
SELECT COUNT(*) FROM dbo.Big;
-- now run this in window 5:  UPDATE FDBA_TempdbTest.dbo.Big SET pad = 'b';
-- later: COMMIT;

------------------------------------------------------------------------------------------
-- WINDOW 5: checks
------------------------------------------------------------------------------------------
UPDATE FDBA_TempdbTest.dbo.Big SET pad = 'b';   -- makes row versions (window 4 keeps them)

-- TEST 1: the full report. Expect window 1 as top consumer (~20 MB user objects),
--         window 2 with ~10 MB internal objects, window 3 with tempdb log used,
--         FDBA_TempdbTest in Version store and window 4 in Snapshot holders.
EXEC master.dbo.sp_Tempdb;

-- TEST 2: who uses tempdb, your own way
SELECT session_id, login_name, tempdb_mb, user_objects_mb, internal_objects_mb,
       tempdb_log_used_mb, snapshot_transaction_seconds, query_text
FROM master.dbo.fn_GetTempdbUsage(NULL)
ORDER BY tempdb_mb DESC;

------------------------------------------------------------------------------------------
-- CLEANUP (after closing windows 1-4)
------------------------------------------------------------------------------------------
USE master;
GO
ALTER DATABASE FDBA_TempdbTest SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE FDBA_TempdbTest;
GO
