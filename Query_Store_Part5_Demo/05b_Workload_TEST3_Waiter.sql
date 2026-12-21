/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

WORKLOAD - TEST 3 (window 2 of 2): the waiter.
Start 05a_Workload_TEST3_Blocker.sql in another window first.
dbo.SalesByMonth reads every customer, so it waits for the blocker's lock on customer 1.
It runs 3 times: the first call waits (Lock wait), the next two run at normal speed.
Then: Query Store > Query Wait Statistics, or E_Wait_Stats.sql (E2-E4).
*****************************************************************************************/

-- ===== QUERY WINDOW 2 =====
USE QueryStoreDemo;
GO
SET NOCOUNT ON;
DECLARE @i int = 1, @t datetime2;
WHILE @i <= 3
BEGIN
    SET @t = SYSDATETIME();
    EXEC dbo.SalesByMonth @Year = 2025;
    PRINT CONCAT('Call ', @i, ': ', DATEDIFF(MILLISECOND, @t, SYSDATETIME()), ' ms');
    SET @i += 1;
END
GO
