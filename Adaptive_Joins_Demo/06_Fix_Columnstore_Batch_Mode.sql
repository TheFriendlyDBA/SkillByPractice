/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 1: give the query batch mode with a columnstore index.
Solution: SQL Server 2017 (level 140) only uses batch mode when a table in the query has a
          columnstore index. With one, the optimizer can build an Adaptive Join, and it does
          so even when the plan is built for the small shop (the case level 150 missed in TEST 2b).
          6a  level 140 (2017 behaviour) + columnstore: small shop first, then the big store.
          6b  the other way round: big store first, then the small shop.
Trade-off: a columnstore index is another index to store and maintain on every insert,
          update and delete. Test it on a copy of your workload first.
Requires Enterprise or Developer edition for adaptive joins.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE AdaptiveJoinDemo;
GO
ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 140;   -- SQL Server 2017 behaviour
GO

-- A nonclustered columnstore index on the columns the query reads
CREATE NONCLUSTERED COLUMNSTORE INDEX NCCI_Orders ON dbo.Orders (StoreID, ProductID, Amount);
GO
SET STATISTICS IO, TIME ON;
GO

-- 6a. Small shop first, then the big store
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
EXEC dbo.StoreSales @StoreID = 2;
EXEC dbo.StoreSales @StoreID = 1;
GO

-- 6b. Big store first, then the small shop
EXEC sp_recompile 'dbo.StoreSales';
EXEC dbo.StoreSales @StoreID = 1;
EXEC dbo.StoreSales @StoreID = 2;
GO
