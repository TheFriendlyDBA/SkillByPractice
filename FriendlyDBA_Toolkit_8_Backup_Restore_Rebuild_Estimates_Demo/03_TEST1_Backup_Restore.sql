/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: BACKUP AND RESTORE
Problem:   a backup or restore is running, and everybody asks when it will finish.
Symptoms:  no output until the next STATS message. A restore shows master as its database.
Solution:  sp_Estimates: percent, time left, finish time and the real target database.
The small buffers only make it slow enough to watch.
*****************************************************************************************/
USE master;
GO
-- the backup
BACKUP DATABASE ToolkitShop TO DISK = 'ToolkitShop.bak'
WITH INIT, COPY_ONLY, BUFFERCOUNT = 1, MAXTRANSFERSIZE = 65536;
GO
-- the restore, as a copy
DECLARE @data nvarchar(400) = CONVERT(nvarchar(300), SERVERPROPERTY('InstanceDefaultDataPath')) + 'ToolkitShop_Copy.mdf';
DECLARE @log  nvarchar(400) = CONVERT(nvarchar(300), SERVERPROPERTY('InstanceDefaultLogPath'))  + 'ToolkitShop_Copy.ldf';
RESTORE DATABASE ToolkitShop_Copy FROM DISK = 'ToolkitShop.bak'
WITH REPLACE, BUFFERCOUNT = 1, MAXTRANSFERSIZE = 65536,
     MOVE 'ToolkitShop' TO @data, MOVE 'ToolkitShop_log' TO @log;
GO
