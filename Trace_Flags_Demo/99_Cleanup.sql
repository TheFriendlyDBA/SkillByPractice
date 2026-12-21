/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP for VM05\SQL2019: switches off the demo flags, drops TraceFlagDemo and the tf_demo login.
NOT removed here:
  - -T3226 on VM01 (TEST 2 / TEST 3): already removed in the lab run (08 ... -Remove + restart, 2026-12-20).
    If you repeat TEST 2, remove it again in Configuration Manager or with
    08_Set_Startup_TraceFlag_Registry.ps1 -InstanceName MSSQLSERVER -TraceFlag 3226 -Remove, then restart the secondary.
  - AdventureWorks2014 FOR SECONDARY Query Store (TEST 5) stays on for the Query Store video. To turn it off, on VM03:
    ALTER DATABASE AdventureWorks2014 FOR SECONDARY SET QUERY_STORE = ON (OPERATION_MODE = READ_ONLY);
  - The backup file TraceFlagDemo_TF.bak in the instance's default backup folder (delete it in Explorer).
  - -T12606 on VM01 / VM03: the owner chose to keep it for the Query Store video (2026-12-20).
*****************************************************************************************/
USE master;
GO
DBCC TRACEOFF (3226, 1222, 12345, -1) WITH NO_INFOMSGS;
GO
IF DB_ID('TraceFlagDemo') IS NOT NULL
BEGIN
    ALTER DATABASE TraceFlagDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TraceFlagDemo;
END
IF SUSER_ID('tf_demo') IS NOT NULL DROP LOGIN tf_demo;
GO
DBCC TRACESTATUS (-1);
SELECT DB_ID('TraceFlagDemo') AS db_left, SUSER_ID('tf_demo') AS login_left;
GO
