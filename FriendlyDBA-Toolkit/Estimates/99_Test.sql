/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

         Starts a backup, a restore and index rebuilds so you can watch them with sp_Estimates.
         Needs 2 query windows in SSMS and about 6 GB of free disk space. The database is
         backed up to the default backup folder; delete FDBA_EstimateTest.bak when you finish.
*****************************************************************************************/

------------------------------------------------------------------------------------------
-- SETUP (window 1)
------------------------------------------------------------------------------------------
USE master;
GO
CREATE DATABASE FDBA_EstimateTest;
GO
ALTER DATABASE FDBA_EstimateTest SET RECOVERY SIMPLE;
GO
USE FDBA_EstimateTest;
GO
CREATE TABLE dbo.Big (id INT NOT NULL, k INT NOT NULL, pad CHAR(300) NOT NULL);
INSERT dbo.Big WITH (TABLOCK)
SELECT TOP (3000000) ROW_NUMBER() OVER (ORDER BY (SELECT 1)), ABS(CHECKSUM(NEWID())) % 1000000, 'x'
FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b;
CREATE UNIQUE CLUSTERED INDEX PK_Big ON dbo.Big (id);
CREATE INDEX IX_k ON dbo.Big (k) INCLUDE (pad);
GO

------------------------------------------------------------------------------------------
-- Run each TEST in window 1, and this in window 2 while it runs:
--     EXEC sp_Estimates;
------------------------------------------------------------------------------------------

-- TEST 1: backup (small buffers make it slow enough to watch)
BACKUP DATABASE FDBA_EstimateTest TO DISK = 'FDBA_EstimateTest.bak'
WITH INIT, COPY_ONLY, BUFFERCOUNT = 1, MAXTRANSFERSIZE = 65536;

-- TEST 2: normal rebuild. percent_complete in sys.dm_exec_requests stays 0,
--         sp_Estimates shows rows done, percent and time left.
ALTER INDEX PK_Big ON dbo.Big REBUILD WITH (MAXDOP = 1);

-- TEST 3: resumable rebuild, then pause it from window 2:
--             ALTER INDEX IX_k ON FDBA_EstimateTest.dbo.Big PAUSE;
--         sp_Estimates now lists it as PAUSED, with the command to resume it in next_step.
--         The pause ends window 1's command with an error: that is expected.
ALTER INDEX IX_k ON dbo.Big REBUILD WITH (ONLINE = ON, RESUMABLE = ON, MAXDOP = 1);

-- TEST 4: blocked rebuild. In window 2 run:
--             BEGIN TRAN; UPDATE TOP (1) FDBA_EstimateTest.dbo.Big SET k = k;
--         start the rebuild here, then EXEC sp_Estimates in window 2 shows BLOCKED.
--         ROLLBACK in window 2 lets it continue. (Finish or abort TEST 3 first.)
ALTER INDEX PK_Big ON dbo.Big REBUILD;

-- TEST 5: restore over the test database
USE master;
RESTORE DATABASE FDBA_EstimateTest FROM DISK = 'FDBA_EstimateTest.bak'
WITH REPLACE, BUFFERCOUNT = 1, MAXTRANSFERSIZE = 65536;

------------------------------------------------------------------------------------------
-- CLEANUP
------------------------------------------------------------------------------------------
USE master;
GO
ALTER DATABASE FDBA_EstimateTest SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE FDBA_EstimateTest;
GO
