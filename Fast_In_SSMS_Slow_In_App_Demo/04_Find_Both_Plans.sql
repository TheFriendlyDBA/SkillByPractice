/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SYMPTOMS: one stored procedure, two plans.
  Part A: the plan cache shows two entries that differ only in their SET options.
  Part B: Query Store shows the same thing (run it after the Query Store GUI walkthrough).
*****************************************************************************************/

-------------------------------------------------------------------------------------------
-- Part A: the plan cache. Run from master, so this query itself stays out of the demo
-- database's Query Store.
-- set_options is a bit mask; bit 4096 is ARITHABORT.
-- ParameterCompiledValue is the carrier the plan was built for.
-------------------------------------------------------------------------------------------
USE master;
GO

WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT CASE WHEN CAST(pa.value AS INT) & 4096 = 4096 THEN 'ON (SSMS)' ELSE 'OFF (app)' END AS ArithAbort,
       CAST(pa.value AS INT)                        AS set_options,
       qp.query_plan.value('(//ParameterList/ColumnReference/@ParameterCompiledValue)[1]',
                           'NVARCHAR(20)')          AS CompiledForCarrier,
       ps.execution_count                           AS Executions,
       ps.total_elapsed_time / ps.execution_count / 1000 AS AvgElapsedMs
FROM sys.dm_exec_procedure_stats AS ps
CROSS APPLY sys.dm_exec_plan_attributes(ps.plan_handle) AS pa
CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle)      AS qp
WHERE ps.database_id = DB_ID('ShippingDemo')
  AND ps.object_id   = OBJECT_ID('ShippingDemo.dbo.usp_GetShipmentsByCarrier')
  AND pa.attribute   = 'set_options';
GO

-------------------------------------------------------------------------------------------
-- Part B: Query Store.
-- In the GUI the procedure's SELECT shows up twice: Query Store keeps queries with
-- different SET options as different query IDs. This query shows why.
-------------------------------------------------------------------------------------------
USE ShippingDemo;
GO

SELECT q.query_id,
       p.plan_id,
       CASE WHEN CAST(cs.set_options AS INT) & 4096 = 4096 THEN 'ON (SSMS)' ELSE 'OFF (app)' END AS ArithAbort,
       CAST(cs.set_options AS INT) AS set_options,
       SUM(rs.count_executions)                                          AS Executions,
       CAST(SUM(rs.avg_duration * rs.count_executions)
            / NULLIF(SUM(rs.count_executions), 0) / 1000 AS DECIMAL(10,1)) AS AvgDurationMs
FROM sys.query_store_query            AS q
JOIN sys.query_context_settings       AS cs ON cs.context_settings_id = q.context_settings_id
JOIN sys.query_store_plan             AS p  ON p.query_id = q.query_id
LEFT JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE q.object_id = OBJECT_ID('dbo.usp_GetShipmentsByCarrier')
GROUP BY q.query_id, p.plan_id, cs.set_options
ORDER BY q.query_id, p.plan_id;
GO
