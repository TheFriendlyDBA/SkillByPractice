/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND: two plan cache checks for this database.
5a. Parameter-sensitive procedures: the same cached plan, but some calls read far more than
    others (max reads / min reads). These are the queries an adaptive join can help.
5b. Cached plans that already use an Adaptive Join: its estimated join type and the
    threshold (rows) where it switches from nested loops to hash.
    The ACTUAL join type is only in an actual plan, not in the cache.
Requires SQL Server 2017+ for 5b (adaptive joins).
*****************************************************************************************/

USE AdaptiveJoinDemo;
GO

-- 5a. Same plan, very different work per call
SELECT OBJECT_NAME(ps.object_id)                             AS procedure_name,
       ps.execution_count,
       ps.min_logical_reads,
       ps.max_logical_reads,
       ps.max_logical_reads / NULLIF(ps.min_logical_reads, 0) AS times_more_reads,
       ps.min_elapsed_time / 1000                            AS min_ms,
       ps.max_elapsed_time / 1000                            AS max_ms
FROM sys.dm_exec_procedure_stats AS ps
WHERE ps.database_id = DB_ID()
ORDER BY times_more_reads DESC;
GO

-- 5b. Cached plans with an Adaptive Join
WITH plans AS
(
    SELECT OBJECT_NAME(st.objectid, st.dbid) AS object_name,
           qs.execution_count,
           SUBSTRING(st.text, qs.statement_start_offset / 2 + 1, 120) AS query_text,
           TRY_CONVERT(xml, qp.query_plan) AS plan_xml
    FROM sys.dm_exec_query_stats AS qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
    CROSS APPLY sys.dm_exec_text_query_plan(qs.plan_handle, qs.statement_start_offset, qs.statement_end_offset) AS qp
    WHERE st.dbid = DB_ID()
)
SELECT p.object_name,
       p.execution_count,
       aj.n.value('@EstimatedJoinType', 'varchar(20)')      AS estimated_join_type,
       aj.n.value('@AdaptiveThresholdRows', 'float')        AS threshold_rows,
       aj.n.value('@EstimateRows', 'float')                 AS estimated_rows,
       p.query_text
FROM plans AS p
CROSS APPLY p.plan_xml.nodes('declare namespace sp="http://schemas.microsoft.com/sqlserver/2004/07/showplan";
                              //sp:RelOp[@IsAdaptive = 1]') AS aj(n)
ORDER BY p.object_name;
GO
