/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

PROBLEM: one cached plan, two very different regions.

Requires: 01_Setup_Database.sql has been run first.
Each call is followed by dbo.ShowLastCall: reads, time, plan shape, and what it was built for.
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

-------------------------------------------------------------------------------------------
-- ROUND 1: the giant region runs first, so its value is "sniffed" into the plan.
-------------------------------------------------------------------------------------------

PRINT 'Region 1 (9.9 million sales) compiles the plan: expect a clustered index scan.';
EXEC dbo.GetSalesByRegion @RegionID = 1;
EXEC dbo.ShowLastCall;
GO

PRINT 'Region 2 (100 sales) REUSES the scan plan: the whole table is read to find 100 rows.';
EXEC dbo.GetSalesByRegion @RegionID = 2;
EXEC dbo.ShowLastCall;
GO

-------------------------------------------------------------------------------------------
-- ROUND 2: throw the plan away and let the small region go first.
-------------------------------------------------------------------------------------------

EXEC sp_recompile N'dbo.GetSalesByRegion';   -- marks just this procedure for recompile
GO

PRINT 'Region 2 compiles the plan now: expect an index seek + key lookup, a few hundred reads.';
EXEC dbo.GetSalesByRegion @RegionID = 2;
EXEC dbo.ShowLastCall;
GO

PRINT 'Region 1 REUSES the seek plan: 9.9 million key lookups.';
EXEC dbo.GetSalesByRegion @RegionID = 1;
EXEC dbo.ShowLastCall;
GO
