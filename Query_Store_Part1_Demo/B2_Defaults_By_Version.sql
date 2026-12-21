/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION B2: WHAT DOES MY VERSION GIVE ME? Run the SAME file on every version and compare.
Creates and drops a small database (QS_VersionCheck). Works on SQL Server 2016 and later.
*****************************************************************************************/

USE master;
GO
IF DB_ID('QS_VersionCheck') IS NOT NULL DROP DATABASE QS_VersionCheck;
CREATE DATABASE QS_VersionCheck;
GO

-- 1. Defaults for a NEW database (inherited from model): OFF before 2022, ON from 2022
SELECT CAST(SERVERPROPERTY('ProductVersion') AS varchar(20)) AS version,
       CAST(SERVERPROPERTY('Edition') AS varchar(40))        AS edition,
       actual_state_desc       AS new_db_query_store,
       query_capture_mode_desc AS default_capture,
       max_storage_size_mb     AS default_max_mb,
       interval_length_minutes AS default_interval_min,
       flush_interval_seconds  AS default_flush_s,
       max_plans_per_query     AS default_max_plans,
       stale_query_threshold_days AS default_keep_days
FROM QS_VersionCheck.sys.database_query_store_options;
GO

-- 2. Which features exist on THIS version (each row: the object or column that brings it)
SELECT v.since, v.feature,
       CASE WHEN (v.obj IS NOT NULL AND OBJECT_ID(v.obj) IS NOT NULL)
              OR (v.col IS NOT NULL AND COL_LENGTH(v.tab, v.col) IS NOT NULL)
            THEN 'yes' ELSE '-' END AS on_this_server
FROM (VALUES
  ('2016', 'Query Store, plan forcing',                     'sys.sp_query_store_force_plan', NULL, NULL),
  ('2016', 'Remove query / plan, reset stats, flush',       'sys.sp_query_store_remove_query', NULL, NULL),
  ('2016', 'Find a query by its text (function)',           'sys.fn_stmt_sql_handle_from_sql_stmt', NULL, NULL),
  ('2017', 'Wait stats per query',                          'sys.query_store_wait_stats', NULL, NULL),
  ('2017', 'Automatic tuning (FORCE_LAST_GOOD_PLAN)',       'sys.dm_db_tuning_recommendations', NULL, NULL),
  ('2017', 'tempdb and log bytes per query',                NULL, 'sys.query_store_runtime_stats', 'avg_tempdb_space_used'),
  ('2019', 'Capture mode CUSTOM (capture policy)',          NULL, 'sys.database_query_store_options', 'capture_policy_execution_count'),
  ('2019', 'Last actual plan (LAST_QUERY_PLAN_STATS)',      'sys.dm_exec_query_plan_stats', NULL, NULL),
  ('2022', 'Query Store hints',                             'sys.sp_query_store_set_hints', NULL, NULL),
  ('2022', 'PSP / OPPO query variants',                     'sys.query_store_query_variant', NULL, NULL),
  ('2022', 'Optimized plan forcing (replay script)',        NULL, 'sys.query_store_plan', 'has_compile_replay_script'),
  ('2022', 'Feedback saved in Query Store (memory, DOP, CE)', 'sys.query_store_plan_feedback', NULL, NULL),
  ('2022', 'Query Store for secondary replicas (2025: GA)', 'sys.query_store_replicas', NULL, NULL),
  ('2025', 'Remove saved feedback for a plan',              'sys.sp_query_store_remove_plan_feedback', NULL, NULL)
) AS v(since, feature, obj, tab, col)
ORDER BY v.since, v.feature;
GO

-- 3. Does this build accept OFF (FORCED)?
BEGIN TRY
    EXEC (N'ALTER DATABASE QS_VersionCheck SET QUERY_STORE = ON;
            ALTER DATABASE QS_VersionCheck SET QUERY_STORE = OFF (FORCED);');
    SELECT 'OFF (FORCED)' AS test, 'supported' AS result;
END TRY
BEGIN CATCH
    SELECT 'OFF (FORCED)' AS test, CONCAT('not supported: error ', ERROR_NUMBER()) AS result;
END CATCH;
GO

DROP DATABASE QS_VersionCheck;
GO
