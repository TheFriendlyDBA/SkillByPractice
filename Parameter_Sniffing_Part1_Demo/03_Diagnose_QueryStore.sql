/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

DIAGNOSE: Query Store keeps every plan the procedure ever used, with its runtime stats.
One query with two (or more) plans and wildly different reads is the sniffing signature.

Requires: 02_Reproduce_Problem.sql has been run. Read-only.
GUI equivalent: database > Query Store > "Queries With High Variation" or
"Top Resource Consuming Queries", then pick the query and compare its plans.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

SELECT
    CAST(q.query_id AS VARCHAR(5))                              AS query_id,
    CAST(p.plan_id  AS VARCHAR(5))                              AS plan_id,
    CAST(CASE WHEN p.query_plan LIKE '%Lookup="1"%'           THEN 'Seek + Key Lookup'
              WHEN p.query_plan LIKE '%Clustered Index Scan%' THEN 'Clustered Index Scan'
              ELSE p.plan_type_desc END AS VARCHAR(20))         AS plan_shape,
    CAST(REPLACE(REPLACE(TRY_CAST(p.query_plan AS XML).value('declare namespace p="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
        (//p:ParameterList/p:ColumnReference/@ParameterCompiledValue)[1]', 'varchar(20)'), '(', ''), ')', '') AS VARCHAR(8)) AS compiled_for,
    CAST(SUM(rs.count_executions) AS VARCHAR(5))                AS runs,
    CAST(FORMAT(MIN(rs.min_duration) / 1000.0, 'N0') AS VARCHAR(8)) AS fastest_ms,
    CAST(FORMAT(MAX(rs.max_duration) / 1000.0, 'N0') AS VARCHAR(8)) AS slowest_ms,
    CAST(FORMAT(MIN(rs.min_logical_io_reads), 'N0') AS VARCHAR(10)) AS fewest_reads,
    CAST(FORMAT(MAX(rs.max_logical_io_reads), 'N0') AS VARCHAR(10)) AS most_reads
FROM sys.query_store_query         AS q
JOIN sys.query_store_plan          AS p  ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
GROUP BY q.query_id, p.plan_id, p.plan_type_desc, p.query_plan
ORDER BY p.plan_id;
GO
