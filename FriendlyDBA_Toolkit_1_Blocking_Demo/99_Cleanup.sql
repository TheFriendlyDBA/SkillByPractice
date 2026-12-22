/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: stop Start-ShopLoad.ps1 first, ROLLBACK the 03 window, then run this.
Drops the demo job and the ToolkitShop database. The lab's SQL Agent was stopped before
the demo; the last statement stops it again (skip it if your Agent should keep running).
*****************************************************************************************/
USE master;
GO
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'Nightly stock import')
    EXEC msdb.dbo.sp_delete_job @job_name = N'Nightly stock import';
GO
IF DB_ID(N'ToolkitShop') IS NOT NULL
BEGIN
    ALTER DATABASE ToolkitShop SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ToolkitShop;
END
GO
EXEC master.dbo.xp_servicecontrol N'STOP', N'SQLServerAGENT';
GO
