/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT: cached plans that build an eager index spool.
In the plan XML the operator is a RelOp with PhysicalOp="Index Spool" and LogicalOp="Eager Spool".
Its seek predicate is the column it seeks on (the index key), and its output list is the
columns it carries (the INCLUDE list). That is the recipe for the index SQL Server wanted.
Requires: VIEW SERVER STATE. Reading plan XML is heavy: on a busy server, run it off-peak.
*****************************************************************************************/

USE SpoolDemo;
GO

WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan'),
q AS
(
    SELECT  qs.execution_count,
            qs.total_elapsed_time / qs.execution_count / 1000 AS avg_ms,
            qs.total_logical_reads / qs.execution_count       AS avg_reads,
            TRY_CONVERT(xml, tqp.query_plan)                  AS plan_xml,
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
      AND tqp.query_plan LIKE '%LogicalOp="Eager Spool"%'
)
SELECT  q.execution_count,
        q.avg_ms,
        q.avg_reads,
        sp.n.value('(.//Object/@Table)[1]', 'sysname')                       AS spool_on_table,
        k.seek_columns,
        o.output_columns,
        CAST(sp.n.value('(Spool/RelOp/@EstimateRows)[1]', 'float') AS bigint) AS rows_copied,
        q.query_text
FROM q
CROSS APPLY q.plan_xml.nodes('//RelOp[@PhysicalOp="Index Spool"][@LogicalOp="Eager Spool"]') AS sp(n)
CROSS APPLY (SELECT STRING_AGG(c.n.value('@Column', 'sysname'), ', ') AS seek_columns
             FROM sp.n.nodes('Spool//RangeColumns/ColumnReference') AS c(n)) AS k
CROSS APPLY (SELECT STRING_AGG(c.n.value('@Column', 'sysname'), ', ') AS output_columns
             FROM sp.n.nodes('OutputList/ColumnReference') AS c(n)) AS o
ORDER BY q.avg_ms * q.execution_count DESC;
GO
