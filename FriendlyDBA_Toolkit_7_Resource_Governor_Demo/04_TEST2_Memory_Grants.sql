/*****************************************************************************************
Author: The Friendly DBA
Purpose: LEARNING ONLY. Run on a test or lab server, never in production. Review every statement before you run it. No warranty.

TEST 2: NOT ENOUGH QUERY MEMORY
Problem:   the pool gets 10 percent of memory, and every report wants a big sort.
Symptoms:  RESOURCE_SEMAPHORE, granted memory 0, pool_memgrant_waiters above 0.
Solution:  tune the query first (indexes, statistics, fewer wide columns). Then a bigger pool.
*****************************************************************************************/
USE master;
GO
-- the limit
ALTER RESOURCE POOL ReportsPool WITH (MAX_MEMORY_PERCENT = 10);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
-- who is held back?
EXEC sp_Sessions @showResourceGovernor = 1;
GO
-- the fix
ALTER RESOURCE POOL ReportsPool WITH (MAX_MEMORY_PERCENT = 60);
ALTER RESOURCE GOVERNOR RECONFIGURE;
GO
