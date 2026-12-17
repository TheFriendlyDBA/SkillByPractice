/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 3 IN THE PLAN CACHE: local variable
The query uses @LocalRegionID, not the parameter, so nothing is sniffed: same 9,990-row estimate as fix 2.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

-- Put this fix's version of the procedure back, and run it once so its plan is cached.
CREATE OR ALTER PROCEDURE dbo.GetSalesByRegion
    @RegionID INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @LocalRegionID INT = @RegionID;

    SELECT ProductCategory, COUNT(*) AS SalesCount,
           SUM(SalesAmount) AS TotalSales, AVG(SalesAmount) AS AverageSale
    FROM dbo.SalesData
    WHERE RegionID = @LocalRegionID
    GROUP BY ProductCategory;
END;
GO
EXEC dbo.GetSalesByRegion @RegionID = 2;
GO

-- Read the cached (estimated) plan straight from the plan cache. Click query_plan to open it.
SELECT ps.execution_count, qp.query_plan
FROM sys.dm_exec_procedure_stats AS ps
CROSS APPLY sys.dm_exec_query_plan(ps.plan_handle) AS qp
WHERE ps.database_id = DB_ID() AND ps.object_id = OBJECT_ID('dbo.GetSalesByRegion');
