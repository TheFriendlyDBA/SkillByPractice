/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT on your own server (the whole instance, every database).
5a. How much of the plan cache is single-use plans, by type, in MB.
5b. The same query again and again with a new number: one query_hash, many plans.
5c. Compilations compared with batch requests since the last restart.
    Close to 1 compilation per batch = almost no plan reuse.
Requires: VIEW SERVER STATE (SQL Server 2008 or later).
*****************************************************************************************/

USE PlanCacheDemo;
GO

-- For this demo only: the app sends its 1,000 customer summaries again
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
EXEC dbo.RunAppQueries
     @Query = N'SELECT c.CustomerName, COUNT(*) AS Orders, SUM(o.Amount) AS Total
FROM dbo.Customers AS c
JOIN dbo.Orders AS o ON o.CustomerID = c.CustomerID
WHERE c.CustomerID = @id
GROUP BY c.CustomerName;',
     @Calls = 1000,
     @Style = 'literal';
GO

-- 5a. Single-use plans by type
SELECT objtype,
       COUNT(*)                                                    AS plans,
       SUM(CASE WHEN usecounts = 1 THEN 1 ELSE 0 END)              AS single_use_plans,
       CAST(SUM(CAST(size_in_bytes AS bigint)) / 1048576.0 AS decimal(10,1)) AS total_mb,
       CAST(SUM(CASE WHEN usecounts = 1 THEN CAST(size_in_bytes AS bigint) ELSE 0 END)
            / 1048576.0 AS decimal(10,1))                          AS single_use_mb
FROM sys.dm_exec_cached_plans
GROUP BY objtype
ORDER BY total_mb DESC;
GO

-- 5b. One query, many plans
SELECT TOP (10)
       qs.query_hash,
       COUNT(DISTINCT qs.plan_handle) AS plans,
       SUM(qs.execution_count)        AS executions,
       MIN(SUBSTRING(st.text, qs.statement_start_offset / 2 + 1, 120)) AS sample_text
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
GROUP BY qs.query_hash
HAVING COUNT(DISTINCT qs.plan_handle) > 1
ORDER BY plans DESC;
GO

-- 5c. Compilations per batch since the last restart
SELECT MAX(CASE WHEN counter_name = 'Batch Requests/sec'   THEN cntr_value END) AS batch_requests,
       MAX(CASE WHEN counter_name = 'SQL Compilations/sec' THEN cntr_value END) AS compilations,
       CAST(1.0 * MAX(CASE WHEN counter_name = 'SQL Compilations/sec' THEN cntr_value END)
                / MAX(CASE WHEN counter_name = 'Batch Requests/sec'   THEN cntr_value END)
            AS decimal(5,2))                                                    AS compiles_per_batch
FROM sys.dm_os_performance_counters
WHERE object_name LIKE '%SQL Statistics%'
  AND counter_name IN ('Batch Requests/sec', 'SQL Compilations/sec');
GO
