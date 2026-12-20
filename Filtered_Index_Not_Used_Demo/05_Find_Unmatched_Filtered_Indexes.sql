/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT on your own server.
5a. Every filtered index in this database, its filter, and whether the filter column is
    missing from the index (missing = key lookups when a query returns or re-checks it).
5b. Cached plans that COULD have used a filtered index but didn't because of a parameter or
    variable. SQL Server writes this into the plan as <UnmatchedIndexes> (and the SELECT
    operator shows a warning). Look at last_logical_reads.
Requires: VIEW SERVER STATE for 5b.
*****************************************************************************************/

USE FilteredIndexDemo;
GO

-- 5a. Filtered indexes and their columns
SELECT OBJECT_NAME(i.object_id) AS table_name,
       i.name                   AS index_name,
       i.filter_definition,
       STUFF((SELECT ', ' + c.name + CASE WHEN ic.is_included_column = 1 THEN ' (incl)' ELSE '' END
              FROM sys.index_columns AS ic
              JOIN sys.columns AS c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
              WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
              ORDER BY ic.is_included_column, ic.key_ordinal
              FOR XML PATH('')), 1, 2, '') AS index_columns,
       STUFF((SELECT ', ' + c.name
              FROM sys.columns AS c
              WHERE c.object_id = i.object_id
                AND CHARINDEX(QUOTENAME(c.name), i.filter_definition) > 0
                AND NOT EXISTS (SELECT 1 FROM sys.index_columns AS ic
                                WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
                                  AND ic.column_id = c.column_id)
              FOR XML PATH('')), 1, 2, '') AS filter_columns_not_in_index
FROM sys.indexes AS i
WHERE i.has_filter = 1;
GO

-- 5b. Cached plans with UnmatchedIndexes (a filtered index that a parameter or variable blocked)
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan'),
plans AS
(
    SELECT qs.execution_count,
           qs.last_rows,
           qs.last_logical_reads,
           SUBSTRING(st.text, qs.statement_start_offset / 2 + 1, 200) AS query_text,
           TRY_CONVERT(xml, qp.query_plan) AS plan_xml
    FROM sys.dm_exec_query_stats AS qs
    CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
    CROSS APPLY sys.dm_exec_text_query_plan(qs.plan_handle, qs.statement_start_offset, qs.statement_end_offset) AS qp
    CROSS APPLY (SELECT CAST(value AS int) AS dbid
                 FROM sys.dm_exec_plan_attributes(qs.plan_handle)
                 WHERE attribute = 'dbid') AS pa
    WHERE pa.dbid = DB_ID()
      AND qp.query_plan LIKE '%UnmatchedIndexes%'   -- cheap text test before the XML work
)
SELECT query_text,
       plan_xml.value('(//UnmatchedIndexes/Parameterization/Object/@Index)[1]', 'sysname') AS unmatched_index,
       execution_count,
       last_rows,
       last_logical_reads
FROM plans
WHERE plan_xml.exist('//UnmatchedIndexes') = 1
ORDER BY last_logical_reads DESC;
GO
