/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

SEE IT IN THE PLAN: the same two rounds as 02, with actual execution plans (Ctrl+M).
Run one call at a time. In each plan look at the row counts: "actual of estimated".
Then right-click SELECT > Properties > Parameter List:
  Parameter Compiled Value = the value the cached plan was BUILT for (the sniffed value)
  Parameter Runtime Value  = the value THIS call passed in
*****************************************************************************************/

USE ParameterSniffingDemo;
GO

-- Query Store keeps every plan a query has used, with its run-time statistics.
-- SQL Server 2016 and later. On by default only for new databases on 2022 and later.
ALTER DATABASE ParameterSniffingDemo SET QUERY_STORE = ON
    (OPERATION_MODE = READ_WRITE, INTERVAL_LENGTH_MINUTES = 1, QUERY_CAPTURE_MODE = ALL);
GO

-- ROUND 1: region 2 (100 rows) compiles the plan ...
EXEC sp_recompile N'dbo.GetSalesByRegion';
EXEC dbo.GetSalesByRegion @RegionID = 2;
-- ... and region 1 (9.9 million rows) reuses it.
EXEC dbo.GetSalesByRegion @RegionID = 1;

-- ROUND 2: region 1 compiles the plan ...
EXEC sp_recompile N'dbo.GetSalesByRegion';
EXEC dbo.GetSalesByRegion @RegionID = 1;
-- ... and region 2 reuses it.
EXEC dbo.GetSalesByRegion @RegionID = 2;
