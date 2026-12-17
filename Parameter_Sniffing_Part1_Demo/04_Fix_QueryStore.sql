/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX A + B: Query Store, no code change. Useful when you can't touch the application code
or the procedure (vendor app, change freeze) and need to stop the pain right now.

Requires: 02_Reproduce_Problem.sql has been run (Query Store has both plans).
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

DECLARE @query_id BIGINT, @scan_plan BIGINT;

SELECT TOP (1) @query_id = q.query_id
FROM sys.query_store_query AS q
WHERE q.object_id = OBJECT_ID('dbo.GetCustomerOrders')
ORDER BY q.query_id;

SELECT TOP (1) @scan_plan = p.plan_id
FROM sys.query_store_plan AS p
WHERE p.query_id = @query_id
  AND p.plan_type_desc = 'Compiled Plan'          -- not a PSP dispatcher plan
  AND p.query_plan LIKE '%Clustered Index Scan%'
ORDER BY p.plan_id;

-------------------------------------------------------------------------------------------
-- FIX A: force the "safe" plan. The scan costs ~100-200 ms for everyone, but nobody waits
-- 20 seconds any more. Forcing buys STABILITY, not the best plan for every value.
-------------------------------------------------------------------------------------------

PRINT CONCAT('Forcing plan ', @scan_plan, ' for query ', @query_id);
EXEC sys.sp_query_store_force_plan @query_id = @query_id, @plan_id = @scan_plan;
GO

EXEC sp_recompile N'dbo.GetCustomerOrders';
GO
PRINT 'Forced plan, small customer first -- it still gets the scan plan (no 20-second trap later):';
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
GO

-- Undo Fix A before trying Fix B.
DECLARE @query_id BIGINT = (SELECT TOP (1) query_id FROM sys.query_store_query
                            WHERE object_id = OBJECT_ID('dbo.GetCustomerOrders') ORDER BY query_id);
DECLARE @plan_id BIGINT = (SELECT TOP (1) plan_id FROM sys.query_store_plan
                           WHERE query_id = @query_id AND is_forced_plan = 1);
EXEC sys.sp_query_store_unforce_plan @query_id = @query_id, @plan_id = @plan_id;
GO

-------------------------------------------------------------------------------------------
-- FIX B: a Query Store hint (SQL Server 2022+). Attach OPTION (RECOMPILE) to the query
-- without editing the procedure: every call gets a plan built for ITS value.
-- Cost: a fresh compile on every call (tens of ms here) -- fine for reports, not for a
-- procedure called thousands of times a second.
-------------------------------------------------------------------------------------------

DECLARE @query_id BIGINT = (SELECT TOP (1) query_id FROM sys.query_store_query
                            WHERE object_id = OBJECT_ID('dbo.GetCustomerOrders') ORDER BY query_id);
EXEC sys.sp_query_store_set_hints @query_id = @query_id, @query_hints = N'OPTION (RECOMPILE)';

SELECT CAST(query_id AS VARCHAR(8)) AS query_id, CAST(query_hint_text AS VARCHAR(30)) AS query_hint
FROM sys.query_store_query_hints;
GO

PRINT 'With the RECOMPILE hint: customer 2 should seek (~12 reads), customer 1 should scan:';
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
EXEC dbo.GetCustomerOrders @CustomerID = 1;
EXEC dbo.ShowLastCall;
EXEC dbo.GetCustomerOrders @CustomerID = 2;
EXEC dbo.ShowLastCall;
GO

-- Undo Fix B so the next file starts from the original problem.
DECLARE @query_id BIGINT = (SELECT TOP (1) query_id FROM sys.query_store_query
                            WHERE object_id = OBJECT_ID('dbo.GetCustomerOrders') ORDER BY query_id);
EXEC sys.sp_query_store_clear_hints @query_id = @query_id;
GO
