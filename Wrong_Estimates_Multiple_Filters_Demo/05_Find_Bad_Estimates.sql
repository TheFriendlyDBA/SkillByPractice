/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT: queries whose estimate is far from what they really returned.
The plan cache keeps each query's estimated rows (in the plan) and the rows it returned
last time (last_rows), plus memory grant and spills. A big ratio = a bad estimate.
In a live actual plan, compare "Actual Number of Rows" with "Estimated Number of Rows".
Requires: VIEW SERVER STATE (SQL Server 2016 SP2 / 2017 or later for the spill columns).
*****************************************************************************************/

USE EstimateDemo;
GO

WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan'),
q AS
(
    SELECT  TRY_CONVERT(xml, tqp.query_plan)
                .value('(//StmtSimple/@StatementEstRows)[1]', 'float') AS est_rows,
            qs.last_rows,
            qs.last_grant_kb,
            qs.last_spills,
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
       CAST(ROUND(est_rows, 0) AS int)                       AS est_rows,
       last_rows,
       CAST(last_rows / NULLIF(est_rows, 0) AS decimal(10,1)) AS times_more,
       last_grant_kb,
       last_spills,
       query_text
FROM q
ORDER BY times_more DESC;
GO
