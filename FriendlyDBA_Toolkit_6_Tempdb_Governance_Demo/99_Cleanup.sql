/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: tempdb limit off, Resource Governor off, ToolkitShop dropped.
*****************************************************************************************/
USE master;
GO
ALTER WORKLOAD GROUP [default] WITH (GROUP_MAX_TEMPDB_DATA_MB = NULL);
ALTER RESOURCE GOVERNOR RECONFIGURE;
ALTER RESOURCE GOVERNOR DISABLE;
GO
IF DB_ID(N'ToolkitShop') IS NOT NULL
BEGIN
    ALTER DATABASE ToolkitShop SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ToolkitShop;
END
GO
