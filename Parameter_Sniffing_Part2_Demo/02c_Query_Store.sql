/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIND IT IN PRODUCTION: Query Store keeps every plan a query has used.
One query with two plans, and wildly different reads, is the fingerprint of parameter sniffing.
Needs Query Store ON (02b turns it on). SQL Server 2016 and later.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan'),
plans AS (
    SELECT p.plan_id,
           CASE WHEN x.plan_xml.exist('//IndexScan[@Lookup=1]') = 1
                THEN 'Seek + Key Lookup' ELSE 'Clustered Index Scan' END AS plan_shape,
           x.plan_xml.value('(//ParameterList/ColumnReference/@ParameterCompiledValue)[1]',
                            'varchar(20)')                                AS compiled_for
    FROM sys.query_store_query AS q
    JOIN sys.query_store_plan  AS p ON p.query_id = q.query_id
    CROSS APPLY (SELECT TRY_CONVERT(XML, p.query_plan) AS plan_xml) AS x
    WHERE q.object_id = OBJECT_ID('dbo.GetSalesByRegion')
)
SELECT pl.plan_id, pl.plan_shape, pl.compiled_for,
       SUM(rs.count_executions)        AS runs,
       MIN(rs.min_logical_io_reads)    AS min_reads,
       MAX(rs.max_logical_io_reads)    AS max_reads,
       MAX(rs.max_duration) / 1000     AS max_ms
FROM plans AS pl
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = pl.plan_id
GROUP BY pl.plan_id, pl.plan_shape, pl.compiled_for
ORDER BY pl.plan_id;
