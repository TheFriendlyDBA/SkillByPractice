/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WORKLOAD - TEST 3 (window 1 of 2): the blocker.
Problem:  a transaction updates one customer and stays open for 30 seconds.
Symptoms: queries that read that customer wait on a LOCK. Query Store (2017+) records the wait
          per query: "Query Wait Statistics" report, category Lock.
Run this in its OWN query window, then start 05b_Workload_TEST3_Waiter.sql in a second window
within a few seconds. This window commits by itself after 30 seconds.
*****************************************************************************************/

-- ===== QUERY WINDOW 1 =====
USE QueryStoreDemo;
GO
BEGIN TRANSACTION;
    EXEC dbo.UpdateCustomer @CustomerID = 1;      -- locks customer 1
    WAITFOR DELAY '00:00:30';                     -- "forgot to commit" for 30 seconds
COMMIT;
PRINT 'TEST 3 blocker: committed, locks released.';
GO
