/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

CLEANUP: classifier off, group and pool dropped, Resource Governor off, ToolkitShop dropped.
Stop the report and shop load scripts first.
*****************************************************************************************/
USE master;
GO
ALTER RESOURCE GOVERNOR WITH (CLASSIFIER_FUNCTION = NULL);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
IF EXISTS (SELECT 1 FROM sys.resource_governor_workload_groups WHERE name = N'ReportsGroup') DROP WORKLOAD GROUP ReportsGroup;
IF EXISTS (SELECT 1 FROM sys.resource_governor_resource_pools  WHERE name = N'ReportsPool')  DROP RESOURCE POOL ReportsPool;
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
DROP FUNCTION IF EXISTS dbo.fn_ShopClassifier;
ALTER RESOURCE GOVERNOR DISABLE;
GO
IF DB_ID(N'ToolkitShop') IS NOT NULL
BEGIN
    ALTER DATABASE ToolkitShop SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ToolkitShop;
END
GO
