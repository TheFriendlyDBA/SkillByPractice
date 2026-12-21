/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION H: SQL SERVER TUNES ITSELF - AND KEEPS THE EVIDENCE IN QUERY STORE
Problem:  You cannot watch every query every night.
Solution: automatic tuning forces the last good plan (2017+); PSP (2022) and OPPO (2025) keep
          several plans for one query; feedback (2022+) learns memory, DOP and estimates and is
          saved in Query Store so it survives restarts and cache clears.

Run one section at a time.
H1 (TEST 4) needs a FRESH 01 setup: after a person unforces a plan, automatic tuning leaves
that query alone. H3/H5/H6 need 2022+, H4/H7 need 2025.
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- H1. TEST 4: AUTOMATIC TUNING (2017+, Enterprise / Developer)
-- Step 1: run 01 again, then turn it on:
ALTER DATABASE QueryStoreDemo SET AUTOMATIC_TUNING (FORCE_LAST_GOOD_PLAN = ON);
SELECT name, desired_state_desc, actual_state_desc, reason_desc
FROM sys.database_automatic_tuning_options;
GO
-- Step 2: run 03 (TEST 1, the good plan) and then 04 (TEST 2, the regression).
-- Step 3: read what SQL Server decided:
SELECT r.name, r.reason, r.score,
       JSON_VALUE(r.state, '$.currentValue')                    AS state,
       JSON_VALUE(r.state, '$.reason')                          AS state_reason,
       JSON_VALUE(r.details, '$.implementationDetails.script')  AS script,
       JSON_VALUE(r.details, '$.planForceDetails.queryId')      AS query_id,
       JSON_VALUE(r.details, '$.planForceDetails.regressedPlanId') AS bad_plan,
       JSON_VALUE(r.details, '$.planForceDetails.recommendedPlanId') AS good_plan,
       JSON_VALUE(r.details, '$.planForceDetails.regressedPlanExecutionCount') AS bad_plan_runs,
       r.valid_since, r.last_refresh
FROM sys.dm_db_tuning_recommendations AS r;
-- States you can see: Active (found, not applied), Verifying (forced, checking it helps),
-- Success, Reverted (forcing did not help, or a person unforced it: PlanUnforcedByUser), Expired.
SELECT p.query_id, p.plan_id, p.is_forced_plan, p.plan_forcing_type_desc   -- AUTO = automatic tuning
FROM sys.query_store_plan AS p WHERE p.is_forced_plan = 1;
-- Lab (VM05 2025, lab\run_H1.ps1): right after TEST 2 -> PR_3, "Average query CPU time changed
-- from 6.18ms to 379.42ms", score 98, state Verifying / LastGoodPlanForced, bad plan 241 (8 runs),
-- good plan 3 forced with plan_forcing_type_desc = AUTO. No person did anything.
GO
-- H2. Recommendations are written even when FORCE_LAST_GOOD_PLAN is OFF: read them and apply
-- the "script" column yourself. Turn it off again:
ALTER DATABASE QueryStoreDemo SET AUTOMATIC_TUNING (FORCE_LAST_GOOD_PLAN = OFF);
GO
-- Lab: turning it OFF does NOT unforce what it already forced - plan 3 stays forced (AUTO).
-- Unforce it yourself if you want it gone (the next sections need nothing forced):
SELECT p.query_id, p.plan_id, p.plan_forcing_type_desc FROM sys.query_store_plan AS p WHERE p.is_forced_plan = 1;
DECLARE @query_id bigint, @plan_id bigint;
SELECT TOP (1) @query_id = query_id, @plan_id = plan_id FROM sys.query_store_plan WHERE is_forced_plan = 1;
IF @query_id IS NOT NULL EXEC sys.sp_query_store_unforce_plan @query_id = @query_id, @plan_id = @plan_id;
SELECT COUNT(*) AS forced_plans_left FROM sys.query_store_plan WHERE is_forced_plan = 1;
GO

-- H3. PSP OPTIMIZATION (2022+, compatibility level 160+): one query, several plans by value range
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = ON;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
EXEC dbo.GetCustomerOrders @CustomerID = 40002;  -- 1 order
EXEC dbo.GetCustomerOrders @CustomerID = 600;    -- 20 orders
EXEC dbo.GetCustomerOrders @CustomerID = 1;      -- 200,000 orders
EXEC dbo.GetCustomerOrders @CustomerID = 601;
EXEC dbo.GetCustomerOrders @CustomerID = 1;
GO
-- The parent query, its dispatcher plan and one variant query per value range
SELECT v.parent_query_id, v.dispatcher_plan_id, v.query_variant_query_id,
       p.plan_id, p.plan_type_desc,
       CASE WHEN p.query_plan LIKE N'%Lookup="1"%' THEN 'seek + lookup' ELSE 'scan' END AS plan_shape,
       RIGHT(qt.query_sql_text, 60) AS end_of_variant_text      -- OPTION (PLAN PER VALUE(... predicate_range ...))
FROM sys.query_store_query_variant AS v
JOIN sys.query_store_plan       AS p  ON p.query_id = v.query_variant_query_id
JOIN sys.query_store_query      AS q  ON q.query_id = v.query_variant_query_id
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
ORDER BY p.plan_id;
GO
-- The boundaries live in the dispatcher plan: below LowBoundary rows = range 1, above HighBoundary = range 3
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT p.plan_id, p.plan_type_desc,
       d.n.value('@LowBoundary', 'float')  AS low_boundary_rows,
       d.n.value('@HighBoundary', 'float') AS high_boundary_rows,
       d.n.value('(StatisticsInfo/@Statistics)[1]', 'sysname') AS statistics_used
FROM sys.query_store_plan AS p
CROSS APPLY (SELECT TRY_CAST(p.query_plan AS xml) AS x) AS px
CROSS APPLY px.x.nodes('//Dispatcher/ParameterSensitivePredicate') AS d(n)
WHERE p.plan_type_desc = 'Dispatcher Plan';
GO
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF;
GO

-- H4. OPPO (2025, compatibility level 170): "WHERE col = @p OR @p IS NULL" gets one plan for NULL
-- (scan everything) and one for a value (seek). Before 2025 this pattern was a classic sniffing trap.
-- OPPO uses the same "multiplan" machinery as PSP. In our lab (2025 17.0.5065.9) the variants appeared
-- with PSP ON as well; the variant text then shows both predicate_range(...) and optional_predicate(...).
ALTER DATABASE SCOPED CONFIGURATION SET OPTIONAL_PARAMETER_OPTIMIZATION = ON;
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = ON;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
EXEC dbo.SearchOrders @CustomerID = 700;
EXEC dbo.SearchOrders @CustomerID = NULL;
EXEC dbo.SearchOrders @CustomerID = 701;
GO
SELECT v.parent_query_id, v.query_variant_query_id, p.plan_id, p.plan_type_desc,
       CASE WHEN p.query_plan LIKE N'%PhysicalOp="Index Seek"%' THEN 'seek' ELSE 'scan' END AS plan_shape,
       RIGHT(qt.query_sql_text, 90) AS end_of_variant_text
FROM sys.query_store_query_variant AS v
JOIN sys.query_store_plan       AS p  ON p.query_id = v.query_variant_query_id
JOIN sys.query_store_query      AS q  ON q.query_id = v.query_variant_query_id
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_query      AS pq ON pq.query_id = v.parent_query_id
WHERE pq.object_id = OBJECT_ID('dbo.SearchOrders');
GO
ALTER DATABASE SCOPED CONFIGURATION SET OPTIONAL_PARAMETER_OPTIMIZATION = OFF;
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF;
GO

-- H5. MEMORY GRANT FEEDBACK SAVED IN QUERY STORE (2022+: persistence + percentile)
-- OrdersSorted is compiled for a small customer (tiny grant), then runs for the big one (spills).
-- Feedback raises the grant; from 2022 it is saved in Query Store, so it survives a cache clear.
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = ON;
ALTER DATABASE SCOPED CONFIGURATION SET MEMORY_GRANT_FEEDBACK_PERSISTENCE = ON;
ALTER DATABASE SCOPED CONFIGURATION SET MEMORY_GRANT_FEEDBACK_PERCENTILE_GRANT = ON;
GO
EXEC sp_recompile N'dbo.OrdersSorted';
EXEC dbo.OrdersSorted @CustomerID = 600;
GO
DECLARE @i int = 1;
WHILE @i <= 5 BEGIN EXEC dbo.OrdersSorted @CustomerID = 1; SET @i += 1; END;   -- 5 runs for the big customer
GO
EXEC sys.sp_query_store_flush_db;
GO
SELECT pf.plan_feedback_id, pf.plan_id, pf.feature_desc, pf.state_desc, pf.feedback_data,
       pf.create_time, pf.last_updated_time
FROM sys.query_store_plan_feedback AS pf
JOIN sys.query_store_plan  AS p ON p.plan_id = pf.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.OrdersSorted');
GO
-- Proof it is persisted: clear the plan cache; the next run starts with the learned grant (no spill)
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
EXEC dbo.OrdersSorted @CustomerID = 1;
GO
-- Lab (VM05 2025): before feedback 1,024 KB memory + 45,568 KB tempdb spill per run;
-- after feedback 73,568 KB memory and 0 tempdb, also after CLEAR PROCEDURE_CACHE.
SELECT rs.runtime_stats_interval_id, rs.count_executions,
       CAST(rs.last_query_max_used_memory * 8 AS bigint) AS last_run_memory_kb,
       CAST(rs.avg_query_max_used_memory * 8 AS bigint) AS avg_memory_kb,
       CAST(rs.avg_tempdb_space_used * 8 AS bigint)     AS avg_tempdb_kb,
       CAST(rs.last_tempdb_space_used * 8 AS bigint)    AS last_run_tempdb_kb,
       rs.last_execution_time
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan  AS p ON p.plan_id = rs.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.OrdersSorted')
ORDER BY rs.last_execution_time;
GO

-- H6. DOP FEEDBACK and CE FEEDBACK (2022+, compat 160+; DOP feedback ON by default in 2025)
-- also land in sys.query_store_plan_feedback (feature_desc 'DOP Feedback', 'CE Feedback').
-- LAQ feedback (2025, optimized locking) too. Everything saved so far in this database:
SELECT pf.feature_desc, pf.state_desc, COUNT(*) AS plans
FROM sys.query_store_plan_feedback AS pf
GROUP BY pf.feature_desc, pf.state_desc;
GO

-- H7. REMOVE SAVED FEEDBACK (2025): sys.sp_query_store_remove_plan_feedback
-- Lab findings on 2025 17.0.5065.9 (the procedure is not documented on Learn yet):
--   * the first argument is a FEATURE id (1 CE, 2 Memory Grant, 3 DOP, 4 LAQ), not a plan_feedback_id
--   * a second argument (a plan) gives error 12469 "Removing feedback for a specific plan is not supported."
--   * features 1, 2 and 3 give error 12468 "Removing feedback for feature_id n is not supported."
--   * only feature 4 (LAQ feedback, optimized locking) was accepted
-- So to drop learned MEMORY GRANT feedback for one query, use what works on every version:
--   remove that plan (sp_query_store_remove_plan) or turn the feature off for the query/database.
DECLARE @feature int = 2;   -- Memory Grant Feedback
BEGIN TRY
    EXEC sys.sp_query_store_remove_plan_feedback @feature;
    SELECT 'accepted' AS result, @feature AS feature_id;
END TRY
BEGIN CATCH
    SELECT 'refused' AS result, @feature AS feature_id, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH;
GO
DECLARE @feature int = 4;   -- LAQ Feedback
BEGIN TRY
    EXEC sys.sp_query_store_remove_plan_feedback @feature;
    SELECT 'accepted' AS result, @feature AS feature_id;
END TRY
BEGIN CATCH
    SELECT 'refused' AS result, @feature AS feature_id, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH;
GO
-- The way that works: remove the OrdersSorted plan; its feedback row goes with it
DECLARE @plan_id bigint = (SELECT TOP (1) pf.plan_id
                           FROM sys.query_store_plan_feedback AS pf
                           JOIN sys.query_store_plan AS p ON p.plan_id = pf.plan_id
                           JOIN sys.query_store_query AS q ON q.query_id = p.query_id
                           WHERE q.object_id = OBJECT_ID('dbo.OrdersSorted'));
IF @plan_id IS NOT NULL EXEC sys.sp_query_store_remove_plan @plan_id = @plan_id;
SELECT COUNT(*) AS feedback_rows_left_for_OrdersSorted
FROM sys.query_store_plan_feedback AS pf
JOIN sys.query_store_plan AS p ON p.plan_id = pf.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.OrdersSorted');
GO
-- Back to the demo state
ALTER DATABASE SCOPED CONFIGURATION SET ROW_MODE_MEMORY_GRANT_FEEDBACK = OFF;
GO
