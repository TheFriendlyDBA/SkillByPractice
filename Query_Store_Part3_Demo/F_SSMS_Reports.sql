/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION F: EVERY QUERY STORE REPORT IN SSMS (Part 3 of 5)
Problem:  Query Store has 7 reports and a row of buttons in SSMS. Which report answers which question?
Symptoms: after TEST 2 (04), GetCustomerOrders got a scan plan and every normal customer got slower.
Solution: the reports find it in a few clicks: Regressed Queries, Top Resource Consuming, Forced Plans,
          High Variation, Wait Statistics, Tracked Queries, Overall Resource Consumption.
          This script is the T-SQL behind each report, so you can run it without SSMS (or on a schedule).

Needs: 01 setup + 03 (TEST 1) + 04 (TEST 2) + 05 (TEST 3). Run one section at a time.
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- F1. Regressed Queries: average duration in the last hour vs the history before it
WITH recent AS (
    SELECT p.query_id,
           SUM(rs.avg_duration * rs.count_executions) / SUM(rs.count_executions) AS avg_us,
           SUM(rs.count_executions) AS execs
    FROM sys.query_store_runtime_stats rs
    JOIN sys.query_store_runtime_stats_interval i ON i.runtime_stats_interval_id = rs.runtime_stats_interval_id
    JOIN sys.query_store_plan p ON p.plan_id = rs.plan_id
    WHERE i.start_time >= DATEADD(HOUR, -1, SYSUTCDATETIME())
    GROUP BY p.query_id),
history AS (
    SELECT p.query_id,
           SUM(rs.avg_duration * rs.count_executions) / SUM(rs.count_executions) AS avg_us,
           SUM(rs.count_executions) AS execs
    FROM sys.query_store_runtime_stats rs
    JOIN sys.query_store_runtime_stats_interval i ON i.runtime_stats_interval_id = rs.runtime_stats_interval_id
    JOIN sys.query_store_plan p ON p.plan_id = rs.plan_id
    WHERE i.start_time < DATEADD(HOUR, -1, SYSUTCDATETIME())
    GROUP BY p.query_id)
SELECT TOP (10) r.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       CAST(h.avg_us / 1000.0 AS decimal(12,2)) AS history_avg_ms, h.execs AS history_execs,
       CAST(r.avg_us / 1000.0 AS decimal(12,2)) AS recent_avg_ms,  r.execs AS recent_execs,
       CAST((r.avg_us - h.avg_us) / 1000.0 AS decimal(12,2)) AS additional_ms_per_run
FROM recent r
JOIN history h ON h.query_id = r.query_id
JOIN sys.query_store_query q ON q.query_id = r.query_id
WHERE r.avg_us > h.avg_us
ORDER BY (r.avg_us - h.avg_us) * r.execs DESC;
GO

-- F2. Overall Resource Consumption: totals per hour (the four charts: duration, executions, CPU, reads)
SELECT DATEADD(HOUR, DATEDIFF(HOUR, 0, i.start_time), 0) AS hour_utc,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000000.0 AS decimal(12,1)) AS duration_s,
       SUM(rs.count_executions) AS executions,
       CAST(SUM(rs.avg_cpu_time * rs.count_executions) / 1000000.0 AS decimal(12,1)) AS cpu_s,
       CAST(SUM(rs.avg_logical_io_reads * rs.count_executions) AS bigint) AS logical_reads
FROM sys.query_store_runtime_stats rs
JOIN sys.query_store_runtime_stats_interval i ON i.runtime_stats_interval_id = rs.runtime_stats_interval_id
GROUP BY DATEADD(HOUR, DATEDIFF(HOUR, 0, i.start_time), 0)
ORDER BY hour_utc;
GO

-- F3. Top Resource Consuming Queries: change the metric (duration, CPU, reads...) and the statistic (total, avg, max)
SELECT TOP (10) q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       COUNT(DISTINCT p.plan_id) AS plans,
       SUM(rs.count_executions) AS executions,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS decimal(14,1)) AS total_duration_ms,
       CAST(SUM(rs.avg_cpu_time * rs.count_executions) / 1000.0 AS decimal(14,1)) AS total_cpu_ms,
       CAST(SUM(rs.avg_logical_io_reads * rs.count_executions) AS bigint) AS total_logical_reads
FROM sys.query_store_runtime_stats rs
JOIN sys.query_store_plan  p ON p.plan_id  = rs.plan_id
JOIN sys.query_store_query q ON q.query_id = p.query_id
GROUP BY q.query_id, q.object_id
ORDER BY total_duration_ms DESC;
GO

-- F4. Queries With Forced Plans (and why a forced plan failed)
SELECT p.query_id, p.plan_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       p.is_forced_plan, p.plan_forcing_type_desc, p.force_failure_count, p.last_force_failure_reason_desc
FROM sys.query_store_plan p
JOIN sys.query_store_query q ON q.query_id = p.query_id
WHERE p.is_forced_plan = 1;
GO

-- F5. Queries With High Variation: the standard deviation of duration, per plan
SELECT TOP (10) p.query_id, p.plan_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       SUM(rs.count_executions) AS executions,
       CAST(MAX(rs.stdev_duration) / 1000.0 AS decimal(12,2)) AS max_stdev_ms,
       CAST(MIN(rs.min_duration) / 1000.0 AS decimal(12,2)) AS min_ms,
       CAST(MAX(rs.max_duration) / 1000.0 AS decimal(12,2)) AS max_ms
FROM sys.query_store_runtime_stats rs
JOIN sys.query_store_plan  p ON p.plan_id  = rs.plan_id
JOIN sys.query_store_query q ON q.query_id = p.query_id
GROUP BY p.query_id, p.plan_id, q.object_id
HAVING SUM(rs.count_executions) > 1
ORDER BY max_stdev_ms DESC;
GO

-- F6. Query Wait Statistics: categories first, then the queries in one category
SELECT ws.wait_category_desc, SUM(ws.total_query_wait_time_ms) AS total_wait_ms
FROM sys.query_store_wait_stats ws
GROUP BY ws.wait_category_desc
ORDER BY total_wait_ms DESC;

SELECT TOP (5) p.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       SUM(ws.total_query_wait_time_ms) AS lock_wait_ms
FROM sys.query_store_wait_stats ws
JOIN sys.query_store_plan  p ON p.plan_id  = ws.plan_id
JOIN sys.query_store_query q ON q.query_id = p.query_id
WHERE ws.wait_category_desc = N'Lock'
GROUP BY p.query_id, q.object_id
ORDER BY lock_wait_ms DESC;
GO

-- F7. Tracked Queries: one query, every plan, interval by interval (change @query_id)
DECLARE @query_id bigint = (SELECT TOP (1) q.query_id FROM sys.query_store_query q
                            WHERE q.object_id = OBJECT_ID(N'dbo.GetCustomerOrders')
                            ORDER BY q.query_id);
SELECT i.start_time, rs.plan_id, rs.count_executions,
       CAST(rs.avg_duration / 1000.0 AS decimal(12,2)) AS avg_ms,
       CAST(rs.avg_logical_io_reads AS bigint) AS avg_reads
FROM sys.query_store_runtime_stats rs
JOIN sys.query_store_runtime_stats_interval i ON i.runtime_stats_interval_id = rs.runtime_stats_interval_id
JOIN sys.query_store_plan p ON p.plan_id = rs.plan_id
WHERE p.query_id = @query_id
ORDER BY i.start_time, rs.plan_id;
GO

-- F8. The Force Plan and Unforce Plan buttons run these (fill in your own query_id and plan_id)
-- EXEC sys.sp_query_store_force_plan   @query_id = 2, @plan_id = 2;
-- EXEC sys.sp_query_store_unforce_plan @query_id = 2, @plan_id = 2;
GO

-- F9. The Properties page: the same values, and the space used
SELECT actual_state_desc, desired_state_desc, readonly_reason,
       current_storage_size_mb, max_storage_size_mb,
       flush_interval_seconds, interval_length_minutes, max_plans_per_query,
       query_capture_mode_desc, size_based_cleanup_mode_desc, stale_query_threshold_days, wait_stats_capture_mode_desc
FROM sys.database_query_store_options;
GO
