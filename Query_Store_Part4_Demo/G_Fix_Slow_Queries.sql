/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION G: FIX A SLOW QUERY WITH QUERY STORE
Problem:  After TEST 2, dbo.GetCustomerOrders uses a scan plan (compiled for the big customer)
          and every normal customer is ~300x slower.
Symptoms: Regressed Queries report, two plans for one query, the newer one much slower.
Solution: force the good plan (2016+), or attach a hint without touching the code (2022+),
          or block a bad query (2025). Know how forcing fails and how to undo everything.

Needs: 01 + 03 + 04. Run one section at a time.
G3, G6-G8 need 2022+, G9 needs 2025.

GUI way to force (SSMS): Query Store > Regressed Queries (or Top Resource Consuming) > click the
query > in the plan chart click the dot of the good plan > "Force Plan" button > Yes.
"Unforce Plan" is next to it. Forced plans show a check mark in the chart.
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- G1. FORCE A PLAN (T-SQL). First: the query and its plans
SELECT q.query_id, p.plan_id, p.is_forced_plan,
       CASE WHEN p.query_plan LIKE N'%Lookup="1"%' THEN 'seek + lookup (good for normal customers)'
            ELSE 'scan (the regression)' END AS plan_shape,
       p.last_execution_time
FROM sys.query_store_query AS q
JOIN sys.query_store_plan  AS p ON p.query_id = q.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
ORDER BY p.plan_id;
GO
DECLARE @query_id bigint, @plan_id bigint;
SELECT TOP (1) @query_id = q.query_id, @plan_id = p.plan_id
FROM sys.query_store_query AS q
JOIN sys.query_store_plan  AS p ON p.query_id = q.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders') AND p.query_plan LIKE N'%Lookup="1"%'
ORDER BY p.plan_id;

EXEC sys.sp_query_store_force_plan @query_id = @query_id, @plan_id = @plan_id;
SELECT 'forced' AS step, @query_id AS query_id, @plan_id AS plan_id;
GO
-- Check it: is_forced_plan = 1, forcing type MANUAL (AUTO = automatic tuning, section H)
SELECT p.query_id, p.plan_id, p.is_forced_plan, p.plan_forcing_type_desc,
       p.force_failure_count, p.last_force_failure_reason_desc
FROM sys.query_store_plan AS p WHERE p.is_forced_plan = 1;
GO
-- Run it with the actual plan on (Ctrl+M): the SELECT operator shows "Use plan = True".
EXEC dbo.GetCustomerOrders @CustomerID = 500;   -- fast again: seek + lookup
EXEC dbo.GetCustomerOrders @CustomerID = 1;     -- the trade-off: the big customer now does 200,000 lookups
GO

-- G2. WHEN FORCING FAILS: the forced plan needs IX_Orders_CustomerID. Drop it.
DROP INDEX IX_Orders_CustomerID ON dbo.Orders;
GO
EXEC dbo.GetCustomerOrders @CustomerID = 501;   -- still runs (forcing falls back to a normal compile)
GO
SELECT p.query_id, p.plan_id, p.is_forced_plan, p.force_failure_count,
       p.last_force_failure_reason, p.last_force_failure_reason_desc
FROM sys.query_store_plan AS p WHERE p.is_forced_plan = 1;
-- Expected: force_failure_count 1+, reason NO_INDEX. The query works but is slow (no index at all).
-- Other reasons you may see: NO_PLAN, TIME_OUT, HINT_CONFLICT, SETOPT_CONFLICT, ONLINE_INDEX_BUILD,
-- DQ_NO_FORCING_SUPPORTED (distributed query), VIEW_COMPILE_FAILED, GENERAL_FAILURE.
GO
CREATE INDEX IX_Orders_CustomerID ON dbo.Orders (CustomerID);   -- put it back
GO
EXEC dbo.GetCustomerOrders @CustomerID = 502;   -- forcing works again
GO
SELECT p.plan_id, p.is_forced_plan, p.force_failure_count, p.last_force_failure_reason_desc,
       rs.execution_type_desc, rs.last_execution_time,
       CAST(rs.avg_duration / 1000.0 AS decimal(10,2)) AS avg_ms
FROM sys.query_store_plan AS p
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE p.query_id = (SELECT query_id FROM sys.query_store_plan WHERE is_forced_plan = 1)
  AND rs.last_execution_time > DATEADD(MINUTE, -5, SYSDATETIMEOFFSET())
ORDER BY rs.last_execution_time;
-- The failure count stays as history; the forced plan is used again after the index is back.
GO

-- G3. OPTIMIZED PLAN FORCING (2022+): SQL Server saves a "compile replay script" so forcing
-- does not have to search for the plan again (less compile time for complex queries).
-- The script is only saved for plans that were EXPENSIVE to compile (lab: about 400 ms and more):
SELECT TOP (5) p.plan_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       p.has_compile_replay_script,
       CAST(p.avg_compile_duration / 1000.0 AS decimal(10,0)) AS avg_compile_ms
FROM sys.query_store_plan AS p
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
ORDER BY p.has_compile_replay_script DESC, p.avg_compile_duration DESC;
SELECT name, value FROM sys.database_scoped_configurations WHERE name = N'OPTIMIZED_PLAN_FORCING';
GO
-- To switch it off: for the whole database
--   ALTER DATABASE SCOPED CONFIGURATION SET OPTIMIZED_PLAN_FORCING = OFF;
-- or for one query with the hint OPTION (USE HINT ('DISABLE_OPTIMIZED_PLAN_FORCING')),
-- or when forcing: EXEC sys.sp_query_store_force_plan ..., @disable_optimized_plan_forcing = 1;
-- (Lab note, 2025 17.0.5065.9: is_optimized_plan_forcing_disabled stayed 0 after that parameter.)
GO

-- G4. A FORCED PLAN TRAVELS WITH THE DATABASE: backup, restore as a copy, it is still forced.
-- (Also the way to study production Query Store data on a test server, section I.)
DECLARE @dir nvarchar(512) = CAST(SERVERPROPERTY('InstanceDefaultBackupPath') AS nvarchar(512));
DECLARE @data nvarchar(512) = CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(512));
DECLARE @log  nvarchar(512) = CAST(SERVERPROPERTY('InstanceDefaultLogPath') AS nvarchar(512));
DECLARE @file nvarchar(600) = @dir + N'\QueryStoreDemo_copy.bak';
DECLARE @dname sysname = (SELECT name FROM sys.database_files WHERE type = 0);
DECLARE @lname sysname = (SELECT name FROM sys.database_files WHERE type = 1);
BACKUP DATABASE QueryStoreDemo TO DISK = @file WITH COPY_ONLY, INIT, COMPRESSION;
DECLARE @mdf nvarchar(600) = @data + N'QueryStoreDemo_Copy.mdf';     -- the default paths end with '\'
DECLARE @ldf nvarchar(600) = @log  + N'QueryStoreDemo_Copy_log.ldf';
RESTORE DATABASE QueryStoreDemo_Copy FROM DISK = @file WITH REPLACE,
    MOVE @dname TO @mdf, MOVE @lname TO @ldf;
GO
SELECT 'copy' AS db, p.query_id, p.plan_id, p.is_forced_plan, p.plan_forcing_type_desc,
       (SELECT COUNT(*) FROM QueryStoreDemo_Copy.sys.query_store_query) AS queries_in_copy
FROM QueryStoreDemo_Copy.sys.query_store_plan AS p WHERE p.is_forced_plan = 1;
GO
DROP DATABASE QueryStoreDemo_Copy;
-- The backup file QueryStoreDemo_copy.bak stays in the default backup folder; delete it yourself.
GO

-- Undo: unforce (GUI: "Unforce Plan" button)
DECLARE @query_id bigint, @plan_id bigint;
SELECT @query_id = query_id, @plan_id = plan_id FROM sys.query_store_plan WHERE is_forced_plan = 1;
EXEC sys.sp_query_store_unforce_plan @query_id = @query_id, @plan_id = @plan_id;
SELECT COUNT(*) AS forced_plans_left FROM sys.query_store_plan WHERE is_forced_plan = 1;
GO

-- G5. CURSORS (2019+): plans of STATIC and FAST_FORWARD cursors can be forced too
DECLARE @id int;
DECLARE c CURSOR LOCAL STATIC FOR
    SELECT TOP (3) OrderID FROM dbo.Orders WHERE CustomerID = 900 ORDER BY OrderID;
OPEN c; FETCH NEXT FROM c INTO @id; CLOSE c; DEALLOCATE c;
GO
DECLARE @query_id bigint, @plan_id bigint;
SELECT TOP (1) @query_id = q.query_id, @plan_id = p.plan_id
FROM sys.query_store_query AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
WHERE qt.query_sql_text LIKE N'%WHERE CustomerID = 900 ORDER BY OrderID%'
  AND qt.query_sql_text NOT LIKE N'%query[_]store%'
ORDER BY p.plan_id;
EXEC sys.sp_query_store_force_plan @query_id = @query_id, @plan_id = @plan_id;
SELECT 'cursor plan forced' AS step, @query_id AS query_id, @plan_id AS plan_id;
EXEC sys.sp_query_store_unforce_plan @query_id = @query_id, @plan_id = @plan_id;
GO

-- G6. QUERY STORE HINTS (2022+): attach query hints without changing the code
-- (a) OPTION (RECOMPILE) on the parameter-sensitive query: every call gets a plan for its own value
DECLARE @query_id bigint = (SELECT TOP (1) query_id FROM sys.query_store_query
                            WHERE object_id = OBJECT_ID('dbo.GetCustomerOrders') ORDER BY query_id);
EXEC sys.sp_query_store_set_hints @query_id = @query_id, @query_hints = N'OPTION (RECOMPILE)';
GO
EXEC dbo.GetCustomerOrders @CustomerID = 503;   -- seek + lookup
EXEC dbo.GetCustomerOrders @CustomerID = 1;     -- scan
GO
-- (b) Several hints at once: allow DOP 2 (the database says 1) and use the 2019 (150) optimizer model
DECLARE @query_id bigint = (SELECT TOP (1) query_id FROM sys.query_store_query
                            WHERE object_id = OBJECT_ID('dbo.SalesByMonth'));
EXEC sys.sp_query_store_set_hints @query_id = @query_id,
     @query_hints = N'OPTION (MAXDOP 2, USE HINT (''QUERY_OPTIMIZER_COMPATIBILITY_LEVEL_150''))';
GO
EXEC dbo.SalesByMonth @Year = 2025;
GO
-- (c) A hint on an ad-hoc query (the sp_executesql query from C0)
DECLARE @query_id bigint = (SELECT TOP (1) q.query_id FROM sys.query_store_query AS q
                            JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
                            WHERE qt.query_sql_text LIKE N'(@min decimal(10,2))SELECT COUNT(*) FROM dbo.Orders WHERE Amount > @min%');
IF @query_id IS NOT NULL
    EXEC sys.sp_query_store_set_hints @query_id = @query_id, @query_hints = N'OPTION (MAXDOP 1)';
GO
SELECT h.query_hint_id, h.query_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       h.query_hint_text, h.last_query_hint_failure_reason_desc, h.query_hint_failure_count, h.source_desc
FROM sys.query_store_query_hints AS h
JOIN sys.query_store_query       AS q ON q.query_id = h.query_id;
GO
-- Did the hint work? compatibility_level shows the DATABASE level (170); the plan XML shows the
-- optimizer model the hint asked for (150), and the run-time numbers show DOP 2:
SELECT p.plan_id, p.compatibility_level,
       TRY_CAST(p.query_plan AS xml).value('declare default element namespace "http://schemas.microsoft.com/sqlserver/2004/07/showplan";
             (//StmtSimple/@CardinalityEstimationModelVersion)[1]', 'int') AS optimizer_model_in_plan,
       (SELECT MAX(rs.max_dop) FROM sys.query_store_runtime_stats AS rs WHERE rs.plan_id = p.plan_id) AS max_dop,
       p.last_compile_start_time
FROM sys.query_store_plan AS p JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.SalesByMonth') ORDER BY p.plan_id;
GO

-- G7. HINTS THAT ARE NOT ALLOWED, AND A HINT THAT FAILS
-- Not allowed as Query Store hints (Microsoft docs): table hints (INDEX, FORCESEEK, NOLOCK...),
-- OPTIMIZE FOR (@p = value), MAXRECURSION, USE PLAN, DISABLE_DEFERRED_COMPILATION_TV,
-- DISABLE_TSQL_SCALAR_UDF_INLINING. Table hints are refused at once (error 12455):
EXEC dbo.CreditUsage @CustomerID = 51;          -- make sure the query is in Query Store
GO
DECLARE @query_id bigint = (SELECT TOP (1) query_id FROM sys.query_store_query
                            WHERE object_id = OBJECT_ID('dbo.CreditUsage'));
BEGIN TRY
    EXEC sys.sp_query_store_set_hints @query_id = @query_id,
         @query_hints = N'OPTION (TABLE HINT (c, INDEX (PK_Customers)))';
END TRY
BEGIN CATCH
    SELECT 'refused' AS step, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH;
GO
-- A hint that is accepted but makes a plan impossible. HASH JOIN needs an equality (=) join;
-- this query joins on ">" only. Result: the query still runs WITHOUT the hint, and the failure is recorded.
SELECT COUNT(*) AS n FROM dbo.Customers AS a JOIN dbo.Customers AS b ON b.CreditLimit > a.CreditLimit WHERE a.CustomerID = 5;
GO
DECLARE @query_id bigint = (SELECT TOP (1) q.query_id FROM sys.query_store_query AS q
                            JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
                            WHERE qt.query_sql_text LIKE N'SELECT COUNT(*) AS n FROM dbo.Customers AS a JOIN%');
EXEC sys.sp_query_store_set_hints @query_id = @query_id, @query_hints = N'OPTION (HASH JOIN)';
GO
SELECT COUNT(*) AS n FROM dbo.Customers AS a JOIN dbo.Customers AS b ON b.CreditLimit > a.CreditLimit WHERE a.CustomerID = 5;
GO
SELECT h.query_id, h.query_hint_text, h.last_query_hint_failure_reason, h.last_query_hint_failure_reason_desc,
       h.query_hint_failure_count
FROM sys.query_store_query_hints AS h
WHERE h.query_hint_text = N'OPTION (HASH JOIN)';
-- Expected: failure 8622 = NO_PLAN, count 1; the query still returned its result.
GO

-- G8. HINT + FORCED PLAN on the same query: SQL Server refuses (error 12458, lab 2025):
-- "Query Store can't force a plan for it while it has hints". Pick one: clear the hint, or don't force.
DECLARE @query_id bigint, @plan_id bigint;
SELECT TOP (1) @query_id = q.query_id, @plan_id = p.plan_id
FROM sys.query_store_query AS q JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders') AND p.query_plan LIKE N'%Lookup="1"%'
ORDER BY p.plan_id;
BEGIN TRY
    EXEC sys.sp_query_store_force_plan @query_id = @query_id, @plan_id = @plan_id;   -- RECOMPILE hint from G6 is still set
END TRY
BEGIN CATCH
    SELECT 'refused' AS step, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH;
GO
-- G9. ABORT_QUERY_EXECUTION (2025): block a query you know is bad.
-- Hints belong to ONE query_id. CustomerReport has two: one from the app (ARITHABORT OFF) and one
-- from SSMS (ARITHABORT ON), see A5. Block every query_id of the procedure, or the other one still runs.
SELECT q.query_id, q.context_settings_id,
       CASE WHEN CAST(cs.set_options AS int) & 4096 = 4096 THEN 'ON (SSMS)' ELSE 'OFF (app)' END AS arithabort
FROM sys.query_store_query AS q
JOIN sys.query_context_settings AS cs ON cs.context_settings_id = q.context_settings_id
WHERE q.object_id = OBJECT_ID('dbo.CustomerReport');
DECLARE @query_id bigint;
DECLARE b CURSOR LOCAL FAST_FORWARD FOR
    SELECT query_id FROM sys.query_store_query WHERE object_id = OBJECT_ID('dbo.CustomerReport');
OPEN b; FETCH NEXT FROM b INTO @query_id;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC sys.sp_query_store_set_hints @query_id = @query_id,
         @query_hints = N'OPTION (USE HINT (''ABORT_QUERY_EXECUTION''))';
    FETCH NEXT FROM b INTO @query_id;
END
CLOSE b; DEALLOCATE b;
GO
BEGIN TRY
    EXEC dbo.CustomerReport @CustomerID = 1;
END TRY
BEGIN CATCH
    SELECT 'blocked' AS step, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;   -- 8778
END CATCH;
GO
SELECT rs.execution_type_desc, rs.count_executions, rs.last_execution_time
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.CustomerReport')
ORDER BY rs.last_execution_time DESC;
GO

-- G10. CLEAN UP: clear hints, unforce, reset numbers, remove a plan or a query, clear everything
DECLARE @query_id bigint;
DECLARE h CURSOR LOCAL FAST_FORWARD FOR SELECT query_id FROM sys.query_store_query_hints;
OPEN h; FETCH NEXT FROM h INTO @query_id;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC sys.sp_query_store_clear_hints @query_id = @query_id;     -- 2022+
    FETCH NEXT FROM h INTO @query_id;
END
CLOSE h; DEALLOCATE h;
GO
DECLARE @query_id bigint, @plan_id bigint;
SELECT @query_id = query_id, @plan_id = plan_id FROM sys.query_store_plan WHERE is_forced_plan = 1;
IF @plan_id IS NOT NULL EXEC sys.sp_query_store_unforce_plan @query_id = @query_id, @plan_id = @plan_id;
GO
-- Reset the numbers of one plan (keeps the plan): e.g. after a fix, to measure from zero
DECLARE @plan_id bigint = (SELECT TOP (1) p.plan_id FROM sys.query_store_plan AS p
                           JOIN sys.query_store_query AS q ON q.query_id = p.query_id
                           WHERE q.object_id = OBJECT_ID('dbo.SalesByMonth') ORDER BY p.plan_id);
EXEC sys.sp_query_store_reset_exec_stats @plan_id = @plan_id;
SELECT 'after reset' AS step, @plan_id AS plan_id,
       (SELECT COUNT(*) FROM sys.query_store_runtime_stats WHERE plan_id = @plan_id) AS stats_rows;
GO
-- Remove one plan, or one query with all its plans and numbers
DECLARE @plan_id bigint = (SELECT TOP (1) p.plan_id FROM sys.query_store_plan AS p
                           JOIN sys.query_store_query AS q ON q.query_id = p.query_id
                           WHERE q.object_id = OBJECT_ID('dbo.CreditUsage'));
EXEC sys.sp_query_store_remove_plan @plan_id = @plan_id;
DECLARE @query_id bigint = (SELECT TOP (1) query_id FROM sys.query_store_query WHERE object_id = OBJECT_ID('dbo.CreditUsage'));
IF @query_id IS NOT NULL EXEC sys.sp_query_store_remove_query @query_id = @query_id;
SELECT 'CreditUsage left in Query Store' AS step, COUNT(*) AS queries
FROM sys.query_store_query WHERE object_id = OBJECT_ID('dbo.CreditUsage');
GO
-- Everything (all queries, plans, numbers, hints, forced plans): only when you really mean it
-- ALTER DATABASE QueryStoreDemo SET QUERY_STORE CLEAR ALL;
