/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

BONUS (emergency only): remove the bad plan for ONE procedure -- never the whole cache.
The next call compiles a new plan for its own value. The problem comes back the next time
an unlucky value compiles first, so follow up with a real fix.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

-- Put the original procedure back (no fix), and let the small region compile first.
CREATE OR ALTER PROCEDURE dbo.GetSalesByRegion
    @RegionID INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT ProductCategory,
           COUNT(*)         AS SalesCount,
           SUM(SalesAmount) AS TotalSales,
           AVG(SalesAmount) AS AverageSale
    FROM dbo.SalesData
    WHERE RegionID = @RegionID
    GROUP BY ProductCategory;
END;
GO
EXEC dbo.GetSalesByRegion @RegionID = 2;
EXEC dbo.ShowLastCall;
GO

-- Find this procedure's plan in the cache, and free just that plan.
DECLARE @plan_handle VARBINARY(64);

SELECT @plan_handle = ps.plan_handle
FROM sys.dm_exec_procedure_stats AS ps
WHERE ps.database_id = DB_ID() AND ps.object_id = OBJECT_ID('dbo.GetSalesByRegion');

SELECT @plan_handle AS plan_handle_to_free;
DBCC FREEPROCCACHE (@plan_handle);   -- one plan only. Never run DBCC FREEPROCCACHE with no argument.
GO

PRINT 'Region 1 compiles a fresh plan for itself: expect a scan.';
EXEC dbo.GetSalesByRegion @RegionID = 1;
EXEC dbo.ShowLastCall;
GO
