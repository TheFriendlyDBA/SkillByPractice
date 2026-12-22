/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

THE SOLUTION (SQL Server 2025): A TEMPDB LIMIT PER WORKLOAD GROUP
Resource Governor can cap how much tempdb data space a workload group may use.
Here the cap goes on the default group (every session without a classifier): 100 MB.
A session that would go over it gets error 1138; everyone else keeps working.
Undo: 99_Cleanup.sql (limit back to NULL, Resource Governor off).
*****************************************************************************************/
USE master;
GO
ALTER WORKLOAD GROUP [default] WITH (GROUP_MAX_TEMPDB_DATA_MB = 100);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
SELECT name, group_max_tempdb_data_mb FROM sys.resource_governor_workload_groups;
