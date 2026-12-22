/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SETUP: a small demo database with one report procedure (run once)
The procedure builds a #temp table, adds an index to it, uses it and drops it.
The index stops SQL Server from caching the temp table, so every call creates and drops
tempdb metadata (rows in system tables like sysschobjs and sysallocunits).
Requires: SQL Server 2019 or later (memory-optimized tempdb metadata), a lab instance you may restart.
*****************************************************************************************/
USE master;
GO
IF DB_ID(N'TempdbDemo') IS NOT NULL
BEGIN
    ALTER DATABASE TempdbDemo SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TempdbDemo;
END
GO
CREATE DATABASE TempdbDemo;
ALTER DATABASE TempdbDemo SET RECOVERY SIMPLE;
GO
USE TempdbDemo;
GO
CREATE TABLE dbo.LoadResults (session_id int, calls int, at datetime2 DEFAULT SYSDATETIME());
GO
CREATE OR ALTER PROCEDURE dbo.usp_ShopReport
AS
SET NOCOUNT ON;
CREATE TABLE #work (id int NOT NULL, amount money NOT NULL);
CREATE INDEX ix_work ON #work (id);            -- DDL after CREATE TABLE: no temp table caching
INSERT #work (id, amount) VALUES (1, 10), (2, 20), (3, 30);
SELECT @@ROWCOUNT AS rows_added INTO #done;    -- a second temp table, as real reports do
DROP TABLE #work, #done;
GO
