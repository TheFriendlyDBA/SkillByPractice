/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Which trace flags are on? Runtime (DBCC TRACESTATUS) vs startup (-T in the registry), on one instance.
Read-only. Needs VIEW SERVER STATE (2022+: VIEW SERVER PERFORMANCE STATE) for sys.dm_server_registry.
Run it on every instance and every AG replica: trace flags are per instance, nothing copies them.

  ON NOW + AT STARTUP  = good, survives a restart
  ON NOW only          = lost at the next restart (DBCC TRACEON without -T)
  AT STARTUP only      = waiting for a restart, or someone ran DBCC TRACEOFF, or the flag
                         cannot be turned on at runtime (12606 on SQL 2022 / 2025: lab finding)
*****************************************************************************************/
USE master;
GO
-- 1. Runtime flags (global)
CREATE TABLE #runtime (TraceFlag int, Status int, Global int, Session int);
INSERT #runtime EXEC ('DBCC TRACESTATUS (-1) WITH NO_INFOMSGS');

-- 2. Startup flags from the registry (SQLArg0, SQLArg1, ...)
CREATE TABLE #startup (value_name nvarchar(256), param nvarchar(512), TraceFlag int);
INSERT #startup (value_name, param)
SELECT value_name, RTRIM(REPLACE(CAST(value_data AS nvarchar(512)) COLLATE Latin1_General_BIN, NCHAR(0), N''))   -- registry strings end in a NUL; only a BIN collation can REPLACE it
FROM sys.dm_server_registry
WHERE registry_key LIKE N'%\MSSQLServer\Parameters' AND value_name LIKE N'SQLArg%';
UPDATE #startup SET TraceFlag = TRY_CAST(SUBSTRING(param, 3, 10) AS int)
WHERE param COLLATE Latin1_General_CS_AS LIKE N'-T%';      -- uppercase T only

-- 3. Side by side
SELECT @@SERVERNAME AS instance,
       COALESCE(r.TraceFlag, s.TraceFlag) AS trace_flag,
       CASE WHEN r.Global = 1 THEN 'yes' ELSE 'no' END AS on_now,
       CASE WHEN s.TraceFlag IS NOT NULL THEN s.value_name + ' = ' + s.param ELSE '-' END AS at_startup,
       CASE WHEN r.Global = 1 AND s.TraceFlag IS NOT NULL THEN 'OK: on now and after a restart'
            WHEN r.Global = 1                          THEN 'WARNING: lost at the next restart'
            ELSE                                            'WARNING: in startup but not on now' END AS verdict
FROM (SELECT * FROM #runtime WHERE Global = 1) AS r
FULL JOIN (SELECT * FROM #startup WHERE TraceFlag IS NOT NULL) AS s ON s.TraceFlag = r.TraceFlag
ORDER BY trace_flag;

-- 4. Typos that are NOT trace flags: lowercase -t, or a space after -T
SELECT @@SERVERNAME AS instance, value_name, param AS suspicious_startup_parameter
FROM #startup
WHERE (param COLLATE Latin1_General_CS_AS LIKE N'-t%')
   OR (param COLLATE Latin1_General_CS_AS LIKE N'-T %');

-- 5. All startup parameters, for reference
SELECT value_name, param FROM #startup ORDER BY TRY_CAST(SUBSTRING(value_name, 7, 5) AS int);
DROP TABLE #runtime, #startup;
GO
-- 6. What the error log says at startup (parameters SQL Server actually started with)
EXEC sys.sp_readerrorlog 0, 1, N'Registry startup parameters';
EXEC sys.sp_readerrorlog 0, 1, N'-T';
GO
