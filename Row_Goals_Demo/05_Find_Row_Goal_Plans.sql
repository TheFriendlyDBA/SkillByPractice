/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND: which cached plans used a row goal, and did they read far more than they returned?
SQL Server 2017+ (and 2016 SP2) writes EstimateRowsWithoutRowGoal into the plan for every
operator whose estimate was cut down by a row goal.
Look for: a row goal in the plan AND logical reads per row returned far above normal.
*****************************************************************************************/

USE RowGoalDemo;
GO

WITH plans AS
(
    SELECT qs.plan_handle,
           qs.execution_count,
           qs.last_rows,
           qs.last_logical_reads,
           qs.last_elapsed_time / 1000 AS last_ms,
           SUBSTRING(st.text, qs.statement_start_offset / 2 + 1, 200) AS query_text,
           TRY_CONVERT(xml, qp.query_plan) AS plan_xml
    FROM sys.dm_exec_query_stats AS qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
    CROSS APPLY sys.dm_exec_text_query_plan(qs.plan_handle, qs.statement_start_offset, qs.statement_end_offset) AS qp
    WHERE st.text LIKE '%dbo.Orders%'
      AND st.text NOT LIKE '%dm_exec%'
)
SELECT query_text,
       last_rows,
       last_logical_reads,
       last_logical_reads / NULLIF(last_rows, 0) AS reads_per_row,
       last_ms,
       plan_xml.exist('declare namespace p="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
                       //p:RelOp[@EstimateRowsWithoutRowGoal]') AS has_row_goal
FROM plans
ORDER BY reads_per_row DESC;
GO
