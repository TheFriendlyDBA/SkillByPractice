/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: session vs global trace flags (DBCC TRACEON / TRACEOFF / TRACESTATUS).
Lab server: VM05\SQL2019. Needs 01_Setup_Database.sql.
Flag used: 3226 = do not write "Database backed up" lines to the error log.
dbo.BackupAndCount takes a small COPY_ONLY backup (one file in the default backup folder,
overwritten each time) and tells you if the error log got a new line.
Lab finding: a backup to DISK = 'NUL' writes no error log line at all, so it cannot show this flag.

Open TWO query windows in SSMS, side by side: this file = window 1, 02b_TEST1_Window2.sql = window 2.
Each window is its own session. Run the PARTs in order A, B, C, D, E, each in the window it names.
*****************************************************************************************/

/* ===== PART A (window 1) ===== */
USE TraceFlagDemo;
GO
-- 1. What is on now? (-1 = global flags + this session's flags). No rows = nothing on.
DBCC TRACESTATUS (-1);
GO
-- 2. Baseline: no flag, the backup is logged
EXEC dbo.BackupAndCount 'no flag';
GO
-- 3. Switch 3226 on for THIS session only (no -1)
DBCC TRACEON (3226);
DBCC TRACESTATUS ();          -- flags of this session
DBCC TRACESTATUS (3226, -1);  -- Global = 0, Session = 1
GO
EXEC dbo.BackupAndCount 'window 1: session 3226';
GO

/* ===== PART B: run it in window 2 (02b_TEST1_Window2.sql) ===== */

/* ===== PART C (window 1) ===== */
-- 5. Now switch it on GLOBALLY (-1)
DBCC TRACEOFF (3226);
DBCC TRACEON (3226, -1);
DBCC TRACESTATUS (3226, -1);  -- Global = 1
GO

/* ===== PART D: run it in window 2 (02b_TEST1_Window2.sql) ===== */

/* ===== PART E (window 1) ===== */
-- 7. The error log records every DBCC TRACEON / TRACEOFF with the session id (who did it)
EXEC sys.sp_readerrorlog 0, 1, N'DBCC TRACEO';
GO
-- 8. Several flags at once, then all off again
DBCC TRACEON (3226, 1222, -1);
DBCC TRACESTATUS (-1);
DBCC TRACEOFF (3226, 1222, -1);
DBCC TRACESTATUS (-1);        -- nothing on: no rows
GO
