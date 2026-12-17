/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 3: copy the parameter into a local variable -- the optimizer can't see its value,
so it plans for the average region. Same result as FIX 2, the "old-school" way.

+ Works on every version, no hints needed.
- Same trade-off as OPTIMIZE FOR UNKNOWN, and it hides the intent from the next developer.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

CREATE OR ALTER PROCEDURE dbo.GetSalesByRegion
    @RegionID INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @LocalRegionID INT = @RegionID;   -- value hidden from the optimizer

    SELECT ProductCategory,
           COUNT(*)         AS SalesCount,
           SUM(SalesAmount) AS TotalSales,
           AVG(SalesAmount) AS AverageSale
    FROM dbo.SalesData
    WHERE RegionID = @LocalRegionID
    GROUP BY ProductCategory;
END;
GO

PRINT 'Region 2: expect the same average-region estimate (about 9,990 rows) and plan as FIX 2.';
EXEC dbo.GetSalesByRegion @RegionID = 2;
EXEC dbo.ShowLastCall;
GO

-- Region 1 would reuse this same plan -- the same 9.9 million key lookups as in FIX 2.
