/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WHO HIT THE TEMPDB LIMIT: sp_Tempdb
Problem:  one session can fill tempdb and stop everyone.
Symptoms: tempdb grows; sp_Tempdb shows who uses it and the peak per workload group.
Solution: SQL Server 2025 tempdb space resource governance (GROUP_MAX_TEMPDB_DATA_MB).
          sp_Tempdb result set 8 shows each group's space, limit and limit violations.
Requires: FriendlyDBA Toolkit (Sessions + Tempdb) in master, ToolkitShop (01), SQL Server 2025.
*****************************************************************************************/
-- tempdb space per workload group, straight from the DMV
SELECT name, tempdb_data_space_kb / 1024 AS tempdb_mb, peak_tempdb_data_space_kb / 1024 AS peak_mb,
       total_tempdb_data_limit_violation_count AS limit_violations
FROM sys.dm_resource_governor_workload_groups;
GO

-- the full picture: result set 8 = workload groups
EXEC master.dbo.sp_Tempdb @top = 5;
GO
