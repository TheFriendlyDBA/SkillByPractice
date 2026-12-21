/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Version check: run the same file on 2017, 2019, 2022 and 2025. Read-only except a #temp table
and a SESSION flag (460) that ends when you close the window.
  1. How many USE HINT names exist.
  2. Flag 460: the old truncation message 8152 vs the new 2628 (names the column and the value).
  3. Which trace-flag replacements exist as database scoped configurations.
*****************************************************************************************/
USE tempdb;
GO
SELECT @@SERVERNAME AS server, SERVERPROPERTY('ProductVersion') AS version,
       (SELECT compatibility_level FROM sys.databases WHERE name = 'tempdb') AS tempdb_compat,
       (SELECT COUNT(*) FROM sys.dm_exec_valid_use_hints) AS use_hints;
GO
-- 2. Truncation message without and with trace flag 460 (session only)
CREATE TABLE #ShortName (Name varchar(5) NOT NULL);
BEGIN TRY INSERT #ShortName VALUES ('Friendly DBA'); END TRY
BEGIN CATCH SELECT 'no flag' AS test, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message; END CATCH
DBCC TRACEON (460) WITH NO_INFOMSGS;
BEGIN TRY INSERT #ShortName VALUES ('Friendly DBA'); END TRY
BEGIN CATCH SELECT 'session 460' AS test, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message; END CATCH
DBCC TRACEOFF (460) WITH NO_INFOMSGS;
DROP TABLE #ShortName;
GO
-- 3. Trace flag replacements available as database scoped configurations
SELECT name, value
FROM sys.database_scoped_configurations
WHERE name IN ('LEGACY_CARDINALITY_ESTIMATION', 'QUERY_OPTIMIZER_HOTFIXES', 'PARAMETER_SNIFFING',
               'VERBOSE_TRUNCATION_WARNINGS', 'LIGHTWEIGHT_QUERY_PROFILING', 'LAST_QUERY_PLAN_STATS')
ORDER BY name;
GO
