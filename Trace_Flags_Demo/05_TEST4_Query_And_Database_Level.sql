/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 4: the narrow ways - QUERYTRACEON, USE HINT and database scoped configuration.
Lab server: VM05\SQL2019 (database compat level 150). Needs 01_Setup_Database.sql.
Flag used: 9481 = legacy cardinality estimator (CE version 70).
dbo.SavePlan reads the CE version and the scan row estimate (two filters: Status and Amount) from the cached plan.
In SSMS you can also turn on "Include Actual Execution Plan" and look at the plan properties.
*****************************************************************************************/
USE TraceFlagDemo;
GO
TRUNCATE TABLE dbo.PlanCheck;
GO
-- 1. No hint: the CE of the database compat level (150)
SELECT COUNT(*) AS orders /* T1 no hint */
FROM dbo.Orders WHERE Status = 'C' AND Amount < 100;
GO
EXEC dbo.SavePlan 'T1 no hint';
GO
-- 2. QUERYTRACEON 9481: legacy CE for this one query (sysadmin only)
SELECT COUNT(*) AS orders /* T2 QUERYTRACEON 9481 */
FROM dbo.Orders WHERE Status = 'C' AND Amount < 100
OPTION (QUERYTRACEON 9481);
GO
EXEC dbo.SavePlan 'T2 QUERYTRACEON 9481';
GO
-- 3. USE HINT: same result, any user can do it (SQL Server 2016 SP1 and later)
SELECT COUNT(*) AS orders /* T3 USE HINT legacy CE */
FROM dbo.Orders WHERE Status = 'C' AND Amount < 100
OPTION (USE HINT ('FORCE_LEGACY_CARDINALITY_ESTIMATION'));
GO
EXEC dbo.SavePlan 'T3 USE HINT legacy CE';
GO
-- 4. A flag that is not a Query Optimizer flag: no error, no warning, silently ignored
SELECT COUNT(*) AS orders /* T4 QUERYTRACEON 3226 */
FROM dbo.Orders WHERE Status = 'C' AND Amount < 100
OPTION (QUERYTRACEON 3226);
GO
EXEC dbo.SavePlan 'T4 QUERYTRACEON 3226';
GO
-- 5. Database scoped configuration: the whole database, no restart, no sysadmin
--    (needs ALTER ANY DATABASE SCOPED CONFIGURATION). Note: changing it clears this database's plans.
ALTER DATABASE SCOPED CONFIGURATION SET LEGACY_CARDINALITY_ESTIMATION = ON;
GO
SELECT COUNT(*) AS orders /* T5 scoped config ON */
FROM dbo.Orders WHERE Status = 'C' AND Amount < 100;
GO
EXEC dbo.SavePlan 'T5 scoped config ON';
GO
-- 6. A query can override the database setting the other way
SELECT COUNT(*) AS orders /* T6 scoped ON + FORCE_DEFAULT */
FROM dbo.Orders WHERE Status = 'C' AND Amount < 100
OPTION (USE HINT ('FORCE_DEFAULT_CARDINALITY_ESTIMATION'));
GO
EXEC dbo.SavePlan 'T6 scoped ON + FORCE_DEFAULT';
GO
ALTER DATABASE SCOPED CONFIGURATION SET LEGACY_CARDINALITY_ESTIMATION = OFF;
GO
-- 7. Results, and the real answer
SELECT test, ce_version, est_rows AS estimated_rows,
       (SELECT COUNT(*) FROM dbo.Orders WHERE Status = 'C' AND Amount < 100) AS actual_rows
FROM dbo.PlanCheck ORDER BY test;
GO
-- 8. Typos: DBCC TRACEON takes ANY number in range, even one that means nothing
DBCC TRACEON (12345);
DBCC TRACESTATUS (12345);
DBCC TRACEOFF (12345);
GO
-- 9. ...but a number out of range is an error (2560), also in QUERYTRACEON
BEGIN TRY
    EXEC sys.sp_executesql N'SELECT COUNT(*) FROM dbo.Orders OPTION (QUERYTRACEON 99999);';
END TRY
BEGIN CATCH
    SELECT 'QUERYTRACEON 99999' AS tried, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH
GO
-- 10. Every USE HINT name this server knows
SELECT COUNT(*) AS use_hints_on_this_server FROM sys.dm_exec_valid_use_hints;
SELECT name FROM sys.dm_exec_valid_use_hints ORDER BY name;
GO
