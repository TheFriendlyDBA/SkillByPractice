/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: the same procedure at compatibility level 150 (SQL Server 2019 and later).
Solution: level 150 adds batch mode on rowstore, and with batch mode the optimizer can build
          an ADAPTIVE JOIN. It reads the outer rows first and counts them:
          below the Adaptive Threshold Rows it runs nested loops, at or above it, a hash join.
          The choice is made at run time, on every call, from the same cached plan.
Symptoms to look for in the actual plan (Adaptive Join operator, right-click > Properties):
          Estimated Join Type, Actual Join Type, Adaptive Threshold Rows, Actual Number of Rows.
          2a  big store first: Adaptive Join. The small shop then reuses it and runs nested loops.
          2b  small shop first: NO adaptive join. Batch mode on rowstore only starts when the
              optimizer expects a lot of rows, so a plan built for 1,000 rows is a plain
              nested loops plan, and the big store is slow again.
Requires Enterprise or Developer edition (batch mode on rowstore and adaptive joins).
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE AdaptiveJoinDemo;
GO
ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 150;   -- SQL Server 2019 behaviour
GO
SET STATISTICS IO, TIME ON;
GO

-- 2a. Big store first, then the small shop
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
EXEC dbo.StoreSales @StoreID = 1;
EXEC dbo.StoreSales @StoreID = 2;
GO

-- 2b. Small shop first, then the big store
EXEC sp_recompile 'dbo.StoreSales';
EXEC dbo.StoreSales @StoreID = 2;
EXEC dbo.StoreSales @StoreID = 1;
GO
