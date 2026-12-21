/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: creates (or recreates) the TraceFlagDemo database and the login tf_demo (NOT sysadmin).
Lab server: VM05\SQL2019 (also works on 2017, 2022, 2025).
tf_demo gets a random password nobody knows: we only use it with EXECUTE AS LOGIN.
*****************************************************************************************/
USE master;
GO
IF DB_ID('TraceFlagDemo') IS NOT NULL
BEGIN
    ALTER DATABASE TraceFlagDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TraceFlagDemo;
END
CREATE DATABASE TraceFlagDemo;
ALTER DATABASE TraceFlagDemo SET RECOVERY SIMPLE;
GO
USE TraceFlagDemo;
GO
-- 100,000 orders, 1,000 customers. Fixed data (no NEWID), so every run gives the same numbers.
CREATE TABLE dbo.Orders
(
    OrderID    int IDENTITY PRIMARY KEY,
    CustomerID int           NOT NULL,
    Status     char(1)       NOT NULL,   -- 'C' = cancelled (10%), 'S' = shipped
    Amount     decimal(10,2) NOT NULL    -- 0.00 to 499.99
);
WITH n AS (SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
           FROM sys.all_columns a CROSS JOIN sys.all_columns b)
INSERT dbo.Orders (CustomerID, Status, Amount)
SELECT n % 1000 + 1,
       CASE WHEN n % 10 = 3 THEN 'C' ELSE 'S' END,
       (n * 7919) % 50000 / 100.0
FROM n;
CREATE INDEX IX_Orders_Customer ON dbo.Orders (CustomerID);

-- Small table for the truncation test (flag 460).
CREATE TABLE dbo.ShortName (Name varchar(5) NOT NULL);
GO
-- Helper for TEST 1: take a small COPY_ONLY backup, then count the
-- "Database backed up" lines for TraceFlagDemo in the current error log, before and after.
CREATE OR ALTER PROCEDURE dbo.BackupAndCount @label varchar(60)
AS
SET NOCOUNT ON;
CREATE TABLE #log (LogDate datetime, ProcessInfo nvarchar(50), Text nvarchar(max));
INSERT #log EXEC sys.sp_readerrorlog 0, 1, N'Database backed up', N'TraceFlagDemo';
DECLARE @before int = (SELECT COUNT(*) FROM #log);
BACKUP DATABASE TraceFlagDemo TO DISK = 'TraceFlagDemo_TF.bak' WITH COPY_ONLY, INIT;
WAITFOR DELAY '00:00:01';   -- give the error log a moment
DELETE #log;
INSERT #log EXEC sys.sp_readerrorlog 0, 1, N'Database backed up', N'TraceFlagDemo';
SELECT @label AS test, @@SPID AS session_id, @before AS log_lines_before, COUNT(*) AS log_lines_after,
       CASE WHEN COUNT(*) > @before THEN 'backup WAS logged' ELSE 'backup NOT logged' END AS result
FROM #log;
GO
-- Helper for TEST 4: saves the CE version and row estimate of the cached plan whose text has @tag.
-- (Changing a database scoped configuration clears the database's cached plans, so we save each
--  plan right after its query runs.)
CREATE TABLE dbo.PlanCheck (test varchar(60), ce_version int, est_rows decimal(10,1), saved_at datetime2(0) DEFAULT SYSDATETIME());
GO
CREATE OR ALTER PROCEDURE dbo.SavePlan @tag varchar(60)
AS
SET NOCOUNT ON;
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
INSERT dbo.PlanCheck (test, ce_version, est_rows)
SELECT TOP (1) @tag,
       p.query_plan.value('(//StmtSimple/@CardinalityEstimationModelVersion)[1]', 'int'),
       p.query_plan.value('(//RelOp[@PhysicalOp="Clustered Index Scan"]/@EstimateRows)[1]', 'float')
FROM sys.dm_exec_query_stats AS s
CROSS APPLY sys.dm_exec_sql_text(s.sql_handle) AS t
CROSS APPLY sys.dm_exec_query_plan(s.plan_handle) AS p
WHERE t.text LIKE '%/* ' + @tag + ' */%' AND t.text NOT LIKE '%SavePlan%'
ORDER BY s.last_execution_time DESC;
GO
-- A login that is NOT sysadmin (random password, never shown).
USE master;
GO
IF SUSER_ID('tf_demo') IS NOT NULL DROP LOGIN tf_demo;
DECLARE @p nvarchar(100) = CONVERT(nvarchar(36), NEWID()) + N'Aa1!';
DECLARE @s nvarchar(max) = N'CREATE LOGIN tf_demo WITH PASSWORD = ' + QUOTENAME(@p, '''') + N', CHECK_POLICY = OFF;';
EXEC (@s);
GO
USE TraceFlagDemo;
CREATE USER tf_demo FOR LOGIN tf_demo;
ALTER ROLE db_datareader ADD MEMBER tf_demo;
GO
SELECT DB_NAME() AS db, COUNT(*) AS orders, COUNT(DISTINCT CustomerID) AS customers FROM dbo.Orders;
