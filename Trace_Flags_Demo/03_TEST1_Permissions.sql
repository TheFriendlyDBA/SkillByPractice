/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1 (part 2): who is allowed to use trace flags?
Lab server: VM05\SQL2019. Needs 01_Setup_Database.sql (login tf_demo, NOT sysadmin).
*****************************************************************************************/
USE TraceFlagDemo;
GO
-- As sa: switch one flag on globally so tf_demo has something to see.
DBCC TRACEON (3226, -1);
GO
EXECUTE AS LOGIN = 'tf_demo';
SELECT SUSER_SNAME() AS who, IS_SRVROLEMEMBER('sysadmin') AS is_sysadmin;
GO
-- 1. TRACESTATUS: public can read it
DBCC TRACESTATUS (-1);
GO
-- 2. TRACEON: needs sysadmin
BEGIN TRY
    DBCC TRACEON (3226);
END TRY
BEGIN CATCH
    SELECT 'DBCC TRACEON' AS tried, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH
GO
-- 3. QUERYTRACEON hint: also needs sysadmin. The check happens when the query COMPILES,
--    so TRY/CATCH only catches it when the query is compiled inside the TRY (sp_executesql).
BEGIN TRY
    EXEC sys.sp_executesql N'SELECT COUNT(*) AS orders FROM dbo.Orders WHERE CustomerID = 42 OPTION (QUERYTRACEON 9481);';
END TRY
BEGIN CATCH
    SELECT 'QUERYTRACEON 9481' AS tried, ERROR_NUMBER() AS error_number, ERROR_MESSAGE() AS error_message;
END CATCH
GO
-- 4. USE HINT: the same effect, no sysadmin needed
SELECT COUNT(*) AS orders FROM dbo.Orders WHERE CustomerID = 42 OPTION (USE HINT ('FORCE_LEGACY_CARDINALITY_ESTIMATION'));
GO
REVERT;
SELECT SUSER_SNAME() AS back_to;
DBCC TRACEOFF (3226, -1);
GO
