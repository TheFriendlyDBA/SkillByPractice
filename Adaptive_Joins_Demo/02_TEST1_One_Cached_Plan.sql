/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 1: the old way. One cached plan for every store (compatibility level 140, no columnstore).
Problem:  the best join depends on how many orders come in. A few rows: nested loops (one
          seek into Products per order). Many rows: hash join (read Products once).
          A stored procedure compiles once, for the first value it sees, and keeps that plan.
Symptoms: 1a  small shop first: a nested loops plan is cached. Fine for 1,000 rows,
              but the big store then does 200,000 seeks into Products: over half a
              million reads instead of about 12,000.
          1b  big store first: a hash plan is cached. Now every small shop reads all
              200,000 products to sum 1,000 orders.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE AdaptiveJoinDemo;
GO
SET STATISTICS IO, TIME ON;
GO

-- 1a. Small shop first (store 2: 1,000 orders), then the big store (store 1: 200,000 orders)
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
EXEC dbo.StoreSales @StoreID = 2;
EXEC dbo.StoreSales @StoreID = 1;
GO

-- 1b. Throw the plan away. Big store first this time, then the small shop.
EXEC sp_recompile 'dbo.StoreSales';
EXEC dbo.StoreSales @StoreID = 1;
EXEC dbo.StoreSales @StoreID = 2;
GO
