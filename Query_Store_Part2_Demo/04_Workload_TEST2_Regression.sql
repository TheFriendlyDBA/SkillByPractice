/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WORKLOAD - TEST 2: the plan regression.
Problem:  the cached plan of dbo.GetCustomerOrders is thrown away (here: sp_recompile; in real life a
          statistics update, a restart, a failover or memory pressure). The next call happens to be
          the BIG customer, so the new plan is a full scan. Every normal customer now scans 1,000,000 rows.
Symptoms: same procedure, same code, suddenly much slower and far more reads; a second plan_id for
          the same query_id in Query Store; it tops the "Regressed Queries" report.
Solution: G_Fix_Slow_Queries.sql (force the old plan, or a Query Store hint).
Runs about 2 minutes. Run 03 first, so Query Store has the "good" history to compare with.
SSMS: keep "Discard results after execution" ticked (see 03).
*****************************************************************************************/

USE QueryStoreDemo;
GO
SET NOCOUNT ON;

EXEC sp_recompile N'dbo.GetCustomerOrders';      -- the plan is thrown away
GO

EXEC dbo.GetCustomerOrders @CustomerID = 1;      -- unlucky: the big customer compiles the new plan
GO

DECLARE @i int = 1, @cust int,
        @end datetime2 = DATEADD(SECOND, 120, SYSDATETIME());

WHILE SYSDATETIME() < @end AND @i <= 20000    -- bounded: 2 minutes or 20,000 loops
BEGIN
    SET @cust = 2 + ABS(CHECKSUM(NEWID())) % 40000;
    EXEC dbo.GetCustomerOrders @CustomerID = @cust;   -- normal customers, now on the scan plan
    SET @i += 1;
    WAITFOR DELAY '00:00:00.010';
END

PRINT CONCAT('TEST 2 done: ', @i - 1, ' calls on the regressed plan.');
GO
