/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION J: THE QUERY STORE SCRIPT LIBRARY (read-only)
Problem:  The questions are always the same: is Query Store healthy, what is slow, what changed,
          what is forced, what failed, what did SQL Server learn by itself?
Solution: one file, one section per question. Every section only reads.
          Works on 2017+; sections marked 2022+ / 2025 need that version.

Run one section at a time, in the database you are looking at. Change @top / @hours as you like.
*****************************************************************************************/

USE QueryStoreDemo;   -- your database
GO

-- J01. HEALTH: is it on, is it READ_WRITE, how full is it?
SELECT actual_state_desc, desired_state_desc, readonly_reason,
       current_storage_size_mb, max_storage_size_mb,
       CAST(100.0 * current_storage_size_mb / NULLIF(max_storage_size_mb, 0) AS decimal(5,1)) AS pct_full,
       query_capture_mode_desc, size_based_cleanup_mode_desc, stale_query_threshold_days,
       interval_length_minutes, wait_stats_capture_mode_desc
FROM sys.database_query_store_options;
GO

-- J02. HEALTH OF EVERY DATABASE ON THE SERVER
DECLARE @sql nvarchar(max) = N'';
SELECT @sql += N'UNION ALL SELECT ' + QUOTENAME(name, '''') + N' AS db, actual_state_desc, current_storage_size_mb, max_storage_size_mb
FROM ' + QUOTENAME(name) + N'.sys.database_query_store_options '
FROM sys.databases WHERE state_desc = 'ONLINE' AND database_id > 4;
SET @sql = STUFF(@sql, 1, 10, N'') + N' ORDER BY db;';
EXEC sys.sp_executesql @sql;
GO

-- J03. TOP QUERIES BY ANY METRIC in the last @hours (change the ORDER BY)
DECLARE @top int = 10, @hours int = 24;
SELECT TOP (@top) q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       SUM(rs.count_executions) AS runs,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS decimal(18,1))           AS total_duration_ms,
       CAST(SUM(rs.avg_cpu_time * rs.count_executions) / 1000.0 AS decimal(18,1))           AS total_cpu_ms,
       SUM(CAST(rs.avg_logical_io_reads * rs.count_executions AS bigint))                   AS total_reads,
       CAST(SUM(rs.avg_duration * rs.count_executions) / NULLIF(SUM(rs.count_executions), 0) / 1000.0 AS decimal(18,2)) AS avg_ms,
       MAX(LEFT(qt.query_sql_text, 80)) AS query_text
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE rs.last_execution_time >= DATEADD(HOUR, -@hours, SYSUTCDATETIME())
GROUP BY q.query_id, q.object_id
ORDER BY total_duration_ms DESC;   -- or total_cpu_ms, total_reads, runs
GO

-- J04. REGRESSED: last @hours against everything before
DECLARE @hours int = 1;
WITH r AS (
    SELECT p.query_id,
           CASE WHEN rs.last_execution_time >= DATEADD(HOUR, -@hours, SYSUTCDATETIME()) THEN 'recent' ELSE 'history' END AS period,
           rs.avg_duration, rs.count_executions
    FROM sys.query_store_runtime_stats AS rs JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id)
SELECT * FROM (
SELECT query_id,
       CAST(SUM(CASE WHEN period = 'recent'  THEN avg_duration * count_executions END) / NULLIF(SUM(CASE WHEN period = 'recent'  THEN count_executions END), 0) / 1000.0 AS decimal(18,2)) AS recent_avg_ms,
       CAST(SUM(CASE WHEN period = 'history' THEN avg_duration * count_executions END) / NULLIF(SUM(CASE WHEN period = 'history' THEN count_executions END), 0) / 1000.0 AS decimal(18,2)) AS history_avg_ms
FROM r GROUP BY query_id
HAVING SUM(CASE WHEN period = 'recent' THEN count_executions END) > 0
   AND SUM(CASE WHEN period = 'history' THEN count_executions END) > 0) AS x
ORDER BY recent_avg_ms / NULLIF(history_avg_ms, 0) DESC;
GO

-- J05. QUERIES WITH MORE THAN ONE PLAN
SELECT q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name, COUNT(*) AS plans,
       MIN(p.plan_id) AS first_plan, MAX(p.plan_id) AS last_plan
FROM sys.query_store_query AS q JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
GROUP BY q.query_id, q.object_id HAVING COUNT(*) > 1 ORDER BY plans DESC;
GO

-- J06. HIGH VARIATION (standard deviation / average duration)
SELECT TOP (10) p.query_id, rs.plan_id, rs.count_executions,
       CAST(rs.avg_duration / 1000.0 AS decimal(18,2)) AS avg_ms,
       CAST(rs.stdev_duration / 1000.0 AS decimal(18,2)) AS stdev_ms,
       CAST(rs.stdev_duration / NULLIF(rs.avg_duration, 0) AS decimal(9,2)) AS variation
FROM sys.query_store_runtime_stats AS rs JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id
WHERE rs.count_executions > 1 ORDER BY variation DESC;
GO

-- J07. FORCED PLANS AND THEIR FAILURES
SELECT p.query_id, p.plan_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       p.plan_forcing_type_desc, p.force_failure_count, p.last_force_failure_reason_desc
FROM sys.query_store_plan AS p JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE p.is_forced_plan = 1;
GO

-- J08. QUERY STORE HINTS (2022+)
SELECT h.query_id, h.query_hint_text, h.last_query_hint_failure_reason_desc, h.query_hint_failure_count, h.source_desc
FROM sys.query_store_query_hints AS h;
GO

-- J09. WAITS PER QUERY (2017+)
SELECT TOP (10) p.query_id, ws.wait_category_desc,
       SUM(ws.total_query_wait_time_ms) AS total_wait_ms
FROM sys.query_store_wait_stats AS ws JOIN sys.query_store_plan AS p ON p.plan_id = ws.plan_id
GROUP BY p.query_id, ws.wait_category_desc ORDER BY total_wait_ms DESC;
GO

-- J10. TIMEOUTS, CANCELS AND ERRORS (Aborted / Exception runs)
SELECT p.query_id, rs.execution_type_desc, SUM(rs.count_executions) AS runs, MAX(rs.last_execution_time) AS last_time
FROM sys.query_store_runtime_stats AS rs JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id
WHERE rs.execution_type <> 0
GROUP BY p.query_id, rs.execution_type_desc ORDER BY runs DESC;
GO

-- J11. TEMPDB, MEMORY AND LOG HEAVY QUERIES (KB)
SELECT TOP (10) p.query_id,
       MAX(CAST(rs.max_tempdb_space_used * 8 AS bigint))     AS max_tempdb_kb,
       MAX(CAST(rs.max_query_max_used_memory * 8 AS bigint)) AS max_memory_kb,
       MAX(CAST(rs.max_log_bytes_used / 1024 AS bigint))     AS max_log_kb
FROM sys.query_store_runtime_stats AS rs JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id
GROUP BY p.query_id ORDER BY max_tempdb_kb DESC;
GO

-- J12. NOT PARAMETERIZED: one query shape, many query texts
SELECT TOP (10) q.query_hash, COUNT(DISTINCT q.query_id) AS query_ids, MAX(LEFT(qt.query_sql_text, 80)) AS example
FROM sys.query_store_query AS q JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
GROUP BY q.query_hash HAVING COUNT(DISTINCT q.query_id) > 1 ORDER BY query_ids DESC;
GO

-- J13. FIND A QUERY BY ITS TEXT, OR ALL STATEMENTS OF A PROCEDURE
DECLARE @text nvarchar(200) = N'%Orders%', @proc sysname = N'dbo.GetCustomerOrders';
SELECT q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name, LEFT(qt.query_sql_text, 100) AS query_text
FROM sys.query_store_query AS q JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE qt.query_sql_text LIKE @text OR q.object_id = OBJECT_ID(@proc);
GO

-- J14. COMPILED PARAMETER VALUES OF EACH PLAN of one procedure (plan XML is big: filter first)
DECLARE @proc sysname = N'dbo.GetCustomerOrders';
SELECT p.query_id, p.plan_id, pr.n.value('@Column', 'sysname') AS parameter,
       pr.n.value('@ParameterCompiledValue', 'nvarchar(200)') AS compiled_value
FROM sys.query_store_plan AS p
CROSS APPLY (SELECT TRY_CONVERT(xml, p.query_plan) AS x) AS px
CROSS APPLY px.x.nodes('declare default element namespace "http://schemas.microsoft.com/sqlserver/2004/07/showplan"; //ParameterList/ColumnReference') AS pr(n)
WHERE p.query_id IN (SELECT query_id FROM sys.query_store_query WHERE object_id = OBJECT_ID(@proc));
GO

-- J15. PLANS WITH SCANS, LOOKUPS, IMPLICIT CONVERSIONS OR MISSING INDEXES (reads every plan: can take a while)
SELECT p.query_id, p.plan_id,
       CASE WHEN p.query_plan LIKE N'%PhysicalOp="Clustered Index Scan"%' OR p.query_plan LIKE N'%PhysicalOp="Table Scan"%' THEN 1 ELSE 0 END AS has_scan,
       CASE WHEN p.query_plan LIKE N'%Lookup="1"%' THEN 1 ELSE 0 END AS has_lookup,
       CASE WHEN p.query_plan LIKE N'%CONVERT_IMPLICIT%' THEN 1 ELSE 0 END AS has_implicit_convert,
       CASE WHEN p.query_plan LIKE N'%<MissingIndexes>%' THEN 1 ELSE 0 END AS has_missing_index
FROM sys.query_store_plan AS p
WHERE p.query_plan LIKE N'%Scan"%' OR p.query_plan LIKE N'%Lookup="1"%'
   OR p.query_plan LIKE N'%CONVERT_IMPLICIT%' OR p.query_plan LIKE N'%<MissingIndexes>%';
GO

-- J16. EXPENSIVE TO COMPILE
SELECT TOP (10) p.query_id, p.plan_id, p.count_compiles,
       CAST(p.avg_compile_duration / 1000.0 AS decimal(18,1)) AS avg_compile_ms
FROM sys.query_store_plan AS p ORDER BY p.avg_compile_duration DESC;
GO

-- J17. NEW QUERIES (first seen in the last day) AND STOPPED QUERIES (not run for a week)
SELECT 'new' AS kind, query_id, initial_compile_start_time, last_execution_time
FROM sys.query_store_query WHERE initial_compile_start_time >= DATEADD(DAY, -1, SYSUTCDATETIME())
UNION ALL
SELECT 'stopped', query_id, initial_compile_start_time, last_execution_time
FROM sys.query_store_query WHERE last_execution_time < DATEADD(DAY, -7, SYSUTCDATETIME())
ORDER BY kind, query_id;
GO

-- J18. PLAN CHANGES: when did each query get a new plan?
SELECT p.query_id, p.plan_id, p.initial_compile_start_time, p.last_execution_time
FROM sys.query_store_plan AS p
WHERE p.query_id IN (SELECT query_id FROM sys.query_store_plan GROUP BY query_id HAVING COUNT(*) > 1)
ORDER BY p.query_id, p.initial_compile_start_time;
GO

-- J19. PSP / OPPO VARIANTS (2022+ / 2025)
SELECT v.parent_query_id, v.dispatcher_plan_id, v.query_variant_query_id
FROM sys.query_store_query_variant AS v;
GO

-- J20. FEEDBACK SQL SERVER LEARNED (2022+)
SELECT pf.plan_id, pf.feature_desc, pf.state_desc, pf.last_updated_time
FROM sys.query_store_plan_feedback AS pf;
GO

-- J21. AUTOMATIC TUNING RECOMMENDATIONS (2017+)
SELECT r.name, r.reason, r.score, JSON_VALUE(r.state, '$.currentValue') AS state,
       JSON_VALUE(r.details, '$.implementationDetails.script') AS script
FROM sys.dm_db_tuning_recommendations AS r;
GO
