USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [dbo].[sp_Sessions]
     @spid                  INT = NULL
    ,@showThreadLevelDetail BIT = 0
    ,@showResourceGovernor  BIT = 0
/*
       Author: The Friendly DBA
       Created Date: 09/25/2017
       Updated: 12/21/2026 - one snapshot for all result sets, full blocking tree
                (level, chain, sessions blocked), task counts per session, thread detail
                shows running threads too, blockers and longest-running first.
       Updated: 12/22/2026 - new @showResourceGovernor option (default output unchanged).
       Purpose: Shows every open session connected to the SQL Server engine, with the same
                (and better) information as Microsoft's sp_who2, using DMVs.
                Kept lightweight on purpose so it does NOT hang on very busy servers:
                it does not fetch query plans. The Query_plan column holds a ready-to-run
                query that fetches the plan for one session when you need it.

        Result sets:
        1. Blocking tree (only when blocking is happening): lead blockers first, then the
           sessions they block, with blocking_level, blocking_chain and sessions_blocked.
        2. Sessions (or threads, with @showThreadLevelDetail = 1).
        3. Resource Governor (only with @showResourceGovernor = 1): each session's workload
           group and resource pool, their limits and queues, and rg_check, which says if the
           session is held back right now.

        Parameters:
        * @spid                  NULL = all user sessions; a number = only that session
        * @showThreadLevelDetail 0 = one row per session (default)
                                 1 = one row per task/thread of each session. Useful for
                                     parallelism or linked server problems.
        * @showResourceGovernor  0 = off (default)
                                 1 = adds the Resource Governor result set at the end.
                                     RESOURCE_SEMAPHORE waits also happen without Resource
                                     Governor: look at resource_governor_enabled and the pool.
                                     A CPU cap shows no wait on the session (its threads are just
                                     RUNNABLE), so when a pool has CAP_CPU_PERCENT below 100 the
                                     pool's CPU delay is measured for 1 second.

        Example:
                EXEC sp_Sessions
                EXEC sp_Sessions @spid = 52
                EXEC sp_Sessions @showThreadLevelDetail = 1
                EXEC sp_Sessions @spid = 52, @showThreadLevelDetail = 1
                EXEC sp_Sessions @showResourceGovernor = 1

        Needs: master.dbo.fn_GetSessionsActivity (01_fn_GetSessionsActivity.sql)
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
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED; -- never wait on msdb while reading job names

    SET @showThreadLevelDetail = ISNULL(@showThreadLevelDetail, 0);
    SET @showResourceGovernor  = ISNULL(@showResourceGovernor, 0);

    ---------------------------------------------------------------------------------------
    -- 1. One snapshot of the server. Every result set below is built from it, so the
    --    blocking tree and the session list always agree.
    ---------------------------------------------------------------------------------------
    SELECT a.*
    INTO #s
    FROM dbo.fn_GetSessionsActivity(NULL) AS a;

    -- a session asked for by number may be a system session (not in the list above)
    IF @spid IS NOT NULL AND NOT EXISTS (SELECT 1 FROM #s WHERE session_id = @spid)
        INSERT INTO #s
        SELECT a.* FROM dbo.fn_GetSessionsActivity(@spid) AS a;

    -- Requests queued by GROUP_MAX_REQUESTS have not started, so they are not in
    -- sys.dm_exec_requests: only their waiting task shows them. Read right after the sessions.
    CREATE TABLE #rgWaits (session_id INT NOT NULL, wait_type NVARCHAR(60) NOT NULL, wait_ms BIGINT NULL);
    IF @showResourceGovernor = 1
        INSERT INTO #rgWaits (session_id, wait_type, wait_ms)
        SELECT wt.session_id, wt.wait_type, wt.wait_duration_ms
        FROM sys.dm_os_waiting_tasks AS wt
        WHERE wt.session_id IS NOT NULL
          AND wt.wait_type = 'RESMGR_THROTTLED';

    SELECT t.session_id
          ,t.exec_context_id
          ,t.scheduler_id
          ,t.task_state
          ,t.task_address
    INTO #tasks
    FROM sys.dm_os_tasks AS t
    WHERE t.session_id IS NOT NULL;

    -- who blocks whom. Thread-level waits are read too: in a parallel query one thread
    -- can wait on a lock while the request itself shows no blocker.
    SELECT DISTINCT b.session_id, b.blocking_session_id
    INTO #blk
    FROM (
        SELECT session_id, blocking_session_id FROM #s
        UNION ALL
        SELECT wt.session_id, wt.blocking_session_id
        FROM sys.dm_os_waiting_tasks AS wt
        WHERE wt.session_id IS NOT NULL
    ) AS b
    WHERE b.blocking_session_id <> 0
      AND b.blocking_session_id <> b.session_id
      AND (b.session_id IN (SELECT session_id FROM #s));

    ---------------------------------------------------------------------------------------
    -- 2. Blocking tree (only when something is blocked)
    ---------------------------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM #blk)
    BEGIN
        ;WITH pairs AS (
            SELECT session_id, blocking_session_id FROM #blk
        ),
        heads AS (   -- blockers that are not blocked themselves
            SELECT DISTINCT p.blocking_session_id AS session_id
            FROM pairs AS p
            WHERE NOT EXISTS (SELECT 1 FROM pairs AS p2 WHERE p2.session_id = p.blocking_session_id)
        ),
        tree AS (
            SELECT h.session_id
                  ,0 AS blocking_level
                  ,CONVERT(varchar(4000), h.session_id) AS blocking_chain
            FROM heads AS h
            UNION ALL
            SELECT p.session_id
                  ,t.blocking_level + 1
                  ,CONVERT(varchar(4000), t.blocking_chain + ' > ' + CONVERT(varchar(11), p.session_id))
            FROM tree AS t
            INNER JOIN pairs AS p ON p.blocking_session_id = t.session_id
            WHERE t.blocking_level < 50          -- guard against a deadlock loop
        )
        SELECT CASE WHEN t.blocking_level = 0 THEN 'lead blocker' ELSE 'blocked' END AS blocking_role
              ,t.blocking_level
              ,t.blocking_chain
              ,(SELECT COUNT(*) FROM tree AS t2
                WHERE t2.blocking_chain LIKE t.blocking_chain + ' > %')         AS sessions_blocked
              ,CASE t.session_id                -- special values of blocking_session_id
                    WHEN -2 THEN 'orphaned distributed transaction'
                    WHEN -3 THEN 'deferred recovery transaction'
                    WHEN -4 THEN 'latch owner unknown'
                    WHEN -5 THEN 'blocker unknown (latch)'
               END                                                                 AS blocker_note
              ,s.*
        FROM tree AS t
        LEFT JOIN #s AS s ON s.session_id = t.session_id
        ORDER BY t.blocking_chain
        OPTION (MAXRECURSION 100);
    END;

    ---------------------------------------------------------------------------------------
    -- 3a. One row per session
    ---------------------------------------------------------------------------------------
    IF @showThreadLevelDetail = 0
    BEGIN
        SELECT s.ddhhmmss
              ,s.LastRequestStartTime
              ,s.session_id
              ,s.login_name
              ,s.[database]
              ,s.[status]
              ,s.command
              ,s.blocking_session_id
              ,s.wait_type
              ,s.wait_time
              ,s.wait_info
              ,s.last_wait_type
              ,s.percent_complete
              ,s.cpu_time
              ,s.reads
              ,s.writes
              ,s.logical_reads
              ,s.[GrantedQueryMemory(Kb)]
              ,s.transaction_isolation_level
              ,s.DBCCInputBuffer
              ,s.BatchText
              ,s.query_text
              ,s.[host_name]
              ,s.[program_name]
              ,s.resource_governor_workload_group
              ,s.max_dop
              ,s.effective_max_dop
              ,ISNULL(tk.tasks_total, 0)     AS tasks_total
              ,ISNULL(tk.tasks_running, 0)   AS tasks_running
              ,ISNULL(tk.tasks_runnable, 0)  AS tasks_runnable
              ,ISNULL(tk.tasks_suspended, 0) AS tasks_suspended
              ,s.is_user_process
              ,s.open_transaction_count
              ,s.last_request_start_time
              ,s.last_request_end_time
              ,s.row_count
              ,s.login_time
              ,s.[LoginDuration_dd:hh:mm:ss]
              ,s.Query_plan
              ,s.plan_handle
        FROM #s AS s
        LEFT JOIN (
            SELECT session_id
                  ,COUNT(*)                                       AS tasks_total
                  ,SUM(IIF(task_state = 'RUNNING',   1, 0))       AS tasks_running
                  ,SUM(IIF(task_state = 'RUNNABLE',  1, 0))       AS tasks_runnable
                  ,SUM(IIF(task_state = 'SUSPENDED', 1, 0))       AS tasks_suspended
            FROM #tasks
            GROUP BY session_id
        ) AS tk ON tk.session_id = s.session_id
        WHERE @spid IS NULL OR s.session_id = @spid
        ORDER BY
             -- blockers and blocked first, then running requests (oldest first), then idle
             CASE WHEN EXISTS (SELECT 1 FROM #blk AS b
                               WHERE s.session_id IN (b.session_id, b.blocking_session_id)) THEN 0
                  WHEN s.ddhhmmss IS NOT NULL THEN 1
                  ELSE 2 END
            ,CASE WHEN s.ddhhmmss IS NOT NULL THEN s.LastRequestStartTime END
            ,s.session_id;
    END
    ---------------------------------------------------------------------------------------
    -- 3b. One row per task/thread
    ---------------------------------------------------------------------------------------
    ELSE
    BEGIN
        SELECT s.ddhhmmss
              ,s.LastRequestStartTime
              ,s.session_id
              ,tk.exec_context_id
              ,tk.scheduler_id
              ,tk.task_state
              ,wt.wait_type                  AS thread_wait_type
              ,wt.wait_duration_ms           AS thread_wait_ms
              ,wt.blocking_session_id        AS thread_blocked_by
              ,wt.blocking_exec_context_id   AS thread_blocked_by_context
              ,wt.resource_description
              ,s.login_name
              ,s.[database]
              ,s.[status]
              ,s.command
              ,s.blocking_session_id
              ,s.wait_type
              ,s.wait_time
              ,s.wait_info
              ,s.last_wait_type
              ,s.percent_complete
              ,s.cpu_time
              ,s.reads
              ,s.writes
              ,s.logical_reads
              ,s.[GrantedQueryMemory(Kb)]
              ,s.transaction_isolation_level
              ,s.DBCCInputBuffer
              ,s.BatchText
              ,s.query_text
              ,s.[host_name]
              ,s.[program_name]
              ,s.resource_governor_workload_group
              ,s.max_dop
              ,s.effective_max_dop
              ,s.is_user_process
              ,s.open_transaction_count
              ,s.last_request_start_time
              ,s.last_request_end_time
              ,s.row_count
              ,s.login_time
              ,s.[LoginDuration_dd:hh:mm:ss]
              ,s.Query_plan
              ,s.plan_handle
        FROM #s AS s
        LEFT JOIN #tasks AS tk ON tk.session_id = s.session_id
        LEFT JOIN sys.dm_os_waiting_tasks AS wt ON wt.waiting_task_address = tk.task_address
        WHERE @spid IS NULL OR s.session_id = @spid
        ORDER BY
             CASE WHEN s.ddhhmmss IS NOT NULL THEN 0 ELSE 1 END
            ,s.session_id
            ,tk.exec_context_id;
    END;

    ---------------------------------------------------------------------------------------
    -- 4. Resource Governor: group, pool, limits and who is held back right now.
    --    Always the last result set, so the ones above keep their place.
    ---------------------------------------------------------------------------------------
    IF @showResourceGovernor = 1
    BEGIN
        -- CPU cap: RESOURCE_GOVERNOR_IDLE is only counted server-wide, never on a session.
        -- total_cpu_delayed_ms of the pool shows it, so take two readings 1 second apart.
        DECLARE @t0 DATETIME2(3), @cpuMs FLOAT;

        SELECT pool_id, total_cpu_usage_ms, total_cpu_delayed_ms
              ,CONVERT(DECIMAL(5,1), NULL) AS cpu_percent
              ,CONVERT(DECIMAL(5,1), NULL) AS delayed_percent
        INTO #pool
        FROM sys.dm_resource_governor_resource_pools
        WHERE cap_cpu_percent < 100;

        IF EXISTS (SELECT 1 FROM #pool)
        BEGIN
            SET @t0 = SYSDATETIME();
            WAITFOR DELAY '00:00:01';
            SELECT @cpuMs = DATEDIFF(MILLISECOND, @t0, SYSDATETIME()) * 1.0 * cpu_count FROM sys.dm_os_sys_info;

            UPDATE b
            SET cpu_percent     = IIF(d.used < 0 OR d.used > @cpuMs, NULL, 100.0 * d.used / @cpuMs)
               ,delayed_percent = IIF(d.used < 0 OR d.delayed < 0, NULL, ISNULL(100.0 * d.delayed / NULLIF(d.used + d.delayed, 0), 0))
            FROM #pool AS b
            INNER JOIN sys.dm_resource_governor_resource_pools AS p ON p.pool_id = b.pool_id
            CROSS APPLY (VALUES (CONVERT(FLOAT, p.total_cpu_usage_ms)   - b.total_cpu_usage_ms
                                ,CONVERT(FLOAT, p.total_cpu_delayed_ms) - b.total_cpu_delayed_ms)) AS d (used, delayed);
        END;

        SELECT s.session_id
              ,s.login_name
              ,s.[host_name]
              ,s.[program_name]
              ,s.resource_governor_workload_group      AS workload_group
              ,p.name                                  AS resource_pool
              ,CASE WHEN rg.wait_type = 'RESMGR_THROTTLED'   THEN 'Queued: GROUP_MAX_REQUESTS reached'
                    WHEN rg.wait_type = 'RESOURCE_SEMAPHORE' THEN 'Waiting for a memory grant'
                    WHEN cap.slowed = 1                      THEN 'Slowed by CAP_CPU_PERCENT'
                    WHEN s.command IS NULL                   THEN 'Idle'
                    ELSE 'No RG limit hit right now'
               END                                     AS rg_check
              ,rg.wait_type                            AS rg_wait_type
              ,rg.wait_ms                              AS rg_wait_ms
              ,s.[status]
              ,s.command
              ,s.cpu_time
              ,s.[GrantedQueryMemory(Kb)]
              ,s.effective_max_dop
              -- limits and queue of the workload group (0 = no limit)
              ,g.active_request_count                  AS group_active_requests
              ,g.queued_request_count                  AS group_queued_requests
              ,g.group_max_requests
              ,g.max_dop                               AS group_max_dop
              ,g.request_max_memory_grant_percent
              ,g.request_max_cpu_time_sec
              -- limits and memory queue of the resource pool
              ,p.memgrant_waiter_count                 AS pool_memgrant_waiters
              ,p.max_cpu_percent                       AS pool_max_cpu_percent
              ,p.cap_cpu_percent                       AS pool_cap_cpu_percent
              ,b.cpu_percent                           AS pool_cpu_percent_now      -- NULL = pool has no cap
              ,b.delayed_percent                       AS pool_cpu_delayed_percent  -- share of CPU time spent held back
              ,p.max_memory_percent                    AS pool_max_memory_percent
              ,p.max_iops_per_volume                   AS pool_max_iops_per_volume
              -- totals since the statistics were last reset: history, not this session alone
              ,g.total_queued_request_count            AS group_total_queued
              ,g.total_cpu_limit_violation_count       AS group_total_cpu_limit_violations
              ,g.total_reduced_memgrant_count          AS group_total_reduced_memgrants
              ,p.total_memgrant_timeout_count          AS pool_total_memgrant_timeouts
              ,p.out_of_memory_count                   AS pool_out_of_memory_count
              ,p.read_io_throttled_total               AS pool_total_read_io_throttled
              ,p.write_io_throttled_total              AS pool_total_write_io_throttled
              ,g.statistics_start_time                 AS group_totals_since
              ,p.statistics_start_time                 AS pool_totals_since
              ,(SELECT c.is_enabled FROM sys.resource_governor_configuration AS c)
                                                       AS resource_governor_enabled
              ,s.query_text
        FROM #s AS s
        LEFT JOIN sys.dm_resource_governor_workload_groups AS g ON g.name = s.resource_governor_workload_group
        LEFT JOIN sys.dm_resource_governor_resource_pools  AS p ON p.pool_id = g.pool_id
        -- a memory wait is on the request itself, in the same row as its grant; a queued
        -- request has no row yet (command is NULL), so its waiting task is used
        OUTER APPLY (
            SELECT TOP (1) x.wait_type, x.wait_ms
            FROM (
                SELECT 0 AS src, s.wait_type, CONVERT(bigint, s.wait_time) AS wait_ms
                UNION ALL
                SELECT 1, wt.wait_type, wt.wait_ms
                FROM #rgWaits AS wt
                WHERE wt.session_id = s.session_id
                  AND s.command IS NULL
            ) AS x
            WHERE x.wait_type IN ('RESMGR_THROTTLED', 'RESOURCE_SEMAPHORE')
            ORDER BY x.src, x.wait_ms DESC
        ) AS rg
        LEFT JOIN #pool AS b ON b.pool_id = p.pool_id
        -- slowed by the cap: the pool is held back and this session has a thread that wants CPU
        CROSS APPLY (VALUES (IIF(b.delayed_percent >= 10
                                 AND EXISTS (SELECT 1 FROM #tasks AS t
                                             WHERE t.session_id = s.session_id
                                               AND t.task_state IN ('RUNNABLE', 'RUNNING')), 1, 0))) AS cap (slowed)
        WHERE @spid IS NULL OR s.session_id = @spid
        ORDER BY
             -- held back first (longest wait first), then running, then idle
             CASE WHEN rg.wait_type IS NOT NULL OR cap.slowed = 1 THEN 0
                  WHEN s.command IS NOT NULL THEN 1
                  ELSE 2 END
            ,rg.wait_ms DESC
            ,s.session_id;
    END;
END;
GO
