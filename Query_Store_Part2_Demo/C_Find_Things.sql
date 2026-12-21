/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SECTION C: FIND ANYTHING IN QUERY STORE
Problem:  "The app is slow" - but which procedure, which statement in it, which parameter value,
          which plan? Query Store has the answer, if you know where to look.
Solution: object_id -> procedure, offsets -> the exact line, plan XML -> compiled parameter values,
          query_hash -> the same query saved many times, context settings -> SET options.

Needs: 01 setup + workload 03 (TEST 1) + 04 (TEST 2). Run one section at a time.
C9 needs 2019+.
*****************************************************************************************/

USE QueryStoreDemo;
GO

-- C0. A few more kinds of queries to find: trigger, function, sp_executesql, a dropped procedure
EXEC dbo.UpdateCustomer @CustomerID = 10;                       -- fires trg_Customers_Audit
SELECT dbo.fn_CustomerOrderCount(10) AS orders_of_customer_10;   -- function with its own query
EXEC sys.sp_executesql N'SELECT COUNT(*) FROM dbo.Orders WHERE Amount > @min',
                       N'@min decimal(10,2)', @min = 450;        -- parameterized by the app
GO
CREATE OR ALTER PROCEDURE dbo.OldReport AS
SET NOCOUNT ON;
SELECT TOP (5) CustomerID, COUNT(*) AS orders FROM dbo.Orders GROUP BY CustomerID ORDER BY orders DESC;
GO
EXEC dbo.OldReport;
GO
DROP PROCEDURE dbo.OldReport;                                    -- C4: gone, but not from Query Store
GO

-- C1. FIND A STORED PROCEDURE: every statement of one procedure, slowest first
DECLARE @proc sysname = N'dbo.GetCustomerOrders';
SELECT q.query_id,
       OBJECT_SCHEMA_NAME(q.object_id) + '.' + OBJECT_NAME(q.object_id) AS procedure_name,
       COUNT(DISTINCT p.plan_id)                                           AS plans,
       SUM(rs.count_executions)                                            AS executions,
       CAST(SUM(rs.avg_duration * rs.count_executions) / NULLIF(SUM(rs.count_executions), 0) / 1000.0 AS decimal(12,2)) AS avg_ms,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS decimal(14,0)) AS total_ms,
       LEFT(qt.query_sql_text, 80)                                         AS statement_text
FROM sys.query_store_query          AS q
JOIN sys.query_store_query_text     AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan           AS p  ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats  AS rs ON rs.plan_id = p.plan_id
WHERE q.object_id = OBJECT_ID(@proc)
GROUP BY q.query_id, q.object_id, qt.query_sql_text
ORDER BY total_ms DESC;
GO
-- ...and the other way round: which procedure does query_id N belong to? (top 10 by total time)
SELECT TOP (10) q.query_id,
       CASE WHEN q.object_id = 0 THEN '(ad-hoc)'
            ELSE ISNULL(OBJECT_SCHEMA_NAME(q.object_id) + '.' + OBJECT_NAME(q.object_id),
                        CONCAT('(dropped object ', q.object_id, ')')) END AS belongs_to,
       o.type_desc,
       CAST(SUM(rs.avg_duration * rs.count_executions) / 1000.0 AS decimal(14,0)) AS total_ms
FROM sys.query_store_query          AS q
JOIN sys.query_store_plan           AS p  ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats  AS rs ON rs.plan_id = p.plan_id
LEFT JOIN sys.objects               AS o  ON o.object_id = q.object_id
GROUP BY q.query_id, q.object_id, o.type_desc
ORDER BY total_ms DESC;
GO

-- C2. Where is the statement INSIDE the procedure? Offsets are in bytes of the procedure's text
-- (nvarchar = 2 bytes per character); -1 as end offset means "to the end".
SELECT q.query_id,
       OBJECT_NAME(q.object_id) AS object_name,
       1 + LEN(LEFT(m.definition, q.last_compile_batch_offset_start / 2))
         - LEN(REPLACE(LEFT(m.definition, q.last_compile_batch_offset_start / 2), CHAR(10), '')) AS line_number,
       SUBSTRING(m.definition, q.last_compile_batch_offset_start / 2 + 1,
                 CASE WHEN q.last_compile_batch_offset_end = -1 THEN 4000
                      ELSE (q.last_compile_batch_offset_end - q.last_compile_batch_offset_start) / 2 + 1 END) AS statement_in_procedure
FROM sys.query_store_query AS q
JOIN sys.sql_modules       AS m ON m.object_id = q.object_id
WHERE q.object_id IN (OBJECT_ID('dbo.SalesByMonth'), OBJECT_ID('dbo.UpdateCustomer'));
GO

-- C3. Ad-hoc vs procedure vs trigger vs function vs sp_executesql
SELECT q.query_id,
       CASE WHEN q.object_id = 0 THEN '(none: ad-hoc or sp_executesql)'
            ELSE ISNULL(OBJECT_NAME(q.object_id), CONCAT('(dropped object ', q.object_id, ')')) END AS object_name,
       ISNULL(o.type_desc, '-')               AS object_type,
       q.query_parameterization_type_desc     AS parameterization,
       LEFT(qt.query_sql_text, 70)            AS query_text
FROM sys.query_store_query      AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
LEFT JOIN sys.objects           AS o  ON o.object_id = q.object_id
WHERE (q.object_id IN (OBJECT_ID('dbo.trg_Customers_Audit'), OBJECT_ID('dbo.UpdateCustomer'),
                       OBJECT_ID('dbo.fn_CustomerOrderCount'))
       OR qt.query_sql_text LIKE N'%Amount > @min%'
       OR qt.query_sql_text LIKE N'%fn_CustomerOrderCount(10)%')
  AND qt.query_sql_text NOT LIKE N'%query[_]store%'
ORDER BY q.query_id;
-- Expected: the trigger and the function each show their own name; sp_executesql = object 0 with
-- parameterization "User" and the parameter list at the start of the text: (@min decimal(10,2)).
GO

-- C4. A dropped procedure: its queries, plans and numbers stay until cleanup removes them
SELECT q.query_id, q.object_id, OBJECT_NAME(q.object_id) AS name_now,
       LEFT(qt.query_sql_text, 70) AS query_text, q.last_execution_time
FROM sys.query_store_query      AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE q.object_id > 0 AND OBJECT_NAME(q.object_id) IS NULL;
-- Expected: the OldReport query with name_now = NULL (the history survived the DROP).
GO

-- C5. FIND A QUERY BY ITS TEXT
-- (a) LIKE: simple, works for most cases
SELECT q.query_id, OBJECT_NAME(q.object_id) AS object_name, LEFT(qt.query_sql_text, 90) AS query_text
FROM sys.query_store_query_text AS qt
JOIN sys.query_store_query      AS q ON q.query_text_id = qt.query_text_id
WHERE qt.query_sql_text LIKE N'%GROUP BY DATEFROMPARTS%'
  AND qt.query_sql_text NOT LIKE N'%query[_]store%';
GO
-- (b) An auto-parameterized ad-hoc query is stored in a DIFFERENT form than you typed it:
SELECT CustomerName FROM dbo.Customers WHERE CustomerID = 77;
GO
--     Query Store keeps "(@1 tinyint)SELECT [CustomerName] FROM [dbo].[Customers] WHERE [CustomerID]=@1".
--     LIKE on what you typed finds nothing. The function turns your text into the stored handle:
SELECT q.query_id, q.query_parameterization_type_desc, qt.query_sql_text
FROM sys.query_store_query_text AS qt
JOIN sys.query_store_query      AS q ON q.query_text_id = qt.query_text_id
JOIN sys.fn_stmt_sql_handle_from_sql_stmt(
         N'SELECT CustomerName FROM dbo.Customers WHERE CustomerID = 77', 2) AS h   -- 2 = simple parameterization
  ON h.statement_sql_handle = qt.statement_sql_handle;
GO

-- C6. The same query saved hundreds of times: literals instead of parameters.
-- TEST 1 ran an ad-hoc report with a different literal each time. Same query_hash, many query_ids:
SELECT TOP (5) CONVERT(varchar(20), q.query_hash, 1) AS query_hash,
       COUNT(DISTINCT q.query_id)      AS query_ids,
       COUNT(DISTINCT p.query_plan_hash) AS different_plans,
       MIN(LEFT(qt.query_sql_text, 60)) AS example_text
FROM sys.query_store_query      AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
JOIN sys.query_store_plan       AS p  ON p.query_id = q.query_id
GROUP BY q.query_hash
HAVING COUNT(DISTINCT q.query_id) > 1
ORDER BY query_ids DESC;
GO
-- Fix 1: PARAMETERIZATION FORCED for the database: the literals become parameters, ONE query_id.
ALTER DATABASE QueryStoreDemo SET PARAMETERIZATION FORCED;
GO
DECLARE @i int = 1, @sql nvarchar(400);
WHILE @i <= 20
BEGIN
    SET @sql = N'SELECT COUNT(*) AS orders FROM dbo.Orders AS o JOIN dbo.Customers AS c ON c.CustomerID = o.CustomerID WHERE c.CustomerID = '
             + CAST(30000 + @i AS nvarchar(10)) + N';';   -- no variables: FORCED skips statements with variables
    EXEC (@sql);
    SET @i += 1;
END
GO
SELECT q.query_id, q.query_parameterization_type_desc, LEFT(qt.query_sql_text, 110) AS query_text
FROM sys.query_store_query      AS q
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE q.query_parameterization_type_desc = 'Forced'
  AND qt.query_sql_text NOT LIKE N'%query[_]store%';
-- Expected: one row, parameterization Forced, the literal replaced by @0.
GO
ALTER DATABASE QueryStoreDemo SET PARAMETERIZATION SIMPLE;     -- back to the default
GO

-- C7. SET options decoded (why one text has several query_ids). Bit values: sys.dm_exec_plan_attributes docs.
SELECT cs.context_settings_id, CAST(cs.set_options AS int) AS set_options,
       STUFF(CONCAT(
         CASE WHEN CAST(cs.set_options AS int) & 1    = 1    THEN ', ANSI_PADDING' END,
         CASE WHEN CAST(cs.set_options AS int) & 8    = 8    THEN ', CONCAT_NULL_YIELDS_NULL' END,
         CASE WHEN CAST(cs.set_options AS int) & 16   = 16   THEN ', ANSI_WARNINGS' END,
         CASE WHEN CAST(cs.set_options AS int) & 32   = 32   THEN ', ANSI_NULLS' END,
         CASE WHEN CAST(cs.set_options AS int) & 64   = 64   THEN ', QUOTED_IDENTIFIER' END,
         CASE WHEN CAST(cs.set_options AS int) & 128  = 128  THEN ', ANSI_NULL_DFLT_ON' END,
         CASE WHEN CAST(cs.set_options AS int) & 256  = 256  THEN ', ANSI_NULL_DFLT_OFF' END,
         CASE WHEN CAST(cs.set_options AS int) & 4096 = 4096 THEN ', ARITHABORT' END,
         CASE WHEN CAST(cs.set_options AS int) & 8192 = 8192 THEN ', NUMERIC_ROUNDABORT' END,
         CASE WHEN CAST(cs.set_options AS int) & 1024 = 1024 THEN ', TriggerOneRow (trigger code)' END,
         CASE WHEN CAST(cs.set_options AS int) & 131072 = 131072 THEN ', UPON (PARAMETERIZATION FORCED)' END,
         CASE WHEN CAST(cs.set_options AS int) & 2    = 2    THEN ', ParallelPlan' END,
         CASE WHEN CAST(cs.set_options AS int) & 4    = 4    THEN ', FORCEPLAN' END), 1, 2, '') AS options_on,
       cs.language_id, cs.date_format, cs.date_first,
       (SELECT COUNT(*) FROM sys.query_store_query AS q WHERE q.context_settings_id = cs.context_settings_id) AS queries
FROM sys.query_context_settings AS cs;
GO

-- C8. SEE THE PARAMETERS IN THE EXECUTION PLAN: the value each plan was COMPILED for.
-- Query Store keeps the estimated plan; its ParameterList has ParameterCompiledValue.
WITH XMLNAMESPACES (DEFAULT 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
SELECT p.query_id, p.plan_id, p.is_forced_plan,
       pr.n.value('@Column', 'sysname')                  AS parameter,
       pr.n.value('@ParameterDataType', 'sysname')       AS data_type,
       pr.n.value('@ParameterCompiledValue', 'nvarchar(200)') AS compiled_value,
       CASE WHEN p.query_plan LIKE N'%Lookup="1"%' THEN 'seek + lookup' ELSE 'scan' END AS plan_shape,
       p.last_compile_start_time
FROM sys.query_store_plan  AS p
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
CROSS APPLY (SELECT TRY_CAST(p.query_plan AS xml) AS x) AS px
CROSS APPLY px.x.nodes('//ParameterList/ColumnReference') AS pr(n)
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
ORDER BY p.plan_id;
-- Expected after TEST 2: the seek plan was compiled for a normal customer, the scan plan for (1).
-- In SSMS: open the plan, right-click the SELECT operator > Properties > Parameter List.
GO

-- C9. RUNTIME parameter values are NOT in Query Store (it keeps estimated plans, compiled values only).
-- Where to get the value a call actually used:
--   * The ACTUAL execution plan (SSMS: Ctrl+M, then run): Parameter List shows Compiled AND Runtime value.
--   * Extended Events (rpc_completed / module_end) or the application log.
-- The "last actual plan" (2019+, LAST_QUERY_PLAN_STATS) adds real row counts, memory and spills to the
-- cached plan, but in our lab it did NOT include ParameterRuntimeValue.
-- Actual plan in T-SQL: the second call reuses the plan compiled for the first one.
EXEC dbo.GetCustomerOrders @CustomerID = 780;   -- compiles (if not cached) for 780
GO
SET STATISTICS XML ON;                          -- same as Ctrl+M: returns the actual plan
EXEC dbo.GetCustomerOrders @CustomerID = 781;
SET STATISTICS XML OFF;
-- Click the plan > right-click SELECT > Properties > Parameter List:
-- Parameter Compiled Value = the value the plan was built for, Parameter Runtime Value = (781).
GO

-- C10. Open a plan from Query Store: CAST the text to xml, click it in SSMS = graphical plan.
-- Then right-click the plan > Save Execution Plan As... (.sqlplan) to keep or share it.
SELECT p.plan_id, TRY_CAST(p.query_plan AS xml) AS click_me
FROM sys.query_store_plan AS p
JOIN sys.query_store_query AS q ON q.query_id = p.query_id
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders');
GO

-- C11. Search inside the plans: which queries use an index, do a key lookup or a scan,
-- convert a column (implicit conversion), or ask for a missing index?
-- First an app bug: it sends nvarchar for a varchar column, so every Status value is converted.
-- (SSMS shows a warning triangle only when the conversion affects estimates or a seek.)
EXEC sys.sp_executesql N'SELECT COUNT(*) FROM dbo.Orders WHERE Status = @s', N'@s nvarchar(10)', @s = N'Paid';
GO
SELECT q.query_id, p.plan_id, ISNULL(OBJECT_NAME(q.object_id), '(ad-hoc)') AS object_name,
       CASE WHEN p.query_plan LIKE N'%Index="[[]IX_Orders_CustomerID]"%' THEN 'yes' ELSE '' END AS uses_IX_Orders_CustomerID,
       CASE WHEN p.query_plan LIKE N'%Lookup="1"%'                    THEN 'yes' ELSE '' END AS key_lookup,
       CASE WHEN p.query_plan LIKE N'%PhysicalOp="Clustered Index Scan"%'
              OR p.query_plan LIKE N'%PhysicalOp="Table Scan"%'       THEN 'yes' ELSE '' END AS full_scan,
       CASE WHEN TRY_CAST(p.query_plan AS xml).exist('declare default element namespace "http://schemas.microsoft.com/sqlserver/2004/07/showplan";
                 //Convert[@Implicit="1"]/ScalarOperator/Identifier/ColumnReference[@Table]') = 1
            THEN 'yes' ELSE '' END AS column_converted,
       CASE WHEN p.query_plan LIKE N'%<MissingIndexes>%'               THEN 'yes' ELSE '' END AS missing_index,
       LEFT(qt.query_sql_text, 60) AS query_text
FROM sys.query_store_plan       AS p
JOIN sys.query_store_query      AS q  ON q.query_id = p.query_id
JOIN sys.query_store_query_text AS qt ON qt.query_text_id = q.query_text_id
WHERE (p.query_plan LIKE N'%IX_Orders_CustomerID%' OR p.query_plan LIKE N'%CONVERT[_]IMPLICIT%'
       OR p.query_plan LIKE N'%<MissingIndexes>%')
  AND q.object_id >= 0 AND qt.query_sql_text NOT LIKE N'%query[_]store%' AND qt.query_sql_text NOT LIKE N'%dm[_]exec%'
  AND qt.query_sql_text NOT LIKE N'SELECT c.CustomerName, o.Amount%'      -- skip TEST 1's 236 ad-hoc copies
ORDER BY column_converted DESC, missing_index DESC, uses_IX_Orders_CustomerID DESC;
-- column_converted = a COLUMN is converted (CONVERT_IMPLICIT on the column side): no index seek possible.
GO

-- C12. New queries (first seen in the last hour) and queries that stopped running
SELECT 'new in the last hour' AS status, q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(dropped)') AS object_name,
       MIN(rs.first_execution_time) AS first_seen, MAX(rs.last_execution_time) AS last_seen
FROM sys.query_store_query AS q
JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
GROUP BY q.query_id, q.object_id
HAVING MIN(rs.first_execution_time) > DATEADD(HOUR, -1, SYSDATETIMEOFFSET())
   AND COUNT(*) > 0 AND q.object_id > 0
UNION ALL
SELECT 'not run for 10+ minutes', q.query_id, ISNULL(OBJECT_NAME(q.object_id), '(dropped)'),
       MIN(rs.first_execution_time), MAX(rs.last_execution_time)
FROM sys.query_store_query AS q
JOIN sys.query_store_plan AS p ON p.query_id = q.query_id
JOIN sys.query_store_runtime_stats AS rs ON rs.plan_id = p.plan_id
WHERE q.object_id > 0
GROUP BY q.query_id, q.object_id
HAVING MAX(rs.last_execution_time) < DATEADD(MINUTE, -10, SYSDATETIMEOFFSET())
ORDER BY status, first_seen;
-- On a real server use days, not minutes: "new since the release" and "stopped since the release".
GO
