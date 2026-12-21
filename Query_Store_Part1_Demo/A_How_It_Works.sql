/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION A: HOW QUERY STORE WORKS
Problem:  The plan cache forgets. A restart, memory pressure, a recompile or a cache clear and the
          plan and its numbers are gone, so "why was it slow yesterday?" has no answer.
Solution: Query Store records every query, its plans and its run-time numbers INSIDE the user
          database, per time interval. It survives restarts, failovers and backup/restore.

Needs: 01_Setup_Database.sql. Run one section at a time (select it, F5).
Units used everywhere in Query Store: duration and CPU in MICROseconds, reads/writes/memory in 8 KB PAGES.
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- PROBLEM (A8). The plan cache forgets: "why was it slow yesterday?" has no answer.
-- Before: the plan cache and Query Store both know this database's queries.
SELECT 'plan cache (sys.dm_exec_query_stats)' AS source, COUNT(*) AS statements_for_this_db
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
WHERE st.dbid = DB_ID()
UNION ALL
SELECT 'Query Store (sys.query_store_query)', COUNT(*)
FROM sys.query_store_query;
GO
-- Clear this database's plan cache (a restart, a failover or memory pressure does the same):
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
-- After:
SELECT 'plan cache (sys.dm_exec_query_stats)' AS source, COUNT(*) AS statements_for_this_db
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
WHERE st.dbid = DB_ID()
UNION ALL
SELECT 'Query Store (sys.query_store_query)', COUNT(*)
FROM sys.query_store_query;
-- Expected: the plan cache has (almost) nothing left; Query Store still has every query and plan.
GO

-- A1/A2. Capture: text + plan at compile time, numbers at run time. Run a query, then look for it.
EXEC dbo.GetCustomerOrders @CustomerID = 42;
EXEC dbo.GetCustomerOrders @CustomerID = 43;
GO
-- The views show it at once: they merge what is still in memory with what is already on disk.
SELECT q.query_id, p.plan_id, rs.count_executions, rs.last_execution_time,
       LEFT(qt.query_sql_text, 80) AS query_text
FROM sys.query_store_query_text     AS qt
JOIN sys.query_store_query          AS q  ON q.query_text_id = qt.query_text_id
JOIN sys.query_store_plan           AS p  ON p.query_id      = q.query_id
JOIN sys.query_store_runtime_stats  AS rs ON rs.plan_id      = p.plan_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders');
GO
-- Memory is written to disk every DATA_FLUSH_INTERVAL_SECONDS (here 60, default 900).
-- A crash can lose up to that much. You can write it now:
EXEC sys.sp_query_store_flush_db;
SELECT actual_state_desc, flush_interval_seconds, interval_length_minutes,
       current_storage_size_mb, max_storage_size_mb
FROM sys.database_query_store_options;
GO

-- A3. Time intervals: every row of numbers belongs to one interval (here 1 minute, default 60).
-- Run this, wait a minute, run the two procedure calls above again, then run this again:
-- the same plan now has one row per interval.
SELECT rsi.runtime_stats_interval_id, rsi.start_time, rsi.end_time,
       rs.plan_id, rs.execution_type_desc, rs.count_executions
FROM sys.query_store_runtime_stats_interval AS rsi
JOIN sys.query_store_runtime_stats          AS rs ON rs.runtime_stats_interval_id = rsi.runtime_stats_interval_id
JOIN sys.query_store_plan                   AS p  ON p.plan_id = rs.plan_id
JOIN sys.query_store_query                  AS q  ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
ORDER BY rsi.start_time;
GO

-- A4. The data model: one text -> one or more queries -> one or more plans -> numbers per interval.
--   query_store_query_text  (the SQL text, stored once)
--   query_store_query       (text + SET options + object + parameterization = one query_id)
--   query_context_settings  (the SET options of that query)
--   query_store_plan        (each plan the query got, with the plan XML)
--   query_store_runtime_stats (numbers per plan, per interval, per execution type)
--   query_store_runtime_stats_interval (start and end time of each interval)
--   query_store_wait_stats  (waits per plan, per interval; 2017+)
SELECT qt.query_text_id, q.query_id, q.context_settings_id, p.plan_id,
       rs.runtime_stats_interval_id, ws.wait_category_desc
FROM sys.query_store_query_text      AS qt
JOIN sys.query_store_query           AS q  ON q.query_text_id = qt.query_text_id
JOIN sys.query_context_settings      AS cs ON cs.context_settings_id = q.context_settings_id
JOIN sys.query_store_plan            AS p  ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats   AS rs ON rs.plan_id = p.plan_id
LEFT JOIN sys.query_store_wait_stats AS ws ON ws.plan_id = p.plan_id
                                          AND ws.runtime_stats_interval_id = rs.runtime_stats_interval_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders');
GO

-- A5. What makes a "query": the same text with different SET options is a DIFFERENT query_id.
-- SSMS runs with ARITHABORT ON; .NET / JDBC apps run with ARITHABORT OFF.
-- This is why "it is fast in SSMS but slow in the app": they do not even share a plan.
SET ARITHABORT OFF;                              -- behave like an application
EXEC dbo.GetCustomerOrders @CustomerID = 44;
SET ARITHABORT ON;                               -- back to the SSMS default
GO
SELECT q.query_id, q.context_settings_id, CAST(cs.set_options AS int) AS set_options,
       CASE WHEN CAST(cs.set_options AS int) & 4096 = 4096 THEN 'ON' ELSE 'OFF' END AS arithabort,
       p.plan_id, LEFT(qt.query_sql_text, 60) AS query_text
FROM sys.query_store_query          AS q
JOIN sys.query_context_settings     AS cs ON cs.context_settings_id = q.context_settings_id
JOIN sys.query_store_query_text     AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan           AS p  ON p.query_id = q.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
ORDER BY q.query_id;
-- Expected: two query_ids, same text, ARITHABORT ON and OFF. Section C7 decodes every SET option.
GO

-- A6. Units: convert before you read. Duration/CPU in microseconds, reads and memory in 8 KB pages.
SELECT p.plan_id,
       rs.avg_duration                          AS avg_duration_us,
       rs.avg_duration / 1000.0                 AS avg_duration_ms,
       rs.avg_cpu_time / 1000.0                 AS avg_cpu_ms,
       rs.avg_logical_io_reads                  AS avg_reads_pages,
       rs.avg_logical_io_reads * 8 / 1024.0     AS avg_reads_mb,
       rs.avg_query_max_used_memory * 8         AS avg_memory_kb
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan          AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query         AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders');
GO

-- A7. Average of averages is WRONG. Each row is already an average for one interval.
-- Weight each row by its executions. Needs a few intervals of data: run 03 (TEST 1) first.
SELECT p.plan_id,
       SUM(rs.count_executions)                                           AS executions,
       CAST(AVG(rs.avg_duration) / 1000.0 AS decimal(12,2))               AS wrong_avg_of_avgs_ms,
       CAST(SUM(rs.avg_duration * rs.count_executions)
            / NULLIF(SUM(rs.count_executions), 0) / 1000.0 AS decimal(12,2)) AS right_weighted_avg_ms,
       CAST(MIN(rs.min_duration) / 1000.0 AS decimal(12,2))               AS min_ms,
       CAST(MAX(rs.max_duration) / 1000.0 AS decimal(12,2))               AS max_ms,
       CAST(MAX(rs.stdev_duration) / 1000.0 AS decimal(12,2))             AS max_stdev_ms
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan          AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query         AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
GROUP BY p.plan_id;
GO

-- A9. Not every database: master and tempdb cannot use Query Store (msdb and model can).
-- Expected error: "Query Store cannot be enabled on system database tempdb."
ALTER DATABASE tempdb SET QUERY_STORE = ON;
GO
-- model is the template for new databases: where it is ON (2022+), every new database gets it ON.
SELECT name, is_query_store_on FROM sys.databases WHERE database_id <= 4;
GO
