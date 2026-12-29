/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

Which procedures were cancelled (Aborted), how long they ran, and what they waited for.
*****************************************************************************************/
USE TimeoutDemo;
GO
CREATE OR ALTER PROCEDURE dbo.ShowQueryStore AS
SET NOCOUNT ON;
SELECT OBJECT_NAME(q.object_id) AS procedure_name, rs.execution_type_desc AS outcome,
       SUM(rs.count_executions) AS runs,
       CAST(SUM(rs.avg_duration * rs.count_executions) / SUM(rs.count_executions) / 1000 AS int) AS avg_ms,
       CAST(SUM(rs.avg_cpu_time * rs.count_executions) / SUM(rs.count_executions) / 1000 AS int) AS avg_cpu_ms,
       (SELECT TOP (1) CONCAT(ws.wait_category_desc, ' ', SUM(ws.total_query_wait_time_ms), ' ms')
        FROM sys.query_store_wait_stats AS ws
        WHERE ws.plan_id = p.plan_id AND ws.execution_type = rs.execution_type
        GROUP BY ws.wait_category_desc
        ORDER BY SUM(ws.total_query_wait_time_ms) DESC) AS biggest_wait
FROM sys.query_store_runtime_stats AS rs
JOIN sys.query_store_plan  AS p ON p.plan_id  = rs.plan_id
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE OBJECT_NAME(q.object_id) IN ('CustomerReport', 'CustomerReport_Fast', 'AddPayment')
GROUP BY q.object_id, p.plan_id, rs.execution_type, rs.execution_type_desc
ORDER BY procedure_name, outcome;
GO
