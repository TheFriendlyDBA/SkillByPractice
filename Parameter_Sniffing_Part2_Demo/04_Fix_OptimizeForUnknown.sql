/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 2: OPTIMIZE FOR UNKNOWN -- ignore the value passed in; plan for the "average" region.

+ One stable, predictable plan, compiled once.
- Average = total rows / number of regions = 10,000,000 / 1,001 = about 9,990 rows.
  That plan suits the 1,000 small regions, not the giant one. Works on SQL Server 2008+.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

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
    GROUP BY ProductCategory
    OPTION (OPTIMIZE FOR (@RegionID UNKNOWN));   -- plan for the average, not the sniffed value
END;
GO

PRINT 'Region 1 runs FIRST, but its value is ignored: expect the average-region plan.';
EXEC dbo.GetSalesByRegion @RegionID = 1;
EXEC dbo.ShowLastCall;
GO

PRINT 'Region 2 reuses the same plan.';
EXEC dbo.GetSalesByRegion @RegionID = 2;
EXEC dbo.ShowLastCall;
GO
