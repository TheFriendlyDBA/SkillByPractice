USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [dbo].[sp_Stats]
     @type         VARCHAR(10)   = 'ALL'
    ,@onlyModified BIT           = 1
    ,@table        NVARCHAR(517) = NULL
    ,@database     SYSNAME       = NULL
    ,@orderBy      VARCHAR(10)   = 'LIMIT'
/*
       Author: The Friendly DBA
       Created Date: 12/28/2026
       Purpose: Which statistics are out of date? One row per statistic: how many rows changed
                since its last update, how close that is to the automatic update, and the command
                that updates it.

        Why it is needed: auto-update statistics can be ON while the statistics are old. SQL Server
        waits until enough rows have changed, and on a big table that is a lot. This procedure shows
        that limit next to the number of changes. It also separates index statistics from _WA_Sys
        statistics, which an index rebuild does not update.

        Main columns:
        * status                 what to expect:
                                 NEVER UPDATED      the table has rows, the statistic has no data
                                 AUTO-UPDATE OFF    has changes, SQL Server will not update it by itself
                                                    (NORECOMPUTE, or the database setting is OFF)
                                 LIMIT REACHED      the next query that needs it updates it, and
                                                    waits for that (unless asynchronous is ON)
                                 BELOW LIMIT        has changes, but not enough for an automatic update
                                 NO CHANGES         nothing changed since the last update
                                 EMPTY TABLE        no rows, nothing to describe
                                 NO PERMISSION      you may not read this statistic (see Permission)
                                 COLUMNSTORE        kept by the columnstore index, normally without data
        * stat_type              INDEX  = created with an index
                                 SYSTEM = created by SQL Server (_WA_Sys_...)
                                 CUSTOM = created by a person or a tool with CREATE STATISTICS
        * modification_counter   changes to the first column since the last update
        * auto_update_limit      changes needed before SQL Server updates it by itself (calculated
                                 from Microsoft's published formula)
        * percent_of_limit       100 or more = limit reached
        * sample_percent         how much of the table the last update read
        * update_command         updates this one statistic with the default sample. On a NORECOMPUTE
                                 statistic it also turns automatic updates back on.

        Parameters:
        * @type          ALL (default), INDEX, SYSTEM or CUSTOM
        * @onlyModified  1 = only statistics with changes, never updated, or not readable (default)
                         0 = every statistic
        * @table         one table, for example 'dbo.Orders'. NULL = all tables
        * @database      NULL = the database you are in
        * @orderBy       LIMIT   closest to the automatic update first (default)
                         PERCENT highest percent of rows changed first
                         CHANGES most changes first
                         OLDEST  oldest update first
                         NAME    schema, table, statistic

        Example:
                EXEC sp_Stats                                        -- what has changed?
                EXEC sp_Stats @type = 'SYSTEM'                       -- only _WA_Sys statistics
                EXEC sp_Stats @type = 'CUSTOM'                       -- only your own
                EXEC sp_Stats @onlyModified = 0                      -- every statistic
                EXEC sp_Stats @table = 'dbo.Orders', @onlyModified = 0
                EXEC sp_Stats @database = 'Sales', @orderBy = 'OLDEST'

        Good to know:
        * Old is not the same as wrong: a table that never changes can keep its statistics for years.
        * To update the whole database, use EXEC sp_updatestats in your maintenance job.
        * It only reads catalog views and one DMV. It changes nothing and runs no update.
        * If a table is locked by a schema change or a rebuild, it stops after 2 seconds with
          a message instead of waiting.
        * The first run in a database can take a few seconds while SQL Server compiles it.

        Permission: in the target database, SELECT on the tables, or db_owner, db_ddladmin or sysadmin.
                    Without it, a statistic shows NO PERMISSION or is not listed.
        Supported version: SQL Server 2017 and higher (2017: CU1 or later)
        Tested on: SQL Server 2017 (14.0.3580.5), 2019 (15.0.4430.1), 2022 (16.0.4325.4),
                   2025 (17.0.5065.9) (12/2026)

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
    SET LOCK_TIMEOUT 2000;      -- never hang behind a schema change

    ---------------------------------------------------------------------------------------
    -- 1. Check the parameters
    ---------------------------------------------------------------------------------------
    SET @type         = UPPER(ISNULL(@type, 'ALL'));
    SET @orderBy      = UPPER(ISNULL(@orderBy, 'LIMIT'));
    SET @onlyModified = ISNULL(@onlyModified, 1);
    SET @database     = ISNULL(@database, DB_NAME());

    IF @type NOT IN ('ALL', 'INDEX', 'SYSTEM', 'CUSTOM')
    BEGIN
        RAISERROR('@type must be ALL, INDEX, SYSTEM or CUSTOM.', 16, 1);
        RETURN;
    END;

    IF @orderBy NOT IN ('LIMIT', 'PERCENT', 'CHANGES', 'OLDEST', 'NAME')
    BEGIN
        RAISERROR('@orderBy must be LIMIT, PERCENT, CHANGES, OLDEST or NAME.', 16, 1);
        RETURN;
    END;

    IF ISNULL(HAS_DBACCESS(@database), 0) = 0
    BEGIN
        RAISERROR('Database "%s" does not exist, is not online, or you have no access to it.', 16, 1, @database);
        RETURN;
    END;

    ---------------------------------------------------------------------------------------
    -- 2. Which limit applies: the lower one for big tables needs compatibility level 130,
    --    or trace flag 2371 on older levels
    ---------------------------------------------------------------------------------------
    DECLARE @lowLimit BIT, @autoUpdate BIT, @sql NVARCHAR(MAX), @run NVARCHAR(300);
    DECLARE @tf TABLE (flag INT, [status] INT, [global] INT, [session] INT);

    SELECT @lowLimit   = IIF(compatibility_level >= 130, 1, 0)
          ,@autoUpdate = is_auto_update_stats_on
    FROM sys.databases
    WHERE name = @database;

    IF @lowLimit = 0
    BEGIN
        INSERT INTO @tf EXEC ('DBCC TRACESTATUS (2371, -1) WITH NO_INFOMSGS');
        IF EXISTS (SELECT 1 FROM @tf WHERE [status] = 1) SET @lowLimit = 1;
    END;

    ---------------------------------------------------------------------------------------
    -- 3. Read the statistics inside the target database. Each source is read once into a small
    --    temp table: one big query took over 6 seconds on SQL 2025, because it read them many times
    ---------------------------------------------------------------------------------------
    SET @sql = N'
    DECLARE @object_id INT = OBJECT_ID(@table);
    IF @table IS NOT NULL AND @object_id IS NULL
    BEGIN
        RAISERROR(''Table "%s" was not found in this database.'', 16, 1, @table);
        RETURN;
    END;

    SELECT s.object_id
          ,s.stats_id
          ,SCHEMA_NAME(o.schema_id)           AS SchemaName
          ,o.name                             AS ObjectName
          ,s.name                             AS StatName
          ,k.stat_type
          ,i.type                             AS index_type
          ,s.no_recompute
          ,s.filter_definition
    INTO #stats
    FROM sys.objects AS o
    INNER JOIN sys.stats AS s ON s.object_id = o.object_id
    LEFT JOIN sys.indexes AS i ON i.object_id = s.object_id AND i.index_id = s.stats_id
    CROSS APPLY (SELECT CASE WHEN i.index_id IS NOT NULL THEN ''INDEX''
                             WHEN s.auto_created = 1     THEN ''SYSTEM''
                             ELSE ''CUSTOM'' END) AS k (stat_type)
    WHERE o.type IN (''U'', ''V'')
      AND (@object_id IS NULL OR o.object_id = @object_id)
      AND (@type = ''ALL'' OR k.stat_type = @type);

    SELECT s.object_id, s.stats_id, sp.last_updated, sp.[rows], sp.rows_sampled, sp.unfiltered_rows
          ,sp.modification_counter, sp.persisted_sample_percent
    INTO #props
    FROM #stats AS s
    CROSS APPLY sys.dm_db_stats_properties(s.object_id, s.stats_id) AS sp;

    -- rows in the table now
    SELECT object_id, SUM([rows]) AS table_rows
    INTO #rows
    FROM sys.partitions
    WHERE index_id IN (0, 1)
    GROUP BY object_id;

    SELECT sc.object_id, sc.stats_id, sc.stats_column_id, col.name
    INTO #cols
    FROM sys.stats_columns AS sc
    INNER JOIN sys.columns AS col ON col.object_id = sc.object_id AND col.column_id = sc.column_id;

    CREATE CLUSTERED INDEX c ON #cols (object_id, stats_id, stats_column_id);

    SELECT st.[status]
          ,DB_NAME()                          AS [database]
          ,s.SchemaName
          ,s.ObjectName
          ,s.StatName
          ,s.stat_type
          ,c.stat_columns
          ,sp.last_updated                    AS LastUpdateStats
          ,CASE WHEN sp.last_updated IS NOT NULL THEN
                CONCAT(FORMAT(a.sec / 86400, ''00''), '':'', RIGHT(CONCAT(''0'', a.sec % 86400 / 3600), 2), '':''
                      ,RIGHT(CONCAT(''0'', a.sec % 3600 / 60), 2), '':'', RIGHT(CONCAT(''0'', a.sec % 60), 2))
           END                                AS [since_dd:hh:mm:ss]
          ,sp.modification_counter
          ,l.auto_update_limit
          ,CONVERT(NUMERIC(29,2), sp.modification_counter * 100.0 / l.auto_update_limit)     AS percent_of_limit
          ,CONVERT(NUMERIC(29,2), sp.modification_counter * 100.0 / NULLIF(sp.[rows], 0))    AS modified_percent
          ,p.table_rows
          ,sp.[rows]                          AS rows_at_last_update
          ,sp.rows_sampled
          ,CONVERT(NUMERIC(29,2), sp.rows_sampled * 100.0 / NULLIF(sp.unfiltered_rows, 0))   AS sample_percent
          ,sp.persisted_sample_percent
          ,s.no_recompute
          ,s.filter_definition
          ,CONCAT(''UPDATE STATISTICS '', QUOTENAME(DB_NAME()), ''.'', QUOTENAME(s.SchemaName), ''.''
                 ,QUOTENAME(s.ObjectName), '' '', QUOTENAME(s.StatName), '';'')                        AS update_command
    FROM #stats AS s
    LEFT JOIN #props AS sp ON sp.object_id = s.object_id AND sp.stats_id = s.stats_id
    LEFT JOIN #rows AS r ON r.object_id = s.object_id
    CROSS APPLY (SELECT ISNULL(r.table_rows, 0)) AS p (table_rows)
    -- Microsoft''s formula. Up to 500 rows the limit is 500 changes.
    CROSS APPLY (SELECT CONVERT(BIGINT,
                        CASE WHEN p.table_rows <= 500 THEN 500
                             WHEN @lowLimit = 1 AND SQRT(1000.0 * p.table_rows) < 500 + 0.20 * p.table_rows
                                  THEN SQRT(1000.0 * p.table_rows)
                             ELSE 500 + 0.20 * p.table_rows END)) AS l (auto_update_limit)
    CROSS APPLY (SELECT DATEDIFF(SECOND, sp.last_updated, SYSDATETIME())) AS a (sec)
    CROSS APPLY (SELECT CASE
                        WHEN s.index_type IN (5, 6)                                          THEN ''COLUMNSTORE''
                        -- the DMV gives a row with NULLs when never updated, and no row without permission
                        WHEN sp.object_id IS NULL                                        THEN ''NO PERMISSION''
                        WHEN sp.last_updated IS NULL AND p.table_rows = 0                THEN ''EMPTY TABLE''
                        WHEN sp.last_updated IS NULL                                     THEN ''NEVER UPDATED''
                        WHEN sp.modification_counter = 0                                 THEN ''NO CHANGES''
                        WHEN s.no_recompute = 1 OR @autoUpdate = 0                       THEN ''AUTO-UPDATE OFF''
                        WHEN sp.modification_counter >= l.auto_update_limit              THEN ''LIMIT REACHED''
                        ELSE ''BELOW LIMIT'' END) AS st ([status])
    -- the first column is the one with the histogram
    OUTER APPLY (SELECT STUFF((SELECT '', '' + sc.name
                               FROM #cols AS sc
                               WHERE sc.object_id = s.object_id AND sc.stats_id = s.stats_id
                               ORDER BY sc.stats_column_id
                               FOR XML PATH(''''), TYPE).value(''.'', ''NVARCHAR(MAX)''), 1, 2, '''')) AS c (stat_columns)
    WHERE (@onlyModified = 0 OR sp.modification_counter > 0 OR st.[status] IN (''NEVER UPDATED'', ''NO PERMISSION''))
    ORDER BY CASE WHEN @orderBy = ''LIMIT''   AND st.[status] = ''NEVER UPDATED'' THEN 0 ELSE 1 END
            ,CASE WHEN @orderBy = ''LIMIT''   THEN sp.modification_counter * 1.0 / l.auto_update_limit END DESC
            ,CASE WHEN @orderBy = ''PERCENT'' THEN sp.modification_counter * 1.0 / NULLIF(sp.[rows], 0) END DESC
            ,CASE WHEN @orderBy = ''CHANGES'' THEN sp.modification_counter END DESC
            ,CASE WHEN @orderBy = ''OLDEST''  THEN sp.last_updated END
            ,s.SchemaName, s.ObjectName, s.StatName;';

    SET @run = QUOTENAME(@database) + N'.sys.sp_executesql';

    BEGIN TRY
        EXEC @run @sql
            ,N'@type VARCHAR(10), @onlyModified BIT, @table NVARCHAR(517), @orderBy VARCHAR(10), @lowLimit BIT, @autoUpdate BIT'
            ,@type = @type, @onlyModified = @onlyModified, @table = @table, @orderBy = @orderBy
            ,@lowLimit = @lowLimit, @autoUpdate = @autoUpdate;
    END TRY
    BEGIN CATCH
        IF ERROR_NUMBER() <> 1222 THROW;
        RAISERROR('A table in "%s" is locked by a schema change or a rebuild, so its statistics cannot be read now. Find the session with EXEC sp_Sessions, or try again later.', 16, 1, @database);
    END CATCH;
END
GO
