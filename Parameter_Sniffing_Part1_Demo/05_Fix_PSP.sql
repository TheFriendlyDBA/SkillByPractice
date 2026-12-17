/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX C: Parameter Sensitive Plan (PSP) optimization -- SQL Server 2022+, compatibility 160+.
SQL Server sees the skew in the statistics histogram and caches up to three plan
"variants" (low / medium / high row counts) behind a small dispatcher plan.

Requires: 01-04 have been run (04 removes its forced plan and hint at the end).
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = ON;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;   -- this database only
GO

PRINT 'PSP on, small customer first again (this is the order that hurt us in 02):';
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
PRINT 'Big customer -- PSP should route it to a different variant (a scan), not 2.1M reads:';
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;

-------------------------------------------------------------------------------------------
-- What PSP built: one parent query, a dispatcher plan, and one child query per variant.
-------------------------------------------------------------------------------------------

SELECT
    CAST(v.parent_query_id        AS VARCHAR(6))   AS parent_query,
    CAST(v.dispatcher_plan_id     AS VARCHAR(6))   AS dispatcher_plan,
    CAST(v.query_variant_query_id AS VARCHAR(6))   AS variant_query,
    CAST(p.plan_id                AS VARCHAR(6))   AS plan_id,
    CAST(p.plan_type_desc         AS VARCHAR(20))  AS plan_type,
    CAST(CASE WHEN p.query_plan LIKE '%Lookup="1"%'           THEN 'Seek + Key Lookup'
              WHEN p.query_plan LIKE '%Clustered Index Scan%' THEN 'Clustered Index Scan'
              ELSE p.plan_type_desc END AS VARCHAR(20)) AS plan_shape,
    CAST(SUM(rs.count_executions) AS VARCHAR(5))   AS runs,
    CAST(FORMAT(MAX(rs.max_logical_io_reads), 'N0') AS VARCHAR(10)) AS most_reads
FROM sys.query_store_query_variant AS v
JOIN sys.query_store_plan          AS p  ON p.query_id = v.query_variant_query_id
LEFT JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
GROUP BY v.parent_query_id, v.dispatcher_plan_id, v.query_variant_query_id,
         p.plan_id, p.plan_type_desc, p.query_plan
ORDER BY v.query_variant_query_id;
GO

-- Turn PSP back off so 06 shows the index fix on its own.
ALTER DATABASE SCOPED CONFIGURATION SET PARAMETER_SENSITIVE_PLAN_OPTIMIZATION = OFF;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO
