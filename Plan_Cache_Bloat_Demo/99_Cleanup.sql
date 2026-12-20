/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: drops the PlanCacheDemo database and puts the server settings back to the defaults
(optimize for ad hoc workloads = 0, show advanced options = 0).
If your server had other values before, set those instead.
*****************************************************************************************/

USE master;
GO

IF DB_ID('PlanCacheDemo') IS NOT NULL
BEGIN
    ALTER DATABASE PlanCacheDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE PlanCacheDemo;
END
GO

EXEC sys.sp_configure 'show advanced options', 1;
RECONFIGURE;
EXEC sys.sp_configure 'optimize for ad hoc workloads', 0;
RECONFIGURE;
EXEC sys.sp_configure 'show advanced options', 0;
RECONFIGURE;
GO
