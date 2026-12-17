/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 1: OPTION (RECOMPILE) -- build a fresh plan for every call, for that call's value.

+ Each region gets the plan that suits it.
- Every call pays to compile. Fine for a report run a few times an hour; costly for a
  procedure called thousands of times a second. Works on SQL Server 2005 and later.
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
    OPTION (RECOMPILE);   -- new plan on every call
END;
GO

PRINT 'Region 2: expect a seek + key lookup built for 100 rows.';
EXEC dbo.GetSalesByRegion @RegionID = 2;
EXEC dbo.ShowLastCall;
GO

PRINT 'Region 1: expect a scan built for 9.9 million rows -- no plan reuse.';
EXEC dbo.GetSalesByRegion @RegionID = 1;
EXEC dbo.ShowLastCall;
GO
