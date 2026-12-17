/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 1 IN THE PLAN CACHE: OPTION (RECOMPILE)
No Parameter Compiled Value: the value is written into the plan as a constant (RegionID = 2),
because the plan is rebuilt for every call.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

-- Put this fix's version of the procedure back, and run it once so its plan is cached.
CREATE OR ALTER PROCEDURE dbo.GetSalesByRegion
    @RegionID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT ProductCategory, COUNT(*) AS SalesCount,
           SUM(SalesAmount) AS TotalSales, AVG(SalesAmount) AS AverageSale
    FROM dbo.SalesData
    WHERE RegionID = @RegionID
    GROUP BY ProductCategory
    OPTION (RECOMPILE);
END;
GO
EXEC dbo.GetSalesByRegion @RegionID = 2;
GO

-- Read the cached (estimated) plan straight from the plan cache. Click query_plan to open it.
SELECT ps.execution_count, qp.query_plan
FROM sys.dm_exec_procedure_stats AS ps
CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle) AS qp
WHERE ps.database_id = DB_ID() AND ps.object_id = OBJECT_ID('dbo.GetSalesByRegion');
