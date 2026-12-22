USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF OBJECT_ID('dbo.fn_GetTempdbUsage', 'TF') IS NOT NULL DROP FUNCTION [dbo].[fn_GetTempdbUsage];
GO

CREATE OR ALTER FUNCTION [dbo].[fn_GetTempdbUsage] (@spid INT = NULL)
/*
       Author: The Friendly DBA
       Created Date: 12/21/2026
       Updated: 12/22/2026 - a dropped large #temp table no longer counts in user_objects_mb (deferred drop);
                new space_is_estimate flag for batches that drop temp tables while running.
       Purpose: Shows WHO is using tempdb and HOW MUCH, one row per session:
                * user objects     - #temp tables and table variables
                * internal objects - sorts, hash spills, spools, worktables, static cursors
                * running request  - part of the above used by the query running right now
                * tempdb log       - log used by the session's open transaction in tempdb
                * snapshot seconds - age of the session's snapshot transaction; an old one
                                     keeps the version store from being cleaned up
                Space in MB = allocated pages minus deallocated (and deferred-drop) pages, for finished tasks
                (sys.dm_db_session_space_usage) plus running tasks (sys.dm_db_task_space_usage).
                The version store is not owned by any session: see sp_Tempdb for it.
                deferred_drop_mb = space of #temp tables this session dropped; tempdb frees it in the
                background within seconds, so it is a running total, not space held now.
                space_is_estimate = 1: the session's running batch creates and drops temp tables. Drops
                inside a running batch are not fully reported by SQL Server (2017-2025), so the MB can be
                too high until the batch ends. Compare with tempdb's own totals in sp_Tempdb.

        Parameters:
        * @spid  NULL = every session that uses tempdb now; a number = only that session

        Example:
                SELECT * FROM master.dbo.fn_GetTempdbUsage(NULL) ORDER BY tempdb_mb DESC
                SELECT * FROM master.dbo.fn_GetTempdbUsage(52)
                SELECT TOP (5) session_id, login_name, tempdb_mb, query_text
                FROM master.dbo.fn_GetTempdbUsage(NULL) ORDER BY internal_objects_mb DESC

        Needs: master.dbo.fn_GetSessionsActivity (Sessions\01_fn_GetSessionsActivity.sql)
        Permission: VIEW SERVER STATE (SQL 2022+: VIEW SERVER PERFORMANCE STATE)
        Supported version: SQL Server 2017 and higher
        Tested on: SQL Server 2017 CU31 + KB5136062 (14.0.3580.5), 2019 CU32, 2022 CU28, 2025 CU11 (12/2026)

    **************************************************************************************************
    This code is free to download and use for personal, educational, and internal
    corporate purposes, provided that this header is preserved. Redistribution or sale,
    in whole or in part, is prohibited without the author's express written consent.
    ©2025 | The Friendly DBA
    **************************************************************************************************
*/
RETURNS TABLE
AS
RETURN
(
    WITH finished AS (          -- tasks that already ended in the session
        SELECT session_id
              ,SUM(user_objects_alloc_page_count)            AS ua
              ,SUM(user_objects_dealloc_page_count)          AS ud
              ,SUM(internal_objects_alloc_page_count)        AS ia
              ,SUM(internal_objects_dealloc_page_count)      AS id
              ,SUM(user_objects_deferred_dealloc_page_count) AS udd
        FROM sys.dm_db_session_space_usage
        GROUP BY session_id
    ),
    running AS (                -- tasks running right now (all threads of a parallel query)
        SELECT session_id
              ,SUM(user_objects_alloc_page_count)            AS ua
              ,SUM(user_objects_dealloc_page_count)          AS ud
              ,SUM(internal_objects_alloc_page_count)        AS ia
              ,SUM(internal_objects_dealloc_page_count)      AS id
        FROM sys.dm_db_task_space_usage
        WHERE session_id IS NOT NULL
        GROUP BY session_id
    ),
    tlog AS (                   -- tempdb log used by open transactions
        SELECT st.session_id
              ,SUM(dt.database_transaction_log_bytes_used)     AS used_bytes
              ,SUM(dt.database_transaction_log_bytes_reserved) AS reserved_bytes
        FROM sys.dm_tran_session_transactions AS st
        INNER JOIN sys.dm_tran_database_transactions AS dt ON dt.transaction_id = st.transaction_id
        WHERE dt.database_id = 2
        GROUP BY st.session_id
    ),
    snap AS (                   -- transactions that keep row versions alive
        SELECT session_id, MAX(elapsed_time_seconds) AS secs
        FROM sys.dm_tran_active_snapshot_database_transactions
        GROUP BY session_id
    )
    SELECT s.session_id
          ,s.login_name
          ,s.[host_name]
          ,COALESCE(a.[program_name], s.[program_name])                 AS [program_name]
          ,DB_NAME(s.database_id)                                       AS [database]
          ,s.[status]
          ,a.command
          ,CONVERT(decimal(18,2), (n.user_pages + n.internal_pages) / 128.0) AS tempdb_mb
          ,CONVERT(decimal(18,2), n.user_pages / 128.0)                 AS user_objects_mb
          ,CONVERT(decimal(18,2), n.internal_pages / 128.0)             AS internal_objects_mb
          ,CONVERT(decimal(18,2), n.running_pages / 128.0)              AS running_request_mb
          -- 1 = the running batch dropped temp tables: SQL Server does not report those drops
          -- for running tasks (no deferred-drop column), so the MB above can include dropped tables
          ,CONVERT(bit, IIF(ISNULL(r.ud, 0) > 0, 1, 0))                AS space_is_estimate
          ,CONVERT(decimal(18,2), (ISNULL(f.ua, 0) + ISNULL(r.ua, 0)) / 128.0) AS user_objects_allocated_total_mb
          ,CONVERT(decimal(18,2), (ISNULL(f.ia, 0) + ISNULL(r.ia, 0)) / 128.0) AS internal_objects_allocated_total_mb
          ,CONVERT(decimal(18,2), ISNULL(f.udd, 0) / 128.0)             AS deferred_drop_mb
          ,CONVERT(decimal(18,2), ISNULL(l.used_bytes, 0) / 1048576.0)  AS tempdb_log_used_mb
          ,CONVERT(decimal(18,2), ISNULL(l.reserved_bytes, 0) / 1048576.0) AS tempdb_log_reserved_mb
          ,sn.secs                                                      AS snapshot_transaction_seconds
          ,s.open_transaction_count
          ,a.ddhhmmss
          ,a.wait_type
          ,a.wait_info
          ,a.query_text
          ,a.BatchText
          ,s.login_time
          ,s.last_request_start_time
          ,s.last_request_end_time
    FROM sys.dm_exec_sessions AS s
    LEFT JOIN finished AS f ON f.session_id = s.session_id
    LEFT JOIN running  AS r ON r.session_id = s.session_id
    LEFT JOIN tlog     AS l ON l.session_id = s.session_id
    LEFT JOIN snap     AS sn ON sn.session_id = s.session_id
    LEFT JOIN dbo.fn_GetSessionsActivity(@spid) AS a ON a.session_id = s.session_id
    CROSS APPLY (VALUES (
         -- pages held now; a session can free pages another task made, so never below 0.
         -- A dropped large #temp table is freed in the background (deferred drop): its pages are
         -- counted in udd, never in ud, so subtract both or the dropped table still shows here.
         IIF(ISNULL(f.ua, 0) + ISNULL(r.ua, 0) - ISNULL(f.ud, 0) - ISNULL(r.ud, 0) - ISNULL(f.udd, 0) < 0, 0,
             ISNULL(f.ua, 0) + ISNULL(r.ua, 0) - ISNULL(f.ud, 0) - ISNULL(r.ud, 0) - ISNULL(f.udd, 0))
        ,IIF(ISNULL(f.ia, 0) + ISNULL(r.ia, 0) - ISNULL(f.id, 0) - ISNULL(r.id, 0) < 0, 0,
             ISNULL(f.ia, 0) + ISNULL(r.ia, 0) - ISNULL(f.id, 0) - ISNULL(r.id, 0))
        ,IIF(ISNULL(r.ua, 0) + ISNULL(r.ia, 0) - ISNULL(r.ud, 0) - ISNULL(r.id, 0) < 0, 0,
             ISNULL(r.ua, 0) + ISNULL(r.ia, 0) - ISNULL(r.ud, 0) - ISNULL(r.id, 0))
    )) AS n (user_pages, internal_pages, running_pages)
    WHERE (@spid IS NULL
           AND (n.user_pages > 0 OR n.internal_pages > 0 OR n.running_pages > 0
                OR l.session_id IS NOT NULL OR sn.session_id IS NOT NULL))
       OR s.session_id = @spid
);
GO
