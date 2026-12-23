/*
       Author: The Friendly DBA
       Purpose: LEARNING ONLY. Run on a test or lab server, never in production.
                Builds a 3-session blocking chain so you can see sp_Sessions and
                fn_GetLockInfo at work. Needs 4 query windows in SSMS.

       Order:
       1. SETUP     (any window)
       2. WINDOW 1  starts a transaction and keeps it open    -> lead blocker
       3. WINDOW 2  waits for window 1                         -> blocked, and blocks window 3
       4. WINDOW 3  waits for window 2                         -> blocked
       5. WINDOW 4  run the checks
       6. CLEANUP   ROLLBACK in window 1 (2 and 3 then finish), ROLLBACK in window 2,
                    then run the cleanup block.
*/

------------------------------------------------------------------------------------------
-- SETUP
------------------------------------------------------------------------------------------
USE master;
GO
CREATE DATABASE FDBA_ToolkitTest;
GO
USE FDBA_ToolkitTest;
GO
CREATE TABLE dbo.Orders (OrderId INT PRIMARY KEY, Qty INT NOT NULL);
INSERT INTO dbo.Orders (OrderId, Qty)
SELECT TOP (1000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), 1
FROM sys.all_objects;
GO

------------------------------------------------------------------------------------------
-- WINDOW 1 (lead blocker: an open transaction, then the window sits idle)
------------------------------------------------------------------------------------------
USE FDBA_ToolkitTest;
BEGIN TRAN;
UPDATE dbo.Orders SET Qty = Qty + 1 WHERE OrderId = 1;
-- leave it open

------------------------------------------------------------------------------------------
-- WINDOW 2 (locks row 2, then waits for row 1)
------------------------------------------------------------------------------------------
USE FDBA_ToolkitTest;
BEGIN TRAN;
UPDATE dbo.Orders SET Qty = Qty + 1 WHERE OrderId = 2;
UPDATE dbo.Orders SET Qty = Qty + 1 WHERE OrderId = 1;   -- waits here

------------------------------------------------------------------------------------------
-- WINDOW 3 (waits for row 2)
------------------------------------------------------------------------------------------
USE FDBA_ToolkitTest;
UPDATE dbo.Orders SET Qty = Qty + 1 WHERE OrderId = 2;   -- waits here

------------------------------------------------------------------------------------------
-- WINDOW 4 (checks)
------------------------------------------------------------------------------------------
-- TEST 1: blocking tree. Expect window 1 as 'lead blocker' (level 0, sessions_blocked 2),
--         window 2 at level 1 and window 3 at level 2.
EXEC master.dbo.sp_Sessions;

-- TEST 2: one row per thread
EXEC master.dbo.sp_Sessions @showThreadLevelDetail = 1;

-- TEST 3: locks in the test database. Expect WAIT rows with blocking_session_id filled.
SELECT * FROM master.dbo.fn_GetLockInfo(NULL, 'FDBA_ToolkitTest');
SELECT * FROM master.dbo.fn_GetLockInfo(NULL, 'FDBA_ToolkitTest') WHERE request_status = 'WAIT';

-- TEST 4: copy the Query_plan text of window 2 or 3 from TEST 1 and run it: you get the plan.

-- TEST 5: Resource Governor. Expect one extra result set at the end: workload_group,
--         resource_pool and rg_check. With Resource Governor off, every user session is in
--         'default' and rg_check says 'Idle' or 'No RG limit hit right now'.
EXEC master.dbo.sp_Sessions @showResourceGovernor = 1;

------------------------------------------------------------------------------------------
-- CLEANUP (after ROLLBACK in windows 1 and 2)
------------------------------------------------------------------------------------------
USE master;
GO
ALTER DATABASE FDBA_ToolkitTest SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE FDBA_ToolkitTest;
GO
