/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT: queries that compute a window function over many rows, then throw most of them away.
5a. In the plan cache, find plans with a Sequence Project (the operator that computes
    ROW_NUMBER, RANK and friends). Compare the rows the window was planned for
    (window_rows) with the rows the query really returned last time (last_rows).
    late_filter = 1 means a Filter sits ABOVE the window: a filter that was not pushed down.
    Many window rows, few returned rows, lots of reads = suspect.
5b. Which views use window functions (OVER ... PARTITION BY)? Those are the ones to check.
Requires: VIEW SERVER STATE for 5a.
*****************************************************************************************/

USE WindowViewDemo;
GO

-- 5a. Plans that number many more rows than they return, most reads first
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan'),
q AS
(
    SELECT  TRY_CONVERT(xml, tqp.query_plan) AS plan_xml,
            qs.last_rows,
            qs.last_logical_reads,
            qs.last_elapsed_time / 1000 AS last_ms,
            SUBSTRING(st.text, qs.statement_start_offset / 2 + 1,
                ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(st.text)
                  ELSE qs.statement_end_offset END) - qs.statement_start_offset) / 2 + 1) AS query_text
    FROM sys.dm_exec_query_stats AS qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
    CROSS APPLY sys.dm_exec_text_query_plan(qs.plan_handle,
                qs.statement_start_offset, qs.statement_end_offset) AS tqp
    CROSS APPLY (SELECT CAST(value AS int) AS dbid
                 FROM sys.dm_exec_plan_attributes(qs.plan_handle)
                 WHERE attribute = 'dbid') AS pa
    WHERE pa.dbid = DB_ID()
      AND st.text NOT LIKE '%sys.%'
)
SELECT TOP (10)
       CAST(plan_xml.value('max(//RelOp[@PhysicalOp="Sequence Project"]/@EstimateRows)', 'float') AS int)
                                                                        AS window_rows,
       last_rows,
       last_logical_reads,
       last_ms,
       plan_xml.exist('//RelOp[@PhysicalOp="Filter"]//RelOp[@PhysicalOp="Sequence Project"]')
                                                                        AS late_filter,
       query_text
FROM q
WHERE plan_xml.exist('//RelOp[@PhysicalOp="Sequence Project"]') = 1
ORDER BY last_logical_reads DESC;
GO

-- 5b. Views that use a window function
SELECT OBJECT_SCHEMA_NAME(m.object_id) AS schema_name,
       OBJECT_NAME(m.object_id)        AS view_name
FROM sys.sql_modules AS m
JOIN sys.views       AS v ON v.object_id = m.object_id
WHERE m.definition LIKE '%OVER%(%PARTITION BY%';
GO
