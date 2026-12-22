/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHO IS BLOCKING WHOM? sp_Sessions under a busy shop workload
Problem:  the shop app slows down, then stops; orders and product pages hang.
Symptoms: dozens of sessions wait on locks (LCK_M_S, LCK_M_X); sp_who2 shows a wall of rows.
Solution: sp_Sessions shows the blocking tree: the lead blocker first, how many sessions it
          blocks, the chain to every waiter, and Agent job names instead of hex job IDs.
          Then end the blocker the right way: COMMIT / ROLLBACK by its owner, KILL as a last resort.
Requires: FriendlyDBA Toolkit (Sessions) in master, ToolkitShop (01), the job (02),
          Start-ShopLoad.ps1 running, and 03 running in another window.
*****************************************************************************************/

-- SYMPTOMS: the old way. One row per session; follow BlkBy by hand.
EXEC sp_who2;
GO

-- TEST 1: the blocking tree
EXEC master.dbo.sp_Sessions;
GO

-- TEST 2: one session, every detail (put the lead blocker's session_id here)
EXEC master.dbo.sp_Sessions @spid = 0;
GO

-- FIX 1: the owner runs ROLLBACK (or COMMIT) in the 03 window. Last resort: KILL <session_id>;
-- KILL rolls back the open transaction; a big one can take as long to undo as it ran.
EXEC master.dbo.sp_Sessions;   -- one result set: no blocking tree
GO

-- TEST 3: the nightly import job blocks the shop
EXEC msdb.dbo.sp_start_job @job_name = N'Nightly stock import';
WAITFOR DELAY '00:00:15';
EXEC master.dbo.sp_Sessions;
GO

-- FIX 2: stop the job (its open transaction rolls back), then check again
EXEC msdb.dbo.sp_stop_job @job_name = N'Nightly stock import';
WAITFOR DELAY '00:00:05';
EXEC master.dbo.sp_Sessions;
GO
