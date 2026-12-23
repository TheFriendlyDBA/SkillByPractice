/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: a pool, a group and a classifier for the month-end reports
Pool        the CPU and memory the reports share
Group       the rules for each report request
Classifier  runs at every login and picks the group
Requires:   ToolkitShop (01). Undo: 99_Cleanup.sql
*****************************************************************************************/
USE master;
GO
CREATE RESOURCE POOL ReportsPool;
CREATE WORKLOAD GROUP ReportsGroup USING ReportsPool;
GO
CREATE FUNCTION dbo.fn_ShopClassifier() RETURNS sysname
WITH SCHEMABINDING
AS
BEGIN
    RETURN CASE WHEN APP_NAME() = N'MonthEndReports' THEN N'ReportsGroup'
                ELSE N'default' END;
END;
GO
ALTER RESOURCE GOVERNOR WITH (CLASSIFIER_FUNCTION = dbo.fn_ShopClassifier);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
SELECT is_enabled, OBJECT_NAME(classifier_function_id) AS classifier
FROM sys.resource_governor_configuration;
