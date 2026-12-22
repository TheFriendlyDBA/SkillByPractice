USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [dbo].[sp_Tempdb]
     @top  INT = 20
    ,@spid INT = NULL
/*
       Author: The Friendly DBA
       Created Date: 12/21/2026
       Updated: 12/22/2026 - new finding when per-session numbers are estimates (temp table churn).
       Purpose: One command for the full tempdb picture: overall space, who is using how much,
                the version store and who holds it, file setup, live contention and health
                findings with what to do about them.

        Result sets:
        1. Summary             one row: size, used, free, where the space goes, log, files vs CPUs
        2. Findings            health checks, worst first, each with a recommendation
        3. Top consumers       sessions using the most tempdb (master.dbo.fn_GetTempdbUsage)
        4. Version store       space per database that creates row versions, and why
        5. Snapshot holders    oldest transactions that keep the version store from shrinking
        6. Files               one row per tempdb file: size, used, free, growth, max size
        7. Contention now      PAGELATCH waits on tempdb pages: PFS, GAM, SGAM, metadata or object
                               (object names on SQL 2019+)
        8. Workload groups     tempdb space per Resource Governor group (SQL 2025+ only)

        Parameters:
        * @top   how many sessions to list in result set 3 (default 20)
        * @spid  show only this session in result set 3

        Example:
                EXEC sp_Tempdb
                EXEC sp_Tempdb @top = 5
                EXEC sp_Tempdb @spid = 52

        Needs: master.dbo.fn_GetTempdbUsage and master.dbo.fn_GetSessionsActivity
        Permission: VIEW SERVER STATE (SQL 2022+: VIEW SERVER PERFORMANCE STATE)
        Supported version: SQL Server 2017 and higher. Features from newer versions
        Tested on: SQL Server 2017 CU31 + KB5136062 (14.0.3580.5), 2019 CU32, 2022 CU28, 2025 CU11 (12/2026)
                (ADR flag 2019+, Resource Governor tempdb limits 2025+) are read only when
                the server has them.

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
    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;

    IF @top IS NULL OR @top < 1 SET @top = 20;

    DECLARE @ver    INT = CONVERT(INT, SERVERPROPERTY('ProductMajorVersion'))   -- 14 = 2017 ... 17 = 2025
           ,@cpus   INT = (SELECT cpu_count FROM sys.dm_os_sys_info)
           ,@memopt INT = CONVERT(INT, SERVERPROPERTY('IsTempdbMetadataMemoryOptimized')) -- NULL before 2019
           ,@adr    BIT = NULL
           ,@hasRG  BIT = IIF(COL_LENGTH('sys.dm_resource_governor_workload_groups', 'tempdb_data_space_kb') IS NOT NULL, 1, 0);

    -- ADR for tempdb: the column exists from SQL 2019
    IF COL_LENGTH('sys.databases', 'is_accelerated_database_recovery_on') IS NOT NULL
        EXEC sys.sp_executesql
             N'SELECT @adr = is_accelerated_database_recovery_on FROM sys.databases WHERE database_id = 2;'
            ,N'@adr BIT OUTPUT', @adr = @adr OUTPUT;

    ---------------------------------------------------------------------------------------
    -- Snapshot: read each DMV once
    ---------------------------------------------------------------------------------------
    SELECT f.[file_id]
          ,f.name                                                           AS [file_name]
          ,f.type_desc                                                      AS file_type
          ,f.physical_name
          ,CONVERT(decimal(18,2), f.size / 128.0)                           AS size_mb
          ,CONVERT(decimal(18,2), (u.total_page_count - u.unallocated_extent_page_count) / 128.0) AS used_mb
          ,CONVERT(decimal(18,2), u.unallocated_extent_page_count / 128.0)  AS free_mb
          ,CONVERT(decimal(18,2), u.user_object_reserved_page_count / 128.0)     AS user_objects_mb
          ,CONVERT(decimal(18,2), u.internal_object_reserved_page_count / 128.0) AS internal_objects_mb
          ,CONVERT(decimal(18,2), u.version_store_reserved_page_count / 128.0)   AS version_store_mb
          ,CONVERT(decimal(18,2), u.mixed_extent_page_count / 128.0)        AS mixed_extents_mb
          ,CASE WHEN f.growth = 0           THEN 'none'
                WHEN f.is_percent_growth = 1 THEN CONCAT(f.growth, ' %')
                ELSE CONCAT(f.growth / 128, ' MB') END                      AS growth
          ,f.growth                                                         AS growth_raw
          ,f.is_percent_growth
          ,CASE WHEN f.max_size = -1        THEN 'unlimited'
                WHEN f.max_size = 268435456 THEN 'unlimited (2 TB)'
                ELSE CONCAT(f.max_size / 128, ' MB') END                    AS max_size
          ,f.max_size                                                       AS max_size_raw
    INTO #files
    FROM tempdb.sys.database_files AS f
    LEFT JOIN tempdb.sys.dm_db_file_space_usage AS u ON u.[file_id] = f.[file_id];

    SELECT CONVERT(decimal(18,2), ls.total_log_size_in_bytes / 1048576.0) AS log_size_mb
          ,CONVERT(decimal(18,2), ls.used_log_space_in_bytes / 1048576.0)  AS log_used_mb
          ,CONVERT(decimal(5,1),  ls.used_log_space_in_percent)            AS log_used_pct
          ,st.log_truncation_holdup_reason
    INTO #log
    FROM tempdb.sys.dm_db_log_space_usage AS ls
    CROSS JOIN sys.dm_db_log_stats(2) AS st;

    -- every session using tempdb, except this one (its own temp tables are this report)
    SELECT * INTO #c FROM dbo.fn_GetTempdbUsage(NULL) WHERE session_id <> @@SPID;


    SELECT DB_NAME(v.database_id)                                    AS [database]
          ,CONVERT(decimal(18,2), v.reserved_space_kb / 1024.0)      AS version_store_mb
          ,d.is_read_committed_snapshot_on
          ,d.snapshot_isolation_state_desc
    INTO #vs
    FROM sys.dm_tran_version_store_space_usage AS v
    LEFT JOIN sys.databases AS d ON d.database_id = v.database_id
    WHERE v.reserved_page_count > 0;

    SELECT TOP (10)
           t.session_id
          ,t.elapsed_time_seconds
          ,t.is_snapshot
          ,t.transaction_id
          ,t.max_version_chain_traversed
    INTO #snap
    FROM sys.dm_tran_active_snapshot_database_transactions AS t
    ORDER BY t.elapsed_time_seconds DESC;

    -- PAGELATCH waits on tempdb pages; resource_description = 2:<file>:<page>
    SELECT wt.session_id
          ,wt.wait_type
          ,wt.wait_duration_ms
          ,LEFT(wt.resource_description, CHARINDEX(' ', wt.resource_description + ' ') - 1) AS resource_description
          ,TRY_CONVERT(INT, SUBSTRING(wt.resource_description, p1.pos + 1, p2.pos - p1.pos - 1)) AS [file_id]
          ,pg.page_id
          ,CONVERT(SYSNAME, NULL) AS object_on_page
          ,CASE WHEN pg.page_id = 1 OR pg.page_id % 8088 = 0                THEN 'PFS'
                WHEN pg.page_id = 2 OR pg.page_id % 511232 = 0              THEN 'GAM'
                WHEN pg.page_id = 3 OR (pg.page_id - 1) % 511232 = 0        THEN 'SGAM'
                ELSE 'other (object or metadata page)' END                  AS page_type
    INTO #latch
    FROM sys.dm_os_waiting_tasks AS wt
    CROSS APPLY (VALUES (CHARINDEX(':', wt.resource_description))) AS p1 (pos)
    CROSS APPLY (VALUES (CHARINDEX(':', wt.resource_description, p1.pos + 1))) AS p2 (pos)
    CROSS APPLY (VALUES (SUBSTRING(wt.resource_description, p2.pos + 1, 30))) AS rest (txt)
    CROSS APPLY (VALUES (TRY_CONVERT(BIGINT, LEFT(rest.txt, PATINDEX('%[^0-9]%', rest.txt + ' ') - 1)))) AS pg (page_id)
    WHERE wt.wait_type LIKE 'PAGELATCH%'
      AND wt.resource_description LIKE '2:%'
      AND p2.pos > 0;

    -- SQL 2019+: name the object on the busiest pages (system table = metadata contention).
    -- Names come from tempdb.sys.objects WITH (NOLOCK): OBJECT_NAME() could wait on a temp
    -- table that is being created in an open transaction.
    IF @ver >= 15 AND EXISTS (SELECT 1 FROM #latch WHERE page_type LIKE 'other%')
    BEGIN
        CREATE TABLE #pg ([file_id] INT, page_id BIGINT, [object_name] SYSNAME NULL, object_type CHAR(2) NULL);
        EXEC sys.sp_executesql N'
            INSERT INTO #pg
            SELECT d.[file_id], d.page_id, o.name, o.[type]
            FROM (SELECT DISTINCT TOP (5) [file_id], page_id FROM #latch
                  WHERE page_type LIKE ''other%'' AND [file_id] IS NOT NULL AND page_id IS NOT NULL) AS d
            CROSS APPLY sys.dm_db_page_info(2, d.[file_id], d.page_id, ''LIMITED'') AS pi
            LEFT JOIN tempdb.sys.objects AS o WITH (NOLOCK) ON o.[object_id] = pi.[object_id];';
        UPDATE l
        SET object_on_page = p.[object_name]
           ,page_type = CASE WHEN p.object_type = 'S'  THEN 'metadata (system table)'
                             WHEN p.[object_name] IS NOT NULL THEN 'object page'
                             ELSE l.page_type END
        FROM #latch AS l
        INNER JOIN #pg AS p ON p.[file_id] = l.[file_id] AND p.page_id = l.page_id;
    END;

    CREATE TABLE #rg (
         group_name              SYSNAME
        ,tempdb_data_mb          DECIMAL(18,2)
        ,peak_tempdb_data_mb     DECIMAL(18,2)
        ,limit_mb                BIGINT
        ,limit_percent           DECIMAL(5,2)
        ,limit_violations        BIGINT
    );
    IF @hasRG = 1   -- SQL 2025+: tempdb space resource governance
        EXEC sys.sp_executesql N'
            INSERT INTO #rg
            SELECT g.name
                  ,CONVERT(decimal(18,2), dg.tempdb_data_space_kb / 1024.0)
                  ,CONVERT(decimal(18,2), dg.peak_tempdb_data_space_kb / 1024.0)
                  ,g.group_max_tempdb_data_mb
                  ,g.group_max_tempdb_data_percent
                  ,dg.total_tempdb_data_limit_violation_count
            FROM sys.dm_resource_governor_workload_groups AS dg
            INNER JOIN sys.resource_governor_workload_groups AS g ON g.group_id = dg.group_id;';

    ---------------------------------------------------------------------------------------
    -- Totals used by the summary and the findings
    ---------------------------------------------------------------------------------------
    DECLARE @dataSize DECIMAL(18,2), @dataUsed DECIMAL(18,2), @dataFree DECIMAL(18,2)
           ,@userMb DECIMAL(18,2), @intMb DECIMAL(18,2), @vsMb DECIMAL(18,2)
           ,@dataFiles INT, @minSize DECIMAL(18,2), @maxSize DECIMAL(18,2)
           ,@growthKinds INT, @pctGrowth INT, @cappedFiles INT
           ,@sessUser DECIMAL(18,2), @sessInt DECIMAL(18,2);

    SELECT @dataSize    = SUM(size_mb)
          ,@dataUsed    = SUM(used_mb)
          ,@dataFree    = SUM(free_mb)
          ,@userMb      = SUM(user_objects_mb)
          ,@intMb       = SUM(internal_objects_mb)
          ,@vsMb        = SUM(version_store_mb)
          ,@dataFiles   = COUNT(*)
          ,@minSize     = MIN(size_mb)
          ,@maxSize     = MAX(size_mb)
          ,@growthKinds = COUNT(DISTINCT CONCAT(growth_raw, '/', is_percent_growth))
          ,@pctGrowth   = SUM(IIF(is_percent_growth = 1, 1, 0))
          ,@cappedFiles = SUM(IIF(max_size_raw NOT IN (-1, 268435456), 1, 0))
    FROM #files
    WHERE file_type = 'ROWS';

    SELECT @sessUser = ISNULL(SUM(user_objects_mb), 0)
          ,@sessInt  = ISNULL(SUM(internal_objects_mb), 0)
    FROM #c;

    ---------------------------------------------------------------------------------------
    -- Findings
    ---------------------------------------------------------------------------------------
    CREATE TABLE #f (sev TINYINT, severity VARCHAR(10), area VARCHAR(30), finding NVARCHAR(400), recommendation NVARCHAR(400));
    DECLARE @wantFiles INT = IIF(@cpus < 8, @cpus, 8);
    DECLARE @freePct DECIMAL(5,1) = IIF(@dataSize > 0, 100.0 * @dataFree / @dataSize, NULL);

    IF @dataFiles < @wantFiles
        INSERT #f VALUES (2, 'WARN', 'Files',
            CONCAT(@dataFiles, ' data file(s) for ', @cpus, ' CPUs.'),
            CONCAT('Use one data file per CPU core up to 8 (here: ', @wantFiles, '), all the same size. Add 4 more at a time only if PFS/GAM contention stays.'));

    IF @minSize <> @maxSize
        INSERT #f VALUES (2, 'WARN', 'Files',
            CONCAT('Data files are not the same size (', @minSize, ' MB to ', @maxSize, ' MB).'),
            'SQL Server fills files by their free space, so the biggest file gets most of the work. Make all data files the same size.');

    IF @growthKinds > 1
        INSERT #f VALUES (2, 'WARN', 'Files', 'Data files have different growth settings.',
            'Give every data file the same fixed growth (for example 512 MB or 1 GB) so they stay the same size.');

    IF @pctGrowth > 0
        INSERT #f VALUES (2, 'WARN', 'Files', CONCAT(@pctGrowth, ' data file(s) grow by percent.'),
            'Percent growth gets bigger and slower every time. Use a fixed growth in MB.');

    IF @cappedFiles > 0
        INSERT #f VALUES (3, 'INFO', 'Files', CONCAT(@cappedFiles, ' data file(s) have a maximum size.'),
            'tempdb stops at that size (error 1105). Make sure the limit is on purpose and watch free space.');

    IF @freePct < 10
        INSERT #f VALUES (1, 'HIGH', 'Space', CONCAT('Only ', @freePct, ' % of tempdb data space is free (', @dataFree, ' MB).'),
            'Check Top consumers and Version store below. Files will grow now if growth is allowed and the disk has room.');
    ELSE IF @freePct < 20
        INSERT #f VALUES (2, 'WARN', 'Space', CONCAT(@freePct, ' % of tempdb data space is free (', @dataFree, ' MB).'),
            'Check Top consumers and Version store below.');

    IF @vsMb > 100 AND @vsMb > 0.3 * @dataUsed
        INSERT #f VALUES (2, 'WARN', 'Version store',
            CONCAT('Version store is ', @vsMb, ' MB (', CONVERT(DECIMAL(5,1), 100.0 * @vsMb / NULLIF(@dataUsed, 0)), ' % of used space).'),
            'Row versions are kept until the oldest snapshot transaction ends. See Snapshot holders; commit or end long transactions.');

    INSERT #f
    SELECT TOP (1) 2, 'WARN', 'Version store',
           CONCAT('Session ', session_id, ' has a snapshot transaction open for ', elapsed_time_seconds / 60, ' minutes.'),
           'This transaction keeps every newer row version in tempdb. Find out why it is still open (see Snapshot holders).'
    FROM #snap
    WHERE elapsed_time_seconds > 3600
    ORDER BY elapsed_time_seconds DESC;

    INSERT #f
    SELECT 2, 'WARN', 'Log', CONCAT('tempdb log is ', log_used_pct, ' % used (', log_used_mb, ' of ', log_size_mb, ' MB). Waiting on: ', log_truncation_holdup_reason, '.'),
           'A long open transaction that uses tempdb keeps the log from clearing. See tempdb_log_used_mb in Top consumers.'
    FROM #log
    WHERE log_used_pct > 70;

    INSERT #f
    SELECT IIF(COUNT(*) >= 10, 2, 3), IIF(COUNT(*) >= 10, 'WARN', 'INFO'), 'Contention',
           CONCAT(COUNT(*), ' task(s) waiting on tempdb ', l.page_type, ' pages right now.'),
           CASE WHEN l.page_type = 'PFS'
                     THEN 'PFS pages track free space. Add data files (same size) to spread the work.'
                WHEN l.page_type IN ('GAM', 'SGAM') AND @ver < 16
                     THEN 'Add data files (same size). SQL Server 2022 and later remove most GAM/SGAM contention.'
                WHEN l.page_type IN ('GAM', 'SGAM')
                     THEN 'Unusual on SQL Server 2022+. Add data files (same size) if it continues.'
                WHEN l.page_type = 'metadata (system table)' AND ISNULL(@memopt, 0) = 0
                     THEN 'Temp tables are created and dropped very fast. Turn on memory-optimized tempdb metadata (ALTER SERVER CONFIGURATION SET MEMORY_OPTIMIZED TEMPDB_METADATA = ON; needs a restart), or reuse temp tables.'
                WHEN l.page_type = 'metadata (system table)'
                     THEN 'Memory-optimized metadata is already on. Reduce how often temp tables are created and dropped.'
                WHEN @ver >= 15 AND ISNULL(@memopt, 0) = 0 AND l.page_type LIKE 'other%'
                     THEN 'Often system table (metadata) pages from creating and dropping temp tables quickly. Consider memory-optimized tempdb metadata (needs a restart).'
                WHEN l.page_type LIKE 'other%'
                     THEN 'Often system table (metadata) pages from creating and dropping temp tables quickly. Reuse temp tables; SQL 2019+ adds memory-optimized tempdb metadata.'
                ELSE 'Look at the object behind the page; reduce temp table creation, or reuse temp tables.' END
    FROM #latch AS l
    GROUP BY l.page_type;

    INSERT #f
    SELECT 2, 'WARN', 'Resource Governor',
           CONCAT('Workload group ', group_name, ' hit its tempdb limit ', limit_violations, ' time(s) (error 1138).'),
           'Queries in this group were stopped because the group used too much tempdb. Tune those queries or raise the limit.'
    FROM #rg
    WHERE limit_violations > 0;

    -- sessions that create and drop temp tables inside a running batch look bigger than they are
    IF EXISTS (SELECT 1 FROM #c WHERE space_is_estimate = 1) AND @sessUser > @userMb + 1
        INSERT #f VALUES (3, 'INFO', 'Sessions',
            CONCAT((SELECT COUNT(*) FROM #c WHERE space_is_estimate = 1), ' session(s) create and drop temp tables inside a running batch, so their user_objects_mb are estimates: sessions add up to ', @sessUser, ' MB, tempdb user objects are ', @userMb, ' MB.'),
            'SQL Server does not report temp table drops for a batch that is still running, and tempdb frees dropped tables in the background. Under heavy create/drop churn part of the used space is dropped tables waiting for cleanup. Trust the tempdb totals; session numbers become exact when each batch ends.');

    IF NOT EXISTS (SELECT 1 FROM #f)
        INSERT #f VALUES (9, 'OK', 'All', 'No tempdb problems found right now.', NULL);

    ---------------------------------------------------------------------------------------
    -- 1. Summary
    ---------------------------------------------------------------------------------------
    SELECT @dataSize                                                     AS data_size_mb
          ,@dataUsed                                                     AS data_used_mb
          ,@dataFree                                                     AS data_free_mb
          ,@freePct                                                      AS data_free_pct
          ,@userMb                                                       AS user_objects_mb
          ,@intMb                                                        AS internal_objects_mb
          ,@vsMb                                                         AS version_store_mb
          ,IIF(@dataUsed - @userMb - @intMb - @vsMb < 0, 0, @dataUsed - @userMb - @intMb - @vsMb) AS other_mb
          ,@sessUser + @sessInt                                          AS used_by_sessions_mb
          ,IIF(@userMb + @intMb - @sessUser - @sessInt < 0, 0, @userMb + @intMb - @sessUser - @sessInt) AS not_owned_by_sessions_mb
          ,(SELECT COUNT(*) FROM #c WHERE tempdb_mb > 0)                 AS sessions_using_tempdb
          ,(SELECT TOP (1) session_id FROM #c ORDER BY tempdb_mb DESC)   AS top_session_id
          ,(SELECT TOP (1) tempdb_mb  FROM #c ORDER BY tempdb_mb DESC)   AS top_session_mb
          ,l.log_size_mb
          ,l.log_used_mb
          ,l.log_used_pct
          ,l.log_truncation_holdup_reason
          ,@dataFiles                                                    AS data_files
          ,@cpus                                                         AS cpu_count
          ,CONVERT(VARCHAR(20), SERVERPROPERTY('ProductVersion'))        AS sql_version
          ,@memopt                                                       AS memory_optimized_metadata
          ,@adr                                                          AS tempdb_adr
    FROM #log AS l;

    ---------------------------------------------------------------------------------------
    -- 2. Findings
    ---------------------------------------------------------------------------------------
    SELECT severity, area, finding, recommendation
    FROM #f
    ORDER BY sev, area;

    ---------------------------------------------------------------------------------------
    -- 3. Top consumers
    ---------------------------------------------------------------------------------------
    IF @spid IS NULL
        SELECT TOP (@top) *
        FROM #c
        ORDER BY tempdb_mb DESC, tempdb_log_used_mb DESC, snapshot_transaction_seconds DESC;
    ELSE
        SELECT * FROM dbo.fn_GetTempdbUsage(@spid);

    ---------------------------------------------------------------------------------------
    -- 4. Version store by database
    ---------------------------------------------------------------------------------------
    SELECT [database]
          ,version_store_mb
          ,is_read_committed_snapshot_on
          ,snapshot_isolation_state_desc
          ,CASE WHEN is_read_committed_snapshot_on = 1 OR snapshot_isolation_state_desc = 'ON'
                THEN 'RCSI / snapshot isolation'
                ELSE 'triggers, online index builds or MARS' END        AS likely_source
    FROM #vs
    ORDER BY version_store_mb DESC;

    ---------------------------------------------------------------------------------------
    -- 5. Snapshot holders: oldest transactions that keep row versions alive
    ---------------------------------------------------------------------------------------
    SELECT sn.session_id
          ,sn.elapsed_time_seconds
          ,CONCAT(sn.elapsed_time_seconds / 86400, 'd ',
                  CONVERT(CHAR(8), DATEADD(SECOND, sn.elapsed_time_seconds % 86400, 0), 108)) AS open_for
          ,sn.is_snapshot
          ,sn.max_version_chain_traversed
          ,a.login_name
          ,a.[host_name]
          ,a.[program_name]
          ,a.[database]
          ,a.[status]
          ,a.open_transaction_count
          ,a.DBCCInputBuffer
          ,a.query_text
    FROM #snap AS sn
    LEFT JOIN dbo.fn_GetSessionsActivity(NULL) AS a ON a.session_id = sn.session_id
    ORDER BY sn.elapsed_time_seconds DESC;

    ---------------------------------------------------------------------------------------
    -- 6. Files
    ---------------------------------------------------------------------------------------
    SELECT [file_id], [file_name], file_type, size_mb, used_mb, free_mb
          ,user_objects_mb, internal_objects_mb, version_store_mb, mixed_extents_mb
          ,growth, max_size, physical_name
    FROM #files
    ORDER BY file_type DESC, [file_id];

    ---------------------------------------------------------------------------------------
    -- 7. Contention now
    ---------------------------------------------------------------------------------------
    SELECT l.page_type
          ,l.wait_type
          ,COUNT(*)                     AS waiting_tasks
          ,COUNT(DISTINCT l.session_id) AS sessions
          ,MAX(l.wait_duration_ms)      AS max_wait_ms
          ,MIN(l.resource_description)  AS example_page
          ,(SELECT STRING_AGG(o.object_on_page, ', ')
            FROM (SELECT DISTINCT l2.object_on_page FROM #latch AS l2
                  WHERE l2.page_type = l.page_type AND l2.wait_type = l.wait_type
                    AND l2.object_on_page IS NOT NULL) AS o) AS objects_on_pages
    FROM #latch AS l
    GROUP BY l.page_type, l.wait_type
    ORDER BY waiting_tasks DESC;

    ---------------------------------------------------------------------------------------
    -- 8. Workload groups (SQL 2025+)
    ---------------------------------------------------------------------------------------
    IF @hasRG = 1
        SELECT group_name, tempdb_data_mb, peak_tempdb_data_mb, limit_mb, limit_percent, limit_violations
        FROM #rg
        ORDER BY tempdb_data_mb DESC;
END;
GO
