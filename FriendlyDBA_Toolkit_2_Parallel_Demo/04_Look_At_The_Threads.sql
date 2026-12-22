/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

ONE QUERY, MANY THREADS: parallel queries with sp_Sessions @showThreadLevelDetail
Problem:  a big parallel report that normally takes a minute and a half does not finish.
Symptoms: sp_who2 lists the same SPID on several rows (one per thread) and the waits say
          CXPACKET / CXCONSUMER, so parallelism gets the blame (and MAXDOP 1 the "fix").
Solution: sp_Sessions shows one row per session with task counts (total, running,
          runnable, suspended) and the degree of parallelism; @showThreadLevelDetail = 1
          shows one row per thread: its scheduler, state, wait, and who blocks it.
          Here one thread waits on a lock held by a forgotten transaction: end that.
Requires: FriendlyDBA Toolkit (Sessions) in master, ToolkitShop (01), Start-ShopLoad.ps1
          running, and 02 running in another window (for TEST 2: run 03 first, then 02).
*****************************************************************************************/

-- SYMPTOMS: the old way. The report's SPID shows up on several rows.
EXEC sp_who2;
GO

-- TEST 1: a normal parallel run. One row per session, with task counts and DOP
EXEC master.dbo.sp_Sessions;
GO

-- TEST 1: one row per thread (put the report's session_id here)
EXEC master.dbo.sp_Sessions @spid = 0, @showThreadLevelDetail = 1;
GO

-- TEST 2: run 03 (forgotten transaction), then 02 again. The report does not finish.
EXEC master.dbo.sp_Sessions;
GO

-- TEST 2: which thread is waiting, and on whom?
EXEC master.dbo.sp_Sessions @spid = 0, @showThreadLevelDetail = 1;
GO

-- FIX: ROLLBACK (or COMMIT) in the 03 window. The blocked thread moves on.
EXEC master.dbo.sp_Sessions @spid = 0, @showThreadLevelDetail = 1;
GO
