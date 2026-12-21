/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 5 (part 3): after the rolling restart of AG01 with -T12606 on both replicas.
Lab: VM03 + VM01, SQL Server 2022, database AdventureWorks2014 (Query Store already ON).
Query Store for readable secondaries is a LIMITED PREVIEW in SQL Server 2022, not for production.
Each PART says which replica to connect to (by name, not the listener).
*****************************************************************************************/

/* ===== PART A (window 1: VM03, primary) ===== */
USE master;
GO
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (12606, -1);          -- Global = 1, from -T12606
GO
-- Turn on Query Store for the secondaries (run on the primary)
ALTER DATABASE AdventureWorks2014 FOR SECONDARY SET QUERY_STORE = ON (OPERATION_MODE = READ_WRITE);
GO
SELECT d.name, d.is_query_store_on FROM sys.databases AS d WHERE d.name = 'AdventureWorks2014';
GO

/* ===== PART B (window 2: VM01, secondary) ===== */
USE master;
GO
SELECT @@SERVERNAME AS replica, sqlserver_start_time FROM sys.dm_os_sys_info;
DBCC TRACESTATUS (12606, -1);
GO
USE AdventureWorks2014;
GO
-- Lab finding: right after the ALTER the secondary still shows OFF / OFF; it needs a few seconds to arrive.
WAITFOR DELAY '00:00:20';
-- Microsoft Learn: expect READ_CAPTURE_SECONDARY, READ_CAPTURE_SECONDARY, 8
SELECT desired_state_desc, actual_state_desc, readonly_reason FROM sys.database_query_store_options;
GO
-- A read-only report query that runs ONLY on the secondary, 20 times
DECLARE @i int = 1, @n int;
WHILE @i <= 20
BEGIN
    SELECT TOP (5) @n = COUNT(*) /* TF_SECONDARY_VIDEO */
    FROM Sales.SalesOrderHeader AS h
    JOIN Sales.Customer AS c ON c.CustomerID = h.CustomerID
    JOIN Person.Person  AS p ON p.BusinessEntityID = c.PersonID
    GROUP BY p.LastName ORDER BY COUNT(*) DESC;
    SET @i += 1;
END
SELECT 'ran 20 times on' AS info, @@SERVERNAME AS replica;
GO

/* ===== PART C (window 1: VM03, primary) ===== */
USE AdventureWorks2014;
GO
-- The secondary sends its runtime stats to the primary on ITS flush interval (flush_interval_seconds,
-- 300 here): in the lab they arrived about 6 minutes after the runs. Wait, then rerun the SELECT below.
WAITFOR DELAY '00:00:30';
EXEC sys.sp_query_store_flush_db;
GO
-- The secondary's query is stored here, on the primary, tagged with the replica group
SELECT q.query_id, rs.replica_group_id, r.role_type, SUM(rs.count_executions) AS executions
FROM sys.query_store_query_text AS t
JOIN sys.query_store_query AS q ON q.query_text_id = t.query_text_id
JOIN sys.query_store_plan  AS p ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
LEFT JOIN sys.query_store_replicas AS r ON r.replica_group_id = rs.replica_group_id
WHERE t.query_sql_text LIKE N'%TF[_]SECONDARY[_]VIDEO%' AND t.query_sql_text NOT LIKE N'%query_store_query_text%'
GROUP BY q.query_id, rs.replica_group_id, r.role_type;
GO
-- Replica groups Query Store knows about (lab: EMPTY on SQL 2022 16.0.4235.2, so role_type above is NULL)
SELECT replica_group_id, role_type, replica_name FROM sys.query_store_replicas;
GO
