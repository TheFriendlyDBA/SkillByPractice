/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 3: the same script on every version and compatibility level.
Run it on each server you have (SQL Server 2017, 2019, 2022, 2025). It tries every
compatibility level the server supports, from 140 (2017) up, and at each level calls the
procedure both ways: big store first, and small shop first.
For every pair of calls it shows: is there a columnstore index (06 adds one), did the
cached plan get an Adaptive Join, its threshold, and the logical reads of the small-shop
call and the big-store call, and the big-store call's time.
Look for: level 140 never gets an adaptive join on rowstore tables (no batch mode).
          Level 150 and up gets one, but only when the plan is built for the big store.
Run it with "Include Actual Execution Plan" OFF (it makes 4 calls per level).
Each level change is in its own batch (GO) so the next batch compiles at the new level.
Leaves the database at level 150 with an adaptive plan in cache (used by 05).
*****************************************************************************************/

USE AdaptiveJoinDemo;
GO
SET NOCOUNT ON;
DROP TABLE IF EXISTS #results;
CREATE TABLE #results
(
    version       varchar(20),
    compat_level  int,
    columnstore   varchar(3),
    first_call    varchar(20),
    adaptive_join varchar(3),
    threshold     int,
    small_reads   bigint,
    big_reads     bigint,
    big_ms        bigint
);
GO

-- Calls the procedure both ways at the current level and writes one row per way into #results
CREATE OR ALTER PROCEDURE #RunBothWays
AS
SET NOCOUNT ON;
DECLARE @order int = 1, @small_reads bigint, @big_reads bigint, @big_ms bigint, @plan xml;
DECLARE @discard TABLE (Category varchar(20), Orders int, Sales decimal(18,2));  -- result rows not needed

WHILE @order <= 2                                   -- 1 = big store first, 2 = small shop first
BEGIN
    ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
    IF @order = 2
    BEGIN
        INSERT @discard EXEC dbo.StoreSales @StoreID = 2;
        SELECT @small_reads = last_logical_reads FROM sys.dm_exec_procedure_stats
        WHERE object_id = OBJECT_ID('dbo.StoreSales') AND database_id = DB_ID();
    END
    INSERT @discard EXEC dbo.StoreSales @StoreID = 1;
    SELECT @big_reads = last_logical_reads, @big_ms = last_elapsed_time / 1000 FROM sys.dm_exec_procedure_stats
    WHERE object_id = OBJECT_ID('dbo.StoreSales') AND database_id = DB_ID();
    IF @order = 1
    BEGIN
        INSERT @discard EXEC dbo.StoreSales @StoreID = 2;
        SELECT @small_reads = last_logical_reads FROM sys.dm_exec_procedure_stats
        WHERE object_id = OBJECT_ID('dbo.StoreSales') AND database_id = DB_ID();
    END

    -- the cached plan: does it hold an Adaptive Join?
    SELECT @plan = qp.query_plan
    FROM sys.dm_exec_procedure_stats AS ps
    CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle) AS qp
    WHERE ps.object_id = OBJECT_ID('dbo.StoreSales') AND ps.database_id = DB_ID();

    INSERT #results
    SELECT CAST(SERVERPROPERTY('ProductVersion') AS varchar(20)),
           (SELECT compatibility_level FROM sys.databases WHERE database_id = DB_ID()),
           CASE WHEN EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('dbo.Orders') AND type IN (5, 6))
                THEN 'YES' ELSE 'no' END,
           CASE @order WHEN 1 THEN 'big store' ELSE 'small shop' END,
           CASE WHEN @plan.exist('declare namespace sp="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
                                  //sp:RelOp[@IsAdaptive = 1]') = 1 THEN 'YES' ELSE 'no' END,
           @plan.value('declare namespace sp="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
                        (//sp:RelOp[@IsAdaptive = 1]/@AdaptiveThresholdRows)[1]', 'float'),
           @small_reads, @big_reads, @big_ms;
    SET @order += 1;
END
GO

-- Level 140: SQL Server 2017
ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 140;
GO
EXEC #RunBothWays;
GO

-- Level 150: SQL Server 2019 (skipped on older versions)
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 15
    EXEC (N'ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 150;');
GO
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 15 EXEC #RunBothWays;
GO

-- Level 160: SQL Server 2022 (skipped on older versions)
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 16
    EXEC (N'ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 160;');
GO
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 16 EXEC #RunBothWays;
GO

-- Level 170: SQL Server 2025 (skipped on older versions)
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 17
    EXEC (N'ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 170;');
GO
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 17 EXEC #RunBothWays;
GO

-- The results
SELECT * FROM #results ORDER BY compat_level, first_call;
GO

-- Leave the database at level 150 with the adaptive plan in cache, for 05
IF CAST(SERVERPROPERTY('ProductMajorVersion') AS int) >= 15
    EXEC (N'ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 150;');
GO
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
EXEC dbo.StoreSales @StoreID = 1;
EXEC dbo.StoreSales @StoreID = 2;
GO
