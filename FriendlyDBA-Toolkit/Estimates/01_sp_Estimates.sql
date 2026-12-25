USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [dbo].[sp_Estimates]
     @spid          INT     = NULL
    ,@sampleSeconds TINYINT = 2
/*
       Author: The Friendly DBA
       Created Date: 12/24/2026
       Purpose: Shows how far every running backup, restore and index rebuild is, how much
                time is left and when it should finish. Also lists paused resumable index
                operations, which wait until somebody resumes them.

        Why it is needed: sys.dm_exec_requests.percent_complete works for backups, restores and
        resumable rebuilds, but always shows 0 for a normal ALTER INDEX ... REBUILD. For those,
        this procedure compares the rows already read with the rows in the index, and measures
        the speed over a short sample. It also measures resumable rebuilds: after a RESUME,
        SQL Server's own estimated_completion_time is far too low.

        One row per operation: the estimate first, then the columns of sp_Sessions with the same
        names and order (without Query_plan and plan_handle). Main columns:
        * operation_status       RUNNING, BLOCKED or PAUSED
        * target_database        the database being backed up, restored or rebuilt
        * percent_complete       NULL = SQL Server gives no progress for it (see note)
        * time_left_ddhhmmss     dd:hh:mm:ss, an estimate at the current speed
        * estimated_finish_time  server time
        * running_for_ddhhmmss   dd:hh:mm:ss since the whole batch started. In a job that handles
                                 many databases or indexes this is longer than this operation.
        * note                   anything to know before you trust the numbers
        * rows_...               only for normal rebuilds, where the estimate comes from row counts
        * next_step              for a paused operation: the command that resumes it
        * [database]             the session's own database, often master for a restore

        For the query plan of a session: EXEC sp_Sessions @spid = <session_id>

        Parameters:
        * @spid           NULL = all sessions and paused operations; a number = only that session
        * @sampleSeconds  Seconds to measure the speed of index rebuilds (default 2, max 30).
                          Only waits when a rebuild is running. 0 = no wait, so no time left
                          for them.

        Example:
                EXEC sp_Estimates
                EXEC sp_Estimates @spid = 52
                EXEC sp_Estimates @sampleSeconds = 10    -- steadier estimate

        Good to know:
        * ALTER INDEX ALL builds one index after another: the numbers are for the current index.
        * REORGANIZE reports progress in big steps, so its time left is not shown.
        * It only reads DMVs and catalog views. It changes nothing.

        Needs: master.dbo.fn_GetSessionsActivity (Sessions/01_fn_GetSessionsActivity.sql)
        Permission: VIEW SERVER STATE (SQL 2022+: VIEW SERVER PERFORMANCE STATE). Table names and
                    paused operations are shown only for databases the caller can open.
        Supported version: SQL Server 2017 and higher. Normal rebuilds need lightweight query
                    profiling: on by default from SQL 2019; on SQL 2017 trace flag 7412.
        Tested on: SQL Server 2017 (14.0.3580.5), 2019 (15.0.4430.1), 2022 (16.0.4235.2 and
                   16.0.4325.4), 2025 (17.0.5065.9) (12/2026)

    **************************************************************************************************
    This code is free to download and use for personal, educational, and internal
    corporate purposes, provided that this header is preserved. Redistribution or sale,
    in whole or in part, is prohibited without the author's express written consent.
    ©2026 | The Friendly DBA
    **************************************************************************************************
*/
AS
BEGIN
    SET NOCOUNT ON;
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
    SET LOCK_TIMEOUT 2000;      -- a rebuild locks metadata: give up on a name, never hang

    SET @sampleSeconds = IIF(ISNULL(@sampleSeconds, 2) > 30, 30, ISNULL(@sampleSeconds, 2));

    IF OBJECT_ID('dbo.fn_GetSessionsActivity') IS NULL
    BEGIN
        RAISERROR('sp_Estimates needs master.dbo.fn_GetSessionsActivity. Run Sessions/01_fn_GetSessionsActivity.sql first.', 16, 1);
        RETURN;
    END;

    DECLARE @sql NVARCHAR(MAX), @delay CHAR(8), @found INT;

    ---------------------------------------------------------------------------------------
    -- 1. Running operations
    ---------------------------------------------------------------------------------------
    SELECT r.session_id
          ,r.request_id
          ,r.command
          ,r.database_id
          ,r.start_time
          ,r.percent_complete
          ,r.estimated_completion_time
          -- parallel threads can wait on their own session, and -4/-5 are short latch waits: not blocked
          ,IIF(r.blocking_session_id IN (r.session_id, -4, -5), 0, r.blocking_session_id) AS blocking_session_id
          ,r.sql_handle
          ,x.stmt
          ,CASE WHEN r.command LIKE 'BACKUP%' OR r.command LIKE 'RESTORE%'     THEN r.command
                WHEN r.command = 'DBCC'                                        THEN 'INDEX REORGANIZE'
                WHEN r.command = 'CREATE INDEX'                                THEN 'CREATE INDEX'
                WHEN r.command = 'ALTER TABLE'                                 THEN 'TABLE REBUILD'
                ELSE 'INDEX REBUILD'
           END                                    AS operation
          ,CONVERT(SYSNAME, NULL)                 AS target_schema
          ,CONVERT(SYSNAME, NULL)                 AS target_object
    INTO #op
    FROM sys.dm_exec_requests AS r
    OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) AS st
    CROSS APPLY (VALUES (
         SUBSTRING(st.[text], (r.statement_start_offset / 2) + 1,
                   ((CASE r.statement_end_offset WHEN -1 THEN DATALENGTH(st.[text])
                          ELSE r.statement_end_offset END - r.statement_start_offset) / 2) + 1)
    )) AS x (stmt)
    WHERE r.session_id <> @@SPID
      AND (@spid IS NULL OR r.session_id = @spid)
      AND (   r.command LIKE 'BACKUP%'
           OR r.command LIKE 'RESTORE%'
           OR r.command = 'CREATE INDEX'
           OR (r.command = 'ALTER INDEX' AND ISNULL(x.stmt, '') NOT LIKE '%REORGANIZE%')
           OR (r.command = 'DBCC'        AND (x.stmt LIKE '%REORGANIZE%' OR x.stmt LIKE '%INDEXDEFRAG%'))
           OR (r.command = 'ALTER TABLE' AND x.stmt LIKE '%REBUILD%'));

    -- the same session details as sp_Sessions, from the same toolkit function
    SELECT a.*
    INTO #s
    FROM (SELECT DISTINCT session_id FROM #op) AS o
    CROSS APPLY dbo.fn_GetSessionsActivity(o.session_id) AS a;

    SELECT t.session_id
          ,COUNT(*)                                       AS tasks_total
          ,SUM(IIF(t.task_state = 'RUNNING',   1, 0))     AS tasks_running
          ,SUM(IIF(t.task_state = 'RUNNABLE',  1, 0))     AS tasks_runnable
          ,SUM(IIF(t.task_state = 'SUSPENDED', 1, 0))     AS tasks_suspended
    INTO #tasks
    FROM sys.dm_os_tasks AS t
    WHERE t.session_id IN (SELECT session_id FROM #op)
    GROUP BY t.session_id;

    ---------------------------------------------------------------------------------------
    -- 2. The real target. A RESTORE runs from master, so its database_id is not the database
    --    being restored: the lock on that database is.
    ---------------------------------------------------------------------------------------
    SELECT l.request_session_id AS session_id
          ,l.resource_type
          ,l.resource_database_id
          ,l.resource_associated_entity_id
          ,MAX(CASE l.request_mode WHEN 'Sch-M' THEN 3 WHEN 'X' THEN 3 WHEN 'S' THEN 2 ELSE 1 END) AS strength
    INTO #lock
    FROM sys.dm_tran_locks AS l
    WHERE l.request_session_id IN (SELECT session_id FROM #op)
      AND l.resource_type IN ('DATABASE', 'OBJECT')
    GROUP BY l.request_session_id, l.resource_type, l.resource_database_id, l.resource_associated_entity_id;

    UPDATE o
    SET database_id = d.resource_database_id
    FROM #op AS o
    CROSS APPLY (
        SELECT TOP (1) l.resource_database_id
        FROM #lock AS l
        WHERE l.session_id = o.session_id
          AND l.resource_type = 'DATABASE'
        ORDER BY l.strength DESC, IIF(l.resource_database_id = o.database_id, 1, 0)
    ) AS d
    WHERE o.operation LIKE 'RESTORE%';

    ---------------------------------------------------------------------------------------
    -- 3. Databases this login can read. An AG secondary that refuses connections is skipped.
    --    So is a closed AUTO_CLOSE database: HAS_DBACCESS() would start it up. CASE makes sure
    --    it is only called for open databases.
    ---------------------------------------------------------------------------------------
    SELECT d.database_id, d.name
    INTO #db
    FROM sys.databases AS d
    WHERE CASE WHEN d.[state] <> 0                                          THEN 0
               WHEN d.is_auto_close_on = 1 AND d.is_cleanly_shutdown = 1    THEN 0
               WHEN @spid IS NOT NULL
                AND d.database_id NOT IN (SELECT o.database_id FROM #op AS o) THEN 0
               ELSE HAS_DBACCESS(d.name) END = 1;

    -- the replica settings come from the Windows cluster (slow on a busy server), so they are
    -- only read when this server really holds a secondary
    IF EXISTS (SELECT 1 FROM #db WHERE sys.fn_hadr_is_primary_replica(name) = 0)
        DELETE b
        FROM #db AS b
        INNER JOIN sys.databases AS d             ON d.database_id = b.database_id
        INNER JOIN sys.availability_replicas AS ar ON ar.replica_id = d.replica_id
        WHERE sys.fn_hadr_is_primary_replica(b.name) = 0
          AND ar.secondary_role_allow_connections <> 2;

    -- Table names. NOLOCK on the catalog, because OBJECT_NAME() would wait for the rebuild.
    SET @sql = NULL;
    SELECT @sql = STRING_AGG(CONVERT(NVARCHAR(MAX), N'
        UPDATE o SET target_schema = n.sch, target_object = n.obj
        FROM #op AS o
        CROSS APPLY (
            SELECT TOP (1) s.name COLLATE DATABASE_DEFAULT AS sch, ob.name COLLATE DATABASE_DEFAULT AS obj
            FROM #lock AS l
            INNER JOIN ' + QUOTENAME(d.name) + N'.sys.objects AS ob WITH (NOLOCK) ON ob.object_id = l.resource_associated_entity_id
            INNER JOIN ' + QUOTENAME(d.name) + N'.sys.schemas AS s WITH (NOLOCK) ON s.schema_id = ob.schema_id
            WHERE l.session_id = o.session_id
              AND l.resource_type = ''OBJECT''
              AND l.resource_database_id = o.database_id
              AND ob.type IN (''U'', ''V'')
            ORDER BY l.strength DESC
        ) AS n
        WHERE o.database_id = ' + CONVERT(NVARCHAR(11), d.database_id) + N';'), N'')
    FROM #db AS d
    WHERE d.database_id IN (SELECT database_id FROM #op
                            WHERE operation NOT LIKE 'BACKUP%' AND operation NOT LIKE 'RESTORE%');

    IF @sql IS NOT NULL
    BEGIN TRY
        EXEC sys.sp_executesql @sql;
    END TRY
    BEGIN CATCH
        PRINT 'Some table names could not be read: ' + ERROR_MESSAGE();
    END CATCH;

    ---------------------------------------------------------------------------------------
    -- 4. Normal rebuilds: rows done, read twice to measure the speed.
    --    Work = rows read by the scan, plus rows leaving the sort when the build sorts.
    --    Only plans that insert into an index count: a build can first run a statistics query
    --    (StatMan) in the same session, which is not part of the copy.
    --    Total = estimate of the top operator (scan estimates are per thread or per range).
    ---------------------------------------------------------------------------------------
    CREATE TABLE #rows (sample TINYINT, session_id INT, request_id INT, sql_handle VARBINARY(64)
                       ,rows_done FLOAT, rows_total FLOAT, taken DATETIME2(3));

    DECLARE @read NVARCHAR(MAX) = N'
        INSERT INTO #rows (sample, session_id, request_id, sql_handle, rows_done, rows_total, taken)
        SELECT @n, n.session_id, n.request_id, n.sql_handle
              ,SUM(CASE WHEN n.op = ''Sort'' OR n.node_id = n.scan_node THEN n.done ELSE 0 END)
              ,MAX(CASE WHEN n.node_id = n.top_node THEN n.est END)
                 * (1 + MAX(IIF(n.op = ''Sort'', 1, 0)))
              ,SYSDATETIME()
        FROM (
            SELECT p.session_id, p.request_id, p.node_id
                  ,MAX(p.sql_handle)                            AS sql_handle
                  ,MAX(p.physical_operator_name)                AS op
                  ,SUM(CONVERT(FLOAT, p.row_count))             AS done
                  ,MAX(CONVERT(FLOAT, p.estimate_row_count))    AS est
                  ,MIN(p.node_id) OVER (PARTITION BY p.session_id, p.request_id) AS top_node
                  ,MAX(CASE WHEN MAX(p.physical_operator_name) LIKE ''%Scan%''
                             AND MAX(p.physical_operator_name) <> ''Constant Scan'' THEN p.node_id END)
                       OVER (PARTITION BY p.session_id, p.request_id)            AS scan_node
            FROM sys.dm_exec_query_profiles AS p
            WHERE p.session_id IN (SELECT o.session_id FROM #op AS o
                                   WHERE o.percent_complete = 0
                                     AND o.operation IN (''INDEX REBUILD'', ''CREATE INDEX'', ''TABLE REBUILD''))
            GROUP BY p.session_id, p.request_id, p.node_id
        ) AS n
        GROUP BY n.session_id, n.request_id, n.sql_handle
        HAVING MAX(IIF(n.op LIKE ''%Insert%'', 1, 0)) = 1;';

    -- Resumable rebuilds report percent_complete, but estimated_completion_time divides the whole
    -- percent by the time since the last RESUME. So the speed of the percent is measured as well.
    CREATE TABLE #pct (session_id INT, request_id INT, pct1 FLOAT, taken1 DATETIME2(3), pct_per_second FLOAT);

    IF EXISTS (SELECT 1 FROM #op WHERE operation IN ('INDEX REBUILD', 'CREATE INDEX', 'TABLE REBUILD'))
    BEGIN
        EXEC sys.sp_executesql @read, N'@n TINYINT', @n = 1;

        INSERT INTO #pct (session_id, request_id, pct1, taken1)
        SELECT r.session_id, r.request_id, r.percent_complete, SYSDATETIME()
        FROM #op AS o
        INNER JOIN sys.dm_exec_requests AS r ON r.session_id = o.session_id AND r.request_id = o.request_id
                                            AND r.start_time = o.start_time
        WHERE o.percent_complete > 0
          AND r.percent_complete > 0
          AND o.operation IN ('INDEX REBUILD', 'CREATE INDEX', 'TABLE REBUILD');

        IF @sampleSeconds > 0 AND (EXISTS (SELECT 1 FROM #rows) OR EXISTS (SELECT 1 FROM #pct))
        BEGIN
            SET @delay = CONVERT(CHAR(8), DATEADD(SECOND, @sampleSeconds, 0), 108);
            WAITFOR DELAY @delay;
            EXEC sys.sp_executesql @read, N'@n TINYINT', @n = 2;

            -- a lower percent than before = the next index has started: no speed
            UPDATE p
            SET pct_per_second = CASE WHEN r.percent_complete > p.pct1
                                      THEN (r.percent_complete - p.pct1) * 1000.0
                                           / NULLIF(DATEDIFF(MILLISECOND, p.taken1, SYSDATETIME()), 0) END
            FROM #pct AS p
            INNER JOIN sys.dm_exec_requests AS r ON r.session_id = p.session_id AND r.request_id = p.request_id;

            UPDATE o
            SET percent_complete = r.percent_complete
            FROM #op AS o
            INNER JOIN #pct AS p                  ON p.session_id = o.session_id AND p.request_id = o.request_id
            INNER JOIN sys.dm_exec_requests AS r ON r.session_id = o.session_id AND r.request_id = o.request_id
            WHERE r.percent_complete > 0;

            -- finished while we were measuring
            DELETE o
            FROM #op AS o
            WHERE NOT EXISTS (SELECT 1 FROM sys.dm_exec_requests AS r
                              WHERE r.session_id = o.session_id AND r.request_id = o.request_id
                                AND r.start_time = o.start_time);
        END;
    END;

    ---------------------------------------------------------------------------------------
    -- 5. Paused resumable index operations in every readable database
    ---------------------------------------------------------------------------------------
    CREATE TABLE #paused (database_name SYSNAME, object_id INT, schema_name SYSNAME NULL, object_name SYSNAME NULL, index_name SYSNAME
                         ,percent_complete FLOAT, start_time DATETIME, last_pause_time DATETIME
                         ,run_minutes INT, sql_text NVARCHAR(MAX));

    IF @spid IS NULL
    BEGIN
        SET @sql = NULL;
        SELECT @sql = STRING_AGG(CONVERT(NVARCHAR(MAX), N'
            INSERT INTO #paused (database_name, object_id, index_name, percent_complete, start_time, last_pause_time, run_minutes, sql_text)
            SELECT N' + QUOTENAME(d.name, '''') + N', i.object_id, i.name, i.percent_complete, i.start_time
                  ,i.last_pause_time, i.total_execution_time, i.sql_text
            FROM ' + QUOTENAME(d.name) + N'.sys.index_resumable_operations AS i WITH (NOLOCK)
            WHERE i.state_desc = ''PAUSED'';'), N'')
        FROM #db AS d;

        BEGIN TRY
            EXEC sys.sp_executesql @sql;

            -- names only where something is paused: joining the catalog of every database
            -- made the first call take many seconds to compile
            SET @sql = NULL;
            SELECT @sql = STRING_AGG(CONVERT(NVARCHAR(MAX), N'
            UPDATE p SET schema_name = s.name, object_name = o.name
            FROM #paused AS p
            JOIN ' + QUOTENAME(d.database_name) + N'.sys.objects AS o WITH (NOLOCK) ON o.object_id = p.object_id
            JOIN ' + QUOTENAME(d.database_name) + N'.sys.schemas AS s WITH (NOLOCK) ON s.schema_id = o.schema_id
            WHERE p.database_name = N' + QUOTENAME(d.database_name, '''') + N';'), N'')
            FROM (SELECT DISTINCT database_name FROM #paused) AS d;
            IF @sql IS NOT NULL EXEC sys.sp_executesql @sql;
        END TRY
        BEGIN CATCH
            PRINT 'The list of paused index operations is not complete: ' + ERROR_MESSAGE();
        END CATCH;
    END;

    ---------------------------------------------------------------------------------------
    -- 6. Result
    ---------------------------------------------------------------------------------------
    ;WITH calc AS (
        SELECT o.*
              ,b.rows_done
              ,b.rows_total
              ,CASE WHEN o.percent_complete > 0 THEN 'SQL Server'
                    WHEN b.rows_total > 0       THEN 'rows done / rows total'
               END                                                          AS estimate_source
              ,m.pct_per_second
              ,IIF(m.session_id IS NULL, 0, 1)                              AS is_measured_pct
              ,CASE WHEN o.percent_complete > 0 THEN o.percent_complete
                    -- the row total is an estimate: never claim 100 while it still runs
                    WHEN b.rows_total > 0 THEN IIF(b.rows_done >= b.rows_total, 99.9, 100.0 * b.rows_done / b.rows_total)
               END                                                          AS pct
              ,CASE WHEN o.operation = 'INDEX REORGANIZE' THEN NULL
                    WHEN m.session_id IS NOT NULL         THEN (100 - o.percent_complete) / m.pct_per_second
                    WHEN o.percent_complete > 0           THEN o.estimated_completion_time / 1000.0
                    WHEN b.rows_done >= b.rows_total      THEN NULL
                    WHEN b.rows_per_second > 0            THEN (b.rows_total - b.rows_done) / b.rows_per_second
               END                                                          AS secs_left
              ,b.rows_per_second
        FROM #op AS o
        LEFT JOIN #pct AS m ON m.session_id = o.session_id AND m.request_id = o.request_id
        OUTER APPLY (
            SELECT TOP (1) r2.rows_done
                  ,r2.rows_total
                  -- fewer rows than before = the next index has started
                  ,CASE WHEN r2.rows_done >= r1.rows_done
                        THEN (r2.rows_done - r1.rows_done) * 1000.0 / NULLIF(DATEDIFF(MILLISECOND, r1.taken, r2.taken), 0)
                   END AS rows_per_second
            FROM #rows AS r2
            LEFT JOIN #rows AS r1 ON r1.sample = 1 AND r2.sample = 2
                                 AND r1.session_id = r2.session_id AND r1.request_id = r2.request_id
                                 AND r1.sql_handle = r2.sql_handle
            WHERE r2.session_id = o.session_id
              AND r2.request_id = o.request_id
            ORDER BY r2.sample DESC
        ) AS b
    ),
    result AS (
        SELECT c.operation
              ,IIF(c.blocking_session_id <> 0, 'BLOCKED', 'RUNNING')        AS operation_status
              ,DB_NAME(c.database_id)                                       AS [database]
              ,QUOTENAME(c.target_schema) + '.' + QUOTENAME(c.target_object) AS [object]
              ,c.pct
              ,CASE WHEN c.blocking_session_id = 0 THEN c.secs_left END     AS secs_left
              ,CONVERT(BIGINT, c.rows_done)                                 AS rows_done
              ,CONVERT(BIGINT, c.rows_total)                                AS rows_total
              ,CONVERT(BIGINT, c.rows_per_second)                           AS rows_per_second
              ,c.session_id
              ,c.blocking_session_id
              ,CASE WHEN c.blocking_session_id <> 0
                         THEN CONCAT('Waiting for session ', c.blocking_session_id, '. Run EXEC sp_Sessions to see the blocking tree.')
                    WHEN c.operation = 'INDEX REORGANIZE'
                         THEN 'REORGANIZE reports progress in big steps, so the time left cannot be trusted and is not shown.'
                    WHEN c.operation LIKE 'RESTORE%' AND c.pct >= 100
                         THEN 'Data is copied. Recovery (redo and undo) is still running and has no estimate here.'
                    WHEN c.operation LIKE 'RESTORE%' AND c.pct IS NULL
                         THEN 'Not copying data yet: usually creating or zeroing the files.'
                    WHEN c.operation LIKE 'BACKUP%' AND c.pct >= 100
                         THEN 'Data is copied. Finishing the backup file.'
                    WHEN c.operation LIKE 'BACKUP%' AND c.pct IS NULL
                         THEN 'Not copying data yet.'
                    WHEN c.pct IS NULL
                         THEN 'No progress information. Lightweight query profiling must be on (SQL 2017: trace flag 7412), or the build is just starting or finishing.'
                    WHEN c.estimate_source LIKE 'rows%' AND c.rows_done >= c.rows_total
                         THEN 'All rows are processed. Finishing the index.'
                    WHEN (c.estimate_source LIKE 'rows%' OR c.is_measured_pct = 1) AND @sampleSeconds = 0
                         THEN 'Time left needs @sampleSeconds above 0.'
                    WHEN c.estimate_source LIKE 'rows%' AND ISNULL(c.rows_per_second, 0) = 0
                         THEN 'No rows moved during the sample (sorting, waiting, or the next index has started). Run it again.'
                    WHEN c.is_measured_pct = 1 AND c.pct_per_second IS NULL
                         THEN 'No progress during the sample (waiting, or the next index has started). Run it again.'
                    WHEN c.stmt LIKE '%INDEX ALL %' OR c.operation = 'TABLE REBUILD'
                         THEN 'Numbers are for the index being built now. More indexes may follow.'
               END                                                          AS note
              ,CONVERT(NVARCHAR(MAX), NULL)                                 AS paused_text
              ,CONVERT(NVARCHAR(MAX), NULL)                                 AS next_step
        FROM calc AS c

        UNION ALL

        SELECT 'RESUMABLE INDEX'
              ,'PAUSED'
              ,p.database_name
              ,QUOTENAME(p.schema_name) + '.' + QUOTENAME(p.object_name) + '.' + QUOTENAME(p.index_name)
              ,p.percent_complete
              -- run time is stored in whole minutes: never use more than the time between start and pause,
              -- and give no estimate for very short runs
              ,CASE WHEN p.percent_complete > 0 AND p.run_minutes > 0
                    THEN IIF(DATEDIFF_BIG(SECOND, p.start_time, p.last_pause_time) BETWEEN 1 AND p.run_minutes * 60
                            ,DATEDIFF_BIG(SECOND, p.start_time, p.last_pause_time), p.run_minutes * 60)
                         * 1.0 * (100 - p.percent_complete) / p.percent_complete END
              ,NULL, NULL, NULL
              ,NULL, NULL
              ,CONCAT('Paused since ', CONVERT(VARCHAR(19), p.last_pause_time, 120)
                     ,'. It does not continue by itself. time_left counts from the moment you resume it.')
              ,p.sql_text
              ,'USE ' + QUOTENAME(p.database_name) + '; ALTER INDEX ' + QUOTENAME(p.index_name) + ' ON '
                 + QUOTENAME(p.schema_name) + '.' + QUOTENAME(p.object_name) + ' RESUME;   -- or ABORT to give up'
        FROM #paused AS p
    )
    SELECT r.operation
          ,r.operation_status
          ,r.[database]                                                     AS target_database
          ,r.[object]                                                       AS target_object
          ,CONVERT(DECIMAL(5,2), r.pct)                                     AS percent_complete
          ,CASE WHEN t.l IS NOT NULL
                THEN CONCAT(IIF(t.l / 86400 < 10, '0', ''), t.l / 86400, ':'
                           ,CONVERT(CHAR(8), DATEADD(SECOND, t.l % 86400, 0), 108)) END AS time_left_ddhhmmss
          ,CASE WHEN r.operation_status = 'RUNNING' AND t.l < 315360000
                THEN CONVERT(DATETIME2(0), DATEADD(SECOND, t.l, GETDATE())) END AS estimated_finish_time
          ,s.ddhhmmss                                                       AS running_for_ddhhmmss
          ,r.note
          ,r.rows_done
          ,r.rows_total
          ,r.rows_per_second
          ,r.next_step
          -- from here on: the columns of sp_Sessions, same names and order. Its ddhhmmss is
          -- running_for_ddhhmmss above; its percent_complete is 0 for a normal rebuild.
          ,s.LastRequestStartTime
          ,r.session_id
          ,s.login_name
          ,s.[database]
          ,s.[status]
          ,s.command
          ,r.blocking_session_id
          ,s.wait_type
          ,s.wait_time
          ,s.wait_info
          ,s.last_wait_type
          ,s.cpu_time
          ,s.reads
          ,s.writes
          ,s.logical_reads
          ,s.[GrantedQueryMemory(Kb)]
          ,s.transaction_isolation_level
          ,s.DBCCInputBuffer
          ,s.BatchText
          ,COALESCE(s.query_text
                   ,TRY_CONVERT(XML, N'<?query --' + NCHAR(13) + NCHAR(10) + REPLACE(r.paused_text, N'?>', N'? >')
                                   + NCHAR(13) + NCHAR(10) + N'--?>'))      AS query_text
          ,s.[host_name]
          ,s.[program_name]
          ,s.resource_governor_workload_group
          ,s.max_dop
          ,s.effective_max_dop
          ,tk.tasks_total
          ,tk.tasks_running
          ,tk.tasks_runnable
          ,tk.tasks_suspended
          ,s.is_user_process
          ,s.open_transaction_count
          ,s.last_request_start_time
          ,s.last_request_end_time
          ,s.row_count
          ,s.login_time
          ,s.[LoginDuration_dd:hh:mm:ss]
    FROM result AS r
    CROSS APPLY (VALUES (CONVERT(BIGINT, r.secs_left))) AS t (l)
    LEFT JOIN #s     AS s  ON s.session_id  = r.session_id
    LEFT JOIN #tasks AS tk ON tk.session_id = r.session_id
    ORDER BY CASE r.operation_status WHEN 'BLOCKED' THEN 0 WHEN 'RUNNING' THEN 1 ELSE 2 END
            ,r.secs_left DESC
            ,r.session_id;

    SET @found = @@ROWCOUNT;

    IF @spid IS NULL AND EXISTS (SELECT 1 FROM sys.databases WHERE is_auto_close_on = 1 AND is_cleanly_shutdown = 1)
        PRINT 'Closed AUTO_CLOSE databases were not checked for paused index operations.';

    IF @found = 0
        PRINT 'No backup, restore or index rebuild is running, and no resumable index operation is paused.';
END;
GO
