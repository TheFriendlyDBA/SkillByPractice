/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1, window 2: a second session next to 02_TEST1_Session_vs_Global.sql (window 1).
Lab server: VM05\SQL2019. Run PART B after window 1's PART A, and PART D after window 1's PART C.
*****************************************************************************************/

/* ===== PART B (window 2) ===== */
USE TraceFlagDemo;
GO
-- 4. Window 1 still has its session flag, but window 2 does not see it
DBCC TRACESTATUS (3226, -1);
GO
EXEC dbo.BackupAndCount 'window 2: no flag here';
GO

/* ===== PART D (window 2) ===== */
-- 6. Window 2 did nothing, but the global flag reaches it
DBCC TRACESTATUS (3226, -1);
GO
EXEC dbo.BackupAndCount 'window 2: global 3226';
GO

