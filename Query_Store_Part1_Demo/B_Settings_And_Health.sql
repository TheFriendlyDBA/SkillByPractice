/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION B: SETTINGS AND HEALTH
Problem:  Query Store is only as good as its settings. Wrong settings = it captures too much,
          too little, fills up and silently goes READ_ONLY (stops recording) right when you need it.
Symptoms: reports show nothing recent; actual_state_desc = READ_ONLY; readonly_reason <> 0.
Solution: know every option, check health on every database, and fix READ_ONLY quickly.

Uses its own small database QS_SettingsLab (created and dropped here), so the main demo
database keeps its data. Run one section at a time. B4 needs 2019+, B12 shows 2016-2019 and 2022+.
GUI: right-click the database > Properties > Query Store page shows every option in this file.
*****************************************************************************************/

USE master;
GO
IF DB_ID('QS_SettingsLab') IS NOT NULL
BEGIN
    ALTER DATABASE QS_SettingsLab SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE QS_SettingsLab;
END
GO
CREATE DATABASE QS_SettingsLab;
ALTER DATABASE QS_SettingsLab SET RECOVERY SIMPLE;
GO
USE QS_SettingsLab;
GO
-- A small table: group 1 has half the rows (skew), every other group has 1 row
CREATE TABLE dbo.T (id int NOT NULL PRIMARY KEY, grp int NOT NULL, pad char(100) NOT NULL DEFAULT 'x');
WITH n AS (SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS i
           FROM sys.all_columns AS a CROSS JOIN sys.all_columns AS b)
INSERT dbo.T (id, grp) SELECT i, CASE WHEN i <= 50000 THEN 1 ELSE i END FROM n;
CREATE INDEX IX_T_grp ON dbo.T (grp);
GO
CREATE OR ALTER PROCEDURE dbo.GetByGroup @grp int AS
SET NOCOUNT ON;
SELECT id, pad FROM dbo.T WHERE grp = @grp;
GO
-- Workload used by B3/B4: 200 different one-off queries, one query run 25 times, one run 50 times.
-- The joins stop SQL Server from auto-parameterizing the literals, so each one-off query is new.
-- The variable names (@one_off, @busy) mark the queries: Query Store strips comments at the end.
CREATE OR ALTER PROCEDURE dbo.RunWorkload AS
SET NOCOUNT ON;
DECLARE @i int = 1, @sql nvarchar(400);
WHILE @i <= 200
BEGIN
    SET @sql = N'DECLARE @one_off int; SELECT TOP (1) @one_off = t.id FROM dbo.T AS t JOIN dbo.T AS t2 ON t2.id = t.id WHERE t.id = '
             + CAST(@i AS nvarchar(10)) + N';';
    EXEC (@sql);
    SET @i += 1;
END
SET @i = 1;
WHILE @i <= 50
BEGIN
    EXEC (N'DECLARE @busy int; SELECT @busy = COUNT(*) FROM dbo.T AS t JOIN dbo.T AS t2 ON t2.id = t.id WHERE t.grp = 1;');
    IF @i <= 25
        EXEC (N'DECLARE @medium int; SELECT @medium = COUNT(*) FROM dbo.T AS t JOIN dbo.T AS t2 ON t2.id = t.id WHERE t.grp = 2;');
    SET @i += 1;
END
GO

-- B1. Turn it on and set every option (T-SQL). Same as the Properties > Query Store page.
ALTER DATABASE QS_SettingsLab SET QUERY_STORE = ON;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE
(
    OPERATION_MODE              = READ_WRITE,  -- READ_WRITE records; READ_ONLY keeps old data, records nothing new
    QUERY_CAPTURE_MODE          = ALL,         -- ALL | AUTO | NONE | CUSTOM (2019+)
    DATA_FLUSH_INTERVAL_SECONDS = 60,          -- memory -> disk (default 900)
    INTERVAL_LENGTH_MINUTES     = 1,           -- 1, 5, 10, 15, 30, 60 (default) or 1440
    MAX_STORAGE_SIZE_MB         = 100,         -- default 100 (2016/2017), 1000 (2019+)
    SIZE_BASED_CLEANUP_MODE     = AUTO,        -- AUTO = delete oldest when 90% full, back to 80%
    CLEANUP_POLICY              = (STALE_QUERY_THRESHOLD_DAYS = 30),  -- keep 30 days
    MAX_PLANS_PER_QUERY         = 200,         -- default 200
    WAIT_STATS_CAPTURE_MODE     = ON           -- 2017+
);
GO
SELECT actual_state_desc, desired_state_desc, readonly_reason, query_capture_mode_desc,
       flush_interval_seconds, interval_length_minutes, max_storage_size_mb, current_storage_size_mb,
       size_based_cleanup_mode_desc, stale_query_threshold_days, max_plans_per_query, wait_stats_capture_mode_desc
FROM sys.database_query_store_options;
GO

-- B3. Capture modes ALL / AUTO / NONE: the same workload, how many queries does each mode keep?
-- (CLEAR empties Query Store for this database; never do that on a real server without a reason.)
ALTER DATABASE QS_SettingsLab SET QUERY_STORE CLEAR;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE (QUERY_CAPTURE_MODE = ALL);
GO
EXEC dbo.RunWorkload;
GO
SELECT 'ALL' AS capture_mode,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@one[_]off%' THEN 1 ELSE 0 END) AS one_off_queries_kept,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@medium%'  THEN 1 ELSE 0 END) AS query_run_25_times_kept,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@busy%'    THEN 1 ELSE 0 END) AS query_run_50_times_kept
FROM sys.query_store_query AS q JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE q.object_id = 0                                   -- ad-hoc only, not the statements inside dbo.RunWorkload
  AND qt.query_sql_text NOT LIKE N'%query[_]store%';     -- and not this query itself (capture ALL keeps it too)
GO
ALTER DATABASE QS_SettingsLab SET QUERY_STORE CLEAR;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE (QUERY_CAPTURE_MODE = AUTO);
GO
EXEC dbo.RunWorkload;
GO
SELECT 'AUTO' AS capture_mode,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@one[_]off%' THEN 1 ELSE 0 END) AS one_off_queries_kept,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@medium%'  THEN 1 ELSE 0 END) AS query_run_25_times_kept,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@busy%'    THEN 1 ELSE 0 END) AS query_run_50_times_kept
FROM sys.query_store_query AS q JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE q.object_id = 0                                   -- ad-hoc only, not the statements inside dbo.RunWorkload
  AND qt.query_sql_text NOT LIKE N'%query[_]store%';     -- and not this query itself (capture ALL keeps it too)
GO
-- NONE: nothing NEW is captured, but queries already in Query Store keep getting their numbers.
-- Keep what AUTO captured, switch to NONE, run again:
ALTER DATABASE QS_SettingsLab SET QUERY_STORE (QUERY_CAPTURE_MODE = NONE);
GO
EXEC dbo.RunWorkload;
EXEC dbo.GetByGroup @grp = 7;    -- a brand-new query: will NOT be captured
GO
SELECT 'NONE' AS capture_mode, LEFT(qt.query_sql_text, 60) AS query_text,
       SUM(rs.count_executions) AS executions_recorded
FROM sys.query_store_query AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE q.object_id = 0 OR q.object_id = OBJECT_ID('dbo.GetByGroup')
GROUP BY qt.query_sql_text;
-- Expected: the queries AUTO kept keep counting (run 1 + run 2); GetByGroup is not there.
GO

-- B4. CUSTOM capture policy (2019+): you choose the thresholds. A query is captured when it passes
-- ANY of them inside the evaluation window (STALE_CAPTURE_POLICY_THRESHOLD).
ALTER DATABASE QS_SettingsLab SET QUERY_STORE CLEAR;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE
(
    QUERY_CAPTURE_MODE = CUSTOM,
    QUERY_CAPTURE_POLICY =
    (
        STALE_CAPTURE_POLICY_THRESHOLD = 1 HOURS,  -- evaluation window (default 1 day)
        EXECUTION_COUNT                = 20,       -- run at least 20 times (default 30)
        TOTAL_COMPILE_CPU_TIME_MS      = 1000,     -- or 1 s of compile CPU in total (default 1000)
        TOTAL_EXECUTION_CPU_TIME_MS    = 100       -- or 100 ms of CPU in total (default 100)
    )
);
GO
EXEC dbo.RunWorkload;
GO
SELECT 'CUSTOM' AS capture_mode,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@one[_]off%' THEN 1 ELSE 0 END) AS one_off_queries_kept,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@medium%'  THEN 1 ELSE 0 END) AS query_run_25_times_kept,
       SUM(CASE WHEN qt.query_sql_text LIKE N'%@busy%'    THEN 1 ELSE 0 END) AS query_run_50_times_kept
FROM sys.query_store_query AS q JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE q.object_id = 0                                   -- ad-hoc only, not the statements inside dbo.RunWorkload
  AND qt.query_sql_text NOT LIKE N'%query[_]store%';     -- and not this query itself (capture ALL keeps it too)
SELECT query_capture_mode_desc, capture_policy_execution_count, capture_policy_total_compile_cpu_time_ms,
       capture_policy_total_execution_cpu_time_ms, capture_policy_stale_threshold_hours
FROM sys.database_query_store_options;
GO

-- B5/B6. Size limit: Query Store goes READ_ONLY by itself when it is full and cleanup is OFF.
-- Tiny limit (1 MB), no cleanup, capture ALL, then fill it with thousands of different queries.
ALTER DATABASE QS_SettingsLab SET QUERY_STORE CLEAR;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE
    (QUERY_CAPTURE_MODE = ALL, MAX_STORAGE_SIZE_MB = 1, SIZE_BASED_CLEANUP_MODE = OFF);
GO
DECLARE @i int = 1, @sql nvarchar(400);
WHILE @i <= 3000
BEGIN
    SET @sql = N'DECLARE @fill int; SELECT TOP (1) @fill = t.id FROM dbo.T AS t JOIN dbo.T AS t2 ON t2.id = t.id WHERE t.id = '
             + CAST(@i AS nvarchar(10)) + N';';
    EXEC (@sql);
    SET @i += 1;
END
GO
EXEC sys.sp_query_store_flush_db;       -- the size check runs when data is written
GO
SELECT actual_state_desc, desired_state_desc, readonly_reason,
       CASE readonly_reason
            WHEN 0      THEN 'not read-only'
            WHEN 1      THEN 'database is read-only'
            WHEN 2      THEN 'database is in single-user mode'
            WHEN 4      THEN 'database is in emergency mode'
            WHEN 8      THEN 'secondary replica'
            WHEN 65536  THEN 'reached MAX_STORAGE_SIZE_MB'
            WHEN 131072 THEN 'too many different statements (internal memory limit)'
            WHEN 262144 THEN 'in-memory data waiting to be written'
            WHEN 524288 THEN 'database reached its disk size limit'
            ELSE 'see sys.database_query_store_options docs' END AS reason,
       current_storage_size_mb, max_storage_size_mb
FROM sys.database_query_store_options;
-- Expected: actual READ_ONLY, desired READ_WRITE, readonly_reason 65536.
GO
-- The fix: make room (bigger limit, cleanup on), then ask for READ_WRITE again.
ALTER DATABASE QS_SettingsLab SET QUERY_STORE
    (MAX_STORAGE_SIZE_MB = 100, SIZE_BASED_CLEANUP_MODE = AUTO);
ALTER DATABASE QS_SettingsLab SET QUERY_STORE (OPERATION_MODE = READ_WRITE);
GO
SELECT actual_state_desc, readonly_reason, current_storage_size_mb, max_storage_size_mb
FROM sys.database_query_store_options;
GO

-- B7. Stale query threshold: queries not run for N days are deleted by the time-based cleanup.
-- (Nothing to wait for in a demo: the setting is CLEANUP_POLICY = (STALE_QUERY_THRESHOLD_DAYS = n).)

-- B8. MAX_PLANS_PER_QUERY: after the limit, new plans of that query are not stored.
ALTER DATABASE QS_SettingsLab SET QUERY_STORE CLEAR;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE (MAX_PLANS_PER_QUERY = 1);
GO
EXEC dbo.GetByGroup @grp = 60000;                    -- 1 row: seek plan
EXEC sp_recompile N'dbo.GetByGroup';
EXEC dbo.GetByGroup @grp = 1;                        -- 50,000 rows: scan plan, a second plan
GO
SELECT q.query_id, COUNT(p.plan_id) AS plans_stored, MAX(p.plan_id) AS last_plan_id
FROM sys.query_store_query AS q JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetByGroup')
GROUP BY q.query_id;
-- Proof that a second plan really ran: the plan cache has the scan plan, Query Store does not.
SELECT 'plan cache' AS source,
       CASE WHEN qp.query_plan.exist('declare namespace s="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
            //s:RelOp[@PhysicalOp="Clustered Index Scan"]') = 1 THEN 'scan' ELSE 'seek' END AS plan_shape
FROM sys.dm_exec_procedure_stats AS ps CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle) AS qp
WHERE ps.object_id = OBJECT_ID('dbo.GetByGroup') AND ps.database_id = DB_ID()
UNION ALL
SELECT 'Query Store', CASE WHEN p.query_plan LIKE N'%Clustered Index Scan%' THEN 'scan' ELSE 'seek' END
FROM sys.query_store_plan AS p JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetByGroup');
-- Expected: 1 plan stored (seek); the scan plan that ran is not in Query Store. Set it back:
ALTER DATABASE QS_SettingsLab SET QUERY_STORE (MAX_PLANS_PER_QUERY = 200);
GO

-- B9. Turn it off. OFF keeps the data (turn it back on and it is all there).
-- OFF (FORCED) stops it at once without waiting for background work (newer builds only).
ALTER DATABASE QS_SettingsLab SET QUERY_STORE = OFF;
SELECT 'after OFF' AS step, actual_state_desc, (SELECT COUNT(*) FROM sys.query_store_query) AS queries_still_there
FROM sys.database_query_store_options;
GO
ALTER DATABASE QS_SettingsLab SET QUERY_STORE = ON;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE = OFF (FORCED);
SELECT 'after OFF (FORCED)' AS step, actual_state_desc FROM sys.database_query_store_options;
GO

-- B10. Startup: Query Store loads its data when the database starts.
-- Before 2019, queries could wait for it (QDS_LOADDB) unless trace flag 7752 was on;
-- from 2019 that behaviour is the default (asynchronous load). Trace flag 7745 skips the
-- final flush at shutdown (faster shutdown, may lose the last minutes). See the trace flag video.
SELECT wait_type, waiting_tasks_count, wait_time_ms
FROM sys.dm_os_wait_stats WHERE wait_type LIKE N'QDS%' AND waiting_tasks_count > 0
ORDER BY wait_time_ms DESC;
GO

-- B11. Health of EVERY database on the server in one result
DECLARE @sql nvarchar(max) = N'';
SELECT @sql += N'UNION ALL SELECT ' + QUOTENAME(name, '''') + N' AS database_name, actual_state_desc, desired_state_desc,
       readonly_reason, query_capture_mode_desc, current_storage_size_mb, max_storage_size_mb,
       CAST(100.0 * current_storage_size_mb / NULLIF(max_storage_size_mb, 0) AS decimal(5,1)) AS pct_used,
       size_based_cleanup_mode_desc, stale_query_threshold_days, interval_length_minutes
FROM ' + QUOTENAME(name) + N'.sys.database_query_store_options
'
FROM sys.databases WHERE is_query_store_on = 1 AND state = 0 AND HAS_DBACCESS(name) = 1;
SET @sql = STUFF(@sql, 1, 10, N'') + N'ORDER BY pct_used DESC;';
EXEC (@sql);
-- Look for: actual <> desired, readonly_reason <> 0, pct_used above 90, capture ALL on a busy server.
GO

-- B12. Permissions. Reading Query Store: VIEW DATABASE STATE (2016-2019) or
-- VIEW DATABASE PERFORMANCE STATE (2022+, less power). Forcing a plan: ALTER on the database.
USE QS_SettingsLab;
ALTER DATABASE QS_SettingsLab SET QUERY_STORE = ON;
GO
CREATE USER qs_reader WITHOUT LOGIN;              -- a test user, no password, no login
GO
EXECUTE AS USER = 'qs_reader';
BEGIN TRY SELECT COUNT(*) AS queries_seen FROM sys.query_store_query; END TRY
BEGIN CATCH SELECT 'no permission yet' AS step, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message; END CATCH;
REVERT;
GO
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 16
     EXEC (N'GRANT VIEW DATABASE PERFORMANCE STATE TO qs_reader;');
ELSE EXEC (N'GRANT VIEW DATABASE STATE TO qs_reader;');
GO
EXECUTE AS USER = 'qs_reader';
SELECT 'reader can read' AS step, COUNT(*) AS queries_seen FROM sys.query_store_query;
BEGIN TRY EXEC sys.sp_query_store_force_plan @query_id = 1, @plan_id = 1; END TRY
BEGIN CATCH SELECT 'reader cannot force' AS step, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message; END CATCH;
REVERT;
GO

-- Clean up the settings lab database
USE master;
ALTER DATABASE QS_SettingsLab SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
DROP DATABASE QS_SettingsLab;
GO

/* ===== Recommended settings for a real server (from Microsoft's best practices) =====
ALTER DATABASE [YourDatabase] SET QUERY_STORE = ON;
ALTER DATABASE [YourDatabase] SET QUERY_STORE
(
    OPERATION_MODE = READ_WRITE,
    QUERY_CAPTURE_MODE = AUTO,              -- or CUSTOM (2019+) to tune what is kept
    INTERVAL_LENGTH_MINUTES = 60,           -- 15 if you need finer detail
    DATA_FLUSH_INTERVAL_SECONDS = 900,
    MAX_STORAGE_SIZE_MB = 2048,             -- size to keep about 30 days of your workload
    SIZE_BASED_CLEANUP_MODE = AUTO,
    CLEANUP_POLICY = (STALE_QUERY_THRESHOLD_DAYS = 30),
    MAX_PLANS_PER_QUERY = 200,
    WAIT_STATS_CAPTURE_MODE = ON
);
*/
