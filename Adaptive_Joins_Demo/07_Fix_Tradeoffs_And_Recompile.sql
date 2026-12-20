/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

FIX 2 and the trade-offs.
7a  The cost of an adaptive join: memory. The plan reserves a memory grant big enough for
    the hash join, even on the calls that run nested loops. Compare the Memory Grant of the
    adaptive plan (small shop call) with a plain nested loops plan.
    (Memory grant feedback, on by default in 2019+ and turned off in this demo, shrinks an
    oversized grant over the next runs.)
7b  No batch mode? (Standard edition, or a plan built for few rows.) OPTION (RECOMPILE)
    builds a fresh plan for every call: nested loops for the small shop, hash for the big
    store. Works on every edition and version. The cost: a compile on every call (CPU),
    so keep it for queries that don't run thousands of times a second.
7c  How to turn adaptive joins off for one query or one database, if one ever hurts.
Turn on "Include Actual Execution Plan" (Ctrl+M) before you run it.
*****************************************************************************************/

USE AdaptiveJoinDemo;
GO
-- Back to the plain rowstore tables at level 150
DROP INDEX IF EXISTS NCCI_Orders ON dbo.Orders;
GO
ALTER DATABASE AdaptiveJoinDemo SET COMPATIBILITY_LEVEL = 150;
GO
SET STATISTICS IO, TIME ON;
GO

-- 7a. Adaptive plan (built for the big store), then the small shop: look at its Memory Grant.
--     Then a plain nested loops plan for the same small shop.
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
EXEC dbo.StoreSales @StoreID = 1;
EXEC dbo.StoreSales @StoreID = 2;
EXEC sp_recompile 'dbo.StoreSales';
EXEC dbo.StoreSales @StoreID = 2;
GO

-- 7b. A copy of the procedure with OPTION (RECOMPILE): a new plan on every call
CREATE OR ALTER PROCEDURE dbo.StoreSales_Recompile @StoreID int
AS
SET NOCOUNT ON;
SELECT p.Category,
       COUNT(*)      AS Orders,
       SUM(o.Amount) AS Sales
FROM dbo.Orders AS o
JOIN dbo.Products AS p ON p.ProductID = o.ProductID
WHERE o.StoreID = @StoreID
GROUP BY p.Category
ORDER BY p.Category
OPTION (RECOMPILE);
GO
EXEC dbo.StoreSales_Recompile @StoreID = 2;
EXEC dbo.StoreSales_Recompile @StoreID = 1;
GO

-- 7c. Turning adaptive joins off (not run here, shown for reference)
-- One query:     OPTION (USE HINT ('DISABLE_BATCH_MODE_ADAPTIVE_JOINS'))
-- One database:  ALTER DATABASE SCOPED CONFIGURATION SET BATCH_MODE_ADAPTIVE_JOINS = OFF;   -- 2019+
--                (SQL Server 2017: SET DISABLE_BATCH_MODE_ADAPTIVE_JOINS = ON)
GO
