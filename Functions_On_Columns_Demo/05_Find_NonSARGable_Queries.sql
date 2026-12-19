/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT: which queries scan when they should seek? No need to re-run anything.
Run TEST 1-3 first so the plans are in the cache and in Query Store.
  Part 1: plan cache. Highest reads per execution, with two flags read from the plan:
          does it scan an index, and does it have a CONVERT warning?
  Part 2: Query Store. The same idea, and it survives a restart.
Look for: high reads for few rows returned, and a scan of an index on the column
in the WHERE clause.
*****************************************************************************************/

USE SargDemo;
GO

-- Part 1: plan cache
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT TOP (10)
    qs.execution_count                                  AS Execs,
    qs.total_logical_reads / qs.execution_count         AS AvgReads,
    qs.total_rows / qs.execution_count                  AS AvgRows,
    CASE WHEN qp.query_plan.exist('//RelOp[@PhysicalOp="Index Scan"]') = 1
         THEN 'yes' ELSE '' END                         AS IndexScan,
    CASE WHEN qp.query_plan.exist('//PlanAffectingConvert') = 1
         THEN 'yes' ELSE '' END                         AS ConvertWarning,
    SUBSTRING(st.text, qs.statement_start_offset / 2 + 1,
        (CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(st.text)
              ELSE qs.statement_end_offset END - qs.statement_start_offset) / 2 + 1) AS QueryText
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
CROSS APPLY sys.dm_exec_query_plan(qs.plan_handle) AS qp
WHERE qp.query_plan.exist('//Object[@Database="[SargDemo]"]') = 1
  AND qp.query_plan.exist('//StmtSimple[@StatementType="SELECT"]') = 1
  AND st.text LIKE '%WHERE%'
  AND st.text NOT LIKE '%sys.%'
ORDER BY AvgReads DESC;
GO

-- Part 2: Query Store
SELECT TOP (10)
    SUM(rs.count_executions)                                         AS Execs,
    CAST(SUM(rs.avg_logical_io_reads * rs.count_executions)
         / SUM(rs.count_executions) AS bigint)                       AS AvgReads,
    CAST(SUM(rs.avg_rowcount * rs.count_executions)
         / SUM(rs.count_executions) AS bigint)                       AS AvgRows,
    qt.query_sql_text                                                AS QueryText
FROM sys.query_store_query_text AS qt
JOIN sys.query_store_query      AS q  ON q.query_text_id = qt.query_text_id
JOIN sys.query_store_plan       AS p  ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE qt.query_sql_text LIKE '%SELECT%WHERE%'
  AND qt.query_sql_text NOT LIKE '%INSERT%'
  AND qt.query_sql_text NOT LIKE '%sys.%'
GROUP BY qt.query_sql_text
ORDER BY AvgReads DESC;
GO
