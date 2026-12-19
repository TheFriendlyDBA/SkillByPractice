/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

HOW TO FIND IT without re-running anything: search the plan cache.

Lists cached statements that read a table variable (its name starts with @), with the
row count the optimizer planned for, and what the statement actually costs on
average. A tiny estimate next to big reads and long run times is the red flag.

Cached plans keep only estimates, not actual row counts. That is enough here:
"estimated 1 row" on a table variable plus millions of reads tells the story.
Works on SQL Server 2017 and later. Reading plan XML costs CPU on a busy server:
keep the TOP small, or filter by database first.

Requires: 01_Setup_Database.sql, and the report run at least once (TEST 1).
*****************************************************************************************/

USE OrderPickDemo;
GO

WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan'),
cached AS
(
    SELECT  qs.execution_count,
            qs.total_logical_reads / qs.execution_count     AS avg_logical_reads,
            qs.total_elapsed_time / qs.execution_count / 1000 AS avg_elapsed_ms,
            OBJECT_NAME(st.objectid, st.dbid)                AS procedure_name,
            TRY_CONVERT(xml, tqp.query_plan)                 AS plan_xml
    FROM sys.dm_exec_query_stats AS qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
    CROSS APPLY sys.dm_exec_text_query_plan(qs.plan_handle,
                                            qs.statement_start_offset,
                                            qs.statement_end_offset) AS tqp
    WHERE st.dbid = DB_ID()
)
SELECT TOP (10)
        c.procedure_name,
        tv.op.value('(*/Object/@Table)[1]', 'nvarchar(128)') AS table_variable,
        tv.op.value('@EstimateRows', 'float')                AS estimated_rows,
        c.execution_count,
        c.avg_logical_reads,
        c.avg_elapsed_ms
FROM cached AS c
CROSS APPLY c.plan_xml.nodes('//RelOp[IndexScan/Object[substring(@Table, 1, 2) = "[@"]  or TableScan/Object[substring(@Table, 1, 2) = "[@"]]') AS tv(op)
ORDER BY c.avg_logical_reads DESC;
GO
