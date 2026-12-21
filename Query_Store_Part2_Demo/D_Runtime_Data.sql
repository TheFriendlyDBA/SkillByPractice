/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION D: WHAT HAPPENED TO A QUERY (run-time data)
Problem:  Users say "it timed out" or "it failed", and the error log shows nothing.
Symptoms: app timeouts, random errors, slow reports, tempdb growing, log growing.
Solution: Query Store records every run with its outcome (execution_type) and ~30 numbers:
          duration, CPU, reads, writes, rows, DOP, memory, tempdb, log bytes, compile cost.

Needs: 01 setup + 03/04 workload. D2 lock timeout and deadlock need a second window:
D2b_Second_Window.sql. Run one section at a time.
execution_type: 0 = Regular (finished), 3 = Aborted (the CLIENT cancelled: timeout or Cancel button),
                4 = Exception (failed with an error).
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- D1. CANCELLED QUERIES AND TIMEOUTS (execution_type 3 = Aborted)
-- The report for the big customer runs for minutes. An app with a 30-second timeout cancels it.
-- In SSMS you can do the same: Query > Query Options > Execution > General > Execution time-out = 3,
-- or just click Cancel (Alt+Break) while it runs. Either way the client sends an "attention".
EXEC dbo.CustomerReport @CustomerID = 1;      -- cancel it after a few seconds
GO
EXEC dbo.CustomerReport @CustomerID = 500;    -- a normal customer finishes in a few ms
GO
SELECT q.query_id, OBJECT_NAME(q.object_id) AS procedure_name, p.plan_id,
       rs.execution_type, rs.execution_type_desc,
       rs.count_executions,
       CAST(rs.avg_duration / 1000.0 AS decimal(12,0)) AS avg_ms,
       CAST(rs.max_duration / 1000.0 AS decimal(12,0)) AS max_ms,
       rs.last_execution_time
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan          AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query         AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.CustomerReport')
ORDER BY rs.execution_type;
-- Expected: an "Aborted" row (duration = how long it ran before the cancel) and a "Regular" row.
GO
-- Every query that was cancelled or failed, most recent first (the "timeouts report")
SELECT q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       rs.execution_type_desc,
       SUM(rs.count_executions)                         AS times,
       CAST(MAX(rs.max_duration) / 1000.0 AS decimal(12,0)) AS longest_ms,
       MAX(rs.last_execution_time)                      AS last_time,
       LEFT(MAX(qt.query_sql_text), 70)                 AS query_text
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan          AS p  ON p.plan_id = rs.plan_id
JOIN sys.query_store_query         AS q  ON q.query_id = p.query_id
JOIN sys.query_store_query_text    AS qt ON qt.query_text_id = q.query_text_id
WHERE rs.execution_type IN (3, 4)
GROUP BY q.query_id, q.object_id, rs.execution_type_desc
ORDER BY last_time DESC;
GO

-- D2. FAILED QUERIES (execution_type 4 = Exception)
-- Divide by zero: customers whose credit limit is exactly 1000 (customer 50 is one of them)
BEGIN TRY
    EXEC dbo.CreditUsage @CustomerID = 50;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;   -- 8134
END CATCH;
EXEC dbo.CreditUsage @CustomerID = 51;   -- works
GO
-- Lock timeout (error 1222): start D2b_Second_Window.sql part 1 in another window first (it holds a lock)
SET LOCK_TIMEOUT 2000;                   -- wait at most 2 seconds for a lock
BEGIN TRY
    UPDATE dbo.Customers SET CreditLimit = CreditLimit WHERE CustomerID = 5;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;   -- 1222
END CATCH;
SET LOCK_TIMEOUT -1;                     -- back to "wait forever"
GO
-- Deadlock (error 1205): run this and D2b part 2 at the same time (within 5 seconds)
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.Customers SET Country = Country WHERE CustomerID = 3;
    WAITFOR DELAY '00:00:05';
    UPDATE dbo.Customers SET Country = Country WHERE CustomerID = 4;
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SELECT ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;   -- 1205 if chosen as victim
END CATCH;
GO
SELECT q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       rs.execution_type_desc, rs.count_executions,
       CAST(rs.avg_duration / 1000.0 AS decimal(12,0)) AS avg_ms,
       LEFT(qt.query_sql_text, 70) AS query_text
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan          AS p  ON p.plan_id = rs.plan_id
JOIN sys.query_store_query         AS q  ON q.query_id = p.query_id
JOIN sys.query_store_query_text    AS qt ON qt.query_text_id = q.query_text_id
WHERE rs.execution_type = 4
ORDER BY rs.last_execution_time DESC;
-- Note: Query Store tells you THAT it failed and when, not the error number. For the number use
-- Extended Events (error_reported) or the app log.
GO

-- D3/D4. Every metric. First make some interesting runs:
-- a sort that spills to tempdb: compile for a small customer, then run for the big one
EXEC sp_recompile N'dbo.OrdersSorted';
EXEC dbo.OrdersSorted @CustomerID = 600;     -- 20 rows: small memory grant is cached
EXEC dbo.OrdersSorted @CustomerID = 1;       -- 200,000 rows with the small grant: spills to tempdb
GO
-- a big update: log bytes
EXEC dbo.CloseOldOrders @Year = 2025;
GO
-- reading from disk: empty the buffer pool (LAB ONLY!), then read
CHECKPOINT;
DBCC DROPCLEANBUFFERS;
EXEC dbo.SalesByMonth @Year = 2024;
GO
-- a parallel query: the database says MAXDOP 1, the hint allows 4
SELECT c.Country, COUNT(*) AS orders, SUM(o.Amount) AS sales
FROM dbo.Orders AS o JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID
GROUP BY c.Country
OPTION (MAXDOP 4);
GO
SELECT ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name, p.plan_id,
       SUM(rs.count_executions)                                 AS execs,
       CAST(MAX(rs.avg_duration) / 1000.0 AS decimal(12,1))     AS avg_ms,
       CAST(MAX(rs.avg_cpu_time) / 1000.0 AS decimal(12,1))     AS avg_cpu_ms,
       CAST(MAX(rs.avg_logical_io_reads) AS bigint)             AS avg_logical_reads,
       CAST(MAX(rs.avg_physical_io_reads) AS bigint)            AS avg_physical_reads,
       CAST(MAX(rs.avg_logical_io_writes) AS bigint)            AS avg_writes,
       CAST(MAX(rs.avg_rowcount) AS bigint)                     AS avg_rows,
       MAX(rs.max_dop)                                          AS max_dop,
       CAST(MAX(rs.avg_query_max_used_memory) * 8 AS bigint)    AS avg_memory_kb,
       CAST(MAX(rs.avg_tempdb_space_used) * 8 AS bigint)        AS avg_tempdb_kb,        -- 2017+
       CAST(MAX(rs.avg_log_bytes_used) / 1024 AS bigint)        AS avg_log_kb,           -- 2017+
       CAST(MAX(rs.avg_num_physical_io_reads) AS bigint)        AS avg_physical_io_reads -- 2017+
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan          AS p  ON p.plan_id = rs.plan_id
JOIN sys.query_store_query         AS q  ON q.query_id = p.query_id
JOIN sys.query_store_query_text    AS qt ON qt.query_text_id = q.query_text_id
WHERE (q.object_id IN (OBJECT_ID('dbo.OrdersSorted'), OBJECT_ID('dbo.CloseOldOrders'), OBJECT_ID('dbo.SalesByMonth'))
       OR qt.query_sql_text LIKE N'%OPTION (MAXDOP 4)%')
  AND qt.query_sql_text NOT LIKE N'%query[_]store%'
  AND rs.last_execution_time > DATEADD(MINUTE, -3, SYSDATETIMEOFFSET())     -- only the runs above
GROUP BY q.object_id, p.plan_id;
-- What to look for: OrdersSorted -> tempdb KB (spill); CloseOldOrders -> log KB;
-- SalesByMonth -> physical reads; the MAXDOP 4 query -> max_dop 4.
GO

-- D5. Compile cost: compiles, compile time, bind and optimize time, compile memory
SELECT TOP (10) q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       q.count_compiles,
       CAST(q.avg_compile_duration / 1000.0 AS decimal(10,2))  AS avg_compile_ms,
       CAST(q.avg_bind_duration / 1000.0 AS decimal(10,2))     AS avg_bind_ms,
       CAST(q.avg_optimize_duration / 1000.0 AS decimal(10,2)) AS avg_optimize_ms,
       q.max_compile_memory_kb,
       LEFT(qt.query_sql_text, 60) AS query_text
FROM sys.query_store_query      AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE qt.query_sql_text NOT LIKE N'%query[_]store%' AND qt.query_sql_text NOT LIKE N'%dm[_]exec%'
ORDER BY q.avg_compile_duration * q.count_compiles DESC;
GO

-- D6. Plan details stored for every plan
SELECT p.plan_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       p.compatibility_level, p.engine_version, p.is_trivial_plan, p.is_parallel_plan,
       p.is_forced_plan, p.plan_forcing_type_desc, p.count_compiles,
       CAST(p.avg_compile_duration / 1000.0 AS decimal(10,2)) AS avg_compile_ms,
       p.initial_compile_start_time, p.last_execution_time
FROM sys.query_store_plan  AS p
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id IN (OBJECT_ID('dbo.GetCustomerOrders'), OBJECT_ID('dbo.SalesByMonth'))
ORDER BY p.plan_id;
-- 2022+ adds plan_type_desc (Compiled Plan / Dispatcher Plan / Query Variant Plan) and
-- has_compile_replay_script (optimized plan forcing): see sections G and H.
GO

-- D7. One query's timeline: which plan ran in which interval (the regression from TEST 2)
SELECT rsi.start_time, rs.plan_id,
       CASE WHEN p.query_plan LIKE N'%Lookup="1"%' THEN 'seek + lookup' ELSE 'scan' END AS plan_shape,
       rs.count_executions,
       CAST(rs.avg_duration / 1000.0 AS decimal(10,2)) AS avg_ms,
       CAST(rs.avg_logical_io_reads AS bigint)         AS avg_reads,
       CAST(rs.avg_rowcount AS bigint)                 AS avg_rows
FROM sys.query_store_runtime_stats          AS rs
JOIN sys.query_store_runtime_stats_interval AS rsi ON rsi.runtime_stats_interval_id = rs.runtime_stats_interval_id
JOIN sys.query_store_plan                   AS p   ON p.plan_id = rs.plan_id
JOIN sys.query_store_query                  AS q   ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders') AND rs.execution_type = 0
ORDER BY rsi.start_time, rs.plan_id;
GO
